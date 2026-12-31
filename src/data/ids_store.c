/* ids_store.c — 见 ids_store.h。纯 C，无 SDK 头文件依赖：
 * sqlite3 / pthread API 自行声明，iOS 上链接系统 libsqlite3，
 * 宿主机测试链接系统 sqlite3 同一份代码验证。 */
#include "ids_store.h"

typedef __SIZE_TYPE__ size_t;
extern void *malloc(size_t); extern void free(void *);
extern void *memset(void *, int, size_t); extern void *memcpy(void *, const void *, size_t);
extern size_t strlen(const char *); extern int snprintf(char *, size_t, const char *, ...);
extern long long time(long long *);
extern unsigned long pthread_self(void);
extern int usleep(unsigned int);

/* ---- sqlite3 C API（只声明用到的） ---- */
typedef struct sqlite3 sqlite3; typedef struct sqlite3_stmt sqlite3_stmt;
extern int sqlite3_open_v2(const char *, sqlite3 **, int, const char *);
extern int sqlite3_close(sqlite3 *);
extern int sqlite3_exec(sqlite3 *, const char *, int (*)(void *, int, char **, char **), void *, char **);
extern int sqlite3_prepare_v2(sqlite3 *, const char *, int, sqlite3_stmt **, const char **);
extern int sqlite3_step(sqlite3_stmt *); extern int sqlite3_reset(sqlite3_stmt *);
extern int sqlite3_finalize(sqlite3_stmt *);
extern int sqlite3_bind_text(sqlite3_stmt *, int, const char *, int, void (*)(void *));
extern int sqlite3_bind_blob(sqlite3_stmt *, int, const void *, int, void (*)(void *));
extern int sqlite3_bind_int64(sqlite3_stmt *, int, long long);
extern int sqlite3_bind_double(sqlite3_stmt *, int, double);
extern const unsigned char *sqlite3_column_text(sqlite3_stmt *, int);
extern const void *sqlite3_column_blob(sqlite3_stmt *, int);
extern int sqlite3_column_bytes(sqlite3_stmt *, int);
extern long long sqlite3_column_int64(sqlite3_stmt *, int);
extern double sqlite3_column_double(sqlite3_stmt *, int);
extern const char *sqlite3_errmsg(sqlite3 *);
extern int sqlite3_changes(sqlite3 *);
extern void sqlite3_free(void *);
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
#define SQLITE_OPEN_READWRITE 0x2
#define SQLITE_OPEN_CREATE 0x4
#define SQLITE_OPEN_FULLMUTEX 0x10000
#define TRANSIENT ((void (*)(void *))-1)

/* pthread mutex：Darwin 64 字节 / Linux 40 字节，缓冲取 64 对齐 8，两边都装得下。
   递归锁:list 回调内再调本模块 API(storeBakSelCb 里 selection_load 等)
   非递归锁会自死锁。PTHREAD_MUTEX_RECURSIVE 值两平台不同:
   Darwin=2, Linux(glibc)=1。mutexattr:Darwin 16 字节 / Linux 4 字节。 */
extern int pthread_mutex_init(void *, const void *);
extern int pthread_mutex_lock(void *); extern int pthread_mutex_unlock(void *);
extern int pthread_mutex_destroy(void *);
extern int pthread_mutexattr_init(void *);
extern int pthread_mutexattr_settype(void *, int);
extern int pthread_mutexattr_destroy(void *);
#ifdef __APPLE__
#define IDS_MUTEX_RECURSIVE 2
#else
#define IDS_MUTEX_RECURSIVE 1
#endif

struct IDSStore {
    sqlite3 *db;
    unsigned long long mutex[8];
    char err[256];
    int txn_depth;              /* 仅事务归属线程的嵌套深度 */
    unsigned long txn_owner;    /* 0=无事务;非归属线程不得 commit/rollback */
};

static void set_err(IDSStore *s, const char *what) {
    snprintf(s->err, sizeof(s->err), "%s: %s", what,
             s->db ? sqlite3_errmsg(s->db) : "no db");
}
static int exec_sql(IDSStore *s, const char *sql) {
    char *em = 0;
    int rc = sqlite3_exec(s->db, sql, 0, 0, &em);
    if (rc != SQLITE_OK) { set_err(s, sql); if (em) sqlite3_free(em); return rc; }
    return 0;
}
static sqlite3_stmt *prep(IDSStore *s, const char *sql) {
    sqlite3_stmt *st = 0;
    if (sqlite3_prepare_v2(s->db, sql, -1, &st, 0) != SQLITE_OK) {
        set_err(s, sql); return 0;
    }
    return st;
}
static int bind_t(sqlite3_stmt *st, int i, const char *v) {
    return sqlite3_bind_text(st, i, v ? v : "", -1, TRANSIENT);
}
static int eq_nocase(const char *a, const char *b) {
    if (!a || !b) return 0;
    while (*a && *b) {
        int ca = (unsigned char)*a, cb = (unsigned char)*b;
        if (ca >= 'A' && ca <= 'Z') ca += 32;
        if (cb >= 'A' && cb <= 'Z') cb += 32;
        if (ca != cb) return 0;
        a++; b++;
    }
    return *a == *b;
}
static int eq_str(const char *a, const char *b) {
    a = a ? a : ""; b = b ? b : "";
    while (*a && *a == *b) { a++; b++; }
    return *a == *b;
}
static const char *col_t(sqlite3_stmt *st, int i) {
    const unsigned char *t = sqlite3_column_text(st, i);
    return t ? (const char *)t : "";
}
static long long now_s(void) { return time(0); }
#define RAW_LOCK(s) pthread_mutex_lock((s)->mutex)
#define UNLOCK(s) pthread_mutex_unlock((s)->mutex)
/* 事务隔离:单连接下外线程在他人事务期间的任何 API 都等待事务结束,
   否则其写入会混入他人事务并被一并 commit/rollback。归属线程靠递归锁
   正常重入。commit/rollback 本身不走此路(见下:非归属直接拒绝)。 */
static void ids_lock(IDSStore *s) {
    unsigned long self = pthread_self();
    for (;;) {
        RAW_LOCK(s);
        if (s->txn_depth == 0 || s->txn_owner == self) return;
        UNLOCK(s);
        usleep(500);
    }
}
#define LOCK(s) ids_lock(s)

/* ---- schema v1 ---- */
static const char *kSchemaV1 =
"CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);"
"CREATE TABLE IF NOT EXISTS kv(ns TEXT NOT NULL, k TEXT NOT NULL,"
" v BLOB, updated INTEGER NOT NULL, PRIMARY KEY(ns,k));"
"CREATE TABLE IF NOT EXISTS id_entries("
" bundle_id TEXT NOT NULL, region TEXT NOT NULL DEFAULT '',"
" input_name TEXT NOT NULL DEFAULT '', store_name TEXT NOT NULL DEFAULT '',"
" developer TEXT NOT NULL DEFAULT '', version TEXT NOT NULL DEFAULT '',"
" score REAL NOT NULL DEFAULT -1, source TEXT NOT NULL DEFAULT '',"
" created INTEGER NOT NULL, updated INTEGER NOT NULL,"
" PRIMARY KEY(bundle_id, region));"
"CREATE INDEX IF NOT EXISTS idx_id_name ON id_entries(store_name);"
"CREATE INDEX IF NOT EXISTS idx_id_updated ON id_entries(updated DESC);"
"CREATE TABLE IF NOT EXISTS selections(name TEXT PRIMARY KEY,"
" created INTEGER NOT NULL, updated INTEGER NOT NULL);"
"CREATE TABLE IF NOT EXISTS selection_items(sel TEXT NOT NULL"
" REFERENCES selections(name) ON DELETE CASCADE,"
" bundle_id TEXT NOT NULL, region TEXT NOT NULL DEFAULT '',"
" name TEXT NOT NULL DEFAULT '', PRIMARY KEY(sel,bundle_id,region));"
"CREATE TABLE IF NOT EXISTS bindings(pack TEXT NOT NULL,"
" bundle_id TEXT NOT NULL, icon_file TEXT NOT NULL,"
" updated INTEGER NOT NULL, PRIMARY KEY(pack,bundle_id,icon_file));"
"CREATE TABLE IF NOT EXISTS chat_cache(conv_key TEXT PRIMARY KEY,"
" payload BLOB NOT NULL, updated INTEGER NOT NULL);"
"CREATE TABLE IF NOT EXISTS conv_names(k TEXT PRIMARY KEY,"
" name TEXT NOT NULL, updated INTEGER NOT NULL);"
"CREATE TABLE IF NOT EXISTS hidden(conv_key TEXT NOT NULL,"
" msg_hash TEXT NOT NULL, created INTEGER NOT NULL,"
" PRIMARY KEY(conv_key,msg_hash));"
"CREATE TABLE IF NOT EXISTS migrations(name TEXT PRIMARY KEY,"
" rows INTEGER NOT NULL, done_at INTEGER NOT NULL);";
#define IDS_SCHEMA_LATEST 3
/* v1->v2:bindings 主键 (pack,bundle_id) 一 bid 只能一图,与业务
   (一 ID 可挂多张)冲突,重建表放宽为 (pack,bundle_id,icon_file)。 */
static const char *kSchemaV2 =
"CREATE TABLE IF NOT EXISTS bindings_v2(pack TEXT NOT NULL,"
" bundle_id TEXT NOT NULL, icon_file TEXT NOT NULL,"
" updated INTEGER NOT NULL, PRIMARY KEY(pack,bundle_id,icon_file));"
"INSERT OR IGNORE INTO bindings_v2 SELECT pack,bundle_id,icon_file,updated"
" FROM bindings;"
"DROP TABLE bindings;"
"ALTER TABLE bindings_v2 RENAME TO bindings;";
/* v2->v3:bundle_id 比较不敏感大小写(旧逻辑 strEqNoCase,如 CtClient)。
   三表重建,bundle_id 列 COLLATE NOCASE,主键/唯一冲突/WHERE = 随之不敏感。
   旧库若已有仅大小写不同的重复行,INSERT OR IGNORE 按 updated 倒序
   先入者胜(保留较新一行);迁移在事务内,升级前已有 VACUUM INTO 备份。 */
static const char *kSchemaV3 =
"CREATE TABLE id_entries_v3("
" bundle_id TEXT COLLATE NOCASE NOT NULL, region TEXT NOT NULL DEFAULT '',"
" input_name TEXT NOT NULL DEFAULT '', store_name TEXT NOT NULL DEFAULT '',"
" developer TEXT NOT NULL DEFAULT '', version TEXT NOT NULL DEFAULT '',"
" score REAL NOT NULL DEFAULT -1, source TEXT NOT NULL DEFAULT '',"
" created INTEGER NOT NULL, updated INTEGER NOT NULL,"
" PRIMARY KEY(bundle_id, region));"
"INSERT OR IGNORE INTO id_entries_v3 SELECT bundle_id,region,input_name,"
"store_name,developer,version,score,source,created,updated"
" FROM id_entries ORDER BY updated DESC, rowid;"
"DROP TABLE id_entries;"
"ALTER TABLE id_entries_v3 RENAME TO id_entries;"
"CREATE INDEX IF NOT EXISTS idx_id_name ON id_entries(store_name);"
"CREATE INDEX IF NOT EXISTS idx_id_updated ON id_entries(updated DESC);"
"CREATE TABLE selection_items_v3(sel TEXT NOT NULL"
" REFERENCES selections(name) ON DELETE CASCADE,"
" bundle_id TEXT COLLATE NOCASE NOT NULL, region TEXT NOT NULL DEFAULT '',"
" name TEXT NOT NULL DEFAULT '', PRIMARY KEY(sel,bundle_id,region));"
"INSERT OR IGNORE INTO selection_items_v3 SELECT sel,bundle_id,region,name"
" FROM selection_items ORDER BY rowid;"
"DROP TABLE selection_items;"
"ALTER TABLE selection_items_v3 RENAME TO selection_items;"
"CREATE TABLE bindings_v3(pack TEXT NOT NULL,"
" bundle_id TEXT COLLATE NOCASE NOT NULL, icon_file TEXT NOT NULL,"
" updated INTEGER NOT NULL, PRIMARY KEY(pack,bundle_id,icon_file));"
"INSERT OR IGNORE INTO bindings_v3 SELECT pack,bundle_id,icon_file,updated"
" FROM bindings ORDER BY updated DESC, rowid;"
"DROP TABLE bindings;"
"ALTER TABLE bindings_v3 RENAME TO bindings;";

static int read_version(IDSStore *s) {
    sqlite3_stmt *st = prep(s, "SELECT v FROM meta WHERE k='schema_version'");
    if (!st) return 0;
    int v = 0;
    if (sqlite3_step(st) == SQLITE_ROW) {
        const char *t = col_t(st, 0); long n = 0;
        while (*t >= '0' && *t <= '9') n = n * 10 + (*t++ - '0');
        v = (int)n;
    }
    sqlite3_finalize(st);
    return v;
}

int ids_store_open(const char *path, IDSStore **out) {
    if (!path || !out) return -1;
    *out = 0;
    IDSStore *s = (IDSStore *)malloc(sizeof(IDSStore));
    if (!s) return -1;
    memset(s, 0, sizeof(*s));
    {
        unsigned long long attr[4];
        memset(attr, 0, sizeof(attr));
        if (pthread_mutexattr_init(attr) != 0 ||
            pthread_mutexattr_settype(attr, IDS_MUTEX_RECURSIVE) != 0 ||
            pthread_mutex_init(s->mutex, attr) != 0) {
            pthread_mutexattr_destroy(attr);
            free(s);
            return -1;
        }
        pthread_mutexattr_destroy(attr);
    }
    int rc = sqlite3_open_v2(path, &s->db,
        SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, 0);
    if (rc != SQLITE_OK) { set_err(s, "open"); *out = s; return rc; } /* 失败也交出 s 供 last_error,调用方 close */
    /* 企业级 PRAGMA：WAL 抗崩、NORMAL 同步兼顾速度、FK 开、忙等 5s */
    exec_sql(s, "PRAGMA journal_mode=WAL;");
    exec_sql(s, "PRAGMA synchronous=NORMAL;");
    exec_sql(s, "PRAGMA foreign_keys=ON;");
    exec_sql(s, "PRAGMA busy_timeout=5000;");
    exec_sql(s, "PRAGMA cache_size=-8192;");        /* 8MB 页缓存 */
    exec_sql(s, "PRAGMA mmap_size=67108864;");      /* 64MB mmap 读 */
    exec_sql(s, "PRAGMA auto_vacuum=INCREMENTAL;");
    exec_sql(s, "PRAGMA temp_store=MEMORY;");
    /* 完整性：坏库不硬开，报错让上层走备份恢复 */
    sqlite3_stmt *st = prep(s, "PRAGMA quick_check");
    if (!st) { set_err(s, "integrity"); *out = s; return -2; }
    {
        int ok = 0;
        if (sqlite3_step(st) == SQLITE_ROW) {
            const char *t = col_t(st, 0);
            ok = (t[0] == 'o' && t[1] == 'k' && t[2] == 0);
        }
        sqlite3_finalize(st);
        if (!ok) { set_err(s, "integrity"); *out = s; return -2; }
    }
    /* 迁移：先建 meta 再读版本，逐版升级，迁移前 VACUUM INTO 备份 */
    exec_sql(s, "CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);");
    int v = read_version(s);
    if (v > IDS_SCHEMA_LATEST) { set_err(s, "schema newer"); *out = s; return -4; }
    if (v < IDS_SCHEMA_LATEST) {
        if (v > 0) {  /* 已有库升级前备份一份,失败中止升级 */
            char bak[2048]; size_t o = 0; int trunc = 0;
            const char *pre = "VACUUM INTO '";
            for (const char *q = pre; *q; q++) bak[o++] = *q;
            for (const char *q = path; *q; q++) {
                if (o + 32 >= sizeof(bak)) { trunc = 1; break; }
                if (*q == '\'') bak[o++] = '\'';
                bak[o++] = *q;
            }
            if (!trunc) {
                int w = snprintf(bak + o, sizeof(bak) - o, ".bak-v%d'", v);
                if (w < 0 || (size_t)w >= sizeof(bak) - o) trunc = 1;
            }
            if (trunc || exec_sql(s, bak)) {
                if (trunc) set_err(s, "backup path too long");
                *out = s; return -5;
            }
        }
        if (exec_sql(s, "BEGIN IMMEDIATE")) { *out = s; return -3; }
        int bad = 0;
        if (v < 1) bad = exec_sql(s, kSchemaV1);
        if (!bad && v < 2) bad = exec_sql(s, kSchemaV2);
        if (!bad && v < 3) bad = exec_sql(s, kSchemaV3);
        if (!bad) {
            char sql[128];
            snprintf(sql, sizeof(sql),
                "INSERT OR REPLACE INTO meta(k,v) VALUES('schema_version','%d')",
                IDS_SCHEMA_LATEST);
            bad = exec_sql(s, sql);
        }
        int crc = exec_sql(s, bad ? "ROLLBACK" : "COMMIT");
        if (!bad) bad = crc;
        if (bad) { *out = s; return bad; }
    }
    *out = s;
    return 0;
}

void ids_store_close(IDSStore *s) {
    if (!s) return;
    ids_lock(s);   /* 等他人事务结束;归属线程 close 先回滚未提交事务 */
    if (s->txn_depth > 0) {
        exec_sql(s, "ROLLBACK");
        s->txn_depth = 0; s->txn_owner = 0;
    }
    if (s->db) { exec_sql(s, "PRAGMA wal_checkpoint(TRUNCATE);"); sqlite3_close(s->db); s->db = 0; }
    UNLOCK(s);
    pthread_mutex_destroy(s->mutex);
    free(s);
}
const char *ids_store_last_error(IDSStore *s) { return s ? s->err : "null store"; }
int ids_store_schema_version(IDSStore *s) {
    if (!s) return 0; LOCK(s); int v = read_version(s); UNLOCK(s); return v;
}
int ids_store_checkpoint(IDSStore *s) {
    if (!s) return -1; LOCK(s);
    int rc = exec_sql(s, "PRAGMA wal_checkpoint(PASSIVE); PRAGMA incremental_vacuum(64);");
    UNLOCK(s); return rc;
}

/* ---- 事务：归属线程深度计数，内层只计数不重复 BEGIN。
   非归属线程 begin 等待(LOCK 隔离);commit/rollback 直接拒绝(-2),
   绝不误伤他人事务。无事务时 commit/rollback 为无操作成功(兼容
   commit 失败后补 rollback 的既有调用口径)。 ---- */
int ids_store_begin(IDSStore *s) {
    if (!s) return -1; LOCK(s);
    int rc = 0;
    if (s->txn_depth == 0) {
        rc = exec_sql(s, "BEGIN IMMEDIATE");
        if (!rc) { s->txn_owner = pthread_self(); s->txn_depth = 1; }
    } else {
        s->txn_depth++;   /* LOCK 已保证只有归属线程能走到这里 */
    }
    UNLOCK(s); return rc;
}
int ids_store_commit(IDSStore *s) {
    if (!s) return -1; RAW_LOCK(s);
    int rc = 0;
    if (s->txn_depth > 0 && s->txn_owner != pthread_self()) {
        snprintf(s->err, sizeof(s->err), "commit: transaction owned by another thread");
        rc = -2;
    } else if (s->txn_depth > 1) s->txn_depth--;
    else if (s->txn_depth == 1) {
        rc = exec_sql(s, "COMMIT");
        if (rc) {
            if (exec_sql(s, "ROLLBACK") == 0) {
                s->txn_depth = 0; s->txn_owner = 0;
            } /* 回滚也失败:保留归属/深度,归属线程可重试 rollback */
        } else { s->txn_depth = 0; s->txn_owner = 0; }
    }
    UNLOCK(s); return rc;
}
int ids_store_rollback(IDSStore *s) {
    if (!s) return -1; RAW_LOCK(s);
    int rc = 0;
    if (s->txn_depth > 0 && s->txn_owner != pthread_self()) {
        snprintf(s->err, sizeof(s->err), "rollback: transaction owned by another thread");
        rc = -2;
    } else if (s->txn_depth > 0) {
        rc = exec_sql(s, "ROLLBACK");
        if (!rc) { s->txn_depth = 0; s->txn_owner = 0; }
    }
    UNLOCK(s); return rc;
}

/* 通用写：prepare-bind-step，调用方已持锁 */
static int run_write(IDSStore *s, const char *sql,
                     int (*bind)(sqlite3_stmt *, void *), void *ctx) {
    sqlite3_stmt *st = prep(s, sql);
    if (!st) return -1;
    if (bind && bind(st, ctx)) { set_err(s, sql); sqlite3_finalize(st); return -1; }
    int rc = sqlite3_step(st);
    sqlite3_finalize(st);
    if (rc != SQLITE_DONE) { set_err(s, sql); return rc; }
    return 0;
}

/* ---- KV ---- */
struct KvCtx { const char *ns, *k; const void *v; unsigned long len; };
static int bind_kv(sqlite3_stmt *st, void *c) {
    struct KvCtx *x = c;
    return bind_t(st, 1, x->ns) || bind_t(st, 2, x->k) ||
        sqlite3_bind_blob(st, 3, x->v, (int)x->len, TRANSIENT) ||
        sqlite3_bind_int64(st, 4, now_s());
}
int ids_kv_set(IDSStore *s, const char *ns, const char *key,
               const void *val, unsigned long len) {
    if (!s || !ns || !key || len > 2147483647UL || (len && !val)) return -1;
    struct KvCtx x = { ns, key, val, len };
    LOCK(s);
    int rc = run_write(s,
        "INSERT INTO kv(ns,k,v,updated) VALUES(?,?,?,?)"
        " ON CONFLICT(ns,k) DO UPDATE SET v=excluded.v, updated=excluded.updated",
        bind_kv, &x);
    UNLOCK(s); return rc;
}
long ids_kv_get(IDSStore *s, const char *ns, const char *key,
                void *buf, unsigned long cap) {
    if (!s || !ns || !key) return -1;
    LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT v FROM kv WHERE ns=? AND k=?");
    long out = -1;
    if (st) {
        bind_t(st, 1, ns); bind_t(st, 2, key);
        if (sqlite3_step(st) == SQLITE_ROW) {
            int n = sqlite3_column_bytes(st, 0);
            out = n;
            if (buf && cap) {
                unsigned long c = (unsigned long)n < cap ? (unsigned long)n : cap;
                memcpy(buf, sqlite3_column_blob(st, 0), c);
            }
        }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return out;
}
int ids_kv_delete(IDSStore *s, const char *ns, const char *key) {
    if (!s || !ns || !key) return -1;
    LOCK(s);
    sqlite3_stmt *st = prep(s, "DELETE FROM kv WHERE ns=? AND k=?");
    int rc = -1;
    if (st) {
        bind_t(st, 1, ns); bind_t(st, 2, key);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}

/* ---- ID 库 ---- */
static int bind_id(sqlite3_stmt *st, void *c) {
    const IDSIdEntry *e = c; long long t = now_s();
    return bind_t(st, 1, e->bundle_id) || bind_t(st, 2, e->region) ||
        bind_t(st, 3, e->input_name) || bind_t(st, 4, e->store_name) ||
        bind_t(st, 5, e->developer) || bind_t(st, 6, e->version) ||
        sqlite3_bind_double(st, 7, e->score) || bind_t(st, 8, e->source) ||
        sqlite3_bind_int64(st, 9, t) || sqlite3_bind_int64(st, 10, t);
}
int ids_id_upsert(IDSStore *s, const IDSIdEntry *e) {
    if (!s || !e || !e->bundle_id || !e->bundle_id[0]) return -1;
    LOCK(s);
    int rc = run_write(s,
        "INSERT INTO id_entries(bundle_id,region,input_name,store_name,"
        "developer,version,score,source,created,updated)"
        " VALUES(?,?,?,?,?,?,?,?,?,?)"
        /* 空字段/score<0 不覆盖:稀疏行(清单/绑定导入)不清已有富字段 */
        " ON CONFLICT(bundle_id,region) DO UPDATE SET"
        " input_name=CASE WHEN excluded.input_name<>''"
        "   THEN excluded.input_name ELSE id_entries.input_name END,"
        " store_name=CASE WHEN excluded.store_name<>''"
        "   THEN excluded.store_name ELSE id_entries.store_name END,"
        " developer=CASE WHEN excluded.developer<>''"
        "   THEN excluded.developer ELSE id_entries.developer END,"
        " version=CASE WHEN excluded.version<>''"
        "   THEN excluded.version ELSE id_entries.version END,"
        " score=CASE WHEN excluded.score>=0"
        "   THEN excluded.score ELSE id_entries.score END,"
        " source=CASE WHEN excluded.source<>''"
        "   THEN excluded.source ELSE id_entries.source END,"
        " updated=excluded.updated",
        bind_id, (void *)e);
    UNLOCK(s); return rc;
}
int ids_id_delete(IDSStore *s, const char *bundle_id, const char *region) {
    /* 返回删除条数(0=没有这条 bid+区服),-1=失败 */
    if (!s || !bundle_id) return -1;
    LOCK(s);
    sqlite3_stmt *st = prep(s,
        "DELETE FROM id_entries WHERE bundle_id=? AND region=?");
    int rc = -1;
    if (st) {
        bind_t(st, 1, bundle_id); bind_t(st, 2, region ? region : "");
        if (sqlite3_step(st) == SQLITE_DONE) rc = sqlite3_changes(s->db);
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
long ids_id_count(IDSStore *s) {
    if (!s) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT COUNT(*) FROM id_entries");
    long n = -1;
    if (st) {
        if (sqlite3_step(st) == SQLITE_ROW) n = (long)sqlite3_column_int64(st, 0);
        sqlite3_finalize(st);
    }
    UNLOCK(s); return n;
}
long ids_id_unique_count(IDSStore *s) {
    if (!s) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT COUNT(DISTINCT lower(bundle_id)) FROM id_entries");
    long n = -1;
    if (st) {
        if (sqlite3_step(st) == SQLITE_ROW) n = (long)sqlite3_column_int64(st, 0);
        sqlite3_finalize(st);
    }
    UNLOCK(s); return n;
}
static int list_rows(IDSStore *s, const char *sql, const char *arg,
                     IDSIdRowFn fn, void *ctx) {
    sqlite3_stmt *st = prep(s, sql);
    if (!st) return -1;
    if (arg) bind_t(st, 1, arg);
    int rc = 0, step_rc;
    while ((step_rc = sqlite3_step(st)) == SQLITE_ROW) {
        IDSIdEntry e;
        e.bundle_id = col_t(st, 0); e.region = col_t(st, 1);
        e.input_name = col_t(st, 2); e.store_name = col_t(st, 3);
        e.developer = col_t(st, 4); e.version = col_t(st, 5);
        e.score = sqlite3_column_double(st, 6); e.source = col_t(st, 7);
        if (fn(ctx, &e, sqlite3_column_int64(st, 8),
               sqlite3_column_int64(st, 9))) { step_rc = SQLITE_DONE; break; }
    }
    if (step_rc != SQLITE_DONE) { set_err(s, sql); rc = -1; }
    sqlite3_finalize(st);
    return rc;
}
int ids_id_list(IDSStore *s, IDSIdRowFn fn, void *ctx) {
    if (!s || !fn) return -1; LOCK(s);
    int rc = list_rows(s,
        "SELECT bundle_id,region,input_name,store_name,developer,version,"
        "score,source,created,updated FROM id_entries ORDER BY rowid",
        0, fn, ctx);
    UNLOCK(s); return rc;
}

/* ---- 保存清单 ---- */
int ids_selection_save(IDSStore *s, const char *name,
                       const IDSIdEntry *items, long n) {
    if (!s || !name || n < 0 || (n > 0 && !items)) return -1;
    LOCK(s);
    int nested = s->txn_depth > 0;
    int rc = nested ? 0 : exec_sql(s, "BEGIN IMMEDIATE");
    if (rc) { UNLOCK(s); return rc; }
    sqlite3_stmt *st = prep(s,
        "INSERT INTO selections(name,created,updated) VALUES(?,?,?)"
        " ON CONFLICT(name) DO UPDATE SET updated=excluded.updated");
    if (st) {
        bind_t(st, 1, name);
        sqlite3_bind_int64(st, 2, now_s()); sqlite3_bind_int64(st, 3, now_s());
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st);
    } else rc = -1;
    if (!rc) {
        st = prep(s, "DELETE FROM selection_items WHERE sel=?");
        if (st) { bind_t(st, 1, name);
            rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
            sqlite3_finalize(st); } else rc = -1;
    }
    if (!rc) {
        st = prep(s, "INSERT OR IGNORE INTO selection_items"
                     "(sel,bundle_id,region,name) VALUES(?,?,?,?)");
        if (!st) rc = -1;
        else {
            for (long i = 0; i < n && !rc; i++) {
                sqlite3_reset(st);
                bind_t(st, 1, name); bind_t(st, 2, items[i].bundle_id);
                bind_t(st, 3, items[i].region); bind_t(st, 4, items[i].store_name);
                if (sqlite3_step(st) != SQLITE_DONE) rc = -1;
            }
            sqlite3_finalize(st);
        }
    }
    if (!nested) { int crc = exec_sql(s, rc ? "ROLLBACK" : "COMMIT");
                   if (!rc) rc = crc; }
    UNLOCK(s); return rc;
}
int ids_selection_list(IDSStore *s, IDSSelFn fn, void *ctx) {
    if (!s || !fn) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT s.name, COUNT(i.bundle_id), s.updated FROM selections s"
        " LEFT JOIN selection_items i ON i.sel=s.name"
        " GROUP BY s.name ORDER BY s.updated ASC, s.name");
    int rc = st ? 0 : -1;
    if (st) {
        int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW)
            if (fn(ctx, col_t(st, 0), (long)sqlite3_column_int64(st, 1),
                   sqlite3_column_int64(st, 2))) { step_rc = SQLITE_DONE; break; }
        if (step_rc != SQLITE_DONE) { set_err(s, "selection_list"); rc = -1; }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
int ids_selection_load(IDSStore *s, const char *name, IDSIdRowFn fn, void *ctx) {
    if (!s || !name || !fn) return -1; LOCK(s);
    /* 与 id_entries 左连补全字段，库里没有的条目也原样返回 */
    sqlite3_stmt *st = prep(s,
        "SELECT i.bundle_id, i.region, COALESCE(e.input_name,''),"
        " COALESCE(NULLIF(i.name,''),e.store_name,''), COALESCE(e.developer,''),"
        " COALESCE(e.version,''), COALESCE(e.score,-1),"
        " COALESCE(e.source,''), COALESCE(e.created,0), COALESCE(e.updated,0)"
        " FROM selection_items i LEFT JOIN id_entries e"
        " ON e.bundle_id=i.bundle_id AND e.region=i.region WHERE i.sel=? ORDER BY i.rowid");
    int rc = st ? 0 : -1;
    if (st) {
        bind_t(st, 1, name);
        int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW) {
            IDSIdEntry e;
            e.bundle_id = col_t(st, 0); e.region = col_t(st, 1);
            e.input_name = col_t(st, 2); e.store_name = col_t(st, 3);
            e.developer = col_t(st, 4); e.version = col_t(st, 5);
            e.score = sqlite3_column_double(st, 6); e.source = col_t(st, 7);
            if (fn(ctx, &e, sqlite3_column_int64(st, 8),
                   sqlite3_column_int64(st, 9))) { step_rc = SQLITE_DONE; break; }
        }
        if (step_rc != SQLITE_DONE) { set_err(s, "selection_load"); rc = -1; }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
int ids_selection_replace_bid(IDSStore *s, const char *old_bid,
                              const char *new_bid, const char *orig_region,
                              const char *region) {
    if (!s || !old_bid || !new_bid) return -1;
    if (eq_nocase(old_bid, new_bid) && eq_str(orig_region, region)) return 0;
    LOCK(s);
    if (ids_store_begin(s) != 0) { UNLOCK(s); return -1; }
    /* 先删与新条目同清单冲突的旧行,再更新其余旧行,防主键冲突 */
    sqlite3_stmt *st = prep(s,
        "DELETE FROM selection_items WHERE bundle_id=? COLLATE NOCASE"
        " AND region=? AND sel IN (SELECT sel FROM selection_items"
        "             WHERE bundle_id=? COLLATE NOCASE AND region=?)");
    int rc = st ? 0 : -1;
    if (st) { bind_t(st,1,old_bid); bind_t(st,2,orig_region?orig_region:"");
              bind_t(st,3,new_bid); bind_t(st,4,region?region:"");
              rc = sqlite3_step(st)==SQLITE_DONE?0:-1; sqlite3_finalize(st); }
    if (!rc) {
        st = prep(s, "UPDATE selection_items SET bundle_id=?, region=?"
                     " WHERE bundle_id=? COLLATE NOCASE AND region=?");
        if (st) { bind_t(st,1,new_bid); bind_t(st,2,region?region:"");
                  bind_t(st,3,old_bid); bind_t(st,4,orig_region?orig_region:"");
                  rc = sqlite3_step(st)==SQLITE_DONE?0:-1; sqlite3_finalize(st); }
        else rc = -1;
    }
    if (rc && s->txn_depth<=1) ids_store_rollback(s); else ids_store_commit(s);
    UNLOCK(s); return rc;
}
int ids_selection_delete(IDSStore *s, const char *name) {
    if (!s || !name) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "DELETE FROM selections WHERE name=?");
    int rc = -1;
    if (st) { bind_t(st, 1, name);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}

/* ---- 绑定 ---- */
int ids_binding_set(IDSStore *s, const char *pack, const char *bundle_id,
                    const char *icon_file) {
    if (!s || !pack || !bundle_id || !icon_file) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "INSERT INTO bindings(pack,bundle_id,icon_file,updated) VALUES(?,?,?,?)"
        " ON CONFLICT(pack,bundle_id,icon_file) DO UPDATE SET"
        " updated=excluded.updated");
    int rc = -1;
    if (st) { bind_t(st, 1, pack); bind_t(st, 2, bundle_id);
        bind_t(st, 3, icon_file); sqlite3_bind_int64(st, 4, now_s());
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_binding_list(IDSStore *s, const char *pack, IDSBindFn fn, void *ctx) {
    if (!s || !pack || !fn) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT bundle_id, icon_file FROM bindings WHERE pack=? ORDER BY rowid");
    int rc = st ? 0 : -1;
    if (st) { bind_t(st, 1, pack); int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW)
            if (fn(ctx, col_t(st, 0), col_t(st, 1))) { step_rc = SQLITE_DONE; break; }
        if (step_rc != SQLITE_DONE) { set_err(s, "binding_list"); rc = -1; }
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_binding_clear_pack(IDSStore *s, const char *pack) {
    if (!s || !pack) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "DELETE FROM bindings WHERE pack=?");
    int rc = -1;
    if (st) { bind_t(st, 1, pack);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}

/* ---- 聊天缓存 / 对话名 / 隐藏集 ---- */
int ids_chat_cache_set(IDSStore *s, const char *conv_key,
                       const void *payload, unsigned long len) {
    if (!s || !conv_key || len > 2147483647UL || (len && !payload)) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "INSERT INTO chat_cache(conv_key,payload,updated) VALUES(?,?,?)"
        " ON CONFLICT(conv_key) DO UPDATE SET payload=excluded.payload,"
        " updated=excluded.updated");
    int rc = -1;
    if (st) {
        int brc = bind_t(st, 1, conv_key) ||
            sqlite3_bind_blob(st, 2, payload, (int)len, TRANSIENT) ||
            sqlite3_bind_int64(st, 3, now_s());
        rc = (!brc && sqlite3_step(st) == SQLITE_DONE) ? 0 : -1;
        if (brc) set_err(s, "bind chat_cache");
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
long ids_chat_cache_get(IDSStore *s, const char *conv_key,
                        void *buf, unsigned long cap) {
    if (!s || !conv_key) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT payload FROM chat_cache WHERE conv_key=?");
    long out = -1;
    if (st) { bind_t(st, 1, conv_key);
        if (sqlite3_step(st) == SQLITE_ROW) {
            int n = sqlite3_column_bytes(st, 0); out = n;
            if (buf && cap) {
                unsigned long c = (unsigned long)n < cap ? (unsigned long)n : cap;
                memcpy(buf, sqlite3_column_blob(st, 0), c);
            }
        }
        sqlite3_finalize(st); }
    UNLOCK(s); return out;
}
int ids_chat_cache_clear(IDSStore *s, const char *conv_key) {
    if (!s) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, conv_key
        ? "DELETE FROM chat_cache WHERE conv_key=?"
        : "DELETE FROM chat_cache");
    int rc = -1;
    if (st) { if (conv_key) bind_t(st, 1, conv_key);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_conv_name_set(IDSStore *s, const char *key, const char *name) {
    if (!s || !key || !name) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "INSERT INTO conv_names(k,name,updated) VALUES(?,?,?)"
        " ON CONFLICT(k) DO UPDATE SET name=excluded.name,"
        " updated=excluded.updated");
    int rc = -1;
    if (st) { bind_t(st, 1, key); bind_t(st, 2, name);
        sqlite3_bind_int64(st, 3, now_s());
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_conv_name_get(IDSStore *s, const char *key, char *buf, unsigned long cap) {
    if (!s || !key || !buf || !cap) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT name FROM conv_names WHERE k=?");
    int rc = -1; buf[0] = 0;
    if (st) { bind_t(st, 1, key);
        if (sqlite3_step(st) == SQLITE_ROW) {
            const char *t = col_t(st, 0);
            unsigned long n = strlen(t);
            rc = 0;
            if (n >= cap) {   /* 截断明示 rc=1,且不切断 UTF-8 续字节 */
                n = cap - 1; rc = 1;
                while (n > 0 && ((unsigned char)t[n] & 0xC0) == 0x80) n--;
            }
            memcpy(buf, t, n); buf[n] = 0;
        }
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_hidden_add(IDSStore *s, const char *conv_key, const char *msg_hash) {
    if (!s || !conv_key || !msg_hash) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "INSERT OR IGNORE INTO hidden(conv_key,msg_hash,created) VALUES(?,?,?)");
    int rc = -1;
    if (st) { bind_t(st, 1, conv_key); bind_t(st, 2, msg_hash);
        sqlite3_bind_int64(st, 3, now_s());
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_hidden_contains(IDSStore *s, const char *conv_key, const char *msg_hash) {
    if (!s || !conv_key || !msg_hash) return 0; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT 1 FROM hidden WHERE conv_key=? AND msg_hash=?");
    int found = 0;
    if (st) { bind_t(st, 1, conv_key); bind_t(st, 2, msg_hash);
        found = sqlite3_step(st) == SQLITE_ROW;
        sqlite3_finalize(st); }
    UNLOCK(s); return found;
}
int ids_hidden_clear(IDSStore *s, const char *conv_key) {
    if (!s) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, conv_key
        ? "DELETE FROM hidden WHERE conv_key=?" : "DELETE FROM hidden");
    int rc = -1;
    if (st) { if (conv_key) bind_t(st, 1, conv_key);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}

/* ---- P2 扩展 API ---- */
static int run_delete2(IDSStore *s, const char *sql,
                       const char *a, const char *b, int *changes) {
    LOCK(s);
    sqlite3_stmt *st = prep(s, sql);
    int rc = -1;
    if (st) {
        if (a) bind_t(st, 1, a);
        if (b) bind_t(st, 2, b);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        if (changes) *changes = sqlite3_changes(s->db);
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
int ids_id_delete_bid(IDSStore *s, const char *bundle_id) {
    if (!s || !bundle_id) return -1;
    int ch = 0;
    int rc = run_delete2(s, "DELETE FROM id_entries WHERE bundle_id=?",
                         bundle_id, 0, &ch);
    return rc ? -1 : ch;
}
static int exists_q(IDSStore *s, const char *sql, const char *a, const char *b) {
    if (!s || !a) return 0; LOCK(s);
    sqlite3_stmt *st = prep(s, sql);
    int found = 0;
    if (st) { bind_t(st, 1, a); if (b) bind_t(st, 2, b);
        found = sqlite3_step(st) == SQLITE_ROW;
        sqlite3_finalize(st); }
    UNLOCK(s); return found;
}
int ids_id_exists(IDSStore *s, const char *bundle_id, const char *region) {
    return exists_q(s, "SELECT 1 FROM id_entries WHERE bundle_id=? AND region=?",
                    bundle_id, region ? region : "");
}
int ids_id_exists_bid(IDSStore *s, const char *bundle_id) {
    return exists_q(s, "SELECT 1 FROM id_entries WHERE bundle_id=?",
                    bundle_id, 0);
}
int ids_id_clear(IDSStore *s) {
    if (!s) return -1;
    return run_delete2(s, "DELETE FROM id_entries", 0, 0, 0);
}
int ids_selection_clear_all(IDSStore *s) {
    if (!s) return -1;
    /* selection_items 靠 FK CASCADE 跟删(foreign_keys=ON) */
    return run_delete2(s, "DELETE FROM selections", 0, 0, 0);
}
int ids_binding_delete(IDSStore *s, const char *pack, const char *bundle_id,
                       const char *icon_file) {
    if (!s || !pack || !bundle_id) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, icon_file
        ? "DELETE FROM bindings WHERE pack=? AND bundle_id=? AND icon_file=?"
        : "DELETE FROM bindings WHERE pack=? AND bundle_id=?");
    int rc = -1;
    if (st) { bind_t(st, 1, pack); bind_t(st, 2, bundle_id);
        if (icon_file) bind_t(st, 3, icon_file);
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
int ids_binding_delete_icon(IDSStore *s, const char *pack, const char *icon_file) {
    if (!s || !pack || !icon_file) return -1;
    return run_delete2(s, "DELETE FROM bindings WHERE pack=? AND icon_file=?",
                       pack, icon_file, 0);
}

int ids_binding_replace_bid(IDSStore *s, const char *old_bid, const char *new_bid) {
    if (!s || !old_bid || !new_bid) return -1;
    if (eq_nocase(old_bid, new_bid)) return 0;
    LOCK(s);
    if (ids_store_begin(s) != 0) { UNLOCK(s); return -1; }
    sqlite3_stmt *st = prep(s,
        "DELETE FROM bindings WHERE bundle_id=? COLLATE NOCASE AND EXISTS"
        " (SELECT 1 FROM bindings b2 WHERE b2.pack=bindings.pack"
        "  AND b2.bundle_id=? COLLATE NOCASE AND b2.icon_file=bindings.icon_file)");
    int rc = st ? 0 : -1;
    if (st) { bind_t(st,1,old_bid); bind_t(st,2,new_bid);
              rc = sqlite3_step(st)==SQLITE_DONE?0:-1; sqlite3_finalize(st); }
    if (!rc) {
        st = prep(s, "UPDATE bindings SET bundle_id=? WHERE bundle_id=? COLLATE NOCASE");
        if (st) { bind_t(st,1,new_bid); bind_t(st,2,old_bid);
                  rc = sqlite3_step(st)==SQLITE_DONE?0:-1; sqlite3_finalize(st); }
        else rc = -1;
    }
    if (rc && s->txn_depth<=1) ids_store_rollback(s); else ids_store_commit(s);
    UNLOCK(s); return rc;
}
int ids_chat_cache_list(IDSStore *s, IDSChatKeyFn fn, void *ctx) {
    if (!s || !fn) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT conv_key, LENGTH(payload) FROM chat_cache ORDER BY updated");
    int rc = st ? 0 : -1;
    if (st) { int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW)
            if (fn(ctx, col_t(st, 0), (long)sqlite3_column_int64(st, 1))) { step_rc = SQLITE_DONE; break; }
        if (step_rc != SQLITE_DONE) { set_err(s, "chat_cache_list"); rc = -1; }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
int ids_conv_name_delete(IDSStore *s, const char *key) {
    if (!s || !key) return -1;
    return run_delete2(s, "DELETE FROM conv_names WHERE k=?", key, 0, 0);
}
int ids_conv_name_clear_all(IDSStore *s) {
    if (!s) return -1;
    return run_delete2(s, "DELETE FROM conv_names", 0, 0, 0);
}
int ids_conv_name_list(IDSStore *s, IDSConvNameFn fn, void *ctx) {
    if (!s || !fn) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT k, name FROM conv_names ORDER BY k");
    int rc = st ? 0 : -1;
    if (st) { int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW)
            if (fn(ctx, col_t(st, 0), col_t(st, 1))) { step_rc = SQLITE_DONE; break; }
        if (step_rc != SQLITE_DONE) { set_err(s, "conv_name_list"); rc = -1; }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}
int ids_hidden_clear_hash(IDSStore *s, const char *msg_hash) {
    if (!s || !msg_hash) return -1;
    return run_delete2(s, "DELETE FROM hidden WHERE msg_hash=?", msg_hash, 0, 0);
}
int ids_hidden_list(IDSStore *s, IDSHiddenFn fn, void *ctx) {
    if (!s || !fn) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "SELECT conv_key, msg_hash FROM hidden ORDER BY created, conv_key");
    int rc = st ? 0 : -1;
    if (st) { int step_rc;
        while ((step_rc = sqlite3_step(st)) == SQLITE_ROW)
            if (fn(ctx, col_t(st, 0), col_t(st, 1))) { step_rc = SQLITE_DONE; break; }
        if (step_rc != SQLITE_DONE) { set_err(s, "hidden_list"); rc = -1; }
        sqlite3_finalize(st);
    }
    UNLOCK(s); return rc;
}

/* ---- 迁移标记 ---- */
int ids_migration_done(IDSStore *s, const char *name) {
    if (!s || !name) return 0; LOCK(s);
    sqlite3_stmt *st = prep(s, "SELECT 1 FROM migrations WHERE name=?");
    int found = 0;
    if (st) { bind_t(st, 1, name);
        found = sqlite3_step(st) == SQLITE_ROW;
        sqlite3_finalize(st); }
    UNLOCK(s); return found;
}
int ids_migration_mark(IDSStore *s, const char *name, long rows) {
    if (!s || !name) return -1; LOCK(s);
    sqlite3_stmt *st = prep(s,
        "INSERT OR REPLACE INTO migrations(name,rows,done_at) VALUES(?,?,?)");
    int rc = -1;
    if (st) { bind_t(st, 1, name); sqlite3_bind_int64(st, 2, rows);
        sqlite3_bind_int64(st, 3, now_s());
        rc = sqlite3_step(st) == SQLITE_DONE ? 0 : -1;
        sqlite3_finalize(st); }
    UNLOCK(s); return rc;
}
