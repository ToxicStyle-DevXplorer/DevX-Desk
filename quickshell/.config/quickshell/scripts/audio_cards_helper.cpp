// DevX AudioMixer native C++20 card profile helper (pactl / wpctl)
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s audio_cards_helper.cpp -o audio_cards_helper

#include <cerrno>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <poll.h>
#include <pwd.h>
#include <set>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <chrono>
#include <iostream>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#if __has_include(<nlohmann/json.hpp>)
#include <nlohmann/json.hpp>
#define DEVX_HAS_NLOHMANN 1
#else
#define DEVX_HAS_NLOHMANN 0
#endif

namespace fs = std::filesystem;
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
    enum class Type { Null, Bool, String, Number, Array, Object } type = Type::Null;
    bool bval = false;
    std::string sval;
    std::vector<Json> aval;
    std::vector<std::pair<std::string, Json>> oval;

    Json() = default;
    Json(bool b) : type(Type::Bool), bval(b) {}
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
    bool is_string() const { return type == Type::String; }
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
            case Type::Null:
                out += "null";
                break;
            case Type::Bool:
                out += bval ? "true" : "false";
                break;
            case Type::String:
                append_escaped(out, sval);
                break;
            case Type::Number:
                out += sval;
                break;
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
        if (cp <= 0x7F) {
            out.push_back(static_cast<char>(cp));
        } else if (cp <= 0x7FF) {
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
        ++i; // '['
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
        ++i; // '{'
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
        if (s.substr(i, 4) == "null") { i += 4; return Json(); }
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
// String & PATH utilities (string_view, zero regex)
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

inline bool iequals(std::string_view a, std::string_view b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i < a.size(); ++i) {
        if (std::tolower(static_cast<unsigned char>(a[i])) !=
            std::tolower(static_cast<unsigned char>(b[i])))
            return false;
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

inline CmdResult run_cmd(const std::vector<std::string>& argv, int timeout_ms = 5000, size_t reserve_out = 32768) {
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
        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    set_nonblock(out_pipe[0]);
    set_nonblock(err_pipe[0]);

    res.out.reserve(reserve_out);
    res.err.reserve(512);

    bool timed_out = false;
    const auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[16384];

    while (out_pipe[0] >= 0 || err_pipe[0] >= 0) {
        auto now = SteadyClock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) {
            timed_out = true;
            break;
        }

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
        if (pr == 0) {
            timed_out = true;
            break;
        }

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

// ---------------------------------------------------------------------------
// Profile label & card parsing
// ---------------------------------------------------------------------------
inline std::string short_profile_label(std::string_view name, std::string_view desc) {
    if (iequals(name, "off")) return "Off";
    if (icontains(name, "a2dp")) {
        if (icontains(name, "sbc")) return "A2DP SBC";
        if (icontains(name, "aac")) return "A2DP AAC";
        if (icontains(name, "ldac")) return "A2DP LDAC";
        return "A2DP";
    }
    if (icontains(name, "headset-head-unit") || icontains(name, "hfp") || icontains(name, "hsp")) {
        return "HFP/HSP";
    }
    if (icontains(name, "analog-stereo") && !icontains(name, "input")) {
        return "Analog";
    }
    if (icontains(name, "hdmi")) {
        std::string low = to_lower_ascii(name);
        constexpr std::string_view marker = "hdmi-stereo-extra";
        size_t pos = low.find(marker);
        if (pos != std::string::npos) {
            size_t dstart = pos + marker.size();
            size_t dend = dstart;
            while (dend < low.size() && std::isdigit(static_cast<unsigned char>(low[dend]))) ++dend;
            if (dend > dstart) return "HDMI " + low.substr(dstart, dend - dstart);
        }
        return "HDMI";
    }
    if (desc.size() <= 22) return std::string(desc);
    // Truncate cleanly at 20 bytes without splitting UTF-8 continuation bytes
    size_t cut = 20;
    while (cut > 0 && (static_cast<unsigned char>(desc[cut]) & 0xC0) == 0x80) --cut;
    std::string out(desc.substr(0, cut));
    out += "…";
    return out;
}

struct ProfileItem {
    std::string name;
    std::string label;
    std::string description;
    std::string label_lower;
    bool active = false;
};

struct CardItem {
    std::string name;
    std::string description;
    std::string bus;
    bool is_bluetooth = false;
    std::string active_profile;
    std::vector<ProfileItem> profiles;
};

inline Json cards_to_json(const std::vector<CardItem>& cards) {
    Json arr = Json::array();
    for (const auto& c : cards) {
        Json profs = Json::array();
        for (const auto& p : c.profiles) {
            profs.push_back(Json::object({
                {"name", p.name},
                {"label", p.label},
                {"description", p.description},
                {"active", p.active},
            }));
        }
        arr.push_back(Json::object({
            {"name", c.name},
            {"description", c.description},
            {"bus", c.bus},
            {"isBluetooth", c.is_bluetooth},
            {"activeProfile", c.active_profile},
            {"profiles", std::move(profs)},
        }));
    }
    return Json::object({{"ok", true}, {"cards", std::move(arr)}});
}

inline void sort_profiles(std::vector<ProfileItem>& profs) {
    std::stable_sort(profs.begin(), profs.end(), [](const ProfileItem& a, const ProfileItem& b) {
        if (a.active != b.active) return a.active > b.active;
        bool a_off = (a.name == "off");
        bool b_off = (b.name == "off");
        if (a_off != b_off) return a_off < b_off;
        return a.label_lower < b.label_lower;
    });
}

inline std::string get_str_field(const Json& obj, const char* key) {
#if DEVX_HAS_NLOHMANN
    auto it = obj.find(key);
    if (it == obj.end() || it->is_null()) return {};
    if (it->is_string()) return it->get<std::string>();
    return it->dump();
#else
    const Json* p = obj.find_ptr(key);
    if (!p || p->type == Json::Type::Null) return {};
    if (p->type == Json::Type::String) return p->sval;
    if (p->type == Json::Type::Bool) return p->bval ? "true" : "false";
    return p->dump();
#endif
}

inline bool is_profile_available(const Json& pinfo) {
#if DEVX_HAS_NLOHMANN
    if (!pinfo.is_object()) return true;
    auto it = pinfo.find("available");
    if (it == pinfo.end() || it->is_null()) return true;
    if (it->is_string()) return !iequals(it->get<std::string>(), "no");
    return true;
#else
    if (!pinfo.is_object()) return true;
    const Json* p = pinfo.find_ptr("available");
    if (!p || p->type == Json::Type::Null) return true;
    if (p->type == Json::Type::String) return !iequals(p->sval, "no");
    return true;
#endif
}

inline Json list_cards() {
    if (!which_exists("pactl")) {
        return Json::object({
            {"ok", false},
            {"error", "pactl not installed (sudo pacman -S libpulse)"},
            {"cards", Json::array()}
        });
    }

    auto r = run_cmd({"pactl", "-f", "json", "list", "cards"}, 5000, 32768);
    std::vector<CardItem> cards;
    cards.reserve(8);

    if (r.code == 0 && !trim_sv(r.out).empty()) {
        if (auto parsed = parse_json_any(r.out); parsed && parsed->is_array()) {
#if DEVX_HAS_NLOHMANN
            const auto& arr = *parsed;
#else
            const auto& arr = parsed->aval;
#endif
            for (const auto& c : arr) {
                if (!c.is_object()) continue;
                CardItem item;
                item.name = get_str_field(c, "name");
                item.active_profile = get_str_field(c, "active_profile");

                std::string desc;
#if DEVX_HAS_NLOHMANN
                if (auto pit = c.find("properties"); pit != c.end() && pit->is_object()) {
                    desc = get_str_field(*pit, "device.description");
                    if (desc.empty()) desc = get_str_field(*pit, "device.product.name");
                    item.bus = get_str_field(*pit, "device.bus");
                }
#else
                if (const Json* props = c.find_ptr("properties"); props && props->is_object()) {
                    desc = get_str_field(*props, "device.description");
                    if (desc.empty()) desc = get_str_field(*props, "device.product.name");
                    item.bus = get_str_field(*props, "device.bus");
                }
#endif
                item.description = desc.empty() ? item.name : std::move(desc);
                item.is_bluetooth = iequals(item.bus, "bluetooth") ||
                                    item.name.starts_with("bluez_card.") ||
                                    icontains(item.name, "bluez");

                item.profiles.reserve(12);
#if DEVX_HAS_NLOHMANN
                if (auto prit = c.find("profiles"); prit != c.end() && prit->is_object()) {
                    for (auto it = prit->begin(); it != prit->end(); ++it) {
                        const std::string& pname = it.key();
                        const Json& pinfo = it.value();
                        bool active = (pname == item.active_profile);
                        if (!is_profile_available(pinfo) && !active) continue;
                        std::string pdesc = pinfo.is_object() ? get_str_field(pinfo, "description") : std::string{};
                        if (pdesc.empty()) pdesc = pname;
                        std::string label = short_profile_label(pname, pdesc);
                        ProfileItem pi;
                        pi.name = pname;
                        pi.label_lower = to_lower_ascii(label);
                        pi.label = std::move(label);
                        pi.description = std::move(pdesc);
                        pi.active = active;
                        item.profiles.push_back(std::move(pi));
                    }
                }
#else
                if (const Json* profs = c.find_ptr("profiles"); profs && profs->is_object()) {
                    for (const auto& kv : profs->oval) {
                        const std::string& pname = kv.first;
                        const Json& pinfo = kv.second;
                        bool active = (pname == item.active_profile);
                        if (!is_profile_available(pinfo) && !active) continue;
                        std::string pdesc = pinfo.is_object() ? get_str_field(pinfo, "description") : std::string{};
                        if (pdesc.empty()) pdesc = pname;
                        std::string label = short_profile_label(pname, pdesc);
                        ProfileItem pi;
                        pi.name = pname;
                        pi.label_lower = to_lower_ascii(label);
                        pi.label = std::move(label);
                        pi.description = std::move(pdesc);
                        pi.active = active;
                        item.profiles.push_back(std::move(pi));
                    }
                }
#endif
                sort_profiles(item.profiles);
                cards.push_back(std::move(item));
            }
            return cards_to_json(cards);
        }
    }

    // Text fallback if pactl -f json is unavailable
    auto rt = run_cmd({"pactl", "list", "cards"}, 5000, 32768);
    if (rt.code != 0) {
        std::string err = std::string(trim_sv(rt.err.empty() ? std::string_view("pactl failed") : std::string_view(rt.err)));
        if (err.size() > 140) err.resize(140);
        return Json::object({{"ok", false}, {"error", std::move(err)}, {"cards", Json::array()}});
    }

    std::optional<CardItem> cur;
    bool in_profiles = false;
    size_t pos = 0;
    while (pos < rt.out.size()) {
        size_t nl = rt.out.find('\n', pos);
        std::string_view raw = (nl == std::string::npos)
            ? std::string_view(rt.out).substr(pos)
            : std::string_view(rt.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? rt.out.size() : (nl + 1);
        std::string_view tr = trim_sv(raw);

        if (raw.starts_with("Card #")) {
            if (cur) cards.push_back(std::move(*cur));
            cur.emplace();
            in_profiles = false;
        } else if (!cur) {
            continue;
        } else if (tr.starts_with("Name:")) {
            cur->name = std::string(trim_sv(tr.substr(5)));
            cur->is_bluetooth = cur->name.starts_with("bluez_card.") || icontains(cur->name, "bluez");
        } else if (tr.starts_with("device.description =")) {
            std::string_view v = trim_sv(tr.substr(20));
            if (v.size() >= 2 && v.front() == '"' && v.back() == '"') v = v.substr(1, v.size() - 2);
            cur->description = std::string(v);
        } else if (tr.starts_with("Profiles:")) {
            in_profiles = true;
        } else if (tr.starts_with("Active Profile:")) {
            in_profiles = false;
            cur->active_profile = std::string(trim_sv(tr.substr(15)));
        } else if (in_profiles && raw.starts_with("\t\t")) {
            size_t colon = tr.find(':');
            if (colon != std::string_view::npos) {
                std::string_view pname = trim_sv(tr.substr(0, colon));
                std::string_view rest = trim_sv(tr.substr(colon + 1));
                size_t paren = rest.find('(');
                std::string_view pdesc = trim_sv(paren == std::string_view::npos ? rest : rest.substr(0, paren));
                std::string label = short_profile_label(pname, pdesc);
                ProfileItem pi;
                pi.name = std::string(pname);
                pi.label_lower = to_lower_ascii(label);
                pi.label = std::move(label);
                pi.description = std::string(pdesc);
                cur->profiles.push_back(std::move(pi));
            }
        }
    }
    if (cur) cards.push_back(std::move(*cur));
    for (auto& c : cards) {
        if (c.description.empty()) c.description = c.name;
        for (auto& p : c.profiles) p.active = (p.name == c.active_profile);
        sort_profiles(c.profiles);
    }
    return cards_to_json(cards);
}

// ---------------------------------------------------------------------------
// DSP / Mic FX: EasyEffects + PipeWire RNNoise helpers
// ---------------------------------------------------------------------------
inline std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

inline bool get_bool_field(const Json& obj, const char* key, bool def = false) {
#if DEVX_HAS_NLOHMANN
    auto it = obj.find(key);
    if (it == obj.end() || it->is_null()) return def;
    if (it->is_boolean()) return it->get<bool>();
    return def;
#else
    const Json* p = obj.find_ptr(key);
    if (!p || p->type != Json::Type::Bool) return def;
    return p->bval;
#endif
}

inline bool atomic_write_file(const fs::path& target, std::string_view data) {
    std::error_code ec;
    if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());

    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return false;
    const char* p = data.data();
    size_t left = data.size();
    while (left > 0) {
        ssize_t n = ::write(fd, p, left);
        if (n < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            ::unlink(tmp.c_str());
            return false;
        }
        p += n;
        left -= static_cast<size_t>(n);
    }
    ::close(fd);
    fs::rename(tmp, target, ec);
    if (ec) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
}

inline void spawn_detached(const std::vector<std::string>& args) {
    if (args.empty()) return;
    pid_t p1 = ::fork();
    if (p1 < 0) return;
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> cargv;
        cargv.reserve(args.size() + 1);
        for (const auto& a : args) cargv.push_back(const_cast<char*>(a.c_str()));
        cargv.push_back(nullptr);
        ::execvp(cargv[0], cargv.data());
        ::_exit(127);
    }
    int st = 0;
    while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
}

inline bool is_process_running(std::string_view comm_prefix) {
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        if (ec) break;
        const std::string fname = entry.path().filename().string();
        if (fname.empty() || !std::isdigit(static_cast<unsigned char>(fname[0]))) continue;
        std::ifstream cf(entry.path() / "comm");
        std::string comm;
        if (std::getline(cf, comm)) {
            std::string_view cv = trim_sv(comm);
            if (cv.starts_with(comm_prefix)) return true;
        }
    }
    return false;
}

struct DspCache {
    bool rnnoise_active = false;
    std::string active_output_preset;
    std::string active_input_preset;
    std::string saved_raw_source;
};

inline fs::path dsp_cache_path() {
    return fs::path(get_home()) / ".cache" / "devx-audio-dsp.json";
}

inline DspCache load_dsp_cache() {
    DspCache c;
    std::ifstream f(dsp_cache_path());
    if (!f) return c;
    std::string raw((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    auto parsed = parse_json_any(raw);
    if (!parsed || !parsed->is_object()) return c;
    c.rnnoise_active = get_bool_field(*parsed, "rnnoiseActive", false);
    c.active_output_preset = get_str_field(*parsed, "activeOutputPreset");
    c.active_input_preset = get_str_field(*parsed, "activeInputPreset");
    c.saved_raw_source = get_str_field(*parsed, "savedRawSource");
    return c;
}

inline void save_dsp_cache(const DspCache& c) {
    Json j = Json::object({
        {"rnnoiseActive", c.rnnoise_active},
        {"activeOutputPreset", c.active_output_preset},
        {"activeInputPreset", c.active_input_preset},
        {"savedRawSource", c.saved_raw_source}
    });
    atomic_write_file(dsp_cache_path(), json_dump_compact(j) + "\n");
}

inline void scan_preset_dir(const fs::path& dir, std::set<std::string>& out) {
    std::error_code ec;
    if (!fs::exists(dir, ec) || !fs::is_directory(dir, ec)) return;
    for (const auto& entry : fs::directory_iterator(dir, ec)) {
        if (ec) break;
        if (!entry.is_regular_file(ec)) continue;
        if (entry.path().extension() == ".json") {
            std::string stem = entry.path().stem().string();
            if (!stem.empty()) out.insert(std::move(stem));
        }
    }
}

struct SourceScan {
    std::string default_source;
    std::string pw_rnnoise_source;
    std::string ee_source;
    std::string first_hw_source;
};

inline SourceScan scan_pipewire_sources() {
    SourceScan sc;
    if (!which_exists("pactl")) return sc;

    auto def_r = run_cmd({"pactl", "get-default-source"}, 2000, 256);
    if (def_r.code == 0) {
        sc.default_source = std::string(trim_sv(def_r.out));
    }

    auto lst_r = run_cmd({"pactl", "list", "short", "sources"}, 2000, 4096);
    if (lst_r.code != 0) return sc;

    size_t pos = 0;
    while (pos < lst_r.out.size()) {
        size_t nl = lst_r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos)
            ? std::string_view(lst_r.out).substr(pos)
            : std::string_view(lst_r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? lst_r.out.size() : (nl + 1);
        if (line.empty()) continue;

        // Format: <id>\t<name>\t<driver>\t<spec>\t<state>
        size_t t1 = line.find('\t');
        if (t1 == std::string_view::npos) continue;
        size_t t2 = line.find('\t', t1 + 1);
        std::string_view name = trim_sv(t2 == std::string_view::npos ? line.substr(t1 + 1) : line.substr(t1 + 1, t2 - t1 - 1));
        if (name.empty() || icontains(name, ".monitor")) continue;

        if (icontains(name, "easyeffects_source")) {
            if (sc.ee_source.empty()) sc.ee_source = std::string(name);
        } else if (icontains(name, "rnnoise") || icontains(name, "noise_suppress") || icontains(name, "deepfilter")) {
            if (sc.pw_rnnoise_source.empty()) sc.pw_rnnoise_source = std::string(name);
        } else {
            if (sc.first_hw_source.empty()) sc.first_hw_source = std::string(name);
        }
    }
    return sc;
}

inline void parse_ee_cli_presets(std::set<std::string>& out_presets, std::set<std::string>& in_presets) {
    auto r = run_cmd({"easyeffects", "-p"}, 2000, 4096);
    if (r.code != 0 || r.out.empty()) return;

    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos)
            ? std::string_view(r.out).substr(pos)
            : std::string_view(r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? r.out.size() : (nl + 1);
        std::string_view tr = trim_sv(line);
        if (tr.empty()) continue;

        bool is_out = icontains(tr, "Output Presets:");
        bool is_in = icontains(tr, "Input Presets:");
        if (!is_out && !is_in) continue;
        size_t colon = tr.find(':');
        if (colon == std::string_view::npos) continue;
        std::string_view rest = trim_sv(tr.substr(colon + 1));
        while (!rest.empty()) {
            size_t comma = rest.find(',');
            std::string_view item = trim_sv(comma == std::string_view::npos ? rest : rest.substr(0, comma));
            if (!item.empty()) {
                if (is_out) out_presets.insert(std::string(item));
                else in_presets.insert(std::string(item));
            }
            if (comma == std::string_view::npos) break;
            rest.remove_prefix(comma + 1);
        }
    }
}

inline Json dsp_status(bool ok = true, const std::string& error = {}) {
    const std::string home = get_home();
    const bool ee_installed = which_exists("easyeffects");
    const bool ee_running = ee_installed && is_process_running("easyeffects");

    std::set<std::string> out_set;
    std::set<std::string> in_set;
    scan_preset_dir(fs::path(home) / ".config" / "easyeffects" / "output", out_set);
    scan_preset_dir(fs::path(home) / ".config" / "easyeffects" / "input", in_set);
    scan_preset_dir(fs::path(home) / ".local" / "share" / "easyeffects" / "output", out_set);
    scan_preset_dir(fs::path(home) / ".local" / "share" / "easyeffects" / "input", in_set);
    if (ee_running) {
        parse_ee_cli_presets(out_set, in_set);
    }

    SourceScan sc = scan_pipewire_sources();
    DspCache cache = load_dsp_cache();

    bool pw_rnnoise_active = !sc.default_source.empty() &&
        (icontains(sc.default_source, "rnnoise") ||
         icontains(sc.default_source, "noise_suppress") ||
         icontains(sc.default_source, "deepfilter"));
    bool ee_rnnoise_active = ee_running &&
        (!sc.ee_source.empty() && sc.default_source == sc.ee_source) &&
        (cache.rnnoise_active || icontains(cache.active_input_preset, "rnnoise") || icontains(cache.active_input_preset, "mic"));

    bool rnnoise_active = pw_rnnoise_active || ee_rnnoise_active;
    std::string backend = "none";
    if (!sc.pw_rnnoise_source.empty()) backend = "pipewire";
    else if (ee_installed) backend = "easyeffects";

    Json out_arr = Json::array();
    for (const auto& p : out_set) out_arr.push_back(p);
    Json in_arr = Json::array();
    for (const auto& p : in_set) in_arr.push_back(p);

    return Json::object({
        {"ok", ok},
        {"installed", ee_installed},
        {"running", ee_running},
        {"rnnoiseActive", rnnoise_active},
        {"rnnoiseAvailable", ee_installed || !sc.pw_rnnoise_source.empty()},
        {"rnnoiseBackend", backend},
        {"defaultSource", sc.default_source},
        {"activeOutputPreset", cache.active_output_preset},
        {"activeInputPreset", cache.active_input_preset},
        {"outputPresets", std::move(out_arr)},
        {"inputPresets", std::move(in_arr)},
        {"installHint", "sudo pacman -S easyeffects lsp-plugins"},
        {"error", error}
    });
}

inline bool ensure_ee_running() {
    if (is_process_running("easyeffects")) return true;
    spawn_detached({"easyeffects", "--gapplication-service"});
    auto deadline = SteadyClock::now() + std::chrono::milliseconds(1500);
    while (SteadyClock::now() < deadline) {
        if (is_process_running("easyeffects")) {
            ::poll(nullptr, 0, 150);
            return true;
        }
        ::poll(nullptr, 0, 50);
    }
    return is_process_running("easyeffects");
}

inline Json dsp_apply_preset(std::string_view preset_name) {
    if (preset_name.empty()) {
        return dsp_status(false, "Preset name is empty");
    }
    if (!which_exists("easyeffects")) {
        return dsp_status(false, "EasyEffects not installed (sudo pacman -S easyeffects lsp-plugins)");
    }

    ensure_ee_running();
    auto r = run_cmd({"easyeffects", "-l", std::string(preset_name)}, 4000, 1024);
    if (r.code != 0) {
        std::string err = std::string(trim_sv(r.err.empty() ? std::string_view("Failed to load preset") : std::string_view(r.err)));
        if (err.size() > 140) err.resize(140);
        return dsp_status(false, err);
    }

    const std::string home = get_home();
    std::set<std::string> in_set;
    scan_preset_dir(fs::path(home) / ".config" / "easyeffects" / "input", in_set);
    scan_preset_dir(fs::path(home) / ".local" / "share" / "easyeffects" / "input", in_set);

    DspCache cache = load_dsp_cache();
    std::string pname(preset_name);
    if (in_set.count(pname) > 0) {
        cache.active_input_preset = pname;
        if (icontains(pname, "rnnoise")) cache.rnnoise_active = true;
    } else {
        cache.active_output_preset = pname;
    }
    save_dsp_cache(cache);
    return dsp_status(true);
}

inline Json dsp_set_rnnoise(bool enable) {
    SourceScan sc = scan_pipewire_sources();
    DspCache cache = load_dsp_cache();

    // Path 1: Native PipeWire RNNoise filter-chain source exists
    if (!sc.pw_rnnoise_source.empty() && which_exists("pactl")) {
        if (enable) {
            if (!sc.default_source.empty() &&
                sc.default_source != sc.pw_rnnoise_source &&
                !icontains(sc.default_source, "easyeffects_source")) {
                cache.saved_raw_source = sc.default_source;
            }
            auto r = run_cmd({"pactl", "set-default-source", sc.pw_rnnoise_source}, 3000, 256);
            cache.rnnoise_active = (r.code == 0);
            save_dsp_cache(cache);
            if (r.code != 0) return dsp_status(false, "Failed to switch PipeWire source to RNNoise");
            return dsp_status(true);
        } else {
            std::string target = !cache.saved_raw_source.empty() ? cache.saved_raw_source : sc.first_hw_source;
            if (!target.empty()) {
                run_cmd({"pactl", "set-default-source", target}, 3000, 256);
            }
            cache.rnnoise_active = false;
            save_dsp_cache(cache);
            return dsp_status(true);
        }
    }

    // Path 2: EasyEffects RNNoise input preset
    if (!which_exists("easyeffects")) {
        return dsp_status(false, "EasyEffects not installed (sudo pacman -S easyeffects lsp-plugins)");
    }

    const std::string home = get_home();
    fs::path in_dir = fs::path(home) / ".config" / "easyeffects" / "input";
    std::set<std::string> in_set;
    scan_preset_dir(in_dir, in_set);

    if (enable) {
        // Find an existing RNNoise input preset or create a clean default one
        std::string target_preset;
        for (const auto& p : in_set) {
            if (icontains(p, "rnnoise")) {
                target_preset = p;
                break;
            }
        }
        if (target_preset.empty()) {
            target_preset = "DevX-RNNoise";
            static constexpr std::string_view kDefaultRnnoisePreset =
                "{\n"
                "  \"input\": {\n"
                "    \"blocklist\": [],\n"
                "    \"plugins_order\": [\"rnnoise#0\"],\n"
                "    \"rnnoise#0\": {\n"
                "      \"bypass\": false,\n"
                "      \"enable-vad\": false,\n"
                "      \"input-gain\": 0.0,\n"
                "      \"model-path\": \"\",\n"
                "      \"output-gain\": 0.0,\n"
                "      \"release\": 20.0,\n"
                "      \"use-standard-model\": true,\n"
                "      \"vad-thres\": 50.0,\n"
                "      \"wet\": 0.0\n"
                "    }\n"
                "  }\n"
                "}\n";
            atomic_write_file(in_dir / (target_preset + ".json"), kDefaultRnnoisePreset);
        }

        ensure_ee_running();
        auto lr = run_cmd({"easyeffects", "-l", target_preset}, 4000, 1024);
        if (lr.code != 0) {
            return dsp_status(false, "EasyEffects failed to load RNNoise preset");
        }

        // Wait briefly for easyeffects_source to appear in PipeWire if just launched
        SourceScan sc2 = scan_pipewire_sources();
        if (sc2.ee_source.empty()) {
            ::poll(nullptr, 0, 250);
            sc2 = scan_pipewire_sources();
        }
        if (!sc.default_source.empty() && !icontains(sc.default_source, "easyeffects_source")) {
            cache.saved_raw_source = sc.default_source;
        }
        if (!sc2.ee_source.empty() && which_exists("pactl")) {
            run_cmd({"pactl", "set-default-source", sc2.ee_source}, 3000, 256);
        }
        cache.rnnoise_active = true;
        cache.active_input_preset = target_preset;
        save_dsp_cache(cache);
        return dsp_status(true);
    } else {
        std::string target = !cache.saved_raw_source.empty() ? cache.saved_raw_source : sc.first_hw_source;
        if (!target.empty() && which_exists("pactl")) {
            run_cmd({"pactl", "set-default-source", target}, 3000, 256);
        }
        cache.rnnoise_active = false;
        save_dsp_cache(cache);
        return dsp_status(true);
    }
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    std::string_view cmd = (argc > 1) ? std::string_view(argv[1]) : std::string_view("cards");

    if (cmd == "cards") {
        std::cout << json_dump_compact(list_cards()) << '\n';
        return 0;
    }
    if (cmd == "set-profile" && argc >= 4) {
        auto r = run_cmd({"pactl", "set-card-profile", argv[2], argv[3]}, 5000, 512);
        Json res = list_cards();
        if (r.code != 0) {
            std::string err = std::string(trim_sv(r.err));
            if (err.size() > 140) err.resize(140);
            res["ok"] = false;
            res["error"] = err.empty() ? std::string("Failed to set profile") : std::move(err);
        }
        std::cout << json_dump_compact(res) << '\n';
        return 0;
    }
    if (cmd == "set-default" && argc >= 3) {
        auto r = run_cmd({"wpctl", "set-default", argv[2]}, 4000, 256);
        std::string err = (r.code != 0) ? std::string(trim_sv(r.err)) : std::string{};
        if (err.size() > 140) err.resize(140);
        std::cout << json_dump_compact(Json::object({{"ok", r.code == 0}, {"error", std::move(err)}})) << '\n';
        return 0;
    }
    if (cmd == "--dsp-status" || cmd == "dsp-status") {
        std::cout << json_dump_compact(dsp_status(true)) << '\n';
        return 0;
    }
    if ((cmd == "--dsp-preset" || cmd == "dsp-preset") && argc >= 3) {
        std::cout << json_dump_compact(dsp_apply_preset(argv[2])) << '\n';
        return 0;
    }
    if ((cmd == "--dsp-rnnoise" || cmd == "dsp-rnnoise") && argc >= 3) {
        std::string_view mode(argv[2]);
        bool enable = (mode == "on" || mode == "1" || mode == "true");
        std::cout << json_dump_compact(dsp_set_rnnoise(enable)) << '\n';
        return 0;
    }

    std::cout << json_dump_compact(Json::object({
        {"ok", false},
        {"error", "Unknown command: " + std::string(cmd)},
        {"cards", Json::array()}
    })) << '\n';
    return 0;
}
