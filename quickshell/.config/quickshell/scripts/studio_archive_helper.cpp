// DevX Studio Suite — Native C++20 ArchiveStudio Backend
// 1-to-1 replacement for studio_archive.py + archive_safety.py:
// Strict path-traversal & symlink/hardlink validation before extraction,
// stdin JSON payloads, password wiping, pipe2(O_CLOEXEC) + poll() without shell.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <nlohmann/json.hpp>
#include <poll.h>
#include <sstream>
#include <string>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

static void wipe_string(std::string& s) {
    if (!s.empty()) {
        volatile char* p = s.data();
        for (size_t i = 0; i < s.size(); ++i) p[i] = 0;
        s.clear();
    }
}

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

static std::string real_path_str(const std::string& p) {
    std::error_code ec;
    fs::path rp = fs::canonical(fs::path(p), ec);
    if (!ec) return rp.string();
    rp = fs::weakly_canonical(fs::path(p), ec);
    if (!ec) return rp.string();
    return abs_path(p);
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

static bool ends_with(const std::string& s, const std::string& suf) {
    return s.size() >= suf.size() && s.compare(s.size() - suf.size(), suf.size(), suf) == 0;
}

static bool starts_with(const std::string& s, const std::string& pre) {
    return s.size() >= pre.size() && s.compare(0, pre.size(), pre) == 0;
}

static std::string find_in_path(const std::string& bin) {
    if (bin.empty()) return "";
    if (bin.find('/') != std::string::npos) return access(bin.c_str(), X_OK) == 0 ? bin : "";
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

// Fast FNV-1a 64-bit hex tag for temp edit dir (deterministic per archive::inner)
static std::string hash_hex16(const std::string& s) {
    uint64_t h1 = 14695981039346656037ULL;
    uint64_t h2 = 1099511628211ULL;
    for (unsigned char c : s) {
        h1 ^= c; h1 *= 1099511628211ULL;
        h2 = (h2 * 1315423911ULL) ^ (c + 0x9e3779b97f4a7c15ULL);
    }
    std::ostringstream oss;
    oss << std::hex << std::setfill('0') << std::setw(16) << (h1 ^ (h2 >> 1));
    return oss.str();
}

// --- Subprocess runner (pipe2 O_CLOEXEC, setpgid, poll timeout, optional cwd) ---
struct CmdRes {
    int code = -1;
    bool timed_out = false;
    std::string out;
    std::string err;
};

static CmdRes run_cmd(const std::vector<std::string>& args,
                      const std::string& stdin_data = "",
                      int timeout_ms = 60000,
                      const std::string& cwd = "") {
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
        if (!cwd.empty()) {
            if (chdir(cwd.c_str()) != 0) _exit(126);
        }
        dup2(in_p[0], STDIN_FILENO);
        dup2(out_p[1], STDOUT_FILENO);
        dup2(err_p[1], STDERR_FILENO);
        setenv("LC_ALL", "C", 1);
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
        if (pr < 0) { if (errno == EINTR) continue; break; }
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

// =========================================================================
// ARCHIVE SAFETY (1-to-1 with archive_safety.py)
// =========================================================================
static bool is_updatable_archive(const std::string& name_or_path) {
    std::string low = to_lower_ascii(fs::path(name_or_path).filename().string());
    return ends_with(low, ".zip") || ends_with(low, ".7z");
}

static bool is_tar_archive(const std::string& low) {
    return ends_with(low, ".tar") || ends_with(low, ".tar.gz") || ends_with(low, ".tgz") ||
           ends_with(low, ".tar.bz2") || ends_with(low, ".tbz2") || ends_with(low, ".tar.xz") ||
           ends_with(low, ".txz") || ends_with(low, ".tar.zst") || ends_with(low, ".tzst");
}

static std::string strip_archive_stem(const std::string& name) {
    std::string low = to_lower_ascii(name);
    for (const char* ext : {".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst"}) {
        std::string e(ext);
        if (ends_with(low, e)) {
            std::string s = name.substr(0, name.size() - e.size());
            return s.empty() ? "extracted" : s;
        }
    }
    std::string stem = fs::path(name).stem().string();
    return stem.empty() ? "extracted" : stem;
}

static std::string unique_dest_dir(const std::string& parent_dir, const std::string& stem) {
    std::error_code ec;
    fs::path cand = fs::path(parent_dir) / stem;
    if (!fs::exists(cand, ec)) return cand.string();
    for (int i = 2; ; ++i) {
        cand = fs::path(parent_dir) / (stem + "_" + std::to_string(i));
        if (!fs::exists(cand, ec)) return cand.string();
    }
}

static std::string normalize_member_name(std::string raw) {
    for (char& c : raw) if (c == '\\') c = '/';
    while (starts_with(raw, "./")) raw.erase(0, 2);
    return raw;
}

static std::string rstrip_slash(std::string s) {
    while (!s.empty() && s.back() == '/') s.pop_back();
    return s;
}

static bool is_within_dest(const std::string& dest_real, const std::string& target_real) {
    if (target_real == dest_real) return true;
    return target_real.size() > dest_real.size() &&
           target_real.compare(0, dest_real.size(), dest_real) == 0 &&
           target_real[dest_real.size()] == '/';
}

static bool is_safe_relpath(const std::string& dest_real, const std::string& member_name) {
    if (member_name.empty()) return true;
    if (member_name.find('\0') != std::string::npos) return false;
    std::string raw = member_name;
    for (char& c : raw) if (c == '\\') c = '/';
    if (raw[0] == '/' || (raw.size() >= 2 && raw[1] == ':')) return false;
    std::stringstream ss(raw);
    std::string seg;
    while (std::getline(ss, seg, '/')) {
        if (seg == "..") return false;
    }
    fs::path norm = fs::path(raw).lexically_normal();
    std::string ns = norm.string();
    if (ns == ".." || starts_with(ns, "../") || norm.is_absolute()) return false;
    std::string target = real_path_str((fs::path(dest_real) / norm).string());
    return is_within_dest(dest_real, target);
}

static bool is_safe_link(const std::string& dest_real, const std::string& member_name,
                         const std::string& link_name, bool is_hardlink) {
    if (link_name.empty() || link_name.find('\0') != std::string::npos) return false;
    std::string ln = link_name;
    for (char& c : ln) if (c == '\\') c = '/';
    if (ln[0] == '/' || (ln.size() >= 2 && ln[1] == ':')) return false;
    fs::path base = is_hardlink ? fs::path(dest_real) : (fs::path(dest_real) / member_name).parent_path();
    std::string target = real_path_str((base / ln).string());
    return is_within_dest(dest_real, target);
}

static bool matches_selected(const std::string& member_path, const std::vector<std::string>& sel, bool has_sel) {
    if (!has_sel) return true;
    std::string norm = rstrip_slash(normalize_member_name(member_path));
    for (const auto& s : sel) {
        if (norm == s || (norm.size() > s.size() && norm.compare(0, s.size(), s) == 0 && norm[s.size()] == '/')) {
            return true;
        }
    }
    return false;
}

static bool is_password_error_text(const std::string& msg) {
    std::string low = to_lower_ascii(msg);
    for (const char* k : {"password", "encrypted", "wrong password", "bad password",
                          "cannot open encrypted", "data error in encrypted"}) {
        if (low.find(k) != std::string::npos) return true;
    }
    return false;
}

static json make_entry(const std::string& raw_path, bool is_dir, int64_t size, int64_t packed,
                       const std::string& mtime = "", bool encrypted = false) {
    std::string norm = rstrip_slash(normalize_member_name(raw_path));
    size_t sl = norm.rfind('/');
    std::string parent = (sl != std::string::npos) ? norm.substr(0, sl) : "";
    std::string name = (sl != std::string::npos) ? norm.substr(sl + 1) : (norm.empty() ? raw_path : norm);
    return {
        {"path", norm}, {"name", name}, {"dir", parent}, {"isDir", is_dir},
        {"size", std::max<int64_t>(0, size)}, {"packedSize", std::max<int64_t>(0, packed)},
        {"mtime", mtime}, {"encrypted", encrypted}
    };
}

static json fmt_entries_result(const std::string& archive_path, const std::string& fmt,
                               const json& entries, bool encrypted) {
    int total_files = 0;
    int64_t total_size = 0, packed_size = 0;
    for (const auto& e : entries) {
        if (!e.value("isDir", false)) {
            ++total_files;
            total_size += e.value("size", int64_t(0));
            packed_size += e.value("packedSize", int64_t(0));
        }
    }
    std::error_code ec;
    int64_t arch_size = fs::is_regular_file(archive_path, ec) ? static_cast<int64_t>(fs::file_size(archive_path, ec)) : 0;
    if (packed_size <= 0 && arch_size > 0) packed_size = arch_size;
    int ratio_pct = 0;
    if (total_size > 0) {
        ratio_pct = std::clamp(static_cast<int>(std::llround((1.0 - (static_cast<double>(packed_size) / total_size)) * 100.0)), 0, 99);
    }
    return {
        {"ok", true},
        {"path", abs_path(archive_path)},
        {"format", fmt},
        {"updatable", is_updatable_archive(archive_path) && !(fmt == "ZIP" && encrypted)},
        {"archiveSize", arch_size},
        {"totalFiles", total_files},
        {"totalSize", total_size},
        {"packedSize", packed_size},
        {"ratioPct", ratio_pct},
        {"encrypted", encrypted},
        {"needsPassword", false},
        {"entries", entries}
    };
}

// Parse `7z l -slt -ba` output
struct SevenZItem {
    std::string path;
    bool is_dir = false;
    bool encrypted = false;
    int64_t size = 0;
    int64_t packed = 0;
    std::string mtime;
    std::string symlink;
};

static bool list_via_7z(const std::string& archive_path, const std::string& password,
                        std::vector<SevenZItem>& items, bool& needs_pwd, std::string& err) {
    std::string bin = find_in_path("7z");
    if (bin.empty()) { err = "7z не установлен"; return false; }
    std::vector<std::string> cmd = {bin, "l", "-slt", "-ba"};
    std::string stdin_s;
    if (password.empty()) cmd.push_back("-p-");
    else stdin_s = password + "\n";
    cmd.push_back("--");
    cmd.push_back(archive_path);
    CmdRes r = run_cmd(cmd, stdin_s, 30000);
    wipe_string(stdin_s);
    if (r.timed_out) { err = "Таймаут 7z"; return false; }
    if (r.code != 0) {
        std::string combined = trim(r.err + "\n" + r.out);
        if (is_password_error_text(combined)) { needs_pwd = true; err = "Заголовок архива зашифрован — введите пароль"; return false; }
        err = combined.empty() ? "Ошибка 7z" : combined.substr(0, 240);
        return false;
    }

    std::istringstream iss(r.out);
    std::string line;
    std::unordered_map<std::string, std::string> cur;
    auto flush = [&]() {
        auto it = cur.find("Path");
        if (it == cur.end() || it->second.empty()) return;
        SevenZItem item;
        item.path = it->second;
        item.is_dir = (cur["Folder"] == "+" || (!cur["Attributes"].empty() && cur["Attributes"][0] == 'D'));
        item.encrypted = (cur["Encrypted"] == "+");
        try { item.size = std::stoll(cur["Size"].empty() ? "0" : cur["Size"]); } catch (...) {}
        try { item.packed = std::stoll(cur["Packed Size"].empty() ? "0" : cur["Packed Size"]); } catch (...) {}
        item.mtime = cur["Modified"].substr(0, 16);
        item.symlink = cur["Symbolic Link"];
        items.push_back(std::move(item));
    };
    while (std::getline(iss, line)) {
        if (!line.empty() && line.back() == '\r') line.pop_back();
        if (trim(line).empty()) { flush(); cur.clear(); }
        else {
            size_t eq = line.find(" = ");
            if (eq != std::string::npos) cur[trim(line.substr(0, eq))] = trim(line.substr(eq + 3));
        }
    }
    flush();
    return true;
}

static bool is_zip_encrypted(const std::string& archive_path) {
    std::vector<SevenZItem> items;
    bool np = false;
    std::string err;
    if (!list_via_7z(archive_path, "", items, np, err)) return np;
    for (const auto& it : items) if (it.encrypted) return true;
    return false;
}

static std::string tar_fmt_label(const std::string& low) {
    if (ends_with(low, ".tar.gz") || ends_with(low, ".tgz")) return "TAR.GZ";
    if (ends_with(low, ".tar.xz") || ends_with(low, ".txz")) return "TAR.XZ";
    if (ends_with(low, ".tar.bz2") || ends_with(low, ".tbz2")) return "TAR.BZ2";
    if (ends_with(low, ".tar.zst") || ends_with(low, ".tzst")) return "TAR.ZST";
    return "TAR";
}

struct TarEntry {
    char type_ch = '-';
    std::string name;
    std::string link_target;
    int64_t size = 0;
    std::string mtime;
};

static bool list_via_tar(const std::string& archive_path, const std::string& low,
                         std::vector<TarEntry>& out, std::string& err) {
    std::vector<std::string> cmd = {"tar", "--force-local"};
    if (ends_with(low, ".tar.zst") || ends_with(low, ".tzst")) cmd.push_back("--zstd");
    cmd.push_back("-tvf");
    cmd.push_back(archive_path);
    CmdRes r = run_cmd(cmd, "", 30000);
    if (r.timed_out) { err = "Таймаут tar"; return false; }
    if (r.code != 0) { err = trim(r.err).empty() ? "Не удалось прочитать tar" : trim(r.err); return false; }

    std::istringstream iss(r.out);
    std::string ln;
    while (std::getline(iss, ln)) {
        if (!ln.empty() && ln.back() == '\r') ln.pop_back();
        if (trim(ln).empty()) continue;
        // Split first 5 whitespace tokens: perms owner size date time rest
        std::istringstream ls(ln);
        std::string perms, owner, sz_s, d_s, t_s;
        if (!(ls >> perms >> owner >> sz_s >> d_s >> t_s)) continue;
        std::string rest;
        std::getline(ls, rest);
        size_t p = rest.find_first_not_of(" \t");
        if (p == std::string::npos) continue;
        rest = rest.substr(p);

        TarEntry te;
        te.type_ch = perms.empty() ? '-' : perms[0];
        te.mtime = d_s + " " + t_s;
        try { te.size = std::stoll(sz_s); } catch (...) {}
        if (te.type_ch == 'l') {
            size_t arr = rest.rfind(" -> ");
            if (arr != std::string::npos) {
                te.name = rest.substr(0, arr);
                te.link_target = rest.substr(arr + 4);
            } else te.name = rest;
        } else if (te.type_ch == 'h') {
            size_t lt = rest.rfind(" link to ");
            if (lt != std::string::npos) {
                te.name = rest.substr(0, lt);
                te.link_target = rest.substr(lt + 9);
            } else te.name = rest;
        } else {
            te.name = rest;
        }
        out.push_back(std::move(te));
    }
    return true;
}

// =========================================================================
// COMMANDS
// =========================================================================
static json cmd_list(const std::string& archive_path, const std::string& password) {
    std::string ap = abs_path(archive_path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Архив не найден"}};
    std::string low = to_lower_ascii(fs::path(ap).filename().string());

    if (ends_with(low, ".zip") || ends_with(low, ".7z") || ends_with(low, ".rar")) {
        if (!find_in_path("7z").empty()) {
            std::vector<SevenZItem> items;
            bool np = false;
            std::string err;
            if (!list_via_7z(ap, password, items, np, err)) {
                json r = {{"ok", false}, {"error", err}};
                if (np) r["needsPassword"] = true;
                return r;
            }
            json entries = json::array();
            bool any_enc = false;
            for (const auto& it : items) {
                std::string p = normalize_member_name(it.path);
                if (p.empty() || p == "/") continue;
                if (it.encrypted) any_enc = true;
                entries.push_back(make_entry(p, it.is_dir, it.size, it.packed, it.mtime, it.encrypted));
            }
            std::string fmt = ends_with(low, ".zip") ? "ZIP" : (ends_with(low, ".7z") ? "7Z" : "RAR");
            return fmt_entries_result(ap, fmt, entries, any_enc);
        }
        if (ends_with(low, ".rar") && !find_in_path("unrar").empty()) {
            if (!password.empty()) return {{"ok", false}, {"error", "Для зашифрованных RAR установите 7zip (7z)"}};
            CmdRes r = run_cmd({"unrar", "lb", "-p-", "--", ap}, "", 30000);
            if (r.code != 0) {
                std::string err = trim(r.err + "\n" + r.out);
                if (is_password_error_text(err)) return {{"ok", false}, {"needsPassword", true}, {"error", "Архив RAR зашифрован — введите пароль"}};
                return {{"ok", false}, {"error", err.substr(0, 200)}};
            }
            json entries = json::array();
            std::istringstream iss(r.out);
            std::string ln;
            while (std::getline(iss, ln)) {
                ln = trim(ln);
                if (!ln.empty()) entries.push_back(make_entry(ln, ln.back() == '/', 0, 0));
            }
            return fmt_entries_result(ap, "RAR", entries, false);
        }
    }

    if (is_tar_archive(low)) {
        std::vector<TarEntry> items;
        std::string err;
        if (!list_via_tar(ap, low, items, err)) return {{"ok", false}, {"error", err}};
        json entries = json::array();
        for (const auto& it : items) {
            std::string p = normalize_member_name(it.name);
            if (p.empty() || p == ".") continue;
            bool is_dir = (it.type_ch == 'd' || (!p.empty() && p.back() == '/'));
            entries.push_back(make_entry(p, is_dir, it.size, 0, it.mtime, false));
        }
        return fmt_entries_result(ap, tar_fmt_label(low), entries, false);
    }

    return {{"ok", false}, {"error", "Формат архива не поддерживается или нет нужной утилиты"}};
}

static json extract_archive_safe(const std::string& archive_path, const std::string& dest_dir,
                                 const std::vector<std::string>& selected, bool has_sel,
                                 const std::string& password, bool create_dest) {
    std::string ap = abs_path(archive_path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Архив не найден"}};
    std::string low = to_lower_ascii(fs::path(ap).filename().string());

    std::vector<std::string> sel_norm;
    if (has_sel) {
        for (const auto& s : selected) {
            std::string sn = rstrip_slash(normalize_member_name(s));
            if (!sn.empty()) sel_norm.push_back(sn);
        }
    }

    bool existed_before = fs::exists(dest_dir, ec);
    if (create_dest) fs::create_directories(dest_dir, ec);
    std::string dest_real = real_path_str(dest_dir);
    auto cleanup = [&]() { if (create_dest && !existed_before) fs::remove_all(dest_real, ec); };

    if (ends_with(low, ".zip") || ends_with(low, ".7z") || ends_with(low, ".rar")) {
        std::string bin7z = find_in_path("7z");
        if (!bin7z.empty()) {
            std::vector<SevenZItem> items;
            bool np = false;
            std::string err;
            if (!list_via_7z(ap, password, items, np, err)) {
                cleanup();
                json r = {{"ok", false}, {"error", err}};
                if (np) r["needsPassword"] = true;
                return r;
            }
            std::vector<std::string> chosen;
            for (const auto& it : items) {
                if (!matches_selected(it.path, sel_norm, has_sel)) continue;
                if (!is_safe_relpath(dest_real, it.path)) {
                    cleanup();
                    return {{"ok", false}, {"error", "Заблокирован небезопасный путь: " + it.path}};
                }
                if (!it.symlink.empty() && !is_safe_link(dest_real, it.path, it.symlink, false)) {
                    cleanup();
                    return {{"ok", false}, {"error", "Заблокирован небезопасный симлинк: " + it.path}};
                }
                chosen.push_back(it.path);
            }
            if (has_sel && chosen.empty()) return {{"ok", true}, {"dest", dest_real}, {"count", 0}};

            std::vector<std::string> cmd = {bin7z, "x", "-y", "-o" + dest_real};
            std::string stdin_s;
            if (password.empty()) cmd.push_back("-p-");
            else stdin_s = password + "\n";
            cmd.push_back("--");
            cmd.push_back(ap);
            if (has_sel) {
                for (const auto& c : chosen) cmd.push_back(c);
            }
            CmdRes r = run_cmd(cmd, stdin_s, 120000);
            wipe_string(stdin_s);
            if (r.timed_out) { cleanup(); return {{"ok", false}, {"error", "Таймаут распаковки 7z"}}; }
            if (r.code != 0) {
                cleanup();
                std::string et = trim(r.err.empty() ? r.out : r.err);
                if (is_password_error_text(et)) return {{"ok", false}, {"needsPassword", true}, {"error", "Неверный пароль или зашифрованный архив"}};
                return {{"ok", false}, {"error", "Ошибка 7z: " + et.substr(0, 200)}};
            }
            return {{"ok", true}, {"dest", dest_real}, {"count", static_cast<int>(chosen.size())}};
        }
    }

    if (is_tar_archive(low)) {
        std::vector<TarEntry> items;
        std::string err;
        if (!list_via_tar(ap, low, items, err)) { cleanup(); return {{"ok", false}, {"error", err}}; }
        std::vector<std::string> chosen;
        for (const auto& it : items) {
            if (!matches_selected(it.name, sel_norm, has_sel)) continue;
            if (!is_safe_relpath(dest_real, it.name)) {
                cleanup();
                return {{"ok", false}, {"error", "Заблокирован небезопасный путь: " + it.name}};
            }
            if (it.type_ch == 'l' || it.type_ch == 'h') {
                if (!is_safe_link(dest_real, it.name, it.link_target, it.type_ch == 'h')) {
                    cleanup();
                    return {{"ok", false}, {"error", "Заблокирована ссылка за пределы папки: " + it.name}};
                }
            }
            if (it.type_ch == 'b' || it.type_ch == 'c' || it.type_ch == 'p') {
                cleanup();
                return {{"ok", false}, {"error", "Заблокирован спецфайл в архиве: " + it.name}};
            }
            chosen.push_back(it.name);
        }
        if (has_sel && chosen.empty()) return {{"ok", true}, {"dest", dest_real}, {"count", 0}};

        std::vector<std::string> cmd = {"tar", "--force-local"};
        if (ends_with(low, ".tar.zst") || ends_with(low, ".tzst")) cmd.push_back("--zstd");
        cmd.push_back("-xf");
        cmd.push_back(ap);
        cmd.push_back("-C");
        cmd.push_back(dest_real);
        if (has_sel) {
            cmd.push_back("--");
            for (const auto& c : chosen) cmd.push_back(c);
        }
        CmdRes r = run_cmd(cmd, "", 120000);
        if (r.timed_out) { cleanup(); return {{"ok", false}, {"error", "Таймаут распаковки tar"}}; }
        if (r.code != 0) { cleanup(); return {{"ok", false}, {"error", "Ошибка распаковки tar: " + trim(r.err)}}; }
        return {{"ok", true}, {"dest", dest_real}, {"count", static_cast<int>(chosen.size())}};
    }

    cleanup();
    return {{"ok", false}, {"error", "Неподдерживаемый формат архива или не установлена утилита распаковки"}};
}

static json cmd_extract(const std::string& archive_path, const std::string& dest_dir, const json& opts) {
    std::string mode = opts.value("mode", std::string("new_folder"));
    std::vector<std::string> selected;
    bool has_sel = false;
    if (opts.contains("entries") && opts["entries"].is_array() && !opts["entries"].empty()) {
        has_sel = true;
        for (const auto& e : opts["entries"]) if (e.is_string()) selected.push_back(e.get<std::string>());
    }
    std::string password = opts.value("password", std::string(""));

    std::string parent_dir = fs::path(abs_path(archive_path)).parent_path().string();
    std::string target_dest;
    bool create_dest = true;
    if (mode == "here") {
        target_dest = parent_dir;
        create_dest = false;
    } else if (mode == "custom" && !dest_dir.empty()) {
        target_dest = abs_path(dest_dir);
        create_dest = true;
    } else {
        std::string stem = strip_archive_stem(fs::path(archive_path).filename().string());
        target_dest = unique_dest_dir(parent_dir, stem);
        create_dest = true;
    }
    json res = extract_archive_safe(archive_path, target_dest, selected, has_sel, password, create_dest);
    wipe_string(password);
    return res;
}

static json cmd_extract_temp(const std::string& archive_path, const std::string& inner_path, const std::string& password) {
    std::string ap = abs_path(archive_path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Архив не найден"}};
    std::string norm_inner = normalize_member_name(inner_path);
    std::string key = hash_hex16(ap + "::" + norm_inner);
    std::string dest = get_home() + "/.cache/devx-studio/archive-tmp/" + key;
    if (fs::is_directory(dest, ec)) fs::remove_all(dest, ec);
    fs::create_directories(dest, ec);
    std::string dest_real = real_path_str(dest);
    if (!is_safe_relpath(dest_real, norm_inner)) {
        return {{"ok", false}, {"error", "Заблокирован небезопасный путь: " + inner_path}};
    }
    json res = extract_archive_safe(ap, dest_real, {norm_inner}, true, password, false);
    if (!res.value("ok", false)) return res;

    std::string extracted = real_path_str((fs::path(dest_real) / norm_inner).string());
    if (!fs::is_regular_file(extracted, ec)) return {{"ok", false}, {"error", "Файл не найден после извлечения"}};
    bool low_zip = ends_with(to_lower_ascii(ap), ".zip");
    return {
        {"ok", true},
        {"tempPath", extracted},
        {"archivePath", ap},
        {"innerPath", norm_inner},
        {"updatable", is_updatable_archive(ap) && !(low_zip && is_zip_encrypted(ap))}
    };
}

static json cmd_update_entry(const std::string& archive_path, const std::string& inner_path,
                             const std::string& local_file, const std::string& password) {
    std::string ap = abs_path(archive_path);
    std::string lf = abs_path(local_file);
    std::error_code ec;
    if (!fs::is_regular_file(ap, ec) || !fs::is_regular_file(lf, ec)) {
        return {{"ok", false}, {"error", "Архив или временный файл не найден"}};
    }
    std::string low = to_lower_ascii(fs::path(ap).filename().string());
    std::string norm_inner = normalize_member_name(inner_path);

    if (ends_with(low, ".zip") && is_zip_encrypted(ap)) {
        return {{"ok", false}, {"error", "Обновление зашифрованных ZIP не поддерживается — сохраните копию рядом"}};
    }
    if ((ends_with(low, ".zip") || ends_with(low, ".7z")) && !find_in_path("7z").empty()) {
        std::string tmpl = "/tmp/devx_archupd_XXXXXX";
        std::vector<char> tbuf(tmpl.begin(), tmpl.end());
        tbuf.push_back('\0');
        char* stage_c = mkdtemp(tbuf.data());
        if (!stage_c) return {{"ok", false}, {"error", "mkdtemp failed"}};
        std::string stage(stage_c);
        std::string stage_real = real_path_str(stage);
        auto clean_stage = [&]() { fs::remove_all(stage, ec); };

        if (!is_safe_relpath(stage_real, norm_inner)) { clean_stage(); return {{"ok", false}, {"error", "Небезопасный внутренний путь"}}; }
        fs::path staged_target = fs::path(stage_real) / norm_inner;
        fs::create_directories(staged_target.parent_path(), ec);
        fs::copy_file(lf, staged_target, fs::copy_options::overwrite_existing, ec);
        if (ec) { clean_stage(); return {{"ok", false}, {"error", ec.message()}}; }

        std::vector<std::string> cmd = {"7z", "u", "-y"};
        std::string stdin_s;
        if (!password.empty() && ends_with(low, ".7z")) {
            cmd.push_back("-p");
            stdin_s = password + "\n" + password + "\n" + password + "\n";
        } else {
            cmd.push_back("-p-");
        }
        cmd.push_back("--");
        cmd.push_back(ap);
        cmd.push_back(norm_inner);
        CmdRes r = run_cmd(cmd, stdin_s, 60000, stage_real);
        wipe_string(stdin_s);
        clean_stage();
        if (r.code != 0) return {{"ok", false}, {"error", trim(r.err.empty() ? r.out : r.err).substr(0, 200)}};
        return {{"ok", true}, {"message", "Обновлено внутри " + fs::path(ap).filename().string() + ": " + norm_inner}};
    }
    return {{"ok", false}, {"error", "Этот формат архива доступен только для чтения — сохраните копию рядом"}};
}

static json cmd_add_entries(const std::string& archive_path, const json& opts) {
    std::string ap = abs_path(archive_path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) {
        return {{"ok", false}, {"error", "Архив не найден"}};
    }
    std::string low = to_lower_ascii(fs::path(ap).filename().string());
    if (!ends_with(low, ".zip") && !ends_with(low, ".7z")) {
        return {{"ok", false}, {"error", "Добавление файлов поддерживается только для .zip и .7z"}};
    }
    if (ends_with(low, ".zip") && is_zip_encrypted(ap)) {
        return {{"ok", false}, {"error", "Добавление в зашифрованный ZIP не поддерживается"}};
    }
    std::string bin7z = find_in_path("7z");
    if (bin7z.empty()) {
        return {{"ok", false}, {"error", "Для добавления файлов нужен пакет 7zip (7z)"}};
    }

    json files_j = opts.contains("files") && opts["files"].is_array() ? opts["files"] : json::array();
    std::string target_dir = rstrip_slash(normalize_member_name(opts.value("dir", std::string(""))));
    std::string password = opts.value("password", std::string(""));

    std::vector<std::string> valid_files;
    for (const auto& f : files_j) {
        if (!f.is_string()) continue;
        std::string src = abs_path(f.get<std::string>());
        if (src.empty() || src == ap || !fs::exists(src, ec)) continue;
        valid_files.push_back(src);
    }
    if (valid_files.empty()) {
        wipe_string(password);
        return {{"ok", false}, {"error", "Не выбраны существующие файлы для добавления"}};
    }

    std::string stage_dir;
    std::string run_cwd;
    std::vector<std::string> items_to_add;
    auto clean_stage = [&]() {
        if (!stage_dir.empty()) fs::remove_all(stage_dir, ec);
    };

    if (!target_dir.empty()) {
        std::string tmpl = "/tmp/devx_archadd_XXXXXX";
        std::vector<char> tbuf(tmpl.begin(), tmpl.end());
        tbuf.push_back('\0');
        char* sc = mkdtemp(tbuf.data());
        if (!sc) {
            wipe_string(password);
            return {{"ok", false}, {"error", "mkdtemp failed"}};
        }
        stage_dir = sc;
        std::string stage_real = real_path_str(stage_dir);
        if (!is_safe_relpath(stage_real, target_dir)) {
            clean_stage();
            wipe_string(password);
            return {{"ok", false}, {"error", "Небезопасный целевой путь внутри архива"}};
        }
        fs::path dest_sub = fs::path(stage_real) / target_dir;
        fs::create_directories(dest_sub, ec);
        if (ec) {
            clean_stage();
            wipe_string(password);
            return {{"ok", false}, {"error", ec.message()}};
        }
        for (const auto& src : valid_files) {
            fs::path sp(src);
            fs::path dst = dest_sub / sp.filename();
            fs::copy(sp, dst, fs::copy_options::recursive | fs::copy_options::overwrite_existing, ec);
            if (ec) {
                clean_stage();
                wipe_string(password);
                return {{"ok", false}, {"error", "Ошибка копирования: " + ec.message()}};
            }
            items_to_add.push_back(target_dir + "/" + sp.filename().string());
        }
        run_cwd = stage_real;
    } else {
        items_to_add = valid_files;
    }

    std::vector<std::string> cmd = {bin7z, "a", "-y"};
    std::string stdin_s;
    if (!password.empty() && ends_with(low, ".7z")) {
        cmd.push_back("-p");
        stdin_s = password + "\n" + password + "\n" + password + "\n";
    } else {
        cmd.push_back("-p-");
    }
    cmd.push_back("--");
    cmd.push_back(ap);
    for (const auto& it : items_to_add) cmd.push_back(it);

    CmdRes r = run_cmd(cmd, stdin_s, 120000, run_cwd);
    wipe_string(stdin_s);
    wipe_string(password);
    clean_stage();

    if (r.timed_out) return {{"ok", false}, {"error", "Таймаут добавления в архив"}};
    if (r.code != 0) {
        std::string et = trim(r.err.empty() ? r.out : r.err);
        if (is_password_error_text(et)) return {{"ok", false}, {"needsPassword", true}, {"error", "Неверный пароль архива"}};
        return {{"ok", false}, {"error", "Ошибка 7z: " + et.substr(0, 220)}};
    }
    return {
        {"ok", true},
        {"added", static_cast<int>(valid_files.size())},
        {"message", "Добавлено " + std::to_string(valid_files.size()) + " объектов в " + fs::path(ap).filename().string()}
    };
}

static bool is_image_ext(const std::string& low_name) {
    for (const char* ext : {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".ico", ".avif"}) {
        if (ends_with(low_name, ext)) return true;
    }
    return false;
}

static json cmd_preview(const std::string& archive_path, const std::string& inner_path, const std::string& password) {
    json ext = cmd_extract_temp(archive_path, inner_path, password);
    if (!ext.value("ok", false)) return ext;

    std::string temp_path = ext.value("tempPath", std::string(""));
    std::string norm_inner = ext.value("innerPath", inner_path);
    std::string bname = fs::path(norm_inner).filename().string();
    std::string low = to_lower_ascii(bname);
    std::error_code ec;
    int64_t fsz = fs::is_regular_file(temp_path, ec) ? static_cast<int64_t>(fs::file_size(temp_path, ec)) : 0;

    if (is_image_ext(low)) {
        return {
            {"ok", true},
            {"kind", "image"},
            {"name", bname},
            {"innerPath", norm_inner},
            {"path", temp_path},
            {"size", fsz}
        };
    }

    constexpr size_t MAX_PREVIEW_BYTES = 131072; // 128 KiB
    std::ifstream ifs(temp_path, std::ios::binary);
    if (!ifs) {
        return {{"ok", false}, {"error", "Не удалось прочитать извлечённый файл"}};
    }
    std::string buf;
    buf.resize(static_cast<size_t>(std::min<int64_t>(fsz, static_cast<int64_t>(MAX_PREVIEW_BYTES))));
    if (!buf.empty()) {
        ifs.read(buf.data(), static_cast<std::streamsize>(buf.size()));
        buf.resize(static_cast<size_t>(ifs.gcount()));
    }

    size_t probe_len = std::min<size_t>(buf.size(), 8192);
    bool is_binary = false;
    for (size_t i = 0; i < probe_len; ++i) {
        if (buf[i] == '\0') { is_binary = true; break; }
    }
    if (is_binary) {
        return {
            {"ok", true},
            {"kind", "binary"},
            {"name", bname},
            {"innerPath", norm_inner},
            {"path", temp_path},
            {"size", fsz}
        };
    }

    // Sanitize invalid UTF-8 bytes so nlohmann::json never throws
    std::string clean;
    clean.reserve(buf.size());
    for (size_t i = 0; i < buf.size(); ) {
        unsigned char c = static_cast<unsigned char>(buf[i]);
        if (c < 0x80) { clean.push_back(static_cast<char>(c)); ++i; }
        else if ((c & 0xE0) == 0xC0 && i + 1 < buf.size() && (static_cast<unsigned char>(buf[i + 1]) & 0xC0) == 0x80) {
            clean.append(buf, i, 2); i += 2;
        } else if ((c & 0xF0) == 0xE0 && i + 2 < buf.size() && (static_cast<unsigned char>(buf[i + 1]) & 0xC0) == 0x80 && (static_cast<unsigned char>(buf[i + 2]) & 0xC0) == 0x80) {
            clean.append(buf, i, 3); i += 3;
        } else if ((c & 0xF8) == 0xF0 && i + 3 < buf.size() && (static_cast<unsigned char>(buf[i + 1]) & 0xC0) == 0x80 && (static_cast<unsigned char>(buf[i + 2]) & 0xC0) == 0x80 && (static_cast<unsigned char>(buf[i + 3]) & 0xC0) == 0x80) {
            clean.append(buf, i, 4); i += 4;
        } else {
            clean.append("\xEF\xBF\xBD"); ++i;
        }
    }

    return {
        {"ok", true},
        {"kind", "text"},
        {"name", bname},
        {"innerPath", norm_inner},
        {"path", temp_path},
        {"size", fsz},
        {"truncated", fsz > static_cast<int64_t>(MAX_PREVIEW_BYTES)},
        {"text", clean}
    };
}

static json cmd_save_copy(const std::string& local_file, const std::string& archive_path, const std::string& inner_path) {
    std::string lf = abs_path(local_file);
    std::error_code ec;
    if (!fs::is_regular_file(lf, ec)) return {{"ok", false}, {"error", "Исходный файл не найден"}};
    fs::path parent = fs::path(abs_path(archive_path)).parent_path();
    std::string bname = fs::path(inner_path).filename().string();
    if (bname.empty()) bname = fs::path(lf).filename().string();
    fs::path dest = parent / bname;
    if (fs::exists(dest, ec)) {
        std::string stem = dest.stem().string();
        std::string ext = dest.extension().string();
        for (int i = 2; ; ++i) {
            fs::path cand = parent / (stem + "_copy" + std::to_string(i) + ext);
            if (!fs::exists(cand, ec)) { dest = cand; break; }
        }
    }
    fs::copy_file(lf, dest, fs::copy_options::overwrite_existing, ec);
    if (ec) return {{"ok", false}, {"error", ec.message()}};
    return {{"ok", true}, {"path", dest.string()}, {"message", "Сохранена копия: " + dest.filename().string()}};
}

static void emit_ndjson(const json& j) {
    std::cout << j.dump() << '\n' << std::flush;
}

static void cmd_pack(const std::string& output_path, const json& opts) {
    json files_j = opts.contains("files") && opts["files"].is_array() ? opts["files"] : json::array();
    std::string fmt = to_lower_ascii(opts.value("format", std::string("zip")));
    int level = std::clamp(opts.value("level", 6), 0, 9);
    std::string password = opts.value("password", std::string(""));

    if (files_j.empty()) {
        emit_ndjson({{"type", "done"}, {"ok", false}, {"error", "Не выбраны файлы для упаковки"}});
        return;
    }

    std::string out_abs = abs_path(output_path);
    std::error_code ec;
    fs::create_directories(fs::path(out_abs).parent_path(), ec);

    std::vector<std::string> valid_files;
    int total_count = 0;
    for (const auto& f : files_j) {
        if (!f.is_string()) continue;
        std::string src = abs_path(f.get<std::string>());
        if (!fs::exists(src, ec)) continue;
        valid_files.push_back(src);
        if (fs::is_regular_file(src, ec)) ++total_count;
        else if (fs::is_directory(src, ec)) {
            for (const auto& entry : fs::recursive_directory_iterator(src, fs::directory_options::skip_permission_denied, ec)) {
                if (entry.is_regular_file(ec)) ++total_count;
            }
        }
    }
    if (valid_files.empty()) {
        wipe_string(password);
        emit_ndjson({{"type", "done"}, {"ok", false}, {"error", "Указанные файлы не найдены"}});
        return;
    }
    if (total_count == 0) total_count = static_cast<int>(valid_files.size());

    if (fmt == "tar.gz" || fmt == "tar.xz" || fmt == "tar.zst") {
        emit_ndjson({{"type", "progress"}, {"pct", 15}, {"file", "tar (" + fmt + ")"}});
        std::vector<std::string> cmd = {"tar", "--force-local"};
        if (fmt == "tar.gz") cmd.push_back("-z");
        else if (fmt == "tar.xz") cmd.push_back("-J");
        else if (fmt == "tar.zst") cmd.push_back("--zstd");
        cmd.push_back("-cf");
        cmd.push_back(out_abs);
        for (const auto& src : valid_files) {
            std::string clean = rstrip_slash(src);
            if (clean.empty()) clean = "/";
            fs::path p(clean);
            cmd.push_back("-C");
            cmd.push_back(p.parent_path().empty() ? "/" : p.parent_path().string());
            cmd.push_back("--add-file=" + p.filename().string());
        }
        CmdRes r = run_cmd(cmd, "", 180000);
        wipe_string(password);
        if (r.code != 0) {
            emit_ndjson({{"type", "done"}, {"ok", false}, {"error", trim(r.err).empty() ? ("Ошибка tar (" + fmt + ")") : trim(r.err)}});
            return;
        }
        emit_ndjson({{"type", "progress"}, {"pct", 100}, {"file", fs::path(out_abs).filename().string()}});
        emit_ndjson({{"type", "done"}, {"ok", true}, {"path", out_abs},
                     {"size", static_cast<int64_t>(fs::file_size(out_abs, ec))}, {"count", total_count}});
        return;
    }

    if (fmt == "zip" || fmt == "7z") {
        std::string bin7z = find_in_path("7z");
        if (bin7z.empty()) {
            wipe_string(password);
            emit_ndjson({{"type", "done"}, {"ok", false}, {"error", "Для zip/7z нужен пакет 7zip (7z)"}});
            return;
        }
        emit_ndjson({{"type", "progress"}, {"pct", 20}, {"file", "7z (" + fmt + ")"}});
        // Remove existing output so 7z creates fresh archive cleanly
        if (fs::exists(out_abs, ec)) fs::remove(out_abs, ec);
        std::vector<std::string> cmd = {bin7z, "a", (fmt == "zip" ? "-tzip" : "-t7z"),
                                        "-mx=" + std::to_string(level), "-y"};
        std::string stdin_s;
        if (!password.empty()) {
            cmd.push_back("-p");
            if (fmt == "7z") cmd.push_back("-mhe=on");
            stdin_s = password + "\n" + password + "\n";
        }
        cmd.push_back("--");
        cmd.push_back(out_abs);
        for (const auto& s : valid_files) cmd.push_back(s);
        CmdRes r = run_cmd(cmd, stdin_s, 180000);
        wipe_string(stdin_s);
        wipe_string(password);
        if (r.code != 0) {
            emit_ndjson({{"type", "done"}, {"ok", false}, {"error", trim(r.err.empty() ? r.out : r.err).substr(0, 240)}});
            return;
        }
        emit_ndjson({{"type", "progress"}, {"pct", 100}, {"file", fs::path(out_abs).filename().string()}});
        emit_ndjson({{"type", "done"}, {"ok", true}, {"path", out_abs},
                     {"size", static_cast<int64_t>(fs::file_size(out_abs, ec))}, {"count", total_count}});
        return;
    }

    wipe_string(password);
    emit_ndjson({{"type", "done"}, {"ok", false}, {"error", "Неподдерживаемый формат упаковки: " + fmt}});
}

static json read_stdin_json() {
    std::string line;
    std::getline(std::cin, line);
    if (trim(line).empty()) return json::object();
    try {
        json j = json::parse(line);
        return j.is_object() ? j : json::object();
    } catch (...) {
        return json::object();
    }
}

static std::string resolve_archive_pwd(const std::string& arch_path, const json& opts) {
    std::string pwd = opts.value("password", std::string(""));
    if (!pwd.empty() || !opts.value("useKeyring", false)) return pwd;
    const char* home = std::getenv("HOME");
    if (!home || !*home) return {};
    fs::path sh = fs::path(home) / ".config" / "quickshell" / "scripts" / "secret_helper";
    if (::access(sh.c_str(), X_OK) != 0) return {};
    std::string key = "archive:" + fs::path(arch_path).filename().string();
    CmdRes r = run_cmd({sh.string(), "--get", "devx-archive", key}, "", 2000);
    if (r.code != 0) return {};
    while (!r.out.empty() && (r.out.back() == '\n' || r.out.back() == '\r')) r.out.pop_back();
    if (r.out.empty() || r.out.front() == '{') return {};
    return r.out;
}

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 3) {
        std::cout << json({{"ok", false}, {"error", "usage"}}).dump() << '\n';
        return 0;
    }
    std::string cmd = argv[1];
    try {
        if (cmd == "--list-stdin") {
            json opts = read_stdin_json();
            std::string pwd = resolve_archive_pwd(argv[2], opts);
            json r = cmd_list(argv[2], pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--extract-stdin") {
            std::string dest = (argc > 3) ? argv[3] : "";
            json opts = read_stdin_json();
            if (opts.value("password", std::string("")).empty() && opts.value("useKeyring", false)) {
                std::string kpwd = resolve_archive_pwd(argv[2], opts);
                if (!kpwd.empty()) {
                    opts["password"] = kpwd;
                    wipe_string(kpwd);
                }
            }
            std::cout << cmd_extract(argv[2], dest, opts).dump() << '\n';
        } else if (cmd == "--extract-temp-stdin") {
            std::string inner = (argc > 3) ? argv[3] : "";
            json opts = read_stdin_json();
            std::string pwd = opts.value("password", std::string(""));
            json r = cmd_extract_temp(argv[2], inner, pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--update-entry-stdin") {
            std::string inner = (argc > 3) ? argv[3] : "";
            std::string lf = (argc > 4) ? argv[4] : "";
            json opts = read_stdin_json();
            std::string pwd = opts.value("password", std::string(""));
            json r = cmd_update_entry(argv[2], inner, lf, pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--add-entries-stdin") {
            json opts = read_stdin_json();
            std::cout << cmd_add_entries(argv[2], opts).dump() << '\n';
        } else if (cmd == "--preview-stdin") {
            std::string inner = (argc > 3) ? argv[3] : "";
            json opts = read_stdin_json();
            std::string pwd = opts.value("password", std::string(""));
            json r = cmd_preview(argv[2], inner, pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--pack-stdin") {
            json opts = read_stdin_json();
            cmd_pack(argv[2], opts);
        } else if (cmd == "--list") {
            std::string pwd = (argc > 3) ? argv[3] : "";
            json r = cmd_list(argv[2], pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--extract") {
            std::string dest = (argc > 3) ? argv[3] : "";
            json opts = (argc > 4) ? json::parse(argv[4]) : json::object();
            std::cout << cmd_extract(argv[2], dest, opts).dump() << '\n';
        } else if (cmd == "--extract-temp") {
            std::string inner = (argc > 3) ? argv[3] : "";
            std::string pwd = (argc > 4) ? argv[4] : "";
            json r = cmd_extract_temp(argv[2], inner, pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--update-entry") {
            std::string inner = (argc > 3) ? argv[3] : "";
            std::string lf = (argc > 4) ? argv[4] : "";
            std::string pwd = (argc > 5) ? argv[5] : "";
            json r = cmd_update_entry(argv[2], inner, lf, pwd);
            wipe_string(pwd);
            std::cout << r.dump() << '\n';
        } else if (cmd == "--save-copy") {
            std::string arch = (argc > 3) ? argv[3] : "";
            std::string inner = (argc > 4) ? argv[4] : "";
            std::cout << cmd_save_copy(argv[2], arch, inner).dump() << '\n';
        } else if (cmd == "--pack") {
            json opts = (argc > 3) ? json::parse(argv[3]) : json::object();
            cmd_pack(argv[2], opts);
        } else {
            std::cout << json({{"ok", false}, {"error", "unknown command: " + cmd}}).dump() << '\n';
        }
    } catch (const std::exception& e) {
        std::cout << json({{"ok", false}, {"error", e.what()}}).dump() << '\n';
    }
    return 0;
}
