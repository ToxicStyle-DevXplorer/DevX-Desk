// DevX AgentDrawer native C++20 helper
// Compile: g++ -O3 -march=native -flto -std=c++20 -pthread -Wall -Wextra -s agent_helper.cpp -o agent_helper

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <algorithm>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <future>
#include <iostream>
#include <map>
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

inline std::optional<Json> parse_json_obj(std::string_view s) {
    try {
        Json j = Json::parse(s.empty() ? "{}" : s);
        if (!j.is_object()) return std::nullopt;
        return j;
    } catch (...) {
        return std::nullopt;
    }
}

inline std::string json_get_str(const Json& j, const char* key) {
    auto it = j.find(key);
    if (it == j.end() || it->is_null()) return {};
    if (it->is_string()) return it->get<std::string>();
    return it->dump();
}

inline bool json_has(const Json& j, const char* key) {
    return j.contains(key);
}

inline std::string json_dump_compact(const Json& j) {
    return j.dump();
}

inline std::string json_dump_pretty(const Json& j) {
    return j.dump(2);
}

#else

struct Json {
    enum class Type { Null, Bool, String, Object } type = Type::Null;
    bool bval = false;
    std::string sval;
    std::vector<std::pair<std::string, Json>> oval;

    Json() = default;
    Json(bool b) : type(Type::Bool), bval(b) {}
    Json(std::string s) : type(Type::String), sval(std::move(s)) {}
    Json(const char* s) : type(Type::String), sval(s ? s : "") {}

    static Json object(std::initializer_list<std::pair<std::string, Json>> init = {}) {
        Json j;
        j.type = Type::Object;
        j.oval.assign(init.begin(), init.end());
        return j;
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

    void dump_to(std::string& out, int indent, int depth) const {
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
            case Type::Object: {
                out.push_back('{');
                for (size_t i = 0; i < oval.size(); ++i) {
                    if (i > 0) out.push_back(',');
                    if (indent > 0) {
                        out.push_back('\n');
                        out.append(static_cast<size_t>((depth + 1) * indent), ' ');
                    }
                    append_escaped(out, oval[i].first);
                    out += (indent > 0 ? ": " : ":");
                    oval[i].second.dump_to(out, indent, depth + 1);
                }
                if (indent > 0 && !oval.empty()) {
                    out.push_back('\n');
                    out.append(static_cast<size_t>(depth * indent), ' ');
                }
                out.push_back('}');
                break;
            }
        }
    }

    std::string dump(int indent = -1) const {
        std::string out;
        out.reserve(256);
        dump_to(out, indent, 0);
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
        if (s.substr(i, 4) == "true") { i += 4; return Json(true); }
        if (s.substr(i, 5) == "false") { i += 5; return Json(false); }
        if (s.substr(i, 4) == "null") { i += 4; return Json(); }
        if (c == '[') {
            // Skip arrays cleanly
            ++i;
            int depth = 1;
            while (i < s.size() && depth > 0) {
                if (s[i] == '"') { if (!parse_string()) return std::nullopt; continue; }
                if (s[i] == '[') ++depth;
                else if (s[i] == ']') --depth;
                ++i;
            }
            return Json();
        }
        // Numbers
        size_t start = i;
        if (s[i] == '-') ++i;
        while (i < s.size() && ((s[i] >= '0' && s[i] <= '9') || s[i] == '.' || s[i] == 'e' || s[i] == 'E' || s[i] == '+' || s[i] == '-')) ++i;
        if (i > start) return Json(std::string(s.substr(start, i - start)));
        return std::nullopt;
    }

    std::optional<Json> parse_object() {
        skip_ws();
        if (i >= s.size() || s[i] != '{') return std::nullopt;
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
            obj[*key] = std::move(*val);
            skip_ws();
            if (i < s.size() && s[i] == ',') { ++i; continue; }
            if (i < s.size() && s[i] == '}') { ++i; return obj; }
            return std::nullopt;
        }
        return std::nullopt;
    }
};

inline std::optional<Json> parse_json_obj(std::string_view s) {
    JsonParser p{s.empty() ? std::string_view("{}") : s, 0};
    auto res = p.parse_object();
    if (!res) return std::nullopt;
    p.skip_ws();
    if (p.i != p.s.size()) return std::nullopt;
    return res;
}

inline std::string json_get_str(const Json& j, const char* key) {
    const Json* p = j.find_ptr(key);
    if (!p || p->type == Json::Type::Null) return {};
    if (p->type == Json::Type::String) return p->sval;
    if (p->type == Json::Type::Bool) return p->bval ? "true" : "false";
    return p->dump();
}

inline bool json_has(const Json& j, const char* key) {
    return j.find_ptr(key) != nullptr;
}

inline std::string json_dump_compact(const Json& j) {
    return j.dump(-1);
}

inline std::string json_dump_pretty(const Json& j) {
    return j.dump(2);
}
#endif

// ---------------------------------------------------------------------------
// String & Path helpers (string_view, zero regex)
// ---------------------------------------------------------------------------
inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\n' || sv.front() == '\r'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\n' || sv.back() == '\r'))
        sv.remove_suffix(1);
    return sv;
}

inline std::string trim_str(std::string_view sv) {
    return std::string(trim_sv(sv));
}

inline std::string get_home() {
    const char* h = std::getenv("HOME");
    return h ? std::string(h) : std::string("/");
}

inline std::string expand_user(std::string_view raw) {
    std::string_view sv = trim_sv(raw);
    if (sv.empty()) {
        std::error_code ec;
        auto cwd = fs::current_path(ec);
        return ec ? get_home() : cwd.string();
    }
    if (sv == "~") return get_home();
    if (sv.size() >= 2 && sv[0] == '~' && sv[1] == '/') {
        return get_home() + std::string(sv.substr(1));
    }
    return std::string(sv);
}

inline fs::path cfg_path() {
    return fs::path(get_home()) / ".config" / "quickshell" / "devx-agent.json";
}

// Fast single-pass POSIX shlex split (no std::regex)
struct ShlexResult {
    bool ok = true;
    std::vector<std::string> argv;
    std::string error;
};

inline ShlexResult shlex_split(std::string_view s) {
    ShlexResult res;
    std::string cur;
    bool in_token = false;
    enum class State { Normal, Single, Double } st = State::Normal;

    for (size_t i = 0; i < s.size(); ++i) {
        char c = s[i];
        if (st == State::Normal) {
            if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
                if (in_token) {
                    res.argv.push_back(std::move(cur));
                    cur.clear();
                    in_token = false;
                }
            } else if (c == '\'') {
                st = State::Single;
                in_token = true;
            } else if (c == '"') {
                st = State::Double;
                in_token = true;
            } else if (c == '\\') {
                in_token = true;
                if (i + 1 < s.size()) cur.push_back(s[++i]);
                else {
                    res.ok = false;
                    res.error = "Trailing backslash";
                    return res;
                }
            } else {
                cur.push_back(c);
                in_token = true;
            }
        } else if (st == State::Single) {
            if (c == '\'') st = State::Normal;
            else cur.push_back(c);
        } else { // Double
            if (c == '"') {
                st = State::Normal;
            } else if (c == '\\' && i + 1 < s.size()) {
                char nxt = s[i + 1];
                if (nxt == '"' || nxt == '\\' || nxt == '$' || nxt == '`') {
                    cur.push_back(nxt);
                    ++i;
                } else {
                    cur.push_back(c);
                }
            } else {
                cur.push_back(c);
            }
        }
    }
    if (st != State::Normal) {
        res.ok = false;
        res.error = "No closing quotation";
        return res;
    }
    if (in_token) res.argv.push_back(std::move(cur));
    return res;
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
// Process execution: pipe2(O_CLOEXEC), setpgid, poll + steady_clock, kill(-pid)
// ---------------------------------------------------------------------------
struct CmdResult {
    int code = 0;
    std::string out;
    std::string err;
    bool truncated = false;
};

struct RunOptions {
    int timeout_ms = 25000;
    std::string_view cwd;
    std::string_view input_text;
    bool set_lc_all_c = false;
    int max_stdout_lines = 0;   // >0: stop reading after N lines and close pipe
    bool stream_stdout = false; // true: write stdout chunks directly to fd 1 + fflush
};

inline void set_nonblock(int fd) {
    int flags = ::fcntl(fd, F_GETFL, 0);
    if (flags >= 0) ::fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

inline CmdResult run_cmd(const std::vector<std::string>& argv, const RunOptions& opt = {}) {
    CmdResult res;
    if (argv.empty()) {
        res.code = 127;
        res.err = "Empty command";
        return res;
    }

    int in_pipe[2] = {-1, -1};
    int out_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};

    auto close_pair = [](int p[2]) {
        if (p[0] >= 0) { ::close(p[0]); p[0] = -1; }
        if (p[1] >= 0) { ::close(p[1]); p[1] = -1; }
    };

    if (::pipe2(out_pipe, O_CLOEXEC) != 0 || ::pipe2(err_pipe, O_CLOEXEC) != 0) {
        close_pair(out_pipe);
        close_pair(err_pipe);
        res.code = 127;
        res.err = "pipe2 failed";
        return res;
    }
    if (!opt.input_text.empty()) {
        if (::pipe2(in_pipe, O_CLOEXEC) != 0) {
            close_pair(out_pipe);
            close_pair(err_pipe);
            res.code = 127;
            res.err = "pipe2(stdin) failed";
            return res;
        }
    }

    std::vector<char*> cargv;
    cargv.reserve(argv.size() + 1);
    for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) {
        close_pair(in_pipe);
        close_pair(out_pipe);
        close_pair(err_pipe);
        res.code = 127;
        res.err = "fork failed";
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        if (!opt.cwd.empty()) {
            std::string c(opt.cwd);
            if (::chdir(c.c_str()) != 0) _exit(127);
        }
        if (opt.set_lc_all_c) {
            ::setenv("LC_ALL", "C", 1);
        }
        if (in_pipe[0] >= 0) {
            ::dup2(in_pipe[0], STDIN_FILENO);
        } else {
            int devnull = ::open("/dev/null", O_RDONLY);
            if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::close(devnull); }
        }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(err_pipe[1], STDERR_FILENO);

        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }

    // Parent
    ::setpgid(pid, pid);
    if (in_pipe[0] >= 0) { ::close(in_pipe[0]); in_pipe[0] = -1; }
    ::close(out_pipe[1]); out_pipe[1] = -1;
    ::close(err_pipe[1]); err_pipe[1] = -1;

    if (in_pipe[1] >= 0) set_nonblock(in_pipe[1]);
    set_nonblock(out_pipe[0]);
    set_nonblock(err_pipe[0]);

    if (!opt.stream_stdout) res.out.reserve(8192);
    res.err.reserve(1024);

    size_t in_written = 0;
    int out_lines = 0;
    bool timed_out = false;
    bool killed_for_limit = false;
    const auto deadline = SteadyClock::now() + std::chrono::milliseconds(opt.timeout_ms);
    char buf[16384];

    while (in_pipe[1] >= 0 || out_pipe[0] >= 0 || err_pipe[0] >= 0) {
        auto now = SteadyClock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) {
            timed_out = true;
            break;
        }

        struct pollfd pfds[3];
        int nfds = 0;
        int idx_in = -1, idx_out = -1, idx_err = -1;
        if (in_pipe[1] >= 0) {
            idx_in = nfds;
            pfds[nfds++] = {in_pipe[1], POLLOUT, 0};
        }
        if (out_pipe[0] >= 0) {
            idx_out = nfds;
            pfds[nfds++] = {out_pipe[0], POLLIN, 0};
        }
        if (err_pipe[0] >= 0) {
            idx_err = nfds;
            pfds[nfds++] = {err_pipe[0], POLLIN, 0};
        }

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            break;
        }

        if (idx_in >= 0 && (pfds[idx_in].revents & (POLLOUT | POLLERR | POLLHUP))) {
            if (pfds[idx_in].revents & (POLLERR | POLLHUP)) {
                ::close(in_pipe[1]);
                in_pipe[1] = -1;
            } else {
                ssize_t w = ::write(in_pipe[1], opt.input_text.data() + in_written, opt.input_text.size() - in_written);
                if (w > 0) {
                    in_written += static_cast<size_t>(w);
                    if (in_written >= opt.input_text.size()) {
                        ::close(in_pipe[1]);
                        in_pipe[1] = -1;
                    }
                } else if (w < 0 && errno != EAGAIN && errno != EWOULDBLOCK) {
                    ::close(in_pipe[1]);
                    in_pipe[1] = -1;
                }
            }
        }

        if (idx_out >= 0 && (pfds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
                if (n > 0) {
                    if (opt.stream_stdout) {
                        std::fwrite(buf, 1, static_cast<size_t>(n), stdout);
                        std::fflush(stdout);
                    } else if (opt.max_stdout_lines > 0) {
                        for (ssize_t k = 0; k < n; ++k) {
                            res.out.push_back(buf[k]);
                            if (buf[k] == '\n') {
                                ++out_lines;
                                if (out_lines >= opt.max_stdout_lines) {
                                    res.truncated = true;
                                    killed_for_limit = true;
                                    ::close(out_pipe[0]);
                                    out_pipe[0] = -1;
                                    if (err_pipe[0] >= 0) { ::close(err_pipe[0]); err_pipe[0] = -1; }
                                    if (in_pipe[1] >= 0) { ::close(in_pipe[1]); in_pipe[1] = -1; }
                                    ::kill(-pid, SIGTERM);
                                    break;
                                }
                            }
                        }
                        if (killed_for_limit) break;
                    } else {
                        res.out.append(buf, static_cast<size_t>(n));
                    }
                } else if (n == 0) {
                    ::close(out_pipe[0]);
                    out_pipe[0] = -1;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(out_pipe[0]);
                    out_pipe[0] = -1;
                    break;
                }
            }
        }

        if (idx_err >= 0 && err_pipe[0] >= 0 && (pfds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(err_pipe[0], buf, sizeof(buf));
                if (n > 0) {
                    res.err.append(buf, static_cast<size_t>(n));
                } else if (n == 0) {
                    ::close(err_pipe[0]);
                    err_pipe[0] = -1;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(err_pipe[0]);
                    err_pipe[0] = -1;
                    break;
                }
            }
        }
    }

    if (in_pipe[1] >= 0) ::close(in_pipe[1]);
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
    if (killed_for_limit) {
        res.code = 0;
    } else if (WIFEXITED(st)) {
        res.code = WEXITSTATUS(st);
    } else if (WIFSIGNALED(st)) {
        res.code = 128 + WTERMSIG(st);
    } else {
        res.code = 1;
    }
    return res;
}

// ---------------------------------------------------------------------------
// Config load / atomic save
// ---------------------------------------------------------------------------
inline Json load_cfg() {
    const char* env_cmd = std::getenv("DEVX_AGENT_CMD");
    std::error_code ec;
    auto cwd = fs::current_path(ec);
    Json cfg = Json::object({
        {"cliCommand", env_cmd ? trim_str(env_cmd) : std::string{}},
        {"repoPath", ec ? get_home() : cwd.string()},
    });

    fs::path p = cfg_path();
    if (fs::is_regular_file(p, ec) && !ec) {
        std::ifstream f(p, std::ios::in | std::ios::binary);
        if (f) {
            std::string content((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
            if (auto disk = parse_json_obj(trim_sv(content))) {
                std::string cli = json_get_str(*disk, "cliCommand");
                std::string repo = json_get_str(*disk, "repoPath");
                if (!cli.empty()) cfg["cliCommand"] = std::move(cli);
                if (!repo.empty()) cfg["repoPath"] = std::move(repo);
            }
        }
    }
    return cfg;
}

inline Json save_cfg_stdin() {
    std::string line;
    std::getline(std::cin, line);
    auto parsed = parse_json_obj(trim_sv(line));
    if (!parsed) {
        return Json::object({{"ok", false}, {"error", "Invalid config"}});
    }

    Json cfg = load_cfg();
    if (json_has(*parsed, "cliCommand")) cfg["cliCommand"] = trim_str(json_get_str(*parsed, "cliCommand"));
    if (json_has(*parsed, "repoPath")) cfg["repoPath"] = trim_str(json_get_str(*parsed, "repoPath"));

    std::error_code ec;
    fs::path target = cfg_path();
    fs::create_directories(target.parent_path(), ec);
    if (ec) {
        return Json::object({{"ok", false}, {"error", ec.message()}});
    }

    fs::path tmp = target;
    tmp += ".tmp";
    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) {
        return Json::object({{"ok", false}, {"error", std::strerror(errno)}});
    }
    std::string payload = json_dump_pretty(cfg);
    size_t off = 0;
    while (off < payload.size()) {
        ssize_t w = ::write(fd, payload.data() + off, payload.size() - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            int e = errno;
            ::close(fd);
            fs::remove(tmp, ec);
            return Json::object({{"ok", false}, {"error", std::strerror(e)}});
        }
        off += static_cast<size_t>(w);
    }
    ::fsync(fd);
    ::close(fd);

    fs::rename(tmp, target, ec);
    if (ec) {
        std::error_code ec2;
        fs::remove(tmp, ec2);
        return Json::object({{"ok", false}, {"error", ec.message()}});
    }
    return Json::object({{"ok", true}, {"config", std::move(cfg)}});
}

// ---------------------------------------------------------------------------
// git-info (parallel std::async, --no-optional-locks, --no-diff, 120L pipe cap)
// ---------------------------------------------------------------------------
inline Json git_info(std::string_view repo_arg, bool include_diff) {
    std::string path = expand_user(repo_arg);
    std::error_code ec;
    if (!fs::is_directory(path, ec) || ec) {
        return Json::object({
            {"ok", false}, {"isRepo", false}, {"branch", ""},
            {"status", "Directory not found"}, {"stat", ""}, {"diff", ""}
        });
    }

    RunOptions ro;
    ro.timeout_ms = 4000;
    ro.set_lc_all_c = true;
    auto br = run_cmd({"git", "--no-optional-locks", "-C", path, "rev-parse", "--abbrev-ref", "HEAD"}, ro);
    if (br.code != 0) {
        return Json::object({
            {"ok", true}, {"isRepo", false}, {"branch", ""},
            {"status", "Not a git repository"}, {"stat", ""}, {"diff", ""}
        });
    }

    auto f_status = std::async(std::launch::async, [&path]() {
        RunOptions o;
        o.timeout_ms = 4000;
        o.set_lc_all_c = true;
        return run_cmd({"git", "--no-optional-locks", "-C", path, "status", "-sb"}, o);
    });
    auto f_stat = std::async(std::launch::async, [&path]() {
        RunOptions o;
        o.timeout_ms = 4000;
        o.set_lc_all_c = true;
        return run_cmd({"git", "--no-optional-locks", "-C", path, "diff", "--no-ext-diff", "--stat"}, o);
    });

    std::future<CmdResult> f_diff;
    if (include_diff) {
        f_diff = std::async(std::launch::async, [&path]() {
            RunOptions o;
            o.timeout_ms = 5000;
            o.set_lc_all_c = true;
            o.max_stdout_lines = 120;
            return run_cmd({"git", "--no-optional-locks", "-C", path, "diff", "--no-ext-diff", "--no-color"}, o);
        });
    }

    CmdResult st_res = f_status.get();
    CmdResult stat_res = f_stat.get();
    std::string diff_str;
    if (include_diff) {
        CmdResult diff_res = f_diff.get();
        diff_str = trim_str(diff_res.out);
        if (diff_res.truncated) {
            diff_str += "\n… (truncated after 120 lines)";
        }
    }

    return Json::object({
        {"ok", true},
        {"isRepo", true},
        {"branch", trim_str(br.out)},
        {"status", trim_str(st_res.out)},
        {"stat", trim_str(stat_res.out)},
        {"diff", std::move(diff_str)}
    });
}

// ---------------------------------------------------------------------------
// run-preset (parallel sys_health, 20-entry cap on disk_top)
// ---------------------------------------------------------------------------
inline Json run_preset(std::string_view preset_id, std::string_view repo_arg) {
    std::string path = expand_user(repo_arg);
    if (preset_id == "git_summary") {
        RunOptions o;
        o.timeout_ms = 5000;
        o.set_lc_all_c = true;
        auto r = run_cmd({"git", "--no-optional-locks", "-C", path, "log", "-n", "8", "--oneline", "--decorate"}, o);
        std::string txt = trim_str(!r.out.empty() ? r.out : r.err);
        return Json::object({{"ok", true}, {"title", "Git Log (8)"}, {"output", txt.empty() ? "No commits" : txt}});
    }
    if (preset_id == "sys_health") {
        std::string home = get_home();
        auto f_up = std::async(std::launch::async, []() {
            RunOptions o; o.timeout_ms = 3000; o.set_lc_all_c = true;
            return run_cmd({"uptime"}, o);
        });
        auto f_mem = std::async(std::launch::async, []() {
            RunOptions o; o.timeout_ms = 3000; o.set_lc_all_c = true;
            return run_cmd({"free", "-h"}, o);
        });
        auto f_df = std::async(std::launch::async, [&home]() {
            RunOptions o; o.timeout_ms = 3000; o.set_lc_all_c = true;
            return run_cmd({"df", "-h", "/", home}, o);
        });
        std::string out;
        out.reserve(1024);
        out += trim_sv(f_up.get().out);
        out += "\n\n";
        out += trim_sv(f_mem.get().out);
        out += "\n\n";
        out += trim_sv(f_df.get().out);
        return Json::object({{"ok", true}, {"title", "System Health"}, {"output", std::move(out)}});
    }
    if (preset_id == "recent_errors") {
        RunOptions o; o.timeout_ms = 5000;
        auto r = run_cmd({"journalctl", "-p", "err", "-n", "20", "--no-pager"}, o);
        std::string txt = trim_str(!r.out.empty() ? r.out : r.err);
        return Json::object({{"ok", true}, {"title", "Recent Errors"}, {"output", txt.empty() ? "No recent errors" : txt}});
    }
    if (preset_id == "disk_top") {
        std::vector<std::string> cmd = {"du", "-sh"};
        std::error_code ec;
        int count = 0;
        for (const auto& entry : fs::directory_iterator(path, ec)) {
            if (ec) break;
            cmd.push_back(entry.path().string());
            if (++count >= 20) break;
        }
        if (count == 0) {
            return Json::object({{"ok", true}, {"title", "Top Sizes"}, {"output", "Empty"}});
        }
        RunOptions o; o.timeout_ms = 8000; o.set_lc_all_c = true;
        auto r = run_cmd(cmd, o);
        std::string txt = trim_str(!r.out.empty() ? r.out : r.err);
        return Json::object({{"ok", true}, {"title", "Top Sizes"}, {"output", txt.empty() ? "Empty" : txt}});
    }
    return Json::object({{"ok", false}, {"title", std::string(preset_id)}, {"output", "Unknown preset"}});
}

// ---------------------------------------------------------------------------
// run-prompt-stdin (with optional --stream mode)
// ---------------------------------------------------------------------------
inline int run_prompt_stdin(bool stream_mode) {
    std::string line;
    std::getline(std::cin, line);
    auto data = parse_json_obj(trim_sv(line));
    if (!data) {
        if (stream_mode) {
            std::fputs("Invalid prompt payload\n", stdout);
            std::fflush(stdout);
            return 1;
        }
        std::cout << json_dump_compact(Json::object({{"ok", false}, {"output", "Invalid prompt payload"}})) << '\n';
        return 0;
    }

    std::string prompt = trim_str(json_get_str(*data, "prompt"));
    std::string cli_cmd = trim_str(json_get_str(*data, "cliCommand"));
    if (cli_cmd.empty()) {
        const char* env_cmd = std::getenv("DEVX_AGENT_CMD");
        if (env_cmd) cli_cmd = trim_str(env_cmd);
    }
    std::string repo_path = expand_user(json_get_str(*data, "repoPath"));

    auto emit_err = [&](std::string_view msg) -> int {
        if (stream_mode) {
            std::fwrite(msg.data(), 1, msg.size(), stdout);
            std::fputc('\n', stdout);
            std::fflush(stdout);
            return 1;
        }
        std::cout << json_dump_compact(Json::object({{"ok", false}, {"output", std::string(msg)}})) << '\n';
        return 0;
    };

    if (prompt.empty()) return emit_err("Empty prompt");
    if (cli_cmd.empty()) {
        return emit_err(
            "No CLI/AI command configured.\n"
            "Click [CFG] above or set DEVX_AGENT_CMD, e.g.:\n"
            "  ollama run llama3.2\n"
            "  aichat\n"
            "  llm {prompt}"
        );
    }

    auto sh = shlex_split(cli_cmd);
    if (!sh.ok) return emit_err("Bad command syntax: " + sh.error);
    if (sh.argv.empty() || !which_exists(sh.argv[0])) {
        return emit_err("Executable not found: " + (sh.argv.empty() ? std::string{} : sh.argv[0]));
    }

    bool use_stdin = true;
    const std::string_view placeholder = "{prompt}";
    for (auto& tok : sh.argv) {
        size_t pos = 0;
        while ((pos = tok.find(placeholder, pos)) != std::string::npos) {
            tok.replace(pos, placeholder.size(), prompt);
            pos += prompt.size();
            use_stdin = false;
        }
    }

    std::error_code ec;
    RunOptions o;
    o.timeout_ms = 60000;
    if (fs::is_directory(repo_path, ec) && !ec) o.cwd = repo_path;
    std::string stdin_payload;
    if (use_stdin) {
        stdin_payload = prompt;
        stdin_payload.push_back('\n');
        o.input_text = stdin_payload;
    }
    o.stream_stdout = stream_mode;

    CmdResult r = run_cmd(sh.argv, o);
    if (stream_mode) {
        if (!r.err.empty() && r.code != 0) {
            std::string e = trim_str(r.err);
            if (!e.empty()) {
                std::fwrite(e.data(), 1, e.size(), stdout);
                std::fputc('\n', stdout);
                std::fflush(stdout);
            }
        }
        return r.code == 0 ? 0 : 1;
    }

    std::string txt = trim_str(!r.out.empty() ? r.out : r.err);
    if (txt.empty()) txt = "(exit " + std::to_string(r.code) + ", empty output)";
    std::cout << json_dump_compact(Json::object({{"ok", r.code == 0}, {"output", std::move(txt)}})) << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// copy-stdin (detached wl-copy, instant return without blocking)
// ---------------------------------------------------------------------------
inline Json copy_stdin() {
    std::string line;
    std::getline(std::cin, line);
    if (auto data = parse_json_obj(trim_sv(line))) {
        std::string txt = json_get_str(*data, "text");
        if (!txt.empty() && which_exists("wl-copy")) {
            int p[2] = {-1, -1};
            if (::pipe2(p, O_CLOEXEC) == 0) {
                pid_t pid = ::fork();
                if (pid == 0) {
                    ::setsid();
                    ::dup2(p[0], STDIN_FILENO);
                    int devnull = ::open("/dev/null", O_WRONLY);
                    if (devnull >= 0) {
                        ::dup2(devnull, STDOUT_FILENO);
                        ::dup2(devnull, STDERR_FILENO);
                        ::close(devnull);
                    }
                    const char* args[] = {"wl-copy", nullptr};
                    ::execvp("wl-copy", const_cast<char* const*>(args));
                    _exit(127);
                }
                ::close(p[0]);
                if (pid > 0) {
                    size_t off = 0;
                    while (off < txt.size()) {
                        ssize_t w = ::write(p[1], txt.data() + off, txt.size() - off);
                        if (w <= 0) break;
                        off += static_cast<size_t>(w);
                    }
                }
                ::close(p[1]);
            }
        }
    }
    return Json::object({{"ok", true}});
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    std::string_view cmd = (argc > 1) ? std::string_view(argv[1]) : std::string_view("load-config");

    if (cmd == "load-config") {
        std::cout << json_dump_compact(Json::object({{"ok", true}, {"config", load_cfg()}})) << '\n';
        return 0;
    }
    if (cmd == "save-config-stdin") {
        std::cout << json_dump_compact(save_cfg_stdin()) << '\n';
        return 0;
    }
    if (cmd == "git-info") {
        std::string_view repo;
        bool include_diff = true;
        for (int i = 2; i < argc; ++i) {
            std::string_view a(argv[i]);
            if (a == "--no-diff") include_diff = false;
            else if (repo.empty()) repo = a;
        }
        std::cout << json_dump_compact(git_info(repo, include_diff)) << '\n';
        return 0;
    }
    if (cmd == "run-preset" && argc >= 3) {
        std::string_view repo = (argc >= 4) ? std::string_view(argv[3]) : std::string_view{};
        std::cout << json_dump_compact(run_preset(argv[2], repo)) << '\n';
        return 0;
    }
    if (cmd == "run-prompt-stdin") {
        bool stream_mode = false;
        for (int i = 2; i < argc; ++i) {
            if (std::string_view(argv[i]) == "--stream") stream_mode = true;
        }
        return run_prompt_stdin(stream_mode);
    }
    if (cmd == "copy-stdin") {
        std::cout << json_dump_compact(copy_stdin()) << '\n';
        return 0;
    }

    std::cout << json_dump_compact(Json::object({{"ok", false}, {"error", "Unknown command: " + std::string(cmd)}})) << '\n';
    return 0;
}
