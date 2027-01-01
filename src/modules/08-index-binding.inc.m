
/* 4.5 哈希索引：旧版 manifestIconFor/iconForBid 全线性扫描，
   匹配统计 500 条 x (500 manifest x 500 图标) 约上亿次比较，是点开 ID 显示卡一下主因。
   图标名/manifest bid/name 建开放寻址哈希，代际变化才重建，查找 O(1)。 */
#define CE_HASH_N 4096
static int g_hashIcon[CE_HASH_N], g_hashMfBid[CE_HASH_N], g_hashMfName[CE_HASH_N];
/* 同名消歧:同名多候选(图标同名不同路径/manifest同名不同bid或文件)
   标多义,按名匹配不取首个留未匹配;bid/文件名精确匹配不受影响。 */
static unsigned char g_hashIconAmb[CE_HASH_N], g_hashMfNameAmb[CE_HASH_N];
static int g_hashIconGen = -1, g_hashMfGen = -1;
static unsigned ceHashStr(const char *a) {
    unsigned h = 2166136261u;
    for (; a && *a; a++) { char c = *a; if (c >= 'A' && c <= 'Z') c += 32; h = (h ^ (unsigned char)c) * 16777619u; }
    return h & (CE_HASH_N - 1);
}
static void hashEnsure(void) {
    if (g_hashIconGen != g_iconGen) {
        memset(g_hashIcon, 0, sizeof(g_hashIcon));
        memset(g_hashIconAmb, 0, sizeof(g_hashIconAmb));
        for (int i = 0; i < g_iconN; i++) {
            unsigned h = ceHashStr(g_iconName[i]);
            while (g_hashIcon[h]) { if (strEqNoCase(g_iconName[g_hashIcon[h]-1], g_iconName[i])) break; h = (h + 1) & (CE_HASH_N - 1); }
            if (!g_hashIcon[h]) g_hashIcon[h] = i + 1;
            else if (!strEqNoCase(g_iconPath[g_hashIcon[h]-1], g_iconPath[i]))
                g_hashIconAmb[h] = 1;   /* 同名不同文件:按名多义 */
        }
        g_hashIconGen = g_iconGen;
    }
    if (g_hashMfGen != g_mfGen) {
        memset(g_hashMfBid, 0, sizeof(g_hashMfBid));
        memset(g_hashMfName, 0, sizeof(g_hashMfName));
        memset(g_hashMfNameAmb, 0, sizeof(g_hashMfNameAmb));
        for (int i = 0; i < g_mfN; i++) {
            if (g_mfBid[i][0]) { unsigned h = ceHashStr(g_mfBid[i]);
                while (g_hashMfBid[h]) { if (strEqNoCase(g_mfBid[g_hashMfBid[h]-1], g_mfBid[i])) break; h = (h + 1) & (CE_HASH_N - 1); }
                if (!g_hashMfBid[h]) g_hashMfBid[h] = i + 1; }
            if (g_mfName[i][0]) { unsigned h = ceHashStr(g_mfName[i]);
                while (g_hashMfName[h]) { if (strEqNoCase(g_mfName[g_hashMfName[h]-1], g_mfName[i])) break; h = (h + 1) & (CE_HASH_N - 1); }
                if (!g_hashMfName[h]) g_hashMfName[h] = i + 1;
                else { int j = g_hashMfName[h] - 1;
                    /* 同名但 bid/文件不同=多义;同 bid 同文件多区服重复不算 */
                    if (!strEqNoCase(g_mfBid[j], g_mfBid[i]) ||
                        !strEqNoCase(g_mfFile[j], g_mfFile[i]))
                        g_hashMfNameAmb[h] = 1; } }
        }
        g_hashMfGen = g_mfGen;
    }
}
static const char *hashIconPath(const char *name) {
    if (!name || !name[0]) return NULL;
    hashEnsure();
    unsigned h = ceHashStr(name);
    while (g_hashIcon[h]) {
        int i = g_hashIcon[h] - 1;
        if (strEqNoCase(g_iconName[i], name)) return g_iconPath[i];
        h = (h + 1) & (CE_HASH_N - 1);
    }
    return NULL;
}
/* 按 App 名找图标文件:同名多文件多义返回 NULL 留未匹配,不取首个。
   bid/文件名精确查找走 hashIconPath,不受同名多义影响(bid 精确优先)。 */
static const char *hashIconPathByName(const char *name) {
    if (!name || !name[0]) return NULL;
    hashEnsure();
    unsigned h = ceHashStr(name);
    while (g_hashIcon[h]) {
        int i = g_hashIcon[h] - 1;
        if (strEqNoCase(g_iconName[i], name))
            return g_hashIconAmb[h] ? NULL : g_iconPath[i];
        h = (h + 1) & (CE_HASH_N - 1);
    }
    return NULL;
}
static int hashMfIdx(int *tab, const char *key, int byName) {
    if (!key || !key[0]) return -1;
    hashEnsure();
    unsigned h = ceHashStr(key);
    while (tab[h]) {
        int i = tab[h] - 1;
        if (strEqNoCase(byName ? g_mfName[i] : g_mfBid[i], key)) {
            if (byName && g_hashMfNameAmb[h]) return -1;   /* 同名多候选不取首个 */
            return i;
        }
        h = (h + 1) & (CE_HASH_N - 1);
    }
    return -1;
}
/* ---------- 绑定排除集(2026-12-25 真机:清空后还是有) ----------
   根因:已匹配不只来自 bindings 手动绑定,manifest 清单/文件名=BundleID
   的自动匹配不经 bindings 表,清空只删表自动匹配仍在,界面看似没清。
   口径:清空/取消的 ID 记入排除集(SQLite KV 持久化,重进仍排除),
   自动匹配/已匹配计数/ID 列表已替换标/导出全部尊重排除集;
   恢复图标 ID 同时解除排除;手动重新绑定解除该 ID 排除。
   身份认 Bundle ID(同名不同 ID 不连坐),无 bid 条目才认名字。 */
#define MAX_EXCL 3200
static char g_exclBid[MAX_EXCL][160];
static char g_exclName[MAX_EXCL][72];
static int g_exclN;
static int g_exclLoaded;
static void exclLoad(void) {
    if (g_exclLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;   /* 仓储未开不标记已加载,下次重试 */
    /* ids_kv_get 的 -1 不区分无值/失败:先查长度,再以 DB 健康探针区分——
       DB 读不出条数=真失败不标记 loaded(下次重试),DB 健康而无值=确无排除集。
       旧版先置 loaded 再读,一次失败(OOM/DB 抖动)排除集永久为空。 */
    long need = ids_kv_get(g_store, "binding_excluded", "all", NULL, 0);
    if (need < 0) {
        if (ids_id_count(g_store) < 0) return;   /* 失败:不标记,下次重试 */
        g_exclLoaded = 1;   /* 无值:确无排除集(保留内存中已追加条目) */
        return;
    }
    char *txt = (char *)malloc((size_t)need + 1);
    if (!txt) return;   /* OOM 不标记,下次重试 */
    if (ids_kv_get(g_store, "binding_excluded", "all", txt,
                   (unsigned long)need + 1) != need) {
        free(txt); return;   /* 读失败/值已变长:不标记,下次重试 */
    }
    txt[need] = 0;
    char *q = txt;
    while (*q && g_exclN < MAX_EXCL) {
        char *eol = strchr(q, '\n');
        if (eol) *eol = 0;
        char *tab = strchr(q, '\t');
        const char *nm = "";
        if (tab) { *tab = 0; nm = tab + 1; }
        if (q[0] || nm[0]) {
            int dup = 0;   /* 与内存已追加条目合并去重,不清 g_exclN */
            for (int i = 0; i < g_exclN; i++)
                if (strEqNoCase(g_exclBid[i], q) && strEqNoCase(g_exclName[i], nm)) { dup = 1; break; }
            if (!dup) {
                snprintf(g_exclBid[g_exclN], sizeof(g_exclBid[0]), "%s", q);
                snprintf(g_exclName[g_exclN], sizeof(g_exclName[0]), "%s", nm);
                g_exclN++;
            }
        }
        if (!eol) break;
        q = eol + 1;
    }
    free(txt);
    g_exclLoaded = 1;   /* 全部读完才标记 */
}
static int exclSave(void) {
    exclLoad(); if (!g_exclLoaded) return 0; /* db115 加载失败不覆盖DB旧集 */
    storeEnsureOpen();
    if (!storeReady()) return 0;
    if (g_exclN <= 0) return ids_kv_delete(g_store, "binding_excluded", "all") == 0;
    size_t cap = 1024 + (size_t)g_exclN * (160 + 72);
    char *buf = (char *)malloc(cap);
    if (!buf) return 0;
    size_t w = 0;
    for (int i = 0; i < g_exclN; i++)
        w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\n", g_exclBid[i], g_exclName[i]);
    int ok = ids_kv_set(g_store, "binding_excluded", "all", buf, (unsigned long)w) == 0;
    free(buf);
    return ok;
}
static int exclHas(const char *bid, const char *name) {
    exclLoad();
    for (int i = 0; i < g_exclN; i++) {
        if (bid && bid[0] && g_exclBid[i][0] && strEqNoCase(g_exclBid[i], bid)) return 1;
        if ((!bid || !bid[0]) && name && name[0] && !g_exclBid[i][0] &&
            g_exclName[i][0] && strEqNoCase(g_exclName[i], name)) return 1;
    }
    return 0;
}
/* 内存追加一条排除(不落盘,调用方批量 exclSave);已在集内返回0 */
static int exclAddMem(const char *bid, const char *name) {
    if ((!bid || !bid[0]) && (!name || !name[0])) return 0;
    if (exclHas(bid, name)) return 0;
    if (g_exclN >= MAX_EXCL) return 0;
    snprintf(g_exclBid[g_exclN], sizeof(g_exclBid[0]), "%s", bid ? bid : "");
    snprintf(g_exclName[g_exclN], sizeof(g_exclName[0]), "%s", name ? name : "");
    g_exclN++;
    return 1;
}
/* 解除某 ID 排除并落盘(手动重绑/恢复时);无排除也算成功 */
static int exclRemoveBid(const char *bid) {
    if (!bid || !bid[0]) return 1;
    exclLoad();
    int changed = 0;
    for (int i = 0; i < g_exclN;) {
        if (g_exclBid[i][0] && strEqNoCase(g_exclBid[i], bid)) {
            g_exclN--; changed = 1;
            if (i < g_exclN) {
                snprintf(g_exclBid[i], sizeof(g_exclBid[0]), "%s", g_exclBid[g_exclN]);
                snprintf(g_exclName[i], sizeof(g_exclName[0]), "%s", g_exclName[g_exclN]);
            }
            continue;
        }
        i++;
    }
    if (!changed) return 1;
    return exclSave();
}

/* manifest 里的 Bundle ID 找图标 */
static const char *mapGet(const char *bid);
static int fileOk(const char *pth);
static const char *iconForBid(const char *bid, const char *name);
static const char *manifestIconFor(const char *bid, const char *name) {
    if (exclHas(bid, name)) return NULL;   /* 已清空/取消:自动匹配不再显示已替换 */
    const char *mp = (bid && bid[0]) ? mapGet(bid) : NULL;   /* 手动绑定优先，右侧缩略图与已匹配计数都走这里 */
    if (mp && fileOk(mp)) return mp;
    int i = hashMfIdx(g_hashMfBid, bid, 0);
    if (i < 0) i = hashMfIdx(g_hashMfName, name, 1);
    if (i >= 0) {
        const char *f = g_mfFile[i][0] ? g_mfFile[i] : (g_mfBid[i][0] ? g_mfBid[i] : NULL);
        const char *p = hashIconPath(f);
        if (p) return p;
    }
    /* 重复 bid 首条无图时线性兜底（罕见，不影响常态性能),单趟扫完:
       bid 精确重复条目优先;按名只认无 bid 的 manifest 条目(有 bid
       且与查询 bid 不同的同名条目是别的 App,不许同名误配),无 bid
       同名多于一条=多义,留未匹配不取首个。 */
    { const char *bidPath = NULL, *namePath = NULL; int nameHits = 0;
      for (int k = 0; k < g_mfN; k++) {
          if (k == i) continue;
          int bidHit = bid && bid[0] && strEqNoCase(g_mfBid[k], bid);
          int nameHit = !bidHit && name && name[0] && !g_mfBid[k][0] &&
                        strEqNoCase(g_mfName[k], name);
          if (!bidHit && !nameHit) continue;
          const char *f = g_mfFile[k][0] ? g_mfFile[k] : (g_mfBid[k][0] ? g_mfBid[k] : NULL);
          const char *p = hashIconPath(f);
          if (bidHit) { if (p && !bidPath) bidPath = p; }
          else { nameHits++; if (p && !namePath) namePath = p; }
      }
      if (bidPath) return bidPath;
      if (nameHits == 1) return namePath;
      return NULL; }
}

/* 不区分大小写的子串查找 */
static int containsNoCase(const char *hay, const char *needle) {
    if (!hay || !needle || !needle[0]) return 0;
    size_t nl = strlen(needle);
    for (const char *p = hay; *p; p++) {
        size_t k = 0;
        while (k < nl) {
            char x = p[k], y = needle[k];
            if (!x) return 0;
            if (x >= 'A' && x <= 'Z') x += 32;
            if (y >= 'A' && y <= 'Z') y += 32;
            if (x != y) break;
            k++;
        }
        if (k == nl) return 1;
    }
    return 0;
}

/* 前缀忽略大小写匹配：用于把名字开头就命中的候选排到最前 */
static int startsNoCase(const char *hay, const char *needle) {
    if (!hay || !needle || !needle[0]) return 0;
    size_t nl = strlen(needle);
    if (strlen(hay) < nl) return 0;
    for (size_t i = 0; i < nl; i++) {
        char x = hay[i], y = needle[i];
        if (x >= 'A' && x <= 'Z') x += 32;
        if (y >= 'A' && y <= 'Z') y += 32;
        if (x != y) return 0;
    }
    return 1;
}

/* 名称首字母分组：0..25 = A..Z，26 = 数字/符号/中文归入 # */
/* 中文名转拼音排序键：Mandarin-Latin 再去声调，英文原样小写。
   旧版按 UTF-8 字节排、分组取名字里第一个英文字母，中文名全乱（3D 的 D 成组）。 */
static char g_pyName[2048][96]; static char g_pyKey[2048][80]; static int g_pyN;
static void makePinyinKey(const char *name, char *out, size_t cap) {
    out[0] = 0;
    if (!name || !name[0]) return;
    if (g_pyN < 0 || g_pyN > 2048) g_pyN = 0;
    for (int i = 0; i < g_pyN; i++)
        if (strcmp(g_pyName[i], name) == 0) { snprintf(out, cap, "%s", g_pyKey[i]); return; }
    id_t str = ns(name);
    id_t py = NULL;
    if (str && respondsTo(str, "stringByApplyingTransform:options:")) {
        py = mCN(str, "stringByApplyingTransform:options:", ns("Mandarin-Latin"), 0UL);
        if (py && respondsTo(py, "stringByApplyingTransform:options:"))
            py = mCN(py, "stringByApplyingTransform:options:", ns("Latin-ASCII"), 0UL);
    }
    const char *u = py ? utf8(py) : name;
    size_t w = 0;
    for (const char *q = u; *q && w + 1 < cap; q++) {
        unsigned char c = (unsigned char)*q;
        if (c >= 'A' && c <= 'Z') c += 32;
        if (c == ' ' || c == '\t') continue;
        out[w++] = (char)c;
    }
    out[w] = 0;
    if (!out[0]) snprintf(out, cap, "%s", name);
    if (g_pyN < 2048) {
        snprintf(g_pyName[g_pyN], 96, "%s", name);
        snprintf(g_pyKey[g_pyN], 80, "%s", out);
        g_pyN++;
    }
}
static int keyFirstLetter(const char *key) {
    if (key && key[0] >= 'a' && key[0] <= 'z') return key[0] - 'a';
    return 26;
}

/* 不区分大小写词典序：a<b 返回 -1，相等 0，a>b 返回 1 */
static int nameCompareNoCase(const char *a, const char *b) {
    if (!a) a = "";
    if (!b) b = "";
    while (*a && *b) {
        char x = (*a >= 'A' && *a <= 'Z') ? (char)(*a + 32) : *a;
        char y = (*b >= 'A' && *b <= 'Z') ? (char)(*b + 32) : *b;
        if (x != y) return (x < y) ? -1 : 1;
        a++; b++;
    }
    if (!*a && !*b) return 0;
    return *a ? 1 : -1;
}

/* 已入库按名称 A-Z 排序，结果写进 g_dbOrder（存原始下标） */
static int dbOrderCmp(const void *a, const void *b) {
    int ia = *(const int *)a, ib = *(const int *)b;
    if (ia < 0 || ia >= g_dbCap) ia = 0;
    if (ib < 0 || ib >= g_dbCap) ib = 0;
    int ga = keyFirstLetter(g_dbKey[ia]), gb = keyFirstLetter(g_dbKey[ib]);
    if (ga != gb) return ga > gb ? 1 : -1;
    return nameCompareNoCase(g_dbKey[ia], g_dbKey[ib]);
}
extern void qsort(void *, unsigned long, unsigned long, int (*)(const void *, const void *));
static void buildDbOrder(void) {
    if (g_dbN < 0) g_dbN = 0;
    if (!dbEnsureCap(g_dbN)) return;
    for (int i = 0; i < g_dbN; i++) { g_dbOrder[i] = i; makePinyinKey(g_dbName[i], g_dbKey[i], sizeof(g_dbKey[0])); }
    if (g_dbN > 1) qsort(g_dbOrder, (unsigned long)g_dbN, sizeof(int), dbOrderCmp);
}

/* 自动匹配：先按 Bundle ID，再按 App 名（图标包两种命名都常见） */
/* ---------- 绑定映射：Bundle ID → 原图标文件（原图标包一个字节都不改） ---------- */
#define MAX_MAP 2000

static void mapFile(char *out, size_t cap) {
    snprintf(out, cap, "%s/绑定映射.txt", g_exportsDir);
}

static int fileOk(const char *pth) {
    if (!pth || !pth[0]) return 0;
    int fd = open(pth, 0);
    if (fd < 0) return 0;
    long sz = lseek(fd, 0, SEEK_END);
    close(fd);
    return sz > 0;   /* 存在且非空才算有;小文件/标记文件不再误判缺失 */
}

/* ---- 手动绑定自有目录(大改:picker 临时路径会失效,不能只记源路径) ----
   bindIconTo 先把图标复制进 exports/manual-bindings/ 再 mapSet 记新
   路径;复制失败不改旧映射。文件名 <safeBid>-mb<内容哈希16>-<序号>.<ext>:
   内容哈希让同一张图换 bid 重绑时仍能认出旧绑定(一图一 ID,mapGetSrc/
   mapRemoveIcon 按哈希令牌反查),序号让同 bid 重绑先写新文件、mapSet
   成功才删旧文件,失败旧映射与旧文件原样保留(原子替换)。 */
static int copyFileBytes(const char *src, const char *dst);
static int mapSet(const char *bid, const char *src);
static void manualBindMigrate(int force);
static void manualBindDir(char *out, size_t cap) {
    if (!g_exportsDir[0]) preparePaths();
    snprintf(out, cap, "%s/manual-bindings", g_exportsDir);
}
static int manualBindEnsureDir(void) {
    char d[MAX_PATH];
    if (!g_exportsDir[0]) preparePaths();
    if (!g_exportsDir[0]) return 0;
    mkdir(g_exportsDir, 0755);
    manualBindDir(d, sizeof(d));
    if (mkdir(d, 0755) != 0 && !dirExists(d)) return 0;
    return 1;
}
static int pathUnderDir(const char *path, const char *dir) {
    if (!path || !dir || !dir[0]) return 0;
    size_t dl = strlen(dir);
    return strncmp(path, dir, dl) == 0 && path[dl] == '/';
}
static int isManualBindPath(const char *path) {
    char d[MAX_PATH]; manualBindDir(d, sizeof(d));
    return pathUnderDir(path, d);
}
/* bid 作文件名的安全化:只留 [A-Za-z0-9._-],其余换 _;含 ".." 或
   首尾点一律改写,防目录穿越。改写过/超长时缀 bid 哈希防撞名。 */
static void manualBindSafeBid(const char *bid, char *out, size_t cap) {
    size_t w = 0; int changed = 0;
    for (const char *q = bid ? bid : ""; *q && w + 1 < cap && w < 110; q++) {
        unsigned char c = (unsigned char)*q;
        int ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                 (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_';
        if (!ok) changed = 1;
        out[w++] = ok ? (char)c : '_';
    }
    if (bid && strlen(bid) > w) changed = 1;
    out[w] = 0;
    if (strstr(out, "..") || out[0] == '.' || (w > 0 && out[w - 1] == '.')) {
        changed = 1;
        for (size_t i = 0; i < w; i++) if (out[i] == '.') out[i] = '_';
    }
    if (!out[0]) { snprintf(out, cap, "unknown"); changed = 1; }
    if (changed) {
        unsigned h = 2166136261u;
        for (const char *q = bid ? bid : ""; *q; q++)
            h = (h ^ (unsigned char)*q) * 16777619u;
        size_t l = strlen(out);
        snprintf(out + l, cap - l, "-%08x", h);
    }
}
/* 扩展名按文件头定,文件头认不出才看原扩展名白名单;都不认返回 0 */
static int manualBindExt(const char *src, char *out, size_t cap) {
    unsigned char b[16]; long n = 0;
    int fd = open(src, 0);
    if (fd >= 0) { n = read(fd, b, sizeof(b)); close(fd); }
    const char *ext = NULL;
    if (n >= 8 && b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') ext = "png";
    else if (n >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) ext = "jpg";
    else if (n >= 6 && memcmp(b, "GIF8", 4) == 0) ext = "gif";
    else if (n >= 12 && memcmp(b, "RIFF", 4) == 0 && memcmp(b + 8, "WEBP", 4) == 0) ext = "webp";
    else if (n >= 2 && b[0] == 'B' && b[1] == 'M') ext = "bmp";
    else if (n >= 12 && memcmp(b + 4, "ftyp", 4) == 0 &&
             (memcmp(b + 8, "heic", 4) == 0 || memcmp(b + 8, "heix", 4) == 0 ||
              memcmp(b + 8, "mif1", 4) == 0 || memcmp(b + 8, "avif", 4) == 0)) ext = "heic";
    if (!ext) {
        const char *base = strrchr(src, '/'); base = base ? base + 1 : src;
        const char *dot = strrchr(base, '.');
        if (dot && dot[1]) {
            static const char *const kExt[] = { "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "bmp" };
            for (unsigned i = 0; i < sizeof(kExt) / sizeof(kExt[0]); i++)
                if (strEqNoCase(dot + 1, kExt[i])) { ext = kExt[i]; break; }
        }
    }
    if (!ext) return 0;
    snprintf(out, cap, "%s", ext);
    return 1;
}
/* 内容哈希(大小+前 256KB):同一张图不同源路径仍认同一图 */
static int manualBindContentHash(const char *src, char *out, size_t cap) {
    int fd = open(src, 0);
    if (fd < 0) return 0;
    long sz = lseek(fd, 0, SEEK_END);
    if (sz <= 0 || lseek(fd, 0, SEEK_SET) < 0) { close(fd); return 0; }
    unsigned long long h = 1469598103934665603ULL ^ (unsigned long long)sz;
    unsigned char buf[8192]; long left = sz > 262144 ? 262144 : sz;
    while (left > 0) {
        long r = read(fd, buf, left > (long)sizeof(buf) ? sizeof(buf) : (size_t)left);
        if (r < 0 && errno == 4) continue;
        if (r <= 0) { close(fd); return 0; }
        for (long i = 0; i < r; i++) { h ^= buf[i]; h *= 1099511628211ULL; }
        left -= r;
    }
    close(fd);
    snprintf(out, cap, "%016llx", h);
    return 1;
}
/* 路径里抽 -mb<16hex>- 令牌,无则返回 0 */
static int manualBindToken(const char *path, char *out, size_t cap) {
    if (!path) return 0;
    for (const char *p = path; (p = strstr(p, "-mb")) != NULL; p += 3) {
        const char *q = p + 3; int ok = 1;
        for (int i = 0; i < 16; i++) {
            char c = q[i];
            if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) { ok = 0; break; }
        }
        if (ok && q[16] == '-') { snprintf(out, cap, "%.16s", q); return 1; }
    }
    return 0;
}

static int mapLoadCb(void *ctx, const char *bid, const char *icon) {
    (void)ctx;
    if (g_mapN >= MAX_MAP) return 1;
    if (strlen(bid) >= 160 || strlen(icon) >= MAX_PATH) return 0;
    snprintf(g_mapBid[g_mapN], sizeof(g_mapBid[0]), "%s", bid);
    snprintf(g_mapPath[g_mapN], sizeof(g_mapPath[0]), "%s", icon);
    g_mapN++;
    return 0;
}
static void mapLoad(void) {
    g_mapN = 0;
    if (!g_exportsDir[0]) preparePaths();
    storeEnsureOpen();
    if (storeReady()) {   /* P2:绑定走 bindings 表 */
        ids_binding_list(g_store, "", mapLoadCb, NULL);
        traceNum("STEP map.load=", g_mapN);
        manualBindMigrate(0);   /* 旧外部/临时路径映射迁入自有目录(每进程一次) */
        return;
    }
    /* 降级:仓储不可用才读旧 txt(只读) */
    char pth[MAX_PATH];
    mapFile(pth, sizeof(pth));
    static char t[2097152];
    int n = readFileBytes(pth, t, sizeof(t) - 1);
    if (n <= 0) return;
    t[n] = 0;
    const char *q = t;
    while (*q && g_mapN < MAX_MAP) {
        const char *eol = strchr(q, '\n');
        const char *end = eol ? eol : q + strlen(q);
        if (end > q && *q != '#' && *q != '=') {
            const char *tab = q;
            while (tab < end && *tab != '\t') tab++;
            if (tab < end) {
                size_t bl = (size_t)(tab - q);
                const char *sp = tab + 1;
                size_t sl = (size_t)(end - sp);
                if (bl > 0 && bl < 160 && sl > 0 && sl < MAX_PATH) {
                    memcpy(g_mapBid[g_mapN], q, bl);
                    g_mapBid[g_mapN][bl] = 0;
                    memcpy(g_mapPath[g_mapN], sp, sl);
                    g_mapPath[g_mapN][sl] = 0;
                    g_mapN++;
                }
            }
        }
        if (!eol) break;
        q = eol + 1;
    }
    traceNum("STEP map.load=", g_mapN);
}

static void mapSave(void) {
    /* P2:绑定已增量写进 bindings 表,这里只刷新导出快照,
       不再每次全量 O_TRUNC 重写绑定映射.txt(截断即毁绑定)。 */
    if (storeReady()) { storeExportBindingSnapshot(); return; }
    appLog("P2绑定保存跳过:仓储不可用 %s", g_storeErr);
}

static const char *mapGet(const char *bid) {
    if (!bid || !bid[0]) return NULL;
    const char *fallback = NULL;
    for (int i = g_mapN - 1; i >= 0; i--) {
        if (!strEqNoCase(g_mapBid[i], bid)) continue;
        if (fileOk(g_mapPath[i])) return g_mapPath[i];
        if (!fallback) fallback = g_mapPath[i];
    }
    if (fallback) {
        /* 重签覆盖安装后容器路径会变，旧绝对路径失效：按文件名在当前图标里找回 */
        const char *base = strrchr(fallback, '/');
        base = base ? base + 1 : fallback;
        char stem[200]; snprintf(stem, sizeof(stem), "%s", base);
        char *dot = strrchr(stem, '.'); if (dot) *dot = 0;
        for (int i = 0; i < g_iconN; i++)
            if (strEqNoCase(g_iconName[i], stem) || strEqNoCase(g_iconName[i], base))
                return g_iconPath[i];
    }
    return fallback;
}

/* 该 ID 当前绑定了几张图标（一个 ID 可挂多张） */
static int mapCountBid(const char *bid) {
    if (!bid || !bid[0]) return 0;
    int c = 0;
    for (int i = 0; i < g_mapN; i++) if (strEqNoCase(g_mapBid[i], bid)) c++;
    return c;
}

/* 取该 ID 绑定的第 k 张（0 起）；超出返回 NULL */
/* 按图标路径反查：这张图当前绑给了哪个 ID（无则 NULL）。
   手动绑定已复制进自有目录,源路径与映射路径不同:精确路径查不到时
   按内容哈希令牌反查,同一张图仍认得出已绑给谁。 */
static const char *mapGetSrc(const char *src) {
    if (!src || !src[0]) return NULL;
    for (int i = 0; i < g_mapN; i++)
        if (strEqNoCase(g_mapPath[i], src)) return g_mapBid[i];
    char tok[20];
    if (manualBindToken(src, tok, sizeof(tok)) ||
        (fileOk(src) && manualBindContentHash(src, tok, sizeof(tok)))) {
        for (int i = 0; i < g_mapN; i++) {
            char t2[20];
            if (manualBindToken(g_mapPath[i], t2, sizeof(t2)) &&
                strcmp(t2, tok) == 0) return g_mapBid[i];
        }
    }
    return NULL;
}

static int mapSet(const char *bid, const char *src) {
    if (!bid || !bid[0] || !src || !src[0]) return 0;
    storeEnsureOpen();
    if (!storeReady()) { appLog("P2绑定失败:仓储不可用"); return 0; }
    int exists = 0, srcN = 0;
    for (int i = 0; i < g_mapN; i++) {
        /* 同图旧绑+同 ID 旧图都会被本次替换腾位(DB 主键 pack+bid
           本就一 ID 一图,内存旧版只清同图,同 ID 换图留双条目) */
        if (strEqNoCase(g_mapPath[i], src) ||
            strEqNoCase(g_mapBid[i], bid)) srcN++;
        if (strEqNoCase(g_mapBid[i], bid) && strEqNoCase(g_mapPath[i], src))
            exists = 1;
    }
    /* 满额但同图/同ID换绑会先腾位,不误拒 */
    if (!exists && g_mapN - srcN >= MAX_MAP) return 0;
    /* 手动重新绑定解除该 ID 排除(清空/取消后点卡重绑即恢复显示);
       先解除落盘,绑定事务失败再加回排除回滚,不留半状态 */
    int wasExcluded = exclHas(bid, NULL);
    if (wasExcluded && !exclRemoveBid(bid)) {
        appLog("P2绑定失败:解除排除落盘失败");
        return 0;
    }
    /* 先写 DB 成功再改内存:一图一 ID 的删旧+插入包事务,
       任一步失败回滚,内存原样不动并报错(旧版先删内存再写 DB,
       写失败内存与 DB 不一致且旧绑定找不回) */
    if (ids_store_begin(g_store) != 0) {
        if (wasExcluded && exclAddMem(bid, NULL)) exclSave();   /* 排除回滚 */
        appLog("P2绑定失败:事务开启失败 %s", ids_store_last_error(g_store));
        return 0;
    }
    int ok = ids_binding_delete_icon(g_store, "", src) == 0 &&
             ids_binding_set(g_store, "", bid, src) == 0 &&
             ids_store_commit(g_store) == 0;
    if (!ok) {
        ids_store_rollback(g_store);
        if (wasExcluded && exclAddMem(bid, NULL)) exclSave();   /* 排除回滚 */
        appLog("P2绑定失败:DB 写入失败已回滚 %s", ids_store_last_error(g_store));
        return 0;
    }
    /* DB 成功后同步内存:清掉该 src 旧绑定(跨 ID 一并解绑)与该
       bid 旧图(一 ID 一图防双绑,同 DB 主键口径)再追加 */
    for (int i = 0; i < g_mapN; ) {
        if (strEqNoCase(g_mapPath[i], src) ||
            strEqNoCase(g_mapBid[i], bid)) {
            g_mapN--;
            if (i < g_mapN) {
                snprintf(g_mapBid[i], sizeof(g_mapBid[0]), "%s", g_mapBid[g_mapN]);
                snprintf(g_mapPath[i], sizeof(g_mapPath[0]), "%s", g_mapPath[g_mapN]);
            }
            g_mapBid[g_mapN][0] = 0; g_mapPath[g_mapN][0] = 0;
            continue;
        }
        i++;
    }
    snprintf(g_mapBid[g_mapN], sizeof(g_mapBid[0]), "%s", bid);
    snprintf(g_mapPath[g_mapN], sizeof(g_mapPath[0]), "%s", src);
    g_mapN++;
    mapSave();
    return 1;
}

/* 解绑某 ID 的全部图标绑定（删除库条目时一并清理）。
   返回 1=DB 已删(删 0 条也算成功)并同步内存;0=失败,内存不动。 */
static int mapRemoveBid(const char *bid) {
    if (!bid || !bid[0]) return 0;
    storeEnsureOpen();
    if (!storeReady()) { appLog("P2解绑失败:仓储不可用"); return 0; }
    if (ids_binding_delete(g_store, "", bid, NULL) != 0) {
        appLog("P2解绑失败:DB 删除失败 %s", ids_store_last_error(g_store));
        return 0;
    }
    for (int i = 0; i < g_mapN;) {
        if (strEqNoCase(g_mapBid[i], bid)) {
            g_mapN--;
            if (i < g_mapN) {
                snprintf(g_mapBid[i], sizeof(g_mapBid[0]), "%s", g_mapBid[g_mapN]);
                snprintf(g_mapPath[i], sizeof(g_mapPath[0]), "%s", g_mapPath[g_mapN]);
            }
            g_mapBid[g_mapN][0] = 0; g_mapPath[g_mapN][0] = 0;
            continue;
        }
        i++;
    }
    mapSave();
    return 1;
}

/* 取消单张图标的绑定(按映射路径精确删);返回1=DB已删并同步内存,
   0=失败内存不动。内部清理旧条目走这个,不按令牌扩大删除范围
   (同图新副本与旧条目同令牌,扩大删会误删刚绑的新条目)。 */
static int mapRemoveIconExact(const char *src) {
    if (!src || !src[0]) return 0;
    storeEnsureOpen();
    if (!storeReady()) { appLog("取消绑定失败:仓储不可用"); return 0; }
    if (ids_binding_delete_icon(g_store, "", src) != 0) {
        appLog("取消绑定失败:DB 删除失败 %s", ids_store_last_error(g_store));
        return 0;
    }
    for (int i = 0; i < g_mapN;) {
        if (strEqNoCase(g_mapPath[i], src)) {
            g_mapN--;
            if (i < g_mapN) {
                snprintf(g_mapBid[i], sizeof(g_mapBid[0]), "%s", g_mapBid[g_mapN]);
                snprintf(g_mapPath[i], sizeof(g_mapPath[0]), "%s", g_mapPath[g_mapN]);
            }
            g_mapBid[g_mapN][0] = 0; g_mapPath[g_mapN][0] = 0;
            continue;
        }
        i++;
    }
    mapSave();   /* 导出快照同步 */
    return 1;
}
/* 取消单张图标的绑定(按源路径):手动绑定映射记的是自有目录副本
   路径,传入源路径时按内容哈希令牌解析出实际映射路径一并删。
   取消后该 ID 回到未绑定,导出不再带这张图。 */
/* ---- 绑定备份/恢复(2026-12-25:清空后重进不自动恢复,靠恢复功能找回) ----
   备份存 SQLite KV(ns=binding_backup),格式 bid\t图标路径 每行一条。
   清空前整份覆盖备份;单个取消时把取消的那条并入备份(去重)。
   恢复后备份保留,到下次清空才覆盖,防恢复错了没法再来。 */
static int mapBackupWrite(const char *txt, unsigned long len) {
    storeEnsureOpen();
    if (!storeReady()) return 0;
    return ids_kv_set(g_store, "binding_backup", "all", txt, len) == 0;
}
static char *mapBackupRead(long *len) {
    storeEnsureOpen();
    if (!storeReady()) { if (len) *len = 0; return NULL; }
    return storeKvGet("binding_backup", "all", len);
}
static int mapBackupCount(void) {
    long len = 0; char *txt = mapBackupRead(&len);
    if (!txt) return 0;
    int n = 0;
    for (long i = 0; i < len; i++) if (txt[i] == '\n') n++;
    free(txt);
    return n;
}
/* 当前全部已匹配条目(手动绑定+manifest/文件名自动匹配,按 bid 去重)。
   清空必须连自动匹配一起清,否则清空后界面仍显示已替换(真机根因)。
   调用方 free 三个数组;返回条数,-1=内存不足。 */
static int mapCollectMatched(char (**outBid)[160], char (**outName)[72], char (**outPath)[MAX_PATH]) {
    int cap = MAX_EXCL;
    char (*bids)[160] = (char (*)[160])calloc((size_t)cap, sizeof(char[160]));
    char (*names)[72] = (char (*)[72])calloc((size_t)cap, sizeof(char[72]));
    char (*paths)[MAX_PATH] = (char (*)[MAX_PATH])calloc((size_t)cap, sizeof(char[MAX_PATH]));
    if (!bids || !names || !paths) { free(bids); free(names); free(paths); return -1; }
    int n = 0;
    for (int pass = 0; pass < 3; pass++) {
        int tot = pass == 0 ? g_mapN : (pass == 1 ? g_mfN : g_dbN);
        for (int i = 0; i < tot && n < cap; i++) {
            const char *bid = NULL, *nm = NULL, *pth = NULL;
            if (pass == 0) { bid = g_mapBid[i]; pth = g_mapPath[i]; nm = dbNameForBid(bid); }
            else if (pass == 1) { bid = g_mfBid[i]; nm = g_mfName[i]; pth = manifestIconFor(bid, nm); }
            else { bid = g_dbBid[i]; nm = g_dbName[i]; pth = iconForBid(bid, nm); }
            if (!bid || !bid[0] || !pth || !pth[0]) continue;
            int dup = 0;
            for (int k = 0; k < n; k++) if (strEqNoCase(bids[k], bid)) { dup = 1; break; }
            if (dup) continue;
            snprintf(bids[n], sizeof(bids[0]), "%s", bid);
            snprintf(names[n], sizeof(names[0]), "%s", nm ? nm : "");
            snprintf(paths[n], sizeof(paths[0]), "%s", pth);
            n++;
        }
    }
    *outBid = bids; *outName = names; *outPath = paths;
    return n;
}
/* 可清空条数(手动+自动匹配);管理页入口显示/隐藏与计数用 */
static int mapClearableCount(void) {
    char (*b)[160] = NULL, (*nm)[72] = NULL, (*p)[MAX_PATH] = NULL;
    int n = mapCollectMatched(&b, &nm, &p);
    free(b); free(nm); free(p);
    return n < 0 ? g_mapN : n;
}
/* 整份备份当前全部已匹配(手动+自动,清空前);失败返回0,调用方中止清空。
   旧备份里仍被排除的条目并入保留,二次清空不丢首次备份。 */
static int mapBackupAll(void) {
    char (*b)[160] = NULL, (*nm)[72] = NULL, (*p)[MAX_PATH] = NULL;
    int n = mapCollectMatched(&b, &nm, &p);
    if (n < 0) return 0;
    long oldLen = 0; char *old = mapBackupRead(&oldLen);
    size_t cap = 1024 + (size_t)(n + g_exclN) * (160 + MAX_PATH) + (size_t)oldLen;
    char *buf = (char *)malloc(cap);
    if (!buf) { free(b); free(nm); free(p); free(old); return 0; }
    size_t w = 0;
    for (int i = 0; i < n; i++)
        w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\n", b[i], p[i]);
    if (old && oldLen > 0) {
        char *q = old;
        while (*q) {
            char *eol = strchr(q, '\n');
            size_t ll = eol ? (size_t)(eol - q) : strlen(q);
            char line[160 + MAX_PATH + 4];
            if (ll > 0 && ll < sizeof(line)) {
                memcpy(line, q, ll); line[ll] = 0;
                char *tab = strchr(line, '\t');
                if (tab) {
                    *tab = 0;
                    int inNew = 0;
                    for (int i = 0; i < n; i++) if (strEqNoCase(b[i], line)) { inNew = 1; break; }
                    if (!inNew && exclHas(line, NULL))
                        w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\n", line, tab + 1);
                }
            }
            if (!eol) break;
            q = eol + 1;
        }
    }
    int ok = mapBackupWrite(buf, (unsigned long)w);
    free(buf); free(b); free(nm); free(p); free(old);
    return ok;
}
/* 备份整行精确查重:旧版 strstr 子串匹配,bid/路径是另一条的子串
   (如 com.a 是 com.ab 前缀且路径相连)会被误判已备份而跳过。 */
static int mapBackupHasLine(const char *txt, long len, const char *line) {
    if (!txt || len <= 0 || !line) return 0;
    size_t ll = strlen(line);
    if (ll > 0 && line[ll - 1] == '\n') ll--;
    const char *q = txt, *end = txt + len;
    while (q < end) {
        const char *eol = memchr(q, '\n', (size_t)(end - q));
        const char *le = eol ? eol : end;
        if ((size_t)(le - q) == ll && memcmp(q, line, ll) == 0) return 1;
        if (!eol) break;
        q = eol + 1;
    }
    return 0;
}
/* 把一条自动匹配并入备份(单个取消自动匹配时;手动条目走 mapBackupMerge) */
static int mapBackupAddLine(const char *bid, const char *path) {
    if (!bid || !bid[0] || !path || !path[0]) return 1;
    long len = 0; char *old = mapBackupRead(&len);
    char line[160 + MAX_PATH + 4];
    snprintf(line, sizeof(line), "%s\t%s\n", bid, path);
    if (mapBackupHasLine(old, len, line)) { free(old); return 1; }
    size_t cap = (size_t)len + sizeof(line) + 16;
    char *buf = (char *)malloc(cap);
    if (!buf) { free(old); return 0; }
    size_t w = 0;
    if (old && len > 0) { memcpy(buf, old, (size_t)len); w = (size_t)len; }
    w += (size_t)snprintf(buf + w, cap - w, "%s", line);
    int ok = mapBackupWrite(buf, (unsigned long)w);
    free(buf); free(old);
    return ok;
}
/* 单个取消前把将被取消的条目并入备份(bid 非空按 bid,src 非空按路径) */
static int mapBackupMerge(const char *bid, const char *src) {
    long len = 0; char *old = mapBackupRead(&len);
    size_t cap = (size_t)len + 1024 + (size_t)g_mapN * (160 + MAX_PATH);
    char *buf = (char *)malloc(cap);
    if (!buf) { free(old); return 0; }
    size_t w = 0;
    if (old && len > 0) { memcpy(buf, old, (size_t)len); w = (size_t)len; }
    for (int i = 0; i < g_mapN; i++) {
        int hit = (src && src[0] && strEqNoCase(g_mapPath[i], src)) ||
                  (bid && bid[0] && strEqNoCase(g_mapBid[i], bid));
        if (!hit) continue;
        char line[160 + MAX_PATH + 4];
        snprintf(line, sizeof(line), "%s\t%s\n", g_mapBid[i], g_mapPath[i]);
        /* 整行精确查重(旧备份+本次已并入的都查),子串不算已备份 */
        if (mapBackupHasLine(buf, (long)w, line)) continue;
        w += (size_t)snprintf(buf + w, cap - w, "%s", line);
    }
    int ok = mapBackupWrite(buf, (unsigned long)w);
    free(buf); free(old);
    return ok;
}
/* 恢复图标 ID:把备份绑定全部写回 bindings(事务),同时解除排除集,
   手动绑定与自动匹配全回,计数/快照同步。
   一图一 ID:备份内同 bid 多图/同图多 bid 先到为准去重(整行精确,
   不用子串),写回时先删该图旧绑定与该 bid 旧图,不留一图多绑/
   一 ID 多图。任一步失败回滚到恢复前映射+排除集,不留半状态
   (旧版先落盘解除排除再写绑定,事务失败排除已解除回不去)。
   返回恢复条数,-1=失败/无备份。备份保留不清,下次清空才覆盖。 */
static int mapRestoreBackup(void) {
    long len = 0; char *txt = mapBackupRead(&len);
    if (!txt || len <= 0) { free(txt); return -1; }
    storeEnsureOpen();
    if (!storeReady()) { free(txt); return -1; }
    /* 解析+去重(先到为准):同 bid 只留第一张,同图只绑第一个 ID */
    char (*bids)[160] = (char (*)[160])calloc(MAX_MAP, sizeof(char[160]));
    char (*paths)[MAX_PATH] = (char (*)[MAX_PATH])calloc(MAX_MAP, sizeof(char[MAX_PATH]));
    if (!bids || !paths) { free(bids); free(paths); free(txt); return -1; }
    int n = 0, skipped = 0;
    char *q = txt;
    while (*q) {
        char *eol = strchr(q, '\n');
        if (eol) *eol = 0;
        char *tab = strchr(q, '\t');
        if (tab && tab > q && tab[1] &&
            strlen(q) < 160 && strlen(tab + 1) < MAX_PATH) {
            *tab = 0;
            int dup = 0;
            for (int k = 0; k < n; k++)
                if (strEqNoCase(bids[k], q) || strEqNoCase(paths[k], tab + 1)) { dup = 1; break; }
            if (dup || n >= MAX_MAP) skipped++;
            else {
                snprintf(bids[n], sizeof(bids[0]), "%s", q);
                snprintf(paths[n], sizeof(paths[0]), "%s", tab + 1);
                n++;
            }
        }
        if (!eol) break;
        q = eol + 1;
    }
    free(txt);
    if (n == 0) { free(bids); free(paths); return -1; }
    if (skipped > 0)
        appLog("恢复绑定:备份内 %d 条同ID多图/同图多ID已去重跳过", skipped);
    /* 恢复前快照:当前映射(回滚用)+排除集 */
    mapLoad();
    char (*snapBid)[160] = (char (*)[160])calloc(MAX_MAP, sizeof(char[160]));
    char (*snapPath)[MAX_PATH] = (char (*)[MAX_PATH])calloc(MAX_MAP, sizeof(char[MAX_PATH]));
    char (*snapExBid)[160] = (char (*)[160])calloc(MAX_EXCL, sizeof(char[160]));
    char (*snapExName)[72] = (char (*)[72])calloc(MAX_EXCL, sizeof(char[72]));
    if (!snapBid || !snapPath || !snapExBid || !snapExName) {
        free(bids); free(paths); free(snapBid); free(snapPath);
        free(snapExBid); free(snapExName);
        return -1;
    }
    int snapN = g_mapN < MAX_MAP ? g_mapN : MAX_MAP;
    for (int i = 0; i < snapN; i++) {
        snprintf(snapBid[i], sizeof(snapBid[0]), "%s", g_mapBid[i]);
        snprintf(snapPath[i], sizeof(snapPath[0]), "%s", g_mapPath[i]);
    }
    exclLoad();
    int snapExN = g_exclN < MAX_EXCL ? g_exclN : MAX_EXCL;
    for (int i = 0; i < snapExN; i++) {
        snprintf(snapExBid[i], sizeof(snapExBid[0]), "%s", g_exclBid[i]);
        snprintf(snapExName[i], sizeof(snapExName[0]), "%s", g_exclName[i]);
    }
    /* 事务写回:先删图旧绑+bid 旧图再插入,一图一 ID */
    int bad = 0;
    if (ids_store_begin(g_store) != 0) bad = 1;
    for (int i = 0; !bad && i < n; i++) {
        if (ids_binding_delete_icon(g_store, "", paths[i]) != 0 ||
            ids_binding_delete(g_store, "", bids[i], NULL) != 0 ||
            ids_binding_set(g_store, "", bids[i], paths[i]) != 0)
            bad = 1;
    }
    if (!bad && ids_store_commit(g_store) != 0) bad = 1;
    if (bad) {
        ids_store_rollback(g_store);
        appLog("恢复绑定失败已回滚到恢复前映射 %s", ids_store_last_error(g_store));
        free(bids); free(paths); free(snapBid); free(snapPath);
        free(snapExBid); free(snapExName);
        mapLoad();
        return -1;
    }
    /* 解除恢复 ID 的排除并落盘;落盘失败则绑定也回滚到恢复前 */
    int changed = 0;
    for (int i = 0; i < n; i++)
        for (int k = 0; k < g_exclN;) {
            if (g_exclBid[k][0] && strEqNoCase(g_exclBid[k], bids[i])) {
                g_exclN--; changed = 1;
                if (k < g_exclN) {
                    snprintf(g_exclBid[k], sizeof(g_exclBid[0]), "%s", g_exclBid[g_exclN]);
                    snprintf(g_exclName[k], sizeof(g_exclName[0]), "%s", g_exclName[g_exclN]);
                }
                continue;
            }
            k++;
        }
    if (changed && !exclSave()) {
        appLog("恢复绑定失败:排除集落盘失败,回滚到恢复前映射");
        /* 排除集内存回滚+落盘 */
        g_exclN = snapExN;
        for (int i = 0; i < snapExN; i++) {
            snprintf(g_exclBid[i], sizeof(g_exclBid[0]), "%s", snapExBid[i]);
            snprintf(g_exclName[i], sizeof(g_exclName[0]), "%s", snapExName[i]);
        }
        exclSave();
        /* 绑定回滚:清包后按快照重写(事务;快照上限 MAX_MAP 与 mapLoad 口径一致) */
        if (ids_store_begin(g_store) == 0) {
            int rbBad = ids_binding_clear_pack(g_store, "") != 0;
            for (int i = 0; !rbBad && i < snapN; i++)
                if (ids_binding_set(g_store, "", snapBid[i], snapPath[i]) != 0) rbBad = 1;
            if (rbBad || ids_store_commit(g_store) != 0) {
                ids_store_rollback(g_store);
                appLog("恢复绑定回滚失败:映射可能与恢复前不一致 %s",
                       ids_store_last_error(g_store));
            }
        } else {
            appLog("恢复绑定回滚失败:事务开启失败 %s", ids_store_last_error(g_store));
        }
        free(bids); free(paths); free(snapBid); free(snapPath);
        free(snapExBid); free(snapExName);
        mapLoad();
        mapSave();
        return -1;
    }
    free(bids); free(paths); free(snapBid); free(snapPath);
    free(snapExBid); free(snapExName);
    mapLoad();
    manualBindMigrate(1);   /* 备份里旧外部/临时路径顺手迁入自有目录 */
    mapSave();
    return n;
}

/* 清空全部图标包 ID 绑定+自动匹配关联:删 bindings 关系,并把全部
   已匹配 ID 记入排除集(manifest/文件名自动匹配不再显示已替换),
   不删图标包文件、不删 ID 库。清空前自动整份备份;备份/排除落盘
   失败中止清空。返回清掉条数(手动+自动去重),-1=失败。
   清空后重新进入不自动恢复,要用「恢复图标 ID」找回。 */
static int mapClearAll(void) {
    storeEnsureOpen();
    if (!storeReady()) { appLog("清空绑定失败:仓储不可用"); return -1; }
    char (*b)[160] = NULL, (*nm)[72] = NULL, (*p)[MAX_PATH] = NULL;
    int n = mapCollectMatched(&b, &nm, &p);
    if (n < 0) { appLog("清空绑定中止:收集已匹配失败"); return -1; }
    if (n == 0) { free(b); free(nm); free(p); return 0; }
    if (!mapBackupAll()) {
        free(b); free(nm); free(p);
        appLog("清空绑定中止:备份失败"); return -1;
    }
    exclLoad();
    int exclBefore = g_exclN;
    for (int i = 0; i < n; i++) exclAddMem(b[i], nm[i]);
    if (!exclSave()) {
        g_exclN = exclBefore;   /* 排除回滚,界面原样 */
        free(b); free(nm); free(p);
        appLog("清空绑定中止:排除集落盘失败"); return -1;
    }
    if (ids_binding_clear_pack(g_store, "") != 0) {
        g_exclN = exclBefore; exclSave();   /* 排除回滚 */
        free(b); free(nm); free(p);
        appLog("清空绑定失败:DB 删除失败 %s", ids_store_last_error(g_store));
        return -1;
    }
    free(b); free(nm); free(p);
    g_mapN = 0;
    mapSave();   /* 已匹配计数归零,导出快照同步 */
    return n;
}

/* 单个取消绑定(手动+自动匹配同口径):备份后删手动绑定并记入排除集,
   该 ID 立即无已替换、计数减一、导出不带;恢复图标 ID 可一并找回。
   iconPath 为当前已匹配图(自动匹配备份用,可空)。返回1成功0失败。 */
static int mapCancelBid(const char *bid, const char *name, const char *iconPath) {
    if (!bid || !bid[0]) return 0;
    storeEnsureOpen();
    if (!storeReady()) return 0;
    if (!mapBackupMerge(bid, NULL)) return 0;                 /* 手动条目并入备份 */
    if (iconPath && iconPath[0] && !mapBackupAddLine(bid, iconPath)) return 0;
    exclLoad();
    int exclBefore = g_exclN;
    exclAddMem(bid, name);
    if (!exclSave()) { g_exclN = exclBefore; return 0; }
    if (!mapRemoveBid(bid)) {   /* 删手动失败:排除回滚,原样保留 */
        g_exclN = exclBefore; exclSave();
        return 0;
    }
    return 1;
}

/* 批量取消绑定(已入库全选解除绑定):备份/排除集/快照各只落盘一次,
   不逐条 mapCancelBid(每条重读重写整份备份,全选两千条 O(n^2) 卡死)。
   bids/names 平行数组 n 条;failed 输出失败 bid(容量 n),*failedN 计数。
   返回成功条数;-1=整批中止(备份/排除落盘失败,绑定未改动)。
   已在排除集的算成功(本就无绑定);排除集满(MAX_EXCL)记失败保留。 */
static int mapCancelBidsBatch(char (*bids)[160], char (*names)[72], int n,
                              char (*failed)[160], int *failedN,
                              void (*progress)(int done, int total)) {
    if (failedN) *failedN = 0;
    if (!bids || n <= 0) return 0;
    storeEnsureOpen();
    if (!storeReady()) return -1;
    /* 去重(不分大小写,先到为准) */
    int m = 0;
    for (int i = 0; i < n; i++) {
        if (!bids[i][0]) continue;
        int dup = 0;
        for (int k = 0; k < m; k++)
            if (strEqNoCase(bids[k], bids[i])) { dup = 1; break; }
        if (dup) continue;
        if (m != i) {
            snprintf(bids[m], sizeof(bids[0]), "%s", bids[i]);
            if (names) snprintf(names[m], sizeof(names[0]), "%s", names[i]);
        }
        m++;
    }
    if (m == 0) return 0;
    char (*paths)[MAX_PATH] =
        (char (*)[MAX_PATH])calloc((size_t)m, sizeof(char[MAX_PATH]));
    char *bad = (char *)calloc((size_t)m, 1);
    if (!paths || !bad) { free(paths); free(bad); return -1; }
    /* 先收当前匹配图(自动匹配备份用),进排除集后 iconForBid 就查不到 */
    for (int i = 0; i < m; i++) {
        const char *ic = iconForBid(bids[i],
                                    names && names[i][0] ? names[i] : NULL);
        if (ic) snprintf(paths[i], sizeof(paths[0]), "%s", ic);
    }
    /* 备份一次:手动条目+自动匹配行并入旧备份(恢复时整行去重) */
    {
        long oldLen = 0; char *old = mapBackupRead(&oldLen);
        size_t cap = (size_t)(oldLen > 0 ? oldLen : 0) + 1024 +
                     (size_t)(m + g_mapN) * (160 + MAX_PATH);
        char *buf = (char *)malloc(cap);
        if (!buf) { free(old); free(paths); free(bad); return -1; }
        size_t w = 0;
        if (old && oldLen > 0) { memcpy(buf, old, (size_t)oldLen); w = (size_t)oldLen; }
        for (int i = 0; i < g_mapN; i++) {
            int hit = 0;
            for (int k = 0; k < m; k++)
                if (strEqNoCase(g_mapBid[i], bids[k])) { hit = 1; break; }
            if (hit)
                w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\n",
                                      g_mapBid[i], g_mapPath[i]);
        }
        for (int i = 0; i < m; i++)
            if (paths[i][0])
                w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\n",
                                      bids[i], paths[i]);
        int ok = mapBackupWrite(buf, (unsigned long)w);
        free(buf); free(old);
        if (!ok) { free(paths); free(bad); return -1; }
    }
    /* 排除集一次落盘 */
    exclLoad();
    int exclBefore = g_exclN;
    for (int i = 0; i < m; i++) {
        if (exclHas(bids[i], NULL)) continue;      /* 本就已解除 */
        if (!exclAddMem(bids[i], names ? names[i] : NULL)) bad[i] = 1;
    }
    if (!exclSave()) {
        g_exclN = exclBefore;
        free(paths); free(bad);
        return -1;
    }
    /* 逐条删 DB 手动绑定,失败记下稍后回滚其排除 */
    int done = 0;
    for (int i = 0; i < m; i++) {
        if (!bad[i] &&
            ids_binding_delete(g_store, "", bids[i], NULL) != 0)
            bad[i] = 1;
        done++;
        if (progress && (done % 256 == 0 || done == m))
            progress(done, m);
    }
    int failN = 0;
    for (int i = 0; i < m; i++) if (bad[i]) failN++;
    if (failN > 0) {
        /* 失败条目排除回滚,绑定原样保留可重试 */
        for (int i = 0; i < g_exclN;) {
            int isBad = 0;
            for (int k = 0; k < m; k++)
                if (bad[k] && strEqNoCase(g_exclBid[i], bids[k])) {
                    isBad = 1; break;
                }
            if (isBad) {
                g_exclN--;
                if (i < g_exclN) {
                    snprintf(g_exclBid[i], sizeof(g_exclBid[0]), "%s",
                             g_exclBid[g_exclN]);
                    snprintf(g_exclName[i], sizeof(g_exclName[0]), "%s",
                             g_exclName[g_exclN]);
                }
                continue;
            }
            i++;
        }
        exclSave();
    }
    /* 内存映射一次压紧(只删成功条目),快照落盘一次 */
    for (int i = 0; i < g_mapN;) {
        int hit = 0;
        for (int k = 0; k < m; k++)
            if (!bad[k] && strEqNoCase(g_mapBid[i], bids[k])) {
                hit = 1; break;
            }
        if (hit) {
            g_mapN--;
            if (i < g_mapN) {
                snprintf(g_mapBid[i], sizeof(g_mapBid[0]), "%s",
                         g_mapBid[g_mapN]);
                snprintf(g_mapPath[i], sizeof(g_mapPath[0]), "%s",
                         g_mapPath[g_mapN]);
            }
            g_mapBid[g_mapN][0] = 0; g_mapPath[g_mapN][0] = 0;
            continue;
        }
        i++;
    }
    mapSave();
    if (failed && failedN) {
        int f = 0;
        for (int i = 0; i < m; i++)
            if (bad[i]) snprintf(failed[f++], sizeof(failed[0]), "%s", bids[i]);
        *failedN = f;
    }
    free(paths); free(bad);
    return m - failN;
}

/* 从 ID 库删除指定 bid+区服一条(同 bid 其他区保留);返回删除条数,
   0=库里没有,-1=失败(仓储不可用/DB 错误,调用方不得报已删除)。
   P2:一条 DELETE 完成。旧版整文件读 2MB 过滤后 O_TRUNC 写回,
   库文件超 2MB 时删一条会把 2MB 之后全部记录永久截掉(毁库)。 */
static int removeDbEntryByBid(const char *bid, const char *region) {
    if (!bid || !bid[0]) return 0;
    if (!region) region = "";
    storeEnsureOpen();
    if (!storeReady()) { appLog("P2删条目失败:仓储不可用"); return -1; }
    int removed = ids_id_delete(g_store, bid, region);
    if (removed < 0) {
        appLog("P2删条目失败:DB 删除失败 %s", ids_store_last_error(g_store));
        return -1;
    }
    if (removed == 0 && ids_id_exists(g_store, bid, region)) {
        /* 删 0 条但复查仍在:大小写/区服口径不一致,按失败报不假报删除 */
        appLog("P2删条目异常:删0条但条目仍在 bid=%s", bid);
        return -1;
    }
    if (removed > 0 && !storeExportIdSnapshot())
        appLog("删条目后快照刷新失败 bundleid清单.txt 可能仍是旧内容");
    return removed;
}

static const char *iconForBid(const char *bid, const char *name) {
    if (!bid || !bid[0]) return NULL;
    if (exclHas(bid, name)) return NULL;   /* 已清空/取消:文件名自动匹配同样不显示/不导出 */
    const char *mp = mapGet(bid);                      /* 手动绑定过的优先 */
    if (mp && fileOk(mp)) return mp;
    const char *hp = hashIconPath(bid);   /* 4.5 O(1) 哈希，旧版每条线性扫全部图标;bid 精确优先 */
    if (hp) return hp;
    hp = hashIconPathByName(name);        /* 同名多文件多义留未匹配,不取首个 */
    if (hp) return hp;
    const char *mf = manifestIconFor(bid, name);
    if (mf) return mf;
    return NULL;
}

/* 下载截断定案(2026-12-25用户:这种方式下载文件数据会缺失):旧版write
   不查返回值、read出错当EOF,拷一半也返回>0报成功。改全量写+出错删
   残件返回-1,调用方>0才算成功;返回值是完整字节数。 */
static int copySameInode(const char *a, const char *b) {
    if (!strcmp(a, b)) return 1;
    id_t fm = filesDefaultManager();
    if (!fm) return 0;
    id_t aa = m2(fm, "attributesOfItemAtPath:error:", ns(a), NULL);
    id_t ab = m2(fm, "attributesOfItemAtPath:error:", ns(b), NULL);
    if (!aa || !ab) return 0;
    id_t fa = m1(aa, "objectForKey:", ns("NSFileSystemFileNumber"));
    id_t fb = m1(ab, "objectForKey:", ns("NSFileSystemFileNumber"));
    id_t da = m1(aa, "objectForKey:", ns("NSFileSystemNumber"));
    id_t db = m1(ab, "objectForKey:", ns("NSFileSystemNumber"));
    return fa && fb && da && db &&
           mLL(fa, "longLongValue") == mLL(fb, "longLongValue") &&
           mLL(da, "longLongValue") == mLL(db, "longLongValue");
}
static int copyFileBytes(const char *src, const char *dst) {
    if (!src || !src[0] || !dst || !dst[0]) return -1;
    int in = open(src, 0);
    if (in < 0) return -1;
    long want = lseek(in, 0, SEEK_END);
    if (want < 0 || lseek(in, 0, SEEK_SET) < 0) { close(in); return -1; }
    if (copySameInode(src, dst)) { close(in); return (int)want; }   /* 同文件不截断自己 */
    char tmp[MAX_PATH + 40];
    if (snprintf(tmp, sizeof(tmp), "%s.tmp%lu", dst, (unsigned long)pthread_self()) >= (int)sizeof(tmp)) {
        close(in); return -1;
    }
    int out = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out < 0) { close(in); return -1; }
    char *buf = (char *)malloc(1 << 16);
    if (!buf) { close(in); close(out); unlink(tmp); return -1; }
    long total = 0; int bad = 0;
    while (total < want) {
        long chunk = want - total;
        if (chunk > (1 << 16)) chunk = 1 << 16;
        long r = read(in, buf, (size_t)chunk);
        if (r < 0 && errno == 4) continue;   /* EINTR */
        if (r <= 0) { bad = 1; break; }
        long off = 0;
        while (off < r) {
            long w = write(out, buf + off, (size_t)(r - off));
            if (w < 0 && errno == 4) continue;
            if (w <= 0) { bad = 1; break; }
            off += w;
        }
        if (bad) break;
        total += r;
    }
    free(buf);
    close(in);
    if (close(out) != 0) bad = 1;
    if (bad || total != want) { unlink(tmp); return -1; }   /* 失败只删临时件,原目标保留 */
    if (rename(tmp, dst) != 0) { unlink(tmp); return -1; }
    return (int)total;
}

/* 手动绑定:图标先复制进自有目录 exports/manual-bindings/ 再记映射,
   picker 临时路径/security-scoped 路径失效不再丢绑定;图标包原文件
   原样保留。复制或 mapSet 失败不改旧映射(新文件删掉,旧文件不动);
   同 bid 重绑写新序号文件、成功后清该 bid 旧条目与旧自有文件,
   同图绑给别的 ID 时清掉旧 ID 条目(一图一 ID、一 ID 一图)。 */
static int bindIconTo(const char *bid, const char *srcPath) {
    if (!bid || !bid[0] || strlen(bid) >= 160 || !srcPath || !srcPath[0]) return -1;
    if (!fileOk(srcPath)) return -1;
    char ext[8], tok[20], safe[140], dir[MAX_PATH], dst[MAX_PATH];
    if (!manualBindExt(srcPath, ext, sizeof(ext))) {
        appLog("手动绑定失败:不是可识别图片 bid=%s", bid);
        return -1;
    }
    if (!manualBindContentHash(srcPath, tok, sizeof(tok))) return -1;
    if (!manualBindEnsureDir()) {
        appLog("手动绑定失败:自有目录创建失败 bid=%s", bid);
        return -1;
    }
    manualBindSafeBid(bid, safe, sizeof(safe));
    manualBindDir(dir, sizeof(dir));
    static volatile int g_mbSeq;
    int seq = __sync_add_and_fetch(&g_mbSeq, 1);
    if (snprintf(dst, sizeof(dst), "%s/%s-mb%s-%ld-%d.%s", dir, safe, tok,
                 (long)time(NULL), seq, ext) >= (int)sizeof(dst)) return -1;
    if (copyFileBytes(srcPath, dst) <= 0) {
        appLog("手动绑定失败:复制进自有目录失败 bid=%s", bid);
        return -1;   /* 旧映射未动 */
    }
    /* 成功前先记旧条目(同 bid 旧图/同图旧 ID),mapSet 后清理 */
    char (*oldPaths)[MAX_PATH] =
        (char (*)[MAX_PATH])calloc((size_t)(g_mapN > 0 ? g_mapN : 1), sizeof(char[MAX_PATH]));
    char (*oldBids)[160] =
        (char (*)[160])calloc((size_t)(g_mapN > 0 ? g_mapN : 1), sizeof(char[160]));
    int oldN = 0;
    if ((!oldPaths || !oldBids) && g_mapN > 0) {
        /* 旧条目清单拿不到就无法保证防双绑:不绑不假成功,旧映射不动 */
        appLog("手动绑定:旧条目清单分配失败,取消绑定 bid=%s", bid);
        unlink(dst); free(oldPaths); free(oldBids);
        return -1;
    }
    if (oldPaths) {
        for (int i = 0; i < g_mapN; i++) {
            char t2[20];
            int sameBid = strEqNoCase(g_mapBid[i], bid);
            int sameIcon = strEqNoCase(g_mapPath[i], srcPath) ||
                (manualBindToken(g_mapPath[i], t2, sizeof(t2)) &&
                 strcmp(t2, tok) == 0);
            if ((sameBid || sameIcon) && !strEqNoCase(g_mapPath[i], dst)) {
                snprintf(oldBids[oldN], sizeof(oldBids[0]), "%s", g_mapBid[i]);
                snprintf(oldPaths[oldN++], sizeof(oldPaths[0]), "%s", g_mapPath[i]);
            }
        }
    }
    if (!mapSet(bid, dst)) {
        unlink(dst);   /* 新副本删掉,旧映射与旧文件原样保留 */
        free(oldPaths); free(oldBids);
        appLog("手动绑定失败:映射写入失败 bid=%s", bid);
        return -1;
    }
    int cleanFail = 0;
    for (int i = 0; i < oldN; i++) {
        /* mapSet 已清同 bid/同 src 内存+DB 条目;这里清的是同内容
           哈希旧副本等残留。清理失败不再只记日志报成功:重试一次,
           仍失败走回滚并返回 -2(调用方回 ok:false/partial)。 */
        int stillThere = 0;
        for (int k = 0; k < g_mapN; k++)
            if (strEqNoCase(g_mapPath[k], oldPaths[i]) &&
                !strEqNoCase(g_mapPath[k], dst)) stillThere = 1;
        if (stillThere && !mapRemoveIconExact(oldPaths[i]) &&
            !mapRemoveIconExact(oldPaths[i])) {
            cleanFail++;
            appLog("手动绑定:旧条目清理失败 path=%s", oldPaths[i]);
            continue;
        }
        if (isManualBindPath(oldPaths[i])) {
            /* 旧自有副本无其他映射引用才删文件 */
            int stillUsed = 0;
            for (int k = 0; k < g_mapN; k++)
                if (strEqNoCase(g_mapPath[k], oldPaths[i])) { stillUsed = 1; break; }
            if (!stillUsed) unlink(oldPaths[i]);
        }
    }
    if (cleanFail > 0) {
        /* 回滚:撤新绑定,按快照恢复旧条目(尽力;恢复也失败日志明示,
           返回值仍是失败,绝不假报绑定成功/留双绑装没事) */
        int rbOk = mapRemoveIconExact(dst);
        for (int i = 0; i < oldN; i++)
            if (oldBids[i][0] && !mapSet(oldBids[i], oldPaths[i]))
                rbOk = 0;
        if (rbOk) unlink(dst);
        appLog("手动绑定:清理失败已回滚 cleanFail=%d rollbackOk=%d bid=%s",
               cleanFail, rbOk, bid);
        free(oldPaths); free(oldBids);
        return -2;
    }
    free(oldPaths); free(oldBids);
    return 1;
}

/* 旧映射迁移:指向 App 容器外(picker 临时/security-scoped)或容器
   tmp 的旧绑定,文件还在就复制进自有目录并更新映射;文件没了保留
   记录并日志明示,不静默删。容器内图标包路径不迁(包文件本就长存,
   迁了会断包内一图一 ID 认图)。mapLoad 每进程跑一次,恢复备份后
   force 再跑。旧路径仍可读期间 iconForBid/mapGet 行为不变。 */
static void manualBindMigrate(int force) {
    static volatile int done, running;
    if (!force && done) return;
    if (!__sync_bool_compare_and_swap(&running, 0, 1)) return;
    storeEnsureOpen();
    if (!storeReady()) { running = 0; return; }   /* 仓储未开不标记,下次重试 */
    if (!g_root[0] || !g_exportsDir[0]) preparePaths();
    char tmpDir[MAX_PATH];
    snprintf(tmpDir, sizeof(tmpDir), "%s/tmp", g_root);
    /* 快照后逐条处理,bindIconTo 会改 g_map 不能边扫边改 */
    char (*bids)[160] = (char (*)[160])calloc((size_t)(g_mapN > 0 ? g_mapN : 1), sizeof(char[160]));
    char (*paths)[MAX_PATH] = (char (*)[MAX_PATH])calloc((size_t)(g_mapN > 0 ? g_mapN : 1), sizeof(char[MAX_PATH]));
    if (!bids || !paths) { free(bids); free(paths); running = 0; return; }
    int snapN = g_mapN;
    for (int i = 0; i < snapN; i++) {
        snprintf(bids[i], sizeof(bids[0]), "%s", g_mapBid[i]);
        snprintf(paths[i], sizeof(paths[0]), "%s", g_mapPath[i]);
    }
    for (int i = 0; i < snapN; i++) {
        /* 前一条迁移可能已清掉同图旧绑(一图一 ID),快照条目不在了就跳过,
           防同图多绑旧数据迁移时来回抢绑 */
        int alive = 0;
        for (int k = 0; k < g_mapN; k++)
            if (strEqNoCase(g_mapBid[k], bids[i]) &&
                strEqNoCase(g_mapPath[k], paths[i])) { alive = 1; break; }
        if (!alive) continue;
        if (isManualBindPath(paths[i])) {
            if (!fileOk(paths[i]))
                appLog("手动绑定文件已丢失,保留记录 bid=%s path=%s", bids[i], paths[i]);
            continue;
        }
        int external = !pathUnderDir(paths[i], g_root) ||
                       pathUnderDir(paths[i], tmpDir);
        if (!external) continue;   /* 容器内包路径长存,不迁 */
        if (!fileOk(paths[i])) {
            appLog("旧绑定源文件已失效,保留记录不删除 bid=%s path=%s",
                   bids[i], paths[i]);
            continue;
        }
        if (bindIconTo(bids[i], paths[i]) <= 0)
            appLog("旧绑定迁移失败,保留原记录 bid=%s path=%s", bids[i], paths[i]);
        else
            appLog("旧绑定已迁入自有目录 bid=%s", bids[i]);
    }
    free(bids); free(paths);
    done = 1;
    running = 0;
}
