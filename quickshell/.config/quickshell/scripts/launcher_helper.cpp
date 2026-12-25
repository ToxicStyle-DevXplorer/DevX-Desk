#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <csignal>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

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

std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return sv;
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
        } else if ((c & 0xE0) == 0xC0 && i + 1 < n && (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80 && c >= 0xC2) {
            out.append(raw.substr(i, 2));
            i += 2;
        } else if ((c & 0xF0) == 0xE0 && i + 2 < n &&
                   (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80 &&
                   (static_cast<unsigned char>(raw[i + 2]) & 0xC0) == 0x80) {
            out.append(raw.substr(i, 3));
            i += 3;
        } else if ((c & 0xF8) == 0xF0 && i + 3 < n &&
                   (static_cast<unsigned char>(raw[i + 1]) & 0xC0) == 0x80 &&
                   (static_cast<unsigned char>(raw[i + 2]) & 0xC0) == 0x80 &&
                   (static_cast<unsigned char>(raw[i + 3]) & 0xC0) == 0x80 && c <= 0xF4) {
            out.append(raw.substr(i, 4));
            i += 4;
        } else {
            ++i;
        }
    }
    return out;
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        return ::access(std::string(exe).c_str(), X_OK) == 0;
    }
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

bool is_field_code_char(char c) {
    switch (c) {
        case 'f': case 'F': case 'u': case 'U':
        case 'd': case 'D': case 'n': case 'N':
        case 'i': case 'c': case 'k': case 'v': case 'm':
            return true;
        default:
            return false;
    }
}

bool is_env_assignment(std::string_view s) {
    size_t eq = s.find('=');
    if (eq == std::string_view::npos || eq == 0) return false;
    unsigned char c0 = static_cast<unsigned char>(s[0]);
    if (!std::isalpha(c0) && c0 != '_') return false;
    for (size_t i = 1; i < eq; ++i) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        if (!std::isalnum(c) && c != '_') return false;
    }
    return true;
}

std::vector<std::string> shlex_split_fast(std::string_view raw) {
    std::vector<std::string> toks;
    toks.reserve(8);
    std::string cur;
    bool in_tok = false;
    bool in_single = false;
    bool in_double = false;

    for (size_t i = 0; i < raw.size(); ++i) {
        char c = raw[i];
        if (in_single) {
            if (c == '\'') {
                in_single = false;
            } else {
                cur.push_back(c);
            }
            continue;
        }
        if (in_double) {
            if (c == '"') {
                in_double = false;
            } else if (c == '\\' && i + 1 < raw.size()) {
                char nx = raw[i + 1];
                if (nx == '"' || nx == '\\' || nx == '$' || nx == '`') {
                    cur.push_back(nx);
                    ++i;
                } else {
                    cur.push_back(c);
                }
            } else {
                cur.push_back(c);
            }
            continue;
        }
        if (std::isspace(static_cast<unsigned char>(c))) {
            if (in_tok) {
                toks.push_back(std::move(cur));
                cur.clear();
                in_tok = false;
            }
        } else if (c == '\'') {
            in_single = true;
            in_tok = true;
        } else if (c == '"') {
            in_double = true;
            in_tok = true;
        } else if (c == '\\' && i + 1 < raw.size()) {
            cur.push_back(raw[++i]);
            in_tok = true;
        } else {
            cur.push_back(c);
            in_tok = true;
        }
    }
    if (in_tok) toks.push_back(std::move(cur));
    return toks;
}

std::vector<std::string> parse_exec(std::string_view raw) {
    auto toks = shlex_split_fast(raw);
    std::vector<std::string> argv;
    argv.reserve(toks.size() + 1);

    for (const auto& t : toks) {
        if (t.size() == 2 && t[0] == '%' && is_field_code_char(t[1])) continue;
        std::string cleaned;
        cleaned.reserve(t.size());
        for (size_t i = 0; i < t.size(); ++i) {
            if (t[i] == '%' && i + 1 < t.size()) {
                if (t[i + 1] == '%') {
                    cleaned.push_back('%');
                    ++i;
                    continue;
                }
                if (is_field_code_char(t[i + 1])) {
                    ++i;
                    continue;
                }
            }
            cleaned.push_back(t[i]);
        }
        if (!cleaned.empty()) argv.push_back(std::move(cleaned));
    }

    if (!argv.empty() && is_env_assignment(argv[0])) {
        argv.insert(argv.begin(), "env");
    }
    return argv;
}

bool atomic_write_file(const fs::path& target, std::string_view content) {
    std::error_code ec;
    if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);
    std::string tmp = target.string() + ".tmp." + std::to_string(::getpid());
    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) return false;
    const char* p = content.data();
    size_t left = content.size();
    bool ok = true;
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
    if (!ok || ::rename(tmp.c_str(), target.c_str()) != 0) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
}

std::vector<fs::path> collect_xdg_app_dirs() {
    std::string home = get_home();
    std::vector<fs::path> raw_dirs;
    const char* xdg_home = std::getenv("XDG_DATA_HOME");
    if (xdg_home && *xdg_home) raw_dirs.push_back(fs::path(xdg_home) / "applications");
    else raw_dirs.push_back(fs::path(home) / ".local" / "share" / "applications");

    const char* xdg_dirs = std::getenv("XDG_DATA_DIRS");
    std::string_view dirs_sv = (xdg_dirs && *xdg_dirs) ? xdg_dirs : "/usr/local/share:/usr/share";
    while (!dirs_sv.empty()) {
        size_t pos = dirs_sv.find(':');
        std::string_view part = (pos == std::string_view::npos) ? dirs_sv : dirs_sv.substr(0, pos);
        if (!part.empty()) raw_dirs.push_back(fs::path(std::string(part)) / "applications");
        if (pos == std::string_view::npos) break;
        dirs_sv.remove_prefix(pos + 1);
    }

    raw_dirs.push_back(fs::path(home) / ".local" / "share" / "flatpak" / "exports" / "share" / "applications");
    raw_dirs.push_back(fs::path("/var/lib/flatpak/exports/share/applications"));

    std::vector<fs::path> dirs;
    std::unordered_set<std::string> seen;
    for (const auto& d : raw_dirs) {
        std::error_code ec;
        if (!fs::is_directory(d, ec)) continue;
        fs::path can = fs::canonical(d, ec);
        std::string key = ec ? d.string() : can.string();
        if (seen.insert(key).second) dirs.push_back(ec ? d : can);
    }
    return dirs;
}

std::string compute_dirs_signature(const std::vector<fs::path>& dirs) {
    std::string sig;
    sig.reserve(512);
    char buf[64];
    for (const auto& d : dirs) {
        struct stat st {};
        if (::stat(d.c_str(), &st) == 0) {
            std::snprintf(buf, sizeof(buf), "%lld.%09ld;",
                          static_cast<long long>(st.st_mtim.tv_sec),
                          static_cast<long>(st.st_mtim.tv_nsec));
            sig.append(d.string());
            sig.push_back('=');
            sig.append(buf);
        }
        std::error_code ec;
        for (const auto& de : fs::directory_iterator(d, fs::directory_options::skip_permission_denied, ec)) {
            std::error_code ec2;
            if (de.is_directory(ec2)) {
                struct stat sst {};
                if (::stat(de.path().c_str(), &sst) == 0) {
                    std::snprintf(buf, sizeof(buf), "%lld.%09ld;",
                                  static_cast<long long>(sst.st_mtim.tv_sec),
                                  static_cast<long>(sst.st_mtim.tv_nsec));
                    sig.append(de.path().string());
                    sig.push_back('=');
                    sig.append(buf);
                }
            }
        }
    }
    return sig;
}

struct AppEntry {
    std::string name;
    std::string name_lower;
    std::string exec_str;
    std::vector<std::string> argv;
    std::string icon;
    std::string comment;
    bool terminal = false;
};

int cmd_scan_apps(bool no_cache) {
    auto dirs = collect_xdg_app_dirs();
    std::string sig = compute_dirs_signature(dirs);
    fs::path cache_path = fs::path(get_home()) / ".cache" / "devx-launcher-apps.json";

    if (!no_cache) {
        std::ifstream ifs(cache_path, std::ios::binary);
        if (ifs) {
            std::string raw((std::istreambuf_iterator<char>(ifs)), std::istreambuf_iterator<char>());
            json cached = json::parse(raw, nullptr, false);
            if (!cached.is_discarded() && cached.is_object() &&
                cached.value("sig", std::string()) == sig &&
                cached.contains("apps") && cached["apps"].is_array()) {
                std::cout << cached["apps"].dump() << '\n';
                return 0;
            }
        }
    }

    std::unordered_set<std::string> seen_names;
    seen_names.reserve(256);
    std::vector<AppEntry> apps;
    apps.reserve(256);

    for (const auto& d : dirs) {
        std::error_code ec;
        fs::recursive_directory_iterator it(d, fs::directory_options::skip_permission_denied, ec);
        if (ec) continue;
        for (const auto& de : it) {
            if (!de.is_regular_file(ec) && !de.is_symlink(ec)) continue;
            fs::path fp = de.path();
            if (fp.extension() != ".desktop") continue;
            std::string fname = fp.filename().string();
            if (!seen_names.insert(fname).second) continue;

            std::ifstream fh(fp, std::ios::binary);
            if (!fh) continue;

            bool in_de = false;
            std::string type_v, no_display, hidden_v, name_v, exec_v, icon_v, comment_v, generic_v, terminal_v;
            std::string line;
            while (std::getline(fh, line)) {
                std::string_view sv = trim_sv(line);
                if (sv.empty() || sv[0] == '#') continue;
                if (sv[0] == '[') {
                    if (in_de) break;
                    in_de = (sv == "[Desktop Entry]");
                    continue;
                }
                if (!in_de) continue;
                size_t eq = sv.find('=');
                if (eq == std::string_view::npos) continue;
                std::string_view k = trim_sv(sv.substr(0, eq));
                std::string_view v = trim_sv(sv.substr(eq + 1));

                if (k == "Type" && type_v.empty()) type_v = std::string(v);
                else if (k == "NoDisplay" && no_display.empty()) no_display = std::string(v);
                else if (k == "Hidden" && hidden_v.empty()) hidden_v = std::string(v);
                else if (k == "Name" && name_v.empty()) name_v = std::string(v);
                else if (k == "Exec" && exec_v.empty()) exec_v = std::string(v);
                else if (k == "Icon" && icon_v.empty()) icon_v = std::string(v);
                else if (k == "Comment" && comment_v.empty()) comment_v = std::string(v);
                else if (k == "GenericName" && generic_v.empty()) generic_v = std::string(v);
                else if (k == "Terminal" && terminal_v.empty()) terminal_v = std::string(v);
            }

            if (type_v != "Application") continue;
            if (to_lower_ascii(no_display) == "true" || to_lower_ascii(hidden_v) == "true") continue;
            if (name_v.empty() || exec_v.empty()) continue;

            auto argv = parse_exec(exec_v);
            if (argv.empty()) continue;

            AppEntry e;
            e.name = sanitize_utf8(name_v);
            e.name_lower = to_lower_ascii(e.name);
            std::string joined_exec;
            for (size_t ai = 0; ai < argv.size(); ++ai) {
                if (ai > 0) joined_exec.push_back(' ');
                argv[ai] = sanitize_utf8(argv[ai]);
                joined_exec.append(argv[ai]);
            }
            e.exec_str = std::move(joined_exec);
            e.argv = std::move(argv);
            e.icon = sanitize_utf8(icon_v);
            e.comment = sanitize_utf8(!generic_v.empty() ? generic_v : comment_v);
            e.terminal = (to_lower_ascii(terminal_v) == "true");
            apps.push_back(std::move(e));
        }
    }

    std::sort(apps.begin(), apps.end(), [](const AppEntry& a, const AppEntry& b) {
        return a.name_lower < b.name_lower;
    });

    json arr = json::array();
    for (const auto& a : apps) {
        arr.push_back({
            {"name", a.name},
            {"exec", a.exec_str},
            {"argv", a.argv},
            {"icon", a.icon},
            {"comment", a.comment},
            {"terminal", a.terminal}
        });
    }

    std::string arr_dump = arr.dump();
    json cache_obj = {{"sig", sig}, {"apps", std::move(arr)}};
    atomic_write_file(cache_path, cache_obj.dump());

    std::cout << arr_dump << '\n';
    return 0;
}

int cmd_launch_term(const std::vector<std::string>& app_argv) {
    if (app_argv.empty()) return 1;
    std::vector<std::string> candidates;
    candidates.reserve(10);
    const char* term_env = std::getenv("TERMINAL");
    if (term_env && *term_env) candidates.emplace_back(term_env);
    static constexpr const char* kTerms[] = {
        "kitty", "foot", "alacritty", "wezterm", "ghostty",
        "konsole", "gnome-terminal", "xfce4-terminal", "xterm"
    };
    for (const char* t : kTerms) candidates.emplace_back(t);

    std::string chosen;
    for (const auto& t : candidates) {
        if (which_exists(t)) {
            chosen = t;
            break;
        }
    }
    if (chosen.empty()) return 1;

    std::vector<std::string> cmd;
    cmd.reserve(app_argv.size() + 3);
    cmd.push_back(chosen);
    std::string base = fs::path(chosen).filename().string();
    if (base == "foot" || base == "gnome-terminal") {
        cmd.push_back("--");
    } else if (base == "wezterm") {
        cmd.push_back("start");
        cmd.push_back("--");
    } else {
        cmd.push_back("-e");
    }
    for (const auto& a : app_argv) cmd.push_back(a);

    std::vector<char*> argv;
    argv.reserve(cmd.size() + 1);
    for (auto& s : cmd) argv.push_back(s.data());
    argv.push_back(nullptr);

    ::setsid();
    ::execvp(argv[0], argv.data());
    return 127;
}

int cmd_copy_text(std::string_view text) {
    std::vector<std::string> args;
    if (which_exists("wl-copy")) args = {"wl-copy"};
    else if (which_exists("xclip")) args = {"xclip", "-selection", "clipboard"};
    else if (which_exists("xsel")) args = {"xsel", "-bi"};
    else return 1;

    int pipefd[2];
    if (::pipe2(pipefd, O_CLOEXEC) != 0) return 1;

    pid_t p1 = ::fork();
    if (p1 < 0) {
        ::close(pipefd[0]);
        ::close(pipefd[1]);
        return 1;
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
        for (auto& s : args) argv.push_back(s.data());
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(pipefd[0]);
    const char* ptr = text.data();
    size_t left = text.size();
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
    return 0;
}

int cmd_save_state(const std::string& path_raw, const std::string& mode) {
    if (mode != "list" && mode != "cards" && mode != "flow") return 1;
    json j = {{"appViewMode", mode}};
    return atomic_write_file(fs::path(expand_user(path_raw)), j.dump()) ? 0 : 1;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) return 1;
    std::string_view cmd = argv[1];

    if (cmd == "scan-apps") {
        bool no_cache = false;
        for (int i = 2; i < argc; ++i) {
            if (std::string_view(argv[i]) == "--no-cache") no_cache = true;
        }
        return cmd_scan_apps(no_cache);
    }

    if (cmd == "launch-term" && argc >= 3) {
        std::vector<std::string> app_argv;
        app_argv.reserve(static_cast<size_t>(argc - 2));
        for (int i = 2; i < argc; ++i) app_argv.emplace_back(argv[i]);
        return cmd_launch_term(app_argv);
    }

    if (cmd == "copy-text" && argc >= 3) {
        return cmd_copy_text(argv[2]);
    }

    if (cmd == "save-state" && argc >= 4) {
        return cmd_save_state(argv[2], argv[3]);
    }

    return 1;
}
