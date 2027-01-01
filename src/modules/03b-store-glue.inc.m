/* ================= P2 存储切换:SQLite 仓储胶水 =================
   内部唯一真源 Library/Application Support/IDIconStudio/store.sqlite。
   bundleid清单.txt / 绑定映射.txt 退为 DB 生成的导出快照(不再是数据库,
   手改 txt 不再回读);JSON 内部落盘清零,旧 JSON 只在迁移时读一次。
   仓储打开失败:不崩、旧文件不动、读走旧文件只读快照、写一律报错提示。 */
#include "../data/ids_store.h"

/* 迁移发布顺序:迁移线程经 thread-local 看到未发布句柄,其它线程
   只看到迁移全部尝试完后原子发布的 g_storePublished——并发读不读
   半迁移状态(读到空走旧路径)。后续模块的 g_store 读经此宏。 */
static IDSStore *g_storePublished;
static __thread IDSStore *g_storeLocal;
#define g_store (g_storeLocal ? g_storeLocal : g_storePublished)
static int g_storeTried;
static int g_storeImportSkipped;
static char (*g_importSkipRow)[460]; static int g_importSkipN, g_importSkipCap;   /* 最近一次导入解析失败行数(明示,不静默) */
static int g_storeImportNoDot;     /* 其中保留的无点号 ID 行数 */
static char g_storeErr[300] = "";
static int bidColLooks(const char *v);          /* 07 定义 */
static int bidValidLoose(const char *v);        /* 07 定义:无点号合法 ID */
static int strEqNoCase(const char *a, const char *b); /* 07 定义 */
extern double atof(const char *);
extern char *strdup(const char *);

static int storeReady(void) { return g_store != NULL; }
/* 导出/发送清单统一 UTF-8 BOM:无 BOM 时文件预览/AI 把中文按 Latin-1
   读全乱码(2026-12-26 真机 ID-library)。字段清洗防 tab/换行粘连。 */
#define CE_UTF8_BOM "\xEF\xBB\xBF"
static void ceCleanField(char *dst, size_t cap, const char *src) {
    if (!dst || !cap) return;
    size_t w = 0;
    const unsigned char *q = (const unsigned char *)(src ? src : "");
    while (*q) {
        if (*q == '\t' || *q == '\n' || *q == '\r' || *q < 0x20) {
            if (w + 1 >= cap) break;
            dst[w++] = ' '; q++; continue;
        }
        size_t cl = (*q < 0x80) ? 1 : (*q & 0xE0) == 0xC0 ? 2 :
                    (*q & 0xF0) == 0xE0 ? 3 : (*q & 0xF8) == 0xF0 ? 4 : 1;
        if (w + cl >= cap) break;   /* 整字放不下就停,不切 UTF-8 */
        int bad = 0;
        for (size_t k = 1; k < cl; k++) {
            if (!q[k]) { bad = 1; break; }   /* 截断的多字节尾:先判 NUL,防读过串尾 */
            if ((q[k] & 0xC0) != 0x80) { bad = 1; break; }
        }
        if (bad) { if (w + 1 < cap) dst[w++] = ' '; q++; continue; }
        memcpy(dst + w, q, cl); w += cl; q += cl;
    }
    while (w && dst[w - 1] == ' ') w--;
    dst[w] = 0;
}
static int storeSafeBaseName(const char *name) {
    if (!name || !name[0] || !strcmp(name, ".") || !strcmp(name, ".."))
        return 0;
    for (const char *q = name; *q; q++)
        if (*q == '/' || *q == '\\') return 0;
    return 1;
}

/* ---- 小工具:整文件读(显式长度,不截断)/原子写(查返回值) ---- */
/* outMissing:1=文件不存在(ENOENT,无旧数据,迁移可打标记);
   返回 NULL 且 outMissing=0=读取失败(权限/过大/OOM/短读),
   迁移不得打标记、不得覆盖源文件,下次启动重试。 */
static char *storeReadWhole(const char *path, long *outLen, int *outMissing) {
    if (outLen) *outLen = 0;
    if (outMissing) *outMissing = 0;
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        if (outMissing && errno == 2 /* ENOENT */) *outMissing = 1;
        return NULL;
    }
    if (fseek(fp, 0, SEEK_END) != 0) { fclose(fp); return NULL; }
    long n = ftell(fp);
    if (fseek(fp, 0, SEEK_SET) != 0) { fclose(fp); return NULL; }
    if (n < 0 || n > 67108864L) { fclose(fp); return NULL; }
    char *buf = (char *)malloc((size_t)n + 1);
    if (!buf) { fclose(fp); return NULL; }
    if (n > 0 && fread(buf, 1, (size_t)n, fp) != (size_t)n) {
        free(buf); fclose(fp); return NULL;
    }
    fclose(fp);
    buf[n] = 0;
    if (outLen) *outLen = n;
    return buf;
}
static volatile int g_storeTmpSeq;
static int storeWriteAtomic(const char *path, const char *buf, size_t len) {
    char tmp[MAX_PATH];
    /* tmp 名带原子计数后缀:并发导出同一路径不互踩同一 tmp */
    int seq = __sync_add_and_fetch(&g_storeTmpSeq, 1);
    if (!path || snprintf(tmp, sizeof(tmp), "%s.tmp23.%d", path, seq) >=
        (int)sizeof(tmp)) return 0;
    FILE *fp = fopen(tmp, "wb");
    if (!fp) return 0;
    int ok = (len == 0 || fwrite(buf, 1, len, fp) == len);
    if (fclose(fp) != 0) ok = 0;
    if (ok && rename(tmp, path) != 0) ok = 0;
    if (!ok) unlink(tmp);
    return ok;
}
typedef struct { char *buf; size_t len, cap; int bad; } StoreDyn;
static void storeDynAdd(StoreDyn *d, const char *s, size_t n) {
    if (d->bad) return;
    if (d->len + n + 1 > d->cap) {
        size_t nc = d->cap ? d->cap * 2 : 65536;
        while (nc < d->len + n + 1) nc *= 2;
        char *nb = (char *)realloc(d->buf, nc);
        if (!nb) { d->bad = 1; return; }
        d->buf = nb; d->cap = nc;
    }
    memcpy(d->buf + d->len, s, n);
    d->len += n; d->buf[d->len] = 0;
}
static void storeDynStr(StoreDyn *d, const char *s) {
    storeDynAdd(d, s ? s : "", s ? strlen(s) : 0);
}
/* 导出快照字段清洗:tab/换行只在导出文本里换空格,DB 原值不动 */
static void storeDynField(StoreDyn *d, const char *s) {
    if (!s) return;
    for (const char *q = s; *q; q++) {
        char c = (*q == '\t' || *q == '\n' || *q == '\r') ? ' ' : *q;
        storeDynAdd(d, &c, 1);
    }
}
/* 源文件改名留 .pre23.bak(已有 bak 不覆盖,顺延 .bak1..);
   返回 1=已备份或源文件不存在,0=备份失败(调用方不得覆盖源文件/打标记) */
static int storeRenameBak(const char *path) {
    if (access(path, F_OK) != 0) return errno == 2 /* ENOENT */;
    char bak[MAX_PATH];
    for (int i = 0; i < 20; i++) {
        if (i == 0) snprintf(bak, sizeof(bak), "%s.pre23.bak", path);
        else snprintf(bak, sizeof(bak), "%s.pre23.bak%d", path, i);
        if (access(bak, F_OK) != 0) return rename(path, bak) == 0;
    }
    return 0;
}
/* outState:0=解析成功,1=文件不存在(无旧数据可打标记),
   2=存在但读/解析失败(空文件含内,不得打标记不得改名) */
static id_t storeJsonParseFile(const char *path, int *outState) {
    if (outState) *outState = 2;
    if (access(path, F_OK) != 0) {
        if (outState && errno == 2 /* ENOENT */) *outState = 1;
        return NULL;
    }
    id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(path));
    if (!data || lengthOf(data) == 0) return NULL;
    id_t root = m3(K("NSJSONSerialization"), "JSONObjectWithData:options:error:",
                   data, (id_t)1, NULL);
    if (root && outState) *outState = 0;
    return root;
}

/* ---- ID 行解析(与旧 loadDbEntries 同口径:自动识别 BID 列/区服列) ---- */
typedef struct {
    char input[512], bid[160], store[512], dev[512], ver[128];
    char region[8], source[128];
    double score;
} StoreRow;
static void storeTrimField(char *s) {
    while (*s == ' ' || *s == '\t') memmove(s, s + 1, strlen(s));
    size_t n = strlen(s);
    while (n && (s[n-1] == ' ' || s[n-1] == '\t' || s[n-1] == '\r'))
        s[--n] = 0;
}
static int storeNumCol(const char *v) {
    if (!v || !v[0]) return 0;
    int dot = 0, dig = 0;
    for (const char *q = v; *q; q++) {
        if (*q >= '0' && *q <= '9') { dig = 1; continue; }
        if (*q == '.' && !dot) { dot = 1; continue; }
        return 0;
    }
    return dig;
}
static int storeCleanRegion(const char *rg, char *out, size_t cap) {
    if (!rg || !out || cap < 4) return 0;
    if (strcasecmp(rg, "cn") && strcasecmp(rg, "us") &&
        strcasecmp(rg, "hk") && strcasecmp(rg, "tw") &&
        strcasecmp(rg, "jp") && strcasecmp(rg, "sys")) return 0;
    size_t i = 0;
    for (; rg[i] && i + 1 < cap; i++) {
        char c = rg[i];
        out[i] = (c >= 'A' && c <= 'Z') ? (char)(c + 32) : c;
    }
    out[i] = 0;
    return 1;
}
static int storeParseIdLine(const char *lineIn, StoreRow *r) {
    memset(r, 0, sizeof(*r));
    r->score = -1;
    if (!lineIn || !lineIn[0] || lineIn[0] == '#' || lineIn[0] == '=' ||
        lineIn[0] == '-' || lineIn[0] == '\r' || lineIn[0] == '\n')
        return 0;
    char *line = strdup(lineIn);   /* 动态行缓冲,超长行不截断 */
    if (!line) return 0;
    size_t ll = strlen(line);
    while (ll && (line[ll-1] == '\n' || line[ll-1] == '\r')) line[--ll] = 0;
    if (!ll) { free(line); return 0; }
    char *f[12]; int fc = 0;
    f[fc++] = line;
    for (char *q = line; *q && fc < 12; q++)
        if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
    for (int k = 0; k < fc; k++) storeTrimField(f[k]);
    int bc = -1;
    for (int k = 0; k < fc; k++) if (bidColLooks(f[k])) { bc = k; break; }
    if (bc < 0) {
        /* 无点号 ID(CtClient)不静默丢:只认固定结构列——快照行
           序号/名/ID/... 的 ID 列(第3列),或单列纯 ID;不猜列
           防单字英文名被误认。mf.nodot */
        if (fc >= 3 && storeNumCol(f[0]) && bidValidLoose(f[2])) bc = 2;
        else if (fc == 1 && bidValidLoose(f[0])) bc = 0;
        /* 通用查询行 名/无点号ID/商店/开发者/分数或区服:结构可信才认 */
        else if (fc >= 2 && !storeNumCol(f[0]) && bidValidLoose(f[1]))
            bc = 1;   /* 未确认行 名/无点号ID/... 结构可信(445剩7条) */
    }
    if (bc < 0 || strlen(f[bc]) >= sizeof(r->bid)) { free(line); return 0; }
    ceCopyUtf8(r->bid, sizeof(r->bid), f[bc]);
    /* 输入名:BID 前一列;前列是纯序号时再往前找名字列(manifest 行) */
    const char *inp = "";
    if (bc > 0) {
        inp = f[bc - 1];
        if (storeNumCol(inp) && bc > 1) inp = f[bc - 2];
        if (storeNumCol(inp)) inp = "";
    }
    ceCopyUtf8(r->input, sizeof(r->input), inp);
    const char *store = (bc + 1 < fc) ? f[bc + 1] : "";
    if (bidColLooks(store) || storeNumCol(store)) store = "";
    ceCopyUtf8(r->store, sizeof(r->store), store[0] ? store : inp);
    if (bc + 2 < fc) ceCopyUtf8(r->dev, sizeof(r->dev), f[bc + 2]);
    if (bc + 3 < fc) ceCopyUtf8(r->ver, sizeof(r->ver), f[bc + 3]);
    if (bc + 4 < fc) {
        if (storeNumCol(f[bc + 4])) {
            double v = atof(f[bc + 4]);
            if (v >= 0 && v <= 1e308) {   /* 拒 inf/NaN */
                r->score = v > 1.0 ? v / 100.0 : v;
                if (r->score > 1.0) r->score = 1.0;
                if (r->score < 0) r->score = 0;
            }
        } else ceCopyUtf8(r->source, sizeof(r->source), f[bc + 4]);
    }
    for (int k = 0; k < fc; k++)
        storeCleanRegion(f[k], r->region, sizeof(r->region));
    free(line);
    return 1;
}
static int storeUpsertRow(const StoreRow *r, const char *sourceTag) {
    if (!g_store) return -1;
    IDSIdEntry e;
    e.bundle_id = r->bid; e.region = r->region;
    e.input_name = r->input; e.store_name = r->store;
    e.developer = r->dev; e.version = r->ver;
    e.score = r->score;
    e.source = r->source[0] ? r->source : (sourceTag ? sourceTag : "");
    return ids_id_upsert(g_store, &e);
}
/* 批量导入一段 TSV 文本(事务);返回解析有效行数,-1 失败已回滚。
   distinctOut=去重后 (bid,region) 数,迁移核对用。 */
static int storeImportIdTextTx(const char *text, const char *sourceTag,
                               int *distinctOut, int commitIt) {
    if (distinctOut) *distinctOut = 0;
    g_storeImportSkipped = 0; g_storeImportNoDot = 0; g_importSkipN = 0;
    if (!g_store || !text) return -1;
    typedef struct { char bid[160]; char region[8]; } Key;
    int cap = 1024, kn = 0, rows = 0;
    Key *keys = (Key *)malloc(sizeof(Key) * (size_t)cap);
    if (!keys) return -1;
    if (ids_store_begin(g_store) != 0) { free(keys); return -1; }
    const char *p = text;
    int bad = 0;
    while (*p && !bad) {
        const char *eol = strchr(p, '\n');
        size_t ll = eol ? (size_t)(eol - p) : strlen(p);
        char *line = (char *)malloc(ll + 1);   /* 动态行,不截断 */
        if (!line) { bad = 1; break; }
        memcpy(line, p, ll); line[ll] = 0;
        StoreRow r;
        int parsed = storeParseIdLine(line, &r);
        if (!parsed) {
            const char *q = line;
            while (*q == ' ' || *q == '\t' || *q == '\r') q++;
            if (*q && *q != '#' && *q != '=' && *q != '-') {
                g_storeImportSkipped++;   /* 解析失败明示计数+逐行留档 */
                if (g_importSkipN >= g_importSkipCap) {
                    int nc = g_importSkipCap ? g_importSkipCap * 2 : 256;
                    char (*nr)[460] = (char (*)[460])realloc(
                        g_importSkipRow, (size_t)nc * sizeof(*nr));
                    if (nr) { g_importSkipRow = nr; g_importSkipCap = nc; }
                }
                if (g_importSkipN < g_importSkipCap)
                    ceCopyUtf8(g_importSkipRow[g_importSkipN++],
                               sizeof(g_importSkipRow[0]), line);
            }
        }
        free(line);
        if (parsed) {
            if (!strchr(r.bid, '.')) g_storeImportNoDot++;
            if (storeUpsertRow(&r, sourceTag) != 0) bad = 1;
            else {
                rows++;
                int seen = 0;
                for (int i = 0; i < kn; i++)
                    if (strEqNoCase(keys[i].bid, r.bid) &&
                        !strcmp(keys[i].region, r.region)) { seen = 1; break; }
                if (!seen) {
                    if (kn >= cap) {
                        cap *= 2;
                        Key *nk = (Key *)realloc(keys, sizeof(Key) * (size_t)cap);
                        if (!nk) { bad = 1; break; }
                        keys = nk;
                    }
                    snprintf(keys[kn].bid, 160, "%s", r.bid);
                    snprintf(keys[kn].region, 8, "%s", r.region);
                    kn++;
                }
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    /* 核对:每个去重键在 DB 里都查得到,才提交 */
    for (int i = 0; i < kn && !bad; i++)
        if (!ids_id_exists(g_store, keys[i].bid, keys[i].region)) bad = 1;
    if (bad) { ids_store_rollback(g_store); free(keys); return -1; }
    if (commitIt && ids_store_commit(g_store) != 0) { free(keys); return -1; }
    if (distinctOut) *distinctOut = kn;
    free(keys);
    if (g_storeImportSkipped || g_storeImportNoDot)
        crumbLog("导入ID行 rows=%d 跳过=%d 无点号保留=%d",
                 rows, g_storeImportSkipped, g_storeImportNoDot);
    return rows;
}
static int storeImportIdText(const char *text, const char *sourceTag,
                             int *distinctOut) {
    return storeImportIdTextTx(text, sourceTag, distinctOut, 1);
}

/* ---- 导出快照:DB -> bundleid清单.txt / 绑定映射.txt(原子写查返回值) ---- */
typedef struct { StoreDyn d; int seq; } StoreSnapCtx;
static int storeSnapIdCb(void *ctx, const IDSIdEntry *r,
                         long long created, long long updated) {
    (void)created; (void)updated;
    StoreSnapCtx *sc = (StoreSnapCtx *)ctx;
    StoreDyn *d = &sc->d;
    char head[32];
    snprintf(head, sizeof(head), "%d\t", ++sc->seq);
    storeDynStr(d, head);
    storeDynField(d, r->input_name[0] ? r->input_name : r->store_name);
    storeDynStr(d, "\t"); storeDynField(d, r->bundle_id);
    storeDynStr(d, "\t"); storeDynField(d, r->store_name);
    storeDynStr(d, "\t"); storeDynField(d, r->developer[0] ? r->developer : "-");
    storeDynStr(d, "\t"); storeDynField(d, r->version[0] ? r->version : "-");
    char tail[64];
    if (r->score >= 0)
        snprintf(tail, sizeof(tail), "\t%d\t%s\n",
                 (int)(r->score * 100.0 + 0.5), r->region);
    else
        snprintf(tail, sizeof(tail), "\t-\t%s\n", r->region);
    storeDynStr(d, tail);
    return d->bad ? 1 : 0;
}
static int storeExportIdSnapshot(void) {
    if (!g_store || !g_exportsDir[0]) return 0;
    StoreSnapCtx sc = {0};
    StoreDyn *dp = &sc.d;
    storeDynStr(dp,
        CE_UTF8_BOM
        "=== App 名称 -> Bundle ID 清单（累计） ===\n"
        "数据来源：IDIconStudio 1.0 数据库导出快照（SQLite 为唯一真源）\n"
        "说明：本文件由数据库自动生成，手改不会回读；增删请在 App 内操作\n"
        "#\t输入名称\tBundle ID\t商店 App 名\t开发者\t版本\t匹配度\t区服\n"
        "------------------------------------------------------------\n");
    int listRc = ids_id_list(g_store, storeSnapIdCb, &sc);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/bundleid清单.txt", g_exportsDir);
    /* list 失败不写盘:半截快照不许覆盖上一份完整快照 */
    int ok = listRc == 0 && !sc.d.bad &&
             storeWriteAtomic(path, sc.d.buf ? sc.d.buf : "", sc.d.len);
    free(sc.d.buf);
    if (!ok) appLog("P2导出快照失败 bundleid清单.txt");
    return ok;
}
static int storeSnapBindCb(void *ctx, const char *bid, const char *icon) {
    StoreDyn *d = (StoreDyn *)ctx;
    storeDynField(d, bid); storeDynStr(d, "\t");
    storeDynField(d, icon); storeDynStr(d, "\n");
    return d->bad ? 1 : 0;
}
static int storeExportBindingSnapshot(void) {
    if (!g_store || !g_exportsDir[0]) return 0;
    StoreDyn d = {0};
    storeDynStr(&d,
        CE_UTF8_BOM
        "# 图标绑定映射（只记录 Bundle ID → 原图标文件；图标包里的文件不会被改名或删除）\n"
        "# 本文件由 IDIconStudio 1.0 数据库自动生成，手改不会回读\n"
        "# Bundle ID\t源图标路径\n");
    int listRc = ids_binding_list(g_store, "", storeSnapBindCb, &d);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/绑定映射.txt", g_exportsDir);
    int ok = listRc == 0 && !d.bad &&
             storeWriteAtomic(path, d.buf ? d.buf : "", d.len);
    free(d.buf);
    if (!ok) appLog("P2导出快照失败 绑定映射.txt");
    return ok;
}

/* ---- 旧数据迁移(每类一次;数据+标记同事务提交,源文件改名在提交后,
   崩在改名窗口由下次启动已标记路径补改名+补快照,不丢不重复) ---- */
static int storeSnapshotLeftover(const char *path, const char *marker) {
    long len = 0; int missing = 0;
    char *txt = storeReadWhole(path, &len, &missing);
    if (!txt) return missing ? 1 : 0;
    int isSnap = strstr(txt, marker) != NULL;
    free(txt);
    if (isSnap) return 1;
    return storeRenameBak(path);   /* 已标记但旧源未改名:补留 bak */
}
static int storeMigId(void) {
    char snapPath[MAX_PATH];
    snprintf(snapPath, sizeof(snapPath), "%s/bundleid清单.txt", g_exportsDir);
    if (ids_migration_done(g_store, "id-tsv-v1")) {
        if (!storeSnapshotLeftover(snapPath, "数据库导出快照")) return 0;
        /* build331 表空回退快照没生效根因:迁移已标记时每次打开无条件
           storeExportIdSnapshot,空表把尚有1215条的txt快照覆盖成空,
           loadDbEntries表空回退读到的已是空快照,计数恒0。
           改:表空先读快照,有可解析条目就导入回表(自愈)再导出;
           快照也空(真清空/真空库)才导出空快照,不复活已清空的库;
           导入失败不导出,保住快照源下次重试。 */
        if (ids_id_count(g_store) == 0) {
            long slen = 0; int smiss = 0;
            char *stxt = storeReadWhole(snapPath, &slen, &smiss);
            if (stxt && slen > 0) {
                int sdistinct = 0;
                int srows = storeImportIdTextTx(stxt, "快照恢复",
                                                &sdistinct, 0);
                free(stxt);
                if (srows > 0 && sdistinct > 0) {
                    if (ids_id_count(g_store) < sdistinct ||
                        ids_store_commit(g_store) != 0) {
                        ids_store_rollback(g_store);
                        appLog("build331 快照恢复入库失败,快照保留不覆盖");
                        return 0;
                    }
                    crumbLog("build331 表空快照恢复入库 rows=%d distinct=%d",
                             srows, sdistinct);
                } else {
                    if (srows >= 0) ids_store_rollback(g_store);
                    if (srows < 0) {
                        appLog("build331 快照解析导入失败,快照保留不覆盖");
                        return 0;
                    }
                    /* srows==0:快照无条目,真空库,落到下面导出 */
                }
            } else free(stxt);
        }
        return storeExportIdSnapshot() ? 1 : 0;
    }
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/bundleid清单.txt", g_exportsDir);
    long len = 0; int missing = 0;
    char *txt = storeReadWhole(path, &len, &missing);
    if (!txt && !missing) {
        appLog("P2迁移ID库读源文件失败,旧文件保留下次重试");
        return 0;
    }
    int distinct = 0, rows = 0;
    if (txt) {
        rows = storeImportIdTextTx(txt, "迁移", &distinct, 0);
        free(txt);
        if (rows < 0) { appLog("P2迁移ID库失败,旧文件保留下次重试"); return 0; }
    } else if (ids_store_begin(g_store) != 0) return 0;
    if (ids_id_count(g_store) < distinct ||
        ids_migration_mark(g_store, "id-tsv-v1", rows) != 0) {
        ids_store_rollback(g_store); return 0;
    }
    if (ids_store_commit(g_store) != 0) return 0;
    if (!missing && !storeRenameBak(path)) {
        appLog("P2迁移ID库已入库打标记,源文件改名失败下次启动补清理");
        return 0;
    }
    crumbLog("P2迁移 ID库 rows=%d distinct=%d", rows, distinct);
    return storeExportIdSnapshot() ? 1 : 0;
}
static int storeMigBindings(void) {
    char snapPath[MAX_PATH];
    snprintf(snapPath, sizeof(snapPath), "%s/绑定映射.txt", g_exportsDir);
    if (ids_migration_done(g_store, "bindings-tsv-v1")) {
        if (!storeSnapshotLeftover(snapPath, "数据库自动生成")) return 0;
        return storeExportBindingSnapshot() ? 1 : 0;
    }
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/绑定映射.txt", g_exportsDir);
    long len = 0; int missing = 0;
    char *txt = storeReadWhole(path, &len, &missing);
    if (!txt && !missing) {
        appLog("P2迁移绑定读源文件失败,旧文件保留下次重试");
        return 0;
    }
    int rows = 0, bad = 0;
    if (txt) {
        if (ids_store_begin(g_store) != 0) { free(txt); return 0; }
        char *p = txt;
        while (*p && !bad) {
            char *eol = strchr(p, '\n');
            if (eol) *eol = 0;
            size_t ll = strlen(p);
            while (ll && p[ll-1] == '\r') p[--ll] = 0;
            if (p[0] && p[0] != '#' && p[0] != '=') {
                char *tab = strchr(p, '\t');
                if (tab) {
                    *tab = 0;
                    storeTrimField(p); storeTrimField(tab + 1);
                    if (p[0] && tab[1]) {
                        if (ids_binding_set(g_store, "", p, tab + 1) != 0)
                            bad = 1;
                        else rows++;
                    }
                }
            }
            if (!eol) break;
            p = eol + 1;
        }
        if (bad) { ids_store_rollback(g_store); free(txt); return 0; }
        free(txt);
    } else if (ids_store_begin(g_store) != 0) return 0;
    if (ids_migration_mark(g_store, "bindings-tsv-v1", rows) != 0) {
        ids_store_rollback(g_store); return 0;
    }
    if (ids_store_commit(g_store) != 0) return 0;
    if (!missing && !storeRenameBak(path)) {
        appLog("P2迁移绑定已入库打标记,源文件改名失败下次启动补清理");
        return 0;
    }
    crumbLog("P2迁移 绑定 rows=%d", rows);
    return storeExportBindingSnapshot() ? 1 : 0;
}
static int storeCountCb(void *ctx, const IDSIdEntry *r,
                        long long c, long long u) {
    (void)r; (void)c; (void)u; (*(int *)ctx)++; return 0;
}
static int storeMigSelections(void) {
    if (ids_migration_done(g_store, "selections-v1")) return 1;
    char dir[MAX_PATH], ipath[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/saved-id-selections", g_root);
    snprintf(ipath, sizeof(ipath), "%s/index.tsv", dir);
    long len = 0; int idxMissing = 0;
    char *idx = storeReadWhole(ipath, &len, &idxMissing);
    if (!idx && !idxMissing) {
        appLog("P2迁移保存清单读索引失败,未打标记下次重试");
        return 0;
    }
    int lists = 0, bad = 0, skipped = 0, noDot = 0;
    if (idx) {
        if (ids_store_begin(g_store) != 0) { free(idx); return 0; }
        char *p = idx;
        while (*p && !bad) {
            char *eol = strchr(p, '\n');
            if (eol) *eol = 0;
            size_t pl = strlen(p);   /* CRLF:先剥行尾 \r 再拆列 */
            while (pl && p[pl-1] == '\r') p[--pl] = 0;
            char *f[4]; int fc = 0; f[fc++] = p;
            for (char *q = p; *q && fc < 4; q++)
                if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
            for (int k = 0; k < fc; k++) storeTrimField(f[k]);
            if (fc >= 2 && f[0][0] && f[1][0]) {
                if (!storeSafeBaseName(f[1])) {
                    appLog("P2迁移保存清单文件名非法拒绝 %s", f[1]);
                    bad = 1; break;
                }
                char fpath[MAX_PATH];
                if (snprintf(fpath, sizeof(fpath), "%s/%s", dir, f[1]) >=
                    (int)sizeof(fpath)) { bad = 1; break; }
                long fl = 0; int fMissing = 0;
                char *ftxt = storeReadWhole(fpath, &fl, &fMissing);
                /* 清单文件缺失/读失败:不存空清单冒充成功,整类迁移
                   失败回滚不打标记,下次启动重试(源目录保留) */
                if (!ftxt) {
                    appLog("P2迁移保存清单文件%s %s,未打标记下次重试",
                           fMissing ? "缺失" : "读失败", f[1]);
                    bad = 1;
                }
                int cap = 256, n = 0;
                IDSIdEntry *items = (IDSIdEntry *)calloc((size_t)cap,
                                                         sizeof(IDSIdEntry));
                char **owned = (char **)calloc((size_t)cap * 2, sizeof(char *));
                if (!items || !owned) bad = 1;
                if (ftxt && !bad) {
                    char *q = ftxt;
                    while (*q) {
                        char *qe = strchr(q, '\n');
                        if (qe) *qe = 0;
                        char *tab = strrchr(q, '\t');
                        const char *bid = tab ? tab + 1 : q;
                        if (tab) *tab = 0;
                        size_t bl = strlen(bid);
                        while (bl && (bid[bl-1] == '\r' || bid[bl-1] == ' '))
                            ((char *)bid)[--bl] = 0;
                        if (bidValidLoose(bid)) {
                            if (!strchr(bid, '.')) noDot++;
                            int dup = 0;
                            for (int i = 0; i < n; i++)
                                if (strEqNoCase(items[i].bundle_id, bid)) {
                                    dup = 1; break;
                                }
                            if (!dup) {
                                if (n >= cap) {
                                    /* 临时指针接 realloc:失败旧块仍有效,
                                       走 bad 安全清理,不泄漏不野指针 */
                                    int ncap = cap * 2;
                                    IDSIdEntry *ni = (IDSIdEntry *)realloc(items,
                                        sizeof(IDSIdEntry) * (size_t)ncap);
                                    if (!ni) { bad = 1; break; }
                                    items = ni;
                                    char **no = (char **)realloc(owned,
                                        sizeof(char *) * (size_t)ncap * 2);
                                    if (!no) { bad = 1; break; }
                                    owned = no; cap = ncap;
                                }
                                owned[n*2] = strdup(bid);
                                owned[n*2+1] = strdup(tab ? q : "");
                                if (!owned[n*2] || !owned[n*2+1]) {
                                    free(owned[n*2]); free(owned[n*2+1]);
                                    owned[n*2] = owned[n*2+1] = NULL;
                                    bad = 1; break;
                                }
                                items[n].bundle_id = owned[n*2];
                                items[n].region = "";
                                items[n].input_name = owned[n*2+1];
                                items[n].store_name = owned[n*2+1];
                                items[n].developer = ""; items[n].version = "";
                                items[n].score = -1; items[n].source = "保存清单";
                                n++;
                            }
                        }
                        else if (bid[0]) skipped++;
                        if (!qe) break;
                        q = qe + 1;
                    }
                }
                if (!bad && ids_selection_save(g_store, f[0], items, n) != 0)
                    bad = 1;
                /* 核对:存进去的条数与去重后源条数一致 */
                if (!bad) {
                    int got = 0;
                    if (ids_selection_load(g_store, f[0],
                                           storeCountCb, &got) != 0 ||
                        got != n) bad = 1;
                    else lists++;
                }
                for (int i = 0; i < n; i++) {
                    free(owned[i*2]); free(owned[i*2+1]);
                }
                free(items); free(owned); free(ftxt);
            }
            if (!eol) break;
            p = eol + 1;
        }
        if (bad) { ids_store_rollback(g_store); free(idx); return 0; }
        free(idx);
    } else if (ids_store_begin(g_store) != 0) return 0;
    if (ids_migration_mark(g_store, "selections-v1", lists) != 0) {
        ids_store_rollback(g_store); return 0;
    }
    if (ids_store_commit(g_store) != 0) return 0;
    crumbLog("P2迁移 保存清单 lists=%d 跳过=%d 无点号保留=%d",
             lists, skipped, noDot);
    return 1;   /* 源目录保留不删不改名 */
}
static int storeMigChatCleanup(void) {
    int ok = 1;
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/muse-chat-cache.json", g_exportsDir);
    if (access(path, F_OK) == 0 && !storeRenameBak(path)) ok = 0;
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/muse-conv-cache", g_exportsDir);
    id_t fm = m0(K("NSFileManager"), "defaultManager");
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                         ns(dir), NULL) : NULL;
    long nn = names ? countOf(names) : 0;
    for (long i = 0; i < nn; i++) {
        const char *fn = utf8(atIndex(names, i));
        if (!fn || !storeSafeBaseName(fn)) continue;
        size_t fnl = strlen(fn);
        if (fnl <= 5 || strcmp(fn + fnl - 5, ".json") != 0) continue;
        char fpath[MAX_PATH];
        snprintf(fpath, sizeof(fpath), "%s/%s", dir, fn);
        if (!storeRenameBak(fpath)) ok = 0;
    }
    return ok;
}
static int storeMigChat(void) {
    if (ids_migration_done(g_store, "chat-cache-v1"))
        return storeMigChatCleanup();
    int rows = 0, bad = 0;
    char **renames = NULL; int rn = 0, rcap = 0;
    if (ids_store_begin(g_store) != 0) return 0;
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/muse-chat-cache.json", g_exportsDir);
    long len = 0; int missing = 0;
    char *txt = storeReadWhole(path, &len, &missing);
    if (!txt && !missing) bad = 1;
    if (txt) {
        if (ids_chat_cache_set(g_store, "__current__", txt,
                               (unsigned long)len) != 0) bad = 1;
        else {
            char *chk = (char *)malloc((size_t)len + 1);
            long got = chk ? ids_chat_cache_get(g_store, "__current__",
                                                chk, (unsigned long)len + 1) : -1;
            if (got != len) bad = 1;
            else rows++;
            free(chk);
        }
        free(txt);
        if (!bad) {
            if (rn >= rcap) { rcap = rcap ? rcap * 2 : 16;
                renames = (char **)realloc(renames, sizeof(char *) * (size_t)rcap); }
            if (!renames) bad = 1; else renames[rn++] = strdup(path);
        }
    }
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/muse-conv-cache", g_exportsDir);
    id_t fm = m0(K("NSFileManager"), "defaultManager");
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                         ns(dir), NULL) : NULL;
    if (!names && access(dir, F_OK) == 0) bad = 1;
    long nn = names ? countOf(names) : 0;
    for (long i = 0; i < nn && !bad; i++) {
        const char *fn = utf8(atIndex(names, i));
        if (!fn || !storeSafeBaseName(fn)) continue;
        size_t fnl = strlen(fn);
        if (fnl <= 5 || strcmp(fn + fnl - 5, ".json") != 0) continue;
        if (strstr(fn, ".pre23.bak")) continue;
        char fpath[MAX_PATH], key[200];
        if (fnl - 5 >= sizeof(key)) {
            appLog("P2迁移聊天缓存 key超长跳过 %s", fn);
            continue;
        }
        if (snprintf(fpath, sizeof(fpath), "%s/%s", dir, fn) >=
            (int)sizeof(fpath)) { bad = 1; break; }
        snprintf(key, sizeof(key), "%.*s", (int)(fnl - 5), fn);
        long fl = 0; int fMissing = 0;
        char *ftxt = storeReadWhole(fpath, &fl, &fMissing);
        if (!ftxt) { if (!fMissing) bad = 1; continue; }
        int rc = !strcmp(fn, "index.json")
            ? ids_kv_set(g_store, "chat_cache", "lru", ftxt, (unsigned long)fl)
            : ids_chat_cache_set(g_store, key, ftxt, (unsigned long)fl);
        free(ftxt);
        if (rc != 0) { bad = 1; break; }
        rows++;
        if (rn >= rcap) { rcap = rcap ? rcap * 2 : 16;
            char **nr = (char **)realloc(renames, sizeof(char *) * (size_t)rcap);
            if (!nr) { bad = 1; break; } renames = nr; }
        renames[rn] = strdup(fpath);
        if (!renames[rn]) { bad = 1; break; }
        rn++;
    }
    if (!bad && ids_migration_mark(g_store, "chat-cache-v1", rows) != 0)
        bad = 1;
    if (bad) {
        ids_store_rollback(g_store);
        for (int i = 0; i < rn; i++) free(renames[i]);
        free(renames);
        appLog("P2迁移聊天缓存失败已回滚,源文件未动下次重试");
        return 0;
    }
    if (ids_store_commit(g_store) != 0) {
        for (int i = 0; i < rn; i++) free(renames[i]);
        free(renames);
        return 0;
    }
    int rok = 1;
    for (int i = 0; i < rn; i++) {
        if (!storeRenameBak(renames[i])) rok = 0;
        free(renames[i]);
    }
    free(renames);
    if (!rok) appLog("P2迁移聊天缓存已入库打标记,改名失败下次启动补清理");
    crumbLog("P2迁移 聊天缓存 rows=%d", rows);
    return rok;
}
static int storeMigConvNames(void) {
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/muse-conv-names.json", g_exportsDir);
    if (ids_migration_done(g_store, "conv-names-v1"))
        return access(path, F_OK) != 0 || storeRenameBak(path);
    int rows = 0, bad = 0, jstate = 2;
    id_t root = storeJsonParseFile(path, &jstate);
    if (jstate == 2 || (root && !isKindOf(root, "NSDictionary"))) {
        appLog("P2迁移对话名JSON解析失败,未打标记下次重试");
        return 0;
    }
    if (root) {
        if (ids_store_begin(g_store) != 0) return 0;
        id_t keys = m0(root, "allKeys");
        long kn = keys ? countOf(keys) : 0;
        for (long i = 0; i < kn && !bad; i++) {
            const char *k = utf8(atIndex(keys, i));
            const char *v = utf8(m1(root, "objectForKey:", atIndex(keys, i)));
            if (k && k[0] && v) {
                if (ids_conv_name_set(g_store, k, v) != 0) bad = 1;
                else rows++;
            }
        }
        if (bad) { ids_store_rollback(g_store); return 0; }
    } else if (ids_store_begin(g_store) != 0) return 0;
    if (ids_migration_mark(g_store, "conv-names-v1", rows) != 0) {
        ids_store_rollback(g_store); return 0;
    }
    if (ids_store_commit(g_store) != 0) return 0;
    if (jstate == 0 && !storeRenameBak(path)) return 0;
    crumbLog("P2迁移 对话名 rows=%d", rows);
    return 1;
}
static int storeMigHidden(void) {
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/muse-hidden.json", g_exportsDir);
    if (ids_migration_done(g_store, "hidden-v1"))
        return access(path, F_OK) != 0 || storeRenameBak(path);
    int rows = 0, bad = 0, jstate = 2;
    id_t root = storeJsonParseFile(path, &jstate);
    if (jstate == 2 || (root && !isKindOf(root, "NSDictionary"))) {
        appLog("P2迁移隐藏集JSON解析失败,未打标记下次重试");
        return 0;
    }
    if (root) {
        if (ids_store_begin(g_store) != 0) return 0;
        id_t arr = m1(root, "objectForKey:", ns("hidden"));
        long an = (arr && isKindOf(arr, "NSArray")) ? countOf(arr) : 0;
        for (long i = 0; i < an && !bad; i++) {
            const char *t = utf8(atIndex(arr, i));
            if (t && t[0]) {
                if (ids_hidden_add(g_store, t, "") != 0) bad = 1;
                else rows++;
            }
        }
        /* meta(clearedAt/sig/curClear*)整包进 KV,原样保留 */
        id_t data = m3(K("NSJSONSerialization"), "dataWithJSONObject:options:error:",
                       root, (id_t)0, NULL);
        if (data && lengthOf(data) > 0) {
            const void *bytes = (const void *)m0(data, "bytes");
            if (ids_kv_set(g_store, "hidden", "meta", bytes,
                           (unsigned long)lengthOf(data)) != 0) bad = 1;
        }
        if (bad) { ids_store_rollback(g_store); return 0; }
    } else if (ids_store_begin(g_store) != 0) return 0;
    if (ids_migration_mark(g_store, "hidden-v1", rows) != 0) {
        ids_store_rollback(g_store); return 0;
    }
    if (ids_store_commit(g_store) != 0) return 0;
    if (jstate == 0 && !storeRenameBak(path)) return 0;
    crumbLog("P2迁移 隐藏集 rows=%d", rows);
    return 1;
}
static int storeMigConvIndex(void) {
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/muse-conv", g_exportsDir);
    id_t fm = m0(K("NSFileManager"), "defaultManager");
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                         ns(dir), NULL) : NULL;
    long nn = names ? countOf(names) : 0;
    if (ids_migration_done(g_store, "conv-index-v1")) {
        int ok = 1;
        for (long i = 0; i < nn; i++) {
            const char *fn = utf8(atIndex(names, i));
            if (!fn || !storeSafeBaseName(fn)) continue;
            char ipath[MAX_PATH];
            snprintf(ipath, sizeof(ipath), "%s/%s/index.json", dir, fn);
            if (access(ipath, F_OK) == 0 && !storeRenameBak(ipath)) ok = 0;
        }
        return ok;
    }
    int rows = 0, bad = 0;
    if (!names && access(dir, F_OK) == 0) bad = 1;
    char **renames = NULL; int rn = 0, rcap = 0;
    if (ids_store_begin(g_store) != 0) return 0;
    for (long i = 0; i < nn && !bad; i++) {
        const char *fn = utf8(atIndex(names, i));
        if (!fn || !fn[0] || fn[0] == '.' || !storeSafeBaseName(fn)) continue;
        char ipath[MAX_PATH];
        if (snprintf(ipath, sizeof(ipath), "%s/%s/index.json", dir, fn) >=
            (int)sizeof(ipath)) { bad = 1; break; }
        long len = 0; int missing = 0;
        char *txt = storeReadWhole(ipath, &len, &missing);
        if (!txt) { if (!missing) bad = 1; continue; }
        int rc = ids_kv_set(g_store, "conv_index", fn, txt,
                            (unsigned long)len);
        free(txt);
        if (rc != 0) { bad = 1; break; }
        rows++;
        if (rn >= rcap) { rcap = rcap ? rcap * 2 : 16;
            char **nr = (char **)realloc(renames, sizeof(char *) * (size_t)rcap);
            if (!nr) { bad = 1; break; } renames = nr; }
        renames[rn] = strdup(ipath);
        if (!renames[rn]) { bad = 1; break; }
        rn++;
    }
    if (!bad && ids_migration_mark(g_store, "conv-index-v1", rows) != 0)
        bad = 1;
    if (bad) {
        ids_store_rollback(g_store);
        for (int i = 0; i < rn; i++) free(renames[i]);
        free(renames);
        return 0;
    }
    if (ids_store_commit(g_store) != 0) {
        for (int i = 0; i < rn; i++) free(renames[i]);
        free(renames);
        return 0;
    }
    int rok = 1;
    for (int i = 0; i < rn; i++) {
        if (!storeRenameBak(renames[i])) rok = 0;
        free(renames[i]);
    }
    free(renames);
    crumbLog("P2迁移 对话资源索引 rows=%d", rows);
    return rok;
}

/* ---- 启动打开仓储(单例;失败不崩,旧文件不动) ---- */
/* 首开 spinlock(风格同 dataLock):g_store 赋值与七类迁移全程持锁,
   并发首开的另一线程等迁移完再返回,不读半迁移状态、不重复打开。
   迁移路径内不回调 storeEnsureOpen,无自死锁。 */
static volatile int g_storeOpenLock;
static void storeOpenLock(void) {
    while (!__sync_bool_compare_and_swap(&g_storeOpenLock, 0, 1)) usleep(500);
}
static void storeOpenUnlock(void) { __sync_lock_release(&g_storeOpenLock); }
static int storeEnsureOpen(void) {
    storeOpenLock();
    if (g_storePublished) { storeOpenUnlock(); return 1; }
    if (g_storeTried) { storeOpenUnlock(); return 0; }
    if (!g_root[0]) preparePaths();
    if (!g_root[0]) {
        snprintf(g_storeErr, sizeof(g_storeErr),
                 "本地数据库不可用（沙盒路径未就绪），已保留旧数据文件。");
        storeOpenUnlock(); return 0;   /* 不置 tried,路径就绪后可重试 */
    }
    g_storeTried = 1;
    char dir[MAX_PATH], path[MAX_PATH];
    char lib[MAX_PATH], sup[MAX_PATH];
    if (snprintf(dir, sizeof(dir),
                 "%s/Library/Application Support/IDIconStudio", g_root) >=
            (int)sizeof(dir) ||
        snprintf(lib, sizeof(lib), "%s/Library", g_root) >= (int)sizeof(lib) ||
        snprintf(sup, sizeof(sup), "%s/Library/Application Support",
                 g_root) >= (int)sizeof(sup) ||
        snprintf(path, sizeof(path), "%s/store.sqlite", dir) >=
            (int)sizeof(path)) {
        snprintf(g_storeErr, sizeof(g_storeErr),
                 "本地数据库打开失败（路径超长），已保留旧数据文件。");
        storeOpenUnlock(); return 0;
    }
    mkdir(lib, 0755); mkdir(sup, 0755); mkdir(dir, 0755);
    IDSStore *s = NULL;
    int rc = ids_store_open(path, &s);
    if (rc != 0 || !s) {
        snprintf(g_storeErr, sizeof(g_storeErr),
                 "本地数据库打开失败（%s），已保留旧数据文件；"
                 "ID 库/绑定/缓存暂只读，重启 App 再试。",
                 s ? ids_store_last_error(s) : "未知错误");
        appLog("P2仓储打开失败 %s", g_storeErr);
        crumbLog("P2仓储打开失败 rc=%d", rc);
        if (s) ids_store_close(s);
        storeOpenUnlock();
        return 0;
    }
    g_storeLocal = s;   /* 迁移期仅本线程可见,不提前发布 */
    g_storeErr[0] = 0;
    crumbLog("P2仓储打开 %s schema=%d id条数=%ld", path,
             ids_store_schema_version(s), ids_id_count(s));
    /* 七类迁移返回值全查:失败不打标记(各迁移内保证),记 g_storeErr
       并明示哪类;DB 本身可用照常进 App,下次启动重试未完成迁移 */
    {
        struct { const char *name; int (*fn)(void); } migs[7] = {
            { "ID库", storeMigId }, { "绑定", storeMigBindings },
            { "保存清单", storeMigSelections }, { "聊天缓存", storeMigChat },
            { "对话名", storeMigConvNames }, { "隐藏集", storeMigHidden },
            { "对话资源索引", storeMigConvIndex },
        };
        char failed[160] = "";
        for (int i = 0; i < 7; i++) {
            if (!migs[i].fn()) {
                appLog("P2迁移失败 %s,未打标记下次启动重试", migs[i].name);
                size_t fl = strlen(failed);
                snprintf(failed + fl, sizeof(failed) - fl, "%s%s",
                         fl ? "、" : "", migs[i].name);
            }
        }
        if (failed[0])
            snprintf(g_storeErr, sizeof(g_storeErr),
                     "本地数据库可用，但旧数据迁移未完成（%s）；"
                     "旧文件已保留，重启 App 会自动重试。",
                     failed);
    }
    /* 七类迁移全部尝试完才原子发布;个别失败保留 g_storeErr 明示 */
    __sync_lock_test_and_set(&g_storePublished, s);
    g_storeLocal = NULL;
    storeOpenUnlock();
    return 1;
}
static void storeCheckpoint(void) {
    if (g_store) ids_store_checkpoint(g_store);
}

/* ---- 保存清单计数/备份(清空 ID 库用,DB 为源) ---- */
static int storeSelCountCb(void *ctx, const char *name, long n,
                           long long updated) {
    (void)name; (void)n; (void)updated; (*(int *)ctx)++; return 0;
}
static int storeSelectionCount(void) {
    if (!g_store) return 0;
    int n = 0;
    ids_selection_list(g_store, storeSelCountCb, &n);
    return n;
}
typedef struct { char dir[MAX_PATH]; int files; int bad; } StoreBakCtx;
static int storeBakItemCb(void *ctx, const IDSIdEntry *r,
                          long long c, long long u) {
    (void)c; (void)u;
    StoreDyn *d = (StoreDyn *)ctx;
    storeDynField(d, r->input_name[0] ? r->input_name : r->store_name);
    storeDynStr(d, "\t"); storeDynField(d, r->bundle_id);
    storeDynStr(d, "\n");
    return d->bad ? 1 : 0;
}
static int storeBakSelCb(void *ctx, const char *name, long n,
                         long long updated) {
    (void)n; (void)updated;
    StoreBakCtx *b = (StoreBakCtx *)ctx;
    StoreDyn d = {0};
    /* 回调内重入 store API:靠 ids_store 递归锁,不自死锁 */
    if (ids_selection_load(g_store, name, storeBakItemCb, &d) != 0)
        d.bad = 1;
    char safe[160];
    ceCopyUtf8(safe, sizeof(safe), name);
    for (char *q = safe; *q; q++)
        if (*q == '/' || *q == '\\' || *q == ':') *q = '_';
    if (!safe[0] || !strcmp(safe, ".") || !strcmp(safe, ".."))
        snprintf(safe, sizeof(safe), "_");
    char path[MAX_PATH];
    if (snprintf(path, sizeof(path), "%s/%s.txt", b->dir, safe) >=
        (int)sizeof(path)) { free(d.buf); b->bad = 1; return 1; }
    if (d.bad || !storeWriteAtomic(path, d.buf ? d.buf : "", d.len)) b->bad = 1;
    else b->files++;
    free(d.buf);
    return b->bad ? 1 : 0;
}
static int storeBackupSelections(const char *bakDir, int *outFiles) {
    *outFiles = 0;
    if (!g_store) return 1;
    if (storeSelectionCount() == 0) return 1;
    /* 备份目录已存在(同秒重名)不合并写入防覆盖旧备份,调用方换名重试 */
    if (!bakDir || mkdir(bakDir, 0755) != 0) return 0;
    StoreBakCtx b = {0};
    snprintf(b.dir, sizeof(b.dir), "%s", bakDir);
    if (ids_selection_list(g_store, storeBakSelCb, &b) != 0) b.bad = 1;
    *outFiles = b.files;
    return !b.bad;
}

/* ---- 聊天缓存/KV payload 读写(malloc 返回,调用方 free) ---- */
static char *storeKvGet(const char *ns, const char *key, long *outLen) {
    if (outLen) *outLen = 0;
    if (!g_store || !ns || !key) return NULL;
    for (int attempt = 0; attempt < 2; attempt++) {
        long need = ids_kv_get(g_store, ns, key, NULL, 0);
        if (need < 0) return NULL;
        char *buf = (char *)malloc((size_t)need + 1);
        if (!buf) return NULL;
        long got = ids_kv_get(g_store, ns, key, buf,
                              (unsigned long)need + 1);
        if (got == need) {
            buf[need] = 0;
            if (outLen) *outLen = need;
            return buf;
        }
        free(buf);
        if (got < 0) return NULL;
    }
    return NULL;
}
static id_t storeJsonParseBytes(const char *buf, long len, int mutableOpt) {
    if (!buf || len <= 0) return NULL;
    id_t data = m2(K("NSData"), "dataWithBytes:length:",
                   (id_t)buf, (id_t)(long)len);
    if (!data) return NULL;
    return m3(K("NSJSONSerialization"), "JSONObjectWithData:options:error:",
              data, (id_t)(long)(mutableOpt ? 1 : 0), NULL);
}

/* ---------- 下载存储路径设置(2026-12-26 03:27用户定) ----------
   下载管理点「选择文件夹」调系统文件选择指定文件夹(public.folder,
   asCopy=NO 拿安全作用域原 URL),书签存 SQLite KV
   (ns=muse_downloads,key=dir_bookmark),后续下载统一 dlDir() 落
   指定文件夹;显示当前路径,可恢复默认 muse-downloads。
   解析后 startAccessingSecurityScopedResource 保持到进程结束/
   换路径为止(下载工人在后台线程写文件,中途 stop 会写失败)。
   书签失效/文件夹被删:回落默认目录并明示,不假装还存指定处。 */
static volatile int g_dlDirLock;
static int g_dlDirLoaded;              /* 已尝试解析书签 */
static char g_dlCustomPath[MAX_PATH];  /* 指定文件夹绝对路径,空=默认 */
static char g_dlCustomName[200];       /* 指定文件夹名(显示用) */
static id_t g_dlCustomURL;             /* retained,保持安全作用域访问 */
static int g_dlCustomAccessing;
static void dlDirLock(void) {
    while (!__sync_bool_compare_and_swap(&g_dlDirLock, 0, 1)) usleep(500);
}
static void dlDirUnlock(void) { __sync_lock_release(&g_dlDirLock); }
static int dlPathIsDir(const char *p) {
    if (!p || !p[0]) return 0;
    signed char isDir = 0;
    id_t fm = filesDefaultManager();
    int ok = fm && ((signed char (*)(id_t, SEL_T, id_t, signed char *))objc_msgSend)(
        fm, S("fileExistsAtPath:isDirectory:"), ns(p), &isDir);
    return ok && isDir ? 1 : 0;
}
static void dlDefaultDir(char *out, size_t cap) {
    if (!out || !cap) return;
    out[0] = 0;
    if (!g_root[0]) preparePaths();
    if (!g_root[0]) return;   /* 不拼相对路径写当前目录 */
    if (snprintf(out, cap, "%s/Documents/muse-downloads", g_root) >=
        (int)cap) { out[0] = 0; return; }
    mkdir(out, 0755);
}
/* 保存书签(调用方已 startAccessing);返回 1 成功 */
static int dlDirSaveBookmark(id_t url) {
    if (!url || !respondsTo(url, "bookmarkDataWithOptions:includingResourceValuesForKeys:relativeToURL:error:"))
        return 0;
    id_t err = NULL;
    /* NSURLBookmarkCreationWithSecurityScope = 1<<11 */
    id_t data = ((id_t (*)(id_t, SEL_T, unsigned long, id_t, id_t, id_t *))objc_msgSend)(
        url, S("bookmarkDataWithOptions:includingResourceValuesForKeys:relativeToURL:error:"),
        (unsigned long)(1UL << 11), NULL, NULL, &err);
    if (!data || lengthOf(data) == 0) return 0;
    storeEnsureOpen();
    if (!storeReady()) return 0;
    return ids_kv_set(g_store, "muse_downloads", "dir_bookmark",
                      (const void *)m0(data, "bytes"),
                      (unsigned long)lengthOf(data)) == 0;
}
/* 解析已存书签(持锁调用):成功填 g_dlCustomPath 并保持访问 */
static void dlDirResolveLocked(void) {
    if (g_dlDirLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;   /* 解析失败不置 loaded,下次重试 */
    long len = 0;
    char *bytes = storeKvGet("muse_downloads", "dir_bookmark", &len);
    if (!bytes || len <= 0) { free(bytes); g_dlDirLoaded = 1; return; }
    id_t data = m2(K("NSData"), "dataWithBytes:length:",
                   (id_t)bytes, (id_t)len);
    free(bytes);
    if (!data) return;
    signed char stale = 0;
    id_t err = NULL;
    /* NSURLBookmarkResolutionWithSecurityScope = 1<<10 */
    id_t url = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, id_t, signed char *, id_t *))objc_msgSend)(
        K("NSURL"),
        S("URLByResolvingBookmarkData:options:relativeToURL:bookmarkDataIsStale:error:"),
        data, (unsigned long)(1UL << 10), NULL, &stale, &err);
    if (!url) {
        crumbLog("下载存储路径书签解析失败,回落默认 muse-downloads");
        return;
    }
    if (respondsTo(url, "startAccessingSecurityScopedResource"))
        g_dlCustomAccessing =
            mBool0(url, "startAccessingSecurityScopedResource") ? 1 : 0;
    if (!g_dlCustomAccessing) {
        crumbLog("下载存储路径 startAccessing=false,回落默认 muse-downloads");
        return;   /* 不置 loaded */
    }
    const char *p = utf8(m0(url, "path"));
    if (!dlPathIsDir(p)) {
        crumbLog("下载存储路径文件夹已不在 path=%s,回落默认", p);
        if (g_dlCustomAccessing)
            v0(url, "stopAccessingSecurityScopedResource");
        g_dlCustomAccessing = 0;
        return;
    }
    snprintf(g_dlCustomPath, sizeof(g_dlCustomPath), "%s", p);
    const char *bn = strrchr(p, '/');
    snprintf(g_dlCustomName, sizeof(g_dlCustomName), "%s",
             bn && bn[1] ? bn + 1 : p);
    v0(url, "retain");
    g_dlCustomURL = url;
    g_dlDirLoaded = 1;
    if (stale) dlDirSaveBookmark(url);   /* 书签过期刷新重存 */
    crumbLog("下载存储路径已解析 path=%s accessing=%d stale=%d",
             g_dlCustomPath, g_dlCustomAccessing, (int)stale);
}
/* 当前下载目录:指定文件夹优先,失效回落默认;全下载链统一走这里 */
static void dlDir(char *out, size_t cap) {
    dlDirLock();
    dlDirResolveLocked();
    if (g_dlCustomPath[0]) {
        if (dlPathIsDir(g_dlCustomPath)) {
            snprintf(out, cap, "%s", g_dlCustomPath);
            dlDirUnlock();
            return;
        }
        crumbLog("下载存储路径中途失效 path=%s,回落默认", g_dlCustomPath);
        g_dlCustomPath[0] = 0; g_dlCustomName[0] = 0;
    }
    dlDirUnlock();
    dlDefaultDir(out, cap);
}
static int dlDirIsCustom(void) {
    dlDirLock();
    dlDirResolveLocked();
    int r = g_dlCustomPath[0] ? 1 : 0;
    dlDirUnlock();
    return r;
}
/* 显示用当前路径:指定显文件夹名+全路径,默认显 muse-downloads */
static void dlDirDisplay(char *out, size_t cap) {
    dlDirLock();
    dlDirResolveLocked();
    if (g_dlCustomPath[0])
        snprintf(out, cap, "%s（%s）", g_dlCustomName, g_dlCustomPath);
    else
        snprintf(out, cap, "muse-downloads（文件 App → 我的 iPhone → IDIconStudio）");
    dlDirUnlock();
}
/* 用户在系统选择器选定文件夹后调用:存书签+切换当前目录 */
static int dlDirSetPicked(id_t url) {
    if (!url) return 0;
    int accessing = 0;
    if (respondsTo(url, "startAccessingSecurityScopedResource"))
        accessing = mBool0(url, "startAccessingSecurityScopedResource") ? 1 : 0;
    const char *p = utf8(m0(url, "path"));
    if (!accessing) {
        crumbLog("下载存储路径 startAccessing=false,未设置,回落默认");
        return 0;
    }
    if (!dlPathIsDir(p)) {
        if (accessing) v0(url, "stopAccessingSecurityScopedResource");
        return 0;
    }
    if (!dlDirSaveBookmark(url)) {
        if (accessing) v0(url, "stopAccessingSecurityScopedResource");
        return 0;
    }
    dlDirLock();
    if (g_dlCustomURL) {
        if (g_dlCustomAccessing)
            v0(g_dlCustomURL, "stopAccessingSecurityScopedResource");
        v0(g_dlCustomURL, "release");
    }
    v0(url, "retain");
    g_dlCustomURL = url;
    g_dlCustomAccessing = accessing;
    g_dlDirLoaded = 1;
    snprintf(g_dlCustomPath, sizeof(g_dlCustomPath), "%s", p);
    const char *bn = strrchr(p, '/');
    snprintf(g_dlCustomName, sizeof(g_dlCustomName), "%s",
             bn && bn[1] ? bn + 1 : p);
    dlDirUnlock();
    crumbLog("下载存储路径已设置 path=%s accessing=%d", p, accessing);
    return 1;
}
/* 恢复默认:删书签+停访问,后续下载回 muse-downloads */
static int dlDirResetDefault(void) {
    storeEnsureOpen();
    if (!storeReady() ||
        ids_kv_delete(g_store, "muse_downloads", "dir_bookmark") != 0) {
        crumbLog("下载存储路径删书签失败,未恢复默认");
        return 0;   /* 不置 loaded、不清当前目录 */
    }
    dlDirLock();
    if (g_dlCustomURL) {
        if (g_dlCustomAccessing)
            v0(g_dlCustomURL, "stopAccessingSecurityScopedResource");
        v0(g_dlCustomURL, "release");
        g_dlCustomURL = NULL;
    }
    g_dlCustomAccessing = 0;
    g_dlCustomPath[0] = 0; g_dlCustomName[0] = 0;
    g_dlDirLoaded = 1;
    dlDirUnlock();
    crumbLog("下载存储路径恢复默认 muse-downloads");
    return 1;
}

/* 记录文件定位:当前存储路径优先,找不到回默认目录找旧下载,
   换路径后旧记录不误报文件已不在 */
static void dlFilePath(const char *file, char *out, size_t cap) {
    char dir[MAX_PATH];
    dlDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/%s", dir, file ? file : "");
    if (access(out, F_OK) == 0) return;
    char def[MAX_PATH];
    dlDefaultDir(def, sizeof(def));
    if (strcmp(def, dir)) {
        char alt[MAX_PATH];
        snprintf(alt, sizeof(alt), "%s/%s", def, file ? file : "");
        if (access(alt, F_OK) == 0) snprintf(out, cap, "%s", alt);
    }
}
