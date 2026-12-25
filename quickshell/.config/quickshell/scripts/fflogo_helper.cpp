#include <algorithm>
#include <cctype>
#include <cerrno>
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
#include <string>
#include <string_view>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;

namespace {

constexpr size_t MAX_IMG_BYTES = 25 * 1024 * 1024;
constexpr size_t MAX_B64_BYTES = 20 * 1024 * 1024;
constexpr size_t MAX_TXT_BYTES = 64 * 1024;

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

bool is_logo_ext(std::string_view ext_low) {
    return ext_low == ".png" || ext_low == ".jpg" || ext_low == ".jpeg" ||
           ext_low == ".webp" || ext_low == ".gif";
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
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
        if (pos == std::string_view::npos) paths = {};
        else paths.remove_prefix(pos + 1);
        if (dir.empty()) dir = ".";
        cand.assign(dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(exe);
        if (::access(cand.c_str(), X_OK) == 0) return true;
    }
    return false;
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

std::string base64_encode(const std::string& in) {
    static constexpr char TBL[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string out;
    out.reserve(((in.size() + 2) / 3) * 4);
    size_t i = 0;
    while (i + 3 <= in.size()) {
        uint32_t v = (static_cast<uint8_t>(in[i]) << 16) |
                     (static_cast<uint8_t>(in[i + 1]) << 8) |
                     static_cast<uint8_t>(in[i + 2]);
        out.push_back(TBL[(v >> 18) & 63]);
        out.push_back(TBL[(v >> 12) & 63]);
        out.push_back(TBL[(v >> 6) & 63]);
        out.push_back(TBL[v & 63]);
        i += 3;
    }
    if (i < in.size()) {
        uint32_t v = static_cast<uint8_t>(in[i]) << 16;
        if (i + 1 < in.size()) v |= static_cast<uint8_t>(in[i + 1]) << 8;
        out.push_back(TBL[(v >> 18) & 63]);
        out.push_back(TBL[(v >> 12) & 63]);
        out.push_back(i + 1 < in.size() ? TBL[(v >> 6) & 63] : '=');
        out.push_back('=');
    }
    return out;
}

struct CmdResult {
    int code = 127;
    std::string out;
};

CmdResult run_capture(const std::vector<std::string>& args, int timeout_ms, size_t max_bytes) {
    CmdResult res;
    if (args.empty()) return res;
    int out_pipe[2]{-1, -1};
    if (::pipe2(out_pipe, O_CLOEXEC) != 0) return res;

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_pipe[0]); ::close(out_pipe[1]);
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
        ::dup2(out_pipe[1], STDOUT_FILENO);
        ::close(out_pipe[0]); ::close(out_pipe[1]);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        _exit(127);
    }

    ::setpgid(pid, pid);
    ::close(out_pipe[1]);
    ::fcntl(out_pipe[0], F_SETFL, O_NONBLOCK);

    char buf[16384];
    int fd = out_pipe[0];
    bool timed_out = false;
    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);

    while (fd >= 0) {
        auto now = std::chrono::steady_clock::now();
        int rem_ms = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem_ms <= 0) { timed_out = true; break; }
        struct pollfd pfd{fd, POLLIN, 0};
        int pr = ::poll(&pfd, 1, rem_ms);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }
        ssize_t n = ::read(fd, buf, sizeof(buf));
        if (n > 0) {
            size_t take = std::min(static_cast<size_t>(n), max_bytes - res.out.size());
            res.out.append(buf, take);
            if (res.out.size() >= max_bytes) { ::close(fd); fd = -1; }
        } else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR)) {
            ::close(fd);
            fd = -1;
        }
    }
    if (fd >= 0) ::close(fd);
    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        return res;
    }
    int status = 0;
    while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    res.code = WIFEXITED(status) ? WEXITSTATUS(status) : 1;
    return res;
}

bool wl_copy_bytes(const std::vector<std::string>& extra_args, std::string_view data) {
    if (!which_exists("wl-copy")) return false;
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
        if (w < 0) { if (errno == EINTR) continue; break; }
        ptr += w;
        rem -= static_cast<size_t>(w);
    }
    ::close(in_pipe[1]);
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    return true;
}

bool wl_copy_file_direct(const std::string& mime, const std::string& path) {
    if (!which_exists("wl-copy")) return false;
    int fd = ::open(path.c_str(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;

    pid_t pid = ::fork();
    if (pid < 0) { ::close(fd); return false; }
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 < 0) _exit(127);
        if (pid2 > 0) _exit(0);
        ::dup2(fd, STDIN_FILENO);
        ::close(fd);
        int devnull = ::open("/dev/null", O_WRONLY);
        if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        const char* argv[] = {"wl-copy", "--type", mime.c_str(), nullptr};
        ::execvp("wl-copy", const_cast<char* const*>(argv));
        _exit(127);
    }
    ::close(fd);
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    return true;
}

std::string clean_cpu_name(std::string_view raw) {
    std::string s(trim_sv(raw));
    for (std::string_view tok : {std::string_view("(R)"), std::string_view("(TM)"), std::string_view("Processor")}) {
        size_t pos = 0;
        while ((pos = s.find(tok, pos)) != std::string::npos) s.erase(pos, tok.size());
    }
    std::string out;
    out.reserve(s.size());
    bool prev_sp = false;
    for (char c : s) {
        bool sp = std::isspace(static_cast<unsigned char>(c));
        if (sp) {
            if (!prev_sp && !out.empty()) out.push_back(' ');
        } else {
            out.push_back(c);
        }
        prev_sp = sp;
    }
    if (!out.empty() && out.back() == ' ') out.pop_back();
    return out.empty() ? "CPU" : out;
}

int cmd_sysinfo() {
    std::string os = "Arch Linux";
    {
        std::ifstream ifs("/etc/os-release");
        std::string ln;
        while (std::getline(ifs, ln)) {
            if (ln.rfind("PRETTY_NAME=", 0) == 0) {
                std::string_view v = trim_sv(std::string_view(ln).substr(12));
                if (v.size() >= 2 && v.front() == '"' && v.back() == '"') v = v.substr(1, v.size() - 2);
                if (!v.empty()) os.assign(v);
                break;
            }
        }
    }
    std::string kern = "linux";
    struct utsname un{};
    if (::uname(&un) == 0) kern = un.release;

    char hbuf[256]{};
    std::string host = (::gethostname(hbuf, sizeof(hbuf) - 1) == 0 && hbuf[0] != '\0') ? std::string(hbuf) : std::string("arch");

    std::string cpu = "CPU";
    {
        std::ifstream ifs("/proc/cpuinfo");
        std::string ln;
        while (std::getline(ifs, ln)) {
            if (ln.rfind("model name", 0) == 0) {
                size_t col = ln.find(':');
                if (col != std::string::npos) {
                    cpu = clean_cpu_name(std::string_view(ln).substr(col + 1));
                    break;
                }
            }
        }
    }
    std::cout << os << '\n' << kern << '\n' << host << '\n' << cpu << '\n';
    return 0;
}

int cmd_scan(const std::string& dir_str) {
    std::error_code ec;
    fs::path dir(dir_str);
    fs::create_directories(dir, ec);

    struct Entry {
        std::string path;
        uint64_t size = 0;
        int64_t mtime = 0;
    };
    std::vector<Entry> entries;
    entries.reserve(64);

    if (fs::is_directory(dir, ec)) {
        fs::recursive_directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec);
        fs::recursive_directory_iterator end;
        for (; it != end && !ec; it.increment(ec)) {
            if (it.depth() > 1) {
                it.disable_recursion_pending();
                continue;
            }
            std::error_code sec;
            if (!it->is_regular_file(sec) || sec) continue;
            std::string ext = to_lower_str(it->path().extension().string());
            if (!is_logo_ext(ext)) continue;

            uint64_t sz = it->file_size(sec);
            if (sec) sz = 0;
            struct stat st{};
            int64_t mt = 0;
            std::string pstr = it->path().string();
            if (::stat(pstr.c_str(), &st) == 0) mt = static_cast<int64_t>(st.st_mtime);
            entries.push_back({std::move(pstr), sz, mt});
        }
    }

    std::sort(entries.begin(), entries.end(), [](const Entry& a, const Entry& b) {
        return a.path < b.path;
    });
    for (const auto& e : entries) {
        std::cout << e.path << '\t' << e.size << '\t' << e.mtime << '\n';
    }
    return 0;
}

int cmd_copy_image(const std::string& path) {
    std::error_code ec;
    if (!fs::is_regular_file(path, ec)) return 1;
    std::string ext = to_lower_str(fs::path(path).extension().string());
    if (ext == ".png") {
        if (!wl_copy_file_direct("image/png", path)) return 1;
    } else if (which_exists("magick")) {
        auto r = run_capture({"magick", path + "[0]", "png:-"}, 5000, MAX_IMG_BYTES);
        if (r.code != 0 || r.out.empty() || !wl_copy_bytes({"--type", "image/png"}, r.out)) return 1;
    } else if (which_exists("ffmpeg")) {
        auto r = run_capture({"ffmpeg", "-v", "error", "-i", path, "-vframes", "1", "-f", "image2pipe", "-vcodec", "png", "-"}, 5000, MAX_IMG_BYTES);
        if (r.code != 0 || r.out.empty() || !wl_copy_bytes({"--type", "image/png"}, r.out)) return 1;
    } else {
        if (!wl_copy_file_direct("image/png", path)) return 1;
    }
    std::cout << "Copied PNG image to clipboard\n";
    return 0;
}

int cmd_copy_base64(const std::string& path) {
    std::error_code ec;
    if (!fs::is_regular_file(path, ec)) return 1;
    auto sz = fs::file_size(path, ec);
    if (ec || sz > MAX_B64_BYTES) return 1;

    std::ifstream ifs(path, std::ios::binary);
    if (!ifs) return 1;
    std::string raw(static_cast<size_t>(sz), '\0');
    ifs.read(raw.data(), static_cast<std::streamsize>(sz));

    std::string ext = to_lower_str(fs::path(path).extension().string());
    const char* mime = "image/png";
    if (ext == ".jpg" || ext == ".jpeg") mime = "image/jpeg";
    else if (ext == ".webp") mime = "image/webp";
    else if (ext == ".gif") mime = "image/gif";

    std::string b64 = base64_encode(raw);
    std::string uri;
    uri.reserve(20 + b64.size());
    uri.append("data:").append(mime).append(";base64,").append(b64);
    if (!wl_copy_bytes({}, uri)) return 1;
    std::cout << "Copied Base64 URI (" << (b64.size() / 1024) << " KB)\n";
    return 0;
}

std::string now_ts() {
    std::time_t t = std::time(nullptr);
    std::tm tm_now{};
    localtime_r(&t, &tm_now);
    char buf[32];
    std::strftime(buf, sizeof(buf), "%Y%m%d_%H%M%S", &tm_now);
    return std::string(buf);
}

int cmd_paste(const std::string& dest_dir, bool preview_only) {
    auto r_types = run_capture({"wl-paste", "--list-types"}, 2500, MAX_TXT_BYTES);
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

    const std::pair<const char*, const char*> img_map[] = {
        {"image/png", ".png"}, {"image/gif", ".gif"},
        {"image/webp", ".webp"}, {"image/jpeg", ".jpg"}
    };
    std::string ts = now_ts();
    std::error_code ec;
    fs::create_directories(dest_dir, ec);

    for (const auto& [mime, ext] : img_map) {
        if (types.count(mime)) {
            auto r_img = run_capture({"wl-paste", "--type", mime}, 4000, MAX_IMG_BYTES);
            if (r_img.code == 0 && !r_img.out.empty()) {
                fs::path out = preview_only
                    ? fs::path("/tmp") / (std::string("fflogo_clip_preview") + ext)
                    : fs::path(dest_dir) / ("pasted_" + ts + ext);
                std::ofstream ofs(out, std::ios::binary | std::ios::trunc);
                ofs.write(r_img.out.data(), static_cast<std::streamsize>(r_img.out.size()));
                ofs.close();
                std::cout << (preview_only ? "PREVIEW:" : "SAVED:") << out.string() << '\n';
                return 0;
            }
        }
    }

    auto r_txt = run_capture({"wl-paste", "--no-newline"}, 2500, MAX_TXT_BYTES);
    std::string_view sv = trim_sv(r_txt.out);
    while (!sv.empty()) {
        size_t nl = sv.find('\n');
        std::string_view ln = trim_sv(nl == std::string_view::npos ? sv : sv.substr(0, nl));
        if (nl == std::string_view::npos) sv = {};
        else sv.remove_prefix(nl + 1);
        if (ln.empty()) continue;
        std::string path_s;
        if (ln.rfind("file://", 0) == 0) {
            std::string_view rest = ln.substr(7);
            if (rest.rfind("localhost/", 0) == 0) rest = rest.substr(9);
            path_s = percent_decode(rest);
        } else {
            path_s.assign(ln);
        }
        fs::path src(path_s);
        std::string ext = to_lower_str(src.extension().string());
        if (fs::is_regular_file(src, ec) && !ec && is_logo_ext(ext)) {
            if (preview_only) {
                std::cout << "PREVIEW:" << src.string() << '\n';
            } else {
                fs::path out = fs::path(dest_dir) / src.filename();
                std::error_code eq_ec;
                bool same = fs::exists(out, eq_ec) && fs::equivalent(src, out, eq_ec);
                if (!same) fs::copy_file(src, out, fs::copy_options::overwrite_existing, ec);
                std::cout << "SAVED:" << out.string() << '\n';
            }
            return 0;
        }
    }

    std::cout << "ERR:Clipboard does not contain an image or file path\n";
    return 0;
}

int cmd_save_clip(const std::string& src_path, const std::string& dest_dir) {
    std::error_code ec;
    fs::path src(src_path);
    if (!fs::is_regular_file(src, ec)) return 1;
    fs::create_directories(dest_dir, ec);
    std::string ext = src.extension().string();
    if (ext.empty()) ext = ".png";
    fs::path out = fs::path(dest_dir) / ("pasted_" + now_ts() + ext);
    if (!fs::copy_file(src, out, fs::copy_options::overwrite_existing, ec)) return 1;
    std::cout << out.string() << '\n';
    return 0;
}

int cmd_trash(const std::string& src_path) {
    const char* home = std::getenv("HOME");
    if (!home || home[0] == '\0') return 1;
    std::error_code ec;
    fs::path src(src_path);
    if (!fs::exists(src, ec)) return 1;
    fs::path trash_files = fs::path(home) / ".local/share/Trash/files";
    fs::create_directories(trash_files, ec);
    auto ts = static_cast<long long>(std::time(nullptr));
    fs::path dst = trash_files / (std::to_string(ts) + "_" + src.filename().string());
    fs::rename(src, dst, ec);
    if (ec) {
        // Cross-device fallback (EXDEV)
        ec.clear();
        if (!fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec)) return 1;
        fs::remove(src, ec);
    }
    return 0;
}

} // namespace

int main(int argc, char* argv[]) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) return 1;
    std::string_view cmd(argv[1]);

    if (cmd == "sysinfo") return cmd_sysinfo();
    if (cmd == "scan" && argc >= 3) return cmd_scan(argv[2]);
    if (cmd == "copy-text" && argc >= 3) {
        if (!wl_copy_bytes({}, argv[2])) return 1;
        if (argc >= 4 && argv[3][0] != '\0') std::cout << argv[3] << '\n';
        return 0;
    }
    if (cmd == "copy-uri" && argc >= 3) {
        std::string uri = percent_encode_uri(argv[2]) + "\r\n";
        if (!wl_copy_bytes({"--type", "text/uri-list"}, uri)) return 1;
        std::cout << "Copied file URI (ready for Ctrl+V)\n";
        return 0;
    }
    if (cmd == "copy-image" && argc >= 3) return cmd_copy_image(argv[2]);
    if (cmd == "copy-base64" && argc >= 3) return cmd_copy_base64(argv[2]);
    if (cmd == "paste" && argc >= 4) return cmd_paste(argv[2], std::string_view(argv[3]) == "1");
    if (cmd == "save-clip" && argc >= 4) return cmd_save_clip(argv[2], argv[3]);
    if (cmd == "trash" && argc >= 3) return cmd_trash(argv[2]);
    return 1;
}
