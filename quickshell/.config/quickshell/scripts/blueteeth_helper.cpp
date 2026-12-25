// DevX Blueteeth native C++20 bridge: BlueZ (bluetoothctl) + PipeWire/PulseAudio sink switcher
// Compile: g++ -O3 -march=native -flto -std=c++20 -pthread -Wall -Wextra -s blueteeth_helper.cpp -o blueteeth_helper

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <chrono>
#include <cmath>
#include <future>
#include <iostream>
#include <optional>
#include <string>
#include <string_view>
#include <thread>
#include <unordered_set>
#include <utility>
#include <vector>

#if __has_include(<nlohmann/json.hpp>)
#include <nlohmann/json.hpp>
#define DEVX_HAS_NLOHMANN 1
#else
#define DEVX_HAS_NLOHMANN 0
#endif

using SteadyClock = std::chrono::steady_clock;

namespace {

// ---------------------------------------------------------------------------
// Minimal RFC-8259 JSON adapter (uses nlohmann::json if installed, fallback otherwise)
// ---------------------------------------------------------------------------
#if DEVX_HAS_NLOHMANN
using Json = nlohmann::json;

inline std::optional<Json> parse_json_any(std::string_view s) {
    try {
        return Json::parse(s);
    } catch (...) {
        return std::nullopt;
    }
}

inline std::string json_dump_compact(const Json& j) {
    return j.dump();
}

#else

struct Json {
    enum class Type { Null, Bool, Int, String, Number, Array, Object } type = Type::Null;
    bool bval = false;
    int64_t ival = 0;
    std::string sval;
    std::vector<Json> aval;
    std::vector<std::pair<std::string, Json>> oval;

    Json() = default;
    Json(std::nullptr_t) : type(Type::Null) {}
    Json(bool b) : type(Type::Bool), bval(b) {}
    Json(int v) : type(Type::Int), ival(v) {}
    Json(int64_t v) : type(Type::Int), ival(v) {}
    Json(std::string s) : type(Type::String), sval(std::move(s)) {}
    Json(const char* s) : type(Type::String), sval(s ? s : "") {}

    static Json array() {
        Json j;
        j.type = Type::Array;
        return j;
    }

    static Json object(std::initializer_list<std::pair<std::string, Json>> init = {}) {
        Json j;
        j.type = Type::Object;
        j.oval.assign(init.begin(), init.end());
        return j;
    }

    bool is_array() const { return type == Type::Array; }
    bool is_object() const { return type == Type::Object; }
    bool is_bool() const { return type == Type::Bool; }

    void push_back(Json v) {
        if (type != Type::Array) {
            type = Type::Array;
            aval.clear();
        }
        aval.push_back(std::move(v));
    }

    Json& operator[](const std::string& k) {
        if (type != Type::Object) {
            type = Type::Object;
            oval.clear();
        }
        for (auto& kv : oval) {
            if (kv.first == k) return kv.second;
        }
        oval.emplace_back(k, Json{});
        return oval.back().second;
    }

    const Json* find_ptr(std::string_view k) const {
        if (type != Type::Object) return nullptr;
        for (const auto& kv : oval) {
            if (kv.first == k) return &kv.second;
        }
        return nullptr;
    }

    static void append_escaped(std::string& out, std::string_view s) {
        out.push_back('"');
        for (unsigned char c : s) {
            switch (c) {
                case '"':  out += "\\\""; break;
                case '\\': out += "\\\\"; break;
                case '\b': out += "\\b"; break;
                case '\f': out += "\\f"; break;
                case '\n': out += "\\n"; break;
                case '\r': out += "\\r"; break;
                case '\t': out += "\\t"; break;
                default:
                    if (c < 0x20) {
                        char buf[7];
                        std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                        out += buf;
                    } else {
                        out.push_back(static_cast<char>(c));
                    }
            }
        }
        out.push_back('"');
    }

    void dump_to(std::string& out) const {
        switch (type) {
            case Type::Null:   out += "null"; break;
            case Type::Bool:   out += bval ? "true" : "false"; break;
            case Type::Int:    out += std::to_string(ival); break;
            case Type::String: append_escaped(out, sval); break;
            case Type::Number: out += sval; break;
            case Type::Array:
                out.push_back('[');
                for (size_t i = 0; i < aval.size(); ++i) {
                    if (i > 0) out.push_back(',');
                    aval[i].dump_to(out);
                }
                out.push_back(']');
                break;
            case Type::Object:
                out.push_back('{');
                for (size_t i = 0; i < oval.size(); ++i) {
                    if (i > 0) out.push_back(',');
                    append_escaped(out, oval[i].first);
                    out.push_back(':');
                    oval[i].second.dump_to(out);
                }
                out.push_back('}');
                break;
        }
    }

    std::string dump() const {
        std::string out;
        out.reserve(512);
        dump_to(out);
        return out;
    }
};

struct JsonParser {
    std::string_view s;
    size_t i = 0;

    void skip_ws() {
        while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) ++i;
    }

    static void append_utf8(std::string& out, uint32_t cp) {
        if (cp <= 0x7F) out.push_back(static_cast<char>(cp));
        else if (cp <= 0x7FF) {
            out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else if (cp <= 0xFFFF) {
            out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else {
            out.push_back(static_cast<char>(0xF0 | (cp >> 18)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 12) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        }
    }

    bool parse_hex4(uint32_t& out) {
        if (i + 4 > s.size()) return false;
        uint32_t v = 0;
        for (int k = 0; k < 4; ++k) {
            char c = s[i++];
            v <<= 4;
            if (c >= '0' && c <= '9') v |= static_cast<uint32_t>(c - '0');
            else if (c >= 'a' && c <= 'f') v |= static_cast<uint32_t>(c - 'a' + 10);
            else if (c >= 'A' && c <= 'F') v |= static_cast<uint32_t>(c - 'A' + 10);
            else return false;
        }
        out = v;
        return true;
    }

    std::optional<std::string> parse_string() {
        if (i >= s.size() || s[i] != '"') return std::nullopt;
        ++i;
        std::string out;
        while (i < s.size()) {
            char c = s[i++];
            if (c == '"') return out;
            if (c == '\\') {
                if (i >= s.size()) return std::nullopt;
                char e = s[i++];
                switch (e) {
                    case '"':  out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/':  out.push_back('/'); break;
                    case 'b':  out.push_back('\b'); break;
                    case 'f':  out.push_back('\f'); break;
                    case 'n':  out.push_back('\n'); break;
                    case 'r':  out.push_back('\r'); break;
                    case 't':  out.push_back('\t'); break;
                    case 'u': {
                        uint32_t cp = 0;
                        if (!parse_hex4(cp)) return std::nullopt;
                        if (cp >= 0xD800 && cp <= 0xDBFF && i + 2 <= s.size() && s[i] == '\\' && s[i + 1] == 'u') {
                            i += 2;
                            uint32_t low = 0;
                            if (!parse_hex4(low)) return std::nullopt;
                            cp = 0x10000 + (((cp - 0xD800) << 10) | (low - 0xDC00));
                        }
                        append_utf8(out, cp);
                        break;
                    }
                    default: return std::nullopt;
                }
            } else {
                out.push_back(c);
            }
        }
        return std::nullopt;
    }

    std::optional<Json> parse_array() {
        ++i;
        Json arr = Json::array();
        skip_ws();
        if (i < s.size() && s[i] == ']') { ++i; return arr; }
        while (i < s.size()) {
            auto v = parse_value();
            if (!v) return std::nullopt;
            arr.push_back(std::move(*v));
            skip_ws();
            if (i < s.size() && s[i] == ',') { ++i; continue; }
            if (i < s.size() && s[i] == ']') { ++i; return arr; }
            return std::nullopt;
        }
        return std::nullopt;
    }

    std::optional<Json> parse_object() {
        ++i;
        Json obj = Json::object();
        skip_ws();
        if (i < s.size() && s[i] == '}') { ++i; return obj; }
        while (i < s.size()) {
            skip_ws();
            auto key = parse_string();
            if (!key) return std::nullopt;
            skip_ws();
            if (i >= s.size() || s[i] != ':') return std::nullopt;
            ++i;
            auto val = parse_value();
            if (!val) return std::nullopt;
            obj.oval.emplace_back(std::move(*key), std::move(*val));
            skip_ws();
            if (i < s.size() && s[i] == ',') { ++i; continue; }
            if (i < s.size() && s[i] == '}') { ++i; return obj; }
            return std::nullopt;
        }
        return std::nullopt;
    }

    std::optional<Json> parse_value() {
        skip_ws();
        if (i >= s.size()) return std::nullopt;
        char c = s[i];
        if (c == '"') {
            auto st = parse_string();
            if (!st) return std::nullopt;
            return Json(std::move(*st));
        }
        if (c == '{') return parse_object();
        if (c == '[') return parse_array();
        if (s.substr(i, 4) == "true") { i += 4; return Json(true); }
        if (s.substr(i, 5) == "false") { i += 5; return Json(false); }
        if (s.substr(i, 4) == "null") { i += 4; return Json(nullptr); }
        size_t start = i;
        if (s[i] == '-') ++i;
        while (i < s.size() && ((s[i] >= '0' && s[i] <= '9') || s[i] == '.' || s[i] == 'e' || s[i] == 'E' || s[i] == '+' || s[i] == '-')) ++i;
        if (i > start) {
            Json n;
            n.type = Json::Type::Number;
            n.sval.assign(s.substr(start, i - start));
            return n;
        }
        return std::nullopt;
    }
};

inline std::optional<Json> parse_json_any(std::string_view s) {
    JsonParser p{s, 0};
    auto res = p.parse_value();
    if (!res) return std::nullopt;
    p.skip_ws();
    if (p.i != p.s.size()) return std::nullopt;
    return res;
}

inline std::string json_dump_compact(const Json& j) {
    return j.dump();
}
#endif

// ---------------------------------------------------------------------------
// String & validation utilities (zero regex)
// ---------------------------------------------------------------------------
inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\n' || sv.front() == '\r'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\n' || sv.back() == '\r'))
        sv.remove_suffix(1);
    return sv;
}

inline std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

inline std::string to_upper_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::toupper(c)));
    return out;
}

inline bool icontains(std::string_view hay, std::string_view needle) {
    if (needle.empty()) return true;
    if (hay.size() < needle.size()) return false;
    for (size_t i = 0; i + needle.size() <= hay.size(); ++i) {
        size_t j = 0;
        for (; j < needle.size(); ++j) {
            if (std::tolower(static_cast<unsigned char>(hay[i + j])) !=
                std::tolower(static_cast<unsigned char>(needle[j])))
                break;
        }
        if (j == needle.size()) return true;
    }
    return false;
}

inline bool is_valid_mac(std::string_view s) {
    if (s.size() != 17) return false;
    for (size_t i = 0; i < 17; ++i) {
        if ((i % 3) == 2) {
            if (s[i] != ':') return false;
        } else {
            if (!std::isxdigit(static_cast<unsigned char>(s[i]))) return false;
        }
    }
    return true;
}

inline bool is_all_digits(std::string_view s) {
    if (s.empty()) return false;
    for (unsigned char c : s) if (!std::isdigit(c)) return false;
    return true;
}

inline bool is_valid_sink_id(std::string_view s) {
    if (s.empty() || s.size() > 256) return false;
    for (unsigned char c : s) {
        if (c < 0x20 || c == 0x7F) return false;
    }
    return true;
}

inline bool which_exists(std::string_view cmd) {
    if (cmd.empty()) return false;
    if (cmd.find('/') != std::string_view::npos) {
        std::string p(cmd);
        return ::access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view paths(path_env);
    std::string cand;
    cand.reserve(256);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        cand.clear();
        if (dir.empty()) cand.push_back('.');
        else cand.append(dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(cmd);
        if (::access(cand.c_str(), X_OK) == 0) return true;
        if (pos == std::string_view::npos) break;
        paths.remove_prefix(pos + 1);
    }
    return false;
}

// ---------------------------------------------------------------------------
// Process runner: pipe2(O_CLOEXEC), setpgid, LC_ALL=C, poll + kill(-pid)
// ---------------------------------------------------------------------------
struct CmdResult {
    int code = 0;
    std::string out;
    std::string err;
};

inline void set_nonblock(int fd) {
    int flags = ::fcntl(fd, F_GETFL, 0);
    if (flags >= 0) ::fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

inline CmdResult run_cmd(const std::vector<std::string>& argv, int timeout_ms = 10000) {
    CmdResult res;
    if (argv.empty()) {
        res.code = 127;
        res.err = "Empty command";
        return res;
    }

    int out_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0 || ::pipe2(err_pipe, O_CLOEXEC) != 0) {
        if (out_pipe[0] >= 0) ::close(out_pipe[0]);
        if (out_pipe[1] >= 0) ::close(out_pipe[1]);
        if (err_pipe[0] >= 0) ::close(err_pipe[0]);
        if (err_pipe[1] >= 0) ::close(err_pipe[1]);
        res.code = 127;
        res.err = "pipe2 failed";
        return res;
    }

    std::vector<char*> cargv;
    cargv.reserve(argv.size() + 1);
    for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        res.code = 127;
        res.err = "fork failed";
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
        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    set_nonblock(out_pipe[0]);
    set_nonblock(err_pipe[0]);

    res.out.reserve(16384);
    res.err.reserve(512);

    bool timed_out = false;
    const auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[16384];

    while (out_pipe[0] >= 0 || err_pipe[0] >= 0) {
        auto now = SteadyClock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) { timed_out = true; break; }

        struct pollfd pfds[2];
        int nfds = 0;
        int idx_out = -1, idx_err = -1;
        if (out_pipe[0] >= 0) { idx_out = nfds; pfds[nfds++] = {out_pipe[0], POLLIN, 0}; }
        if (err_pipe[0] >= 0) { idx_err = nfds; pfds[nfds++] = {err_pipe[0], POLLIN, 0}; }

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) { timed_out = true; break; }

        if (idx_out >= 0 && (pfds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
                if (n > 0) res.out.append(buf, static_cast<size_t>(n));
                else if (n == 0) { ::close(out_pipe[0]); out_pipe[0] = -1; break; }
                else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(out_pipe[0]); out_pipe[0] = -1; break;
                }
            }
        }
        if (idx_err >= 0 && (pfds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(err_pipe[0], buf, sizeof(buf));
                if (n > 0) res.err.append(buf, static_cast<size_t>(n));
                else if (n == 0) { ::close(err_pipe[0]); err_pipe[0] = -1; break; }
                else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(err_pipe[0]); err_pipe[0] = -1; break;
                }
            }
        }
    }

    if (out_pipe[0] >= 0) ::close(out_pipe[0]);
    if (err_pipe[0] >= 0) ::close(err_pipe[0]);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        res.err = "Command timed out";
        return res;
    }

    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (WIFEXITED(st)) res.code = WEXITSTATUS(st);
    else if (WIFSIGNALED(st)) res.code = 128 + WTERMSIG(st);
    else res.code = 1;
    return res;
}

inline CmdResult btctl(std::vector<std::string> args, int timeout_ms = 12000) {
    std::vector<std::string> cmd;
    cmd.reserve(args.size() + 1);
    cmd.emplace_back("bluetoothctl");
    for (auto& a : args) cmd.push_back(std::move(a));
    return run_cmd(cmd, timeout_ms);
}

// ---------------------------------------------------------------------------
// Line field parsers for bluetoothctl (pure string_view)
// ---------------------------------------------------------------------------
inline std::optional<std::string_view> find_kv_line(std::string_view text, std::string_view prefix) {
    size_t pos = 0;
    while (pos < text.size()) {
        size_t nl = text.find('\n', pos);
        std::string_view line = trim_sv((nl == std::string_view::npos) ? text.substr(pos) : text.substr(pos, nl - pos));
        if (line.starts_with(prefix)) {
            return trim_sv(line.substr(prefix.size()));
        }
        if (nl == std::string_view::npos) break;
        pos = nl + 1;
    }
    return std::nullopt;
}

inline bool kv_is_yes(std::string_view text, std::string_view prefix) {
    if (auto v = find_kv_line(text, prefix)) {
        return v->size() >= 3 &&
               std::tolower(static_cast<unsigned char>((*v)[0])) == 'y' &&
               std::tolower(static_cast<unsigned char>((*v)[1])) == 'e' &&
               std::tolower(static_cast<unsigned char>((*v)[2])) == 's';
    }
    return false;
}

inline int parse_battery_pct(std::string_view info) {
    if (auto v = find_kv_line(info, "Battery Percentage:")) {
        // Format: "0x55 (85)" or plain decimal
        size_t lp = v->find('(');
        if (lp != std::string_view::npos) {
            size_t rp = v->find(')', lp + 1);
            if (rp != std::string_view::npos) {
                std::string_view num = trim_sv(v->substr(lp + 1, rp - lp - 1));
                if (is_all_digits(num)) {
                    return std::clamp(std::stoi(std::string(num)), 0, 100);
                }
            }
        }
        // Fallback: hex 0xNN or plain decimal
        if (v->starts_with("0x") || v->starts_with("0X")) {
            char* end = nullptr;
            long val = std::strtol(std::string(*v).c_str(), &end, 16);
            if (end && end != std::string(*v).c_str()) return std::clamp(static_cast<int>(val), 0, 100);
        } else if (is_all_digits(*v)) {
            return std::clamp(std::stoi(std::string(*v)), 0, 100);
        }
    }
    return -1;
}

// ---------------------------------------------------------------------------
// Controller & parallel Device discovery
// ---------------------------------------------------------------------------
struct ControllerInfo {
    bool available = false;
    bool powered = false;
    bool discovering = false;
    std::string name = "No adapter";
    std::string error;
};

inline ControllerInfo parse_controller() {
    ControllerInfo ci;
    if (!which_exists("bluetoothctl")) {
        ci.error = "bluetoothctl not installed (install bluez-utils)";
        return ci;
    }
    auto r = btctl({"show"}, 5000);
    if (r.code != 0 && (r.out.find("No default controller") != std::string::npos ||
                        r.err.find("No default controller") != std::string::npos)) {
        ci.available = false;
        ci.name = "No adapter";
        return ci;
    }
    ci.available = true;
    ci.powered = kv_is_yes(r.out, "Powered:");
    ci.discovering = kv_is_yes(r.out, "Discovering:");
    if (auto a = find_kv_line(r.out, "Alias:"); a && !a->empty()) ci.name = std::string(*a);
    else if (auto n = find_kv_line(r.out, "Name:"); n && !n->empty()) ci.name = std::string(*n);
    else ci.name = "Bluetooth";
    return ci;
}

struct DeviceInfo {
    std::string mac;
    std::string name;
    std::string name_lower;
    std::string icon;
    bool connected = false;
    bool paired = false;
    bool trusted = false;
    int battery = -1;
    bool is_audio = false;
};

inline DeviceInfo fetch_device_info(std::string mac, std::string fallback_name) {
    DeviceInfo d;
    d.mac = std::move(mac);
    auto r = btctl({"info", d.mac}, 4000);
    std::string_view info = r.out;

    if (auto a = find_kv_line(info, "Alias:"); a && !a->empty()) d.name = std::string(*a);
    else if (auto n = find_kv_line(info, "Name:"); n && !n->empty()) d.name = std::string(*n);
    else d.name = std::move(fallback_name);

    d.name_lower = to_lower_ascii(d.name);
    if (auto ic = find_kv_line(info, "Icon:")) {
        size_t sp = ic->find_first_of(" \t");
        d.icon = to_lower_ascii(sp == std::string_view::npos ? *ic : ic->substr(0, sp));
    }
    d.connected = kv_is_yes(info, "Connected:");
    d.paired = kv_is_yes(info, "Paired:");
    d.trusted = kv_is_yes(info, "Trusted:");
    d.battery = parse_battery_pct(info);
    d.is_audio = icontains(d.icon, "audio") || icontains(d.icon, "head") ||
                 icontains(info, "Audio Sink") || icontains(info, "Handsfree") || icontains(info, "Headset");
    return d;
}

inline std::vector<DeviceInfo> parse_devices() {
    std::vector<DeviceInfo> devices;
    auto r = btctl({"devices"}, 6000);
    if (r.code != 0) return devices;

    std::vector<std::pair<std::string, std::string>> entries;
    entries.reserve(16);
    std::unordered_set<std::string> seen;
    seen.reserve(16);

    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = trim_sv((nl == std::string_view::npos) ? std::string_view(r.out).substr(pos)
                                                                       : std::string_view(r.out).substr(pos, nl - pos));
        pos = (nl == std::string::npos) ? r.out.size() : (nl + 1);
        if (!line.starts_with("Device ")) continue;
        std::string_view rest = trim_sv(line.substr(7));
        if (rest.size() < 17) continue;
        std::string_view mac_sv = rest.substr(0, 17);
        if (!is_valid_mac(mac_sv)) continue;
        std::string mac = to_upper_ascii(mac_sv);
        if (!seen.insert(mac).second) continue;
        std::string_view name_sv = trim_sv(rest.substr(17));
        entries.emplace_back(std::move(mac), name_sv.empty() ? mac : std::string(name_sv));
    }

    devices.reserve(entries.size());
    // Run bluetoothctl info <mac> in parallel batches of up to 8
    constexpr size_t BATCH = 8;
    for (size_t i = 0; i < entries.size(); i += BATCH) {
        size_t end = std::min(entries.size(), i + BATCH);
        std::vector<std::future<DeviceInfo>> futs;
        futs.reserve(end - i);
        for (size_t k = i; k < end; ++k) {
            futs.push_back(std::async(std::launch::async, fetch_device_info, entries[k].first, entries[k].second));
        }
        for (auto& f : futs) devices.push_back(f.get());
    }

    std::stable_sort(devices.begin(), devices.end(), [](const DeviceInfo& a, const DeviceInfo& b) {
        if (a.connected != b.connected) return a.connected > b.connected;
        if (a.paired != b.paired) return a.paired > b.paired;
        return a.name_lower < b.name_lower;
    });
    return devices;
}

// ---------------------------------------------------------------------------
// Audio sinks (parallel pactl -f json + get-default-sink, wpctl fallback)
// ---------------------------------------------------------------------------
struct SinkInfo {
    std::string id;
    std::string backend;
    std::string name;
    std::string name_lower;
    std::string raw_name;
    std::string kind;
    bool is_default = false;
    int volume = 50;
    bool muted = false;
};

inline std::string classify_sink(std::string_view name, std::string_view desc, std::string_view props) {
    if (icontains(name, "bluez") || icontains(name, "bluetooth") ||
        icontains(desc, "bluez") || icontains(desc, "bluetooth") ||
        icontains(props, "bluez") || icontains(props, "bluetooth")) {
        return "bluetooth";
    }
    if (icontains(name, "hdmi") || icontains(name, "displayport") || icontains(name, "usb") ||
        icontains(desc, "hdmi") || icontains(desc, "displayport") || icontains(desc, "usb") ||
        icontains(props, "hdmi") || icontains(props, "displayport") || icontains(props, "usb")) {
        return "external";
    }
    return "laptop";
}

inline std::string friendly_sink_name(std::string_view desc, std::string_view kind) {
    std::string_view d = trim_sv(desc);
    if (d.empty()) {
        return (kind == "bluetooth") ? "Bluetooth Audio" : "Laptop Speakers";
    }
    if (kind == "laptop" &&
        (icontains(d, "built-in") || icontains(d, "analog stereo") || icontains(d, "internal") ||
         icontains(d, "family 17h") || icontains(d, "ryzen") || icontains(d, "intel") || icontains(d, "alc"))) {
        size_t cut = std::min<size_t>(28, d.size());
        while (cut > 0 && cut < d.size() && (static_cast<unsigned char>(d[cut]) & 0xC0) == 0x80) --cut;
        return "Ноутбук (" + std::string(d.substr(0, cut)) + ")";
    }
    return std::string(d);
}

inline int kind_rank(std::string_view k) {
    if (k == "bluetooth") return 0;
    if (k == "laptop") return 1;
    return 2;
}

inline void sort_sinks(std::vector<SinkInfo>& sinks) {
    std::stable_sort(sinks.begin(), sinks.end(), [](const SinkInfo& a, const SinkInfo& b) {
        if (a.is_default != b.is_default) return a.is_default > b.is_default;
        int ra = kind_rank(a.kind);
        int rb = kind_rank(b.kind);
        if (ra != rb) return ra < rb;
        return a.name_lower < b.name_lower;
    });
}

inline std::string j_str(const Json& obj, const char* key) {
#if DEVX_HAS_NLOHMANN
    auto it = obj.find(key);
    if (it == obj.end() || it->is_null()) return {};
    if (it->is_string()) return it->get<std::string>();
    return it->dump();
#else
    const Json* p = obj.find_ptr(key);
    if (!p || p->type == Json::Type::Null) return {};
    if (p->type == Json::Type::String) return p->sval;
    return p->dump();
#endif
}

inline bool j_bool(const Json& obj, const char* key) {
#if DEVX_HAS_NLOHMANN
    auto it = obj.find(key);
    return (it != obj.end() && it->is_boolean()) ? it->get<bool>() : false;
#else
    const Json* p = obj.find_ptr(key);
    return (p && p->type == Json::Type::Bool) ? p->bval : false;
#endif
}

inline int parse_pct_from_str(std::string_view s) {
    size_t p = s.find('%');
    if (p == std::string_view::npos || p == 0) return -1;
    size_t st = p;
    while (st > 0 && std::isdigit(static_cast<unsigned char>(s[st - 1]))) --st;
    if (st == p) return -1;
    return std::stoi(std::string(s.substr(st, p - st)));
}

inline std::optional<std::vector<SinkInfo>> list_sinks_pactl() {
    if (!which_exists("pactl")) return std::nullopt;

    auto f_list = std::async(std::launch::async, []() {
        return run_cmd({"pactl", "-f", "json", "list", "sinks"}, 5000);
    });
    auto f_def = std::async(std::launch::async, []() {
        return run_cmd({"pactl", "get-default-sink"}, 4000);
    });

    auto r = f_list.get();
    auto r_def = f_def.get();
    if (r.code != 0 || trim_sv(r.out).empty()) return std::nullopt;

    auto parsed = parse_json_any(r.out);
    if (!parsed || !parsed->is_array()) return std::nullopt;

    std::string default_name(trim_sv(r_def.out));
    std::vector<SinkInfo> sinks;
#if DEVX_HAS_NLOHMANN
    const auto& arr = *parsed;
#else
    const auto& arr = parsed->aval;
#endif
    sinks.reserve(arr.size());

    for (const auto& s : arr) {
        if (!s.is_object()) continue;
        SinkInfo si;
        si.id = j_str(s, "name");
        si.raw_name = j_str(s, "description");
        if (si.raw_name.empty()) si.raw_name = si.id;
        std::string props_str;
#if DEVX_HAS_NLOHMANN
        if (auto pit = s.find("properties"); pit != s.end() && pit->is_object()) props_str = pit->dump();
#else
        if (const Json* p = s.find_ptr("properties"); p && p->is_object()) props_str = p->dump();
#endif
        si.kind = classify_sink(si.id, si.raw_name, props_str);
        si.name = friendly_sink_name(si.raw_name, si.kind);
        si.name_lower = to_lower_ascii(si.name);
        si.backend = "pactl";
        si.is_default = (si.id == default_name);
        si.muted = j_bool(s, "mute");

        int vol_pct = 50;
#if DEVX_HAS_NLOHMANN
        if (auto vit = s.find("volume"); vit != s.end() && vit->is_object()) {
            for (auto it = vit->begin(); it != vit->end(); ++it) {
                if (it.value().is_object()) {
                    int p = parse_pct_from_str(j_str(it.value(), "value_percent"));
                    if (p >= 0) { vol_pct = p; break; }
                }
            }
        }
#else
        if (const Json* v = s.find_ptr("volume"); v && v->is_object()) {
            for (const auto& kv : v->oval) {
                if (kv.second.is_object()) {
                    int p = parse_pct_from_str(j_str(kv.second, "value_percent"));
                    if (p >= 0) { vol_pct = p; break; }
                }
            }
        }
#endif
        si.volume = std::clamp(vol_pct, 0, 150);
        sinks.push_back(std::move(si));
    }
    sort_sinks(sinks);
    return sinks;
}

inline std::vector<SinkInfo> list_sinks_wpctl() {
    std::vector<SinkInfo> sinks;
    if (!which_exists("wpctl")) return sinks;
    auto r = run_cmd({"wpctl", "status"}, 5000);
    if (r.code != 0) return sinks;

    bool in_audio = false;
    bool in_sinks = false;
    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos) ? std::string_view(r.out).substr(pos)
                                                          : std::string_view(r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? r.out.size() : (nl + 1);

        if (line.starts_with("Audio")) { in_audio = true; continue; }
        if (in_audio && !line.empty() && std::isupper(static_cast<unsigned char>(line[0]))) break;
        if (!in_audio) continue;
        if (line.find("Sinks:") != std::string_view::npos) { in_sinks = true; continue; }
        if (in_sinks && (line.find("Sources:") != std::string_view::npos ||
                         line.find("Filters:") != std::string_view::npos ||
                         line.find("Streams:") != std::string_view::npos)) {
            in_sinks = false;
            continue;
        }
        if (!in_sinks) continue;

        size_t vol_pos = line.find("[vol:");
        if (vol_pos == std::string_view::npos) continue;
        size_t dot_pos = line.find('.');
        if (dot_pos == std::string_view::npos || dot_pos > vol_pos) continue;

        // Extract numeric ID right before '.'
        size_t id_start = dot_pos;
        while (id_start > 0 && std::isdigit(static_cast<unsigned char>(line[id_start - 1]))) --id_start;
        if (id_start == dot_pos) continue;

        bool is_def = line.substr(0, id_start).find('*') != std::string_view::npos;
        std::string sid(line.substr(id_start, dot_pos - id_start));
        std::string_view desc = trim_sv(line.substr(dot_pos + 1, vol_pos - dot_pos - 1));
        std::string_view vpart = line.substr(vol_pos + 5);
        size_t rbr = vpart.find(']');
        if (rbr != std::string_view::npos) vpart = vpart.substr(0, rbr);
        bool muted = vpart.find("MUTED") != std::string_view::npos;
        double fvol = std::strtod(std::string(trim_sv(vpart)).c_str(), nullptr);
        int vol = std::clamp(static_cast<int>(std::lround(fvol * 100.0)), 0, 150);

        SinkInfo si;
        si.id = std::move(sid);
        si.backend = "wpctl";
        si.raw_name = std::string(desc);
        si.kind = classify_sink(desc, desc, "");
        si.name = friendly_sink_name(desc, si.kind);
        si.name_lower = to_lower_ascii(si.name);
        si.is_default = is_def;
        si.volume = vol;
        si.muted = muted;
        sinks.push_back(std::move(si));
    }
    sort_sinks(sinks);
    return sinks;
}

inline std::vector<SinkInfo> get_sinks() {
    if (auto p = list_sinks_pactl()) return *p;
    return list_sinks_wpctl();
}

inline Json sink_to_json(const SinkInfo& s) {
    return Json::object({
        {"id", s.id},
        {"backend", s.backend},
        {"name", s.name},
        {"rawName", s.raw_name},
        {"kind", s.kind},
        {"isDefault", s.is_default},
        {"volume", s.volume},
        {"muted", s.muted},
    });
}

inline Json build_audio_payload(std::string_view message = {}) {
    auto sinks = get_sinks();
    Json jsinks = Json::array();
    Json active = nullptr;
    for (const auto& s : sinks) {
        Json js = sink_to_json(s);
#if DEVX_HAS_NLOHMANN
        if (active.is_null() && s.is_default) active = js;
#else
        if (active.type == Json::Type::Null && s.is_default) active = js;
#endif
        jsinks.push_back(std::move(js));
    }
#if DEVX_HAS_NLOHMANN
    if (active.is_null() && !sinks.empty()) active = sink_to_json(sinks[0]);
#else
    if (active.type == Json::Type::Null && !sinks.empty()) active = sink_to_json(sinks[0]);
#endif

    Json out = Json::object({
        {"ok", true},
        {"sinks", std::move(jsinks)},
        {"activeSink", std::move(active)},
    });
    if (!message.empty()) out["message"] = std::string(message);
    return out;
}

inline Json get_status() {
    // Run Bluetooth controller/devices and audio sinks in parallel!
    auto f_sinks = std::async(std::launch::async, get_sinks);
    auto ctrl = parse_controller();
    if (!ctrl.error.empty()) {
        return Json::object({{"ok", false}, {"error", ctrl.error}});
    }
    std::vector<DeviceInfo> devices = ctrl.available ? parse_devices() : std::vector<DeviceInfo>{};
    auto sinks = f_sinks.get();

    Json jdevs = Json::array();
    for (const auto& d : devices) {
        jdevs.push_back(Json::object({
            {"mac", d.mac},
            {"name", d.name},
            {"icon", d.icon},
            {"connected", d.connected},
            {"paired", d.paired},
            {"trusted", d.trusted},
            {"battery", d.battery},
            {"isAudio", d.is_audio},
        }));
    }

    Json jsinks = Json::array();
    Json active = nullptr;
    for (const auto& s : sinks) {
        Json js = sink_to_json(s);
#if DEVX_HAS_NLOHMANN
        if (active.is_null() && s.is_default) active = js;
#else
        if (active.type == Json::Type::Null && s.is_default) active = js;
#endif
        jsinks.push_back(std::move(js));
    }
#if DEVX_HAS_NLOHMANN
    if (active.is_null() && !sinks.empty()) active = sink_to_json(sinks[0]);
#else
    if (active.type == Json::Type::Null && !sinks.empty()) active = sink_to_json(sinks[0]);
#endif

    return Json::object({
        {"ok", true},
        {"controller", Json::object({
            {"available", ctrl.available},
            {"powered", ctrl.powered},
            {"discovering", ctrl.discovering},
            {"name", ctrl.name},
        })},
        {"devices", std::move(jdevs)},
        {"sinks", std::move(jsinks)},
        {"activeSink", std::move(active)},
    });
}

inline std::string set_sink_cmd(const std::string& sink_id) {
    if (!is_valid_sink_id(sink_id)) return "Invalid sink id";
    if (which_exists("pactl") && !is_all_digits(sink_id)) {
        auto r = run_cmd({"pactl", "set-default-sink", sink_id}, 5000);
        if (r.code != 0) {
            std::string e(trim_sv(r.err));
            return e.empty() ? "Failed to switch audio sink" : e;
        }
        auto inp = run_cmd({"pactl", "list", "short", "sink-inputs"}, 4000);
        size_t pos = 0;
        while (pos < inp.out.size()) {
            size_t nl = inp.out.find('\n', pos);
            std::string_view line = trim_sv((nl == std::string::npos) ? std::string_view(inp.out).substr(pos)
                                                                      : std::string_view(inp.out).substr(pos, nl - pos));
            pos = (nl == std::string::npos) ? inp.out.size() : (nl + 1);
            size_t sp = line.find_first_of(" \t");
            std::string_view id_tok = (sp == std::string_view::npos) ? line : line.substr(0, sp);
            if (is_all_digits(id_tok)) {
                run_cmd({"pactl", "move-sink-input", std::string(id_tok), sink_id}, 3000);
            }
        }
        return {};
    }
    if (which_exists("wpctl")) {
        auto r = run_cmd({"wpctl", "set-default", sink_id}, 5000);
        if (r.code != 0) {
            std::string e(trim_sv(r.err));
            return e.empty() ? "Failed to switch audio sink" : e;
        }
        return {};
    }
    return "Neither pactl nor wpctl found";
}

inline std::string tail_err(const CmdResult& r, std::string_view fallback) {
    std::string_view s = trim_sv(!r.err.empty() ? std::string_view(r.err) : std::string_view(r.out));
    if (s.empty()) return std::string(fallback);
    if (s.size() > 220) s = s.substr(s.size() - 220);
    return std::string(s);
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    bool audio_only = false;
    std::vector<std::string> args;
    args.reserve(static_cast<size_t>(argc));
    for (int i = 1; i < argc; ++i) {
        if (std::string_view(argv[i]) == "--audio-only") audio_only = true;
        else args.emplace_back(argv[i]);
    }

    std::string_view cmd = args.empty() ? std::string_view("status") : std::string_view(args[0]);

    if (cmd == "status") {
        std::cout << json_dump_compact(get_status()) << '\n';
        return 0;
    }

    if (cmd == "power") {
        std::string state = args.size() >= 2 ? to_lower_ascii(args[1]) : "on";
        if (state != "on" && state != "off") {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: power <on|off>"}})) << '\n';
            return 0;
        }
        if (state == "on" && which_exists("rfkill")) {
            run_cmd({"rfkill", "unblock", "bluetooth"}, 4000);
        }
        auto r = btctl({"power", state}, 8000);
        if (r.code != 0) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", tail_err(r, "Failed to toggle Bluetooth power")}})) << '\n';
            return 0;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(250));
        Json res = get_status();
        res["message"] = (state == "on") ? "Bluetooth ON" : "Bluetooth OFF";
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "scan") {
        btctl({"--timeout", "6", "scan", "on"}, 9000);
        Json res = get_status();
        res["message"] = "Scan complete";
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "connect") {
        if (args.size() < 2 || !is_valid_mac(args[1])) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: connect <MAC>"}})) << '\n';
            return 0;
        }
        std::string mac = to_upper_ascii(args[1]);
        auto info = btctl({"info", mac}, 4000);
        if (!kv_is_yes(info.out, "Paired:")) btctl({"pair", mac}, 15000);
        btctl({"trust", mac}, 5000);
        auto r = btctl({"connect", mac}, 15000);
        if (r.code != 0 && r.out.find("Connection successful") == std::string::npos) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", tail_err(r, "Failed to connect " + mac)}})) << '\n';
            return 0;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(800));
        Json res = get_status();
        res["message"] = "Connected " + mac;
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "disconnect") {
        if (args.size() < 2 || !is_valid_mac(args[1])) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: disconnect <MAC>"}})) << '\n';
            return 0;
        }
        std::string mac = to_upper_ascii(args[1]);
        auto r = btctl({"disconnect", mac}, 10000);
        if (r.code != 0 && r.out.find("Successful disconnected") == std::string::npos) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", tail_err(r, "Failed to disconnect " + mac)}})) << '\n';
            return 0;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(400));
        Json res = get_status();
        res["message"] = "Disconnected " + mac;
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "remove") {
        if (args.size() < 2 || !is_valid_mac(args[1])) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: remove <MAC>"}})) << '\n';
            return 0;
        }
        std::string mac = to_upper_ascii(args[1]);
        auto r = btctl({"remove", mac}, 8000);
        if (r.code != 0) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", tail_err(r, "Failed to remove " + mac)}})) << '\n';
            return 0;
        }
        Json res = get_status();
        res["message"] = "Removed " + mac;
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "set-sink") {
        if (args.size() < 2) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: set-sink <sink_id>"}})) << '\n';
            return 0;
        }
        std::string err = set_sink_cmd(args[1]);
        if (!err.empty()) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", err}})) << '\n';
            return 0;
        }
        if (audio_only) {
            std::cout << json_dump_compact(build_audio_payload("Audio output switched")) << '\n';
            return 0;
        }
        Json res = get_status();
        res["message"] = "Audio output switched";
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "set-volume") {
        if (args.size() < 2) {
            std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Usage: set-volume <0..100>"}})) << '\n';
            return 0;
        }
        double raw = std::strtod(args[1].c_str(), nullptr);
        int pct = std::clamp(static_cast<int>(std::lround(raw)), 0, 100);
        std::string pct_s = std::to_string(pct) + "%";
        if (which_exists("wpctl")) {
            run_cmd({"wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", pct_s}, 4000);
        } else if (which_exists("pactl")) {
            run_cmd({"pactl", "set-sink-volume", "@DEFAULT_SINK@", pct_s}, 4000);
        }
        if (audio_only) {
            std::cout << json_dump_compact(build_audio_payload("Volume " + pct_s)) << '\n';
            return 0;
        }
        Json res = get_status();
        res["message"] = "Volume " + pct_s;
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }

    if (cmd == "toggle-mute") {
        if (which_exists("wpctl")) {
            run_cmd({"wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"}, 4000);
        } else if (which_exists("pactl")) {
            run_cmd({"pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"}, 4000);
        }
        if (audio_only) {
            std::cout << json_dump_compact(build_audio_payload()) << '\n';
            return 0;
        }
        std::cout << json_dump_compact(get_status()) << '\n';
        return 0;
    }

    std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Unknown command: " + std::string(cmd)}})) << '\n';
    return 0;
}
