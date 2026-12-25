// =========================================================================
// [Native C++20] DEVX STUDENT COMPANION HELPER
// Full 1-to-1 native replacement for student_companion.py:
//   --load-state [path]
//   --save-state-stdin [path]          (also --save-state <json> [path])
//   --push-obsidian-stdin              (also --push-obsidian <json>)
//   --export-semester-report-stdin     (also --export-semester-report <json>)
//   --list-recent-notes <subject> <vaultPath> [limit] [groupFlag]
//   --read-note <absPath>
//   --scan-flashcards-stdin <vaultPath> (also --scan-flashcards <vaultPath> [draftsJson])
//   --import-flashcards-stdin <subject> <file|text>
//   --scan-graph <vaultPath> [statePath]
//   --paste-clipboard-image <subject> <vaultPath>
// =========================================================================

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <random>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr size_t MAX_SCAN_FILES = 250;
constexpr size_t MAX_GRAPH_FILES = 200;
constexpr uintmax_t MAX_SCAN_BYTES = 512 * 1024;
constexpr uintmax_t MAX_IMPORT_BYTES = 1024 * 1024;

inline std::string env_str(const char* name, const char* fallback = "") {
    const char* v = std::getenv(name);
    return (v && *v) ? std::string(v) : std::string(fallback);
}

fs::path expand_home(std::string_view raw) {
    if (raw.empty()) return {};
    if (raw[0] == '~' && (raw.size() == 1 || raw[1] == '/')) {
        std::string home = env_str("HOME");
        if (!home.empty()) {
            return fs::path(home + std::string(raw.substr(1)));
        }
    }
    return fs::path(raw);
}

fs::path default_state_path() {
    return fs::path(env_str("HOME")) / ".config" / "quickshell" / "config" / "student_state.json";
}

// =========================================================================
// Self-contained SHA-1 (100% identical hex output to Python hashlib.sha1)
// =========================================================================
std::string sha1_hex(std::string_view input) {
    uint32_t h0 = 0x67452301u;
    uint32_t h1 = 0xEFCDAB89u;
    uint32_t h2 = 0x98BADCFEu;
    uint32_t h3 = 0x10325476u;
    uint32_t h4 = 0xC3D2E1F0u;

    const uint64_t bit_len = static_cast<uint64_t>(input.size()) * 8ULL;
    std::vector<uint8_t> msg(input.begin(), input.end());
    msg.push_back(0x80u);
    while ((msg.size() % 64) != 56) msg.push_back(0x00u);
    for (int i = 7; i >= 0; --i) {
        msg.push_back(static_cast<uint8_t>((bit_len >> (i * 8)) & 0xFFu));
    }

    auto rol = [](uint32_t v, int bits) -> uint32_t {
        return (v << bits) | (v >> (32 - bits));
    };

    uint32_t w[80];
    for (size_t off = 0; off < msg.size(); off += 64) {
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

    char hex[41];
    std::snprintf(hex, sizeof(hex), "%08x%08x%08x%08x%08x", h0, h1, h2, h3, h4);
    return std::string(hex, 40);
}

std::string random_hex8() {
    static thread_local std::mt19937 rng{std::random_device{}()};
    uint32_t v = rng();
    char buf[9];
    std::snprintf(buf, sizeof(buf), "%08x", v);
    return std::string(buf, 8);
}

// =========================================================================
// UTF-8 & String Utilities (ASCII + Russian Cyrillic)
// =========================================================================
inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

inline std::string trim_str(std::string_view sv) {
    return std::string(trim_sv(sv));
}

inline std::string rtrim_str(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return std::string(sv);
}

// Lowercase ASCII + Russian Cyrillic (А-Я -> а-я, Ё -> ё)
std::string to_lower_utf8(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    size_t i = 0;
    const size_t n = sv.size();
    while (i < n) {
        unsigned char c = static_cast<unsigned char>(sv[i]);
        if (c < 0x80) {
            out.push_back(static_cast<char>(std::tolower(c)));
            ++i;
        } else if (c == 0xD0 && i + 1 < n) {
            unsigned char c2 = static_cast<unsigned char>(sv[i + 1]);
            if (c2 == 0x81) {
                // Ё (D0 81) -> ё (D1 91)
                out.push_back(static_cast<char>(0xD1));
                out.push_back(static_cast<char>(0x91));
            } else if (c2 >= 0x90 && c2 <= 0x9F) {
                // А-П (D0 90..9F) -> а-п (D0 B0..BF)
                out.push_back(static_cast<char>(0xD0));
                out.push_back(static_cast<char>(c2 + 0x20));
            } else if (c2 >= 0xA0 && c2 <= 0xAF) {
                // Р-Я (D0 A0..AF) -> р-я (D1 80..8F)
                out.push_back(static_cast<char>(0xD1));
                out.push_back(static_cast<char>(c2 - 0x20));
            } else {
                out.push_back(sv[i]);
                out.push_back(sv[i + 1]);
            }
            i += 2;
        } else {
            out.push_back(sv[i]);
            ++i;
        }
    }
    return out;
}

bool has_cyrillic(std::string_view sv) {
    const size_t n = sv.size();
    for (size_t i = 0; i + 1 < n; ++i) {
        unsigned char c = static_cast<unsigned char>(sv[i]);
        unsigned char c2 = static_cast<unsigned char>(sv[i + 1]);
        if (c == 0xD0 && (c2 == 0x81 || (c2 >= 0x90 && c2 <= 0xBF))) return true;
        if (c == 0xD1 && ((c2 >= 0x80 && c2 <= 0x8F) || c2 == 0x91)) return true;
    }
    return false;
}

bool has_latin(std::string_view sv) {
    for (unsigned char c : sv) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) return true;
    }
    return false;
}

std::string collapse_ws(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    bool in_ws = false;
    for (unsigned char c : sv) {
        if (std::isspace(c)) {
            if (!out.empty() && !in_ws) {
                out.push_back(' ');
                in_ws = true;
            }
        } else {
            out.push_back(static_cast<char>(c));
            in_ws = false;
        }
    }
    if (!out.empty() && out.back() == ' ') out.pop_back();
    return out;
}

std::string normalize_newlines(std::string_view text) {
    std::string out;
    out.reserve(text.size());
    for (size_t i = 0; i < text.size(); ++i) {
        if (text[i] == '\r') {
            out.push_back('\n');
            if (i + 1 < text.size() && text[i + 1] == '\n') ++i;
        } else {
            out.push_back(text[i]);
        }
    }
    return out;
}

std::string sanitize_filename(std::string_view name) {
    std::string cleaned;
    cleaned.reserve(name.size());
    for (unsigned char c : name) {
        if (c < 0x20 || c == '\\' || c == '/' || c == ':' || c == '*' ||
            c == '?' || c == '"' || c == '<' || c == '>' || c == '|') {
            continue;
        }
        cleaned.push_back(static_cast<char>(c));
    }
    cleaned = collapse_ws(cleaned);
    while (!cleaned.empty() && cleaned.front() == '.') cleaned.erase(cleaned.begin());
    while (!cleaned.empty() && cleaned.back() == '.') cleaned.pop_back();
    cleaned = trim_str(cleaned);
    return cleaned.empty() ? "Untitled" : cleaned;
}

std::string yaml_quote(std::string_view value) {
    std::string out;
    out.reserve(value.size() + 4);
    out.push_back('"');
    for (char c : value) {
        if (c == '\\') {
            out += "\\\\";
        } else if (c == '"') {
            out += "\\\"";
        } else if (c == '\n' || c == '\r') {
            out.push_back(' ');
        } else {
            out.push_back(c);
        }
    }
    out.push_back('"');
    return out;
}

std::string slugify_tag(std::string_view value) {
    std::string low = to_lower_utf8(value);
    std::string out;
    out.reserve(low.size());
    bool last_us = false;
    size_t i = 0;
    const size_t n = low.size();
    while (i < n) {
        unsigned char c = static_cast<unsigned char>(low[i]);
        if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) {
            out.push_back(static_cast<char>(c));
            last_us = false;
            ++i;
        } else if (c == 0xD0 && i + 1 < n) {
            unsigned char c2 = static_cast<unsigned char>(low[i + 1]);
            if (c2 >= 0xB0 && c2 <= 0xBF) {
                out.push_back(low[i]);
                out.push_back(low[i + 1]);
                last_us = false;
            } else if (!out.empty() && !last_us) {
                out.push_back('_');
                last_us = true;
            }
            i += 2;
        } else if (c == 0xD1 && i + 1 < n) {
            unsigned char c2 = static_cast<unsigned char>(low[i + 1]);
            if ((c2 >= 0x80 && c2 <= 0x8F) || c2 == 0x91) {
                out.push_back(low[i]);
                out.push_back(low[i + 1]);
                last_us = false;
            } else if (!out.empty() && !last_us) {
                out.push_back('_');
                last_us = true;
            }
            i += 2;
        } else {
            if (!out.empty() && !last_us) {
                out.push_back('_');
                last_us = true;
            }
            ++i;
        }
    }
    while (!out.empty() && out.back() == '_') out.pop_back();
    return out;
}

// =========================================================================
// File I/O with flock() + atomic rename()
// =========================================================================
bool atomic_write_bytes(const fs::path& target, std::string_view data, bool use_flock = true) {
    std::error_code ec;
    fs::path resolved = target;
    if (fs::exists(target, ec) || fs::is_symlink(target, ec)) {
        fs::path canon = fs::weakly_canonical(target, ec);
        if (!ec && !canon.empty()) resolved = canon;
    } else {
        fs::path parent = target.parent_path();
        if (!parent.empty()) {
            fs::create_directories(parent, ec);
            fs::path canon_p = fs::weakly_canonical(parent, ec);
            if (!ec && !canon_p.empty()) resolved = canon_p / target.filename();
        }
    }
    fs::path parent_dir = resolved.parent_path();
    if (!parent_dir.empty()) fs::create_directories(parent_dir, ec);

    int lock_fd = -1;
    if (use_flock) {
        fs::path lock_path = resolved;
        lock_path += ".lock";
        lock_fd = open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0644);
        if (lock_fd >= 0) flock(lock_fd, LOCK_EX);
    }

    fs::path tmp_path = resolved;
    tmp_path += ".tmp." + std::to_string(getpid());
    int fd = open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) {
        if (lock_fd >= 0) {
            flock(lock_fd, LOCK_UN);
            close(lock_fd);
        }
        return false;
    }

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
            if (lock_fd >= 0) {
                flock(lock_fd, LOCK_UN);
                close(lock_fd);
            }
            return false;
        }
    }
    fsync(fd);
    close(fd);

    fs::rename(tmp_path, resolved, ec);
    if (ec) fs::remove(tmp_path, ec);
    if (lock_fd >= 0) {
        flock(lock_fd, LOCK_UN);
        close(lock_fd);
    }
    return !ec;
}

bool read_file_bytes(const fs::path& p, std::string& out, size_t max_bytes = 0) {
    std::ifstream fh(p, std::ios::binary);
    if (!fh) return false;
    if (max_bytes > 0) {
        out.resize(max_bytes);
        fh.read(out.data(), static_cast<std::streamsize>(max_bytes));
        out.resize(static_cast<size_t>(fh.gcount()));
        return true;
    }
    std::ostringstream ss;
    ss << fh.rdbuf();
    out = ss.str();
    return true;
}

std::string read_stdin_all() {
    std::ostringstream ss;
    ss << std::cin.rdbuf();
    return ss.str();
}

// Spawn external command with pipe2(O_CLOEXEC), setpgid(0,0), poll() timeout, kill(-pid, SIGKILL)
bool run_cmd_capture(const std::vector<std::string>& args, std::string& out, int& exit_code, int timeout_ms) {
    exit_code = -1;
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
    std::array<char, 16384> buf{};
    int elapsed = 0;
    constexpr int step_ms = 50;
    bool timed_out = false;
    while (true) {
        pollfd pfd{pipefd[0], POLLIN, 0};
        int wait_now = std::min(step_ms, std::max(1, timeout_ms - elapsed));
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
    if (timed_out) kill(-pid, SIGKILL);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(status)) {
        exit_code = WEXITSTATUS(status);
        return true;
    }
    return false;
}

// =========================================================================
// Defaults & Normalization (1-to-1 with student_companion.py)
// =========================================================================
const std::unordered_map<std::string, std::string>& subject_aliases() {
    static const std::unordered_map<std::string, std::string> m = {
        {"calculus", "CAL1"}, {"cal1", "CAL1"}, {"cal 1", "CAL1"}, {"calculus 1", "CAL1"},
        {"physics", "P1"}, {"p1", "P1"}, {"physics 1", "P1"},
        {"intro it", "INTRO IT"}, {"introduction to it", "INTRO IT"},
        {"intro_it", "INTRO IT"}, {"introit", "INTRO IT"},
        {"introduction to it / computer science", "INTRO IT"},
        {"oop", "OOP1"}, {"oop1", "OOP1"}, {"oop 1", "OOP1"}, {"c++", "OOP1"},
        {"ae", "AE1"}, {"ae1", "AE1"}, {"academic english", "AE1"}, {"academic english 1", "AE1"},
        {"aer", "AER"}, {"academic english reading", "AER"},
        {"mental education", "MENTAL EDUCATION"},
        {"pe", "PE1"}, {"pe1", "PE1"},
    };
    return m;
}

std::string normalize_subject(std::string_view raw) {
    std::string cleaned = collapse_ws(raw);
    if (cleaned.empty()) return "Заметки";
    std::string low = to_lower_utf8(cleaned);
    const auto& aliases = subject_aliases();
    auto it = aliases.find(low);
    return (it != aliases.end()) ? it->second : cleaned;
}

json default_graph_settings() {
    return {
        {"showTags", true},
        {"showTasks", true},
        {"hideOrphans", false},
        {"studyStatus", "all"},
        {"showArrows", true},
        {"textFadeThreshold", -0.40},
        {"nodeSizeScale", 1.00},
        {"scaleByDegree", true},
        {"lineThickness", 1.30},
        {"clickAction", "obsidian"},
        {"centerForce", 0.45},
        {"repelForce", 11.00},
        {"linkForce", 0.50},
        {"linkDistance", 160.0},
        {"animSpeedMul", 1.00},
    };
}

json default_config() {
    return {
        {"vaultPath", "~/Documents/ObsidianVault/University"},
        {"autoDnd", true},
        {"dryRunDnd", false},
        {"obsidianMode", "separate_per_class"},
        {"pushMode", "append_or_create"},
        {"groupBySubjectFolder", true},
        {"graphMode", "git"},
    };
}

json default_schedule() {
    return json::array({
        {{"id", "mon_1"}, {"weekday", 0}, {"start", "13:30"}, {"end", "15:00"}, {"subject", "CAL1"}, {"room", "B202"}, {"type", "SEC005"}, {"teacher", "Safarov Utkir"}},
        {{"id", "mon_2"}, {"weekday", 0}, {"start", "17:00"}, {"end", "18:30"}, {"subject", "P1"}, {"room", "A606"}, {"type", "SEC005"}, {"teacher", "Tashkhodjayev Rustam"}},
        {{"id", "tue_1"}, {"weekday", 1}, {"start", "08:00"}, {"end", "09:30"}, {"subject", "INTRO IT"}, {"room", "A203"}, {"type", "SEC005"}, {"teacher", "Abdullaev Sarvar"}},
        {{"id", "tue_2"}, {"weekday", 1}, {"start", "11:00"}, {"end", "13:00"}, {"subject", "AER"}, {"room", "A614"}, {"type", "SEC009"}, {"teacher", "Neyaskulova Rano"}},
        {{"id", "tue_3"}, {"weekday", 1}, {"start", "13:30"}, {"end", "15:00"}, {"subject", "AE1"}, {"room", "A706"}, {"type", "SEC009"}, {"teacher", "Ergasheva Nazima"}},
        {{"id", "wed_1"}, {"weekday", 2}, {"start", "08:00"}, {"end", "09:30"}, {"subject", "P1"}, {"room", "A606"}, {"type", "SEC005"}, {"teacher", "Tashkhodjayev Rustam"}},
        {{"id", "wed_2"}, {"weekday", 2}, {"start", "11:00"}, {"end", "12:30"}, {"subject", "OOP1"}, {"room", "B103 PC LAB"}, {"type", "SEC005"}, {"teacher", "Suvanov Sharof"}},
        {{"id", "wed_3"}, {"weekday", 2}, {"start", "12:30"}, {"end", "14:00"}, {"subject", "CAL1"}, {"room", "B209"}, {"type", "SEC005"}, {"teacher", "Safarov Utkir"}},
        {{"id", "thu_1"}, {"weekday", 3}, {"start", "11:00"}, {"end", "12:00"}, {"subject", "MENTAL EDUCATION"}, {"room", "B304 CONF"}, {"type", "SEC001"}, {"teacher", ""}},
        {{"id", "thu_2"}, {"weekday", 3}, {"start", "12:00"}, {"end", "14:00"}, {"subject", "PE1"}, {"room", "A502/A504"}, {"type", "SEC010"}, {"teacher", "Tashkhodjayev Rustam"}},
        {{"id", "fri_1"}, {"weekday", 4}, {"start", "08:00"}, {"end", "09:30"}, {"subject", "INTRO IT"}, {"room", "B103 PC LAB"}, {"type", "SEC005"}, {"teacher", "Anvarov Akobirkhuja"}},
        {{"id", "fri_2"}, {"weekday", 4}, {"start", "09:30"}, {"end", "11:00"}, {"subject", "OOP1"}, {"room", "B103 PC LAB"}, {"type", "SEC005"}, {"teacher", "Suvanov Sharof"}},
        {{"id", "fri_3"}, {"weekday", 4}, {"start", "11:30"}, {"end", "13:00"}, {"subject", "AE1"}, {"room", "A705"}, {"type", "SEC009"}, {"teacher", "Ergasheva Nazima"}},
    });
}

json default_grades_data() {
    return {
        {"scale", "4.0"},
        {"prevGpa", 0.0},
        {"prevCredits", 0},
        {"subjects", json::object()},
    };
}

json default_state() {
    return {
        {"schemaVersion", 2},
        {"config", default_config()},
        {"schedule", default_schedule()},
        {"tasks", json::array()},
        {"draftsBySubject", json::object()},
        {"homeworkList", json::array()},
        {"flashcardStats", json::object()},
        {"customFlashcards", json::array()},
        {"gradesData", default_grades_data()},
        {"graphSettings", default_graph_settings()},
    };
}

std::string j_str(const json& obj, const char* key, const std::string& def = "") {
    if (!obj.is_object()) return def;
    auto it = obj.find(key);
    if (it == obj.end() || it->is_null()) return def;
    if (it->is_string()) return it->get<std::string>();
    if (it->is_boolean()) return it->get<bool>() ? "true" : "false";
    if (it->is_number_integer()) return std::to_string(it->get<int64_t>());
    if (it->is_number_float()) {
        std::ostringstream ss;
        ss << it->get<double>();
        return ss.str();
    }
    return def;
}

bool j_bool(const json& obj, const char* key, bool def = false) {
    if (!obj.is_object()) return def;
    auto it = obj.find(key);
    if (it == obj.end() || it->is_null()) return def;
    if (it->is_boolean()) return it->get<bool>();
    if (it->is_number()) return it->get<double>() != 0.0;
    if (it->is_string()) return !it->get<std::string>().empty();
    return def;
}

double clamp_double(const json& v, double lo, double hi, double def) {
    double num = def;
    if (v.is_number()) {
        num = v.get<double>();
    } else if (v.is_string()) {
        try {
            num = std::stod(v.get<std::string>());
        } catch (...) {
            return def;
        }
    } else {
        return def;
    }
    if (std::isnan(num) || std::isinf(num)) return def;
    return std::max(lo, std::min(hi, num));
}

int clamp_int(const json& v, int lo, int hi, int def) {
    double num = clamp_double(v, static_cast<double>(lo), static_cast<double>(hi), static_cast<double>(def));
    return std::max(lo, std::min(hi, static_cast<int>(std::llround(num))));
}

double round_dec(double v, int digits) {
    double p = std::pow(10.0, digits);
    return std::round(v * p) / p;
}

int parse_hhmm(std::string_view raw) {
    auto s = trim_sv(raw);
    if (s.size() != 5 || s[2] != ':') return -1;
    if (!std::isdigit(static_cast<unsigned char>(s[0])) ||
        !std::isdigit(static_cast<unsigned char>(s[1])) ||
        !std::isdigit(static_cast<unsigned char>(s[3])) ||
        !std::isdigit(static_cast<unsigned char>(s[4]))) {
        return -1;
    }
    int h = (s[0] - '0') * 10 + (s[1] - '0');
    int m = (s[3] - '0') * 10 + (s[4] - '0');
    if (h < 0 || h > 23 || m < 0 || m > 59) return -1;
    return h * 60 + m;
}

std::string fmt_hhmm(int total_min) {
    char buf[6];
    std::snprintf(buf, sizeof(buf), "%02d:%02d", total_min / 60, total_min % 60);
    return std::string(buf, 5);
}

bool normalize_class(const json& entry, json& out) {
    if (!entry.is_object()) return false;
    std::string subj = trim_str(j_str(entry, "subject"));
    if (subj.empty()) subj = trim_str(j_str(entry, "title"));
    std::string room = trim_str(j_str(entry, "room"));
    std::string start_raw = trim_str(j_str(entry, "start"));
    std::string end_raw = trim_str(j_str(entry, "end"));
    std::string teacher = trim_str(j_str(entry, "teacher"));
    std::string cls_type = trim_str(j_str(entry, "type"));
    if (subj.empty() || room.empty()) return false;
    int s_min = parse_hhmm(start_raw);
    int e_min = parse_hhmm(end_raw);
    if (s_min < 0 || e_min < 0 || e_min <= s_min) return false;

    json wd_json = nullptr;
    auto wit = entry.find("weekday");
    if (wit != entry.end() && !wit->is_null()) {
        if (wit->is_string() && wit->get<std::string>().empty()) {
            wd_json = nullptr;
        } else {
            int wd_int = -999;
            if (wit->is_number()) {
                wd_int = static_cast<int>(wit->get<double>());
            } else if (wit->is_string()) {
                try {
                    wd_int = std::stoi(wit->get<std::string>());
                } catch (...) {
                    return false;
                }
            } else {
                return false;
            }
            if (wd_int == -1) {
                wd_json = nullptr;
            } else if (wd_int >= 0 && wd_int <= 6) {
                wd_json = wd_int;
            } else {
                return false;
            }
        }
    }

    std::string cid = trim_str(j_str(entry, "id"));
    if (cid.empty()) cid = "cls_" + random_hex8();

    out = {
        {"id", cid},
        {"subject", subj},
        {"room", room},
        {"type", cls_type},
        {"start", fmt_hhmm(s_min)},
        {"end", fmt_hhmm(e_min)},
        {"teacher", teacher},
        {"weekday", wd_json},
    };
    return true;
}

json normalize_graph_settings(const json& raw) {
    json out = default_graph_settings();
    if (!raw.is_object()) return out;
    for (const char* k : {"showTags", "showTasks", "hideOrphans", "showArrows", "scaleByDegree"}) {
        if (raw.contains(k)) out[k] = j_bool(raw, k, out[k].get<bool>());
    }
    std::string ss = trim_str(j_str(raw, "studyStatus", "all"));
    out["studyStatus"] = (ss == "all" || ss == "review" || ss == "known") ? ss : "all";
    std::string ca = trim_str(j_str(raw, "clickAction", "obsidian"));
    out["clickAction"] = (ca == "obsidian" || ca == "editor" || ca == "inspector") ? ca : "obsidian";

    auto get_or = [&](const char* k, double lo, double hi, double def, int dec) {
        double v = raw.contains(k) ? clamp_double(raw[k], lo, hi, def) : def;
        out[k] = round_dec(v, dec);
    };
    get_or("textFadeThreshold", -3.0, 3.0, -0.40, 2);
    get_or("nodeSizeScale", 0.50, 2.20, 1.00, 2);
    get_or("lineThickness", 0.50, 3.50, 1.30, 2);
    get_or("centerForce", 0.00, 1.00, 0.45, 2);
    get_or("repelForce", 1.00, 25.00, 11.00, 2);
    get_or("linkForce", 0.05, 1.00, 0.50, 2);
    get_or("linkDistance", 60.0, 500.0, 160.0, 1);
    get_or("animSpeedMul", 0.50, 2.00, 1.00, 2);
    return out;
}

json normalize_grades_data(const json& raw) {
    std::string scale = trim_str(j_str(raw, "scale", "4.0"));
    if (scale != "4.0" && scale != "4.5" && scale != "100") scale = "4.0";
    double prev_gpa = raw.contains("prevGpa") ? clamp_double(raw["prevGpa"], 0.0, 100.0, 0.0) : 0.0;
    int prev_credits = raw.contains("prevCredits") ? clamp_int(raw["prevCredits"], 0, 500, 0) : 0;

    json subjects_out = json::object();
    if (raw.contains("subjects") && raw["subjects"].is_object()) {
        for (auto& [s_name, s_val] : raw["subjects"].items()) {
            std::string key = trim_str(s_name);
            if (key.empty() || !s_val.is_object()) continue;
            int credits = s_val.contains("credits") ? clamp_int(s_val["credits"], 0, 30, 3) : 3;
            int absences = s_val.contains("absences") ? clamp_int(s_val["absences"], 0, 100, 0) : 0;
            int max_abs = s_val.contains("maxAbsences") ? clamp_int(s_val["maxAbsences"], 1, 50, 4) : 4;
            std::string target = trim_str(j_str(s_val, "targetGrade", "A"));
            if (target.empty()) target = "A";

            json cats_out = json::array();
            if (s_val.contains("categories") && s_val["categories"].is_array()) {
                size_t c_idx = 0;
                for (const auto& c_val : s_val["categories"]) {
                    if (!c_val.is_object()) {
                        ++c_idx;
                        continue;
                    }
                    std::string c_id = trim_str(j_str(c_val, "id"));
                    if (c_id.empty()) c_id = "cat_" + std::to_string(c_idx);
                    std::string c_name = trim_str(j_str(c_val, "name"));
                    if (c_name.empty()) c_name = c_id;
                    if (c_name.empty()) {
                        ++c_idx;
                        continue;
                    }
                    double c_weight = c_val.contains("weight") ? clamp_double(c_val["weight"], 0.0, 100.0, 0.0) : 0.0;
                    bool c_drop = j_bool(c_val, "dropLowest", false);
                    bool c_is_lab = j_bool(c_val, "isLab", false);

                    json items_out = json::array();
                    if (c_val.contains("items") && c_val["items"].is_array()) {
                        size_t i_idx = 0;
                        for (const auto& i_val : c_val["items"]) {
                            if (!i_val.is_object()) {
                                ++i_idx;
                                continue;
                            }
                            std::string it_id = trim_str(j_str(i_val, "id"));
                            if (it_id.empty()) it_id = c_id + "_" + std::to_string(i_idx);
                            std::string it_title = trim_str(j_str(i_val, "title"));
                            if (it_title.empty()) it_title = "Item " + std::to_string(i_idx + 1);
                            double it_score = i_val.contains("score") ? clamp_double(i_val["score"], 0.0, 10000.0, 0.0) : 0.0;
                            double it_max = i_val.contains("maxScore") ? clamp_double(i_val["maxScore"], 1.0, 10000.0, 100.0) : 100.0;
                            std::string it_status = trim_str(j_str(i_val, "status"));
                            if (it_status != "not_started" && it_status != "in_progress" &&
                                it_status != "submitted" && it_status != "graded") {
                                it_status = j_bool(i_val, "graded", false) ? "graded" : "not_started";
                            }
                            bool it_graded = c_is_lab ? (it_status == "graded") : j_bool(i_val, "graded", false);
                            std::string it_due = trim_str(j_str(i_val, "due"));
                            items_out.push_back({
                                {"id", it_id},
                                {"title", it_title},
                                {"score", it_score},
                                {"maxScore", it_max},
                                {"graded", it_graded},
                                {"status", it_status},
                                {"due", it_due},
                            });
                            ++i_idx;
                        }
                    }
                    cats_out.push_back({
                        {"id", c_id},
                        {"name", c_name},
                        {"weight", c_weight},
                        {"dropLowest", c_drop},
                        {"isLab", c_is_lab},
                        {"items", items_out},
                    });
                    ++c_idx;
                }
            }
            subjects_out[key] = {
                {"credits", credits},
                {"absences", absences},
                {"maxAbsences", max_abs},
                {"targetGrade", target},
                {"categories", cats_out},
            };
        }
    }

    return {
        {"scale", scale},
        {"prevGpa", prev_gpa},
        {"prevCredits", prev_credits},
        {"subjects", subjects_out},
    };
}

json normalize_state(const json& raw) {
    json state = default_state();
    if (!raw.is_object()) return state;

    if (raw.contains("config") && raw["config"].is_object()) {
        const auto& ci = raw["config"];
        json cfg = default_config();
        std::string vp = trim_str(j_str(ci, "vaultPath"));
        if (!vp.empty()) cfg["vaultPath"] = vp;
        if (ci.contains("autoDnd")) cfg["autoDnd"] = j_bool(ci, "autoDnd", true);
        if (ci.contains("dryRunDnd")) cfg["dryRunDnd"] = j_bool(ci, "dryRunDnd", false);
        std::string om = trim_str(j_str(ci, "obsidianMode"));
        if (!om.empty()) cfg["obsidianMode"] = om;
        std::string pm = trim_str(j_str(ci, "pushMode"));
        if (pm == "create_only" || pm == "append_or_create" || pm == "overwrite") cfg["pushMode"] = pm;
        if (ci.contains("groupBySubjectFolder")) cfg["groupBySubjectFolder"] = j_bool(ci, "groupBySubjectFolder", true);
        std::string gm = trim_str(j_str(ci, "graphMode"));
        if (gm == "git" || gm == "skill" || gm == "radial" || gm == "metro" || gm == "constellation") cfg["graphMode"] = gm;
        state["config"] = cfg;
    }

    if (raw.contains("schedule") && raw["schedule"].is_array()) {
        std::vector<json> items;
        for (const auto& e : raw["schedule"]) {
            json norm;
            if (normalize_class(e, norm)) items.push_back(std::move(norm));
        }
        std::sort(items.begin(), items.end(), [](const json& a, const json& b) {
            int wa = a["weekday"].is_null() ? -1 : a["weekday"].get<int>();
            int wb = b["weekday"].is_null() ? -1 : b["weekday"].get<int>();
            if (wa != wb) return wa < wb;
            if (a["start"] != b["start"]) return a["start"].get<std::string>() < b["start"].get<std::string>();
            if (a["end"] != b["end"]) return a["end"].get<std::string>() < b["end"].get<std::string>();
            return a["subject"].get<std::string>() < b["subject"].get<std::string>();
        });
        state["schedule"] = items;
    }

    if (raw.contains("tasks") && raw["tasks"].is_array()) {
        json tasks = json::array();
        for (const auto& t : raw["tasks"]) {
            if (t.is_object()) tasks.push_back(t);
        }
        state["tasks"] = tasks;
    }

    if (raw.contains("draftsBySubject") && raw["draftsBySubject"].is_object()) {
        json drafts_out = json::object();
        for (auto& [k, v] : raw["draftsBySubject"].items()) {
            std::string subj = trim_str(k);
            if (subj.empty() || !v.is_object()) continue;
            std::string txt = j_str(v, "text");
            std::string topic = j_str(v, "topic");
            if (!txt.empty() || !topic.empty()) {
                drafts_out[subj] = {{"text", txt}, {"topic", topic}};
            }
        }
        state["draftsBySubject"] = drafts_out;
    }

    if (raw.contains("homeworkList") && raw["homeworkList"].is_array()) {
        json hw_out = json::array();
        for (const auto& e : raw["homeworkList"]) {
            if (!e.is_object()) continue;
            std::string txt = trim_str(j_str(e, "text"));
            if (txt.empty()) continue;
            std::string hid = trim_str(j_str(e, "id"));
            if (hid.empty()) hid = "hw_" + random_hex8();
            hw_out.push_back({
                {"id", hid},
                {"subject", trim_str(j_str(e, "subject"))},
                {"text", txt},
                {"date", trim_str(j_str(e, "date"))},
                {"done", j_bool(e, "done", false)},
            });
        }
        state["homeworkList"] = hw_out;
    }

    if (raw.contains("flashcardStats") && raw["flashcardStats"].is_object()) {
        json fc_out = json::object();
        for (auto& [k, v] : raw["flashcardStats"].items()) {
            std::string cid = trim_str(k);
            if (!cid.empty() && v.is_string()) {
                std::string s = v.get<std::string>();
                if (s == "known" || s == "repeat") fc_out[cid] = s;
            }
        }
        state["flashcardStats"] = fc_out;
    }

    if (raw.contains("customFlashcards") && raw["customFlashcards"].is_array()) {
        json cfc = json::array();
        for (const auto& e : raw["customFlashcards"]) {
            if (!e.is_object()) continue;
            std::string front = trim_str(j_str(e, "front"));
            std::string back = trim_str(j_str(e, "back"));
            if (front.empty() || back.empty()) continue;
            std::string subj = normalize_subject(j_str(e, "subject"));
            std::string cid = trim_str(j_str(e, "id"));
            if (cid.empty()) {
                cid = "fc_c_" + sha1_hex(to_lower_utf8(subj) + "||" + to_lower_utf8(front)).substr(0, 12);
            }
            std::string kind = trim_str(j_str(e, "kind", "custom"));
            if (kind != "custom" && kind != "import") kind = "custom";
            std::string src = trim_str(j_str(e, "source", "Своя карточка"));
            if (src.empty()) src = "Своя карточка";
            cfc.push_back({
                {"id", cid},
                {"subject", subj},
                {"front", front},
                {"back", back},
                {"source", src},
                {"kind", kind},
            });
        }
        state["customFlashcards"] = cfc;
    }

    if (raw.contains("gradesData") && raw["gradesData"].is_object()) {
        state["gradesData"] = normalize_grades_data(raw["gradesData"]);
    }
    if (raw.contains("graphSettings") && raw["graphSettings"].is_object()) {
        state["graphSettings"] = normalize_graph_settings(raw["graphSettings"]);
    }
    return state;
}

// =========================================================================
// Time helpers
// =========================================================================
std::string now_strftime(const char* fmt) {
    std::time_t t = std::time(nullptr);
    std::tm lt{};
    localtime_r(&t, &lt);
    char buf[64];
    std::strftime(buf, sizeof(buf), fmt, &lt);
    return std::string(buf);
}

std::string format_mtime_label(std::time_t mtime) {
    std::tm mod_tm{}, now_tm{};
    std::time_t now_t = std::time(nullptr);
    localtime_r(&mtime, &mod_tm);
    localtime_r(&now_t, &now_tm);
    char buf[32];
    if (mod_tm.tm_year == now_tm.tm_year && mod_tm.tm_yday == now_tm.tm_yday) {
        std::strftime(buf, sizeof(buf), "%H:%M", &mod_tm);
        return std::string("Сегодня ") + buf;
    }
    std::strftime(buf, sizeof(buf), "%d.%m %H:%M", &mod_tm);
    return std::string(buf);
}

std::string format_mtime_date(std::time_t mtime) {
    std::tm mod_tm{};
    localtime_r(&mtime, &mod_tm);
    char buf[16];
    std::strftime(buf, sizeof(buf), "%Y-%m-%d", &mod_tm);
    return std::string(buf);
}

// =========================================================================
// Security & Markdown / Flashcard / Graph Parsing (linear string_view)
// =========================================================================
bool is_moc_filename(std::string_view name) {
    std::string low = to_lower_utf8(trim_sv(name));
    if (low == "index.md" || low == "semester report.md") return true;
    auto ends_with = [](std::string_view s, std::string_view suf) {
        return s.size() >= suf.size() && s.substr(s.size() - suf.size()) == suf;
    };
    return ends_with(low, "— index.md") || ends_with(low, "- index.md");
}

bool is_sensitive_path(const fs::path& md_path, const fs::path& vault_dir) {
    static const std::unordered_set<std::string> sens = {
        "password", "passwords", "secret", "secrets", "token", "tokens",
        "apikey", "api_key", "credentials", "private", "keychain", "пароль", "пароли"
    };
    std::error_code ec;
    fs::path rel = fs::relative(md_path, vault_dir, ec);
    const fs::path& check = ec ? md_path : rel;
    for (const auto& part : check) {
        std::string ps = part.string();
        if (!ps.empty() && ps[0] == '.' && ps != "." && ps != "..") return true;
    }
    std::string stem_low = to_lower_utf8(trim_sv(md_path.stem().string()));
    if (sens.count(stem_low)) return true;
    if (stem_low.find("password") != std::string::npos ||
        stem_low.find("парол") != std::string::npos ||
        stem_low.find("secret") != std::string::npos) {
        return true;
    }
    return false;
}

std::string strip_quote_prefix(std::string_view line) {
    size_t i = 0;
    const size_t n = line.size();
    while (i < n) {
        size_t j = i;
        while (j < n && std::isspace(static_cast<unsigned char>(line[j]))) ++j;
        if (j < n && line[j] == '>') {
            i = j + 1;
            continue;
        }
        break;
    }
    return trim_str(line.substr(i));
}

bool starts_with_code_fence(std::string_view s) {
    return (s.size() >= 3 && s[0] == '`' && s[1] == '`' && s[2] == '`') ||
           (s.size() >= 3 && s[0] == '~' && s[1] == '~' && s[2] == '~');
}

bool starts_with_callout(std::string_view s) {
    if (s.size() < 4 || s[0] != '[' || s[1] != '!') return false;
    size_t i = 2;
    while (i < s.size() && (std::isalnum(static_cast<unsigned char>(s[i])) || s[i] == '_' || s[i] == '-')) ++i;
    return i > 2 && i < s.size() && s[i] == ']';
}

bool is_task_line(std::string_view s) {
    if (s.size() < 5) return false;
    if (s[0] != '-' && s[0] != '*' && s[0] != '+') return false;
    size_t i = 1;
    if (i >= s.size() || !std::isspace(static_cast<unsigned char>(s[i]))) return false;
    while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i;
    if (i + 2 >= s.size() || s[i] != '[' || s[i + 2] != ']') return false;
    char ch = s[i + 1];
    return ch == ' ' || ch == 'x' || ch == 'X';
}

bool is_open_task_line(std::string_view line) {
    auto s = trim_sv(line);
    if (s.size() < 6) return false;
    if (s[0] != '-' && s[0] != '*' && s[0] != '+') return false;
    size_t i = 1;
    while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i;
    if (i >= s.size() || s[i] != '[') return false;
    ++i;
    while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i;
    if (i >= s.size() || s[i] != ']') return false;
    ++i;
    if (i >= s.size() || !std::isspace(static_cast<unsigned char>(s[i]))) return false;
    while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i;
    return i < s.size();
}

bool is_pure_number(std::string_view s) {
    if (s.empty()) return false;
    size_t i = 0;
    if (s[i] == '+' || s[i] == '-') ++i;
    if (i >= s.size() || !std::isdigit(static_cast<unsigned char>(s[i]))) return false;
    while (i < s.size() && std::isdigit(static_cast<unsigned char>(s[i]))) ++i;
    if (i < s.size() && (s[i] == '.' || s[i] == ',')) {
        ++i;
        if (i >= s.size() || !std::isdigit(static_cast<unsigned char>(s[i]))) return false;
        while (i < s.size() && std::isdigit(static_cast<unsigned char>(s[i]))) ++i;
    }
    return i == s.size();
}

bool is_empty_placeholder(std::string_view b) {
    if (b == "`O()`" || b == "—" || b == "-") return true;
    if (b.size() >= 2 && std::all_of(b.begin(), b.end(), [](char c) { return c == '.'; })) return true;
    if (b.size() >= 3 && b.front() == '$' && b.back() == '$') {
        auto inner = b.substr(1, b.size() - 2);
        if (inner.find('$') == std::string_view::npos) {
            auto t = trim_sv(inner);
            if (!t.empty() && t.back() == '=') return true;
        }
    }
    return false;
}

std::string strip_quotes(std::string_view sv) {
    sv = trim_sv(sv);
    if (sv.size() >= 2 && ((sv.front() == '"' && sv.back() == '"') || (sv.front() == '\'' && sv.back() == '\''))) {
        return trim_str(sv.substr(1, sv.size() - 2));
    }
    return std::string(sv);
}

// Extract frontmatter (subject, title, date, tags) + body in a single pass
struct FrontmatterMeta {
    std::string subject;
    std::string title;
    std::string date;
    std::vector<std::string> tags;
    bool has_subject = false;
};

void extract_frontmatter(const std::string& raw, FrontmatterMeta& meta, std::string& body) {
    std::string norm = normalize_newlines(raw);
    if (norm.rfind("---\n", 0) != 0) {
        body = std::move(norm);
        return;
    }
    size_t pos = 4;
    size_t line_no = 1;
    size_t fm_end = std::string::npos;
    std::vector<std::string_view> fm_lines;
    while (pos <= norm.size() && line_no < 80) {
        size_t nl = norm.find('\n', pos);
        std::string_view ln = (nl == std::string::npos) ? std::string_view(norm).substr(pos)
                                                        : std::string_view(norm).substr(pos, nl - pos);
        if (trim_sv(ln) == "---") {
            fm_end = (nl == std::string::npos) ? norm.size() : (nl + 1);
            break;
        }
        fm_lines.push_back(ln);
        if (nl == std::string::npos) break;
        pos = nl + 1;
        ++line_no;
    }
    if (fm_end == std::string::npos) {
        body = std::move(norm);
        return;
    }

    bool in_tags_list = false;
    for (auto ln : fm_lines) {
        auto st = trim_sv(ln);
        if (in_tags_list) {
            if (st.size() >= 2 && st[0] == '-' && st[1] == ' ') {
                std::string tv = strip_quotes(st.substr(2));
                while (!tv.empty() && tv.front() == '#') tv.erase(tv.begin());
                tv = to_lower_utf8(tv);
                if (!tv.empty()) meta.tags.push_back(tv);
                continue;
            }
            in_tags_list = false;
        }
        size_t colon = st.find(':');
        if (colon == std::string_view::npos) continue;
        std::string key = to_lower_utf8(trim_sv(st.substr(0, colon)));
        std::string_view val_raw = trim_sv(st.substr(colon + 1));
        if (key == "subject" && !meta.has_subject) {
            std::string val = strip_quotes(val_raw);
            if (!val.empty()) {
                meta.subject = val;
                meta.has_subject = true;
            }
        } else if (key == "title" && meta.title.empty()) {
            meta.title = strip_quotes(val_raw);
        } else if (key == "date" && meta.date.empty()) {
            meta.date = strip_quotes(val_raw);
        } else if (key == "tags") {
            if (val_raw.empty()) {
                in_tags_list = true;
            } else {
                if (val_raw.front() == '[') val_raw.remove_prefix(1);
                if (!val_raw.empty() && val_raw.back() == ']') val_raw.remove_suffix(1);
                size_t p = 0;
                while (p <= val_raw.size()) {
                    size_t comma = val_raw.find(',', p);
                    auto part = (comma == std::string_view::npos) ? val_raw.substr(p) : val_raw.substr(p, comma - p);
                    std::string tv = strip_quotes(part);
                    while (!tv.empty() && tv.front() == '#') tv.erase(tv.begin());
                    tv = to_lower_utf8(tv);
                    if (!tv.empty()) meta.tags.push_back(tv);
                    if (comma == std::string_view::npos) break;
                    p = comma + 1;
                }
            }
        }
    }
    body = norm.substr(fm_end);
}

// Match YYYY-MM-DD — <subject> (— <topic>)?
bool parse_filename_date_parts(std::string_view stem, std::string& date_out, std::string& subj_out, std::string& topic_out) {
    if (stem.size() < 10) return false;
    for (int i : {0, 1, 2, 3, 5, 6, 8, 9}) {
        if (!std::isdigit(static_cast<unsigned char>(stem[i]))) return false;
    }
    if (stem[4] != '-' || stem[7] != '-') return false;
    date_out.assign(stem.substr(0, 10));

    auto skip_sep = [](std::string_view sv, size_t& pos) -> bool {
        while (pos < sv.size() && std::isspace(static_cast<unsigned char>(sv[pos]))) ++pos;
        if (pos >= sv.size()) return false;
        if (sv[pos] == '-') {
            ++pos;
        } else if (pos + 2 < sv.size() && static_cast<unsigned char>(sv[pos]) == 0xE2 &&
                   static_cast<unsigned char>(sv[pos + 1]) == 0x80 &&
                   (static_cast<unsigned char>(sv[pos + 2]) == 0x94 || static_cast<unsigned char>(sv[pos + 2]) == 0x93)) {
            pos += 3;
        } else {
            return false;
        }
        while (pos < sv.size() && std::isspace(static_cast<unsigned char>(sv[pos]))) ++pos;
        return true;
    };

    auto find_sep = [](std::string_view sv, size_t pos) -> size_t {
        for (size_t i = pos; i < sv.size(); ++i) {
            if (sv[i] == '-') return i;
            if (i + 2 < sv.size() && static_cast<unsigned char>(sv[i]) == 0xE2 &&
                static_cast<unsigned char>(sv[i + 1]) == 0x80 &&
                (static_cast<unsigned char>(sv[i + 2]) == 0x94 || static_cast<unsigned char>(sv[i + 2]) == 0x93)) {
                return i;
            }
        }
        return std::string_view::npos;
    };

    size_t pos = 10;
    if (!skip_sep(stem, pos)) return true;
    size_t next_sep = find_sep(stem, pos);
    if (next_sep == std::string_view::npos) {
        subj_out = trim_str(stem.substr(pos));
        return true;
    }
    subj_out = trim_str(stem.substr(pos, next_sep - pos));
    pos = next_sep;
    if (skip_sep(stem, pos)) {
        topic_out = trim_str(stem.substr(pos));
    }
    return true;
}

std::string strip_leading_date_dash(std::string_view stem) {
    if (stem.size() >= 10) {
        bool ok = true;
        for (int i : {0, 1, 2, 3, 5, 6, 8, 9}) {
            if (!std::isdigit(static_cast<unsigned char>(stem[i]))) {
                ok = false;
                break;
            }
        }
        if (ok && stem[4] == '-' && stem[7] == '-') {
            size_t pos = 10;
            while (pos < stem.size() && std::isspace(static_cast<unsigned char>(stem[pos]))) ++pos;
            if (pos < stem.size() && stem[pos] == '-') {
                ++pos;
                while (pos < stem.size() && std::isspace(static_cast<unsigned char>(stem[pos]))) ++pos;
                std::string res = trim_str(stem.substr(pos));
                return res.empty() ? std::string(stem) : res;
            }
            if (pos + 2 < stem.size() && static_cast<unsigned char>(stem[pos]) == 0xE2 &&
                static_cast<unsigned char>(stem[pos + 1]) == 0x80 &&
                (static_cast<unsigned char>(stem[pos + 2]) == 0x94 || static_cast<unsigned char>(stem[pos + 2]) == 0x93)) {
                pos += 3;
                while (pos < stem.size() && std::isspace(static_cast<unsigned char>(stem[pos]))) ++pos;
                std::string res = trim_str(stem.substr(pos));
                return res.empty() ? std::string(stem) : res;
            }
        }
    }
    return std::string(stem);
}

std::string infer_file_subject(const fs::path& md_path, const fs::path& vault_dir, const FrontmatterMeta& fm) {
    if (fm.has_subject) {
        std::string low = to_lower_utf8(trim_sv(fm.subject));
        if (low != "заметка" && low != "общий конспект") {
            return normalize_subject(fm.subject);
        }
    }
    std::error_code ec;
    fs::path rel = fs::relative(md_path, vault_dir, ec);
    if (!ec) {
        auto it = rel.begin();
        if (it != rel.end()) {
            std::string first = it->string();
            ++it;
            if (it != rel.end()) {
                return normalize_subject(first);
            }
        }
    }
    std::string d, s, t;
    if (parse_filename_date_parts(md_path.stem().string(), d, s, t) && !s.empty()) {
        return normalize_subject(s);
    }
    return "Заметки";
}

std::string clean_md_inline(std::string_view raw) {
    std::string s = trim_str(raw);
    // Strip **...** and __...__
    auto strip_pair = [](std::string& str, const char* delim) {
        size_t pos = 0;
        while ((pos = str.find(delim, pos)) != std::string::npos) {
            size_t end = str.find(delim, pos + 2);
            if (end == std::string::npos) break;
            if (end > pos + 2) {
                str.erase(end, 2);
                str.erase(pos, 2);
                pos = end - 2;
            } else {
                pos += 2;
            }
        }
    };
    strip_pair(s, "**");
    strip_pair(s, "__");
    if (s.size() >= 2 && s.front() == '`' && s.back() == '`' &&
        std::count(s.begin(), s.end(), '`') == 2) {
        s = trim_str(std::string_view(s).substr(1, s.size() - 2));
    }
    return collapse_ws(s);
}

bool is_step_header(std::string_view key) {
    std::string_view rest;
    if (key.rfind("step", 0) == 0) rest = key.substr(4);
    else if (key.rfind("шаг", 0) == 0) rest = key.substr(6);
    else if (key.rfind("этап", 0) == 0) rest = key.substr(8);
    else return false;
    rest = trim_sv(rest);
    if (rest.empty()) return false;
    for (unsigned char c : rest) {
        if (!std::isdigit(c)) return false;
    }
    return true;
}

bool is_ignored_term(std::string_view front) {
    static const std::unordered_set<std::string> ignored = {
        "дата", "date", "предмет", "subject", "статус", "status", "тема", "topic",
        "преподаватель", "professor", "teacher", "аудитория", "room", "section", "секция",
        "источник", "source", "дано", "given", "найти", "find", "ответ", "answer",
        "цель", "goal", "вывод", "conclusion", "погрешность", "шаги решения", "шаги перевода",
        "проблема", "причина", "фикс", "ситуация", "анализ", "hook", "thesis", "body 1",
        "body 2", "key ideas", "quotes", "reflection", "examples", "примеры", "пример",
        "example", "примечание", "note", "важно", "important", "подсказка", "tip", "формулы",
        "расчёт", "расчет", "решение", "замечания", "итоги", "область определения",
        "область значений", "производная", "определитель", "обратная", "неопределённость",
        "неопределенность", "метод", "единицы измерения", "условия применимости",
        "time complexity", "space complexity", "formula", "exceptions", "результат",
        "целая часть", "дробная часть", "схемотехнический вывод", "формула разложения",
    };

    std::string clean = trim_str(front);
    while (!clean.empty() && clean.back() == ':') clean.pop_back();
    clean = trim_str(clean);
    if (clean.empty() || clean.size() > 280) return true;

    auto norm_key = [](std::string_view sv) {
        std::string low = to_lower_utf8(sv);
        for (char& c : low) {
            if (c == ':' || c == '(' || c == ')' || c == '$') c = ' ';
        }
        return collapse_ws(low);
    };

    std::string key = norm_key(clean);
    if (key.empty() || ignored.count(key) || is_step_header(key)) return true;
    size_t paren = clean.find('(');
    if (paren != std::string::npos) {
        std::string prefix = norm_key(std::string_view(clean).substr(0, paren));
        if (!prefix.empty() && (ignored.count(prefix) || is_step_header(prefix))) return true;
    }
    return false;
}

bool is_valid_back(std::string_view back) {
    auto b = trim_sv(back);
    if (b.size() < 2) return false;
    return !is_empty_placeholder(b);
}

bool clean_scanned_front_no_russian(std::string& front, std::string& back) {
    if (!has_cyrillic(front)) return true;

    std::string nf = front;
    std::vector<std::string> hints;

    // Check trailing (inner)
    size_t rpar = nf.rfind(')');
    if (rpar != std::string::npos && trim_sv(std::string_view(nf).substr(rpar + 1)).empty()) {
        size_t lpar = nf.rfind('(', rpar);
        if (lpar != std::string::npos && nf.find('(', lpar + 1) == std::string::npos) {
            std::string outer = trim_str(std::string_view(nf).substr(0, lpar));
            std::string inner = trim_str(std::string_view(nf).substr(lpar + 1, rpar - lpar - 1));
            if (!outer.empty() && !has_cyrillic(outer) && has_cyrillic(inner)) {
                nf = outer;
                hints.push_back(inner);
            } else if (!inner.empty() && !has_cyrillic(inner) && has_latin(inner) && has_cyrillic(outer)) {
                nf = inner;
                hints.push_back(outer);
            }
        }
    }

    if (has_cyrillic(nf) && nf.find('/') != std::string::npos) {
        std::vector<std::string> non_cyr, cyr_parts;
        size_t p = 0;
        while (p <= nf.size()) {
            size_t sl = nf.find('/', p);
            std::string part = trim_str(sl == std::string::npos ? std::string_view(nf).substr(p)
                                                                : std::string_view(nf).substr(p, sl - p));
            if (!part.empty()) {
                if (has_cyrillic(part)) cyr_parts.push_back(part);
                else if (has_latin(part)) non_cyr.push_back(part);
            }
            if (sl == std::string::npos) break;
            p = sl + 1;
        }
        if (!non_cyr.empty() && !cyr_parts.empty()) {
            nf.clear();
            for (size_t i = 0; i < non_cyr.size(); ++i) {
                if (i > 0) nf += " / ";
                nf += non_cyr[i];
            }
            for (auto& cp : cyr_parts) hints.push_back(std::move(cp));
        }
    }

    if (has_cyrillic(nf)) {
        // Strip any (...) containing Cyrillic
        std::string rebuilt;
        size_t i = 0;
        while (i < nf.size()) {
            if (nf[i] == '(') {
                size_t close = nf.find(')', i + 1);
                if (close != std::string::npos && nf.find('(', i + 1) > close) {
                    std::string inner = trim_str(std::string_view(nf).substr(i + 1, close - i - 1));
                    if (has_cyrillic(inner)) {
                        if (!inner.empty()) hints.push_back(inner);
                        i = close + 1;
                        continue;
                    }
                }
            }
            rebuilt.push_back(nf[i]);
            ++i;
        }
        nf = collapse_ws(rebuilt);
        auto is_trim_ch = [](char c) {
            return c == ' ' || c == '-' || c == ':' || c == '/' || c == ',' || c == '.';
        };
        while (!nf.empty() && is_trim_ch(nf.front())) nf.erase(nf.begin());
        while (!nf.empty() && is_trim_ch(nf.back())) nf.pop_back();
    }

    if (nf.empty() || has_cyrillic(nf)) return false;

    std::string nb = back;
    for (const auto& h : hints) {
        if (!h.empty() && to_lower_utf8(nb).find(to_lower_utf8(h)) == std::string::npos) {
            nb = nb.empty() ? h : (h + " — " + nb);
        }
    }
    front = std::move(nf);
    back = std::move(nb);
    return true;
}

std::vector<std::string> split_table_row(std::string_view line) {
    auto s = trim_sv(line);
    if (!s.empty() && s.front() == '|') s.remove_prefix(1);
    if (!s.empty() && s.back() == '|' && !(s.size() >= 2 && s[s.size() - 2] == '\\')) {
        s.remove_suffix(1);
    }
    std::vector<std::string> cells;
    std::string cur;
    for (size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '\\' && i + 1 < s.size() && s[i + 1] == '|') {
            cur.push_back('|');
            ++i;
        } else if (s[i] == '|') {
            cells.push_back(trim_str(cur));
            cur.clear();
        } else {
            cur.push_back(s[i]);
        }
    }
    cells.push_back(trim_str(cur));
    return cells;
}

bool is_table_separator(const std::vector<std::string>& cells) {
    if (cells.size() < 2) return false;
    for (const auto& c : cells) {
        auto s = trim_sv(c);
        if (s.size() < 2) return false;
        size_t l = 0, r = s.size();
        if (s[l] == ':') ++l;
        if (r > l && s[r - 1] == ':') --r;
        if (r - l < 2) return false;
        for (size_t i = l; i < r; ++i) {
            if (s[i] != '-') return false;
        }
    }
    return true;
}

struct RawCard {
    std::string subject;
    std::string front;
    std::string back;
    std::string source;
    std::string kind;
};

void parse_table_block(const std::vector<std::string>& rows, const std::string& subject,
                       const std::string& source, std::vector<RawCard>& out) {
    static const std::unordered_set<std::string> non_card_hdrs = {
        "№", "#", "a", "x", "$x$", "dec", "dec (10)", "дано", "given"
    };
    static const std::array<std::string_view, 38> vocab_kws = {
        "word", "term", "термин", "слово", "meaning", "definition", "определение",
        "перевод", "translation", "система", "понятие", "концепт", "concept",
        "symbol", "обозначение", "величина", "quantity", "formula", "формула",
        "тип", "type", "command", "команда", "operator", "оператор", "метод",
        "method", "keyword", "vocab", "glossary", "example", "пример",
        "описание", "description", "применение", "значение", "критерий", "термины"
    };

    if (rows.size() < 3) return;
    auto headers = split_table_row(rows[0]);
    auto sep = split_table_row(rows[1]);
    if (headers.size() < 2 || !is_table_separator(sep)) return;

    std::string first_hdr = to_lower_utf8(clean_md_inline(headers[0]));
    if (non_card_hdrs.count(first_hdr)) return;

    std::vector<std::vector<std::string>> data_rows;
    data_rows.reserve(rows.size() - 2);
    for (size_t i = 2; i < rows.size(); ++i) data_rows.push_back(split_table_row(rows[i]));

    std::string hdr_joined;
    for (const auto& h : headers) {
        if (!hdr_joined.empty()) hdr_joined.push_back(' ');
        hdr_joined += to_lower_utf8(clean_md_inline(h));
    }
    bool has_vocab_hdr = false;
    for (auto kw : vocab_kws) {
        if (hdr_joined.find(kw) != std::string::npos) {
            has_vocab_hdr = true;
            break;
        }
    }
    bool has_bold_col0 = false;
    for (const auto& r : data_rows) {
        if (r.size() >= 2 && r[0].find("**") != std::string::npos) {
            has_bold_col0 = true;
            break;
        }
    }
    if (!has_vocab_hdr && !has_bold_col0) return;

    for (const auto& cells : data_rows) {
        if (cells.size() < 2) continue;
        std::string front = clean_md_inline(cells[0]);
        std::string col1 = clean_md_inline(cells[1]);
        if (front.empty() || col1.empty()) continue;
        if (is_pure_number(front) || is_ignored_term(front)) continue;

        std::string back = col1;
        for (size_t k = 2; k < cells.size(); ++k) {
            std::string extra = clean_md_inline(cells[k]);
            if (extra.empty()) continue;
            std::string h_label = (k < headers.size()) ? clean_md_inline(headers[k]) : "";
            std::string h_low = to_lower_utf8(h_label);
            if (h_low.find("example") != std::string::npos || h_low.find("пример") != std::string::npos) {
                back += "\nПример: " + extra;
            } else if (!h_label.empty()) {
                back += " · " + h_label + ": " + extra;
            } else {
                back += " · " + extra;
            }
        }
        if (!is_valid_back(back)) continue;
        out.push_back({subject, std::move(front), std::move(back), source, "table"});
    }
}

// Match optional bullet/numbered prefix + **Front:** Back OR **Front** —/–/:/ - Back
bool match_bold_def(std::string_view line, std::string& front_out, std::string& back_out) {
    size_t i = 0;
    const size_t n = line.size();
    // Optional "- ", "* ", "+ ", or "1. "
    if (n >= 2 && (line[0] == '-' || line[0] == '*' || line[0] == '+') && std::isspace(static_cast<unsigned char>(line[1]))) {
        i = 2;
        while (i < n && std::isspace(static_cast<unsigned char>(line[i]))) ++i;
    } else if (n >= 3 && std::isdigit(static_cast<unsigned char>(line[0]))) {
        size_t j = 0;
        while (j < n && std::isdigit(static_cast<unsigned char>(line[j]))) ++j;
        if (j + 1 < n && line[j] == '.' && std::isspace(static_cast<unsigned char>(line[j + 1]))) {
            i = j + 2;
            while (i < n && std::isspace(static_cast<unsigned char>(line[i]))) ++i;
        }
    }
    if (i + 4 >= n || line[i] != '*' || line[i + 1] != '*') return false;
    size_t start = i + 2;
    size_t close = line.find("**", start);
    if (close == std::string_view::npos || close == start || (close - start) > 280) return false;
    auto inner = line.substr(start, close - start);
    if (inner.find('*') != std::string_view::npos) return false;

    size_t after = close + 2;
    // Pattern 1: **Front:** Back
    if (!inner.empty() && inner.back() == ':') {
        front_out = trim_str(inner.substr(0, inner.size() - 1));
        back_out = trim_str(line.substr(after));
        return !front_out.empty();
    }
    // Pattern 2: **Front** (— | – | : | " - ") Back
    size_t p = after;
    while (p < n && std::isspace(static_cast<unsigned char>(line[p]))) ++p;
    if (p >= n) return false;
    if (line[p] == ':') {
        front_out = trim_str(inner);
        back_out = trim_str(line.substr(p + 1));
        return !front_out.empty();
    }
    if (p + 2 < n && static_cast<unsigned char>(line[p]) == 0xE2 &&
        static_cast<unsigned char>(line[p + 1]) == 0x80 &&
        (static_cast<unsigned char>(line[p + 2]) == 0x94 || static_cast<unsigned char>(line[p + 2]) == 0x93)) {
        front_out = trim_str(inner);
        back_out = trim_str(line.substr(p + 3));
        return !front_out.empty();
    }
    if (p > after && line[p] == '-' && p + 1 < n && std::isspace(static_cast<unsigned char>(line[p + 1]))) {
        front_out = trim_str(inner);
        back_out = trim_str(line.substr(p + 2));
        return !front_out.empty();
    }
    return false;
}

bool match_math_bullet(std::string_view line, std::string& front_out, std::string& back_out) {
    if (line.size() < 7 || (line[0] != '-' && line[0] != '*' && line[0] != '+')) return false;
    size_t i = 1;
    if (!std::isspace(static_cast<unsigned char>(line[i]))) return false;
    while (i < line.size() && std::isspace(static_cast<unsigned char>(line[i]))) ++i;
    if (i >= line.size() || line[i] != '$') return false;
    size_t close = line.find('$', i + 1);
    if (close == std::string_view::npos || close == i + 1 || (close - i) > 42) return false;
    auto math_tok = line.substr(i, close - i + 1);
    size_t p = close + 1;
    while (p < line.size() && std::isspace(static_cast<unsigned char>(line[p]))) ++p;
    if (p >= line.size()) return false;
    size_t sep_end = p;
    if (line[p] == '-') {
        sep_end = p + 1;
    } else if (p + 2 < line.size() && static_cast<unsigned char>(line[p]) == 0xE2 &&
               static_cast<unsigned char>(line[p + 1]) == 0x80 &&
               (static_cast<unsigned char>(line[p + 2]) == 0x94 || static_cast<unsigned char>(line[p + 2]) == 0x93)) {
        sep_end = p + 3;
    } else {
        return false;
    }
    if (sep_end >= line.size() || !std::isspace(static_cast<unsigned char>(line[sep_end]))) return false;
    auto rest = trim_sv(line.substr(sep_end));
    if (rest.empty()) return false;
    front_out = std::string(math_tok);
    back_out = clean_md_inline(rest);
    return true;
}

std::vector<RawCard> parse_markdown_flashcards(const std::string& text, const std::string& subject, const std::string& source) {
    FrontmatterMeta fm;
    std::string body;
    extract_frontmatter(text, fm, body);

    std::vector<std::string_view> lines;
    size_t pos = 0;
    while (pos <= body.size()) {
        size_t nl = body.find('\n', pos);
        lines.push_back(nl == std::string::npos ? std::string_view(body).substr(pos)
                                                : std::string_view(body).substr(pos, nl - pos));
        if (nl == std::string::npos) break;
        pos = nl + 1;
    }

    std::vector<RawCard> cards;
    bool in_fence = false;
    size_t i = 0;
    const size_t n = lines.size();

    while (i < n) {
        std::string stripped = strip_quote_prefix(lines[i]);
        if (starts_with_code_fence(stripped)) {
            in_fence = !in_fence;
            ++i;
            continue;
        }
        if (in_fence) {
            ++i;
            continue;
        }

        size_t pipe_cnt = static_cast<size_t>(std::count(stripped.begin(), stripped.end(), '|'));
        if (pipe_cnt > 0 && ((!stripped.empty() && stripped[0] == '|') || pipe_cnt >= 2)) {
            std::vector<std::string> block;
            while (i < n) {
                std::string cand = strip_quote_prefix(lines[i]);
                if (!cand.empty() && cand.find('|') != std::string::npos && !starts_with_code_fence(cand)) {
                    block.push_back(std::move(cand));
                    ++i;
                } else {
                    break;
                }
            }
            if (block.size() >= 3 && is_table_separator(split_table_row(block[1]))) {
                parse_table_block(block, subject, source, cards);
                continue;
            }
            for (const auto& lt : block) {
                if (starts_with_callout(lt) || (!lt.empty() && lt[0] == '#') || is_task_line(lt)) continue;
                std::string f, b;
                if (match_bold_def(lt, f, b)) {
                    f = clean_md_inline(f);
                    while (!f.empty() && f.back() == ':') f.pop_back();
                    f = trim_str(f);
                    b = clean_md_inline(b);
                    if (!is_ignored_term(f) && is_valid_back(b)) {
                        cards.push_back({subject, std::move(f), std::move(b), source, "definition"});
                    }
                }
            }
            continue;
        }

        if (stripped.empty() || starts_with_callout(stripped) || stripped[0] == '#' || is_task_line(stripped)) {
            ++i;
            continue;
        }

        std::string f, b;
        if (match_bold_def(stripped, f, b)) {
            f = clean_md_inline(f);
            while (!f.empty() && f.back() == ':') f.pop_back();
            f = trim_str(f);
            b = clean_md_inline(b);
            size_t next_i = i + 1;
            if (b.empty()) {
                size_t j = i + 1;
                while (j < n && strip_quote_prefix(lines[j]).empty()) ++j;
                if (j < n) {
                    std::string nxt = strip_quote_prefix(lines[j]);
                    if (nxt.rfind("$$", 0) == 0) {
                        std::string joined = nxt;
                        if (nxt == "$$" || nxt.size() <= 2 || nxt.substr(nxt.size() - 2) != "$$") {
                            size_t k = j + 1;
                            while (k < n) {
                                std::string fl = strip_quote_prefix(lines[k]);
                                if (!fl.empty()) {
                                    if (!joined.empty()) joined.push_back(' ');
                                    joined += fl;
                                }
                                ++k;
                                if (fl.find("$$") != std::string::npos) break;
                            }
                            next_i = k;
                        } else {
                            next_i = j + 1;
                        }
                        b = trim_str(joined);
                    }
                }
            }
            if (!is_ignored_term(f) && is_valid_back(b)) {
                cards.push_back({subject, std::move(f), std::move(b), source, "definition"});
                i = next_i;
                continue;
            }
        }

        if (match_math_bullet(stripped, f, b)) {
            if (!is_ignored_term(f) && is_valid_back(b)) {
                cards.push_back({subject, std::move(f), std::move(b), source, "definition"});
            }
        }
        ++i;
    }
    return cards;
}

// =========================================================================
// Commands
// =========================================================================
json cmd_load_state(const std::string& path_arg) {
    fs::path st_path = path_arg.empty() ? default_state_path() : fs::weakly_canonical(expand_home(path_arg));
    std::error_code ec;
    if (!fs::exists(st_path, ec)) {
        json st = default_state();
        std::string dumped = st.dump(2, ' ', false, json::error_handler_t::replace) + "\n";
        if (!atomic_write_bytes(st_path, dumped, true)) {
            return {{"ok", false}, {"error", "Cannot initialize state file " + st_path.string()}};
        }
        return {{"ok", true}, {"state", st}, {"path", st_path.string()}, {"created", true}};
    }
    std::string raw_txt;
    if (!read_file_bytes(st_path, raw_txt)) {
        return {{"ok", false}, {"error", "Cannot read state file " + st_path.string()}};
    }
    try {
        json raw = json::parse(raw_txt);
        return {{"ok", true}, {"state", normalize_state(raw)}, {"path", st_path.string()}, {"created", false}};
    } catch (const std::exception& exc) {
        return {{"ok", false}, {"error", std::string("Cannot read state file ") + st_path.string() + ": " + exc.what()}};
    }
}

json cmd_save_state(const std::string& json_str, const std::string& path_arg) {
    fs::path st_path = path_arg.empty() ? default_state_path() : fs::weakly_canonical(expand_home(path_arg));
    json raw;
    try {
        raw = json::parse(json_str);
    } catch (const std::exception& exc) {
        return {{"ok", false}, {"error", std::string("Invalid state JSON: ") + exc.what()}};
    }
    json st = normalize_state(raw);
    std::string dumped = st.dump(2, ' ', false, json::error_handler_t::replace) + "\n";
    if (!atomic_write_bytes(st_path, dumped, true)) {
        return {{"ok", false}, {"error", "Cannot save state file " + st_path.string()}};
    }
    return {{"ok", true}, {"path", st_path.string()}};
}

std::string update_subject_moc(const fs::path& vault_dir, const std::string& subject,
                               const std::string& safe_subject, const std::string& note_stem,
                               const std::string& date_str, bool group_by_folder) {
    fs::path moc_path = group_by_folder
                            ? (vault_dir / safe_subject / "Index.md")
                            : (vault_dir / (safe_subject + " — Index.md"));
    std::error_code ec;
    fs::create_directories(moc_path.parent_path(), ec);
    std::string link_token = "[[" + note_stem + "]]";
    std::string entry_line = "- " + date_str + " · " + link_token;

    if (!fs::exists(moc_path, ec)) {
        std::string subj_tag = slugify_tag(subject);
        std::string tags_str = "moc, university";
        if (!subj_tag.empty() && subj_tag != "moc" && subj_tag != "university") {
            tags_str += ", " + subj_tag;
        }
        std::string content =
            "---\n"
            "subject: " + yaml_quote(subject) + "\n"
            "type: moc\n"
            "tags: [" + tags_str + "]\n"
            "---\n\n"
            "# " + subject + " — Оглавление\n\n" +
            entry_line + "\n";
        atomic_write_bytes(moc_path, content, false);
        return moc_path.string();
    }

    std::string existing;
    if (read_file_bytes(moc_path, existing)) {
        if (existing.find(link_token) != std::string::npos) return moc_path.string();
        std::string sep = (existing.empty() || existing.back() == '\n') ? "" : "\n";
        atomic_write_bytes(moc_path, existing + sep + entry_line + "\n", false);
    }
    return moc_path.string();
}

json cmd_push_obsidian(const std::string& json_str) {
    json payload;
    try {
        payload = json::parse(json_str);
    } catch (const std::exception& exc) {
        return {{"ok", false}, {"error", std::string("Invalid payload JSON: ") + exc.what()}};
    }
    if (!payload.is_object()) return {{"ok", false}, {"error", "Payload must be a JSON object."}};

    std::string content = rtrim_str(j_str(payload, "content"));
    if (trim_sv(content).empty()) {
        return {{"ok", false}, {"error", "Текст конспекта пуст. Введите заметку перед сохранением."}};
    }
    std::string vault_raw = trim_str(j_str(payload, "vault_path"));
    if (vault_raw.empty()) return {{"ok", false}, {"error", "Путь к Obsidian Vault не указан."}};

    std::string push_mode = trim_str(j_str(payload, "push_mode", "append_or_create"));
    if (push_mode != "create_only" && push_mode != "append_or_create" && push_mode != "overwrite") {
        return {{"ok", false}, {"error", "Неизвестный режим записи: " + push_mode}};
    }

    std::string subject = trim_str(j_str(payload, "subject"));
    if (subject.empty()) subject = "Заметка";
    std::string note_title = trim_str(j_str(payload, "note_title"));
    std::string date_str = trim_str(j_str(payload, "date"));
    if (date_str.empty()) date_str = now_strftime("%Y-%m-%d");
    std::string time_start = trim_str(j_str(payload, "time_start"));
    std::string time_end = trim_str(j_str(payload, "time_end"));
    std::string room = trim_str(j_str(payload, "room"));
    std::string cls_type = trim_str(j_str(payload, "type"));
    std::string teacher = trim_str(j_str(payload, "teacher"));
    std::string weekday = trim_str(j_str(payload, "weekday"));
    std::string time_now = trim_str(j_str(payload, "time_now"));
    if (time_now.empty()) time_now = now_strftime("%H:%M:%S");
    bool group_by_folder = j_bool(payload, "group_by_subject_folder", true);

    std::string safe_subject = sanitize_filename(subject);
    std::string safe_title = note_title.empty() ? "" : sanitize_filename(note_title);
    std::string stem = safe_title.empty() ? (date_str + " — " + safe_subject)
                                          : (date_str + " — " + safe_subject + " — " + safe_title);
    std::string filename = stem + ".md";

    std::error_code ec;
    fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
    if (ec || vault_dir.empty()) vault_dir = expand_home(vault_raw);
    fs::path target_dir = group_by_folder ? (vault_dir / safe_subject) : vault_dir;
    fs::create_directories(target_dir, ec);
    if (ec) {
        return {{"ok", false}, {"error", "Не удалось создать каталог Vault (" + vault_raw + "): " + ec.message()}};
    }

    std::ostringstream fm;
    fm << "---\n";
    fm << "subject: " << yaml_quote(subject) << "\n";
    fm << "date: " << date_str << "\n";
    if (!teacher.empty()) fm << "professor: " << yaml_quote(teacher) << "\n";
    if (!room.empty()) fm << "room: " << yaml_quote(room) << "\n";
    if (!cls_type.empty()) fm << "section: " << yaml_quote(cls_type) << "\n";
    if (!weekday.empty()) fm << "day: " << yaml_quote(weekday) << "\n";
    if (!time_start.empty()) fm << "time_start: " << yaml_quote(time_start) << "\n";
    if (!time_end.empty()) fm << "time_end: " << yaml_quote(time_end) << "\n";
    std::string subj_tag = slugify_tag(subject);
    std::string tags_str = "lecture, university";
    if (!subj_tag.empty() && subj_tag != "lecture" && subj_tag != "university") {
        tags_str += ", " + subj_tag;
    }
    fm << "tags: [" << tags_str << "]\n---\n\n";
    std::string frontmatter = fm.str();

    fs::path target_file = target_dir / filename;
    std::string action;
    bool ok = false;
    if (push_mode == "create_only") {
        if (fs::exists(target_file, ec)) {
            bool picked = false;
            for (int n = 2; n < 1000; ++n) {
                std::string cand_name = stem + " (" + std::to_string(n) + ").md";
                fs::path cand = target_dir / cand_name;
                if (!fs::exists(cand, ec)) {
                    target_file = cand;
                    filename = cand_name;
                    picked = true;
                    break;
                }
            }
            if (!picked) {
                return {{"ok", false}, {"error", "Достигнут лимит копий (999) для файла: " + stem + ".md"}, {"path", target_file.string()}};
            }
        }
        ok = atomic_write_bytes(target_file, frontmatter + content + "\n", false);
        action = "created";
    } else if (fs::exists(target_file, ec)) {
        if (push_mode == "append_or_create") {
            std::string existing;
            read_file_bytes(target_file, existing);
            std::string sep = (!existing.empty() && existing.back() == '\n') ? "" : "\n";
            ok = atomic_write_bytes(target_file, existing + sep + "\n---\n## Запись от " + time_now + "\n\n" + content + "\n", false);
            action = "appended";
        } else {
            ok = atomic_write_bytes(target_file, frontmatter + content + "\n", false);
            action = "overwritten";
        }
    } else {
        ok = atomic_write_bytes(target_file, frontmatter + content + "\n", false);
        action = "created";
    }

    if (!ok) {
        return {{"ok", false}, {"error", "Ошибка записи файла " + target_file.string()}};
    }
    std::string moc_path = update_subject_moc(vault_dir, subject, safe_subject, target_file.stem().string(), date_str, group_by_folder);
    return {{"ok", true}, {"path", target_file.string()}, {"action", action}, {"filename", filename}, {"mocPath", moc_path}};
}

json cmd_export_semester_report(const std::string& json_str) {
    json payload;
    try {
        payload = json::parse(json_str);
    } catch (const std::exception& exc) {
        return {{"ok", false}, {"error", std::string("Invalid payload JSON: ") + exc.what()}};
    }
    if (!payload.is_object()) return {{"ok", false}, {"error", "Payload must be a JSON object."}};

    std::string vault_raw = trim_str(j_str(payload, "vault_path"));
    if (vault_raw.empty()) return {{"ok", false}, {"error", "Путь к Obsidian Vault не указан."}};
    std::string content = rtrim_str(j_str(payload, "content"));
    if (content.empty()) return {{"ok", false}, {"error", "Содержимое отчёта пусто."}};
    std::string date_str = trim_str(j_str(payload, "date"));
    if (date_str.empty()) date_str = now_strftime("%Y-%m-%d");

    std::error_code ec;
    fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
    if (ec || vault_dir.empty()) vault_dir = expand_home(vault_raw);
    fs::create_directories(vault_dir, ec);
    if (ec) return {{"ok", false}, {"error", "Не удалось создать каталог Vault (" + vault_raw + "): " + ec.message()}};

    fs::path target_file = vault_dir / "Semester Report.md";
    std::string fm = "---\ntype: semester_report\ndate: " + date_str + "\ntags: [university, gpa]\n---\n\n";
    if (!atomic_write_bytes(target_file, fm + content + "\n", false)) {
        return {{"ok", false}, {"error", "Ошибка записи отчёта"}};
    }
    return {{"ok", true}, {"path", target_file.string()}, {"filename", target_file.filename().string()}};
}

json cmd_list_recent_notes(const std::string& subject_arg, const std::string& vault_arg,
                           const std::string& limit_arg) {
    std::string subject = trim_str(subject_arg);
    std::string norm_subject = normalize_subject(subject);
    std::string safe_subject = sanitize_filename(subject);
    int limit = 5;
    if (!limit_arg.empty()) {
        try {
            limit = std::stoi(limit_arg);
        } catch (...) {
            limit = 5;
        }
    }
    limit = std::max(1, std::min(20, limit));

    std::string vault_raw = trim_str(vault_arg);
    if (vault_raw.empty()) return {{"ok", true}, {"notes", json::array()}, {"subject", subject}};
    std::error_code ec;
    fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
    if (ec || !fs::is_directory(vault_dir, ec)) {
        return {{"ok", true}, {"notes", json::array()}, {"subject", subject}};
    }

    std::unordered_map<std::string, std::pair<fs::path, std::time_t>> found;
    auto consider = [&](const fs::path& p) {
        if (!fs::is_regular_file(p, ec)) return;
        if (to_lower_utf8(p.extension().string()) != ".md") return;
        if (is_moc_filename(p.filename().string()) || is_sensitive_path(p, vault_dir)) return;
        fs::path rp = fs::weakly_canonical(p, ec);
        if (ec) rp = p;
        std::string key = rp.string();
        if (found.count(key)) return;
        struct stat st{};
        if (stat(rp.c_str(), &st) == 0) {
            found.emplace(key, std::make_pair(rp, st.st_mtime));
        }
    };

    auto opts = fs::directory_options::skip_permission_denied;
    fs::path exact_dir = vault_dir / safe_subject;
    if (fs::is_directory(exact_dir, ec) && !exact_dir.filename().string().empty() &&
        exact_dir.filename().string()[0] != '.') {
        for (auto it = fs::recursive_directory_iterator(exact_dir, opts, ec);
             !ec && it != fs::recursive_directory_iterator(); it.increment(ec)) {
            consider(it->path());
        }
    }

    fs::path exact_canon = fs::exists(exact_dir, ec) ? fs::weakly_canonical(exact_dir, ec) : fs::path{};
    std::string norm_low = to_lower_utf8(norm_subject);
    for (auto it = fs::directory_iterator(vault_dir, opts, ec);
         !ec && it != fs::directory_iterator(); it.increment(ec)) {
        if (!it->is_directory(ec)) continue;
        std::string nm = it->path().filename().string();
        if (nm.empty() || nm[0] == '.' || nm == "assets") continue;
        if (!exact_canon.empty() && fs::weakly_canonical(it->path(), ec) == exact_canon) continue;
        if (to_lower_utf8(normalize_subject(nm)) == norm_low) {
            for (auto rit = fs::recursive_directory_iterator(it->path(), opts, ec);
                 !ec && rit != fs::recursive_directory_iterator(); rit.increment(ec)) {
                consider(rit->path());
            }
        }
    }

    std::string subj_low = to_lower_utf8(subject);
    std::string safe_low = to_lower_utf8(safe_subject);
    for (auto it = fs::directory_iterator(vault_dir, opts, ec);
         !ec && it != fs::directory_iterator(); it.increment(ec)) {
        if (!it->is_regular_file(ec)) continue;
        const auto& p = it->path();
        if (to_lower_utf8(p.extension().string()) != ".md") continue;
        if (is_moc_filename(p.filename().string()) || is_sensitive_path(p, vault_dir)) continue;
        std::string stem_low = to_lower_utf8(p.stem().string());
        bool matched = (!subj_low.empty() && stem_low.find(subj_low) != std::string::npos) ||
                       (!safe_low.empty() && stem_low.find(safe_low) != std::string::npos) ||
                       (!norm_low.empty() && stem_low.find(norm_low) != std::string::npos);
        if (!matched) {
            std::string head;
            if (read_file_bytes(p, head, 1024)) {
                FrontmatterMeta fm;
                std::string dummy;
                extract_frontmatter(head, fm, dummy);
                if (fm.has_subject && to_lower_utf8(normalize_subject(fm.subject)) == norm_low) {
                    matched = true;
                }
            }
        }
        if (matched) consider(p);
    }

    std::vector<std::pair<fs::path, std::time_t>> ordered;
    ordered.reserve(found.size());
    for (auto& [k, v] : found) ordered.push_back(std::move(v));
    std::sort(ordered.begin(), ordered.end(), [](const auto& a, const auto& b) { return a.second > b.second; });
    if (static_cast<int>(ordered.size()) > limit) ordered.resize(static_cast<size_t>(limit));

    json notes_out = json::array();
    for (const auto& [p, mt] : ordered) {
        notes_out.push_back({
            {"name", p.stem().string()},
            {"filename", p.filename().string()},
            {"path", p.string()},
            {"mtimeLabel", format_mtime_label(mt)},
        });
    }
    return {{"ok", true}, {"notes", notes_out}, {"subject", subject}};
}

json cmd_read_note(const std::string& path_arg) {
    std::string raw_path = trim_str(path_arg);
    if (raw_path.empty()) return {{"ok", false}, {"error", "Путь к файлу не указан."}};
    std::error_code ec;
    fs::path note_path = fs::weakly_canonical(expand_home(raw_path), ec);
    if (ec || !fs::exists(note_path, ec) || !fs::is_regular_file(note_path, ec)) {
        return {{"ok", false}, {"error", "Файл не найден: " + note_path.string()}};
    }
    if (to_lower_utf8(note_path.extension().string()) != ".md") {
        return {{"ok", false}, {"error", "Можно загружать только Markdown-файлы (.md)."}};
    }
    if (is_sensitive_path(note_path, note_path.parent_path())) {
        return {{"ok", false}, {"error", "Чтение этого файла запрещено."}};
    }
    if (fs::file_size(note_path, ec) > MAX_IMPORT_BYTES) {
        return {{"ok", false}, {"error", "Файл слишком большой (максимум 1 МБ)."}};
    }
    std::string raw_text;
    if (!read_file_bytes(note_path, raw_text)) {
        return {{"ok", false}, {"error", "Не удалось прочитать файл"}};
    }

    FrontmatterMeta fm;
    std::string body;
    extract_frontmatter(raw_text, fm, body);
    size_t lstrip = 0;
    while (lstrip < body.size() && body[lstrip] == '\n') ++lstrip;
    if (lstrip > 0) body.erase(0, lstrip);

    std::string title = fm.title;
    if (title.empty()) {
        std::string d, s, t;
        if (parse_filename_date_parts(note_path.stem().string(), d, s, t) && !t.empty()) {
            title = t;
        }
    }
    return {
        {"ok", true},
        {"body", body},
        {"title", title},
        {"path", note_path.string()},
        {"filename", note_path.filename().string()},
    };
}

// =========================================================================
// Flashcards Scanner with per-file (path, mtime, size) disk cache
// =========================================================================
json cmd_scan_flashcards(const std::string& vault_arg, const std::string& drafts_json) {
    std::unordered_set<std::string> seen_keys;
    json cards_out = json::array();

    auto add_cards = [&](const std::vector<RawCard>& raw_cards) {
        for (const auto& c : raw_cards) {
            std::string front = c.front;
            std::string back = c.back;
            if (!clean_scanned_front_no_russian(front, back)) continue;
            std::string key = to_lower_utf8(c.subject) + "||" + to_lower_utf8(front);
            if (!seen_keys.insert(key).second) continue;
            std::string digest = sha1_hex(key).substr(0, 12);
            cards_out.push_back({
                {"id", "fc_" + digest},
                {"subject", c.subject},
                {"front", front},
                {"back", back},
                {"source", c.source},
                {"kind", c.kind},
            });
        }
    };

    if (!trim_sv(drafts_json).empty()) {
        try {
            json drafts_obj = json::parse(drafts_json);
            if (drafts_obj.is_object()) {
                for (auto& [subj_raw, entry] : drafts_obj.items()) {
                    if (!entry.is_object()) continue;
                    std::string txt = j_str(entry, "text");
                    if (trim_sv(txt).empty()) continue;
                    add_cards(parse_markdown_flashcards(txt, normalize_subject(subj_raw), "Черновик"));
                }
            }
        } catch (...) {}
    }

    size_t scanned_files = 0;
    std::string vault_raw = trim_str(vault_arg);
    if (!vault_raw.empty()) {
        std::error_code ec;
        fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
        if (!ec && fs::is_directory(vault_dir, ec)) {
            std::vector<std::pair<std::string, fs::path>> candidates;
            auto opts = fs::directory_options::skip_permission_denied;
            for (auto it = fs::recursive_directory_iterator(vault_dir, opts, ec);
                 !ec && it != fs::recursive_directory_iterator(); it.increment(ec)) {
                if (ec) {
                    ec.clear();
                    continue;
                }
                if (!it->is_regular_file(ec)) continue;
                const auto& p = it->path();
                if (to_lower_utf8(p.extension().string()) != ".md") continue;
                fs::path rel = fs::relative(p, vault_dir, ec);
                candidates.emplace_back(to_lower_utf8(rel.string()), p);
            }
            std::sort(candidates.begin(), candidates.end(),
                      [](const auto& a, const auto& b) { return a.first < b.first; });

            fs::path cache_path = fs::path(env_str("HOME", "/tmp")) / ".cache" / "devx-student-flashcards.json";
            json cache_old = json::object();
            {
                std::string ctxt;
                if (read_file_bytes(cache_path, ctxt)) {
                    try {
                        auto parsed = json::parse(ctxt);
                        if (parsed.is_object()) cache_old = std::move(parsed);
                    } catch (...) {}
                }
            }
            json cache_new = json::object();
            bool cache_dirty = false;

            for (const auto& [rel_low, md_path] : candidates) {
                if (scanned_files >= MAX_SCAN_FILES) break;
                if (is_sensitive_path(md_path, vault_dir) || is_moc_filename(md_path.filename().string())) continue;

                struct stat st{};
                if (stat(md_path.c_str(), &st) != 0 || !S_ISREG(st.st_mode) ||
                    static_cast<uintmax_t>(st.st_size) > MAX_SCAN_BYTES) {
                    continue;
                }
                ++scanned_files;

                int64_t mtime_ns = static_cast<int64_t>(st.st_mtim.tv_sec) * 1000000000LL + st.st_mtim.tv_nsec;
                int64_t fsize = static_cast<int64_t>(st.st_size);
                std::string pkey = md_path.string();

                auto cit = cache_old.find(pkey);
                if (cit != cache_old.end() && cit->is_object() &&
                    (*cit).value("mtime", int64_t(-1)) == mtime_ns &&
                    (*cit).value("size", int64_t(-1)) == fsize &&
                    cit->contains("cards") && (*cit)["cards"].is_array()) {
                    cache_new[pkey] = *cit;
                    std::vector<RawCard> cached_cards;
                    for (const auto& jc : (*cit)["cards"]) {
                        cached_cards.push_back({
                            jc.value("subject", ""),
                            jc.value("front", ""),
                            jc.value("back", ""),
                            jc.value("source", ""),
                            jc.value("kind", "definition"),
                        });
                    }
                    add_cards(cached_cards);
                    continue;
                }

                std::string text;
                if (!read_file_bytes(md_path, text)) continue;
                FrontmatterMeta fm;
                std::string dummy_body;
                extract_frontmatter(text, fm, dummy_body);
                std::string subject = infer_file_subject(md_path, vault_dir, fm);
                auto parsed_cards = parse_markdown_flashcards(text, subject, md_path.filename().string());
                add_cards(parsed_cards);

                json jcards = json::array();
                for (const auto& c : parsed_cards) {
                    jcards.push_back({
                        {"subject", c.subject},
                        {"front", c.front},
                        {"back", c.back},
                        {"source", c.source},
                        {"kind", c.kind},
                    });
                }
                cache_new[pkey] = {{"mtime", mtime_ns}, {"size", fsize}, {"cards", std::move(jcards)}};
                cache_dirty = true;
            }

            if (cache_dirty || cache_new.size() != cache_old.size()) {
                atomic_write_bytes(cache_path, cache_new.dump(-1, ' ', false, json::error_handler_t::replace), true);
            }
        }
    }

    return {{"ok", true}, {"cards", cards_out}, {"scannedFiles", scanned_files}};
}

json cmd_import_flashcards(const std::string& subject_arg, const std::string& mode, const std::string& payload) {
    std::string subject = trim_sv(subject_arg).empty() ? "Заметки" : normalize_subject(subject_arg);
    std::string text;
    std::string source;

    if (mode == "file") {
        std::string raw_path = trim_str(payload);
        if (raw_path.empty()) return {{"ok", false}, {"error", "Укажите путь к файлу."}};
        std::error_code ec;
        fs::path fp = fs::weakly_canonical(expand_home(raw_path), ec);
        if (ec || !fs::exists(fp, ec) || !fs::is_regular_file(fp, ec)) {
            return {{"ok", false}, {"error", "Файл не найден: " + fp.string()}};
        }
        if (is_sensitive_path(fp, fp.parent_path())) {
            return {{"ok", false}, {"error", "Импорт чувствительных файлов запрещён."}};
        }
        if (fs::file_size(fp, ec) > MAX_IMPORT_BYTES) {
            return {{"ok", false}, {"error", "Файл слишком большой (максимум 1 МБ)."}};
        }
        if (!read_file_bytes(fp, text)) {
            return {{"ok", false}, {"error", "Не удалось прочитать файл"}};
        }
        source = fp.filename().string();
    } else if (mode == "text") {
        text = payload;
        source = "Импорт текста";
    } else {
        return {{"ok", false}, {"error", "Неизвестный режим импорта: " + mode}};
    }

    if (trim_sv(text).empty()) return {{"ok", false}, {"error", "Текст для импорта пуст."}};

    std::unordered_set<std::string> seen;
    json cards_out = json::array();
    auto add_imp = [&](std::string_view f_raw, std::string_view b_raw) {
        std::string front = trim_str(clean_md_inline(f_raw));
        std::string back = trim_str(clean_md_inline(b_raw));
        if (front.empty() || back.empty()) return;
        std::string key = to_lower_utf8(subject) + "||" + to_lower_utf8(front);
        if (!seen.insert(key).second) return;
        std::string digest = sha1_hex(key).substr(0, 12);
        cards_out.push_back({
            {"id", "fc_c_" + digest},
            {"subject", subject},
            {"front", front},
            {"back", back},
            {"source", source},
            {"kind", "import"},
        });
    };

    for (const auto& c : parse_markdown_flashcards(text, subject, source)) {
        add_imp(c.front, c.back);
    }

    FrontmatterMeta fm;
    std::string body;
    extract_frontmatter(text, fm, body);
    size_t pos = 0;
    while (pos <= body.size()) {
        size_t nl = body.find('\n', pos);
        std::string_view line = (nl == std::string::npos) ? std::string_view(body).substr(pos)
                                                          : std::string_view(body).substr(pos, nl - pos);
        std::string stripped = strip_quote_prefix(line);
        if (!stripped.empty() && stripped[0] != '#' && !starts_with_code_fence(stripped) &&
            !starts_with_callout(stripped)) {
            if (!(stripped[0] == '|' && is_table_separator(split_table_row(stripped)))) {
                // Strip leading bullet/numbered prefix
                std::string_view sv(stripped);
                if (sv.size() >= 2 && (sv[0] == '-' || sv[0] == '*' || sv[0] == '+') && std::isspace(static_cast<unsigned char>(sv[1]))) {
                    sv = trim_sv(sv.substr(2));
                } else if (sv.size() >= 4 && static_cast<unsigned char>(sv[0]) == 0xE2 &&
                           static_cast<unsigned char>(sv[1]) == 0x80 && static_cast<unsigned char>(sv[2]) == 0xA2 &&
                           std::isspace(static_cast<unsigned char>(sv[3]))) {
                    sv = trim_sv(sv.substr(4));
                } else if (!sv.empty() && std::isdigit(static_cast<unsigned char>(sv[0]))) {
                    size_t j = 0;
                    while (j < sv.size() && std::isdigit(static_cast<unsigned char>(sv[j]))) ++j;
                    if (j + 1 < sv.size() && sv[j] == '.' && std::isspace(static_cast<unsigned char>(sv[j + 1]))) {
                        sv = trim_sv(sv.substr(j + 2));
                    }
                }
                // Find first separator: \t, —, –, " - ", ;, |, :
                size_t sep_pos = std::string_view::npos;
                size_t sep_len = 0;
                for (size_t k = 1; k < sv.size(); ++k) {
                    char ch = sv[k];
                    if (ch == '\t' || ch == ';' || ch == '|' || ch == ':') {
                        sep_pos = k;
                        sep_len = 1;
                        break;
                    }
                    if (ch == '-' && std::isspace(static_cast<unsigned char>(sv[k - 1])) &&
                        k + 1 < sv.size() && std::isspace(static_cast<unsigned char>(sv[k + 1]))) {
                        sep_pos = k;
                        sep_len = 1;
                        break;
                    }
                    if (k + 2 < sv.size() && static_cast<unsigned char>(sv[k]) == 0xE2 &&
                        static_cast<unsigned char>(sv[k + 1]) == 0x80 &&
                        (static_cast<unsigned char>(sv[k + 2]) == 0x94 || static_cast<unsigned char>(sv[k + 2]) == 0x93)) {
                        sep_pos = k;
                        sep_len = 3;
                        break;
                    }
                }
                if (sep_pos != std::string_view::npos) {
                    auto f_part = trim_sv(sv.substr(0, sep_pos));
                    auto b_part = trim_sv(sv.substr(sep_pos + sep_len));
                    if (!f_part.empty() && !b_part.empty() && !is_pure_number(f_part)) {
                        add_imp(f_part, b_part);
                    }
                }
            }
        }
        if (nl == std::string::npos) break;
        pos = nl + 1;
    }

    return {{"ok", true}, {"cards", cards_out}, {"count", cards_out.size()}, {"source", source}};
}

// =========================================================================
// Clipboard Image Paste (direct fork/execvp wl-paste)
// =========================================================================
json cmd_paste_clipboard_image(const std::string& subject_arg, const std::string& vault_arg) {
    std::string vault_raw = trim_str(vault_arg);
    if (vault_raw.empty()) {
        return {{"ok", false}, {"hasImage", false}, {"error", "Путь к Obsidian Vault не указан."}};
    }

    std::string types_out;
    int rc = -1;
    if (!run_cmd_capture({"wl-paste", "--list-types"}, types_out, rc, 2000)) {
        return {{"ok", true}, {"hasImage", false}, {"reason", "wl_paste_unavailable"}};
    }
    if (rc != 0) {
        return {{"ok", true}, {"hasImage", false}, {"reason", "no_clipboard"}};
    }

    bool has_png = false, has_jpeg = false, has_jpg = false;
    size_t pos = 0;
    while (pos <= types_out.size()) {
        size_t nl = types_out.find('\n', pos);
        std::string t = to_lower_utf8(trim_sv(nl == std::string::npos ? std::string_view(types_out).substr(pos)
                                                                      : std::string_view(types_out).substr(pos, nl - pos)));
        if (t == "image/png") has_png = true;
        else if (t == "image/jpeg") has_jpeg = true;
        else if (t == "image/jpg") has_jpg = true;
        if (nl == std::string::npos) break;
        pos = nl + 1;
    }

    std::string chosen_mime, ext;
    if (has_png) {
        chosen_mime = "image/png";
        ext = ".png";
    } else if (has_jpeg || has_jpg) {
        chosen_mime = has_jpeg ? "image/jpeg" : "image/jpg";
        ext = ".jpg";
    } else {
        return {{"ok", true}, {"hasImage", false}, {"reason", "no_image"}};
    }

    std::string img_bytes;
    if (!run_cmd_capture({"wl-paste", "--type", chosen_mime}, img_bytes, rc, 4000)) {
        return {{"ok", false}, {"hasImage", false}, {"error", "Ошибка чтения изображения из буфера."}};
    }
    if (rc != 0 || img_bytes.empty()) {
        return {{"ok", false}, {"hasImage", false}, {"error", "Буфер обмена вернул пустое изображение."}};
    }

    std::string safe_subj = sanitize_filename(subject_arg.empty() ? "Note" : subject_arg);
    std::replace(safe_subj.begin(), safe_subj.end(), ' ', '_');
    std::string base_name = now_strftime("%Y-%m-%d") + "_" + safe_subj + "_" + now_strftime("%H%M%S");

    std::error_code ec;
    fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
    if (ec || vault_dir.empty()) vault_dir = expand_home(vault_raw);
    fs::path assets_dir = vault_dir / "assets";
    fs::create_directories(assets_dir, ec);
    if (ec) {
        return {{"ok", false}, {"hasImage", false}, {"error", "Не удалось сохранить скриншот: " + ec.message()}};
    }

    std::string img_name = base_name + ext;
    fs::path img_path = assets_dir / img_name;
    int counter = 1;
    while (fs::exists(img_path, ec) && counter < 100) {
        img_name = base_name + "_" + std::to_string(counter) + ext;
        img_path = assets_dir / img_name;
        ++counter;
    }
    if (!atomic_write_bytes(img_path, img_bytes, false)) {
        return {{"ok", false}, {"hasImage", false}, {"error", "Не удалось сохранить скриншот."}};
    }

    return {
        {"ok", true},
        {"hasImage", true},
        {"filename", img_name},
        {"wikiLink", "![[" + img_name + "]]"},
        {"path", img_path.string()},
    };
}

// =========================================================================
// Knowledge Graph Scanner with per-file (path, mtime, size) disk cache
// =========================================================================
void extract_wikilinks_from_line(std::string_view line, std::unordered_set<std::string>& out) {
    size_t pos = 0;
    while ((pos = line.find("[[", pos)) != std::string_view::npos) {
        if (pos > 0 && line[pos - 1] == '!') {
            pos += 2;
            continue;
        }
        size_t close = line.find("]]", pos + 2);
        if (close == std::string_view::npos) break;
        auto inner = line.substr(pos + 2, close - (pos + 2));
        size_t cut = inner.find_first_of("#|");
        if (cut != std::string_view::npos) inner = inner.substr(0, cut);
        std::string wl = trim_str(inner);
        if (!wl.empty()) out.insert(std::move(wl));
        pos = close + 2;
    }
}

void extract_inline_tags_from_line(std::string_view line, const std::string& subj_slug,
                                   std::unordered_set<std::string>& out) {
    static const std::unordered_set<std::string> generic_tags = {
        "lecture", "university", "moc", "gpa", "semester_report", "note", "notes"
    };
    const size_t n = line.size();
    for (size_t i = 0; i < n; ++i) {
        if (line[i] != '#') continue;
        if (i > 0) {
            unsigned char prev = static_cast<unsigned char>(line[i - 1]);
            if (std::isalnum(prev) || prev == '_' || prev == '&' || prev == '/' || prev >= 0x80) continue;
        }
        size_t j = i + 1;
        if (j >= n) continue;
        unsigned char first = static_cast<unsigned char>(line[j]);
        bool first_ok = std::isalpha(first) || first == 0xD0 || first == 0xD1;
        if (!first_ok) continue;
        size_t start = j;
        while (j < n && (j - start) < 64) {
            unsigned char c = static_cast<unsigned char>(line[j]);
            if (std::isalnum(c) || c == '_' || c == '-' || c == '/' || c >= 0x80) {
                ++j;
            } else {
                break;
            }
        }
        if (j - start < 2) continue;
        std::string tg = to_lower_utf8(line.substr(start, j - start));
        while (!tg.empty() && (tg.front() == '-' || tg.front() == '_' || tg.front() == '/')) tg.erase(tg.begin());
        while (!tg.empty() && (tg.back() == '-' || tg.back() == '_' || tg.back() == '/')) tg.pop_back();
        if (!tg.empty() && !generic_tags.count(tg) && tg != subj_slug) {
            out.insert(std::move(tg));
        }
    }
}

json cmd_scan_graph(const std::string& vault_arg, const std::string& state_path_arg) {
    static const std::unordered_set<std::string> generic_tags = {
        "lecture", "university", "moc", "gpa", "semester_report", "note", "notes"
    };

    json st_res = cmd_load_state(state_path_arg);
    json state = (st_res.value("ok", false) && st_res.contains("state") && st_res["state"].is_object())
                     ? st_res["state"]
                     : default_state();

    const json& sched = (state.contains("schedule") && state["schedule"].is_array()) ? state["schedule"] : json::array();
    const json& drafts = (state.contains("draftsBySubject") && state["draftsBySubject"].is_object()) ? state["draftsBySubject"] : json::object();
    const json& hw_list = (state.contains("homeworkList") && state["homeworkList"].is_array()) ? state["homeworkList"] : json::array();
    const json& fc_stats = (state.contains("flashcardStats") && state["flashcardStats"].is_object()) ? state["flashcardStats"] : json::object();
    const json& grades_data = (state.contains("gradesData") && state["gradesData"].is_object()) ? state["gradesData"] : json::object();
    const json& grades_subjects = (grades_data.contains("subjects") && grades_data["subjects"].is_object()) ? grades_data["subjects"] : json::object();

    std::vector<std::string> subject_order;
    std::unordered_map<std::string, int> subject_color;
    auto register_subject = [&](std::string_view name) -> std::string {
        std::string norm = normalize_subject(name);
        if (!subject_color.count(norm)) {
            subject_color[norm] = static_cast<int>(subject_order.size());
            subject_order.push_back(norm);
        }
        return norm;
    };

    for (const auto& e : sched) {
        if (e.is_object()) {
            std::string s = j_str(e, "subject");
            if (!s.empty()) register_subject(s);
        }
    }

    std::unordered_map<std::string, std::vector<json>> open_hw_by_subj;
    for (const auto& hw : hw_list) {
        if (!hw.is_object() || j_bool(hw, "done", false)) continue;
        std::string txt = trim_str(j_str(hw, "text"));
        if (txt.empty()) continue;
        std::string s_raw = j_str(hw, "subject");
        std::string s_name = register_subject(s_raw.empty() ? "Заметки" : s_raw);
        open_hw_by_subj[s_name].push_back(hw);
    }

    std::vector<json> note_records;
    size_t scanned_files = 0;
    fs::path vault_dir_resolved;
    bool has_vault = false;

    std::string vault_raw = trim_str(vault_arg);
    if (!vault_raw.empty()) {
        std::error_code ec;
        fs::path vault_dir = fs::weakly_canonical(expand_home(vault_raw), ec);
        if (!ec && fs::is_directory(vault_dir, ec)) {
            vault_dir_resolved = vault_dir;
            has_vault = true;

            std::vector<std::pair<std::string, fs::path>> candidates;
            auto opts = fs::directory_options::skip_permission_denied;
            for (auto it = fs::recursive_directory_iterator(vault_dir, opts, ec);
                 !ec && it != fs::recursive_directory_iterator(); it.increment(ec)) {
                if (ec) {
                    ec.clear();
                    continue;
                }
                if (!it->is_regular_file(ec)) continue;
                const auto& p = it->path();
                if (to_lower_utf8(p.extension().string()) != ".md") continue;
                fs::path rel = fs::relative(p, vault_dir, ec);
                candidates.emplace_back(to_lower_utf8(rel.string()), p);
            }
            std::sort(candidates.begin(), candidates.end(),
                      [](const auto& a, const auto& b) { return a.first < b.first; });

            fs::path cache_path = fs::path(env_str("HOME", "/tmp")) / ".cache" / "devx-student-graph.json";
            json cache_old = json::object();
            {
                std::string ctxt;
                if (read_file_bytes(cache_path, ctxt)) {
                    try {
                        auto parsed = json::parse(ctxt);
                        if (parsed.is_object()) cache_old = std::move(parsed);
                    } catch (...) {}
                }
            }
            json cache_new = json::object();
            bool cache_dirty = false;

            for (const auto& [rel_low, md_path] : candidates) {
                if (scanned_files >= MAX_GRAPH_FILES) break;
                if (is_sensitive_path(md_path, vault_dir) || is_moc_filename(md_path.filename().string())) continue;

                struct stat st{};
                if (stat(md_path.c_str(), &st) != 0 || !S_ISREG(st.st_mode) ||
                    static_cast<uintmax_t>(st.st_size) > MAX_SCAN_BYTES) {
                    continue;
                }
                ++scanned_files;

                int64_t mtime_ns = static_cast<int64_t>(st.st_mtim.tv_sec) * 1000000000LL + st.st_mtim.tv_nsec;
                int64_t fsize = static_cast<int64_t>(st.st_size);
                fs::path canon_md = fs::weakly_canonical(md_path, ec);
                if (ec) canon_md = md_path;
                std::string pkey = canon_md.string();

                std::string subj, date_str, short_label, stem, nid;
                std::vector<std::string> tags_vec, links_vec, fc_ids;
                bool has_open_hw = false;

                auto cit = cache_old.find(pkey);
                if (cit != cache_old.end() && cit->is_object() &&
                    (*cit).value("mtime", int64_t(-1)) == mtime_ns &&
                    (*cit).value("size", int64_t(-1)) == fsize) {
                    cache_new[pkey] = *cit;
                    subj = register_subject((*cit).value("subject", "Заметки"));
                    date_str = (*cit).value("date", "");
                    short_label = (*cit).value("label", "");
                    stem = (*cit).value("stem", "");
                    nid = (*cit).value("id", "");
                    has_open_hw = (*cit).value("hasOpenHw", false);
                    if (cit->contains("tags") && (*cit)["tags"].is_array()) {
                        for (const auto& t : (*cit)["tags"]) tags_vec.push_back(t.get<std::string>());
                    }
                    if (cit->contains("links") && (*cit)["links"].is_array()) {
                        for (const auto& l : (*cit)["links"]) links_vec.push_back(l.get<std::string>());
                    }
                    if (cit->contains("fcIds") && (*cit)["fcIds"].is_array()) {
                        for (const auto& fid : (*cit)["fcIds"]) fc_ids.push_back(fid.get<std::string>());
                    }
                } else {
                    std::string text;
                    if (!read_file_bytes(canon_md, text)) continue;
                    FrontmatterMeta fm;
                    std::string body;
                    extract_frontmatter(text, fm, body);
                    subj = register_subject(infer_file_subject(canon_md, vault_dir, fm));
                    std::string subj_slug = slugify_tag(subj);

                    stem = canon_md.stem().string();
                    date_str = trim_str(fm.date);
                    if (date_str.empty()) {
                        std::string fd, fs_, ft_;
                        if (parse_filename_date_parts(stem, fd, fs_, ft_) && !fd.empty()) {
                            date_str = fd;
                        } else {
                            date_str = format_mtime_date(st.st_mtime);
                        }
                    }

                    std::unordered_set<std::string> tags_set, links_set;
                    for (const auto& t : fm.tags) {
                        if (!t.empty() && !generic_tags.count(t) && t != subj_slug) tags_set.insert(t);
                    }
                    bool in_fence = false;
                    size_t pos = 0;
                    while (pos <= body.size()) {
                        size_t nl = body.find('\n', pos);
                        std::string_view line = (nl == std::string::npos) ? std::string_view(body).substr(pos)
                                                                          : std::string_view(body).substr(pos, nl - pos);
                        auto st_l = trim_sv(line);
                        if (starts_with_code_fence(st_l)) {
                            in_fence = !in_fence;
                        } else if (!in_fence) {
                            if (is_open_task_line(line)) has_open_hw = true;
                            extract_wikilinks_from_line(line, links_set);
                            if (st_l.empty() || st_l[0] != '#') {
                                extract_inline_tags_from_line(line, subj_slug, tags_set);
                            }
                        }
                        if (nl == std::string::npos) break;
                        pos = nl + 1;
                    }

                    tags_vec.assign(tags_set.begin(), tags_set.end());
                    std::sort(tags_vec.begin(), tags_vec.end());
                    if (tags_vec.size() > 8) tags_vec.resize(8);

                    links_vec.assign(links_set.begin(), links_set.end());
                    std::sort(links_vec.begin(), links_vec.end());

                    auto parsed_cards = parse_markdown_flashcards(text, subj, canon_md.filename().string());
                    std::unordered_set<std::string> seen_fc;
                    for (const auto& fc : parsed_cards) {
                        std::string ff = fc.front;
                        std::string fb = fc.back;
                        if (!clean_scanned_front_no_russian(ff, fb)) continue;
                        std::string fk = to_lower_utf8(subj) + "||" + to_lower_utf8(ff);
                        if (!seen_fc.insert(fk).second) continue;
                        fc_ids.push_back("fc_" + sha1_hex(fk).substr(0, 12));
                    }

                    short_label = strip_leading_date_dash(stem);
                    nid = "note:" + sha1_hex(pkey).substr(0, 10);

                    cache_new[pkey] = {
                        {"mtime", mtime_ns},
                        {"size", fsize},
                        {"id", nid},
                        {"subject", subj},
                        {"label", short_label},
                        {"stem", stem},
                        {"date", date_str},
                        {"tags", tags_vec},
                        {"links", links_vec},
                        {"hasOpenHw", has_open_hw},
                        {"fcIds", fc_ids},
                    };
                    cache_dirty = true;
                }

                int card_count = static_cast<int>(fc_ids.size());
                int known_count = 0;
                for (const auto& fid : fc_ids) {
                    auto it = fc_stats.find(fid);
                    if (it != fc_stats.end() && it->is_string() && it->get<std::string>() == "known") {
                        ++known_count;
                    }
                }
                double mastery = (card_count > 0) ? round_dec(static_cast<double>(known_count) / card_count, 3) : -1.0;

                note_records.push_back({
                    {"id", nid},
                    {"type", "note"},
                    {"subject", subj},
                    {"colorIdx", subject_color[subj]},
                    {"label", short_label},
                    {"stem", stem},
                    {"path", pkey},
                    {"date", date_str},
                    {"tags", tags_vec},
                    {"links", links_vec},
                    {"mastery", mastery},
                    {"cardCount", card_count},
                    {"knownCount", known_count},
                    {"hasOpenHw", has_open_hw},
                    {"isDraft", false},
                });
            }

            if (cache_dirty || cache_new.size() != cache_old.size()) {
                atomic_write_bytes(cache_path, cache_new.dump(-1, ' ', false, json::error_handler_t::replace), true);
            }
        }
    }

    // Include non-empty unsaved drafts as note nodes
    std::string today_str = now_strftime("%Y-%m-%d");
    for (auto& [subj_raw, d_entry] : drafts.items()) {
        if (!d_entry.is_object()) continue;
        std::string txt = trim_str(j_str(d_entry, "text"));
        if (txt.empty()) continue;
        std::string subj = register_subject(subj_raw);
        std::string topic = trim_str(j_str(d_entry, "topic"));
        std::string lbl = topic.empty() ? (subj + " (черновик)") : (topic + " (черновик)");
        std::string nid = "draft:" + sha1_hex(to_lower_utf8(subj)).substr(0, 8);
        std::unordered_set<std::string> dlinks;
        bool d_open_hw = false;
        size_t pos = 0;
        while (pos <= txt.size()) {
            size_t nl = txt.find('\n', pos);
            auto ln = (nl == std::string::npos) ? std::string_view(txt).substr(pos)
                                                : std::string_view(txt).substr(pos, nl - pos);
            if (is_open_task_line(ln)) d_open_hw = true;
            extract_wikilinks_from_line(ln, dlinks);
            if (nl == std::string::npos) break;
            pos = nl + 1;
        }
        std::vector<std::string> dlv(dlinks.begin(), dlinks.end());
        std::sort(dlv.begin(), dlv.end());
        note_records.push_back({
            {"id", nid},
            {"type", "note"},
            {"subject", subj},
            {"colorIdx", subject_color[subj]},
            {"label", lbl},
            {"stem", lbl},
            {"path", ""},
            {"date", today_str},
            {"tags", json::array()},
            {"links", dlv},
            {"mastery", -1.0},
            {"cardCount", 0},
            {"knownCount", 0},
            {"hasOpenHw", d_open_hw},
            {"isDraft", true},
        });
    }

    // Compute per-subject progress
    std::unordered_map<std::string, double> subj_progress;
    double prog_sum = 0.0;
    for (const auto& s_name : subject_order) {
        double prog = 0.0;
        auto git = grades_subjects.find(s_name);
        if (git != grades_subjects.end() && git->is_object()) {
            if (git->contains("categories") && (*git)["categories"].is_array()) {
                double gw = 0.0, earned = 0.0;
                for (const auto& cat : (*git)["categories"]) {
                    if (!cat.is_object()) continue;
                    double w = std::max(0.0, cat.contains("weight") ? clamp_double(cat["weight"], 0.0, 100.0, 0.0) : 0.0);
                    bool is_lab = j_bool(cat, "isLab", false);
                    double pct_sum = 0.0;
                    int pct_cnt = 0;
                    if (cat.contains("items") && cat["items"].is_array()) {
                        for (const auto& it : cat["items"]) {
                            if (!it.is_object()) continue;
                            bool is_g = is_lab ? (j_str(it, "status") == "graded") : j_bool(it, "graded", false);
                            double mx = it.contains("maxScore") ? clamp_double(it["maxScore"], 0.0, 10000.0, 100.0) : 100.0;
                            if (is_g && mx > 0.0) {
                                double sc = it.contains("score") ? clamp_double(it["score"], 0.0, 10000.0, 0.0) : 0.0;
                                pct_sum += std::max(0.0, std::min(1.0, sc / mx));
                                ++pct_cnt;
                            }
                        }
                    }
                    if (pct_cnt > 0 && w > 0.0) {
                        gw += w;
                        earned += (pct_sum / pct_cnt) * w;
                    }
                }
                if (gw > 0.0) prog = earned / gw;
            }
        }
        if (prog <= 0.0) {
            int tot_c = 0, tot_k = 0;
            for (const auto& nr : note_records) {
                if (nr["subject"] == s_name && nr["cardCount"].get<int>() > 0) {
                    tot_c += nr["cardCount"].get<int>();
                    tot_k += nr["knownCount"].get<int>();
                }
            }
            if (tot_c > 0) prog = static_cast<double>(tot_k) / tot_c;
        }
        double rprog = round_dec(prog, 3);
        subj_progress[s_name] = rprog;
        prog_sum += rprog;
    }

    double avg_prog = subject_order.empty() ? 0.0 : round_dec(prog_sum / subject_order.size(), 3);
    json nodes = json::array();
    nodes.push_back({
        {"id", "root"},
        {"type", "root"},
        {"label", "Семестр"},
        {"subject", ""},
        {"colorIdx", 0},
        {"progress", avg_prog},
    });

    json edges = json::array();
    std::unordered_set<std::string> seen_edges;
    auto add_edge = [&](const std::string& src, const std::string& dst, const std::string& kind) {
        if (src.empty() || dst.empty() || src == dst) return;
        std::string key = src + "\x1f" + dst + "\x1f" + kind;
        if (!seen_edges.insert(key).second) return;
        edges.push_back({{"source", src}, {"target", dst}, {"kind", kind}});
    };

    auto find_subject_index_path = [&](const std::string& s_name) -> std::string {
        if (!has_vault) return "";
        std::error_code ec;
        std::string safe_s = sanitize_filename(s_name);
        std::array<fs::path, 3> cands = {
            vault_dir_resolved / safe_s / "Index.md",
            vault_dir_resolved / (safe_s + " — Index.md"),
            vault_dir_resolved / (safe_s + " - Index.md"),
        };
        for (const auto& c : cands) {
            if (fs::is_regular_file(c, ec)) return fs::weakly_canonical(c, ec).string();
        }
        std::string norm_s = to_lower_utf8(normalize_subject(s_name));
        for (auto it = fs::directory_iterator(vault_dir_resolved, fs::directory_options::skip_permission_denied, ec);
             !ec && it != fs::directory_iterator(); it.increment(ec)) {
            if (!it->is_directory(ec)) continue;
            std::string nm = it->path().filename().string();
            if (nm.empty() || nm[0] == '.' || nm == "assets") continue;
            if (to_lower_utf8(normalize_subject(nm)) == norm_s) {
                fs::path idx_f = it->path() / "Index.md";
                if (fs::is_regular_file(idx_f, ec)) return fs::weakly_canonical(idx_f, ec).string();
            }
        }
        return "";
    };

    std::unordered_map<std::string, int> note_count_by_subj;
    for (const auto& nr : note_records) note_count_by_subj[nr["subject"].get<std::string>()]++;

    json subject_meta = json::array();
    for (const auto& s_name : subject_order) {
        std::string sid = "subj:" + s_name;
        int c_idx = subject_color[s_name];
        double s_prog = subj_progress[s_name];
        nodes.push_back({
            {"id", sid},
            {"type", "subject"},
            {"label", s_name},
            {"subject", s_name},
            {"colorIdx", c_idx},
            {"progress", s_prog},
            {"indexPath", find_subject_index_path(s_name)},
            {"noteCount", note_count_by_subj[s_name]},
        });
        add_edge("root", sid, "hierarchy");
        subject_meta.push_back({{"name", s_name}, {"colorIdx", c_idx}, {"progress", s_prog}});
    }

    std::sort(note_records.begin(), note_records.end(), [](const json& a, const json& b) {
        std::string da = a["date"].get<std::string>();
        std::string db = b["date"].get<std::string>();
        if (da != db) return da < db;
        return to_lower_utf8(a["label"].get<std::string>()) < to_lower_utf8(b["label"].get<std::string>());
    });

    std::unordered_map<std::string, std::string> latest_note_by_subj;
    std::unordered_map<std::string, std::string> latest_note_path_by_subj;
    std::unordered_map<std::string, std::string> note_by_lookup;
    for (const auto& nr : note_records) {
        nodes.push_back(nr);
        std::string subj = nr["subject"].get<std::string>();
        std::string nid = nr["id"].get<std::string>();
        add_edge("subj:" + subj, nid, "hierarchy");
        latest_note_by_subj[subj] = nid;
        std::string p = nr["path"].get<std::string>();
        if (!p.empty()) latest_note_path_by_subj[subj] = p;
        note_by_lookup[to_lower_utf8(nr["stem"].get<std::string>())] = nid;
        note_by_lookup[to_lower_utf8(nr["label"].get<std::string>())] = nid;
    }

    for (const auto& nr : note_records) {
        std::string nid = nr["id"].get<std::string>();
        for (const auto& wl : nr["links"]) {
            auto it = note_by_lookup.find(to_lower_utf8(wl.get<std::string>()));
            if (it != note_by_lookup.end() && it->second != nid) {
                add_edge(nid, it->second, "wikilink");
            }
        }
    }

    // Shared tags (>= 2 notes OR >= 2 subjects), capped at 18
    std::unordered_map<std::string, std::vector<size_t>> tag_notes;
    for (size_t idx = 0; idx < note_records.size(); ++idx) {
        for (const auto& tg : note_records[idx]["tags"]) {
            tag_notes[tg.get<std::string>()].push_back(idx);
        }
    }
    struct TagEntry {
        std::string tag;
        std::vector<size_t> indices;
        size_t subj_cnt;
    };
    std::vector<TagEntry> shared_tags;
    for (auto& [tg, lst] : tag_notes) {
        std::unordered_set<std::string> ss;
        for (size_t idx : lst) ss.insert(note_records[idx]["subject"].get<std::string>());
        if (lst.size() >= 2 || ss.size() >= 2) {
            shared_tags.push_back({tg, std::move(lst), ss.size()});
        }
    }
    std::sort(shared_tags.begin(), shared_tags.end(), [](const TagEntry& a, const TagEntry& b) {
        if (a.subj_cnt != b.subj_cnt) return a.subj_cnt > b.subj_cnt;
        if (a.indices.size() != b.indices.size()) return a.indices.size() > b.indices.size();
        return a.tag < b.tag;
    });
    if (shared_tags.size() > 18) shared_tags.resize(18);
    for (const auto& te : shared_tags) {
        std::string tid = "tag:" + te.tag;
        nodes.push_back({
            {"id", tid},
            {"type", "tag"},
            {"label", "#" + te.tag},
            {"subject", ""},
            {"colorIdx", -1},
            {"count", te.indices.size()},
            {"crossSubject", te.subj_cnt >= 2},
        });
        for (size_t idx : te.indices) {
            add_edge(note_records[idx]["id"].get<std::string>(), tid, "shared_tag");
        }
    }

    // Labs & open homework nodes (capped at 40 total)
    int extra_count = 0;
    for (const auto& s_name : subject_order) {
        if (extra_count >= 40) break;
        std::string anchor = latest_note_by_subj.count(s_name) ? latest_note_by_subj[s_name] : ("subj:" + s_name);
        std::string src_path = latest_note_path_by_subj.count(s_name) ? latest_note_path_by_subj[s_name] : "";
        auto git = grades_subjects.find(s_name);
        if (git != grades_subjects.end() && git->is_object() &&
            git->contains("categories") && (*git)["categories"].is_array()) {
            for (const auto& cat : (*git)["categories"]) {
                if (!cat.is_object() || !j_bool(cat, "isLab", false)) continue;
                if (!cat.contains("items") || !cat["items"].is_array()) continue;
                for (const auto& it : cat["items"]) {
                    if (extra_count >= 40) break;
                    if (!it.is_object()) continue;
                    std::string iid = j_str(it, "id", std::to_string(extra_count));
                    std::string lid = "lab:" + s_name + ":" + iid;
                    std::string l_status = j_str(it, "status");
                    if (l_status.empty()) l_status = j_bool(it, "graded", false) ? "graded" : "not_started";
                    std::string title = j_str(it, "title", "Lab");
                    if (title.empty()) title = "Lab";
                    nodes.push_back({
                        {"id", lid},
                        {"type", "lab"},
                        {"subject", s_name},
                        {"colorIdx", subject_color[s_name]},
                        {"label", title},
                        {"status", l_status},
                        {"due", j_str(it, "due")},
                        {"sourcePath", src_path},
                        {"mastery", l_status == "graded" ? 1.0 : 0.0},
                    });
                    add_edge(anchor, lid, "hierarchy");
                    ++extra_count;
                }
            }
        }
        auto hwit = open_hw_by_subj.find(s_name);
        if (hwit != open_hw_by_subj.end()) {
            for (const auto& hw : hwit->second) {
                if (extra_count >= 40) break;
                std::string hid = "hw:" + j_str(hw, "id", std::to_string(extra_count));
                std::string hw_txt = j_str(hw, "text", "Task");
                if (hw_txt.empty()) hw_txt = "Task";
                // UTF-8 safe truncation at 36 codepoints
                size_t cp = 0, cut33 = hw_txt.size();
                for (size_t k = 0; k < hw_txt.size(); ++k) {
                    if ((static_cast<unsigned char>(hw_txt[k]) & 0xC0) != 0x80) {
                        if (cp == 33) cut33 = k;
                        ++cp;
                    }
                }
                if (cp > 36) hw_txt = hw_txt.substr(0, cut33) + "…";
                nodes.push_back({
                    {"id", hid},
                    {"type", "hw"},
                    {"subject", s_name},
                    {"colorIdx", subject_color[s_name]},
                    {"label", hw_txt},
                    {"date", j_str(hw, "date")},
                    {"sourcePath", src_path},
                    {"mastery", 0.0},
                });
                add_edge(anchor, hid, "hierarchy");
                ++extra_count;
            }
        }
    }

    return {
        {"ok", true},
        {"nodes", nodes},
        {"edges", edges},
        {"subjects", subject_meta},
        {"scannedFiles", scanned_files},
    };
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    json result;
    try {
        if (argc < 2) {
            result = {{"ok", false}, {"error", "Missing command argument."}};
        } else {
            std::string_view cmd(argv[1]);
            if (cmd == "--load-state") {
                result = cmd_load_state(argc >= 3 ? argv[2] : "");
            } else if (cmd == "--save-state-stdin") {
                result = cmd_save_state(read_stdin_all(), argc >= 3 ? argv[2] : "");
            } else if (cmd == "--save-state") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing JSON argument for --save-state"}};
                else result = cmd_save_state(argv[2], argc >= 4 ? argv[3] : "");
            } else if (cmd == "--push-obsidian-stdin") {
                result = cmd_push_obsidian(read_stdin_all());
            } else if (cmd == "--push-obsidian") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing JSON argument for --push-obsidian"}};
                else result = cmd_push_obsidian(argv[2]);
            } else if (cmd == "--export-semester-report-stdin") {
                result = cmd_export_semester_report(read_stdin_all());
            } else if (cmd == "--export-semester-report") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing JSON argument for --export-semester-report"}};
                else result = cmd_export_semester_report(argv[2]);
            } else if (cmd == "--list-recent-notes") {
                if (argc < 4) result = {{"ok", false}, {"error", "Usage: --list-recent-notes <subject> <vault_path> [limit] [group]"}};
                else result = cmd_list_recent_notes(argv[2], argv[3], argc >= 5 ? argv[4] : "5");
            } else if (cmd == "--read-note") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing abs_path argument for --read-note"}};
                else result = cmd_read_note(argv[2]);
            } else if (cmd == "--scan-flashcards-stdin") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing vault_path argument for --scan-flashcards-stdin"}};
                else result = cmd_scan_flashcards(argv[2], read_stdin_all());
            } else if (cmd == "--scan-flashcards") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing vault_path argument for --scan-flashcards"}};
                else result = cmd_scan_flashcards(argv[2], argc >= 4 ? argv[3] : "");
            } else if (cmd == "--import-flashcards-stdin") {
                if (argc < 4) result = {{"ok", false}, {"error", "Usage: --import-flashcards-stdin <subject> <file|text>"}};
                else result = cmd_import_flashcards(argv[2], argv[3], read_stdin_all());
            } else if (cmd == "--import-flashcards") {
                if (argc < 5) result = {{"ok", false}, {"error", "Usage: --import-flashcards <subject> <file|text> <payload>"}};
                else result = cmd_import_flashcards(argv[2], argv[3], argv[4]);
            } else if (cmd == "--paste-clipboard-image") {
                if (argc < 4) result = {{"ok", false}, {"error", "Usage: --paste-clipboard-image <subject> <vault_path>"}};
                else result = cmd_paste_clipboard_image(argv[2], argv[3]);
            } else if (cmd == "--scan-graph") {
                if (argc < 3) result = {{"ok", false}, {"error", "Missing vault_path argument for --scan-graph"}};
                else result = cmd_scan_graph(argv[2], argc >= 4 ? argv[3] : "");
            } else {
                result = {{"ok", false}, {"error", std::string("Unknown command: ") + std::string(cmd)}};
            }
        }
    } catch (const std::exception& exc) {
        result = {{"ok", false}, {"error", std::string("Unexpected backend error: ") + exc.what()}};
    }

    std::string out = result.dump(-1, ' ', false, json::error_handler_t::replace);
    std::cout.write(out.data(), static_cast<std::streamsize>(out.size()));
    std::cout.put('\n');
    return 0;
}
