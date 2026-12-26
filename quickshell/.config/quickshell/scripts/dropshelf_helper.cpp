#include <nlohmann/json.hpp>

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <charconv>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <poll.h>
#include <random>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr size_t MAX_CLIP_TEXT_BYTES = 1024 * 1024;      // 1 MB
constexpr size_t MAX_CLIP_IMG_BYTES = 16 * 1024 * 1024;  // 16 MB

const std::unordered_set<std::string_view> IMG_EXTS = {
    ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg"
};
const std::unordered_set<std::string_view> ARC_EXTS = {
    ".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".rar"
};
const std::unordered_set<std::string_view> CODE_EXTS = {
    ".qml", ".py", ".lua", ".js", ".ts", ".jsx", ".tsx", ".json", ".jsonc",
    ".md", ".txt", ".sh", ".fish", ".zsh", ".bash", ".css", ".scss", ".html",
    ".xml", ".yaml", ".yml", ".toml", ".ini", ".conf", ".rs", ".go", ".cpp",
    ".cc", ".c", ".h", ".hpp", ".java", ".kt", ".sql"
};

std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && h[0] != '\0') ? std::string(h) : std::string("/tmp");
}

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
}

std::string to_lower_str(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

std::string expand_and_norm(std::string_view raw) {
    std::string s;
    if (!raw.empty() && raw[0] == '~' && (raw.size() == 1 || raw[1] == '/')) {
        s = get_home();
        s.append(raw.substr(1));
    } else {
        s.assign(raw);
    }
    fs::path p(s);
    std::string norm = p.lexically_normal().string();
    while (norm.size() > 1 && norm.back() == '/') norm.pop_back();
    return norm;
}

std::string percent_encode_uri(std::string_view path) {
    static constexpr char HEX[] = "0123456789ABCDEF";
    std::string out;
    out.reserve(7 + path.size() * 3 / 2);
    out.append("file://");
    for (unsigned char c : path) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '/' || c == '-' || c == '_' || c == '.' || c == '~') {
            out.push_back(static_cast<char>(c));
        } else {
            out.push_back('%');
            out.push_back(HEX[(c >> 4) & 0xF]);
            out.push_back(HEX[c & 0xF]);
        }
    }
    return out;
}

int hex_val(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

std::string percent_decode(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (size_t i = 0; i < sv.size(); ++i) {
        if (sv[i] == '%' && i + 2 < sv.size()) {
            int hi = hex_val(sv[i + 1]);
            int lo = hex_val(sv[i + 2]);
            if (hi >= 0 && lo >= 0) {
                out.push_back(static_cast<char>((hi << 4) | lo));
                i += 2;
                continue;
            }
        }
        out.push_back(sv[i]);
    }
    return out;
}

std::string which_path(std::string_view exe) {
    if (exe.empty()) return {};
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return (::access(p.c_str(), X_OK) == 0) ? p : std::string{};
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return {};
    std::string_view paths(path_env);
    std::string cand;
    cand.reserve(256);
    while (!paths.empty()) {
        size_t pos = paths.find(':');
        std::string_view dir = (pos == std::string_view::npos) ? paths : paths.substr(0, pos);
        if (pos == std::string_view::npos) paths = {};
        else paths.remove_prefix(pos + 1);
        if (dir.empty()) dir = ".";
        cand.assign(dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(exe);
        if (::access(cand.c_str(), X_OK) == 0) return cand;
    }
    return {};
}

std::string read_all_stdin(size_t max_bytes = 8 * 1024 * 1024) {
    std::string out;
    out.reserve(4096);
    char buf[16384];
    while (out.size() < max_bytes) {
        std::cin.read(buf, sizeof(buf));
        std::streamsize n = std::cin.gcount();
        if (n <= 0) break;
        size_t take = std::min(static_cast<size_t>(n), max_bytes - out.size());
        out.append(buf, take);
    }
    return out;
}

std::string gen_item_id() {
    static constexpr char HEX[] = "0123456789abcdef";
    static std::mt19937_64 rng([] {
        std::random_device rd;
        return (static_cast<uint64_t>(rd()) << 32) ^ static_cast<uint64_t>(rd()) ^ static_cast<uint64_t>(::getpid());
    }());
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::system_clock::now().time_since_epoch()).count();
    uint32_t r = static_cast<uint32_t>(rng() & 0xFFFFFFu);
    std::string id = std::to_string(ms);
    id.push_back('_');
    for (int i = 5; i >= 0; --i) id.push_back(HEX[(r >> (i * 4)) & 0xF]);
    return id;
}

class FileLock {
    int fd_ = -1;
public:
    explicit FileLock(const fs::path& lock_path) {
        std::error_code ec;
        fs::create_directories(lock_path.parent_path(), ec);
        fd_ = ::open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
        if (fd_ >= 0) ::flock(fd_, LOCK_EX);
    }
    ~FileLock() {
        if (fd_ >= 0) {
            ::flock(fd_, LOCK_UN);
            ::close(fd_);
        }
    }
};

struct CmdResult {
    int code = 127;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, size_t max_bytes = MAX_CLIP_TEXT_BYTES) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2]{-1, -1};
    int err_pipe[2]{-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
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

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    ::fcntl(out_pipe[0], F_SETFL, O_NONBLOCK);
    ::fcntl(err_pipe[0], F_SETFL, O_NONBLOCK);

    char buf[16384];
    int fd_out = out_pipe[0];
    int fd_err = err_pipe[0];
    bool timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);

    while (fd_out >= 0 || fd_err >= 0) {
        auto now = std::chrono::steady_clock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) { timed_out = true; break; }

        struct pollfd pfds[2];
        int nfds = 0;
        if (fd_out >= 0) pfds[nfds++] = {fd_out, POLLIN, 0};
        if (fd_err >= 0) pfds[nfds++] = {fd_err, POLLIN, 0};

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) { timed_out = true; break; }

        for (int i = 0; i < nfds; ++i) {
            if (pfds[i].revents & (POLLIN | POLLHUP | POLLERR)) {
                int fd = pfds[i].fd;
                ssize_t n = ::read(fd, buf, sizeof(buf));
                if (n > 0) {
                    std::string& dst = (fd == fd_out) ? res.out : res.err;
                    if (dst.size() < max_bytes) {
                        size_t take = std::min(static_cast<size_t>(n), max_bytes - dst.size());
                        dst.append(buf, take);
                    }
                    if (fd == fd_out && dst.size() >= max_bytes) {
                        ::close(fd);
                        fd_out = -1;
                    }
                } else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR)) {
                    ::close(fd);
                    if (fd == fd_out) fd_out = -1;
                    else fd_err = -1;
                }
            }
        }
    }

    if (fd_out >= 0) ::close(fd_out);
    if (fd_err >= 0) ::close(fd_err);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        return res;
    }

    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (WIFEXITED(status)) res.code = WEXITSTATUS(status);
    else if (WIFSIGNALED(status)) res.code = 128 + WTERMSIG(status);
    else res.code = 1;
    return res;
}

bool run_wl_copy(const std::vector<std::string>& extra_args, std::string_view data) {
    if (which_path("wl-copy").empty()) return false;
    int in_pipe[2]{-1, -1};
    if (::pipe2(in_pipe, O_CLOEXEC) != 0) return false;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(in_pipe[0]); ::close(in_pipe[1]);
        return false;
    }
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 < 0) _exit(127);
        if (pid2 > 0) _exit(0);
        ::dup2(in_pipe[0], STDIN_FILENO);
        ::close(in_pipe[0]); ::close(in_pipe[1]);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> argv;
        argv.push_back(const_cast<char*>("wl-copy"));
        for (const auto& a : extra_args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp("wl-copy", argv.data());
        _exit(127);
    }

    ::close(in_pipe[0]);
    const char* ptr = data.data();
    size_t rem = data.size();
    while (rem > 0) {
        ssize_t w = ::write(in_pipe[1], ptr, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            break;
        }
        ptr += w;
        rem -= static_cast<size_t>(w);
    }
    ::close(in_pipe[1]);
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return true;
}

bool spawn_detached(const std::vector<std::string>& args) {
    if (args.empty()) return false;
    pid_t pid = ::fork();
    if (pid < 0) return false;
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 < 0) _exit(127);
        if (pid2 > 0) _exit(0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return true;
}

bool atomic_write_bytes(const fs::path& target, std::string_view data, mode_t mode) {
    std::error_code ec;
    fs::create_directories(target.parent_path(), ec);
    std::string tmpl = (target.parent_path() / (".dropshelf_" + std::to_string(::getpid()) + "_XXXXXX")).string();
    std::vector<char> tbuf(tmpl.begin(), tmpl.end());
    tbuf.push_back('\0');
    int fd = ::mkstemp(tbuf.data());
    if (fd < 0) return false;
    ::fchmod(fd, mode);
    const char* ptr = data.data();
    size_t rem = data.size();
    bool ok = true;
    while (rem > 0) {
        ssize_t w = ::write(fd, ptr, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            ok = false;
            break;
        }
        ptr += w;
        rem -= static_cast<size_t>(w);
    }
    if (ok) ::fsync(fd);
    ::close(fd);
    if (!ok) {
        ::unlink(tbuf.data());
        return false;
    }
    if (::rename(tbuf.data(), target.c_str()) != 0) {
        ::unlink(tbuf.data());
        return false;
    }
    return true;
}

void cleanup_orphan_clips(const fs::path& cache_dir, const json& items) {
    std::error_code ec;
    if (!fs::is_directory(cache_dir, ec)) return;
    std::unordered_set<std::string> keep;
    if (items.is_array()) {
        for (const auto& it : items) {
            if (it.is_object() && it.contains("path") && it["path"].is_string()) {
                const auto& ps = it["path"].get_ref<const std::string&>();
                if (!ps.empty()) keep.insert(expand_and_norm(ps));
            }
        }
    }
    for (const auto& entry : fs::directory_iterator(cache_dir, ec)) {
        std::string fname = entry.path().filename().string();
        if (fname.rfind("clip_", 0) == 0 && fname.size() >= 9 &&
            fname.compare(fname.size() - 4, 4, ".png") == 0) {
            std::string np = expand_and_norm(entry.path().string());
            if (keep.find(np) == keep.end()) {
                fs::remove(entry.path(), ec);
            }
        }
    }
}

json make_file_item(std::string_view raw_path) {
    std::string np = expand_and_norm(raw_path);
    fs::path p(np);
    std::error_code ec;
    auto st = fs::status(p, ec);
    bool exists = !ec && fs::exists(st);
    bool is_dir = exists && fs::is_directory(st);
    std::string ext = to_lower_str(p.extension().string());

    std::string kind = "file";
    if (is_dir) kind = "dir";
    else if (IMG_EXTS.count(ext)) kind = "image";
    else if (ARC_EXTS.count(ext)) kind = "archive";
    else if (CODE_EXTS.count(ext)) kind = "code";

    uint64_t size = 0;
    if (exists && !is_dir) {
        std::error_code sec;
        auto fsz = fs::file_size(p, sec);
        if (!sec) size = fsz;
    }

    std::string name = p.filename().string();
    if (name.empty()) name = np;

    return json{
        {"id", gen_item_id()},
        {"kind", kind},
        {"name", name},
        {"path", np},
        {"uri", percent_encode_uri(np)},
        {"size", size},
        {"missing", !exists}
    };
}

json make_text_item(std::string_view text) {
    std::string_view stripped = trim_sv(text);
    bool is_url = (stripped.find('\n') == std::string_view::npos &&
                   stripped.find(' ') == std::string_view::npos &&
                   (stripped.rfind("http://", 0) == 0 || stripped.rfind("https://", 0) == 0));
    size_t nl = stripped.find('\n');
    std::string_view first_line = (nl == std::string_view::npos) ? stripped : stripped.substr(0, nl);
    while (!first_line.empty() && first_line.back() == '\r') first_line.remove_suffix(1);
    if (first_line.size() > 80) first_line = first_line.substr(0, 80);

    return json{
        {"id", gen_item_id()},
        {"kind", is_url ? "url" : "text"},
        {"name", std::string(first_line)},
        {"text", std::string(stripped)},
        {"path", ""},
        {"uri", ""},
        {"size", stripped.size()},
        {"missing", false}
    };
}

void parse_state_json(const json& raw, json& out_items, json& out_ui) {
    out_ui = json{{"expanded", false}};
    out_items = json::array();
    if (raw.is_array()) {
        for (const auto& it : raw) if (it.is_object()) out_items.push_back(it);
    } else if (raw.is_object()) {
        if (raw.contains("items") && raw["items"].is_array()) {
            for (const auto& it : raw["items"]) if (it.is_object()) out_items.push_back(it);
        }
        if (raw.contains("ui") && raw["ui"].is_object()) {
            auto& u = raw["ui"];
            if (u.contains("expanded") && u["expanded"].is_boolean()) {
                out_ui["expanded"] = u["expanded"].get<bool>();
            }
        }
    }
}

void emit(const json& j) {
    std::cout << j.dump() << '\n';
}


volatile sig_atomic_t g_croc_stop = 0;

void handle_croc_sig(int) {
    g_croc_stop = 1;
}

bool ds_which_exists(std::string_view exe) {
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

void write_ndjson(const json& j) {
    std::string s = j.dump();
    s.push_back('\n');
    const char* p = s.data();
    size_t left = s.size();
    while (left > 0) {
        ssize_t w = ::write(STDOUT_FILENO, p, left);
        if (w > 0) { p += w; left -= static_cast<size_t>(w); }
        else if (w < 0 && errno == EINTR) continue;
        else break;
    }
}

std::string read_stdin_line_timeout(int timeout_ms) {
    std::string line;
    line.reserve(1024);
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char ch = 0;
    for (;;) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) break;
        struct pollfd pfd { STDIN_FILENO, POLLIN, 0 };
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) break;
        if (pfd.revents & POLLIN) {
            ssize_t n = ::read(STDIN_FILENO, &ch, 1);
            if (n == 1) {
                if (ch == '\n') break;
                line.push_back(ch);
                if (line.size() > 131072) break;
            } else if (n == 0) {
                break;
            } else if (errno != EINTR) {
                break;
            }
        } else if (pfd.revents & (POLLHUP | POLLERR | POLLNVAL)) {
            break;
        }
    }
    return line;
}

int parse_croc_pct(std::string_view line) {
    size_t pct = line.find('%');
    if (pct == std::string_view::npos || pct == 0) return -1;
    size_t start = pct;
    while (start > 0 && std::isdigit(static_cast<unsigned char>(line[start - 1]))) --start;
    if (start == pct) return -1;
    int v = -1;
    if (std::from_chars(line.data() + start, line.data() + pct, v).ec == std::errc{} && v >= 0 && v <= 100) {
        return v;
    }
    return -1;
}

int run_croc_streaming(
    const std::vector<std::string>& args,
    const std::string& croc_secret_env,
    bool cancel_on_eof,
    bool parse_code_phrase,
    std::string& last_err_out
) {
    g_croc_stop = 0;
    std::signal(SIGTERM, handle_croc_sig);
    std::signal(SIGINT, handle_croc_sig);

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) {
        last_err_out = "pipe2 failed";
        return 1;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        last_err_out = "fork failed";
        return 1;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        int dn = ::open("/dev/null", O_RDONLY);
        if (dn >= 0) {
            ::dup2(dn, STDIN_FILENO);
            if (dn > 2) ::close(dn);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        ::dup2(pipefd[1], STDERR_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);

        if (!croc_secret_env.empty()) {
            ::setenv("CROC_SECRET", croc_secret_env.c_str(), 1);
        }
        ::setenv("NO_COLOR", "1", 1);

        std::vector<char*> cargs;
        cargs.reserve(args.size() + 1);
        for (const auto& s : args) cargs.push_back(const_cast<char*>(s.c_str()));
        cargs.push_back(nullptr);
        ::execvp(cargs[0], cargs.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(pipefd[1]);

    auto set_nb = [](int fd) {
        int fl = ::fcntl(fd, F_GETFL, 0);
        if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
    };
    set_nb(pipefd[0]);
    set_nb(STDIN_FILENO);

    std::string lbuf;
    lbuf.reserve(1024);
    std::array<char, 4096> chunk {};
    bool pipe_open = true;
    bool stdin_open = true;
    bool cancelled = false;
    bool code_sent = false;
    int last_pct = -1;

    auto handle_line = [&](std::string_view raw_ln) {
        std::string_view ln = trim_sv(raw_ln);
        if (ln.empty()) return;
        last_err_out = std::string(ln);

        if (parse_code_phrase && !code_sent) {
            size_t cp = ln.find("Code is:");
            if (cp != std::string_view::npos) {
                std::string code = std::string(trim_sv(ln.substr(cp + 8)));
                if (!code.empty()) {
                    code_sent = true;
                    write_ndjson({{"type", "code"}, {"code", code}});
                    return;
                }
            }
        }
        int pct = parse_croc_pct(ln);
        if (pct >= 0 && pct != last_pct) {
            last_pct = pct;
            write_ndjson({{"type", "progress"}, {"pct", pct}});
        }
    };

    while (!g_croc_stop && pipe_open) {
        struct pollfd fds[2];
        fds[0] = { pipefd[0], POLLIN, 0 };
        fds[1] = { stdin_open ? STDIN_FILENO : -1, POLLIN, 0 };
        int pr = ::poll(fds, 2, 250);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) continue;

        if (fds[0].revents & POLLIN) {
            for (;;) {
                ssize_t n = ::read(pipefd[0], chunk.data(), chunk.size());
                if (n > 0) {
                    for (ssize_t i = 0; i < n; ++i) {
                        char ch = chunk[static_cast<size_t>(i)];
                        if (ch == '\n' || ch == '\r') {
                            if (!lbuf.empty()) { handle_line(lbuf); lbuf.clear(); }
                        } else {
                            lbuf.push_back(ch);
                            if (lbuf.size() > 2048) { handle_line(lbuf); lbuf.clear(); }
                        }
                    }
                } else if (n == 0) {
                    pipe_open = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    pipe_open = false;
                    break;
                }
            }
        } else if (fds[0].revents & (POLLHUP | POLLERR | POLLNVAL)) {
            pipe_open = false;
        }

        if (stdin_open && (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL))) {
            stdin_open = false;
            if (cancel_on_eof) { cancelled = true; g_croc_stop = 1; break; }
        } else if (stdin_open && (fds[1].revents & POLLIN)) {
            ssize_t n = ::read(STDIN_FILENO, chunk.data(), chunk.size());
            if (n == 0) {
                stdin_open = false;
                if (cancel_on_eof) { cancelled = true; g_croc_stop = 1; break; }
            }
        }
    }

    if (!lbuf.empty()) handle_line(lbuf);
    ::close(pipefd[0]);

    int status = 0;
    if (g_croc_stop || cancelled) {
        ::kill(-pid, SIGKILL);
        ::waitpid(pid, &status, 0);
        return -2;
    }
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}

int cmd_croc_send_stdin() {
    if (!ds_which_exists("croc")) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"error", "croc not installed (sudo pacman -S croc)"}});
        return 1;
    }
    std::string raw = read_stdin_line_timeout(5000);
    json payload = json::parse(raw.empty() ? "{}" : raw, nullptr, false);
    if (payload.is_discarded() || !payload.is_object() || !payload.contains("paths") || !payload["paths"].is_array()) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"error", "Invalid paths payload"}});
        return 1;
    }

    std::vector<std::string> cmd = {"croc", "send"};
    std::error_code ec;
    size_t valid_cnt = 0;
    for (const auto& p : payload["paths"]) {
        if (!p.is_string()) continue;
        std::string np = expand_and_norm(p.get<std::string>());
        if (!np.empty() && fs::exists(np, ec)) {
            cmd.push_back(std::move(np));
            ++valid_cnt;
        }
    }
    if (valid_cnt == 0) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"error", "No valid files to send"}});
        return 1;
    }

    bool cancel_on_eof = payload.value("cancelOnStdinEof", false);
    std::string last_err;
    int rc = run_croc_streaming(cmd, "", cancel_on_eof, true, last_err);
    if (rc == -2) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
        return 0;
    }
    if (rc == 0) {
        write_ndjson({{"type", "progress"}, {"pct", 100}});
        write_ndjson({{"type", "done"}, {"ok", true}});
        return 0;
    }
    write_ndjson({{"type", "done"}, {"ok", false}, {"error", last_err.empty() ? "croc send failed" : last_err}});
    return 1;
}

int cmd_croc_recv(std::string secret, const std::string& raw_out_dir, bool cancel_on_eof) {
    if (!ds_which_exists("croc")) {
        if (!secret.empty()) ::explicit_bzero(secret.data(), secret.size());
        write_ndjson({{"type", "done"}, {"ok", false}, {"error", "croc not installed (sudo pacman -S croc)"}});
        return 1;
    }
    secret = std::string(trim_sv(secret));
    if (secret.empty()) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"error", "Empty croc code"}});
        return 1;
    }
    std::string out_dir = raw_out_dir.empty() ? (get_home() + "/Downloads/DropShelf") : expand_and_norm(raw_out_dir);
    std::error_code ec;
    fs::create_directories(out_dir, ec);

    std::unordered_set<std::string> before;
    for (const auto& de : fs::directory_iterator(out_dir, ec)) {
        before.insert(de.path().string());
    }

    std::string last_err;
    int rc = run_croc_streaming({"croc", "--yes", "--out", out_dir}, secret, cancel_on_eof, false, last_err);
    ::explicit_bzero(secret.data(), secret.size());
    secret.clear();

    if (rc == -2) {
        write_ndjson({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
        return 0;
    }
    if (rc == 0) {
        json added = json::array();
        for (const auto& de : fs::directory_iterator(out_dir, ec)) {
            std::string p = de.path().string();
            if (!before.count(p)) added.push_back(std::move(p));
        }
        write_ndjson({{"type", "progress"}, {"pct", 100}});
        write_ndjson({{"type", "done"}, {"ok", true}, {"outDir", out_dir}, {"files", std::move(added)}});
        return 0;
    }
    write_ndjson({{"type", "done"}, {"ok", false}, {"error", last_err.empty() ? "croc receive failed" : last_err}});
    return 1;
}

} // namespace

int main(int argc, char* argv[]) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    const fs::path home(get_home());
    const fs::path state_path = home / ".config/quickshell/devx-dropshelf.json";
    const fs::path lock_path = home / ".config/quickshell/.devx-dropshelf.lock";
    const fs::path cache_dir = home / ".cache/devx-dropshelf";

    std::string cmd = (argc >= 2) ? argv[1] : "load";

    if (cmd == "load") {
        FileLock lk(lock_path);
        std::error_code ec;
        if (!fs::is_regular_file(state_path, ec)) {
            cleanup_orphan_clips(cache_dir, json::array());
            emit({{"ok", true}, {"items", json::array()}, {"ui", {{"expanded", false}}}});
            return 0;
        }
        std::ifstream ifs(state_path);
        std::string content((std::istreambuf_iterator<char>(ifs)), std::istreambuf_iterator<char>());
        auto raw = json::parse(content.empty() ? "[]" : content, nullptr, false);
        if (raw.is_discarded()) {
            emit({{"ok", false}, {"error", "Ошибка чтения списка"}});
            return 0;
        }
        json items, ui;
        parse_state_json(raw, items, ui);
        for (auto& it : items) {
            if (it.contains("path") && it["path"].is_string()) {
                const auto& raw_p = it["path"].get_ref<const std::string&>();
                if (!raw_p.empty()) {
                    std::string np = expand_and_norm(raw_p);
                    fs::path p(np);
                    std::error_code sec;
                    auto st = fs::status(p, sec);
                    bool exists = !sec && fs::exists(st);
                    bool is_dir = exists && fs::is_directory(st);
                    it["path"] = np;
                    it["missing"] = !exists;
                    it["uri"] = percent_encode_uri(np);
                    if (exists && !is_dir) {
                        std::error_code fec;
                        auto sz = fs::file_size(p, fec);
                        if (!fec) it["size"] = sz;
                    }
                }
            }
        }
        cleanup_orphan_clips(cache_dir, items);
        emit({{"ok", true}, {"items", std::move(items)}, {"ui", std::move(ui)}});
    } else if (cmd == "save-stdin") {
        std::string input = read_all_stdin();
        auto raw = json::parse(input.empty() ? "[]" : input, nullptr, false);
        if (raw.is_discarded()) {
            emit({{"ok", false}, {"error", "Invalid state payload"}});
            return 0;
        }
        FileLock lk(lock_path);
        json items = json::array();
        json ui = json{{"expanded", false}};
        if (raw.is_array()) {
            for (const auto& it : raw) if (it.is_object()) items.push_back(it);
            std::error_code ec;
            if (fs::is_regular_file(state_path, ec)) {
                std::ifstream ifs(state_path);
                auto old = json::parse(ifs, nullptr, false);
                if (!old.is_discarded()) {
                    json dummy;
                    parse_state_json(old, dummy, ui);
                }
            }
        } else if (raw.is_object() && raw.contains("items") && raw["items"].is_array()) {
            parse_state_json(raw, items, ui);
        } else {
            emit({{"ok", false}, {"error", "Invalid state payload"}});
            return 0;
        }
        json data_to_write{{"version", 2}, {"ui", ui}, {"items", items}};
        if (!atomic_write_bytes(state_path, data_to_write.dump(), 0600)) {
            emit({{"ok", false}, {"error", "Не удалось сохранить состояние"}});
            return 0;
        }
        cleanup_orphan_clips(cache_dir, items);
        emit({{"ok", true}});
    } else if (cmd == "inspect-stdin") {
        std::string input = read_all_stdin();
        auto payload = json::parse(input.empty() ? "{}" : input, nullptr, false);
        if (payload.is_discarded() || !payload.is_object()) {
            emit({{"ok", false}, {"error", "Invalid inspect payload"}});
            return 0;
        }
        std::unordered_set<std::string> seen_paths;
        std::unordered_set<std::string> seen_texts;
        if (payload.contains("existing_paths") && payload["existing_paths"].is_array()) {
            for (const auto& p : payload["existing_paths"]) {
                if (p.is_string() && !p.get_ref<const std::string&>().empty()) {
                    seen_paths.insert(expand_and_norm(p.get_ref<const std::string&>()));
                }
            }
        }
        if (payload.contains("existing_texts") && payload["existing_texts"].is_array()) {
            for (const auto& t : payload["existing_texts"]) {
                if (t.is_string()) {
                    auto sv = trim_sv(t.get_ref<const std::string&>());
                    if (!sv.empty()) seen_texts.emplace(sv);
                }
            }
        }

        json out = json::array();
        int duplicates = 0;
        if (payload.contains("paths") && payload["paths"].is_array()) {
            for (const auto& raw_p : payload["paths"]) {
                if (!raw_p.is_string() || raw_p.get_ref<const std::string&>().empty()) continue;
                std::string np = expand_and_norm(raw_p.get_ref<const std::string&>());
                if (!seen_paths.insert(np).second) {
                    ++duplicates;
                    continue;
                }
                out.push_back(make_file_item(np));
            }
        }
        if (out.empty() && duplicates == 0 && payload.contains("text") && payload["text"].is_string()) {
            std::string_view txt = trim_sv(payload["text"].get_ref<const std::string&>());
            if (!txt.empty()) {
                if (!seen_texts.emplace(txt).second) ++duplicates;
                else out.push_back(make_text_item(txt));
            }
        }
        emit({{"ok", true}, {"items", std::move(out)}, {"duplicates", duplicates}});
    } else if (cmd == "add-clipboard") {
        auto r_types = run_cmd({"wl-paste", "--list-types"}, 2000, 65536);
        std::unordered_set<std::string> types;
        if (r_types.code == 0) {
            std::string_view sv(r_types.out);
            while (!sv.empty()) {
                size_t nl = sv.find('\n');
                std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
                if (nl == std::string_view::npos) sv = {};
                else sv.remove_prefix(nl + 1);
                if (!ln.empty()) types.emplace(ln);
            }
        }
        if (types.count("x-kde-passwordManagerHint")) {
            emit({{"ok", false}, {"error", "Буфер помечен как пароль — пропущено"}});
            return 0;
        }
        if (types.count("text/uri-list")) {
            auto r_uri = run_cmd({"wl-paste", "--type", "text/uri-list"}, 2000, MAX_CLIP_TEXT_BYTES);
            json items = json::array();
            std::unordered_set<std::string> seen;
            int duplicates = 0;
            std::string_view sv(r_uri.out);
            while (!sv.empty()) {
                size_t nl = sv.find('\n');
                std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
                if (nl == std::string_view::npos) sv = {};
                else sv.remove_prefix(nl + 1);
                if (ln.empty() || ln[0] == '#') continue;
                if (ln.rfind("file://", 0) == 0) {
                    std::string_view rest = ln.substr(7);
                    if (rest.rfind("localhost/", 0) == 0) rest = rest.substr(9);
                    std::string np = expand_and_norm(percent_decode(rest));
                    if (!seen.insert(np).second) { ++duplicates; continue; }
                    items.push_back(make_file_item(np));
                }
            }
            if (!items.empty()) {
                emit({{"ok", true}, {"items", std::move(items)}, {"duplicates", duplicates}});
                return 0;
            }
        }
        if (types.count("image/png")) {
            auto r_img = run_cmd({"wl-paste", "--type", "image/png"}, 4000, MAX_CLIP_IMG_BYTES);
            if (r_img.code == 0 && !r_img.out.empty()) {
                auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                    std::chrono::system_clock::now().time_since_epoch()).count();
                fs::path target = cache_dir / ("clip_" + std::to_string(ms) + ".png");
                if (!atomic_write_bytes(target, r_img.out, 0600)) {
                    emit({{"ok", false}, {"error", "Не удалось сохранить изображение из буфера"}});
                    return 0;
                }
                emit({{"ok", true}, {"items", json::array({make_file_item(target.string())})}, {"duplicates", 0}});
                return 0;
            }
        }
        auto r_txt = run_cmd({"wl-paste", "--no-newline"}, 2000, MAX_CLIP_TEXT_BYTES);
        std::string_view txt = trim_sv(r_txt.out);
        if (txt.empty()) {
            emit({{"ok", false}, {"error", "Буфер пуст"}});
            return 0;
        }
        emit({{"ok", true}, {"items", json::array({make_text_item(txt)})}, {"duplicates", 0}});
    } else if (cmd == "copy-uris-stdin") {
        std::string input = read_all_stdin();
        auto paths = json::parse(input.empty() ? "[]" : input, nullptr, false);
        if (paths.is_discarded() || !paths.is_array()) {
            emit({{"ok", false}, {"error", "Invalid paths list"}});
            return 0;
        }
        std::string uri_buf;
        uri_buf.reserve(512);
        int count = 0;
        std::error_code ec;
        for (const auto& p : paths) {
            if (!p.is_string() || p.get_ref<const std::string&>().empty()) continue;
            std::string np = expand_and_norm(p.get_ref<const std::string&>());
            if (fs::exists(np, ec)) {
                uri_buf.append(percent_encode_uri(np));
                uri_buf.append("\r\n");
                ++count;
            }
        }
        if (count == 0) {
            emit({{"ok", false}, {"error", "Нет доступных файлов"}});
            return 0;
        }
        if (!run_wl_copy({"--type", "text/uri-list"}, uri_buf)) {
            emit({{"ok", false}, {"error", "wl-copy завершился с ошибкой"}});
            return 0;
        }
        emit({{"ok", true}, {"count", count}});
    } else if (cmd == "copy-text-stdin") {
        std::string data = read_all_stdin();
        if (data.empty()) {
            emit({{"ok", false}, {"error", "Нечего копировать"}});
            return 0;
        }
        if (!run_wl_copy({}, data)) {
            emit({{"ok", false}, {"error", "wl-copy завершился с ошибкой"}});
            return 0;
        }
        emit({{"ok", true}});
    } else if (cmd == "pack-zip-stdin") {
        std::string input = read_all_stdin();
        auto paths = json::parse(input.empty() ? "[]" : input, nullptr, false);
        if (paths.is_discarded() || !paths.is_array()) {
            emit({{"ok", false}, {"error", "Invalid paths list"}});
            return 0;
        }
        std::vector<fs::path> valid;
        std::error_code ec;
        for (const auto& raw_p : paths) {
            if (!raw_p.is_string() || raw_p.get_ref<const std::string&>().empty()) continue;
            fs::path rp(expand_and_norm(raw_p.get_ref<const std::string&>()));
            if (fs::exists(rp, ec) && !fs::is_symlink(rp, ec)) valid.push_back(std::move(rp));
        }
        if (valid.empty()) {
            emit({{"ok", false}, {"error", "Нечего упаковывать"}});
            return 0;
        }
        fs::path out_dir = home / "Downloads";
        fs::create_directories(out_dir, ec);
        std::time_t now_t = std::time(nullptr);
        std::tm tm_now{};
        localtime_r(&now_t, &tm_now);
        char ts[32];
        std::strftime(ts, sizeof(ts), "%Y%m%d_%H%M%S", &tm_now);
        fs::path out_zip = out_dir / (std::string("dropshelf_") + ts + ".zip");
        if (fs::exists(out_zip, ec)) {
            out_zip = out_dir / (std::string("dropshelf_") + ts + "_" + std::to_string(::getpid()) + ".zip");
        }
        fs::path tmp_zip = out_dir / (".dropshelf_" + std::to_string(::getpid()) + ".zip.tmp");
        fs::remove(tmp_zip, ec);

        bool has_bsdtar = !which_path("bsdtar").empty();
        bool has_zip = !which_path("zip").empty();
        if (!has_bsdtar && !has_zip) {
            emit({{"ok", false}, {"error", "Не найдены bsdtar или zip"}});
            return 0;
        }

        CmdResult r;
        if (has_bsdtar) {
            std::vector<std::string> cmd_args = {"bsdtar", "-a", "-c", "-f", tmp_zip.string()};
            for (const auto& p : valid) {
                cmd_args.emplace_back("-C");
                cmd_args.emplace_back(p.parent_path().empty() ? "/" : p.parent_path().string());
                cmd_args.emplace_back(p.filename().string());
            }
            r = run_cmd(cmd_args, 30000, 65536);
        } else {
            std::vector<std::string> cmd_args = {"zip", "-q", "-r", "-y", tmp_zip.string()};
            for (const auto& p : valid) cmd_args.emplace_back(p.string());
            r = run_cmd(cmd_args, 30000, 65536);
        }

        if (r.code != 0 || !fs::exists(tmp_zip, ec)) {
            fs::remove(tmp_zip, ec);
            emit({{"ok", false}, {"error", "Не удалось создать архив"}});
            return 0;
        }
        if (::rename(tmp_zip.c_str(), out_zip.c_str()) != 0) {
            fs::remove(tmp_zip, ec);
            emit({{"ok", false}, {"error", "Не удалось сохранить архив"}});
            return 0;
        }
        emit({{"ok", true}, {"path", out_zip.string()}});
    } else if (cmd == "open-item-stdin") {
        std::string input = read_all_stdin();
        auto payload = json::parse(input.empty() ? "{}" : input, nullptr, false);
        if (payload.is_discarded() || !payload.is_object()) {
            emit({{"ok", false}, {"error", "Invalid payload"}});
            return 0;
        }
        std::string raw_path = payload.contains("path") && payload["path"].is_string()
            ? std::string(trim_sv(payload["path"].get_ref<const std::string&>())) : std::string{};
        std::string raw_url = payload.contains("url") && payload["url"].is_string()
            ? std::string(trim_sv(payload["url"].get_ref<const std::string&>())) : std::string{};
        std::string target;
        std::error_code ec;
        if (!raw_path.empty()) {
            std::string np = expand_and_norm(raw_path);
            if (!fs::exists(np, ec)) {
                emit({{"ok", false}, {"error", "Файл не найден"}});
                return 0;
            }
            target = std::move(np);
        } else if (!raw_url.empty()) {
            bool valid_url = (raw_url.rfind("http://", 0) == 0 && raw_url.size() > 7) ||
                             (raw_url.rfind("https://", 0) == 0 && raw_url.size() > 8);
            if (!valid_url) {
                emit({{"ok", false}, {"error", "Разрешены только ссылки http:// и https://"}});
                return 0;
            }
            target = std::move(raw_url);
        } else {
            emit({{"ok", false}, {"error", "Нечего открывать"}});
            return 0;
        }
        spawn_detached({"xdg-open", target});
        emit({{"ok", true}});
    } else if (cmd == "--croc-send-stdin") {
        return cmd_croc_send_stdin();
    } else if (cmd == "--croc-recv" && argc >= 4) {
        return cmd_croc_recv(argv[2], argv[3], false);
    } else if (cmd == "--croc-recv-stdin") {
        std::string raw = read_stdin_line_timeout(5000);
        json payload = json::parse(raw.empty() ? "{}" : raw, nullptr, false);
        std::string code = payload.is_object() ? payload.value("code", std::string()) : std::string();
        std::string out_dir = payload.is_object() ? payload.value("outDir", std::string()) : std::string();
        bool cancel_eof = payload.is_object() ? payload.value("cancelOnStdinEof", false) : false;
        return cmd_croc_recv(std::move(code), out_dir, cancel_eof);
    } else {
        emit({{"ok", false}, {"error", "Unknown cmd: " + cmd}});
        return 1;
    }
    return 0;
}
