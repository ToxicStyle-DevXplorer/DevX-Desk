#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <charconv>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

volatile sig_atomic_t g_stop = 0;

void handle_signal(int) {
    g_stop = 1;
}

std::string get_home() {
    const char* h = std::getenv("HOME");
    return (h && *h) ? std::string(h) : std::string("/tmp");
}

std::string expand_user(std::string_view p) {
    if (p.empty()) return {};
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

bool which_exists(std::string_view exe) {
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

bool vaapi_device_available() {
    return ::access("/dev/dri/renderD128", R_OK | W_OK) == 0;
}

void write_stdout_line(const std::string& line) {
    const char* p = line.data();
    size_t left = line.size();
    while (left > 0) {
        ssize_t w = ::write(STDOUT_FILENO, p, left);
        if (w > 0) {
            p += w;
            left -= static_cast<size_t>(w);
        } else if (w < 0 && errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
}

void emit_json(const json& j) {
    std::string s = j.dump();
    s.push_back('\n');
    write_stdout_line(s);
}

std::string last_nonempty_line(std::string_view buf) {
    size_t end = buf.size();
    while (end > 0) {
        size_t nl = buf.rfind('\n', end - 1);
        size_t start = (nl == std::string_view::npos) ? 0 : nl + 1;
        std::string_view sv = trim_sv(buf.substr(start, end - start));
        if (!sv.empty()) return std::string(sv);
        if (nl == std::string_view::npos) break;
        end = nl;
    }
    return {};
}

struct CmdResult {
    int exit_code = -1;
    std::string out;
};

CmdResult run_cmd_capture(const std::vector<std::string>& args, int timeout_ms, bool merge_stderr = false) {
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
            if (!merge_stderr) ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::dup2(pipefd[1], STDOUT_FILENO);
        if (merge_stderr) ::dup2(pipefd[1], STDERR_FILENO);
        ::close(pipefd[0]);
        ::close(pipefd[1]);

        std::vector<char*> cargs;
        cargs.reserve(args.size() + 1);
        for (const auto& s : args) cargs.push_back(const_cast<char*>(s.c_str()));
        cargs.push_back(nullptr);
        ::execvp(cargs[0], cargs.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(pipefd[1]);

    int flags = ::fcntl(pipefd[0], F_GETFL, 0);
    if (flags >= 0) ::fcntl(pipefd[0], F_SETFL, flags | O_NONBLOCK);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    std::array<char, 4096> buf {};
    bool timed_out = false;

    for (;;) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) {
            timed_out = true;
            break;
        }
        struct pollfd pfd { pipefd[0], POLLIN, 0 };
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) {
            timed_out = true;
            break;
        }
        if (pfd.revents & POLLIN) {
            bool eof = false;
            for (;;) {
                ssize_t n = ::read(pipefd[0], buf.data(), buf.size());
                if (n > 0) {
                    res.out.append(buf.data(), static_cast<size_t>(n));
                    if (res.out.size() > 4 * 1024 * 1024) { eof = true; break; }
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
            if (eof) break;
        } else if (pfd.revents & (POLLHUP | POLLERR | POLLNVAL)) {
            break;
        }
    }

    ::close(pipefd[0]);
    int status = 0;
    if (timed_out) {
        ::kill(-pid, SIGKILL);
        ::waitpid(pid, &status, 0);
        res.exit_code = -1;
        return res;
    }
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    res.exit_code = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    return res;
}

template <typename LineFn>
struct StreamRunResult {
    int exit_code = -1;
    bool cancelled = false;
    std::string stderr_tail;
};

template <typename LineFn>
StreamRunResult<LineFn> run_streaming_child(
    const std::vector<std::string>& args,
    bool cancel_on_eof,
    bool merge_stderr_to_lines,
    LineFn&& on_line
) {
    StreamRunResult<LineFn> res;
    if (args.empty()) return res;

    int out_pipe[2];
    int err_pipe[2];
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) {
        res.stderr_tail = "pipe2 failed";
        return res;
    }
    if (::pipe2(err_pipe, O_CLOEXEC) != 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        res.stderr_tail = "pipe2 failed";
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        res.stderr_tail = "fork failed";
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::dup2(merge_stderr_to_lines ? out_pipe[1] : err_pipe[1], STDERR_FILENO);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        ::setenv("PYTHONUNBUFFERED", "1", 1);

        std::vector<char*> cargs;
        cargs.reserve(args.size() + 1);
        for (const auto& s : args) cargs.push_back(const_cast<char*>(s.c_str()));
        cargs.push_back(nullptr);
        ::execvp(cargs[0], cargs.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::close(err_pipe[1]);

    auto set_nb = [](int fd) {
        int fl = ::fcntl(fd, F_GETFL, 0);
        if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
    };
    set_nb(out_pipe[0]);
    set_nb(err_pipe[0]);
    set_nb(STDIN_FILENO);

    std::string out_buf;
    out_buf.reserve(2048);
    std::string err_buf;
    err_buf.reserve(4096);
    std::array<char, 4096> chunk {};

    bool out_open = true;
    bool err_open = !merge_stderr_to_lines;
    if (merge_stderr_to_lines) ::close(err_pipe[0]);
    bool stdin_open = true;

    while (!g_stop && (out_open || err_open)) {
        struct pollfd fds[3];
        fds[0] = { out_open ? out_pipe[0] : -1, POLLIN, 0 };
        fds[1] = { err_open ? err_pipe[0] : -1, POLLIN, 0 };
        fds[2] = { stdin_open ? STDIN_FILENO : -1, POLLIN, 0 };

        int pr = ::poll(fds, 3, 250);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) continue;

        if (out_open && (fds[0].revents & POLLIN)) {
            for (;;) {
                ssize_t n = ::read(out_pipe[0], chunk.data(), chunk.size());
                if (n > 0) {
                    for (ssize_t i = 0; i < n; ++i) {
                        char ch = chunk[static_cast<size_t>(i)];
                        if (ch == '\n' || ch == '\r') {
                            if (!out_buf.empty()) {
                                if (merge_stderr_to_lines && err_buf.size() < 8192) {
                                    err_buf.append(out_buf);
                                    err_buf.push_back('\n');
                                }
                                on_line(std::string_view(out_buf));
                                out_buf.clear();
                            }
                        } else {
                            out_buf.push_back(ch);
                            if (out_buf.size() > 4096) {
                                on_line(std::string_view(out_buf));
                                out_buf.clear();
                            }
                        }
                    }
                } else if (n == 0) {
                    out_open = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    out_open = false;
                    break;
                }
            }
        } else if (out_open && (fds[0].revents & (POLLHUP | POLLERR | POLLNVAL))) {
            out_open = false;
        }

        if (err_open && (fds[1].revents & POLLIN)) {
            for (;;) {
                ssize_t n = ::read(err_pipe[0], chunk.data(), chunk.size());
                if (n > 0) {
                    if (err_buf.size() < 8192) err_buf.append(chunk.data(), static_cast<size_t>(n));
                } else if (n == 0) {
                    err_open = false;
                    break;
                } else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    if (errno == EINTR) continue;
                    err_open = false;
                    break;
                }
            }
        } else if (err_open && (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL))) {
            err_open = false;
        }

        if (stdin_open && (fds[2].revents & (POLLHUP | POLLERR | POLLNVAL))) {
            stdin_open = false;
            if (cancel_on_eof) {
                res.cancelled = true;
                g_stop = 1;
                break;
            }
        } else if (stdin_open && (fds[2].revents & POLLIN)) {
            ssize_t n = ::read(STDIN_FILENO, chunk.data(), chunk.size());
            if (n == 0) {
                stdin_open = false;
                if (cancel_on_eof) {
                    res.cancelled = true;
                    g_stop = 1;
                    break;
                }
            } else if (n > 0) {
                std::string_view sv(chunk.data(), static_cast<size_t>(n));
                if (sv.find("cancel") != std::string_view::npos) {
                    res.cancelled = true;
                    g_stop = 1;
                    break;
                }
            }
        }
    }

    if (!out_buf.empty()) {
        if (merge_stderr_to_lines && err_buf.size() < 8192) err_buf.append(out_buf);
        on_line(std::string_view(out_buf));
    }

    ::close(out_pipe[0]);
    if (!merge_stderr_to_lines) ::close(err_pipe[0]);

    int status = 0;
    if (g_stop || res.cancelled) {
        res.cancelled = true;
        ::kill(-pid, SIGKILL);
        ::waitpid(pid, &status, 0);
        res.exit_code = -1;
        return res;
    }

    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    res.exit_code = WIFEXITED(status) ? WEXITSTATUS(status) : 1;
    res.stderr_tail = last_nonempty_line(err_buf);
    return res;
}

std::string read_stdin_json_line(int timeout_ms) {
    std::string line;
    line.reserve(2048);
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char ch = 0;

    for (;;) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) break;
        struct pollfd pfd { STDIN_FILENO, POLLIN, 0 };
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) break;
        if (pfd.revents & POLLIN) {
            ssize_t n = ::read(STDIN_FILENO, &ch, 1);
            if (n == 1) {
                if (ch == '\n') break;
                line.push_back(ch);
                if (line.size() > 262144) break;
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

double parse_double_safe(const std::string& s, double fallback = 0.0) {
    if (s.empty()) return fallback;
    char* end = nullptr;
    double v = std::strtod(s.c_str(), &end);
    if (!end || end == s.c_str() || !std::isfinite(v)) return fallback;
    return v;
}

double parse_fps_ratio(const std::string& s) {
    if (s.empty()) return 0.0;
    size_t slash = s.find('/');
    if (slash == std::string::npos) return parse_double_safe(s, 0.0);
    double num = parse_double_safe(s.substr(0, slash), 0.0);
    double den = parse_double_safe(s.substr(slash + 1), 1.0);
    if (den <= 0.0) return 0.0;
    double fps = num / den;
    return std::isfinite(fps) ? (std::round(fps * 100.0) / 100.0) : 0.0;
}

std::string format_sec_arg(double sec) {
    char buf[48];
    std::snprintf(buf, sizeof(buf), "%.3f", std::max(0.0, sec));
    return std::string(buf);
}

fs::path unique_out_path(const fs::path& dir, const std::string& stem, const std::string& suffix, const std::string& ext) {
    fs::path cand = dir / (stem + suffix + ext);
    std::error_code ec;
    int idx = 2;
    while (fs::exists(cand, ec) && idx < 1000) {
        cand = dir / (stem + suffix + "_" + std::to_string(idx) + ext);
        ++idx;
    }
    return cand;
}

// =============================================================================
// 1. --deps
// =============================================================================
int cmd_deps() {
    emit_json({
        {"ok", true},
        {"ffmpeg", which_exists("ffmpeg")},
        {"ffprobe", which_exists("ffprobe")},
        {"magick", which_exists("magick")},
        {"cwebp", which_exists("cwebp")},
        {"avifenc", which_exists("avifenc")},
        {"exiftool", which_exists("exiftool")},
        {"qpdf", which_exists("qpdf")},
        {"gs", which_exists("gs")},
        {"typst", which_exists("typst")},
        {"pandoc", which_exists("pandoc")},
        {"yt-dlp", which_exists("yt-dlp")},
        {"aria2c", which_exists("aria2c")},
        {"vaapi", vaapi_device_available()}
    });
    return 0;
}

// =============================================================================
// 2. --probe <path>
// =============================================================================
struct ProbeData {
    bool ok = false;
    std::string kind = "video";
    std::string error;
    double duration = 0.0;
    int64_t size_bytes = 0;
    int width = 0;
    int height = 0;
    int pages = 0;
    double fps = 0.0;
    std::string vcodec;
    std::string acodec;
    bool has_audio = false;
    bool has_video = false;
    bool vaapi_available = false;
};

ProbeData probe_media_internal(const std::string& raw_path) {
    ProbeData pd;
    pd.vaapi_available = vaapi_device_available();

    std::string path = expand_user(raw_path);
    std::error_code ec;
    if (path.empty() || !fs::is_regular_file(path, ec)) {
        pd.error = "File not found";
        return pd;
    }

    auto fsz = fs::file_size(path, ec);
    if (!ec) pd.size_bytes = static_cast<int64_t>(fsz);

    std::string ext = to_lower_ascii(fs::path(path).extension().string());

    if (ext == ".pdf") {
        pd.kind = "pdf";
        if (which_exists("qpdf")) {
            auto r = run_cmd_capture({"qpdf", "--show-npages", path}, 4000);
            if (r.exit_code == 0) {
                std::string_view sv = trim_sv(r.out);
                int pg = 0;
                if (std::from_chars(sv.data(), sv.data() + sv.size(), pg).ec == std::errc{} && pg > 0) {
                    pd.pages = pg;
                }
            }
        }
        pd.ok = true;
        return pd;
    }

    if (ext == ".md" || ext == ".typ") {
        pd.kind = "doc";
        pd.ok = true;
        return pd;
    }

    if (ext == ".png" || ext == ".jpg" || ext == ".jpeg" || ext == ".webp" || ext == ".avif" || ext == ".bmp" || ext == ".tif" || ext == ".tiff") {
        pd.kind = "image";
        if (which_exists("magick")) {
            auto r = run_cmd_capture({"magick", "identify", "-format", "%w %h", path}, 4000);
            if (r.exit_code == 0) {
                std::string_view sv = trim_sv(r.out);
                size_t sp = sv.find(' ');
                if (sp != std::string_view::npos) {
                    auto w_sv = sv.substr(0, sp);
                    auto h_sv = trim_sv(sv.substr(sp + 1));
                    std::from_chars(w_sv.data(), w_sv.data() + w_sv.size(), pd.width);
                    std::from_chars(h_sv.data(), h_sv.data() + h_sv.size(), pd.height);
                }
            }
        } else if (which_exists("ffprobe")) {
            auto r = run_cmd_capture({
                "ffprobe", "-v", "quiet", "-select_streams", "v:0",
                "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", path
            }, 4000);
            if (r.exit_code == 0) {
                std::string_view sv = trim_sv(r.out);
                size_t xp = sv.find('x');
                if (xp != std::string_view::npos) {
                    auto w_sv = sv.substr(0, xp);
                    auto h_sv = sv.substr(xp + 1);
                    std::from_chars(w_sv.data(), w_sv.data() + w_sv.size(), pd.width);
                    std::from_chars(h_sv.data(), h_sv.data() + h_sv.size(), pd.height);
                }
            }
        }
        pd.ok = true;
        return pd;
    }

    if (!which_exists("ffprobe")) {
        pd.error = "ffprobe not installed (sudo pacman -S ffmpeg)";
        return pd;
    }

    auto r = run_cmd_capture({
        "ffprobe", "-v", "quiet", "-print_format", "json",
        "-show_format", "-show_streams", path
    }, 10000);

    if (r.exit_code != 0 || r.out.empty()) {
        pd.error = "ffprobe failed to inspect media";
        return pd;
    }

    json j = json::parse(r.out, nullptr, false);
    if (j.is_discarded() || !j.is_object()) {
        pd.error = "Invalid ffprobe JSON";
        return pd;
    }

    if (j.contains("format") && j["format"].is_object()) {
        const auto& fmt = j["format"];
        if (fmt.contains("duration") && fmt["duration"].is_string()) {
            pd.duration = parse_double_safe(fmt["duration"].get<std::string>(), 0.0);
        }
        if (fmt.contains("size") && fmt["size"].is_string()) {
            int64_t sz = static_cast<int64_t>(parse_double_safe(fmt["size"].get<std::string>(), 0.0));
            if (sz > 0) pd.size_bytes = sz;
        }
    }

    if (j.contains("streams") && j["streams"].is_array()) {
        for (const auto& st : j["streams"]) {
            if (!st.is_object()) continue;
            std::string ctype = st.value("codec_type", std::string());
            if (ctype == "video" && !pd.has_video) {
                bool is_pic = false;
                if (st.contains("disposition") && st["disposition"].is_object()) {
                    is_pic = (st["disposition"].value("attached_pic", 0) != 0);
                }
                if (is_pic) continue;
                pd.has_video = true;
                pd.width = st.value("width", 0);
                pd.height = st.value("height", 0);
                pd.vcodec = st.value("codec_name", std::string());
                double fps = parse_fps_ratio(st.value("avg_frame_rate", std::string()));
                if (fps <= 0.0 || fps > 1000.0) {
                    fps = parse_fps_ratio(st.value("r_frame_rate", std::string()));
                }
                pd.fps = (fps > 0.0 && fps <= 1000.0) ? fps : 0.0;
                if (pd.duration <= 0.0 && st.contains("duration") && st["duration"].is_string()) {
                    pd.duration = parse_double_safe(st["duration"].get<std::string>(), 0.0);
                }
            } else if (ctype == "audio" && !pd.has_audio) {
                pd.has_audio = true;
                pd.acodec = st.value("codec_name", std::string());
                if (pd.duration <= 0.0 && st.contains("duration") && st["duration"].is_string()) {
                    pd.duration = parse_double_safe(st["duration"].get<std::string>(), 0.0);
                }
            }
        }
    }

    pd.kind = pd.has_video ? "video" : "audio";
    pd.ok = (pd.has_video || pd.has_audio || pd.duration > 0.0);
    if (!pd.ok) pd.error = "No video or audio streams found";
    return pd;
}

int cmd_probe(const std::string& path) {
    ProbeData pd = probe_media_internal(path);
    if (!pd.ok) {
        emit_json({
            {"ok", false},
            {"error", pd.error},
            {"vaapiAvailable", pd.vaapi_available}
        });
        return 1;
    }
    emit_json({
        {"ok", true},
        {"kind", pd.kind},
        {"duration", std::round(pd.duration * 100.0) / 100.0},
        {"sizeBytes", pd.size_bytes},
        {"width", pd.width},
        {"height", pd.height},
        {"pages", pd.pages},
        {"fps", pd.fps},
        {"vcodec", pd.vcodec},
        {"acodec", pd.acodec},
        {"hasAudio", pd.has_audio},
        {"hasVideo", pd.has_video},
        {"vaapiAvailable", pd.vaapi_available}
    });
    return 0;
}

// =============================================================================
// 3. --run-video-stdin
// =============================================================================
int cmd_run_video_stdin() {
    g_stop = 0;
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    if (!which_exists("ffmpeg")) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "ffmpeg not installed (sudo pacman -S ffmpeg)"}});
        return 1;
    }

    std::string raw = read_stdin_json_line(5000);
    json task = json::parse(raw, nullptr, false);
    if (task.is_discarded() || !task.is_object()) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Invalid video task JSON on stdin"}});
        return 1;
    }

    std::string input = expand_user(task.value("input", std::string()));
    std::error_code ec;
    if (input.empty() || !fs::is_regular_file(input, ec)) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Input media file not found"}});
        return 1;
    }
    int64_t in_size = 0;
    {
        auto sz = fs::file_size(input, ec);
        if (!ec) in_size = static_cast<int64_t>(sz);
    }

    std::string mode = task.value("mode", std::string("compress"));
    std::string preset = task.value("preset", std::string("hq"));
    std::string codec = task.value("codec", std::string("h264"));
    bool req_vaapi = task.value("useVaapi", true);
    int crf = std::clamp(task.value("crf", 24), 14, 44);
    double target_mb = task.value("targetMb", 0.0);
    int max_height = std::max(0, task.value("maxHeight", 0));
    double start_sec = std::max(0.0, task.value("startSec", 0.0));
    double end_sec = std::max(0.0, task.value("endSec", 0.0));
    bool lossless_trim = task.value("losslessTrim", true);
    bool cancel_on_eof = task.value("cancelOnStdinEof", false);
    std::string audio_fmt = task.value("audioFmt", std::string("mp3"));
    int gif_fps = std::clamp(task.value("gifFps", 15), 5, 30);
    int gif_width = std::clamp(task.value("gifWidth", 480), 240, 1280);

    double src_duration = task.value("duration", 0.0);
    int src_height = task.value("srcHeight", 0);
    bool has_audio = task.value("hasAudio", true);

    if (src_duration <= 0.0 || src_height <= 0) {
        ProbeData pd = probe_media_internal(input);
        if (pd.ok) {
            if (src_duration <= 0.0) src_duration = pd.duration;
            if (src_height <= 0) src_height = pd.height;
            has_audio = pd.has_audio;
        }
    }

    fs::path in_p(input);
    std::string out_ext = ".mp4";
    std::string suffix = "_compressed";
    if (mode == "trim") {
        suffix = "_trimmed";
        out_ext = in_p.extension().empty() ? ".mp4" : in_p.extension().string();
    } else if (mode == "gif") {
        suffix = "_clip";
        out_ext = ".gif";
    } else if (mode == "audio") {
        suffix = "_audio";
        out_ext = (audio_fmt == "wav") ? ".wav" : (audio_fmt == "opus" ? ".opus" : ".mp3");
    }

    std::string output = expand_user(task.value("output", std::string()));
    if (output.empty() || fs::weakly_canonical(output, ec) == fs::weakly_canonical(input, ec)) {
        output = unique_out_path(in_p.parent_path(), in_p.stem().string(), suffix, out_ext).string();
    }

    double eff_duration = src_duration;
    if (end_sec > start_sec) eff_duration = end_sec - start_sec;
    else if (start_sec > 0.0 && src_duration > start_sec) eff_duration = src_duration - start_sec;
    if (eff_duration <= 0.05) eff_duration = 1.0;

    bool use_vaapi = req_vaapi && vaapi_device_available() && (mode == "compress" || (mode == "trim" && !lossless_trim));

    std::vector<std::string> args = {
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-progress", "pipe:1", "-nostats"
    };
    if (use_vaapi) {
        args.push_back("-vaapi_device");
        args.push_back("/dev/dri/renderD128");
    }

    bool has_trim = (start_sec > 0.0 || end_sec > start_sec);
    if (has_trim && start_sec > 0.0) {
        args.push_back("-ss");
        args.push_back(format_sec_arg(start_sec));
    }
    args.push_back("-i");
    args.push_back(input);
    if (has_trim && end_sec > start_sec) {
        args.push_back("-t");
        args.push_back(format_sec_arg(end_sec - start_sec));
    }

    if (mode == "trim" && lossless_trim) {
        args.insert(args.end(), {"-c", "copy", "-avoid_negative_ts", "make_zero"});
    } else if (mode == "gif") {
        std::string vf = "fps=" + std::to_string(gif_fps) +
                         ",scale=" + std::to_string(gif_width) +
                         ":-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer";
        args.insert(args.end(), {"-vf", vf, "-loop", "0"});
    } else if (mode == "audio") {
        args.push_back("-vn");
        if (audio_fmt == "wav") args.insert(args.end(), {"-c:a", "pcm_s16le"});
        else if (audio_fmt == "opus") args.insert(args.end(), {"-c:a", "libopus", "-b:a", "128k"});
        else args.insert(args.end(), {"-c:a", "libmp3lame", "-q:a", "2"});
    } else {
        double eff_target_mb = 0.0;
        if (mode == "compress") {
            if (preset == "tg8") eff_target_mb = 7.6;
            else if (preset == "discord25") eff_target_mb = 24.0;
            else if (preset == "custom" && target_mb > 0.0) eff_target_mb = target_mb * 0.96;
        }
        int audio_kbps = has_audio ? ((preset == "tg8") ? 96 : 128) : 0;
        int vid_kbps = 0;
        if (eff_target_mb > 0.0) {
            double total_kbps = (eff_target_mb * 8192.0) / eff_duration;
            vid_kbps = std::max(140, static_cast<int>(std::floor(total_kbps - audio_kbps)));
        }
        bool need_scale = (max_height > 0 && (src_height <= 0 || src_height > max_height));

        if (use_vaapi) {
            std::string vf = "format=nv12,hwupload";
            if (need_scale) vf += ",scale_vaapi=w=-2:h=" + std::to_string(max_height);
            args.insert(args.end(), {"-vf", vf, "-c:v",
                codec == "hevc" ? "hevc_vaapi" : (codec == "av1" ? "av1_vaapi" : "h264_vaapi")});
            if (vid_kbps > 0) {
                args.insert(args.end(), {
                    "-b:v", std::to_string(vid_kbps) + "k",
                    "-maxrate", std::to_string(static_cast<int>(vid_kbps * 1.25)) + "k",
                    "-bufsize", std::to_string(vid_kbps * 2) + "k"
                });
            } else {
                args.insert(args.end(), {"-rc_mode", "CQP", "-qp", std::to_string(crf)});
            }
        } else {
            if (need_scale) args.insert(args.end(), {"-vf", "scale=-2:" + std::to_string(max_height)});
            if (codec == "hevc") args.insert(args.end(), {"-c:v", "libx265", "-preset", "medium"});
            else if (codec == "av1") args.insert(args.end(), {"-c:v", "libsvtav1", "-preset", "6"});
            else args.insert(args.end(), {"-c:v", "libx264", "-preset", "medium"});
            args.insert(args.end(), {"-pix_fmt", "yuv420p"});
            if (vid_kbps > 0) {
                args.insert(args.end(), {
                    "-b:v", std::to_string(vid_kbps) + "k",
                    "-maxrate", std::to_string(static_cast<int>(vid_kbps * 1.25)) + "k",
                    "-bufsize", std::to_string(vid_kbps * 2) + "k"
                });
            } else {
                args.insert(args.end(), {"-crf", std::to_string(crf)});
            }
        }
        if (has_audio) args.insert(args.end(), {"-c:a", "aac", "-b:a", std::to_string(audio_kbps) + "k"});
        else args.push_back("-an");
        args.insert(args.end(), {"-movflags", "+faststart"});
    }
    args.push_back(output);

    double cur_sec = 0.0;
    std::string cur_speed = "0x";
    int last_pct = -1;
    auto last_emit = std::chrono::steady_clock::now() - std::chrono::milliseconds(200);

    auto rr = run_streaming_child(args, cancel_on_eof, false, [&](std::string_view line) {
        line = trim_sv(line);
        if (line.rfind("out_time_us=", 0) == 0 || line.rfind("out_time_ms=", 0) == 0) {
            std::string_view v = line.substr(12);
            int64_t us = 0;
            if (std::from_chars(v.data(), v.data() + v.size(), us).ec == std::errc{} && us >= 0) {
                cur_sec = static_cast<double>(us) / 1000000.0;
            }
        } else if (line.rfind("speed=", 0) == 0) {
            cur_speed = std::string(trim_sv(line.substr(6)));
        } else if (line.rfind("progress=", 0) == 0) {
            std::string_view st = trim_sv(line.substr(9));
            int pct = (st == "end")
                ? 100
                : std::clamp(static_cast<int>(std::round((cur_sec / eff_duration) * 100.0)), 0, 99);
            auto now = std::chrono::steady_clock::now();
            if (st == "end" || pct != last_pct ||
                std::chrono::duration_cast<std::chrono::milliseconds>(now - last_emit).count() >= 140) {
                last_pct = pct;
                last_emit = now;
                emit_json({{"type", "progress"}, {"pct", pct}, {"info", cur_speed}, {"speed", cur_speed}});
            }
        }
    });

    if (rr.cancelled) {
        fs::remove(output, ec);
        emit_json({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
        return 0;
    }
    if (rr.exit_code == 0) {
        int64_t out_sz = 0;
        auto fsz = fs::file_size(output, ec);
        if (!ec) out_sz = static_cast<int64_t>(fsz);
        emit_json({
            {"type", "done"}, {"ok", true},
            {"outPath", output}, {"inSize", in_size}, {"outSize", out_sz}
        });
        return 0;
    }

    emit_json({
        {"type", "done"}, {"ok", false},
        {"error", rr.stderr_tail.empty() ? ("ffmpeg exited with code " + std::to_string(rr.exit_code)) : rr.stderr_tail}
    });
    return 1;
}

// =============================================================================
// 4. --run-image-stdin
// =============================================================================
int cmd_run_image_stdin() {
    g_stop = 0;
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    std::string raw = read_stdin_json_line(5000);
    json task = json::parse(raw, nullptr, false);
    if (task.is_discarded() || !task.is_object()) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Invalid image task JSON on stdin"}});
        return 1;
    }

    std::vector<std::string> files;
    if (task.contains("files") && task["files"].is_array()) {
        for (const auto& f : task["files"]) {
            if (f.is_string()) {
                std::string p = expand_user(f.get<std::string>());
                if (!p.empty()) files.push_back(std::move(p));
            }
        }
    }
    if (files.empty()) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "No image files provided"}});
        return 1;
    }

    std::string fmt = to_lower_ascii(task.value("format", std::string("webp")));
    int quality = std::clamp(task.value("quality", 82), 10, 100);
    int max_width = std::max(0, task.value("maxWidth", 0));
    bool strip_exif = task.value("stripExif", true);
    std::string out_dir_s = expand_user(task.value("outDir", std::string()));
    bool cancel_on_eof = task.value("cancelOnStdinEof", false);

    bool has_magick = which_exists("magick");
    bool has_cwebp = which_exists("cwebp");
    bool has_avifenc = which_exists("avifenc");
    bool has_exiftool = which_exists("exiftool");

    if (!has_magick && !(fmt == "webp" && has_cwebp) && !(fmt == "avif" && has_avifenc)) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "ImageMagick not installed (sudo pacman -S imagemagick)"}});
        return 1;
    }

    std::error_code ec;
    if (!out_dir_s.empty()) fs::create_directories(out_dir_s, ec);

    int64_t total_in = 0;
    int64_t total_out = 0;
    std::string last_out;
    int total = static_cast<int>(files.size());
    int done = 0;

    for (int i = 0; i < total; ++i) {
        if (g_stop) {
            emit_json({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
            return 0;
        }
        fs::path in_p(files[static_cast<size_t>(i)]);
        if (!fs::is_regular_file(in_p, ec)) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "File not found: " + in_p.filename().string()}});
            return 1;
        }
        auto fsz = fs::file_size(in_p, ec);
        if (!ec) total_in += static_cast<int64_t>(fsz);

        std::string target_ext;
        if (fmt == "keep") {
            target_ext = in_p.extension().empty() ? ".png" : to_lower_ascii(in_p.extension().string());
        } else {
            target_ext = "." + fmt;
        }
        fs::path target_dir = out_dir_s.empty() ? in_p.parent_path() : fs::path(out_dir_s);
        fs::path out_p = unique_out_path(target_dir, in_p.stem().string(), "_opt", target_ext);

        emit_json({
            {"type", "progress"},
            {"pct", std::clamp(static_cast<int>(std::round((static_cast<double>(i) / total) * 100.0)), 0, 99)},
            {"info", std::to_string(i + 1) + " / " + std::to_string(total) + " · " + in_p.filename().string()}
        });

        std::vector<std::string> cmd;
        bool need_exif_pass = false;
        if (fmt == "webp" && has_cwebp && max_width == 0 && !has_magick) {
            cmd = {"cwebp", "-quiet", "-q", std::to_string(quality)};
            if (strip_exif) cmd.insert(cmd.end(), {"-metadata", "none"});
            cmd.insert(cmd.end(), {in_p.string(), "-o", out_p.string()});
        } else if (fmt == "avif" && has_avifenc && max_width == 0 && !has_magick) {
            cmd = {"avifenc", "-q", std::to_string(quality), in_p.string(), out_p.string()};
            need_exif_pass = strip_exif;
        } else if (has_magick) {
            cmd = {"magick", in_p.string()};
            if (max_width > 0) {
                cmd.push_back("-resize");
                cmd.push_back(std::to_string(max_width) + "x>");
            }
            if (strip_exif) cmd.push_back("-strip");
            if (target_ext != ".png") {
                cmd.push_back("-quality");
                cmd.push_back(std::to_string(quality));
            }
            cmd.push_back(out_p.string());
        } else {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Install imagemagick: sudo pacman -S imagemagick"}});
            return 1;
        }

        auto rr = run_streaming_child(cmd, cancel_on_eof, false, [](std::string_view) {});
        if (rr.cancelled) {
            fs::remove(out_p, ec);
            emit_json({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
            return 0;
        }
        if (rr.exit_code != 0) {
            fs::remove(out_p, ec);
            emit_json({
                {"type", "done"}, {"ok", false},
                {"error", rr.stderr_tail.empty() ? ("Image convert failed on " + in_p.filename().string()) : rr.stderr_tail}
            });
            return 1;
        }

        if (need_exif_pass && has_exiftool) {
            run_cmd_capture({"exiftool", "-all=", "-overwrite_original", out_p.string()}, 5000);
        }

        auto osz = fs::file_size(out_p, ec);
        if (!ec) total_out += static_cast<int64_t>(osz);
        last_out = out_p.string();
        ++done;
    }

    emit_json({{"type", "progress"}, {"pct", 100}, {"info", std::to_string(done) + " / " + std::to_string(total) + " done"}});
    emit_json({
        {"type", "done"},
        {"ok", true},
        {"outPath", last_out},
        {"inSize", total_in},
        {"outSize", total_out},
        {"count", done}
    });
    return 0;
}

// =============================================================================
// 5. --run-pdf-stdin
// =============================================================================
std::string sanitize_page_range(std::string_view raw) {
    std::string out;
    out.reserve(raw.size());
    for (char c : raw) {
        if ((c >= '0' && c <= '9') || c == '-' || c == ',' || c == 'z' || c == 'r') {
            out.push_back(c);
        }
    }
    return out;
}

int cmd_run_pdf_stdin() {
    g_stop = 0;
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    std::string raw = read_stdin_json_line(5000);
    json task = json::parse(raw, nullptr, false);
    if (task.is_discarded() || !task.is_object()) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Invalid PDF task JSON on stdin"}});
        return 1;
    }

    std::string action = to_lower_ascii(task.value("action", std::string("compress")));
    bool cancel_on_eof = task.value("cancelOnStdinEof", false);
    std::vector<std::string> files;
    if (task.contains("files") && task["files"].is_array()) {
        for (const auto& f : task["files"]) {
            if (f.is_string()) {
                std::string p = expand_user(f.get<std::string>());
                if (!p.empty()) files.push_back(std::move(p));
            }
        }
    }
    std::string input = expand_user(task.value("input", std::string()));
    if (input.empty() && !files.empty()) input = files.front();

    std::error_code ec;
    int64_t in_size = 0;
    std::string output = expand_user(task.value("output", std::string()));
    std::vector<std::string> cmd;

    if (action == "merge") {
        if (!which_exists("qpdf")) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "qpdf not installed (sudo pacman -S qpdf)"}});
            return 1;
        }
        if (files.size() < 2) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Add at least 2 PDF files to merge"}});
            return 1;
        }
        for (const auto& f : files) {
            if (!fs::is_regular_file(f, ec)) {
                emit_json({{"type", "done"}, {"ok", false}, {"error", "PDF not found: " + f}});
                return 1;
            }
            auto sz = fs::file_size(f, ec);
            if (!ec) in_size += static_cast<int64_t>(sz);
        }
        fs::path first_p(files.front());
        if (output.empty()) output = unique_out_path(first_p.parent_path(), first_p.stem().string(), "_merged", ".pdf").string();
        cmd = {"qpdf", "--empty", "--pages"};
        for (const auto& f : files) cmd.push_back(f);
        cmd.push_back("--");
        cmd.push_back(output);
    } else if (action == "split") {
        if (!which_exists("qpdf")) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "qpdf not installed (sudo pacman -S qpdf)"}});
            return 1;
        }
        if (input.empty() || !fs::is_regular_file(input, ec)) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Input PDF file not found"}});
            return 1;
        }
        std::string pages = sanitize_page_range(task.value("pages", std::string("1")));
        if (pages.empty()) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Enter page range (e.g. 1-5,8)"}});
            return 1;
        }
        auto sz = fs::file_size(input, ec);
        if (!ec) in_size = static_cast<int64_t>(sz);
        fs::path in_p(input);
        if (output.empty()) output = unique_out_path(in_p.parent_path(), in_p.stem().string(), "_pages", ".pdf").string();
        cmd = {"qpdf", "--empty", "--pages", input, pages, "--", output};
    } else if (action == "compress") {
        if (!which_exists("gs")) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Ghostscript (gs) not installed (sudo pacman -S ghostscript)"}});
            return 1;
        }
        if (input.empty() || !fs::is_regular_file(input, ec)) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Input PDF file not found"}});
            return 1;
        }
        auto sz = fs::file_size(input, ec);
        if (!ec) in_size = static_cast<int64_t>(sz);
        std::string q = to_lower_ascii(task.value("quality", std::string("ebook")));
        std::string pdf_set = (q == "screen") ? "/screen" : (q == "printer" ? "/printer" : "/ebook");
        fs::path in_p(input);
        if (output.empty()) output = unique_out_path(in_p.parent_path(), in_p.stem().string(), "_compressed", ".pdf").string();
        cmd = {
            "gs", "-sDEVICE=pdfwrite", "-dCompatibilityLevel=1.4",
            "-dPDFSETTINGS=" + pdf_set, "-dNOPAUSE", "-dQUIET", "-dBATCH",
            "-sOutputFile=" + output, input
        };
    } else if (action == "md2pdf") {
        if (input.empty() || !fs::is_regular_file(input, ec)) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "Input .md / .typ file not found"}});
            return 1;
        }
        auto sz = fs::file_size(input, ec);
        if (!ec) in_size = static_cast<int64_t>(sz);
        fs::path in_p(input);
        std::string ext = to_lower_ascii(in_p.extension().string());
        if (output.empty()) output = unique_out_path(in_p.parent_path(), in_p.stem().string(), "", ".pdf").string();

        if (ext == ".typ") {
            if (!which_exists("typst")) {
                emit_json({{"type", "done"}, {"ok", false}, {"error", "typst not installed (sudo pacman -S typst)"}});
                return 1;
            }
            cmd = {"typst", "compile", input, output};
        } else {
            if (!which_exists("pandoc")) {
                emit_json({{"type", "done"}, {"ok", false}, {"error", "pandoc not installed (sudo pacman -S pandoc typst)"}});
                return 1;
            }
            cmd = {"pandoc", input, "-o", output};
            if (which_exists("typst")) {
                cmd.push_back("--pdf-engine=typst");
            }
        }
    } else {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Unknown PDF action: " + action}});
        return 1;
    }

    emit_json({{"type", "progress"}, {"pct", 25}, {"info", "Running " + action + "…"}});
    auto rr = run_streaming_child(cmd, cancel_on_eof, false, [](std::string_view) {});

    if (rr.cancelled) {
        fs::remove(output, ec);
        emit_json({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
        return 0;
    }
    if (rr.exit_code == 0 && fs::is_regular_file(output, ec)) {
        int64_t out_sz = static_cast<int64_t>(fs::file_size(output, ec));
        emit_json({{"type", "progress"}, {"pct", 100}, {"info", "Done"}});
        emit_json({
            {"type", "done"}, {"ok", true},
            {"outPath", output}, {"inSize", in_size}, {"outSize", out_sz}
        });
        return 0;
    }

    emit_json({
        {"type", "done"}, {"ok", false},
        {"error", rr.stderr_tail.empty() ? ("PDF tool failed (exit " + std::to_string(rr.exit_code) + ")") : rr.stderr_tail}
    });
    return 1;
}

// =============================================================================
// 6. --run-download-stdin
// =============================================================================
int cmd_run_download_stdin() {
    g_stop = 0;
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);

    std::string raw = read_stdin_json_line(5000);
    json task = json::parse(raw, nullptr, false);
    if (task.is_discarded() || !task.is_object()) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "Invalid download task JSON on stdin"}});
        return 1;
    }

    std::string url = std::string(trim_sv(task.value("url", std::string())));
    if (url.rfind("http://", 0) != 0 && url.rfind("https://", 0) != 0) {
        emit_json({{"type", "done"}, {"ok", false}, {"error", "URL must start with http:// or https://"}});
        return 1;
    }

    std::string mode = to_lower_ascii(task.value("mode", std::string("best")));
    std::string out_dir = expand_user(task.value("outDir", std::string("~/Downloads")));
    if (out_dir.empty()) out_dir = get_home() + "/Downloads";
    bool cancel_on_eof = task.value("cancelOnStdinEof", false);

    std::error_code ec;
    fs::create_directories(out_dir, ec);

    std::vector<std::string> cmd;
    bool is_aria = (mode == "direct");

    if (is_aria) {
        if (!which_exists("aria2c")) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "aria2c not installed (sudo pacman -S aria2)"}});
            return 1;
        }
        cmd = {
            "aria2c", "-x", "8", "-s", "8",
            "--summary-interval=1", "--console-log-level=notice",
            "--dir", out_dir, "--", url
        };
    } else {
        if (!which_exists("yt-dlp")) {
            emit_json({{"type", "done"}, {"ok", false}, {"error", "yt-dlp not installed (sudo pacman -S yt-dlp)"}});
            return 1;
        }
        cmd = {
            "yt-dlp", "--newline", "--progress", "--no-color",
            "-o", out_dir + "/%(title)s.%(ext)s",
            "--print", "after_move:DEVX_OUT:%(filepath)s"
        };
        if (mode == "4k") {
            cmd.insert(cmd.end(), {"-f", "bestvideo[height<=2160]+bestaudio/best", "--merge-output-format", "mp4"});
        } else if (mode == "1080p") {
            cmd.insert(cmd.end(), {"-f", "bestvideo[height<=1080]+bestaudio/best", "--merge-output-format", "mp4"});
        } else if (mode == "audio_mp3") {
            cmd.insert(cmd.end(), {"-x", "--audio-format", "mp3", "--audio-quality", "0"});
        } else if (mode == "audio_opus") {
            cmd.insert(cmd.end(), {"-x", "--audio-format", "opus", "--audio-quality", "0"});
        } else {
            cmd.insert(cmd.end(), {"-f", "bestvideo+bestaudio/best", "--merge-output-format", "mp4"});
        }
        cmd.push_back("--");
        cmd.push_back(url);
    }

    std::string final_path;
    int last_pct = -1;
    auto last_emit = std::chrono::steady_clock::now() - std::chrono::milliseconds(200);

    auto rr = run_streaming_child(cmd, cancel_on_eof, true, [&](std::string_view line) {
        line = trim_sv(line);
        if (line.empty()) return;

        if (!is_aria) {
            if (line.rfind("DEVX_OUT:", 0) == 0) {
                final_path = std::string(trim_sv(line.substr(9)));
                return;
            }
            if (line.rfind("[download]", 0) == 0) {
                size_t pct_pos = line.find('%');
                if (pct_pos != std::string_view::npos && pct_pos > 10) {
                    size_t num_start = pct_pos;
                    while (num_start > 10 && (std::isdigit(static_cast<unsigned char>(line[num_start - 1])) || line[num_start - 1] == '.')) {
                        --num_start;
                    }
                    double pct_d = parse_double_safe(std::string(line.substr(num_start, pct_pos - num_start)), -1.0);
                    if (pct_d >= 0.0) {
                        int pct = std::clamp(static_cast<int>(std::round(pct_d)), 0, 100);
                        std::string info;
                        size_t at_pos = line.find(" at ", pct_pos);
                        if (at_pos != std::string_view::npos) {
                            info = std::string(trim_sv(line.substr(at_pos + 4)));
                        }
                        auto now = std::chrono::steady_clock::now();
                        if (pct != last_pct ||
                            std::chrono::duration_cast<std::chrono::milliseconds>(now - last_emit).count() >= 150) {
                            last_pct = pct;
                            last_emit = now;
                            emit_json({{"type", "progress"}, {"pct", pct}, {"info", info}});
                        }
                    }
                }
            } else if (line.rfind("[Merger]", 0) == 0 || line.rfind("[ExtractAudio]", 0) == 0) {
                emit_json({{"type", "progress"}, {"pct", 99}, {"info", "Post-processing…"}});
            }
        } else {
            // aria2c progress: [#xxxxxx 12MiB/40MiB(30%) CN:8 DL:5.2MiB ETA:5s]
            size_t pct_pos = line.find("%)");
            if (pct_pos != std::string_view::npos) {
                size_t open_p = line.rfind('(', pct_pos);
                if (open_p != std::string_view::npos && pct_pos > open_p + 1) {
                    int pct = -1;
                    auto sv = line.substr(open_p + 1, pct_pos - open_p - 1);
                    if (std::from_chars(sv.data(), sv.data() + sv.size(), pct).ec == std::errc{} && pct >= 0) {
                        pct = std::clamp(pct, 0, 100);
                        std::string info;
                        size_t dl_pos = line.find("DL:");
                        if (dl_pos != std::string_view::npos) {
                            size_t sp = line.find(' ', dl_pos);
                            info = std::string(line.substr(dl_pos + 3, sp == std::string_view::npos ? std::string_view::npos : sp - dl_pos - 3)) + "/s";
                        }
                        emit_json({{"type", "progress"}, {"pct", pct}, {"info", info}});
                    }
                }
            } else if (line.find("Download complete:") != std::string_view::npos) {
                size_t cp = line.find("Download complete:");
                final_path = std::string(trim_sv(line.substr(cp + 18)));
            }
        }
    });

    if (rr.cancelled) {
        emit_json({{"type", "done"}, {"ok", false}, {"cancelled", true}, {"error", "Cancelled"}});
        return 0;
    }

    if (rr.exit_code == 0) {
        int64_t out_sz = 0;
        if (!final_path.empty() && fs::is_regular_file(final_path, ec)) {
            out_sz = static_cast<int64_t>(fs::file_size(final_path, ec));
        }
        emit_json({{"type", "progress"}, {"pct", 100}, {"info", "Downloaded"}});
        emit_json({
            {"type", "done"},
            {"ok", true},
            {"outPath", final_path.empty() ? out_dir : final_path},
            {"outDir", out_dir},
            {"outSize", out_sz}
        });
        return 0;
    }

    emit_json({
        {"type", "done"},
        {"ok", false},
        {"error", rr.stderr_tail.empty() ? ("Download failed (exit " + std::to_string(rr.exit_code) + ")") : rr.stderr_tail}
    });
    return 1;
}

}  // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        emit_json({{"ok", false}, {"error", "Usage: medialab_helper --deps | --probe <path> | --run-video-stdin | --run-image-stdin | --run-pdf-stdin | --run-download-stdin"}});
        return 2;
    }

    std::string_view cmd(argv[1]);
    if (cmd == "--deps") return cmd_deps();
    if (cmd == "--probe" && argc >= 3) return cmd_probe(argv[2]);
    if (cmd == "--run-video-stdin" || cmd == "--run-stdin") return cmd_run_video_stdin();
    if (cmd == "--run-image-stdin") return cmd_run_image_stdin();
    if (cmd == "--run-pdf-stdin") return cmd_run_pdf_stdin();
    if (cmd == "--run-download-stdin") return cmd_run_download_stdin();

    emit_json({{"ok", false}, {"error", std::string("Unknown command: ") + std::string(cmd)}});
    return 2;
}
