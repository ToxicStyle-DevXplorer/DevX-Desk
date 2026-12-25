#include <algorithm>
#include <array>
#include <atomic>
#include <cctype>
#include <cerrno>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <future>
#include <iostream>
#include <mutex>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

static std::atomic<pid_t> g_cava_child{-1};
static std::string g_cava_cfg_path;

static void cava_sig_handler(int) {
    pid_t p = g_cava_child.load(std::memory_order_relaxed);
    if (p > 0) {
        kill(-p, SIGTERM);
        kill(p, SIGTERM);
    }
    if (!g_cava_cfg_path.empty()) {
        unlink(g_cava_cfg_path.c_str());
    }
    _exit(0);
}

static std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && *h) ? std::string(h) : std::string("/tmp");
}

static std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        out.push_back(static_cast<char>(std::tolower(c)));
    }
    return out;
}

static std::string to_upper_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        out.push_back(static_cast<char>(std::toupper(c)));
    }
    return out;
}

static std::string trim_sv(std::string_view sv) {
    size_t a = 0, b = sv.size();
    while (a < b && std::isspace(static_cast<unsigned char>(sv[a]))) ++a;
    while (b > a && std::isspace(static_cast<unsigned char>(sv[b - 1]))) --b;
    return std::string(sv.substr(a, b - a));
}

static bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view path_sv(path_env);
    size_t start = 0;
    std::string cand;
    while (start <= path_sv.size()) {
        size_t sep = path_sv.find(':', start);
        std::string_view dir = (sep == std::string_view::npos)
                                   ? path_sv.substr(start)
                                   : path_sv.substr(start, sep - start);
        cand.clear();
        if (dir.empty()) {
            cand.assign(".");
        } else {
            cand.assign(dir);
        }
        if (!cand.empty() && cand.back() != '/') cand.push_back('/');
        cand.append(exe);
        if (access(cand.c_str(), X_OK) == 0) return true;
        if (sep == std::string_view::npos) break;
        start = sep + 1;
    }
    return false;
}

// Lightweight SHA-1 matching hashlib.sha1().hexdigest() 1-to-1
static std::string sha1_hex(std::string_view data) {
    uint32_t h0 = 0x67452301u;
    uint32_t h1 = 0xEFCDAB89u;
    uint32_t h2 = 0x98BADCFEu;
    uint32_t h3 = 0x10325476u;
    uint32_t h4 = 0xC3D2E1F0u;

    uint64_t bit_len = static_cast<uint64_t>(data.size()) * 8ULL;
    size_t padded_len = ((data.size() + 9 + 63) / 64) * 64;
    std::vector<uint8_t> msg(padded_len, 0);
    std::memcpy(msg.data(), data.data(), data.size());
    msg[data.size()] = 0x80;
    for (int i = 0; i < 8; ++i) {
        msg[padded_len - 1 - i] = static_cast<uint8_t>((bit_len >> (i * 8)) & 0xFFu);
    }

    auto rol = [](uint32_t v, int bits) -> uint32_t {
        return (v << bits) | (v >> (32 - bits));
    };

    uint32_t w[80];
    for (size_t off = 0; off < padded_len; off += 64) {
        for (int i = 0; i < 16; ++i) {
            w[i] = (static_cast<uint32_t>(msg[off + i * 4]) << 24) |
                   (static_cast<uint32_t>(msg[off + i * 4 + 1]) << 16) |
                   (static_cast<uint32_t>(msg[off + i * 4 + 2]) << 8) |
                   (static_cast<uint32_t>(msg[off + i * 4 + 3]));
        }
        for (int i = 16; i < 80; ++i) {
            w[i] = rol(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
        }
        uint32_t a = h0, b = h1, c = h2, d = h3, e = h4;
        for (int i = 0; i < 80; ++i) {
            uint32_t f, k;
            if (i < 20) {
                f = (b & c) | ((~b) & d);
                k = 0x5A827999u;
            } else if (i < 40) {
                f = b ^ c ^ d;
                k = 0x6ED9EBA1u;
            } else if (i < 60) {
                f = (b & c) | (b & d) | (c & d);
                k = 0x8F1BBCDCu;
            } else {
                f = b ^ c ^ d;
                k = 0xCA62C1D6u;
            }
            uint32_t temp = rol(a, 5) + f + e + k + w[i];
            e = d;
            d = c;
            c = rol(b, 30);
            b = a;
            a = temp;
        }
        h0 += a;
        h1 += b;
        h2 += c;
        h3 += d;
        h4 += e;
    }

    static constexpr char hex[] = "0123456789abcdef";
    std::string out(40, '0');
    uint32_t hs[5] = {h0, h1, h2, h3, h4};
    for (int i = 0; i < 5; ++i) {
        for (int j = 0; j < 8; ++j) {
            out[i * 8 + j] = hex[(hs[i] >> ((7 - j) * 4)) & 0xFu];
        }
    }
    return out;
}

static bool write_file_atomic(const fs::path& dst, std::string_view content) {
    std::error_code ec;
    if (dst.has_parent_path()) {
        fs::create_directories(dst.parent_path(), ec);
    }
    std::string tmp_path = dst.string() + ".tmp." + std::to_string(getpid());
    int fd = open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) return false;
    const char* ptr = content.data();
    size_t rem = content.size();
    bool ok = true;
    while (rem > 0) {
        ssize_t n = write(fd, ptr, rem);
        if (n < 0) {
            if (errno == EINTR) continue;
            ok = false;
            break;
        }
        ptr += n;
        rem -= static_cast<size_t>(n);
    }
    if (ok) {
        fsync(fd);
    }
    close(fd);
    if (!ok) {
        unlink(tmp_path.c_str());
        return false;
    }
    fs::rename(tmp_path, dst, ec);
    if (ec) {
        unlink(tmp_path.c_str());
        return false;
    }
    return true;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

static CmdResult run_cmd_capture(const std::vector<std::string>& args,
                                 int timeout_ms,
                                 size_t max_bytes = 64 * 1024 * 1024) {
    CmdResult res;
    if (args.empty()) return res;

    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return res;

    pid_t pid = fork();
    if (pid < 0) {
        close(pfd[0]);
        close(pfd[1]);
        return res;
    }
    if (pid == 0) {
        setpgid(0, 0);
        setenv("LC_ALL", "C", 1);
        dup2(pfd[1], STDOUT_FILENO);
        int devnull = open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            dup2(devnull, STDIN_FILENO);
            dup2(devnull, STDERR_FILENO);
            close(devnull);
        }
        close(pfd[0]);
        close(pfd[1]);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        execvp(argv[0], argv.data());
        _exit(127);
    }

    close(pfd[1]);
    fcntl(pfd[0], F_SETFL, O_NONBLOCK);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[16384];
    bool timed_out = false;
    bool eof = false;

    while (!eof) {
        auto now = std::chrono::steady_clock::now();
        int rem_ms = static_cast<int>(
            std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) {
            timed_out = true;
            break;
        }
        struct pollfd fds[1];
        fds[0].fd = pfd[0];
        fds[0].events = POLLIN | POLLHUP | POLLERR;
        int pr = poll(fds, 1, rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            break;
        }
        ssize_t n = read(pfd[0], buf, sizeof(buf));
        if (n > 0) {
            size_t avail = (res.out.size() < max_bytes) ? (max_bytes - res.out.size()) : 0;
            size_t take = std::min(avail, static_cast<size_t>(n));
            if (take > 0) res.out.append(buf, take);
        } else if (n == 0) {
            eof = true;
        } else if (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) {
            break;
        }
    }

    close(pfd[0]);
    if (timed_out) {
        kill(-pid, SIGKILL);
        kill(pid, SIGKILL);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(status)) {
        res.exit_code = WEXITSTATUS(status);
    }
    return res;
}

static int cmd_save_state(const std::string& state_path) {
    std::string payload((std::istreambuf_iterator<char>(std::cin)),
                        std::istreambuf_iterator<char>());
    if (payload.empty()) {
        std::cout << "{\"ok\":false,\"error\":\"empty payload\"}\n";
        return 1;
    }
    if (!write_file_atomic(fs::path(state_path), payload)) {
        std::cout << "{\"ok\":false,\"error\":\"write failed\"}\n";
        return 1;
    }
    std::cout << "{\"ok\":true}\n";
    return 0;
}

static int cmd_copy_text() {
    std::string text((std::istreambuf_iterator<char>(std::cin)),
                     std::istreambuf_iterator<char>());
    if (text.empty()) return 0;

    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return 1;

    pid_t pid = fork();
    if (pid < 0) {
        close(pfd[0]);
        close(pfd[1]);
        return 1;
    }
    if (pid == 0) {
        setsid();
        dup2(pfd[0], STDIN_FILENO);
        int devnull = open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            dup2(devnull, STDOUT_FILENO);
            dup2(devnull, STDERR_FILENO);
            close(devnull);
        }
        close(pfd[0]);
        close(pfd[1]);
        char* const argv[] = {const_cast<char*>("wl-copy"), nullptr};
        execvp("wl-copy", argv);
        _exit(127);
    }
    close(pfd[0]);
    const char* ptr = text.data();
    size_t rem = text.size();
    while (rem > 0) {
        ssize_t n = write(pfd[1], ptr, rem);
        if (n < 0) {
            if (errno == EINTR) continue;
            break;
        }
        ptr += n;
        rem -= static_cast<size_t>(n);
    }
    close(pfd[1]);
    // Do not block waiting for wl-copy daemon to exit (Wayland clipboard stays alive)
    return 0;
}

static int cmd_waveform(const std::string& path_str, int bars) {
    if (bars < 16 || bars > 512) bars = 160;
    fs::path cache_root = fs::path(get_home()) / ".cache" / "devx-music";
    fs::path wave_cache = cache_root / "wave";
    std::error_code ec;
    fs::create_directories(wave_cache, ec);

    struct stat st{};
    if (stat(path_str.c_str(), &st) != 0) {
        json res;
        res["ok"] = false;
        res["peaks"] = std::vector<double>(bars, 0.15);
        std::cout << res.dump() << '\n';
        return 0;
    }

    int64_t mtime_ns = static_cast<int64_t>(st.st_mtim.tv_sec) * 1000000000LL +
                       static_cast<int64_t>(st.st_mtim.tv_nsec);
    std::string key_input = path_str + "|" + std::to_string(st.st_size) + "|" +
                            std::to_string(mtime_ns) + "|" + std::to_string(bars);
    fs::path cache_file = wave_cache / (sha1_hex(key_input) + ".json");

    if (fs::exists(cache_file, ec)) {
        std::ifstream ifs(cache_file, std::ios::binary);
        if (ifs) {
            std::string cached((std::istreambuf_iterator<char>(ifs)),
                               std::istreambuf_iterator<char>());
            if (!cached.empty() && cached.front() == '{') {
                std::cout << cached;
                if (cached.back() != '\n') std::cout << '\n';
                return 0;
            }
        }
    }

    std::vector<double> peaks(bars, 0.15);
    CmdResult pcm = run_cmd_capture(
        {"ffmpeg", "-v", "error", "-i", path_str, "-ac", "1", "-ar", "8000", "-f", "s16le", "-"},
        18000, 48 * 1024 * 1024);

    size_t total = pcm.out.size() / 2;
    if (total >= static_cast<size_t>(bars)) {
        const auto* samples = reinterpret_cast<const int16_t*>(pcm.out.data());
        double step = static_cast<double>(total) / static_cast<double>(bars);
        std::vector<double> raw_vals(bars, 0.0);
        double mx = 0.0;
        for (int i = 0; i < bars; ++i) {
            size_t a = static_cast<size_t>(i * step);
            size_t b = std::min(total, std::max(a + 1, static_cast<size_t>((i + 1) * step)));
            size_t span = b - a;
            size_t stride = std::max<size_t>(1, span / 96);
            double sq_sum = 0.0;
            int32_t pk = 0;
            size_t cnt = 0;
            for (size_t j = a; j < b; j += stride) {
                int32_t v = samples[j];
                if (v < 0) v = -v;
                if (v > pk) pk = v;
                sq_sum += static_cast<double>(v) * static_cast<double>(v);
                ++cnt;
            }
            double rms = std::sqrt(sq_sum / static_cast<double>(std::max<size_t>(1, cnt))) / 32768.0;
            double pnorm = static_cast<double>(pk) / 32768.0;
            double val = rms * 0.55 + pnorm * 0.45;
            raw_vals[i] = val;
            if (val > mx) mx = val;
        }
        if (mx < 0.01) mx = 1.0;
        for (int i = 0; i < bars; ++i) {
            double norm = std::pow(raw_vals[i] / mx, 0.85);
            double clamped = std::max(0.06, std::min(1.0, norm));
            peaks[i] = std::round(clamped * 1000.0) / 1000.0;
        }
    }

    json res;
    res["ok"] = true;
    res["path"] = path_str;
    res["peaks"] = peaks;
    std::string dumped = res.dump();
    write_file_atomic(cache_file, dumped);
    std::cout << dumped << '\n';
    return 0;
}

static const std::unordered_set<std::string_view> kAudioExts = {
    ".flac", ".mp3", ".m4a", ".mp4", ".m4v", ".alac", ".ogg", ".opus",
    ".wav", ".aiff", ".aif", ".wv", ".ape", ".wma", ".mkv", ".webm", ".aac"
};

static const std::unordered_set<std::string_view> kVideoExts = {
    ".mp4", ".m4v", ".mkv", ".webm"
};

static bool has_word_ts(std::string_view s) {
    // Match <mm:ss> or <m:ss.xx>
    for (size_t i = 0; i + 5 < s.size(); ++i) {
        if (s[i] == '<' && std::isdigit(static_cast<unsigned char>(s[i + 1]))) {
            size_t j = i + 1;
            if (j < s.size() && std::isdigit(static_cast<unsigned char>(s[j]))) ++j;
            if (j < s.size() && std::isdigit(static_cast<unsigned char>(s[j]))) ++j;
            if (j < s.size() && s[j] == ':') {
                ++j;
                if (j + 1 < s.size() &&
                    std::isdigit(static_cast<unsigned char>(s[j])) &&
                    std::isdigit(static_cast<unsigned char>(s[j + 1]))) {
                    j += 2;
                    if (j < s.size() && (s[j] == '.' || s[j] == ':')) {
                        ++j;
                        while (j < s.size() && std::isdigit(static_cast<unsigned char>(s[j]))) ++j;
                    }
                    if (j < s.size() && s[j] == '>') return true;
                }
            }
        }
    }
    return false;
}

static bool has_lrc_ts(std::string_view s) {
    for (size_t i = 0; i + 5 < s.size(); ++i) {
        if (s[i] == '[' && std::isdigit(static_cast<unsigned char>(s[i + 1]))) {
            size_t j = i + 1;
            int digits = 0;
            while (j < s.size() && std::isdigit(static_cast<unsigned char>(s[j])) && digits < 2) {
                ++j;
                ++digits;
            }
            if (j < s.size() && s[j] == ':') {
                ++j;
                if (j + 1 < s.size() &&
                    std::isdigit(static_cast<unsigned char>(s[j])) &&
                    std::isdigit(static_cast<unsigned char>(s[j + 1]))) {
                    return true;
                }
            }
        }
    }
    return false;
}

static int parse_bpm_str(std::string_view s) {
    std::string trimmed = trim_sv(s);
    if (trimmed.empty()) return 0;
    size_t i = 0;
    while (i < trimmed.size() && (std::isdigit(static_cast<unsigned char>(trimmed[i])) || trimmed[i] == '.')) ++i;
    if (i == 0) return 0;
    try {
        double v = std::stod(trimmed.substr(0, i));
        int iv = static_cast<int>(std::lround(v));
        return (iv > 0 && iv < 400) ? iv : 0;
    } catch (...) {
        return 0;
    }
}

static int parse_track_num(std::string_view s) {
    size_t i = 0;
    while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i;
    int val = 0;
    bool any = false;
    while (i < s.size() && std::isdigit(static_cast<unsigned char>(s[i]))) {
        val = val * 10 + (s[i] - '0');
        any = true;
        ++i;
    }
    return any ? val : 0;
}

struct DirIndex {
    // lowercase filename -> full path
    std::unordered_map<std::string, std::string> files_lc;
    std::string sidecar_cover;
};

static DirIndex build_dir_index(const fs::path& dir) {
    DirIndex idx;
    std::error_code ec;
    static const std::array<std::string_view, 6> cover_names = {
        "cover", "folder", "front", "album", "artwork", "thumb"
    };
    static const std::array<std::string_view, 4> cover_exts = {
        ".jpg", ".jpeg", ".png", ".webp"
    };

    for (const auto& entry : fs::directory_iterator(dir, ec)) {
        if (ec) break;
        std::error_code fec;
        if (!entry.is_regular_file(fec)) continue;
        std::string fname = entry.path().filename().string();
        std::string flc = to_lower_ascii(fname);
        idx.files_lc.emplace(flc, entry.path().string());
    }
    for (auto cn : cover_names) {
        for (auto ce : cover_exts) {
            std::string key = std::string(cn) + std::string(ce);
            auto it = idx.files_lc.find(key);
            if (it != idx.files_lc.end()) {
                idx.sidecar_cover = it->second;
                return idx;
            }
        }
    }
    return idx;
}

static std::string find_sidecar(const DirIndex& didx,
                                const std::string& stem_lc,
                                const std::initializer_list<std::string_view>& suffixes) {
    for (auto suf : suffixes) {
        std::string key = stem_lc + std::string(suf);
        auto it = didx.files_lc.find(key);
        if (it != didx.files_lc.end()) return it->second;
    }
    return {};
}

static std::string read_small_text(const std::string& p) {
    std::ifstream ifs(p, std::ios::binary);
    if (!ifs) return {};
    std::string out(32768, '\0');
    ifs.read(out.data(), static_cast<std::streamsize>(out.size()));
    out.resize(static_cast<size_t>(ifs.gcount()));
    return out;
}

static std::string extract_cover_fast(const fs::path& p,
                                      const DirIndex& didx,
                                      const fs::path& cover_cache,
                                      int64_t size,
                                      int64_t mtime_ns,
                                      bool has_attached_pic) {
    std::string key_input = p.string() + "|" + std::to_string(size) + "|" + std::to_string(mtime_ns);
    std::string h = sha1_hex(key_input);
    std::error_code ec;
    for (const char* ext : {".jpg", ".png", ".webp"}) {
        fs::path cand = cover_cache / (h + ext);
        if (fs::exists(cand, ec) && fs::file_size(cand, ec) > 0) {
            return cand.string();
        }
    }

    if (has_attached_pic) {
        fs::path out_jpg = cover_cache / (h + ".jpg");
        CmdResult r = run_cmd_capture(
            {"ffmpeg", "-v", "error", "-y", "-i", p.string(),
             "-map", "0:v:0", "-frames:v", "1", "-q:v", "4", out_jpg.string()},
            4000, 1024);
        if (r.exit_code == 0 && fs::exists(out_jpg, ec) && fs::file_size(out_jpg, ec) > 0) {
            return out_jpg.string();
        }
        fs::remove(out_jpg, ec);
    }

    if (!didx.sidecar_cover.empty()) {
        return didx.sidecar_cover;
    }
    return {};
}

static json probe_track_cpp(const fs::path& p,
                            const DirIndex& didx,
                            const fs::path& cover_cache,
                            int64_t size,
                            int64_t mtime_ns) {
    std::string ext = to_lower_ascii(p.extension().string());
    std::string stem = p.stem().string();
    std::string title = stem;
    std::string artist;
    std::string album;
    std::string year;
    int track_num = 0;
    std::string codec = ext.empty() ? "AUDIO" : to_upper_ascii(ext.substr(1));
    int bit_depth = 0;
    double sample_rate = 0.0;
    int bitrate = 0;
    int duration_ms = 0;
    int bpm = 0;
    bool has_emb_lyrics = false;
    std::string emb_lyrics_kind;
    bool has_video = kVideoExts.count(ext) > 0;
    bool has_attached_pic = false;

    CmdResult pr = run_cmd_capture(
        {"ffprobe", "-v", "quiet", "-print_format", "json", "-show_format", "-show_streams", p.string()},
        5000, 1024 * 1024);

    if (pr.exit_code == 0 && !pr.out.empty()) {
        try {
            json info = json::parse(pr.out);
            auto fmt = info.value("format", json::object());
            if (fmt.contains("duration") && fmt["duration"].is_string()) {
                try {
                    duration_ms = static_cast<int>(std::llround(std::stod(fmt["duration"].get<std::string>()) * 1000.0));
                } catch (...) {}
            }
            if (fmt.contains("bit_rate") && fmt["bit_rate"].is_string()) {
                try {
                    bitrate = static_cast<int>(std::llround(std::stod(fmt["bit_rate"].get<std::string>()) / 1000.0));
                } catch (...) {}
            }

            auto parse_tags = [&](const json& tags_obj) {
                if (!tags_obj.is_object()) return;
                for (auto it = tags_obj.begin(); it != tags_obj.end(); ++it) {
                    if (!it.value().is_string()) continue;
                    std::string k = to_upper_ascii(it.key());
                    std::string v = it.value().get<std::string>();
                    if (v.empty()) continue;
                    if (k == "TITLE") title = v;
                    else if (k == "ARTIST" || (artist.empty() && k == "ALBUM_ARTIST")) artist = v;
                    else if (k == "ALBUM") album = v;
                    else if (k == "DATE" || (year.empty() && k == "YEAR")) year = v.substr(0, 4);
                    else if (k == "TRACK" || k == "TRACKNUMBER") {
                        int tn = parse_track_num(v);
                        if (tn > 0) track_num = tn;
                    } else if (k == "BPM" || k == "TBPM" || k == "TMPO" || k == "FBPM") {
                        int b = parse_bpm_str(v);
                        if (b > 0) bpm = b;
                    } else if (k.find("LYRIC") != std::string::npos) {
                        if (!trim_sv(v).empty()) {
                            has_emb_lyrics = true;
                            if (has_word_ts(v)) emb_lyrics_kind = "W";
                            else if (has_lrc_ts(v) || k.find("SYNC") != std::string::npos) {
                                if (emb_lyrics_kind != "W") emb_lyrics_kind = "L";
                            } else if (emb_lyrics_kind.empty()) {
                                emb_lyrics_kind = "T";
                            }
                        }
                    }
                }
            };

            if (fmt.contains("tags")) parse_tags(fmt["tags"]);

            if (info.contains("streams") && info["streams"].is_array()) {
                for (const auto& strm : info["streams"]) {
                    std::string ctype = strm.value("codec_type", "");
                    if (strm.contains("tags")) parse_tags(strm["tags"]);
                    if (ctype == "audio") {
                        std::string cname = to_upper_ascii(strm.value("codec_name", ""));
                        if (!cname.empty()) {
                            if (cname.rfind("PCM_", 0) == 0) codec = "WAV";
                            else codec = cname;
                        }
                        if (strm.contains("sample_rate") && strm["sample_rate"].is_string() && sample_rate == 0.0) {
                            try {
                                double sr = std::stod(strm["sample_rate"].get<std::string>());
                                sample_rate = std::round((sr / 1000.0) * 10.0) / 10.0;
                            } catch (...) {}
                        }
                        if (bit_depth == 0) {
                            if (strm.contains("bits_per_raw_sample") && strm["bits_per_raw_sample"].is_string()) {
                                try { bit_depth = std::stoi(strm["bits_per_raw_sample"].get<std::string>()); } catch (...) {}
                            }
                            if (bit_depth == 0 && strm.contains("bits_per_sample") && strm["bits_per_sample"].is_number_integer()) {
                                bit_depth = strm["bits_per_sample"].get<int>();
                            }
                        }
                    } else if (ctype == "video") {
                        int att = 0;
                        if (strm.contains("disposition") && strm["disposition"].is_object()) {
                            att = strm["disposition"].value("attached_pic", 0);
                        }
                        if (att != 0) has_attached_pic = true;
                        else has_video = true;
                    } else if (ctype == "subtitle") {
                        has_emb_lyrics = true;
                        if (emb_lyrics_kind.empty()) emb_lyrics_kind = "L";
                    }
                }
            }
        } catch (...) {}
    }

    std::string stem_lc = to_lower_ascii(stem);
    std::string sc_elrc = find_sidecar(didx, stem_lc, {".elrc", ".synced.lrc"});
    std::string sc_lrc = find_sidecar(didx, stem_lc, {".lrc", ".srt", ".vtt", ".ass"});
    bool has_sidecar = !sc_elrc.empty() || !sc_lrc.empty();
    std::string lyrics_kind = "—";
    if (!sc_elrc.empty()) {
        lyrics_kind = "W";
    } else if (!sc_lrc.empty()) {
        std::string sc_ext = to_lower_ascii(fs::path(sc_lrc).extension().string());
        if (sc_ext == ".lrc") {
            std::string raw_sc = read_small_text(sc_lrc);
            if (has_word_ts(raw_sc)) lyrics_kind = "W";
            else if (has_lrc_ts(raw_sc)) lyrics_kind = "L";
            else lyrics_kind = "T";
        } else {
            lyrics_kind = "L";
        }
    } else if (!emb_lyrics_kind.empty()) {
        lyrics_kind = emb_lyrics_kind;
    }

    if (artist.empty()) {
        size_t pos = title.find(" - ");
        if (pos != std::string::npos) {
            artist = trim_sv(std::string_view(title).substr(0, pos));
            title = trim_sv(std::string_view(title).substr(pos + 3));
        }
    }

    std::string cover_path = extract_cover_fast(p, didx, cover_cache, size, mtime_ns, has_attached_pic);

    return json{
        {"path", p.string()},
        {"folder", p.parent_path().string()},
        {"folderName", p.parent_path().filename().string()},
        {"title", title.empty() ? stem : title},
        {"artist", artist.empty() ? std::string("Unknown Artist") : artist},
        {"album", album},
        {"year", year},
        {"trackNum", track_num},
        {"codec", codec},
        {"bitDepth", bit_depth},
        {"sampleRate", sample_rate},
        {"bitrate", bitrate},
        {"durationMs", duration_ms},
        {"bpm", bpm},
        {"hasEmbeddedLyrics", has_emb_lyrics},
        {"hasSidecarLyrics", has_sidecar},
        {"lyricsKind", lyrics_kind},
        {"coverPath", cover_path},
        {"hasVideo", has_video},
        {"size", size},
        {"mtime", mtime_ns}
    };
}

static int cmd_scan(const std::vector<std::string>& raw_dirs) {
    fs::path home(get_home());
    fs::path cache_root = home / ".cache" / "devx-music";
    fs::path cover_cache = cache_root / "covers";
    fs::path index_cache = cache_root / "library_index.json";
    std::error_code ec;
    fs::create_directories(cover_cache, ec);
    fs::create_directories(cache_root / "lyrics", ec);
    fs::create_directories(cache_root / "wave", ec);

    std::unordered_map<std::string, json> old_index;
    if (fs::exists(index_cache, ec)) {
        try {
            std::ifstream ifs(index_cache, std::ios::binary);
            if (ifs) {
                json raw = json::parse(ifs);
                if (raw.contains("tracks") && raw["tracks"].is_array()) {
                    old_index.reserve(raw["tracks"].size());
                    for (auto& item : raw["tracks"]) {
                        if (item.is_object() && item.contains("path") && item["path"].is_string()) {
                            old_index.emplace(item["path"].get<std::string>(), std::move(item));
                        }
                    }
                }
            }
        } catch (...) {}
    }

    std::vector<fs::path> scan_roots;
    for (const auto& d : raw_dirs) {
        if (d.empty()) continue;
        if (d[0] == '~') {
            scan_roots.emplace_back(home.string() + d.substr(1));
        } else {
            scan_roots.emplace_back(d);
        }
    }
    if (scan_roots.empty()) scan_roots.emplace_back(home / "Music");

    struct PendingFile {
        fs::path path;
        int64_t size;
        int64_t mtime_ns;
    };

    std::unordered_set<std::string> seen_paths;
    std::unordered_set<std::string> folders_set;
    std::unordered_map<std::string, DirIndex> dir_cache;

    auto get_dir_index = [&](const fs::path& dir) -> const DirIndex& {
        std::string ds = dir.string();
        auto it = dir_cache.find(ds);
        if (it != dir_cache.end()) return it->second;
        auto [ins_it, _] = dir_cache.emplace(ds, build_dir_index(dir));
        return ins_it->second;
    };

    std::vector<json> tracks;
    std::vector<PendingFile> to_probe;

    for (const auto& root_dir : scan_roots) {
        if (!fs::exists(root_dir, ec)) continue;
        auto opts = fs::directory_options::follow_directory_symlink |
                    fs::directory_options::skip_permission_denied;
        fs::recursive_directory_iterator it(root_dir, opts, ec);
        fs::recursive_directory_iterator end;
        for (; it != end && !ec; it.increment(ec)) {
            std::string fname = it->path().filename().string();
            if (!fname.empty() && fname[0] == '.') {
                if (it->is_directory(ec)) it.disable_recursion_pending();
                continue;
            }
            if (!it->is_regular_file(ec)) continue;
            std::string ext = to_lower_ascii(it->path().extension().string());
            if (kAudioExts.count(ext) == 0) continue;

            std::string ps = it->path().string();
            if (!seen_paths.insert(ps).second) continue;

            struct stat st{};
            if (stat(ps.c_str(), &st) != 0) continue;
            int64_t fsize = static_cast<int64_t>(st.st_size);
            int64_t mtime_ns = static_cast<int64_t>(st.st_mtim.tv_sec) * 1000000000LL +
                               static_cast<int64_t>(st.st_mtim.tv_nsec);

            folders_set.insert(it->path().parent_path().string());
            const DirIndex& didx = get_dir_index(it->path().parent_path());

            auto cit = old_index.find(ps);
            bool cache_hit = false;
            if (cit != old_index.end()) {
                const json& cached = cit->second;
                if (cached.value("size", int64_t(-1)) == fsize &&
                    cached.value("mtime", int64_t(-1)) == mtime_ns) {
                    std::string cp = cached.value("coverPath", "");
                    if (cp.empty() || fs::exists(cp, ec)) {
                        json entry = cached;
                        std::string stem_lc = to_lower_ascii(it->path().stem().string());
                        std::string sc_elrc = find_sidecar(didx, stem_lc, {".elrc", ".synced.lrc"});
                        std::string sc_lrc = find_sidecar(didx, stem_lc, {".lrc", ".srt", ".vtt", ".ass"});
                        entry["hasSidecarLyrics"] = (!sc_elrc.empty() || !sc_lrc.empty());
                        if (!sc_elrc.empty()) {
                            entry["lyricsKind"] = "W";
                        } else if (!sc_lrc.empty() && entry.value("lyricsKind", "—") == "—") {
                            entry["lyricsKind"] = "L";
                        }
                        tracks.push_back(std::move(entry));
                        cache_hit = true;
                    }
                }
            }
            if (!cache_hit) {
                to_probe.push_back(PendingFile{it->path(), fsize, mtime_ns});
            }
        }
    }

    // Parallel probe for uncached/modified files (up to 6 worker threads)
    if (!to_probe.empty()) {
        const size_t total_new = to_probe.size();
        const size_t workers = std::min<size_t>(
            6, std::max<size_t>(1, std::min<size_t>(total_new, std::thread::hardware_concurrency())));
        std::vector<json> probed(total_new);
        std::atomic<size_t> next_idx{0};
        std::vector<std::future<void>> futs;
        futs.reserve(workers);
        for (size_t w = 0; w < workers; ++w) {
            futs.push_back(std::async(std::launch::async, [&]() {
                while (true) {
                    size_t i = next_idx.fetch_add(1, std::memory_order_relaxed);
                    if (i >= total_new) break;
                    const auto& pf = to_probe[i];
                    const DirIndex& didx = dir_cache.at(pf.path.parent_path().string());
                    probed[i] = probe_track_cpp(pf.path, didx, cover_cache, pf.size, pf.mtime_ns);
                }
            }));
        }
        for (auto& f : futs) f.get();
        tracks.reserve(tracks.size() + probed.size());
        for (auto& p : probed) {
            if (p.is_object()) tracks.push_back(std::move(p));
        }
    }

    // Sort matching Python: (artist.lower(), album.lower(), trackNum, title.lower())
    struct SortKey {
        std::string artist_lc;
        std::string album_lc;
        int track_num;
        std::string title_lc;
        size_t idx;
    };
    std::vector<SortKey> keys;
    keys.reserve(tracks.size());
    for (size_t i = 0; i < tracks.size(); ++i) {
        keys.push_back(SortKey{
            to_lower_ascii(tracks[i].value("artist", "")),
            to_lower_ascii(tracks[i].value("album", "")),
            tracks[i].value("trackNum", 0),
            to_lower_ascii(tracks[i].value("title", "")),
            i
        });
    }
    std::sort(keys.begin(), keys.end(), [](const SortKey& a, const SortKey& b) {
        if (a.artist_lc != b.artist_lc) return a.artist_lc < b.artist_lc;
        if (a.album_lc != b.album_lc) return a.album_lc < b.album_lc;
        if (a.track_num != b.track_num) return a.track_num < b.track_num;
        return a.title_lc < b.title_lc;
    });

    json sorted_tracks = json::array();
    for (const auto& k : keys) sorted_tracks.push_back(std::move(tracks[k.idx]));

    std::vector<std::string> sorted_folders(folders_set.begin(), folders_set.end());
    std::sort(sorted_folders.begin(), sorted_folders.end());
    json folders_json = json::array();
    for (const auto& f : sorted_folders) {
        folders_json.push_back(json{{"path", f}, {"name", fs::path(f).filename().string()}});
    }

    json res{
        {"ok", true},
        {"tracks", std::move(sorted_tracks)},
        {"folders", std::move(folders_json)},
        {"hasMutagen", true}
    };
    std::string dumped = res.dump();
    write_file_atomic(index_cache, dumped);
    std::cout << dumped << '\n';
    return 0;
}

static int cmd_cava_run(int fps) {
    if (!which_exists("cava")) return 0;
    if (fps < 10) fps = 10;
    if (fps > 144) fps = 144;

    g_cava_cfg_path = "/tmp/devx-music-cava-" + std::to_string(getpid()) + ".conf";
    std::string cfg =
        "[general]\n"
        "framerate = " + std::to_string(fps) + "\n"
        "bars = 48\n"
        "[output]\n"
        "method = raw\n"
        "raw_target = /dev/stdout\n"
        "data_format = ascii\n"
        "ascii_max_range = 100\n"
        "bar_delimiter = 59\n";

    int fd = open(g_cava_cfg_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return 1;
    ssize_t w = write(fd, cfg.data(), cfg.size());
    close(fd);
    if (w < 0) {
        unlink(g_cava_cfg_path.c_str());
        return 1;
    }

    std::signal(SIGTERM, cava_sig_handler);
    std::signal(SIGINT, cava_sig_handler);
    std::signal(SIGHUP, cava_sig_handler);

    pid_t pid = fork();
    if (pid < 0) {
        unlink(g_cava_cfg_path.c_str());
        return 1;
    }
    if (pid == 0) {
        setpgid(0, 0);
        char* const argv[] = {
            const_cast<char*>("cava"),
            const_cast<char*>("-p"),
            const_cast<char*>(g_cava_cfg_path.c_str()),
            nullptr
        };
        execvp("cava", argv);
        _exit(127);
    }

    g_cava_child.store(pid, std::memory_order_relaxed);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    unlink(g_cava_cfg_path.c_str());
    return WIFEXITED(status) ? WEXITSTATUS(status) : 0;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cerr << "Usage: music_fast_helper [--save-state <path> | --copy-text | --waveform <audio> [bars] | --scan [dir...] | --cava-run <fps>]\n";
        return 2;
    }

    std::string_view cmd(argv[1]);
    if (cmd == "--save-state") {
        if (argc < 3) return 2;
        return cmd_save_state(argv[2]);
    }
    if (cmd == "--copy-text") {
        return cmd_copy_text();
    }
    if (cmd == "--waveform") {
        if (argc < 3) return 2;
        int bars = (argc >= 4) ? std::atoi(argv[3]) : 160;
        return cmd_waveform(argv[2], bars);
    }
    if (cmd == "--scan") {
        std::vector<std::string> dirs;
        for (int i = 2; i < argc; ++i) dirs.emplace_back(argv[i]);
        return cmd_scan(dirs);
    }
    if (cmd == "--cava-run") {
        int fps = (argc >= 3) ? std::atoi(argv[2]) : 60;
        return cmd_cava_run(fps);
    }

    std::cerr << "Unknown command: " << cmd << '\n';
    return 2;
}
