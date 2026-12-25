#include <algorithm>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <pwd.h>
#include <sstream>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr size_t MAX_READ_BYTES = 512 * 1024;

std::string trim(std::string_view sv) {
    size_t s = 0;
    while (s < sv.size() && (sv[s] == ' ' || sv[s] == '\t' || sv[s] == '\r' || sv[s] == '\n')) ++s;
    size_t e = sv.size();
    while (e > s && (sv[e - 1] == ' ' || sv[e - 1] == '\t' || sv[e - 1] == '\r' || sv[e - 1] == '\n')) --e;
    return std::string(sv.substr(s, e - s));
}

std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

std::string get_env_str(const char* name) {
    const char* v = std::getenv(name);
    return (v && *v) ? std::string(v) : std::string();
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        return ::access(std::string(exe).c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view path_sv(path_env);
    size_t start = 0;
    std::string full;
    full.reserve(128);
    while (start <= path_sv.size()) {
        size_t colon = path_sv.find(':', start);
        std::string_view dir = (colon == std::string_view::npos)
                               ? path_sv.substr(start)
                               : path_sv.substr(start, colon - start);
        if (!dir.empty()) {
            full.assign(dir);
            if (full.back() != '/') full.push_back('/');
            full.append(exe);
            if (::access(full.c_str(), X_OK) == 0) return true;
        }
        if (colon == std::string_view::npos) break;
        start = colon + 1;
    }
    return false;
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
    std::string err;
};

CmdResult run_cmd(const std::vector<std::string>& args,
                  int timeout_ms,
                  std::string_view stdin_data = {},
                  bool force_c_locale = false) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};
    int in_pipe[2] = {-1, -1};

    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return res;
    }
    if (!stdin_data.empty() && ::pipe2(in_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        if (!stdin_data.empty()) {
            ::dup2(in_pipe[0], STDIN_FILENO);
        } else {
            int dn = ::open("/dev/null", O_RDONLY);
            if (dn >= 0) { ::dup2(dn, STDIN_FILENO); if (dn > 2) ::close(dn); }
        }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(err_pipe[1], STDERR_FILENO);

        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }

        if (force_c_locale) ::setenv("LC_ALL", "C", 1);

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(out_pipe[1]);
    ::close(err_pipe[1]);
    if (in_pipe[0] >= 0) ::close(in_pipe[0]);

    auto set_nonblock = [](int fd) {
        int fl = ::fcntl(fd, F_GETFL, 0);
        if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
    };
    set_nonblock(out_pipe[0]);
    set_nonblock(err_pipe[0]);
    if (in_pipe[1] >= 0) set_nonblock(in_pipe[1]);

    res.out.reserve(16384);
    res.err.reserve(1024);

    size_t in_off = 0;
    bool out_open = true;
    bool err_open = true;
    bool in_open = (in_pipe[1] >= 0);
    bool timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[8192];

    while (out_open || err_open || in_open) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) { timed_out = true; break; }

        struct pollfd pfds[3];
        int nfds = 0;
        int idx_out = -1, idx_err = -1, idx_in = -1;
        if (out_open) { idx_out = nfds; pfds[nfds++] = { out_pipe[0], POLLIN, 0 }; }
        if (err_open) { idx_err = nfds; pfds[nfds++] = { err_pipe[0], POLLIN, 0 }; }
        if (in_open)  { idx_in  = nfds; pfds[nfds++] = { in_pipe[1],  POLLOUT, 0 }; }

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }

        if (idx_in >= 0 && (pfds[idx_in].revents & (POLLOUT | POLLERR | POLLHUP))) {
            ssize_t n = ::write(in_pipe[1], stdin_data.data() + in_off, stdin_data.size() - in_off);
            if (n > 0) {
                in_off += static_cast<size_t>(n);
                if (in_off >= stdin_data.size()) {
                    ::close(in_pipe[1]);
                    in_pipe[1] = -1;
                    in_open = false;
                }
            } else if (n < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) {
                ::close(in_pipe[1]);
                in_pipe[1] = -1;
                in_open = false;
            }
        }
        if (idx_out >= 0 && (pfds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
            if (n > 0) {
                if (res.out.size() < MAX_READ_BYTES) {
                    size_t take = std::min(static_cast<size_t>(n), MAX_READ_BYTES - res.out.size());
                    res.out.append(buf, take);
                }
            } else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                out_open = false;
            }
        }
        if (idx_err >= 0 && (pfds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(err_pipe[0], buf, sizeof(buf));
            if (n > 0) {
                if (res.err.size() < MAX_READ_BYTES) {
                    size_t take = std::min(static_cast<size_t>(n), MAX_READ_BYTES - res.err.size());
                    res.err.append(buf, take);
                }
            } else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                err_open = false;
            }
        }
    }

    ::close(out_pipe[0]);
    ::close(err_pipe[0]);
    if (in_pipe[1] >= 0) ::close(in_pipe[1]);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        res.exit_code = 124;
        res.err = "Command timed out";
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
}

void copy_clipboard_detached(std::string_view text) {
    if (!which_exists("wl-copy")) return;
    int pfd[2];
    if (::pipe2(pfd, O_CLOEXEC) != 0) return;

    pid_t p1 = ::fork();
    if (p1 < 0) { ::close(pfd[0]); ::close(pfd[1]); return; }
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        ::dup2(pfd[0], STDIN_FILENO);
        int dn = ::open("/dev/null", O_WRONLY);
        if (dn >= 0) {
            ::dup2(dn, STDOUT_FILENO);
            ::dup2(dn, STDERR_FILENO);
            if (dn > 2) ::close(dn);
        }
        ::close(pfd[0]);
        ::close(pfd[1]);
        char* argv[] = { const_cast<char*>("wl-copy"), nullptr };
        ::execvp("wl-copy", argv);
        ::_exit(127);
    }

    ::close(pfd[0]);
    const char* ptr = text.data();
    size_t left = text.size();
    while (left > 0) {
        ssize_t n = ::write(pfd[1], ptr, left);
        if (n < 0) { if (errno == EINTR) continue; break; }
        ptr += n;
        left -= static_cast<size_t>(n);
    }
    ::close(pfd[1]);
    int st = 0;
    while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
}

fs::path cfg_path() {
    return fs::path(get_home()) / ".config" / "quickshell" / "devx-screentools.json";
}

fs::path lock_path() {
    return fs::path(get_home()) / ".config" / "quickshell" / ".devx-screentools.lock";
}

json load_cfg() {
    std::ifstream f(cfg_path());
    if (!f) return json::object();
    std::string raw((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    auto parsed = json::parse(raw, nullptr, false);
    return parsed.is_object() ? parsed : json::object();
}

bool save_cfg_atomic(const json& data) {
    std::error_code ec;
    fs::path target = cfg_path();
    fs::create_directories(target.parent_path(), ec);

    int lfd = ::open(lock_path().c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lfd >= 0) ::flock(lfd, LOCK_EX);

    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(getpid());
    std::string payload = data.dump() + "\n";

    bool ok = false;
    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd >= 0) {
        const char* p = payload.data();
        size_t left = payload.size();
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
        if (ok) ::fsync(fd);
        ::close(fd);
        if (ok) {
            fs::rename(tmp, target, ec);
            if (ec) {
                ::unlink(tmp.c_str());
                ok = false;
            }
        } else {
            ::unlink(tmp.c_str());
        }
    }

    if (lfd >= 0) {
        ::flock(lfd, LOCK_UN);
        ::close(lfd);
    }
    return ok;
}

std::vector<std::string> detect_tesseract_langs(bool has_tesseract) {
    std::vector<std::string> langs;
    if (!has_tesseract) return langs;

    // Fast path: native scan of /usr/share/tessdata/*.traineddata (0 forks!)
    std::error_code ec;
    const char* tess_env = std::getenv("TESSDATA_PREFIX");
    fs::path tess_dir = (tess_env && *tess_env) ? fs::path(tess_env) : fs::path("/usr/share/tessdata");
    if (fs::is_directory(tess_dir, ec)) {
        for (const auto& entry : fs::directory_iterator(tess_dir, ec)) {
            auto p = entry.path();
            if (p.extension() == ".traineddata") {
                std::string stem = p.stem().string();
                if (!stem.empty() && stem != "osd") langs.push_back(std::move(stem));
            }
        }
        std::sort(langs.begin(), langs.end());
    }

    if (langs.empty()) {
        auto r = run_cmd({"tesseract", "--list-langs"}, 4000, {}, true);
        if (r.exit_code == 0) {
            std::istringstream iss(r.out);
            std::string ln;
            bool first = true;
            while (std::getline(iss, ln)) {
                if (first) { first = false; continue; }
                std::string t = trim(ln);
                if (!t.empty() && t != "osd") langs.push_back(std::move(t));
            }
        }
    }
    return langs;
}

json cmd_caps() {
    bool has_hp = which_exists("hyprpicker");
    bool has_grim = which_exists("grim");
    bool has_slurp = which_exists("slurp");
    bool has_tess = which_exists("tesseract");
    bool has_trans = which_exists("trans");
    bool has_wlcopy = which_exists("wl-copy");

    auto langs = detect_tesseract_langs(has_tess);
    json cfg = load_cfg();

    std::string trans_cmd;
    if (cfg.contains("translateCmd") && cfg["translateCmd"].is_string()) {
        trans_cmd = cfg["translateCmd"].get<std::string>();
    }
    if (trans_cmd.empty()) trans_cmd = trim(get_env_str("DEVX_TRANSLATE_CMD"));

    json history = (cfg.contains("history") && cfg["history"].is_array()) ? cfg["history"] : json::array();
    std::string last_lang = (cfg.contains("lastOcrLang") && cfg["lastOcrLang"].is_string())
                            ? cfg["lastOcrLang"].get<std::string>() : std::string();

    return {
        {"ok", true},
        {"hyprpicker", has_hp},
        {"grim", has_grim},
        {"slurp", has_slurp},
        {"tesseract", has_tess},
        {"trans", has_trans},
        {"wlCopy", has_wlcopy},
        {"langs", langs},
        {"translateCmd", trans_cmd},
        {"history", history},
        {"lastOcrLang", last_lang}
    };
}

json cmd_pick() {
    if (!which_exists("hyprpicker")) {
        return {{"ok", false}, {"error", "hyprpicker not installed (sudo pacman -S hyprpicker)"}};
    }
    auto r = run_cmd({"hyprpicker", "-n", "-f", "hex"}, 45000, {}, true);
    std::string hex = trim(r.out);
    if (r.exit_code != 0 || hex.size() < 7 || hex[0] != '#') {
        return {{"ok", false}, {"error", r.exit_code != 0 ? "Cancelled" : "Invalid color output"}};
    }
    hex = hex.substr(0, 7);
    std::transform(hex.begin(), hex.end(), hex.begin(), [](unsigned char c) { return static_cast<char>(std::toupper(c)); });
    copy_clipboard_detached(hex);
    return {{"ok", true}, {"hex", hex}};
}

json cmd_ocr(const std::string& lang_arg) {
    for (const char* tool : {"grim", "slurp", "tesseract"}) {
        if (!which_exists(tool)) {
            return {{"ok", false}, {"error", std::string(tool) + " not installed"}};
        }
    }

    auto sr = run_cmd({"slurp"}, 60000, {}, true);
    std::string geom = trim(sr.out);
    if (sr.exit_code != 0 || geom.empty()) {
        return {{"ok", false}, {"error", "Selection cancelled"}};
    }

    std::string use_lang = trim(lang_arg);
    if (use_lang.empty()) use_lang = "eng";

    // Direct pipeline: grim -g <geom> - | tesseract stdin stdout -l <lang> (0 temp files!)
    int img_pipe[2], out_pipe[2], err_pipe[2];
    if (::pipe2(img_pipe, O_CLOEXEC) != 0) return {{"ok", false}, {"error", "pipe failed"}};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) { ::close(img_pipe[0]); ::close(img_pipe[1]); return {{"ok", false}, {"error", "pipe failed"}}; }
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(img_pipe[0]); ::close(img_pipe[1]);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        return {{"ok", false}, {"error", "pipe failed"}};
    }

    pid_t p_grim = ::fork();
    if (p_grim == 0) {
        ::setpgid(0, 0);
        int dn = ::open("/dev/null", O_RDWR);
        if (dn >= 0) { ::dup2(dn, STDIN_FILENO); ::dup2(dn, STDERR_FILENO); if (dn > 2) ::close(dn); }
        ::dup2(img_pipe[1], STDOUT_FILENO);
        ::close(img_pipe[0]); ::close(img_pipe[1]);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        char* argv[] = {
            const_cast<char*>("grim"),
            const_cast<char*>("-g"),
            const_cast<char*>(geom.c_str()),
            const_cast<char*>("-"),
            nullptr
        };
        ::execvp("grim", argv);
        ::_exit(127);
    }

    pid_t p_tess = ::fork();
    if (p_tess == 0) {
        ::setpgid(0, 0);
        ::dup2(img_pipe[0], STDIN_FILENO);
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(err_pipe[1], STDERR_FILENO);
        ::close(img_pipe[0]); ::close(img_pipe[1]);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        char* argv[] = {
            const_cast<char*>("tesseract"),
            const_cast<char*>("stdin"),
            const_cast<char*>("stdout"),
            const_cast<char*>("-l"),
            const_cast<char*>(use_lang.c_str()),
            nullptr
        };
        ::execvp("tesseract", argv);
        ::_exit(127);
    }

    ::close(img_pipe[0]); ::close(img_pipe[1]);
    ::close(out_pipe[1]); ::close(err_pipe[1]);

    auto set_nb = [](int fd) {
        int fl = ::fcntl(fd, F_GETFL, 0);
        if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
    };
    set_nb(out_pipe[0]);
    set_nb(err_pipe[0]);

    std::string out_s, err_s;
    out_s.reserve(16384);
    err_s.reserve(1024);
    bool out_open = true, err_open = true, timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(30);
    char buf[8192];

    while (out_open || err_open) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) { timed_out = true; break; }

        struct pollfd pfds[2];
        int nfds = 0, io = -1, ie = -1;
        if (out_open) { io = nfds; pfds[nfds++] = { out_pipe[0], POLLIN, 0 }; }
        if (err_open) { ie = nfds; pfds[nfds++] = { err_pipe[0], POLLIN, 0 }; }
        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }

        if (io >= 0 && (pfds[io].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
            if (n > 0) {
                if (out_s.size() < MAX_READ_BYTES) out_s.append(buf, std::min(static_cast<size_t>(n), MAX_READ_BYTES - out_s.size()));
            } else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) out_open = false;
        }
        if (ie >= 0 && (pfds[ie].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = ::read(err_pipe[0], buf, sizeof(buf));
            if (n > 0) {
                if (err_s.size() < MAX_READ_BYTES) err_s.append(buf, std::min(static_cast<size_t>(n), MAX_READ_BYTES - err_s.size()));
            } else if (n == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) err_open = false;
        }
    }

    ::close(out_pipe[0]);
    ::close(err_pipe[0]);

    if (timed_out) {
        if (p_grim > 0) ::kill(-p_grim, SIGKILL);
        if (p_tess > 0) ::kill(-p_tess, SIGKILL);
    }
    int st_g = 0, st_t = 0;
    if (p_grim > 0) while (::waitpid(p_grim, &st_g, 0) < 0 && errno == EINTR) {}
    if (p_tess > 0) while (::waitpid(p_tess, &st_t, 0) < 0 && errno == EINTR) {}

    if (timed_out) return {{"ok", false}, {"error", "OCR timed out"}};
    int g_code = WIFEXITED(st_g) ? WEXITSTATUS(st_g) : 1;
    int t_code = WIFEXITED(st_t) ? WEXITSTATUS(st_t) : 1;
    if (g_code != 0) return {{"ok", false}, {"error", "grim failed"}};
    if (t_code != 0) {
        std::string e = trim(err_s);
        if (e.size() > 160) e.resize(160);
        return {{"ok", false}, {"error", e.empty() ? "tesseract failed" : e}};
    }
    return {{"ok", true}, {"text", trim(out_s)}, {"lang", use_lang}};
}

bool shlex_split(std::string_view input, std::vector<std::string>& out, std::string& err_msg) {
    out.clear();
    std::string cur;
    bool in_token = false;
    bool in_sq = false;
    bool in_dq = false;

    for (size_t i = 0; i < input.size(); ++i) {
        char c = input[i];
        if (in_sq) {
            if (c == '\'') in_sq = false;
            else cur.push_back(c);
        } else if (in_dq) {
            if (c == '"') in_dq = false;
            else if (c == '\\' && i + 1 < input.size()) cur.push_back(input[++i]);
            else cur.push_back(c);
        } else {
            if (c == ' ' || c == '\t' || c == '\r' || c == '\n') {
                if (in_token) { out.push_back(std::move(cur)); cur.clear(); in_token = false; }
            } else if (c == '\'') {
                in_sq = true; in_token = true;
            } else if (c == '"') {
                in_dq = true; in_token = true;
            } else if (c == '\\' && i + 1 < input.size()) {
                cur.push_back(input[++i]); in_token = true;
            } else {
                cur.push_back(c); in_token = true;
            }
        }
    }
    if (in_sq || in_dq) {
        err_msg = "No closing quotation";
        return false;
    }
    if (in_token) out.push_back(std::move(cur));
    return !out.empty();
}

void replace_all(std::string& s, std::string_view from, std::string_view to) {
    size_t pos = 0;
    while ((pos = s.find(from, pos)) != std::string::npos) {
        s.replace(pos, from.size(), to);
        pos += to.size();
    }
}

json cmd_translate_stdin() {
    std::string line;
    std::getline(std::cin, line);
    auto data = json::parse(trim(line), nullptr, false);
    if (!data.is_object()) return {{"ok", false}, {"error", "Invalid translate payload"}};

    std::string text = data.contains("text") && data["text"].is_string() ? trim(data["text"].get<std::string>()) : "";
    std::string target = data.contains("target") && data["target"].is_string() ? trim(data["target"].get<std::string>()) : "ru";
    if (target.empty()) target = "ru";
    std::string custom_cmd = data.contains("customCmd") && data["customCmd"].is_string() ? trim(data["customCmd"].get<std::string>()) : "";
    if (custom_cmd.empty()) custom_cmd = trim(get_env_str("DEVX_TRANSLATE_CMD"));

    if (text.empty()) return {{"ok", false}, {"error", "No text to translate"}};

    if (!custom_cmd.empty()) {
        std::vector<std::string> argv;
        std::string err_msg;
        if (!shlex_split(custom_cmd, argv, err_msg)) {
            return {{"ok", false}, {"error", "Bad custom command: " + err_msg}};
        }
        // Substitute {target} and {text} safely per token AFTER shlex_split
        bool text_in_arg = false;
        for (auto& tok : argv) {
            replace_all(tok, "{target}", target);
            if (tok.find("{text}") != std::string::npos) {
                replace_all(tok, "{text}", text);
                text_in_arg = true;
            }
        }
        auto r = run_cmd(argv, 25000, text_in_arg ? std::string_view{} : std::string_view(text));
        if (r.exit_code == 0) return {{"ok", true}, {"translated", trim(r.out)}};
        std::string e = trim(r.err);
        if (e.size() > 160) e.resize(160);
        return {{"ok", false}, {"error", e.empty() ? "Custom translator failed" : e}};
    }

    if (which_exists("trans")) {
        auto r = run_cmd({"trans", "-b", ":" + target}, 25000, text);
        if (r.exit_code == 0) return {{"ok", true}, {"translated", trim(r.out)}};
        std::string e = trim(r.err);
        if (e.size() > 160) e.resize(160);
        return {{"ok", false}, {"error", e.empty() ? "trans failed" : e}};
    }

    return {{"ok", false}, {"error", "trans not installed (sudo pacman -S translate-shell) — or configure a custom CLI translator above"}};
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string_view cmd = (argc >= 2) ? std::string_view(argv[1]) : std::string_view("caps");

    if (cmd == "caps") {
        std::cout << cmd_caps().dump() << '\n';
        return 0;
    }
    if (cmd == "pick") {
        std::cout << cmd_pick().dump() << '\n';
        return 0;
    }
    if (cmd == "ocr") {
        std::string lang = (argc >= 3) ? std::string(argv[2]) : "eng";
        std::cout << cmd_ocr(lang).dump() << '\n';
        return 0;
    }
    if (cmd == "translate-stdin") {
        std::cout << cmd_translate_stdin().dump() << '\n';
        return 0;
    }
    if (cmd == "copy-stdin") {
        std::string line;
        std::getline(std::cin, line);
        auto data = json::parse(trim(line), nullptr, false);
        if (data.is_object()) {
            std::string txt = data.contains("text") && data["text"].is_string() ? data["text"].get<std::string>() : "";
            copy_clipboard_detached(txt);
            std::cout << "{\"ok\":true}\n";
        } else {
            std::cout << "{\"ok\":false}\n";
        }
        return 0;
    }
    if (cmd == "save-config-stdin") {
        std::string line;
        std::getline(std::cin, line);
        auto data = json::parse(trim(line), nullptr, false);
        if (data.is_object()) {
            json cfg = load_cfg();
            for (const char* k : {"translateCmd", "history", "lastOcrLang"}) {
                if (data.contains(k)) cfg[k] = data[k];
            }
            bool ok = save_cfg_atomic(cfg);
            std::cout << json({{"ok", ok}}).dump() << '\n';
        } else {
            std::cout << "{\"ok\":false}\n";
        }
        return 0;
    }

    std::cout << json({{"ok", false}, {"error", "Unknown command: " + std::string(cmd)}}).dump() << '\n';
    return 0;
}
