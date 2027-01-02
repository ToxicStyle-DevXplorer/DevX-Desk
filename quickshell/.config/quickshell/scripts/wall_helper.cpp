#include <algorithm>
#include <array>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <mutex>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <signal.h>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

// ============================================================================
// Minimal RFC 1321 MD5 (matches wall_analyzer.py & devx-wall thumbnail keys)
// ============================================================================
std::string md5_hex(std::string_view input) {
    static constexpr uint32_t k[64] = {
        0xd76aa478,0xe8c7b756,0x242070db,0xc1bdceee,0xf57c0faf,0x4787c62a,0xa8304613,0xfd469501,
        0x698098d8,0x8b44f7af,0xffff5bb1,0x895cd7be,0x6b901122,0xfd987193,0xa679438e,0x49b40821,
        0xf61e2562,0xc040b340,0x265e5a51,0xe9b6c7aa,0xd62f105d,0x02441453,0xd8a1e681,0xe7d3fbc8,
        0x21e1cde6,0xc33707d6,0xf4d50d87,0x455a14ed,0xa9e3e905,0xfcefa3f8,0x676f02d9,0x8d2a4c8a,
        0xfffa3942,0x8771f681,0x6d9d6122,0xfde5380c,0xa4beea44,0x4bdecfa9,0xf6bb4b60,0xbebfbc70,
        0x289b7ec6,0xeaa127fa,0xd4ef3085,0x04881d05,0xd9d4d039,0xe6db99e5,0x1fa27cf8,0xc4ac5665,
        0xf4292244,0x432aff97,0xab9423a7,0xfc93a039,0x655b59c3,0x8f0ccc92,0xffeff47d,0x85845dd1,
        0x6fa87e4f,0xfe2ce6e0,0xa3014314,0x4e0811a1,0xf7537e82,0xbd3af235,0x2ad7d2bb,0xeb86d391
    };
    static constexpr uint32_t s[64] = {
        7,12,17,22,7,12,17,22,7,12,17,22,7,12,17,22,
        5,9,14,20,5,9,14,20,5,9,14,20,5,9,14,20,
        4,11,16,23,4,11,16,23,4,11,16,23,4,11,16,23,
        6,10,15,21,6,10,15,21,6,10,15,21,6,10,15,21
    };
    uint64_t bit_len = static_cast<uint64_t>(input.size()) * 8ULL;
    std::vector<uint8_t> msg(input.begin(), input.end());
    msg.push_back(0x80);
    while ((msg.size() % 64) != 56) msg.push_back(0);
    for (int i = 0; i < 8; ++i) msg.push_back(static_cast<uint8_t>((bit_len >> (8 * i)) & 0xFF));

    uint32_t a0 = 0x67452301, b0 = 0xefcdab89, c0 = 0x98badcfe, d0 = 0x10325476;
    for (size_t off = 0; off < msg.size(); off += 64) {
        uint32_t M[16];
        for (int i = 0; i < 16; ++i) {
            M[i] = uint32_t(msg[off + i * 4]) |
                   (uint32_t(msg[off + i * 4 + 1]) << 8) |
                   (uint32_t(msg[off + i * 4 + 2]) << 16) |
                   (uint32_t(msg[off + i * 4 + 3]) << 24);
        }
        uint32_t A = a0, B = b0, C = c0, D = d0;
        for (uint32_t i = 0; i < 64; ++i) {
            uint32_t F, g;
            if (i < 16) { F = (B & C) | ((~B) & D); g = i; }
            else if (i < 32) { F = (D & B) | ((~D) & C); g = (5 * i + 1) % 16; }
            else if (i < 48) { F = B ^ C ^ D; g = (3 * i + 5) % 16; }
            else { F = C ^ (B | (~D)); g = (7 * i) % 16; }
            F = F + A + k[i] + M[g];
            A = D; D = C; C = B;
            B = B + ((F << s[i]) | (F >> (32 - s[i])));
        }
        a0 += A; b0 += B; c0 += C; d0 += D;
    }
    uint32_t digest[4] = {a0, b0, c0, d0};
    char buf[33];
    static constexpr char hex[] = "0123456789abcdef";
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < 4; ++j) {
            uint8_t byte = static_cast<uint8_t>((digest[i] >> (8 * j)) & 0xFF);
            buf[(i * 4 + j) * 2] = hex[byte >> 4];
            buf[(i * 4 + j) * 2 + 1] = hex[byte & 0xF];
        }
    }
    buf[32] = '\0';
    return std::string(buf, 32);
}

// ============================================================================
// POSIX helpers: PATH lookup, safe execvp with timeout, atomic flock write
// ============================================================================
std::string home_dir() {
    const char* h = std::getenv("HOME");
    return h ? std::string(h) : std::string("/tmp");
}

std::string expand_tilde(std::string_view p) {
    if (p.size() >= 2 && p[0] == '~' && p[1] == '/') {
        return home_dir() + std::string(p.substr(1));
    }
    if (p == "~") return home_dir();
    return std::string(p);
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string s(exe);
        return ::access(s.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    std::string candidate;
    size_t pos = 0;
    while (pos <= paths.size()) {
        size_t next = paths.find(':', pos);
        std::string_view dir = (next == std::string_view::npos) ? paths.substr(pos) : paths.substr(pos, next - pos);
        if (!dir.empty()) {
            candidate.assign(dir);
            if (candidate.back() != '/') candidate.push_back('/');
            candidate.append(exe);
            if (::access(candidate.c_str(), X_OK) == 0) return true;
        }
        if (next == std::string_view::npos) break;
        pos = next + 1;
    }
    return false;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, bool capture_out) {
    CmdResult res;
    if (args.empty()) return res;

    // Build argv BEFORE fork() so the child never calls malloc while worker threads may hold heap locks
    std::vector<char*> argv;
    argv.reserve(args.size() + 1);
    for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
    argv.push_back(nullptr);

    int pipefd[2] = {-1, -1};
    if (capture_out && ::pipe2(pipefd, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        if (capture_out) { ::close(pipefd[0]); ::close(pipefd[1]); }
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (!capture_out) ::dup2(devnull, STDOUT_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        if (capture_out) {
            ::dup2(pipefd[1], STDOUT_FILENO);
            ::close(pipefd[0]);
            ::close(pipefd[1]);
        }
        ::execvp(argv[0], argv.data());
        _exit(127);
    }

    if (capture_out) ::close(pipefd[1]);

    auto start_tp = std::chrono::steady_clock::now();
    bool timed_out = false;

    if (capture_out) {
        ::fcntl(pipefd[0], F_SETFL, O_NONBLOCK);
        char buf[4096];
        while (true) {
            auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(
                std::chrono::steady_clock::now() - start_tp).count();
            int remain = timeout_ms - static_cast<int>(elapsed);
            if (remain <= 0) { timed_out = true; break; }
            struct pollfd pfd{pipefd[0], POLLIN, 0};
            int pr = ::poll(&pfd, 1, remain);
            if (pr > 0) {
                ssize_t n = ::read(pipefd[0], buf, sizeof(buf));
                if (n > 0) {
                    res.out.append(buf, static_cast<size_t>(n));
                } else if (n == 0) {
                    break;
                } else if (errno != EAGAIN && errno != EINTR) {
                    break;
                }
            } else if (pr == 0) {
                timed_out = true;
                break;
            } else if (errno != EINTR) {
                break;
            }
        }
        ::close(pipefd[0]);
    } else {
        while (true) {
            int st = 0;
            pid_t w = ::waitpid(pid, &st, WNOHANG);
            if (w == pid) {
                if (WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
                return res;
            }
            if (w < 0) return res;
            auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(
                std::chrono::steady_clock::now() - start_tp).count();
            if (elapsed >= timeout_ms) { timed_out = true; break; }
            struct timespec ts{0, 10000000}; // 10ms
            ::nanosleep(&ts, nullptr);
        }
    }

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        ::kill(pid, SIGKILL);
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
}

bool atomic_write_file(const fs::path& dst, std::string_view content) {
    std::error_code ec;
    if (dst.has_parent_path()) fs::create_directories(dst.parent_path(), ec);

    fs::path lock_path = dst;
    lock_path += ".lock";
    int lfd = ::open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lfd >= 0) ::flock(lfd, LOCK_EX);

    fs::path tmp_path = dst;
    tmp_path += ".tmp." + std::to_string(::getpid());

    int fd = ::open(tmp_path.c_str(), O_CREAT | O_WRONLY | O_TRUNC | O_CLOEXEC, 0644);
    bool ok = false;
    if (fd >= 0) {
        const char* p = content.data();
        size_t left = content.size();
        ok = true;
        while (left > 0) {
            ssize_t n = ::write(fd, p, left);
            if (n < 0) {
                if (errno == EINTR) continue;
                ok = false;
                break;
            }
            p += n;
            left -= static_cast<size_t>(n);
        }
        ::close(fd);
        if (ok) {
            fs::rename(tmp_path, dst, ec);
            if (ec) { ok = false; fs::remove(tmp_path, ec); }
        } else {
            fs::remove(tmp_path, ec);
        }
    }

    if (lfd >= 0) {
        ::flock(lfd, LOCK_UN);
        ::close(lfd);
    }
    return ok;
}

// ============================================================================
// Color math: RGB <-> Hex, HSV, CIELAB
// ============================================================================
struct Lab { double L, a, b; };
struct Rgb { int r, g, b; };

std::string rgb_to_hex(int r, int g, int b) {
    r = std::clamp(r, 0, 255);
    g = std::clamp(g, 0, 255);
    b = std::clamp(b, 0, 255);
    char buf[8];
    std::snprintf(buf, sizeof(buf), "#%02X%02X%02X", r, g, b);
    return std::string(buf, 7);
}

Rgb hex_to_rgb(std::string_view hx) {
    if (!hx.empty() && hx[0] == '#') hx.remove_prefix(1);
    if (hx.size() < 6) return {0, 0, 0};
    auto hex2 = [](char hi, char lo) -> int {
        auto v = [](char c) -> int {
            if (c >= '0' && c <= '9') return c - '0';
            if (c >= 'a' && c <= 'f') return c - 'a' + 10;
            if (c >= 'A' && c <= 'F') return c - 'A' + 10;
            return 0;
        };
        return (v(hi) << 4) | v(lo);
    };
    return {hex2(hx[0], hx[1]), hex2(hx[2], hx[3]), hex2(hx[4], hx[5])};
}

Lab rgb_to_lab(int r, int g, int b) {
    auto inv = [](double c) -> double {
        c /= 255.0;
        return c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4);
    };
    double rl = inv(r), gl = inv(g), bl = inv(b);
    double x = (rl * 0.4124564 + gl * 0.3575761 + bl * 0.1804375) / 0.95047;
    double y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750) / 1.00000;
    double z = (rl * 0.0193339 + gl * 0.1191920 + bl * 0.9503041) / 1.08883;
    auto f = [](double t) -> double {
        return t > 0.008856 ? std::cbrt(t) : (7.787 * t + 16.0 / 116.0);
    };
    double fx = f(x), fy = f(y), fz = f(z);
    return {116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)};
}

inline double lab_dist_sq(const Lab& a, const Lab& b) {
    double dl = a.L - b.L, da = a.a - b.a, db = a.b - b.b;
    return dl * dl + da * da + db * db;
}

std::pair<double, double> rgb_to_sv(int r, int g, int b) {
    double rf = r / 255.0, gf = g / 255.0, bf = b / 255.0;
    double mx = std::max({rf, gf, bf});
    double mn = std::min({rf, gf, bf});
    double s = (mx > 0.0) ? ((mx - mn) / mx) : 0.0;
    return {s, mx};
}

json palette_to_lab_json(const json& palette) {
    json out = json::array();
    if (!palette.is_array()) return out;
    for (const auto& hx : palette) {
        if (!hx.is_string()) continue;
        Rgb c = hex_to_rgb(hx.get_ref<const std::string&>());
        Lab l = rgb_to_lab(c.r, c.g, c.b);
        out.push_back({std::round(l.L * 100.0) / 100.0,
                       std::round(l.a * 100.0) / 100.0,
                       std::round(l.b * 100.0) / 100.0});
    }
    return out;
}

// ============================================================================
// Thumbnailing & Palette extraction
// ============================================================================
struct ToolsAvail {
    bool has_magick = false;
    bool has_ffmpeg = false;
    bool has_ffprobe = false;
    bool has_ffmpegthumb = false;
};

std::vector<std::string> extract_expressive_palette(const std::string& thumb_path, const ToolsAvail& tools) {
    static const std::vector<std::string> kFallback = {"#7AA2F7", "#BB9AF7", "#7DCFFF", "#F43F5E", "#C0CAF5"};
    if (!tools.has_magick) return kFallback;

    CmdResult r = run_cmd({
        "magick", thumb_path + "[0]",
        "-resize", "160x160", "-colors", "16", "-depth", "8",
        "-format", "%c", "histogram:info:-"
    }, 6000, true);
    if (r.exit_code != 0 || r.out.empty()) return kFallback;

    struct RawCol { long long cnt; Rgb rgb; };
    std::vector<RawCol> raw;
    long long total_px = 0;

    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos) ? std::string_view(r.out).substr(pos)
                                                          : std::string_view(r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? r.out.size() : nl + 1;

        long long cnt = 0;
        int cr = 0, cg = 0, cb = 0;
        std::string tmp(line);
        if (std::sscanf(tmp.c_str(), " %lld: ( %d , %d , %d", &cnt, &cr, &cg, &cb) == 4 && cnt > 0) {
            raw.push_back({cnt, {cr, cg, cb}});
            total_px += cnt;
        }
    }
    if (raw.empty()) return kFallback;
    if (total_px < 1) total_px = 1;

    struct Cand { double score; Rgb rgb; Lab lab; };
    std::vector<Cand> chromatic, neutral;
    for (const auto& rc : raw) {
        auto [s, v] = rgb_to_sv(rc.rgb.r, rc.rgb.g, rc.rgb.b);
        Lab lab = rgb_to_lab(rc.rgb.r, rc.rgb.g, rc.rgb.b);
        double lum = std::clamp(1.0 - std::abs(v - 0.65) * 0.85, 0.15, 1.0);
        double area = std::sqrt(static_cast<double>(rc.cnt) / static_cast<double>(total_px));
        if (v >= 0.12 && s >= 0.16) {
            chromatic.push_back({(s * 1.45) * lum * (0.45 + 0.55 * area), rc.rgb, lab});
        } else if (v >= 0.08) {
            neutral.push_back({lum * (0.35 + 0.65 * area), rc.rgb, lab});
        }
    }

    auto cmp_desc = [](const Cand& a, const Cand& b) { return a.score > b.score; };
    if (!chromatic.empty()) {
        std::sort(chromatic.begin(), chromatic.end(), cmp_desc);
        std::sort(neutral.begin(), neutral.end(), cmp_desc);
        std::vector<Cand> ordered = chromatic;
        ordered.insert(ordered.end(), neutral.begin(), neutral.end());

        std::vector<std::pair<Rgb, Lab>> selected;
        for (const auto& c : ordered) {
            bool far = true;
            for (const auto& sel : selected) {
                if (lab_dist_sq(c.lab, sel.second) < 18.0 * 18.0) { far = false; break; }
            }
            if (far) {
                selected.push_back({c.rgb, c.lab});
                if (selected.size() >= 5) break;
            }
        }
        if (selected.size() < 5) {
            for (const auto& c : ordered) {
                std::string hx = rgb_to_hex(c.rgb.r, c.rgb.g, c.rgb.b);
                bool dup = false;
                for (const auto& sel : selected) {
                    if (rgb_to_hex(sel.first.r, sel.first.g, sel.first.b) == hx) { dup = true; break; }
                }
                if (!dup) {
                    selected.push_back({c.rgb, c.lab});
                    if (selected.size() >= 5) break;
                }
            }
        }
        std::vector<std::string> out;
        for (size_t i = 0; i < std::min<size_t>(5, selected.size()); ++i) {
            out.push_back(rgb_to_hex(selected[i].first.r, selected[i].first.g, selected[i].first.b));
        }
        return out.empty() ? kFallback : out;
    }

    std::sort(neutral.begin(), neutral.end(), cmp_desc);
    std::vector<std::pair<Rgb, Lab>> neutrals;
    for (const auto& c : neutral) {
        bool far = true;
        for (const auto& sel : neutrals) {
            if (lab_dist_sq(c.lab, sel.second) < 24.0 * 24.0) { far = false; break; }
        }
        if (far) {
            neutrals.push_back({c.rgb, c.lab});
            if (neutrals.size() >= 2) break;
        }
    }
    std::vector<std::string> pal;
    for (const auto& n : neutrals) pal.push_back(rgb_to_hex(n.first.r, n.first.g, n.first.b));
    if (pal.empty()) pal = {"#E4E4E7", "#52525B"};
    for (const char* acc : {"#F43F5E", "#38BDF8", "#A855F7"}) {
        if (pal.size() >= 5) break;
        if (std::find(pal.begin(), pal.end(), acc) == pal.end()) pal.emplace_back(acc);
    }
    return pal;
}

struct AccentTriplet {
    std::string color;
    std::string dark;
    std::string contrast;
};

struct Hsv { double h, s, v; };
struct Hls { double h, l, s; };

Hsv rgb_to_hsv_full(double r, double g, double b) {
    double mx = std::max({r, g, b});
    double mn = std::min({r, g, b});
    double d = mx - mn;
    double h = 0.0;
    if (d > 1e-8) {
        if (mx == r) h = std::fmod((g - b) / d + 6.0, 6.0) / 6.0;
        else if (mx == g) h = ((b - r) / d + 2.0) / 6.0;
        else h = ((r - g) / d + 4.0) / 6.0;
    }
    double s = (mx > 1e-8) ? (d / mx) : 0.0;
    return {h, s, mx};
}

Hls rgb_to_hls_full(double r, double g, double b) {
    double mx = std::max({r, g, b});
    double mn = std::min({r, g, b});
    double l = 0.5 * (mx + mn);
    double d = mx - mn;
    if (d < 1e-8) return {0.0, l, 0.0};
    double s = (l <= 0.5) ? (d / (mx + mn)) : (d / (2.0 - mx - mn));
    double h = 0.0;
    if (mx == r) h = std::fmod((g - b) / d + 6.0, 6.0) / 6.0;
    else if (mx == g) h = ((b - r) / d + 2.0) / 6.0;
    else h = ((r - g) / d + 4.0) / 6.0;
    return {h, l, s};
}

Rgb hls_to_rgb(double h, double l, double s) {
    h = std::fmod(h + 10.0, 1.0);
    auto hue2rgb = [](double p, double q, double t) -> double {
        if (t < 0.0) t += 1.0;
        if (t > 1.0) t -= 1.0;
        if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
        if (t < 1.0 / 2.0) return q;
        if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
        return p;
    };
    double r = l, g = l, b = l;
    if (s > 1e-8) {
        double q = (l < 0.5) ? (l * (1.0 + s)) : (l + s - l * s);
        double p = 2.0 * l - q;
        r = hue2rgb(p, q, h + 1.0 / 3.0);
        g = hue2rgb(p, q, h);
        b = hue2rgb(p, q, h - 1.0 / 3.0);
    }
    return {
        static_cast<int>(std::lround(std::clamp(r, 0.0, 1.0) * 255.0)),
        static_cast<int>(std::lround(std::clamp(g, 0.0, 1.0) * 255.0)),
        static_cast<int>(std::lround(std::clamp(b, 0.0, 1.0) * 255.0))
    };
}

std::string wcag_contrast_hex(const Rgb& c) {
    auto lin = [](int ch) -> double {
        double v = ch / 255.0;
        return v <= 0.03928 ? (v / 12.92) : std::pow((v + 0.055) / 1.055, 2.4);
    };
    double lum = 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    return lum > 0.179 ? "#09090b" : "#fafafa";
}

std::string human_size(int64_t bytes) {
    double val = static_cast<double>(std::max<int64_t>(0, bytes));
    static constexpr const char* kUnits[] = {"B", "KB", "MB", "GB"};
    char buf[32];
    for (int i = 0; i < 4; ++i) {
        if (val < 1024.0 || i == 3) {
            if (i == 0) std::snprintf(buf, sizeof(buf), "%lld B", static_cast<long long>(val));
            else std::snprintf(buf, sizeof(buf), "%.1f %s", val, kUnits[i]);
            return std::string(buf);
        }
        val /= 1024.0;
    }
    return std::to_string(bytes) + " B";
}

std::string to_upper_ascii(std::string_view sv) {
    std::string out(sv);
    for (char& c : out) if (c >= 'a' && c <= 'z') c = static_cast<char>(c - 'a' + 'A');
    return out;
}

std::string clean_display_title(std::string_view stem_sv) {
    auto normalize = [](std::string_view src) -> std::string {
        std::string out;
        out.reserve(src.size());
        bool prev_us = true;
        for (char c : src) {
            if (c == ' ' || c == '-' || c == '_') {
                if (!prev_us && !out.empty()) {
                    out.push_back('_');
                    prev_us = true;
                }
            } else {
                if (c >= 'a' && c <= 'z') c = static_cast<char>(c - 'a' + 'A');
                out.push_back(c);
                prev_us = false;
            }
        }
        while (!out.empty() && out.back() == '_') out.pop_back();
        return out;
    };

    if (stem_sv.size() <= 20) {
        std::string s = normalize(stem_sv);
        return s.empty() ? "WALLPAPER" : s;
    }

    std::string low(stem_sv);
    for (char& c : low) if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');

    size_t cut_pos = stem_sv.size();
    auto trim_marker = [&](std::string_view m) {
        size_t p = low.find(m);
        if (p != std::string::npos && p >= 4 && p < cut_pos) cut_pos = p;
    };
    trim_marker("uhdpaper.com");
    trim_marker("wallhaven-");
    trim_marker("wallhaven_");
    trim_marker("-4k-wallpaper");
    trim_marker("_4k_wallpaper");
    trim_marker("-wallpaper");
    trim_marker("_wallpaper");
    trim_marker("-3840x2160");
    trim_marker("_3840x2160");
    trim_marker("-2560x1440");
    trim_marker("_2560x1440");
    trim_marker("-1920x1080");
    trim_marker("_1920x1080");
    trim_marker("-1920x1200");
    trim_marker("_1920x1200");

    std::string trimmed = std::string(stem_sv.substr(0, cut_pos));
    while (!trimmed.empty() && (trimmed.back() == '-' || trimmed.back() == '_' || trimmed.back() == ' ')) {
        trimmed.pop_back();
    }
    // Strip trailing numeric wallpaper ID like -25100 or _1920x1200
    auto strip_trailing_digits = [](std::string& s) {
        size_t end = s.size();
        size_t p = end;
        while (p > 0 && s[p - 1] >= '0' && s[p - 1] <= '9') --p;
        size_t dlen = end - p;
        if (dlen >= 4 && dlen <= 6 && p > 4 && (s[p - 1] == '-' || s[p - 1] == '_')) {
            s.resize(p - 1);
        }
    };
    strip_trailing_digits(trimmed);

    std::string s = normalize(trimmed);
    if (s.empty()) s = normalize(stem_sv);
    if (s.size() > 22) {
        std::string cut = s.substr(0, 22);
        while (!cut.empty() && cut.back() == '_') cut.pop_back();
        size_t us = cut.rfind('_');
        if (us != std::string::npos && us >= 10) cut.resize(us);
        s = cut.empty() ? s.substr(0, 22) : cut;
    }
    return s.empty() ? "WALLPAPER" : s;
}

AccentTriplet extract_dominant_accent(const std::string& thumb_path, const ToolsAvail& tools) {
    static const AccentTriplet kMono{"#CBD5E1", "#475569", "#09090b"};
    if (!tools.has_magick || thumb_path.empty()) return kMono;

    CmdResult r = run_cmd({
        "magick", thumb_path + "[0]",
        "-resize", "96x96!", "-colorspace", "sRGB", "-depth", "8", "rgb:-"
    }, 5000, true);

    constexpr size_t kPixels = 96 * 96;
    if (r.exit_code != 0 || r.out.size() < kPixels * 3) return kMono;

    constexpr int kBins = 36;
    std::array<double, kBins> b_w{}, b_cos{}, b_sin{}, b_s{}, b_l{};
    size_t vivid_count = 0;

    const auto* raw = reinterpret_cast<const uint8_t*>(r.out.data());
    constexpr double kTwoPi = 6.28318530717958647692;
    for (size_t i = 0; i < kPixels; ++i) {
        double rf = raw[i * 3] / 255.0;
        double gf = raw[i * 3 + 1] / 255.0;
        double bf = raw[i * 3 + 2] / 255.0;
        Hsv hsv = rgb_to_hsv_full(rf, gf, bf);
        if (hsv.v < 0.22) continue;
        if (hsv.v > 0.94 && hsv.s < 0.15) continue;
        if (hsv.s < 0.20) continue;

        ++vivid_count;
        double w = std::pow(hsv.s, 1.6) * (0.5 + 0.5 * hsv.v);
        int bi = static_cast<int>(hsv.h * kBins) % kBins;
        double ang = hsv.h * kTwoPi;
        Hls hls = rgb_to_hls_full(rf, gf, bf);

        b_w[bi] += w;
        b_cos[bi] += std::cos(ang) * w;
        b_sin[bi] += std::sin(ang) * w;
        b_s[bi] += hls.s * w;
        b_l[bi] += hls.l * w;
    }

    if (vivid_count < (kPixels * 25) / 1000) return kMono;

    int best_bin = 0;
    double best_score = -1.0;
    for (int i = 0; i < kBins; ++i) {
        double sc = b_w[(i + kBins - 1) % kBins] * 0.55 + b_w[i] + b_w[(i + 1) % kBins] * 0.55;
        if (sc > best_score) {
            best_score = sc;
            best_bin = i;
        }
    }

    double w_sum = 0.0, cos_sum = 0.0, sin_sum = 0.0, s_sum = 0.0, l_sum = 0.0;
    for (int d = -1; d <= 1; ++d) {
        int j = (best_bin + d + kBins) % kBins;
        w_sum += b_w[j];
        cos_sum += b_cos[j];
        sin_sum += b_sin[j];
        s_sum += b_s[j];
        l_sum += b_l[j];
    }
    if (w_sum <= 1e-6) return kMono;

    double hue = std::fmod(std::atan2(sin_sum, cos_sum) / kTwoPi + 1.0, 1.0);
    double ui_s = std::clamp(s_sum / w_sum, 0.48, 0.92);
    double ui_l = std::clamp(l_sum / w_sum, 0.50, 0.70);
    Rgb acc_rgb = hls_to_rgb(hue, ui_l, ui_s);

    double dk_s = std::max(0.35, ui_s * 0.85);
    double dk_l = std::max(0.20, ui_l * 0.42);
    Rgb dk_rgb = hls_to_rgb(hue, dk_l, dk_s);

    return {
        rgb_to_hex(acc_rgb.r, acc_rgb.g, acc_rgb.b),
        rgb_to_hex(dk_rgb.r, dk_rgb.g, dk_rgb.b),
        wcag_contrast_hex(acc_rgb)
    };
}

bool file_nonempty(const std::string& p) {
    struct stat st{};
    return ::stat(p.c_str(), &st) == 0 && st.st_size > 0;
}

std::string to_lower_ascii(std::string_view sv) {
    std::string out(sv);
    for (char& c : out) if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    return out;
}

// ============================================================================
// --scan <dir1> [dir2 ...]
// ============================================================================
int cmd_scan(int argc, char** argv) {
    static const std::unordered_set<std::string_view> kImgExts = {".jpg", ".jpeg", ".png", ".webp", ".gif"};
    static const std::unordered_set<std::string_view> kVidExts = {".mp4", ".mkv", ".webm", ".mov"};

    const fs::path cache_dir = fs::path(home_dir()) / ".cache" / "devx-wall-thumbs";
    const fs::path meta_v3_path = fs::path(home_dir()) / ".cache" / "devx-wall-meta-v3.json";
    const fs::path meta_v2_path = fs::path(home_dir()) / ".cache" / "devx-wall-meta-v2.json";
    const fs::path legacy_index_path = cache_dir / "index.json";
    const fs::path public_index_path = fs::path(home_dir()) / ".cache" / "devx-wall-index.json";

    std::error_code ec;
    fs::create_directories(cache_dir, ec);

    // Load cached metadata (prefer v3, fallback to v2 / legacy v4)
    std::unordered_map<std::string, json> cached_by_path;
    bool loaded_v3 = false;
    auto load_cache = [&](const fs::path& p, int expect_ver) -> bool {
        std::ifstream ifs(p);
        if (!ifs) return false;
        json data = json::parse(ifs, nullptr, false);
        if (!data.is_object() || data.value("version", 0) != expect_ver || !data.contains("items") || !data["items"].is_array()) {
            return false;
        }
        for (auto& it : data["items"]) {
            if (it.is_object() && it.contains("path") && it["path"].is_string()) {
                cached_by_path.emplace(it["path"].get<std::string>(), std::move(it));
            }
        }
        return true;
    };
    loaded_v3 = load_cache(meta_v3_path, 3);
    if (!loaded_v3) {
        if (!load_cache(meta_v2_path, 2)) load_cache(legacy_index_path, 4);
    }

    // Discover files up to depth 3 (supports categorized subfolders)
    struct FileJob {
        std::string path;
        std::string category;
        bool in_live = false;
        bool is_video = false;
        int64_t mtime_ns = 0;
        int64_t size = 0;
    };

    std::unordered_set<std::string> seen_real;
    std::vector<FileJob> jobs;

    for (int i = 2; i < argc; ++i) {
        std::string raw = expand_tilde(argv[i]);
        while (raw.size() > 1 && raw.back() == '/') raw.pop_back();
        fs::path root_dir(raw);
        if (!fs::is_directory(root_dir, ec)) continue;

        bool is_live_root = to_lower_ascii(root_dir.filename().string()).find("live") != std::string::npos;

        fs::recursive_directory_iterator it(root_dir, fs::directory_options::skip_permission_denied, ec);
        fs::recursive_directory_iterator end;
        if (ec) { ec.clear(); continue; }
        for (; it != end; it.increment(ec)) {
            if (ec) { ec.clear(); continue; }
            const fs::path p = it->path();
            const std::string fname = p.filename().string();
            if (fname.empty() || fname[0] == '.' || fname.find(".tmp.") != std::string::npos) {
                std::error_code dir_ec;
                if (it->is_directory(dir_ec)) it.disable_recursion_pending();
                continue;
            }
            std::error_code type_ec;
            if (it->is_directory(type_ec)) {
                if (it.depth() >= 2) it.disable_recursion_pending();
                continue;
            }
            if (type_ec) continue;
            bool is_reg = it->is_regular_file(type_ec);
            if (type_ec) type_ec.clear();
            bool is_sym = !is_reg && it->is_symlink(type_ec);
            if (!is_reg && !is_sym) continue;

            std::string ext = to_lower_ascii(p.extension().string());
            bool is_vid = kVidExts.count(ext) > 0;
            bool is_img = !is_vid && (kImgExts.count(ext) > 0);
            if (!is_img && !is_vid) continue;

            std::string full_p = p.string();
            struct stat st{};
            if (::stat(full_p.c_str(), &st) != 0 || !S_ISREG(st.st_mode)) continue;

            fs::path canon = fs::weakly_canonical(p, ec);
            std::string key_real = ec ? full_p : canon.string();
            ec.clear();
            if (!seen_real.insert(key_real).second) continue;

            bool in_live = is_live_root;
            std::string category;
            fs::path rel = fs::relative(p.parent_path(), root_dir, ec);
            if (!ec) {
                std::string rel_str = rel.string();
                if (rel_str != "." && !rel_str.empty()) {
                    if (to_lower_ascii(rel_str).find("live") != std::string::npos) in_live = true;
                    category = to_upper_ascii((*rel.begin()).string());
                }
            }
            ec.clear();
            if (in_live) category = "LIVE";

            int64_t mtime_ns = static_cast<int64_t>(st.st_mtim.tv_sec) * 1000000000LL + static_cast<int64_t>(st.st_mtim.tv_nsec);
            jobs.push_back({std::move(full_p), std::move(category), in_live, is_vid, mtime_ns, static_cast<int64_t>(st.st_size)});
        }
    }

    std::sort(jobs.begin(), jobs.end(), [](const FileJob& a, const FileJob& b) { return a.path < b.path; });

    std::vector<json> results(jobs.size());
    std::vector<size_t> miss_indices;
    miss_indices.reserve(jobs.size());
    bool meta_dirty = !loaded_v3;

    for (size_t i = 0; i < jobs.size(); ++i) {
        const auto& j = jobs[i];
        auto cit = cached_by_path.find(j.path);
        if (cit != cached_by_path.end()) {
            const json& ce = cit->second;
            std::string tp = ce.value("thumbPath", std::string());
            if (!ce.value("broken", true) &&
                ce.value("mtime_ns", int64_t(-1)) == j.mtime_ns &&
                ce.value("size", int64_t(-1)) == j.size &&
                !tp.empty() && file_nonempty(tp) &&
                ce.value("thumbVer", 0) >= 4 &&
                ce.contains("palette") && ce["palette"].is_array() && !ce["palette"].empty() &&
                ce.contains("accentColor") && ce["accentColor"].is_string() &&
                ce.contains("accentDark") && ce["accentDark"].is_string() &&
                ce.contains("accentContrast") && ce["accentContrast"].is_string() &&
                ce.contains("displayTitle") && ce["displayTitle"].is_string() &&
                ce.value("category", std::string("__NONE__")) == j.category &&
                ce.contains("isLive")) {
                json entry = ce;
                if (!entry.contains("labPalette") || !entry["labPalette"].is_array()) {
                    entry["labPalette"] = palette_to_lab_json(entry["palette"]);
                    meta_dirty = true;
                }
                results[i] = std::move(entry);
                continue;
            }
        }
        miss_indices.push_back(i);
    }

    if (!miss_indices.empty()) {
        meta_dirty = true;
        ToolsAvail tools;
        tools.has_magick = which_exists("magick");
        tools.has_ffmpeg = which_exists("ffmpeg");
        tools.has_ffprobe = which_exists("ffprobe");
        tools.has_ffmpegthumb = which_exists("ffmpegthumbnailer");

        std::atomic<size_t> next_idx{0};
        unsigned int n_threads = std::min<unsigned int>(6u, std::max<unsigned int>(2u, std::thread::hardware_concurrency()));
        n_threads = std::min<unsigned int>(n_threads, static_cast<unsigned int>(miss_indices.size()));

        auto worker = [&]() {
            while (true) {
                size_t k = next_idx.fetch_add(1, std::memory_order_relaxed);
                if (k >= miss_indices.size()) break;
                const size_t idx = miss_indices[k];
                const auto& job = jobs[idx];

                std::string key_src = job.path + ":" + std::to_string(job.mtime_ns) + ":" + std::to_string(job.size);
                std::string thumb_p = (cache_dir / (md5_hex(key_src) + ".webp")).string();

                int w = 0, h = 0;
                bool is_anim = false;
                bool broken = false;

                if (job.is_video) {
                    double dur_sec = 0.0;
                    if (tools.has_ffprobe) {
                        CmdResult pr = run_cmd({
                            "ffprobe", "-v", "error", "-select_streams", "v:0",
                            "-show_entries", "stream=width,height:format=duration",
                            "-of", "default=noprint_wrappers=1", job.path
                        }, 8000, true);
                        if (pr.exit_code == 0) {
                            size_t lpos = 0;
                            while (lpos < pr.out.size()) {
                                size_t nl = pr.out.find('\n', lpos);
                                std::string line = (nl == std::string::npos) ? pr.out.substr(lpos) : pr.out.substr(lpos, nl - lpos);
                                lpos = (nl == std::string::npos) ? pr.out.size() : nl + 1;
                                if (line.rfind("width=", 0) == 0) w = std::atoi(line.c_str() + 6);
                                else if (line.rfind("height=", 0) == 0) h = std::atoi(line.c_str() + 7);
                                else if (line.rfind("duration=", 0) == 0) dur_sec = std::atof(line.c_str() + 9);
                            }
                        }
                    }
                    double seek_sec = (dur_sec > 2.0) ? std::clamp(dur_sec * 0.35, 1.0, 15.0) : 1.0;
                    char seek_buf[32];
                    std::snprintf(seek_buf, sizeof(seek_buf), "%.2f", seek_sec);
                    bool ok = false;
                    const std::string tmp_thumb = (cache_dir / (md5_hex(key_src) + ".tmp." + std::to_string(getpid()) + ".webp")).string();
                    if (tools.has_ffmpeg) {
                        CmdResult fr1 = run_cmd({
                            "ffmpeg", "-y", "-ss", seek_buf, "-i", job.path, "-frames:v", "1",
                            "-vf", "scale='min(1920,iw)':-2:flags=lanczos", "-c:v", "libwebp", "-q:v", "88", tmp_thumb
                        }, 12000, false);
                        ok = (fr1.exit_code == 0 && file_nonempty(tmp_thumb));
                        if (!ok) {
                            std::error_code rm_ec;
                            fs::remove(tmp_thumb, rm_ec);
                            CmdResult fr2 = run_cmd({
                                "ffmpeg", "-y", "-ss", "00:00:00", "-i", job.path, "-frames:v", "1",
                                "-vf", "scale='min(1920,iw)':-2:flags=lanczos", "-c:v", "libwebp", "-q:v", "88", tmp_thumb
                            }, 12000, false);
                            ok = (fr2.exit_code == 0 && file_nonempty(tmp_thumb));
                        }
                    }
                    if (!ok && tools.has_ffmpegthumb) {
                        const std::string tmp_jpg = (cache_dir / (md5_hex(key_src) + ".tmp." + std::to_string(getpid()) + ".jpg")).string();
                        std::error_code rm_ec;
                        fs::remove(tmp_thumb, rm_ec);
                        fs::remove(tmp_jpg, rm_ec);
                        CmdResult ft = run_cmd({"ffmpegthumbnailer", "-i", job.path, "-o", tmp_jpg, "-s", "1280", "-t", "35%", "-q", "9"}, 12000, false);
                        if (ft.exit_code == 0 && file_nonempty(tmp_jpg) && tools.has_magick) {
                            CmdResult mc = run_cmd({"magick", tmp_jpg, "-quality", "88", tmp_thumb}, 8000, false);
                            ok = (mc.exit_code == 0 && file_nonempty(tmp_thumb));
                        }
                        fs::remove(tmp_jpg, rm_ec);
                    }
                    if (ok) {
                        std::error_code mv_ec;
                        fs::rename(tmp_thumb, thumb_p, mv_ec);
                        if (mv_ec) {
                            ok = false;
                            std::error_code rm_ec;
                            fs::remove(tmp_thumb, rm_ec);
                        }
                    } else {
                        std::error_code rm_ec;
                        fs::remove(tmp_thumb, rm_ec);
                    }
                    broken = !ok;
                } else {
                    if (tools.has_magick) {
                        CmdResult idr = run_cmd({"magick", "identify", "-format", "%w %h %n\n", job.path}, 5000, true);
                        if (idr.exit_code == 0 && !idr.out.empty()) {
                            int n_frames = 1;
                            std::sscanf(idr.out.c_str(), "%d %d %d", &w, &h, &n_frames);
                            is_anim = n_frames > 1;
                        }
                        const std::string tmp_thumb = (cache_dir / (md5_hex(key_src) + ".tmp." + std::to_string(getpid()) + ".webp")).string();
                        CmdResult mr = run_cmd({
                            "magick", job.path + "[0]", "-auto-orient", "-thumbnail", "480x270^",
                            "-gravity", "center", "-extent", "480x270", "-strip", "-quality", "86", tmp_thumb
                        }, 6000, false);
                        std::error_code mv_ec;
                        if (mr.exit_code == 0 && file_nonempty(tmp_thumb)) {
                            fs::rename(tmp_thumb, thumb_p, mv_ec);
                            broken = static_cast<bool>(mv_ec);
                            if (mv_ec) fs::remove(tmp_thumb, mv_ec);
                        } else {
                            fs::remove(tmp_thumb, mv_ec);
                            broken = true;
                        }
                    } else {
                        broken = true;
                    }
                }

                std::vector<std::string> pal = broken ? std::vector<std::string>{"#F43F5E"}
                                                      : extract_expressive_palette(thumb_p, tools);
                AccentTriplet dom = broken ? AccentTriplet{"#F43F5E", "#5C1B26", "#fafafa"}
                                           : extract_dominant_accent(thumb_p, tools);
                json jpal = pal;
                std::string final_thumb = (!broken && file_nonempty(thumb_p)) ? thumb_p : (job.is_video ? std::string("") : job.path);

                fs::path jp(job.path);
                std::string ext_up = jp.extension().string();
                if (!ext_up.empty() && ext_up[0] == '.') ext_up.erase(0, 1);
                ext_up = to_upper_ascii(ext_up);
                std::string fname_up = to_upper_ascii(jp.filename().string());
                std::string stem_str = jp.stem().string();
                std::string title_up = to_upper_ascii(stem_str);
                std::string display_title = clean_display_title(stem_str);

                results[idx] = json{
                    {"path", job.path},
                    {"thumbPath", final_thumb},
                    {"thumbVer", 4},
                    {"mtime_ns", job.mtime_ns},
                    {"size", job.size},
                    {"sizeHuman", human_size(job.size)},
                    {"ext", ext_up},
                    {"filename", fname_up},
                    {"title", title_up},
                    {"displayTitle", display_title},
                    {"category", job.category},
                    {"w", w},
                    {"h", h},
                    {"isVideo", job.is_video},
                    {"isAnimated", is_anim},
                    {"isLive", job.in_live || job.is_video || is_anim},
                    {"broken", broken},
                    {"palette", jpal},
                    {"labPalette", palette_to_lab_json(jpal)},
                    {"accentColor", dom.color},
                    {"accentDark", dom.dark},
                    {"accentContrast", dom.contrast},
                    {"dominantAccent", dom.color}
                };
            }
        };

        std::vector<std::thread> pool;
        pool.reserve(n_threads);
        for (unsigned int t = 0; t < n_threads; ++t) pool.emplace_back(worker);
        for (auto& th : pool) th.join();
    }

    // Build CIELAB filter clusters (top 12)
    struct Cluster {
        Lab lab;
        double r, g, b;
        double w_sum;
        std::unordered_set<std::string> walls;
    };
    std::vector<Cluster> clusters;
    for (const auto& wp : results) {
        if (!wp.is_object() || wp.value("broken", false)) continue;
        const std::string& wpath = wp["path"].get_ref<const std::string&>();
        const auto& pal = wp["palette"];
        const auto& labs = wp["labPalette"];
        for (size_t idx = 0; idx < pal.size(); ++idx) {
            if (!pal[idx].is_string()) continue;
            Rgb c = hex_to_rgb(pal[idx].get_ref<const std::string&>());
            Lab lab = (idx < labs.size() && labs[idx].is_array() && labs[idx].size() >= 3)
                      ? Lab{labs[idx][0].get<double>(), labs[idx][1].get<double>(), labs[idx][2].get<double>()}
                      : rgb_to_lab(c.r, c.g, c.b);
            double weight = (idx == 0) ? 2.0 : 1.0;
            Cluster* best = nullptr;
            double best_d2 = 26.0 * 26.0;
            for (auto& cl : clusters) {
                double d2 = lab_dist_sq(lab, cl.lab);
                if (d2 < best_d2) { best_d2 = d2; best = &cl; }
            }
            if (best) {
                double tot = best->w_sum + weight;
                best->lab.L = (best->lab.L * best->w_sum + lab.L * weight) / tot;
                best->lab.a = (best->lab.a * best->w_sum + lab.a * weight) / tot;
                best->lab.b = (best->lab.b * best->w_sum + lab.b * weight) / tot;
                best->r = (best->r * best->w_sum + c.r * weight) / tot;
                best->g = (best->g * best->w_sum + c.g * weight) / tot;
                best->b = (best->b * best->w_sum + c.b * weight) / tot;
                best->w_sum = tot;
                best->walls.insert(wpath);
            } else {
                Cluster cl{lab, double(c.r), double(c.g), double(c.b), weight, {}};
                cl.walls.insert(wpath);
                clusters.push_back(std::move(cl));
            }
        }
    }

    std::sort(clusters.begin(), clusters.end(), [](const Cluster& a, const Cluster& b) {
        if (a.walls.size() != b.walls.size()) return a.walls.size() > b.walls.size();
        auto sa = rgb_to_sv(int(std::round(a.r)), int(std::round(a.g)), int(std::round(a.b))).first;
        auto sb = rgb_to_sv(int(std::round(b.r)), int(std::round(b.g)), int(std::round(b.b))).first;
        if (std::abs(sa - sb) > 1e-6) return sa > sb;
        return a.w_sum > b.w_sum;
    });

    json jclusters = json::array();
    size_t cl_lim = std::min<size_t>(12, clusters.size());
    for (size_t i = 0; i < cl_lim; ++i) {
        const auto& cl = clusters[i];
        int cr = int(std::round(cl.r)), cg = int(std::round(cl.g)), cb = int(std::round(cl.b));
        Lab cl_lab = rgb_to_lab(cr, cg, cb);
        jclusters.push_back({
            {"id", "c" + std::to_string(i)},
            {"hex", rgb_to_hex(cr, cg, cb)},
            {"count", cl.walls.size()},
            {"lab", {std::round(cl_lab.L * 100.0) / 100.0,
                     std::round(cl_lab.a * 100.0) / 100.0,
                     std::round(cl_lab.b * 100.0) / 100.0}}
        });
    }

    std::unordered_set<std::string> cat_set;
    for (const auto& wp : results) {
        if (!wp.is_object()) continue;
        std::string c = wp.value("category", std::string());
        if (!c.empty()) cat_set.insert(std::move(c));
    }
    std::vector<std::string> sorted_cats(cat_set.begin(), cat_set.end());
    std::sort(sorted_cats.begin(), sorted_cats.end());
    json jcats = json::array();
    jcats.push_back("ALL");
    for (const auto& c : sorted_cats) jcats.push_back(c);

    json jwalls = results;
    json payload{{"wallpapers", jwalls}, {"filterClusters", jclusters}, {"categories", jcats}};
    std::string out_str = payload.dump();

    if (meta_dirty || cached_by_path.size() != results.size()) {
        json meta_obj{{"version", 3}, {"items", jwalls}};
        atomic_write_file(meta_v3_path, meta_obj.dump());
    }
    atomic_write_file(public_index_path, out_str);

    std::cout << out_str << '\n';
    return 0;
}

// ============================================================================
// --save-json-stdin <path>
// ============================================================================
int cmd_save_json_stdin(int argc, char** argv) {
    if (argc < 3) {
        std::cout << "{\"ok\":false,\"error\":\"missing path\"}\n";
        return 1;
    }
    std::string raw;
    if (!std::getline(std::cin, raw)) raw.clear();
    json parsed = json::parse(raw, nullptr, false);
    if (parsed.is_discarded()) {
        std::cout << "{\"ok\":false,\"error\":\"invalid json\"}\n";
        return 1;
    }
    fs::path dst(expand_tilde(argv[2]));
    bool ok = atomic_write_file(dst, parsed.dump());
    std::cout << (ok ? "{\"ok\":true}\n" : "{\"ok\":false}\n");
    return ok ? 0 : 1;
}

// ============================================================================
// --trash <filePath> [thumbPath]
// ============================================================================
int cmd_trash(int argc, char** argv) {
    if (argc < 3) {
        std::cout << "{\"ok\":false}\n";
        return 1;
    }
    std::string file_path = expand_tilde(argv[2]);
    std::string thumb_path = (argc >= 4) ? expand_tilde(argv[3]) : std::string();

    bool trashed = false;
    if (which_exists("gio")) {
        CmdResult r = run_cmd({"gio", "trash", file_path}, 5000, false);
        trashed = (r.exit_code == 0);
    }
    if (!trashed) {
        std::error_code ec;
        fs::path src(file_path);
        fs::path trash_files = fs::path(home_dir()) / ".local/share/Trash/files";
        fs::create_directories(trash_files, ec);
        fs::path dst = trash_files / src.filename();
        if (fs::exists(dst, ec)) {
            dst = trash_files / (src.stem().string() + "_" + std::to_string(::getpid()) + src.extension().string());
        }
        fs::rename(src, dst, ec);
        if (ec) {
            ec.clear();
            fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec);
            if (!ec) {
                fs::remove(src, ec);
                trashed = !ec;
            }
        } else {
            trashed = true;
        }
        if (!trashed) {
            ec.clear();
            fs::remove(src, ec);
            trashed = !ec;
        }
    }

    if (!thumb_path.empty() && thumb_path != file_path) {
        std::error_code ec;
        fs::remove(thumb_path, ec);
    }
    std::cout << (trashed ? "{\"ok\":true}\n" : "{\"ok\":false}\n");
    return trashed ? 0 : 1;
}

// ============================================================================
// --copy-text-stdin (double-fork wl-copy without blocking)
// ============================================================================
int cmd_copy_text_stdin() {
    std::string data;
    if (!std::getline(std::cin, data)) return 0;
    if (data.empty() || !which_exists("wl-copy")) return 0;

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return 1;

    pid_t pid1 = ::fork();
    if (pid1 < 0) {
        ::close(pipefd[0]); ::close(pipefd[1]);
        return 1;
    }
    if (pid1 == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 == 0) {
            ::dup2(pipefd[0], STDIN_FILENO);
            ::close(pipefd[0]);
            ::close(pipefd[1]);
            int dn = ::open("/dev/null", O_WRONLY);
            if (dn >= 0) {
                ::dup2(dn, STDOUT_FILENO);
                ::dup2(dn, STDERR_FILENO);
                if (dn > 2) ::close(dn);
            }
            ::execlp("wl-copy", "wl-copy", nullptr);
            _exit(127);
        }
        _exit(0);
    }
    ::close(pipefd[0]);
    const char* p = data.data();
    size_t left = data.size();
    while (left > 0) {
        ssize_t n = ::write(pipefd[1], p, left);
        if (n < 0) {
            if (errno == EINTR) continue;
            break;
        }
        p += n;
        left -= static_cast<size_t>(n);
    }
    ::close(pipefd[1]);
    int st = 0;
    while (::waitpid(pid1, &st, 0) < 0 && errno == EINTR) {}
    return 0;
}

// ============================================================================
// --crop <path> <w> <h>
// ============================================================================
int cmd_crop(int argc, char** argv) {
    if (argc < 5) return 1;
    std::string src = expand_tilde(argv[2]);
    int tw = std::max(1, std::atoi(argv[3]));
    int th = std::max(1, std::atoi(argv[4]));

    fs::path sp(src);
    std::string ext = sp.extension().string();
    if (to_lower_ascii(ext) == ".gif") ext = ".png";
    fs::path dst = sp.parent_path() / (sp.stem().string() + "_" + std::to_string(tw) + "x" + std::to_string(th) + ext);
    fs::path tmp = dst;
    tmp += ".tmp." + std::to_string(::getpid()) + ext;

    if (!which_exists("magick")) return 1;
    std::string geom = std::to_string(tw) + "x" + std::to_string(th);
    CmdResult r = run_cmd({
        "magick", src + "[0]", "-gravity", "center",
        "-resize", geom + "^", "-extent", geom, "-quality", "95", tmp.string()
    }, 10000, false);

    std::error_code ec;
    if (r.exit_code == 0 && file_nonempty(tmp.string())) {
        fs::rename(tmp, dst, ec);
        if (!ec) {
            std::cout << dst.string() << '\n';
            return 0;
        }
    }
    fs::remove(tmp, ec);
    return 1;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    ::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cout << "{\"wallpapers\":[],\"filterClusters\":[]}\n";
        return 0;
    }

    std::string_view cmd(argv[1]);
    if (cmd == "--scan") return cmd_scan(argc, argv);
    if (cmd == "--save-json-stdin") return cmd_save_json_stdin(argc, argv);
    if (cmd == "--trash") return cmd_trash(argc, argv);
    if (cmd == "--copy-text-stdin") return cmd_copy_text_stdin();
    if (cmd == "--crop") return cmd_crop(argc, argv);

    // Fallback: treat args as scan directories (1-to-1 compatibility)
    return cmd_scan(argc, argv);
}
