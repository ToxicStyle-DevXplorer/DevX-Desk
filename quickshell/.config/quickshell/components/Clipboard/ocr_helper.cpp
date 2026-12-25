// DevX Clipboard NLE Deck native C++20 OCR helper (tesseract + unicode_to_latex + ML fallback)
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s ocr_helper.cpp -o ocr_helper

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <sys/file.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include <nlohmann/json.hpp>

namespace fs = std::filesystem;
using Json = nlohmann::json;
using SteadyClock = std::chrono::steady_clock;

namespace {

inline fs::path base_dir() {
    const char* h = std::getenv("HOME");
    return fs::path(h ? h : "/") / ".local" / "share" / "quickshell" / "clipboard";
}

inline fs::path hist_file() { return base_dir() / "history.json"; }
inline fs::path lock_file() { return base_dir() / ".history.lock"; }

inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\n' || sv.front() == '\r'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\n' || sv.back() == '\r'))
        sv.remove_suffix(1);
    return sv;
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

inline std::pair<int, std::string> run_capture(const std::vector<std::string>& argv, int timeout_ms = 15000) {
    int p[2] = {-1, -1};
    if (::pipe2(p, O_CLOEXEC) != 0) return {127, {}};

    std::vector<char*> cargv;
    cargv.reserve(argv.size() + 1);
    for (const auto& a : argv) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) { ::close(p[0]); ::close(p[1]); return {127, {}}; }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::dup2(devnull, STDERR_FILENO); ::close(devnull); }
        ::dup2(p[1], STDOUT_FILENO);
        ::close(p[0]); ::close(p[1]);
        ::execvp(cargv[0], cargv.data());
        _exit(127);
    }
    ::setpgid(pid, pid);
    ::close(p[1]);
    int fl = ::fcntl(p[0], F_GETFL, 0);
    if (fl >= 0) ::fcntl(p[0], F_SETFL, fl | O_NONBLOCK);

    std::string out;
    out.reserve(4096);
    bool timed_out = false;
    auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[8192];

    while (p[0] >= 0) {
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - SteadyClock::now()).count());
        if (rem <= 0) { timed_out = true; break; }
        struct pollfd pfd{p[0], POLLIN, 0};
        int pr = ::poll(&pfd, 1, rem);
        if (pr < 0) { if (errno == EINTR) continue; break; }
        if (pr == 0) { timed_out = true; break; }
        while (true) {
            ssize_t n = ::read(p[0], buf, sizeof(buf));
            if (n > 0) out.append(buf, static_cast<size_t>(n));
            else if (n == 0) { ::close(p[0]); p[0] = -1; break; }
            else {
                if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                ::close(p[0]); p[0] = -1; break;
            }
        }
    }
    if (p[0] >= 0) ::close(p[0]);
    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0; ::waitpid(pid, &st, 0);
        return {124, {}};
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    return {WIFEXITED(st) ? WEXITSTATUS(st) : 1, std::move(out)};
}

inline std::pair<std::optional<std::string>, std::string> run_tesseract(const std::string& image_path) {
    if (!which_exists("tesseract")) {
        return {std::nullopt, "tesseract not installed (sudo pacman -S tesseract tesseract-data-eng tesseract-data-rus)"};
    }
    const std::vector<std::vector<std::string>> attempts = {
        {"tesseract", image_path, "stdout", "--psm", "6", "-l", "rus+eng"},
        {"tesseract", image_path, "stdout", "--psm", "6", "-l", "eng"},
        {"tesseract", image_path, "stdout", "--psm", "6"},
    };
    for (const auto& cmd : attempts) {
        auto [code, out] = run_capture(cmd, 15000);
        if (code == 0) {
            return {std::string(trim_sv(out)), "tesseract"};
        }
    }
    return {std::nullopt, "tesseract failed"};
}

// Single-pass UTF-8 unicode_to_latex + space collapse (zero std::regex)
inline std::string unicode_to_latex(std::string_view text) {
    static constexpr std::pair<std::string_view, std::string_view> MAP[] = {
        {"∫", "\\int "}, {"∬", "\\iint "}, {"∑", "\\sum "}, {"∏", "\\prod "},
        {"√", "\\sqrt"}, {"∞", "\\infty"}, {"≤", "\\le "}, {"≥", "\\ge "},
        {"≠", "\\ne "}, {"≈", "\\approx "}, {"±", "\\pm "}, {"×", "\\times "},
        {"÷", "\\div "}, {"·", "\\cdot "}, {"→", "\\to "}, {"⇒", "\\Rightarrow "},
        {"∈", "\\in "}, {"∉", "\\notin "}, {"⊂", "\\subset "}, {"∪", "\\cup "},
        {"∩", "\\cap "}, {"∀", "\\forall "}, {"∃", "\\exists "}, {"∂", "\\partial "},
        {"∇", "\\nabla "}, {"α", "\\alpha"}, {"β", "\\beta"}, {"γ", "\\gamma"},
        {"δ", "\\delta"}, {"ε", "\\varepsilon"}, {"θ", "\\theta"}, {"λ", "\\lambda"},
        {"μ", "\\mu"}, {"π", "\\pi"}, {"σ", "\\sigma"}, {"φ", "\\varphi"},
        {"ω", "\\omega"}, {"Ω", "\\Omega"}, {"Δ", "\\Delta"},
    };
    std::string out;
    out.reserve(text.size() * 2);
    bool prev_space = false;

    for (size_t i = 0; i < text.size();) {
        if (text[i] == ' ' || text[i] == '\t') {
            if (!prev_space) { out.push_back(' '); prev_space = true; }
            ++i;
            continue;
        }
        bool matched = false;
        if (static_cast<unsigned char>(text[i]) >= 0x80) {
            for (const auto& [src, dst] : MAP) {
                if (i + src.size() <= text.size() && text.substr(i, src.size()) == src) {
                    for (char c : dst) {
                        if (c == ' ') {
                            if (!prev_space) { out.push_back(' '); prev_space = true; }
                        } else {
                            out.push_back(c);
                            prev_space = false;
                        }
                    }
                    i += src.size();
                    matched = true;
                    break;
                }
            }
        }
        if (!matched) {
            out.push_back(text[i]);
            prev_space = false;
            ++i;
        }
    }
    return std::string(trim_sv(out));
}

inline bool has_python_latex_ml() {
    std::error_code ec;
    const char* home = std::getenv("HOME");
    std::vector<fs::path> roots = {"/usr/lib"};
    if (home) roots.push_back(fs::path(home) / ".local" / "lib");
    for (const auto& root : roots) {
        if (!fs::is_directory(root, ec)) continue;
        for (const auto& entry : fs::directory_iterator(root, ec)) {
            if (ec) break;
            auto name = entry.path().filename().string();
            if (!name.starts_with("python3")) continue;
            fs::path sp = entry.path() / "site-packages";
            if (fs::exists(sp / "rapid_latex_ocr", ec) || fs::exists(sp / "pix2tex", ec)) {
                return true;
            }
        }
    }
    return false;
}

inline void update_cached_ocr(std::string_view item_id, std::string_view mode, const std::string& result) {
    if (item_id.empty()) return;
    std::error_code ec;
    if (!fs::exists(hist_file(), ec)) return;

    int lfd = ::open(lock_file().c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lfd >= 0) ::flock(lfd, LOCK_EX);

    try {
        std::ifstream f(hist_file(), std::ios::in | std::ios::binary);
        if (f) {
            Json items = Json::parse(f);
            if (items.is_array()) {
                for (auto& it : items) {
                    if (it.is_object() && it.value("id", std::string{}) == item_id) {
                        if (mode == "latex") it["ocrLatex"] = result;
                        else it["ocrText"] = result;
                        break;
                    }
                }
                // Compact JSON dump + atomic rename
                fs::path tmp = hist_file();
                tmp += ".tmp." + std::to_string(::getpid());
                std::string payload = items.dump();
                int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
                if (fd >= 0) {
                    size_t off = 0;
                    while (off < payload.size()) {
                        ssize_t w = ::write(fd, payload.data() + off, payload.size() - off);
                        if (w <= 0) break;
                        off += static_cast<size_t>(w);
                    }
                    ::fsync(fd);
                    ::close(fd);
                    fs::rename(tmp, hist_file(), ec);
                }
            }
        }
    } catch (...) {}

    if (lfd >= 0) { ::flock(lfd, LOCK_UN); ::close(lfd); }
}

} // namespace

int main(int argc, char** argv) {
    std::signal(SIGPIPE, SIG_IGN);
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);

    std::string image_path;
    std::string mode = "text";
    std::string item_id;

    for (int i = 1; i < argc; ++i) {
        std::string_view a(argv[i]);
        if (a == "--image" && i + 1 < argc) image_path = argv[++i];
        else if (a == "--mode" && i + 1 < argc) mode = argv[++i];
        else if (a == "--id" && i + 1 < argc) item_id = argv[++i];
    }

    std::error_code ec;
    if (image_path.empty() || !fs::exists(image_path, ec)) {
        std::cout << Json({{"ok", false}, {"engine", "none"}, {"result", "Image file not found"}}).dump() << '\n';
        return 0;
    }

    // For latex mode, delegate to ocr_helper.py ONLY if ML models are installed
    if (mode == "latex" && has_python_latex_ml() && which_exists("python3")) {
        fs::path py = fs::read_symlink("/proc/self/exe", ec).parent_path() / "ocr_helper.py";
        if (fs::exists(py, ec)) {
            auto [code, out] = run_capture({"python3", py.string(), "--image", image_path, "--mode", "latex", "--id", item_id}, 30000);
            if (code == 0 && !trim_sv(out).empty()) {
                std::cout << trim_sv(out) << '\n';
                return 0;
            }
        }
    }

    auto [res, engine] = run_tesseract(image_path);
    if (!res) {
        std::cout << Json({{"ok", false}, {"engine", engine}, {"result", engine}}).dump() << '\n';
        return 0;
    }

    std::string final_res = (mode == "latex") ? unicode_to_latex(*res) : *res;
    std::string final_eng = (mode == "latex") ? "tesseract-math" : engine;
    update_cached_ocr(item_id, mode, final_res);
    std::cout << Json({{"ok", true}, {"engine", final_eng}, {"result", final_res}}).dump() << '\n';
    return 0;
}
