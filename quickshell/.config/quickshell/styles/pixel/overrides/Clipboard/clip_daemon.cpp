// DevX Clipboard NLE Deck native C++20 daemon
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s clip_daemon.cpp -o clip_daemon

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <poll.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>
#include <string_view>
#include <vector>

#include <nlohmann/json.hpp>

namespace fs = std::filesystem;
using Json = nlohmann::json;
using SteadyClock = std::chrono::steady_clock;

namespace {

constexpr size_t MAX_ITEMS = 200;
constexpr size_t MAX_TEXT_CHARS = 262144;     // 256 KB
constexpr size_t MAX_IMAGE_BYTES = 16777216;  // 16 MB

volatile sig_atomic_t g_stop_watch = 0;
pid_t g_child_txt = -1;
pid_t g_child_img = -1;

void watch_sig_handler(int) {
    g_stop_watch = 1;
    if (g_child_txt > 0) ::kill(g_child_txt, SIGTERM);
    if (g_child_img > 0) ::kill(g_child_img, SIGTERM);
}

// ---------------------------------------------------------------------------
// Zero-dependency FIPS-180-4 SHA-256
// ---------------------------------------------------------------------------
class Sha256 {
public:
    Sha256() { reset(); }

    void reset() {
        h_ = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
              0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u};
        total_bytes_ = 0;
        buf_len_ = 0;
    }

    void update(const uint8_t* data, size_t len) {
        total_bytes_ += len;
        size_t i = 0;
        if (buf_len_ > 0) {
            size_t take = std::min(64 - buf_len_, len);
            std::memcpy(buf_.data() + buf_len_, data, take);
            buf_len_ += take;
            i += take;
            if (buf_len_ == 64) {
                compress(buf_.data());
                buf_len_ = 0;
            }
        }
        while (i + 64 <= len) {
            compress(data + i);
            i += 64;
        }
        if (i < len) {
            buf_len_ = len - i;
            std::memcpy(buf_.data(), data + i, buf_len_);
        }
    }

    std::string hex_digest() {
        uint64_t bit_len = total_bytes_ * 8ULL;
        uint8_t pad = 0x80;
        update(&pad, 1);
        uint8_t zero = 0;
        while (buf_len_ != 56) update(&zero, 1);
        uint8_t len_be[8];
        for (int k = 7; k >= 0; --k) {
            len_be[k] = static_cast<uint8_t>(bit_len & 0xFFu);
            bit_len >>= 8;
        }
        update(len_be, 8);

        static constexpr char HEX[] = "0123456789abcdef";
        std::string out(64, '0');
        for (size_t i = 0; i < 8; ++i) {
            uint32_t v = h_[i];
            for (int j = 7; j >= 0; --j) {
                out[i * 8 + static_cast<size_t>(j)] = HEX[v & 0xFu];
                v >>= 4;
            }
        }
        return out;
    }

private:
    static inline uint32_t rotr(uint32_t x, uint32_t n) { return (x >> n) | (x << (32 - n)); }

    void compress(const uint8_t blk[64]) {
        static constexpr uint32_t K[64] = {
            0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
            0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
            0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
            0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
            0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
            0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
            0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
            0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
        };
        uint32_t w[64];
        for (int i = 0; i < 16; ++i) {
            w[i] = (static_cast<uint32_t>(blk[i * 4]) << 24) |
                   (static_cast<uint32_t>(blk[i * 4 + 1]) << 16) |
                   (static_cast<uint32_t>(blk[i * 4 + 2]) << 8) |
                   static_cast<uint32_t>(blk[i * 4 + 3]);
        }
        for (int i = 16; i < 64; ++i) {
            uint32_t s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
            uint32_t s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16] + s0 + w[i - 7] + s1;
        }
        uint32_t a = h_[0], b = h_[1], c = h_[2], d = h_[3];
        uint32_t e = h_[4], f = h_[5], g = h_[6], h = h_[7];
        for (int i = 0; i < 64; ++i) {
            uint32_t S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
            uint32_t ch = (e & f) ^ ((~e) & g);
            uint32_t temp1 = h + S1 + ch + K[i] + w[i];
            uint32_t S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
            uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
            uint32_t temp2 = S0 + maj;
            h = g; g = f; f = e; e = d + temp1;
            d = c; c = b; b = a; a = temp1 + temp2;
        }
        h_[0] += a; h_[1] += b; h_[2] += c; h_[3] += d;
        h_[4] += e; h_[5] += f; h_[6] += g; h_[7] += h;
    }

    std::array<uint32_t, 8> h_{};
    uint64_t total_bytes_ = 0;
    std::array<uint8_t, 64> buf_{};
    size_t buf_len_ = 0;
};

inline std::string sha256_hex(std::string_view sv) {
    Sha256 h;
    h.update(reinterpret_cast<const uint8_t*>(sv.data()), sv.size());
    return h.hex_digest();
}

// ---------------------------------------------------------------------------
// Paths & RAII flock
// ---------------------------------------------------------------------------
inline fs::path base_dir() {
    const char* h = std::getenv("HOME");
    return fs::path(h ? h : "/") / ".local" / "share" / "quickshell" / "clipboard";
}

inline fs::path img_dir() { return base_dir() / "images"; }
inline fs::path hist_file() { return base_dir() / "history.json"; }
inline fs::path lock_file() { return base_dir() / ".history.lock"; }

inline void ensure_dirs() {
    std::error_code ec;
    fs::create_directories(img_dir(), ec);
    if (!fs::exists(hist_file(), ec)) {
        std::ofstream f(hist_file(), std::ios::out | std::ios::binary);
        if (f) f << "[]";
    }
}

struct FileLock {
    int fd = -1;
    FileLock() {
        ensure_dirs();
        fd = ::open(lock_file().c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
        if (fd >= 0) ::flock(fd, LOCK_EX);
    }
    ~FileLock() {
        if (fd >= 0) {
            ::flock(fd, LOCK_UN);
            ::close(fd);
        }
    }
    FileLock(const FileLock&) = delete;
    FileLock& operator=(const FileLock&) = delete;
};

inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\n' || sv.front() == '\r'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\n' || sv.back() == '\r'))
        sv.remove_suffix(1);
    return sv;
}

inline std::string now_hhmm() {
    std::time_t now = std::time(nullptr);
    std::tm tm_buf{};
    ::localtime_r(&now, &tm_buf);
    char buf[16];
    std::strftime(buf, sizeof(buf), "%H:%M", &tm_buf);
    return std::string(buf);
}

inline std::string now_ms_id() {
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::system_clock::now().time_since_epoch()
    ).count();
    return std::to_string(ms);
}

inline void safe_unlink_image(const std::string& p_str) {
    if (p_str.empty()) return;
    std::error_code ec;
    fs::path p(p_str);
    fs::path idir = fs::weakly_canonical(img_dir(), ec);
    fs::path cp = fs::weakly_canonical(p, ec);
    if (ec) return;
    auto ps = cp.string();
    auto is = idir.string();
    if (!is.empty() && is.back() != '/') is.push_back('/');
    if (ps.starts_with(is) && fs::is_regular_file(cp, ec)) {
        fs::remove(cp, ec);
    }
}

inline Json load_history() {
    ensure_dirs();
    std::ifstream f(hist_file(), std::ios::in | std::ios::binary);
    if (!f) return Json::array();
    try {
        Json j = Json::parse(f);
        return j.is_array() ? j : Json::array();
    } catch (...) {
        return Json::array();
    }
}

inline void atomic_write_file(const fs::path& target, const std::string& content) {
    std::error_code ec;
    fs::create_directories(target.parent_path(), ec);
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(::getpid());
    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return;
    size_t off = 0;
    while (off < content.size()) {
        ssize_t w = ::write(fd, content.data() + off, content.size() - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            fs::remove(tmp, ec);
            return;
        }
        off += static_cast<size_t>(w);
    }
    ::fsync(fd);
    ::close(fd);
    fs::rename(tmp, target, ec);
    if (ec) {
        std::error_code ec2;
        fs::remove(tmp, ec2);
    }
}

inline void save_history(const Json& items) {
    ensure_dirs();
    Json trimmed = Json::array();
    size_t unpinned_count = 0;
    for (const auto& it : items) {
        if (!it.is_object()) continue;
        if (it.value("pinned", false)) {
            trimmed.push_back(it);
        } else if (unpinned_count < MAX_ITEMS) {
            trimmed.push_back(it);
            ++unpinned_count;
        } else {
            safe_unlink_image(it.value("imagePath", std::string{}));
        }
    }
    atomic_write_file(hist_file(), trimmed.dump());
}

// ---------------------------------------------------------------------------
// Text subtype & PNG header parsing (pure string_view, zero regex)
// ---------------------------------------------------------------------------
inline std::string detect_text_subtype(std::string_view text) {
    std::string_view s = trim_sv(text);
    if ((s.starts_with("http://") || s.starts_with("https://")) &&
        s.find_first_of(" \t\n\r") == std::string_view::npos) {
        return "url";
    }
    static constexpr std::string_view CODE_MARKERS[] = {
        "def ", "function ", "import ", "const ", "let ", "var ", "#include",
        "class ", "=>", "sudo ", "pacman ", "systemctl ", "\\int", "\\frac",
        "\\sum", "{", "};"
    };
    if (s.find('\n') != std::string_view::npos) {
        for (auto m : CODE_MARKERS) {
            if (s.find(m) != std::string_view::npos) return "code";
        }
    }
    static constexpr std::string_view CODE_PREFIXES[] = {
        "$", "git ", "cd ", "python", "bash ", "yay ", "paru "
    };
    for (auto p : CODE_PREFIXES) {
        if (s.starts_with(p)) return "code";
    }
    return "txt";
}

inline std::pair<int, int> png_dimensions(std::string_view data) {
    static constexpr char PNG_SIG[8] = {'\x89','P','N','G','\r','\n','\x1a','\n'};
    if (data.size() >= 24 && std::memcmp(data.data(), PNG_SIG, 8) == 0) {
        const auto* u = reinterpret_cast<const uint8_t*>(data.data());
        uint32_t w = (static_cast<uint32_t>(u[16]) << 24) | (static_cast<uint32_t>(u[17]) << 16) |
                     (static_cast<uint32_t>(u[18]) << 8)  | static_cast<uint32_t>(u[19]);
        uint32_t h = (static_cast<uint32_t>(u[20]) << 24) | (static_cast<uint32_t>(u[21]) << 16) |
                     (static_cast<uint32_t>(u[22]) << 8)  | static_cast<uint32_t>(u[23]);
        return {static_cast<int>(w), static_cast<int>(h)};
    }
    return {0, 0};
}

// ---------------------------------------------------------------------------
// Core operations (all protected by FileLock)
// ---------------------------------------------------------------------------
inline void ingest_text(std::string raw_text) {
    if (trim_sv(raw_text).empty()) return;
    if (raw_text.size() > MAX_TEXT_CHARS) raw_text.resize(MAX_TEXT_CHARS);

    std::string h = sha256_hex(raw_text);
    std::string now_str = now_hhmm();

    FileLock lock;
    Json items = load_history();
    Json existing;
    bool found = false;
    Json rest = Json::array();
    for (auto& it : items) {
        if (!found && it.is_object() && it.value("hash", std::string{}) == h) {
            existing = std::move(it);
            found = true;
        } else {
            rest.push_back(std::move(it));
        }
    }

    Json out = Json::array();
    if (found) {
        existing["timestamp"] = now_str;
        out.push_back(std::move(existing));
    } else {
        out.push_back(Json{
            {"id", now_ms_id()},
            {"hash", std::move(h)},
            {"type", "text"},
            {"subtype", detect_text_subtype(raw_text)},
            {"content", std::move(raw_text)},
            {"imagePath", ""},
            {"width", 0},
            {"height", 0},
            {"format", "TEXT"},
            {"timestamp", std::move(now_str)},
            {"pinned", false},
            {"ocrText", ""},
            {"ocrLatex", ""}
        });
    }
    for (auto& r : rest) out.push_back(std::move(r));
    save_history(out);
}

inline void ingest_image_bytes(const std::string& data) {
    if (data.size() < 32 || data.size() > MAX_IMAGE_BYTES) return;
    std::string h = sha256_hex(data);
    std::string now_str = now_hhmm();

    FileLock lock;
    Json items = load_history();
    Json existing;
    bool found = false;
    Json rest = Json::array();
    for (auto& it : items) {
        if (!found && it.is_object() && it.value("hash", std::string{}) == h) {
            existing = std::move(it);
            found = true;
        } else {
            rest.push_back(std::move(it));
        }
    }

    Json out = Json::array();
    if (found) {
        existing["timestamp"] = now_str;
        out.push_back(std::move(existing));
    } else {
        std::string item_id = now_ms_id();
        fs::path ipath = img_dir() / (item_id + ".png");
        atomic_write_file(ipath, data);
        auto [w, h_px] = png_dimensions(data);
        out.push_back(Json{
            {"id", std::move(item_id)},
            {"hash", std::move(h)},
            {"type", "image"},
            {"subtype", "png"},
            {"content", w > 0 ? ("Screenshot " + std::to_string(w) + "x" + std::to_string(h_px)) : "Clipboard Image"},
            {"imagePath", ipath.string()},
            {"width", w},
            {"height", h_px},
            {"format", "PNG"},
            {"timestamp", std::move(now_str)},
            {"pinned", false},
            {"ocrText", ""},
            {"ocrLatex", ""}
        });
    }
    for (auto& r : rest) out.push_back(std::move(r));
    save_history(out);
}

inline void save_ocr_entry(std::string_view mode, std::string_view text, std::string_view source_id) {
    std::string clean(trim_sv(text));
    if (clean.empty()) return;

    FileLock lock;
    Json items = load_history();
    std::string src_img;
    for (auto& it : items) {
        if (it.is_object() && it.value("id", std::string{}) == source_id) {
            src_img = it.value("imagePath", std::string{});
            if (mode == "latex") it["ocrLatex"] = clean;
            else it["ocrText"] = clean;
            break;
        }
    }
    std::string h = sha256_hex("ocr:" + std::string(mode) + ":" + clean);
    std::string now_str = now_hhmm();

    Json out = Json::array();
    out.push_back(Json{
        {"id", now_ms_id()},
        {"hash", h},
        {"type", "ocr"},
        {"subtype", mode == "latex" ? "ocr_latex" : "ocr_text"},
        {"content", clean},
        {"imagePath", std::move(src_img)},
        {"width", 0},
        {"height", 0},
        {"format", mode == "latex" ? "LATEX" : "OCR"},
        {"timestamp", std::move(now_str)},
        {"pinned", false},
        {"ocrText", mode != "latex" ? clean : ""},
        {"ocrLatex", mode == "latex" ? clean : ""}
    });
    for (auto& it : items) {
        if (it.is_object() && it.value("hash", std::string{}) != h) {
            out.push_back(std::move(it));
        }
    }
    save_history(out);
}

inline void toggle_pin(std::string_view item_id) {
    FileLock lock;
    Json items = load_history();
    for (auto& it : items) {
        if (it.is_object() && it.value("id", std::string{}) == item_id) {
            it["pinned"] = !it.value("pinned", false);
            break;
        }
    }
    save_history(items);
}

inline void delete_item(std::string_view item_id) {
    FileLock lock;
    Json items = load_history();
    Json rest = Json::array();
    for (auto& it : items) {
        if (it.is_object() && it.value("id", std::string{}) == item_id) {
            if (it.value("type", std::string{}) == "image") {
                safe_unlink_image(it.value("imagePath", std::string{}));
            }
        } else {
            rest.push_back(std::move(it));
        }
    }
    save_history(rest);
}

inline void clear_unpinned() {
    FileLock lock;
    Json items = load_history();
    Json kept = Json::array();
    for (auto& it : items) {
        if (it.is_object() && it.value("pinned", false)) {
            kept.push_back(std::move(it));
        } else if (it.is_object() && it.value("type", std::string{}) == "image") {
            safe_unlink_image(it.value("imagePath", std::string{}));
        }
    }
    save_history(kept);
}

// ---------------------------------------------------------------------------
// Fast bounded stdin readers (64KB chunks, early stop on limit)
// ---------------------------------------------------------------------------
inline std::string read_stdin_bounded(size_t max_bytes, bool reject_if_exceeded) {
    std::string out;
    out.reserve(std::min<size_t>(max_bytes, 65536));
    char buf[65536];
    while (true) {
        ssize_t n = ::read(STDIN_FILENO, buf, sizeof(buf));
        if (n > 0) {
            size_t un = static_cast<size_t>(n);
            if (out.size() + un > max_bytes) {
                if (reject_if_exceeded) return {};
                out.append(buf, max_bytes - out.size());
                break;
            }
            out.append(buf, un);
        } else if (n == 0) {
            break;
        } else if (errno != EINTR) {
            break;
        }
    }
    return out;
}

// ---------------------------------------------------------------------------
// Process helper with pipe2(O_CLOEXEC) + poll() + kill(-pid, SIGKILL)
// ---------------------------------------------------------------------------
inline std::pair<int, std::string> run_capture(const std::vector<std::string>& argv, int timeout_ms, size_t max_bytes) {
    int p[2] = {-1, -1};
    if (::pipe2(p, O_CLOEXEC) != 0) return {127, {}};

    std::vector<char*> cargv;
    cargv.reserve(argv.size() + 1);
    for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) { ::close(p[0]); ::close(p[1]); return {127, {}}; }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::dup2(devnull, STDERR_FILENO); ::close(devnull); }
        ::dup2(p[1], STDOUT_FILENO);
        ::close(p[0]); ::close(p[1]);
        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }
    ::setpgid(pid, pid);
    ::close(p[1]);
    int fl = ::fcntl(p[0], F_GETFL, 0);
    if (fl >= 0) ::fcntl(p[0], F_SETFL, fl | O_NONBLOCK);

    std::string out;
    out.reserve(std::min<size_t>(max_bytes, 16384));
    bool timed_out = false;
    bool hit_limit = false;
    auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[16384];

    while (p[0] >= 0) {
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - SteadyClock::now()).count());
        if (rem <= 0) { timed_out = true; break; }
        struct pollfd pfd{p[0], POLLIN, 0};
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }
        while (true) {
            ssize_t n = ::read(p[0], buf, sizeof(buf));
            if (n > 0) {
                if (out.size() + static_cast<size_t>(n) > max_bytes) {
                    out.append(buf, max_bytes - out.size());
                    hit_limit = true;
                    ::close(p[0]); p[0] = -1;
                    ::kill(-pid, SIGTERM);
                    break;
                }
                out.append(buf, static_cast<size_t>(n));
            } else if (n == 0) {
                ::close(p[0]); p[0] = -1;
                break;
            } else {
                if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                ::close(p[0]); p[0] = -1;
                break;
            }
        }
    }
    if (p[0] >= 0) ::close(p[0]);
    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0; ::waitpid(pid, &st, 0);
        return {124, {}};
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    int code = hit_limit ? 0 : (WIFEXITED(st) ? WEXITSTATUS(st) : 1);
    return {code, std::move(out)};
}

inline void capture_now() {
    auto [tc, types_out] = run_capture({"wl-paste", "--list-types"}, 1500, 8192);
    if (tc == 0) {
        size_t pos = 0;
        while (pos < types_out.size()) {
            size_t nl = types_out.find('\n', pos);
            std::string_view line = trim_sv((nl == std::string::npos) ? std::string_view(types_out).substr(pos)
                                                                      : std::string_view(types_out).substr(pos, nl - pos));
            if (line == "image/png") {
                auto [ic, img] = run_capture({"wl-paste", "--type", "image/png"}, 2000, MAX_IMAGE_BYTES);
                if (ic == 0 && !img.empty()) {
                    ingest_image_bytes(img);
                    return;
                }
                break;
            }
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
    }
    auto [xc, txt] = run_capture({"wl-paste", "--no-newline"}, 1500, MAX_TEXT_CHARS);
    if (xc == 0 && !trim_sv(txt).empty()) {
        ingest_text(std::move(txt));
    }
}

inline void watch_loop() {
    ensure_dirs();
    capture_now();
    std::error_code ec;
    std::string self_path = fs::read_symlink("/proc/self/exe", ec).string();
    if (self_path.empty()) return;

    std::signal(SIGTERM, watch_sig_handler);
    std::signal(SIGINT, watch_sig_handler);

    g_child_txt = ::fork();
    if (g_child_txt == 0) {
        const char* args[] = {"wl-paste", "--type", "text", "--watch", self_path.c_str(), "--ingest-text", nullptr};
        ::execvp("wl-paste", const_cast<char* const*>(args));
        _exit(127);
    }

    g_child_img = ::fork();
    if (g_child_img == 0) {
        const char* args[] = {"wl-paste", "--type", "image/png", "--watch", self_path.c_str(), "--ingest-image", nullptr};
        ::execvp("wl-paste", const_cast<char* const*>(args));
        _exit(127);
    }

    int st = 0;
    while (!g_stop_watch) {
        pid_t w = ::waitpid(-1, &st, 0);
        if (w < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (w == g_child_txt) g_child_txt = -1;
        if (w == g_child_img) g_child_img = -1;
        if (g_child_txt < 0 && g_child_img < 0) break;
    }
    if (g_child_txt > 0) { ::kill(g_child_txt, SIGTERM); ::waitpid(g_child_txt, &st, 0); }
    if (g_child_img > 0) { ::kill(g_child_img, SIGTERM); ::waitpid(g_child_img, &st, 0); }
}

inline int copy_image(const char* path) {
    int fd = ::open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 1;
    pid_t pid = ::fork();
    if (pid < 0) { ::close(fd); return 1; }
    if (pid == 0) {
        ::setsid();
        ::dup2(fd, STDIN_FILENO);
        ::close(fd);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) { ::dup2(devnull, STDOUT_FILENO); ::dup2(devnull, STDERR_FILENO); ::close(devnull); }
        const char* args[] = {"wl-copy", "--type", "image/png", nullptr};
        ::execvp("wl-copy", const_cast<char* const*>(args));
        _exit(127);
    }
    ::close(fd);
    return 0;
}

inline int set_view_mode(const char* state_path, const char* mode) {
    Json j = {{"viewMode", mode}};
    atomic_write_file(fs::path(state_path), j.dump());
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    std::string_view arg = (argc > 1) ? std::string_view(argv[1]) : std::string_view{};
    if (arg == "--watch") {
        watch_loop();
    } else if (arg == "--capture-now") {
        capture_now();
    } else if (arg == "--ingest-text") {
        ingest_text(read_stdin_bounded(MAX_TEXT_CHARS, false));
    } else if (arg == "--ingest-image") {
        ingest_image_bytes(read_stdin_bounded(MAX_IMAGE_BYTES, true));
    } else if (arg == "--save-ocr" && argc >= 5) {
        save_ocr_entry(argv[2], argv[3], argv[4]);
    } else if (arg == "--pin" && argc >= 3) {
        toggle_pin(argv[2]);
    } else if (arg == "--delete" && argc >= 3) {
        delete_item(argv[2]);
    } else if (arg == "--clear") {
        clear_unpinned();
    } else if (arg == "--copy-image" && argc >= 3) {
        return copy_image(argv[2]);
    } else if (arg == "--set-view-mode" && argc >= 4) {
        return set_view_mode(argv[2], argv[3]);
    }
    return 0;
}
