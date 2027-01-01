/* ================= 推荐分类 / 搜索 / 我的库（简易官方 App Store） =================
   性能口径：推荐分类与公司系均为随包内置数据本地秒显（官方接口构建期
   整理，运行时不拉榜单）；非国区按区服批量 lookup 校验上架；图标小图
   双缓存后台降采样；共享 NSURLSession 复用连接；搜索防抖+取消旧请求。 */
extern long long atoll(const char *);
extern unsigned long strtoul(const char *, char **, int);
extern double atof(const char *);
extern char *strtok_r(char *, const char *, char **);
extern void *_Block_copy(const void *); extern void _Block_release(const void *);
extern char *strncat(char *, const char *, unsigned long);
typedef struct {
    char tid[24]; char name[200]; char artist[200]; char bid[160];
    char art[700]; char art512[700]; char ver[40]; char url[600];
    char desc[900]; char price[40];
    double rating; long long fsize; int sel; int rank; int hasDetail;
} ScanItem;
#define SCAN_MAX 50
static ScanItem g_searchItems[SCAN_MAX]; static int g_searchN;
static volatile int g_searchLock;
static void searchLock(void) { while (!__sync_bool_compare_and_swap(&g_searchLock, 0, 1)) usleep(200); }
static void searchUnlock(void) { __sync_lock_release(&g_searchLock); }
/* UTF-8安全截断:不切多字节序列尾巴,非法尾字节一并去掉 */
static void copyUtf8Safe(char *dst, size_t cap, const char *src) {
    if (!cap) return;
    src = src ? src : "";
    size_t n = strlen(src);
    if (n >= cap) {
        n = cap - 1;
        /* src[n]是续字节说明切在字中间:退到该字首字节处,n即完整前缀长 */
        while (n > 0 && ((unsigned char)src[n] & 0xC0) == 0x80) n--;
    }
    memcpy(dst, src, n); dst[n] = 0;
}

static ScanItem g_searchRender[SCAN_MAX]; static int g_searchRenderN, g_searchRenderVer = -1;
static volatile int g_searchVer;
static ScanItem g_detailItem;
static int g_detailRegion;   /* 详情条目来源区服，入库按此不按当前区服 */
static volatile int g_detailGen;   /* 每次开/关详情递增，迟到详情不串 App */
typedef struct { char tid[24]; int region, gen; ScanItem item; int ok; } DetailJob;
static void *detailWorker(void *arg);
static const char *kScanRegion[5] = { "cn", "us", "hk", "tw", "jp" };
static const char *kScanRegionName[5] = { "国区", "美区", "港区", "台区", "日区" };
static int g_scanRegion;                 /* 默认 0=国区 */
static int g_scanTab = 2;                /* 1推荐 2搜索 3我的库（公司系已并入搜索页） */
static int g_searchView;                 /* 搜索页中间区：0公司系网格 1搜索结果 2名单扫描 */
static int g_searchMode;                 /* 搜索页签：0当前区服 1五区服合并 */
static id_t g_scanFooter, g_libFilterF;
static void dbPromptShow(const char *title, const char *def, void (^cb)(id_t));
static void dbMenuShow(const char *title, const char **items, int n, void (^cb)(int));
static double g_scanBodyY, g_scanBodyH;
static int g_recCat;                     /* 推荐页当前类目 0..11 */
static int g_searchCoIdx = -2;           /* 搜索页网格选中（切推荐页时保存，回来恢复） */
static id_t g_scanStatus, g_scanHead, g_scanFixed; /* 固定控制区:不随列表滚动 */
static double g_scanFixedH;
static id_t g_scanIndR, g_scanIndT;   /* 区服/页签滑动指示（重建时按 presentation 位置接续） */
static int g_scanSwitchGen, g_scanSwitchLoad, g_scanSwitchFwd;
static double g_scanSoftUntil;   /* ai.db81 子按钮原地切换窗:格子不入场闪 */
static double g_qhStripOff[2] = {-1, -1}; /* 圆环横滑位保位:推荐/公司系 */
static id_t g_scanSearchF, g_detailMask;
static double g_scanCardW;
static volatile int g_scanGen;           /* 页面代次：切区服/关闭递增，迟到结果作废 */
static volatile int g_searchGen, g_companyGen;
static int g_scanShown;                  /* 已渲染行数（分批） */
static int g_searchLoading;
static char g_searchErr[160], g_searchWord[200];
static double scanNow(void) { return CACurrentMediaTime(); } /* ai.audit26 单调零分配,相对时刻全兼容 */
/* ---- 共享 NSURLSession（连接复用）+ 可取消请求登记 ---- */
typedef struct {
    id_t data; volatile int done; volatile int err; int purpose; int gen; id_t task; int status;
    int refs; int abandoned;   /* P3:引用计数(等待方+delegate),超时标记放弃由 delegate 收尾 */
} FastCtx;
static id_t g_fastSession, g_fastDelegate;
static FastCtx *g_fastReg[256]; static volatile int g_fastLock;
static void fastLock(void) { while (!__sync_bool_compare_and_swap(&g_fastLock, 0, 1)) usleep(200); }
static void fastUnlock(void) { __sync_lock_release(&g_fastLock); }
static char g_fastCtxKey;
static void fastDidData(id_t self, SEL_T cmd, id_t sess, id_t task, id_t data) {
    (void)self; (void)cmd; (void)sess;
    id_t v = (id_t)objc_getAssociatedObject(task, &g_fastCtxKey);
    FastCtx *c = v ? (FastCtx *)((void *(*)(id_t, SEL_T))objc_msgSend)(v, S("pointerValue")) : NULL;
    if (!c) return;
    fastLock();   /* P3:append 与等待方读/放弃互斥,NSMutableData 不并发读写 */
    if (!c->abandoned && c->data && data) {
        if (lengthOf(c->data) > 32UL * 1024 * 1024) {   /* 搜索/图标响应封顶,异常大响应不无限积内存 */
            c->err = 1; c->abandoned = 1;
            if (task && respondsTo(task, "cancel")) v0(task, "cancel");
        } else v1(c->data, "appendData:", data);
    }
    fastUnlock();
}
static void fastDidDone(id_t self, SEL_T cmd, id_t sess, id_t task, id_t err) {
    (void)self; (void)cmd; (void)sess;
    id_t v = (id_t)objc_getAssociatedObject(task, &g_fastCtxKey);
    FastCtx *c = v ? (FastCtx *)((void *(*)(id_t, SEL_T))objc_msgSend)(v, S("pointerValue")) : NULL;
    if (!c) return;
    id_t resp = task && respondsTo(task, "response") ? m0(task, "response") : NULL;
    int status = resp && respondsTo(resp, "statusCode") ? (int)mLL(resp, "statusCode") : 0;
    fastLock();
    c->status = status;
    if (err || (status && status != 200)) c->err = 1;   /* 非200按失败,不拿错误页当数据 */
    c->done = 1;
    if (--c->refs == 0) {   /* 等待方已超时放弃:delegate 收尾释放,不泄漏 */
        id_t d = c->data, t = c->task;
        fastUnlock();
        if (d) v0(d, "release");
        if (t) v0(t, "release");
        free(c);
        return;
    }
    fastUnlock();
}
static void fastSessionInit(void);
static id_t fastSession(void) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, fastSessionInit);   /* 五区预热多工人并发首调防类注册竞态 */
    return g_fastSession;
}
static void fastSessionInit(void) {
    if (!K("NSURLSession")) return;
    void *cls = objc_allocateClassPair(C("NSObject"), "CEFastDelegate", 0);
    if (!cls) cls = objc_getClass("CEFastDelegate");   /* 已注册过则复用，不让 delegate 为空 */
    if (cls) {
        class_addMethod(cls, S("URLSession:dataTask:didReceiveData:"), (void *)fastDidData, "v40@0:8@16@24@32");
        class_addMethod(cls, S("URLSession:task:didCompleteWithError:"), (void *)fastDidDone, "v40@0:8@16@24@32");
        objc_registerClassPair(cls);
        g_fastDelegate = m0(m0((id_t)cls, "alloc"), "init");
    }
    id_t cfg = m0(K("NSURLSessionConfiguration"), "defaultSessionConfiguration");
    if (cfg) {
        v1Long(cfg, "setHTTPMaximumConnectionsPerHost:", 64);   /* 图标32路+搜索/详情并发,mzstatic CDN小图 */
        {   /* VPN分流:本session只跑苹果请求(搜索/公司系/图标/lookup),
               空代理字典直连不走代理;Muse WKWebView不经此session。 */
            id_t empty = m0(K("NSDictionary"), "dictionary");
            if (empty) v1(cfg, "setConnectionProxyDictionary:", empty);
        }
        if (K("NSURLCache") && respondsTo(m0(K("NSURLCache"), "alloc"), "initWithMemoryCapacity:diskCapacity:directoryURL:")) { id_t uc = ((id_t(*)(id_t,SEL_T,unsigned long,unsigned long,id_t))objc_msgSend)(m0(K("NSURLCache"),"alloc"), S("initWithMemoryCapacity:diskCapacity:directoryURL:"), 32UL*1024*1024, 256UL*1024*1024, NULL); if (uc) { v1(cfg, "setURLCache:", uc); v0(uc, "release"); } } /* ai.audit26 图标/搜索缓存 */
        mD(cfg, "setTimeoutIntervalForRequest:", 5.0);
        mD(cfg, "setTimeoutIntervalForResource:", 20.0);
    }
    if (cfg && g_fastDelegate)
        g_fastSession = ((id_t(*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(
            K("NSURLSession"), S("sessionWithConfiguration:delegate:delegateQueue:"),
            cfg, g_fastDelegate, NULL);
    if (g_fastSession) v0(g_fastSession, "retain");
}
/* purpose: 2搜索 3公司扫描 4图标 5lookup/详情 */
static id_t httpGetSync200(const char *urlStr) {
    int code = 0;
    id_t d = httpGetSyncStatus(urlStr, &code);
    if (d && code && code != 200) { v0(d, "release"); return NULL; }
    return d;
}
static id_t httpGetFastT(const char *urlStr, int purpose, int gen, double timeoutSec) {
    id_t sess = fastSession();
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlStr));
    if (!sess || !url) return httpGetSync200(urlStr);
    id_t req = ((id_t(*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"), S("requestWithURL:cachePolicy:timeoutInterval:"), url, 0UL, timeoutSec);
    if (!req) return NULL;
    FastCtx *c = (FastCtx *)calloc(1, sizeof(FastCtx));
    if (!c) return httpGetSync200(urlStr);
    c->data = m0(m0(K("NSMutableData"), "alloc"), "init");
    c->purpose = purpose; c->gen = gen; c->refs = 2;   /* 等待方 + delegate */
    id_t task = m1(sess, "dataTaskWithRequest:", req);
    if (!task) { if (c->data) v0(c->data, "release"); free(c); return NULL; }
    c->task = task; v0(task, "retain");   /* 登记表持有，fastCancel 不碰野指针 */
    id_t val = ((id_t(*)(id_t, SEL_T, void *))objc_msgSend)(K("NSValue"), S("valueWithPointer:"), c);
    objc_setAssociatedObject(task, &g_fastCtxKey, val, 1UL);
    fastLock();
    for (int i = 0; i < 256; i++) if (!g_fastReg[i]) { g_fastReg[i] = c; break; }
    fastUnlock();
    v0(task, "resume");
    double t0 = scanNow();
    while (!c->done && scanNow() - t0 < timeoutSec + 2.0) usleep(3000);
    fastLock();
    for (int i = 0; i < 256; i++) if (g_fastReg[i] == c) g_fastReg[i] = NULL;
    int done = c->done, err = c->err;
    id_t cdata = c->data, ctask = c->task;
    if (!done) { c->abandoned = 1; if (ctask) v0(ctask, "retain"); }   /* 锁内retain,锁外cancel不碰可能被delegate释放的task */
    int last = (--c->refs == 0);
    fastUnlock();
    if (!done) {
        if (ctask) { v0(ctask, "cancel"); v0(ctask, "release"); }
        if (last) {   /* 理论上 delegate 还持一引用;兜底防泄漏 */
            if (cdata) v0(cdata, "release");
            if (ctask) v0(ctask, "release");
            free(c);
        }
        return NULL;
    }
    id_t out = (cdata && lengthOf(cdata) > 0) ? cdata : NULL;
    if (err) out = NULL;     /* 取消/网络错误：半截 data 不交出，防半截图标进缓存 */
    if (!out && cdata) v0(cdata, "release");
    if (ctask) v0(ctask, "release");
    free(c);
    return out;   /* retained:调用方用完必须 release */
}
static id_t httpGetFast(const char *urlStr, int purpose, int gen) {
    return httpGetFastT(urlStr, purpose, gen, 5.0);
}
static void fastCancel(int purpose) {   /* purpose=0 全部 */
    id_t tasks[256]; int n = 0;
    fastLock();
    for (int i = 0; i < 256; i++)
        if (g_fastReg[i] && (purpose == 0 || g_fastReg[i]->purpose == purpose)) {
            tasks[n] = g_fastReg[i]->task;
            if (tasks[n]) v0(tasks[n], "retain");
            n++;
        }
    fastUnlock();
    for (int i = 0; i < n; i++) if (tasks[i]) { v0(tasks[i], "cancel"); v0(tasks[i], "release"); }
}
static volatile int g_iconTickPendingCo, g_iconTickPendingScan;
static void scanMainTick(const char *sel) {
    /* 图标回调合并：worker 逐个完成逐个派发曾同秒刷几百次主线程回调
       （日志 #453-#508），每回调全量填图+同步写日志，压垮主线程致 sig11。
       同类待处理只留一个，handler 入口清标记。 */
    if (sel && strcmp(sel, "doCoIcons") == 0) {
        if (!__sync_bool_compare_and_swap(&g_iconTickPendingCo, 0, 1)) return;
    } else if (sel && strcmp(sel, "doScanIcons") == 0) {
        if (!__sync_bool_compare_and_swap(&g_iconTickPendingScan, 0, 1)) return;
    }
    /* 按钮延迟排查:图标回调派发不再同步写日志(逐图标一条堵主线程抢锁) */
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:", S(sel), NULL, 0);
}
/* ---- 未确认合并 pend512:512路并行预检+一次落批,不再一条一条写入 ----
   13:07真机点「加入未确认」卡一会儿。旧搜索/名单路径逐条调
   scanMergePending:每条都 loadDbEntries 重读整库文件+pendLoad 重解析
   整个 g_batch+strlen 全缓冲+勾选 O(pend*sel) 恢复,200条就是200遍。
   公司系 coAddSelected 虽已拼批,点完又同步 rebuildHomeList 整表建行
   +scanRenderBody 整页重建(各再读一遍库),卡主要在这。
   现三条路径共用本引擎:主线程只读库/未确认各一次并建哈希;
   最多512路 pthread 并行做已入库/已在未确认判重+行格式化(每路只写
   自己槽位,选中几条开几路,不开空线程);主线程按原顺序一次提交进
   g_batch 并直 append 未确认数组(不重解析、不动已有勾选),同批重复
   首条胜出与旧口径一致。512路不直接并行写 g_batch:同缓冲并发写必
   乱序/覆盖,提交段只是 memcpy,串行才是对的。 */
#define PEND_ADD_LANES 512
static int g_pendHashN;   /* 动态:> (已有+本批)*2,防满表死循环 */
typedef struct {
    ScanItem *it;
    int verdict;          /* 0候选 1已入库 2已在未确认 3空bid */
    int lineLen;
    char line[1100];   /* 长名+长bid+开发商整行不丢 */
    char nm[200];
} PendAddSlot;
/* 逐条终态(38 addPending 回 accepted/rejected 列表用):
   0已加入 1已入库 2已在未确认(含同批重复) 3容量/长行/空bid拒绝。
   只在主线程提交段写,调用方在 pendAddBatch512 返回后按下标读。 */
static int *g_pendAddVerdict;
static int g_pendAddVerdictN;
typedef struct {
    PendAddSlot *slots; int n; const char *region;
    int *pendHash;        /* bid+区服哈希 -> pend下标+1,只读 */
    volatile int next;
} PendAddJob;
static unsigned pendHashOf(const char *bid, const char *region) {
    unsigned h = 5381;
    for (const unsigned char *q = (const unsigned char *)bid; *q; q++) {
        unsigned c = *q; if (c >= 'A' && c <= 'Z') c += 32;
        h = h * 33u + c;
    }
    h = h * 33u + '|';
    for (const unsigned char *q = (const unsigned char *)region; *q; q++)
        h = h * 33u + *q;
    return h & (unsigned)(g_pendHashN - 1);
}
static int pendHashHas(int *hash, const char *bid, const char *region) {
    unsigned h = pendHashOf(bid, region);
    while (hash[h]) {
        int i = hash[h] - 1;
        if (i < g_pendN && strEqNoCase(g_pendBid[i], bid) &&
            !strcmp(g_pendRegion[i], region)) return 1;
        h = (h + 1) & (unsigned)(g_pendHashN - 1);
    }
    return 0;
}
static void *pendAddWorker(void *arg) {
    PendAddJob *j = (PendAddJob *)arg;
    for (;;) {
        int i = __sync_fetch_and_add(&j->next, 1);
        if (i >= j->n) break;
        PendAddSlot *sl = &j->slots[i];
        ScanItem *it = sl->it;
        if (!it || !it->bid[0]) { sl->verdict = 3; continue; }
        if (dbHasBidRegion(it->bid, j->region)) { sl->verdict = 1; continue; }
        if (pendHashHas(j->pendHash, it->bid, j->region)) { sl->verdict = 2; continue; }
        char art[200], ver[40];
        copyUtf8Safe(sl->nm, sizeof(sl->nm), it->name);
        copyUtf8Safe(art, sizeof(art), it->artist[0] ? it->artist : "-");
        snprintf(ver, sizeof(ver), "%s", it->ver[0] ? it->ver : "-");
        for (char *q = sl->nm; *q; q++) if (*q == '\t' || *q == '\n' || *q == '\r') *q = ' ';
        for (char *q = art; *q; q++) if (*q == '\t' || *q == '\n' || *q == '\r') *q = ' ';
        int w = snprintf(sl->line, sizeof(sl->line), "%s\t%s\t%s\t%s\t%s\t100\t%s\n",
                         sl->nm, it->bid, sl->nm, art, ver, j->region);
        if (w <= 0 || w >= (int)sizeof(sl->line)) { sl->verdict = 3; continue; }
        sl->lineLen = w; sl->verdict = 0;
    }
    return NULL;
}
/* 一次落批:added/dupLib/dupPend/full 累加计数;返回本批新增数 */
static int pendAddBatch512(ScanItem **items, int n, const char *region,
                           int *added, int *dupLib, int *dupPend, int *full) {
    g_pendAddVerdictN = 0;
    if (!items || n <= 0 || !region) return 0;
    if (n > PEND_BATCH_MAX) n = PEND_BATCH_MAX;   /* 单批5000,多批累积无总上限 */
    { int *nv = (int *)realloc(g_pendAddVerdict, (size_t)n * sizeof(int));
      if (!nv) { if (full) (*full) += n; return 0; } g_pendAddVerdict = nv; }
    for (int i = 0; i < n; i++) g_pendAddVerdict[i] = 3;
    g_pendAddVerdictN = n;
    loadDbEntries(); pendLoad();   /* 全批只读一次,不逐条重读 pend512 */
    PendAddSlot *slots = (PendAddSlot *)calloc((size_t)n, sizeof(PendAddSlot));
    g_pendHashN = 4096;
    while (g_pendHashN < (g_pendN + n) * 2 + 16) g_pendHashN *= 2;
    if (!pendEnsureCap(g_pendN + n)) { if (full) (*full) += n; return 0; }
    int *pendHash = (int *)calloc((size_t)g_pendHashN, sizeof(int));
    if (!slots || !pendHash) { free(slots); free(pendHash); if (full) (*full) += n; return 0; }
    for (int i = 0; i < n; i++) slots[i].it = items[i];
    for (int i = 0; i < g_pendN; i++) {
        unsigned h = pendHashOf(g_pendBid[i], g_pendRegion[i]);
        while (pendHash[h]) h = (h + 1) & (unsigned)(g_pendHashN - 1);
        pendHash[h] = i + 1;
    }
    PendAddJob job; job.slots = slots; job.n = n; job.region = region;
    job.pendHash = pendHash; job.next = 0;
    int lanes = n < PEND_ADD_LANES ? n : PEND_ADD_LANES;   /* 512路拉满,选中几条开几路 */
    unsigned long ths[PEND_ADD_LANES]; int made = 0;
    for (int w = 0; w < lanes; w++) {
        ths[w] = 0;
        if (pthread_create(&ths[w], NULL, pendAddWorker, &job) == 0) made++;
    }
    if (made == 0) pendAddWorker(&job);   /* 线程全建不出时主线程兜底跑同一队列 */
    for (int w = 0; w < lanes; w++) if (ths[w]) pthread_join(ths[w], NULL);
    /* 主线程按原顺序一次提交:同批重复首条胜出,已有勾选原地不动 */
    int basePendN = g_pendN, batchAdded = 0;
    size_t cur = g_pendingLen;
    if (!g_batch || cur >= g_batchCap || g_batch[cur] != 0) cur = g_batch ? strlen(g_batch) : 0;
    if (cur > 0 && g_batch[cur - 1] != '\n' && batchEnsure(cur + 2)) {
        g_batch[cur++] = '\n'; g_batch[cur] = 0;
    }
    /* 同批判重哈希:借 pendHash 继续登记新条(下标指向直append的槽位) */
    for (int i = 0; i < n; i++) {
        PendAddSlot *sl = &slots[i];
        if (sl->verdict == 1) { g_pendAddVerdict[i] = 1; if (dupLib) (*dupLib)++; continue; }
        if (sl->verdict == 2) { g_pendAddVerdict[i] = 2; if (dupPend) (*dupPend)++; continue; }
        if (sl->verdict != 0) { g_pendAddVerdict[i] = 3; if (full) (*full)++; continue; }   /* 长行/空bid明示计数不静默丢 */
        if (pendHashHas(pendHash, sl->it->bid, region)) {
            g_pendAddVerdict[i] = 2;
            if (dupPend) (*dupPend)++; continue;   /* 同批后到重复 */
        }
        if (!batchEnsure(cur + (size_t)sl->lineLen + 1)) {
            g_pendAddVerdict[i] = 3;
            if (full) (*full)++; continue;
        }
        g_pendAddVerdict[i] = 0;
        memcpy(g_batch + cur, sl->line, (size_t)sl->lineLen);
        cur += (size_t)sl->lineLen; g_batch[cur] = 0;
        int gi = g_pendN;   /* 直append未确认数组,不再pendLoad重解析整批 */
        copyUtf8Safe(g_pendNm[gi], sizeof(g_pendNm[0]), sl->nm);
        copyUtf8Safe(g_pendBid[gi], sizeof(g_pendBid[0]), sl->it->bid);
        copyUtf8Safe(g_pendShop[gi], sizeof(g_pendShop[0]), sl->nm);
        snprintf(g_pendRegion[gi], sizeof(g_pendRegion[0]), "%s", region);
        copyUtf8Safe(g_pendRow[gi], sizeof(g_pendRow[0]), sl->line);
        g_pendSel[gi] = 0; g_pendDup[gi] = 0;
        g_pendN++; batchAdded++;
        { unsigned h = pendHashOf(g_pendBid[gi], region);
          while (pendHash[h]) h = (h + 1) & (unsigned)(g_pendHashN - 1);
          pendHash[h] = gi + 1; }
    }
    (void)basePendN;
    g_pendingLen = cur;
    g_pendingCount = g_pendN;
    if (batchAdded > 0) pendPersist();   /* 加入未确认同步落盘 */
    if (added) (*added) += batchAdded;
    crumbLog("加入未确认512路 n=%d lanes=%d added=%d pend512", n, lanes, batchAdded);
    free(slots); free(pendHash);
    return batchAdded;
}
/* ---- 公司系预置（只写名字，ID 走官方搜索+开发商校验） ---- */
typedef struct { const char *name; const char *keys; const char *apps; } Company;
static const Company kCompanies[] = {
    {"腾讯系", "腾讯|tencent|wechat|qq|酷狗|酷我",
     "微信|QQ|QQ音乐|腾讯视频|王者荣耀|和平精英|企业微信|腾讯会议|微信读书|微视|腾讯新闻|腾讯地图|QQ邮箱|全民K歌|酷狗音乐|酷我音乐|腾讯文档|腾讯动漫|腾讯体育|QQ浏览器|腾讯课堂|微众银行|腾讯自选股|腾讯加速器"},
    {"阿里系", "阿里|alibaba|淘宝|支付宝|蚂蚁|ant|菜鸟|高德|饿了么|优酷|钉钉|夸克|闲鱼|飞猪|盒马|uc",
     "支付宝|淘宝|天猫|闲鱼|钉钉|高德地图|饿了么|优酷|夸克浏览器|菜鸟|飞猪旅行|盒马|淘特|1688|阿里云|UC浏览器"},
    {"字节系", "字节|bytedance|抖音|今日头条|西瓜|飞书|懂车帝|番茄|脸萌|春田|汽水|皮皮虾|轻颜",
     "抖音|今日头条|西瓜视频|飞书|懂车帝|番茄免费小说|抖音极速版|剪映|汽水音乐|豆包|皮皮虾|轻颜相机|Faceu激萌|悟空浏览器"},
    {"百度系", "百度|baidu|爱奇艺|iqiyi",
     "百度|百度地图|百度网盘|百度贴吧|百度翻译|爱奇艺|百度输入法|百度文库|百度知道|百度百科|好看视频|百度极速版|全民小视频|百度健康"},
    {"网易系", "网易|netease|有道|youdao",
     "网易云音乐|网易邮箱大师|有道词典|网易新闻|网易严选|梦幻西游|大话西游|阴阳师|第五人格|荒野行动|明日之后|网易大神|有道翻译官|网易LOFTER|逆水寒手游"},
    {"美团系", "美团|meituan|三快|sankuai|大众点评|dianping|猫眼",
     "美团|大众点评|美团外卖|美团单车|美团打车|猫眼|美团优选|小象超市|美团商家版|美团外卖商家版|美团配送|大众点评商家版"},
    {"京东系", "京东|jingdong|jd",
     "京东|京东金融|京东到家|京东健康|京东物流|京东企业购|京喜|京东读书|京东拍拍|京东云|京东科技"},
    {"拼多多系", "拼多多|pinduoduo|多多|temu|快团团",
     "拼多多|多多买菜|多多视频|Temu|快团团"},
    {"快手系", "快手|kuaishou|kwai|一甜",
     "快手|快手极速版|快影|一甜相机|快手商家版|快手直播伴侣"},
    {"哔哩哔哩系", "哔哩|bilibili|danmaku",
     "哔哩哔哩|哔哩哔哩漫画|必剪|哔哩哔哩直播姬"},
    {"小米系", "小米|xiaomi",
     "小米商城|米家|小米运动健康|小米穿戴|小米视频|小米音乐|小米浏览器|小米钱包|小米社区|小爱音箱|小米有品|小米计算器"},
    {"华为系", "华为|huawei",
     "华为商城|我的华为|华为运动健康|华为云空间|华为视频|华为音乐|华为钱包|华为阅读|华为浏览器|华为生活"},
};
#define COMPANY_N (int)(sizeof(kCompanies) / sizeof(kCompanies[0]))
static int artistKeyHit(const char *hay, const char *key) {
    if (!hay || !key || !key[0]) return 0;
    size_t kl = strlen(key);
    int ascii = 1;
    for (size_t i = 0; i < kl; i++) if ((unsigned char)key[i] >= 0x80) ascii = 0;
    if (!ascii || kl > 3) return strcasestr(hay, key) != NULL;
    /* 短ASCII键(qq/uc/jd/ant)须词边界,防子串误认开发商 */
    for (const char *p = hay; (p = strcasestr(p, key)) != NULL; p++) {
        int beforeOk = p == hay || !(((p[-1] >= 'a' && p[-1] <= 'z') ||
                                     (p[-1] >= 'A' && p[-1] <= 'Z') ||
                                     (p[-1] >= '0' && p[-1] <= '9')));
        char after = p[kl];
        int afterOk = !after || !(((after >= 'a' && after <= 'z') ||
                                   (after >= 'A' && after <= 'Z') ||
                                   (after >= '0' && after <= '9')));
        if (beforeOk && afterOk) return 1;
    }
    return 0;
}
static int artistMatches(const char *keys, const char *artist, const char *seller) {
    char buf[512]; snprintf(buf, sizeof(buf), "%s|%s", keys, "");
    char *save = buf;
    for (char *tok = buf; ; tok++) {
        if (*tok == '|' || *tok == 0) {
            int last = (*tok == 0); *tok = 0;
            if (save[0] && (artistKeyHit(artist, save) || artistKeyHit(seller, save))) return 1;
            if (last) break;
            save = tok + 1;
        }
    }
    return 0;
}
static void fillFromSearchItem(id_t it, ScanItem *s) {
    memset(s, 0, sizeof(*s));
    id_t tid = m1(it, "objectForKey:", ns("trackId"));
    if (tid && (isKindOf(tid, "NSNumber") || isKindOf(tid, "NSString")))
        snprintf(s->tid, sizeof(s->tid), "%lld", mLL(tid, "longLongValue"));
    copyUtf8Safe(s->name, sizeof(s->name), utf8(m1(it, "objectForKey:", ns("trackName"))));
    copyUtf8Safe(s->artist, sizeof(s->artist), utf8(m1(it, "objectForKey:", ns("artistName"))));
    const char *seller = utf8(m1(it, "objectForKey:", ns("sellerName")));
    if (!s->artist[0] && seller[0]) copyUtf8Safe(s->artist, sizeof(s->artist), seller);
    copyUtf8Safe(s->bid, sizeof(s->bid), utf8(m1(it, "objectForKey:", ns("bundleId"))));
    copyUtf8Safe(s->art, sizeof(s->art), utf8(m1(it, "objectForKey:", ns("artworkUrl100"))));
    copyUtf8Safe(s->art512, sizeof(s->art512), utf8(m1(it, "objectForKey:", ns("artworkUrl512"))));
    copyUtf8Safe(s->ver, sizeof(s->ver), utf8(m1(it, "objectForKey:", ns("version"))));
    copyUtf8Safe(s->url, sizeof(s->url), utf8(m1(it, "objectForKey:", ns("trackViewUrl"))));
    copyUtf8Safe(s->desc, sizeof(s->desc), utf8(m1(it, "objectForKey:", ns("description"))));
    copyUtf8Safe(s->price, sizeof(s->price), utf8(m1(it, "objectForKey:", ns("formattedPrice"))));
    id_t rt = m1(it, "objectForKey:", ns("averageUserRating"));
    if (rt && (isKindOf(rt, "NSNumber") || isKindOf(rt, "NSString")))
        s->rating = ((double(*)(id_t, SEL_T))objc_msgSend)(rt, S("doubleValue"));
    id_t fs = m1(it, "objectForKey:", ns("fileSizeBytes"));
    if (fs && isKindOf(fs, "NSNumber")) s->fsize = mLL(fs, "longLongValue");
    else s->fsize = atoll(utf8(fs));
    s->hasDetail = 1;
}
/* 公司扫描：32 路工人，逐个流式回填主线程合并进未确认 */
#define SCAN_NAME_MAX 384
static char g_scanNames[SCAN_NAME_MAX][120];
static ScanItem g_scanFound[SCAN_NAME_MAX];
static volatile int g_scanState[SCAN_NAME_MAX]; /* 0待 1找到 2未找到 3已合并 4网络失败可重试 */
static volatile int g_companyNext, g_companyDone, g_companyTotal, g_companyRunning;
static volatile int g_companyCancel;
static volatile int g_companyAlive;   /* 在途工人计数：取消后排空前禁止新扫描重写全局数组 */
static int g_companyRegion, g_addedN, g_dupLibN, g_dupPendN, g_notFoundN;
static char g_scanTitle[80]; static char g_scanKeys[512];
static char g_companySummary[260];
static void *companyWorker(void *arg) {
    (void)arg;
    int myGen = g_companyGen;
    for (;;) {
        if (g_companyCancel || myGen != g_companyGen) break;
        int i = __sync_fetch_and_add(&g_companyNext, 1);
        if (i >= g_companyTotal) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        char enc[400], url[900];
        urlEncode(g_scanNames[i], enc, sizeof(enc));
        snprintf(url, sizeof(url),
                 "https://itunes.apple.com/search?term=%s&country=%s&media=software&entity=software&limit=8",
                 enc, kScanRegion[g_companyRegion]);
        id_t data = httpGetFast(url, 3, g_companyGen);
        int found = 0, netFail = !data;
        if (data && !g_companyCancel) {
            id_t root = jsonFromData(data);
            id_t arr = root ? m1(root, "objectForKey:", ns("results")) : NULL;
            if (!arr || !isKindOf(arr, "NSArray")) netFail = 1;   /* 坏响应=网络失败,不算未找到 */
            if (arr && isKindOf(arr, "NSArray")) {
                int best = -1, bestScore = -1; ScanItem bestItem;
                for (unsigned long k = 0; k < countOf(arr) && k < 8; k++) {
                    id_t it = atIndex(arr, k);
                    if (!it || !isKindOf(it, "NSDictionary")) continue;
                    const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                    const char *tn = utf8(m1(it, "objectForKey:", ns("trackName")));
                    const char *ar = utf8(m1(it, "objectForKey:", ns("artistName")));
                    const char *sl = utf8(m1(it, "objectForKey:", ns("sellerName")));
                    if (!bid[0]) continue;
                    if (g_scanKeys[0] && !artistMatches(g_scanKeys, ar, sl)) continue; /* 公司系校验开发商；粘贴名单不校验 */
                    int sc = scoreOf(g_scanNames[i], tn, sl, bid);
                    /* 名字边界:查询名只是更长App名前缀(微信->微信读书)不冒充,
                       后缀须分隔符或常见版本词才算同App */
                    { size_t ql = strlen(g_scanNames[i]);
                      if (ql >= 3 && strncmp(tn, g_scanNames[i], ql) == 0 && tn[ql]) {
                          const char *suf = tn + ql;
                          int sep = suf[0] == ' ' || suf[0] == '-' || suf[0] == '(' ||
                                    suf[0] == ':' || strncmp(suf, "极速版", 9) == 0 ||
                                    strncmp(suf, "HD", 2) == 0 || strncmp(suf, "Lite", 4) == 0;
                          if (!sep && sc > 54) sc = 54;
                      } }
                    if (sc > bestScore) { bestScore = sc; best = (int)k; fillFromSearchItem(it, &bestItem); }
                }
                if (best >= 0 && bestScore >= 55) { g_scanFound[i] = bestItem; found = 1; }
            }
        }
        if (data) v0(data, "release");
        if (pool) v0(pool, "drain");
        if (myGen != g_companyGen) break;   /* 已取消并开了新一轮，旧结果不写 */
        __sync_synchronize();               /* found item 写完再发布 state，主线程读不撕裂 */
        g_scanState[i] = found ? 1 : (netFail ? 4 : 2);
        __sync_fetch_and_add(&g_companyDone, 1);
        scanMainTick("doScanTick");
    }
    if (__sync_sub_and_fetch(&g_companyAlive, 1) == 0) scanMainTick("doScanTick");
    return NULL;
}
static void scanStartNames(char names[][120], int n, const char *title, const char *keys) {
    if (g_companyRunning || g_companyAlive > 0 || n <= 0) return;
    if (n > SCAN_NAME_MAX) n = SCAN_NAME_MAX;
    g_companyRegion = g_scanRegion;
    g_companyCancel = 0; g_companyGen++;
    g_addedN = g_dupLibN = g_dupPendN = g_notFoundN = 0;
    g_companySummary[0] = 0;
    snprintf(g_scanTitle, sizeof(g_scanTitle), "%s", title ? title : "扫描");
    snprintf(g_scanKeys, sizeof(g_scanKeys), "%s", keys ? keys : "");
    for (int i = 0; i < n; i++) { snprintf(g_scanNames[i], 120, "%s", names[i]); g_scanState[i] = 0; }
    g_companyTotal = n; g_companyNext = 0; g_companyDone = 0; g_companyRunning = 1;
    int workers = n < 32 ? n : 32;   /* 本机实测 32 路无失败 */
    g_companyAlive = workers;
    for (int w = 0; w < workers; w++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, companyWorker, NULL) == 0) pthread_detach(th);
        else if (__sync_sub_and_fetch(&g_companyAlive, 1) == 0) scanMainTick("doScanTick");
    }
}
/* ---- 搜索：防抖 + 取消旧请求，只认最新 ---- */
typedef struct { char word[200]; int region, gen; } SearchJob;
static void *searchWorker(void *arg) {
    SearchJob *j = (SearchJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    char enc[600], url[1000];
    urlEncode(j->word, enc, sizeof(enc));
    snprintf(url, sizeof(url),
             "https://itunes.apple.com/search?term=%s&country=%s&media=software&entity=software&limit=30",
             enc, kScanRegion[j->region]);
    id_t data = httpGetFast(url, 2, j->gen);
    crumbLog("搜索网络返回 gen=%d cur=%d bytes=%d", j->gen, g_searchGen,
             data ? (int)lengthOf(data) : 0);
    if (j->gen == g_searchGen) {
        int n = 0;
        ScanItem *tmpItems = (ScanItem *)calloc(SCAN_MAX, sizeof(ScanItem));   /* 每工人独立堆缓冲，旧 static 多工人互踩 */
        if (!tmpItems) { if (pool) v0(pool, "drain"); free(j); return NULL; }
        id_t root = data ? jsonFromData(data) : NULL;
        id_t arr = root ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (arr && isKindOf(arr, "NSArray")) {
            for (unsigned long k = 0; k < countOf(arr) && n < SCAN_MAX; k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                fillFromSearchItem(it, &tmpItems[n]);
                if (tmpItems[n].bid[0]) { tmpItems[n].rank = n + 1; n++; }
            }
            searchLock();
            if (j->gen == g_searchGen) {   /* 锁内核代次+发布，迟到结果丢弃不撕裂 */
                memcpy(g_searchItems, tmpItems, sizeof(ScanItem) * (size_t)n);
                g_searchN = n; g_searchVer++;
                if (n == 0) snprintf(g_searchErr, sizeof(g_searchErr), "该区服没搜到，换个写法或换区服试试。");
                g_searchLoading = 0;
            }
            searchUnlock();
        } else {
            searchLock();
            if (j->gen == g_searchGen) {
                g_searchN = 0; g_searchVer++;
                snprintf(g_searchErr, sizeof(g_searchErr), "搜索失败（网络超时或被限流），稍后重试。");
                g_searchLoading = 0;
            }
            searchUnlock();
        }
        free(tmpItems);
        crumbLog("搜索结果发布 gen=%d cur=%d n=%d", j->gen, g_searchGen, g_searchN);
        if (j->gen == g_searchGen) scanMainTick("doScanRefresh");
    }
    if (data) v0(data, "release");
    if (pool) v0(pool, "drain");
    free(j);
    return NULL;
}
static void searchFire(void) {
    char word[200] = {0};
    if (g_scanSearchF) snprintf(word, sizeof(word), "%s", utf8(m0(g_scanSearchF, "text")));
    char *ws = word;
    while (*ws == ' ' || *ws == '\t') ws++;
    if (ws != word) memmove(word, ws, strlen(ws) + 1);
    size_t wl = strlen(word);
    while (wl > 0 && (word[wl-1] == ' ' || word[wl-1] == '\t')) word[--wl] = 0;
    if (!word[0]) { showNotice("还没输入", "输入 App 名字再搜索。", 2); return; }
    crumbLog("searchFire 入口 len=%d region=%d view=%d", (int)strlen(word), g_scanRegion, g_searchView);
    dismissKeyboard();
    /* 收键盘可能触发 editingChanged 重新排入0.45秒防抖,显式搜索后必须再取消一次,
       否则0.45秒后二次 searchFire+整页重渲染与首轮结果/图标回填撞车 */
    if (g_actionTarget && K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doScanSearchFire"), NULL);
    snprintf(g_searchWord, sizeof(g_searchWord), "%s", word);
    fastCancel(2);   /* 取消旧搜索请求 */
    SearchJob *j = (SearchJob *)calloc(1, sizeof(SearchJob));
    if (!j) return;
    snprintf(j->word, sizeof(j->word), "%s", word);
    j->region = g_scanRegion;
    searchLock();
    j->gen = ++g_searchGen;
    g_searchLoading = 1; g_searchErr[0] = 0; g_searchN = 0; g_searchVer++;
    searchUnlock();
    crumbLog("搜索发起 gen=%d region=%d len=%d", j->gen, j->region, (int)strlen(word));
    unsigned long th = 0;
    if (pthread_create(&th, NULL, searchWorker, j) == 0) pthread_detach(th);
    else { g_searchLoading = 0; snprintf(g_searchErr, sizeof(g_searchErr), "搜索没启动起来，再点一次。"); free(j); }
}
/* ---- 图标：小图磁盘缓存 + 后台下载，行序优先（可见行先） ---- */
#define FOUND_SHOW_MAX 60
static id_t g_scanIconViews[SCAN_MAX + FOUND_SHOW_MAX];
static char g_scanIconTid[SCAN_MAX + FOUND_SHOW_MAX][24];
static char g_scanIconBid[SCAN_MAX + FOUND_SHOW_MAX][160];
static int g_foundView[FOUND_SHOW_MAX]; static int g_foundViewN; /* 名单显示序->g_scanFound 下标 */
static volatile int g_scanIconGen;
static void scanIconPath(const char *tid, char *out, size_t cap) {
    iconCacheInit();
    char key[40]; snprintf(key, sizeof(key), "store-%s", tid);
    iconCachePath(key, out, cap);
}
/* 统一图标缓存：trackId(store-<tid>) 与 BundleID(<bid>) 双键互通（合 2.1 修复）。
   公司系/推荐缓存过的图，搜索/名单/我的库按 bid 直接命中，反之亦然；下载双写。 */
static int iconUnifiedPath(const char *tid, const char *bid, char *out, size_t cap) {
    if (bid && bid[0] && sysIconIndex(bid) >= 0 && sysIconPathForBid(bid, out, cap)) return 1;
    if (tid && tid[0]) { scanIconPath(tid, out, cap); if (fileOk(out)) return 1; }
    if (bid && bid[0]) { iconCacheInit(); iconCachePath(bid, out, cap); if (fileOk(out)) return 1; }
    if (bid && bid[0]) { sysIconCachePath(bid, out, cap); if (fileOk(out)) return 1; }
    return 0;
}
static void iconUnifiedWarmSize(const char *tid, const char *bid, double size) {
    char p[MAX_PATH];
    if (!iconUnifiedPath(tid, bid, p, sizeof(p))) return;
    if (tid && tid[0] && bid && bid[0] && sysIconIndex(bid) < 0) {
        char tp[MAX_PATH], bp[MAX_PATH];
        scanIconPath(tid, tp, sizeof(tp));
        iconCacheInit(); iconCachePath(bid, bp, sizeof(bp));
        const char *src = fileOk(tp) ? tp : (fileOk(bp) ? bp : NULL);
        const char *dst = src == tp ? bp : tp;
        if (src && !fileOk(dst)) {
            id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(src));
            if (data && lengthOf(data) > 100) {
                const void *bb = ((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
                if (bb) saveBytes(dst, (const char *)bb, (size_t)lengthOf(data));
            }
        }
    }
    id_t w1 = rowThumb(p, size > 0 ? size : 46.0); if (w1) v0(w1, "release");
    /* 同步暖我的库42档:搜索搜到的图进未确认列表直接命中,不再转圈等暖 */
    if (size != 42.0) { id_t w2 = rowThumb(p, 42.0); if (w2) v0(w2, "release"); }
}
static void iconUnifiedSaveSize(const char *tid, const char *bid, id_t data, double size) {
    if (!data) return;
    const void *bb = ((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
    if (!bb) return;
    size_t len = (size_t)lengthOf(data);
    char p[MAX_PATH];
    if (tid && tid[0]) { scanIconPath(tid, p, sizeof(p)); saveBytes(p, (const char *)bb, len); }
    if (bid && bid[0]) { iconCacheInit(); iconCachePath(bid, p, sizeof(p)); saveBytes(p, (const char *)bb, len); }
    iconUnifiedWarmSize(tid, bid, size);
}
typedef struct { char tid[24]; char bid[160]; char art[700]; char name[120]; int gen; } ScanIconJob;
/* 图标失败登记:重试耗尽记终态(5分钟内不重复下、显示首字占位),
   过期后下次渲染可再试。身份认tid或bid,同名不同ID不连坐。 */
#define ICON_FAIL_N 512
static struct { char tid[24]; char bid[160]; char name[120]; long at; } g_iconFail[ICON_FAIL_N];
static int g_iconFailNext; static volatile int g_iconFailLock;
static void iconFailMark(const char *tid, const char *bid, const char *name) {
    while (!__sync_bool_compare_and_swap(&g_iconFailLock, 0, 1)) usleep(200);
    int slot = g_iconFailNext; g_iconFailNext = (g_iconFailNext + 1) % ICON_FAIL_N;
    snprintf(g_iconFail[slot].tid, 24, "%s", tid ? tid : "");
    snprintf(g_iconFail[slot].bid, 160, "%s", bid ? bid : "");
    snprintf(g_iconFail[slot].name, 120, "%s", name ? name : "");
    g_iconFail[slot].at = (long)time(NULL);
    __sync_lock_release(&g_iconFailLock);
}
static int iconFailName(const char *tid, const char *bid, char *out, size_t cap) {
    long now = (long)time(NULL); int hit = 0;
    while (!__sync_bool_compare_and_swap(&g_iconFailLock, 0, 1)) usleep(200);
    for (int i = 0; i < ICON_FAIL_N; i++) {
        if (!g_iconFail[i].at || now - g_iconFail[i].at >= 300) continue;
        if ((tid && tid[0] && !strcmp(g_iconFail[i].tid, tid)) ||
            (bid && bid[0] && strEqNoCase(g_iconFail[i].bid, bid))) {
            if (out && cap) snprintf(out, cap, "%s", g_iconFail[i].name);
            hit = 1; break;
        }
    }
    __sync_lock_release(&g_iconFailLock);
    return hit;
}
typedef struct { ScanIconJob jobs[SCAN_MAX + FOUND_SHOW_MAX]; int n; volatile int next; volatile int refs; } ScanIconBatch;
static int iconDataOk(id_t data) {   /* 图标数据封顶+魔数校验，坏数据不进缓存 */
    if (!data || !isKindOf(data, "NSData")) return 0;
    unsigned long len = lengthOf(data);
    if (len <= 100 || len > 1572864UL) return 0;
    const unsigned char *b = (const unsigned char *)((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
    if (!b) return 0;
    if (b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') return 1;
    if (b[0] == 0xFF && b[1] == 0xD8) return 1;
    return 0;
}
static void *scanIconWorker(void *arg) {
    ScanIconBatch *b = (ScanIconBatch *)arg;
    crumbLog("scanIconWorker 入口 n=%d gen=%d", b->n, g_scanIconGen);
    for (;;) {
        int i = __sync_fetch_and_add(&b->next, 1);
        if (i >= b->n) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        ScanIconJob *j = &b->jobs[i];
        if (j->gen == g_scanIconGen) {
            char p[MAX_PATH];
            if (iconUnifiedPath(j->tid, j->bid, p, sizeof(p))) {
                iconUnifiedWarmSize(j->tid, j->bid, 46.0);
                if (j->gen == g_scanIconGen) scanMainTick("doScanIcons");
            } else {
                id_t data = NULL; int ok = 0;
                for (int t = 0; t < 3 && j->gen == g_scanIconGen; t++) {   /* 有限重试3次 heat.retry:失败退避300/600ms防32路重试风暴,成功不延 */
                    data = httpGetFast(j->art, 4, j->gen);
                    if (iconDataOk(data)) { ok = 1; break; }
                    if (data) { v0(data, "release"); data = NULL; }
                    if (t < 2) usleep((unsigned)(300000 * (t + 1)));   /* heat.retry 退避 */ 
                }
                if (ok && j->gen == g_scanIconGen) {
                    iconUnifiedSaveSize(j->tid, j->bid, data, 46.0);
                } else if (j->gen == g_scanIconGen) {
                    iconFailMark(j->tid, j->bid, j->name);   /* 失败终态,不无限加载中 */
                }
                if (j->gen == g_scanIconGen) scanMainTick("doScanIcons");
                if (data) v0(data, "release");
            }
        }
        if (pool) v0(pool, "drain");   /* 逐项释放,不整批累积 */
    }
    if (__sync_sub_and_fetch(&b->refs, 1) == 0) free(b);   /* 每批独立堆内存，旧工人不读被重写的全局数组 */
    return NULL;
}
static unsigned long iconJobsSig(const char *tid, const char *bid, unsigned long h) {
    const char *ss[2] = { tid, bid };
    for (int k = 0; k < 2; k++)
        for (const unsigned char *q = (const unsigned char *)(ss[k] ? ss[k] : ""); *q; q++)
            h = h * 1315423911UL + *q;
    return h;
}
static void scanKickIcons(ScanItem *items, int n) {
    ScanIconBatch *b = (ScanIconBatch *)calloc(1, sizeof(ScanIconBatch));
    if (!b) return;
    for (int i = 0; i < n && b->n < SCAN_MAX + FOUND_SHOW_MAX; i++) {
        if ((!items[i].tid[0] && !items[i].bid[0]) || !items[i].art[0]) continue;
        char p[MAX_PATH];
        if (iconUnifiedPath(items[i].tid, items[i].bid, p, sizeof(p))) {
            id_t hit = rowThumbCached(p, 46.0);
            if (hit) { v0(hit, "release"); continue; }
        }
        if (iconFailName(items[i].tid, items[i].bid, NULL, 0)) continue;   /* 终态期内不重复下 */
        ScanIconJob *j = &b->jobs[b->n++];
        snprintf(j->tid, sizeof(j->tid), "%s", items[i].tid);
        snprintf(j->bid, sizeof(j->bid), "%s", items[i].bid);
        snprintf(j->art, sizeof(j->art), "%s", items[i].art);
        snprintf(j->name, sizeof(j->name), "%s", items[i].name);
    }
    {   /* 同批在途/刚跑过不重启:点选重渲染曾递增代次作废在途下载,永远下不完 */
        static unsigned long lastSig = 0; static double lastAt = 0;
        unsigned long sig = 1469598103UL + (unsigned long)b->n;
        for (int i = 0; i < b->n; i++) sig = iconJobsSig(b->jobs[i].tid, b->jobs[i].bid, sig);
        double now = CACurrentMediaTime();
        if (b->n > 0 && sig == lastSig && now - lastAt < 15.0) { free(b); return; }
        lastSig = sig; lastAt = now;
    }
    g_scanIconGen++;
    for (int i = 0; i < b->n; i++) b->jobs[i].gen = g_scanIconGen;
    int workers = b->n < 32 ? b->n : 32;   /* 搜索/名单图标32路并行,同推荐网格口径 */
    if (workers == 0) { free(b); return; }
    b->refs = workers;
    for (int w = 0; w < workers; w++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, scanIconWorker, b) == 0) pthread_detach(th);
        else if (__sync_sub_and_fetch(&b->refs, 1) == 0) { free(b); return; }
    }
}
static void scanFillIcons(void) {   /* 主线程分片贴图:游标每次查48格/贴8张让出触摸,图标加载不挡按钮 */
    if (g_appBackground || g_curDockTab != 0) return;   /* heat.scanfill 查ID=tab0:不可见不16ms自续 */
    static int cursor = 0;
    int total = SCAN_MAX + FOUND_SHOW_MAX;
    int filled = 0, more = 0, checked = 0;
    for (int step = 0; step < total && checked < 160; step++) {
        int i = (cursor + step) % total;
        if (!g_scanIconViews[i] || (!g_scanIconTid[i][0] && !g_scanIconBid[i][0])) continue;
        if (!m0(g_scanIconViews[i], "superview")) continue;   /* 行已摘下不碰 */
        if (respondsTo(g_scanIconViews[i], "image") && m0(g_scanIconViews[i], "image")) continue;
        checked++;
        char p[MAX_PATH];
        if (!iconUnifiedPath(g_scanIconTid[i], g_scanIconBid[i], p, sizeof(p))) {
            char fn[120];
            if (iconFailName(g_scanIconTid[i], g_scanIconBid[i], fn, sizeof(fn)))
                addIconFailed(g_scanIconViews[i], 42.0, fn);   /* 失败终态首字,不转圈 */
            continue;
        }
        id_t img = rowThumbCached(p, 46.0);
        if (img) {
            if (filled >= 32) { more = 1; v0(img, "release"); cursor = i; break; }
            iconSetImage(g_scanIconViews[i], img); v0(img, "release"); filled++;
        }
        if (step == total - 1) cursor = 0;
        else if (checked >= 160) { cursor = (i + 1) % total; more = 1; }
    }
    if (more && g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doScanIcons"), NULL, 0.016);
}
/* ---- 公司系内置数据 + 图标网格弹窗 ----
   内置数据编译期种子数组 20b-seed-data.inc.m（官方接口按开发商拉全量生成，
   国区集）；点公司系弹窗本地秒显，勾选后统一添加进未确认。
   非国区：按当前区服批量 lookup trackId 校验上架，只显示该区服有的，
   名字/图标以该区服返回为准，区服字段真实，不拿国区数据冒充。 */
#define CO_MAX_APPS 200
/* 推荐类目（精简名，源自 App Store 编辑精选栏目别名）：生活/社交/购物/出行/
   效率/AI/视频/短剧/摄影/运动/儿童/健康（watchOS 优化并入健康）。
   内置数据同为编译期种子数组，官方接口构建期按类别整理，运行时不拉榜单、不解析 JSON。
   网格索引：0..11 公司系，COMPANY_N..COMPANY_N+CAT_N-1 推荐类目，共用
   同一套网格/勾选/区服校验链路。 */
#define CAT_N 12
static const char *kCategories[CAT_N] = {
    "生活", "社交", "购物", "出行", "效率", "AI",
    "视频", "短剧", "摄影", "运动", "儿童", "健康"
};
#define CO_TOTAL (COMPANY_N + CAT_N)
typedef struct { ScanItem *items; int n; int state; double ts; int gen; int diskTried; double lastUse; } CoCache; /* state 0空 1加载 2就绪 3失败; gen 每组每区独立代次; lastUse LRU */
static CoCache g_coCache[CO_TOTAL][5];
static volatile int g_coLock;
static void coLock(void) { while (!__sync_bool_compare_and_swap(&g_coLock, 0, 1)) usleep(200); }
static void coUnlock(void) { __sync_lock_release(&g_coLock); }
/* P3:目录缓存 LRU 上限。非国区每格 calloc 200 个 ScanItem 约 720KB,
   24组x4区全驻约 69MB。封顶 24 格(约 17MB):正好一区 24 组全驻,
   胶囊计数刷新不再互相淘汰抖动(旧上限 16<单区 24,刷一排胶囊就淘汰
   8 格、计数闪回转圈、勾选 sel 跟着丢);切区时旧区格按 LRU 让位。
   超限淘汰最久未用(加载中/当前网格格不淘汰)。
   国区内置格是计数真源不淘汰。内存警告 coCacheTrim(1) 放非国区(磁盘缓存可回读)。 */
#define CO_CACHE_MAX_CELLS 24
static int g_coIdx;      /* 定义在 22(当前网格组),淘汰时保护正在看的格 */
static int g_coRegion;   /* 定义在 22(当前网格区服) */
static void coSyncSelBack(void);   /* 定义在 22:渲染快照勾选写回缓存 */
static void coCacheEvictLocked(void) {   /* 调用方已持 coLock */
    for (;;) {
        int cells = 0, bi = -1, br = -1; double oldest = 1e30;
        for (int i = 0; i < CO_TOTAL; i++)
            for (int r = 1; r < 5; r++) {
                CoCache *cc = &g_coCache[i][r];
                if (!cc->items) continue;
                cells++;
                if (cc->state != 1 && !(i == g_coIdx && r == g_coRegion) &&
                    cc->lastUse < oldest) {   /* 加载中/当前网格格不淘汰,防计数闪回+勾选丢 */
                    oldest = cc->lastUse; bi = i; br = r;
                }
            }
        if (cells <= CO_CACHE_MAX_CELLS || bi < 0) return;
        CoCache *cc = &g_coCache[bi][br];
        free(cc->items); cc->items = NULL; cc->n = 0;
        cc->state = 0; cc->diskTried = 0; cc->gen++;
    }
}
static void coCacheTrim(int all) {
    coSyncSelBack();   /* trim/淘汰前先把渲染快照勾选写回缓存(它自带 coLock,须在锁外调) */
    coLock();
    if (all) {
        for (int i = 0; i < CO_TOTAL; i++)
            for (int r = 1; r < 5; r++) {
                CoCache *cc = &g_coCache[i][r];
                if (cc->state == 1) continue;   /* 加载中格不杀:worker 还要往里存结果 */
                if (cc->items) { free(cc->items); cc->items = NULL; }
                cc->n = 0; cc->state = 0; cc->diskTried = 0; cc->gen++;
            }
    } else coCacheEvictLocked();
    coUnlock();
}
static int g_coBuiltinLoaded;         /* 0未加载 1已加载 2失败 */
static char g_coDataDate[40];
static void scanShowDetail(void);
static void scanRender(void);

/* P4:内置种子走编译期 C 数组(kSeedGroups),运行时零 JSON 解析、包内无种子 json。
   组名与 kCompanies/kCategories 对不上直接跳过,不按顺序乱绑(旧口径不变)。 */
static volatile int g_coBuiltinLock;
static int coLoadBuiltin(void) {
    while (!__sync_bool_compare_and_swap(&g_coBuiltinLock, 0, 1)) usleep(200);   /* 全程串行,防并发重复建/释放 */
    if (g_coBuiltinLoaded == 1) { __sync_lock_release(&g_coBuiltinLock); return 1; }
    g_coBuiltinLoaded = 2;
    snprintf(g_coDataDate, sizeof(g_coDataDate), "%s", kSeedDataDate);
    int total = 0;
    for (int gi = 0; gi < CE_SEED_GROUP_N; gi++) {
        const CeSeedGroup *g = &kSeedGroups[gi];
        int idx = -1;
        if (g->isCompany) {
            for (int i = 0; i < COMPANY_N; i++)
                if (!strcmp(g->name, kCompanies[i].name)) idx = i;
        } else {
            for (int i = 0; i < CAT_N; i++)
                if (!strcmp(g->name, kCategories[i])) idx = COMPANY_N + i;
        }
        if (idx < 0) continue;
        ScanItem *items = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
        if (!items) continue;
        int n = 0;
        for (int ai = 0; ai < g->n && n < CO_MAX_APPS; ai++) {
            const CeSeedApp *a = &g->apps[ai];
            ScanItem *it = &items[n]; memset(it, 0, sizeof(*it));
            snprintf(it->tid, sizeof(it->tid), "%s", a->tid);
            snprintf(it->name, sizeof(it->name), "%s", a->name);
            snprintf(it->artist, sizeof(it->artist), "%s", a->artist);
            snprintf(it->bid, sizeof(it->bid), "%s", a->bid);
            snprintf(it->art, sizeof(it->art), "%s", a->art);
            n++;
        }
        coLock();
        if (g_coCache[idx][0].items) free(g_coCache[idx][0].items);
        g_coCache[idx][0].items = items; g_coCache[idx][0].n = n;
        g_coCache[idx][0].state = 2; g_coCache[idx][0].ts = (double)time(NULL);   /* ts=墙钟,落盘/过期同口径 */
        coUnlock();
        total += n;
    }
    if (total > 0) g_coBuiltinLoaded = 1;
    else g_coBuiltinLoaded = 0;   /* total=0不永久停,下次可重试 */
    __sync_lock_release(&g_coBuiltinLock);
    return total > 0;
}
static int coBuiltinCount(int idx) {
    if (idx < 0 || idx >= CO_TOTAL) return 0;
    coLoadBuiltin();
    coLock(); int n = g_coCache[idx][0].n; coUnlock();
    return n;
}
/* ---- 组（公司系+推荐类目）区服校验结果磁盘缓存：storecache/co-<区>-<组>.tsv + .ts
   按组+区服分文件，冷启动先读缓存秒显数量，过期后台刷新 ---- */
static void coCachePath(int idx, int region, char *out, size_t cap) {
    if (!g_exportsDir[0]) preparePaths();
    char d[MAX_PATH]; snprintf(d, sizeof(d), "%s/storecache", g_exportsDir); mkdir(d, 0755);
    snprintf(out, cap, "%s/storecache/co2-%s-%d.tsv", g_exportsDir, kScanRegion[region], idx);   /* co2:artist补拉后旧假0缓存作废 */
}
static void coCacheStoreDisk(int idx, int region, ScanItem *items, int n, double ts) {
    if (region == 0 || !items || n < 0) return;
    size_t cap = 512 * 1024;
    char *buf = (char *)malloc(cap); if (!buf) return;
    size_t len = 0;
    for (int i = 0; i < n; i++) {
        ScanItem *it = &items[i];
        char nm[200], ar[200];
        snprintf(nm, sizeof(nm), "%s", it->name); snprintf(ar, sizeof(ar), "%s", it->artist);
        for (char *q = nm; *q; q++) if (*q == '\t' || *q == '\n' || *q == '\r') *q = ' ';
        for (char *q = ar; *q; q++) if (*q == '\t' || *q == '\n' || *q == '\r') *q = ' ';
        int w = snprintf(buf + len, cap - len, "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%.2f\t%lld\n",
                         it->tid, nm, ar, it->bid, it->art, it->art512, it->ver, it->url,
                         it->price, it->rating, it->fsize);
        if (w <= 0 || len + (size_t)w >= cap) break;
        len += (size_t)w;
    }
    char p[MAX_PATH]; coCachePath(idx, region, p, sizeof(p));
    saveBytes(p, buf, len); free(buf);
    char tp[MAX_PATH]; snprintf(tp, sizeof(tp), "%s.ts", p);
    char tb[40]; snprintf(tb, sizeof(tb), "%.0f", ts);
    saveBytes(tp, tb, strlen(tb));
}
/* P3:手写切分保留空字段(strtok_r 吞空字段致 bid/artist/art 整体移位) */
static int coSplitTsv(char *line, char **f, int maxF) {
    if (!line || maxF <= 0) return 0;
    int fn = 0;
    f[fn++] = line;
    for (char *q = line; *q && fn < maxF; q++)
        if (*q == '\t') { *q = 0; f[fn++] = q + 1; }
    return fn;
}
static void coLoadDisk(int idx, int region) {
    if (idx < 0 || idx >= CO_TOTAL || region <= 0 || region > 4) return;
    coLock(); CoCache *cc = &g_coCache[idx][region];
    int skip = cc->diskTried || cc->items || cc->state == 1;
    cc->diskTried = 1; coUnlock();
    if (skip) return;
    char p[MAX_PATH]; coCachePath(idx, region, p, sizeof(p));
    char *buf = (char *)malloc(512 * 1024); if (!buf) return;
    int len = readFileBytes(p, buf, 512 * 1024 - 1);
    if (len <= 0) { free(buf); return; }
    if (len >= 512 * 1024 - 1) {   /* 读满上限=可能截断,损坏判读不采信 */
        free(buf);
        coLock(); cc->diskTried = 0; coUnlock();
        return;
    }
    buf[len] = 0;
    ScanItem *items = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
    if (!items) { free(buf); return; }
    int n = 0, badLines = 0, totalLines = 0;
    for (char *line = buf; line && *line && n < CO_MAX_APPS; ) {
        char *nl = strchr(line, '\n');
        if (nl) *nl = 0;
        char *f[11];
        int fn = coSplitTsv(line, f, 11);
        char *nextLine = nl ? nl + 1 : NULL;
        if (line[0]) totalLines++;
        if (fn < 4) { if (line[0]) badLines++; line = nextLine; continue; }
        ScanItem *it = &items[n]; memset(it, 0, sizeof(*it));
        copyUtf8Safe(it->tid, sizeof(it->tid), f[0]);
        copyUtf8Safe(it->name, sizeof(it->name), f[1]);
        copyUtf8Safe(it->artist, sizeof(it->artist), f[2]);
        copyUtf8Safe(it->bid, sizeof(it->bid), f[3]);
        if (fn > 4) copyUtf8Safe(it->art, sizeof(it->art), f[4]);
        if (fn > 5) copyUtf8Safe(it->art512, sizeof(it->art512), f[5]);
        if (fn > 6) copyUtf8Safe(it->ver, sizeof(it->ver), f[6]);
        if (fn > 7) copyUtf8Safe(it->url, sizeof(it->url), f[7]);
        if (fn > 8) copyUtf8Safe(it->price, sizeof(it->price), f[8]);
        if (fn > 9) it->rating = atof(f[9]);
        if (fn > 10) it->fsize = atoll(f[10]);
        if (strncmp(it->art, "http", 4) != 0) it->art[0] = 0;
        int tidOk = it->tid[0] != 0;
        for (const char *q = it->tid; *q; q++)
            if (*q < '0' || *q > '9') tidOk = 0;
        int bidOk = it->bid[0] && (strchr(it->bid, '.') ||
                                   !strcasecmp(it->bid, "CtClient"));
        if (tidOk && it->name[0] && bidOk) n++;
        else badLines++;
        line = nextLine;
    }
    free(buf);
    if (n == 0 || badLines > n) {
        /* 空/损坏TSV不冒充缓存:不置state,允许下次重试/在线校验 */
        free(items);
        coLock(); cc->diskTried = 0; coUnlock();
        crumbLog("coLoadDisk 损坏缓存不采信 idx=%d region=%d n=%d bad=%d/%d",
                 idx, region, n, badLines, totalLines);
        return;
    }
    char tp[MAX_PATH]; snprintf(tp, sizeof(tp), "%s.ts", p);
    char tb[40] = {0}; readFileBytes(tp, tb, sizeof(tb) - 1);
    coLock();
    if (!cc->items && cc->state != 1) {
        cc->items = items; cc->n = n; cc->state = 2;
        cc->ts = tb[0] ? (double)atoll(tb) : 0;
        if (cc->ts < 1000000000.0 || cc->ts > (double)time(NULL) + 86400.0)
            cc->ts = 0;   /* 旧单调时钟落盘值作废,按过期刷新 */
        cc->lastUse = scanNow();
        items = NULL;
        coCacheEvictLocked();   /* P3:LRU 封顶 */
    }
    coUnlock();
    if (items) free(items);
}
/* 当前区服实际显示数：系统应用=收录数；国区=内置实际数；非国区校验完成
   (或磁盘缓存)才有数，未校验返回-1（界面转圈校验中，绝不拿国区总数冒充）。
   后台刷新中(state=1)但有旧数据时继续显旧实际数，不闪回加载态。 */
static int coActualCount(int idx, int region) {
    if (idx == -2) return SYS_APP_N;
    if (idx < 0 || idx >= CO_TOTAL || region < 0 || region > 4) return -1;
    if (region == 0) return coBuiltinCount(idx);
    coLoadDisk(idx, region);
    coLock(); CoCache *cc = &g_coCache[idx][region];
    int n = cc->items ? cc->n : -1; coUnlock();
    return n;   /* 计数不 touch lastUse:胶囊刷一排计数曾把 LRU 顺序全洗掉;
                   只有打开网格(coRenderGridInto)才算使用 */
}
static int coStateOf(int idx, int region) {
    if (idx < 0 || idx >= CO_TOTAL || region < 0 || region > 4) return 2;
    if (region == 0) return 2;
    coLoadDisk(idx, region);
    coLock(); int st = g_coCache[idx][region].state; coUnlock();
    return st;
}
static volatile int g_coLastDoneIdx = -1, g_coLastDoneRegion = -1;
static const char *coNameOf(int idx) {
    if (idx == -2) return "系统应用";
    if (idx >= 0 && idx < COMPANY_N) return kCompanies[idx].name;
    if (idx >= COMPANY_N && idx < CO_TOTAL) return kCategories[idx - COMPANY_N];
    return "";
}
/* 区服校验/在线更新 worker：分批 lookup trackId（每批 50），结果按内置顺序排 */
typedef struct { int idx, region, gen; } CoJob;
static volatile int g_coBatchGen;   /* 批量校验调度代次：切区服递增，旧调度不再排新任务 */
static volatile int g_coRunning;    /* 在途 lookup 工人数，限流封顶 4 */
static int coJobAlive2(int idx, int region, int gen) {
    coLock(); int ok = g_coCache[idx][region].gen == gen; coUnlock();
    return ok;
}
static void *coLookupWorker(void *arg) {
    CoJob *j = (CoJob *)arg;
    crumbLog("coLookupWorker 入口 idx=%d region=%d gen=%d", j->idx, j->region, j->gen);
    while (__sync_fetch_and_add(&g_coRunning, 1) >= 4) {
        __sync_sub_and_fetch(&g_coRunning, 1);
        if (!coJobAlive2(j->idx, j->region, j->gen)) { free(j); return NULL; }
        usleep(60000);
    }
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    /* 先快照内置 tid 顺序 */
    char tids[CO_MAX_APPS][24]; int tn = 0;
    coLock();
    ScanItem *base = g_coCache[j->idx][0].items;
    int bn = g_coCache[j->idx][0].n;
    if (base) for (int i = 0; i < bn && tn < CO_MAX_APPS; i++)
        snprintf(tids[tn++], 24, "%s", base[i].tid);
    coUnlock();
    ScanItem *found = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
    int foundN = 0, allOk = tn > 0;
    if (found) {
        for (int start = 0; start < tn; start += 50) {
            if (!coJobAlive2(j->idx, j->region, j->gen)) { allOk = 0; break; }
            int end = start + 50 < tn ? start + 50 : tn;
            char ids[700] = {0};
            for (int i = start; i < end; i++) {
                if (i > start) strncat(ids, ",", sizeof(ids) - strlen(ids) - 1);
                strncat(ids, tids[i], sizeof(ids) - strlen(ids) - 1);
            }
            char url[1000];
            snprintf(url, sizeof(url), "https://itunes.apple.com/lookup?id=%s&country=%s&entity=software",
                     ids, kScanRegion[j->region]);
            id_t arr = NULL;
            for (int attempt = 0; attempt < 2 && !arr; attempt++) {
                if (attempt) usleep(600000);   /* 失败重试一次，防限流误判失败 */
                id_t data = httpGetFast(url, 5, j->gen);
                id_t root = data ? jsonFromData(data) : NULL;
                id_t a = root ? m1(root, "objectForKey:", ns("results")) : NULL;
                if (a && isKindOf(a, "NSArray")) { v0(a, "retain"); arr = a; }
                if (data) v0(data, "release");
            }
            if (!arr) { allOk = 0; continue; }   /* 任一批失败=整组失败，不拿部分数冒充 */
            for (unsigned long k = 0; k < countOf(arr); k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                ScanItem tmp; fillFromSearchItem(it, &tmp);
                if (!tmp.bid[0] || !tmp.tid[0]) continue;
                int dup = 0;
                for (int q = 0; q < foundN; q++) if (!strcmp(found[q].tid, tmp.tid)) dup = 1;
                if (!dup && foundN < CO_MAX_APPS) found[foundN++] = tmp;
            }
            v0(arr, "release");
        }
        /* 公司系非国区补拉:种子是国区集,海外版不同 trackId/Bundle ID
           (抖音/TikTok)只按种子 lookup 会假0。按开发商 artistId 查当前
           区服实际在架,合并去重只按 tid,同名不同 ID 并存不合并。
           任一批失败=整组失败,不拿部分数冒充(与种子批同口径)。 */
        if (allOk && j->idx < COMPANY_N) {
            char aids[4096];
            snprintf(aids, sizeof(aids), "%s", kCompanyArtistIds[j->idx]);
            char *toks[64]; int an = 0;
            for (char *p = aids; *p && an < 64; ) {
                toks[an++] = p;
                char *c = strchr(p, ',');
                if (!c) break;
                *c = 0; p = c + 1;
            }
            for (int start = 0; start < an && allOk; start += 5) {
                if (!coJobAlive2(j->idx, j->region, j->gen)) { allOk = 0; break; }
                int end = start + 5 < an ? start + 5 : an;
                char ids[160] = {0};
                for (int i = start; i < end; i++) {
                    if (i > start) strncat(ids, ",", sizeof(ids) - strlen(ids) - 1);
                    strncat(ids, toks[i], sizeof(ids) - strlen(ids) - 1);
                }
                char url[512];
                snprintf(url, sizeof(url),
                         "https://itunes.apple.com/lookup?id=%s&country=%s&entity=software&limit=200",
                         ids, kScanRegion[j->region]);
                id_t arr = NULL;
                for (int attempt = 0; attempt < 2 && !arr; attempt++) {
                    if (attempt) usleep(600000);
                    id_t data = httpGetFast(url, 5, j->gen);
                    id_t root = data ? jsonFromData(data) : NULL;
                    id_t a = root ? m1(root, "objectForKey:", ns("results")) : NULL;
                    if (a && isKindOf(a, "NSArray")) { v0(a, "retain"); arr = a; }
                    if (data) v0(data, "release");
                }
                if (!arr) { allOk = 0; break; }
                for (unsigned long k = 0; k < countOf(arr); k++) {
                    id_t it = atIndex(arr, k);
                    if (!it || !isKindOf(it, "NSDictionary")) continue;
                    id_t wt = m1(it, "objectForKey:", ns("wrapperType"));
                    if (wt && !strcmp(utf8(wt), "artist")) continue;
                    ScanItem tmp; fillFromSearchItem(it, &tmp);
                    if (!tmp.bid[0] || !tmp.tid[0]) continue;
                    int dup = 0;
                    for (int q = 0; q < foundN; q++)
                        if (!strcmp(found[q].tid, tmp.tid)) { dup = 1; break; }
                    if (!dup && foundN < CO_MAX_APPS) found[foundN++] = tmp;
                }
                v0(arr, "release");
            }
        }
        /* 按内置顺序排序（热度序），补拉的区服独有追加在后 */
        ScanItem *sorted = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
        int sn = 0;
        if (sorted) {
            for (int i = 0; i < tn; i++)
                for (int k = 0; k < foundN; k++)
                    if (!strcmp(found[k].tid, tids[i])) { sorted[sn++] = found[k]; break; }
            for (int k = 0; k < foundN; k++) {   /* 内置没有的（在线更新新增）追加 */
                int seen = 0;
                for (int i = 0; i < sn; i++) if (!strcmp(sorted[i].tid, found[k].tid)) seen = 1;
                if (!seen && sn < CO_MAX_APPS) sorted[sn++] = found[k];
            }
            free(found); found = sorted; foundN = sn;
        }
    }
    if (coJobAlive2(j->idx, j->region, j->gen)) {
        double doneTs = (double)time(NULL);   /* 落盘时间戳用墙钟,不用单调时钟 */
        coLock();
        CoCache *cc = &g_coCache[j->idx][j->region];
        /* 保留已有勾选（按 bid） */
        if (cc->items && found) {
            for (int i = 0; i < foundN; i++) {
                found[i].sel = 0;
                for (int k = 0; k < cc->n; k++)
                    if (cc->items[k].sel && strEqNoCase(cc->items[k].bid, found[i].bid)) found[i].sel = 1;
            }
        }
        int okStore = 0;
        if (allOk && found) {
            if (cc->items) free(cc->items);
            cc->items = found; cc->n = foundN; cc->state = 2; cc->ts = doneTs;
            cc->lastUse = scanNow();   /* 锁内取当前时刻,防刚存入就成最旧被淘汰 */
            found = NULL; okStore = 1;
            coCacheEvictLocked();   /* P3:LRU 封顶(本格刚用,不会误淘汰) */
        } else {
            cc->state = cc->items ? 2 : 3;   /* 有旧缓存保留旧实际数，无缓存标失败显重试 */
        }
        coUnlock();
        if (okStore) {
            coLock(); ScanItem *snap = NULL; int sn2 = 0;
            if (g_coCache[j->idx][j->region].items) {
                sn2 = g_coCache[j->idx][j->region].n;
                snap = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
                if (snap) memcpy(snap, g_coCache[j->idx][j->region].items, sizeof(ScanItem) * (size_t)sn2);
            }
            coUnlock();
            if (snap) { coCacheStoreDisk(j->idx, j->region, snap, sn2, doneTs); free(snap); }
        }
        g_coLastDoneIdx = j->idx; g_coLastDoneRegion = j->region;
        scanMainTick("doCoRefresh");
    }
    if (found) free(found);
    if (pool) v0(pool, "drain");
    __sync_sub_and_fetch(&g_coRunning, 1);
    free(j);
    return NULL;
}
/* force: 1=强制刷新/失败重试(点胶囊/在线更新) 0=按需(空/过期才校验，失败不自动重试防刷接口) */
static void coLoadRegion(int idx, int region, int force) {
    if (idx < 0 || idx >= CO_TOTAL || region < 0 || region > 4 || region == 0) return;
    coLoadBuiltin(); coLoadDisk(idx, region);
    coLock();
    CoCache *cc = &g_coCache[idx][region];
    int need = cc->state != 1 && (force || cc->state == 0 ||
               (cc->state == 2 && (double)time(NULL) - cc->ts > 1800.0));
    int gen = 0;
    if (need) { cc->state = 1; gen = ++cc->gen; }
    coUnlock();
    if (!need) return;
    CoJob *j = (CoJob *)calloc(1, sizeof(CoJob));
    if (!j) { coLock(); if (g_coCache[idx][region].gen == gen) {
        g_coCache[idx][region].state = g_coCache[idx][region].items ? 2 : 3; } coUnlock();
        g_coLastDoneIdx = idx; g_coLastDoneRegion = region; scanMainTick("doCoRefresh"); return; }
    j->idx = idx; j->region = region; j->gen = gen;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, coLookupWorker, j) == 0) pthread_detach(th);
    else { free(j); coLock(); if (g_coCache[idx][region].gen == gen) {
        g_coCache[idx][region].state = g_coCache[idx][region].items ? 2 : 3; } coUnlock();
        g_coLastDoneIdx = idx; g_coLastDoneRegion = region; scanMainTick("doCoRefresh"); }
}
/* 切区服/进推荐或搜索页：当前区全部组（公司系+推荐类目）后台校验，
   胶囊逐个出实际数字；切区服递增调度代次，旧调度不再排新任务防串数。
   只校验当前区（24 组），其余区切过去再校验，不空闲预刷接口。 */
typedef struct { int region, gen; } CoBatchJob;
static void *coBatchWorker(void *arg) {
    CoBatchJob *b = (CoBatchJob *)arg;
    crumbLog("coBatchWorker 入口 region=%d gen=%d", b->region, b->gen);
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    coLoadBuiltin();
    for (int i = 0; i < CO_TOTAL; i++) coLoadDisk(i, b->region);
    for (int i = 0; i < CO_TOTAL && b->gen == g_coBatchGen; i++) {
        while (g_curDockTab != 0 && b->gen == g_coBatchGen) usleep(400000);  /* 切走查ID页暂停排校验，回页续跑 */
        if (b->gen != g_coBatchGen) break;
        coLoadRegion(i, b->region, 0);
    }
    if (pool) v0(pool, "drain");
    free(b);
    return NULL;
}
static void coValidateAll(int region) {
    if (region <= 0 || region > 4) return;
    {   /* 去重：点胶囊/切页签反复调用同区校验，2 秒内同区只排一批，防回填风暴 */
        static int s_lastRegion = -1; static double s_lastAt = 0;
        double now = scanNow();
        if (region == s_lastRegion && now - s_lastAt < 2.0) return;
        s_lastRegion = region; s_lastAt = now;
    }
    CoBatchJob *b = (CoBatchJob *)calloc(1, sizeof(CoBatchJob));
    if (!b) return;
    b->region = region; b->gen = ++g_coBatchGen;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, coBatchWorker, b) == 0) pthread_detach(th);
    else free(b);
}
