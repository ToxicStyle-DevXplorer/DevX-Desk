#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <charconv>
#include <chrono>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <grp.h>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

volatile sig_atomic_t g_stop = 0;

void handle_signal(int) {
    g_stop = 1;
}

std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && *h) ? std::string(h) : std::string("/tmp");
}

std::string expand_user(std::string_view p) {
    if (p.empty()) return get_home();
    if (p[0] == '~' && (p.size() == 1 || p[1] == '/')) {
        std::string res = get_home();
        res.append(p.substr(1));
        return res;
    }
    return std::string(p);
}

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.resize(sv.size());
    for (size_t i = 0; i < sv.size(); ++i) {
        unsigned char c = static_cast<unsigned char>(sv[i]);
        out[i] = (c >= 'A' && c <= 'Z') ? static_cast<char>(c + 32) : static_cast<char>(c);
    }
    return out;
}

std::string alnum_lower(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        if (std::isalnum(c)) out.push_back(static_cast<char>(std::tolower(c)));
    }
    return out;
}

std::string read_small_file(const fs::path& p, size_t max_bytes = 256) {
    std::ifstream ifs(p, std::ios::binary);
    if (!ifs) return {};
    std::string s(max_bytes, '\0');
    ifs.read(s.data(), static_cast<std::streamsize>(max_bytes));
    s.resize(static_cast<size_t>(ifs.gcount()));
    return std::string(trim_sv(s));
}

bool which_exists(std::string_view exe) {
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

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

CmdResult run_cmd_capture(const std::vector<std::string>& args, int timeout_ms) {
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
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        ::setenv("LC_ALL", "C", 1);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pipefd[1]);
    int flags = ::fcntl(pipefd[0], F_GETFL, 0);
    if (flags >= 0) ::fcntl(pipefd[0], F_SETFL, flags | O_NONBLOCK);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    std::array<char, 8192> buf {};
    res.out.reserve(4096);

    bool timed_out = false;
    bool eof = false;
    while (!eof) {
        auto now = std::chrono::steady_clock::now();
        if (now >= deadline) {
            timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        int rem_ms = static_cast<int>(
            std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms < 1) rem_ms = 1;

        struct pollfd pfd {};
        pfd.fd = pipefd[0];
        pfd.events = POLLIN;
        int pr = ::poll(&pfd, 1, rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        if (pfd.revents & (POLLIN | POLLHUP)) {
            while (true) {
                ssize_t n = ::read(pipefd[0], buf.data(), buf.size());
                if (n > 0) {
                    res.out.append(buf.data(), static_cast<size_t>(n));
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

    ::close(pipefd[0]);
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(status)) res.exit_code = WEXITSTATUS(status);
    return res;
}

bool user_in_uucp() {
    struct group* gr = ::getgrnam("uucp");
    if (!gr) return false;
    gid_t uucp_gid = gr->gr_gid;
    if (::getegid() == uucp_gid || ::getgid() == uucp_gid) return true;
    int ng = ::getgroups(0, nullptr);
    if (ng <= 0) return false;
    std::vector<gid_t> groups(static_cast<size_t>(ng));
    ng = ::getgroups(ng, groups.data());
    for (int i = 0; i < ng; ++i) {
        if (groups[static_cast<size_t>(i)] == uucp_gid) return true;
    }
    return false;
}

json detect_serial_ports() {
    struct PortInfo {
        std::string path;
        std::string name;
        std::string label;
        bool accessible = false;
    };
    std::vector<PortInfo> list;
    list.reserve(8);

    std::error_code ec;
    for (const auto& de : fs::directory_iterator("/dev", fs::directory_options::skip_permission_denied, ec)) {
        std::string name = de.path().filename().string();
        if (name.rfind("ttyUSB", 0) != 0 && name.rfind("ttyACM", 0) != 0) continue;

        PortInfo pi;
        pi.name = name;
        pi.path = "/dev/" + name;
        pi.accessible = (::access(pi.path.c_str(), R_OK | W_OK) == 0);
        pi.label = name;

        fs::path sys_dev = fs::path("/sys/class/tty") / name / "device";
        std::error_code ec2;
        if (fs::exists(sys_dev, ec2)) {
            fs::path resolved = fs::canonical(sys_dev, ec2);
            std::array<fs::path, 3> candidates = {
                sys_dev,
                ec2 ? sys_dev : resolved.parent_path(),
                ec2 ? sys_dev : resolved.parent_path().parent_path()
            };
            for (const auto& dir : candidates) {
                fs::path prod_f = dir / "product";
                std::error_code ec3;
                if (fs::is_regular_file(prod_f, ec3)) {
                    std::string prod = read_small_file(prod_f, 128);
                    if (!prod.empty()) {
                        pi.label = name + " · " + prod;
                        break;
                    }
                }
            }
        }
        list.push_back(std::move(pi));
    }

    std::sort(list.begin(), list.end(), [](const PortInfo& a, const PortInfo& b) {
        return a.path < b.path;
    });

    json out = json::array();
    for (const auto& pi : list) {
        out.push_back({
            {"path", pi.path},
            {"name", pi.name},
            {"label", pi.label},
            {"accessible", pi.accessible}
        });
    }
    return out;
}

std::string classify_battery_kind(std::string_view dev_name, std::string_view model) {
    std::string dl = to_lower_ascii(dev_name);
    std::string ml = to_lower_ascii(model);
    if (dev_name.rfind("BAT", 0) == 0 || dl.find("battery_bat") != std::string::npos) return "laptop";
    if (dl.find("mouse") != std::string::npos || dl.find("hidpp") != std::string::npos || ml.find("mouse") != std::string::npos) return "mouse";
    if (dl.find("keyboard") != std::string::npos || dl.find("kbd") != std::string::npos || ml.find("keyboard") != std::string::npos) return "keyboard";
    if (ml.find("head") != std::string::npos || ml.find("ear") != std::string::npos ||
        ml.find("buds") != std::string::npos || ml.find("airpods") != std::string::npos ||
        dl.find("headset") != std::string::npos) return "audio";
    return "peripheral";
}

json collect_batteries() {
    struct BatInfo {
        std::string name;
        int percent = 0;
        std::string state;
        std::string kind;
        std::string source;
    };

    std::vector<BatInfo> devices;
    devices.reserve(8);
    std::unordered_set<std::string> seen;

    std::error_code ec;
    fs::path ps_dir("/sys/class/power_supply");
    if (fs::is_directory(ps_dir, ec)) {
        for (const auto& de : fs::directory_iterator(ps_dir, fs::directory_options::skip_permission_denied, ec)) {
            std::string dev_name = de.path().filename().string();
            std::string type_s = read_small_file(de.path() / "type", 64);
            if (type_s == "Mains" || type_s == "USB") continue;

            std::string cap_s = read_small_file(de.path() / "capacity", 32);
            if (cap_s.empty()) continue;
            int pct = -1;
            try {
                pct = std::stoi(cap_s);
            } catch (...) {
                continue;
            }
            pct = std::max(0, std::min(100, pct));

            std::string model = read_small_file(de.path() / "model_name", 128);
            if (model.empty()) model = read_small_file(de.path() / "manufacturer", 128);
            if (model.empty()) model = dev_name;

            std::string state = to_lower_ascii(read_small_file(de.path() / "status", 64));
            if (state.empty()) state = "unknown";

            std::string serial = to_lower_ascii(read_small_file(de.path() / "serial_number", 128));
            std::string dedup = !serial.empty() ? serial : alnum_lower(model);
            if (dedup.empty()) dedup = to_lower_ascii(dev_name);
            if (!seen.insert(dedup).second) continue;

            BatInfo bi;
            bi.name = std::move(model);
            bi.percent = pct;
            bi.state = std::move(state);
            bi.kind = classify_battery_kind(dev_name, bi.name);
            bi.source = "sysfs";
            devices.push_back(std::move(bi));
        }
    }

    // Minimal upower fallback only if sysfs yielded nothing
    if (devices.empty() && which_exists("upower")) {
        CmdResult r = run_cmd_capture({"upower", "-e"}, 2000);
        if (r.exit_code == 0) {
            size_t pos = 0;
            while (pos < r.out.size()) {
                size_t nl = r.out.find('\n', pos);
                std::string_view line = (nl == std::string::npos)
                                            ? std::string_view(r.out).substr(pos)
                                            : std::string_view(r.out).substr(pos, nl - pos);
                pos = (nl == std::string::npos) ? r.out.size() : nl + 1;
                line = trim_sv(line);
                if (line.empty() || line.ends_with("DisplayDevice") || line.find("line_power_") != std::string_view::npos) continue;

                CmdResult ir = run_cmd_capture({"upower", "-i", std::string(line)}, 2000);
                if (ir.exit_code != 0) continue;

                int pct = -1;
                std::string model;
                std::string state = "unknown";
                std::string serial;
                size_t ip = 0;
                while (ip < ir.out.size()) {
                    size_t inl = ir.out.find('\n', ip);
                    std::string_view il = (inl == std::string::npos)
                                              ? std::string_view(ir.out).substr(ip)
                                              : std::string_view(ir.out).substr(ip, inl - ip);
                    ip = (inl == std::string::npos) ? ir.out.size() : inl + 1;
                    il = trim_sv(il);
                    if (il.rfind("percentage:", 0) == 0) {
                        std::string_view v = trim_sv(il.substr(11));
                        if (!v.empty() && v.back() == '%') v.remove_suffix(1);
                        try { pct = std::stoi(std::string(v)); } catch (...) {}
                    } else if (il.rfind("model:", 0) == 0) {
                        model = std::string(trim_sv(il.substr(6)));
                    } else if (il.rfind("state:", 0) == 0) {
                        state = std::string(trim_sv(il.substr(6)));
                    } else if (il.rfind("serial:", 0) == 0) {
                        serial = to_lower_ascii(trim_sv(il.substr(7)));
                    }
                }
                if (pct < 0) continue;
                pct = std::max(0, std::min(100, pct));
                if (model.empty()) model = fs::path(std::string(line)).filename().string();
                std::string dedup = !serial.empty() ? serial : alnum_lower(model);
                if (!seen.insert(dedup).second) continue;

                BatInfo bi;
                bi.name = std::move(model);
                bi.percent = pct;
                bi.state = std::move(state);
                bi.kind = classify_battery_kind(line, bi.name);
                bi.source = "upower";
                devices.push_back(std::move(bi));
            }
        }
    }

    std::sort(devices.begin(), devices.end(), [](const BatInfo& a, const BatInfo& b) {
        if (a.kind != b.kind) return a.kind < b.kind;
        return a.name < b.name;
    });

    json out = json::array();
    for (const auto& d : devices) {
        out.push_back({
            {"name", d.name},
            {"percent", d.percent},
            {"state", d.state},
            {"kind", d.kind},
            {"source", d.source}
        });
    }
    return out;
}

std::string read_kb_layer(const std::string& custom_path) {
    fs::path p(expand_user(custom_path.empty() ? "~/.cache/devx-kb-layer" : custom_path));
    std::error_code ec;
    if (!fs::is_regular_file(p, ec)) return {};
    std::string raw = read_small_file(p, 512);
    if (raw.empty()) return {};

    json j = json::parse(raw, nullptr, false);
    if (!j.is_discarded() && j.is_object()) {
        std::string layer = j.value("layer", std::string("Layer"));
        if (j.contains("index") && !j["index"].is_null()) {
            if (j["index"].is_number_integer()) {
                return layer + " [#" + std::to_string(j["index"].get<int64_t>()) + "]";
            }
            if (j["index"].is_string()) {
                return layer + " [#" + j["index"].get<std::string>() + "]";
            }
        }
        return layer;
    }
    if (raw.size() > 48) raw.resize(48);
    return raw;
}

speed_t baud_to_speed(int baud) {
    switch (baud) {
        case 9600:   return B9600;
        case 19200:  return B19200;
        case 38400:  return B38400;
        case 57600:  return B57600;
        case 115200: return B115200;
        case 230400: return B230400;
        case 460800: return B460800;
#ifdef B921600
        case 921600: return B921600;
#endif
        default:     return B115200;
    }
}

void write_all_stdout(std::string_view s) {
    const char* p = s.data();
    size_t left = s.size();
    while (left > 0) {
        ssize_t w = ::write(STDOUT_FILENO, p, left);
        if (w > 0) {
            p += w;
            left -= static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
}

std::string sanitize_serial_line(std::string_view raw) {
    while (!raw.empty() && raw.back() == '\r') raw.remove_suffix(1);
    std::string out;
    out.reserve(raw.size() + 1);
    for (size_t i = 0; i < raw.size(); ++i) {
        unsigned char c = static_cast<unsigned char>(raw[i]);
        if (c == '\r') continue;
        if (c == '\t' || (c >= 0x20 && c < 0x7F)) {
            out.push_back(static_cast<char>(c));
        } else if (c >= 0x80) {
            // Pass valid UTF-8 sequences, replace invalid bytes with '.'
            if ((c & 0xE0) == 0xC0 && i + 1 < raw.size() && (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80) {
                out.append(raw.substr(i, 2));
                ++i;
            } else if ((c & 0xF0) == 0xE0 && i + 2 < raw.size() &&
                       (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80 &&
                       (static_cast<unsigned char>(raw[i + 2]) & 0xC0) == 0x80) {
                out.append(raw.substr(i, 3));
                i += 2;
            } else if ((c & 0xF8) == 0xF0 && i + 3 < raw.size() &&
                       (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80 &&
                       (static_cast<unsigned char>(raw[i + 2]) & 0xC0) == 0x80 &&
                       (static_cast<unsigned char>(raw[i + 3]) & 0xC0) == 0x80) {
                out.append(raw.substr(i, 4));
                i += 3;
            } else {
                out.push_back('.');
            }
        }
    }
    out.push_back('\n');
    return out;
}

bool write_serial_all(int fd, std::string_view data) {
    const char* p = data.data();
    size_t left = data.size();
    while (left > 0 && !g_stop) {
        ssize_t w = ::write(fd, p, left);
        if (w > 0) {
            p += w;
            left -= static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            struct pollfd pfd {};
            pfd.fd = fd;
            pfd.events = POLLOUT;
            int pr = ::poll(&pfd, 1, 100);
            if (pr <= 0) return false;
        } else {
            return false;
        }
    }
    return true;
}

int cmd_serial(const std::string& port, int baud) {
    if (port.rfind("/dev/tty", 0) != 0) {
        std::cerr << "Invalid serial device path: " << port << '\n';
        return 1;
    }

    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    int fd = ::open(port.c_str(), O_RDWR | O_NOCTTY | O_NONBLOCK);
    if (fd < 0) {
        int err = errno;
        if (err == EACCES) {
            write_all_stdout("[PERMISSION DENIED on " + port + " — add user to uucp: sudo usermod -aG uucp $USER]\n");
        } else {
            write_all_stdout("[SERIAL ERROR: " + std::string(std::strerror(err)) + "]\n");
        }
        std::cerr << port << ": " << std::strerror(err) << '\n';
        return 1;
    }

    struct termios old_attrs {};
    bool have_old = (::tcgetattr(fd, &old_attrs) == 0);
    struct termios tty = old_attrs;
    ::cfmakeraw(&tty);
    tty.c_cflag &= ~static_cast<tcflag_t>(CSIZE | PARENB | CSTOPB | CRTSCTS);
    tty.c_cflag |= (CLOCAL | CREAD | CS8);
    tty.c_iflag &= ~static_cast<tcflag_t>(IXON | IXOFF | IXANY);
    tty.c_cc[VMIN] = 0;
    tty.c_cc[VTIME] = 0;

    speed_t spd = baud_to_speed(baud);
    ::cfsetispeed(&tty, spd);
    ::cfsetospeed(&tty, spd);

    if (::tcsetattr(fd, TCSANOW, &tty) != 0) {
        int err = errno;
        std::cerr << "tcsetattr failed: " << std::strerror(err) << '\n';
        ::close(fd);
        return 1;
    }
    ::tcflush(fd, TCIOFLUSH);

    int stdin_flags = ::fcntl(STDIN_FILENO, F_GETFL, 0);
    if (stdin_flags >= 0) ::fcntl(STDIN_FILENO, F_SETFL, stdin_flags | O_NONBLOCK);

    write_all_stdout("[CONNECTED " + port + " @ " + std::to_string(baud) + "]\n");

    std::string rx_buf;
    rx_buf.reserve(8192);
    std::string tx_buf;
    tx_buf.reserve(1024);
    std::array<char, 8192> chunk {};

    int exit_code = 0;
    while (!g_stop) {
        struct pollfd fds[2];
        fds[0].fd = fd;
        fds[0].events = POLLIN;
        fds[0].revents = 0;
        fds[1].fd = STDIN_FILENO;
        fds[1].events = POLLIN;
        fds[1].revents = 0;

        int pr = ::poll(fds, 2, -1);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }

        if (fds[0].revents & (POLLERR | POLLHUP | POLLNVAL)) {
            write_all_stdout("[DISCONNECTED]\n");
            exit_code = 1;
            break;
        }

        if (fds[0].revents & POLLIN) {
            bool disconnected = false;
            while (!g_stop) {
                ssize_t n = ::read(fd, chunk.data(), chunk.size());
                if (n > 0) {
                    rx_buf.append(chunk.data(), static_cast<size_t>(n));
                    size_t nl;
                    while ((nl = rx_buf.find('\n')) != std::string::npos) {
                        std::string line = sanitize_serial_line(std::string_view(rx_buf).substr(0, nl));
                        write_all_stdout(line);
                        rx_buf.erase(0, nl + 1);
                    }
                    if (rx_buf.size() > 512) {
                        write_all_stdout(sanitize_serial_line(rx_buf));
                        rx_buf.clear();
                    }
                } else if (n == 0) {
                    write_all_stdout("[DISCONNECTED]\n");
                    disconnected = true;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    write_all_stdout(std::string("[DISCONNECTED: ") + std::strerror(errno) + "]\n");
                    exit_code = 1;
                    disconnected = true;
                    break;
                }
            }
            if (disconnected) break;
        }

        if (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL)) {
            break;
        }

        if (fds[1].revents & POLLIN) {
            bool eof = false;
            while (!g_stop) {
                ssize_t n = ::read(STDIN_FILENO, chunk.data(), chunk.size());
                if (n > 0) {
                    tx_buf.append(chunk.data(), static_cast<size_t>(n));
                    size_t nl;
                    while ((nl = tx_buf.find('\n')) != std::string::npos) {
                        std::string_view line(tx_buf.data(), nl);
                        while (!line.empty() && line.back() == '\r') line.remove_suffix(1);
                        std::string wire;
                        wire.reserve(line.size() + 2);
                        wire.append(line);
                        wire.append("\r\n");
                        write_serial_all(fd, wire);
                        tx_buf.erase(0, nl + 1);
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
            if (eof) break;
        }
    }

    if (!rx_buf.empty()) write_all_stdout(sanitize_serial_line(rx_buf));
    if (have_old) ::tcsetattr(fd, TCSANOW, &old_attrs);
    ::close(fd);
    write_all_stdout("[CLOSED]\n");
    return exit_code;
}

int cmd_save_log_stdin() {
    std::string raw;
    raw.reserve(4096);
    std::array<char, 8192> buf {};
    while (std::cin) {
        std::cin.read(buf.data(), static_cast<std::streamsize>(buf.size()));
        std::streamsize n = std::cin.gcount();
        if (n > 0) raw.append(buf.data(), static_cast<size_t>(n));
    }

    json data = json::parse(raw, nullptr, false);
    if (data.is_discarded() || !data.is_object()) {
        std::cout << json({{"ok", false}, {"error", "Invalid log payload"}}).dump() << '\n';
        return 0;
    }

    std::string raw_port = data.value("port", std::string("serial"));
    std::string base = fs::path(raw_port).filename().string();
    std::string safe_port;
    safe_port.reserve(base.size());
    for (unsigned char c : base) {
        if (std::isalnum(c) || c == '.' || c == '_' || c == '-') safe_port.push_back(static_cast<char>(c));
        else safe_port.push_back('_');
    }
    while (!safe_port.empty() && safe_port.front() == '.') safe_port.erase(safe_port.begin());
    while (!safe_port.empty() && safe_port.back() == '.') safe_port.pop_back();
    if (safe_port.empty()) safe_port = "serial";

    std::string text = data.value("text", std::string());

    fs::path out_dir = fs::path(get_home()) / "Documents" / "DevX-SerialLogs";
    std::error_code ec;
    fs::create_directories(out_dir, ec);
    if (ec) {
        std::cout << json({{"ok", false}, {"error", ec.message()}}).dump() << '\n';
        return 0;
    }

    std::time_t now = std::time(nullptr);
    struct tm tm_now {};
    ::localtime_r(&now, &tm_now);
    char ts[32];
    std::strftime(ts, sizeof(ts), "%Y%m%d_%H%M%S", &tm_now);

    fs::path out_path = out_dir / (safe_port + "_" + ts + ".log");
    int n = 2;
    while (fs::exists(out_path, ec)) {
        out_path = out_dir / (safe_port + "_" + ts + "_" + std::to_string(n++) + ".log");
    }

    fs::path tmp_path = out_dir / (".serial_" + std::to_string(::getpid()) + ".tmp");
    int fd = ::open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) {
        std::cout << json({{"ok", false}, {"error", std::strerror(errno)}}).dump() << '\n';
        return 0;
    }

    const char* p = text.data();
    size_t left = text.size();
    bool ok = true;
    while (left > 0) {
        ssize_t w = ::write(fd, p, left);
        if (w > 0) {
            p += w;
            left -= static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else {
            ok = false;
            break;
        }
    }
    if (ok) ::fsync(fd);
    ::close(fd);

    if (!ok || ::rename(tmp_path.c_str(), out_path.c_str()) != 0) {
        int err = errno;
        ::unlink(tmp_path.c_str());
        std::cout << json({{"ok", false}, {"error", std::strerror(err)}}).dump() << '\n';
        return 0;
    }

    std::cout << json({{"ok", true}, {"path", out_path.string()}}).dump() << '\n';
    return 0;
}

std::string prettify_by_id_name(std::string_view raw_id) {
    // Example: usb-Silicon_Labs_CP2102_USB_to_UART_Bridge_Controller_0001-if00-port0
    if (raw_id.rfind("usb-", 0) == 0) raw_id.remove_prefix(4);
    size_t if_pos = raw_id.rfind("-if");
    if (if_pos != std::string_view::npos) raw_id = raw_id.substr(0, if_pos);
    std::string out;
    out.reserve(raw_id.size());
    bool prev_space = false;
    for (char ch : raw_id) {
        if (ch == '_' || ch == '-') {
            if (!prev_space && !out.empty()) {
                out.push_back(' ');
                prev_space = true;
            }
        } else {
            out.push_back(ch);
            prev_space = false;
        }
    }
    while (!out.empty() && out.back() == ' ') out.pop_back();
    if (out.size() > 64) out.resize(64);
    return out;
}

std::string resolve_serial_dev(const std::string& input) {
    if (input.rfind("/dev/serial/", 0) == 0) {
        std::error_code ec;
        fs::path canon = fs::canonical(input, ec);
        if (!ec) return canon.string();
    }
    return input;
}

int cmd_serial_list() {
    struct RadioPort {
        std::string dev;
        std::string name;
        bool accessible = false;
    };

    std::unordered_map<std::string, std::string> by_id_map;
    std::error_code ec;
    fs::path by_id_dir("/dev/serial/by-id");
    if (fs::is_directory(by_id_dir, ec)) {
        for (const auto& de : fs::directory_iterator(by_id_dir, fs::directory_options::skip_permission_denied, ec)) {
            std::error_code ec2;
            fs::path target = fs::canonical(de.path(), ec2);
            if (ec2) continue;
            std::string dev_path = target.string();
            if (dev_path.rfind("/dev/tty", 0) != 0) continue;
            std::string pretty = prettify_by_id_name(de.path().filename().string());
            if (!pretty.empty()) by_id_map[dev_path] = std::move(pretty);
        }
    }

    std::vector<RadioPort> ports;
    ports.reserve(8);
    std::unordered_set<std::string> seen;

    auto add_port = [&](const std::string& dev_path, const std::string& tty_name) {
        if (!seen.insert(dev_path).second) return;
        RadioPort rp;
        rp.dev = dev_path;
        rp.accessible = (::access(dev_path.c_str(), R_OK | W_OK) == 0);

        auto it = by_id_map.find(dev_path);
        if (it != by_id_map.end() && !it->second.empty()) {
            rp.name = it->second;
        } else {
            fs::path sys_dev = fs::path("/sys/class/tty") / tty_name / "device";
            std::error_code ec2;
            if (fs::exists(sys_dev, ec2)) {
                fs::path resolved = fs::canonical(sys_dev, ec2);
                std::array<fs::path, 3> candidates = {
                    sys_dev,
                    ec2 ? sys_dev : resolved.parent_path(),
                    ec2 ? sys_dev : resolved.parent_path().parent_path()
                };
                for (const auto& dir : candidates) {
                    std::error_code ec3;
                    fs::path prod_f = dir / "product";
                    if (fs::is_regular_file(prod_f, ec3)) {
                        std::string prod = read_small_file(prod_f, 128);
                        if (!prod.empty()) {
                            rp.name = prod;
                            break;
                        }
                    }
                }
            }
            if (rp.name.empty()) rp.name = tty_name;
        }
        ports.push_back(std::move(rp));
    };

    for (const auto& de : fs::directory_iterator("/dev", fs::directory_options::skip_permission_denied, ec)) {
        std::string fname = de.path().filename().string();
        if (fname.rfind("ttyUSB", 0) != 0 && fname.rfind("ttyACM", 0) != 0) continue;
        add_port("/dev/" + fname, fname);
    }
    // Include any /dev/serial/by-id targets not already captured
    for (const auto& kv : by_id_map) {
        std::string fname = fs::path(kv.first).filename().string();
        add_port(kv.first, fname);
    }

    std::sort(ports.begin(), ports.end(), [](const RadioPort& a, const RadioPort& b) {
        return a.dev < b.dev;
    });

    json arr = json::array();
    for (const auto& p : ports) {
        arr.push_back({
            {"dev", p.dev},
            {"name", p.name},
            {"accessible", p.accessible}
        });
    }
    std::cout << json({{"ports", arr}}).dump() << '\n';
    return 0;
}

int stream_child_process(const std::vector<std::string>& args) {
    if (args.empty()) return 1;

    g_stop = 0;
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) {
        write_all_stdout(std::string("[ERR] pipe2 failed: ") + std::strerror(errno) + "\n");
        return 1;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        write_all_stdout(std::string("[ERR] fork failed: ") + std::strerror(errno) + "\n");
        return 1;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        ::dup2(pipefd[1], STDERR_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);

        ::setenv("PYTHONUNBUFFERED", "1", 1);
        ::setenv("TERM", "dumb", 1);

        std::vector<char*> cargs;
        cargs.reserve(args.size() + 1);
        for (const auto& s : args) cargs.push_back(const_cast<char*>(s.c_str()));
        cargs.push_back(nullptr);
        ::execvp(cargs[0], cargs.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(pipefd[1]);

    int pflags = ::fcntl(pipefd[0], F_GETFL, 0);
    if (pflags >= 0) ::fcntl(pipefd[0], F_SETFL, pflags | O_NONBLOCK);

    std::string line_buf;
    line_buf.reserve(4096);
    std::array<char, 4096> chunk {};
    bool killed = false;

    while (!g_stop) {
        struct pollfd fds[2];
        fds[0].fd = pipefd[0];
        fds[0].events = POLLIN;
        fds[0].revents = 0;
        fds[1].fd = STDIN_FILENO;
        fds[1].events = POLLIN;
        fds[1].revents = 0;

        int pr = ::poll(fds, 2, 250);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) continue;

        if (fds[0].revents & POLLIN) {
            bool eof = false;
            while (!g_stop) {
                ssize_t n = ::read(pipefd[0], chunk.data(), chunk.size());
                if (n > 0) {
                    for (ssize_t i = 0; i < n; ++i) {
                        char ch = chunk[static_cast<size_t>(i)];
                        if (ch == '\n' || ch == '\r') {
                            if (!line_buf.empty()) {
                                write_all_stdout(sanitize_serial_line(line_buf));
                                line_buf.clear();
                            }
                        } else {
                            line_buf.push_back(ch);
                            if (line_buf.size() >= 1024) {
                                write_all_stdout(sanitize_serial_line(line_buf));
                                line_buf.clear();
                            }
                        }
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
            if (eof) break;
        } else if (fds[0].revents & (POLLHUP | POLLERR | POLLNVAL)) {
            break;
        }

        if (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL)) {
            g_stop = 1;
            break;
        }
        if (fds[1].revents & POLLIN) {
            ssize_t n = ::read(STDIN_FILENO, chunk.data(), chunk.size());
            if (n == 0) {
                g_stop = 1;
                break;
            }
        }
    }

    if (!line_buf.empty()) {
        write_all_stdout(sanitize_serial_line(line_buf));
        line_buf.clear();
    }
    ::close(pipefd[0]);

    int status = 0;
    if (g_stop) {
        ::kill(-pid, SIGTERM);
        killed = true;
        for (int i = 0; i < 15; ++i) {
            pid_t r = ::waitpid(pid, &status, WNOHANG);
            if (r == pid) { killed = false; break; }
            struct timespec ts { 0, 20000000 };
            ::nanosleep(&ts, nullptr);
        }
        if (killed) {
            ::kill(-pid, SIGKILL);
            ::waitpid(pid, &status, 0);
        }
        return 0;
    }

    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    return 1;
}

int cmd_esp_flash(const std::string& dev, int baud, const std::string& bin_path, const std::string& offset) {
    if (dev.rfind("/dev/tty", 0) != 0) {
        write_all_stdout("[ERR] Invalid serial device path: " + dev + "\n");
        return 1;
    }
    std::string expanded_bin = expand_user(bin_path);
    std::error_code ec;
    if (expanded_bin.empty() || !fs::is_regular_file(expanded_bin, ec)) {
        write_all_stdout("[ERR] Firmware .bin file not found: " + expanded_bin + "\n");
        return 1;
    }

    std::string tool;
    if (which_exists("esptool.py")) tool = "esptool.py";
    else if (which_exists("esptool")) tool = "esptool";
    if (tool.empty()) {
        write_all_stdout("[ERR] esptool not installed — run: sudo pacman -S esptool (or pipx install esptool)\n");
        return 127;
    }

    if (baud <= 0) baud = 460800;
    write_all_stdout("[INFO] Flashing " + fs::path(expanded_bin).filename().string() + " -> " + dev + " @ " + std::to_string(baud) + " (" + offset + ")\n");
    int rc = stream_child_process({
        tool, "--port", dev, "--baud", std::to_string(baud),
        "write_flash", "-z", offset, expanded_bin
    });
    if (rc == 0) {
        write_all_stdout("[OK] ESP32 flash completed successfully\n");
    } else {
        write_all_stdout("[ERR] esptool exited with code " + std::to_string(rc) + "\n");
    }
    return rc;
}

int cmd_radio_listen(std::string_view mode, const std::string& arg) {
    if (mode == "meshtastic") {
        if (!which_exists("meshtastic")) {
            write_all_stdout("[ERR] meshtastic CLI not installed — run: pipx install meshtastic\n");
            return 127;
        }
        std::vector<std::string> cmd = {"meshtastic"};
        std::string dev = resolve_serial_dev(arg);
        if (dev == "info" || dev == "--info") {
            cmd.push_back("--info");
        } else if (!dev.empty() && dev.rfind("/dev/tty", 0) == 0) {
            cmd.push_back("--port");
            cmd.push_back(dev);
            cmd.push_back("--listen");
        } else {
            cmd.push_back("--listen");
        }
        write_all_stdout("[INFO] Starting Meshtastic listener" + (dev.rfind("/dev/tty", 0) == 0 ? (" on " + dev) : "") + "...\n");
        return stream_child_process(cmd);
    }

    if (mode == "rtlsdr") {
        if (arg == "test" || arg == "check") {
            if (!which_exists("rtl_test")) {
                write_all_stdout("[ERR] rtl_test not installed — run: sudo pacman -S rtl-sdr\n");
                return 127;
            }
            write_all_stdout("[INFO] Probing RTL-SDR tuner (rtl_test -t)...\n");
            return stream_child_process({"rtl_test", "-t"});
        }
        if (!which_exists("rtl_433")) {
            write_all_stdout("[ERR] rtl_433 not installed — run: sudo pacman -S rtl_433 (or yay -S rtl_433-git)\n");
            return 127;
        }
        std::vector<std::string> cmd = {"rtl_433", "-F", "json"};
        if (!arg.empty()) {
            cmd.push_back("-f");
            cmd.push_back(arg);
        }
        write_all_stdout("[INFO] Listening RTL-SDR via rtl_433 -F json" + (!arg.empty() ? (" (" + arg + ")") : "") + "...\n");
        return stream_child_process(cmd);
    }

    write_all_stdout(std::string("[ERR] Unknown radio mode: ") + std::string(mode) + "\n");
    return 1;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string_view cmd = (argc >= 2) ? argv[1] : "status";
    if (cmd == "status") {
        std::string kb_path = (argc >= 3) ? argv[2] : "";
        json res = {
            {"ok", true},
            {"ports", detect_serial_ports()},
            {"inUucp", user_in_uucp()},
            {"batteries", collect_batteries()},
            {"kbLayer", read_kb_layer(kb_path)}
        };
        std::cout << res.dump() << '\n';
        return 0;
    }

    if (cmd == "serial" && argc >= 4) {
        int baud = 115200;
        try { baud = std::stoi(argv[3]); } catch (...) {}
        return cmd_serial(argv[2], baud);
    }

    if (cmd == "save-log-stdin") {
        return cmd_save_log_stdin();
    }

    if (cmd == "--serial-list") {
        return cmd_serial_list();
    }

    if (cmd == "--serial-monitor" && argc >= 4) {
        int baud = 115200;
        std::string_view bs(argv[3]);
        std::from_chars(bs.data(), bs.data() + bs.size(), baud);
        return cmd_serial(resolve_serial_dev(argv[2]), baud);
    }

    if (cmd == "--esp-flash" && argc >= 5) {
        int baud = 460800;
        std::string_view bs(argv[3]);
        std::from_chars(bs.data(), bs.data() + bs.size(), baud);
        std::string offset = (argc >= 6 && argv[5][0] != '\0') ? std::string(argv[5]) : std::string("0x0");
        return cmd_esp_flash(resolve_serial_dev(argv[2]), baud, argv[4], offset);
    }

    if (cmd == "--radio-listen" && argc >= 3) {
        std::string arg = (argc >= 4) ? std::string(argv[3]) : std::string();
        return cmd_radio_listen(argv[2], arg);
    }

    std::cout << json({{"ok", false}, {"error", std::string("Unknown command: ") + std::string(cmd)}}).dump() << '\n';
    return 1;
}
