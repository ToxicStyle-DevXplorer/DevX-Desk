#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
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
#include <future>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr size_t kMaxStdoutBytes = 512 * 1024;
constexpr size_t kIoBufSize = 16384;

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

struct UnlinkGuard {
    std::string path;
    ~UnlinkGuard() {
        if (!path.empty()) ::unlink(path.c_str());
    }
};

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

std::string to_upper_ascii(std::string_view sv) {
    std::string out;
    out.resize(sv.size());
    for (size_t i = 0; i < sv.size(); ++i) {
        unsigned char c = static_cast<unsigned char>(sv[i]);
        out[i] = (c >= 'a' && c <= 'z') ? static_cast<char>(c - 32) : static_cast<char>(c);
    }
    return out;
}

std::string read_small_file(const fs::path& p, size_t max_bytes = 128) {
    std::ifstream ifs(p, std::ios::binary);
    if (!ifs) return {};
    std::string s(max_bytes, '\0');
    ifs.read(s.data(), static_cast<std::streamsize>(max_bytes));
    s.resize(static_cast<size_t>(ifs.gcount()));
    return std::string(trim_sv(s));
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

struct CmdResult {
    int exit_code = -1;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, std::string_view input_data = {}) {
    CmdResult res;
    if (args.empty()) return res;

    int in_pipe[2] = {-1, -1};
    int out_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};
    bool use_stdin = !input_data.empty();

    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return res;
    }
    if (use_stdin && ::pipe2(in_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        if (use_stdin) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        if (use_stdin) {
            ::dup2(in_pipe[0], STDIN_FILENO);
            ::close(in_pipe[0]);
            ::close(in_pipe[1]);
        } else {
            int devnull = ::open("/dev/null", O_RDONLY);
            if (devnull >= 0) {
                ::dup2(devnull, STDIN_FILENO);
                if (devnull > 2) ::close(devnull);
            }
        }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(err_pipe[1], STDERR_FILENO);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        ::setenv("LC_ALL", "C", 1);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    if (use_stdin) {
        ::close(in_pipe[0]);
        int f = ::fcntl(in_pipe[1], F_GETFL, 0);
        if (f >= 0) ::fcntl(in_pipe[1], F_SETFL, f | O_NONBLOCK);
    }
    for (int fd : {out_pipe[0], err_pipe[0]}) {
        int f = ::fcntl(fd, F_GETFL, 0);
        if (f >= 0) ::fcntl(fd, F_SETFL, f | O_NONBLOCK);
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    std::array<char, kIoBufSize> buf {};
    res.out.reserve(kIoBufSize);
    res.err.reserve(1024);

    size_t in_off = 0;
    bool in_open = use_stdin;
    bool out_open = true;
    bool err_open = true;
    bool timed_out = false;

    while (in_open || out_open || err_open) {
        auto now = std::chrono::steady_clock::now();
        if (now >= deadline) {
            timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        int rem_ms = static_cast<int>(
            std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms < 1) rem_ms = 1;

        struct pollfd fds[3];
        int nfds = 0;
        int idx_in = -1, idx_out = -1, idx_err = -1;
        if (in_open) { idx_in = nfds; fds[nfds++] = {in_pipe[1], POLLOUT, 0}; }
        if (out_open) { idx_out = nfds; fds[nfds++] = {out_pipe[0], POLLIN, 0}; }
        if (err_open) { idx_err = nfds; fds[nfds++] = {err_pipe[0], POLLIN, 0}; }

        int pr = ::poll(fds, static_cast<nfds_t>(nfds), rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }

        if (idx_in >= 0 && (fds[idx_in].revents & (POLLOUT | POLLERR | POLLHUP))) {
            while (in_off < input_data.size()) {
                ssize_t w = ::write(in_pipe[1], input_data.data() + in_off, input_data.size() - in_off);
                if (w > 0) {
                    in_off += static_cast<size_t>(w);
                } else if (w < 0 && errno == EINTR) {
                    continue;
                } else if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
                    break;
                } else {
                    in_off = input_data.size();
                    break;
                }
            }
            if (in_off >= input_data.size()) {
                ::close(in_pipe[1]);
                in_open = false;
            }
        }

        if (idx_out >= 0 && (fds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(out_pipe[0], buf.data(), buf.size());
                if (n > 0) {
                    if (res.out.size() < kMaxStdoutBytes) {
                        size_t take = std::min(static_cast<size_t>(n), kMaxStdoutBytes - res.out.size());
                        res.out.append(buf.data(), take);
                    }
                } else if (n == 0) {
                    out_open = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    out_open = false;
                    break;
                }
            }
        }

        if (idx_err >= 0 && (fds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(err_pipe[0], buf.data(), buf.size());
                if (n > 0) {
                    if (res.err.size() < 65536) {
                        res.err.append(buf.data(), static_cast<size_t>(n));
                    }
                } else if (n == 0) {
                    err_open = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    err_open = false;
                    break;
                }
            }
        }
    }

    if (in_open) ::close(in_pipe[1]);
    ::close(out_pipe[0]);
    ::close(err_pipe[0]);

    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (timed_out) {
        res.exit_code = 124;
        if (res.err.empty()) res.err = "Command timed out";
    } else if (WIFEXITED(status)) {
        res.exit_code = WEXITSTATUS(status);
    }
    return res;
}

std::vector<std::string> split_terse(std::string_view line) {
    std::vector<std::string> out;
    out.reserve(8);
    std::string cur;
    bool esc = false;
    for (char ch : line) {
        if (esc) {
            cur.push_back(ch);
            esc = false;
        } else if (ch == '\\') {
            esc = true;
        } else if (ch == ':') {
            out.push_back(std::move(cur));
            cur.clear();
        } else {
            cur.push_back(ch);
        }
    }
    out.push_back(std::move(cur));
    return out;
}

std::string freq_to_band(std::string_view freq_str) {
    int mhz = 0;
    bool found = false;
    for (unsigned char c : freq_str) {
        if (std::isdigit(c)) {
            mhz = mhz * 10 + (c - '0');
            found = true;
        } else if (found) {
            break;
        }
    }
    if (!found) return {};
    if (mhz >= 5925) return "6G";
    if (mhz >= 4900) return "5G";
    if (mhz >= 2400) return "2.4G";
    return {};
}

std::string get_iface_operstate(std::string_view iface) {
    std::string s = to_lower_ascii(read_small_file(fs::path("/sys/class/net") / iface / "operstate", 32));
    return s.empty() ? "unknown" : s;
}

std::string get_iface_uptime(std::string_view iface) {
    struct stat st {};
    std::string p = "/sys/class/net/" + std::string(iface);
    if (::stat(p.c_str(), &st) != 0) return {};
    int64_t secs = std::max<int64_t>(0, static_cast<int64_t>(std::time(nullptr)) - static_cast<int64_t>(st.st_mtime));
    if (secs >= 86400) return std::to_string(secs / 86400) + "d " + std::to_string((secs % 86400) / 3600) + "h";
    if (secs >= 3600) return std::to_string(secs / 3600) + "h " + std::to_string((secs % 3600) / 60) + "m";
    return std::to_string(secs / 60) + "m " + std::to_string(secs % 60) + "s";
}

std::pair<std::string, std::string> get_iface_ip_and_gw(const std::string& iface) {
    std::string ip_addr, gw;
    if (iface.empty()) return {ip_addr, gw};

    auto f_ip = std::async(std::launch::async, [&] {
        return run_cmd({"ip", "-4", "-o", "addr", "show", "dev", iface}, 3000);
    });
    auto f_gw = std::async(std::launch::async, [&] {
        return run_cmd({"ip", "-4", "route", "show", "dev", iface}, 3000);
    });

    CmdResult r_ip = f_ip.get();
    if (r_ip.exit_code == 0) {
        size_t pos = r_ip.out.find("inet ");
        if (pos != std::string::npos) {
            pos += 5;
            while (pos < r_ip.out.size() && r_ip.out[pos] == ' ') ++pos;
            size_t end = r_ip.out.find_first_of(" \t\r\n", pos);
            ip_addr = r_ip.out.substr(pos, end == std::string::npos ? std::string::npos : end - pos);
        }
    }

    CmdResult r_gw = f_gw.get();
    if (r_gw.exit_code == 0) {
        size_t pos = r_gw.out.find("default via ");
        if (pos != std::string::npos) {
            pos += 12;
            size_t end = r_gw.out.find_first_of(" \t\r\n", pos);
            gw = r_gw.out.substr(pos, end == std::string::npos ? std::string::npos : end - pos);
        }
    }
    return {ip_addr, gw};
}

std::string get_active_iface() {
    CmdResult r = run_cmd({"ip", "-4", "route", "show", "default"}, 3000);
    if (r.exit_code == 0) {
        size_t pos = r.out.find(" dev ");
        if (pos != std::string::npos) {
            pos += 5;
            while (pos < r.out.size() && r.out[pos] == ' ') ++pos;
            size_t end = r.out.find_first_of(" \t\r\n", pos);
            std::string dev = r.out.substr(pos, end == std::string::npos ? std::string::npos : end - pos);
            if (!dev.empty()) return dev;
        }
    }
    std::error_code ec;
    std::vector<std::string> ifaces;
    for (const auto& de : fs::directory_iterator("/sys/class/net", ec)) {
        ifaces.push_back(de.path().filename().string());
    }
    std::sort(ifaces.begin(), ifaces.end());
    for (const auto& iface : ifaces) {
        if (iface != "lo" && get_iface_operstate(iface) == "up") return iface;
    }
    return {};
}

struct NmDevState {
    std::string type;
    std::string state;
    std::string connection;
};

json collect_usb_tether(const std::unordered_map<std::string, NmDevState>& nm_states) {
    static const std::unordered_set<std::string_view> usb_drivers = {
        "rndis_host", "cdc_ether", "cdc_ncm", "ipheth", "cdc_subset", "zaurus"
    };
    static const std::unordered_set<std::string_view> ignored_drivers = {
        "iwlwifi", "rtw89_pci", "ath9k", "mt7921e", "r8169", "e1000e"
    };
    static const std::unordered_map<std::string_view, std::string_view> phone_vendors = {
        {"05ac", "iPhone / Apple"}, {"04e8", "Samsung Android"}, {"18d1", "Google Pixel"},
        {"2717", "Xiaomi"}, {"2a70", "OnePlus"}, {"22d9", "OPPO / Realme"},
        {"12d1", "Huawei"}, {"22b8", "Motorola"}, {"0fce", "Sony"},
        {"0b05", "ASUS"}, {"2d95", "Vivo"}
    };

    json usb_ifaces = json::array();
    std::vector<std::string> net_names;
    std::error_code ec;
    for (const auto& de : fs::directory_iterator("/sys/class/net", ec)) {
        net_names.push_back(de.path().filename().string());
    }
    std::sort(net_names.begin(), net_names.end());

    for (const auto& iface : net_names) {
        if (iface == "lo") continue;
        fs::path dev_path = fs::path("/sys/class/net") / iface / "device";
        if (!fs::exists(dev_path, ec)) continue;
        fs::path real_dev_p = fs::canonical(dev_path, ec);
        std::string real_dev = ec ? dev_path.string() : real_dev_p.string();

        std::string driver;
        fs::path drv_link = dev_path / "driver";
        if (fs::is_symlink(drv_link, ec)) {
            fs::path target = fs::read_symlink(drv_link, ec);
            if (!ec) driver = target.filename().string();
        }

        bool has_usb_path = (real_dev.find("/usb") != std::string::npos);
        bool is_usb_drv = (usb_drivers.count(driver) > 0);
        if (!has_usb_path && !is_usb_drv) continue;
        if (ignored_drivers.count(driver) > 0) continue;
        if (fs::is_directory(fs::path("/sys/class/net") / iface / "wireless", ec)) continue;

        auto [ip_addr, gw] = get_iface_ip_and_gw(iface);
        std::string state = get_iface_operstate(iface);
        std::string nm_st = state;
        std::string nm_con;
        auto it = nm_states.find(iface);
        if (it != nm_states.end()) {
            nm_st = it->second.state;
            nm_con = it->second.connection;
        }
        usb_ifaces.push_back({
            {"iface", iface},
            {"driver", driver.empty() ? "usb-net" : driver},
            {"kind", driver == "ipheth" ? "iPhone USB" : "Android USB"},
            {"linkState", state},
            {"nmState", nm_st},
            {"connection", nm_con},
            {"connected", nm_st == "connected" || !ip_addr.empty()},
            {"ip", ip_addr},
            {"gateway", gw}
        });
    }

    std::vector<std::string> phone_hints;
    fs::path usb_dir("/sys/bus/usb/devices");
    if (fs::is_directory(usb_dir, ec)) {
        std::vector<fs::path> entries;
        for (const auto& de : fs::directory_iterator(usb_dir, fs::directory_options::skip_permission_denied, ec)) {
            entries.push_back(de.path());
        }
        std::sort(entries.begin(), entries.end());
        for (const auto& ep : entries) {
            std::string vid = to_lower_ascii(read_small_file(ep / "idVendor", 16));
            auto vit = phone_vendors.find(vid);
            if (vit == phone_vendors.end()) continue;
            std::string prod = read_small_file(ep / "product", 128);
            if (prod.empty()) prod = std::string(vit->second);
            if (!prod.empty() && std::find(phone_hints.begin(), phone_hints.end(), prod) == phone_hints.end()) {
                phone_hints.push_back(std::move(prod));
            }
        }
    }

    return {
        {"interfaces", std::move(usb_ifaces)},
        {"phoneDetected", !phone_hints.empty()},
        {"phoneNames", std::move(phone_hints)}
    };
}

bool is_tunnel_iface(std::string_view s) {
    return s.rfind("wg", 0) == 0 || s.rfind("tun", 0) == 0 || s.rfind("tap", 0) == 0 ||
           s.rfind("tailscale", 0) == 0 || s.rfind("warp", 0) == 0 ||
           s.rfind("proton", 0) == 0 || s.rfind("ppp", 0) == 0;
}

json get_status(const std::string& message = "", const std::string& error = "") {
    bool nmcli_ok = which_exists("nmcli");
    bool qrencode_ok = which_exists("qrencode");

    if (!nmcli_ok) {
        auto f_act = std::async(std::launch::async, get_active_iface);
        std::unordered_map<std::string, NmDevState> empty_nm;
        json usb = collect_usb_tether(empty_nm);
        return {
            {"ok", false},
            {"message", message},
            {"error", error.empty() ? "nmcli not installed (sudo pacman -S networkmanager)" : error},
            {"nmcliOk", false},
            {"qrencodeOk", qrencode_ok},
            {"wifiEnabled", false},
            {"flightMode", false},
            {"wifiIface", ""},
            {"activeIface", f_act.get()},
            {"activeWifi", nullptr},
            {"networks", json::array()},
            {"vpns", json::array()},
            {"usbTether", std::move(usb)}
        };
    }

    // Параллельный сбор всех 5 источников status!
    auto f_active_iface = std::async(std::launch::async, get_active_iface);
    auto f_radio = std::async(std::launch::async, [] {
        return run_cmd({"nmcli", "-t", "-f", "WIFI,WWAN", "radio", "all"}, 4000);
    });
    auto f_con = std::async(std::launch::async, [] {
        return run_cmd({"nmcli", "-t", "-e", "yes", "-f", "NAME,TYPE,DEVICE", "con", "show"}, 5000);
    });
    auto f_dev = std::async(std::launch::async, [] {
        return run_cmd({"nmcli", "-t", "-e", "yes", "-f", "DEVICE,TYPE,STATE,CONNECTION", "dev", "status"}, 4000);
    });
    auto f_wifi = std::async(std::launch::async, [] {
        return run_cmd({"nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,SIGNAL,FREQ,SECURITY,BSSID,CHAN",
                        "dev", "wifi", "list", "--rescan", "no"}, 8000);
    });

    CmdResult r_radio = f_radio.get();
    CmdResult r_con = f_con.get();
    CmdResult r_dev = f_dev.get();
    CmdResult r_wifi = f_wifi.get();

    bool wifi_enabled = false;
    bool flight_mode = false;
    if (r_radio.exit_code == 0 && !r_radio.out.empty()) {
        size_t nl = r_radio.out.find('\n');
        std::string_view first = (nl == std::string::npos) ? std::string_view(r_radio.out) : std::string_view(r_radio.out).substr(0, nl);
        auto parts = split_terse(first);
        std::string ws = parts.size() > 0 ? to_lower_ascii(trim_sv(parts[0])) : "";
        std::string ww = parts.size() > 1 ? to_lower_ascii(trim_sv(parts[1])) : "";
        wifi_enabled = (ws == "enabled");
        flight_mode = (ws == "disabled" && (ww == "disabled" || ww.empty()));
    }

    // Parse saved wifi + NM VPNs
    std::unordered_map<std::string, std::string> saved_map;
    json vpns = json::array();
    std::unordered_set<std::string> seen_vpn_ifaces;

    if (r_con.exit_code == 0) {
        size_t pos = 0;
        while (pos < r_con.out.size()) {
            size_t nl = r_con.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r_con.out).substr(pos) : std::string_view(r_con.out).substr(pos, nl - pos);
            pos = (nl == std::string::npos) ? r_con.out.size() : nl + 1;
            auto p = split_terse(ln);
            if (p.size() < 3) continue;
            const auto& name = p[0];
            const auto& ctype = p[1];
            const auto& dev = p[2];
            if (ctype == "802-11-wireless" || ctype == "wifi") {
                saved_map[name] = name;
            } else if (ctype == "vpn" || ctype == "wireguard" || ctype == "tun") {
                bool act = (!dev.empty() && dev != "--");
                std::string iface = act ? dev : "";
                std::string ip_addr, uptime;
                if (act) {
                    ip_addr = get_iface_ip_and_gw(iface).first;
                    uptime = get_iface_uptime(iface);
                    seen_vpn_ifaces.insert(iface);
                }
                vpns.push_back({
                    {"name", name}, {"type", ctype}, {"active", act},
                    {"iface", iface}, {"ip", ip_addr}, {"uptime", uptime}, {"source", "nm"}
                });
            }
        }
    }

    // Kernel VPN / tunnel interfaces
    {
        std::error_code ec;
        std::vector<std::string> ifaces;
        for (const auto& de : fs::directory_iterator("/sys/class/net", ec)) {
            ifaces.push_back(de.path().filename().string());
        }
        std::sort(ifaces.begin(), ifaces.end());
        for (const auto& iface : ifaces) {
            if (seen_vpn_ifaces.count(iface) || !is_tunnel_iface(iface)) continue;
            std::string ip_addr = get_iface_ip_and_gw(iface).first;
            std::string st = get_iface_operstate(iface);
            if (st == "up" || st == "unknown" || !ip_addr.empty()) {
                std::string vtype = (iface.rfind("tailscale", 0) == 0) ? "tailscale"
                                  : (iface.rfind("wg", 0) == 0 ? "wireguard" : "tunnel");
                vpns.push_back({
                    {"name", iface}, {"type", vtype}, {"active", true},
                    {"iface", iface}, {"ip", ip_addr}, {"uptime", get_iface_uptime(iface)}, {"source", "iface"}
                });
            }
        }
    }

    // Parse dev status once for both wifiIface and USB tether
    std::unordered_map<std::string, NmDevState> nm_states;
    std::string wifi_iface;
    std::string active_con_name;
    if (r_dev.exit_code == 0) {
        size_t pos = 0;
        while (pos < r_dev.out.size()) {
            size_t nl = r_dev.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r_dev.out).substr(pos) : std::string_view(r_dev.out).substr(pos, nl - pos);
            pos = (nl == std::string::npos) ? r_dev.out.size() : nl + 1;
            auto p = split_terse(ln);
            if (p.size() < 4) continue;
            nm_states[p[0]] = {p[1], p[2], p[3] == "--" ? "" : p[3]};
            if (p[1] == "wifi") {
                if (wifi_iface.empty() || p[2] == "connected") {
                    wifi_iface = p[0];
                    if (p[2] == "connected" && p[3] != "--") active_con_name = p[3];
                }
            }
        }
    }

    json usb_tether = collect_usb_tether(nm_states);

    // Parse Wi-Fi scan list
    struct WifiItem {
        std::string ssid;
        std::string ssid_lower;
        bool active = false;
        int signal = 0;
        std::string freq;
        std::string band;
        std::string chan;
        std::string bssid;
        std::string security;
        bool secured = false;
        bool saved = false;
        std::string con_name;
    };
    std::vector<WifiItem> nets;
    nets.reserve(32);
    std::unordered_map<std::string, size_t> seen_ssid;

    if (r_wifi.exit_code == 0) {
        size_t pos = 0;
        while (pos < r_wifi.out.size()) {
            size_t nl = r_wifi.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r_wifi.out).substr(pos) : std::string_view(r_wifi.out).substr(pos, nl - pos);
            pos = (nl == std::string::npos) ? r_wifi.out.size() : nl + 1;
            auto p = split_terse(ln);
            if (p.size() < 5) continue;
            bool in_use = (trim_sv(p[0]) == "*");
            const std::string& ssid = p[1];
            if (ssid.empty()) continue;
            int sig = 0;
            try { sig = std::stoi(std::string(trim_sv(p[2]))); } catch (...) {}
            std::string freq = std::string(trim_sv(p[3]));
            std::string sec = std::string(trim_sv(p[4]));
            std::string bssid = p.size() > 5 ? std::string(trim_sv(p[5])) : "";
            std::string chan = p.size() > 6 ? std::string(trim_sv(p[6])) : "";

            bool is_sec = (!sec.empty() && sec != "--");
            auto sit = saved_map.find(ssid);
            bool is_saved = (sit != saved_map.end()) || (in_use && !active_con_name.empty());
            std::string cname = (in_use && !active_con_name.empty()) ? active_con_name
                              : (sit != saved_map.end() ? sit->second : ssid);

            WifiItem item;
            item.ssid = ssid;
            item.ssid_lower = to_lower_ascii(ssid);
            item.active = in_use;
            item.signal = sig;
            item.freq = std::move(freq);
            item.band = freq_to_band(item.freq);
            item.chan = std::move(chan);
            item.bssid = std::move(bssid);
            item.security = is_sec ? sec : "Open";
            item.secured = is_sec;
            item.saved = is_saved;
            item.con_name = std::move(cname);

            auto it = seen_ssid.find(ssid);
            if (it == seen_ssid.end()) {
                seen_ssid[ssid] = nets.size();
                nets.push_back(std::move(item));
            } else {
                WifiItem& prev = nets[it->second];
                if (in_use || (!prev.active && sig > prev.signal)) {
                    prev = std::move(item);
                }
            }
        }
    }

    std::stable_sort(nets.begin(), nets.end(), [](const WifiItem& a, const WifiItem& b) {
        if (a.active != b.active) return a.active > b.active;
        if (a.saved != b.saved) return a.saved > b.saved;
        if (a.signal != b.signal) return a.signal > b.signal;
        return a.ssid_lower < b.ssid_lower;
    });

    json networks_json = json::array();
    json active_wifi = nullptr;
    for (const auto& n : nets) {
        networks_json.push_back({
            {"ssid", n.ssid}, {"active", n.active}, {"signal", n.signal},
            {"freq", n.freq}, {"band", n.band}, {"chan", n.chan}, {"bssid", n.bssid},
            {"security", n.security}, {"secured", n.secured}, {"saved", n.saved},
            {"conName", n.con_name}
        });
        if (n.active && active_wifi.is_null()) {
            auto [ip_addr, gw] = get_iface_ip_and_gw(wifi_iface);
            active_wifi = {
                {"ssid", n.ssid}, {"iface", wifi_iface}, {"ip", ip_addr}, {"gateway", gw},
                {"freq", n.freq}, {"band", n.band}, {"signal", n.signal},
                {"security", n.security}, {"secured", n.secured}, {"conName", n.con_name}
            };
        }
    }

    return {
        {"ok", error.empty()},
        {"message", message},
        {"error", error},
        {"nmcliOk", true},
        {"qrencodeOk", qrencode_ok},
        {"wifiEnabled", wifi_enabled},
        {"flightMode", flight_mode},
        {"wifiIface", wifi_iface},
        {"activeIface", f_active_iface.get()},
        {"activeWifi", std::move(active_wifi)},
        {"networks", std::move(networks_json)},
        {"vpns", std::move(vpns)},
        {"usbTether", std::move(usb_tether)}
    };
}

std::string escape_wifi_qr(std::string_view val) {
    std::string out;
    out.reserve(val.size() + 8);
    for (char c : val) {
        if (c == '\\' || c == ';' || c == ',' || c == ':' || c == '"') out.push_back('\\');
        out.push_back(c);
    }
    return out;
}

std::string clip_err(const CmdResult& r, const std::string& fallback) {
    std::string_view s = trim_sv(r.err.empty() ? std::string_view(r.out) : std::string_view(r.err));
    if (s.empty()) return fallback;
    if (s.size() > 160) s = s.substr(0, 160);
    return std::string(s);
}

json handle_connect_stdin() {
    std::string line;
    std::getline(std::cin, line);
    SecretGuard line_guard{line};

    json data = json::parse(line, nullptr, false);
    if (data.is_discarded() || !data.is_object()) {
        return get_status("", "Invalid connect payload");
    }

    std::string ssid = std::string(trim_sv(data.value("ssid", std::string())));
    std::string password = data.value("password", std::string());
    SecretGuard pw_guard{password};
    std::string security = data.value("security", std::string());
    bool saved = data.value("saved", false);
    std::string con_name = std::string(trim_sv(data.value("conName", ssid)));
    if (con_name.empty()) con_name = ssid;

    if (ssid.empty()) return get_status("", "Empty SSID");

    if (saved && password.empty()) {
        CmdResult r = run_cmd({"nmcli", "--wait", "18", "con", "up", "id", con_name}, 22000);
        if (r.exit_code == 0) return get_status("Connected to " + ssid);
        return get_status("", clip_err(r, "Failed to connect to " + ssid));
    }

    std::string sec_low = to_lower_ascii(security);
    if (password.empty() && (sec_low.find("open") != std::string::npos || security.empty() || security == "--")) {
        CmdResult r = run_cmd({"nmcli", "--wait", "18", "dev", "wifi", "connect", ssid}, 22000);
        if (r.exit_code == 0) return get_status("Connected to " + ssid);
        return get_status("", clip_err(r, "Failed to connect to " + ssid));
    }

    if (password.empty()) return get_status("", "Password required");

    bool created_new = false;
    CmdResult chk = run_cmd({"nmcli", "con", "show", "id", con_name}, 4000);
    if (chk.exit_code != 0) {
        std::string sec_up = to_upper_ascii(security);
        std::string key_mgmt = (sec_up.find("WPA3") != std::string::npos && sec_up.find("WPA2") == std::string::npos)
                                   ? "sae" : "wpa-psk";
        CmdResult add = run_cmd(
            {"nmcli", "con", "add", "type", "wifi", "con-name", con_name, "ssid", ssid, "wifi-sec.key-mgmt", key_mgmt},
            8000);
        if (add.exit_code != 0) return get_status("", clip_err(add, "Failed to create profile"));
        created_new = true;
    }

    const char* rt = std::getenv("XDG_RUNTIME_DIR");
    std::string dir = (rt && *rt) ? std::string(rt) : std::string("/tmp");
    std::string tmpl = dir + "/devx-psk-XXXXXX";
    int fd = ::mkstemp(tmpl.data());
    if (fd < 0) return get_status("", "Cannot create temporary passwd file");
    UnlinkGuard tmp_guard{tmpl};
    ::fchmod(fd, 0600);

    std::string psk_line = "802-11-wireless-security.psk:" + password + "\n";
    SecretGuard psk_guard{psk_line};
    const char* p = psk_line.data();
    size_t left = psk_line.size();
    while (left > 0) {
        ssize_t w = ::write(fd, p, left);
        if (w > 0) { p += w; left -= static_cast<size_t>(w); }
        else if (w < 0 && errno == EINTR) continue;
        else break;
    }
    ::close(fd);

    CmdResult up = run_cmd({"nmcli", "--wait", "22", "con", "up", "id", con_name, "passwd-file", tmpl}, 26000);
    if (up.exit_code == 0) return get_status("Connected to " + ssid);
    if (created_new) run_cmd({"nmcli", "con", "delete", "id", con_name}, 5000);
    return get_status("", clip_err(up, "Failed to connect to " + ssid));
}

json handle_qr_stdin() {
    std::string line;
    std::getline(std::cin, line);
    SecretGuard line_guard{line};

    json data = json::parse(line, nullptr, false);
    if (data.is_discarded() || !data.is_object()) {
        return {{"ok", false}, {"error", "Invalid QR request"}};
    }

    std::string mode = data.value("mode", std::string("active"));
    std::string ssid = std::string(trim_sv(data.value("ssid", std::string())));
    std::string password = data.value("password", std::string());
    SecretGuard pw_guard{password};
    std::string auth = to_upper_ascii(trim_sv(data.value("auth", std::string("WPA"))));
    std::string con_name = std::string(trim_sv(data.value("conName", ssid)));

    if (mode == "active" && !con_name.empty()) {
        CmdResult r = run_cmd(
            {"nmcli", "-s", "-g", "802-11-wireless-security.key-mgmt,802-11-wireless-security.psk",
             "con", "show", "id", con_name}, 5000);
        if (r.exit_code == 0) {
            size_t nl = r.out.find('\n');
            std::string mgmt = to_lower_ascii(trim_sv(nl == std::string::npos ? std::string_view(r.out) : std::string_view(r.out).substr(0, nl)));
            std::string psk;
            if (nl != std::string::npos && nl + 1 < r.out.size()) {
                size_t nl2 = r.out.find('\n', nl + 1);
                psk = r.out.substr(nl + 1, nl2 == std::string::npos ? std::string::npos : nl2 - (nl + 1));
                if (!psk.empty() && psk.back() == '\r') psk.pop_back();
            }
            password = std::move(psk);
            if (mgmt.find("wpa") != std::string::npos || mgmt.find("sae") != std::string::npos) auth = "WPA";
            else if (mgmt.find("wep") != std::string::npos) auth = "WEP";
            else auth = "nopass";
        } else if (password.empty()) {
            return {{"ok", false}, {"error", clip_err(r, "Could not read profile credentials")}};
        }
    }

    if (ssid.empty()) return {{"ok", false}, {"error", "SSID is empty"}};
    if (password.empty() && auth != "nopass") auth = "nopass";
    if (auth != "WPA" && auth != "WEP" && auth != "nopass") auth = "WPA";

    if (!which_exists("qrencode")) {
        return {{"ok", false}, {"error", "qrencode not installed (sudo pacman -S qrencode)"}};
    }

    std::string payload = "WIFI:T:" + auth + ";S:" + escape_wifi_qr(ssid) + ";P:" +
                          (auth != "nopass" ? escape_wifi_qr(password) : std::string()) + ";;";
    SecretGuard payload_guard{payload};

    CmdResult qr = run_cmd({"qrencode", "-t", "ASCII", "-m", "2", "-o", "-"}, 5000, payload);
    if (qr.exit_code != 0) {
        return {{"ok", false}, {"error", clip_err(qr, "qrencode failed")}};
    }

    json matrix = json::array();
    size_t pos = 0;
    while (pos < qr.out.size()) {
        size_t nl = qr.out.find('\n', pos);
        std::string_view ln = (nl == std::string::npos) ? std::string_view(qr.out).substr(pos) : std::string_view(qr.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? qr.out.size() : nl + 1;
        if (!ln.empty() && ln.back() == '\r') ln.remove_suffix(1);
        if (ln.empty()) continue;

        size_t step = (ln.size() % 2 == 0) ? 2 : 1;
        json row = json::array();
        for (size_t i = 0; i < ln.size(); i += step) {
            row.push_back(ln[i] == '#' ? 1 : 0);
        }
        matrix.push_back(std::move(row));
    }

    if (matrix.empty()) return {{"ok", false}, {"error", "Empty QR output"}};

    return {
        {"ok", true},
        {"ssid", ssid},
        {"auth", auth},
        {"hasPassword", !password.empty()},
        {"size", matrix.size()},
        {"matrix", std::move(matrix)}
    };
}

std::string lookup_keepass_hotspot() {
    const char* h = std::getenv("HOME");
    if (!h || !*h) return {};
    fs::path sh = fs::path(h) / ".config" / "quickshell" / "scripts" / "secret_helper";
    if (::access(sh.c_str(), X_OK) != 0) return {};
    CmdResult r = run_cmd({sh.string(), "--get", "devx-network", "hotspot-pass"}, 2000);
    if (r.exit_code != 0) return {};
    std::string val = std::string(trim_sv(r.out));
    if (val.empty() || val.front() == '{') return {};
    return val;
}

json get_vpn_hub_status(const std::string& message = "", const std::string& error = "") {
    bool has_ts = which_exists("tailscale");
    bool has_warp = which_exists("warp-cli");
    bool has_proton = which_exists("protonvpn-cli") || which_exists("protonvpn");
    bool has_mullvad = which_exists("mullvad");
    bool has_nmcli = which_exists("nmcli");

    auto f_ts = std::async(std::launch::async, [has_ts]() -> CmdResult {
        if (!has_ts) return {};
        return run_cmd({"tailscale", "status", "--json"}, 3500);
    });
    auto f_warp = std::async(std::launch::async, [has_warp]() -> CmdResult {
        if (!has_warp) return {};
        return run_cmd({"warp-cli", "status"}, 3000);
    });
    auto f_nm = std::async(std::launch::async, [has_nmcli]() -> CmdResult {
        if (!has_nmcli) return {};
        return run_cmd({"nmcli", "-t", "-f", "NAME,TYPE,STATE,DEVICE", "con", "show"}, 3500);
    });

    CmdResult r_ts = f_ts.get();
    CmdResult r_warp = f_warp.get();
    CmdResult r_nm = f_nm.get();

    // 1. Parse Tailscale status JSON
    json ts_obj = {
        {"installed", has_ts},
        {"connected", false},
        {"state", has_ts ? "Stopped" : "Not installed"},
        {"selfName", ""},
        {"selfIp", ""},
        {"activeExitNode", ""},
        {"peers", json::array()}
    };
    if (has_ts && r_ts.exit_code == 0 && !r_ts.out.empty()) {
        json tj = json::parse(r_ts.out, nullptr, false);
        if (!tj.is_discarded() && tj.is_object()) {
            std::string bstate = tj.value("BackendState", std::string("Stopped"));
            ts_obj["state"] = bstate;
            ts_obj["connected"] = (bstate == "Running");

            if (tj.contains("Self") && tj["Self"].is_object()) {
                const auto& self = tj["Self"];
                ts_obj["selfName"] = self.value("HostName", std::string());
                if (self.contains("TailscaleIPs") && self["TailscaleIPs"].is_array() && !self["TailscaleIPs"].empty() && self["TailscaleIPs"][0].is_string()) {
                    ts_obj["selfIp"] = self["TailscaleIPs"][0].get<std::string>();
                }
            }
            std::string active_exit_id;
            if (tj.contains("ExitNodeStatus") && tj["ExitNodeStatus"].is_object()) {
                active_exit_id = tj["ExitNodeStatus"].value("ID", std::string());
            }

            struct PeerItem {
                std::string id;
                std::string host;
                std::string ip;
                std::string os;
                bool online = false;
                bool exit_opt = false;
                bool exit_act = false;
            };
            std::vector<PeerItem> peers;
            if (tj.contains("Peer") && tj["Peer"].is_object()) {
                for (auto it = tj["Peer"].begin(); it != tj["Peer"].end(); ++it) {
                    const auto& p = it.value();
                    if (!p.is_object()) continue;
                    PeerItem pi;
                    pi.id = p.value("ID", std::string());
                    pi.host = p.value("HostName", std::string());
                    if (pi.host.empty()) pi.host = p.value("DNSName", std::string());
                    pi.os = p.value("OS", std::string());
                    pi.online = p.value("Online", false);
                    pi.exit_opt = p.value("ExitNodeOption", false);
                    pi.exit_act = p.value("ExitNode", false) || (!active_exit_id.empty() && pi.id == active_exit_id);
                    if (p.contains("TailscaleIPs") && p["TailscaleIPs"].is_array() && !p["TailscaleIPs"].empty() && p["TailscaleIPs"][0].is_string()) {
                        pi.ip = p["TailscaleIPs"][0].get<std::string>();
                    }
                    if (pi.exit_act) {
                        ts_obj["activeExitNode"] = !pi.host.empty() ? pi.host : pi.ip;
                    }
                    peers.push_back(std::move(pi));
                }
            }
            std::sort(peers.begin(), peers.end(), [](const PeerItem& a, const PeerItem& b) {
                if (a.exit_act != b.exit_act) return a.exit_act > b.exit_act;
                if (a.exit_opt != b.exit_opt) return a.exit_opt > b.exit_opt;
                if (a.online != b.online) return a.online > b.online;
                return a.host < b.host;
            });
            json pj = json::array();
            for (const auto& pi : peers) {
                pj.push_back({
                    {"id", pi.id},
                    {"hostName", pi.host},
                    {"ip", pi.ip},
                    {"os", pi.os},
                    {"online", pi.online},
                    {"exitNodeOption", pi.exit_opt},
                    {"exitNodeActive", pi.exit_act}
                });
            }
            ts_obj["peers"] = std::move(pj);
        }
    }

    // 2. Parse Cloudflare WARP status
    json warp_obj = {
        {"installed", has_warp},
        {"connected", false},
        {"connecting", false},
        {"statusText", has_warp ? "Disconnected" : "Not installed"}
    };
    if (has_warp) {
        std::string combined = r_warp.out + "\n" + r_warp.err;
        std::string low = to_lower_ascii(combined);
        if (low.find("status update: connected") != std::string::npos ||
            (low.find("connected") != std::string::npos && low.find("disconnected") == std::string::npos && low.find("connecting") == std::string::npos)) {
            warp_obj["connected"] = true;
            warp_obj["statusText"] = "Connected";
        } else if (low.find("connecting") != std::string::npos) {
            warp_obj["connecting"] = true;
            warp_obj["statusText"] = "Connecting…";
        } else if (low.find("unable to connect to the cloudflare warp daemon") != std::string::npos ||
                   (low.find("daemon") != std::string::npos && r_warp.exit_code != 0)) {
            warp_obj["statusText"] = "Daemon stopped (warp-svc)";
        } else {
            warp_obj["statusText"] = "Disconnected";
        }
    }

    // 3. Parse NetworkManager VPN / WireGuard connections
    json nm_vpns = json::array();
    if (has_nmcli && r_nm.exit_code == 0) {
        size_t pos = 0;
        while (pos < r_nm.out.size()) {
            size_t nl = r_nm.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r_nm.out).substr(pos) : std::string_view(r_nm.out).substr(pos, nl - pos);
            pos = (nl == std::string::npos) ? r_nm.out.size() : nl + 1;
            auto p = split_terse(ln);
            if (p.size() < 4) continue;
            const std::string& name = p[0];
            const std::string& ctype = p[1];
            const std::string& state = p[2];
            const std::string& dev = p[3];
            if (ctype != "vpn" && ctype != "wireguard" && ctype != "tun") continue;
            bool act = (state == "activated" || (!dev.empty() && dev != "--"));
            std::string ip_addr = (act && !dev.empty() && dev != "--") ? get_iface_ip_and_gw(dev).first : "";
            nm_vpns.push_back({
                {"name", name},
                {"type", ctype},
                {"active", act},
                {"state", state},
                {"iface", dev == "--" ? "" : dev},
                {"ip", ip_addr}
            });
        }
    }

    return {
        {"ok", error.empty()},
        {"message", message},
        {"error", error},
        {"tools", {
            {"tailscale", has_ts},
            {"warp", has_warp},
            {"proton", has_proton},
            {"mullvad", has_mullvad},
            {"nmcli", has_nmcli}
        }},
        {"tailscale", std::move(ts_obj)},
        {"warp", std::move(warp_obj)},
        {"nmVpns", std::move(nm_vpns)}
    };
}

json handle_vpn_tailscale(const std::string& action, const std::string& node) {
    if (!which_exists("tailscale")) {
        return get_vpn_hub_status("", "tailscale CLI not installed");
    }
    CmdResult r;
    std::string ok_msg;
    if (action == "up") {
        r = run_cmd({"tailscale", "up"}, 12000);
        ok_msg = "Tailscale connected";
    } else if (action == "down") {
        r = run_cmd({"tailscale", "down"}, 8000);
        ok_msg = "Tailscale disconnected";
    } else if (action == "exit-node") {
        if (node.empty() || node == "none" || node == "off") {
            r = run_cmd({"tailscale", "set", "--exit-node="}, 8000);
            ok_msg = "Exit node cleared";
        } else {
            if (node[0] == '-') return get_vpn_hub_status("", "Invalid exit node");
            r = run_cmd({"tailscale", "set", "--exit-node=" + node}, 8000);
            ok_msg = "Exit node: " + node;
        }
    } else {
        return get_vpn_hub_status("", "Unknown Tailscale action");
    }
    return get_vpn_hub_status(
        r.exit_code == 0 ? ok_msg : "",
        r.exit_code != 0 ? clip_err(r, "Tailscale command failed (try: sudo tailscale set --operator=$USER)") : ""
    );
}

json handle_vpn_warp(const std::string& action) {
    if (!which_exists("warp-cli")) {
        return get_vpn_hub_status("", "warp-cli not installed");
    }
    CmdResult r;
    std::string ok_msg;
    if (action == "connect") {
        r = run_cmd({"warp-cli", "connect"}, 10000);
        ok_msg = "Cloudflare WARP connecting…";
    } else if (action == "disconnect") {
        r = run_cmd({"warp-cli", "disconnect"}, 8000);
        ok_msg = "Cloudflare WARP disconnected";
    } else {
        return get_vpn_hub_status("", "Unknown WARP action");
    }
    return get_vpn_hub_status(
        r.exit_code == 0 ? ok_msg : "",
        r.exit_code != 0 ? clip_err(r, "WARP command failed (check warp-svc)") : ""
    );
}

json handle_vpn_panic_kill() {
    json stopped = json::array();
    bool dns_flushed = false;

    if (which_exists("warp-cli")) {
        CmdResult r = run_cmd({"warp-cli", "disconnect"}, 6000);
        if (r.exit_code == 0) stopped.push_back("Cloudflare WARP");
    }
    if (which_exists("tailscale")) {
        run_cmd({"tailscale", "set", "--exit-node="}, 3000);
        CmdResult r = run_cmd({"tailscale", "down"}, 6000);
        if (r.exit_code == 0) stopped.push_back("Tailscale");
    }
    if (which_exists("nmcli")) {
        CmdResult act = run_cmd({"nmcli", "-t", "-f", "NAME,TYPE", "con", "show", "--active"}, 3500);
        if (act.exit_code == 0) {
            size_t pos = 0;
            while (pos < act.out.size()) {
                size_t nl = act.out.find('\n', pos);
                std::string_view ln = (nl == std::string::npos) ? std::string_view(act.out).substr(pos) : std::string_view(act.out).substr(pos, nl - pos);
                pos = (nl == std::string::npos) ? act.out.size() : nl + 1;
                auto p = split_terse(ln);
                if (p.size() < 2) continue;
                if (p[1] == "vpn" || p[1] == "wireguard" || p[1] == "tun") {
                    CmdResult dr = run_cmd({"nmcli", "con", "down", "id", p[0]}, 6000);
                    if (dr.exit_code == 0) stopped.push_back("NM: " + p[0]);
                }
            }
        }
    }
    if (which_exists("protonvpn-cli")) {
        CmdResult r = run_cmd({"protonvpn-cli", "disconnect"}, 6000);
        if (r.exit_code == 0) stopped.push_back("Proton VPN");
    } else if (which_exists("protonvpn")) {
        CmdResult r = run_cmd({"protonvpn", "d"}, 6000);
        if (r.exit_code == 0) stopped.push_back("Proton VPN");
    }
    if (which_exists("mullvad")) {
        CmdResult r = run_cmd({"mullvad", "disconnect"}, 6000);
        if (r.exit_code == 0) stopped.push_back("Mullvad");
    }
    if (which_exists("resolvectl")) {
        CmdResult r = run_cmd({"resolvectl", "flush-caches"}, 3000);
        dns_flushed = (r.exit_code == 0);
    }

    std::string summary;
    if (!stopped.empty()) {
        summary = "PANIC KILL: stopped " + std::to_string(stopped.size()) + " VPN(s)";
        if (dns_flushed) summary += " · DNS flushed";
    } else {
        summary = dns_flushed ? "PANIC KILL: no active VPNs · DNS flushed" : "PANIC KILL: all VPNs stopped";
    }

    json res = get_vpn_hub_status(summary, "");
    res["panic"] = true;
    res["stopped"] = std::move(stopped);
    res["dnsFlushed"] = dns_flushed;
    return res;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string_view cmd = (argc >= 2) ? argv[1] : "status";

    if (cmd == "status") {
        std::cout << get_status().dump() << '\n';
        return 0;
    }
    if (cmd == "rescan") {
        run_cmd({"nmcli", "dev", "wifi", "rescan"}, 10000);
        std::cout << get_status("Scan complete").dump() << '\n';
        return 0;
    }
    if (cmd == "radio" && argc >= 3) {
        std::string_view act = argv[2];
        CmdResult r;
        std::string ok_msg;
        if (act == "wifi_on") { r = run_cmd({"nmcli", "radio", "wifi", "on"}, 6000); ok_msg = "Wi-Fi enabled"; }
        else if (act == "wifi_off") { r = run_cmd({"nmcli", "radio", "wifi", "off"}, 6000); ok_msg = "Wi-Fi disabled"; }
        else if (act == "flight_on") { r = run_cmd({"nmcli", "radio", "all", "off"}, 6000); ok_msg = "Flight mode ON"; }
        else if (act == "flight_off") { r = run_cmd({"nmcli", "radio", "all", "on"}, 6000); ok_msg = "Flight mode OFF"; }
        else {
            std::cout << get_status("", "Unknown radio action").dump() << '\n';
            return 0;
        }
        std::cout << get_status(r.exit_code == 0 ? ok_msg : "", r.exit_code != 0 ? clip_err(r, "Radio failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "connect-stdin") {
        std::cout << handle_connect_stdin().dump() << '\n';
        return 0;
    }
    if (cmd == "disconnect" && argc >= 3) {
        std::string target = argv[2];
        CmdResult r = run_cmd({"nmcli", "con", "down", "id", target}, 10000);
        if (r.exit_code != 0) r = run_cmd({"nmcli", "dev", "disconnect", target}, 10000);
        std::cout << get_status(r.exit_code == 0 ? "Disconnected" : "", r.exit_code != 0 ? clip_err(r, "Disconnect failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "reconnect" && argc >= 3) {
        std::string target = argv[2];
        run_cmd({"nmcli", "con", "down", "id", target}, 8000);
        CmdResult r = run_cmd({"nmcli", "--wait", "15", "con", "up", "id", target}, 20000);
        std::cout << get_status(r.exit_code == 0 ? "Reconnected" : "", r.exit_code != 0 ? clip_err(r, "Reconnect failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "forget" && argc >= 3) {
        std::string target = argv[2];
        CmdResult r = run_cmd({"nmcli", "con", "delete", "id", target}, 8000);
        std::cout << get_status(r.exit_code == 0 ? ("Forgot " + target) : "", r.exit_code != 0 ? clip_err(r, "Forget failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "vpn-toggle" && argc >= 4) {
        std::string name = argv[2];
        std::string act = argv[3];
        CmdResult r = run_cmd({"nmcli", "--wait", "15", "con", act == "up" ? "up" : "down", "id", name}, 20000);
        std::cout << get_status(r.exit_code == 0 ? ("VPN " + name + ": " + to_upper_ascii(act)) : "",
                                r.exit_code != 0 ? clip_err(r, "VPN toggle failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "usb-toggle" && argc >= 4) {
        std::string iface = argv[2];
        std::string act = argv[3];
        CmdResult r = (act == "up")
                          ? run_cmd({"nmcli", "--wait", "12", "dev", "connect", iface}, 16000)
                          : run_cmd({"nmcli", "dev", "disconnect", iface}, 10000);
        std::cout << get_status(r.exit_code == 0 ? ("USB " + iface + ": " + to_upper_ascii(act)) : "",
                                r.exit_code != 0 ? clip_err(r, "USB toggle failed") : "").dump() << '\n';
        return 0;
    }
    if (cmd == "qr-stdin") {
        std::cout << handle_qr_stdin().dump() << '\n';
        return 0;
    }
    if (cmd == "--vpn-status") {
        std::cout << get_vpn_hub_status().dump() << '\n';
        return 0;
    }
    if (cmd == "--vpn-tailscale" && argc >= 3) {
        std::string node = (argc >= 4) ? std::string(argv[3]) : std::string();
        std::cout << handle_vpn_tailscale(argv[2], node).dump() << '\n';
        return 0;
    }
    if (cmd == "--vpn-warp" && argc >= 3) {
        std::cout << handle_vpn_warp(argv[2]).dump() << '\n';
        return 0;
    }
    if (cmd == "--vpn-panic-kill") {
        std::cout << handle_vpn_panic_kill().dump() << '\n';
        return 0;
    }
    if (cmd == "--hotspot-pass") {
        std::string pw = lookup_keepass_hotspot();
        SecretGuard g{pw};
        if (!pw.empty()) {
            std::cout << json({{"ok", true}, {"password", pw}}).dump() << '\n';
        } else {
            std::cout << json({{"ok", false}, {"err", "unlock_keepassxc"}}).dump() << '\n';
        }
        return 0;
    }

    std::cout << json({{"ok", false}, {"error", std::string("Unknown command: ") + std::string(cmd)}}).dump() << '\n';
    return 1;
}
