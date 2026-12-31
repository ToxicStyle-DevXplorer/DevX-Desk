// DevX-Desk — Native C++20 Dashboard / Telemetry Daemon & CLI Helper
// Replaces shell/awk/ps/df/ip pipelines with zero-spawn --daemon mode,
// cached /sys paths, POSIX pread/open, /proc/<pid>/statm partial_sort top-3,
// statvfs, getifaddrs, and direct sysfs/execvp control commands.
#include <algorithm>
#include <arpa/inet.h>
#include <cerrno>
#include <charconv>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <filesystem>
#include <ifaddrs.h>
#include <iostream>
#include <net/if.h>
#include <netinet/in.h>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/resource.h>
#include <sys/statvfs.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

inline bool read_file_into(const char* path, std::string& out, size_t max_bytes = 65536) {
    out.clear();
    int fd = ::open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;
    char tmp[8192];
    while (out.size() < max_bytes) {
        size_t want = std::min(sizeof(tmp), max_bytes - out.size());
        ssize_t n = ::read(fd, tmp, want);
        if (n > 0) {
            out.append(tmp, static_cast<size_t>(n));
        } else if (n < 0 && errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
    ::close(fd);
    return !out.empty();
}

inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\r' || sv.front() == '\n'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\r' || sv.back() == '\n'))
        sv.remove_suffix(1);
    return sv;
}

inline bool parse_i64(std::string_view sv, int64_t& val) {
    sv = trim_sv(sv);
    if (sv.empty()) return false;
    auto res = std::from_chars(sv.data(), sv.data() + sv.size(), val);
    return res.ec == std::errc{};
}

inline bool parse_u64(std::string_view sv, uint64_t& val) {
    sv = trim_sv(sv);
    if (sv.empty()) return false;
    auto res = std::from_chars(sv.data(), sv.data() + sv.size(), val);
    return res.ec == std::errc{};
}

inline bool parse_double_fast(std::string_view sv, double& val) {
    sv = trim_sv(sv);
    if (sv.empty()) return false;
    char buf[64];
    size_t n = std::min(sv.size(), sizeof(buf) - 1);
    std::memcpy(buf, sv.data(), n);
    buf[n] = '\0';
    char* endp = nullptr;
    val = std::strtod(buf, &endp);
    return endp != buf;
}

inline int64_t read_i64_file(const std::string& path, std::string& buf, int64_t fallback = -1) {
    if (path.empty() || !read_file_into(path.c_str(), buf, 128)) return fallback;
    int64_t v = fallback;
    return parse_i64(buf, v) ? v : fallback;
}

inline std::string read_str_file(const std::string& path, std::string& buf, const std::string& fallback = "") {
    if (path.empty() || !read_file_into(path.c_str(), buf, 256)) return fallback;
    auto sv = trim_sv(buf);
    return sv.empty() ? fallback : std::string(sv);
}

inline std::string fmt_fixed1(double v) {
    char b[48];
    std::snprintf(b, sizeof(b), "%.1f", v);
    return std::string(b);
}

inline std::string fmt_fixed2(double v) {
    char b[48];
    std::snprintf(b, sizeof(b), "%.2f", v);
    return std::string(b);
}

inline std::string format_rate(double bytes_per_sec) {
    if (bytes_per_sec >= 1048576.0) return fmt_fixed1(bytes_per_sec / 1048576.0) + "M/s";
    return std::to_string(static_cast<int64_t>(std::llround(bytes_per_sec / 1024.0))) + "K/s";
}

inline std::string format_bytes_compact(uint64_t b) {
    if (b >= 1073741824ULL) return fmt_fixed1(static_cast<double>(b) / 1073741824.0) + "G";
    return std::to_string(static_cast<uint64_t>(std::llround(static_cast<double>(b) / 1048576.0))) + "M";
}

inline std::string format_space_human(uint64_t b) {
    if (b >= 1099511627776ULL) return fmt_fixed1(static_cast<double>(b) / 1099511627776.0) + "T";
    if (b >= 1073741824ULL) {
        double gb = static_cast<double>(b) / 1073741824.0;
        if (gb >= 100.0) return std::to_string(static_cast<int64_t>(std::llround(gb))) + "G";
        return fmt_fixed1(gb) + "G";
    }
    return std::to_string(static_cast<uint64_t>(std::llround(static_cast<double>(b) / 1048576.0))) + "M";
}

std::string find_in_path(const char* bin) {
    if (!bin || !*bin) return {};
    if (std::strchr(bin, '/')) return (::access(bin, X_OK) == 0) ? std::string(bin) : std::string{};
    const char* penv = std::getenv("PATH");
    if (!penv) return {};
    std::string_view pv(penv);
    while (!pv.empty()) {
        size_t pos = pv.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? pv : pv.substr(0, pos);
        std::string cand = dir.empty() ? std::string("./") + bin : std::string(dir) + "/" + bin;
        if (::access(cand.c_str(), X_OK) == 0) return cand;
        if (pos == std::string_view::npos) break;
        pv.remove_prefix(pos + 1);
    }
    return {};
}

struct CmdResult {
    int code = -1;
    bool timed_out = false;
    std::string out;
};

CmdResult run_cmd_exec(const std::vector<std::string>& args, int timeout_ms = 1200) {
    CmdResult res;
    if (args.empty()) return res;
    int pfd[2] = {-1, -1};
    if (::pipe2(pfd, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pfd[0]);
        ::close(pfd[1]);
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            ::close(devnull);
        }
        ::dup2(pfd[1], STDOUT_FILENO);
        ::close(pfd[0]);
        ::close(pfd[1]);
        ::setenv("LC_ALL", "C", 1);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pfd[1]);
    ::fcntl(pfd[0], F_SETFL, O_NONBLOCK);
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char rbuf[4096];

    while (pfd[0] >= 0) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) {
            res.timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        struct pollfd pf { pfd[0], POLLIN, 0 };
        int pr = ::poll(&pf, 1, std::min(rem, 150));
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) continue;
        ssize_t n = ::read(pfd[0], rbuf, sizeof(rbuf));
        if (n > 0) {
            res.out.append(rbuf, static_cast<size_t>(n));
            if (res.out.size() > 65536) break;
        } else if (n == 0 || (errno != EAGAIN && errno != EINTR)) {
            ::close(pfd[0]);
            pfd[0] = -1;
        }
    }
    if (pfd[0] >= 0) ::close(pfd[0]);
    int st = 0;
    ::waitpid(pid, &st, 0);
    if (!res.timed_out && WIFEXITED(st)) res.code = WEXITSTATUS(st);
    return res;
}

// Match whole block devices in /proc/diskstats (exclude partitions like nvme0n1p1, sda1, mmcblk0p1)
bool is_whole_disk_dev(std::string_view dev) {
    if (dev.starts_with("nvme")) {
        // nvme[0-9]+n[0-9]+ (must NOT contain 'p' after 'n')
        size_t i = 4;
        if (i >= dev.size() || !std::isdigit(static_cast<unsigned char>(dev[i]))) return false;
        while (i < dev.size() && std::isdigit(static_cast<unsigned char>(dev[i]))) ++i;
        if (i >= dev.size() || dev[i] != 'n') return false;
        ++i;
        if (i >= dev.size() || !std::isdigit(static_cast<unsigned char>(dev[i]))) return false;
        while (i < dev.size() && std::isdigit(static_cast<unsigned char>(dev[i]))) ++i;
        return i == dev.size();
    }
    if ((dev.starts_with("sd") || dev.starts_with("vd")) && dev.size() >= 3) {
        for (size_t i = 2; i < dev.size(); ++i) {
            if (dev[i] < 'a' || dev[i] > 'z') return false;
        }
        return true;
    }
    if (dev.starts_with("mmcblk") && dev.size() >= 7) {
        for (size_t i = 6; i < dev.size(); ++i) {
            if (!std::isdigit(static_cast<unsigned char>(dev[i]))) return false;
        }
        return true;
    }
    return false;
}

int parse_active_dpm_mhz(const std::string& path, std::string& buf) {
    if (path.empty() || !read_file_into(path.c_str(), buf, 2048)) return 0;
    size_t pos = 0;
    while (pos < buf.size()) {
        size_t nl = buf.find('\n', pos);
        if (nl == std::string::npos) nl = buf.size();
        std::string_view line(buf.data() + pos, nl - pos);
        if (line.find('*') != std::string_view::npos) {
            size_t col = line.find(':');
            if (col != std::string_view::npos) {
                std::string_view rest = trim_sv(line.substr(col + 1));
                int64_t mhz = 0;
                if (parse_i64(rest, mhz) && mhz > 0) return static_cast<int>(mhz);
            }
        }
        pos = nl + 1;
    }
    return 0;
}

struct ProcMemEntry {
    uint64_t rss_kb = 0;
    std::string name;
};

struct TelemetryCollector {
    std::string buf;
    std::string small_buf;

    // Cached static /sys & /proc paths
    std::string kernel_short = "linux";
    std::string cpu_model_short = "CPU";
    int n_cpus = 1;
    long clk_tck = 100;
    uint64_t page_size_kb = 4;
    uint64_t mem_total_kb = 1;
    std::string amdgpu_temp_path;
    std::string amdgpu_power_path;
    std::string nvme_temp_path;
    std::vector<std::string> fan_paths;
    std::string drm_card_dir;
    std::string bat_dir;
    std::vector<std::string> cpufreq_paths;

    // Delta tracking state (kept across --daemon ticks)
    std::vector<uint64_t> prev_core_total;
    std::vector<uint64_t> prev_core_idle;
    std::vector<double> core_peaks;

    bool has_prev_disk = false;
    uint64_t prev_disk_read = 0;
    uint64_t prev_disk_write = 0;
    std::chrono::steady_clock::time_point last_disk_ts{};

    bool has_prev_net = false;
    uint64_t prev_net_rx = 0;
    uint64_t prev_net_tx = 0;
    std::chrono::steady_clock::time_point last_net_ts{};

    std::string last_disk_read_rate = "0.0M/s";
    std::string last_disk_write_rate = "0.0M/s";
    std::string last_net_rx_rate = "0K/s";
    std::string last_net_tx_rate = "0K/s";

    // Per-process delta state for Cavern Bestiary
    std::unordered_map<int, uint64_t> prev_proc_jiffies;
    uint64_t prev_proc_total_cpu = 0;

    TelemetryCollector() {
        buf.reserve(32768);
        small_buf.reserve(1024);
        long ps = ::sysconf(_SC_PAGESIZE);
        if (ps > 0) page_size_kb = static_cast<uint64_t>(ps) / 1024ULL;
        long ct = ::sysconf(_SC_CLK_TCK);
        if (ct > 0) clk_tck = ct;
        long nc = ::sysconf(_SC_NPROCESSORS_ONLN);
        if (nc > 0) n_cpus = static_cast<int>(nc);
        discover_static_paths();
        discover_cpu_model();
    }

    void discover_cpu_model() {
        std::string info;
        if (read_file_into("/proc/cpuinfo", info, 16384)) {
            size_t pos = info.find("model name");
            if (pos != std::string::npos) {
                size_t col = info.find(':', pos);
                size_t nl = info.find('\n', pos);
                if (col != std::string::npos && nl != std::string::npos && nl > col) {
                    std::string raw(trim_sv(std::string_view(info.data() + col + 1, nl - col - 1)));
                    // Shorten cleanly (e.g. "AMD Ryzen 7 7840HS..." -> "RYZEN 7")
                    std::string up;
                    up.reserve(raw.size());
                    for (char c : raw) up.push_back(static_cast<char>(std::toupper(static_cast<unsigned char>(c))));
                    size_t ry = up.find("RYZEN ");
                    size_t co = up.find("CORE(TM) ");
                    if (ry != std::string::npos) {
                        cpu_model_short = up.substr(ry, std::min<size_t>(7, up.size() - ry));
                    } else if (co != std::string::npos) {
                        size_t st = co + 9;
                        size_t sp = up.find(' ', st);
                        cpu_model_short = "CORE " + up.substr(st, sp == std::string::npos ? 8 : std::min<size_t>(8, sp - st));
                    } else {
                        size_t sp = up.find(' ');
                        cpu_model_short = up.substr(0, sp == std::string::npos ? std::min<size_t>(12, up.size()) : std::min<size_t>(12, sp));
                    }
                }
            }
        }
        std::string mem;
        if (read_file_into("/proc/meminfo", mem, 4096)) {
            size_t p = mem.find("MemTotal:");
            if (p != std::string::npos) {
                size_t q = p + 9;
                while (q < mem.size() && (mem[q] == ' ' || mem[q] == '\t')) ++q;
                uint64_t kb = 0;
                if (parse_u64(std::string_view(mem.data() + q, std::min<size_t>(16, mem.size() - q)), kb) && kb > 0) {
                    mem_total_kb = kb;
                }
            }
        }
    }

    static std::string fmt_proc_uptime(int64_t sec) {
        if (sec < 0) sec = 0;
        int64_t d = sec / 86400;
        int64_t h = (sec % 86400) / 3600;
        int64_t m = (sec % 3600) / 60;
        int64_t s = sec % 60;
        char b[32];
        if (d > 0) std::snprintf(b, sizeof(b), "%lldd %02lldh", (long long)d, (long long)h);
        else if (h > 0) std::snprintf(b, sizeof(b), "%02lldh %02lldm", (long long)h, (long long)m);
        else std::snprintf(b, sizeof(b), "%02lldm %02llds", (long long)m, (long long)s);
        return std::string(b);
    }

    void reset_deltas() {
        has_prev_disk = false;
        has_prev_net = false;
        prev_proc_jiffies.clear();
        prev_proc_total_cpu = 0;
    }

    void discover_static_paths() {
        // Kernel short name
        std::string k = read_str_file("/proc/sys/kernel/osrelease", small_buf, "--");
        if (k.find("cachyos") != std::string::npos) kernel_short = "cachyos";
        else if (k.find("zen") != std::string::npos) kernel_short = "zen";
        else {
            size_t dash = k.find('-');
            kernel_short = (dash != std::string::npos) ? k.substr(0, dash) : k;
        }

        std::error_code ec;
        // Scan hwmon once
        if (fs::is_directory("/sys/class/hwmon", ec)) {
            for (const auto& entry : fs::directory_iterator("/sys/class/hwmon", ec)) {
                std::string p = entry.path().string();
                std::string nm = read_str_file(p + "/name", small_buf);
                if (nm == "amdgpu") {
                    if (amdgpu_temp_path.empty() && ::access((p + "/temp1_input").c_str(), R_OK) == 0)
                        amdgpu_temp_path = p + "/temp1_input";
                    if (amdgpu_power_path.empty() && ::access((p + "/power1_average").c_str(), R_OK) == 0)
                        amdgpu_power_path = p + "/power1_average";
                } else if (nm == "nvme") {
                    if (nvme_temp_path.empty() && ::access((p + "/temp1_input").c_str(), R_OK) == 0)
                        nvme_temp_path = p + "/temp1_input";
                }
                for (int fi = 1; fi <= 4; ++fi) {
                    std::string fp = p + "/fan" + std::to_string(fi) + "_input";
                    if (::access(fp.c_str(), R_OK) == 0) fan_paths.push_back(fp);
                }
            }
        }

        // Scan DRM GPU card once
        if (fs::is_directory("/sys/class/drm", ec)) {
            for (const auto& entry : fs::directory_iterator("/sys/class/drm", ec)) {
                std::string fname = entry.path().filename().string();
                if (!fname.starts_with("card") || fname.find('-') != std::string::npos) continue;
                std::string dev = entry.path().string() + "/device";
                if (::access((dev + "/gpu_busy_percent").c_str(), R_OK) == 0) {
                    drm_card_dir = dev;
                    break;
                }
            }
        }

        // Scan Battery once
        if (fs::is_directory("/sys/class/power_supply", ec)) {
            for (const auto& entry : fs::directory_iterator("/sys/class/power_supply", ec)) {
                std::string fname = entry.path().filename().string();
                if (!fname.starts_with("BAT")) continue;
                std::string p = entry.path().string();
                if (::access((p + "/capacity").c_str(), R_OK) == 0) {
                    bat_dir = p;
                    break;
                }
            }
        }

        // Scan CPU cpufreq scaling_cur_freq paths once
        if (fs::is_directory("/sys/devices/system/cpu", ec)) {
            for (const auto& entry : fs::directory_iterator("/sys/devices/system/cpu", ec)) {
                std::string fname = entry.path().filename().string();
                if (fname.size() < 4 || !fname.starts_with("cpu") || !std::isdigit(static_cast<unsigned char>(fname[3])))
                    continue;
                std::string fp = entry.path().string() + "/cpufreq/scaling_cur_freq";
                if (::access(fp.c_str(), R_OK) == 0) cpufreq_paths.push_back(fp);
            }
        }
    }

    json collect_fast() {
        auto now_tp = std::chrono::steady_clock::now();
        json out;
        out["type"] = "fast";

        // 1. Per-core CPU from /proc/stat
        std::vector<uint64_t> cur_tot, cur_idl;
        cur_tot.reserve(32);
        cur_idl.reserve(32);
        if (read_file_into("/proc/stat", buf, 32768)) {
            size_t pos = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                std::string_view line(buf.data() + pos, nl - pos);
                if (line.size() >= 5 && line.starts_with("cpu") && std::isdigit(static_cast<unsigned char>(line[3]))) {
                    // Skip label
                    size_t sp = line.find(' ');
                    if (sp != std::string_view::npos) {
                        uint64_t total = 0, idle = 0;
                        int col = 0;
                        size_t p = sp;
                        while (p < line.size() && col < 8) {
                            while (p < line.size() && line[p] == ' ') ++p;
                            size_t e = p;
                            while (e < line.size() && line[e] != ' ') ++e;
                            if (e > p) {
                                uint64_t v = 0;
                                parse_u64(line.substr(p, e - p), v);
                                total += v;
                                if (col == 3 || col == 4) idle += v; // idle + iowait
                                ++col;
                            }
                            p = e;
                        }
                        cur_tot.push_back(total);
                        cur_idl.push_back(idle);
                    }
                } else if (!cur_tot.empty() && !line.starts_with("cpu")) {
                    break;
                }
                pos = nl + 1;
            }
        }

        size_t ncores = cur_tot.size();
        json loads_j = json::array();
        json peaks_j = json::array();
        if (core_peaks.size() != ncores) core_peaks.assign(ncores, 0.06);
        for (size_t i = 0; i < ncores; ++i) {
            double load = 0.08;
            if (prev_core_total.size() > i) {
                uint64_t dt = (cur_tot[i] >= prev_core_total[i]) ? (cur_tot[i] - prev_core_total[i]) : 0;
                uint64_t di = (cur_idl[i] >= prev_core_idle[i]) ? (cur_idl[i] - prev_core_idle[i]) : 0;
                load = (dt > 0) ? std::clamp(static_cast<double>(dt > di ? dt - di : 0) / static_cast<double>(dt), 0.0, 1.0) : 0.05;
            }
            core_peaks[i] = std::max(load, std::max(0.06, core_peaks[i] - 0.05));
            loads_j.push_back(std::round(load * 1000.0) / 1000.0);
            peaks_j.push_back(std::round(core_peaks[i] * 1000.0) / 1000.0);
        }
        prev_core_total = std::move(cur_tot);
        prev_core_idle = std::move(cur_idl);
        out["coreLoads"] = std::move(loads_j);
        out["corePeaks"] = std::move(peaks_j);

        // 2. CPU frequency (cpufreq scaling_cur_freq in kHz, fallback /proc/cpuinfo)
        double freq_sum_mhz = 0.0;
        int freq_cnt = 0;
        for (const auto& fp : cpufreq_paths) {
            int64_t khz = read_i64_file(fp, small_buf, -1);
            if (khz > 0) {
                freq_sum_mhz += static_cast<double>(khz) / 1000.0;
                ++freq_cnt;
            }
        }
        if (freq_cnt == 0 && read_file_into("/proc/cpuinfo", buf, 65536)) {
            size_t pos = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                std::string_view line(buf.data() + pos, nl - pos);
                if (line.starts_with("cpu MHz")) {
                    size_t col = line.find(':');
                    double mhz = 0;
                    if (col != std::string_view::npos && parse_double_fast(line.substr(col + 1), mhz)) {
                        freq_sum_mhz += mhz;
                        ++freq_cnt;
                    }
                }
                pos = nl + 1;
            }
        }
        out["cpuFreqGhz"] = (freq_cnt > 0) ? (fmt_fixed2(freq_sum_mhz / freq_cnt / 1000.0) + " GHz") : "-- GHz";

        // 3. MemTotal & Swap from /proc/meminfo (early exit once all 3 found)
        uint64_t mem_total_kb = 0, swap_total_kb = 0, swap_free_kb = 0;
        bool got_mt = false, got_st = false, got_sf = false;
        if (read_file_into("/proc/meminfo", buf, 4096)) {
            size_t pos = 0;
            while (pos < buf.size() && !(got_mt && got_st && got_sf)) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                std::string_view line(buf.data() + pos, nl - pos);
                auto extract_kb = [&](std::string_view key, uint64_t& dst, bool& flag) {
                    if (line.starts_with(key)) {
                        std::string_view rest = trim_sv(line.substr(key.size()));
                        size_t sp = rest.find(' ');
                        if (sp != std::string_view::npos) rest = rest.substr(0, sp);
                        parse_u64(rest, dst);
                        flag = true;
                    }
                };
                extract_kb("MemTotal:", mem_total_kb, got_mt);
                extract_kb("SwapTotal:", swap_total_kb, got_st);
                extract_kb("SwapFree:", swap_free_kb, got_sf);
                pos = nl + 1;
            }
        }
        uint64_t swap_used_kb = (swap_total_kb >= swap_free_kb) ? (swap_total_kb - swap_free_kb) : 0;
        out["zramText"] = fmt_fixed1(static_cast<double>(swap_used_kb) / 1048576.0) + "G";

        // 4. Disk I/O from /proc/diskstats
        uint64_t r_sec = 0, w_sec = 0;
        if (read_file_into("/proc/diskstats", buf, 32768)) {
            size_t pos = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                std::string_view line = trim_sv(std::string_view(buf.data() + pos, nl - pos));
                // Fields: major minor name rd_ios rd_merges rd_sectors rd_ticks wr_ios wr_merges wr_sectors ...
                int f = 0;
                size_t p = 0;
                std::string_view dev;
                uint64_t rs = 0, ws = 0;
                while (p < line.size() && f <= 9) {
                    while (p < line.size() && line[p] == ' ') ++p;
                    size_t e = p;
                    while (e < line.size() && line[e] != ' ') ++e;
                    if (e > p) {
                        std::string_view tok = line.substr(p, e - p);
                        if (f == 2) {
                            dev = tok;
                            if (!is_whole_disk_dev(dev)) break;
                        } else if (f == 5) parse_u64(tok, rs);
                        else if (f == 9) parse_u64(tok, ws);
                        ++f;
                    }
                    p = e;
                }
                if (f > 9) { r_sec += rs; w_sec += ws; }
                pos = nl + 1;
            }
        }
        if (has_prev_disk) {
            double dt = std::max(0.25, std::chrono::duration<double>(now_tp - last_disk_ts).count());
            double dr = (r_sec >= prev_disk_read) ? static_cast<double>(r_sec - prev_disk_read) * 512.0 / (dt * 1048576.0) : 0.0;
            double dw = (w_sec >= prev_disk_write) ? static_cast<double>(w_sec - prev_disk_write) * 512.0 / (dt * 1048576.0) : 0.0;
            last_disk_read_rate = fmt_fixed1(dr) + "M/s";
            last_disk_write_rate = fmt_fixed1(dw) + "M/s";
        }
        prev_disk_read = r_sec;
        prev_disk_write = w_sec;
        last_disk_ts = now_tp;
        has_prev_disk = true;
        out["diskReadRate"] = last_disk_read_rate;
        out["diskWriteRate"] = last_disk_write_rate;

        // 5. Net RX/TX from /proc/net/dev
        uint64_t rx_b = 0, tx_b = 0;
        if (read_file_into("/proc/net/dev", buf, 16384)) {
            size_t pos = 0;
            int lno = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                if (++lno > 2) {
                    std::string_view line = trim_sv(std::string_view(buf.data() + pos, nl - pos));
                    size_t col = line.find(':');
                    if (col != std::string_view::npos) {
                        std::string_view ifn = trim_sv(line.substr(0, col));
                        if (ifn != "lo") {
                            std::string_view rest = line.substr(col + 1);
                            size_t p = 0;
                            int f = 0;
                            uint64_t r = 0, t = 0;
                            while (p < rest.size() && f <= 8) {
                                while (p < rest.size() && rest[p] == ' ') ++p;
                                size_t e = p;
                                while (e < rest.size() && rest[e] != ' ') ++e;
                                if (e > p) {
                                    if (f == 0) parse_u64(rest.substr(p, e - p), r);
                                    else if (f == 8) parse_u64(rest.substr(p, e - p), t);
                                    ++f;
                                }
                                p = e;
                            }
                            rx_b += r;
                            tx_b += t;
                        }
                    }
                }
                pos = nl + 1;
            }
        }
        double rx_kbs = -1.0, tx_kbs = -1.0;
        if (has_prev_net) {
            double dt = std::max(0.25, std::chrono::duration<double>(now_tp - last_net_ts).count());
            double rx_spd = (rx_b >= prev_net_rx) ? static_cast<double>(rx_b - prev_net_rx) / dt : 0.0;
            double tx_spd = (tx_b >= prev_net_tx) ? static_cast<double>(tx_b - prev_net_tx) / dt : 0.0;
            last_net_rx_rate = format_rate(rx_spd);
            last_net_tx_rate = format_rate(tx_spd);
            rx_kbs = std::round((rx_spd / 1024.0) * 100.0) / 100.0;
            tx_kbs = std::round((tx_spd / 1024.0) * 100.0) / 100.0;
        }
        prev_net_rx = rx_b;
        prev_net_tx = tx_b;
        last_net_ts = now_tp;
        has_prev_net = true;
        out["netRxRate"] = last_net_rx_rate;
        out["netTxRate"] = last_net_tx_rate;
        out["netRxKbs"] = rx_kbs;
        out["netTxKbs"] = tx_kbs;
        out["netRxTotal"] = format_bytes_compact(rx_b);
        out["netTxTotal"] = format_bytes_compact(tx_b);

        // 6. System: loadavg, procs, governor, uptime, zram0/mm_stat
        std::string load_avg = "0.00 0.00 0.00", procs_cnt = "--";
        if (read_file_into("/proc/loadavg", small_buf, 256)) {
            std::string_view sv = trim_sv(small_buf);
            std::vector<std::string_view> toks;
            size_t p = 0;
            while (p < sv.size() && toks.size() < 4) {
                while (p < sv.size() && sv[p] == ' ') ++p;
                size_t e = p;
                while (e < sv.size() && sv[e] != ' ') ++e;
                if (e > p) toks.push_back(sv.substr(p, e - p));
                p = e;
            }
            if (toks.size() >= 3) load_avg = std::string(toks[0]) + " " + std::string(toks[1]) + " " + std::string(toks[2]);
            if (toks.size() >= 4) {
                size_t sl = toks[3].find('/');
                if (sl != std::string_view::npos) procs_cnt = std::string(toks[3].substr(sl + 1));
            }
        }
        double up_sec = 0;
        if (read_file_into("/proc/uptime", small_buf, 128)) {
            size_t sp = small_buf.find(' ');
            parse_double_fast(std::string_view(small_buf.data(), sp == std::string::npos ? small_buf.size() : sp), up_sec);
        }
        int64_t up_min = static_cast<int64_t>(up_sec) / 60;
        out["kernelShort"] = kernel_short;
        out["loadAvgText"] = load_avg;
        out["procsCountText"] = procs_cnt;
        out["cpuGovernor"] = read_str_file("/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor", small_buf, "--");
        out["uptimeText"] = std::to_string(up_min / 60) + "h " + std::to_string(up_min % 60) + "m";

        int64_t zram_bytes = -1;
        if (read_file_into("/sys/block/zram0/mm_stat", small_buf, 256)) {
            std::string_view sv = trim_sv(small_buf);
            size_t sp = sv.find(' ');
            parse_i64(sp == std::string_view::npos ? sv : sv.substr(0, sp), zram_bytes);
        }
        out["zramUsed"] = (zram_bytes >= 0) ? format_bytes_compact(static_cast<uint64_t>(zram_bytes)) : "—";

        // 7. Temps & Fan RPM (cached paths)
        int64_t raw_igpu = read_i64_file(amdgpu_temp_path, small_buf, -1);
        int64_t raw_nvme = read_i64_file(nvme_temp_path, small_buf, -1);
        int64_t max_rpm = 0;
        for (const auto& fp : fan_paths) {
            int64_t rpm = read_i64_file(fp, small_buf, 0);
            if (rpm > max_rpm) max_rpm = rpm;
        }
        out["igpuTemp"] = (raw_igpu > 0) ? static_cast<int>(std::llround(raw_igpu / 1000.0)) : -1;
        out["nvmeTemp"] = (raw_nvme > 0) ? static_cast<int>(std::llround(raw_nvme / 1000.0)) : -1;
        out["fanRpm"] = static_cast<int>(max_rpm);

        // 8. Battery fast (cached bat_dir)
        if (bat_dir.empty()) {
            out["powerWattsText"] = "--";
            out["batTimeLeft"] = "--";
            out["batCapacityPct"] = -1;
            out["batStatus"] = "BAT";
            out["batVoltage"] = "--";
            out["batEnergyWh"] = "--";
        } else {
            double v = static_cast<double>(std::max<int64_t>(0, read_i64_file(bat_dir + "/voltage_now", small_buf, 0))) / 1e6;
            int64_t p_now = read_i64_file(bat_dir + "/power_now", small_buf, -1);
            double watts = (p_now >= 0)
                ? (static_cast<double>(p_now) / 1e6)
                : (static_cast<double>(std::max<int64_t>(0, read_i64_file(bat_dir + "/current_now", small_buf, 0))) * v / 1e6);
            int64_t e_now = read_i64_file(bat_dir + "/energy_now", small_buf, -1);
            double wh = (e_now >= 0)
                ? (static_cast<double>(e_now) / 1e6)
                : (static_cast<double>(std::max<int64_t>(0, read_i64_file(bat_dir + "/charge_now", small_buf, 0))) * v / 1e6);
            int64_t e_full = read_i64_file(bat_dir + "/energy_full", small_buf, -1);
            double full_wh = (e_full >= 0)
                ? (static_cast<double>(e_full) / 1e6)
                : (static_cast<double>(std::max<int64_t>(0, read_i64_file(bat_dir + "/charge_full", small_buf, 0))) * v / 1e6);
            std::string st = read_str_file(bat_dir + "/status", small_buf, "--");
            double remain = (st == "Charging") ? std::max(0.0, full_wh - wh) : ((st == "Discharging") ? wh : 0.0);
            int mins = (watts > 0.05) ? static_cast<int>(60.0 * remain / watts) : 0;
            std::string eta = "--";
            if (mins > 0) {
                char eb[32];
                std::snprintf(eb, sizeof(eb), "%dh%02dm", mins / 60, mins % 60);
                eta = eb;
            }
            std::string st_upper = st;
            for (char& ch : st_upper) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
            out["powerWattsText"] = (watts > 0.01) ? (fmt_fixed1(watts) + "W") : "--";
            out["batTimeLeft"] = eta;
            out["batCapacityPct"] = static_cast<int>(read_i64_file(bat_dir + "/capacity", small_buf, -1));
            out["batStatus"] = st_upper;
            out["batVoltage"] = fmt_fixed2(v) + "V";
            out["batEnergyWh"] = fmt_fixed1(wh) + "Wh";
        }

        // 9. GPU metrics (cached drm_card_dir + amdgpu_power_path)
        if (drm_card_dir.empty()) {
            out["gpuBusyPct"] = -1;
            out["gpuClockMhz"] = 0;
            out["gpuMemClockMhz"] = 0;
            out["vramUsedGb"] = 0.0;
            out["vramTotalGb"] = 0.0;
            out["gttUsedGb"] = 0.0;
            out["gpuPowerWatts"] = "--";
        } else {
            out["gpuBusyPct"] = static_cast<int>(read_i64_file(drm_card_dir + "/gpu_busy_percent", small_buf, -1));
            out["gpuClockMhz"] = parse_active_dpm_mhz(drm_card_dir + "/pp_dpm_sclk", buf);
            out["gpuMemClockMhz"] = parse_active_dpm_mhz(drm_card_dir + "/pp_dpm_mclk", buf);
            int64_t vu = std::max<int64_t>(0, read_i64_file(drm_card_dir + "/mem_info_vram_used", small_buf, 0));
            int64_t vt = std::max<int64_t>(0, read_i64_file(drm_card_dir + "/mem_info_vram_total", small_buf, 0));
            int64_t gu = std::max<int64_t>(0, read_i64_file(drm_card_dir + "/mem_info_gtt_used", small_buf, 0));
            int64_t pdraw = read_i64_file(amdgpu_power_path, small_buf, 0);
            out["vramUsedGb"] = std::round((static_cast<double>(vu) / 1073741824.0) * 1000.0) / 1000.0;
            out["vramTotalGb"] = std::round((static_cast<double>(vt) / 1073741824.0) * 1000.0) / 1000.0;
            out["gttUsedGb"] = std::round((static_cast<double>(gu) / 1073741824.0) * 1000.0) / 1000.0;
            out["gpuPowerWatts"] = (pdraw > 0) ? (fmt_fixed1(static_cast<double>(pdraw) / 1e6) + "W") : "--";
        }

        // 10. Wi-Fi signal from /proc/net/wireless
        int wifi_sig = -1;
        std::string wifi_dbm = "--";
        if (read_file_into("/proc/net/wireless", buf, 4096)) {
            size_t pos = 0;
            int lno = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                if (++lno > 2) {
                    std::string_view line = trim_sv(std::string_view(buf.data() + pos, nl - pos));
                    size_t col = line.find(':');
                    if (col != std::string_view::npos) {
                        std::string_view rest = line.substr(col + 1);
                        double link_q = 0, lvl = 0;
                        int f = 0;
                        size_t p = 0;
                        while (p < rest.size() && f < 3) {
                            while (p < rest.size() && rest[p] == ' ') ++p;
                            size_t e = p;
                            while (e < rest.size() && rest[e] != ' ') ++e;
                            if (e > p) {
                                if (f == 1) parse_double_fast(rest.substr(p, e - p), link_q);
                                else if (f == 2) parse_double_fast(rest.substr(p, e - p), lvl);
                                ++f;
                            }
                            p = e;
                        }
                        if (f >= 3) {
                            wifi_sig = std::clamp(static_cast<int>(link_q * 100.0 / 70.0), 0, 100);
                            wifi_dbm = std::to_string(static_cast<int>(lvl)) + "dBm";
                            break;
                        }
                    }
                }
                pos = nl + 1;
            }
        }
        out["wifiSignalPct"] = wifi_sig;
        out["wifiDbm"] = wifi_dbm;

        // 11. Top-3 RAM processes natively via /proc/<pid>/statm + /proc/<pid>/comm (0 ps spawns!)
        std::vector<ProcMemEntry> procs;
        procs.reserve(256);
        if (DIR* dp = ::opendir("/proc")) {
            char statm_p[64], comm_p[64];
            while (struct dirent* de = ::readdir(dp)) {
                const char* dn = de->d_name;
                if (dn[0] < '0' || dn[0] > '9') continue;
                bool all_dig = true;
                for (const char* q = dn + 1; *q; ++q) {
                    if (*q < '0' || *q > '9') { all_dig = false; break; }
                }
                if (!all_dig) continue;
                std::snprintf(statm_p, sizeof(statm_p), "/proc/%s/statm", dn);
                if (!read_file_into(statm_p, small_buf, 128)) continue;
                size_t sp1 = small_buf.find(' ');
                if (sp1 == std::string::npos) continue;
                size_t sp2 = small_buf.find(' ', sp1 + 1);
                uint64_t rss_pages = 0;
                if (!parse_u64(std::string_view(small_buf.data() + sp1 + 1,
                                                (sp2 == std::string::npos ? small_buf.size() : sp2) - (sp1 + 1)),
                               rss_pages) || rss_pages == 0) {
                    continue;
                }
                std::snprintf(comm_p, sizeof(comm_p), "/proc/%s/comm", dn);
                std::string cname = read_str_file(comm_p, small_buf, dn);
                procs.push_back({rss_pages * page_size_kb, std::move(cname)});
            }
            ::closedir(dp);
        }

        size_t top_n = std::min<size_t>(3, procs.size());
        if (top_n > 0) {
            std::partial_sort(procs.begin(), procs.begin() + static_cast<ptrdiff_t>(top_n), procs.end(),
                              [](const ProcMemEntry& a, const ProcMemEntry& b) { return a.rss_kb > b.rss_kb; });
        }
        json top_j = json::array();
        for (size_t i = 0; i < top_n; ++i) {
            double pct = (mem_total_kb > 0) ? (static_cast<double>(procs[i].rss_kb) * 100.0 / static_cast<double>(mem_total_kb)) : 0.0;
            double pct1 = std::round(pct * 10.0) / 10.0;
            uint64_t mib = procs[i].rss_kb / 1024ULL;
            top_j.push_back({
                {"name", procs[i].name},
                {"pct", fmt_fixed1(pct1) + "%"},
                {"pctNum", pct1},
                {"rss", std::to_string(mib) + "M"}
            });
        }
        out["topRamProcs"] = std::move(top_j);
        return out;
    }

    json collect_procs(int limit = 24) {
        // Total CPU jiffies from first line of /proc/stat
        uint64_t total_cpu = 0;
        if (read_file_into("/proc/stat", buf, 8192)) {
            size_t nl = buf.find('\n');
            std::string_view line(buf.data(), nl == std::string::npos ? buf.size() : nl);
            if (line.starts_with("cpu ")) {
                size_t p = 4;
                while (p < line.size()) {
                    while (p < line.size() && line[p] == ' ') ++p;
                    size_t e = p;
                    while (e < line.size() && line[e] != ' ') ++e;
                    uint64_t v = 0;
                    if (e > p && parse_u64(line.substr(p, e - p), v)) total_cpu += v;
                    p = e;
                }
            }
        }
        uint64_t delta_total = (prev_proc_total_cpu > 0 && total_cpu > prev_proc_total_cpu)
                               ? (total_cpu - prev_proc_total_cpu) : 0;

        double sys_uptime = 0.0;
        if (read_file_into("/proc/uptime", small_buf, 128)) {
            parse_double_fast(small_buf, sys_uptime);
        }

        struct BestiaryRow {
            int pid = 0;
            std::string name;
            std::string state = "S";
            double cpu = 0.0;
            double ram_mb = 0.0;
            double ram_pct = 0.0;
            int threads = 1;
            int nice_val = 0;
            std::string uptime;
            double score = 0.0;
        };

        std::vector<BestiaryRow> rows;
        rows.reserve(128);
        std::unordered_map<int, uint64_t> next_jiffies;
        next_jiffies.reserve(256);
        int total_procs = 0;

        DIR* d = ::opendir("/proc");
        if (d) {
            struct dirent* ent = nullptr;
            char path_buf[64];
            std::string st_buf;
            st_buf.reserve(1024);
            while ((ent = ::readdir(d)) != nullptr) {
                const char* fn = ent->d_name;
                if (!fn[0] || !std::isdigit(static_cast<unsigned char>(fn[0]))) continue;
                int64_t pid64 = 0;
                if (!parse_i64(fn, pid64) || pid64 <= 0 || pid64 > 2147483647LL) continue;
                int pid = static_cast<int>(pid64);
                ++total_procs;

                std::snprintf(path_buf, sizeof(path_buf), "/proc/%d/stat", pid);
                if (!read_file_into(path_buf, st_buf, 2048)) continue;

                size_t lp = st_buf.find('(');
                size_t rp = st_buf.rfind(')');
                if (lp == std::string::npos || rp == std::string::npos || rp <= lp || rp + 2 >= st_buf.size()) continue;

                std::string comm = st_buf.substr(lp + 1, rp - lp - 1);
                std::string_view rest(st_buf.data() + rp + 2, st_buf.size() - (rp + 2));

                // Split fields after "<state> ..."
                std::string_view f[24];
                int fc = 0;
                size_t p = 0;
                while (p < rest.size() && fc < 24) {
                    while (p < rest.size() && rest[p] == ' ') ++p;
                    size_t e = p;
                    while (e < rest.size() && rest[e] != ' ') ++e;
                    if (e > p) f[fc++] = rest.substr(p, e - p);
                    p = e;
                }
                if (fc < 22) continue;

                uint64_t utime = 0, stime = 0, start_ticks = 0;
                int64_t nice_v = 0, n_thr = 1, rss_pages = 0;
                parse_u64(f[11], utime);
                parse_u64(f[12], stime);
                parse_i64(f[16], nice_v);
                parse_i64(f[17], n_thr);
                parse_u64(f[19], start_ticks);
                parse_i64(f[21], rss_pages);
                if (rss_pages < 0) rss_pages = 0;

                uint64_t proc_j = utime + stime;
                next_jiffies[pid] = proc_j;

                double cpu_pct = 0.0;
                if (delta_total > 0) {
                    auto it = prev_proc_jiffies.find(pid);
                    if (it != prev_proc_jiffies.end() && proc_j >= it->second) {
                        cpu_pct = (static_cast<double>(proc_j - it->second) * 100.0) / static_cast<double>(delta_total);
                        cpu_pct = std::clamp(std::round(cpu_pct * 10.0) / 10.0, 0.0, 100.0);
                    }
                }

                double ram_kb = static_cast<double>(rss_pages) * static_cast<double>(page_size_kb);
                if (ram_kb <= 0.0 && cpu_pct < 0.05) continue;

                double ram_mb = ram_kb / 1024.0;
                double ram_pct = (mem_total_kb > 0) ? (ram_kb * 100.0 / static_cast<double>(mem_total_kb)) : 0.0;
                int64_t up_sec = static_cast<int64_t>(sys_uptime) - (clk_tck > 0 ? static_cast<int64_t>(start_ticks / static_cast<uint64_t>(clk_tck)) : 0);

                BestiaryRow row;
                row.pid = pid;
                row.name = std::move(comm);
                row.state = std::string(f[0].substr(0, 1));
                row.cpu = cpu_pct;
                row.ram_mb = std::round(ram_mb * 10.0) / 10.0;
                row.ram_pct = std::round(ram_pct * 10.0) / 10.0;
                row.threads = static_cast<int>(std::max<int64_t>(1, n_thr));
                row.nice_val = static_cast<int>(nice_v);
                row.uptime = fmt_proc_uptime(up_sec);
                row.score = cpu_pct * 3.5 + ram_pct * 2.0;
                rows.push_back(std::move(row));
            }
            ::closedir(d);
        }

        prev_proc_jiffies = std::move(next_jiffies);
        prev_proc_total_cpu = total_cpu;

        size_t take = std::min(rows.size(), static_cast<size_t>(std::max(1, limit)));
        std::partial_sort(rows.begin(), rows.begin() + take, rows.end(),
                          [](const BestiaryRow& a, const BestiaryRow& b) { return a.score > b.score; });

        json arr = json::array();
        for (size_t i = 0; i < take; ++i) {
            const auto& r = rows[i];
            arr.push_back({
                {"pid", r.pid},
                {"name", r.name},
                {"state", r.state},
                {"cpu", r.cpu},
                {"ramMb", r.ram_mb},
                {"ramPct", r.ram_pct},
                {"threads", r.threads},
                {"nice", r.nice_val},
                {"uptime", r.uptime}
            });
        }

        return {
            {"type", "procs"},
            {"cpuModel", cpu_model_short},
            {"cpuCores", n_cpus},
            {"totalProcs", total_procs},
            {"procs", std::move(arr)}
        };
    }

    json collect_slow() {
        json out;
        out["type"] = "slow";

        // 1. Power profile (powerprofilesctl get)
        std::string pprof;
        if (!find_in_path("powerprofilesctl").empty()) {
            CmdResult r = run_cmd_exec({"powerprofilesctl", "get"}, 1200);
            if (r.code == 0) pprof = std::string(trim_sv(r.out));
        }
        out["powerProfileName"] = pprof;

        // 2. /home free space natively via statvfs (0 df spawns!)
        std::string home_free = "--";
        struct statvfs svfs {};
        const char* home_env = std::getenv("HOME");
        const char* target_fs = (home_env && *home_env) ? home_env : "/home";
        if (::statvfs(target_fs, &svfs) == 0) {
            uint64_t avail = static_cast<uint64_t>(svfs.f_bavail) * static_cast<uint64_t>(svfs.f_frsize);
            home_free = format_space_human(avail);
        }
        out["homeFreeSpace"] = home_free;

        // 3. Failed systemd units count
        int failed_cnt = 0;
        if (!find_in_path("systemctl").empty()) {
            CmdResult r = run_cmd_exec({"systemctl", "--failed", "--no-legend", "--plain"}, 1200);
            if (r.code == 0) {
                size_t pos = 0;
                while (pos < r.out.size()) {
                    size_t nl = r.out.find('\n', pos);
                    if (nl == std::string::npos) nl = r.out.size();
                    if (!trim_sv(std::string_view(r.out.data() + pos, nl - pos)).empty()) ++failed_cnt;
                    pos = nl + 1;
                }
            }
        }
        out["failedUnitsCount"] = failed_cnt;

        // 4. Battery slow (health, cycles, charge limit)
        int health = -1, cycles = -1, limit = -1;
        if (!bat_dir.empty()) {
            cycles = static_cast<int>(read_i64_file(bat_dir + "/cycle_count", small_buf, -1));
            limit = static_cast<int>(read_i64_file(bat_dir + "/charge_control_end_threshold", small_buf, -1));
            if (limit < 0) limit = static_cast<int>(read_i64_file(bat_dir + "/charge_stop_threshold", small_buf, -1));
            if (limit < 0 && !find_in_path("asusctl").empty()) {
                CmdResult r = run_cmd_exec({"asusctl", "battery", "info"}, 1200);
                if (r.code == 0) {
                    size_t pos = r.out.find("limit:");
                    if (pos != std::string::npos) {
                        size_t p = pos + 6;
                        while (p < r.out.size() && !std::isdigit(static_cast<unsigned char>(r.out[p]))) ++p;
                        int64_t v = -1;
                        if (p < r.out.size() && parse_i64(std::string_view(r.out.data() + p, std::min<size_t>(4, r.out.size() - p)), v))
                            limit = static_cast<int>(v);
                    }
                }
            }
            int64_t ef = read_i64_file(bat_dir + "/energy_full", small_buf, -1);
            if (ef <= 0) ef = read_i64_file(bat_dir + "/charge_full", small_buf, -1);
            int64_t ed = read_i64_file(bat_dir + "/energy_full_design", small_buf, -1);
            if (ed <= 0) ed = read_i64_file(bat_dir + "/charge_full_design", small_buf, -1);
            if (ef > 0 && ed > 0) health = static_cast<int>((ef * 100LL) / ed);
        }
        out["batHealthPct"] = health;
        out["batCycles"] = cycles;
        out["batChargeLimit"] = limit;

        // 5. Wi-Fi SSID / bitrate / band via iw dev <iface> link
        std::string w_if;
        if (read_file_into("/proc/net/wireless", buf, 4096)) {
            size_t pos = 0;
            int lno = 0;
            while (pos < buf.size()) {
                size_t nl = buf.find('\n', pos);
                if (nl == std::string::npos) nl = buf.size();
                if (++lno > 2) {
                    std::string_view line = trim_sv(std::string_view(buf.data() + pos, nl - pos));
                    size_t col = line.find(':');
                    if (col != std::string_view::npos) {
                        w_if = std::string(trim_sv(line.substr(0, col)));
                        break;
                    }
                }
                pos = nl + 1;
            }
        }
        std::string w_ssid = "Offline", w_rate = "--", w_band;
        if (!w_if.empty() && !find_in_path("iw").empty()) {
            CmdResult r = run_cmd_exec({"iw", "dev", w_if, "link"}, 1200);
            if (r.code == 0) {
                size_t pos = 0;
                while (pos < r.out.size()) {
                    size_t nl = r.out.find('\n', pos);
                    if (nl == std::string::npos) nl = r.out.size();
                    std::string_view ln = trim_sv(std::string_view(r.out.data() + pos, nl - pos));
                    if (ln.starts_with("SSID:")) {
                        w_ssid = std::string(trim_sv(ln.substr(5)));
                    } else if (ln.starts_with("tx bitrate:")) {
                        std::string_view rest = trim_sv(ln.substr(11));
                        size_t s1 = rest.find(' ');
                        if (s1 != std::string_view::npos) {
                            size_t s2 = rest.find(' ', s1 + 1);
                            w_rate = std::string(rest.substr(0, s2 == std::string_view::npos ? rest.size() : s2));
                        } else if (!rest.empty()) {
                            w_rate = std::string(rest);
                        }
                    } else if (ln.starts_with("freq:")) {
                        double freq = 0;
                        if (parse_double_fast(ln.substr(5), freq)) {
                            if (freq >= 5900.0) w_band = "6G";
                            else if (freq >= 4900.0) w_band = "5G";
                            else if (freq > 0.0) w_band = "2.4G";
                        }
                    }
                    pos = nl + 1;
                }
            }
        }
        out["wifiSsid"] = w_ssid.empty() ? "Offline" : w_ssid;
        out["wifiBitrate"] = w_rate.empty() ? "--" : w_rate;
        out["wifiBand"] = w_band;

        // 6. Local IPv4 natively via getifaddrs (0 ip spawns!)
        std::string local_ip = "--";
        struct ifaddrs* ifa = nullptr;
        if (::getifaddrs(&ifa) == 0 && ifa) {
            for (struct ifaddrs* cur = ifa; cur; cur = cur->ifa_next) {
                if (!cur->ifa_addr || cur->ifa_addr->sa_family != AF_INET) continue;
                if ((cur->ifa_flags & IFF_LOOPBACK) || !(cur->ifa_flags & IFF_UP)) continue;
                auto* sin = reinterpret_cast<struct sockaddr_in*>(cur->ifa_addr);
                char ipbuf[INET_ADDRSTRLEN] = {};
                if (::inet_ntop(AF_INET, &sin->sin_addr, ipbuf, sizeof(ipbuf))) {
                    std::string_view ipsv(ipbuf);
                    if (ipsv.starts_with("127.") || ipsv.starts_with("169.254.")) continue;
                    local_ip = std::string(ipsv);
                    break;
                }
            }
            ::freeifaddrs(ifa);
        }
        out["localIpAddr"] = local_ip;
        return out;
    }
};

// Direct write to sysfs file; returns 0 on ok, errno on failure
int write_sysfs_direct(const std::string& path, const std::string& val) {
    int fd = ::open(path.c_str(), O_WRONLY | O_CLOEXEC);
    if (fd < 0) return errno;
    ssize_t n = ::write(fd, val.data(), val.size());
    int err = (n < 0) ? errno : 0;
    ::close(fd);
    return err;
}

json cmd_set_profile(const std::string& prof) {
    if (prof != "power-saver" && prof != "balanced" && prof != "performance")
        return {{"ok", false}, {"error", "invalid profile"}};

    std::string asus_prof = (prof == "performance") ? "Performance" : (prof == "power-saver" ? "Quiet" : "Balanced");
    std::string gov = (prof == "performance") ? "performance" : "powersave";

    if (!find_in_path("powerprofilesctl").empty()) run_cmd_exec({"powerprofilesctl", "set", prof}, 2000);
    if (!find_in_path("asusctl").empty()) run_cmd_exec({"asusctl", "profile", "set", asus_prof}, 2000);

    std::error_code ec;
    if (fs::is_directory("/sys/devices/system/cpu", ec)) {
        for (const auto& entry : fs::directory_iterator("/sys/devices/system/cpu", ec)) {
            std::string fn = entry.path().filename().string();
            if (fn.size() < 4 || !fn.starts_with("cpu") || !std::isdigit(static_cast<unsigned char>(fn[3]))) continue;
            std::string gp = entry.path().string() + "/cpufreq/scaling_governor";
            if (::access(gp.c_str(), W_OK) == 0) write_sysfs_direct(gp, gov + "\n");
        }
    }
    return {{"ok", true}, {"profile", prof}};
}

json cmd_set_charge_limit(int pct) {
    if (pct != 80 && pct != 100) return {{"ok", false}, {"error", "limit must be 80 or 100"}};
    bool ok = false;
    bool need_root = false;
    std::string cons_val = (pct < 100) ? "1\n" : "0\n";
    int start_pct = std::max(20, pct - 5);
    std::string pct_s = std::to_string(pct) + "\n";

    if (!find_in_path("asusctl").empty()) {
        if (run_cmd_exec({"asusctl", "battery", "limit", std::to_string(pct)}, 2000).code == 0) ok = true;
    }

    std::error_code ec;
    std::string tmp;
    if (fs::is_directory("/sys/class/power_supply", ec)) {
        for (const auto& entry : fs::directory_iterator("/sys/class/power_supply", ec)) {
            if (!entry.path().filename().string().starts_with("BAT")) continue;
            std::string dir = entry.path().string();
            for (const char* name : {"/charge_control_end_threshold", "/charge_stop_threshold"}) {
                std::string f = dir + name;
                if (::access(f.c_str(), F_OK) != 0) continue;
                std::string sf = dir + "/charge_control_start_threshold";
                if (::access(sf.c_str(), W_OK) == 0) {
                    int64_t cur_s = read_i64_file(sf, tmp, 0);
                    if (cur_s >= pct) write_sysfs_direct(sf, std::to_string(start_pct) + "\n");
                }
                int err = write_sysfs_direct(f, pct_s);
                if (err == 0) ok = true;
                else if (err == EACCES || err == EPERM) need_root = true;
            }
        }
    }

    for (const char* base : {"/sys/bus/platform/drivers/ideapad_acpi", "/sys/bus/wmi/drivers/acer-wmi-battery"}) {
        if (!fs::is_directory(base, ec)) continue;
        for (const auto& entry : fs::directory_iterator(base, ec)) {
            std::string f = entry.path().string() + (std::strstr(base, "ideapad") ? "/conservation_mode" : "/health_mode");
            if (::access(f.c_str(), F_OK) != 0) continue;
            int err = write_sysfs_direct(f, cons_val);
            if (err == 0) ok = true;
            else if (err == EACCES || err == EPERM) need_root = true;
        }
    }

    if (!ok && need_root && !find_in_path("pkexec").empty()) {
        // Strictly validated integer pct (80 or 100)
        std::string script =
            "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold /sys/class/power_supply/BAT*/charge_stop_threshold; do "
            "[ -e \"$f\" ] || continue; "
            "D=$(dirname \"$f\"); "
            "[ -e \"$D/charge_control_start_threshold\" ] && echo " + std::to_string(start_pct) + " > \"$D/charge_control_start_threshold\" 2>/dev/null; "
            "echo " + std::to_string(pct) + " > \"$f\" 2>/dev/null; done; "
            "for cm in /sys/bus/platform/drivers/ideapad_acpi/VPC2004:*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode; do "
            "[ -e \"$cm\" ] && echo " + std::string(pct < 100 ? "1" : "0") + " > \"$cm\" 2>/dev/null; done";
        if (run_cmd_exec({"pkexec", "sh", "-c", script}, 15000).code == 0) ok = true;
    }

    return {{"ok", ok}, {"limit", pct}};
}

json cmd_set_fan(const std::string& mode) {
    if (mode != "max" && mode != "auto") return {{"ok", false}, {"error", "mode must be max or auto"}};
    bool is_max = (mode == "max");
    std::string pwm_val = is_max ? "0\n" : "2\n";
    std::vector<std::string> need_root_paths;

    std::error_code ec;
    auto check_hwmon_dir = [&](const std::string& root_d) {
        if (!fs::is_directory(root_d, ec)) return;
        for (const auto& entry : fs::directory_iterator(root_d, ec)) {
            std::string f = entry.path().string() + "/pwm1_enable";
            if (::access(f.c_str(), F_OK) != 0) continue;
            int err = write_sysfs_direct(f, pwm_val);
            if (err == EACCES || err == EPERM) need_root_paths.push_back(f);
        }
    };
    check_hwmon_dir("/sys/class/hwmon");
    check_hwmon_dir("/sys/devices/platform/asus-nb-wmi/hwmon");

    if (::access("/proc/acpi/ibm/fan", W_OK) == 0) {
        write_sysfs_direct("/proc/acpi/ibm/fan", is_max ? "level full-speed\n" : "level auto\n");
    }

    if (!find_in_path("asusctl").empty())
        run_cmd_exec({"asusctl", "profile", "set", is_max ? "Performance" : "Balanced"}, 2000);
    if (!find_in_path("nbfc").empty()) {
        if (is_max) run_cmd_exec({"nbfc", "set", "-s", "100"}, 2000);
        else run_cmd_exec({"nbfc", "set", "-a"}, 2000);
    }
    if (!find_in_path("ectool").empty()) {
        if (is_max) run_cmd_exec({"ectool", "fanduty", "100"}, 2000);
        else run_cmd_exec({"ectool", "autofanctrl"}, 2000);
    }
    if (!find_in_path("powerprofilesctl").empty())
        run_cmd_exec({"powerprofilesctl", "set", is_max ? "performance" : "balanced"}, 2000);

    if (!need_root_paths.empty() && !find_in_path("pkexec").empty()) {
        // Only escalate if no userspace fan utility succeeded
        std::string v = is_max ? "0" : "2";
        std::string sc = "for f in /sys/class/hwmon/hwmon*/pwm1_enable /sys/devices/platform/asus-nb-wmi/hwmon/hwmon*/pwm1_enable; do [ -e \"$f\" ] && echo " + v + " > \"$f\" 2>/dev/null; done";
        run_cmd_exec({"pkexec", "sh", "-c", sc}, 15000);
    }
    return {{"ok", true}, {"mode", mode}};
}

inline bool parse_strict_int(const char* s, int& out) {
    if (!s || !*s) return false;
    std::string_view sv(s);
    int64_t v = 0;
    auto res = std::from_chars(sv.data(), sv.data() + sv.size(), v);
    if (res.ec != std::errc{} || res.ptr != sv.data() + sv.size()) return false;
    if (v < -2147483648LL || v > 2147483647LL) return false;
    out = static_cast<int>(v);
    return true;
}

inline bool is_protected_pid(int pid) {
    return pid <= 1 || pid == ::getpid() || pid == ::getppid();
}

json cmd_proc_inspect(int pid) {
    if (is_protected_pid(pid)) return {{"ok", false}, {"error", "protected pid"}};
    std::string pdir = "/proc/" + std::to_string(pid);
    if (::access(pdir.c_str(), F_OK) != 0) return {{"ok", false}, {"error", "process exited"}};

    std::string cmdline;
    if (read_file_into((pdir + "/cmdline").c_str(), cmdline, 512)) {
        for (char& c : cmdline) if (c == '\0') c = ' ';
        cmdline = std::string(trim_sv(cmdline));
        if (cmdline.size() > 240) cmdline.resize(240);
    }

    auto read_lnk = [](const std::string& p) -> std::string {
        char b[PATH_MAX];
        ssize_t n = ::readlink(p.c_str(), b, sizeof(b) - 1);
        if (n <= 0) return "--";
        b[n] = '\0';
        return std::string(b);
    };

    int fd_cnt = 0;
    DIR* fdd = ::opendir((pdir + "/fd").c_str());
    if (fdd) {
        while (::readdir(fdd) != nullptr) ++fd_cnt;
        ::closedir(fdd);
        fd_cnt = std::max(0, fd_cnt - 2);
    }

    return {
        {"ok", true},
        {"pid", pid},
        {"cmdline", cmdline.empty() ? "--" : cmdline},
        {"exe", read_lnk(pdir + "/exe")},
        {"cwd", read_lnk(pdir + "/cwd")},
        {"fds", fd_cnt}
    };
}

json cmd_proc_renice(int pid, int nice_val) {
    if (is_protected_pid(pid)) return {{"ok", false}, {"error", "protected pid"}};
    nice_val = std::clamp(nice_val, 0, 19);
    errno = 0;
    if (::setpriority(PRIO_PROCESS, static_cast<id_t>(pid), nice_val) != 0) {
        return {{"ok", false}, {"pid", pid}, {"error", std::strerror(errno)}};
    }
    return {{"ok", true}, {"pid", pid}, {"nice", nice_val}};
}

json cmd_proc_signal(int pid, const std::string& sig_name) {
    if (is_protected_pid(pid)) return {{"ok", false}, {"error", "protected pid"}};
    int sig = 0;
    if (sig_name == "STOP") sig = SIGSTOP;
    else if (sig_name == "CONT") sig = SIGCONT;
    else if (sig_name == "TERM") sig = SIGTERM;
    else if (sig_name == "KILL") sig = SIGKILL;
    else return {{"ok", false}, {"error", "invalid signal"}};

    if (::kill(pid, sig) != 0) {
        return {{"ok", false}, {"pid", pid}, {"error", std::strerror(errno)}};
    }
    return {{"ok", true}, {"pid", pid}, {"signal", sig_name}};
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string cmd = (argc >= 2) ? argv[1] : "fast";

    if (cmd == "--daemon") {
        TelemetryCollector col;
        std::string line;
        while (std::getline(std::cin, line)) {
            auto sv = trim_sv(line);
            if (sv.empty()) continue;
            if (sv == "quit" || sv == "exit") break;
            if (sv == "reset") {
                col.reset_deltas();
                continue;
            }
            if (sv == "fast") {
                std::string s = col.collect_fast().dump();
                s.push_back('\n');
                std::fwrite(s.data(), 1, s.size(), stdout);
                std::fflush(stdout);
            } else if (sv == "slow") {
                std::string s = col.collect_slow().dump();
                s.push_back('\n');
                std::fwrite(s.data(), 1, s.size(), stdout);
                std::fflush(stdout);
            } else if (sv == "procs") {
                std::string s = col.collect_procs(24).dump(-1, ' ', false, json::error_handler_t::replace);
                s.push_back('\n');
                std::fwrite(s.data(), 1, s.size(), stdout);
                std::fflush(stdout);
            }
        }
        return 0;
    }

    if (cmd == "fast") {
        TelemetryCollector col;
        std::string s = col.collect_fast().dump();
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "slow") {
        TelemetryCollector col;
        std::string s = col.collect_slow().dump();
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "procs") {
        TelemetryCollector col;
        std::string s = col.collect_procs(24).dump(-1, ' ', false, json::error_handler_t::replace);
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "proc-inspect" && argc >= 3) {
        int pid = 0;
        if (!parse_strict_int(argv[2], pid)) {
            std::string e = "{\"ok\":false,\"error\":\"invalid pid\"}\n";
            std::fwrite(e.data(), 1, e.size(), stdout);
            return 1;
        }
        std::string s = cmd_proc_inspect(pid).dump(-1, ' ', false, json::error_handler_t::replace);
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "proc-renice" && argc >= 4) {
        int pid = 0, nv = 0;
        if (!parse_strict_int(argv[2], pid) || !parse_strict_int(argv[3], nv)) {
            std::string e = "{\"ok\":false,\"error\":\"invalid arguments\"}\n";
            std::fwrite(e.data(), 1, e.size(), stdout);
            return 1;
        }
        std::string s = cmd_proc_renice(pid, nv).dump(-1, ' ', false, json::error_handler_t::replace);
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "proc-signal" && argc >= 4) {
        int pid = 0;
        if (!parse_strict_int(argv[2], pid)) {
            std::string e = "{\"ok\":false,\"error\":\"invalid pid\"}\n";
            std::fwrite(e.data(), 1, e.size(), stdout);
            return 1;
        }
        std::string s = cmd_proc_signal(pid, argv[3]).dump(-1, ' ', false, json::error_handler_t::replace);
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "set-profile" && argc >= 3) {
        std::string s = cmd_set_profile(argv[2]).dump();
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "set-charge-limit" && argc >= 3) {
        int pct = std::atoi(argv[2]);
        std::string s = cmd_set_charge_limit(pct).dump();
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }
    if (cmd == "set-fan" && argc >= 3) {
        std::string s = cmd_set_fan(argv[2]).dump();
        s.push_back('\n');
        std::fwrite(s.data(), 1, s.size(), stdout);
        return 0;
    }

    std::string err = json({{"ok", false}, {"error", "unknown command: " + cmd}}).dump() + "\n";
    std::fwrite(err.data(), 1, err.size(), stdout);
    return 1;
}
