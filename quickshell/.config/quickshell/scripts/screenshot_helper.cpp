#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <csignal>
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
#include <pwd.h>
#include <string>
#include <string_view>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

constexpr const char* FREEZE_IMG = "/tmp/devx-shot-freeze.png";
constexpr const char* META_JSON = "/tmp/devx-shot-meta.json";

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

std::string get_env_str(const char* name, const char* def) {
    const char* v = std::getenv(name);
    return (v && *v) ? std::string(v) : std::string(def);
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
};

CmdResult run_cmd(const std::vector<std::string>& args,
                  int timeout_ms,
                  std::string_view stdin_data = {},
                  const std::string& stdin_file = {},
                  bool capture_stdout = true) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2] = {-1, -1};
    int in_pipe[2] = {-1, -1};

    if (capture_stdout && ::pipe2(out_pipe, O_CLOEXEC) != 0) return res;
    if (!stdin_data.empty() && ::pipe2(in_pipe, O_CLOEXEC) != 0) {
        if (out_pipe[0] >= 0) { ::close(out_pipe[0]); ::close(out_pipe[1]); }
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        if (out_pipe[0] >= 0) { ::close(out_pipe[0]); ::close(out_pipe[1]); }
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);

        if (!stdin_data.empty()) {
            ::dup2(in_pipe[0], STDIN_FILENO);
        } else if (!stdin_file.empty()) {
            int ffd = ::open(stdin_file.c_str(), O_RDONLY);
            if (ffd >= 0) {
                ::dup2(ffd, STDIN_FILENO);
                if (ffd > 2) ::close(ffd);
            } else if (devnull >= 0) {
                ::dup2(devnull, STDIN_FILENO);
            }
        } else if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
        }

        if (capture_stdout) {
            ::dup2(out_pipe[1], STDOUT_FILENO);
        } else if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
        }
        if (devnull >= 0) {
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }

        if (out_pipe[0] >= 0) { ::close(out_pipe[0]); ::close(out_pipe[1]); }
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }

        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    if (out_pipe[1] >= 0) ::close(out_pipe[1]);
    if (in_pipe[0] >= 0) ::close(in_pipe[0]);

    if (in_pipe[1] >= 0) {
        const char* p = stdin_data.data();
        size_t left = stdin_data.size();
        while (left > 0) {
            ssize_t n = ::write(in_pipe[1], p, left);
            if (n < 0) {
                if (errno == EINTR) continue;
                break;
            }
            p += n;
            left -= static_cast<size_t>(n);
        }
        ::close(in_pipe[1]);
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    bool timed_out = false;

    if (capture_stdout && out_pipe[0] >= 0) {
        int fl = ::fcntl(out_pipe[0], F_GETFL, 0);
        if (fl >= 0) ::fcntl(out_pipe[0], F_SETFL, fl | O_NONBLOCK);
        res.out.reserve(4096);
        char buf[4096];
        for (;;) {
            auto now = std::chrono::steady_clock::now();
            int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
            if (rem <= 0) { timed_out = true; break; }
            struct pollfd pfd { out_pipe[0], POLLIN, 0 };
            int pr = ::poll(&pfd, 1, rem);
            if (pr < 0) { if (errno == EINTR) continue; break; }
            if (pr == 0) { timed_out = true; break; }
            if (pfd.revents & (POLLIN | POLLHUP | POLLERR)) {
                ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
                if (n > 0) res.out.append(buf, static_cast<size_t>(n));
                else if (n == 0) break;
                else if (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) break;
            }
        }
        ::close(out_pipe[0]);
    } else {
        for (;;) {
            int st = 0;
            pid_t w = ::waitpid(pid, &st, WNOHANG);
            if (w == pid) {
                if (WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
                return res;
            }
            if (w < 0) return res;
            auto now = std::chrono::steady_clock::now();
            if (now >= deadline) { timed_out = true; break; }
            ::poll(nullptr, 0, 10);
        }
    }

    if (timed_out) ::kill(-pid, SIGKILL);
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
}

void spawn_detached(const std::vector<std::string>& args, const std::string& unlink_after = {}) {
    if (args.empty()) return;
    pid_t p1 = ::fork();
    if (p1 < 0) return;
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        if (unlink_after.empty()) {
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
            ::_exit(127);
        } else {
            run_cmd(args, 3000, {}, {}, false);
            ::unlink(unlink_after.c_str());
            ::_exit(0);
        }
    }
    int st = 0;
    while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
}

void notify_detached(const std::string& title,
                     const std::string& body,
                     const std::string& icon = {},
                     const std::string& unlink_after = {}) {
    if (get_env_str("DEVX_SHOT_NOTIFY", "1") == "0") {
        if (!unlink_after.empty()) ::unlink(unlink_after.c_str());
        return;
    }
    if (!which_exists("notify-send")) {
        if (!unlink_after.empty()) ::unlink(unlink_after.c_str());
        return;
    }
    std::vector<std::string> cmd = {"notify-send", "-a", "DevX-Screenshot"};
    std::error_code ec;
    if (!icon.empty() && fs::exists(icon, ec)) {
        cmd.push_back("-i");
        cmd.push_back(icon);
    }
    cmd.push_back(title);
    cmd.push_back(body);
    spawn_detached(cmd, unlink_after);
}

void play_shutter_sound_detached() {
    if (get_env_str("DEVX_SHOT_SOUND", "0") != "1") return;
    static constexpr const char* sounds[] = {
        "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga",
        "/usr/share/sounds/freedesktop/stereo/screen-capture.oga"
    };
    std::error_code ec;
    for (const char* snd : sounds) {
        if (fs::exists(snd, ec)) {
            if (which_exists("paplay")) {
                spawn_detached({"paplay", snd});
                return;
            }
            if (which_exists("pw-play")) {
                spawn_detached({"pw-play", snd});
                return;
            }
        }
    }
}

void copy_text(std::string_view text) {
    if (!which_exists("wl-copy")) return;
    run_cmd({"wl-copy"}, 2500, text, {}, false);
}

void copy_image(const std::string& path) {
    std::error_code ec;
    if (!which_exists("wl-copy") || !fs::exists(path, ec)) return;
    run_cmd({"wl-copy", "--type", "image/png"}, 4000, {}, path, false);
}

bool crop_image(const std::string& src, const std::string& dst, double dx, double dy, double dw, double dh) {
    int x = static_cast<int>(std::llround(dx));
    int y = static_cast<int>(std::llround(dy));
    int w = std::max(1, static_cast<int>(std::llround(dw)));
    int h = std::max(1, static_cast<int>(std::llround(dh)));
    std::error_code ec;

    if (which_exists("magick")) {
        std::string geom = std::to_string(w) + "x" + std::to_string(h) + "+" + std::to_string(x) + "+" + std::to_string(y);
        auto r = run_cmd({"magick", src, "-crop", geom, "+repage", dst}, 10000, {}, {}, false);
        if (r.exit_code == 0 && fs::exists(dst, ec)) return true;
    }
    if (which_exists("ffmpeg")) {
        std::string vf = "crop=" + std::to_string(w) + ":" + std::to_string(h) + ":" + std::to_string(x) + ":" + std::to_string(y);
        auto r = run_cmd({"ffmpeg", "-y", "-v", "error", "-i", src, "-vf", vf, dst}, 10000, {}, {}, false);
        if (r.exit_code == 0 && fs::exists(dst, ec)) return true;
    }
    return false;
}

std::string get_screenshots_dir() {
    std::string home = get_home();
    std::string pics = home + "/Pictures";
    std::ifstream f(home + "/.config/user-dirs.dirs");
    if (f) {
        std::string line;
        while (std::getline(f, line)) {
            if (line.rfind("XDG_PICTURES_DIR=", 0) == 0) {
                std::string val = trim(std::string_view(line).substr(17));
                if (val.size() >= 2 && val.front() == '"' && val.back() == '"') {
                    val = val.substr(1, val.size() - 2);
                }
                if (val.rfind("$HOME", 0) == 0) {
                    val = home + val.substr(5);
                }
                if (!val.empty()) pics = val;
            }
        }
    }
    std::string out_dir = pics + "/Screenshots";
    std::error_code ec;
    fs::create_directories(out_dir, ec);
    return out_dir;
}

void cleanup_temp() {
    std::error_code ec;
    fs::remove(FREEZE_IMG, ec);
    fs::remove(META_JSON, ec);
}

std::string utf8_truncate_preview(const std::string& s, size_t max_chars) {
    size_t count = 0;
    size_t i = 0;
    while (i < s.size() && count < max_chars) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        if ((c & 0x80) == 0) i += 1;
        else if ((c & 0xE0) == 0xC0) i += 2;
        else if ((c & 0xF0) == 0xE0) i += 3;
        else if ((c & 0xF8) == 0xF0) i += 4;
        else i += 1;
        ++count;
    }
    if (i < s.size()) return s.substr(0, i) + "…";
    return s;
}

bool atomic_write_file(const fs::path& raw_path, std::string_view data) {
    std::error_code ec;
    fs::path target = fs::weakly_canonical(raw_path, ec);
    if (ec || target.empty()) target = raw_path;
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
    ::fsync(fd);
    ::close(fd);
    fs::rename(tmp, target, ec);
    if (ec) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
}

int cmd_save_cfg_stdin(const std::string& cfg_path) {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    std::string formatted;
    try {
        auto j = json::parse(input);
        formatted = j.dump(2) + "\n";
    } catch (...) {
        return 2;
    }
    return atomic_write_file(cfg_path, formatted) ? 0 : 1;
}

// ---------------------------------------------------------------------------
// 60s Hardware Replay Buffer (gpu-screen-recorder, VA-API)
// ---------------------------------------------------------------------------
std::string replay_runtime_dir() {
    if (const char* xdg = std::getenv("XDG_RUNTIME_DIR"); xdg && *xdg) {
        return std::string(xdg);
    }
    return "/run/user/" + std::to_string(getuid());
}

std::string replay_pid_path() {
    return replay_runtime_dir() + "/devx-replay.pid";
}

std::string replay_sec_path() {
    return replay_runtime_dir() + "/devx-replay.sec";
}

std::string replay_dir_full() {
    return get_home() + "/Videos/Replays";
}

int read_replay_sec() {
    std::ifstream f(replay_sec_path());
    int sec = 60;
    if (f >> sec) {
        if (sec >= 5 && sec <= 3600) return sec;
    }
    return 60;
}

bool is_gsr_pid(pid_t pid) {
    if (pid <= 1) return false;
    if (::kill(pid, 0) != 0 && errno != EPERM) return false;

    std::string proc_base = "/proc/" + std::to_string(pid);
    {
        std::ifstream cf(proc_base + "/comm");
        std::string comm;
        if (std::getline(cf, comm)) {
            comm = trim(comm);
            // Linux /proc/<pid>/comm is truncated to 15 chars ("gpu-screen-reco")
            if (comm.rfind("gpu-screen-reco", 0) == 0) return true;
        }
    }
    {
        std::ifstream cmdf(proc_base + "/cmdline", std::ios::binary);
        std::string cmdline((std::istreambuf_iterator<char>(cmdf)), std::istreambuf_iterator<char>());
        if (cmdline.find("gpu-screen-recorder") != std::string::npos) return true;
    }
    return false;
}

pid_t read_active_replay_pid() {
    std::string ppath = replay_pid_path();
    std::ifstream f(ppath);
    long long raw_pid = 0;
    if (!(f >> raw_pid) || raw_pid <= 1) return -1;
    pid_t pid = static_cast<pid_t>(raw_pid);
    if (is_gsr_pid(pid)) return pid;
    // Clean stale PID file
    ::unlink(ppath.c_str());
    ::unlink(replay_sec_path().c_str());
    return -1;
}

json make_replay_status_json(bool ok, const std::string& error = {}, bool saved = false) {
    pid_t pid = read_active_replay_pid();
    bool running = (pid > 0);
    int sec = running ? read_replay_sec() : 60;
    json j = {
        {"ok", ok},
        {"running", running},
        {"sec", sec},
        {"dir", "~/Videos/Replays"},
        {"dirPath", replay_dir_full()},
        {"installed", which_exists("gpu-screen-recorder")},
        {"pid", running ? static_cast<long long>(pid) : 0}
    };
    if (saved) j["saved"] = true;
    if (!error.empty()) j["error"] = error;
    return j;
}

int cmd_replay_status() {
    std::cout << make_replay_status_json(true).dump() << '\n';
    return 0;
}

int cmd_replay_start(int sec) {
    if (sec < 5) sec = 5;
    if (sec > 3600) sec = 3600;

    if (!which_exists("gpu-screen-recorder")) {
        std::cout << make_replay_status_json(false, "gpu-screen-recorder not installed (yay -S gpu-screen-recorder)").dump() << '\n';
        return 1;
    }

    if (read_active_replay_pid() > 0) {
        std::cout << make_replay_status_json(true).dump() << '\n';
        return 0;
    }

    std::string out_dir = replay_dir_full();
    std::error_code ec;
    fs::create_directories(out_dir, ec);

    int pid_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};
    if (::pipe2(pid_pipe, O_CLOEXEC) != 0 || ::pipe2(err_pipe, O_CLOEXEC) != 0) {
        if (pid_pipe[0] >= 0) { ::close(pid_pipe[0]); ::close(pid_pipe[1]); }
        if (err_pipe[0] >= 0) { ::close(err_pipe[0]); ::close(err_pipe[1]); }
        std::cout << make_replay_status_json(false, "pipe2 failed").dump() << '\n';
        return 1;
    }

    std::string sec_str = std::to_string(sec);
    std::vector<std::string> gsr_args = {
        "gpu-screen-recorder",
        "-w", "screen",
        "-f", "60",
        "-r", sec_str,
        "-c", "mp4",
        "-a", "default_output",
        "-o", out_dir
    };

    pid_t p1 = ::fork();
    if (p1 < 0) {
        ::close(pid_pipe[0]); ::close(pid_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        std::cout << make_replay_status_json(false, "fork failed").dump() << '\n';
        return 1;
    }

    if (p1 == 0) {
        ::close(pid_pipe[0]);
        ::close(err_pipe[0]);
        ::setsid();

        pid_t p2 = ::fork();
        if (p2 < 0) {
            pid_t fail_pid = -1;
            ssize_t ignored = ::write(pid_pipe[1], &fail_pid, sizeof(fail_pid));
            (void)ignored;
            ::_exit(1);
        }
        if (p2 > 0) {
            ssize_t ignored = ::write(pid_pipe[1], &p2, sizeof(p2));
            (void)ignored;
            ::close(pid_pipe[1]);
            ::close(err_pipe[1]);
            ::_exit(0);
        }

        // Grandchild daemon (err_pipe[1] stays open with O_CLOEXEC to detect execvp errors)
        ::close(pid_pipe[1]);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }

        std::vector<char*> cargv;
        cargv.reserve(gsr_args.size() + 1);
        for (const auto& a : gsr_args) cargv.push_back(const_cast<char*>(a.c_str()));
        cargv.push_back(nullptr);

        ::execvp(cargv[0], cargv.data());
        int err = errno;
        ssize_t ignored = ::write(err_pipe[1], &err, sizeof(err));
        (void)ignored;
        ::_exit(127);
    }

    ::close(pid_pipe[1]);
    ::close(err_pipe[1]);

    pid_t daemon_pid = -1;
    ssize_t rn = ::read(pid_pipe[0], &daemon_pid, sizeof(daemon_pid));
    ::close(pid_pipe[0]);

    int exec_err = 0;
    ssize_t en = ::read(err_pipe[0], &exec_err, sizeof(exec_err));
    ::close(err_pipe[0]);

    int st = 0;
    while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}

    if (rn != static_cast<ssize_t>(sizeof(daemon_pid)) || daemon_pid <= 1 || en > 0) {
        std::cout << make_replay_status_json(false, "Failed to launch gpu-screen-recorder").dump() << '\n';
        return 1;
    }

    atomic_write_file(replay_pid_path(), std::to_string(daemon_pid) + "\n");
    atomic_write_file(replay_sec_path(), sec_str + "\n");

    // Brief startup check so immediate exits (e.g. unsupported target) are reported clearly
    ::poll(nullptr, 0, 150);
    if (read_active_replay_pid() <= 0) {
        std::cout << make_replay_status_json(false, "gpu-screen-recorder exited on startup").dump() << '\n';
        return 1;
    }

    notify_detached("Replay Buffer ON", "Буфер " + sec_str + "с активен · SUPER+ALT+R для сохранения");
    std::cout << make_replay_status_json(true).dump() << '\n';
    return 0;
}

int cmd_replay_save() {
    pid_t pid = read_active_replay_pid();
    if (pid <= 0) {
        notify_detached("Replay Buffer выключен", "Включи Replay 60s в оверлее Screenshot (SUPER+SHIFT+S)");
        std::cout << make_replay_status_json(false, "Replay buffer is not running").dump() << '\n';
        return 1;
    }

    if (::kill(pid, SIGUSR1) != 0) {
        std::cout << make_replay_status_json(false, "Failed to signal gpu-screen-recorder").dump() << '\n';
        return 1;
    }

    int sec = read_replay_sec();
    notify_detached("Replay клип сохранён", "Последние " + std::to_string(sec) + "с сохранены в ~/Videos/Replays");
    std::cout << make_replay_status_json(true, {}, true).dump() << '\n';
    return 0;
}

int cmd_replay_stop() {
    pid_t pid = read_active_replay_pid();
    if (pid > 0) {
        ::kill(pid, SIGINT);
        auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(1500);
        while (std::chrono::steady_clock::now() < deadline && is_gsr_pid(pid)) {
            ::poll(nullptr, 0, 40);
        }
        if (is_gsr_pid(pid)) {
            ::kill(pid, SIGTERM);
            auto t2 = std::chrono::steady_clock::now() + std::chrono::milliseconds(500);
            while (std::chrono::steady_clock::now() < t2 && is_gsr_pid(pid)) {
                ::poll(nullptr, 0, 40);
            }
        }
        if (is_gsr_pid(pid)) {
            ::kill(pid, SIGKILL);
        }
    }
    ::unlink(replay_pid_path().c_str());
    ::unlink(replay_sec_path().c_str());
    notify_detached("Replay Buffer OFF", "Запись буфера остановлена");
    std::cout << make_replay_status_json(true).dump() << '\n';
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    std::string action;
    std::string hex;
    std::string save_cfg_path;
    std::string replay_cmd;
    int replay_sec = 60;
    double x = 0, y = 0, w = 0, h = 0;

    for (int i = 1; i < argc; ++i) {
        std::string_view a(argv[i]);
        if (a == "--replay-status") {
            replay_cmd = "status";
        } else if (a == "--replay-start") {
            replay_cmd = "start";
            if (i + 1 < argc && argv[i + 1][0] != '-') {
                int parsed = std::atoi(argv[++i]);
                if (parsed > 0) replay_sec = parsed;
            }
        } else if (a == "--replay-save") {
            replay_cmd = "save";
        } else if (a == "--replay-stop") {
            replay_cmd = "stop";
        } else if (a == "--save-cfg-stdin" && i + 1 < argc) {
            save_cfg_path = argv[++i];
        } else if (a == "--action" && i + 1 < argc) {
            action = argv[++i];
        } else if (a == "--hex" && i + 1 < argc) {
            hex = argv[++i];
        } else if (a == "--x" && i + 1 < argc) {
            x = std::atof(argv[++i]);
        } else if (a == "--y" && i + 1 < argc) {
            y = std::atof(argv[++i]);
        } else if (a == "--w" && i + 1 < argc) {
            w = std::atof(argv[++i]);
        } else if (a == "--h" && i + 1 < argc) {
            h = std::atof(argv[++i]);
        }
    }

    if (replay_cmd == "status") return cmd_replay_status();
    if (replay_cmd == "start")  return cmd_replay_start(replay_sec);
    if (replay_cmd == "save")   return cmd_replay_save();
    if (replay_cmd == "stop")   return cmd_replay_stop();

    if (!save_cfg_path.empty()) {
        return cmd_save_cfg_stdin(save_cfg_path);
    }

    if (action == "cleanup") {
        cleanup_temp();
        return 0;
    }

    if (action == "color") {
        std::string code = trim(hex);
        if (!code.empty()) {
            copy_text(code);
            notify_detached("Цвет скопирован", "HEX: " + code);
        }
        cleanup_temp();
        return 0;
    }

    std::error_code ec;
    if (!fs::exists(FREEZE_IMG, ec)) {
        return 1;
    }

    std::time_t t = std::time(nullptr);
    std::tm lt {};
    localtime_r(&t, &lt);
    char stamp[32];
    std::strftime(stamp, sizeof(stamp), "%Y-%m-%d_%H-%M-%S", &lt);

    std::string shots_dir = get_screenshots_dir();
    std::string fname = std::string("Screenshot_") + stamp + ".png";
    std::string out_path = shots_dir + "/" + fname;

    if (action == "capture" || action == "edit") {
        bool want_copy = get_env_str("DEVX_SHOT_COPY", "1") != "0";
        bool want_save = (get_env_str("DEVX_SHOT_SAVE", "1") != "0") || (action == "edit");
        std::string target_path = want_save ? out_path : ("/tmp/devx-shot-" + std::to_string(getpid()) + ".png");

        if (!crop_image(FREEZE_IMG, target_path, x, y, w, h)) {
            cleanup_temp();
            return 1;
        }
        if (want_copy) copy_image(target_path);
        play_shutter_sound_detached();
        cleanup_temp();

        if (action == "capture") {
            if (want_save) {
                std::string msg = want_copy
                    ? ("Скопирован в буфер и сохранён:\n" + fname)
                    : ("Сохранён:\n" + fname);
                notify_detached("Скриншот сохранён", msg, out_path);
            } else {
                notify_detached("Скриншот скопирован", "Изображение скопировано в буфер обмена", target_path, target_path);
            }
        } else {
            if (which_exists("satty")) {
                spawn_detached({"satty", "--filename", out_path, "--output-filename", out_path});
            } else if (which_exists("swappy")) {
                spawn_detached({"swappy", "-f", out_path, "-o", out_path});
            } else {
                notify_detached("Редактор не найден", "Установи satty или swappy. Скриншот сохранён в " + out_path, out_path);
            }
        }
        return 0;
    }

    if (action == "ocr") {
        std::string tmp_ocr = "/tmp/devx-ocr-" + std::to_string(getpid()) + ".png";
        crop_image(FREEZE_IMG, tmp_ocr, x, y, w, h);
        cleanup_temp();

        if (!which_exists("tesseract")) {
            notify_detached("OCR недоступен", "Установи пакет tesseract (и tesseract-data-rus / eng)");
            fs::remove(tmp_ocr, ec);
            return 0;
        }
        std::string langs = "rus+eng";
        auto avail = run_cmd({"tesseract", "--list-langs"}, 3000);
        if (avail.out.find("rus") == std::string::npos) langs = "eng";

        auto res = run_cmd({"tesseract", tmp_ocr, "stdout", "-l", langs}, 15000);
        fs::remove(tmp_ocr, ec);

        std::string recognized = trim(res.out);
        if (!recognized.empty()) {
            copy_text(recognized);
            notify_detached("Текст распознан и скопирован", utf8_truncate_preview(recognized, 120));
        } else {
            notify_detached("Текст не найден", "В выделенной области не удалось распознать текст");
        }
        return 0;
    }

    return 1;
}
