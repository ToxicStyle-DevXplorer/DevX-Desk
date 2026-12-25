// DevX Studio Suite — Native C++20 DiagramEditor & FormulaEditor Render Backend
// 1-to-1 replacement for studio_render.py with stdin JSON/text payloads,
// pipe2(O_CLOEXEC) + setpgid + poll() timeouts, sandboxed PlantUML & LaTeX,
// and detached double-fork wl-copy PNG support.
#include <algorithm>
#include <chrono>
#include <cmath>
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
#include <regex>
#include <sstream>
#include <string>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

static std::string get_home() {
    const char* h = std::getenv("HOME");
    return h ? std::string(h) : "";
}

static std::string expand_user(const std::string& p) {
    if (p == "~") return get_home();
    if (p.size() >= 2 && p[0] == '~' && p[1] == '/') return get_home() + p.substr(1);
    return p;
}

static std::string abs_path(const std::string& p) {
    std::error_code ec;
    fs::path fp = fs::absolute(fs::path(expand_user(p)), ec);
    return fp.lexically_normal().string();
}

static std::string to_lower_ascii(std::string s) {
    for (char& c : s) {
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + ('a' - 'A'));
    }
    return s;
}

static std::string trim(const std::string& s) {
    size_t a = 0;
    while (a < s.size() && (s[a] == ' ' || s[a] == '\t' || s[a] == '\r' || s[a] == '\n')) ++a;
    size_t b = s.size();
    while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r' || s[b - 1] == '\n')) --b;
    return s.substr(a, b - a);
}

static std::string read_all_stdin() {
    std::ostringstream ss;
    ss << std::cin.rdbuf();
    return ss.str();
}

static std::string find_in_path(const std::string& bin) {
    if (bin.empty()) return "";
    if (bin.find('/') != std::string::npos) {
        return access(bin.c_str(), X_OK) == 0 ? bin : "";
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return "";
    std::string path_s(path_env);
    size_t pos = 0;
    while (pos <= path_s.size()) {
        size_t next = path_s.find(':', pos);
        std::string dir = (next == std::string::npos) ? path_s.substr(pos) : path_s.substr(pos, next - pos);
        if (dir.empty()) dir = ".";
        std::string cand = dir + "/" + bin;
        if (access(cand.c_str(), X_OK) == 0) return cand;
        if (next == std::string::npos) break;
        pos = next + 1;
    }
    return "";
}

static bool atomic_write_bytes(const std::string& path, const std::string& content, std::string& err) {
    try {
        fs::path target = fs::absolute(fs::path(expand_user(path)));
        fs::path parent = target.parent_path();
        if (!parent.empty()) fs::create_directories(parent);
        std::string tmpl = (parent / ".devx_rend_XXXXXX").string();
        std::vector<char> buf(tmpl.begin(), tmpl.end());
        buf.push_back('\0');
        int fd = mkstemp(buf.data());
        if (fd < 0) { err = std::strerror(errno); return false; }
        std::string tmp(buf.data());
        size_t w = 0;
        while (w < content.size()) {
            ssize_t n = write(fd, content.data() + w, content.size() - w);
            if (n < 0) {
                if (errno == EINTR) continue;
                err = std::strerror(errno);
                close(fd);
                unlink(tmp.c_str());
                return false;
            }
            w += static_cast<size_t>(n);
        }
        close(fd);
        std::error_code ec;
        fs::rename(tmp, target, ec);
        if (ec) { unlink(tmp.c_str()); err = ec.message(); return false; }
        return true;
    } catch (const std::exception& e) {
        err = e.what();
        return false;
    }
}

struct CmdRes {
    int code = -1;
    bool timed_out = false;
    std::string out;
    std::string err;
};

static CmdRes run_cmd(const std::vector<std::string>& args,
                      const std::string& stdin_data = "",
                      int timeout_ms = 20000,
                      const std::vector<std::pair<std::string, std::string>>& extra_env = {}) {
    CmdRes res;
    int in_p[2] = {-1, -1}, out_p[2] = {-1, -1}, err_p[2] = {-1, -1};
    if (pipe2(in_p, O_CLOEXEC) != 0 || pipe2(out_p, O_CLOEXEC) != 0 || pipe2(err_p, O_CLOEXEC) != 0) {
        res.err = "pipe2 failed";
        return res;
    }
    pid_t pid = fork();
    if (pid < 0) {
        for (int fd : {in_p[0], in_p[1], out_p[0], out_p[1], err_p[0], err_p[1]}) if (fd >= 0) close(fd);
        res.err = "fork failed";
        return res;
    }
    if (pid == 0) {
        setpgid(0, 0);
        dup2(in_p[0], STDIN_FILENO);
        dup2(out_p[1], STDOUT_FILENO);
        dup2(err_p[1], STDERR_FILENO);
        for (const auto& [k, v] : extra_env) setenv(k.c_str(), v.c_str(), 1);
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        execvp(argv[0], argv.data());
        _exit(127);
    }

    close(in_p[0]);
    close(out_p[1]);
    close(err_p[1]);

    fcntl(in_p[1], F_SETFL, O_NONBLOCK);
    fcntl(out_p[0], F_SETFL, O_NONBLOCK);
    fcntl(err_p[0], F_SETFL, O_NONBLOCK);

    size_t in_off = 0;
    if (stdin_data.empty()) { close(in_p[1]); in_p[1] = -1; }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[8192];

    while (in_p[1] >= 0 || out_p[0] >= 0 || err_p[0] >= 0) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) {
            res.timed_out = true;
            kill(-pid, SIGKILL);
            break;
        }
        struct pollfd pfds[3];
        int nfds = 0;
        int idx_in = -1, idx_out = -1, idx_err = -1;
        if (in_p[1] >= 0) { idx_in = nfds; pfds[nfds++] = {in_p[1], POLLOUT, 0}; }
        if (out_p[0] >= 0) { idx_out = nfds; pfds[nfds++] = {out_p[0], POLLIN, 0}; }
        if (err_p[0] >= 0) { idx_err = nfds; pfds[nfds++] = {err_p[0], POLLIN, 0}; }

        int pr = poll(pfds, nfds, std::min(rem, 200));
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) continue;

        if (idx_in >= 0 && (pfds[idx_in].revents & (POLLOUT | POLLERR | POLLHUP))) {
            ssize_t n = write(in_p[1], stdin_data.data() + in_off, stdin_data.size() - in_off);
            if (n > 0) {
                in_off += static_cast<size_t>(n);
                if (in_off >= stdin_data.size()) { close(in_p[1]); in_p[1] = -1; }
            } else if (n < 0 && errno != EAGAIN && errno != EINTR) {
                close(in_p[1]); in_p[1] = -1;
            }
        }
        if (idx_out >= 0 && (pfds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = read(out_p[0], buf, sizeof(buf));
            if (n > 0) res.out.append(buf, static_cast<size_t>(n));
            else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR)) { close(out_p[0]); out_p[0] = -1; }
        }
        if (idx_err >= 0 && (pfds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t n = read(err_p[0], buf, sizeof(buf));
            if (n > 0) res.err.append(buf, static_cast<size_t>(n));
            else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR)) { close(err_p[0]); err_p[0] = -1; }
        }
    }

    if (in_p[1] >= 0) close(in_p[1]);
    if (out_p[0] >= 0) close(out_p[0]);
    if (err_p[0] >= 0) close(err_p[0]);

    int status = 0;
    waitpid(pid, &status, 0);
    if (!res.timed_out) {
        if (WIFEXITED(status)) res.code = WEXITSTATUS(status);
        else res.code = -1;
    }
    return res;
}

static int extract_error_line(const std::string& text) {
    if (text.empty()) return 0;
    static const std::regex r1(R"((?:line|строка)\s*[:#]?\s*(\d+))", std::regex::icase);
    static const std::regex r2(R"(:(\d+):\d+:)");
    static const std::regex r3(R"((?:^|\n)l\.(\d+)\b)");
    std::smatch m;
    for (const auto* r : {&r1, &r2, &r3}) {
        if (std::regex_search(text, m, *r)) {
            try { return std::stoi(m[1].str()); } catch (...) {}
        }
    }
    return 0;
}

static std::string clean_err(const std::string& stderr_s, const std::string& stdout_s = "") {
    std::string raw = trim(stderr_s);
    if (raw.empty()) raw = trim(stdout_s);
    if (raw.empty()) return "Ошибка рендера";
    std::istringstream iss(raw);
    std::string line, first;
    while (std::getline(iss, line)) {
        line = trim(line);
        if (line.empty()) continue;
        if (first.empty()) first = line;
        std::string low = to_lower_ascii(line);
        if (low.find("error") != std::string::npos || low.find("syntax") != std::string::npos ||
            low.find("expected") != std::string::npos || low.find("undefined") != std::string::npos ||
            low.find("unknown") != std::string::npos || low.find("failed") != std::string::npos ||
            low.find('!') != std::string::npos) {
            return line.size() > 280 ? line.substr(0, 280) : line;
        }
    }
    return first.size() > 280 ? first.substr(0, 280) : first;
}

static std::string ensure_tmp_dir(const std::string& subdir) {
    fs::path d = fs::path(get_home()) / ".cache/devx-studio/render-tmp" / subdir;
    std::error_code ec;
    fs::create_directories(d, ec);
    return d.string();
}

static json convert_svg_to_png(const std::string& svg_path, const std::string& png_path, double scale = 2.0, int dpi = 0) {
    std::string rsvg = find_in_path("rsvg-convert");
    if (rsvg.empty()) return {{"ok", false}, {"error", "rsvg-convert не установлен"}};
    std::string ap_png = abs_path(png_path);
    std::error_code ec;
    fs::create_directories(fs::path(ap_png).parent_path(), ec);
    std::vector<std::string> cmd = {rsvg, "-f", "png"};
    if (dpi > 0) {
        cmd.push_back("-d"); cmd.push_back(std::to_string(dpi));
        cmd.push_back("-p"); cmd.push_back(std::to_string(dpi));
    } else {
        double z = std::clamp(scale, 0.5, 6.0);
        cmd.push_back("-z"); cmd.push_back(std::to_string(z));
    }
    cmd.push_back("-o"); cmd.push_back(ap_png);
    cmd.push_back(svg_path);
    CmdRes r = run_cmd(cmd, "", 20000);
    if (r.timed_out) return {{"ok", false}, {"error", "Таймаут rsvg-convert"}};
    if (r.code != 0) return {{"ok", false}, {"error", clean_err(r.err, r.out)}};
    return {{"ok", true}, {"outPath", ap_png}};
}

static json copy_png_to_clipboard(const std::string& png_path) {
    std::string wl_copy = find_in_path("wl-copy");
    if (wl_copy.empty()) return {{"ok", false}, {"error", "wl-copy не установлен"}};
    std::error_code ec;
    if (png_path.empty() || !fs::is_regular_file(png_path, ec)) {
        return {{"ok", false}, {"error", "PNG-файл для копирования не найден"}};
    }
    std::ifstream in(png_path, std::ios::binary);
    if (!in) return {{"ok", false}, {"error", "Не удалось открыть PNG"}};
    std::string data((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());

    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return {{"ok", false}, {"error", "pipe2 failed"}};
    pid_t pid = fork();
    if (pid < 0) { close(pfd[0]); close(pfd[1]); return {{"ok", false}, {"error", "fork failed"}}; }
    if (pid == 0) {
        // Double fork so wl-copy is fully detached and never blocks parent
        pid_t pid2 = fork();
        if (pid2 == 0) {
            setsid();
            dup2(pfd[0], STDIN_FILENO);
            int devnull = open("/dev/null", O_WRONLY);
            if (devnull >= 0) { dup2(devnull, STDOUT_FILENO); dup2(devnull, STDERR_FILENO); close(devnull); }
            close(pfd[0]);
            close(pfd[1]);
            execl(wl_copy.c_str(), "wl-copy", "-t", "image/png", nullptr);
            _exit(127);
        }
        _exit(0);
    }
    close(pfd[0]);
    int st = 0;
    waitpid(pid, &st, 0);
    size_t w = 0;
    while (w < data.size()) {
        ssize_t n = write(pfd[1], data.data() + w, data.size() - w);
        if (n < 0) {
            if (errno == EINTR) continue;
            break;
        }
        w += static_cast<size_t>(n);
    }
    close(pfd[1]);
    return {{"ok", true}, {"bytes", data.size()}};
}

static int64_t now_ms_mod() {
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::system_clock::now().time_since_epoch()).count();
    return ms % 100000;
}

static json cmd_render_diagram(const json& opts) {
    auto t0 = std::chrono::steady_clock::now();
    auto elapsed = [&]() {
        double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        return std::round(ms * 10.0) / 10.0;
    };

    std::string engine = to_lower_ascii(opts.value("engine", std::string("mermaid")));
    std::string gv_layout = to_lower_ascii(opts.value("gvLayout", std::string("dot")));
    if (gv_layout != "dot" && gv_layout != "neato" && gv_layout != "fdp" && gv_layout != "circo") gv_layout = "dot";
    std::string code = opts.value("code", std::string(""));
    std::string fmt = (to_lower_ascii(opts.value("format", std::string("svg"))) == "png") ? "png" : "svg";
    std::string theme_mode = to_lower_ascii(opts.value("themeMode", std::string("theme")));
    bool is_dark = opts.value("isDark", true);
    std::string bg_hex = opts.value("bgHex", std::string("#14161e"));
    if (bg_hex.empty()) bg_hex = "#14161e";
    int scale = std::clamp(opts.value("scale", 2), 1, 4);
    int gen = opts.value("gen", 0);
    std::string custom_out = trim(opts.value("outPath", std::string("")));

    if (trim(code).empty()) return {{"ok", false}, {"gen", gen}, {"error", "Пустой код диаграммы"}, {"errorLine", 0}};

    std::string work_dir = ensure_tmp_dir("diagrams");
    std::string tag = "diag_" + std::to_string(gen) + "_" + std::to_string(now_ms_mod());
    std::string out_file = !custom_out.empty() ? abs_path(custom_out) : (work_dir + "/" + tag + "." + fmt);
    std::error_code ec;
    fs::create_directories(fs::path(out_file).parent_path(), ec);
    std::string werr;

    if (engine == "mermaid") {
        std::string mmdc = find_in_path("mmdc");
        if (mmdc.empty()) return {{"ok", false}, {"gen", gen}, {"missingEngine", "mermaid"}, {"error", "Mermaid CLI (mmdc) не установлен"}};
        std::string src_file = work_dir + "/" + tag + ".mmd";
        if (!atomic_write_bytes(src_file, code, werr)) return {{"ok", false}, {"gen", gen}, {"error", werr}, {"errorLine", 0}};
        std::string m_theme = (theme_mode == "light") ? "default" : (is_dark ? "dark" : "default");
        std::string m_bg = (theme_mode == "transparent") ? "transparent" : (theme_mode == "light" ? "#ffffff" : bg_hex);
        std::vector<std::string> cmd = {mmdc, "-i", src_file, "-o", out_file, "-t", m_theme, "-b", m_bg};
        if (fmt == "png") { cmd.push_back("-s"); cmd.push_back(std::to_string(scale)); }
        CmdRes r = run_cmd(cmd, "", 25000);
        if (r.timed_out) return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера Mermaid (>25с)"}, {"errorLine", 0}};
        if (r.code != 0 || !fs::is_regular_file(out_file, ec)) {
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r.err, r.out)},
                    {"errorLine", extract_error_line(r.err + "\n" + r.out)},
                    {"stderr", r.err.substr(0, 600)}};
        }
        return {{"ok", true}, {"gen", gen}, {"engine", "mermaid"}, {"format", fmt}, {"outPath", out_file}, {"elapsedMs", elapsed()}};
    }

    if (engine == "graphviz") {
        std::string gv_bin = find_in_path(gv_layout);
        if (gv_bin.empty()) gv_bin = find_in_path("dot");
        if (gv_bin.empty()) return {{"ok", false}, {"gen", gen}, {"missingEngine", "graphviz"}, {"error", "Graphviz (" + gv_layout + ") не установлен"}};
        std::string src_file = work_dir + "/" + tag + ".dot";
        if (!atomic_write_bytes(src_file, code, werr)) return {{"ok", false}, {"gen", gen}, {"error", werr}, {"errorLine", 0}};
        std::string gv_bg = (theme_mode == "transparent") ? "transparent" : (theme_mode == "light" ? "#ffffff" : bg_hex);
        std::string svg_tmp = (fmt == "svg") ? out_file : (work_dir + "/" + tag + "_gv.svg");
        CmdRes r = run_cmd({gv_bin, "-Tsvg", "-Gbgcolor=" + gv_bg, "-o", svg_tmp, src_file}, "", 20000);
        if (r.timed_out) return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера Graphviz"}, {"errorLine", 0}};
        if (r.code != 0 || !fs::is_regular_file(svg_tmp, ec)) {
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r.err, r.out)},
                    {"errorLine", extract_error_line(r.err)}, {"stderr", r.err.substr(0, 600)}};
        }
        if (fmt == "png") {
            if (!find_in_path("rsvg-convert").empty()) {
                json conv = convert_svg_to_png(svg_tmp, out_file, static_cast<double>(scale));
                if (!conv.value("ok", false)) return {{"ok", false}, {"gen", gen}, {"error", conv.value("error", std::string("Ошибка PNG"))}, {"errorLine", 0}};
            } else {
                CmdRes r2 = run_cmd({gv_bin, "-Tpng", "-Gbgcolor=" + gv_bg, "-Gdpi=" + std::to_string(96 * scale), "-o", out_file, src_file}, "", 20000);
                if (r2.code != 0) return {{"ok", false}, {"gen", gen}, {"error", clean_err(r2.err, r2.out)}, {"errorLine", 0}};
            }
        }
        return {{"ok", true}, {"gen", gen}, {"engine", "graphviz"}, {"gvLayout", gv_layout}, {"format", fmt}, {"outPath", out_file}, {"elapsedMs", elapsed()}};
    }

    if (engine == "plantuml") {
        std::string puml = find_in_path("plantuml");
        if (puml.empty()) return {{"ok", false}, {"gen", gen}, {"missingEngine", "plantuml"}, {"error", "PlantUML не установлен"}};
        std::string prepared = code;
        std::string low = to_lower_ascii(prepared);
        if (low.find("@startuml") == std::string::npos && low.find("@startmindmap") == std::string::npos && low.find("@startwbs") == std::string::npos) {
            prepared = "@startuml\n" + prepared + "\n@enduml\n";
            low = to_lower_ascii(prepared);
        }
        if (theme_mode == "transparent" && low.find("backgroundcolor") == std::string::npos) {
            static const std::regex start_re(R"((@start\w+\s*\n))", std::regex::icase);
            prepared = std::regex_replace(prepared, start_re, "$1skinparam backgroundColor transparent\n", std::regex_constants::format_first_only);
        }
        std::string svg_tmp = (fmt == "svg") ? out_file : (work_dir + "/" + tag + "_puml.svg");
        std::string tflag = (fmt == "svg" || !find_in_path("rsvg-convert").empty()) ? "-tsvg" : "-tpng";
        CmdRes r = run_cmd({puml, "-DPLANTUML_SECURITY_PROFILE=SANDBOX", tflag, "-pipe"}, prepared, 30000,
                           {{"PLANTUML_SECURITY_PROFILE", "SANDBOX"}});
        if (r.timed_out) return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера PlantUML"}, {"errorLine", 0}};
        if (r.code != 0 || r.out.empty()) {
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r.err)},
                    {"errorLine", extract_error_line(r.err)}, {"stderr", r.err.substr(0, 600)}};
        }
        std::string target_first = (tflag == "-tsvg") ? svg_tmp : out_file;
        if (!atomic_write_bytes(target_first, r.out, werr)) return {{"ok", false}, {"gen", gen}, {"error", werr}, {"errorLine", 0}};
        if (fmt == "png" && tflag == "-tsvg") {
            json conv = convert_svg_to_png(svg_tmp, out_file, static_cast<double>(scale));
            if (!conv.value("ok", false)) return {{"ok", false}, {"gen", gen}, {"error", conv.value("error", std::string("Ошибка PNG"))}, {"errorLine", 0}};
        }
        return {{"ok", true}, {"gen", gen}, {"engine", "plantuml"}, {"format", fmt}, {"outPath", out_file}, {"elapsedMs", elapsed()}};
    }

    return {{"ok", false}, {"gen", gen}, {"error", "Неизвестный движок диаграмм: " + engine}, {"errorLine", 0}};
}

static std::string sanitize_hex(const std::string& col, const std::string& fallback = "#ffffff") {
    std::string s = trim(col);
    static const std::regex hex_re(R"(^#[0-9a-fA-F]{6}$)");
    return std::regex_match(s, hex_re) ? s : fallback;
}

static json cmd_render_formula(const json& opts) {
    auto t0 = std::chrono::steady_clock::now();
    auto elapsed = [&]() {
        double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        return std::round(ms * 10.0) / 10.0;
    };

    std::string engine = to_lower_ascii(opts.value("engine", std::string("typst")));
    std::string code = trim(opts.value("code", std::string("")));
    std::string fmt = (to_lower_ascii(opts.value("format", std::string("svg"))) == "png") ? "png" : "svg";
    std::string color_hex = sanitize_hex(opts.value("colorHex", std::string("#ffffff")), "#ffffff");
    int dpi = std::clamp(opts.value("dpi", 240), 96, 600);
    int gen = opts.value("gen", 0);
    std::string custom_out = trim(opts.value("outPath", std::string("")));

    if (code.empty()) return {{"ok", false}, {"gen", gen}, {"error", "Введите формулу"}, {"errorLine", 0}};

    std::string work_dir = ensure_tmp_dir("formulas");
    std::string tag = "math_" + std::to_string(gen) + "_" + std::to_string(now_ms_mod());
    std::string out_file = !custom_out.empty() ? abs_path(custom_out) : (work_dir + "/" + tag + "." + fmt);
    std::error_code ec;
    fs::create_directories(fs::path(out_file).parent_path(), ec);
    std::string werr;

    if (engine == "typst") {
        std::string typst = find_in_path("typst");
        if (typst.empty()) return {{"ok", false}, {"gen", gen}, {"missingEngine", "typst"}, {"error", "Typst не установлен (sudo pacman -S typst)"}};
        std::string body = (code.size() >= 2 && code.front() == '$' && code.back() == '$') ? code : ("$ " + code + " $");
        std::string typ_src = "#set page(width: auto, height: auto, margin: 8pt, fill: none)\n"
                              "#set text(size: 18pt, fill: rgb(\"" + color_hex + "\"))\n" + body + "\n";
        std::string src_file = work_dir + "/" + tag + ".typ";
        if (!atomic_write_bytes(src_file, typ_src, werr)) return {{"ok", false}, {"gen", gen}, {"error", werr}, {"errorLine", 0}};
        std::vector<std::string> cmd = {typst, "compile", "--format", fmt};
        if (fmt == "png") { cmd.push_back("--ppi"); cmd.push_back(std::to_string(dpi)); }
        cmd.push_back(src_file);
        cmd.push_back(out_file);
        CmdRes r = run_cmd(cmd, "", 15000);
        if (r.timed_out) return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера Typst"}, {"errorLine", 0}};
        if (r.code != 0 || !fs::is_regular_file(out_file, ec)) {
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r.err, r.out)},
                    {"errorLine", extract_error_line(r.err)}, {"stderr", r.err.substr(0, 600)}};
        }
        return {{"ok", true}, {"gen", gen}, {"engine", "typst"}, {"format", fmt}, {"outPath", out_file}, {"elapsedMs", elapsed()}};
    }

    if (engine == "latex") {
        std::string latex = find_in_path("latex");
        std::string dvisvgm = find_in_path("dvisvgm");
        if (latex.empty() || dvisvgm.empty()) {
            return {{"ok", false}, {"gen", gen}, {"missingEngine", "latex"},
                    {"error", "LaTeX / dvisvgm не установлены (рекомендуем sudo pacman -S typst)"}};
        }
        std::string hex_bare = color_hex.substr(1);
        for (char& c : hex_bare) if (c >= 'a' && c <= 'z') c = static_cast<char>(c - ('a' - 'A'));
        std::string inner = code;
        if (inner.size() >= 4 && inner.substr(0, 2) == "$$" && inner.substr(inner.size() - 2) == "$$") {
            inner = trim(inner.substr(2, inner.size() - 4));
        } else if (inner.size() >= 2 && inner.front() == '$' && inner.back() == '$') {
            inner = trim(inner.substr(1, inner.size() - 2));
        }
        std::string tex_src =
            "\\documentclass[preview,border=6pt]{standalone}\n"
            "\\usepackage{amsmath,amssymb,amsfonts,xcolor}\n"
            "\\begin{document}\n"
            "\\color[HTML]{" + hex_bare + "}\n"
            "\\[" + inner + "\\]\n"
            "\\end{document}\n";

        std::string tmpl = work_dir + "/" + tag + "_XXXXXX";
        std::vector<char> tbuf(tmpl.begin(), tmpl.end());
        tbuf.push_back('\0');
        char* td_c = mkdtemp(tbuf.data());
        if (!td_c) return {{"ok", false}, {"gen", gen}, {"error", "mkdtemp failed"}, {"errorLine", 0}};
        std::string td(td_c);
        auto cleanup_td = [&]() { fs::remove_all(td, ec); };

        std::string tex_file = td + "/formula.tex";
        std::string dvi_file = td + "/formula.dvi";
        std::string svg_file = (fmt == "svg") ? out_file : (td + "/formula.svg");
        if (!atomic_write_bytes(tex_file, tex_src, werr)) { cleanup_td(); return {{"ok", false}, {"gen", gen}, {"error", werr}, {"errorLine", 0}}; }

        CmdRes r = run_cmd({latex, "-no-shell-escape", "-interaction=nonstopmode", "-halt-on-error",
                            "-output-directory=" + td, tex_file}, "", 20000,
                           {{"openin_any", "p"}, {"openout_any", "p"}, {"shell_escape", "f"}});
        if (r.timed_out) { cleanup_td(); return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера LaTeX"}, {"errorLine", 0}}; }
        if (r.code != 0 || !fs::is_regular_file(dvi_file, ec)) {
            cleanup_td();
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r.err, r.out)},
                    {"errorLine", extract_error_line(r.out + "\n" + r.err)},
                    {"stderr", (r.out.empty() ? r.err : r.out).substr(0, 600)}};
        }
        CmdRes r2 = run_cmd({dvisvgm, "--no-fonts", "--exact-bbox", "--scale=1.6", "-o", svg_file, dvi_file}, "", 15000);
        if (r2.timed_out) { cleanup_td(); return {{"ok", false}, {"gen", gen}, {"error", "Таймаут рендера LaTeX"}, {"errorLine", 0}}; }
        if (r2.code != 0 || !fs::is_regular_file(svg_file, ec)) {
            cleanup_td();
            return {{"ok", false}, {"gen", gen}, {"error", clean_err(r2.err, r2.out)}, {"errorLine", 0}};
        }
        if (fmt == "png") {
            json conv = convert_svg_to_png(svg_file, out_file, 1.0, dpi);
            if (!conv.value("ok", false)) {
                cleanup_td();
                return {{"ok", false}, {"gen", gen}, {"error", conv.value("error", std::string("Ошибка PNG"))}, {"errorLine", 0}};
            }
        }
        cleanup_td();
        return {{"ok", true}, {"gen", gen}, {"engine", "latex"}, {"format", fmt}, {"outPath", out_file}, {"elapsedMs", elapsed()}};
    }

    return {{"ok", false}, {"gen", gen}, {"error", "Неизвестный движок формул: " + engine}, {"errorLine", 0}};
}

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        std::cout << json({{"ok", false}, {"error", "usage"}}).dump() << '\n';
        return 0;
    }
    std::string cmd = argv[1];
    json out;
    try {
        if (cmd == "--write-text-stdin" && argc >= 3) {
            std::string content = read_all_stdin();
            std::string err;
            if (!atomic_write_bytes(argv[2], content, err)) out = {{"ok", false}, {"error", err}};
            else out = {{"ok", true}, {"path", abs_path(argv[2])}};
        } else if (cmd == "--write-text" && argc >= 3) {
            std::string content = (argc > 3) ? argv[3] : "";
            std::string err;
            if (!atomic_write_bytes(argv[2], content, err)) out = {{"ok", false}, {"error", err}};
            else out = {{"ok", true}, {"path", abs_path(argv[2])}};
        } else if (cmd == "--copy-png" && argc >= 3) {
            out = copy_png_to_clipboard(argv[2]);
        } else if (cmd == "--convert-svg-png" && argc >= 4) {
            double val = (argc > 4) ? std::atof(argv[4]) : 2.0;
            bool is_dpi = (argc > 5 && std::string(argv[5]) == "dpi");
            out = convert_svg_to_png(argv[2], argv[3], is_dpi ? 1.0 : val, is_dpi ? static_cast<int>(val) : 0);
        } else if (cmd == "--render-diagram-stdin") {
            std::string raw = read_all_stdin();
            out = cmd_render_diagram(trim(raw).empty() ? json::object() : json::parse(raw));
        } else if (cmd == "--render-diagram" && argc >= 3) {
            out = cmd_render_diagram(json::parse(argv[2]));
        } else if (cmd == "--render-formula-stdin") {
            std::string raw = read_all_stdin();
            out = cmd_render_formula(trim(raw).empty() ? json::object() : json::parse(raw));
        } else if (cmd == "--render-formula" && argc >= 3) {
            out = cmd_render_formula(json::parse(argv[2]));
        } else {
            out = {{"ok", false}, {"error", "unknown command: " + cmd}};
        }
    } catch (const std::exception& e) {
        out = {{"ok", false}, {"error", e.what()}};
    }
    std::cout << out.dump() << '\n';
    return 0;
}
