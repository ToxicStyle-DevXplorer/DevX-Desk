// DevX DENPA / YouTube Suite — Native C++20 Backend
// Compile: g++ -O3 -march=native -flto -std=c++20 -pthread -Wall -Wextra -s denpa_helper.cpp -lcurl -o denpa_helper

#include <curl/curl.h>
#include <nlohmann/json.hpp>

#include <algorithm>
#include <array>
#include <cctype>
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
#include <future>
#include <iostream>
#include <map>
#include <optional>
#include <poll.h>
#include <regex>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <unordered_map>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;

namespace {

// ============================================================================
// Environment & Paths
// ============================================================================
std::string env_str(const char* k, const std::string& def = "") {
    const char* v = std::getenv(k);
    return (v && *v) ? std::string(v) : def;
}

std::string trim(std::string_view sv) {
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.front()))) sv.remove_prefix(1);
    while (!sv.empty() && std::isspace(static_cast<unsigned char>(sv.back()))) sv.remove_suffix(1);
    return std::string(sv);
}

std::string rstrip_char(std::string s, char c) {
    while (!s.empty() && s.back() == c) s.pop_back();
    return s;
}

std::string to_lower(std::string_view sv) {
    std::string out(sv.size(), '\0');
    for (size_t i = 0; i < sv.size(); ++i)
        out[i] = static_cast<char>(std::tolower(static_cast<unsigned char>(sv[i])));
    return out;
}

struct EnvCfg {
    fs::path home;
    fs::path state;
    fs::path config;
    fs::path media;
    fs::path cache_dir;
    fs::path jellyfin_cfg;
    std::string server;
    std::string suwayomi_token;
    std::string suwayomi_user;
    std::string suwayomi_pass;
    std::string sock;

    EnvCfg() {
        home = fs::path(env_str("HOME", "/tmp"));
        std::string xdg_state = env_str("XDG_STATE_HOME");
        state = (xdg_state.empty() ? (home / ".local/state") : fs::path(xdg_state)) / "devx-denpa";
        std::string xdg_cfg = env_str("XDG_CONFIG_HOME");
        config = (xdg_cfg.empty() ? (home / ".config") : fs::path(xdg_cfg)) / "quickshell";
        std::string media_env = env_str("DENPA_VIDEO_DIR");
        media = media_env.empty() ? (home / "Videos/Denpa") : fs::path(media_env);
        std::string xdg_cache = env_str("XDG_CACHE_HOME");
        cache_dir = (xdg_cache.empty() ? (home / ".cache") : fs::path(xdg_cache)) / "devx-denpa";
        jellyfin_cfg = config / "denpa-jellyfin.json";
        server = rstrip_char(env_str("SUWAYOMI_URL", "http://127.0.0.1:4567"), '/');
        suwayomi_token = trim(env_str("SUWAYOMI_TOKEN"));
        suwayomi_user = trim(env_str("SUWAYOMI_USER"));
        suwayomi_pass = env_str("SUWAYOMI_PASS");
        std::string runtime = env_str("XDG_RUNTIME_DIR");
        sock = ((runtime.empty() ? state : fs::path(runtime)) / "denpa-mpv.sock").string();
    }
};

const EnvCfg& cfg() {
    static EnvCfg instance;
    return instance;
}

constexpr const char* ANI_URL = "https://graphql.anilist.co";
constexpr const char* ANIME_FIELDS =
    "id status title { english romaji native } coverImage { large } bannerImage "
    "siteUrl seasonYear episodes nextAiringEpisode { episode airingAt } "
    "trailer { id site } "
    "streamingEpisodes { title url site thumbnail }";
constexpr const char* CH_FIELDS =
    "id name chapterNumber sourceOrder isRead isBookmarked isDownloaded lastPageRead pageCount";
constexpr const char* EXT_FIELDS =
    "pkgName name iconUrl versionName versionCode lang isNsfw isInstalled hasUpdate isObsolete";

// ============================================================================
// Utilities: File I/O, flock, Atomic Write, Base64, URL helpers
// ============================================================================
struct FileLock {
    int fd = -1;
    explicit FileLock(const fs::path& lock_path) {
        std::error_code ec;
        fs::create_directories(lock_path.parent_path(), ec);
        fd = ::open(lock_path.c_str(), O_CREAT | O_RDWR | O_CLOEXEC, 0600);
        if (fd >= 0) ::flock(fd, LOCK_EX);
    }
    ~FileLock() {
        if (fd >= 0) {
            ::flock(fd, LOCK_UN);
            ::close(fd);
        }
    }
    FileLock(const FileLock&) = delete;
    FileLock& operator=(const FileLock&) = delete;
};

std::string read_file_raw(const fs::path& p) {
    std::ifstream f(p, std::ios::binary);
    if (!f) return {};
    std::ostringstream ss;
    ss << f.rdbuf();
    return ss.str();
}

json read_json_file(const fs::path& p, const json& def) {
    std::string raw = read_file_raw(p);
    if (raw.empty()) return def;
    auto j = json::parse(raw, nullptr, false);
    return j.is_discarded() ? def : j;
}

bool atomic_write_string(const fs::path& target, std::string_view content, mode_t mode = 0644) {
    std::error_code ec;
    if (target.has_parent_path()) fs::create_directories(target.parent_path(), ec);
    fs::path tmp = target;
    tmp += ".tmp." + std::to_string(::getpid());
    int fd = ::open(tmp.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, mode);
    if (fd < 0) return false;
    size_t off = 0;
    while (off < content.size()) {
        ssize_t n = ::write(fd, content.data() + off, content.size() - off);
        if (n < 0) {
            if (errno == EINTR) continue;
            ::close(fd);
            ::unlink(tmp.c_str());
            return false;
        }
        off += static_cast<size_t>(n);
    }
    ::fchmod(fd, mode);
    ::close(fd);
    if (::rename(tmp.c_str(), target.c_str()) != 0) {
        ::unlink(tmp.c_str());
        return false;
    }
    return true;
}

json state_load(const std::string& key, const json& def = json::array()) {
    return read_json_file(cfg().state / (key + ".json"), def);
}

template <typename Fn>
json state_update(const std::string& key, Fn&& change, const json& def = json::array()) {
    std::error_code ec;
    fs::create_directories(cfg().state, ec);
    ::chmod(cfg().state.c_str(), 0700);
    FileLock lk(cfg().state / (key + ".lock"));
    json cur = state_load(key, def);
    json next = change(std::move(cur));
    atomic_write_string(cfg().state / (key + ".json"), next.dump(), 0600);
    return next;
}

std::string base64_encode(std::string_view in) {
    static constexpr char kTab[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string out;
    out.reserve(((in.size() + 2) / 3) * 4);
    int val = 0, valb = -6;
    for (unsigned char c : in) {
        val = (val << 8) + c;
        valb += 8;
        while (valb >= 0) {
            out.push_back(kTab[(val >> valb) & 0x3F]);
            valb -= 6;
        }
    }
    if (valb > -6) out.push_back(kTab[((val << 8) >> (valb + 8)) & 0x3F]);
    while (out.size() % 4) out.push_back('=');
    return out;
}

std::string url_encode(std::string_view sv) {
    static constexpr char hex[] = "0123456789ABCDEF";
    std::string out;
    out.reserve(sv.size() * 2);
    for (unsigned char c : sv) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') ||
            c == '-' || c == '_' || c == '.' || c == '~') {
            out.push_back(static_cast<char>(c));
        } else {
            out.push_back('%');
            out.push_back(hex[(c >> 4) & 0xF]);
            out.push_back(hex[c & 0xF]);
        }
    }
    return out;
}

bool starts_with(std::string_view s, std::string_view pfx) {
    return s.size() >= pfx.size() && s.substr(0, pfx.size()) == pfx;
}

bool ends_with(std::string_view s, std::string_view sfx) {
    return s.size() >= sfx.size() && s.substr(s.size() - sfx.size()) == sfx;
}

std::string extract_host(std::string_view url) {
    auto p = url.find("://");
    if (p == std::string_view::npos) return {};
    url.remove_prefix(p + 3);
    auto slash = url.find_first_of("/?#");
    if (slash != std::string_view::npos) url = url.substr(0, slash);
    auto at = url.rfind('@');
    if (at != std::string_view::npos) url.remove_prefix(at + 1);
    auto colon = url.find(':');
    if (colon != std::string_view::npos) url = url.substr(0, colon);
    return to_lower(url);
}

std::string require_web_url(const std::string& url) {
    if (!starts_with(url, "http://") && !starts_with(url, "https://"))
        throw std::runtime_error("Expected an HTTP(S) media link");
    return url;
}

std::string local_suwa_url(const std::string& path) {
    if (starts_with(path, "http://") || starts_with(path, "https://")) return path;
    if (path.empty()) return cfg().server + "/";
    if (path.front() == '/') return cfg().server + path;
    return cfg().server + "/" + path;
}

std::string fmt_clock(double seconds) {
    long long s = std::max<long long>(0, static_cast<long long>(seconds));
    long long m = s / 60;
    long long rem = s % 60;
    char buf[32];
    if (m >= 60) {
        std::snprintf(buf, sizeof(buf), "%lld:%02lld:%02lld", m / 60, m % 60, rem);
    } else {
        std::snprintf(buf, sizeof(buf), "%lld:%02lld", m, rem);
    }
    return buf;
}

bool which_exists(std::string_view exe) {
    if (exe.empty()) return false;
    if (exe.find('/') != std::string_view::npos) {
        std::string p(exe);
        return ::access(p.c_str(), X_OK) == 0;
    }
    const char* path_env = std::getenv("PATH");
    if (!path_env) return false;
    std::string_view pv(path_env);
    size_t pos = 0;
    while (pos <= pv.size()) {
        size_t colon = pv.find(':', pos);
        std::string_view dir = (colon == std::string_view::npos) ? pv.substr(pos) : pv.substr(pos, colon - pos);
        std::string full;
        full.reserve(dir.size() + 1 + exe.size());
        full.append(dir.empty() ? "." : dir);
        full.push_back('/');
        full.append(exe);
        if (::access(full.c_str(), X_OK) == 0) return true;
        if (colon == std::string_view::npos) break;
        pos = colon + 1;
    }
    return false;
}

// ============================================================================
// Subprocess execution: pipe2(O_CLOEXEC) + setpgid + poll timeout + waitpid
// ============================================================================
struct CmdResult {
    int exit_code = -1;
    std::string out;
    std::string err;
    bool timed_out = false;
};

CmdResult run_cmd(const std::vector<std::string>& args, int timeout_ms, int keep_fd = -1) {
    CmdResult res;
    if (args.empty()) return res;
    int out_p[2], err_p[2];
    if (::pipe2(out_p, O_CLOEXEC) != 0) return res;
    if (::pipe2(err_p, O_CLOEXEC) != 0) {
        ::close(out_p[0]); ::close(out_p[1]);
        return res;
    }

    pid_t pid = ::fork();
    if (pid < 0) {
        ::close(out_p[0]); ::close(out_p[1]);
        ::close(err_p[0]); ::close(err_p[1]);
        return res;
    }
    if (pid == 0) {
        ::setpgid(0, 0);
        int devnull = ::open("/dev/null", O_RDONLY);
        if (devnull >= 0) { ::dup2(devnull, STDIN_FILENO); ::close(devnull); }
        ::dup2(out_p[1], STDOUT_FILENO);
        ::dup2(err_p[1], STDERR_FILENO);
        ::close(out_p[0]); ::close(out_p[1]);
        ::close(err_p[0]); ::close(err_p[1]);
        if (keep_fd >= 0) {
            int flags = ::fcntl(keep_fd, F_GETFD);
            if (flags >= 0) ::fcntl(keep_fd, F_SETFD, flags & ~FD_CLOEXEC);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }

    ::close(out_p[1]);
    ::close(err_p[1]);
    ::fcntl(out_p[0], F_SETFL, O_NONBLOCK);
    ::fcntl(err_p[0], F_SETFL, O_NONBLOCK);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
    bool out_open = true, err_open = true;
    char buf[8192];

    while (out_open || err_open) {
        auto now = std::chrono::steady_clock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) {
            res.timed_out = true;
            ::kill(-pid, SIGKILL);
            break;
        }
        struct pollfd pfds[2];
        int nfds = 0;
        int out_idx = -1, err_idx = -1;
        if (out_open) { out_idx = nfds; pfds[nfds++] = {out_p[0], POLLIN, 0}; }
        if (err_open) { err_idx = nfds; pfds[nfds++] = {err_p[0], POLLIN, 0}; }

        int pr = ::poll(pfds, nfds, std::min(rem, 250));
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (out_idx >= 0 && (pfds[out_idx].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(out_p[0], buf, sizeof(buf));
                if (n > 0) res.out.append(buf, static_cast<size_t>(n));
                else if (n == 0) { out_open = false; break; }
                else { if (errno != EAGAIN && errno != EWOULDBLOCK) out_open = false; break; }
            }
        }
        if (err_idx >= 0 && (pfds[err_idx].revents & (POLLIN | POLLHUP | POLLERR))) {
            while (true) {
                ssize_t n = ::read(err_p[0], buf, sizeof(buf));
                if (n > 0) res.err.append(buf, static_cast<size_t>(n));
                else if (n == 0) { err_open = false; break; }
                else { if (errno != EAGAIN && errno != EWOULDBLOCK) err_open = false; break; }
            }
        }
    }

    ::close(out_p[0]);
    ::close(err_p[0]);
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (!res.timed_out && WIFEXITED(st)) res.exit_code = WEXITSTATUS(st);
    return res;
}

void spawn_detached(const std::vector<std::string>& args, int keep_fd = -1) {
    pid_t pid = ::fork();
    if (pid < 0) return;
    if (pid == 0) {
        ::setsid();
        pid_t pid2 = ::fork();
        if (pid2 != 0) ::_exit(0);
        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }
        if (keep_fd >= 0) {
            int flags = ::fcntl(keep_fd, F_GETFD);
            if (flags >= 0) ::fcntl(keep_fd, F_SETFD, flags & ~FD_CLOEXEC);
        }
        std::vector<char*> argv;
        argv.reserve(args.size() + 1);
        for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
        argv.push_back(nullptr);
        ::execvp(argv[0], argv.data());
        ::_exit(127);
    }
    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
}

// ============================================================================
// Native libcurl HTTP / GraphQL / Multipart APK Upload
// ============================================================================
struct HttpError : public std::runtime_error {
    long http_code = 0;
    bool network_error = false;
    HttpError(const std::string& msg, long code, bool net)
        : std::runtime_error(msg), http_code(code), network_error(net) {}
};

size_t curl_write_cb(char* ptr, size_t size, size_t nmemb, void* userdata) {
    auto* out = static_cast<std::string*>(userdata);
    out->append(ptr, size * nmemb);
    return size * nmemb;
}

std::vector<std::string> suwayomi_auth_headers(const std::string& url) {
    if (!starts_with(url, cfg().server)) return {};
    if (!cfg().suwayomi_token.empty())
        return {"Authorization: Bearer " + cfg().suwayomi_token};
    if (!cfg().suwayomi_user.empty())
        return {"Authorization: Basic " + base64_encode(cfg().suwayomi_user + ":" + cfg().suwayomi_pass)};
    return {};
}

json http_request(const std::string& url,
                  const std::optional<json>& body = std::nullopt,
                  const std::string& method = "",
                  const std::vector<std::string>& extra_headers = {},
                  long timeout_sec = 12,
                  long connect_timeout_sec = 2) {
    CURL* curl = curl_easy_init();
    if (!curl) throw HttpError("curl_easy_init failed", 0, true);

    std::string resp;
    std::string payload_str;
    struct curl_slist* hdrs = nullptr;
    hdrs = curl_slist_append(hdrs, "Accept: application/json");
    hdrs = curl_slist_append(hdrs, "User-Agent: DevX-Denpa/1.0");
    if (body.has_value()) {
        hdrs = curl_slist_append(hdrs, "Content-Type: application/json");
        payload_str = body->dump();
    }
    for (const auto& h : suwayomi_auth_headers(url)) hdrs = curl_slist_append(hdrs, h.c_str());
    for (const auto& h : extra_headers) hdrs = curl_slist_append(hdrs, h.c_str());

    curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, hdrs);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, curl_write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &resp);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, timeout_sec);
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, connect_timeout_sec);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);

    if (!method.empty()) {
        curl_easy_setopt(curl, CURLOPT_CUSTOMREQUEST, method.c_str());
    } else if (body.has_value()) {
        curl_easy_setopt(curl, CURLOPT_POST, 1L);
    }
    if (body.has_value()) {
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, payload_str.c_str());
        curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, static_cast<long>(payload_str.size()));
    }

    CURLcode cc = curl_easy_perform(curl);
    long code = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);
    curl_slist_free_all(hdrs);
    curl_easy_cleanup(curl);

    if (cc != CURLE_OK) {
        throw HttpError(curl_easy_strerror(cc), 0, true);
    }
    if (code >= 400) {
        throw HttpError("HTTP " + std::to_string(code), code, false);
    }
    if (resp.empty()) return json::object();
    auto j = json::parse(resp, nullptr, false);
    if (j.is_discarded()) throw std::runtime_error("Invalid JSON response");
    return j;
}

json gql_request(const std::string& url, const std::string& query, const json& vars = json::object(),
                 long timeout_sec = 12, long connect_timeout_sec = 2) {
    json res = http_request(url, json({{"query", query}, {"variables", vars}}), "", {}, timeout_sec, connect_timeout_sec);
    if (res.contains("errors") && res["errors"].is_array() && !res["errors"].empty()) {
        std::string msg = res["errors"][0].value("message", "GraphQL error");
        throw std::runtime_error(msg);
    }
    return res.value("data", json::object());
}

json gql_upload_apk(const std::string& url, const std::string& query, const json& vars,
                    const std::string& file_var, const std::string& file_path) {
    std::error_code ec;
    fs::path p(file_path);
    if (!fs::is_regular_file(p, ec)) throw std::runtime_error("APK file not found: " + file_path);

    CURL* curl = curl_easy_init();
    if (!curl) throw HttpError("curl_easy_init failed", 0, true);

    curl_mime* mime = curl_mime_init(curl);
    auto add_field = [&](const char* name, const std::string& val) {
        curl_mimepart* part = curl_mime_addpart(mime);
        curl_mime_name(part, name);
        curl_mime_data(part, val.c_str(), val.size());
    };
    add_field("operations", json({{"query", query}, {"variables", vars}}).dump());
    add_field("map", json({{"0", json::array({"variables." + file_var})}}).dump());

    curl_mimepart* fpart = curl_mime_addpart(mime);
    curl_mime_name(fpart, "0");
    curl_mime_filedata(fpart, p.c_str());
    curl_mime_type(fpart, "application/vnd.android.package-archive");

    std::string resp;
    struct curl_slist* hdrs = nullptr;
    hdrs = curl_slist_append(hdrs, "Accept: application/json");
    hdrs = curl_slist_append(hdrs, "User-Agent: DevX-Denpa/1.0");
    for (const auto& h : suwayomi_auth_headers(url)) hdrs = curl_slist_append(hdrs, h.c_str());

    curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, hdrs);
    curl_easy_setopt(curl, CURLOPT_MIMEPOST, mime);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, curl_write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &resp);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 60L);
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, 3L);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);

    CURLcode cc = curl_easy_perform(curl);
    long code = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);
    curl_mime_free(mime);
    curl_slist_free_all(hdrs);
    curl_easy_cleanup(curl);

    if (cc != CURLE_OK) throw HttpError(curl_easy_strerror(cc), 0, true);
    if (code >= 400) throw HttpError("HTTP " + std::to_string(code), code, false);
    auto j = json::parse(resp.empty() ? "{}" : resp, nullptr, false);
    if (j.is_discarded()) throw std::runtime_error("Invalid JSON response");
    if (j.contains("errors") && j["errors"].is_array() && !j["errors"].empty())
        throw std::runtime_error(j["errors"][0].value("message", "GraphQL upload error"));
    return j.value("data", json::object());
}

// ============================================================================
// Card Builder & Helpers
// ============================================================================
json make_card(const std::string& kind, const std::string& ident, const std::string& title,
               const std::string& url, json extra = json::object()) {
    json data = {
        {"id", ident},
        {"title", title.empty() ? "—" : title},
        {"channel", ""},
        {"thumbnail", ""},
        {"thumbAlt", ""},
        {"duration", ""},
        {"published", ""},
        {"url", url},
        {"universe", kind},
        {"badge", ""},
        {"progress", 0},
        {"isLocal", false}
    };
    if (extra.is_object()) {
        for (auto it = extra.begin(); it != extra.end(); ++it) data[it.key()] = it.value();
    }
    return data;
}

// ============================================================================
// Disk TTL Cache (~/.cache/devx-denpa/)
// ============================================================================
std::optional<json> cache_get(const std::string& name, int ttl_sec) {
    fs::path p = cfg().cache_dir / (name + ".json");
    struct stat st {};
    if (::stat(p.c_str(), &st) != 0) return std::nullopt;
    if ((std::time(nullptr) - st.st_mtime) > ttl_sec) return std::nullopt;
    json j = read_json_file(p, json());
    if (j.is_null() || j.is_discarded()) return std::nullopt;
    return j;
}

void cache_put(const std::string& name, const json& data) {
    atomic_write_string(cfg().cache_dir / (name + ".json"), data.dump(), 0600);
}

// ============================================================================
// Jellyfin & URL Sanitization
// ============================================================================
std::string lookup_keepass_secret(const std::string& service, const std::string& key) {
    fs::path sh = cfg().config / "scripts" / "secret_helper";
    if (::access(sh.c_str(), X_OK) != 0) return {};
    CmdResult r = run_cmd({sh.string(), "--get", service, key}, 1800);
    if (r.exit_code != 0 || r.timed_out) return {};
    std::string val = trim(r.out);
    if (val.empty() || val.front() == '{') return {};
    return val;
}

std::pair<std::string, std::string> jellyfin_cfg() {
    json c = read_json_file(cfg().jellyfin_cfg, json::object());
    std::string u = env_str("JELLYFIN_URL");
    if (u.empty()) u = lookup_keepass_secret("devx-denpa", "jellyfin-url");
    if (u.empty() && c.is_object() && c.contains("url") && c["url"].is_string()) u = c["url"].get<std::string>();
    std::string k = env_str("JELLYFIN_API_KEY");
    if (k.empty()) k = lookup_keepass_secret("devx-denpa", "jellyfin-api-key");
    if (k.empty() && c.is_object() && c.contains("apiKey") && c["apiKey"].is_string()) k = c["apiKey"].get<std::string>();
    return {rstrip_char(trim(u), '/'), trim(k)};
}

std::string strip_api_key(const std::string& u) {
    if (u.empty() || u.front() == '/') return u;
    auto qpos = u.find('?');
    if (qpos == std::string::npos) return u;
    auto fpos = u.find('#', qpos);
    std::string base = u.substr(0, qpos);
    std::string query = (fpos == std::string::npos) ? u.substr(qpos + 1) : u.substr(qpos + 1, fpos - qpos - 1);
    std::string frag = (fpos == std::string::npos) ? "" : u.substr(fpos);

    std::string kept;
    size_t pos = 0;
    while (pos <= query.size()) {
        size_t amp = query.find('&', pos);
        std::string_view part = (amp == std::string::npos)
            ? std::string_view(query).substr(pos)
            : std::string_view(query).substr(pos, amp - pos);
        auto eq = part.find('=');
        std::string key = to_lower(eq == std::string_view::npos ? part : part.substr(0, eq));
        if (key != "api_key" && key != "x-emby-token" && !part.empty()) {
            if (!kept.empty()) kept.push_back('&');
            kept.append(part);
        }
        if (amp == std::string::npos) break;
        pos = amp + 1;
    }
    return base + (kept.empty() ? "" : ("?" + kept)) + frag;
}

bool is_jellyfin_url(const std::string& u) {
    auto [jf_u, _] = jellyfin_cfg();
    if (jf_u.empty() || u.empty()) return false;
    return starts_with(u, jf_u + "/");
}

json sanitize_video_obj(const json& obj) {
    if (!obj.is_object()) return obj;
    json clean = obj;
    for (const char* field : {"url", "sub", "dub", "streamUrl"}) {
        if (clean.contains(field) && clean[field].is_string())
            clean[field] = strip_api_key(clean[field].get<std::string>());
    }
    if (clean.contains("episodes") && clean["episodes"].is_array()) {
        json eps = json::array();
        for (const auto& e : clean["episodes"]) eps.push_back(sanitize_video_obj(e));
        clean["episodes"] = std::move(eps);
    }
    return clean;
}

json jf_request(const std::string& path) {
    auto [u, k] = jellyfin_cfg();
    if (u.empty() || k.empty()) return json();
    std::vector<std::string> hdrs = {
        "Authorization: MediaBrowser Client=\"DevX-Denpa\", Device=\"Desktop\", DeviceId=\"devx-denpa\", Version=\"1.0\", Token=\"" + k + "\"",
        "X-Emby-Token: " + k
    };
    return http_request(u + path, std::nullopt, "", hdrs, 6, 2);
}

// ============================================================================
// Local Anime / Jellyfin / AniList
// ============================================================================
std::string norm_key(std::string_view text) {
    std::string out;
    out.reserve(text.size());
    for (unsigned char c : text) {
        if (std::isalnum(c)) out.push_back(static_cast<char>(std::tolower(c)));
        else if (c >= 0x80) out.push_back(static_cast<char>(c));
    }
    return out;
}

bool natural_less(const std::string& a, const std::string& b) {
    size_t ia = 0, ib = 0;
    while (ia < a.size() && ib < b.size()) {
        if (std::isdigit(static_cast<unsigned char>(a[ia])) && std::isdigit(static_cast<unsigned char>(b[ib]))) {
            unsigned long long va = 0, vb = 0;
            while (ia < a.size() && std::isdigit(static_cast<unsigned char>(a[ia]))) va = va * 10 + (a[ia++] - '0');
            while (ib < b.size() && std::isdigit(static_cast<unsigned char>(b[ib]))) vb = vb * 10 + (b[ib++] - '0');
            if (va != vb) return va < vb;
        } else {
            char ca = static_cast<char>(std::tolower(static_cast<unsigned char>(a[ia++])));
            char cb = static_cast<char>(std::tolower(static_cast<unsigned char>(b[ib++])));
            if (ca != cb) return ca < cb;
        }
    }
    return a.size() < b.size();
}

bool is_video_ext(std::string_view ext) {
    std::string e = to_lower(ext);
    return e == ".mp4" || e == ".mkv" || e == ".webm" || e == ".m4v";
}

std::unordered_map<std::string, json> index_local_anime() {
    std::unordered_map<std::string, json> index;
    std::error_code ec;
    if (!fs::is_directory(cfg().media, ec)) return index;
    for (const auto& entry : fs::directory_iterator(cfg().media, ec)) {
        if (!entry.is_directory(ec)) continue;
        std::vector<fs::path> files;
        for (const auto& f : fs::directory_iterator(entry.path(), ec)) {
            if (f.is_regular_file(ec) && is_video_ext(f.path().extension().string()))
                files.push_back(f.path());
        }
        if (files.empty()) continue;
        std::sort(files.begin(), files.end(), [](const fs::path& x, const fs::path& y) {
            return natural_less(x.stem().string(), y.stem().string());
        });
        json eps = json::array();
        for (size_t i = 0; i < files.size(); ++i) {
            char pfx[16];
            std::snprintf(pfx, sizeof(pfx), "EP. %02zu • ", i + 1);
            std::string stem = files[i].stem().string();
            if (stem.size() > 36) stem.resize(36);
            eps.push_back({
                {"title", std::string(pfx) + stem},
                {"url", fs::canonical(files[i], ec).string()},
                {"isLocal", true}
            });
        }
        std::string nm = entry.path().filename().string();
        index[norm_key(nm)] = eps;
        if (!nm.empty() && std::all_of(nm.begin(), nm.end(), [](unsigned char c) { return std::isdigit(c); }))
            index[nm] = eps;
    }
    return index;
}

json match_local_anime(const std::unordered_map<std::string, json>& idx, const std::string& ident, const json& title_obj) {
    if (idx.empty()) return json::array();
    auto it = idx.find(ident);
    if (it != idx.end()) return it->second;
    std::vector<std::string> cands;
    for (const char* k : {"english", "romaji", "native"}) {
        if (title_obj.is_object() && title_obj.contains(k) && title_obj[k].is_string()) {
            std::string nk = norm_key(title_obj[k].get<std::string>());
            if (!nk.empty()) cands.push_back(nk);
        }
    }
    for (const auto& c : cands) {
        auto f = idx.find(c);
        if (f != idx.end()) return f->second;
    }
    for (const auto& c : cands) {
        if (c.size() < 6) continue;
        for (const auto& [k, eps] : idx) {
            if (k.size() >= 6 && (k.find(c) != std::string::npos || c.find(k) != std::string::npos))
                return eps;
        }
    }
    return json::array();
}

std::unordered_map<std::string, std::string> index_jellyfin_anime() {
    std::unordered_map<std::string, std::string> idx;
    auto [u, k] = jellyfin_cfg();
    if (u.empty() || k.empty()) return idx;
    try {
        json data = jf_request("/Items?IncludeItemTypes=Series&Recursive=true&Fields=ProviderIds,OriginalTitle");
        if (data.is_object() && data.contains("Items") && data["Items"].is_array()) {
            for (const auto& s : data["Items"]) {
                std::string sid = s.value("Id", "");
                if (sid.empty()) continue;
                if (s.contains("ProviderIds") && s["ProviderIds"].is_object()) {
                    const auto& p = s["ProviderIds"];
                    for (const char* pk : {"AniList", "Anilist", "anilist"}) {
                        if (p.contains(pk) && p[pk].is_string() && !p[pk].get<std::string>().empty()) {
                            idx["id:" + trim(p[pk].get<std::string>())] = sid;
                            break;
                        }
                    }
                }
                for (const char* fk : {"Name", "OriginalTitle"}) {
                    if (s.contains(fk) && s[fk].is_string()) {
                        std::string nk = norm_key(s[fk].get<std::string>());
                        if (!nk.empty()) idx[nk] = sid;
                    }
                }
            }
        }
    } catch (...) {}
    return idx;
}

json jellyfin_episodes(const std::string& sid) {
    auto [u, k] = jellyfin_cfg();
    if (u.empty() || k.empty() || sid.empty()) return json::array();
    json eps = json::array();
    try {
        json data = jf_request("/Shows/" + sid + "/Episodes?Fields=IndexNumber,ParentIndexNumber");
        if (data.is_object() && data.contains("Items") && data["Items"].is_array()) {
            int i = 1;
            for (const auto& ep : data["Items"]) {
                std::string eid = ep.value("Id", "");
                if (eid.empty()) continue;
                int num = ep.value("IndexNumber", i);
                std::string name = ep.value("Name", "");
                if (name.size() > 36) name.resize(36);
                char pfx[24];
                std::snprintf(pfx, sizeof(pfx), "EP. %02d", num);
                std::string lbl = name.empty() ? std::string(pfx) : (std::string(pfx) + " • " + name);
                eps.push_back({{"title", lbl}, {"url", u + "/Videos/" + eid + "/stream?static=true"}, {"source", "jellyfin"}});
                ++i;
            }
        }
    } catch (...) {}
    return eps;
}

bool is_drm_url(const std::string& u) {
    static constexpr const char* kDrm[] = {"crunchyroll.com", "hidive.com", "hulu.com", "netflix.com", "funimation.com"};
    std::string h = extract_host(u);
    for (const char* d : kDrm) {
        std::string_view dv(d);
        if (h == dv || ends_with(h, std::string(".") + d)) return true;
    }
    return false;
}

json cmd_anime(const std::string& query = "", std::optional<int> day = std::nullopt) {
    if (query.empty() && !day.has_value()) {
        if (auto c = cache_get("anime_feed", 150)) return *c;
    }

    json rows = json::array();
    if (day.has_value()) {
        std::time_t now = std::time(nullptr);
        struct tm tm_now {};
        ::localtime_r(&now, &tm_now);
        int cur_wd = (tm_now.tm_wday + 6) % 7; // Mon=0..Sun=6
        int delta = ((*day - cur_wd) % 7 + 7) % 7;
        tm_now.tm_hour = 0; tm_now.tm_min = 0; tm_now.tm_sec = 0;
        std::time_t start = std::mktime(&tm_now) + delta * 86400;
        std::string q = std::string("query($lo:Int!,$hi:Int!){Page(perPage:50){"
            "airingSchedules(airingAt_greater:$lo,airingAt_lesser:$hi,sort:TIME){"
            "airingAt episode media{isAdult ") + ANIME_FIELDS + "}}}}";
        json data = gql_request(ANI_URL, q, {{"lo", start - 1}, {"hi", start + 86400}}, 12, 3);
        if (data.contains("Page") && data["Page"].contains("airingSchedules"))
            rows = data["Page"]["airingSchedules"];
    } else {
        std::string q = query.empty()
            ? (std::string("query{Page(perPage:30){media(type:ANIME,isAdult:false,sort:TRENDING_DESC){") + ANIME_FIELDS + "}}}")
            : (std::string("query($q:String!){Page(perPage:30){media(type:ANIME,isAdult:false,search:$q,sort:SEARCH_MATCH){") + ANIME_FIELDS + "}}}");
        json vars = query.empty() ? json::object() : json({{"q", query}});
        json data = gql_request(ANI_URL, q, vars, 12, 3);
        if (data.contains("Page") && data["Page"].contains("media")) {
            for (const auto& m : data["Page"]["media"]) rows.push_back({{"media", m}});
        }
    }

    json sources = read_json_file(cfg().config / "denpa-anime.json", json::object());
    auto local_idx = index_local_anime();
    auto jf_idx = index_jellyfin_anime();
    std::unordered_map<std::string, json> jf_cache;
    json progress = state_load("progress", json::object());
    json items = json::array();

    for (const auto& row : rows) {
        if (!row.contains("media") || !row["media"].is_object()) continue;
        const auto& m = row["media"];
        if (m.value("isAdult", false)) continue;
        std::string ident = std::to_string(m.value("id", 0));
        const json& title_obj = m.contains("title") && m["title"].is_object() ? m["title"] : json::object();

        json links = json::array();
        if (sources.is_object() && sources.contains(ident) && sources[ident].is_array()) {
            for (const auto& e : sources[ident]) if (e.is_object()) links.push_back(e);
        }
        if (links.empty() && !jf_idx.empty()) {
            std::string sid;
            auto it = jf_idx.find("id:" + ident);
            if (it != jf_idx.end()) sid = it->second;
            else {
                for (const char* k : {"english", "romaji", "native"}) {
                    if (title_obj.contains(k) && title_obj[k].is_string()) {
                        auto f = jf_idx.find(norm_key(title_obj[k].get<std::string>()));
                        if (f != jf_idx.end()) { sid = f->second; break; }
                    }
                }
            }
            if (!sid.empty()) {
                if (!jf_cache.count(sid)) jf_cache[sid] = jellyfin_episodes(sid);
                links = jf_cache[sid];
            }
        }
        if (links.empty()) links = match_local_anime(local_idx, ident, title_obj);
        if (links.empty() && m.contains("streamingEpisodes") && m["streamingEpisodes"].is_array()) {
            for (const auto& e : m["streamingEpisodes"]) {
                if (e.is_object() && e.contains("url") && e["url"].is_string() && !is_drm_url(e["url"].get<std::string>()))
                    links.push_back(e);
            }
        }
        if (links.empty() && m.contains("trailer") && m["trailer"].is_object()) {
            const auto& tr = m["trailer"];
            if (tr.value("site", "") == "youtube" && tr.contains("id") && !tr["id"].is_null()) {
                std::string tid = tr["id"].is_string() ? tr["id"].get<std::string>() : tr["id"].dump();
                links.push_back({{"title", "TRAILER (YouTube)"}, {"url", "https://www.youtube.com/watch?v=" + tid}, {"isTrailer", true}});
            }
        }
        for (size_t i = 0; i < links.size(); ++i) {
            if (!links[i].contains("title") || links[i]["title"].is_null())
                links[i]["title"] = "EP. " + std::to_string(i + 1);
        }

        int ep = row.value("episode", 0);
        std::string when;
        if (row.contains("airingAt") && row["airingAt"].is_number_integer()) {
            std::time_t at = row["airingAt"].get<std::time_t>();
            struct tm t {};
            ::localtime_r(&at, &t);
            char buf[32];
            std::strftime(buf, sizeof(buf), "%a %H:%M", &t);
            when = buf;
        }
        std::string st = m.value("status", "");
        int total_ep = (m.contains("episodes") && m["episodes"].is_number_integer()) ? m["episodes"].get<int>() : 0;
        std::string total_str = total_ep > 0 ? std::to_string(total_ep) : "?";
        std::string badge;
        if (ep > 0) badge = "EP." + std::to_string(ep) + " / " + total_str;
        else if (st == "NOT_YET_RELEASED") badge = "? / " + total_str;
        else if (st == "RELEASING") {
            int nxt_ep = (m.contains("nextAiringEpisode") && m["nextAiringEpisode"].is_object())
                ? m["nextAiringEpisode"].value("episode", 0) : 0;
            badge = (nxt_ep > 0 ? std::to_string(std::max(0, nxt_ep - 1)) : "?") + " / " + total_str;
        } else if (st == "FINISHED") badge = total_ep > 0 ? (total_str + " / " + total_str) : "DONE";
        else badge = "? / " + total_str;

        std::string status_label = "AniList";
        if (st == "NOT_YET_RELEASED") status_label = "Анонс";
        else if (st == "RELEASING") status_label = "Онгоинг";
        else if (st == "FINISHED") status_label = "Вышел";
        else if (st == "HIATUS") status_label = "Пауза";
        else if (st == "CANCELLED") status_label = "Отменён";

        std::string ttl;
        for (const char* k : {"english", "romaji", "native"}) {
            if (title_obj.contains(k) && title_obj[k].is_string() && !title_obj[k].get<std::string>().empty()) {
                ttl = title_obj[k].get<std::string>();
                break;
            }
        }
        std::string thumb = (m.contains("coverImage") && m["coverImage"].is_object()) ? m["coverImage"].value("large", "") : "";
        std::string banner = (m.contains("bannerImage") && m["bannerImage"].is_string()) ? m["bannerImage"].get<std::string>() : "";
        std::string yr = (m.contains("seasonYear") && m["seasonYear"].is_number_integer()) ? std::to_string(m["seasonYear"].get<int>()) : "";
        double prog = (progress.is_object() && progress.contains(ident) && progress[ident].is_number()) ? progress[ident].get<double>() : 0.0;

        items.push_back(make_card("anime", ident, ttl, m.value("siteUrl", ""), {
            {"channel", when.empty() ? status_label : when},
            {"thumbnail", thumb},
            {"thumbAlt", banner},
            {"duration", badge},
            {"badge", badge},
            {"status", st},
            {"published", yr},
            {"episodes", links},
            {"progress", prog}
        }));
    }

    if (query.empty() && !day.has_value() && !items.empty()) cache_put("anime_feed", items);
    return items;
}

// ============================================================================
// Suwayomi (GraphQL + REST fallback, 1.5s connect timeout)
// ============================================================================
std::string classify_book(const json& m) {
    static const std::regex re_manhwa(R"(manhwa|webtoon|korean|long[ _-]*strip|웹툰|\bko\b)", std::regex::icase);
    std::string combined;
    for (const char* k : {"genre", "genres", "tags", "sourceName"}) {
        if (m.contains(k) && !m[k].is_null()) combined += " " + m[k].dump();
    }
    if (m.contains("source") && m["source"].is_object()) {
        combined += " " + m["source"].value("name", "") + " " + m["source"].value("lang", "");
    }
    return std::regex_search(combined, re_manhwa) ? "manhwa" : "manga";
}

json make_book_card(const json& m) {
    std::string ident = m["id"].is_string() ? m["id"].get<std::string>() : std::to_string(m.value("id", 0));
    int total = m.value("chapterCount", 0);
    if (total == 0 && m.contains("chapters") && m["chapters"].is_object())
        total = m["chapters"].value("totalCount", 0);
    int unread = m.contains("unreadCount") && m["unreadCount"].is_number_integer() ? m["unreadCount"].get<int>() : total;
    int downloaded = m.value("downloadCount", 0);
    int done = std::max(0, total - unread);
    std::string kind = classify_book(m);
    std::string thumb_raw = m.value("thumbnailUrl", "");
    if (thumb_raw.empty()) thumb_raw = "/api/v1/manga/" + ident + "/thumbnail";

    return make_card(kind, ident, m.value("title", "—"), local_suwa_url("/manga/" + ident), {
        {"channel", (m.contains("author") && m["author"].is_string() && !m["author"].get<std::string>().empty()) ? m["author"].get<std::string>() : "Suwayomi"},
        {"thumbnail", local_suwa_url(thumb_raw)},
        {"duration", "CH. " + std::to_string(done) + " / " + std::to_string(total)},
        {"badge", kind == "manhwa" ? "웹툰" : "MANGA"},
        {"progress", total > 0 ? (double(done) / double(total)) : 0.0},
        {"unread", unread},
        {"total", total},
        {"status", m.value("status", "")},
        {"downloadedCount", downloaded},
        {"isDownloaded", downloaded > 0}
    });
}

json norm_ext(const json& e) {
    std::string icon = e.value("iconUrl", "");
    return {
        {"pkgName", e.value("pkgName", "")},
        {"name", !e.value("name", "").empty() ? e.value("name", "") : e.value("pkgName", "—")},
        {"iconUrl", icon.empty() ? "" : local_suwa_url(icon)},
        {"versionName", e.value("versionName", "")},
        {"versionCode", e.value("versionCode", 0)},
        {"lang", e.value("lang", "all")},
        {"isNsfw", e.value("isNsfw", false)},
        {"isInstalled", e.value("isInstalled", false)},
        {"hasUpdate", e.value("hasUpdate", false)},
        {"isObsolete", e.value("isObsolete", false)}
    };
}

json cmd_suwayomi(const std::string& action, const std::vector<std::string>& args) {
    const std::string api = cfg().server + "/api/v1";
    const std::string gql_u = cfg().server + "/api/graphql";

    auto graph = [&](const std::string& q, const json& vars = json::object()) {
        return gql_request(gql_u, q, vars, 15, 2);
    };
    auto rest = [&](const std::string& path, const std::optional<json>& body = std::nullopt, const std::string& method = "") {
        return http_request(api + path, body, method, {}, 12, 2);
    };
    auto rows = [](const json& obj) -> json {
        if (obj.is_array()) return obj;
        if (obj.is_object()) {
            if (obj.contains("nodes") && obj["nodes"].is_array()) return obj["nodes"];
            if (obj.contains("mangaList") && obj["mangaList"].is_array()) return obj["mangaList"];
        }
        return json::array();
    };
    auto get_stores = [&]() -> std::pair<std::string, std::vector<std::string>> {
        for (const char* field : {"extensionStores", "extensionRepos"}) {
            try {
                json d = graph(std::string("query{settings{") + field + "}}");
                if (d.contains("settings") && d["settings"].is_object() && d["settings"].contains(field) && d["settings"][field].is_array()) {
                    std::vector<std::string> out;
                    for (const auto& x : d["settings"][field])
                        if (x.is_string() && !x.get<std::string>().empty()) out.push_back(x.get<std::string>());
                    return {field, out};
                }
            } catch (...) {}
        }
        return {"extensionRepos", {}};
    };
    auto set_stores = [&](const std::string& field, const std::vector<std::string>& urls) {
        graph("mutation($s:SetSettingsInput!){setSettings(input:$s){settings{" + field + "}}}",
              {{"s", {{"settings", {{field, urls}}}}}});
    };

    if (action == "extensions") {
        json d = graph(std::string("query{extensions{nodes{") + EXT_FIELDS + "}}}");
        json exts = json::array();
        if (d.contains("extensions") && d["extensions"].contains("nodes"))
            for (const auto& e : d["extensions"]["nodes"]) exts.push_back(norm_ext(e));
        auto [_, stores] = get_stores();
        return {{"items", exts}, {"stores", stores}};
    }
    if (action == "extensions-fetch") {
        json d = graph(std::string("mutation{fetchExtensions(input:{}){extensions{") + EXT_FIELDS + "}}}");
        json exts = json::array();
        if (d.contains("fetchExtensions") && d["fetchExtensions"].contains("extensions"))
            for (const auto& e : d["fetchExtensions"]["extensions"]) exts.push_back(norm_ext(e));
        auto [_, stores] = get_stores();
        return {{"ok", true}, {"items", exts}, {"stores", stores}};
    }
    if (action == "extension-action") {
        if (args.size() < 2) throw std::runtime_error("Usage: suwayomi-extension-action <pkgName> <install|update|uninstall>");
        std::string pkg = args[0], op = to_lower(args[1]);
        json patch;
        if (op == "install") patch = {{"install", true}};
        else if (op == "update") patch = {{"update", true}};
        else if (op == "uninstall") patch = {{"uninstall", true}};
        else throw std::runtime_error("Unknown extension action: " + op);
        json d = graph(std::string("mutation($in:UpdateExtensionInput!){updateExtension(input:$in){extension{") + EXT_FIELDS + "}}}",
                       {{"in", {{"id", pkg}, {"patch", patch}}}});
        json ext = (d.contains("updateExtension") && d["updateExtension"].contains("extension") && d["updateExtension"]["extension"].is_object())
            ? norm_ext(d["updateExtension"]["extension"]) : json(nullptr);
        return {{"ok", true}, {"extension", ext}};
    }
    if (action == "extensions-update-all") {
        json d = graph("query{extensions{nodes{pkgName isInstalled hasUpdate}}}");
        std::vector<std::string> ids;
        if (d.contains("extensions") && d["extensions"].contains("nodes")) {
            for (const auto& e : d["extensions"]["nodes"])
                if (e.value("isInstalled", false) && e.value("hasUpdate", false))
                    ids.push_back(e.value("pkgName", ""));
        }
        if (ids.empty()) return {{"ok", true}, {"updated", 0}};
        try {
            graph("mutation($in:UpdateExtensionsInput!){updateExtensions(input:$in){extensions{pkgName}}}",
                  {{"in", {{"ids", ids}, {"patch", {{"update", true}}}}}});
        } catch (...) {
            for (const auto& pkg : ids)
                graph("mutation($in:UpdateExtensionInput!){updateExtension(input:$in){extension{pkgName}}}",
                      {{"in", {{"id", pkg}, {"patch", {{"update", true}}}}}});
        }
        return {{"ok", true}, {"updated", ids.size()}};
    }
    if (action == "extension-install-apk") {
        if (args.empty()) throw std::runtime_error("Usage: suwayomi-extension-install-apk <path>");
        json d = gql_upload_apk(gql_u,
            std::string("mutation($file:Upload!){installExternalExtension(input:{extensionFile:$file}){extension{") + EXT_FIELDS + "}}}",
            {{"file", nullptr}}, "file", args[0]);
        json ext = (d.contains("installExternalExtension") && d["installExternalExtension"].contains("extension") && d["installExternalExtension"]["extension"].is_object())
            ? norm_ext(d["installExternalExtension"]["extension"]) : json(nullptr);
        return {{"ok", true}, {"extension", ext}};
    }
    if (action == "store-add") {
        if (args.empty() || trim(args[0]).empty()) throw std::runtime_error("Enter a valid repository URL");
        std::string u = require_web_url(trim(args[0]));
        auto [field, cur] = get_stores();
        if (std::find(cur.begin(), cur.end(), u) == cur.end()) {
            cur.push_back(u);
            set_stores(field, cur);
        }
        return {{"ok", true}, {"stores", cur}};
    }
    if (action == "store-remove") {
        if (args.empty()) throw std::runtime_error("Usage: suwayomi-store-remove <url>");
        std::string u = trim(args[0]);
        auto [field, cur] = get_stores();
        std::vector<std::string> upd;
        for (const auto& x : cur) if (x != u) upd.push_back(x);
        set_stores(field, upd);
        return {{"ok", true}, {"stores", upd}};
    }
    if (action == "categories") {
        json d = graph("query{categories{nodes{id name order mangas{nodes{id}}}}}");
        std::vector<json> cats;
        if (d.contains("categories") && d["categories"].contains("nodes")) {
            for (const auto& c : d["categories"]["nodes"]) {
                json mids = json::array();
                if (c.contains("mangas") && c["mangas"].contains("nodes"))
                    for (const auto& m : c["mangas"]["nodes"])
                        mids.push_back(m["id"].is_string() ? m["id"].get<std::string>() : std::to_string(m.value("id", 0)));
                cats.push_back({
                    {"id", c["id"].is_string() ? c["id"].get<std::string>() : std::to_string(c.value("id", 0))},
                    {"name", c.value("name", "Default")},
                    {"order", c.value("order", 0)},
                    {"mangaIds", mids}
                });
            }
        }
        std::sort(cats.begin(), cats.end(), [](const json& a, const json& b) { return a.value("order", 0) < b.value("order", 0); });
        return {{"items", cats}};
    }
    if (action == "download-status") {
        json d = graph("query{downloadStatus{state queue{state progress chapter{id name}}}}");
        json st = d.value("downloadStatus", json::object());
        json q = st.value("queue", json::array());
        return {{"state", st.value("state", "STOPPED")}, {"queueSize", q.size()}, {"queue", q}};
    }
    if (action == "download-enqueue") {
        if (args.empty()) throw std::runtime_error("Usage: suwayomi-download-enqueue <chapterId>...");
        json ids = json::array();
        for (const auto& a : args) ids.push_back(std::stoi(a));
        graph("mutation($ids:[Int!]!){enqueueChapterDownloads(input:{ids:$ids}){downloadStatus{state queue{chapter{id}}}}}", {{"ids", ids}});
        return {{"ok", true}, {"queued", ids.size()}};
    }
    if (action == "source-list") {
        json d = graph("query{sources{nodes{id name lang isNsfw iconUrl}}}");
        json items = json::array();
        if (d.contains("sources") && d["sources"].contains("nodes")) {
            for (const auto& s : d["sources"]["nodes"]) {
                std::string icon = s.value("iconUrl", "");
                std::string lang = s.value("lang", "all");
                for (char& ch : lang) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
                items.push_back({
                    {"id", s["id"].is_string() ? s["id"].get<std::string>() : s["id"].dump()},
                    {"title", s.value("name", "Source")},
                    {"channel", lang},
                    {"thumbnail", icon.empty() ? "" : local_suwa_url(icon)},
                    {"universe", "manga"},
                    {"badge", "SOURCE"},
                    {"isSource", true},
                    {"isNsfw", s.value("isNsfw", false)}
                });
            }
        }
        return {{"items", items}};
    }
    if (action == "source-search") {
        std::string q = args.empty() ? "" : trim(args[0]);
        if (q.empty()) return {{"items", json::array()}};
        json sd = graph("query{sources{nodes{id name lang isNsfw}}}");
        std::vector<std::string> sids;
        if (sd.contains("sources") && sd["sources"].contains("nodes")) {
            for (const auto& s : sd["sources"]["nodes"]) {
                std::string sid = s["id"].is_string() ? s["id"].get<std::string>() : s["id"].dump();
                if (sid != "0" && !s.value("isNsfw", false)) {
                    sids.push_back(sid);
                    if (sids.size() >= 5) break;
                }
            }
        }
        std::vector<std::future<json>> futs;
        for (const auto& sid : sids) {
            futs.push_back(std::async(std::launch::async, [&, sid]() -> json {
                try {
                    json res = gql_request(gql_u,
                        "mutation($s:LongString!,$q:String!){fetchSourceManga(input:{source:$s,type:SEARCH,query:$q,page:1}){"
                        "mangas{id title author genre source{name lang} thumbnailUrl status}}}",
                        {{"s", sid}, {"q", q}}, 12, 2);
                    return res.value("fetchSourceManga", json::object()).value("mangas", json::array());
                } catch (...) { return json::array(); }
            }));
        }
        std::map<std::string, json> dedup;
        for (auto& f : futs) {
            for (const auto& m : f.get()) {
                if (m.is_object() && m.contains("id")) {
                    std::string id = m["id"].is_string() ? m["id"].get<std::string>() : m["id"].dump();
                    dedup[id] = m;
                }
            }
        }
        json items = json::array();
        for (const auto& [_, m] : dedup) items.push_back(make_book_card(m));
        return {{"items", items}};
    }
    if (action == "library") {
        std::vector<json> raw;
        try {
            while (true) {
                json d = graph(
                    "query($offset:Int!){mangas(first:100,offset:$offset,filter:{inLibrary:{equalTo:true}}){"
                    "nodes{id title author genre status source{name lang} thumbnailUrl unreadCount downloadCount chapters{totalCount}}}}",
                    {{"offset", static_cast<int>(raw.size())}});
                json page = d.value("mangas", json::object()).value("nodes", json::array());
                if (!raw.empty() && !page.empty() && raw.back()["id"] == page.back()["id"]) break;
                for (const auto& m : page) raw.push_back(m);
                if (page.size() < 100) break;
            }
        } catch (const HttpError& he) {
            if (he.network_error) throw;
            json cats = rows(rest("/category"));
            if (cats.empty()) cats = json::array({{{"id", 0}}});
            for (const auto& c : cats) {
                for (const auto& m : rows(rest("/category/" + std::to_string(c.value("id", 0)))))
                    raw.push_back(m);
            }
        }
        std::map<std::string, json> uniq;
        for (const auto& m : raw) {
            if (m.is_object() && m.contains("id")) {
                std::string id = m["id"].is_string() ? m["id"].get<std::string>() : m["id"].dump();
                uniq[id] = m;
            }
        }
        json items = json::array();
        for (const auto& [_, m] : uniq) items.push_back(make_book_card(m));
        return {{"items", items}};
    }

    if (args.empty()) throw std::runtime_error("Unknown or incomplete Suwayomi action: " + action);
    int ident = std::stoi(args[0]);

    if (action == "manga-details") {
        json d = graph(
            "query($id:Int!){manga(id:$id){id title author artist description status genre thumbnailUrl inLibrary "
            "source{id name lang} unreadCount downloadCount chapters{totalCount}}}",
            {{"id", ident}});
        json m = d.value("manga", json::object());
        if (m.contains("thumbnailUrl") && m["thumbnailUrl"].is_string() && !m["thumbnailUrl"].get<std::string>().empty())
            m["thumbnailUrl"] = local_suwa_url(m["thumbnailUrl"].get<std::string>());
        return {{"manga", m}};
    }
    if (action == "manga-add") {
        graph("mutation($id:Int!){updateManga(input:{id:$id,patch:{inLibrary:true}}){manga{id inLibrary}}}", {{"id", ident}});
        return {{"ok", true}};
    }
    if (action == "chapters-fetch") {
        json d = graph(std::string("mutation($id:Int!){fetchChapters(input:{mangaId:$id}){chapters{") + CH_FIELDS + "}}}", {{"id", ident}});
        json chs = d.value("fetchChapters", json::object()).value("chapters", json::array());
        return {{"ok", true}, {"count", chs.size()}};
    }
    if (action == "chapters-mark-below") {
        if (args.size() < 2) throw std::runtime_error("Usage: suwayomi-chapters-mark-below <mangaId> <chapterIndex>");
        double cutoff = std::stod(args[1]);
        json d = graph("query($id:Int!){manga(id:$id){chapters{nodes{id sourceOrder isRead}}}}", {{"id", ident}});
        json ids = json::array();
        if (d.contains("manga") && d["manga"].contains("chapters") && d["manga"]["chapters"].contains("nodes")) {
            for (const auto& ch : d["manga"]["chapters"]["nodes"]) {
                if (ch.value("sourceOrder", 0.0) <= cutoff && !ch.value("isRead", false))
                    ids.push_back(ch.value("id", 0));
            }
        }
        if (!ids.empty())
            graph("mutation($ids:[Int!]!){updateChapters(input:{ids:$ids,patch:{isRead:true}}){chapters{id}}}", {{"ids", ids}});
        return {{"ok", true}, {"updated", ids.size()}};
    }
    if (action == "chapter-action") {
        if (args.size() < 2) throw std::runtime_error("Usage: suwayomi-chapter-action <chapterId> <read|unread|bookmark|unbookmark|reset>");
        std::string op = to_lower(args[1]);
        json patch;
        if (op == "read") patch = {{"isRead", true}};
        else if (op == "unread") patch = {{"isRead", false}};
        else if (op == "bookmark") patch = {{"isBookmarked", true}};
        else if (op == "unbookmark") patch = {{"isBookmarked", false}};
        else if (op == "reset") patch = {{"isRead", false}, {"lastPageRead", 0}};
        else throw std::runtime_error("Unknown chapter action: " + op);
        graph("mutation($input:UpdateChapterInput!){updateChapter(input:$input){chapter{id}}}",
              {{"input", {{"id", ident}, {"patch", patch}}}});
        return {{"ok", true}};
    }
    if (action == "chapters") {
        json raw = json::array();
        try {
            json d = graph(std::string("query($id:Int!){manga(id:$id){chapters{nodes{") + CH_FIELDS + "}}}}", {{"id", ident}});
            raw = d.value("manga", json::object()).value("chapters", json::object()).value("nodes", json::array());
            if (raw.empty()) {
                json fd = graph(std::string("mutation($id:Int!){fetchChapters(input:{mangaId:$id}){chapters{") + CH_FIELDS + "}}}", {{"id", ident}});
                raw = fd.value("fetchChapters", json::object()).value("chapters", json::array());
            }
        } catch (const HttpError& he) {
            if (he.network_error) throw;
            raw = rows(rest("/manga/" + std::to_string(ident) + "/chapters"));
        }
        std::vector<json> result;
        json mapping = json::object();
        int i = 0;
        for (const auto& ch : raw) {
            int idx = ch.contains("index") ? ch.value("index", i + 1) : ch.value("sourceOrder", i + 1);
            std::string cid = (ch.contains("id") && !ch["id"].is_null())
                ? (ch["id"].is_string() ? ch["id"].get<std::string>() : std::to_string(ch["id"].get<long long>()))
                : std::to_string(-(static_cast<long long>(ident) * 1000000 + idx));
            mapping[cid] = json::array({ident, idx});
            result.push_back({
                {"id", cid},
                {"index", idx},
                {"title", !ch.value("name", "").empty() ? ch.value("name", "") : ("Chapter " + std::to_string(idx))},
                {"read", ch.contains("isRead") ? ch.value("isRead", false) : ch.value("read", false)},
                {"bookmarked", ch.contains("isBookmarked") ? ch.value("isBookmarked", false) : ch.value("bookmarked", false)},
                {"isDownloaded", ch.contains("isDownloaded") ? ch.value("isDownloaded", false) : ch.value("downloaded", false)},
                {"order", ch.contains("chapterNumber") && ch["chapterNumber"].is_number() ? ch["chapterNumber"].get<double>() : double(idx)},
                {"last", ch.value("lastPageRead", 0)}
            });
            ++i;
        }
        state_update("chapters", [&](json old) {
            if (!old.is_object()) old = json::object();
            for (auto it = mapping.begin(); it != mapping.end(); ++it) old[it.key()] = it.value();
            return old;
        }, json::object());
        std::sort(result.begin(), result.end(), [](const json& a, const json& b) {
            return a.value("order", 0.0) < b.value("order", 0.0);
        });
        return {{"items", result}};
    }
    if (action == "pages" || action == "mark-read" || action == "progress") {
        bool mark = (action == "mark-read");
        int page = (args.size() > 1) ? std::max(0, std::stoi(args[1])) : 0;
        try {
            if (ident < 0) throw std::runtime_error("REST chapter");
            if (action == "pages") {
                json res = graph("mutation($id:Int!){fetchChapterPages(input:{chapterId:$id}){pages}}", {{"id", ident}});
                json pages = json::array();
                for (const auto& p : res.value("fetchChapterPages", json::object()).value("pages", json::array()))
                    if (p.is_string()) pages.push_back(local_suwa_url(p.get<std::string>()));
                return {{"pages", pages}};
            }
            json patch = {{"lastPageRead", page}};
            if (mark) patch["isRead"] = true;
            graph("mutation($input:UpdateChapterInput!){updateChapter(input:$input){chapter{id}}}",
                  {{"input", {{"id", ident}, {"patch", patch}}}});
            return {{"ok", true}};
        } catch (const HttpError& he) {
            if (he.network_error) throw;
            json map = state_load("chapters", json::object());
            std::string sid = std::to_string(ident);
            if (!map.is_object() || !map.contains(sid) || !map[sid].is_array() || map[sid].size() < 2) throw;
            std::string path = "/manga/" + std::to_string(map[sid][0].get<int>()) + "/chapter/" + std::to_string(map[sid][1].get<int>());
            if (action == "pages") {
                int cnt = rest(path).value("pageCount", 0);
                json pages = json::array();
                for (int i = 0; i < cnt; ++i) pages.push_back(api + path + "/page/" + std::to_string(i));
                return {{"pages", pages}};
            }
            json patch = {{"lastPageRead", page}};
            if (mark) patch["read"] = true;
            rest(path, patch, "PATCH");
            return {{"ok", true}};
        }
    }
    throw std::runtime_error("Unknown reader action: " + action);
}

// ============================================================================
// Direct POSIX UNIX Socket MPV IPC + Persistent --mpv-daemon
// ============================================================================
class MpvClient {
    int fd_ = -1;
    std::string rbuf_;
    int next_id_ = 1;

public:
    ~MpvClient() { close_sock(); }

    void close_sock() {
        if (fd_ >= 0) { ::close(fd_); fd_ = -1; }
        rbuf_.clear();
    }

    bool ensure_connected() {
        if (fd_ >= 0) return true;
        int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
        if (fd < 0) return false;
        struct sockaddr_un addr {};
        addr.sun_family = AF_UNIX;
        if (cfg().sock.size() >= sizeof(addr.sun_path)) { ::close(fd); return false; }
        std::strncpy(addr.sun_path, cfg().sock.c_str(), sizeof(addr.sun_path) - 1);
        if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) != 0) {
            ::close(fd);
            return false;
        }
        ::fcntl(fd, F_SETFL, O_NONBLOCK);
        fd_ = fd;
        return true;
    }

    std::optional<json> command(const json& cmd_arr, int timeout_ms = 250) {
        if (!ensure_connected()) return std::nullopt;
        int rid = next_id_++;
        std::string msg = json({{"command", cmd_arr}, {"request_id", rid}}).dump() + "\n";

        size_t off = 0;
        while (off < msg.size()) {
            ssize_t n = ::send(fd_, msg.data() + off, msg.size() - off, MSG_NOSIGNAL);
            if (n < 0) {
                if (errno == EAGAIN || errno == EWOULDBLOCK) {
                    struct pollfd p {fd_, POLLOUT, 0};
                    if (::poll(&p, 1, timeout_ms) <= 0) { close_sock(); return std::nullopt; }
                    continue;
                }
                close_sock();
                return std::nullopt;
            }
            off += static_cast<size_t>(n);
        }

        auto deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(timeout_ms);
        char tmp[4096];
        while (true) {
            size_t nl = rbuf_.find('\n');
            while (nl != std::string::npos) {
                std::string line = rbuf_.substr(0, nl);
                rbuf_.erase(0, nl + 1);
                auto j = json::parse(line, nullptr, false);
                if (j.is_object() && j.value("request_id", -1) == rid) {
                    return j.contains("data") ? j["data"] : json(nullptr);
                }
                nl = rbuf_.find('\n');
            }
            auto rem = std::chrono::duration_cast<std::chrono::milliseconds>(
                deadline - std::chrono::steady_clock::now()).count();
            if (rem <= 0) { close_sock(); return std::nullopt; }
            struct pollfd p {fd_, POLLIN, 0};
            int pr = ::poll(&p, 1, static_cast<int>(rem));
            if (pr <= 0) { close_sock(); return std::nullopt; }
            ssize_t n = ::recv(fd_, tmp, sizeof(tmp), 0);
            if (n <= 0) { close_sock(); return std::nullopt; }
            rbuf_.append(tmp, static_cast<size_t>(n));
        }
    }

    json status() {
        if (!ensure_connected()) return {{"running", false}};
        auto prop = [&](const char* key, const json& def) -> json {
            auto r = command(json::array({"get_property", key}), 200);
            if (!r.has_value() || r->is_null()) return def;
            return *r;
        };
        auto p_pos = command(json::array({"get_property", "time-pos"}), 200);
        if (!p_pos.has_value() && fd_ < 0) return {{"running", false}};
        double pos = (p_pos.has_value() && p_pos->is_number()) ? p_pos->get<double>() : 0.0;
        double dur = prop("duration", 0.0).get<double>();
        json vid = prop("vid", false);
        bool has_vid = vid.is_boolean() ? vid.get<bool>() : (vid.is_number() ? vid.get<int>() > 0 : false);
        return {
            {"running", true},
            {"paused", prop("pause", false)},
            {"pos", pos},
            {"dur", dur},
            {"posStr", fmt_clock(pos)},
            {"durStr", fmt_clock(dur)},
            {"volume", prop("volume", 100.0)},
            {"speed", prop("speed", 1.0)},
            {"hasVideo", has_vid},
            {"title", prop("media-title", "")}
        };
    }

    json exec_action(const std::string& action, double val) {
        json arr;
        if (action == "quit") arr = json::array({"quit"});
        else if (action == "toggle-pause") arr = json::array({"cycle", "pause"});
        else if (action == "seek") arr = json::array({"seek", val, "relative"});
        else if (action == "seek-abs") arr = json::array({"seek", val, "absolute"});
        else if (action == "speed") arr = json::array({"set_property", "speed", val});
        else if (action == "volume") arr = json::array({"set_property", "volume", std::clamp(val, 0.0, 130.0)});
        else if (action == "mute") arr = json::array({"cycle", "mute"});
        else return {{"error", "Unknown mpv-cmd: " + action}};
        command(arr, 250);
        if (action == "quit") {
            close_sock();
            return {{"status", {{"running", false}}}};
        }
        return {{"status", status()}};
    }
};

// ============================================================================
// yt-dlp / YouTube / Mix / Media
// ============================================================================
std::string cookie_spec() {
    json b = state_load("browser", "default");
    std::string br = b.is_string() ? to_lower(trim(b.get<std::string>())) : "default";
    if (br.empty() || br == "default") return "";
    if (br == "zen") {
        std::error_code ec;
        for (const auto& root : {cfg().home / ".zen", cfg().home / ".config/zen"})
            if (fs::is_directory(root, ec)) return "firefox:" + root.string();
        return "firefox";
    }
    return br;
}

std::string run_yt_dlp(const std::vector<std::string>& extra, int timeout_ms = 30000, bool use_cookies = true, int keep_fd = -1) {
    std::string spec = use_cookies ? cookie_spec() : "";
    std::vector<std::string> attempts = spec.empty() ? std::vector<std::string>{""} : std::vector<std::string>{spec, ""};
    std::string last_err = "yt-dlp failed";
    for (const auto& ck : attempts) {
        std::vector<std::string> args = {
            "yt-dlp", "--ignore-config", "--no-warnings", "--socket-timeout", "8", "--retries", "1"
        };
        if (!ck.empty()) { args.push_back("--cookies-from-browser"); args.push_back(ck); }
        args.insert(args.end(), extra.begin(), extra.end());
        auto r = run_cmd(args, timeout_ms, keep_fd);
        std::string out = trim(r.out);
        if (r.exit_code == 0 || !out.empty()) return out;
        std::string err = trim(r.err);
        if (err.find("[DRM]") != std::string::npos || err.find("DRM protection") != std::string::npos)
            throw std::runtime_error("Источник защищён DRM (открой через Web или добавь локальный файл в ~/Videos/Denpa)");
        if (err.size() > 260) err = err.substr(err.size() - 260);
        if (!err.empty()) last_err = err;
    }
    throw std::runtime_error(last_err);
}

json parse_yt_lines(const std::string& raw, const std::string& badge_override, bool is_http_target) {
    json items = json::array();
    std::istringstream ss(raw);
    std::string line;
    while (std::getline(ss, line)) {
        if (line.empty()) continue;
        auto m = json::parse(line, nullptr, false);
        if (!m.is_object() || !m.contains("id") || !m["id"].is_string()) continue;
        std::string ident = m["id"].get<std::string>();
        std::string base = "https://i.ytimg.com/vi/" + ident;
        std::string ch = m.value("channel", "");
        if (ch.empty()) ch = m.value("uploader", "");
        if (ch.empty()) ch = "YouTube";
        std::string dur;
        if (m.contains("duration") && m["duration"].is_number() && m["duration"].get<double>() > 0)
            dur = fmt_clock(m["duration"].get<double>());
        else if (m.value("is_live", false)) dur = "LIVE";

        std::string badge = badge_override;
        if (badge.empty()) {
            if (m.value("height", 0) == 1080 && m.value("fps", 0.0) >= 60.0) badge = "1080P60";
            else badge = is_http_target ? "SUBS" : "RAW!";
        }
        items.push_back(make_card("youtube", ident, m.value("title", "—"),
            "https://www.youtube.com/watch?v=" + ident, {
                {"channel", ch},
                {"thumbnail", base + "/hqdefault.jpg"},
                {"thumbAlt", base + "/mq2.jpg"},
                {"duration", dur},
                {"published", m.value("upload_date", "")},
                {"badge", badge}
            }));
    }
    return items;
}

json cmd_youtube(const std::string& target, int count = 25) {
    std::string raw = run_yt_dlp({"--flat-playlist", "--playlist-end", std::to_string(count), "-j", "--", target});
    return parse_yt_lines(raw, "", starts_with(target, "http"));
}

json cmd_recommendations(bool refresh = false) {
    if (!refresh) {
        if (auto c = cache_get("yt_recs", 150)) return *c;
    }
    std::string spec = cookie_spec();
    if (!spec.empty()) {
        for (const char* feed_url : {"https://www.youtube.com/feed/recommended", "https://www.youtube.com/feed/subscriptions"}) {
            try {
                std::string raw = run_yt_dlp({"--flat-playlist", "--playlist-end", "24", "-j", "--", feed_url}, 30000, true);
                json items = parse_yt_lines(raw, std::string(feed_url).find("recommended") != std::string::npos ? "FOR YOU" : "SUBS", true);
                if (!items.empty()) { cache_put("yt_recs", items); return items; }
            } catch (...) {}
        }
    }
    std::string seed;
    json hist = state_load("history", json::array());
    if (hist.is_array()) {
        for (const auto& v : hist) {
            if (v.is_object() && v.value("universe", "") == "youtube" && !v.value("channel", "").empty()) {
                seed = v.value("channel", "");
                break;
            }
        }
    }
    if (seed.empty()) {
        json subs = state_load("subs", json::array());
        if (subs.is_array() && !subs.empty() && subs[0].is_object())
            seed = subs[0].value("title", "");
    }
    std::string pfx = refresh ? "ytsearchdate24:" : "ytsearch24:";
    json items = cmd_youtube(pfx + (seed.empty() ? "creative technology music animation" : seed), 25);
    if (!items.empty()) cache_put("yt_recs", items);
    return items;
}

json cmd_mix(const std::string& query = "") {
    if (query.empty()) {
        if (auto c = cache_get("denpa_mix", 150)) return *c;
    }
    auto f_yt = std::async(std::launch::async, [&]() -> std::pair<json, std::string> {
        try { return {query.empty() ? cmd_recommendations(false) : cmd_youtube("ytsearch20:" + query, 20), ""}; }
        catch (const std::exception& e) { return {json::array(), std::string("YouTube • ") + std::string(e.what()).substr(0, 80)}; }
    });
    auto f_ani = std::async(std::launch::async, [&]() -> std::pair<json, std::string> {
        try { return {cmd_anime(query), ""}; }
        catch (const std::exception& e) { return {json::array(), std::string("AniList • ") + std::string(e.what()).substr(0, 80)}; }
    });
    auto f_suwa = std::async(std::launch::async, [&]() -> std::pair<json, std::string> {
        try {
            json lib = cmd_suwayomi("library", {});
            json out = json::array();
            std::string ql = to_lower(query);
            for (const auto& m : lib.value("items", json::array())) {
                bool unread_or_empty = (m.value("unread", 0) > 0) || (m.value("total", 0) == 0);
                if (unread_or_empty && (ql.empty() || to_lower(m.value("title", "")).find(ql) != std::string::npos))
                    out.push_back(m);
            }
            return {out, ""};
        } catch (const std::exception& e) { return {json::array(), std::string("Suwayomi • ") + std::string(e.what()).substr(0, 80)}; }
    });

    auto [g0, e0] = f_yt.get();
    auto [g1, e1] = f_ani.get();
    auto [g2, e2] = f_suwa.get();
    json warnings = json::array();
    if (!e0.empty()) warnings.push_back(e0);
    if (!e1.empty()) warnings.push_back(e1);
    if (!e2.empty()) warnings.push_back(e2);

    size_t mx = std::max({g0.size(), g1.size(), g2.size()});
    json items = json::array();
    for (size_t i = 0; i < mx; ++i) {
        if (i < g0.size()) items.push_back(g0[i]);
        if (i < g1.size()) items.push_back(g1[i]);
        if (i < g2.size()) items.push_back(g2[i]);
    }
    json res = {{"items", items}, {"warnings", warnings}};
    if (query.empty() && !items.empty()) cache_put("denpa_mix", res);
    return res;
}

int make_secret_memfd(const std::string& content) {
    char tmpl[] = "/tmp/denpa_sec_XXXXXX";
    int fd = ::mkstemp(tmpl);
    if (fd < 0) return -1;
    ::unlink(tmpl);
    ::fchmod(fd, 0600);
    size_t off = 0;
    while (off < content.size()) {
        ssize_t n = ::write(fd, content.data() + off, content.size() - off);
        if (n <= 0) break;
        off += static_cast<size_t>(n);
    }
    ::lseek(fd, 0, SEEK_SET);
    return fd;
}

json cmd_media(const std::string& command, const std::vector<std::string>& args) {
    if (args.empty()) throw std::runtime_error("Missing media URL");
    std::string url = args[0];
    std::string qual_arg = (command == "play" ? (args.size() > 2 ? args[2] : "") : (args.size() > 1 ? args[1] : ""));
    int height = (qual_arg == "720p") ? 720 : (qual_arg == "best" ? 4320 : 1080);

    std::string clean_url;
    if (!url.empty() && url.front() == '/') {
        std::error_code ec;
        fs::path p = fs::weakly_canonical(url, ec);
        fs::path mroot = fs::weakly_canonical(cfg().media, ec);
        std::string ps = p.string(), ms = mroot.string();
        if (!starts_with(ps, ms + "/") || !fs::is_regular_file(p, ec))
            throw std::runtime_error("Unsupported local file");
        clean_url = ps;
    } else {
        clean_url = strip_api_key(url);
        require_web_url(clean_url);
    }

    auto [jf_u, jf_k] = jellyfin_cfg();
    bool is_jf = is_jellyfin_url(clean_url);

    if (command == "stream-url") {
        if (!clean_url.empty() && clean_url.front() == '/') {
            std::string uri = "file://";
            for (char c : clean_url) uri += (c == '/') ? "/" : url_encode(std::string_view(&c, 1));
            return {{"streamUrl", uri}};
        }
        if (is_jf && !jf_u.empty() && starts_with(clean_url, jf_u + "/Videos/")) {
            if (!jf_k.empty()) {
                char sep = (clean_url.find('?') != std::string::npos) ? '&' : '?';
                return {{"streamUrl", clean_url + sep + "api_key=" + url_encode(jf_k)}};
            }
            return {{"streamUrl", clean_url}};
        }
        std::string lpath = to_lower(clean_url.substr(0, clean_url.find('?')));
        if (ends_with(lpath, ".mp4") || ends_with(lpath, ".webm") || ends_with(lpath, ".m3u8"))
            return {{"streamUrl", clean_url}};

        std::string last_err = "No playable stream format found";
        std::vector<std::string> sels = {
            "best[height<=" + std::to_string(height) + "][ext=mp4]/best[ext=mp4]/best[height<=" + std::to_string(height) + "]/b/best",
            "best[ext=mp4]/best/b*",
            "bestaudio/best"
        };
        for (const auto& sel : sels) {
            try {
                std::string out = run_yt_dlp({"--no-playlist", "-f", sel, "-g", "--", clean_url});
                std::istringstream ss(out);
                std::string line;
                while (std::getline(ss, line)) {
                    line = trim(line);
                    if (!line.empty()) return {{"streamUrl", require_web_url(line)}};
                }
            } catch (const std::exception& e) { last_err = e.what(); }
        }
        throw std::runtime_error(last_err);
    }

    std::string fmt = "bestvideo[height<=" + std::to_string(height) + "]+bestaudio/best[height<=" + std::to_string(height) + "]";
    if (command == "download") {
        std::error_code ec;
        fs::create_directories(cfg().media, ec);
        std::vector<std::string> yargs = {
            "--no-playlist",
            "-f", "bv[ext=mp4][height<=?" + std::to_string(height) + "]+ba[ext=m4a]/b[ext=mp4][height<=?" + std::to_string(height) + "]",
            "--merge-output-format", "mp4",
            "--print", "after_move:filepath",
            "-o", (cfg().media / "%(title).150B [%(id)s].%(ext)s").string()
        };
        int sec_fd = -1;
        if (is_jf && !jf_k.empty()) {
            std::string sk;
            for (char c : jf_k) if (c != '\r' && c != '\n' && c != '"') sk.push_back(c);
            sec_fd = make_secret_memfd("--add-header \"X-Emby-Token: " + sk + "\"\n");
            if (sec_fd >= 0) {
                yargs.push_back("--config-locations");
                yargs.push_back("/proc/self/fd/" + std::to_string(sec_fd));
            }
        }
        yargs.push_back("--");
        yargs.push_back(clean_url);
        std::string path;
        try {
            path = run_yt_dlp(yargs, 7200000, true, sec_fd);
        } catch (...) {
            if (sec_fd >= 0) ::close(sec_fd);
            throw;
        }
        if (sec_fd >= 0) ::close(sec_fd);
        return {{"filename", path}};
    }

    // play (mpv)
    if (!which_exists("mpv")) throw std::runtime_error("mpv not installed");
    std::string mode = args.size() > 1 ? args[1] : "normal";
    std::string title = args.size() > 3 ? args[3] : "";
    std::string track = args.size() > 4 ? args[4] : "";

    std::vector<std::string> opts = {
        "mpv",
        "--input-ipc-server=" + cfg().sock,
        "--force-media-title=" + title,
        "--ytdl-format=" + fmt
    };
    std::string spec = cookie_spec();
    if (!spec.empty()) opts.push_back("--ytdl-raw-options=cookies-from-browser=" + spec);
    if (mode == "pip") { opts.push_back("--ontop"); opts.push_back("--no-border"); opts.push_back("--geometry=32%+20+20"); }
    if (mode == "audio") { opts.push_back("--no-video"); opts.push_back("--ytdl-format=bestaudio/best"); }
    if (mode == "anime4k") {
        std::string shaders = env_str("ANIME4K_SHADERS");
        if (shaders.empty()) throw std::runtime_error("Set ANIME4K_SHADERS to installed .glsl paths");
        std::error_code ec;
        size_t p = 0;
        while (p <= shaders.size()) {
            size_t col = shaders.find(':', p);
            std::string sp = (col == std::string::npos) ? shaders.substr(p) : shaders.substr(p, col - p);
            if (!fs::is_regular_file(sp, ec)) throw std::runtime_error("Set ANIME4K_SHADERS to installed .glsl paths");
            if (col == std::string::npos) break;
            p = col + 1;
        }
        opts.push_back("--vo=gpu-next");
        opts.push_back("--glsl-shaders=" + shaders);
    }
    if (track == "sub") { opts.push_back("--alang=jpn,ja"); opts.push_back("--slang=rus,eng"); }
    else if (track == "dub") { opts.push_back("--alang=rus,eng"); opts.push_back("--sid=no"); }

    {
        MpvClient mc;
        if (mc.status().value("running", false)) {
            mc.exec_action("quit", 0);
            std::error_code ec;
            for (int i = 0; i < 40; ++i) {
                if (!fs::exists(cfg().sock, ec)) break;
                ::usleep(25000);
            }
        }
    }

    int sec_fd = -1;
    if (is_jf && !jf_k.empty()) {
        std::string sk;
        for (char c : jf_k) if (c != '\r' && c != '\n' && c != ',') sk.push_back(c);
        sec_fd = make_secret_memfd("http-header-fields=X-Emby-Token: " + sk + "\n");
        if (sec_fd >= 0) opts.push_back("--include=/proc/self/fd/" + std::to_string(sec_fd));
    }
    opts.push_back("--");
    opts.push_back(clean_url);
    spawn_detached(opts, sec_fd);
    if (sec_fd >= 0) ::close(sec_fd);
    return {{"ok", true}};
}

// ============================================================================
// Dispatcher
// ============================================================================
json dispatch(const std::string& command, const std::vector<std::string>& args) {
    std::string arg = args.empty() ? "" : args[0];

    if (starts_with(command, "suwayomi-")) {
        try {
            return cmd_suwayomi(command.substr(9), args);
        } catch (const HttpError& he) {
            if (!he.network_error && he.http_code > 0)
                throw std::runtime_error("Suwayomi HTTP " + std::to_string(he.http_code));
            return {{"offline", true}, {"items", json::array()}};
        }
    }
    if (command == "anime-feed") return {{"items", cmd_anime()}};
    if (command == "anime-search") return {{"items", cmd_anime(arg)}};
    if (command == "anime-schedule") {
        int d = 0;
        if (!arg.empty()) d = std::stoi(arg);
        else {
            std::time_t now = std::time(nullptr);
            struct tm t {};
            ::localtime_r(&now, &t);
            d = (t.tm_wday + 6) % 7;
        }
        return {{"items", cmd_anime("", d)}};
    }
    if (command == "anime-progress") {
        if (args.size() < 2) throw std::runtime_error("Usage: anime-progress <id> <val>");
        double val = std::stod(args[1]);
        state_update("progress", [&](json old) {
            if (!old.is_object()) old = json::object();
            old[arg] = val;
            return old;
        }, json::object());
        return {{"ok", true}};
    }
    if (command == "denpa-mix") return cmd_mix(arg);
    if (command == "download" || command == "play" || command == "stream-url") return cmd_media(command, args);
    if (command == "mpv-status") {
        MpvClient mc;
        return mc.status();
    }
    if (command == "mpv-cmd") {
        MpvClient mc;
        double val = (args.size() > 1 && !args[1].empty()) ? std::stod(args[1]) : 0.0;
        return mc.exec_action(arg, val);
    }
    if (command == "recs") {
        json b = state_load("browser", "default");
        std::string br = b.is_string() ? b.get<std::string>() : "default";
        bool refresh = std::find(args.begin(), args.end(), "--refresh") != args.end();
        json items = cmd_recommendations(refresh);
        bool pers = false;
        if (br != "default") {
            for (const auto& v : items) {
                std::string bg = v.value("badge", "");
                if (bg == "FOR YOU" || bg == "SUBS") { pers = true; break; }
            }
        }
        return {{"items", items}, {"browser", br}, {"personalized", pers}};
    }
    if (command == "search" || command == "channel") {
        int cnt = std::min(50, args.size() > 1 ? std::stoi(args[1]) : 25);
        std::string target = (command == "search") ? ("ytsearch" + std::to_string(cnt) + ":" + arg) : require_web_url(arg);
        return {{"items", cmd_youtube(target, cnt)}};
    }
    if (command == "local") {
        std::vector<std::pair<std::time_t, fs::path>> files;
        std::error_code ec;
        if (fs::is_directory(cfg().media, ec)) {
            for (const auto& e : fs::directory_iterator(cfg().media, ec)) {
                if (!e.is_regular_file(ec)) continue;
                std::string ext = to_lower(e.path().extension().string());
                if (ext != ".mp4" && ext != ".webm" && ext != ".mkv") continue;
                struct stat st {};
                std::time_t mt = (::stat(e.path().c_str(), &st) == 0) ? st.st_mtime : 0;
                files.emplace_back(mt, e.path());
            }
        }
        std::sort(files.begin(), files.end(), [](const auto& a, const auto& b) { return a.first > b.first; });
        json items = json::array();
        for (const auto& [_, p] : files) {
            std::string stem = p.stem().string();
            items.push_back(make_card("youtube", stem, stem, p.string(), {
                {"channel", "Local"}, {"badge", "LOCAL"}, {"isLocal", true}
            }));
        }
        return {{"items", items}};
    }
    if (command == "add-sub") {
        std::string u = (arg.find("://") != std::string::npos) ? arg : ("https://www.youtube.com/@" + (starts_with(arg, "@") ? arg.substr(1) : arg));
        require_web_url(u);
        std::string h = extract_host(u);
        if (h != "www.youtube.com" && h != "youtube.com" && h != "m.youtube.com")
            throw std::runtime_error("Enter YouTube channel or @handle");
        u = rstrip_char(u, '/');
        for (const char* sfx : {"/videos", "/shorts", "/streams"}) {
            if (ends_with(u, sfx)) { u.erase(u.size() - std::strlen(sfx)); break; }
        }
        u += "/videos";
        auto first = json::parse(run_yt_dlp({"--flat-playlist", "--playlist-end", "1", "-J", "--", u}), nullptr, false);
        if (!first.is_object()) throw std::runtime_error("Channel lookup failed");
        std::string title = first.value("channel", "");
        if (title.empty()) title = first.value("title", "");
        if (title.empty()) title = arg;
        json sub = {{"id", first.value("channel_id", u)}, {"url", u}, {"title", title}, {"name", title}};
        json subs = state_update("subs", [&](json old) {
            json out = json::array({sub});
            if (old.is_array()) {
                std::string sub_id = sub.value("id", "");
                for (const auto& s : old) {
                    if (s.is_object() && s.value("id", "") != sub_id) out.push_back(s);
                }
            }
            return out;
        });
        return {{"subs", subs}};
    }
    if (command == "remove-sub") {
        json subs = state_update("subs", [&](json old) {
            json out = json::array();
            if (old.is_array()) {
                for (const auto& s : old)
                    if (s.is_object() && s.value("id", "") != arg) out.push_back(s);
            }
            return out;
        });
        return {{"subs", subs}};
    }
    if (command == "subs") {
        return {{"subs", state_load("subs", json::array())}, {"browser", state_load("browser", "default")}};
    }
    if (command == "feed") {
        json subs = state_load("subs", json::array());
        if (subs.empty() && !cookie_spec().empty()) {
            return {{"items", cmd_youtube("https://www.youtube.com/feed/subscriptions", 24)}, {"subs", subs}, {"personalized", true}};
        }
        std::vector<std::future<json>> futs;
        for (const auto& s : subs) {
            if (!s.is_object() || !s.contains("url")) continue;
            std::string u = s.value("url", "");
            futs.push_back(std::async(std::launch::async, [u]() -> json {
                try { return cmd_youtube(u, 5); } catch (...) { return json::array(); }
            }));
        }
        json items = json::array();
        for (auto& f : futs) {
            for (const auto& v : f.get()) items.push_back(v);
        }
        return {{"items", items}, {"subs", subs}};
    }
    if (command == "set-browser") {
        static const std::set<std::string> ok = {"default", "firefox", "zen", "brave", "chromium", "vivaldi"};
        if (!ok.count(arg)) throw std::runtime_error("Unsupported browser");
        state_update("browser", [&](json) { return json(arg); }, "default");
        return {{"ok", true}};
    }
    if (command == "add-history" || command == "add-history-stdin") {
        std::string raw = arg;
        if (command == "add-history-stdin" || raw.empty()) {
            if (!std::getline(std::cin, raw)) raw.clear();
        }
        auto j = json::parse(trim(raw), nullptr, false);
        if (!j.is_object()) throw std::runtime_error("Invalid history JSON");
        json video = sanitize_video_obj(j);
        std::string vurl = video.value("url", "");
        state_update("history", [&](json old) {
            json out = json::array({video});
            if (old.is_array()) {
                for (const auto& v : old) {
                    if (out.size() >= 150) break;
                    if (v.is_object() && v.value("url", "") != vurl) out.push_back(v);
                }
            }
            return out;
        });
        return {{"ok", true}};
    }
    if (command == "clear-history") {
        state_update("history", [&](json) { return json::array(); });
        return {{"ok", true}};
    }
    if (command == "history") {
        json out = json::array();
        for (const auto& v : state_load("history", json::array())) out.push_back(sanitize_video_obj(v));
        return {{"items", out}};
    }
    if (command == "save-keybinds" || command == "save-keybinds-stdin") {
        std::string raw = arg;
        if (command == "save-keybinds-stdin" || raw.empty()) {
            if (!std::getline(std::cin, raw)) raw.clear();
        }
        auto j = json::parse(trim(raw), nullptr, false);
        if (!j.is_object()) throw std::runtime_error("Invalid keybinds JSON");
        state_update("keys", [&](json) { return j; }, json::object());
        return {{"ok", true}};
    }
    if (command == "get-keybinds") {
        json k = state_load("keys", json::object());
        return {{"keybinds", (k.is_object() && !k.empty()) ? k : json(nullptr)}};
    }
    if (command == "save-state-stdin") {
        fs::path target = arg.empty() ? (cfg().config / "denpa-state.json") : fs::path(arg);
        std::string raw;
        if (!std::getline(std::cin, raw)) raw.clear();
        auto j = json::parse(trim(raw), nullptr, false);
        if (!j.is_object()) throw std::runtime_error("Invalid state JSON");
        FileLock lk(target.string() + ".lock");
        if (!atomic_write_string(target, j.dump(2), 0644))
            throw std::runtime_error("Failed to write state file");
        return {{"ok", true}};
    }
    if (command == "jellyfin-status") {
        auto [u, k] = jellyfin_cfg();
        if (u.empty() || k.empty()) return {{"configured", false}, {"online", false}, {"seriesCount", 0}};
        try {
            json info = jf_request("/System/Info");
            json ser = jf_request("/Items?IncludeItemTypes=Series&Recursive=true&Limit=1");
            return {
                {"configured", true}, {"online", true}, {"url", u},
                {"serverName", info.value("ServerName", "Jellyfin")},
                {"version", info.value("Version", "")},
                {"seriesCount", ser.value("TotalRecordCount", 0)}
            };
        } catch (const std::exception& e) {
            return {{"configured", true}, {"online", false}, {"url", u}, {"error", std::string(e.what()).substr(0, 200)}};
        }
    }
    throw std::runtime_error("Unknown command: " + command);
}

void run_mpv_daemon() {
    MpvClient mc;
    std::string line;
    while (std::getline(std::cin, line)) {
        std::string t = trim(line);
        if (t.empty()) continue;
        if (t == "quit" || t == "exit") break;
        if (t == "status") {
            std::cout << mc.status().dump() << '\n' << std::flush;
        } else if (starts_with(t, "cmd ")) {
            std::istringstream ss(t.substr(4));
            std::string act;
            double val = 0.0;
            ss >> act;
            if (ss >> val) {}
            std::cout << mc.exec_action(act, val).dump() << '\n' << std::flush;
        } else {
            std::cout << "{\"error\":\"unknown daemon command\"}\n" << std::flush;
        }
    }
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc >= 2 && std::string_view(argv[1]) == "--mpv-daemon") {
        run_mpv_daemon();
        return 0;
    }

    curl_global_init(CURL_GLOBAL_DEFAULT);
    std::error_code ec;
    fs::create_directories(cfg().state, ec);

    json response;
    try {
        if (argc < 2) throw std::runtime_error("Missing command");
        std::string cmd = argv[1];
        std::vector<std::string> args;
        for (int i = 2; i < argc; ++i) args.emplace_back(argv[i]);
        response = dispatch(cmd, args);
    } catch (const std::exception& e) {
        std::string msg = e.what();
        if (msg.size() > 300) msg.resize(300);
        response = {{"error", msg}, {"items", json::array()}};
    }

    std::cout << response.dump() << '\n';
    curl_global_cleanup();
    return 0;
}
