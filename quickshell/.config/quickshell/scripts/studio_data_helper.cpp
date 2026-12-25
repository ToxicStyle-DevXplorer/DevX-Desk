// DevX Studio Suite — Native C++20 DataGrid & SchemaEditor Backend
// 1-to-1 replacement for studio_data.py with native libsqlite3, stdin JSON payloads,
// fast CSV/TSV/JSON streaming, atomic writes, and safe SQLite schema migrations.
#include <algorithm>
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
#include <iomanip>
#include <iostream>
#include <nlohmann/json.hpp>
#include <regex>
#include <set>
#include <sqlite3.h>
#include <sstream>
#include <string>
#include <unistd.h>
#include <unordered_map>
#include <unordered_set>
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
    fs::path fp = fs::weakly_canonical(fs::path(expand_user(p)), ec);
    if (ec) {
        fp = fs::absolute(fs::path(expand_user(p)), ec);
    }
    return fp.string();
}

static std::string to_lower_ascii(std::string s) {
    for (char& c : s) {
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + ('a' - 'A'));
    }
    return s;
}

static std::string to_upper_ascii(std::string s) {
    for (char& c : s) {
        if (c >= 'a' && c <= 'z') c = static_cast<char>(c - ('a' - 'A'));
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

static std::string qident(const std::string& name) {
    std::string out;
    out.reserve(name.size() + 4);
    out.push_back('"');
    for (char c : name) {
        if (c == '"') out += "\"\"";
        else out.push_back(c);
    }
    out.push_back('"');
    return out;
}

static std::string detect_kind(const std::string& path) {
    std::string base = to_lower_ascii(fs::path(path).filename().string());
    if (ends_with(base, ".db") || ends_with(base, ".sqlite") || ends_with(base, ".sqlite3")) return "sqlite";
    if (ends_with(base, ".tsv")) return "tsv";
    if (ends_with(base, ".csv")) return "csv";
    if (ends_with(base, ".json")) return "json";
    return "unknown";
}

static bool atomic_write_text(const std::string& path, const std::string& content, std::string& err) {
    try {
        fs::path target = fs::absolute(fs::path(expand_user(path)));
        fs::path parent = target.parent_path();
        if (!parent.empty()) fs::create_directories(parent);
        std::string tmpl = (parent / ".devx_data_XXXXXX").string();
        std::vector<char> buf(tmpl.begin(), tmpl.end());
        buf.push_back('\0');
        int fd = mkstemp(buf.data());
        if (fd < 0) {
            err = std::string("mkstemp failed: ") + std::strerror(errno);
            return false;
        }
        std::string tmp_path(buf.data());
        size_t written = 0;
        while (written < content.size()) {
            ssize_t n = write(fd, content.data() + written, content.size() - written);
            if (n < 0) {
                if (errno == EINTR) continue;
                err = std::string("write failed: ") + std::strerror(errno);
                close(fd);
                unlink(tmp_path.c_str());
                return false;
            }
            written += static_cast<size_t>(n);
        }
        fsync(fd);
        close(fd);
        std::error_code ec;
        fs::rename(tmp_path, target, ec);
        if (ec) {
            unlink(tmp_path.c_str());
            err = "rename failed: " + ec.message();
            return false;
        }
        return true;
    } catch (const std::exception& e) {
        err = e.what();
        return false;
    }
}

static std::string read_all_stdin() {
    std::ostringstream ss;
    ss << std::cin.rdbuf();
    return ss.str();
}

static std::string read_file_bytes(const std::string& path, bool& ok) {
    std::ifstream in(path, std::ios::binary);
    if (!in) { ok = false; return ""; }
    std::ostringstream ss;
    ss << in.rdbuf();
    ok = true;
    return ss.str();
}

// --- SQLite RAII Wrapper ---
struct SqliteDb {
    sqlite3* db = nullptr;
    ~SqliteDb() { if (db) sqlite3_close(db); }
    bool open_ro(const std::string& path, std::string& err) {
        int rc = sqlite3_open_v2(abs_path(path).c_str(), &db, SQLITE_OPEN_READONLY, nullptr);
        if (rc != SQLITE_OK) {
            err = db ? sqlite3_errmsg(db) : "sqlite3_open_v2 failed";
            return false;
        }
        sqlite3_busy_timeout(db, 5000);
        return true;
    }
    bool open_rw(const std::string& path, std::string& err, bool create = false) {
        int flags = SQLITE_OPEN_READWRITE | (create ? SQLITE_OPEN_CREATE : 0);
        int rc = sqlite3_open_v2(abs_path(path).c_str(), &db, flags, nullptr);
        if (rc != SQLITE_OK) {
            err = db ? sqlite3_errmsg(db) : "sqlite3_open_v2 failed";
            return false;
        }
        sqlite3_busy_timeout(db, 10000);
        return true;
    }
    bool exec(const std::string& sql, std::string& err) {
        char* emsg = nullptr;
        int rc = sqlite3_exec(db, sql.c_str(), nullptr, nullptr, &emsg);
        if (rc != SQLITE_OK) {
            err = emsg ? emsg : sqlite3_errmsg(db);
            if (emsg) sqlite3_free(emsg);
            return false;
        }
        return true;
    }
};

struct SqliteStmt {
    sqlite3_stmt* st = nullptr;
    ~SqliteStmt() { if (st) sqlite3_finalize(st); }
    bool prepare(sqlite3* db, const std::string& sql, std::string& err) {
        if (st) { sqlite3_finalize(st); st = nullptr; }
        int rc = sqlite3_prepare_v2(db, sql.c_str(), -1, &st, nullptr);
        if (rc != SQLITE_OK) {
            err = sqlite3_errmsg(db);
            return false;
        }
        return true;
    }
};

static json format_sqlite_cell(sqlite3_stmt* st, int col) {
    int t = sqlite3_column_type(st, col);
    if (t == SQLITE_NULL) {
        return {{"v", "NULL"}, {"isNull", true}, {"isBlob", false}, {"blobLen", 0}};
    }
    if (t == SQLITE_BLOB) {
        int n = sqlite3_column_bytes(st, col);
        return {{"v", "<BLOB " + std::to_string(n) + " bytes>"}, {"isNull", false}, {"isBlob", true}, {"blobLen", n}};
    }
    const unsigned char* txt = sqlite3_column_text(st, col);
    int n = sqlite3_column_bytes(st, col);
    return {{"v", txt ? std::string(reinterpret_cast<const char*>(txt), n) : ""}, {"isNull", false}, {"isBlob", false}, {"blobLen", 0}};
}

static json sqlite_col_to_json(sqlite3_stmt* st, int col) {
    int t = sqlite3_column_type(st, col);
    if (t == SQLITE_NULL) return nullptr;
    if (t == SQLITE_INTEGER) return sqlite3_column_int64(st, col);
    if (t == SQLITE_FLOAT) return sqlite3_column_double(st, col);
    if (t == SQLITE_BLOB) {
        int n = sqlite3_column_bytes(st, col);
        return "<BLOB " + std::to_string(n) + " bytes>";
    }
    const unsigned char* txt = sqlite3_column_text(st, col);
    int n = sqlite3_column_bytes(st, col);
    return txt ? std::string(reinterpret_cast<const char*>(txt), n) : "";
}

static void bind_json_val(sqlite3_stmt* st, int idx, const json& v) {
    if (v.is_null()) sqlite3_bind_null(st, idx);
    else if (v.is_boolean()) sqlite3_bind_int(st, idx, v.get<bool>() ? 1 : 0);
    else if (v.is_number_integer()) sqlite3_bind_int64(st, idx, v.get<int64_t>());
    else if (v.is_number_unsigned()) sqlite3_bind_int64(st, idx, static_cast<int64_t>(v.get<uint64_t>()));
    else if (v.is_number_float()) sqlite3_bind_double(st, idx, v.get<double>());
    else if (v.is_string()) {
        const std::string& s = v.get_ref<const std::string&>();
        sqlite3_bind_text(st, idx, s.c_str(), static_cast<int>(s.size()), SQLITE_TRANSIENT);
    } else {
        std::string s = v.dump();
        sqlite3_bind_text(st, idx, s.c_str(), static_cast<int>(s.size()), SQLITE_TRANSIENT);
    }
}

// --- Flat Table (CSV / TSV / JSON) ---
struct FlatCell {
    bool is_null = false;
    std::string str;
    json raw_json; // only for json mode
    bool has_raw = false;
};

struct FlatTable {
    std::vector<std::string> headers;
    std::vector<std::vector<FlatCell>> rows;
};

static void parse_delimited(const std::string& data, char delim, FlatTable& out) {
    std::vector<std::vector<std::string>> records;
    std::vector<std::string> row;
    std::string field;
    bool in_quotes = false;
    size_t i = 0, n = data.size();
    // Skip UTF-8 BOM
    if (n >= 3 && static_cast<unsigned char>(data[0]) == 0xEF &&
        static_cast<unsigned char>(data[1]) == 0xBB && static_cast<unsigned char>(data[2]) == 0xBF) {
        i = 3;
    }
    while (i < n) {
        char c = data[i];
        if (in_quotes) {
            if (c == '"') {
                if (i + 1 < n && data[i + 1] == '"') {
                    field.push_back('"');
                    i += 2;
                } else {
                    in_quotes = false;
                    ++i;
                }
            } else {
                field.push_back(c);
                ++i;
            }
        } else {
            if (c == '"' && field.empty()) {
                in_quotes = true;
                ++i;
            } else if (c == delim) {
                row.push_back(std::move(field));
                field.clear();
                ++i;
            } else if (c == '\r' || c == '\n') {
                if (c == '\r' && i + 1 < n && data[i + 1] == '\n') ++i;
                row.push_back(std::move(field));
                field.clear();
                records.push_back(std::move(row));
                row.clear();
                ++i;
            } else {
                field.push_back(c);
                ++i;
            }
        }
    }
    if (!field.empty() || !row.empty()) {
        row.push_back(std::move(field));
        records.push_back(std::move(row));
    }
    if (records.empty()) return;
    out.headers.reserve(records[0].size());
    for (size_t c = 0; c < records[0].size(); ++c) {
        out.headers.push_back(records[0][c].empty() ? ("col_" + std::to_string(c + 1)) : records[0][c]);
    }
    size_t col_n = out.headers.size();
    out.rows.reserve(records.size() > 1 ? records.size() - 1 : 0);
    for (size_t r = 1; r < records.size(); ++r) {
        std::vector<FlatCell> frow(col_n);
        for (size_t c = 0; c < col_n && c < records[r].size(); ++c) {
            frow[c].str = std::move(records[r][c]);
        }
        out.rows.push_back(std::move(frow));
    }
}

static bool load_flat_table(const std::string& path, const std::string& kind, FlatTable& out, std::string& err) {
    bool ok = false;
    std::string raw = read_file_bytes(path, ok);
    if (!ok) { err = "Не удалось прочитать файл"; return false; }
    if (kind == "csv" || kind == "tsv") {
        parse_delimited(raw, kind == "tsv" ? '\t' : ',', out);
        return true;
    }
    if (kind == "json") {
        try {
            json j = json::parse(raw);
            if (!j.is_array()) {
                err = "JSON должен быть массивом объектов для табличного вида";
                return false;
            }
            std::unordered_set<std::string> seen;
            for (const auto& item : j) {
                if (item.is_object()) {
                    for (auto it = item.begin(); it != item.end(); ++it) {
                        if (seen.insert(it.key()).second) out.headers.push_back(it.key());
                    }
                }
            }
            for (const auto& item : j) {
                if (!item.is_object()) continue;
                std::vector<FlatCell> frow;
                frow.reserve(out.headers.size());
                for (const auto& h : out.headers) {
                    FlatCell fc;
                    auto it = item.find(h);
                    if (it == item.end() || it->is_null()) {
                        fc.is_null = true;
                        fc.raw_json = nullptr;
                        fc.has_raw = true;
                    } else if (it->is_object() || it->is_array()) {
                        fc.str = it->dump();
                        fc.raw_json = fc.str;
                        fc.has_raw = true;
                    } else if (it->is_string()) {
                        fc.str = it->get<std::string>();
                        fc.raw_json = *it;
                        fc.has_raw = true;
                    } else {
                        fc.str = it->dump();
                        fc.raw_json = *it;
                        fc.has_raw = true;
                    }
                    frow.push_back(std::move(fc));
                }
                out.rows.push_back(std::move(frow));
            }
            return true;
        } catch (const std::exception& e) {
            err = e.what();
            return false;
        }
    }
    err = "Неподдерживаемый формат файла: " + kind;
    return false;
}

static std::string csv_escape(const std::string& s, char delim) {
    bool need_q = false;
    for (char c : s) {
        if (c == delim || c == '"' || c == '\n' || c == '\r') { need_q = true; break; }
    }
    if (!need_q) return s;
    std::string out;
    out.reserve(s.size() + 4);
    out.push_back('"');
    for (char c : s) {
        if (c == '"') out += "\"\"";
        else out.push_back(c);
    }
    out.push_back('"');
    return out;
}

static bool write_flat_table(const std::string& path, const std::string& kind,
                             const std::vector<std::string>& headers,
                             const std::vector<std::vector<FlatCell>>& rows, std::string& err) {
    if (kind == "csv" || kind == "tsv") {
        char delim = (kind == "tsv") ? '\t' : ',';
        std::string buf;
        buf.reserve(rows.size() * 64 + 256);
        for (size_t i = 0; i < headers.size(); ++i) {
            if (i) buf.push_back(delim);
            buf += csv_escape(headers[i], delim);
        }
        buf.push_back('\n');
        for (const auto& r : rows) {
            for (size_t i = 0; i < headers.size(); ++i) {
                if (i) buf.push_back(delim);
                if (i < r.size() && !r[i].is_null) buf += csv_escape(r[i].str, delim);
            }
            buf.push_back('\n');
        }
        return atomic_write_text(path, buf, err);
    }
    if (kind == "json") {
        json arr = json::array();
        for (const auto& r : rows) {
            json obj = json::object();
            for (size_t i = 0; i < headers.size(); ++i) {
                if (i >= r.size() || r[i].is_null) obj[headers[i]] = nullptr;
                else if (r[i].has_raw) obj[headers[i]] = r[i].raw_json;
                else obj[headers[i]] = r[i].str;
            }
            arr.push_back(std::move(obj));
        }
        return atomic_write_text(path, arr.dump(2) + "\n", err);
    }
    err = "Неподдерживаемый формат сохранения: " + kind;
    return false;
}

static json format_flat_cell(const FlatCell& fc) {
    if (fc.is_null) return {{"v", "NULL"}, {"isNull", true}, {"isBlob", false}, {"blobLen", 0}};
    return {{"v", fc.str}, {"isNull", false}, {"isBlob", false}, {"blobLen", 0}};
}

// =========================================================================
// DATAGRID COMMANDS
// =========================================================================
static json cmd_inspect(const std::string& path) {
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Файл не найден"}};
    std::string kind = detect_kind(ap);
    uint64_t fsz = fs::file_size(ap, ec);

    if (kind == "sqlite") {
        SqliteDb db;
        std::string err;
        if (!db.open_ro(ap, err)) return {{"ok", false}, {"error", err}};
        SqliteStmt st;
        if (!st.prepare(db.db,
                "SELECT name, type FROM sqlite_master "
                "WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite_%' "
                "ORDER BY CASE WHEN type='table' THEN 0 ELSE 1 END, name", err)) {
            return {{"ok", false}, {"error", err}};
        }
        std::vector<std::pair<std::string, std::string>> objs;
        while (sqlite3_step(st.st) == SQLITE_ROW) {
            const char* n = reinterpret_cast<const char*>(sqlite3_column_text(st.st, 0));
            const char* t = reinterpret_cast<const char*>(sqlite3_column_text(st.st, 1));
            objs.emplace_back(n ? n : "", t ? t : "table");
        }
        json tables = json::array();
        for (const auto& [name, tkind] : objs) {
            std::string qn = qident(name);
            int64_t cnt = 0;
            {
                SqliteStmt cst;
                std::string cerr;
                if (cst.prepare(db.db, "SELECT COUNT(*) FROM " + qn, cerr) && sqlite3_step(cst.st) == SQLITE_ROW) {
                    cnt = sqlite3_column_int64(cst.st, 0);
                }
            }
            json cols = json::array();
            {
                SqliteStmt pst;
                std::string perr;
                if (pst.prepare(db.db, "PRAGMA table_info(" + qn + ")", perr)) {
                    while (sqlite3_step(pst.st) == SQLITE_ROW) {
                        const char* cn = reinterpret_cast<const char*>(sqlite3_column_text(pst.st, 1));
                        const char* ct = reinterpret_cast<const char*>(sqlite3_column_text(pst.st, 2));
                        int nn = sqlite3_column_int(pst.st, 3);
                        json dflt = sqlite_col_to_json(pst.st, 4);
                        int pk = sqlite3_column_int(pst.st, 5);
                        cols.push_back({
                            {"name", cn ? cn : ""},
                            {"type", ct ? ct : ""},
                            {"notnull", nn != 0},
                            {"default", dflt},
                            {"pk", pk}
                        });
                    }
                }
            }
            tables.push_back({
                {"name", name},
                {"type", tkind},
                {"rowCount", cnt},
                {"columns", cols}
            });
        }
        return {
            {"ok", true},
            {"kind", "sqlite"},
            {"path", ap},
            {"size", fsz},
            {"tables", tables},
            {"defaultTable", tables.empty() ? "" : tables[0]["name"].get<std::string>()}
        };
    }

    if (kind == "csv" || kind == "tsv" || kind == "json") {
        FlatTable ft;
        std::string err;
        if (!load_flat_table(ap, kind, ft, err)) return {{"ok", false}, {"error", err}};
        json cols = json::array();
        for (const auto& h : ft.headers) {
            cols.push_back({{"name", h}, {"type", "TEXT"}, {"notnull", false}, {"default", nullptr}, {"pk", 0}});
        }
        std::string bname = fs::path(ap).filename().string();
        return {
            {"ok", true},
            {"kind", kind},
            {"path", ap},
            {"size", fsz},
            {"tables", json::array({{
                {"name", bname},
                {"type", kind},
                {"rowCount", ft.rows.size()},
                {"columns", cols}
            }})},
            {"defaultTable", bname}
        };
    }

    return {{"ok", false}, {"error", "Неподдерживаемый формат файла"}};
}

static json cmd_query_page(const std::string& path, const json& opts) {
    auto t0 = std::chrono::steady_clock::now();
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Файл не найден"}};
    std::string kind = detect_kind(ap);

    int offset = std::max(0, opts.value("offset", 0));
    int limit = std::clamp(opts.value("limit", 200), 1, 1000000);
    std::string sort_col = opts.value("sortCol", std::string(""));
    std::string sort_dir = (to_lower_ascii(opts.value("sortDir", std::string("asc"))) == "desc") ? "DESC" : "ASC";
    std::string global_search = trim(opts.value("globalSearch", std::string("")));
    json col_filters = opts.contains("colFilters") && opts["colFilters"].is_object() ? opts["colFilters"] : json::object();

    auto elapsed_ms = [&]() -> double {
        double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        return std::round(ms * 10.0) / 10.0;
    };

    if (kind == "sqlite") {
        std::string table = opts.value("table", std::string(""));
        SqliteDb db;
        std::string err;
        if (!db.open_ro(ap, err)) return {{"ok", false}, {"error", err}};

        if (table.empty()) {
            SqliteStmt fst;
            if (fst.prepare(db.db, "SELECT name FROM sqlite_master WHERE type IN ('table','view') AND name NOT LIKE 'sqlite_%' ORDER BY name LIMIT 1", err)
                && sqlite3_step(fst.st) == SQLITE_ROW) {
                const char* n = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 0));
                if (n) table = n;
            }
            if (table.empty()) {
                return {{"ok", true}, {"kind", "sqlite"}, {"table", ""}, {"columns", json::array()},
                        {"rows", json::array()}, {"totalRows", 0}, {"offset", 0}, {"limit", limit}, {"elapsedMs", 0}};
            }
        }

        bool is_view = false;
        {
            SqliteStmt tst;
            if (!tst.prepare(db.db, "SELECT type FROM sqlite_master WHERE name = ? AND type IN ('table','view')", err)) {
                return {{"ok", false}, {"error", err}};
            }
            sqlite3_bind_text(tst.st, 1, table.c_str(), -1, SQLITE_TRANSIENT);
            if (sqlite3_step(tst.st) != SQLITE_ROW) return {{"ok", false}, {"error", "Таблица не найдена: " + table}};
            const char* tp = reinterpret_cast<const char*>(sqlite3_column_text(tst.st, 0));
            is_view = (tp && std::string(tp) == "view");
        }

        std::string qn = qident(table);
        json columns = json::array();
        std::vector<std::string> col_names;
        std::unordered_map<std::string, int> col_idx_map;
        std::vector<std::pair<int, std::string>> pk_cols;
        {
            SqliteStmt pst;
            if (!pst.prepare(db.db, "PRAGMA table_info(" + qn + ")", err)) return {{"ok", false}, {"error", err}};
            while (sqlite3_step(pst.st) == SQLITE_ROW) {
                const char* cn = reinterpret_cast<const char*>(sqlite3_column_text(pst.st, 1));
                const char* ct = reinterpret_cast<const char*>(sqlite3_column_text(pst.st, 2));
                int nn = sqlite3_column_int(pst.st, 3);
                int pk = sqlite3_column_int(pst.st, 5);
                std::string cname = cn ? cn : "";
                col_idx_map[cname] = static_cast<int>(col_names.size());
                col_names.push_back(cname);
                columns.push_back({{"name", cname}, {"type", ct ? ct : ""}, {"pk", pk}, {"notnull", nn != 0}});
                if (pk) pk_cols.emplace_back(pk, cname);
            }
        }
        std::sort(pk_cols.begin(), pk_cols.end());
        std::vector<std::string> pk_names;
        for (const auto& p : pk_cols) pk_names.push_back(p.second);

        bool has_rowid = false;
        if (!is_view) {
            SqliteStmt rst;
            std::string rerr;
            if (rst.prepare(db.db, "SELECT _rowid_ FROM " + qn + " LIMIT 1", rerr)) has_rowid = true;
        }

        std::vector<std::string> where_parts;
        std::vector<std::string> params;
        if (!global_search.empty() && !col_names.empty()) {
            std::string like_val = "%" + global_search + "%";
            std::string or_sql = "(";
            for (size_t i = 0; i < col_names.size(); ++i) {
                if (i) or_sql += " OR ";
                or_sql += "CAST(" + qident(col_names[i]) + " AS TEXT) LIKE ?";
                params.push_back(like_val);
            }
            or_sql += ")";
            where_parts.push_back(std::move(or_sql));
        }
        for (auto it = col_filters.begin(); it != col_filters.end(); ++it) {
            if (!it->is_string()) continue;
            std::string fv = trim(it->get<std::string>());
            if (!fv.empty() && col_idx_map.count(it.key())) {
                where_parts.push_back("CAST(" + qident(it.key()) + " AS TEXT) LIKE ?");
                params.push_back("%" + fv + "%");
            }
        }

        std::string where_sql;
        if (!where_parts.empty()) {
            where_sql = " WHERE ";
            for (size_t i = 0; i < where_parts.size(); ++i) {
                if (i) where_sql += " AND ";
                where_sql += where_parts[i];
            }
        }

        int64_t total_rows = 0;
        {
            SqliteStmt cst;
            if (!cst.prepare(db.db, "SELECT COUNT(*) FROM " + qn + where_sql, err)) return {{"ok", false}, {"error", err}};
            for (size_t i = 0; i < params.size(); ++i)
                sqlite3_bind_text(cst.st, static_cast<int>(i + 1), params[i].c_str(), -1, SQLITE_TRANSIENT);
            if (sqlite3_step(cst.st) == SQLITE_ROW) total_rows = sqlite3_column_int64(cst.st, 0);
        }

        std::string order_sql;
        if (!sort_col.empty() && col_idx_map.count(sort_col)) {
            order_sql = " ORDER BY " + qident(sort_col) + " " + sort_dir;
        }

        std::string sel_cols;
        for (size_t i = 0; i < col_names.size(); ++i) {
            if (i) sel_cols += ", ";
            sel_cols += qident(col_names[i]);
        }
        std::string sql = has_rowid
            ? ("SELECT _rowid_, " + sel_cols + " FROM " + qn + where_sql + order_sql + " LIMIT ? OFFSET ?")
            : ("SELECT " + sel_cols + " FROM " + qn + where_sql + order_sql + " LIMIT ? OFFSET ?");

        json out_rows = json::array();
        if (!col_names.empty()) {
            SqliteStmt qst;
            if (!qst.prepare(db.db, sql, err)) return {{"ok", false}, {"error", err}};
            int p_idx = 1;
            for (const auto& p : params) sqlite3_bind_text(qst.st, p_idx++, p.c_str(), -1, SQLITE_TRANSIENT);
            sqlite3_bind_int(qst.st, p_idx++, limit);
            sqlite3_bind_int(qst.st, p_idx++, offset);

            int r_idx = 0;
            int col_off = has_rowid ? 1 : 0;
            while (sqlite3_step(qst.st) == SQLITE_ROW) {
                int64_t rid = has_rowid ? sqlite3_column_int64(qst.st, 0) : (offset + r_idx);
                json pk_map = json::object();
                for (const auto& pkc : pk_names) {
                    int ci = col_idx_map[pkc];
                    pk_map[pkc] = sqlite_col_to_json(qst.st, col_off + ci);
                }
                json cells = json::array();
                for (size_t ci = 0; ci < col_names.size(); ++ci) {
                    cells.push_back(format_sqlite_cell(qst.st, col_off + static_cast<int>(ci)));
                }
                out_rows.push_back({
                    {"rowid", rid},
                    {"hasRowid", has_rowid},
                    {"pkMap", pk_map},
                    {"cells", cells}
                });
                ++r_idx;
            }
        }

        return {
            {"ok", true},
            {"kind", "sqlite"},
            {"table", table},
            {"isView", is_view},
            {"hasRowid", has_rowid},
            {"pkCols", pk_names},
            {"columns", columns},
            {"rows", out_rows},
            {"totalRows", total_rows},
            {"offset", offset},
            {"limit", limit},
            {"elapsedMs", elapsed_ms()}
        };
    }

    if (kind == "csv" || kind == "tsv" || kind == "json") {
        FlatTable ft;
        std::string err;
        if (!load_flat_table(ap, kind, ft, err)) return {{"ok", false}, {"error", err}};

        std::vector<size_t> idx_list(ft.rows.size());
        for (size_t i = 0; i < ft.rows.size(); ++i) idx_list[i] = i;

        if (!global_search.empty()) {
            std::string q = to_lower_ascii(global_search);
            std::vector<size_t> next;
            next.reserve(idx_list.size());
            for (size_t ri : idx_list) {
                bool match = false;
                for (const auto& c : ft.rows[ri]) {
                    if (!c.is_null && to_lower_ascii(c.str).find(q) != std::string::npos) { match = true; break; }
                }
                if (match) next.push_back(ri);
            }
            idx_list = std::move(next);
        }

        std::unordered_map<std::string, size_t> hmap;
        for (size_t i = 0; i < ft.headers.size(); ++i) hmap[ft.headers[i]] = i;

        for (auto it = col_filters.begin(); it != col_filters.end(); ++it) {
            if (!it->is_string()) continue;
            std::string fv = to_lower_ascii(trim(it->get<std::string>()));
            if (!fv.empty() && hmap.count(it.key())) {
                size_t ci = hmap[it.key()];
                std::vector<size_t> next;
                for (size_t ri : idx_list) {
                    if (ci < ft.rows[ri].size() && !ft.rows[ri][ci].is_null &&
                        to_lower_ascii(ft.rows[ri][ci].str).find(fv) != std::string::npos) {
                        next.push_back(ri);
                    }
                }
                idx_list = std::move(next);
            }
        }

        if (!sort_col.empty() && hmap.count(sort_col)) {
            size_t ci = hmap[sort_col];
            bool desc = (sort_dir == "DESC");
            struct SortKey { int grp; double num; std::string low; };
            std::vector<SortKey> keys(ft.rows.size());
            for (size_t ri : idx_list) {
                const auto& fc = ft.rows[ri][ci];
                if (fc.is_null || fc.str.empty()) {
                    keys[ri] = {2, 0.0, ""};
                } else {
                    std::string ts = trim(fc.str);
                    char* endp = nullptr;
                    double dv = std::strtod(ts.c_str(), &endp);
                    if (endp && endp != ts.c_str() && *endp == '\0' && std::isfinite(dv)) {
                        keys[ri] = {0, dv, to_lower_ascii(ts)};
                    } else {
                        keys[ri] = {1, 0.0, to_lower_ascii(ts)};
                    }
                }
            }
            std::stable_sort(idx_list.begin(), idx_list.end(), [&](size_t a, size_t b) {
                const auto& ka = keys[a];
                const auto& kb = keys[b];
                if (ka.grp != kb.grp) return desc ? (ka.grp > kb.grp) : (ka.grp < kb.grp);
                if (ka.grp == 0 && ka.num != kb.num) return desc ? (ka.num > kb.num) : (ka.num < kb.num);
                return desc ? (ka.low > kb.low) : (ka.low < kb.low);
            });
        }

        size_t total_rows = idx_list.size();
        size_t start = std::min(total_rows, static_cast<size_t>(offset));
        size_t end = std::min(total_rows, start + static_cast<size_t>(limit));
        json out_rows = json::array();
        for (size_t i = start; i < end; ++i) {
            size_t ri = idx_list[i];
            json cells = json::array();
            for (const auto& fc : ft.rows[ri]) cells.push_back(format_flat_cell(fc));
            out_rows.push_back({
                {"rowid", static_cast<int64_t>(ri)},
                {"hasRowid", true},
                {"pkMap", json::object()},
                {"cells", cells}
            });
        }
        json cols = json::array();
        for (const auto& h : ft.headers) cols.push_back({{"name", h}, {"type", "TEXT"}, {"pk", 0}, {"notnull", false}});

        return {
            {"ok", true},
            {"kind", kind},
            {"table", fs::path(ap).filename().string()},
            {"isView", false},
            {"hasRowid", true},
            {"pkCols", json::array()},
            {"columns", cols},
            {"rows", out_rows},
            {"totalRows", total_rows},
            {"offset", offset},
            {"limit", limit},
            {"elapsedMs", elapsed_ms()}
        };
    }

    return {{"ok", false}, {"error", "Неподдерживаемый формат"}};
}

static json cmd_run_sql(const std::string& path, const std::string& sql_text, int offset, int limit) {
    auto t0 = std::chrono::steady_clock::now();
    auto elapsed_ms = [&]() -> double {
        double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        return std::round(ms * 10.0) / 10.0;
    };
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "База данных не найдена"}};
    std::string clean = trim(sql_text);
    if (clean.empty()) return {{"ok", false}, {"error", "Пустой SQL-запрос"}};

    SqliteDb db;
    std::string err;
    if (!db.open_rw(ap, err)) return {{"ok", false}, {"error", err}, {"elapsedMs", elapsed_ms()}};

    SqliteStmt st;
    if (!st.prepare(db.db, clean, err)) return {{"ok", false}, {"error", err}, {"elapsedMs", elapsed_ms()}};

    int col_count = sqlite3_column_count(st.st);
    if (col_count > 0) {
        json columns = json::array();
        for (int i = 0; i < col_count; ++i) {
            const char* cn = sqlite3_column_name(st.st, i);
            columns.push_back({{"name", cn ? cn : ""}, {"type", ""}, {"pk", 0}, {"notnull", false}});
        }
        json out_rows = json::array();
        int total = 0;
        int rc = SQLITE_ROW;
        while ((rc = sqlite3_step(st.st)) == SQLITE_ROW) {
            if (total >= offset && total < offset + limit) {
                json cells = json::array();
                for (int i = 0; i < col_count; ++i) cells.push_back(format_sqlite_cell(st.st, i));
                out_rows.push_back({{"rowid", total}, {"hasRowid", false}, {"pkMap", json::object()}, {"cells", cells}});
            }
            ++total;
        }
        if (rc != SQLITE_DONE) return {{"ok", false}, {"error", sqlite3_errmsg(db.db)}, {"elapsedMs", elapsed_ms()}};
        return {
            {"ok", true}, {"isSelect", true}, {"columns", columns}, {"rows", out_rows},
            {"totalRows", total}, {"offset", offset}, {"limit", limit}, {"affectedRows", 0}, {"elapsedMs", elapsed_ms()}
        };
    } else {
        int rc = sqlite3_step(st.st);
        if (rc != SQLITE_DONE) return {{"ok", false}, {"error", sqlite3_errmsg(db.db)}, {"elapsedMs", elapsed_ms()}};
        return {
            {"ok", true}, {"isSelect", false}, {"columns", json::array()}, {"rows", json::array()},
            {"totalRows", 0}, {"affectedRows", std::max(0, sqlite3_changes(db.db))}, {"elapsedMs", elapsed_ms()}
        };
    }
}

static json cmd_commit_sqlite(const std::string& path, const json& changes) {
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "База данных не найдена"}};
    if (!changes.is_array() || changes.empty()) return {{"ok", true}, {"applied", 0}};

    SqliteDb db;
    std::string err;
    if (!db.open_rw(ap, err)) return {{"ok", false}, {"error", err}};
    if (!db.exec("PRAGMA foreign_keys = ON; BEGIN IMMEDIATE;", err)) return {{"ok", false}, {"error", err}};

    int applied = 0;
    for (const auto& ch : changes) {
        std::string op = ch.value("op", std::string("update"));
        std::string table = ch.value("table", std::string(""));
        if (table.empty()) { db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", "Не указана таблица"}}; }
        std::string qn = qident(table);

        if (op == "update") {
            std::string col = ch.value("col", std::string(""));
            bool is_null = ch.value("isNull", false);
            json val = is_null ? json(nullptr) : (ch.contains("value") ? ch["value"] : json(""));
            bool has_rowid = ch.value("hasRowid", true);
            SqliteStmt st;
            if (has_rowid) {
                if (!st.prepare(db.db, "UPDATE " + qn + " SET " + qident(col) + " = ? WHERE _rowid_ = ?", err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
                bind_json_val(st.st, 1, val);
                bind_json_val(st.st, 2, ch.value("rowid", json(0)));
            } else {
                json pk_map = ch.contains("pkMap") && ch["pkMap"].is_object() ? ch["pkMap"] : json::object();
                if (pk_map.empty()) {
                    db.exec("ROLLBACK;", err);
                    return {{"ok", false}, {"error", "Нет PK/rowid для обновления таблицы " + table}};
                }
                std::string wsql;
                std::vector<json> wvals;
                for (auto it = pk_map.begin(); it != pk_map.end(); ++it) {
                    if (!wsql.empty()) wsql += " AND ";
                    wsql += qident(it.key()) + " = ?";
                    wvals.push_back(it.value());
                }
                if (!st.prepare(db.db, "UPDATE " + qn + " SET " + qident(col) + " = ? WHERE " + wsql, err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
                bind_json_val(st.st, 1, val);
                for (size_t i = 0; i < wvals.size(); ++i) bind_json_val(st.st, static_cast<int>(i + 2), wvals[i]);
            }
            if (sqlite3_step(st.st) != SQLITE_DONE) {
                std::string serr = sqlite3_errmsg(db.db);
                db.exec("ROLLBACK;", err);
                return {{"ok", false}, {"error", serr}};
            }
            ++applied;
        } else if (op == "insert") {
            json row_data = ch.contains("rowData") && ch["rowData"].is_object() ? ch["rowData"] : json::object();
            SqliteStmt st;
            if (!row_data.empty()) {
                std::string cols_s, ph_s;
                std::vector<json> vals;
                for (auto it = row_data.begin(); it != row_data.end(); ++it) {
                    if (!cols_s.empty()) { cols_s += ", "; ph_s += ", "; }
                    cols_s += qident(it.key());
                    ph_s += "?";
                    vals.push_back(it.value());
                }
                if (!st.prepare(db.db, "INSERT INTO " + qn + " (" + cols_s + ") VALUES (" + ph_s + ")", err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
                for (size_t i = 0; i < vals.size(); ++i) bind_json_val(st.st, static_cast<int>(i + 1), vals[i]);
            } else {
                if (!st.prepare(db.db, "INSERT INTO " + qn + " DEFAULT VALUES", err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
            }
            if (sqlite3_step(st.st) != SQLITE_DONE) {
                std::string serr = sqlite3_errmsg(db.db);
                db.exec("ROLLBACK;", err);
                return {{"ok", false}, {"error", serr}};
            }
            ++applied;
        } else if (op == "delete") {
            bool has_rowid = ch.value("hasRowid", true);
            SqliteStmt st;
            if (has_rowid) {
                if (!st.prepare(db.db, "DELETE FROM " + qn + " WHERE _rowid_ = ?", err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
                bind_json_val(st.st, 1, ch.value("rowid", json(0)));
            } else {
                json pk_map = ch.contains("pkMap") && ch["pkMap"].is_object() ? ch["pkMap"] : json::object();
                std::string wsql;
                std::vector<json> wvals;
                for (auto it = pk_map.begin(); it != pk_map.end(); ++it) {
                    if (!wsql.empty()) wsql += " AND ";
                    wsql += qident(it.key()) + " = ?";
                    wvals.push_back(it.value());
                }
                if (!st.prepare(db.db, "DELETE FROM " + qn + " WHERE " + wsql, err)) {
                    db.exec("ROLLBACK;", err); return {{"ok", false}, {"error", err}};
                }
                for (size_t i = 0; i < wvals.size(); ++i) bind_json_val(st.st, static_cast<int>(i + 1), wvals[i]);
            }
            if (sqlite3_step(st.st) != SQLITE_DONE) {
                std::string serr = sqlite3_errmsg(db.db);
                db.exec("ROLLBACK;", err);
                return {{"ok", false}, {"error", serr}};
            }
            ++applied;
        }
    }
    if (!db.exec("COMMIT;", err)) {
        std::string rerr;
        db.exec("ROLLBACK;", rerr);
        return {{"ok", false}, {"error", err}};
    }
    return {{"ok", true}, {"applied", applied}};
}

static json cmd_save_flat(const std::string& path, const json& changes) {
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "Файл не найден"}};
    std::string kind = detect_kind(ap);
    if (kind != "csv" && kind != "tsv" && kind != "json") {
        return {{"ok", false}, {"error", "Поддерживается только CSV, TSV или табличный JSON"}};
    }
    FlatTable ft;
    std::string err;
    if (!load_flat_table(ap, kind, ft, err)) return {{"ok", false}, {"error", err}};

    std::unordered_map<std::string, size_t> hmap;
    for (size_t i = 0; i < ft.headers.size(); ++i) hmap[ft.headers[i]] = i;

    std::unordered_set<size_t> deleted;
    if (changes.is_array()) {
        for (const auto& ch : changes) {
            std::string op = ch.value("op", std::string("update"));
            if (op == "update") {
                int ridx = ch.value("rowid", -1);
                std::string col = ch.value("col", std::string(""));
                if (ridx >= 0 && static_cast<size_t>(ridx) < ft.rows.size() && hmap.count(col)) {
                    size_t ci = hmap[col];
                    auto& cell = ft.rows[static_cast<size_t>(ridx)][ci];
                    if (ch.value("isNull", false)) {
                        cell.is_null = (kind == "json");
                        cell.str = "";
                        cell.raw_json = nullptr;
                        cell.has_raw = (kind == "json");
                    } else {
                        cell.is_null = false;
                        json v = ch.contains("value") ? ch["value"] : json("");
                        cell.str = v.is_string() ? v.get<std::string>() : v.dump();
                        cell.raw_json = v;
                        cell.has_raw = (kind == "json");
                    }
                }
            } else if (op == "insert") {
                json row_data = ch.contains("rowData") && ch["rowData"].is_object() ? ch["rowData"] : json::object();
                std::vector<FlatCell> nr(ft.headers.size());
                for (size_t i = 0; i < ft.headers.size(); ++i) {
                    auto it = row_data.find(ft.headers[i]);
                    if (it == row_data.end() || it->is_null()) {
                        nr[i].is_null = (kind == "json");
                        nr[i].raw_json = nullptr;
                        nr[i].has_raw = (kind == "json");
                    } else {
                        nr[i].is_null = false;
                        nr[i].str = it->is_string() ? it->get<std::string>() : it->dump();
                        nr[i].raw_json = *it;
                        nr[i].has_raw = (kind == "json");
                    }
                }
                ft.rows.push_back(std::move(nr));
            } else if (op == "delete") {
                int ridx = ch.value("rowid", -1);
                if (ridx >= 0 && static_cast<size_t>(ridx) < ft.rows.size()) deleted.insert(static_cast<size_t>(ridx));
            }
        }
    }
    if (!deleted.empty()) {
        std::vector<std::vector<FlatCell>> kept;
        kept.reserve(ft.rows.size() - deleted.size());
        for (size_t i = 0; i < ft.rows.size(); ++i) {
            if (!deleted.count(i)) kept.push_back(std::move(ft.rows[i]));
        }
        ft.rows = std::move(kept);
    }
    if (!write_flat_table(ap, kind, ft.headers, ft.rows, err)) return {{"ok", false}, {"error", err}};
    return {{"ok", true}, {"rowCount", ft.rows.size()}};
}

static json cmd_export(const std::string& source_path, const json& opts) {
    std::string fmt = to_lower_ascii(opts.value("format", std::string("csv")));
    if (fmt != "csv" && fmt != "tsv" && fmt != "json") fmt = "csv";
    std::string out_path = expand_user(opts.value("outPath", std::string("")));
    if (out_path.empty()) {
        fs::path sp(abs_path(source_path));
        std::string tbl = opts.value("table", std::string("export"));
        if (tbl.empty()) tbl = "export";
        out_path = (sp.parent_path() / (sp.stem().string() + "_" + tbl + "." + fmt)).string();
    }
    std::string sql_text = trim(opts.value("sql", std::string("")));
    std::vector<std::string> headers;
    std::vector<std::vector<FlatCell>> rows;
    std::string err;

    if (!sql_text.empty() && detect_kind(source_path) == "sqlite") {
        SqliteDb db;
        if (!db.open_ro(source_path, err)) return {{"ok", false}, {"error", err}};
        SqliteStmt st;
        if (!st.prepare(db.db, sql_text, err)) return {{"ok", false}, {"error", err}};
        int cc = sqlite3_column_count(st.st);
        for (int i = 0; i < cc; ++i) {
            const char* cn = sqlite3_column_name(st.st, i);
            headers.push_back(cn ? cn : "");
        }
        while (sqlite3_step(st.st) == SQLITE_ROW) {
            std::vector<FlatCell> r(cc);
            for (int i = 0; i < cc; ++i) {
                int t = sqlite3_column_type(st.st, i);
                if (t == SQLITE_NULL) { r[i].is_null = true; }
                else {
                    const unsigned char* tx = sqlite3_column_text(st.st, i);
                    r[i].str = tx ? reinterpret_cast<const char*>(tx) : "";
                }
            }
            rows.push_back(std::move(r));
        }
    } else {
        json qopts = opts;
        qopts["offset"] = 0;
        qopts["limit"] = 1000000;
        json res = cmd_query_page(source_path, qopts);
        if (!res.value("ok", false)) return res;
        for (const auto& c : res["columns"]) headers.push_back(c.value("name", std::string("")));
        for (const auto& r : res["rows"]) {
            std::vector<FlatCell> fr;
            for (const auto& cell : r["cells"]) {
                FlatCell fc;
                fc.is_null = cell.value("isNull", false);
                fc.str = fc.is_null ? "" : cell.value("v", std::string(""));
                fr.push_back(std::move(fc));
            }
            rows.push_back(std::move(fr));
        }
    }

    if (!write_flat_table(out_path, fmt, headers, rows, err)) return {{"ok", false}, {"error", err}};
    return {{"ok", true}, {"outPath", abs_path(out_path)}, {"rows", rows.size()}};
}

// =========================================================================
// SCHEMA EDITOR: READ, DIFF, CREATE DB, APPLY + BACKUP
// =========================================================================
static std::vector<std::string> parse_table_checks(const std::string& ddl) {
    std::vector<std::string> checks;
    if (ddl.empty()) return checks;
    static const std::regex re(R"(CHECK\s*\(([^;]+?)\)(?=\s*[,)]))", std::regex::icase);
    auto begin = std::sregex_iterator(ddl.begin(), ddl.end(), re);
    auto end = std::sregex_iterator();
    for (auto it = begin; it != end; ++it) {
        std::string expr = trim((*it)[1].str());
        if (!expr.empty() && std::find(checks.begin(), checks.end(), expr) == checks.end()) {
            checks.push_back(expr);
        }
    }
    return checks;
}

static json read_schema_from_db(sqlite3* db, std::string& err) {
    SqliteStmt st;
    if (!st.prepare(db, "SELECT name, sql FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name", err)) {
        return json();
    }
    std::vector<std::pair<std::string, std::string>> raw_tables;
    while (sqlite3_step(st.st) == SQLITE_ROW) {
        const char* n = reinterpret_cast<const char*>(sqlite3_column_text(st.st, 0));
        const char* s = reinterpret_cast<const char*>(sqlite3_column_text(st.st, 1));
        raw_tables.emplace_back(n ? n : "", s ? s : "");
    }
    json tables = json::array();
    for (size_t idx_t = 0; idx_t < raw_tables.size(); ++idx_t) {
        const auto& [tname, tsql] = raw_tables[idx_t];
        std::string qn = qident(tname);
        std::unordered_set<std::string> unique_single;
        json indexes = json::array();
        {
            SqliteStmt ist;
            std::string ierr;
            if (ist.prepare(db, "PRAGMA index_list(" + qn + ")", ierr)) {
                while (sqlite3_step(ist.st) == SQLITE_ROW) {
                    const char* iname_c = reinterpret_cast<const char*>(sqlite3_column_text(ist.st, 1));
                    int is_uniq = sqlite3_column_int(ist.st, 2);
                    const char* orig_c = reinterpret_cast<const char*>(sqlite3_column_text(ist.st, 3));
                    std::string iname = iname_c ? iname_c : "";
                    std::string orig = orig_c ? orig_c : "";
                    std::vector<std::string> icols;
                    SqliteStmt iist;
                    if (iist.prepare(db, "PRAGMA index_info(" + qident(iname) + ")", ierr)) {
                        while (sqlite3_step(iist.st) == SQLITE_ROW) {
                            const char* cn = reinterpret_cast<const char*>(sqlite3_column_text(iist.st, 2));
                            if (cn) icols.emplace_back(cn);
                        }
                    }
                    if (orig == "u" && icols.size() == 1) unique_single.insert(icols[0]);
                    if (orig == "c") indexes.push_back({{"name", iname}, {"unique", is_uniq != 0}, {"columns", icols}});
                }
            }
        }
        json cols = json::array();
        {
            SqliteStmt cst;
            std::string cerr;
            if (cst.prepare(db, "PRAGMA table_info(" + qn + ")", cerr)) {
                while (sqlite3_step(cst.st) == SQLITE_ROW) {
                    const char* cn = reinterpret_cast<const char*>(sqlite3_column_text(cst.st, 1));
                    const char* ct = reinterpret_cast<const char*>(sqlite3_column_text(cst.st, 2));
                    int nn = sqlite3_column_int(cst.st, 3);
                    const char* df = reinterpret_cast<const char*>(sqlite3_column_text(cst.st, 4));
                    int pk = sqlite3_column_int(cst.st, 5);
                    std::string cname = cn ? cn : "";
                    std::string ctype = (ct && *ct) ? to_upper_ascii(ct) : "TEXT";
                    cols.push_back({
                        {"name", cname}, {"origName", cname}, {"type", ctype},
                        {"pk", pk != 0}, {"notnull", nn != 0},
                        {"unique", unique_single.count(cname) > 0},
                        {"defaultValue", df ? std::string(df) : ""}
                    });
                }
            }
        }
        json fks = json::array();
        {
            SqliteStmt fst;
            std::string ferr;
            if (fst.prepare(db, "PRAGMA foreign_key_list(" + qn + ")", ferr)) {
                while (sqlite3_step(fst.st) == SQLITE_ROW) {
                    const char* rt = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 2));
                    const char* fc = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 3));
                    const char* tc = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 4));
                    const char* ou = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 5));
                    const char* od = reinterpret_cast<const char*>(sqlite3_column_text(fst.st, 6));
                    fks.push_back({
                        {"fromCol", fc ? fc : ""},
                        {"toTable", rt ? rt : ""},
                        {"toCol", (tc && *tc) ? tc : "id"},
                        {"onDelete", (od && *od) ? to_upper_ascii(od) : "NO ACTION"},
                        {"onUpdate", (ou && *ou) ? to_upper_ascii(ou) : "NO ACTION"}
                    });
                }
            }
        }
        tables.push_back({
            {"name", tname}, {"origName", tname},
            {"x", 40 + static_cast<int>(idx_t % 3) * 300},
            {"y", 40 + static_cast<int>(idx_t / 3) * 260},
            {"columns", cols}, {"foreignKeys", fks}, {"indexes", indexes},
            {"checks", parse_table_checks(tsql)}, {"ddl", tsql}
        });
    }
    return {{"tables", tables}};
}

static json cmd_schema_read(const std::string& path) {
    std::string ap = abs_path(path);
    std::error_code ec;
    if (ap.empty() || !fs::is_regular_file(ap, ec)) return {{"ok", false}, {"error", "База данных не найдена"}};
    SqliteDb db;
    std::string err;
    if (!db.open_ro(ap, err)) return {{"ok", false}, {"error", err}};
    json sc = read_schema_from_db(db.db, err);
    if (sc.is_null()) return {{"ok", false}, {"error", err}};
    sc["ok"] = true;
    sc["path"] = ap;
    return sc;
}

static std::string build_create_table_sql(const json& tbl, const std::string& override_name = "") {
    std::string tname = override_name.empty() ? tbl.value("name", std::string("")) : override_name;
    json cols = tbl.contains("columns") && tbl["columns"].is_array() ? tbl["columns"] : json::array();
    json fks = tbl.contains("foreignKeys") && tbl["foreignKeys"].is_array() ? tbl["foreignKeys"] : json::array();
    json checks = tbl.contains("checks") && tbl["checks"].is_array() ? tbl["checks"] : json::array();

    std::vector<std::string> pk_cols;
    for (const auto& c : cols) if (c.value("pk", false)) pk_cols.push_back(c.value("name", std::string("")));

    std::vector<std::string> defs;
    for (const auto& c : cols) {
        std::string cname = c.value("name", std::string(""));
        std::string ctype = to_upper_ascii(c.value("type", std::string("TEXT")));
        if (ctype.empty()) ctype = "TEXT";
        std::string line = "    " + qident(cname) + " " + ctype;
        if (c.value("pk", false) && pk_cols.size() == 1) line += " PRIMARY KEY";
        if (c.value("notnull", false)) line += " NOT NULL";
        if (c.value("unique", false) && !(c.value("pk", false) && pk_cols.size() == 1)) line += " UNIQUE";
        std::string dflt = trim(c.value("defaultValue", std::string("")));
        if (!dflt.empty()) line += " DEFAULT " + dflt;
        defs.push_back(std::move(line));
    }
    if (pk_cols.size() > 1) {
        std::string pks = "    PRIMARY KEY (";
        for (size_t i = 0; i < pk_cols.size(); ++i) {
            if (i) pks += ", ";
            pks += qident(pk_cols[i]);
        }
        pks += ")";
        defs.push_back(std::move(pks));
    }
    for (const auto& fk : fks) {
        std::string fc = fk.value("fromCol", std::string(""));
        std::string tt = fk.value("toTable", std::string(""));
        std::string tc = fk.value("toCol", std::string(""));
        if (!fc.empty() && !tt.empty() && !tc.empty()) {
            std::string line = "    FOREIGN KEY (" + qident(fc) + ") REFERENCES " + qident(tt) + " (" + qident(tc) + ")";
            std::string od = to_upper_ascii(fk.value("onDelete", std::string("NO ACTION")));
            std::string ou = to_upper_ascii(fk.value("onUpdate", std::string("NO ACTION")));
            if (od != "NO ACTION" && !od.empty()) line += " ON DELETE " + od;
            if (ou != "NO ACTION" && !ou.empty()) line += " ON UPDATE " + ou;
            defs.push_back(std::move(line));
        }
    }
    for (const auto& chk : checks) {
        std::string ce = trim(chk.is_string() ? chk.get<std::string>() : "");
        if (!ce.empty()) defs.push_back("    CHECK (" + ce + ")");
    }
    std::string out = "CREATE TABLE " + qident(tname) + " (\n";
    for (size_t i = 0; i < defs.size(); ++i) {
        if (i) out += ",\n";
        out += defs[i];
    }
    out += "\n);";
    return out;
}

static std::string col_sig(const json& c) {
    return c.value("name", std::string("")) + "|" + to_upper_ascii(c.value("type", std::string("TEXT"))) + "|"
         + (c.value("pk", false) ? "1" : "0") + "|" + (c.value("notnull", false) ? "1" : "0") + "|"
         + (c.value("unique", false) ? "1" : "0") + "|" + trim(c.value("defaultValue", std::string("")));
}

static std::vector<std::string> fk_sig(const json& fks) {
    std::vector<std::string> v;
    if (!fks.is_array()) return v;
    for (const auto& f : fks) {
        v.push_back(f.value("fromCol", std::string("")) + "|" + f.value("toTable", std::string("")) + "|"
                  + f.value("toCol", std::string("")) + "|" + to_upper_ascii(f.value("onDelete", std::string("NO ACTION"))) + "|"
                  + to_upper_ascii(f.value("onUpdate", std::string("NO ACTION"))));
    }
    std::sort(v.begin(), v.end());
    return v;
}

static json compute_migration(const json& cur_schema, const json& desired_schema) {
    std::unordered_map<std::string, json> cur_tables;
    if (cur_schema.contains("tables") && cur_schema["tables"].is_array()) {
        for (const auto& t : cur_schema["tables"]) cur_tables[t.value("name", std::string(""))] = t;
    }
    json des_tables = desired_schema.contains("tables") && desired_schema["tables"].is_array()
                      ? desired_schema["tables"] : json::array();

    std::vector<std::string> stmts;
    std::vector<std::string> rebuild_tables;
    std::vector<std::string> warnings;

    std::unordered_set<std::string> kept_orig;
    for (const auto& dt : des_tables) {
        std::string orig = dt.value("origName", std::string(""));
        if (!orig.empty() && cur_tables.count(orig)) kept_orig.insert(orig);
    }
    for (const auto& [cname, _] : cur_tables) {
        if (!kept_orig.count(cname)) {
            stmts.push_back("DROP TABLE " + qident(cname) + ";");
            warnings.push_back("Таблица «" + cname + "» будет удалена вместе с данными.");
        }
    }

    auto emit_indexes = [&](const json& idxs, const std::string& tname) {
        if (!idxs.is_array()) return;
        for (const auto& idx : idxs) {
            std::string iname = idx.value("name", std::string(""));
            if (iname.empty() || !idx.contains("columns") || !idx["columns"].is_array() || idx["columns"].empty()) continue;
            std::string u = idx.value("unique", false) ? "UNIQUE " : "";
            std::string csql;
            for (size_t i = 0; i < idx["columns"].size(); ++i) {
                if (i) csql += ", ";
                csql += qident(idx["columns"][i].get<std::string>());
            }
            stmts.push_back("CREATE " + u + "INDEX " + qident(iname) + " ON " + qident(tname) + " (" + csql + ");");
        }
    };

    for (const auto& dt : des_tables) {
        std::string tname = trim(dt.value("name", std::string("")));
        if (tname.empty()) continue;
        json des_cols = dt.contains("columns") && dt["columns"].is_array() ? dt["columns"] : json::array();
        if (des_cols.empty()) {
            warnings.push_back("Таблица «" + tname + "» не содержит колонок — пропущена.");
            continue;
        }
        std::string orig = dt.value("origName", std::string(""));
        if (orig.empty() || !cur_tables.count(orig)) {
            stmts.push_back(build_create_table_sql(dt));
            if (dt.contains("indexes")) emit_indexes(dt["indexes"], tname);
            continue;
        }

        const json& ct = cur_tables[orig];
        json cur_cols = ct.contains("columns") && ct["columns"].is_array() ? ct["columns"] : json::array();
        bool same_fks = fk_sig(ct.value("foreignKeys", json::array())) == fk_sig(dt.value("foreignKeys", json::array()));
        std::vector<std::string> cc_chk, dc_chk;
        for (const auto& x : ct.value("checks", json::array())) if (x.is_string()) cc_chk.push_back(x.get<std::string>());
        for (const auto& x : dt.value("checks", json::array())) if (x.is_string()) dc_chk.push_back(x.get<std::string>());
        std::sort(cc_chk.begin(), cc_chk.end());
        std::sort(dc_chk.begin(), dc_chk.end());
        bool same_checks = (cc_chk == dc_chk);

        bool can_simple = same_fks && same_checks && des_cols.size() >= cur_cols.size();
        if (can_simple) {
            for (size_t i = 0; i < cur_cols.size(); ++i) {
                if (col_sig(cur_cols[i]) != col_sig(des_cols[i])) { can_simple = false; break; }
            }
            if (can_simple) {
                for (size_t i = cur_cols.size(); i < des_cols.size(); ++i) {
                    const auto& ex = des_cols[i];
                    if (ex.value("pk", false) || ex.value("unique", false) ||
                        (ex.value("notnull", false) && trim(ex.value("defaultValue", std::string(""))).empty())) {
                        can_simple = false; break;
                    }
                }
            }
        }

        if (can_simple) {
            if (orig != tname) stmts.push_back("ALTER TABLE " + qident(orig) + " RENAME TO " + qident(tname) + ";");
            for (size_t i = cur_cols.size(); i < des_cols.size(); ++i) {
                const auto& ex = des_cols[i];
                std::string p = qident(ex.value("name", std::string(""))) + " " + to_upper_ascii(ex.value("type", std::string("TEXT")));
                if (ex.value("notnull", false)) p += " NOT NULL";
                std::string df = trim(ex.value("defaultValue", std::string("")));
                if (!df.empty()) p += " DEFAULT " + df;
                stmts.push_back("ALTER TABLE " + qident(tname) + " ADD COLUMN " + p + ";");
            }
            // Sync indexes
            std::unordered_map<std::string, json> cur_idx, des_idx;
            for (const auto& x : ct.value("indexes", json::array())) cur_idx[x.value("name", std::string(""))] = x;
            for (const auto& x : dt.value("indexes", json::array())) {
                if (!x.value("name", std::string("")).empty() && x.contains("columns") && !x["columns"].empty())
                    des_idx[x.value("name", std::string(""))] = x;
            }
            for (const auto& [iname, ci] : cur_idx) {
                auto it = des_idx.find(iname);
                if (it == des_idx.end() || it->second["unique"] != ci["unique"] || it->second["columns"] != ci["columns"]) {
                    stmts.push_back("DROP INDEX IF EXISTS " + qident(iname) + ";");
                }
            }
            for (const auto& [iname, di] : des_idx) {
                auto it = cur_idx.find(iname);
                if (it == cur_idx.end() || it->second["unique"] != di["unique"] || it->second["columns"] != di["columns"]) {
                    emit_indexes(json::array({di}), tname);
                }
            }
        } else {
            rebuild_tables.push_back(tname);
            std::string tmp_name = "__devx_rebuild_" + tname;
            stmts.push_back("-- Safe SQLite rebuild for table " + tname);
            stmts.push_back(build_create_table_sql(dt, tmp_name));
            std::unordered_set<std::string> cur_names;
            for (const auto& c : cur_cols) cur_names.insert(c.value("name", std::string("")));
            std::string dst_c, src_c;
            for (const auto& dc : des_cols) {
                std::string oname = dc.value("origName", std::string(""));
                if (oname.empty()) oname = dc.value("name", std::string(""));
                if (cur_names.count(oname)) {
                    if (!dst_c.empty()) { dst_c += ", "; src_c += ", "; }
                    dst_c += qident(dc.value("name", std::string("")));
                    src_c += qident(oname);
                }
            }
            if (!dst_c.empty()) {
                stmts.push_back("INSERT INTO " + qident(tmp_name) + " (" + dst_c + ") SELECT " + src_c + " FROM " + qident(orig) + ";");
            }
            stmts.push_back("DROP TABLE " + qident(orig) + ";");
            stmts.push_back("ALTER TABLE " + qident(tmp_name) + " RENAME TO " + qident(tname) + ";");
            if (dt.contains("indexes")) emit_indexes(dt["indexes"], tname);
        }
    }

    std::string full_sql;
    if (!stmts.empty()) {
        full_sql = "PRAGMA foreign_keys = OFF;\nBEGIN IMMEDIATE;\n\n";
        for (size_t i = 0; i < stmts.size(); ++i) {
            if (i) full_sql += "\n";
            full_sql += stmts[i];
        }
        full_sql += "\n\nCOMMIT;\nPRAGMA foreign_keys = ON;\nPRAGMA integrity_check;";
    }
    return {
        {"ok", true}, {"statements", stmts}, {"sql", full_sql},
        {"needsRebuildTables", rebuild_tables}, {"warnings", warnings}
    };
}

static json cmd_schema_diff(const std::string& path, const json& desired) {
    std::string ap = abs_path(path);
    std::error_code ec;
    json cur = {{"tables", json::array()}};
    if (!ap.empty() && fs::is_regular_file(ap, ec)) {
        SqliteDb db;
        std::string err;
        if (!db.open_ro(ap, err)) return {{"ok", false}, {"error", err}};
        cur = read_schema_from_db(db.db, err);
        if (cur.is_null()) return {{"ok", false}, {"error", err}};
    }
    return compute_migration(cur, desired);
}

static json cmd_create_db(const std::string& path, const json& desired) {
    std::string ap = abs_path(path);
    std::error_code ec;
    fs::path fp(ap);
    if (!fp.parent_path().empty()) fs::create_directories(fp.parent_path(), ec);
    if (fs::exists(fp, ec)) return {{"ok", false}, {"error", "Файл уже существует: " + ap}};

    json mig = compute_migration({{"tables", json::array()}}, desired);
    SqliteDb db;
    std::string err;
    if (!db.open_rw(ap, err, true)) return {{"ok", false}, {"error", err}};
    db.exec("PRAGMA foreign_keys = ON;", err);
    int applied = 0;
    for (const auto& s : mig["statements"]) {
        std::string stmt = s.get<std::string>();
        if (stmt.rfind("--", 0) == 0) continue;
        if (!db.exec(stmt, err)) {
            sqlite3_close(db.db); db.db = nullptr;
            fs::remove(fp, ec);
            return {{"ok", false}, {"error", err}};
        }
        ++applied;
    }
    std::string chk = "ok";
    SqliteStmt ist;
    if (ist.prepare(db.db, "PRAGMA integrity_check;", err) && sqlite3_step(ist.st) == SQLITE_ROW) {
        const char* r = reinterpret_cast<const char*>(sqlite3_column_text(ist.st, 0));
        if (r) chk = r;
    }
    return {{"ok", true}, {"path", ap}, {"integrity", chk}, {"appliedCount", applied}};
}

static bool backup_sqlite_db(const std::string& src_path, const std::string& dst_path, std::string& err) {
    SqliteDb src, dst;
    if (!src.open_ro(src_path, err)) return false;
    if (!dst.open_rw(dst_path, err, true)) return false;
    sqlite3_backup* b = sqlite3_backup_init(dst.db, "main", src.db, "main");
    if (!b) { err = sqlite3_errmsg(dst.db); return false; }
    sqlite3_backup_step(b, -1);
    int rc = sqlite3_backup_finish(b);
    if (rc != SQLITE_OK) { err = sqlite3_errmsg(dst.db); return false; }
    return true;
}

static json cmd_schema_apply(const std::string& path, const json& desired) {
    std::string ap = abs_path(path);
    std::error_code ec;
    if (!fs::is_regular_file(ap, ec)) return cmd_create_db(ap, desired);

    json cur_schema;
    std::string err;
    {
        SqliteDb db_ro;
        if (!db_ro.open_ro(ap, err)) return {{"ok", false}, {"error", err}};
        cur_schema = read_schema_from_db(db_ro.db, err);
        if (cur_schema.is_null()) return {{"ok", false}, {"error", err}};
    }
    json mig = compute_migration(cur_schema, desired);
    std::vector<std::string> stmts;
    for (const auto& s : mig["statements"]) {
        std::string st = s.get<std::string>();
        if (st.rfind("--", 0) != 0) stmts.push_back(st);
    }
    if (stmts.empty()) {
        return {{"ok", true}, {"backupPath", ""}, {"integrity", "ok"}, {"appliedCount", 0}, {"message", "Нет изменений для применения"}};
    }

    std::string backup_dir = get_home() + "/.cache/devx-studio/db-backups";
    fs::create_directories(backup_dir, ec);
    std::time_t now = std::time(nullptr);
    char tsbuf[32];
    std::strftime(tsbuf, sizeof(tsbuf), "%Y%m%d_%H%M%S", std::localtime(&now));
    std::string backup_path = backup_dir + "/" + fs::path(ap).filename().string() + "." + tsbuf + ".bak_db";
    if (!backup_sqlite_db(ap, backup_path, err)) {
        fs::copy_file(ap, backup_path, fs::copy_options::overwrite_existing, ec);
    }

    SqliteDb db;
    if (!db.open_rw(ap, err)) return {{"ok", false}, {"backupPath", backup_path}, {"error", err}};
    if (!db.exec("PRAGMA foreign_keys = OFF; BEGIN IMMEDIATE;", err)) {
        return {{"ok", false}, {"backupPath", backup_path}, {"error", err}};
    }
    for (const auto& st : stmts) {
        if (!db.exec(st, err)) {
            std::string rerr;
            db.exec("ROLLBACK;", rerr);
            return {{"ok", false}, {"backupPath", backup_path}, {"error", err}};
        }
    }
    if (!db.exec("COMMIT; PRAGMA foreign_keys = ON;", err)) {
        std::string rerr;
        db.exec("ROLLBACK;", rerr);
        return {{"ok", false}, {"backupPath", backup_path}, {"error", err}};
    }

    std::string integrity_res;
    {
        SqliteStmt ist;
        if (ist.prepare(db.db, "PRAGMA integrity_check;", err)) {
            while (sqlite3_step(ist.st) == SQLITE_ROW) {
                const char* r = reinterpret_cast<const char*>(sqlite3_column_text(ist.st, 0));
                if (!integrity_res.empty()) integrity_res += ", ";
                integrity_res += (r ? r : "");
            }
        }
    }
    int fk_violations = 0;
    {
        SqliteStmt fst;
        if (fst.prepare(db.db, "PRAGMA foreign_key_check;", err)) {
            while (sqlite3_step(fst.st) == SQLITE_ROW) ++fk_violations;
        }
    }
    if (to_lower_ascii(integrity_res) != "ok") {
        sqlite3_close(db.db); db.db = nullptr;
        fs::copy_file(backup_path, ap, fs::copy_options::overwrite_existing, ec);
        return {
            {"ok", false}, {"backupPath", backup_path}, {"integrity", integrity_res},
            {"error", "PRAGMA integrity_check провален (" + integrity_res + ") — база восстановлена из бэкапа"}
        };
    }
    return {
        {"ok", true}, {"backupPath", backup_path}, {"integrity", integrity_res},
        {"fkViolations", fk_violations}, {"appliedCount", static_cast<int>(stmts.size())}
    };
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
    std::string path = argv[2];
    json out;
    try {
        if (cmd == "--inspect") {
            out = cmd_inspect(path);
        } else if (cmd == "--query-page-stdin") {
            std::string raw = read_all_stdin();
            json opts = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_query_page(path, opts);
        } else if (cmd == "--query-page") {
            json opts = (argc > 3) ? json::parse(argv[3]) : json::object();
            out = cmd_query_page(path, opts);
        } else if (cmd == "--run-sql-stdin") {
            std::string raw = read_all_stdin();
            json opts = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_run_sql(path, opts.value("sql", std::string("")), opts.value("offset", 0), opts.value("limit", 200));
        } else if (cmd == "--run-sql") {
            std::string sql_t = (argc > 3) ? argv[3] : "";
            int off = (argc > 4) ? std::atoi(argv[4]) : 0;
            int lim = (argc > 5) ? std::atoi(argv[5]) : 200;
            out = cmd_run_sql(path, sql_t, off, lim);
        } else if (cmd == "--commit-sqlite-stdin") {
            std::string raw = read_all_stdin();
            json ch = trim(raw).empty() ? json::array() : json::parse(raw);
            out = cmd_commit_sqlite(path, ch);
        } else if (cmd == "--commit-sqlite") {
            json ch = (argc > 3) ? json::parse(argv[3]) : json::array();
            out = cmd_commit_sqlite(path, ch);
        } else if (cmd == "--save-flat-stdin") {
            std::string raw = read_all_stdin();
            json ch = trim(raw).empty() ? json::array() : json::parse(raw);
            out = cmd_save_flat(path, ch);
        } else if (cmd == "--save-flat") {
            json ch = (argc > 3) ? json::parse(argv[3]) : json::array();
            out = cmd_save_flat(path, ch);
        } else if (cmd == "--export-stdin") {
            std::string raw = read_all_stdin();
            json opts = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_export(path, opts);
        } else if (cmd == "--export") {
            json opts = (argc > 3) ? json::parse(argv[3]) : json::object();
            out = cmd_export(path, opts);
        } else if (cmd == "--schema-read") {
            out = cmd_schema_read(path);
        } else if (cmd == "--schema-diff-stdin") {
            std::string raw = read_all_stdin();
            json des = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_schema_diff(path, des);
        } else if (cmd == "--schema-diff") {
            json des = (argc > 3) ? json::parse(argv[3]) : json::object();
            out = cmd_schema_diff(path, des);
        } else if (cmd == "--create-db-stdin") {
            std::string raw = read_all_stdin();
            json des = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_create_db(path, des);
        } else if (cmd == "--create-db") {
            json des = (argc > 3) ? json::parse(argv[3]) : json::object();
            out = cmd_create_db(path, des);
        } else if (cmd == "--schema-apply-stdin") {
            std::string raw = read_all_stdin();
            json des = trim(raw).empty() ? json::object() : json::parse(raw);
            out = cmd_schema_apply(path, des);
        } else if (cmd == "--schema-apply") {
            json des = (argc > 3) ? json::parse(argv[3]) : json::object();
            out = cmd_schema_apply(path, des);
        } else {
            out = {{"ok", false}, {"error", "unknown command: " + cmd}};
        }
    } catch (const std::exception& e) {
        out = {{"ok", false}, {"error", e.what()}};
    }
    std::cout << out.dump() << '\n';
    return 0;
}
