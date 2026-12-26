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
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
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

constexpr size_t kPreviewMaxBytes = 16384;
constexpr size_t kBinaryProbeBytes = 1024;
constexpr size_t kIoBufSize = 16384;

std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && *h) ? std::string(h) : std::string("/tmp");
}

std::string expand_user(std::string_view p) {
    if (p.empty()) return get_home();
    if (p[0] == '~' && (p.size() == 1 || p[1] == '/')) {
        std::string res = get_home();
        res.append(p.substr(1));
        return res;
    }
    return std::string(p);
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

std::string extract_ext_lower(std::string_view name) {
    // Match os.path.splitext(name)[1].lower(): leading dot(s) are not an extension
    size_t dot = name.rfind('.');
    if (dot == std::string_view::npos || dot == 0) return {};
    bool all_dots = true;
    for (size_t i = 0; i < dot; ++i) {
        if (name[i] != '.') {
            all_dots = false;
            break;
        }
    }
    if (all_dots) return {};
    return to_lower_ascii(name.substr(dot));
}

const std::unordered_set<std::string_view>& image_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg",
        ".bmp", ".ico", ".avif", ".tiff", ".tif", ".heic"
    };
    return s;
}

const std::unordered_set<std::string_view>& video_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".mp4", ".mkv", ".webm", ".mov", ".avi", ".flv", ".wmv", ".m4v"
    };
    return s;
}

const std::unordered_set<std::string_view>& audio_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".mp3", ".flac", ".wav", ".ogg", ".m4a", ".opus", ".aac", ".wma"
    };
    return s;
}

const std::unordered_set<std::string_view>& archive_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".zip", ".tar", ".gz", ".xz", ".bz2", ".zst", ".7z", ".rar",
        ".tgz", ".tbz2", ".txz"
    };
    return s;
}

const std::unordered_set<std::string_view>& code_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".py", ".js", ".ts", ".tsx", ".jsx", ".qml", ".c", ".cpp", ".cc",
        ".h", ".hpp", ".rs", ".go", ".java", ".kt", ".sh", ".bash", ".zsh",
        ".fish", ".lua", ".json", ".jsonc", ".yaml", ".yml", ".toml", ".xml",
        ".html", ".htm", ".css", ".scss", ".sql", ".conf", ".ini", ".cfg",
        ".env", ".cmake", ".nix", ".zig", ".rb", ".php", ".swift", ".dart",
        ".vue", ".svelte", ".mmd", ".puml", ".tex", ".bib", ".typ", ".r",
        ".jl", ".ex", ".exs", ".hs", ".ml", ".scala", ".groovy", ".pl", ".pm"
    };
    return s;
}

const std::unordered_set<std::string_view>& text_exts() {
    static const std::unordered_set<std::string_view> s = {
        ".txt", ".md", ".markdown", ".rst", ".log", ".csv", ".tsv", ".org", ".rtf", ".nfo"
    };
    return s;
}

std::string_view classify_file(bool is_dir, std::string_view ext, std::string_view name) {
    if (is_dir) return "dir";
    if (!ext.empty()) {
        if (image_exts().count(ext)) return "image";
        if (video_exts().count(ext)) return "video";
        if (audio_exts().count(ext)) return "audio";
        if (archive_exts().count(ext)) return "archive";
        if (code_exts().count(ext)) return "code";
        if (ext == ".pdf") return "pdf";
        if (text_exts().count(ext)) return "text";
    }
    if (name == "Makefile" || name == "Dockerfile" || name == "Justfile" ||
        name == "PKGBUILD" || name == "CMakeLists.txt" || name == ".bashrc" ||
        name == ".zshrc" || name == ".gitignore") {
        return "code";
    }
    return "file";
}

std::string format_size(uint64_t bytes) {
    static constexpr const char* units[] = {"B", "KB", "MB", "GB", "TB"};
    double v = static_cast<double>(bytes);
    int u = 0;
    while (v >= 1024.0 && u < 4) {
        v /= 1024.0;
        ++u;
    }
    char buf[32];
    if (u == 0) {
        std::snprintf(buf, sizeof(buf), "%llu B", static_cast<unsigned long long>(bytes));
    } else {
        std::snprintf(buf, sizeof(buf), "%.1f %s", v, units[u]);
    }
    return std::string(buf);
}

std::string percent_encode_path(std::string_view p) {
    static constexpr char kHex[] = "0123456789ABCDEF";
    std::string out;
    out.reserve(p.size() + 16);
    for (unsigned char c : p) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_' ||
            c == '.' || c == '~' || c == '/') {
            out.push_back(static_cast<char>(c));
        } else {
            out.push_back('%');
            out.push_back(kHex[(c >> 4) & 0xF]);
            out.push_back(kHex[c & 0xF]);
        }
    }
    return out;
}

std::string sanitize_utf8(std::string_view raw) {
    std::string out;
    out.reserve(raw.size());
    const size_t n = raw.size();
    size_t i = 0;
    while (i < n) {
        unsigned char c = static_cast<unsigned char>(raw[i]);
        if (c < 0x80) {
            out.push_back(static_cast<char>(c));
            ++i;
        } else if ((c & 0xE0) == 0xC0 && i + 1 < n) {
            unsigned char c1 = static_cast<unsigned char>(raw[i + 1]);
            if ((c1 & 0xC0) == 0x80 && c >= 0xC2) {
                out.append(raw.substr(i, 2));
                i += 2;
            } else {
                out.append("\xEF\xBF\xBD");
                ++i;
            }
        } else if ((c & 0xF0) == 0xE0 && i + 2 < n) {
            unsigned char c1 = static_cast<unsigned char>(raw[i + 1]);
            unsigned char c2 = static_cast<unsigned char>(raw[i + 2]);
            if ((c1 & 0xC0) == 0x80 && (c2 & 0xC0) == 0x80 &&
                !(c == 0xE0 && c1 < 0xA0) && !(c == 0xED && c1 >= 0xA0)) {
                out.append(raw.substr(i, 3));
                i += 3;
            } else {
                out.append("\xEF\xBF\xBD");
                ++i;
            }
        } else if ((c & 0xF8) == 0xF0 && i + 3 < n) {
            unsigned char c1 = static_cast<unsigned char>(raw[i + 1]);
            unsigned char c2 = static_cast<unsigned char>(raw[i + 2]);
            unsigned char c3 = static_cast<unsigned char>(raw[i + 3]);
            if ((c1 & 0xC0) == 0x80 && (c2 & 0xC0) == 0x80 && (c3 & 0xC0) == 0x80 &&
                !(c == 0xF0 && c1 < 0x90) && !(c == 0xF4 && c1 >= 0x90) && c <= 0xF4) {
                out.append(raw.substr(i, 4));
                i += 4;
            } else {
                out.append("\xEF\xBF\xBD");
                ++i;
            }
        } else {
            out.append("\xEF\xBF\xBD");
            ++i;
        }
    }
    return out;
}

bool path_exists_lstat(const fs::path& p) {
    struct stat st {};
    return ::lstat(p.c_str(), &st) == 0;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
    bool timed_out = false;
};

CmdResult run_cmd_capture(const std::vector<std::string>& args, int timeout_ms, size_t max_bytes = 16 * 1024 * 1024) {
    CmdResult res;
    if (args.empty()) return res;

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);

        ::setenv("LC_ALL", "C", 1);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pipefd[1]);
    int flags = ::fcntl(pipefd[0], F_GETFL, 0);
    if (flags >= 0) ::fcntl(pipefd[0], F_SETFL, flags | O_NONBLOCK);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    std::array<char, kIoBufSize> buf {};
    res.out.reserve(8192);

    bool eof = false;
    while (!eof) {
        auto now = std::chrono::steady_clock::now();
        if (now >= deadline) {
            res.timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        int rem_ms = static_cast<int>(
            std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms < 1) rem_ms = 1;

        struct pollfd pfd {};
        pfd.fd = pipefd[0];
        pfd.events = POLLIN;
        int pr = ::poll(&pfd, 1, rem_ms);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            res.timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        if (pfd.revents & (POLLIN | POLLHUP)) {
            while (true) {
                ssize_t n = ::read(pipefd[0], buf.data(), buf.size());
                if (n > 0) {
                    if (res.out.size() < max_bytes) {
                        size_t take = std::min(static_cast<size_t>(n), max_bytes - res.out.size());
                        res.out.append(buf.data(), take);
                    }
                    if (res.out.size() >= max_bytes) {
                        eof = true;
                        break;
                    }
                } else if (n == 0) {
                    eof = true;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    eof = true;
                    break;
                }
            }
        }
    }

    ::close(pipefd[0]);
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    if (!res.timed_out && WIFEXITED(status)) {
        res.exit_code = WEXITSTATUS(status);
    }
    return res;
}

bool spawn_detached_with_stdin_fd(const std::vector<std::string>& args, int stdin_fd) {
    pid_t p1 = ::fork();
    if (p1 < 0) return false;
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        if (stdin_fd != STDIN_FILENO) {
            ::dup2(stdin_fd, STDIN_FILENO);
            ::close(stdin_fd);
        }
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }
    int status = 0;
    while (::waitpid(p1, &status, 0) < 0 && errno == EINTR) {}
    return true;
}

bool spawn_detached_with_stdin_data(const std::vector<std::string>& args, std::string_view data) {
    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return false;

    pid_t p1 = ::fork();
    if (p1 < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        return false;
    }
    if (p1 == 0) {
        ::close(pipefd[1]);
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        ::dup2(pipefd[0], STDIN_FILENO);
        ::close(pipefd[0]);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& s : args) argv.push_back(const_cast<char*>(s.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pipefd[0]);
    const char* ptr = data.data();
    size_t left = data.size();
    while (left > 0) {
        ssize_t w = ::write(pipefd[1], ptr, left);
        if (w > 0) {
            ptr += w;
            left -= static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
    ::close(pipefd[1]);
    int status = 0;
    while (::waitpid(p1, &status, 0) < 0 && errno == EINTR) {}
    return true;
}

struct ListEntry {
    std::string name;
    std::string name_lower;
    std::string path;
    std::string ext;
    std::string_view category;
    std::string size_text;
    uint64_t size = 0;
    int64_t mtime = 0;
    bool is_dir = false;
    bool is_symlink = false;
    bool hidden = false;
};

int cmd_list(const std::string& raw_path, const std::string& sort_by, bool show_hidden) {
    std::string expanded = expand_user(raw_path);
    std::error_code ec;
    fs::path p = fs::weakly_canonical(fs::path(expanded), ec);
    if (ec) p = fs::path(expanded).lexically_normal();

    std::string p_str = p.string();
    if (p_str.size() > 1 && p_str.back() == '/') p_str.pop_back();
    std::string parent_str = (p_str == "/") ? std::string() : p.parent_path().string();

    struct stat dir_st {};
    if (::stat(p_str.c_str(), &dir_st) != 0) {
        json out = {
            {"path", p_str},
            {"parent", parent_str},
            {"items", json::array()},
            {"error", std::string("Path not found: ") + p_str}
        };
        std::cout << out.dump() << '\n';
        return 0;
    }
    if (!S_ISDIR(dir_st.st_mode)) {
        json out = {
            {"path", p_str},
            {"parent", parent_str},
            {"items", json::array()},
            {"error", std::string("Not a directory: ") + p_str}
        };
        std::cout << out.dump() << '\n';
        return 0;
    }

    std::vector<ListEntry> entries;
    entries.reserve(128);

    fs::directory_iterator it(p, fs::directory_options::skip_permission_denied, ec);
    if (ec) {
        json out = {
            {"path", p_str},
            {"parent", parent_str},
            {"items", json::array()},
            {"error", ec.message()}
        };
        std::cout << out.dump() << '\n';
        return 0;
    }

    for (const auto& de : it) {
        std::string name = de.path().filename().string();
        bool hidden = !name.empty() && name[0] == '.';
        if (!show_hidden && hidden) continue;

        std::string full = (p_str == "/") ? ("/" + name) : (p_str + "/" + name);
        struct stat lst {};
        if (::lstat(full.c_str(), &lst) != 0) continue;

        bool is_sym = S_ISLNK(lst.st_mode);
        struct stat st = lst;
        if (is_sym) {
            struct stat tst {};
            if (::stat(full.c_str(), &tst) == 0) {
                st = tst;
            }
        }

        bool is_dir = S_ISDIR(st.st_mode);
        uint64_t sz = (!is_dir && S_ISREG(st.st_mode) && st.st_size > 0)
                          ? static_cast<uint64_t>(st.st_size)
                          : 0;
        int64_t mt = static_cast<int64_t>(st.st_mtime);

        ListEntry e;
        e.name = std::move(name);
        e.name_lower = to_lower_ascii(e.name);
        e.path = std::move(full);
        e.is_dir = is_dir;
        e.is_symlink = is_sym;
        e.hidden = hidden;
        e.size = sz;
        e.mtime = mt;
        if (!is_dir) {
            e.ext = extract_ext_lower(e.name);
            e.size_text = format_size(sz);
        }
        e.category = classify_file(is_dir, e.ext, e.name);
        entries.push_back(std::move(e));
    }

    std::sort(entries.begin(), entries.end(), [&](const ListEntry& a, const ListEntry& b) {
        if (a.is_dir != b.is_dir) return a.is_dir > b.is_dir;
        if (sort_by == "size") {
            if (a.size != b.size) return a.size > b.size;
        } else if (sort_by == "mtime") {
            if (a.mtime != b.mtime) return a.mtime > b.mtime;
        }
        return a.name_lower < b.name_lower;
    });

    json items = json::array();
    for (const auto& e : entries) {
        items.push_back({
            {"name", sanitize_utf8(e.name)},
            {"path", sanitize_utf8(e.path)},
            {"isDir", e.is_dir},
            {"isSymlink", e.is_symlink},
            {"size", e.size},
            {"sizeText", e.size_text},
            {"mtime", e.mtime},
            {"ext", e.ext},
            {"category", e.category},
            {"hidden", e.hidden}
        });
    }

    json out = {
        {"path", sanitize_utf8(p_str)},
        {"parent", sanitize_utf8(parent_str)},
        {"items", std::move(items)},
        {"error", nullptr}
    };
    std::cout << out.dump() << '\n';
    return 0;
}

int cmd_preview(const std::string& raw_path) {
    std::string p = expand_user(raw_path);
    struct stat st {};
    if (::stat(p.c_str(), &st) != 0 || !S_ISREG(st.st_mode)) {
        json out = {{"ok", false}, {"binary", false}, {"content", ""}, {"truncated", false}, {"error", "Not a regular file"}};
        std::cout << out.dump() << '\n';
        return 0;
    }

    std::ifstream ifs(p, std::ios::binary);
    if (!ifs) {
        json out = {{"ok", false}, {"binary", false}, {"content", ""}, {"truncated", false}, {"error", "Cannot open file"}};
        std::cout << out.dump() << '\n';
        return 0;
    }

    std::string raw(kPreviewMaxBytes + 1, '\0');
    ifs.read(raw.data(), static_cast<std::streamsize>(kPreviewMaxBytes + 1));
    size_t nread = static_cast<size_t>(ifs.gcount());
    bool truncated = nread > kPreviewMaxBytes;
    if (truncated) nread = kPreviewMaxBytes;
    raw.resize(nread);

    size_t probe_len = std::min(nread, kBinaryProbeBytes);
    bool is_binary = std::memchr(raw.data(), '\0', probe_len) != nullptr;
    if (is_binary) {
        json out = {{"ok", true}, {"binary", true}, {"content", "[Binary file]"}, {"truncated", false}, {"error", nullptr}};
        std::cout << out.dump() << '\n';
        return 0;
    }

    std::string content = sanitize_utf8(raw);
    if (truncated) content.append("\n... (truncated)");
    json out = {
        {"ok", true},
        {"binary", false},
        {"content", std::move(content)},
        {"truncated", truncated},
        {"error", nullptr}
    };
    std::cout << out.dump() << '\n';
    return 0;
}

bool move_with_exdev_fallback(const fs::path& src, const fs::path& dst, std::error_code& ec) {
    fs::rename(src, dst, ec);
    if (!ec) return true;
    if (ec.value() != EXDEV) return false;
    ec.clear();
    struct stat lst {};
    if (::lstat(src.c_str(), &lst) != 0) {
        ec = std::error_code(errno, std::generic_category());
        return false;
    }
    if (S_ISLNK(lst.st_mode)) {
        auto target = fs::read_symlink(src, ec);
        if (ec) return false;
        fs::create_symlink(target, dst, ec);
        if (ec) return false;
        fs::remove(src, ec);
        return !ec;
    }
    if (S_ISDIR(lst.st_mode)) {
        fs::copy(src, dst, fs::copy_options::recursive | fs::copy_options::copy_symlinks, ec);
        if (ec) return false;
        fs::remove_all(src, ec);
        return !ec;
    }
    fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec);
    if (ec) return false;
    fs::remove(src, ec);
    return !ec;
}

int cmd_trash(const std::vector<std::string>& paths) {
    if (paths.empty()) return 1;
    std::string home = get_home();
    fs::path trash_files = fs::path(home) / ".local" / "share" / "Trash" / "files";
    fs::path trash_info = fs::path(home) / ".local" / "share" / "Trash" / "info";
    std::error_code ec;
    fs::create_directories(trash_files, ec);
    fs::create_directories(trash_info, ec);

    std::time_t now = std::time(nullptr);
    struct tm tm_now {};
    ::localtime_r(&now, &tm_now);
    char date_buf[32];
    std::strftime(date_buf, sizeof(date_buf), "%Y-%m-%dT%H:%M:%S", &tm_now);

    int trashed = 0;
    std::string last_err;

    for (const auto& raw : paths) {
        fs::path src = fs::path(expand_user(raw));
        if (!path_exists_lstat(src)) continue;
        std::string base = src.filename().string();
        if (base.empty()) {
            base = src.parent_path().filename().string();
        }
        if (base.empty()) continue;

        fs::path abs_src = fs::weakly_canonical(src.parent_path(), ec) / base;
        if (ec) {
            ec.clear();
            abs_src = fs::absolute(src, ec);
        }

        std::string cand_name = base;
        int n = 1;
        while (path_exists_lstat(trash_files / cand_name) ||
               path_exists_lstat(trash_info / (cand_name + ".trashinfo"))) {
            cand_name = base + "." + std::to_string(n++);
        }

        fs::path dst_file = trash_files / cand_name;
        fs::path info_file = trash_info / (cand_name + ".trashinfo");

        {
            std::ofstream ofs(info_file, std::ios::binary | std::ios::trunc);
            if (!ofs) {
                last_err = "Cannot write trashinfo";
                continue;
            }
            ofs << "[Trash Info]\nPath=" << percent_encode_path(abs_src.string())
                << "\nDeletionDate=" << date_buf << "\n";
        }

        ec.clear();
        if (!move_with_exdev_fallback(src, dst_file, ec)) {
            fs::remove(info_file, ec);
            last_err = ec.message();
            continue;
        }
        ++trashed;
    }

    if (trashed == 0 && !last_err.empty()) {
        std::cerr << last_err << '\n';
        return 1;
    }
    return 0;
}

fs::path unique_dest(const fs::path& dest_dir, const std::string& base) {
    fs::path cand = dest_dir / base;
    if (!path_exists_lstat(cand)) return cand;

    std::string stem = base;
    std::string ext;
    struct stat st {};
    bool existing_is_dir = (::lstat(cand.c_str(), &st) == 0 && S_ISDIR(st.st_mode));
    size_t dot = base.rfind('.');
    if (dot != std::string::npos && dot > 0 && !existing_is_dir) {
        stem = base.substr(0, dot);
        ext = base.substr(dot);
    }

    int n = 1;
    while (true) {
        std::string suffix = (n == 1) ? "_copy" : ("_copy" + std::to_string(n));
        cand = dest_dir / (stem + suffix + ext);
        if (!path_exists_lstat(cand)) return cand;
        ++n;
    }
}

bool is_same_or_descendant(const fs::path& parent_dir, const fs::path& child) {
    std::error_code ec1, ec2;
    fs::path p = fs::weakly_canonical(parent_dir, ec1);
    fs::path c = fs::weakly_canonical(child, ec2);
    if (ec1 || ec2) return false;
    std::string ps = p.string();
    std::string cs = c.string();
    if (ps == cs) return true;
    if (ps.back() != '/') ps.push_back('/');
    return cs.rfind(ps, 0) == 0;
}

int cmd_transfer(const std::string& mode, const std::string& dest_dir_raw, const std::vector<std::string>& sources) {
    fs::path dest_dir = fs::path(expand_user(dest_dir_raw));
    if (!fs::is_directory(dest_dir)) return 1;

    int failures = 0;
    for (const auto& raw_src : sources) {
        fs::path src(expand_user(raw_src));
        if (!path_exists_lstat(src)) continue;
        std::string s = src.string();
        while (s.size() > 1 && s.back() == '/') s.pop_back();
        src = fs::path(s);
        std::string base = src.filename().string();
        if (base.empty()) continue;

        fs::path dst = unique_dest(dest_dir, base);
        std::error_code ec;

        if (mode == "cut") {
            if (is_same_or_descendant(src, dest_dir)) {
                ++failures;
                continue;
            }
            if (!move_with_exdev_fallback(src, dst, ec)) ++failures;
        } else if (mode == "link") {
            fs::create_symlink(src, dst, ec);
            if (ec) ++failures;
        } else {
            struct stat lst {};
            if (::lstat(src.c_str(), &lst) != 0) {
                ++failures;
                continue;
            }
            if (S_ISLNK(lst.st_mode)) {
                auto target = fs::read_symlink(src, ec);
                if (!ec) fs::create_symlink(target, dst, ec);
                if (ec) ++failures;
            } else if (S_ISDIR(lst.st_mode)) {
                if (is_same_or_descendant(src, dest_dir)) {
                    ++failures;
                    continue;
                }
                fs::copy(src, dst, fs::copy_options::recursive | fs::copy_options::copy_symlinks, ec);
                if (ec) ++failures;
            } else {
                fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec);
                if (ec) ++failures;
            }
        }
    }
    return failures == 0 ? 0 : 1;
}

int cmd_save_state(const std::string& state_path_raw) {
    fs::path state_path(expand_user(state_path_raw));
    std::error_code ec;
    if (state_path.has_parent_path()) {
        fs::create_directories(state_path.parent_path(), ec);
    }

    std::string payload;
    payload.reserve(4096);
    std::array<char, kIoBufSize> buf {};
    while (std::cin) {
        std::cin.read(buf.data(), static_cast<std::streamsize>(buf.size()));
        std::streamsize n = std::cin.gcount();
        if (n > 0) payload.append(buf.data(), static_cast<size_t>(n));
    }

    std::string lock_path = state_path.string() + ".lock";
    int lock_fd = ::open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lock_fd >= 0) ::flock(lock_fd, LOCK_EX);

    std::string tmp_path = state_path.string() + ".tmp." + std::to_string(::getpid());
    int fd = ::open(tmp_path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    bool ok = false;
    if (fd >= 0) {
        const char* p = payload.data();
        size_t left = payload.size();
        ok = true;
        while (left > 0) {
            ssize_t w = ::write(fd, p, left);
            if (w > 0) {
                p += w;
                left -= static_cast<size_t>(w);
            } else if (w < 0 && errno == EINTR) {
                continue;
            } else {
                ok = false;
                break;
            }
        }
        if (ok) ::fsync(fd);
        ::close(fd);
        if (ok) {
            if (::rename(tmp_path.c_str(), state_path.c_str()) != 0) {
                ::unlink(tmp_path.c_str());
                ok = false;
            }
        } else {
            ::unlink(tmp_path.c_str());
        }
    }

    if (lock_fd >= 0) {
        ::flock(lock_fd, LOCK_UN);
        ::close(lock_fd);
    }
    return ok ? 0 : 1;
}

int cmd_paste_sys(const std::string& target_dir_raw) {
    fs::path dir(expand_user(target_dir_raw));
    if (!fs::is_directory(dir)) return 1;

    std::time_t now = std::time(nullptr);
    struct tm tm_now {};
    ::localtime_r(&now, &tm_now);
    char ts[32];
    std::strftime(ts, sizeof(ts), "%Y%m%d_%H%M%S", &tm_now);

    CmdResult types = run_cmd_capture({"wl-paste", "--list-types"}, 2000, 65536);
    bool is_png = (types.exit_code == 0 && types.out.find("image/png") != std::string::npos);

    std::string filename = std::string("pasted_") + ts + (is_png ? ".png" : ".txt");
    fs::path out_path = dir / filename;

    CmdResult data = is_png
                         ? run_cmd_capture({"wl-paste", "--type", "image/png"}, 4000, 64 * 1024 * 1024)
                         : run_cmd_capture({"wl-paste", "--no-newline"}, 2000, 16 * 1024 * 1024);

    if (data.exit_code != 0) return 1;

    std::ofstream ofs(out_path, std::ios::binary | std::ios::trunc);
    if (!ofs) return 1;
    ofs.write(data.out.data(), static_cast<std::streamsize>(data.out.size()));
    if (!ofs) return 1;

    std::cout << "Saved " << filename << '\n';
    return 0;
}

int cmd_copy_uris(const std::vector<std::string>& paths) {
    if (paths.empty()) return 1;
    std::string payload;
    payload.reserve(paths.size() * 64);
    for (const auto& p : paths) {
        payload.append("file://");
        payload.append(percent_encode_path(p));
        payload.append("\r\n");
    }
    return spawn_detached_with_stdin_data({"wl-copy", "--type", "text/uri-list"}, payload) ? 0 : 1;
}

int cmd_copy_content(const std::string& kind, const std::string& raw_path) {
    std::string p = expand_user(raw_path);
    int fd = ::open(p.c_str(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 1;
    std::vector<std::string> args = (kind == "image")
                                        ? std::vector<std::string>{"wl-copy", "--type", "image/png"}
                                        : std::vector<std::string>{"wl-copy"};
    bool ok = spawn_detached_with_stdin_fd(args, fd);
    ::close(fd);
    return ok ? 0 : 1;
}

bool fm_which_exists(std::string_view exe) {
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

uint64_t fnv1a_head64k(const fs::path& p, uint64_t fsize, bool& ok) {
    ok = false;
    int fd = ::open(p.c_str(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    std::array<unsigned char, 65536> buf {};
    uint64_t h = 14695981039346656037ULL;
    ssize_t n = ::read(fd, buf.data(), buf.size());
    if (n < 0) { ::close(fd); return 0; }
    for (ssize_t i = 0; i < n; ++i) {
        h ^= buf[static_cast<size_t>(i)];
        h *= 1099511628211ULL;
    }
    if (fsize > 73728) {
        if (::lseek(fd, static_cast<off_t>(fsize - 8192), SEEK_SET) >= 0) {
            ssize_t tn = ::read(fd, buf.data(), 8192);
            if (tn > 0) {
                for (ssize_t i = 0; i < tn; ++i) {
                    h ^= buf[static_cast<size_t>(i)];
                    h *= 1099511628211ULL;
                }
            }
        }
    }
    ::close(fd);
    ok = true;
    return h;
}

std::string full_file_dual_hash(const fs::path& p, bool& ok) {
    ok = false;
    int fd = ::open(p.c_str(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return {};
    std::array<unsigned char, 65536> buf {};
    uint64_t h1 = 14695981039346656037ULL;
    uint64_t h2 = 0xcbf29ce484222325ULL ^ 0x9e3779b97f4a7c15ULL;
    for (;;) {
        ssize_t n = ::read(fd, buf.data(), buf.size());
        if (n > 0) {
            for (ssize_t i = 0; i < n; ++i) {
                unsigned char b = buf[static_cast<size_t>(i)];
                h1 ^= b;
                h1 *= 1099511628211ULL;
                h2 = ((h2 << 7) | (h2 >> 57)) ^ (static_cast<uint64_t>(b) * 0x100000001b3ULL);
            }
        } else if (n == 0) {
            break;
        } else if (errno == EINTR) {
            continue;
        } else {
            ::close(fd);
            return {};
        }
    }
    ::close(fd);
    ok = true;
    char hex[36];
    std::snprintf(hex, sizeof(hex), "%016llx%016llx",
                  static_cast<unsigned long long>(h1),
                  static_cast<unsigned long long>(h2));
    return std::string(hex);
}

int cmd_find_dups(const std::string& raw_dir) {
    std::string dir_s = expand_user(raw_dir);
    std::error_code ec;
    if (dir_s.empty() || !fs::is_directory(dir_s, ec)) {
        std::cout << json({{"ok", false}, {"error", "Directory not found"}, {"groups", json::array()}, {"reclaimBytes", 0}}).dump() << '\n';
        return 0;
    }

    struct DupGroup {
        uint64_t size = 0;
        std::vector<std::string> files;
    };
    std::vector<DupGroup> groups;
    std::string engine = "native";

    if (fm_which_exists("fclones")) {
        CmdResult r = run_cmd_capture({"fclones", "group", "--format", "json", dir_s}, 45000, 16 * 1024 * 1024);
        if (r.exit_code == 0 && !r.out.empty()) {
            json fj = json::parse(r.out, nullptr, false);
            if (!fj.is_discarded() && fj.is_object() && fj.contains("groups") && fj["groups"].is_array()) {
                engine = "fclones";
                for (const auto& g : fj["groups"]) {
                    if (!g.is_object() || !g.contains("files") || !g["files"].is_array()) continue;
                    DupGroup dg;
                    dg.size = g.value("file_len", uint64_t(0));
                    for (const auto& f : g["files"]) {
                        if (f.is_string()) dg.files.push_back(f.get<std::string>());
                    }
                    if (dg.files.size() >= 2) groups.push_back(std::move(dg));
                }
            }
        }
    }

    if (engine == "native") {
        std::unordered_map<uint64_t, std::vector<fs::path>> by_size;
        size_t scanned = 0;
        constexpr size_t kMaxScanFiles = 50000;

        auto it = fs::recursive_directory_iterator(dir_s, fs::directory_options::skip_permission_denied, ec);
        auto end = fs::recursive_directory_iterator();
        for (; it != end && scanned < kMaxScanFiles; it.increment(ec)) {
            if (ec) { ec.clear(); continue; }
            std::error_code ec2;
            const auto& entry = *it;
            if (entry.is_symlink(ec2)) continue;
            if (entry.is_directory(ec2)) {
                std::string dn = entry.path().filename().string();
                if (dn == ".git" || dn == "node_modules" || dn == ".cache") {
                    it.disable_recursion_pending();
                }
                continue;
            }
            if (!entry.is_regular_file(ec2)) continue;
            uint64_t sz = entry.file_size(ec2);
            if (ec2 || sz == 0) continue;
            by_size[sz].push_back(entry.path());
            ++scanned;
        }

        for (auto& [sz, paths] : by_size) {
            if (paths.size() < 2) continue;
            std::unordered_map<uint64_t, std::vector<fs::path>> by_head;
            for (const auto& p : paths) {
                bool ok = false;
                uint64_t hh = fnv1a_head64k(p, sz, ok);
                if (ok) by_head[hh].push_back(p);
            }
            for (auto& [hh, hpaths] : by_head) {
                (void)hh;
                if (hpaths.size() < 2) continue;
                std::unordered_map<std::string, std::vector<std::string>> by_full;
                for (const auto& p : hpaths) {
                    bool ok = false;
                    std::string fh = full_file_dual_hash(p, ok);
                    if (ok) by_full[fh].push_back(p.string());
                }
                for (auto& [fh, fpaths] : by_full) {
                    (void)fh;
                    if (fpaths.size() < 2) continue;
                    std::sort(fpaths.begin(), fpaths.end());
                    groups.push_back({sz, std::move(fpaths)});
                }
            }
        }
    }

    std::sort(groups.begin(), groups.end(), [](const DupGroup& a, const DupGroup& b) {
        uint64_t ra = a.size * (a.files.size() > 1 ? a.files.size() - 1 : 0);
        uint64_t rb = b.size * (b.files.size() > 1 ? b.files.size() - 1 : 0);
        return ra > rb;
    });

    uint64_t reclaim = 0;
    json g_arr = json::array();
    size_t cap = std::min<size_t>(groups.size(), 200);
    for (size_t i = 0; i < cap; ++i) {
        const auto& g = groups[i];
        reclaim += g.size * (g.files.size() > 1 ? g.files.size() - 1 : 0);
        g_arr.push_back({{"size", g.size}, {"files", g.files}});
    }

    std::cout << json({
        {"ok", true},
        {"engine", engine},
        {"groups", std::move(g_arr)},
        {"totalGroups", groups.size()},
        {"reclaimBytes", reclaim}
    }).dump() << '\n';
    return 0;
}

std::string sanitize_rclone_remote(std::string_view raw) {
    while (!raw.empty() && std::isspace(static_cast<unsigned char>(raw.front()))) raw.remove_prefix(1);
    while (!raw.empty() && (std::isspace(static_cast<unsigned char>(raw.back())) || raw.back() == ':')) raw.remove_suffix(1);
    if (raw.empty() || raw.size() > 64) return {};
    for (unsigned char c : raw) {
        if (!(std::isalnum(c) || c == '-' || c == '_' || c == '.')) return {};
    }
    if (raw == "." || raw == ".." || raw.find("..") != std::string_view::npos) return {};
    return std::string(raw);
}

std::unordered_set<std::string> read_proc_mountpoints() {
    std::unordered_set<std::string> mounts;
    std::ifstream ifs("/proc/mounts");
    if (!ifs) return mounts;
    std::string line;
    while (std::getline(ifs, line)) {
        size_t sp1 = line.find(' ');
        if (sp1 == std::string::npos) continue;
        size_t sp2 = line.find(' ', sp1 + 1);
        if (sp2 == std::string::npos) continue;
        std::string raw_mp = line.substr(sp1 + 1, sp2 - sp1 - 1);
        // Unescape \040 (space) in /proc/mounts
        std::string mp;
        mp.reserve(raw_mp.size());
        for (size_t i = 0; i < raw_mp.size(); ++i) {
            if (raw_mp[i] == '\\' && i + 3 < raw_mp.size() && raw_mp.compare(i, 4, "\\040") == 0) {
                mp.push_back(' ');
                i += 3;
            } else {
                mp.push_back(raw_mp[i]);
            }
        }
        mounts.insert(std::move(mp));
    }
    return mounts;
}

int cmd_rclone_list() {
    if (!fm_which_exists("rclone")) {
        std::cout << json({{"ok", true}, {"installed", false}, {"remotes", json::array()}}).dump() << '\n';
        return 0;
    }
    CmdResult r = run_cmd_capture({"rclone", "listremotes"}, 5000, 65536);
    auto mounts = read_proc_mountpoints();
    fs::path cloud_root = fs::path(get_home()) / "Cloud";

    json arr = json::array();
    if (r.exit_code == 0) {
        size_t pos = 0;
        while (pos < r.out.size()) {
            size_t nl = r.out.find('\n', pos);
            std::string_view ln = (nl == std::string::npos) ? std::string_view(r.out).substr(pos) : std::string_view(r.out).substr(pos, nl - pos);
            pos = (nl == std::string::npos) ? r.out.size() : nl + 1;
            std::string name = sanitize_rclone_remote(ln);
            if (name.empty()) continue;
            std::string mp = (cloud_root / name).string();
            arr.push_back({
                {"name", name},
                {"mountPath", mp},
                {"mounted", mounts.count(mp) > 0}
            });
        }
    }
    std::cout << json({{"ok", true}, {"installed", true}, {"remotes", std::move(arr)}}).dump() << '\n';
    return 0;
}

int cmd_rclone_mount(const std::string& raw_remote) {
    if (!fm_which_exists("rclone")) {
        std::cout << json({{"ok", false}, {"error", "rclone not installed (sudo pacman -S rclone)"}}).dump() << '\n';
        return 0;
    }
    std::string name = sanitize_rclone_remote(raw_remote);
    if (name.empty()) {
        std::cout << json({{"ok", false}, {"error", "Invalid rclone remote name"}}).dump() << '\n';
        return 0;
    }
    fs::path mp = fs::path(get_home()) / "Cloud" / name;
    std::error_code ec;
    fs::create_directories(mp, ec);

    auto mounts = read_proc_mountpoints();
    if (mounts.count(mp.string()) > 0) {
        std::cout << json({{"ok", true}, {"remote", name}, {"mountPath", mp.string()}, {"mounted", true}}).dump() << '\n';
        return 0;
    }

    CmdResult r = run_cmd_capture({
        "rclone", "mount", name + ":", mp.string(),
        "--vfs-cache-mode", "writes", "--daemon"
    }, 12000, 65536);

    if (r.exit_code == 0) {
        std::cout << json({{"ok", true}, {"remote", name}, {"mountPath", mp.string()}, {"mounted", true}}).dump() << '\n';
    } else {
        std::cout << json({{"ok", false}, {"remote", name}, {"error", "rclone mount failed"}}).dump() << '\n';
    }
    return 0;
}

int cmd_rclone_unmount(const std::string& raw_remote) {
    std::string name = sanitize_rclone_remote(raw_remote);
    if (name.empty()) {
        std::cout << json({{"ok", false}, {"error", "Invalid rclone remote name"}}).dump() << '\n';
        return 0;
    }
    fs::path mp = fs::path(get_home()) / "Cloud" / name;
    CmdResult r;
    if (fm_which_exists("fusermount3")) {
        r = run_cmd_capture({"fusermount3", "-u", mp.string()}, 8000, 16384);
    } else if (fm_which_exists("fusermount")) {
        r = run_cmd_capture({"fusermount", "-u", mp.string()}, 8000, 16384);
    } else {
        r = run_cmd_capture({"umount", mp.string()}, 8000, 16384);
    }
    if (r.exit_code == 0) {
        std::cout << json({{"ok", true}, {"remote", name}, {"mountPath", mp.string()}, {"mounted", false}}).dump() << '\n';
    } else {
        std::cout << json({{"ok", false}, {"remote", name}, {"error", "Unmount failed (folder busy?)"}}).dump() << '\n';
    }
    return 0;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) return 1;
    std::string_view cmd = argv[1];

    if (cmd == "--list") {
        std::string target = get_home();
        std::string sort_by = "name";
        bool show_hidden = false;
        for (int i = 2; i < argc; ++i) {
            std::string_view a = argv[i];
            if (a == "--sort" && i + 1 < argc) {
                sort_by = argv[++i];
            } else if (a == "--hidden") {
                show_hidden = true;
            } else if (!a.empty() && a[0] != '-') {
                target = std::string(a);
            }
        }
        return cmd_list(target, sort_by, show_hidden);
    }

    if (cmd == "--preview" && argc >= 3) {
        return cmd_preview(argv[2]);
    }

    if (cmd == "--trash" && argc >= 3) {
        std::vector<std::string> paths;
        paths.reserve(static_cast<size_t>(argc - 2));
        for (int i = 2; i < argc; ++i) paths.emplace_back(argv[i]);
        return cmd_trash(paths);
    }

    if (cmd == "--transfer" && argc >= 5) {
        std::string mode = argv[2];
        std::string dest = argv[3];
        std::vector<std::string> srcs;
        srcs.reserve(static_cast<size_t>(argc - 4));
        for (int i = 4; i < argc; ++i) srcs.emplace_back(argv[i]);
        return cmd_transfer(mode, dest, srcs);
    }

    if (cmd == "--save-state" && argc >= 3) {
        return cmd_save_state(argv[2]);
    }

    if (cmd == "--paste-sys" && argc >= 3) {
        return cmd_paste_sys(argv[2]);
    }

    if (cmd == "--copy-uris" && argc >= 3) {
        std::vector<std::string> paths;
        paths.reserve(static_cast<size_t>(argc - 2));
        for (int i = 2; i < argc; ++i) paths.emplace_back(argv[i]);
        return cmd_copy_uris(paths);
    }

    if (cmd == "--copy-content" && argc >= 4) {
        return cmd_copy_content(argv[2], argv[3]);
    }

    if (cmd == "--find-dups" && argc >= 3) {
        return cmd_find_dups(argv[2]);
    }

    if (cmd == "--rclone-list") {
        return cmd_rclone_list();
    }

    if (cmd == "--rclone-mount" && argc >= 3) {
        return cmd_rclone_mount(argv[2]);
    }

    if (cmd == "--rclone-unmount" && argc >= 3) {
        return cmd_rclone_unmount(argv[2]);
    }

    return 1;
}
