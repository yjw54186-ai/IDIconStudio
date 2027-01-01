
/* 安全追加：写满就停，绝不产生负数长度或越界 */
static size_t vappendTo(char *buf, size_t cap, size_t *pos, const char *fmt, va_list_t ap) {
    if (!buf || cap < 2 || *pos >= cap - 1) return 0;
    int n = vsnprintf(buf + *pos, cap - *pos, fmt, ap);
    if (n < 0) return 0;
    if ((size_t)n >= cap - *pos) {
        *pos = cap - 1;
        buf[*pos] = 0;
        return 0;
    }
    *pos += (size_t)n;
    return (size_t)n;
}

static size_t apf(size_t *pos, const char *fmt, ...) {
    va_list_t ap;
    __builtin_va_start(ap, fmt);
    size_t r = vappendTo(g_queryOut, sizeof(g_queryOut), pos, fmt, ap);
    __builtin_va_end(ap);
    return r;
}

/* 累积文件的批次缓冲 */
static char *g_batch;           /* 未确认批次缓冲:动态扩容,多批累积无总上限 */
static size_t g_batchCap;
static int batchEnsure(size_t need) {   /* 保证容量>=need(含结尾0),失败0 */
    if (need <= g_batchCap) return 1;
    size_t cap = g_batchCap ? g_batchCap : 1048576;
    while (cap < need) { if (cap > (size_t)-1 / 2) return 0; cap *= 2; }
    char *nb = (char *)realloc(g_batch, cap);
    if (!nb) return 0;
    if (!g_batch) nb[0] = 0;
    g_batch = nb; g_batchCap = cap;
    return 1;
}
/* 未确认入库的结果（查询只暂存，用户点按钮才落盘） */
static size_t g_pendingLen;
static int g_pendingCount;
static int g_pendingIsNew;
#define PEND_BATCH_MAX 5000   /* 单批加入上限;多批累积无总上限,数组动态扩容 */
static int g_pendN;                    /* 未确认条数（列表展示用） */
static int g_pendCap;                  /* 未确认数组容量(动态) */
static int *g_pendDup;                 /* 该未确认条目是否已在库里 */
/* 模糊查询的多候选 + 勾选状态：定义放前部，onCommitDb 只写勾选的条目 */
static char (*g_pendRow)[460];         /* 每条候选的原始结果行 */
static int  *g_pendSel;                /* 1 = 已勾选 */
static char (*g_pendBid)[160];         /* 未确认候选 Bundle ID */
static int pendEnsureCap(int need);    /* 定义在10(等Nm/Shop/Region/Order声明齐) */
/* 入库后未写入的条目：重复已存在(kind=1) / 写盘失败(kind=2)，供失败清单与手动追加 */
static char (*g_failRow)[460];
static char *g_failKind;
static int g_failCap;
static int  g_failN;
static int  g_failDropped;
static int  g_filterSkipped;
static void failClear(void) { g_failN = 0; g_failDropped = 0; }
static void failAdd(const char *row, char kind) {
    if (g_failN >= g_failCap) {
        int cap = g_failCap ? g_failCap * 2 : 1024;
        char (*nr)[460] = (char (*)[460])realloc(g_failRow, (size_t)cap * sizeof(*nr));
        char *nk = (char *)realloc(g_failKind, (size_t)cap);
        if (!nr || !nk) { g_failDropped++; return; }
        g_failRow = nr; g_failKind = nk; g_failCap = cap;
    }
    ceCopyUtf8(g_failRow[g_failN], sizeof(g_failRow[0]), row);
    g_failKind[g_failN] = kind;
    g_failN++;
}
static int  pendSelCount(void);
static void pendSelReset(void);
static void dbSelClearAll(void);
/* 联网没查到的名字（多为已下架）：单独提示 */
static int  g_missN;
static char g_missNm[12][90];
static void missAdd(const char *nm);
static char g_pendingHuman[80];
static size_t bapf(size_t *pos, const char *fmt, ...) {
    if (!batchEnsure(*pos + 4096)) return 0;
    va_list_t ap;
    __builtin_va_start(ap, fmt);
    size_t r = vappendTo(g_batch, g_batchCap, pos, fmt, ap);
    __builtin_va_end(ap);
    return r;
}

/* ===== 未确认落盘持久化(审计修复:此前只存内存,杀进程全丢) =====
   跟随现有存储方式:SQLite KV(ns=pending,key=batch_v1),与
   scope_all/binding_backup 同仓。值格式:
   "#pend1\t<count>\t<isNew>\t<human>\n" + g_batch 原文。
   勾选状态不落盘:恢复后全不勾选(同新一批查询口径)。
   同步点:查询出结果(splitAndQuery)/加入(pendAddBatch512 21)/
   删除选中(11)/确认入库后剩余(06 onCommitDb)/清空(06
   onClearDb、38 wuiClearPending)。启动恢复:appLaunched(37)
   storeEnsureOpen 后调 pendRestoreOnce,pendLoad(10)入口再兜底
   一次(仓储晚就绪时重试);恢复只跑一次,清空后不复活。 */
static volatile int g_pendRestored;
static int pendPersist(void) {
    storeEnsureOpen();
    if (!storeReady()) {
        crumbLog("未确认落盘跳过:仓储不可用 pend.persist");
        return 0;
    }
    size_t blen = 0;
    while (blen < g_batchCap && g_batch[blen]) blen++;
    if (blen == 0 || g_pendingCount <= 0) {
        int rc = ids_kv_delete(g_store, "pending", "batch_v1");
        crumbLog("未确认落盘清空 rc=%d pend.persist", rc);
        return rc == 0;
    }
    char head[160];
    int hn = snprintf(head, sizeof(head), "#pend1\t%d\t%d\t%s\n",
                      g_pendingCount, g_pendingIsNew ? 1 : 0,
                      g_pendingHuman);
    if (hn <= 0 || hn >= (int)sizeof(head)) return 0;
    char *buf = (char *)malloc((size_t)hn + blen);
    if (!buf) return 0;
    memcpy(buf, head, (size_t)hn);
    memcpy(buf + hn, g_batch, blen);
    int rc = ids_kv_set(g_store, "pending", "batch_v1", buf,
                        (unsigned long)((size_t)hn + blen));
    free(buf);
    crumbLog("未确认落盘 count=%d bytes=%lu rc=%d pend.persist",
             g_pendingCount, (unsigned long)blen, rc);
    return rc == 0;
}
static void pendRestoreOnce(void) {
    if (g_pendRestored) return;
    if ((g_batch && g_batch[0]) || g_pendingCount > 0) {   /* 已有内存数据(软重启等)不覆盖 */
        g_pendRestored = 1;
        return;
    }
    storeEnsureOpen();
    if (!storeReady()) return;   /* 不置位,仓储就绪后 pendLoad 兜底重试 */
    long len = 0;
    char *v = storeKvGet("pending", "batch_v1", &len);
    g_pendRestored = 1;          /* 仓储可读后只恢复一次,防清空后复活 */
    if (!v || len <= 0) { free(v); return; }
    const char *body = v;
    long bodyLen = len;
    int count = -1, isNew = 0;
    char human[80] = "";
    if (len > 7 && !strncmp(v, "#pend1\t", 7)) {
        const char *eol = strchr(v, '\n');
        if (eol && eol - v < 160) {
            char head[160];
            size_t hl = (size_t)(eol - v);
            memcpy(head, v, hl); head[hl] = 0;
            char *f[4]; int fc = 0;
            f[fc++] = head;
            for (char *q = head; *q && fc < 4; q++)
                if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
            if (fc >= 3) {
                count = atoi(f[1]);
                isNew = atoi(f[2]) ? 1 : 0;
                if (fc >= 4) snprintf(human, sizeof(human), "%s", f[3]);
                body = eol + 1;
                bodyLen = len - (long)(body - v);
            }
        }
    }
    if (bodyLen <= 0) { free(v); return; }
    if (!batchEnsure((size_t)bodyLen + 1)) { free(v); return; }   /* 无总上限:按恢复字节扩容,不截断 */
    memcpy(g_batch, body, (size_t)bodyLen);
    g_batch[bodyLen] = 0;
    if (count < 0) {   /* 无头/头坏:按行数重数 */
        count = 0;
        for (long i = 0; i < bodyLen; i++) if (g_batch[i] == '\n') count++;
    }
    g_pendingLen = (size_t)bodyLen;
    g_pendingCount = count;
    g_pendingIsNew = isNew;
    snprintf(g_pendingHuman, sizeof(g_pendingHuman), "%s", human);
    free(v);
    crumbLog("未确认已恢复 count=%d bytes=%ld pend.restore",
             g_pendingCount, bodyLen);
}

/* 该名字是否已经在这个 txt 里：只看每一行的第 2 列（输入名称列），
   避免开发者列（如"腾讯"）等于某个 App 名字时被误判为已存在 */
static const char *findTab(const char *start, const char *end) {
    for (const char *q = start; q < end; q++) if (*q == '\t') return q;
    return NULL;
}


static void dbPath(char *out, size_t cap);   /* 定义在后面 */

/* 不区分大小写的等长比较 */
static int eqNoCaseN(const char *a, const char *b, size_t n) {
    for (size_t i = 0; i < n; i++) {
        char x = a[i], y = b[i];
        if (x >= 'A' && x <= 'Z') x += 32;
        if (y >= 'A' && y <= 'Z') y += 32;
        if (x != y) return 0;
    }
    return 1;
}

static int bidColLooks(const char *v);   /* 后定义：哪一列像 Bundle ID */
static int bidValidLoose(const char *v); /* 07 定义:无点号合法 ID */

/* 从一行里自动识别 Bundle ID 列（按 \t 拆字段，找像 Bundle ID 的那一列），
   行格式不固定时也不会取错列（旧逻辑写死取第 3 列，会把商店名误当 BID 去重） */
static void bidFromRow(const char *p, size_t len, char *out, size_t cap) {
    if (!out || !cap) return;
    out[0] = 0;
    if (!p) return;
    char *line = (char *)malloc(len + 1);
    if (!line) return;
    memcpy(line, p, len);
    line[len] = 0;
    char *f[10];
    int fc = 0;
    f[fc++] = line;
    for (char *q = line; *q && fc < 10; q++) {
        if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
    }
    /* 行格式:输入名\tBID\t商店名\t开发者\t版本\t分数\t区服,第1列是输入名不认 */
    for (int k = fc > 1 ? 1 : 0; k < fc; k++) {
        if (bidColLooks(f[k])) {
            ceCopyUtf8(out, cap, f[k]); free(line); return;
        }
    }
    /* 无点号 BID(CtClient 类):未确认行结构 名\tBID\t商店... 第2列
       宽松合法即认,旧版认不出整行判入库失败(445 剩7条即此类) */
    if (fc >= 2 && bidValidLoose(f[1])) {
        ceCopyUtf8(out, cap, f[1]); free(line); return;
    }
    free(line);
}

/* 从一行里取区服列(cn/us/hk/tw/jp/sys),没有返回空串 */
static void regionFromRow(const char *p, size_t len, char *out, size_t cap) {
    if (!out || !cap) return;
    out[0] = 0;
    if (!p) return;
    char *line = (char *)malloc(len + 1);
    if (!line) return;
    size_t ll = len;
    memcpy(line, p, ll); line[ll] = 0;
    while (ll > 0 && (line[ll-1] == '\n' || line[ll-1] == '\r')) line[--ll] = 0;
    char *f[10]; int fc = 0; f[fc++] = line;
    for (char *q = line; *q && fc < 10; q++)
        if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
    if (fc > 1) {   /* 区服只认末列,开发者/商店名叫 cn/us 等不误认 */
        const char *rg = f[fc - 1];
        if (!strcasecmp(rg,"cn")||!strcasecmp(rg,"us")||!strcasecmp(rg,"hk")||
            !strcasecmp(rg,"tw")||!strcasecmp(rg,"jp")||!strcasecmp(rg,"sys")) {
            ceCopyUtf8(out, cap, rg);
            for (char *q = out; *q; q++) if (*q >= 'A' && *q <= 'Z') *q += 32;
        }
    }
    free(line);
}
/* 文本里是否已有同 bid+同区服一条;文本行区服为空(旧格式)视为未知区算重复,
   同 bid 异区不算重复(同名不同 ID/同 ID 不同区绝不合并) */
static int bidRegionInText(const char *content, const char *bid, const char *region) {
    if (!content || !content[0] || !bid || !bid[0]) return 0;
    if (!region) region = "";
    const char *p = content;
    while (*p) {
        const char *eol = strchr(p, '\n');
        const char *end = eol ? eol : p + strlen(p);
        if (*p != '#') {
            char rb[160], rr[8];
            bidFromRow(p, (size_t)(end - p), rb, sizeof(rb));
            if (rb[0] && strEqNoCase(rb, bid)) {
                regionFromRow(p, (size_t)(end - p), rr, sizeof(rr));
                if (!rr[0] || !region[0] || !strcasecmp(rr, region)) return 1;
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    return 0;
}

/* 一段文本里是否已有这条 Bundle ID（逐行自动识别 BID 列后比较，与列序无关） */
/* 从一行里取「名称」用于提示 */
static void nameOfRow(const char *p, size_t len, char *out, size_t cap) {
    out[0] = 0;
    const char *end = p + len;
    const char *t1 = findTab(p, end);
    const char *n0 = t1 ? t1 + 1 : p;
    const char *t2 = t1 ? findTab(t1 + 1, end) : NULL;
    const char *n1 = t2 ? t2 : (end > n0 ? end : n0);
    size_t nl = (size_t)(n1 - n0);
    if (nl >= cap) {
        nl = cap - 1;
        while (nl > 0 && ((unsigned char)n0[nl] & 0xC0) == 0x80) nl--;
    }
    if (nl > 0) { memcpy(out, n0, nl); out[nl] = 0; }
}

/* 落盘前去重：同 bid+同区服已在库才剔除,异区并存。返回保留行数 */
static int filterDupPending(char *out, size_t cap, size_t *outLen, int *outDup,
                            char *sameOne, size_t sameCap) {
    *outLen = 0;
    *outDup = 0;
    sameOne[0] = 0;
    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    char *db = (char *)malloc(67108864); if (!db) return 0;
    db[0] = 0;
    if (!storeReady()) {   /* 降级才读旧 txt;P2 正常走 DB 索引查询 */
        int dn = readFileBytes(path, db, 67108864);
        if (dn < 0) db[0] = 0;
    }
    out[0] = 0;
    g_filterSkipped = 0;
    int rows = 0;
    const char *p = g_batch;
    while (*p) {
        const char *eol = strchr(p, '\n');
        size_t ll = eol ? (size_t)(eol - p + 1) : strlen(p);
        char bid[160], reg[8];
        bidFromRow(p, ll, bid, sizeof(bid));
        regionFromRow(p, ll, reg, sizeof(reg));
        int isDup = 0;
        if (bid[0]) {
            if (storeReady() ? (ids_id_exists(g_store, bid, reg) ||
                                (reg[0] && ids_id_exists(g_store, bid, "")))
                             : bidRegionInText(db, bid, reg)) isDup = 1;
            if (!isDup && bidRegionInText(out, bid, reg)) isDup = 1;  /* 同批同bid同区才重复 */
        }
        if (isDup) {
            (*outDup)++;
            char rowClean[460];
            size_t rl = ll < sizeof(rowClean) - 1 ? ll : sizeof(rowClean) - 1;
            memcpy(rowClean, p, rl);
            if (rl > 0 && rowClean[rl - 1] == '\n') rl--;
            rowClean[rl] = 0;
            failAdd(rowClean, 1);
            if (!sameOne[0]) {
                char nm2[120];
                nameOfRow(p, ll, nm2, sizeof(nm2));
                snprintf(sameOne, sameCap, "%s  %s", nm2[0] ? nm2 : "(未命名)", bid);
            }
        } else if (!bid[0]) {
            g_filterSkipped++;
            char rowClean[460];
            size_t rl = ll < sizeof(rowClean) - 1 ? ll : sizeof(rowClean) - 1;
            memcpy(rowClean, p, rl);
            if (rl > 0 && rowClean[rl - 1] == '\n') rl--;
            rowClean[rl] = 0;
            failAdd(rowClean, 3);   /* 无 BID/无效 BID 行不静默丢 */
        } else if (*outLen + ll < cap) {
            memcpy(out + *outLen, p, ll);
            *outLen += ll;
            rows++;
        } else {
            g_filterSkipped++;
            char rowClean[460];
            size_t rl = ll < sizeof(rowClean) - 1 ? ll : sizeof(rowClean) - 1;
            memcpy(rowClean, p, rl);
            if (rl > 0 && rowClean[rl - 1] == '\n') rl--;
            rowClean[rl] = 0;
            failAdd(rowClean, 4);   /* 缓冲溢出 */
        }
        if (!eol) break;
        p = eol + 1;
    }
    out[*outLen] = 0;
    free(db);
    return rows;
}

/* 并行查询任务：工人按原子下标领名字，各写各的结果缓冲，汇总在主查询线程按序做 */
typedef struct {
    char (*names)[200]; char **resBuf; int *gotArr;
    int n; volatile int next; int resCap;
} QueryJob;
static void *queryWorker(void *arg) {
    QueryJob *j = (QueryJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        int i = __sync_fetch_and_add(&j->next, 1);
        if (i >= j->n) break;
        char *buf = (char *)malloc((size_t)j->resCap);
        if (!buf) { j->gotArr[i] = 0; continue; }
        buf[0] = 0;
        int wideQ = (isBundleIdQuery(j->names[i]) || familyMatch(j->names[i]) >= 0);
        j->gotArr[i] = queryCandidates(j->names[i], buf, (size_t)j->resCap,
                                       wideQ ? CAND_MAX : 60);
        if (j->gotArr[i] == 0) {   /* 512路下限流/超时单名重试一次,不整批失败 */
            usleep(300000);
            buf[0] = 0;
            j->gotArr[i] = queryCandidates(j->names[i], buf, (size_t)j->resCap,
                                           wideQ ? CAND_MAX : 60);
        }
        j->resBuf[i] = buf;
    }
    if (pool) v0(pool, "drain");
    return NULL;
}

static void splitAndQuery(const char *csv) {
    unsigned now = nowLocal();
    unsigned dd = 0, dt = 0;
    dosStamp(now, &dd, &dt);
    char human[80], hhmmss[24];
    snprintf(human, sizeof(human), "%04u-%02u-%02u %02u:%02u:%02u",
             (unsigned)(dd >> 9) + 1980u, (unsigned)(dd >> 5) & 0x0Fu, (unsigned)dd & 0x1Fu,
             (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, ((unsigned)dt & 0x1Fu) * 2u);   /* DOS 秒存 /2 */
    snprintf(hhmmss, sizeof(hhmmss), "%02u:%02u:%02u",
             (unsigned)dt >> 11, ((unsigned)dt >> 5) & 0x3Fu, ((unsigned)dt & 0x1Fu) * 2u);

    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/bundleid清单.txt", g_exportsDir);

    /* 读已有内容用于去重（只读前 96KB，足够判断） */
    char *existing = (char *)malloc(67108864);
    if (!existing) return;
    int en = readFileBytes(path, existing, 67108864);
    if (en < 0) en = 0;
    existing[en] = 0;
    int isNewFile = (en == 0);

    size_t plen = 0, blen = 0;
    if (!batchEnsure(1)) return; g_batch[0] = 0;
    g_missN = 0;
    apf(&plen, "=== App 名称 -> Bundle ID 查询 ===\n");
    apf(&plen, "本批时间：%s\n", human);
    apf(&plen, "汇总文件：bundleid清单.txt（同一个文件持续追加，不新建）\n");
    apf(&plen, "------------------------------------------------------------\n");
    apf(&plen, "#\t输入名称\tBundle ID\t商店 App 名\t开发者\t版本\t匹配度\n");

    /* 先拆名字，再多路并行查询（26 工人 × 五区服并行，全局请求封顶 128 路），
       结果按原输入顺序汇总，去重/未确认逻辑与串行版一致 */
    enum { QNAME_MAX = 5000, QRES_CAP = 16000 };   /* 单批5000名,512路并发查 */
    char (*names)[200] = (char (*)[200])malloc(sizeof(char[200]) * QNAME_MAX);
    char *resBuf[QNAME_MAX];
    int gotArr[QNAME_MAX];
    int nNames = 0, skipped = 0;
    if (!names) return;
    {
        char name[200];
        size_t ni = 0;
        int tooLong = 0;
        for (size_t i = 0; ; i++) {
            char c = csv[i];
            int isSep = (c == ',' || c == '/' || c == ' ' ||
                         c == '\t' || c == '\n' || c == '\r' || c == ';' || c == '|' || c == 0);
            if (isSep) {
                name[ni] = 0;
                if (tooLong) { skipped++; tooLong = 0; ni = 0;
                               if (c == 0) break; continue; }
                char *b = name;
                while (*b == ' ' || *b == '\t') b++;
                char *e = b + strlen(b);
                while (e > b && (e[-1] == ' ' || e[-1] == '\t')) *--e = 0;
                if (b[0] && b[0] != '#') {
                    if (nNames < QNAME_MAX) snprintf(names[nNames++], 200, "%s", b);
                    else skipped++;
                }
                ni = 0;
                if (c == 0) break;
            } else if (ni + 1 < sizeof(name)) {
                name[ni++] = c;
            } else tooLong = 1;   /* 超长名不截断查询,计 skipped 明示 */
            if (c == 0) break;
        }
    }
    { int w2 = 0; for (int i = 0; i < nNames; i++) { int dup2 = 0; for (int j = 0; j < w2; j++) if (!strcmp(names[j], names[i])) { dup2 = 1; break; } if (!dup2) { if (w2 != i) memcpy(names[w2], names[i], 200); w2++; } } nNames = w2; } /* ai.audit26 拆名去重防重复五区搜索 */
    for (int i = 0; i < nNames; i++) { resBuf[i] = NULL; gotArr[i] = 0; }
    {
        QueryJob qj; qj.names = names; qj.resBuf = resBuf; qj.gotArr = gotArr;
        qj.n = nNames; qj.next = 0; qj.resCap = QRES_CAP;
        int nw = nNames < 512 ? nNames : 512;   /* 512路并发,全局网络闸门512封顶排队 */
        unsigned long *ths = (unsigned long *)calloc(512, sizeof(unsigned long));
        if (!ths) nw = 1;
        for (int w = 1; w < nw; w++)
            if (pthread_create(&ths[w - 1], NULL, queryWorker, &qj) != 0) ths[w - 1] = 0;
        if (nw > 0) queryWorker(&qj);
        for (int w = 1; w < nw; w++) if (ths && ths[w - 1]) pthread_join(ths[w - 1], NULL);
        free(ths);
    }
    int idx = 0, ok = 0, dup = 0, okNames = 0;
    for (int qi = 0; qi < nNames; qi++) {
        int show = plen < sizeof(g_queryOut) - 3000;
        if (!show) skipped++;   /* 显示满只跳显示,仍入批/记 miss */
        idx++;
        int got = gotArr[qi];
            if (got > 0) {
                ok += got; okNames++;
                const char *lp = resBuf[qi];
                while (*lp) {
                    const char *le = strchr(lp, '\n');
                    size_t ll = le ? (size_t)(le - lp + 1) : strlen(lp);
                    if (ll > 2) {
                        char one[700];
                        size_t cl = ll < sizeof(one) - 1 ? ll : sizeof(one) - 1;
                        memcpy(one, lp, cl);
                        one[cl] = 0;
                        /* 只按 Bundle ID 判重：同一个关键词的多个候选名字都一样，按名字判会误杀 */
                        char lb[160];
                        lb[0] = 0;
                        {
                            size_t llen = strlen(one);
                            const char *lt1 = findTab(one, one + llen);
                            if (lt1) {
                                const char *lt2 = findTab(lt1 + 1, one + llen);
                                const char *b0 = lt1 + 1;
                                const char *b1 = lt2 ? lt2 : one + llen;
                                size_t bl2 = (size_t)(b1 - b0);
                                if (bl2 > 0 && bl2 < sizeof(lb)) { memcpy(lb, b0, bl2); lb[bl2] = 0; }
                            }
                        }
                        char lreg[8];
                        regionFromRow(one, strlen(one), lreg, sizeof(lreg));
                        int isDupRow = (lb[0] &&
                            bidRegionInText(existing, lb, lreg)) ? 1 : 0;
                        if (isDupRow) {
                            dup++;
                            bapf(&blen, "%s", one);   /* 已在库也显示在未确认，标已在库，不再搜不到 */
                            if (show) apf(&plen, "%d\t%s", idx, one);
                            if (show) apf(&plen, "    （已在清单里，本次不重复写入）\n");
                        } else {
                            bapf(&blen, "%s", one);
                            if (show) apf(&plen, "%d\t%s", idx, one);
                        }
                    }
                    lp += ll;
                    if (!le) break;
                }
            } else {
                if (show) apf(&plen, "%d\t%s\t未找到\t-\t-\t-\t0\n", idx, names[qi]);
                if (show) apf(&plen, "    没查到。请检查该应用在 App Store 是否下架，下架应用无法查询\n");
                missAdd(names[qi]);
            }
    }
    for (int i = 0; i < nNames; i++) free(resBuf[i]);
    free(names);

    apf(&plen, "------------------------------------------------------------\n");
    apf(&plen, "本批 %d 个名字，%d 个查到共 %d 条候选，其中 %d 条已在数据库里，%d 个名字没查到\n",
        idx, okNames, ok, dup, g_missN);
    if (g_missN > 0)
        apf(&plen, "没查到的可能是已从 App Store 下架的应用，下架后接口查不到 Bundle ID\n");

    /* 只暂存结果，不落盘；由「追加到数据库」按钮手动确认后才写入 */
    int cnt = 0;
    for (size_t k = 0; k < blen; k++) if (g_batch[k] == '\n') cnt++;
    g_pendingLen = blen;
    g_pendingCount = cnt;
    g_pendingIsNew = isNewFile;
    snprintf(g_pendingHuman, sizeof(g_pendingHuman), "%s", human);
    free(existing);
    pendPersist();   /* 查询结果落盘,杀进程不丢未确认 */

    if (cnt > 0) {
        apf(&plen, ">>> 有 %d 条新结果未确认，尚未写入数据库\n", cnt);
        apf(&plen, ">>> 确认无误后，点「追加本次结果到数据库」保存\n");
    } else {
        apf(&plen, "本批没有可入库的新结果（都已在数据库里，或没查到）\n");
    }
    apf(&plen, "数据库：本机 SQLite（exports/bundleid清单.txt 为导出快照）\n");
    if (skipped > 0) apf(&plen, "（有 %d 个名字因结果太长未显示，结果仍已入未确认/没查到清单，可减少一次查询数量）\n", skipped);
    if (cnt > PEND_BATCH_MAX) apf(&plen, "（本批 %d 条超过单批上限 %d 条，超出 %d 条不会显示/勾选，请分批查询）\n", cnt, PEND_BATCH_MAX, cnt - PEND_BATCH_MAX);
}

static volatile int g_queryState;   /* 0=空闲 1=运行中 2=完成 */

static void *queryThread(void *arg) {
    char *csv = (char *)arg;
    trace("STEP q.thread.start");
    splitAndQuery(csv);
    trace("STEP q.thread.done");
    free(csv);
    g_queryState = 2;               /* 主线程在 spin，看到这个标志自己刷新 UI */
    return NULL;
}

/* 保留给将来用；当前走主线程 spin 刷新，不再依赖跨线程派发 */
static char g_lastQuery[256];
static char *g_remainBuf;
static size_t g_remainCap;
static int remainEnsure(size_t need) {
    if (need <= g_remainCap) return 1;
    size_t cap = g_remainCap ? g_remainCap : 1048576;
    while (cap < need) cap *= 2;
    char *nb = (char *)realloc(g_remainBuf, cap);
    if (!nb) return 0;
    if (!g_remainBuf) nb[0] = 0;
    g_remainBuf = nb; g_remainCap = cap;
    return 1;
}
static size_t g_remainLen;
static int g_remainN;
static void locateNearestGroup(const char *typed);

/* 查询完成 UI 收尾:同步 spin 路径与超时后异步轮询路径共用,只在主线程跑。
   调用前 g_queryState 必须已是 2(线程写完结果),本函数复位到 0。 */
static void queryFinishUi(void) {
    g_queryState = 0;
    hideLoading();
    logSet(g_queryOut);
    if (g_statusLabel) {
        char t[120];
        if (g_pendingCount > 0 && g_missN > 0)
            snprintf(t, sizeof(t), "查询完成 · %d 条未确认 · %d 个没查到（可能已下架）", g_pendingCount, g_missN);
        else if (g_pendingCount > 0)
            snprintf(t, sizeof(t), "查询完成 · %d 条未确认（还没写入）", g_pendingCount);
        else if (g_missN > 0)
            snprintf(t, sizeof(t), "查询完成 · %d 个名字没查到（可能已下架）", g_missN);
        else snprintf(t, sizeof(t), "查询完成 · 没有可入库的新结果");
        v1(g_statusLabel, "setText:", ns(t));
    }
    pendSelReset();                    /* 新一批候选：全部不勾选，等用户点选 */
    /* 不强制切分区：联网结果已加载进未确认，切过去直接看，不用二次点搜索；
       当前在已入库则自动定位到最近的排序分类 */
    rebuildHomeList();
    if (g_homeTab == 1) locateNearestGroup(g_lastQuery);
    trace("STEP q.ui.done");
}
/* 超时交接后的异步收尾轮询:主线程 performSelector 定时查状态,
   线程真结束才收尾 UI;期间 g_queryState 保持 1,各入口守卫照常挡
   新查询/确认/清空,旧线程不会与新查询双写 g_batch。 */
static void ceQueryPollAction(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_queryState == 1) {
        if (g_actionTarget)
            ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget,
                S("performSelector:withObject:afterDelay:"),
                S("ceQueryPoll:"), NULL, 1.0);
        return;
    }
    if (g_queryState == 2) queryFinishUi();
}
static int ceQueryPollSchedule(void) {
    if (!g_actionTarget) return 0;
    void *cls = object_getClass(g_actionTarget);
    if (!cls) return 0;
    if (!class_getInstanceMethod(cls, S("ceQueryPoll:")))
        class_addMethod(cls, S("ceQueryPoll:"),
                        (void *)ceQueryPollAction, "v24@0:8@16");
    if (!respondsTo(g_actionTarget,
                    "performSelector:withObject:afterDelay:")) return 0;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("ceQueryPoll:"), NULL, 1.0);
    return 1;
}

static void startQuery(const char *csv) {
    if (g_queryState == 1) {
        logSet("正在查询中，等这一批出结果再点\n");
        return;
    }
    size_t len = strlen(csv);
    if (len == 0) return;
    if (len > 262144) {
        char t[160];
        snprintf(t, sizeof(t),
                 "这一批内容太长（%lu 字节，上限 262144），没有查询。请拆成几批再查。\n",
                 (unsigned long)len);
        logSet(t);
        if (g_statusLabel) v1(g_statusLabel, "setText:", ns("内容超限 · 这一批没有查询"));
        return;
    }
    if (g_scanBody) { scanShowLibrary(); newShowTab(0); }  /* 结果进未确认，切到查ID页我的库看 */
    char *copy = (char *)malloc(len + 1);
    if (!copy) return;
    memcpy(copy, csv, len + 1);

    /* 归一中文标点为空格：中文逗号 EF BC 8C、顿号 E3 80 81、中文分号 EF BC 9B（带边界判断防越界） */
    for (size_t i = 0; copy[i]; ) {
        unsigned char b0 = (unsigned char)copy[i];
        int tri = (i + 2 < len) &&
                  ((b0 == 0xEF && copy[i+1] == (char)0xBC &&
                    (copy[i+2] == (char)0x8C || copy[i+2] == (char)0x9B)) ||
                   (b0 == 0xE3 && copy[i+1] == (char)0x80 && copy[i+2] == (char)0x81));
        if (tri) {
            copy[i] = ' '; copy[i+1] = ' '; copy[i+2] = ' '; i += 3;
        } else {
            i++;
        }
    }

    g_queryOut[0] = 0;
    g_queryState = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, queryThread, copy) != 0) {
        free(copy);
        g_queryState = 0;
        logSet("无法启动查询线程\n");
        return;
    }
    pthread_detach(th);

    showLoading();
    logSet("查询中…（128 路并行，期间界面可滚动）\n");
    trace("STEP query.start");

    /* 同步契约保留:导入分批(15 impRunNextBatch)靠 startQuery 返回即
       本批完成推进游标,改纯异步会让下一批覆盖未确认结果,本轮不拆。
       spin 只做 runloop 让出(界面可滚动/可点守卫入口),用真实时钟计
       上限(旧 waited+=0.15 在 runUntilDate 提前返回时虚报超时)。
       硬上限 240s:超时不再无限 spin 冻住调用栈,交异步轮询收尾——
       状态保持 1 不强行解锁,防旧线程与新查询双写 g_batch;轮询在
       线程真结束时跑同一份 queryFinishUi。仅病理慢查询走此路,
       正常批次仍同步返回。 */
    double spinStart = CACurrentMediaTime();
    while (g_queryState == 1 &&
           CACurrentMediaTime() - spinStart < 240.0) {
        id_t until = mD(K("NSDate"), "dateWithTimeIntervalSinceNow:", 0.15);
        v1(m0(K("NSRunLoop"), "currentRunLoop"), "runUntilDate:", until);
    }
    if (g_queryState == 1) {
        crumbLog("startQuery spin 超 240s 交异步轮询收尾 state=1");
        logSet("查询比平时慢，继续在后台等结果…\n");
        if (ceQueryPollSchedule()) return;   /* 轮询接管收尾,不冻主线程 */
        /* 轮询排不上(无 actionTarget)才回退继续 spin,保证结果必达 */
        crumbLog("startQuery 轮询排程失败,回退 spin 等结果");
        while (g_queryState == 1) {
            id_t until2 = mD(K("NSDate"), "dateWithTimeIntervalSinceNow:", 0.15);
            v1(m0(K("NSRunLoop"), "currentRunLoop"), "runUntilDate:", until2);
        }
    }
    queryFinishUi();
}
