// DevX VaultLab native C++20 cryptographic & KeePassXC backend
// Compile: g++ -O3 -march=native -flto -std=c++20 -Wall -Wextra -s vault_helper.cpp -lcrypto -o vault_helper

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <chrono>
#include <cmath>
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
#include <openssl/evp.h>
#include <openssl/hmac.h>
#include <openssl/sha.h>
#include <poll.h>
#include <pwd.h>
#include <set>
#include <string>
#include <string_view>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;
using json = nlohmann::json;
using SteadyClock = std::chrono::steady_clock;

namespace {

// ---------------------------------------------------------------------------
// Secure memory erasure (RAII + explicit_bzero)
// ---------------------------------------------------------------------------
inline void wipe_str(std::string& s) {
    if (!s.empty()) ::explicit_bzero(s.data(), s.size());
    s.clear();
}

inline void wipe_bytes(std::vector<uint8_t>& v) {
    if (!v.empty()) ::explicit_bzero(v.data(), v.size());
    v.clear();
}

struct StrWiper {
    std::string& ref;
    explicit StrWiper(std::string& s) : ref(s) {}
    ~StrWiper() { wipe_str(ref); }
    StrWiper(const StrWiper&) = delete;
    StrWiper& operator=(const StrWiper&) = delete;
};

struct BytesWiper {
    std::vector<uint8_t>& ref;
    explicit BytesWiper(std::vector<uint8_t>& v) : ref(v) {}
    ~BytesWiper() { wipe_bytes(ref); }
    BytesWiper(const BytesWiper&) = delete;
    BytesWiper& operator=(const BytesWiper&) = delete;
};

// ---------------------------------------------------------------------------
// Basic string, env, path & runtime helpers
// ---------------------------------------------------------------------------
inline std::string_view trim_sv(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\r' || sv.front() == '\n'))
        sv.remove_prefix(1);
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\r' || sv.back() == '\n'))
        sv.remove_suffix(1);
    return sv;
}

inline std::string to_lower_ascii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) out.push_back(static_cast<char>(std::tolower(c)));
    return out;
}

inline bool icontains(std::string_view hay, std::string_view needle) {
    if (needle.empty()) return true;
    if (hay.size() < needle.size()) return false;
    for (size_t i = 0; i + needle.size() <= hay.size(); ++i) {
        size_t j = 0;
        for (; j < needle.size(); ++j) {
            if (std::tolower(static_cast<unsigned char>(hay[i + j])) !=
                std::tolower(static_cast<unsigned char>(needle[j]))) break;
        }
        if (j == needle.size()) return true;
    }
    return false;
}

inline std::string get_home() {
    if (const char* h = std::getenv("HOME"); h && *h) return std::string(h);
    if (struct passwd* pw = getpwuid(getuid()); pw && pw->pw_dir) return std::string(pw->pw_dir);
    return "/tmp";
}

inline std::string runtime_dir() {
    if (const char* xdg = std::getenv("XDG_RUNTIME_DIR"); xdg && *xdg) return std::string(xdg);
    return "/run/user/" + std::to_string(getuid());
}

inline std::string clip_pid_path() {
    return runtime_dir() + "/devx-vault-clip.pid";
}

inline bool which_exists(std::string_view cmd) {
    if (cmd.empty()) return false;
    if (cmd.find('/') != std::string_view::npos) {
        return ::access(std::string(cmd).c_str(), X_OK) == 0;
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
        cand.append(dir.empty() ? "." : dir);
        if (cand.back() != '/') cand.push_back('/');
        cand.append(cmd);
        if (::access(cand.c_str(), X_OK) == 0) return true;
        if (pos == std::string_view::npos) break;
        paths.remove_prefix(pos + 1);
    }
    return false;
}

inline bool is_process_running(std::string_view comm_prefix) {
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator("/proc", ec)) {
        if (ec) break;
        const std::string fname = entry.path().filename().string();
        if (fname.empty() || !std::isdigit(static_cast<unsigned char>(fname[0]))) continue;
        std::ifstream cf(entry.path() / "comm");
        std::string comm;
        if (std::getline(cf, comm)) {
            if (trim_sv(comm).starts_with(comm_prefix)) return true;
        }
    }
    return false;
}

// ---------------------------------------------------------------------------
// Safe process runner (fork + execvp + pipe2(O_CLOEXEC) + setpgid + poll)
// ---------------------------------------------------------------------------
struct CmdResult {
    int code = -1;
    std::string out;
    std::string err;
};

inline void set_nonblock(int fd) {
    int fl = ::fcntl(fd, F_GETFL, 0);
    if (fl >= 0) ::fcntl(fd, F_SETFL, fl | O_NONBLOCK);
}

inline CmdResult run_cmd(const std::vector<std::string>& args,
                         int timeout_ms = 5000,
                         std::string_view stdin_data = {},
                         bool capture_stdout = true) {
    CmdResult res;
    if (args.empty()) return res;

    int out_pipe[2] = {-1, -1};
    int err_pipe[2] = {-1, -1};
    int in_pipe[2] = {-1, -1};

    if ((capture_stdout && ::pipe2(out_pipe, O_CLOEXEC) != 0) ||
        ::pipe2(err_pipe, O_CLOEXEC) != 0 ||
        (!stdin_data.empty() && ::pipe2(in_pipe, O_CLOEXEC) != 0)) {
        if (out_pipe[0] >= 0) { ::close(out_pipe[0]); ::close(out_pipe[1]); }
        if (err_pipe[0] >= 0) { ::close(err_pipe[0]); ::close(err_pipe[1]); }
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        res.err = "pipe2 failed";
        return res;
    }

    std::vector<char*> cargv;
    cargv.reserve(args.size() + 1);
    for (const auto& a : args) cargv.push_back(const_cast<char*>(a.c_str()));
    cargv.push_back(nullptr);

    pid_t pid = ::fork();
    if (pid < 0) {
        if (out_pipe[0] >= 0) { ::close(out_pipe[0]); ::close(out_pipe[1]); }
        ::close(err_pipe[0]); ::close(err_pipe[1]);
        if (in_pipe[0] >= 0) { ::close(in_pipe[0]); ::close(in_pipe[1]); }
        res.err = "fork failed";
        return res;
    }

    if (pid == 0) {
        ::setpgid(0, 0);
        ::setenv("LC_ALL", "C", 1);
        int devnull = ::open("/dev/null", O_RDWR);
        if (in_pipe[0] >= 0) {
            ::dup2(in_pipe[0], STDIN_FILENO);
        } else if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
        }
        if (capture_stdout) {
            ::dup2(out_pipe[1], STDOUT_FILENO);
        } else if (devnull >= 0) {
            ::dup2(devnull, STDOUT_FILENO);
        }
        ::dup2(err_pipe[1], STDERR_FILENO);
        if (devnull > 2) ::close(devnull);
        ::execvp(cargv[0], cargv.data());
        ::_exit(127);
    }

    ::setpgid(pid, pid);
    if (out_pipe[1] >= 0) ::close(out_pipe[1]);
    ::close(err_pipe[1]);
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

    if (out_pipe[0] >= 0) set_nonblock(out_pipe[0]);
    set_nonblock(err_pipe[0]);

    bool timed_out = false;
    const auto deadline = SteadyClock::now() + std::chrono::milliseconds(timeout_ms);
    char buf[8192];

    while (out_pipe[0] >= 0 || err_pipe[0] >= 0) {
        auto now = SteadyClock::now();
        int rem = static_cast<int>(std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now).count());
        if (rem <= 0) { timed_out = true; break; }

        struct pollfd pfds[2];
        int nfds = 0;
        int idx_out = -1, idx_err = -1;
        if (out_pipe[0] >= 0) { idx_out = nfds; pfds[nfds++] = {out_pipe[0], POLLIN, 0}; }
        if (err_pipe[0] >= 0) { idx_err = nfds; pfds[nfds++] = {err_pipe[0], POLLIN, 0}; }

        int pr = ::poll(pfds, static_cast<nfds_t>(nfds), rem);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) { timed_out = true; break; }

        if (idx_out >= 0 && (pfds[idx_out].revents & (POLLIN | POLLHUP | POLLERR))) {
            for (;;) {
                ssize_t n = ::read(out_pipe[0], buf, sizeof(buf));
                if (n > 0) res.out.append(buf, static_cast<size_t>(n));
                else if (n == 0) { ::close(out_pipe[0]); out_pipe[0] = -1; break; }
                else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(out_pipe[0]); out_pipe[0] = -1; break;
                }
            }
        }
        if (idx_err >= 0 && (pfds[idx_err].revents & (POLLIN | POLLHUP | POLLERR))) {
            for (;;) {
                ssize_t n = ::read(err_pipe[0], buf, sizeof(buf));
                if (n > 0) res.err.append(buf, static_cast<size_t>(n));
                else if (n == 0) { ::close(err_pipe[0]); err_pipe[0] = -1; break; }
                else {
                    if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                    ::close(err_pipe[0]); err_pipe[0] = -1; break;
                }
            }
        }
    }

    if (out_pipe[0] >= 0) ::close(out_pipe[0]);
    if (err_pipe[0] >= 0) ::close(err_pipe[0]);

    if (timed_out) {
        ::kill(-pid, SIGKILL);
        int st = 0;
        ::waitpid(pid, &st, 0);
        res.code = 124;
        res.err = "Command timed out";
        return res;
    }

    int st = 0;
    while (::waitpid(pid, &st, 0) < 0 && errno == EINTR) {}
    if (WIFEXITED(st)) res.code = WEXITSTATUS(st);
    else if (WIFSIGNALED(st)) res.code = 128 + WTERMSIG(st);
    else res.code = 1;
    return res;
}

// ---------------------------------------------------------------------------
// Cryptographic randomness & hashing (getrandom + OpenSSL EVP)
// ---------------------------------------------------------------------------
bool fill_random(uint8_t* dst, size_t len) {
    size_t got = 0;
    while (got < len) {
        ssize_t n = ::getrandom(dst + got, len - got, 0);
        if (n > 0) {
            got += static_cast<size_t>(n);
        } else if (errno == EINTR) {
            continue;
        } else {
            break;
        }
    }
    if (got == len) return true;

    int fd = ::open("/dev/urandom", O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;
    while (got < len) {
        ssize_t n = ::read(fd, dst + got, len - got);
        if (n > 0) got += static_cast<size_t>(n);
        else if (errno != EINTR) break;
    }
    ::close(fd);
    return got == len;
}

uint32_t rand_u32() {
    uint32_t v = 0;
    fill_random(reinterpret_cast<uint8_t*>(&v), sizeof(v));
    return v;
}

// Unbiased rejection-sampled integer in [0, bound)
uint32_t rand_uniform(uint32_t bound) {
    if (bound <= 1) return 0;
    uint32_t threshold = static_cast<uint32_t>(-bound) % bound;
    for (;;) {
        uint32_t r = rand_u32();
        if (r >= threshold) return r % bound;
    }
}

std::string hex_encode(const uint8_t* data, size_t len, bool upper = false) {
    const char* lut = upper ? "0123456789ABCDEF" : "0123456789abcdef";
    std::string out;
    out.reserve(len * 2);
    for (size_t i = 0; i < len; ++i) {
        out.push_back(lut[(data[i] >> 4) & 0x0F]);
        out.push_back(lut[data[i] & 0x0F]);
    }
    return out;
}

std::string base64_encode(const uint8_t* data, size_t len, bool url_safe = false) {
    static constexpr char kStd[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    static constexpr char kUrl[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    const char* lut = url_safe ? kUrl : kStd;
    std::string out;
    out.reserve(((len + 2) / 3) * 4);
    size_t i = 0;
    while (i + 3 <= len) {
        uint32_t v = (static_cast<uint32_t>(data[i]) << 16) |
                     (static_cast<uint32_t>(data[i + 1]) << 8) |
                     static_cast<uint32_t>(data[i + 2]);
        out.push_back(lut[(v >> 18) & 0x3F]);
        out.push_back(lut[(v >> 12) & 0x3F]);
        out.push_back(lut[(v >> 6) & 0x3F]);
        out.push_back(lut[v & 0x3F]);
        i += 3;
    }
    size_t rem = len - i;
    if (rem == 1) {
        uint32_t v = static_cast<uint32_t>(data[i]) << 16;
        out.push_back(lut[(v >> 18) & 0x3F]);
        out.push_back(lut[(v >> 12) & 0x3F]);
        if (!url_safe) { out.push_back('='); out.push_back('='); }
    } else if (rem == 2) {
        uint32_t v = (static_cast<uint32_t>(data[i]) << 16) | (static_cast<uint32_t>(data[i + 1]) << 8);
        out.push_back(lut[(v >> 18) & 0x3F]);
        out.push_back(lut[(v >> 12) & 0x3F]);
        out.push_back(lut[(v >> 6) & 0x3F]);
        if (!url_safe) out.push_back('=');
    }
    return out;
}

std::string sha256_hex(std::string_view data) {
    uint8_t digest[EVP_MAX_MD_SIZE];
    unsigned int dlen = 0;
    EVP_Digest(data.data(), data.size(), digest, &dlen, EVP_sha256(), nullptr);
    std::string out = hex_encode(digest, dlen, false);
    ::explicit_bzero(digest, sizeof(digest));
    return out;
}

std::string sha1_hex_upper(std::string_view data) {
    uint8_t digest[EVP_MAX_MD_SIZE];
    unsigned int dlen = 0;
    EVP_Digest(data.data(), data.size(), digest, &dlen, EVP_sha1(), nullptr);
    std::string out = hex_encode(digest, dlen, true);
    ::explicit_bzero(digest, sizeof(digest));
    return out;
}

// ---------------------------------------------------------------------------
// Compact Diceware wordlist (512 curated, distinct, easy-to-type words -> 9 bits/word)
// ---------------------------------------------------------------------------
constexpr auto kDiceWords = std::to_array<const char*>({
    "acorn","actor","adapt","admire","adobe","adopt","agent","agile","agree","ahead",
    "amber","amend","ample","anchor","angel","angle","ankle","anvil","apron","arbor",
    "arena","argon","armor","aroma","arrow","aspen","asset","atlas","atoll","atom",
    "attic","audio","audit","aurora","autumn","avatar","avert","axiom","azure","badge",
    "bagel","baker","ballet","bamboo","banjo","barge","barley","baron","basil","basin",
    "batch","baton","bayou","beacon","beaker","beard","beast","beech","berry","bevel",
    "bison","blade","blank","blaze","blend","blimp","blink","bliss","block","bloom",
    "bluff","board","boast","bobby","bongo","bonus","booth","boron","botany","bough",
    "boxer","brace","braid","brain","brake","brand","brass","brave","bread","breeze",
    "briar","brick","bride","brief","brine","brink","brisk","broad","broil","bronze",
    "brook","broom","broth","brush","buddy","bugle","build","bulge","bunch","buoy",
    "burro","burst","cabin","cable","cacao","cache","cadet","cairn","camel","cameo",
    "canal","candy","canoe","canon","caper","carat","cargo","carol","carve","cedar",
    "cello","chalk","champ","chant","chaos","chard","charm","chart","chase","chasm",
    "cheap","check","cheek","cheer","chess","chest","chief","chili","chime","chimp",
    "chirp","chive","chord","chore","cider","cigar","cinch","circa","citrus","civic",
    "civil","clamp","clang","clasp","clean","clear","cleat","cleft","clerk","click",
    "cliff","climb","cling","cloak","clock","clone","close","cloth","cloud","clove",
    "clown","club","cluck","clump","coach","coast","cobra","cocoa","codec","comet",
    "comic","comma","conch","condo","coral","corps","couch","cough","count","court",
    "coven","cover","covet","craft","cramp","crane","crank","crash","crate","crave",
    "crawl","craze","creak","cream","creed","creek","creep","crest","crisp","croak",
    "crock","croft","crone","crook","cross","crowd","crown","crude","cruel","crumb",
    "crush","crust","crypt","cubic","cumin","cupid","curio","curry","curse","curve",
    "cycle","cynic","dairy","daisy","dance","dandy","darts","datum","daunt","dealt",
    "debug","debut","decal","decay","decor","decoy","decry","defer","deity","delay",
    "delta","delve","demon","denim","dense","depot","depth","derby","deter","detox",
    "deuce","devil","diary","digit","diner","dingo","diode","dirge","disco","ditch",
    "diver","dizzy","dodge","dogma","dolby","dolly","donor","donut","dopey","doubt",
    "dough","douse","dowdy","dowel","downy","dowry","dozen","draft","drain","drake",
    "drama","drape","drawl","drawn","dread","dream","dress","dried","drier","drift",
    "drill","drink","drive","droit","droll","drone","drool","droop","dross","drove",
    "drown","druid","drunk","dryer","ducat","duchy","duel","duet","duffy","dunce",
    "dunes","duple","dusk","dusty","dutch","duvet","dwarf","dwell","dwelt","dying",
    "eager","eagle","early","earth","easel","eaten","eater","ebony","eclat","edict",
    "edify","eerie","egret","eight","eject","elate","elbow","elder","elect","elegy",
    "elfin","elide","elite","elope","elude","elves","email","embed","ember","emcee",
    "emery","emoji","emote","empty","enact","endow","enema","enemy","enjoy","ennui",
    "ensue","enter","entry","envoy","epoch","epoxy","equal","equip","erase","erect",
    "ergot","erode","error","erupt","essay","ester","ether","ethic","ethos","etude",
    "evade","event","every","evict","evoke","exact","exalt","excel","exert","exile",
    "exist","expat","expel","extol","extra","exult","eying","fable","facet","facto",
    "faint","fairy","faith","faker","falls","false","famed","fancy","farce","fatal",
    "fatty","fault","fauna","favor","feast","fecal","feign","fella","felon","femme",
    "femur","fence","feral","ferry","fetal","fetch","fetid","fetus","fever","fewer",
    "fiber","fibre","ficus","field","fiend","fiery","fifth","fifty","fight","filch",
    "filet","filly","filmy","filth","final","finch","finer","first","fishy","fixer",
    "fizzy","fjord","flack","flail","flair","flake","flaky","flame","flank","flare",
    "flash","flask","fleck","fleet","flesh","flick","flier","fling","flint","flirt",
    "float","flock","flood","floor","flora","floss","flour","flout","flown","fluff",
    "fluid","fluke","flume","flung","flunk","flush","flute","flyer","foamy","focal",
    "focus","foggy","foist","folio","folly","foray","force","forge","forgo","forte",
    "forth","forty","forum","found","fount","foyer","frail","frame","frank","fraud",
    "freak","freed","freer","fresh","friar","fried","frill","frisk","fritz","frock",
    "frond","front","frost","froth","frown","froze","fruit","fudge","fugue","fully",
    "fungi","funky","funny","furor","furry","fussy","fuzzy","gaffe","gaily","gamer",
    "gamma","gamut","gassy","gaudy","gauge","gaunt","gauze","gavel","gawky","gayer",
    "gayly","gazer","gecko","geeky","geese","genie","genre","ghost","ghoul","giant",
    "giddy","gipsy","girly","girth","given","giver","glade","gland","glare","glass",
    "glaze","gleam","glean","glide","glint","gloat","globe","gloom","glory","gloss",
    "glove","glyph","gnash","gnome","godly","going","golem","golly","gonad","goner",
    "goody","gooey","goofy","goose","gorge","gouge","gourd","grace","grade","graft",
    "grail","grain","grand","grant","grape","graph","grasp","grass","grate","grave",
    "gravy","graze","great","greed","green","greet","grief","grill","grime","grimy",
    "grind","gripe","groan","groin","groom","grope","gross","group","grout","grove",
    "growl","grown","gruel","gruff","grunt","guard","guava","guess","guest","guide",
    "guild","guile","guilt","guise","gulch","gully","gumbo","gummy","guppy","gusto",
    "gusty","gypsy","habit","hairy","halve","handy","happy","hardy","harem","harpy",
    "harry","harsh","haste","hasty","hatch","hater","haunt","haute","haven","havoc",
    "hazel","heady","heard","heart","heath","heave","heavy","hedge","hefty","heist",
    "helix","hello","hence","heron","hilly","hinge","hippo","hippy","hitch","hoard",
    "hobby","hoist","holly","homer","honey","honor","horde","horny","horse","hotel",
    "hotly","hound","house","hovel","hover","howdy","human","humid","humor","humph",
    "humus","hunch","hunky","hurry","husky","hussy","hutch","hydro","hyena","hymen",
    "hyper","icily","icing","ideal","idiom","idiot","idler","idyll","igloo","iliac",
    "image","imbue","impel","imply","inane","inbox","incur","index","inept","inert",
    "infer","ingot","inlay","inlet","inner","input","inter","intro","ionic","irate",
    "irony","islet","issue","itchy","ivory","jaunt","jazzy","jelly","jerky","jetty",
    "jewel","jiffy","joint","joist","joker","jolly","joust","judge","juice","juicy",
    "jumbo","jumpy","junta","junto","juror","kappa","karma","kayak","kebab","khaki",
    "kinky","kiosk","kitty","knack","knave","knead","kneed","kneel","knelt","knife",
    "knock","knoll","known","koala","krill","label","labor","laden","ladle","lager",
    "lance","lanky","lapel","lapse","large","larva","lasso","latch","later","lathe",
    "latte","laugh","layer","leach","leafy","leaky","leant","leapt","learn","lease",
    "leash","least","leave","ledge","leech","leery","lefty","legal","leggy","lemon",
    "lemur","leper","level","lever","libel","liege","light","liken","lilac","limbo",
    "limit","linen","liner","lingo","lipid","lithe","liver","livid","llama","loamy",
    "loath","lobby","local","locus","lodge","lofty","logic","login","loopy","loose",
    "lorry","loser","louse","lousy","lover","lower","lowly","loyal","lucid","lucky",
    "lumen","lumpy","lunar","lunch","lunge","lupus","lurch","lurid","lusty","lying",
    "lymph","lynch","lyric","macaw","macho","macro","madam","madly","mafia","magic",
    "magma","maize","major","maker","mambo","mamma","mammy","manga","mange","mango",
    "mangy","mania","manic","manly","manor","maple","march","marry","marsh","mason",
    "masse","match","matey","mauve","maxim","maybe","mayor","mealy","meant","meaty",
    "mecca","medal","media","medic","melee","melon","mercy","merge","merit","merry",
    "metal","meter","metro","micro","midge","midst","might","milky","mimic","mince",
    "miner","minim","minor","minty","minus","mirth","miser","missy","mocha","modal",
    "model","modem","mogul","moist","molar","moldy","money","month","moody","moose",
    "moral","moron","morph","mossy","motel","motif","motor","motto","moult","mound",
    "mount","mourn","mouse","mouth","mover","movie","mower","mucky","mucus","muddy",
    "mulch","mummy","munch","mural","murky","mushy","music","musky","musty","myrrh",
    "nadir","naive","nanny","nasal","nasty","natal","naval","navel","needy","neigh",
    "nerdy","nerve","never","newer","newly","nicer","niche","niece","night","ninja",
    "ninny","ninth","noble","nobly","noise","noisy","nomad","noose","north","nosey",
    "notch","novel","nudge","nurse","nutty","nylon","nymph","oaken","obese","occur"
});

// ---------------------------------------------------------------------------
// Entropy & crack time estimation
// ---------------------------------------------------------------------------
struct StrengthInfo {
    double bits = 0.0;
    std::string tier;
    std::string crack_time;
};

std::string format_crack_time(double bits) {
    // Assume fast GPU cluster: 10^10 guesses/sec (average 0.5 * 2^bits)
    if (bits <= 1.0) return "Instant";
    double log10_sec = (bits - 1.0) * 0.3010299956639812 - 10.0;
    if (log10_sec < 0.0) return "< 1 sec";
    if (log10_sec > 20.0) return "Centuries+ (Heat death)";
    double sec = std::pow(10.0, log10_sec);
    if (sec < 60.0) return std::to_string(std::max(1, static_cast<int>(sec))) + " sec";
    double min = sec / 60.0;
    if (min < 60.0) return std::to_string(static_cast<int>(min)) + " min";
    double hrs = min / 60.0;
    if (hrs < 24.0) return std::to_string(static_cast<int>(hrs)) + " hours";
    double days = hrs / 24.0;
    if (days < 365.0) return std::to_string(static_cast<int>(days)) + " days";
    double yrs = days / 365.25;
    if (yrs < 1000.0) return std::to_string(static_cast<int>(yrs)) + " years";
    if (yrs < 1e6) return std::to_string(static_cast<int>(yrs / 1e3)) + "K years";
    if (yrs < 1e9) return std::to_string(static_cast<int>(yrs / 1e6)) + "M years";
    if (yrs < 1e12) return std::to_string(static_cast<int>(yrs / 1e9)) + "B years";
    return "Trillions of years";
}

StrengthInfo classify_entropy(double bits) {
    StrengthInfo si;
    si.bits = std::round(bits * 10.0) / 10.0;
    if (bits < 40.0) si.tier = "weak";
    else if (bits < 64.0) si.tier = "fair";
    else if (bits < 96.0) si.tier = "strong";
    else si.tier = "unbreakable";
    si.crack_time = format_crack_time(bits);
    return si;
}

double estimate_string_entropy(std::string_view pw) {
    if (pw.empty()) return 0.0;
    bool has_lower = false, has_upper = false, has_digit = false, has_sym = false;
    std::set<unsigned char> uniq;
    for (unsigned char c : pw) {
        uniq.insert(c);
        if (c >= 'a' && c <= 'z') has_lower = true;
        else if (c >= 'A' && c <= 'Z') has_upper = true;
        else if (c >= '0' && c <= '9') has_digit = true;
        else has_sym = true;
    }
    int pool = 0;
    if (has_lower) pool += 26;
    if (has_upper) pool += 26;
    if (has_digit) pool += 10;
    if (has_sym) pool += 32;
    if (pool < 2) pool = 2;
    double raw = static_cast<double>(pw.size()) * std::log2(static_cast<double>(pool));
    // Penalize low unique-char ratio
    double ratio = static_cast<double>(uniq.size()) / static_cast<double>(pw.size());
    if (ratio < 0.5) raw *= (0.45 + ratio);
    return raw;
}

// ---------------------------------------------------------------------------
// Hyprland active window via direct UNIX socket (0 process spawn!)
// ---------------------------------------------------------------------------
json query_hypr_active_window() {
    json out = {{"class", ""}, {"title", ""}};
    const char* sig = std::getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!sig || !*sig) return out;

    std::string sock_path = runtime_dir() + "/hypr/" + sig + "/.socket.sock";
    int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return out;

    struct sockaddr_un addr {};
    addr.sun_family = AF_UNIX;
    if (sock_path.size() >= sizeof(addr.sun_path)) {
        ::close(fd);
        return out;
    }
    std::strncpy(addr.sun_path, sock_path.c_str(), sizeof(addr.sun_path) - 1);

    struct timeval tv {0, 200000};
    ::setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    ::setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    if (::connect(fd, reinterpret_cast<struct sockaddr*>(&addr), sizeof(addr)) != 0) {
        ::close(fd);
        return out;
    }

    static constexpr char kReq[] = "j/activewindow";
    ssize_t wn = ::write(fd, kReq, sizeof(kReq) - 1);
    if (wn <= 0) {
        ::close(fd);
        return out;
    }

    std::string resp;
    resp.reserve(1024);
    char buf[1024];
    for (;;) {
        ssize_t n = ::read(fd, buf, sizeof(buf));
        if (n > 0) resp.append(buf, static_cast<size_t>(n));
        else break;
    }
    ::close(fd);

    try {
        auto j = json::parse(resp);
        if (j.is_object()) {
            if (j.contains("class") && j["class"].is_string()) out["class"] = j["class"];
            if (j.contains("title") && j["title"].is_string()) out["title"] = j["title"];
        }
    } catch (...) {}
    return out;
}

// ---------------------------------------------------------------------------
// 1. --status
// ---------------------------------------------------------------------------
int cmd_status() {
    bool has_kpxc = which_exists("keepassxc");
    bool has_kpxc_cli = which_exists("keepassxc-cli");
    bool has_secret_tool = which_exists("secret-tool");
    bool has_ssh = which_exists("ssh-keygen");
    bool has_wg = which_exists("wg");
    bool has_age = which_exists("age-keygen");
    bool has_wtype = which_exists("wtype");
    bool has_qr = which_exists("qrencode");
    bool has_wl_copy = which_exists("wl-copy");
    bool has_curl = which_exists("curl");

    bool kpxc_running = is_process_running("keepassxc");
    bool secret_service_ok = false;
    if (has_secret_tool) {
        auto r = run_cmd({"secret-tool", "search", "--all", "service", "devx-vault-probe"}, 600, {}, true);
        // Exit code 0 means unlocked & reachable (even if 0 matches); exit code 1 with empty stderr also means reachable with 0 results
        secret_service_ok = (r.code == 0) || (r.code == 1 && trim_sv(r.err).empty());
    }

    // Non-recursive scan for .kdbx files in common user folders
    std::string home = get_home();
    std::vector<std::string> scan_dirs = {
        home,
        home + "/Documents",
        home + "/Vault",
        home + "/Keepass",
        home + "/KeePass",
        home + "/.local/share/keepassxc"
    };
    json kdbx_list = json::array();
    std::set<std::string> seen_db;
    for (const auto& d : scan_dirs) {
        std::error_code ec;
        if (!fs::exists(d, ec) || !fs::is_directory(d, ec)) continue;
        for (const auto& e : fs::directory_iterator(d, ec)) {
            if (ec) break;
            if (!e.is_regular_file(ec)) continue;
            if (e.path().extension() == ".kdbx") {
                std::string p = e.path().string();
                if (seen_db.insert(p).second) kdbx_list.push_back(p);
            }
        }
    }

    json res = {
        {"ok", true},
        {"keepassxcRunning", kpxc_running},
        {"secretServiceUnlocked", secret_service_ok},
        {"activeWindow", query_hypr_active_window()},
        {"kdbxCandidates", kdbx_list},
        {"tools", {
            {"keepassxc", has_kpxc},
            {"keepassxc_cli", has_kpxc_cli},
            {"secret_tool", has_secret_tool},
            {"ssh_keygen", has_ssh},
            {"wg", has_wg},
            {"wg_native", true},
            {"age_keygen", has_age},
            {"wtype", has_wtype},
            {"qrencode", has_qr},
            {"wl_copy", has_wl_copy},
            {"curl", has_curl}
        }}
    };
    std::cout << res.dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 2. --gen-stdin (Passwords, Diceware, Pronounceable, Crypto tokens, PIN, Batch)
// ---------------------------------------------------------------------------
std::string filter_similar(const std::string& chars, bool exclude) {
    if (!exclude) return chars;
    static constexpr std::string_view kAmb = "0O1lI|";
    std::string out;
    out.reserve(chars.size());
    for (char c : chars) {
        if (kAmb.find(c) == std::string_view::npos) out.push_back(c);
    }
    return out;
}

std::string gen_password_one(const json& cfg, double& out_bits) {
    int length = std::clamp(cfg.value("length", 24), 8, 128);
    bool use_lower = cfg.value("lower", true);
    bool use_upper = cfg.value("upper", true);
    bool use_digits = cfg.value("digits", true);
    bool use_symbols = cfg.value("symbols", true);
    bool use_brackets = cfg.value("brackets", false);
    bool excl_sim = cfg.value("excludeSimilar", true);
    std::string custom = cfg.value("customChars", std::string{});

    std::vector<std::string> buckets;
    if (use_lower) buckets.push_back(filter_similar("abcdefghijklmnopqrstuvwxyz", excl_sim));
    if (use_upper) buckets.push_back(filter_similar("ABCDEFGHIJKLMNOPQRSTUVWXYZ", excl_sim));
    if (use_digits) buckets.push_back(filter_similar("0123456789", excl_sim));
    if (use_symbols) buckets.push_back(filter_similar("!@#$%^&*_-+=:;,.?", excl_sim));
    if (use_brackets) buckets.push_back("()[]{}<>");
    if (!custom.empty()) buckets.push_back(custom);

    if (buckets.empty()) {
        buckets.push_back(filter_similar("abcdefghijklmnopqrstuvwxyz", excl_sim));
        buckets.push_back(filter_similar("0123456789", excl_sim));
    }

    std::string pool;
    for (const auto& b : buckets) {
        for (char c : b) {
            if (pool.find(c) == std::string::npos) pool.push_back(c);
        }
    }
    if (pool.empty()) pool = "abcdefghjkmnpqrstuvwxyz23456789";

    std::string pw;
    pw.reserve(static_cast<size_t>(length));
    // Guarantee at least one character from each enabled bucket
    for (const auto& b : buckets) {
        if (!b.empty() && static_cast<int>(pw.size()) < length) {
            pw.push_back(b[rand_uniform(static_cast<uint32_t>(b.size()))]);
        }
    }
    while (static_cast<int>(pw.size()) < length) {
        pw.push_back(pool[rand_uniform(static_cast<uint32_t>(pool.size()))]);
    }
    // Fisher-Yates shuffle using cryptographic rand_uniform
    for (size_t i = pw.size() - 1; i > 0; --i) {
        size_t j = rand_uniform(static_cast<uint32_t>(i + 1));
        std::swap(pw[i], pw[j]);
    }
    out_bits = static_cast<double>(length) * std::log2(static_cast<double>(pool.size()));
    return pw;
}

std::string gen_passphrase_one(const json& cfg, double& out_bits) {
    int words = std::clamp(cfg.value("words", 5), 3, 10);
    std::string sep = cfg.value("separator", std::string("-"));
    if (sep.size() > 3) sep.resize(3);
    bool cap = cfg.value("capitalize", true);
    bool add_num = cfg.value("includeNumber", true);

    std::string out;
    int num_pos = add_num ? static_cast<int>(rand_uniform(static_cast<uint32_t>(words))) : -1;
    for (int i = 0; i < words; ++i) {
        if (i > 0) out += sep;
        std::string w = kDiceWords[rand_uniform(static_cast<uint32_t>(kDiceWords.size()))];
        if (cap && !w.empty()) w[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(w[0])));
        out += w;
        if (i == num_pos) out += std::to_string(rand_uniform(90) + 10);
    }
    out_bits = static_cast<double>(words) * std::log2(static_cast<double>(kDiceWords.size()))
             + (add_num ? std::log2(90.0 * words) : 0.0);
    return out;
}

std::string gen_pronounceable_one(const json& cfg, double& out_bits) {
    int length = std::clamp(cfg.value("length", 16), 8, 64);
    bool cap = cfg.value("upper", true);
    bool digits = cfg.value("digits", true);
    static constexpr std::string_view kCons = "bcdfghjkmnpqrstvwxz";
    static constexpr std::string_view kVows = "aeiouy";

    std::string out;
    out.reserve(static_cast<size_t>(length));
    bool want_cons = (rand_uniform(2) == 0);
    while (static_cast<int>(out.size()) < length) {
        if (digits && out.size() >= 4 && static_cast<int>(out.size()) == length - 2) {
            out.push_back(static_cast<char>('0' + rand_uniform(10)));
            out.push_back(static_cast<char>('0' + rand_uniform(10)));
            break;
        }
        char c = want_cons
            ? kCons[rand_uniform(static_cast<uint32_t>(kCons.size()))]
            : kVows[rand_uniform(static_cast<uint32_t>(kVows.size()))];
        if (cap && (out.empty() || rand_uniform(5) == 0)) {
            c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        }
        out.push_back(c);
        want_cons = !want_cons;
    }
    if (static_cast<int>(out.size()) > length) out.resize(static_cast<size_t>(length));
    // Average ~3.5 bits per syllable char + case/digits
    out_bits = static_cast<double>(out.size()) * 3.85;
    return out;
}

std::string gen_uuidv4() {
    uint8_t b[16];
    fill_random(b, sizeof(b));
    b[6] = static_cast<uint8_t>((b[6] & 0x0F) | 0x40);
    b[8] = static_cast<uint8_t>((b[8] & 0x3F) | 0x80);
    std::string h = hex_encode(b, 16, false);
    ::explicit_bzero(b, sizeof(b));
    return h.substr(0, 8) + "-" + h.substr(8, 4) + "-" + h.substr(12, 4) + "-" + h.substr(16, 4) + "-" + h.substr(20, 12);
}

std::string gen_uuidv7() {
    auto now_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::system_clock::now().time_since_epoch()).count();
    uint64_t ts = static_cast<uint64_t>(now_ms);
    uint8_t b[16];
    fill_random(b, sizeof(b));
    b[0] = static_cast<uint8_t>((ts >> 40) & 0xFF);
    b[1] = static_cast<uint8_t>((ts >> 32) & 0xFF);
    b[2] = static_cast<uint8_t>((ts >> 24) & 0xFF);
    b[3] = static_cast<uint8_t>((ts >> 16) & 0xFF);
    b[4] = static_cast<uint8_t>((ts >> 8) & 0xFF);
    b[5] = static_cast<uint8_t>(ts & 0xFF);
    b[6] = static_cast<uint8_t>((b[6] & 0x0F) | 0x70);
    b[8] = static_cast<uint8_t>((b[8] & 0x3F) | 0x80);
    std::string h = hex_encode(b, 16, false);
    ::explicit_bzero(b, sizeof(b));
    return h.substr(0, 8) + "-" + h.substr(8, 4) + "-" + h.substr(12, 4) + "-" + h.substr(16, 4) + "-" + h.substr(20, 12);
}

bool is_trivial_pin(std::string_view pin) {
    if (pin.empty()) return true;
    bool all_same = true;
    bool asc = true;
    bool desc = true;
    for (size_t i = 1; i < pin.size(); ++i) {
        if (pin[i] != pin[0]) all_same = false;
        if (pin[i] != pin[i - 1] + 1) asc = false;
        if (pin[i] != pin[i - 1] - 1) desc = false;
    }
    if (all_same || asc || desc) return true;
    if (pin == "1234" || pin == "0000" || pin == "123456" || pin == "654321" || pin == "112233") return true;
    return false;
}

std::string gen_token_one(const std::string& mode, const json& cfg, double& out_bits) {
    if (mode == "hex128" || mode == "hex256" || mode == "hex512") {
        size_t bytes = (mode == "hex128") ? 16 : (mode == "hex512" ? 64 : 32);
        std::vector<uint8_t> buf(bytes);
        BytesWiper bw(buf);
        fill_random(buf.data(), bytes);
        out_bits = static_cast<double>(bytes * 8);
        return hex_encode(buf.data(), bytes, false);
    }
    if (mode == "base64" || mode == "base64url") {
        int length = std::clamp(cfg.value("length", 32), 16, 128);
        size_t bytes = static_cast<size_t>(length);
        std::vector<uint8_t> buf(bytes);
        BytesWiper bw(buf);
        fill_random(buf.data(), bytes);
        out_bits = static_cast<double>(bytes * 8);
        return base64_encode(buf.data(), bytes, mode == "base64url");
    }
    if (mode == "uuidv4") {
        out_bits = 122.0;
        return gen_uuidv4();
    }
    if (mode == "uuidv7") {
        out_bits = 74.0;
        return gen_uuidv7();
    }
    if (mode == "nanoid") {
        int len = std::clamp(cfg.value("length", 21), 8, 64);
        static constexpr std::string_view kNano = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz-";
        std::string out;
        out.reserve(static_cast<size_t>(len));
        for (int i = 0; i < len; ++i) out.push_back(kNano[rand_uniform(static_cast<uint32_t>(kNano.size()))]);
        out_bits = static_cast<double>(len) * 6.0;
        return out;
    }
    if (mode == "api_prefixed") {
        std::string pref = cfg.value("prefix", std::string("devx_live_"));
        if (pref.size() > 24) pref.resize(24);
        int len = std::clamp(cfg.value("length", 32), 16, 96);
        static constexpr std::string_view kB62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
        std::string out = pref;
        out.reserve(pref.size() + static_cast<size_t>(len));
        for (int i = 0; i < len; ++i) out.push_back(kB62[rand_uniform(static_cast<uint32_t>(kB62.size()))]);
        out_bits = static_cast<double>(len) * std::log2(62.0);
        return out;
    }
    if (mode == "pin") {
        int len = cfg.value("length", 6);
        if (len != 4 && len != 6 && len != 8) len = 6;
        std::string pin;
        for (int tries = 0; tries < 64; ++tries) {
            pin.clear();
            for (int i = 0; i < len; ++i) pin.push_back(static_cast<char>('0' + rand_uniform(10)));
            if (!is_trivial_pin(pin)) break;
        }
        out_bits = static_cast<double>(len) * std::log2(10.0);
        return pin;
    }
    return gen_password_one(cfg, out_bits);
}

int cmd_gen_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    json cfg = json::object();
    if (!trim_sv(input).empty()) {
        try { cfg = json::parse(input); } catch (...) {
            std::cout << json({{"ok", false}, {"error", "Invalid JSON input"}}).dump() << '\n';
            return 1;
        }
    }

    std::string mode = cfg.value("mode", std::string("password"));
    int count = std::clamp(cfg.value("count", 1), 1, 10);

    json items = json::array();
    double bits = 0.0;
    for (int i = 0; i < count; ++i) {
        std::string val;
        if (mode == "password") val = gen_password_one(cfg, bits);
        else if (mode == "passphrase") val = gen_passphrase_one(cfg, bits);
        else if (mode == "pronounceable") val = gen_pronounceable_one(cfg, bits);
        else val = gen_token_one(mode, cfg, bits);
        items.push_back(val);
        wipe_str(val);
    }

    StrengthInfo st = classify_entropy(bits);
    json res = {
        {"ok", true},
        {"mode", mode},
        {"value", items.empty() ? std::string{} : items[0].get<std::string>()},
        {"items", items},
        {"entropyBits", st.bits},
        {"strength", st.tier},
        {"crackTime", st.crack_time}
    };
    std::cout << res.dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 3. --gen-ssh-stdin (ed25519 / rsa-4096 in 0700 tmpdir under /run/user/<uid>)
// ---------------------------------------------------------------------------
void shred_and_unlink(const fs::path& p) {
    std::error_code ec;
    if (!fs::exists(p, ec)) return;
    int fd = ::open(p.c_str(), O_WRONLY | O_CLOEXEC);
    if (fd >= 0) {
        struct stat st {};
        if (::fstat(fd, &st) == 0 && st.st_size > 0) {
            std::vector<uint8_t> zeros(static_cast<size_t>(std::min<off_t>(st.st_size, 65536)), 0);
            off_t rem = st.st_size;
            while (rem > 0) {
                ssize_t w = ::write(fd, zeros.data(), static_cast<size_t>(std::min<off_t>(rem, static_cast<off_t>(zeros.size()))));
                if (w <= 0) break;
                rem -= w;
            }
        }
        ::close(fd);
    }
    ::unlink(p.c_str());
}

int cmd_gen_ssh_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    if (!which_exists("ssh-keygen")) {
        std::cout << json({{"ok", false}, {"error", "ssh-keygen not installed (sudo pacman -S openssh)"}}).dump() << '\n';
        return 1;
    }

    json cfg = json::object();
    if (!trim_sv(input).empty()) {
        try { cfg = json::parse(input); } catch (...) {}
    }

    std::string ktype = cfg.value("type", std::string("ed25519"));
    if (ktype != "ed25519" && ktype != "rsa") ktype = "ed25519";
    std::string comment = cfg.value("comment", std::string("devx-vault@arch"));
    if (comment.size() > 80) comment.resize(80);
    bool save_to_ssh = cfg.value("saveToSsh", false);
    std::string file_name = cfg.value("fileName", std::string{});

    std::string tmpl = runtime_dir() + "/devx-ssh-XXXXXX";
    std::vector<char> tmpl_buf(tmpl.begin(), tmpl.end());
    tmpl_buf.push_back('\0');
    char* created = ::mkdtemp(tmpl_buf.data());
    if (!created) {
        std::cout << json({{"ok", false}, {"error", "Failed to create secure runtime temp dir"}}).dump() << '\n';
        return 1;
    }
    ::chmod(created, 0700);
    fs::path tmp_dir(created);
    fs::path priv_path = tmp_dir / "id_key";
    fs::path pub_path = tmp_dir / "id_key.pub";

    struct TmpCleaner {
        fs::path dir, priv, pub;
        ~TmpCleaner() {
            shred_and_unlink(priv);
            shred_and_unlink(pub);
            ::rmdir(dir.c_str());
        }
    } cleaner{tmp_dir, priv_path, pub_path};

    std::vector<std::string> cmd = {"ssh-keygen", "-q", "-t", ktype};
    if (ktype == "rsa") {
        cmd.push_back("-b");
        cmd.push_back("4096");
    } else {
        cmd.push_back("-a");
        cmd.push_back("64");
    }
    cmd.push_back("-C");
    cmd.push_back(comment);
    cmd.push_back("-N");
    cmd.push_back("");
    cmd.push_back("-f");
    cmd.push_back(priv_path.string());

    auto kr = run_cmd(cmd, 15000);
    if (kr.code != 0) {
        std::cout << json({{"ok", false}, {"error", std::string(trim_sv(kr.err))}}).dump() << '\n';
        return 1;
    }

    auto fp = run_cmd({"ssh-keygen", "-lf", pub_path.string()}, 3000);

    std::ifstream fpriv(priv_path), fpub(pub_path);
    std::string priv_str((std::istreambuf_iterator<char>(fpriv)), std::istreambuf_iterator<char>());
    std::string pub_str((std::istreambuf_iterator<char>(fpub)), std::istreambuf_iterator<char>());
    StrWiper pw(priv_str);

    std::string saved_path;
    if (save_to_ssh) {
        // Strict basename validation (no path traversal)
        std::string safe_name = file_name.empty() ? ("id_" + ktype + "_devx") : file_name;
        std::string clean;
        for (char c : safe_name) {
            if (std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '-' || c == '.') clean.push_back(c);
        }
        if (clean.empty() || clean[0] == '.') clean = "id_" + ktype + "_devx";
        fs::path ssh_dir = fs::path(get_home()) / ".ssh";
        std::error_code ec;
        fs::create_directories(ssh_dir, ec);
        ::chmod(ssh_dir.c_str(), 0700);
        fs::path dst_priv = ssh_dir / clean;
        fs::path dst_pub = ssh_dir / (clean + ".pub");
        int fd1 = ::open(dst_priv.c_str(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
        if (fd1 >= 0) {
            ssize_t ignored = ::write(fd1, priv_str.data(), priv_str.size());
            (void)ignored;
            ::close(fd1);
            int fd2 = ::open(dst_pub.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
            if (fd2 >= 0) {
                ssize_t ig2 = ::write(fd2, pub_str.data(), pub_str.size());
                (void)ig2;
                ::close(fd2);
            }
            saved_path = dst_priv.string();
        }
    }

    json res = {
        {"ok", true},
        {"type", ktype},
        {"pub", std::string(trim_sv(pub_str))},
        {"priv", priv_str},
        {"fingerprint", std::string(trim_sv(fp.out))},
        {"savedPath", saved_path}
    };
    std::cout << res.dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 4. --gen-wg (WireGuard X25519 via wg or native OpenSSL EVP_PKEY_X25519; or age)
// ---------------------------------------------------------------------------
int cmd_gen_wg(std::string_view mode) {
    if (mode == "age") {
        if (!which_exists("age-keygen")) {
            std::cout << json({
                {"ok", false},
                {"mode", "age"},
                {"error", "age-keygen not installed (sudo pacman -S age)"}
            }).dump() << '\n';
            return 1;
        }
        auto r = run_cmd({"age-keygen"}, 4000);
        if (r.code != 0) {
            std::cout << json({{"ok", false}, {"mode", "age"}, {"error", "age-keygen failed"}}).dump() << '\n';
            return 1;
        }
        std::string pub, priv;
        StrWiper pw(priv);
        size_t pos = 0;
        while (pos < r.out.size()) {
            size_t nl = r.out.find('\n', pos);
            std::string_view line = trim_sv(nl == std::string::npos ? std::string_view(r.out).substr(pos) : std::string_view(r.out).substr(pos, nl - pos));
            pos = (nl == std::string::npos) ? r.out.size() : nl + 1;
            if (line.starts_with("# public key:")) pub = std::string(trim_sv(line.substr(13)));
            else if (line.starts_with("AGE-SECRET-KEY-")) priv = std::string(line);
        }
        wipe_str(r.out);
        std::cout << json({{"ok", true}, {"mode", "age"}, {"pub", pub}, {"priv", priv}}).dump() << '\n';
        return 0;
    }

    // WireGuard X25519 keypair + PSK
    if (which_exists("wg")) {
        auto gk = run_cmd({"wg", "genkey"}, 3000);
        StrWiper gw(gk.out);
        if (gk.code == 0) {
            std::string priv = std::string(trim_sv(gk.out));
            StrWiper pw(priv);
            auto pk = run_cmd({"wg", "pubkey"}, 3000, priv + "\n");
            auto psk = run_cmd({"wg", "genpsk"}, 3000);
            StrWiper pskw(psk.out);
            std::cout << json({
                {"ok", pk.code == 0},
                {"mode", "wg"},
                {"priv", priv},
                {"pub", std::string(trim_sv(pk.out))},
                {"psk", std::string(trim_sv(psk.out))},
                {"nativeFallback", false}
            }).dump() << '\n';
            return 0;
        }
    }

    // Native OpenSSL RFC 7748 X25519 WireGuard keypair (zero external dependency!)
    EVP_PKEY_CTX* pctx = EVP_PKEY_CTX_new_id(EVP_PKEY_X25519, nullptr);
    EVP_PKEY* pkey = nullptr;
    bool gen_ok = false;
    std::vector<uint8_t> raw_priv(32), raw_pub(32), raw_psk(32);
    BytesWiper w1(raw_priv), w2(raw_pub), w3(raw_psk);
    if (pctx && EVP_PKEY_keygen_init(pctx) == 1 && EVP_PKEY_keygen(pctx, &pkey) == 1 && pkey) {
        size_t priv_len = 32, pub_len = 32;
        if (EVP_PKEY_get_raw_private_key(pkey, raw_priv.data(), &priv_len) == 1 &&
            EVP_PKEY_get_raw_public_key(pkey, raw_pub.data(), &pub_len) == 1) {
            gen_ok = true;
        }
    }
    if (pkey) EVP_PKEY_free(pkey);
    if (pctx) EVP_PKEY_CTX_free(pctx);

    if (!gen_ok) {
        std::cout << json({{"ok", false}, {"mode", "wg"}, {"error", "X25519 keygen failed"}}).dump() << '\n';
        return 1;
    }
    fill_random(raw_psk.data(), raw_psk.size());
    std::string priv_b64 = base64_encode(raw_priv.data(), raw_priv.size(), false);
    std::string pub_b64 = base64_encode(raw_pub.data(), raw_pub.size(), false);
    std::string psk_b64 = base64_encode(raw_psk.data(), raw_psk.size(), false);
    StrWiper pw1(priv_b64), pw2(psk_b64);

    std::cout << json({
        {"ok", true},
        {"mode", "wg"},
        {"priv", priv_b64},
        {"pub", pub_b64},
        {"psk", psk_b64},
        {"nativeFallback", true}
    }).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 5. --totp-stdin (Native RFC 6238 Base32 + HMAC-SHA1/SHA256)
// ---------------------------------------------------------------------------
std::vector<uint8_t> base32_decode(std::string_view input) {
    std::vector<uint8_t> out;
    uint32_t buffer = 0;
    int bits_left = 0;
    for (unsigned char c : input) {
        if (c == ' ' || c == '-' || c == '=' || c == '\t' || c == '\r' || c == '\n') continue;
        int val = -1;
        if (c >= 'A' && c <= 'Z') val = c - 'A';
        else if (c >= 'a' && c <= 'z') val = c - 'a';
        else if (c >= '2' && c <= '7') val = 26 + (c - '2');
        else continue;
        buffer = (buffer << 5) | static_cast<uint32_t>(val);
        bits_left += 5;
        if (bits_left >= 8) {
            bits_left -= 8;
            out.push_back(static_cast<uint8_t>((buffer >> bits_left) & 0xFF));
        }
    }
    return out;
}

std::string extract_query_param(std::string_view uri, std::string_view key) {
    size_t q = uri.find('?');
    if (q == std::string_view::npos) return {};
    std::string_view qs = uri.substr(q + 1);
    while (!qs.empty()) {
        size_t amp = qs.find('&');
        std::string_view pair = (amp == std::string_view::npos) ? qs : qs.substr(0, amp);
        size_t eq = pair.find('=');
        if (eq != std::string_view::npos) {
            if (to_lower_ascii(pair.substr(0, eq)) == to_lower_ascii(key)) {
                return std::string(pair.substr(eq + 1));
            }
        }
        if (amp == std::string_view::npos) break;
        qs.remove_prefix(amp + 1);
    }
    return {};
}

bool compute_totp(std::string_view raw_secret, int digits, int period, std::string_view algo,
                  std::string& out_code, int& out_rem) {
    std::string secret(raw_secret);
    StrWiper sw(secret);
    if (secret.rfind("otpauth://", 0) == 0) {
        std::string s = extract_query_param(secret, "secret");
        std::string d = extract_query_param(secret, "digits");
        std::string p = extract_query_param(secret, "period");
        std::string a = extract_query_param(secret, "algorithm");
        if (!d.empty()) digits = std::clamp(std::atoi(d.c_str()), 6, 8);
        if (!p.empty()) period = std::clamp(std::atoi(p.c_str()), 10, 120);
        if (!a.empty()) algo = a;
        secret = s;
    }

    auto key = base32_decode(secret);
    BytesWiper kw(key);
    if (key.empty()) return false;

    std::time_t now = std::time(nullptr);
    uint64_t counter = static_cast<uint64_t>(now / period);
    out_rem = period - static_cast<int>(now % period);

    uint8_t msg[8];
    for (int i = 7; i >= 0; --i) {
        msg[i] = static_cast<uint8_t>(counter & 0xFF);
        counter >>= 8;
    }

    const EVP_MD* md = (to_lower_ascii(algo) == "sha256") ? EVP_sha256() : EVP_sha1();
    uint8_t hash[EVP_MAX_MD_SIZE];
    unsigned int hlen = 0;
    HMAC(md, key.data(), static_cast<int>(key.size()), msg, sizeof(msg), hash, &hlen);

    if (hlen < 20) return false;
    size_t offset = hash[hlen - 1] & 0x0F;
    uint32_t bin = ((static_cast<uint32_t>(hash[offset]) & 0x7F) << 24) |
                   ((static_cast<uint32_t>(hash[offset + 1]) & 0xFF) << 16) |
                   ((static_cast<uint32_t>(hash[offset + 2]) & 0xFF) << 8) |
                   (static_cast<uint32_t>(hash[offset + 3]) & 0xFF);
    ::explicit_bzero(hash, sizeof(hash));

    uint32_t mod = 1;
    for (int i = 0; i < digits; ++i) mod *= 10;
    uint32_t num = bin % mod;
    out_code = std::to_string(num);
    while (static_cast<int>(out_code.size()) < digits) out_code.insert(out_code.begin(), '0');
    return true;
}

int cmd_totp_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    std::string secret;
    StrWiper sw(secret);
    int digits = 6;
    int period = 30;
    std::string algo = "SHA1";

    std::string_view tr = trim_sv(input);
    if (!tr.empty() && tr.front() == '{') {
        try {
            auto j = json::parse(tr);
            secret = j.value("secret", std::string{});
            digits = std::clamp(j.value("digits", 6), 6, 8);
            period = std::clamp(j.value("period", 30), 10, 120);
            algo = j.value("algo", std::string("SHA1"));
        } catch (...) {}
    } else {
        secret = std::string(tr);
    }

    std::string code;
    int rem = 30;
    if (!compute_totp(secret, digits, period, algo, code, rem)) {
        std::cout << json({{"ok", false}, {"error", "Invalid Base32 TOTP secret"}}).dump() << '\n';
        return 1;
    }

    std::cout << json({{"ok", true}, {"code", code}, {"remainingSec", rem}, {"period", period}}).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 6. --copy-secret-stdin [ttlSec=20] + --wipe-clip
// ---------------------------------------------------------------------------
void kill_old_clip_watcher() {
    std::string ppath = clip_pid_path();
    std::ifstream f(ppath);
    long long raw = 0;
    if ((f >> raw) && raw > 1) {
        pid_t pid = static_cast<pid_t>(raw);
        std::ifstream cf("/proc/" + std::to_string(pid) + "/comm");
        std::string comm;
        if (std::getline(cf, comm) && trim_sv(comm).starts_with("vault_helper")) {
            ::kill(pid, SIGTERM);
        }
    }
    ::unlink(ppath.c_str());
}

int cmd_wipe_clip() {
    kill_old_clip_watcher();
    if (which_exists("wl-copy")) {
        run_cmd({"wl-copy", "--clear"}, 1500, {}, false);
    }
    std::cout << json({{"ok", true}, {"wiped", true}}).dump() << '\n';
    return 0;
}

int cmd_copy_secret_stdin(int default_ttl) {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    if (!which_exists("wl-copy")) {
        std::cout << json({{"ok", false}, {"error", "wl-copy not installed"}}).dump() << '\n';
        return 1;
    }

    std::string secret;
    StrWiper sw(secret);
    int ttl = default_ttl;

    std::string_view tr = trim_sv(input);
    if (!tr.empty() && tr.front() == '{') {
        try {
            auto j = json::parse(tr);
            if (j.contains("secret") && j["secret"].is_string()) {
                secret = j["secret"].get<std::string>();
                ttl = j.value("ttl", default_ttl);
            } else {
                secret = input;
            }
        } catch (...) {
            secret = input;
        }
    } else {
        secret = input;
    }

    if (secret.empty()) {
        std::cout << json({{"ok", false}, {"error", "Empty secret"}}).dump() << '\n';
        return 1;
    }
    ttl = std::clamp(ttl, 5, 300);

    std::string expected_hash = sha256_hex(secret);
    kill_old_clip_watcher();

    // wl-copy --sensitive sets x-kde-passwordManagerHint so ClipboardHistory skips it
    auto cr = run_cmd({"wl-copy", "--sensitive", "--trim-newline"}, 2000, secret, false);
    if (cr.code != 0) {
        // Fallback without --sensitive on older wl-clipboard
        cr = run_cmd({"wl-copy", "--trim-newline"}, 2000, secret, false);
    }
    wipe_str(secret);
    if (cr.code != 0) {
        std::cout << json({{"ok", false}, {"error", "wl-copy failed"}}).dump() << '\n';
        return 1;
    }

    // Detached double-fork TTL clipboard cleaner (only clears if SHA-256 still matches!)
    pid_t p1 = ::fork();
    if (p1 == 0) {
        ::setsid();
        pid_t p2 = ::fork();
        if (p2 < 0) ::_exit(1);
        if (p2 > 0) ::_exit(0);

        int devnull = ::open("/dev/null", O_RDWR);
        if (devnull >= 0) {
            ::dup2(devnull, STDIN_FILENO);
            ::dup2(devnull, STDOUT_FILENO);
            ::dup2(devnull, STDERR_FILENO);
            if (devnull > 2) ::close(devnull);
        }

        // Write watcher PID
        int pfd = ::open(clip_pid_path().c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
        if (pfd >= 0) {
            std::string ps = std::to_string(getpid()) + "\n";
            ssize_t ignored = ::write(pfd, ps.data(), ps.size());
            (void)ignored;
            ::close(pfd);
        }

        auto end_t = SteadyClock::now() + std::chrono::seconds(ttl);
        while (SteadyClock::now() < end_t) {
            ::poll(nullptr, 0, 250);
        }

        if (which_exists("wl-paste")) {
            auto pr = run_cmd({"wl-paste", "--no-newline"}, 1200, {}, true);
            std::string cur_hash = sha256_hex(pr.out);
            wipe_str(pr.out);
            if (pr.code == 0 && cur_hash == expected_hash) {
                run_cmd({"wl-copy", "--clear"}, 1500, {}, false);
            }
        }
        ::unlink(clip_pid_path().c_str());
        ::_exit(0);
    }
    if (p1 > 0) {
        int st = 0;
        while (::waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
    }

    std::cout << json({{"ok", true}, {"ttlSec", ttl}}).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 7. --autotype-stdin (wtype via stdin `-`, 0 secrets in argv!)
// ---------------------------------------------------------------------------
int cmd_autotype_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    if (!which_exists("wtype")) {
        std::cout << json({{"ok", false}, {"error", "wtype not installed (sudo pacman -S wtype)"}}).dump() << '\n';
        return 1;
    }

    std::string user, pass, mode = "pass";
    StrWiper uw(user), pw(pass);
    bool press_enter = false;
    int delay_ms = 180;

    try {
        auto j = json::parse(input);
        user = j.value("user", std::string{});
        pass = j.value("pass", std::string{});
        mode = j.value("mode", std::string("pass"));
        press_enter = j.value("pressEnter", false);
        delay_ms = std::clamp(j.value("delayMs", 180), 50, 1200);
    } catch (...) {
        std::cout << json({{"ok", false}, {"error", "Invalid JSON for autotype"}}).dump() << '\n';
        return 1;
    }

    ::poll(nullptr, 0, delay_ms);

    if (mode == "user_pass" && !user.empty()) {
        auto r1 = run_cmd({"wtype", "-"}, 3000, user, false);
        if (r1.code != 0) {
            std::cout << json({{"ok", false}, {"error", "wtype failed on username"}}).dump() << '\n';
            return 1;
        }
        run_cmd({"wtype", "-k", "Tab"}, 2000, {}, false);
        ::poll(nullptr, 0, 40);
    }
    if (!pass.empty()) {
        auto r2 = run_cmd({"wtype", "-"}, 3000, pass, false);
        if (r2.code != 0) {
            std::cout << json({{"ok", false}, {"error", "wtype failed on password"}}).dump() << '\n';
            return 1;
        }
    }
    if (press_enter) {
        run_cmd({"wtype", "-k", "Return"}, 2000, {}, false);
    }

    std::cout << json({{"ok", true}}).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 8. --kpxc-search-stdin & --kpxc-save-stdin (Secret Service + keepassxc-cli)
// ---------------------------------------------------------------------------
json search_secret_service(std::string_view query) {
    json entries = json::array();
    if (!which_exists("secret-tool")) return entries;

    auto r = run_cmd({"secret-tool", "search", "--all", "service", "devx-vault"}, 2500, {}, true);
    StrWiper rw(r.out);
    if (r.code != 0 && trim_sv(r.out).empty()) return entries;

    struct SsItem {
        std::string title, username, url, group, secret, totp_uri, notes;
    };
    std::vector<SsItem> items;
    SsItem cur;
    bool has_cur = false;

    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos)
            ? std::string_view(r.out).substr(pos)
            : std::string_view(r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? r.out.size() : nl + 1;
        std::string_view tr = trim_sv(line);
        if (tr.empty()) continue;

        if (tr.starts_with("[/") && tr.ends_with("]")) {
            if (has_cur) items.push_back(std::move(cur));
            cur = SsItem{};
            has_cur = true;
            continue;
        }
        if (!has_cur) continue;
        size_t eq = tr.find('=');
        if (eq == std::string_view::npos) continue;
        std::string_view k = trim_sv(tr.substr(0, eq));
        std::string_view v = trim_sv(tr.substr(eq + 1));
        if (k == "label" && cur.title.empty()) cur.title = std::string(v);
        else if (k == "attribute.title") cur.title = std::string(v);
        else if (k == "attribute.username") cur.username = std::string(v);
        else if (k == "attribute.url") cur.url = std::string(v);
        else if (k == "attribute.group") cur.group = std::string(v);
        else if (k == "attribute.notes") cur.notes = std::string(v);
        else if (k == "secret") cur.secret = std::string(v);
    }
    if (has_cur) items.push_back(std::move(cur));

    for (auto& it : items) {
        bool match = query.empty() ||
                     icontains(it.title, query) ||
                     icontains(it.username, query) ||
                     icontains(it.url, query) ||
                     icontains(it.group, query);
        if (match) {
            std::string totp_code;
            int totp_rem = 30;
            bool has_totp = false;
            if (!it.notes.empty() && icontains(it.notes, "otpauth://")) {
                has_totp = compute_totp(it.notes, 6, 30, "SHA1", totp_code, totp_rem);
            }
            entries.push_back({
                {"title", it.title},
                {"username", it.username},
                {"url", it.url},
                {"group", it.group.empty() ? "VaultLab" : it.group},
                {"password", it.secret},
                {"hasTotp", has_totp},
                {"totp", totp_code},
                {"totpRem", totp_rem},
                {"source", "secret-service"}
            });
        }
        wipe_str(it.secret);
    }
    return entries;
}

int cmd_kpxc_search_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    json cfg = json::object();
    try { if (!trim_sv(input).empty()) cfg = json::parse(input); } catch (...) {}

    std::string query = cfg.value("query", std::string{});
    std::string db_path = cfg.value("dbPath", std::string{});
    std::string key_file = cfg.value("keyFile", std::string{});
    std::string master_pw = cfg.value("masterPassword", std::string{});
    StrWiper mw(master_pw);

    json entries = json::array();
    std::string source_used = "secret-service";

    // Path 1: Direct .kdbx via keepassxc-cli when dbPath + (masterPassword or keyFile) provided
    if (!db_path.empty() && (!master_pw.empty() || !key_file.empty())) {
        if (!which_exists("keepassxc-cli")) {
            std::cout << json({{"ok", false}, {"error", "keepassxc-cli not installed"}}).dump() << '\n';
            return 1;
        }
        source_used = "kdbx";
        std::vector<std::string> lcmd = {"keepassxc-cli"};
        if (query.empty()) {
            lcmd.insert(lcmd.end(), {"ls", "-q", "-R", "-f"});
        } else {
            lcmd.insert(lcmd.end(), {"search", "-q"});
        }
        if (!key_file.empty()) { lcmd.push_back("-k"); lcmd.push_back(key_file); }
        if (master_pw.empty()) lcmd.push_back("--no-password");
        lcmd.push_back(db_path);
        if (!query.empty()) lcmd.push_back(query);

        std::string pw_stdin = master_pw.empty() ? std::string{} : (master_pw + "\n");
        StrWiper psw(pw_stdin);
        auto lr = run_cmd(lcmd, 8000, pw_stdin, true);
        if (lr.code != 0) {
            std::string err = std::string(trim_sv(lr.err));
            if (err.empty()) err = "Failed to unlock .kdbx (check master password / key file)";
            std::cout << json({{"ok", false}, {"source", "kdbx"}, {"error", err.substr(0, 140)}, {"entries", json::array()}}).dump() << '\n';
            return 1;
        }

        // Collect up to 24 matching entry paths (skip groups ending in '/')
        std::vector<std::string> paths;
        size_t pos = 0;
        while (pos < lr.out.size() && paths.size() < 24) {
            size_t nl = lr.out.find('\n', pos);
            std::string_view line = trim_sv(nl == std::string::npos ? std::string_view(lr.out).substr(pos) : std::string_view(lr.out).substr(pos, nl - pos));
            pos = (nl == std::string::npos) ? lr.out.size() : nl + 1;
            if (line.empty() || line.back() == '/') continue;
            if (line.front() == '/') line.remove_prefix(1);
            paths.emplace_back(line);
        }

        for (const auto& ep : paths) {
            std::vector<std::string> scmd = {"keepassxc-cli", "show", "-q", "-s"};
            if (!key_file.empty()) { scmd.push_back("-k"); scmd.push_back(key_file); }
            if (master_pw.empty()) scmd.push_back("--no-password");
            scmd.insert(scmd.end(), {"-a", "Title", "-a", "UserName", "-a", "Password", "-a", "URL", db_path, ep});
            auto sr = run_cmd(scmd, 4000, pw_stdin, true);
            StrWiper srw(sr.out);
            if (sr.code != 0) continue;

            std::vector<std::string> lines;
            size_t lp = 0;
            while (lp <= sr.out.size() && lines.size() < 4) {
                size_t nl = sr.out.find('\n', lp);
                if (nl == std::string::npos) {
                    lines.push_back(sr.out.substr(lp));
                    break;
                }
                lines.push_back(sr.out.substr(lp, nl - lp));
                lp = nl + 1;
            }
            while (lines.size() < 4) lines.emplace_back();

            // Check TOTP if present
            std::vector<std::string> tcmd = {"keepassxc-cli", "show", "-q", "-t"};
            if (!key_file.empty()) { tcmd.push_back("-k"); tcmd.push_back(key_file); }
            if (master_pw.empty()) tcmd.push_back("--no-password");
            tcmd.push_back(db_path);
            tcmd.push_back(ep);
            auto tr = run_cmd(tcmd, 2500, pw_stdin, true);
            std::string totp_code = (tr.code == 0) ? std::string(trim_sv(tr.out)) : std::string{};
            bool has_totp = !totp_code.empty() && std::isdigit(static_cast<unsigned char>(totp_code[0]));
            int totp_rem = 30 - static_cast<int>(std::time(nullptr) % 30);

            std::string group;
            size_t slash = ep.rfind('/');
            if (slash != std::string::npos) group = ep.substr(0, slash);

            entries.push_back({
                {"title", lines[0].empty() ? ep : lines[0]},
                {"username", lines[1]},
                {"password", lines[2]},
                {"url", lines[3]},
                {"group", group.empty() ? "Root" : group},
                {"path", ep},
                {"hasTotp", has_totp},
                {"totp", has_totp ? totp_code : ""},
                {"totpRem", totp_rem},
                {"source", "kdbx"}
            });
            wipe_str(lines[2]);
        }
    } else {
        // Path 2: Freedesktop Secret Service (KeePassXC unlocked with Secret Service integration)
        entries = search_secret_service(query);
    }

    std::cout << json({
        {"ok", true},
        {"source", source_used},
        {"activeWindow", query_hypr_active_window()},
        {"entries", entries}
    }).dump() << '\n';
    return 0;
}

int cmd_kpxc_save_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    json cfg;
    try { cfg = json::parse(input); } catch (...) {
        std::cout << json({{"ok", false}, {"error", "Invalid JSON"}}).dump() << '\n';
        return 1;
    }

    std::string title = std::string(trim_sv(cfg.value("title", std::string{})));
    std::string group = std::string(trim_sv(cfg.value("group", std::string("VaultLab"))));
    std::string username = std::string(trim_sv(cfg.value("username", std::string{})));
    std::string url = std::string(trim_sv(cfg.value("url", std::string{})));
    std::string notes = cfg.value("notes", std::string{});
    std::string password = cfg.value("password", std::string{});
    std::string db_path = cfg.value("dbPath", std::string{});
    std::string key_file = cfg.value("keyFile", std::string{});
    std::string master_pw = cfg.value("masterPassword", std::string{});
    StrWiper pw1(password), pw2(master_pw);

    if (title.empty() || password.empty()) {
        std::cout << json({{"ok", false}, {"error", "Title and password are required"}}).dump() << '\n';
        return 1;
    }

    // Path 1: Direct .kdbx via keepassxc-cli (stdin carries master password + entry password)
    if (!db_path.empty() && (!master_pw.empty() || !key_file.empty())) {
        if (!which_exists("keepassxc-cli")) {
            std::cout << json({{"ok", false}, {"error", "keepassxc-cli not installed"}}).dump() << '\n';
            return 1;
        }
        std::string entry_path = (!group.empty() && group != "Root") ? (group + "/" + title) : title;
        std::vector<std::string> cmd = {"keepassxc-cli", "add", "-q"};
        if (!key_file.empty()) { cmd.push_back("-k"); cmd.push_back(key_file); }
        if (master_pw.empty()) cmd.push_back("--no-password");
        if (!username.empty()) { cmd.push_back("-u"); cmd.push_back(username); }
        if (!url.empty()) { cmd.push_back("--url"); cmd.push_back(url); }
        cmd.push_back("-p");
        cmd.push_back(db_path);
        cmd.push_back(entry_path);

        // keepassxc-cli add -p prompts for DB password (if not --no-password), then entry password
        std::string stdin_payload;
        StrWiper spw(stdin_payload);
        if (!master_pw.empty()) stdin_payload += master_pw + "\n";
        stdin_payload += password + "\n";

        auto r = run_cmd(cmd, 8000, stdin_payload, true);
        if (r.code != 0) {
            std::string err = std::string(trim_sv(r.err));
            if (err.empty()) err = "keepassxc-cli add failed";
            std::cout << json({{"ok", false}, {"error", err.substr(0, 140)}}).dump() << '\n';
            return 1;
        }
        std::cout << json({{"ok", true}, {"source", "kdbx"}, {"entry", entry_path}}).dump() << '\n';
        return 0;
    }

    // Path 2: Freedesktop Secret Service (KeePassXC Secret Service)
    if (!which_exists("secret-tool")) {
        std::cout << json({{"ok", false}, {"error", "secret-tool not installed (sudo pacman -S libsecret)"}}).dump() << '\n';
        return 1;
    }

    std::vector<std::string> cmd = {
        "secret-tool", "store",
        "--label=DevX VaultLab: " + title,
        "service", "devx-vault",
        "title", title,
        "group", group.empty() ? "VaultLab" : group
    };
    if (!username.empty()) { cmd.push_back("username"); cmd.push_back(username); }
    if (!url.empty()) { cmd.push_back("url"); cmd.push_back(url); }
    if (!notes.empty()) { cmd.push_back("notes"); cmd.push_back(notes.substr(0, 240)); }

    auto r = run_cmd(cmd, 5000, password, true);
    if (r.code != 0) {
        std::string err = std::string(trim_sv(r.err));
        if (err.empty()) err = "Unlock KeePassXC with Secret Service enabled (or provide .kdbx)";
        std::cout << json({{"ok", false}, {"error", err.substr(0, 140)}}).dump() << '\n';
        return 1;
    }

    std::cout << json({{"ok", true}, {"source", "secret-service"}, {"entry", title}}).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 9. --audit-stdin (Local pattern analysis + optional HIBP k-Anonymity)
// ---------------------------------------------------------------------------
int cmd_audit_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    std::string pw;
    StrWiper pww(pw);
    bool check_hibp = false;

    std::string_view tr = trim_sv(input);
    if (!tr.empty() && tr.front() == '{') {
        try {
            auto j = json::parse(tr);
            pw = j.value("password", std::string{});
            check_hibp = j.value("checkHibp", false);
        } catch (...) {
            pw = std::string(tr);
        }
    } else {
        pw = std::string(tr);
    }

    if (pw.empty()) {
        std::cout << json({{"ok", false}, {"error", "Empty password"}}).dump() << '\n';
        return 1;
    }

    double bits = estimate_string_entropy(pw);
    json issues = json::array();
    int penalty = 0;

    if (pw.size() < 12) {
        issues.push_back("Short length (< 12 characters)");
        penalty += 25;
    }

    // Repeats (3+ identical chars)
    for (size_t i = 2; i < pw.size(); ++i) {
        if (pw[i] == pw[i - 1] && pw[i] == pw[i - 2]) {
            issues.push_back("Contains repeated characters (e.g. aaa / 111)");
            penalty += 15;
            break;
        }
    }

    // Sequential runs (abcd / 1234)
    for (size_t i = 3; i < pw.size(); ++i) {
        int d1 = pw[i - 2] - pw[i - 3];
        int d2 = pw[i - 1] - pw[i - 2];
        int d3 = pw[i] - pw[i - 1];
        if ((d1 == 1 && d2 == 1 && d3 == 1) || (d1 == -1 && d2 == -1 && d3 == -1)) {
            issues.push_back("Contains sequential run (e.g. 1234 / abcd)");
            penalty += 18;
            break;
        }
    }

    // Keyboard walks (QWERTY + Russian ЙЦУКЕН)
    std::string low = to_lower_ascii(pw);
    StrWiper lw(low);
    static constexpr const char* kWalks[] = {
        "qwerty", "asdfgh", "zxcvbn", "qwertz", "azerty", "1qaz2wsx",
        "йцукен", "фывапр", "ячсмит"
    };
    for (const char* w : kWalks) {
        if (low.find(w) != std::string::npos || pw.find(w) != std::string::npos) {
            issues.push_back("Keyboard row pattern detected (qwerty/йцукен)");
            penalty += 22;
            break;
        }
    }

    // Common weak tokens
    static constexpr const char* kCommon[] = {
        "password", "admin", "welcome", "letmein", "iloveyou", "dragon", "monkey", "shadow", "master", "root"
    };
    for (const char* cw : kCommon) {
        if (low.find(cw) != std::string::npos) {
            issues.push_back("Contains common dictionary word");
            penalty += 25;
            break;
        }
    }

    // Year / date pattern (1950-2039)
    for (size_t i = 0; i + 4 <= pw.size(); ++i) {
        if (std::isdigit(static_cast<unsigned char>(pw[i])) &&
            std::isdigit(static_cast<unsigned char>(pw[i + 1])) &&
            std::isdigit(static_cast<unsigned char>(pw[i + 2])) &&
            std::isdigit(static_cast<unsigned char>(pw[i + 3]))) {
            int yr = std::atoi(pw.substr(i, 4).c_str());
            if (yr >= 1950 && yr <= 2039) {
                issues.push_back("Contains year/date pattern (" + pw.substr(i, 4) + ")");
                penalty += 10;
                break;
            }
        }
    }

    long long hibp_count = -1;
    bool hibp_checked = false;
    std::string hibp_err;
    if (check_hibp) {
        if (!which_exists("curl")) {
            hibp_err = "curl not installed";
        } else {
            // k-Anonymity: ONLY first 5 hex chars of SHA-1 leave this machine!
            std::string sha1 = sha1_hex_upper(pw);
            std::string prefix = sha1.substr(0, 5);
            std::string suffix = sha1.substr(5);
            std::string url = "https://api.pwnedpasswords.com/range/" + prefix;
            auto hr = run_cmd({"curl", "-fsSL", "--max-time", "5", "-H", "Add-Padding: true", url}, 6000, {}, true);
            if (hr.code == 0) {
                hibp_checked = true;
                hibp_count = 0;
                size_t pos = 0;
                while (pos < hr.out.size()) {
                    size_t nl = hr.out.find('\n', pos);
                    std::string_view line = trim_sv(nl == std::string::npos ? std::string_view(hr.out).substr(pos) : std::string_view(hr.out).substr(pos, nl - pos));
                    pos = (nl == std::string::npos) ? hr.out.size() : nl + 1;
                    size_t col = line.find(':');
                    if (col != std::string_view::npos && line.substr(0, col) == suffix) {
                        hibp_count = std::atoll(std::string(line.substr(col + 1)).c_str());
                        break;
                    }
                }
                if (hibp_count > 0) {
                    issues.push_back("BREACHED in HaveIBeenPwned (" + std::to_string(hibp_count) + " leaks!)");
                    penalty += 60;
                }
            } else {
                hibp_err = "HIBP network request failed";
            }
        }
    }

    double eff_bits = std::max(0.0, bits - static_cast<double>(penalty) * 0.6);
    StrengthInfo st = classify_entropy(eff_bits);
    int score = std::clamp(static_cast<int>(std::round(std::min(100.0, (eff_bits / 100.0) * 100.0))), 0, 100);
    if (hibp_count > 0) {
        score = std::min(score, 10);
        st.tier = "weak";
    }

    std::cout << json({
        {"ok", true},
        {"length", pw.size()},
        {"entropyBits", st.bits},
        {"strength", st.tier},
        {"crackTime", st.crack_time},
        {"score", score},
        {"issues", issues},
        {"hibpChecked", hibp_checked},
        {"hibpCount", hibp_count},
        {"hibpError", hibp_err}
    }).dump() << '\n';
    return 0;
}

// ---------------------------------------------------------------------------
// 10. --qr-stdin (QR matrix via qrencode reading stdin -> JSON rows for Canvas)
// ---------------------------------------------------------------------------
int cmd_qr_stdin() {
    std::string input((std::istreambuf_iterator<char>(std::cin)), std::istreambuf_iterator<char>());
    StrWiper iw(input);

    if (!which_exists("qrencode")) {
        std::cout << json({{"ok", false}, {"error", "qrencode not installed (sudo pacman -S qrencode)"}}).dump() << '\n';
        return 1;
    }

    std::string payload;
    StrWiper pw(payload);
    std::string_view tr = trim_sv(input);
    if (!tr.empty() && tr.front() == '{') {
        try {
            auto j = json::parse(tr);
            payload = j.value("text", std::string{});
        } catch (...) {
            payload = std::string(tr);
        }
    } else {
        payload = std::string(tr);
    }

    if (payload.empty()) {
        std::cout << json({{"ok", false}, {"error", "Empty QR payload"}}).dump() << '\n';
        return 1;
    }

    // qrencode -t ASCII -m 0 -o - outputs two chars per module ("##" = black, "  " = white)
    auto r = run_cmd({"qrencode", "-t", "ASCII", "-m", "0", "-o", "-"}, 3000, payload, true);
    if (r.code != 0 || r.out.empty()) {
        std::cout << json({{"ok", false}, {"error", "qrencode failed"}}).dump() << '\n';
        return 1;
    }

    json rows = json::array();
    size_t pos = 0;
    while (pos < r.out.size()) {
        size_t nl = r.out.find('\n', pos);
        std::string_view line = (nl == std::string::npos)
            ? std::string_view(r.out).substr(pos)
            : std::string_view(r.out).substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? r.out.size() : nl + 1;
        if (line.empty()) continue;
        std::string bits;
        bits.reserve(line.size() / 2);
        for (size_t i = 0; i + 1 < line.size(); i += 2) {
            bits.push_back(line[i] == '#' ? '1' : '0');
        }
        if (!bits.empty()) rows.push_back(bits);
    }

    std::cout << json({
        {"ok", !rows.empty()},
        {"size", rows.size()},
        {"rows", rows}
    }).dump() << '\n';
    return 0;
}

} // namespace

int main(int argc, char** argv) {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
    std::signal(SIGPIPE, SIG_IGN);

    if (argc < 2) {
        return cmd_status();
    }

    std::string_view cmd(argv[1]);
    if (cmd == "--status") return cmd_status();
    if (cmd == "--gen-stdin") return cmd_gen_stdin();
    if (cmd == "--gen-ssh-stdin") return cmd_gen_ssh_stdin();
    if (cmd == "--gen-wg") return cmd_gen_wg(argc >= 3 ? std::string_view(argv[2]) : std::string_view("wg"));
    if (cmd == "--totp-stdin") return cmd_totp_stdin();
    if (cmd == "--copy-secret-stdin") {
        int ttl = (argc >= 3) ? std::atoi(argv[2]) : 20;
        return cmd_copy_secret_stdin(ttl > 0 ? ttl : 20);
    }
    if (cmd == "--wipe-clip") return cmd_wipe_clip();
    if (cmd == "--autotype-stdin") return cmd_autotype_stdin();
    if (cmd == "--kpxc-search-stdin") return cmd_kpxc_search_stdin();
    if (cmd == "--kpxc-save-stdin") return cmd_kpxc_save_stdin();
    if (cmd == "--audit-stdin") return cmd_audit_stdin();
    if (cmd == "--qr-stdin") return cmd_qr_stdin();

    std::cout << json({{"ok", false}, {"error", "Unknown command: " + std::string(cmd)}}).dump() << '\n';
    return 1;
}
