/* ---------- 失效扫描(新框架:模块化新代码,数据走 SQLite 仓储) ----------
   右上角按钮入口:批量校验 ID 库每条在各自区服是否还在架/改名/换 ID。
   官方 lookup 按区服分批(每批 100),工人池封顶 128 路(与搜索同闸门)。
   扫描后自动修正覆盖 ID 库:改名更新名字;失效按原名在该区服官方
   搜索,唯一精确同名命中才换新 ID(绑定同步迁移);无替代/多候选不瞎换,
   保留原条目标记失效。覆盖前自动备份 ID 库快照,可一键还原。
   结果与备份存 SQLite KV(ns=stale_scan),重进看上次结果+扫描时间。 */
#define STALE_NAME "失效扫描"   /* 功能名集中一处,改名只改这里 */
#define ST_ROW_TAG0 60000L   /* 行tag独立段:旧2600+row在ID库>400条时撞附件3000+段,点附件误开应用菜单(14:15录屏) */
/* 列表行圆角与当前功能控件适配:外卡28,行距卡边16(scroll内缩12+行内缩4),
   同心内圆角≈12;行高44用20≈半高成胶囊形太圆,改小圆角令牌14
   (CE_SMALL_RADIUS),按钮20/卡28不变。行内文字内边距同步16不贴边。 */
#define STALE_ROW_RADIUS CE_SMALL_RADIUS
enum { ST_OK = 0, ST_GONE, ST_RENAMED, ST_NEWID, ST_UNKNOWN, ST_FIXED,
       ST_SKIP_SYS, ST_SKIP_NONSTORE, ST_SKIP_IGNORED }; /* 跳过:系统/非商店/用户忽略 */
typedef struct {
    char bid[160]; char region[8]; char name[96];
    char newName[96]; char newBid[160];
    int cls;        /* ST_* */
    int fixed;      /* 已自动更换:1改名 2换ID */
    int candN;      /* 继任搜索精确同名候选数 */
    char origRegion[8]; /* 扫描前原区服(未标注为空,回填后 region 变查到区) */
    int netFail;    /* 网络失败查不到,不判下架/非商店 */
    char dev[96];   /* 库内开发商,继任同名校验防冒充 */
    char minOs[16]; /* lookup 最低系统版本,高于本机只提示不算失效 */
    /* 核心批:候选提示(不自动换,手动确认入口)+原因标注 */
    char candBid[160]; char candName[96]; char candRegion[8];
    char candDev[96]; char note[192];
    int hint; /*1开发商转移同名 2繁简/拼音/英文近似 3改名+换ID疑似 4区服标错待纠正*/
} StaleRow;
static StaleRow *g_stRows; static int g_stN;
static volatile int g_stRunning, g_stCancel, g_stDone, g_stTotal;
static volatile int g_stBatchFail, g_stBatchTotal, g_stNextBatch;
static volatile int g_stCoordDone;   /* 协调线程全段结束才定案,进度tick不误判 */
/* 分阶段进度 stale.eta:主扫描/五区探测/继任查找/公开佐证各计剩余,
   预计只按当前阶段算,主扫描查完不再报预计0秒 */
static volatile int g_stProbeDone, g_stSearchDone;
static volatile int g_stPublicTotal, g_stPublicDone;
static double g_stProbeStartAt, g_stSearchStartAt;
static long long g_stWhen;              /* 上次扫描完成时间(epoch) */
static unsigned long long g_stResultLibVer; /* 结果绑定的库版本指纹,库变标旧 */
static unsigned long long g_stScanLibVer;   /* 扫描开始快照指纹,中途改库拦截 */
static int g_stPendingNote;             /* 上次更换可能崩溃中断,提示重扫 */
static int g_stWorkerCap = 128;         /* 资源判定后的并发上限 */
static char g_stResourceNote[160];      /* 低电量/发热/弱网/存储/时间提示 */
static volatile int g_stCellular;       /* NWPath expensive=蜂窝/热点 */
static void *g_stNWMonitor;
static int g_stLoaded;                  /* 已从 KV 载入上次结果 */
static id_t g_stPanel, g_stCard, g_stScroll, g_stContent;
static id_t g_stSubLabel, g_stProgLabel, g_stProgBar, g_stProgFill;
static id_t g_stStartBtn, g_stCancelBtn, g_stRestoreBtn;
static id_t g_stCapBg[5], g_stCapLab[5], g_stCapTap[5]; /* 胶囊可点直达分类 stale.captap */
static id_t g_stIgnoreBtn;   /* 忽略失效/恢复忽略 */
static id_t g_stFullBtn, g_stExportBtn, g_stUndoBtn, g_stNonBtn;
static int g_stCloseInstant;   /* stale.nooverlap 切dock即时移除不液态收回压滑动页 */
static id_t g_stFadeOverlay;   /* 展开/返回旧内容覆盖层:保留交叉淡出 stale.iso2 */
static double g_stCardW, g_stCardH;
static CtlCard g_stCtl;   /* 失效扫描统一展开界面(03:00面板移植):同其他工具ctlConnectedCard */
#define ST_TOP_Y 14.0
#define ST_SCROLL_Y (ST_TOP_Y + 206.0) /* 进度两行下移20 */
static int g_stExpandSkip, g_stExpandOk;   /* 折叠区可点展开/收起 */
static int g_stExpandGroup = -1;   /* 资源库分类卡:点卡展开该类,-1未展开 */
static int g_stAnimDir;
/* App资源库式展开 stale.applibanim:预览图标位置/行号存档,展开时网格图标
   从卡内3大1小位置飞到网格位放大,收回反向缩回卡内,同系统资源库视频 */
static double g_stCardFrame[5][4]; static int g_stCardFrameOk[5];
static double g_stPrevFrame[5][7][3]; static int g_stPrevRow[5][7]; static int g_stPrevN[5];
static int g_stHeroGroup = -1;
#define ST_HERO_DUR CE_TOOL_OPEN   /* ai.db102 失效扫描展开照工具栏开参数 */
static int g_stNonBusy;          /* 非商店修复进行中:取消/完成/失败必须复位 stale.nonreset */
static char g_stNonMsg[320];     /* 非商店修复状态文案:render不冲掉,取消后明示已取消 */
#define ST_GRID_POOL 72
#define ST_GRID_COLS 4
#define ST_GRID_CELLH 104.0
typedef struct { id_t box, iv, letter, badge, name, tap; int cell; } StCell;
static StCell g_stCells[ST_GRID_POOL]; static int g_stCellN;
static int *g_stExpIdx; static int g_stExpN;
static int *g_stExpAgg;   /* 聚合条数 stale.agg:同短名多区/多ID展示一条 */
static double g_stGridY, g_stGridCW;
static int g_stWinLo = -1, g_stWinHi = -1, g_stGridGen;
static id_t g_stThumbQ;   /* 展开+1/返回-1:下一次渲染播衔接动画 stale.anim */
static int g_stDeferThumb;   /* stale.perf2:动画期不入队解码/下载,动画完回填,防主队列回调抢帧闪屏卡顿 */
/* 分类卡=资源库正方形圆角盒:宽=高,圆角约边长1/4 stale.square */
#define ST_CARD_RADIUS_FRAC 0.25
#define ST_CARD_LABEL_H 42.0  /* 分类名+条数在卡下方 */
/* 失效扫描专属动画时长 stale.slowanim:用户2026-12-25定界面动画太快,
   打开/关闭同网页版按钮锚点液态蒙版展开/收回,放慢到打开0.68/关闭0.58,
   不动全局CE_TOOL_OPEN/CLOSE(0.38/0.30)免拖慢全App */
#define ST_ANIM_OPEN CE_TOOL_OPEN   /* ai.db102 失效扫描打开照工具栏开参数 */
#define ST_ANIM_CLOSE CE_TOOL_CLOSE   /* ai.db102 失效扫描关闭照工具栏关参数 */
#define ST_ANIM_FADE CE_TOOL_OPEN   /* ai.db102 展开内淡入照工具栏开参数 */
#define ST_ANIM_FADE_OUT CE_TOOL_CLOSE /* ai.db102 收回淡出照工具栏关参数 */
static int g_stProgTickOnly; /* stale.animfix 扫描tick只刷进度不全量重建结果列表 */
static int g_stPrevRunning = -1;
static double g_stAnimUntil; /* stale.animfix 展开/收回动画期防连点偷格 */
static char kStAnchorKey;   /* 单页打开锚点存associated,关闭原路收回 stale.liquidclose */
extern int sscanf(const char *str, const char *fmt, ...);   /* 无SDK头文件自声明 */

static const char *stRegionName(const char *r) {
    if (!r || !r[0]) return "未标注区服";
    if (!strcasecmp(r, "cn")) return "国区";
    if (!strcasecmp(r, "us")) return "美区";
    if (!strcasecmp(r, "hk")) return "港区";
    if (!strcasecmp(r, "tw")) return "台区";
    if (!strcasecmp(r, "jp")) return "日区";
    if (!strcasecmp(r, "sys")) return "系统应用";
    return r;
}
static int stRegionKnown(const char *r) {
    return r && (!strcasecmp(r,"cn") || !strcasecmp(r,"us") ||
                 !strcasecmp(r,"hk") || !strcasecmp(r,"tw") ||
                 !strcasecmp(r,"jp"));
}
/* 系统应用判定:区服标 sys 或 61 系统应用名录内(com.apple.* 商店应用不一刀切,照常查)。
   商店查不到属正常,归跳过不进查不到数(真机:设置/App Store 被报查不到) */
static int stIsSystemBid(const char *bid, const char *region) {
    if (region && !strcasecmp(region, "sys")) return 1;
    if (!bid || !bid[0]) return 0;
    for (int i = 0; i < SYS_APP_N; i++)
        if (strEqNoCase(bid, kSystemApps[i].bid)) return 1;
    return 0;
}
static void stSaveResults(void);
/* 忽略名单:失效保留条目用户可忽略不再报,存 KV,恢复忽略一键清 */
static int stIgnoredHas(const char *bid) {
    if (!storeReady() || !bid) return 0;
    long len = 0; char *txt = storeKvGet("stale_scan", "ignore", &len);
    if (!txt) return 0;
    int hit = 0; char *q = txt;
    while (*q && !hit) {
        char *eol = strchr(q, '\n'); if (eol) *eol = 0;
        if (strEqNoCase(q, bid)) hit = 1;
        if (!eol) break; q = eol + 1;
    }
    free(txt); return hit;
}
static int stIgnoreCount(void) {
    if (!storeReady()) return 0;
    long len = 0; char *txt = storeKvGet("stale_scan", "ignore", &len);
    if (!txt) return 0;
    int n = 0; for (char *q = txt; *q; q++) if (*q == '\n') n++;
    free(txt); return n;
}
static int stIgnoreGone(void) {   /* 把当前失效保留条目加入忽略名单 */
    if (!storeReady()) return 0;
    long len = 0; char *old = storeKvGet("stale_scan", "ignore", &len);
    size_t cap = 1024 + (size_t)(len > 0 ? len : 0) + (size_t)g_stN * 170;
    char *buf = (char *)malloc(cap); if (!buf) { free(old); return 0; }
    size_t w = 0;
    if (old && len > 0) w += (size_t)snprintf(buf, cap, "%s", old);
    free(old);
    int added = 0;
    for (int i = 0; i < g_stN; i++) {
        if (g_stRows[i].cls != ST_GONE) continue;
        if (stIgnoredHas(g_stRows[i].bid)) continue;
        w += (size_t)snprintf(buf + w, cap - w, "%s\n", g_stRows[i].bid);
        g_stRows[i].cls = ST_SKIP_IGNORED; added++;
    }
    int ok = added > 0 &&
        ids_kv_set(g_store, "stale_scan", "ignore", buf, (unsigned long)w) == 0;
    free(buf);
    if (ok) stSaveResults();
    return ok ? added : 0;
}
/* ID 格式边界:空/空格/非法字符不查商店,归跳过防误判失效 */
static int stBidWellFormed(const char *bid) {
    if (!bid || !bid[0]) return 0;   /* 无点号 ID(CtClient 中国电信)也是商店 ID,必查五区 stale.nodot */
    for (const char *q = bid; *q; q++) {
        char c = *q;
        int okc = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '.' || c == '-';
        if (!okc) return 0;
    }
    return 1;
}
/* 名字比对:自动判定只认完整相等(大小写不敏感);互为子串只作提示,
   不得据此自动确认同名/同开发商(短名冒充长名/开发商子串冒充) */
static int stNameSame(const char *a, const char *b) {
    if (!a || !b || !a[0] || !b[0]) return 0;
    return !strcasecmp(a, b);
}
static int stNameSubstring(const char *a, const char *b) {
    if (!a || !b || !a[0] || !b[0] || stNameSame(a, b)) return 0;
    return strstr(a, b) != NULL || strstr(b, a) != NULL;
}
/* lookup 查到同 ID 后的名字判定:完整相等=正常;子串近似只提示不自动改名;
   完全不同才算改名待更新;商店名缺失只证明在架,不判改名 */
static int stFoundCls(StaleRow *r, const char *found) {
    if (!found || !found[0] || stNameSame(r->name, found)) return ST_OK;
    if (stNameSubstring(r->name, found)) {
        if (!r->note[0]) snprintf(r->note, sizeof(r->note),
            "商店名与库内名仅子串近似，未自动改名，可手动核对");
        return ST_OK;
    }
    snprintf(r->newName, sizeof(r->newName), "%s", found);
    return ST_RENAMED;
}
/* 短名 stale.short:商店长名带后缀(每日瑜伽-专业的…/Dianping: Discover…)
   搜索与比对只用短名,否则继任搜索搜不到/精确比对必失败,商店应用误跳 */
static void stShortName(char *dst, size_t cap, const char *src) {
    snprintf(dst, cap, "%s", src ? src : "");
    const char *seps[] = { " - ", "-", " —", " –", " |", ":", "：", "(", "（" };
    char *best = NULL;
    for (int i = 0; i < 9; i++) {
        char *q = strstr(dst, seps[i]);
        if (q && q - dst >= 4 && (!best || q < best)) best = q;
    }
    if (best) *best = 0;
    size_t L = strlen(dst);
    while (L > 0 && dst[L-1] == ' ') dst[--L] = 0;
}
static void stCleanField(char *dst, size_t cap, const char *src) {
    snprintf(dst, cap, "%s", src ? src : "");
    for (char *p = dst; *p; p++)
        if (*p == '\t' || *p == '\n' || *p == '\r') *p = ' ';
}

static void stIpaCleanupRepair(const char *reason);
/* ---- 核心批:库版本指纹/历史/日志/资源判定(新框架 SQLite KV) ---- */
typedef struct { unsigned long long *h; int n, cap; } StFpCtx;
static unsigned long long stFnv(const char *a, const char *b, const char *c) {
    unsigned long long h = 1469598103934665603ULL;
    const char *parts[3] = { a, b, c };
    for (int i = 0; i < 3; i++) {
        for (const unsigned char *q = (const unsigned char *)(parts[i] ? parts[i] : ""); *q; q++) {
            h ^= *q; h *= 1099511628211ULL;
        }
        h ^= 0xff; h *= 1099511628211ULL;
    }
    return h;
}
static int stFpCb(void *ctx, const IDSIdEntry *r, long long c, long long u) {
    (void)c; (void)u; StFpCtx *f = (StFpCtx *)ctx;
    if (f->n >= f->cap) {
        int nc = f->cap ? f->cap * 2 : 512;
        unsigned long long *nh = (unsigned long long *)realloc(f->h, sizeof(unsigned long long) * (size_t)nc);
        if (!nh) return 1;
        f->h = nh; f->cap = nc;
    }
    f->h[f->n++] = stFnv(r->bundle_id, r->region, r->store_name);
    return 0;
}
static int stCmpULL(const void *a, const void *b) {
    unsigned long long x = *(const unsigned long long *)a, y = *(const unsigned long long *)b;
    return x < y ? -1 : x > y ? 1 : 0;
}
/* 库版本指纹:逐行哈希排序后合并,与遍历顺序无关;事务内读到未提交态 */
static unsigned long long stLibFingerprint(void) {
    if (!storeReady()) return 0;
    StFpCtx f; memset(&f, 0, sizeof(f));
    if (ids_id_list(g_store, stFpCb, &f) != 0) { free(f.h); return 0; }
    if (f.n > 1) qsort(f.h, (size_t)f.n, sizeof(unsigned long long), stCmpULL);
    unsigned long long h = 1469598103934665603ULL ^ (unsigned long long)f.n;
    for (int i = 0; i < f.n; i++) { h ^= f.h[i]; h *= 1099511628211ULL; }
    free(f.h);
    return h;
}
static int stKvFlag(const char *key, int dflt) {
    if (!storeReady()) return dflt;
    long len = 0; char *t = storeKvGet("stale_scan", key, &len);
    if (!t || len <= 0) { free(t); return dflt; }
    int v = t[0] != '0'; free(t); return v;
}
static void stKvFlagSet(const char *key, int v) {
    if (storeReady()) ids_kv_set(g_store, "stale_scan", key, v ? "1" : "0", 1);
}
/* 换 ID 历史:KV 追加,保留最近 300 条 */
static void stHistoryAdd(const char *oldBid, const char *newBid,
                         const char *name, const char *region, const char *why) {
    if (!storeReady() || !oldBid || !newBid) return;
    long len = 0; char *old = storeKvGet("stale_scan", "history", &len);
    char line[640]; char nm[96]; stCleanField(nm, sizeof(nm), name);
    int ll = snprintf(line, sizeof(line), "%lld\t%s\t%s\t%s\t%s\t%s\n",
                      (long long)time(NULL), oldBid, newBid, nm,
                      region ? region : "", why ? why : "");
    size_t cap = (size_t)(len > 0 ? len : 0) + (size_t)ll + 1;
    char *buf = (char *)malloc(cap); if (!buf) { free(old); return; }
    size_t w = 0;
    if (old && len > 0) w += (size_t)snprintf(buf, cap, "%s", old);
    free(old);
    w += (size_t)snprintf(buf + w, cap - w, "%s", line);
    int lines = 0; for (size_t i = 0; i < w; i++) if (buf[i] == '\n') lines++;
    char *start = buf;
    while (lines > 300 && *start) { if (*start++ == '\n') lines--; }
    ids_kv_set(g_store, "stale_scan", "history", start, (unsigned long)(w - (size_t)(start - buf)));
    free(buf);
}
/* 崩溃半程日志:更换事务前置位、提交后清;残留=上次可能中断 */
static void stJournalBegin(void) { stKvFlagSet("pending_fix", 1); }
static void stJournalEnd(void) {
    if (storeReady()) ids_kv_delete(g_store, "stale_scan", "pending_fix");
}
/* 资源判定:低电量/低电量模式/发热降并发,不砍功能 */
static int stResourceCap(void) {
    int cap = 128; const char *why = "";
    id_t pi = K("NSProcessInfo") ? m0(K("NSProcessInfo"), "processInfo") : NULL;
    long thermal = (pi && respondsTo(pi, "thermalState")) ? (long)mLL(pi, "thermalState") : 0;
    int lowPower = (pi && respondsTo(pi, "isLowPowerModeEnabled"))
        ? (int)mLL(pi, "isLowPowerModeEnabled") : 0;
    id_t dev = K("UIDevice") ? m0(K("UIDevice"), "currentDevice") : NULL;
    double batt = -1; long bstate = 0;
    if (dev && respondsTo(dev, "batteryLevel")) {
        if (respondsTo(dev, "setBatteryMonitoringEnabled:"))
            vBool(dev, "setBatteryMonitoringEnabled:", 1);
        batt = mFloat(dev, "batteryLevel");
        if (respondsTo(dev, "batteryState")) bstate = (long)mLL(dev, "batteryState");
    }
    int charging = bstate == 2 || bstate == 3; /* charging/full */
    if (thermal >= 2) { cap = 4; why = "设备发热，已降并发"; }
    else if (lowPower) { cap = 8; why = "低电量模式，已降并发"; }
    else if (batt >= 0 && batt < 0.20 && !charging) { cap = 4; why = "电量低，已降并发"; }
    else if (thermal == 1 || (batt >= 0 && batt < 0.35 && !charging)) {
        cap = 16; why = "电量/温度偏紧，已降并发";
    }
    g_stWorkerCap = cap;
    if (why[0]) snprintf(g_stResourceNote, sizeof(g_stResourceNote), "%s（%d 路）", why, cap);
    return cap;
}
static long long stFreeBytes(void) {
    id_t fm = filesDefaultManager();
    if (!fm || !g_root[0]) return -1;
    id_t attrs = m2(fm, "attributesOfFileSystemForPath:error:", ns(g_root), NULL);
    if (!attrs || !respondsTo(attrs, "objectForKey:")) return -1;
    id_t v = m1(attrs, "objectForKey:", ns("NSFileSystemFreeSize"));
    return v ? (long long)mLL(v, "longLongValue") : -1;
}
/* 存储不足清理提示:<50MB 拦截写入类操作并给清理入口文案 */
static int stStorageOk(const char *what) {
    long long freeB = stFreeBytes();
    if (freeB >= 0 && freeB < 50LL * 1024 * 1024) {
        char msg[320];
        snprintf(msg, sizeof(msg),
            "存储空间只剩约 %lld MB，%s已暂停，防写坏 ID 库。先清理修复副本/缩略图缓存或删大文件再试。",
            freeB / (1024 * 1024), what ? what : "操作");
        showNotice("存储不足", msg, 2);
        return 0;
    }
    if (freeB >= 0 && freeB < 200LL * 1024 * 1024)
        snprintf(g_stResourceNote, sizeof(g_stResourceNote),
                 "存储只剩约 %lld MB，建议清理缓存", freeB / (1024 * 1024));
    return 1;
}
static int stCleanupCaches(void) {
    stIpaCleanupRepair("storage-cleanup");
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Library/Caches/IDIconStudio/thumbs", g_root);
    id_t fm = filesDefaultManager();
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:", ns(dir), NULL) : NULL;
    int removed = 0;
    if (names && respondsTo(names, "count"))
        for (unsigned long i = 0; i < countOf(names); i++) {
            char child[MAX_PATH];
            snprintf(child, sizeof(child), "%s/%s", dir, utf8(atIndex(names, i)));
            if (removeEntry(fm, child)) removed++;
        }
    crumbLog(STALE_NAME "清理缓存 thumbs=%d", removed);
    return removed;   /* 空状态死按钮:调用方按实数报,不假报已清理 */
}
/* 系统时间异常:早于 2024 或上次结果在未来,过期判定不可信只提示 */
static int stTimeAnomaly(void) {
    long long now = (long long)time(NULL);
    return now < 1704067200LL || (g_stWhen > 0 && g_stWhen > now + 86400);
}
extern void *dispatch_queue_create(const char *label, void *attr);
/* 蜂窝判定:NWPath expensive(蜂窝/热点),供 4G 图标下载开关 */
static void stNetMonitorStart(void) {
    if (g_stNWMonitor) return;
    void *h = dlopen("/System/Library/Frameworks/Network.framework/Network", 1);
    if (!h) h = dlopen("/usr/lib/libnetwork.dylib", 1);
    void *(*monCreate)(void) = h ? (void *(*)(void))dlsym(h, "nw_path_monitor_create") : NULL;
    void (*setHandler)(void *, void *) = h ?
        (void (*)(void *, void *))dlsym(h, "nw_path_monitor_set_update_handler") : NULL;
    void (*setQueue)(void *, void *) = h ?
        (void (*)(void *, void *))dlsym(h, "nw_path_monitor_set_queue") : NULL;
    void (*monStart)(void *) = h ?
        (void (*)(void *))dlsym(h, "nw_path_monitor_start") : NULL;
    if (!monCreate || !setHandler || !setQueue || !monStart) return;
    void *mon = monCreate(); if (!mon) return;
    void *handler = _Block_copy(^(void *path) {
        void *hh = dlopen("/System/Library/Frameworks/Network.framework/Network", 1);
        int (*isExp)(void *) = hh ? (int (*)(void *))dlsym(hh, "nw_path_is_expensive") : NULL;
        if (path && isExp) g_stCellular = isExp(path) ? 1 : 0;
    });
    setHandler(mon, handler); _Block_release(handler);
    void *q = dispatch_queue_create("idiconstudio.stale.path", NULL);
    if (q) setQueue(mon, q);
    monStart(mon);
    g_stNWMonitor = mon;
}
/* 名字归一:繁转简+拼音去调+小写去标点,繁简/拼音/英文近似候选比对 */
static void stNormName(const char *name, char *out, size_t cap) {
    out[0] = 0;
    if (!name || !name[0]) return;
    id_t str = ns(name); id_t t = str;
    if (t && respondsTo(t, "stringByApplyingTransform:options:")) {
        id_t a = mCN(t, "stringByApplyingTransform:options:", ns("Traditional-Simplified"), 0UL);
        if (a) t = a;
        id_t b = mCN(t, "stringByApplyingTransform:options:", ns("Mandarin-Latin"), 0UL);
        if (b) t = b;
        id_t c = mCN(t, "stringByApplyingTransform:options:", ns("Latin-ASCII"), 0UL);
        if (c) t = c;
    }
    const char *u = t ? utf8(t) : name;
    size_t w = 0;
    for (const unsigned char *q = (const unsigned char *)u; *q && w + 1 < cap; q++) {
        unsigned char c = *q;
        if (c >= 'A' && c <= 'Z') c += 32;
        if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c >= 0x80)
            out[w++] = (char)c;
    }
    out[w] = 0;
}
static void stSetCandidate(StaleRow *r, int hint, const char *bid,
                           const char *name, const char *region,
                           const char *dev, const char *note) {
    if (r->candBid[0]) return;   /* 只留首个候选提示,不堆冗余 */
    r->hint = hint;
    snprintf(r->candBid, sizeof(r->candBid), "%s", bid ? bid : "");
    snprintf(r->candName, sizeof(r->candName), "%s", name ? name : "");
    snprintf(r->candRegion, sizeof(r->candRegion), "%s", region ? region : "");
    snprintf(r->candDev, sizeof(r->candDev), "%s", dev ? dev : "");
    if (note) snprintf(r->note, sizeof(r->note), "%s", note);
}
/* ---- 结果/备份持久化(SQLite KV) ---- */
static void stSaveResults(void) {
    if (!storeReady()) return;
    size_t cap = 1024 + (size_t)(g_stN > 0 ? g_stN : 1) * 1100;
    char *buf = (char *)malloc(cap);
    if (!buf) return;
    size_t len = 0;
    /* 头行带库版本指纹:结果与库版本绑定,库变标旧 */
    len += (size_t)snprintf(buf + len, cap - len, "%lld\t%d\t%llu\n",
                            g_stWhen, g_stN, g_stResultLibVer);
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        char nm[96], nn[96];
        stCleanField(nm, sizeof(nm), r->name);
        stCleanField(nn, sizeof(nn), r->newName);
        char cn[96], nt[192];
        stCleanField(cn, sizeof(cn), r->candName);
        stCleanField(nt, sizeof(nt), r->note);
        len += (size_t)snprintf(buf + len, cap - len,
            "%s\t%s\t%s\t%d\t%s\t%s\t%d\t%d\t%s\t%s\t%s\t%s\t%d\t%s\t%d\n",
            r->bid, r->region, nm, r->cls, nn, r->newBid,
            r->fixed, r->candN, r->origRegion, r->candBid, cn,
            r->candRegion, r->hint, nt, r->netFail);
        if (len + 1100 >= cap) break;
    }
    ids_kv_set(g_store, "stale_scan", "last", buf, (unsigned long)len);
    free(buf);
}
static int stSplit(char *line, char **f, int maxf) {
    int fc = 0; f[fc++] = line;
    for (char *q = line; *q && fc < maxf; q++)
        if (*q == '\t') { *q = 0; f[fc++] = q + 1; }
    return fc;
}
static void stLoadResults(void) {
    if (g_stLoaded || g_stRunning) return;
    g_stLoaded = 1;
    storeEnsureOpen();
    if (!storeReady()) return;
    long len = 0;
    char *txt = storeKvGet("stale_scan", "last", &len);
    if (!txt || len <= 0) { free(txt); return; }
    char *p = txt;
    char *eol = strchr(p, '\n');
    if (!eol) { free(txt); return; }
    *eol = 0;
    char *hf[3];
    int hfc = stSplit(p, hf, 3);
    if (hfc >= 1) g_stWhen = atoll(hf[0]);
    if (hfc >= 3) { unsigned long long v=0; for (const char *q=hf[2]; *q>='0'&&*q<='9'; q++) v=v*10+(unsigned long long)(*q-'0'); g_stResultLibVer=v; }
    g_stPendingNote = stKvFlag("pending_fix", 0);
    if (g_stPendingNote) stJournalEnd();   /* 只提示一次,结果以库为准 */
    p = eol + 1;
    int cap = 256, n = 0;
    StaleRow *rows = (StaleRow *)calloc((size_t)cap, sizeof(StaleRow));
    if (!rows) { free(txt); return; }
    while (*p) {
        eol = strchr(p, '\n');
        if (eol) *eol = 0;
        if (p[0]) {
            char *f[15];
            int fc = stSplit(p, f, 15);
            if (fc >= 4 && f[0][0]) {
                if (n >= cap) {
                    cap *= 2;
                    StaleRow *nr = (StaleRow *)realloc(rows,
                        sizeof(StaleRow) * (size_t)cap);
                    if (!nr) break;
                    rows = nr;
                }
                StaleRow *r = &rows[n];
                memset(r, 0, sizeof(*r));
                snprintf(r->bid, sizeof(r->bid), "%s", f[0]);
                snprintf(r->region, sizeof(r->region), "%s", f[1]);
                snprintf(r->name, sizeof(r->name), "%s", f[2]);
                r->cls = atoi(f[3]);
                if (fc > 4) snprintf(r->newName, sizeof(r->newName), "%s", f[4]);
                if (fc > 5) snprintf(r->newBid, sizeof(r->newBid), "%s", f[5]);
                if (fc > 6) r->fixed = atoi(f[6]);
                if (fc > 7) r->candN = atoi(f[7]);
                if (fc > 9) snprintf(r->candBid, sizeof(r->candBid), "%s", f[9]);
                if (fc > 10) snprintf(r->candName, sizeof(r->candName), "%s", f[10]);
                if (fc > 11) snprintf(r->candRegion, sizeof(r->candRegion), "%s", f[11]);
                if (fc > 12) r->hint = atoi(f[12]);
                if (fc > 13) snprintf(r->note, sizeof(r->note), "%s", f[13]);
                if (fc > 14) r->netFail = atoi(f[14]);
                if (fc > 8) snprintf(r->origRegion, sizeof(r->origRegion), "%s", f[8]);
                else {
                    snprintf(r->origRegion, sizeof(r->origRegion), "%s", r->region);
                    /* 旧版结果兼容:系统应用旧查不到按新口径重分类,
                       其余旧查不到保留待重扫定性,不拿旧数据误导 */
                    if (r->cls == ST_UNKNOWN && stIsSystemBid(r->bid, r->region))
                        r->cls = ST_SKIP_SYS;
                }
                n++;
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    free(txt);
    free(g_stRows);
    g_stRows = rows; g_stN = n;
}
/* 覆盖前备份:ID 库全字段快照进 KV,还原按快照整库回滚 */
typedef struct { char *buf; size_t len, cap; int n; } StBakCtx;
static int stBakCb(void *ctx, const IDSIdEntry *r,
                   long long c, long long u) {
    (void)c; (void)u;
    StBakCtx *b = (StBakCtx *)ctx;
    char in[96], sn[96], dv[96], sr[48];
    stCleanField(in, sizeof(in), r->input_name);
    stCleanField(sn, sizeof(sn), r->store_name);
    stCleanField(dv, sizeof(dv), r->developer);
    stCleanField(sr, sizeof(sr), r->source);
    if (b->len + 700 >= b->cap) {
        size_t nc = b->cap * 2 + 8192;
        char *nb = (char *)realloc(b->buf, nc);
        if (!nb) return 1;
        b->buf = nb; b->cap = nc;
    }
    /* bundle_id/region/version 为 DB 原始字段长度无界:单行超剩余空间时
       snprintf 返回 would-be 长度,旧累加使 len 跳过 cap,下一行堆溢写 */
    b->len += snClamp(snprintf(b->buf + b->len, b->cap - b->len,
        "%s\t%s\t%s\t%s\t%s\t%s\t%.3f\t%s\n",
        r->bundle_id, r->region, in, sn, dv, r->version, r->score, sr),
        b->cap - b->len);
    b->n++;
    return 0;
}
/* 备份格式 v2:头行 时间戳\t条数\t正文FNV-1a64校验和;旧格式仅时间戳。
   还原先全量解析校验(条数/字段/校验和/重复/格式)进内存,全合法才
   开事务 clear+写入;损坏备份逐级试更旧一份,绝不拿半截备份清库。 */
extern double strtod(const char *, char **);
typedef struct {
    char bid[160], region[8], in[96], sn[96], dv[96], ver[256], src[48];
    double score;
} StBakRow;
static unsigned long long stBakHash(const char *buf, size_t len) {
    unsigned long long h = 1469598103934665603ULL;
    for (size_t i = 0; i < len; i++) {
        h ^= (unsigned char)buf[i];
        h *= 1099511628211ULL;
    }
    return h;
}
static int stBakField(char *dst, size_t cap, const char *b, const char *e) {
    size_t n = (size_t)(e - b);
    if (n >= cap) return 0;
    memcpy(dst, b, n); dst[n] = 0;
    return 1;
}
static int stBakRegionOk(const char *r) {
    size_t n = strlen(r);
    if (n == 0) return 1;              /* 空串=未标注,合法 */
    if (n < 2 || n > 7) return 0;
    for (size_t i = 0; i < n; i++) {
        char c = r[i];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))) return 0;
    }
    return 1;
}
/* 全量校验解析:成功返回行数并把行给 *outRows(调用方 free),失败 -1。
   不改输入缓冲;任一行不合法整份作废,不做部分还原。 */
static int stBakParse(const char *txt, long len, StBakRow **outRows) {
    *outRows = NULL;
    if (!txt || len <= 0) return -1;
    for (long i = 0; i < len; i++) if (!txt[i]) return -1;   /* 内嵌 NUL=损坏 */
    const char *eol = (const char *)memchr(txt, '\n', (size_t)len);
    if (!eol) return -1;
    /* 头行:1 字段旧格式 / 3 字段 v2 */
    char head[96];
    if (!stBakField(head, sizeof(head), txt, eol)) return -1;
    char *hf[4]; int hfc = stSplit(head, hf, 4);
    if (hfc != 1 && hfc != 3) return -1;
    for (const char *q = hf[0]; ; q++) {
        if (!*q) { if (q == hf[0]) return -1; break; }
        if (*q < '0' || *q > '9') return -1;
    }
    const char *body = eol + 1;
    size_t bodyLen = (size_t)(txt + len - body);
    long wantRows = -1;
    if (hfc == 3) {
        char *endp = NULL;
        wantRows = strtol(hf[1], &endp, 10);
        if (!endp || *endp || wantRows < 0 || wantRows > 100000) return -1;
        unsigned long long wantHash = 0;
        if (strlen(hf[2]) != 16) return -1;
        for (int i = 0; i < 16; i++) {
            char c = hf[2][i]; int v;
            if (c >= '0' && c <= '9') v = c - '0';
            else if (c >= 'a' && c <= 'f') v = c - 'a' + 10;
            else return -1;
            wantHash = (wantHash << 4) | (unsigned long long)v;
        }
        if (stBakHash(body, bodyLen) != wantHash) return -1;
    }
    if (bodyLen > 0 && body[bodyLen - 1] != '\n') return -1;  /* 尾行截断 */
    int cap = 256, n = 0;
    StBakRow *rows = (StBakRow *)calloc((size_t)cap, sizeof(StBakRow));
    /* 重复 bid+region 哈希集(大小写不敏感),防 upsert 折叠丢行 */
    int setCap = 16384;
    int *set = (int *)calloc((size_t)setCap, sizeof(int));
    if (!rows || !set) { free(rows); free(set); return -1; }
    const char *p = body, *fin = body + bodyLen;
    int bad = 0;
    while (p < fin && !bad) {
        const char *le = (const char *)memchr(p, '\n', (size_t)(fin - p));
        if (!le || le == p) { bad = 1; break; }               /* 空行=损坏 */
        /* 切 8 字段,多于 8 个 tab 即损坏 */
        const char *fb[9], *fe[9]; int fc = 0;
        const char *seg = p;
        for (const char *q = p; q <= le; q++) {
            if (q == le || *q == '\t') {
                if (fc >= 9) { bad = 1; break; }
                fb[fc] = seg; fe[fc] = q; fc++; seg = q + 1;
            }
        }
        if (bad || fc != 8) { bad = 1; break; }
        if (n >= cap) {
            cap *= 2;
            StBakRow *nr = (StBakRow *)realloc(rows, sizeof(StBakRow) * (size_t)cap);
            if (!nr) { bad = 1; break; }
            rows = nr;
        }
        StBakRow *r = &rows[n];
        memset(r, 0, sizeof(*r));
        char scoreBuf[32];
        if (!stBakField(r->bid, sizeof(r->bid), fb[0], fe[0]) ||
            !stBakField(r->region, sizeof(r->region), fb[1], fe[1]) ||
            !stBakField(r->in, sizeof(r->in), fb[2], fe[2]) ||
            !stBakField(r->sn, sizeof(r->sn), fb[3], fe[3]) ||
            !stBakField(r->dv, sizeof(r->dv), fb[4], fe[4]) ||
            !stBakField(r->ver, sizeof(r->ver), fb[5], fe[5]) ||
            !stBakField(scoreBuf, sizeof(scoreBuf), fb[6], fe[6]) ||
            !stBakField(r->src, sizeof(r->src), fb[7], fe[7])) { bad = 1; break; }
        if (!stBidWellFormed(r->bid) || !stBakRegionOk(r->region)) { bad = 1; break; }
        char *endp = NULL;
        r->score = strtod(scoreBuf, &endp);
        if (!endp || *endp || !(r->score == -1.0 ||
            (r->score >= 0.0 && r->score <= 1.0))) { bad = 1; break; }
        /* 重复键检查 */
        {
            char key[176];
            snprintf(key, sizeof(key), "%s\t%s", r->bid, r->region);
            for (char *q = key; *q; q++)
                if (*q >= 'A' && *q <= 'Z') *q = (char)(*q + 32);
            unsigned long long h = stBakHash(key, strlen(key));
            int slot = (int)(h & (unsigned long long)(setCap - 1));
            int probes = 0;
            while (set[slot] && probes < setCap) {
                StBakRow *o = &rows[set[slot] - 1];
                if (strEqNoCase(o->bid, r->bid) &&
                    !strcasecmp(o->region, r->region)) { bad = 1; break; }
                slot = (slot + 1) & (setCap - 1); probes++;
            }
            if (bad || probes >= setCap) { bad = 1; break; }
            set[slot] = n + 1;
        }
        n++;
        p = le + 1;
    }
    free(set);
    if (bad || (wantRows >= 0 && n != wantRows)) { free(rows); return -1; }
    *outRows = rows;
    return n;
}
static int stBackupLib(void) {
    if (!storeReady()) return 0;
    StBakCtx b; memset(&b, 0, sizeof(b));
    b.cap = 65536; b.buf = (char *)malloc(b.cap);
    if (!b.buf) return 0;
    b.buf[0] = 0; b.len = 0;   /* 正文先行,头行后拼(带条数+校验和) */
    if (ids_id_list(g_store, stBakCb, &b) != 0) { free(b.buf); return 0; }
    char head[96];
    int hn = snprintf(head, sizeof(head), "%lld\t%d\t%016llx\n",
                      (long long)time(NULL), b.n,
                      stBakHash(b.buf, b.len));
    if (hn <= 0 || hn >= (int)sizeof(head)) { free(b.buf); return 0; }
    size_t total = (size_t)hn + b.len;
    char *full = (char *)malloc(total + 1);
    if (!full) { free(b.buf); return 0; }
    memcpy(full, head, (size_t)hn);
    memcpy(full + hn, b.buf, b.len);
    full[total] = 0;
    free(b.buf);
    /* 写前自校验:自己产的备份必须能完整解析,否则不轮转不覆盖旧备份 */
    StBakRow *chk = NULL;
    int chkN = stBakParse(full, (long)total, &chk);
    free(chk);
    if (chkN != b.n) { free(full); return 0; }
    /* 备份保留2份提升为5份:backup/backup_prev/backup2..4 逐级轮转,
       主备份损坏逐级回退,多轮更换各有退路 */
    {
        const char *keys[5] = { "backup", "backup_prev", "backup2", "backup3", "backup4" };
        for (int i = 4; i >= 1; i--) {
            long plen = 0; char *prev = storeKvGet("stale_scan", keys[i - 1], &plen);
            if (prev && plen > 0)
                ids_kv_set(g_store, "stale_scan", keys[i], prev, (unsigned long)plen);
            free(prev);
        }
    }
    int ok = ids_kv_set(g_store, "stale_scan", "backup",
                        full, (unsigned long)total) == 0;
    free(full);
    if (ok) crumbLog(STALE_NAME "覆盖前备份 rows=%d", b.n);
    return ok;
}
static int stHasBackup(void) {
    if (!storeReady()) return 0;
    return ids_kv_get(g_store, "stale_scan", "backup", NULL, 0) > 0;
}
static int stRestoreLib(void) {
    if (!storeReady()) return 0;
    /* 逐级试 5 份:全量校验通过才用;损坏份跳过不清空现库 */
    StBakRow *rows = NULL; int n = -1;
    {
        const char *keys[5] = { "backup", "backup_prev", "backup2", "backup3", "backup4" };
        long cur = ids_id_count(g_store);
        for (int i = 0; i < 5 && n < 0; i++) {
            long len = 0;
            char *txt = storeKvGet("stale_scan", keys[i], &len);
            if (!txt || len <= 0) { free(txt); continue; }
            int pn = stBakParse(txt, len, &rows);
            free(txt);
            if (pn < 0) {
                appLog(STALE_NAME "备份 %s 校验失败,试更旧一份", keys[i]);
                continue;
            }
            if (pn == 0 && cur > 0) {   /* 空备份还原非空库=疑似损坏,不清库 */
                appLog(STALE_NAME "备份 %s 为空但现库 %ld 条,拒绝清空", keys[i], cur);
                free(rows); rows = NULL;
                continue;
            }
            n = pn;
        }
    }
    if (n < 0) return 0;
    if (ids_store_begin(g_store) != 0) { free(rows); return 0; }
    int bad = ids_id_clear(g_store) != 0, wrote = 0;
    for (int i = 0; i < n && !bad; i++) {
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = rows[i].bid; e.region = rows[i].region;
        e.input_name = rows[i].in; e.store_name = rows[i].sn;
        e.developer = rows[i].dv; e.version = rows[i].ver;
        e.score = rows[i].score; e.source = rows[i].src;
        if (ids_id_upsert(g_store, &e) != 0) bad = 1;
        else wrote++;
    }
    if (!bad && wrote != n) bad = 1;
    if (bad || ids_store_commit(g_store) != 0) {
        ids_store_rollback(g_store);   /* 事务回滚,原数据原样保留 */
        free(rows);
        appLog(STALE_NAME "还原失败已回滚 %s", ids_store_last_error(g_store));
        return 0;
    }
    free(rows);
    loadDbEntries();
    /* 还原后绑定按备份前口径回迁:自动更换迁走的绑定迁回旧 ID;
       新 ID 还在库里(本就是独立条目)时不动它的绑定防误迁 */
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        if (r->fixed == 2 && r->newBid[0] && !dbHasBid(r->newBid)) {
            const char *mp = mapGet(r->newBid);
            if (mp && mp[0]) {
                char path[MAX_PATH];
                snprintf(path, sizeof(path), "%s", mp);
                mapRemoveBid(r->newBid);
                mapSet(r->bid, path);
            }
            r->fixed = 0; r->cls = ST_GONE;
        } else if (r->fixed == 1) {
            r->fixed = 0; r->cls = ST_RENAMED;
        }
    }
    storeExportIdSnapshot();
    stSaveResults();
    crumbLog(STALE_NAME "已还原备份 rows=%d", n);
    return 1;
}
/* ---- 扫描工人 ---- */
typedef struct { int *idx; int n; char region[8]; int failed; } StBatch;
static StBatch *g_stBatches; static int g_stBatchN;
static volatile int g_stTickPending;
static void stTickMain(void) {
    /* heat.stale:128工人逐批/逐条派发主线程tick合并,防主线程被
       进度刷新淹没;定案tick不丢(pending清零在onStaleScanTick) */
    if (!__sync_bool_compare_and_swap(&g_stTickPending, 0, 1)) return;
    if (g_actionTarget)
        mTSel(g_actionTarget,
              "performSelectorOnMainThread:withObject:waitUntilDone:",
              S("doStaleScanTick"), NULL, 0);
    else g_stTickPending = 0;
}
static void stBatchRun(StBatch *bt) {
    static __thread char url[40000];
    int w = snprintf(url, sizeof(url),
                     "https://itunes.apple.com/lookup?bundleId=");
    for (int i = 0; i < bt->n; i++)
        w += snprintf(url + w, sizeof(url) - (size_t)w, "%s%s",
                      i ? "," : "", g_stRows[bt->idx[i]].bid);
    snprintf(url + w, sizeof(url) - (size_t)w,
             "&country=%s&entity=software", bt->region);
    int status = 0;
    id_t data = httpGetSyncStatus(url, &status);
    if (status == 429 || status >= 500) {   /* 限流/服务端错:退避重试一次 */
        usleep(1000000);
        if (data) v0(data, "release");
        data = httpGetSyncStatus(url, &status);
    }
    id_t root = (status != 200) ? NULL : jsonFromData(data);   /* 非200一律查不到,不误判下架 */
    if (!root) {   /* 网络失败/限流:整批查不到,不误判下架 */
        if (data) v0(data, "release");
        bt->failed = 1;
        __sync_fetch_and_add(&g_stBatchFail, 1);
        for (int i = 0; i < bt->n; i++) {
            g_stRows[bt->idx[i]].cls = ST_UNKNOWN;
            g_stRows[bt->idx[i]].netFail = 1;
            snprintf(g_stRows[bt->idx[i]].note,
                     sizeof(g_stRows[bt->idx[i]].note),
                     "弱网/限流查不到，未判下架，稍后重试");
        }
        __sync_fetch_and_add(&g_stDone, bt->n);
        stTickMain();
        return;
    }
    id_t arr = isKindOf(root, "NSDictionary")
        ? m1(root, "objectForKey:", ns("results")) : NULL;
    /* 先把命中结果抄进本地表再释放 JSON */
    typedef struct { char bid[160]; char name[96]; char minOs[16]; } Hit;
    Hit *hits = (Hit *)calloc(128, sizeof(Hit));
    int hn = 0;
    if (!hits || !arr || !isKindOf(arr, "NSArray") || countOf(arr) > 128) {
        /* 结构异常/OOM/结果超批容量:归查不到,不把整批误判下架 */
        if (data) v0(data, "release");
        free(hits);
        bt->failed = 1;
        __sync_fetch_and_add(&g_stBatchFail, 1);
        for (int i = 0; i < bt->n; i++) {
            g_stRows[bt->idx[i]].cls = ST_UNKNOWN;
            g_stRows[bt->idx[i]].netFail = 1;
            snprintf(g_stRows[bt->idx[i]].note,
                     sizeof(g_stRows[bt->idx[i]].note),
                     "接口结构异常或内存不足查不到，未判下架，稍后重试");
        }
        __sync_fetch_and_add(&g_stDone, bt->n);
        stTickMain();
        return;
    }
    if (arr && isKindOf(arr, "NSArray")) {
        long k = countOf(arr);
        for (long i = 0; i < k && hn < 128; i++) {
            id_t it = atIndex(arr, i);
            if (!it || !isKindOf(it, "NSDictionary")) continue;
            const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
            const char *nm = utf8(m1(it, "objectForKey:", ns("trackName")));
            if (!bid[0]) continue;
            snprintf(hits[hn].bid, sizeof(hits[0].bid), "%s", bid);
            snprintf(hits[hn].name, sizeof(hits[0].name), "%s", nm);
            snprintf(hits[hn].minOs, sizeof(hits[0].minOs), "%s",
                     utf8(m1(it, "objectForKey:", ns("minimumOsVersion"))));
            hn++;
        }
    }
    if (data) v0(data, "release");
    for (int i = 0; i < bt->n; i++) {
        StaleRow *r = &g_stRows[bt->idx[i]];
        const char *found = NULL;
        for (int h = 0; h < hn; h++)
            if (strEqNoCase(hits[h].bid, r->bid)) {
                found = hits[h].name;
                snprintf(r->minOs, sizeof(r->minOs), "%s", hits[h].minOs);
                break;
            }
        if (found) {
            if (!stRegionKnown(r->region))   /* 未标注区服查到即回填该区 */
                snprintf(r->region, sizeof(r->region), "%s", bt->region);
            r->cls = stFoundCls(r, found);
        } else if (stRegionKnown(r->region)) r->cls = ST_GONE;
        else r->cls = ST_UNKNOWN;   /* 未标注区服查不到不判下架 */
    }
    free(hits);
    bt->failed = 0;
    __sync_fetch_and_add(&g_stDone, bt->n);
    stTickMain();
}
/* 失效继任搜索:原名在该区服官方搜索,精确同名候选计数 */
static volatile int g_stNextSearch;
static int *g_stSearchIdx; static int g_stSearchN;
/* 公开接口查非商店 ID:多源公开搜索 Bundle ID 字符串佐证真实 ID。
   只带 Bundle ID,不带应用名/用户数据;默认关,用户在菜单首次同意开启后才发。
   来源 56 个(2026-12-29 逐个 curl 验证可达 200,样本 com.tencent.xin,
   精确包源用该源内存在的包):官方商店 13 区 lookup+美区搜索/Play/
   F-Droid/Aptoide/APKMirror/应用宝、主题源 appfilter 7 个+AltStore/
   QuarkSource 源清单、GitHub/GitLab/Gitea 仓库、搜索引擎 4 个、
   包注册表/插件源等。判据分型防回显误报:NEEDLE=正文含完整 ID
   (查询词不回显的接口);COUNT=正文 ID 出现次数达阈值(搜索引擎/
   APKMirror 页面回显查询词,阈值按真实 ID 与不存在 ID 对照校准);
   TOTAL=JSON 计数键>0;ARRAY=结果数组非空;EXACT=精确包页 200 命中
   404 未收录;STATIC=主题/源清单整表下载一次缓存后查 ID。
   并发限流:单条 6 路工人、同时最多 2 条在查(≤12 请求在飞,远低于
   全局 128 闸门),20 秒截止后未启动来源跳过;失败/限流/超时来源
   跳过并明示计数与名单(行内 note 给计数,全名单进日志),不误判。
   命中只作佐证提示,不自动确认/换 ID。GitHub 代码搜索未登录 401
   已弃用,只用仓库搜索。圆角/UI 本段不涉及,一律不动。 */
enum { ST_SRC_NEEDLE, ST_SRC_COUNT, ST_SRC_TOTAL, ST_SRC_ARRAY,
       ST_SRC_EXACT, ST_SRC_STATIC };
typedef struct { const char *name; const char *url; const char *key;
                 int kind; int thresh; } StSrc;
static const StSrc kStPublicSources[] = {
    { "GitHub仓库", "https://api.github.com/search/repositories?q=%s", "\"total_count\":", ST_SRC_TOTAL, 0 },
    { "App Store美区", "https://itunes.apple.com/lookup?bundleId=%s&country=us&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Lawnicons主题", "https://raw.githubusercontent.com/LawnchairLauncher/lawnicons/develop/app/assets/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "F-Droid", "https://f-droid.org/api/v1/packages/%s", NULL, ST_SRC_EXACT, 0 },
    { "DuckDuckGo接口", "https://api.duckduckgo.com/?q=%22%s%22&format=json&no_html=1", NULL, ST_SRC_NEEDLE, 0 },
    { "GitLab项目", "https://gitlab.com/api/v4/projects?search=%s&per_page=5", "[{", ST_SRC_ARRAY, 0 },
    { "App Store国区", "https://itunes.apple.com/lookup?bundleId=%s&country=cn&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Arcticons主题", "https://raw.githubusercontent.com/Arcticons-Team/Arcticons/main/app/src/main/res/xml/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "Google Play", "https://play.google.com/store/apps/details?id=%s", NULL, ST_SRC_EXACT, 0 },
    { "Brave搜索", "https://search.brave.com/search?q=%22%s%22", NULL, ST_SRC_COUNT, 30 },
    { "Gitea仓库", "https://gitea.com/api/v1/repos/search?q=%s&limit=5", "\"data\":[{", ST_SRC_ARRAY, 0 },
    { "App Store港区", "https://itunes.apple.com/lookup?bundleId=%s&country=hk&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Delta主题", "https://raw.githubusercontent.com/Delta-Icons/android/master/app/src/main/assets/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "Aptoide", "https://ws75.aptoide.com/api/7/apps/search?query=%s&limit=5", "\"total\":", ST_SRC_TOTAL, 0 },
    { "DuckDuckGo网页", "https://html.duckduckgo.com/html/?q=%22%s%22", NULL, ST_SRC_COUNT, 8 },
    { "App Store台区", "https://itunes.apple.com/lookup?bundleId=%s&country=tw&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Frost主题", "https://raw.githubusercontent.com/dkanada/frost/master/app/src/main/res/xml/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "APKMirror", "https://www.apkmirror.com/?post_type=app_release&searchtype=apk&s=%s", NULL, ST_SRC_COUNT, 25 },
    { "npm", "https://registry.npmjs.org/-/v1/search?text=%s&size=5", NULL, ST_SRC_NEEDLE, 0 },
    { "Qiita", "https://qiita.com/api/v2/items?query=%s&per_page=5", "[{", ST_SRC_ARRAY, 0 },
    { "App Store日区", "https://itunes.apple.com/lookup?bundleId=%s&country=jp&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "LineageIcons主题", "https://raw.githubusercontent.com/WSTxda/Lineage-Icons/master/app/src/main/res/xml/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "应用宝", "https://sj.qq.com/appdetail/%s", NULL, ST_SRC_EXACT, 0 },
    { "crates.io", "https://crates.io/api/v1/crates?q=%s&per_page=5", NULL, ST_SRC_NEEDLE, 0 },
    { "HackerNews", "https://hn.algolia.com/api/v1/search?query=%s&hitsPerPage=5", "\"nbHits\":", ST_SRC_TOTAL, 0 },
    { "App Store英区", "https://itunes.apple.com/lookup?bundleId=%s&country=gb&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "MaterialOS主题", "https://raw.githubusercontent.com/materialos/android-icon-pack/master/app/src/main/assets/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "AltStore源", "https://cdn.altstore.io/file/altstore/apps.json", NULL, ST_SRC_STATIC, 0 },
    { "NuGet", "https://azuresearch-usnc.nuget.org/query?q=%s&take=5", NULL, ST_SRC_NEEDLE, 0 },
    { "InternetArchive", "https://archive.org/advancedsearch.php?q=%s&fl[]=identifier&rows=5&output=json", "\"numFound\":", ST_SRC_TOTAL, 0 },
    { "App Store德区", "https://itunes.apple.com/lookup?bundleId=%s&country=de&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "CandyBar主题", "https://raw.githubusercontent.com/zixpo/candybar/main/app/src/main/assets/appfilter.xml", NULL, ST_SRC_STATIC, 0 },
    { "QuarkSource源", "https://raw.githubusercontent.com/QuarkSources/quarksources.github.io/main/quarksource.json", NULL, ST_SRC_STATIC, 0 },
    { "pub.dev", "https://pub.dev/api/search?q=%s", NULL, ST_SRC_NEEDLE, 0 },
    { "JetBrains插件", "https://plugins.jetbrains.com/api/search/plugins?search=%s&build=IC-241.14494.240&max=5", "[{", ST_SRC_ARRAY, 0 },
    { "App Store法区", "https://itunes.apple.com/lookup?bundleId=%s&country=fr&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "DuckDuckGoLite", "https://lite.duckduckgo.com/lite/?q=%22%s%22", NULL, ST_SRC_COUNT, 7 },
    { "RubyGems", "https://rubygems.org/api/v1/search.json?query=%s", "[{", ST_SRC_ARRAY, 0 },
    { "App Store韩区", "https://itunes.apple.com/lookup?bundleId=%s&country=kr&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Hex", "https://hex.pm/api/packages?search=%s", "[{", ST_SRC_ARRAY, 0 },
    { "Packagist", "https://packagist.org/search.json?q=%s", "\"total\":", ST_SRC_TOTAL, 0 },
    { "App Store澳区", "https://itunes.apple.com/lookup?bundleId=%s&country=au&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "WordPress插件", "https://api.wordpress.org/plugins/info/1.2/?action=query_plugins&request[search]=%s&request[per_page]=5", "\"results\":", ST_SRC_TOTAL, 0 },
    { "App Store加区", "https://itunes.apple.com/lookup?bundleId=%s&country=ca&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Firefox插件", "https://addons.mozilla.org/api/v5/addons/search/?q=%s&page_size=5", "\"count\":", ST_SRC_TOTAL, 0 },
    { "App Store印区", "https://itunes.apple.com/lookup?bundleId=%s&country=in&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "OpenVSX", "https://open-vsx.org/api/-/search?query=%s&size=5", "\"totalSize\":", ST_SRC_TOTAL, 0 },
    { "App Store巴西区", "https://itunes.apple.com/lookup?bundleId=%s&country=br&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "Steam", "https://store.steampowered.com/api/storesearch/?term=%s&l=en&cc=US", "\"total\":", ST_SRC_TOTAL, 0 },
    { "App Store新加坡区", "https://itunes.apple.com/lookup?bundleId=%s&country=sg&entity=software", NULL, ST_SRC_NEEDLE, 0 },
    { "DockerHub", "https://hub.docker.com/v2/search/repositories/?query=%s&page_size=5", "\"count\":", ST_SRC_TOTAL, 0 },
    { "AppStore美区搜索", "https://itunes.apple.com/search?term=%s&country=us&entity=software&limit=25", NULL, ST_SRC_NEEDLE, 0 },
    { "MavenCentral", "https://search.maven.org/solrsearch/select?q=%s&rows=5&wt=json", "\"numFound\":", ST_SRC_TOTAL, 0 },
    { "urlscan", "https://urlscan.io/api/v1/search/?q=%s&size=5", "\"total\":", ST_SRC_TOTAL, 0 },
    { "Iconify图标", "https://api.iconify.design/search?query=%s&limit=5", "\"total\":", ST_SRC_TOTAL, 0 },
    { "GOG", "https://catalog.gog.com/v1/catalog?query=%s", "\"productCount\":", ST_SRC_TOTAL, 0 },
};
#define ST_SRC_N ((int)(sizeof(kStPublicSources) / sizeof(kStPublicSources[0])))
typedef char StSrcCapCheck[(ST_SRC_N <= 64) ? 1 : -1]; /* state/缓存数组容量 */
typedef struct { int total, hitN, failN, skipN, disabled;
                 char firstHit[48]; char hitNames[384];
                 char failNames[384]; } StPublicResult;
/* 静态清单缓存:主题 appfilter/源清单整表只下一次,小写副本常驻查 ID;
   失败记时刻,10 分钟内不重试防每条都等超时 */
static char *g_stSrcCache[64];
static double g_stSrcCacheFailAt[64];
static volatile int g_stSrcCacheLock;
static volatile int g_stPublicInFlight;   /* 同时在查条数闸门(≤2) */
static char *stSrcLowerBody(id_t data, long *lenOut) {
    long len = data ? lengthOf(data) : 0;
    const char *bytes = data ? (const char *)m0(data, "bytes") : NULL;
    if (!bytes || len <= 0 || len > 12 * 1024 * 1024) return NULL;
    char *copy = (char *)malloc((size_t)len + 1);
    if (!copy) return NULL;
    memcpy(copy, bytes, (size_t)len); copy[len] = 0;
    for (long i = 0; i < len; i++)
        if (copy[i] >= 'A' && copy[i] <= 'Z') copy[i] += 32;
    if (lenOut) *lenOut = len;
    return copy;
}
static int stSrcStaticHit(int idx, const char *lowBid) {
    while (!__sync_bool_compare_and_swap(&g_stSrcCacheLock, 0, 1)) {
        if (g_stCancel) return -1;
        usleep(20000);
    }
    int hit = -1;   /* -1 失败跳过,0 未命中,1 命中 */
    if (!g_stSrcCache[idx] &&
        !(g_stSrcCacheFailAt[idx] > 0 &&
          dbNow() - g_stSrcCacheFailAt[idx] < 600)) {
        int status = 0;
        id_t data = httpGetSyncStatus(kStPublicSources[idx].url, &status);
        char *body = (status == 200) ? stSrcLowerBody(data, NULL) : NULL;
        if (data) v0(data, "release");
        if (body) { g_stSrcCache[idx] = body; g_stSrcCacheFailAt[idx] = 0; }
        else g_stSrcCacheFailAt[idx] = dbNow();
    }
    if (g_stSrcCache[idx])
        hit = strstr(g_stSrcCache[idx], lowBid) ? 1 : 0;
    g_stSrcCacheLock = 0;
    return hit;
}
static long stSrcJsonTotal(const char *body, const char *key) {
    const char *p = body;
    size_t kl = strlen(key);
    while ((p = strstr(p, key)) != NULL) {
        const char *q = p + kl;
        while (*q == ' ' || *q == '\t') q++;
        if (*q >= '0' && *q <= '9') return strtol(q, NULL, 10);
        p = q;   /* 如 nbHits:false 的假键,继续找真计数 */
    }
    return -1;
}
typedef struct { char enc[512]; char low[160]; double deadline;
                 volatile int next; signed char state[64]; } StSrcJob;
/* state:1 命中 2 未命中 3 失败跳过 4 截止/取消/重复跳过 */
static void stSrcRunOne(StSrcJob *job, int idx) {
    const StSrc *s = &kStPublicSources[idx];
    if (s->kind == ST_SRC_STATIC) {
        int h = stSrcStaticHit(idx, job->low);
        job->state[idx] = (signed char)(h < 0 ? 3 : h ? 1 : 2);
        return;
    }
    char url[1100];
    snprintf(url, sizeof(url), s->url, job->enc);
    int status = 0;
    id_t data = httpGetSyncStatus(url, &status);
    if (s->kind == ST_SRC_EXACT) {
        if (data) v0(data, "release");
        job->state[idx] = (signed char)((status == 200 || status == 302) ? 1
                                        : status == 404 ? 2 : 3);
        return;
    }
    if (status != 200 || !data) {   /* 限流/验证码/弱网:跳过明示,不误判 */
        if (data) v0(data, "release");
        job->state[idx] = 3;
        return;
    }
    long len = 0;
    char *body = stSrcLowerBody(data, &len);
    v0(data, "release");
    if (!body) { job->state[idx] = 3; return; }
    int hit = 0;
    if (s->kind == ST_SRC_NEEDLE) {
        hit = strstr(body, job->low) != NULL;
    } else if (s->kind == ST_SRC_COUNT) {
        int cnt = 0; const char *p = body; size_t nl = strlen(job->low);
        while (nl && (p = strstr(p, job->low)) != NULL) { cnt++; p += nl; }
        hit = cnt >= s->thresh;
    } else if (s->kind == ST_SRC_TOTAL) {
        long t = stSrcJsonTotal(body, s->key);
        if (t < 0) { free(body); job->state[idx] = 3; return; }
        hit = t > 0;
    } else if (s->kind == ST_SRC_ARRAY) {
        hit = strstr(body, s->key) != NULL;
        if (!hit && body[0] == '[' && len > 10 && strchr(body, '{'))
            hit = 1;
    }
    free(body);
    job->state[idx] = (signed char)(hit ? 1 : 2);
}
static void *stSrcWorker(void *arg) {
    StSrcJob *job = (StSrcJob *)arg;
    for (;;) {
        int idx = __sync_fetch_and_add(&job->next, 1);
        if (idx >= ST_SRC_N) return NULL;
        if (job->state[idx] == 4) continue;   /* 重复模板已标跳过 */
        if (g_stCancel || dbNow() > job->deadline) {
            job->state[idx] = 4;   /* 截止后未启动:跳过明示,不拖扫描 */
            continue;
        }
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        stSrcRunOne(job, idx);
        if (pool) v0(pool, "drain");
    }
}
static int stPublicQueued(const char *bid, StPublicResult *res) {
    memset(res, 0, sizeof(*res));
    if (!stKvFlag("public_query", 0)) { res->disabled = 1; return 0; }
    /* 同时最多 2 条在查:搜索段工人多时不把 56 源×多条一起压上网 */
    for (;;) {
        if (g_stCancel) { res->total = ST_SRC_N; res->skipN = ST_SRC_N; return 0; }
        int cur = __sync_fetch_and_add(&g_stPublicInFlight, 0);
        if (cur < 2 &&
            __sync_bool_compare_and_swap(&g_stPublicInFlight, cur, cur + 1))
            break;
        usleep(50000);
    }
    StSrcJob job;
    memset(&job, 0, sizeof(job));
    urlEncode(bid, job.enc, sizeof(job.enc));
    snprintf(job.low, sizeof(job.low), "%s", bid);
    for (char *c = job.low; *c; c++)
        if (*c >= 'A' && *c <= 'Z') *c += 32;
    job.deadline = dbNow() + 20.0;
    res->total = ST_SRC_N;
    for (int i = 0; i < ST_SRC_N; i++)   /* 模板去重:重复来源只查一次 */
        for (int j = 0; j < i; j++)
            if (!strcmp(kStPublicSources[i].url, kStPublicSources[j].url))
                job.state[i] = 4;
    unsigned long ths[5]; int spawned = 0;
    for (int i = 0; i < 5; i++) {
        ths[spawned] = 0;
        if (pthread_create(&ths[spawned], NULL, stSrcWorker, &job) == 0)
            spawned++;
    }
    stSrcWorker(&job);   /* 本线程作第 6 路,起线程失败也照常查完 */
    for (int i = 0; i < spawned; i++) pthread_join(ths[i], NULL);
    __sync_fetch_and_sub(&g_stPublicInFlight, 1);
    /* 合并去重:按来源逐个归类,命中/失败名单各一份不重复 */
    for (int i = 0; i < ST_SRC_N; i++) {
        const char *nm = kStPublicSources[i].name;
        if (job.state[i] == 1) {
            if (!res->firstHit[0])
                snprintf(res->firstHit, sizeof(res->firstHit), "%s", nm);
            size_t w = strlen(res->hitNames);
            if (w + strlen(nm) + 2 < sizeof(res->hitNames))
                snprintf(res->hitNames + w, sizeof(res->hitNames) - w,
                         "%s%s", w ? "、" : "", nm);
            res->hitN++;
        } else if (job.state[i] == 3 || job.state[i] == 4) {
            size_t w = strlen(res->failNames);
            if (w + strlen(nm) + 2 < sizeof(res->failNames))
                snprintf(res->failNames + w, sizeof(res->failNames) - w,
                         "%s%s", w ? "、" : "", nm);
            if (job.state[i] == 3) res->failN++; else res->skipN++;
        }
    }
    appLog(STALE_NAME "公开佐证 %s:%d源命中%d(%s)",
           bid, res->total, res->hitN,
           res->hitNames[0] ? res->hitNames : "无");
    if (res->failN + res->skipN > 0)
        appLog(STALE_NAME "公开佐证 %s:失败%d跳过%d(%s)", bid,
               res->failN, res->skipN, res->failNames);
    return res->hitN;
}

static void stSearchOne(int ri) {
    StaleRow *r = &g_stRows[ri];
    if (r->region[0] && !stRegionKnown(r->region)) {
        /* 非五区区服明确跳过:不做五区探测,不改写区服,不判失效 */
        r->cls = ST_SKIP_NONSTORE; r->candN = -10;
        snprintf(r->note, sizeof(r->note),
                 "区服 %s 不在五区校验范围，已跳过，未改写标注", r->region);
        return;
    }
    int probeNetFail = 0;   /* 他区探测不完整时不自动换 ID */
    if (r->cls == ST_GONE) {
        /* 单次空结果不判失效:复查一次lookup,接口抽风/刚上架能救回 */
        char url[700];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/lookup?bundleId=%s&country=%s&entity=software",
            r->bid, r->region);
        int status = 0;
        id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (!root) {   /* 复查网络失败:不判失效 */
            if (data) v0(data, "release");
            r->cls = ST_UNKNOWN; r->netFail = 1; return;
        }
        id_t arr = isKindOf(root, "NSDictionary")
            ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (!arr || !isKindOf(arr, "NSArray")) {
            if (data) v0(data, "release");
            r->cls = ST_UNKNOWN; r->netFail = 1;
            snprintf(r->note, sizeof(r->note),
                     "复查接口结构异常查不到，未判下架，稍后重试");
            return;
        }
        int hit = 0; char hn[96] = "";
        if (arr && isKindOf(arr, "NSArray"))
            for (long k = 0; k < countOf(arr); k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                if (!strEqNoCase(utf8(m1(it, "objectForKey:", ns("bundleId"))), r->bid)) continue;
                snprintf(hn, sizeof(hn), "%s",
                         utf8(m1(it, "objectForKey:", ns("trackName"))));
                hit = 1; break;
            }
        if (data) v0(data, "release");
        if (hit) { r->cls = stFoundCls(r, hn); return; }
    }
    /* 区服标注错误五区复查:标注区查不到先查其余四区同 ID,
       他区在架=仅本区下架/未上架或标注错,纠正区服不换 ID;
       五区均无=全球下架或 ID 写错,原因标注明说 */
    if (r->cls == ST_GONE && stRegionKnown(r->region)) {
        const char *all5[5] = { "cn", "us", "hk", "tw", "jp" };
        int probeNet = 0, foundOther = 0;
        for (int oi = 0; oi < 5 && !foundOther; oi++) {
            if (!strcasecmp(all5[oi], r->region)) continue;
            char url[700];
            snprintf(url, sizeof(url),
                "https://itunes.apple.com/lookup?bundleId=%s&country=%s&entity=software",
                r->bid, all5[oi]);
            int status = 0;
            id_t data = httpGetSyncStatus(url, &status);
            id_t root = (status != 200) ? NULL : jsonFromData(data);
            if (!root) { if (data) v0(data, "release"); probeNet++; continue; }
            id_t arr = isKindOf(root, "NSDictionary")
                ? m1(root, "objectForKey:", ns("results")) : NULL;
            if (!arr || !isKindOf(arr, "NSArray")) {
                if (data) v0(data, "release"); probeNet++; continue;
            }
            if (arr && isKindOf(arr, "NSArray"))
                for (long k = 0; k < countOf(arr); k++) {
                    id_t it = atIndex(arr, k);
                    if (!it || !isKindOf(it, "NSDictionary")) continue;
                    if (!strEqNoCase(utf8(m1(it, "objectForKey:", ns("bundleId"))), r->bid)) continue;
                    char note[192];
                    snprintf(note, sizeof(note),
                        "仅%s查不到，%s仍在架：地区下架/未上架或区服标注错误，可纠正为%s",
                        stRegionName(r->region), stRegionName(all5[oi]),
                        stRegionName(all5[oi]));
                    stSetCandidate(r, 4, r->bid,
                        utf8(m1(it, "objectForKey:", ns("trackName"))),
                        all5[oi],
                        utf8(m1(it, "objectForKey:", ns("sellerName"))), note);
                    foundOther = 1; break;
                }
            if (data) v0(data, "release");
        }
        probeNetFail = probeNet;
        if (foundOther) return;   /* hint4:他区仍在架,停止继任搜索,绝不自动换 ID,只待纠正区服 */
        if (!probeNet && !r->note[0])
            snprintf(r->note, sizeof(r->note),
                     "五区均查不到：全球下架、ID 写错或非商店应用");
        else if (probeNet > 0)
            snprintf(r->note, sizeof(r->note),
                     "其余区服弱网/结构异常查不到，地区下架原因未定，稍后重试");
    }
    int unknownRegion = !r->region[0];   /* 只有未标注才五区搜;非五区已在入口跳过 */
    {   /* 扩展判定后置 stale.ext:lookup 查无后末段整段匹配才跳过,
           com.mini.widget/ArtPro appexplore 商店主应用不误伤 */
        const char *dot = strrchr(r->bid, '.');
        const char *seg = dot ? dot + 1 : "";
        if (!strcasecmp(seg,"watchkitapp") || !strcasecmp(seg,"appex") ||
            !strcasecmp(seg,"clip") || !strcasecmp(seg,"widget")) {
            r->cls = ST_SKIP_NONSTORE; r->candN = -8; return;
        }
    }
    if (!r->name[0] || strEqNoCase(r->name, r->bid)) {
        r->candN = 0;   /* 无名不许跳 stale.ext:归失效保留可手动确认 */
        if (unknownRegion) { r->cls = ST_GONE;
            snprintf(r->note, sizeof(r->note), "五区查不到且无名可搜继任，保留原条目"); }
        return;
    }
    char shortNm[96]; stShortName(shortNm, sizeof(shortNm), r->name);
    char enc[512];
    urlEncode(shortNm[0] ? shortNm : r->name, enc, sizeof(enc)); /* 短名搜继任 stale.short */
    /* 已标注只搜该区;未标注五区逐区搜继任,同候选多区只算一个 */
    const char *regs[5] = { "cn", "us", "hk", "tw", "jp" };
    int cand = 0, netFail = 0;
    char cbid[160] = "", cname[96] = "", creg[8] = "", cseller[96] = "";
    char candBids[8][160]; int candStored = 0;   /* 同候选多区去重,不只比首个 */
    for (int oi = 0; oi < (unknownRegion ? 5 : 1); oi++) {
        const char *rg = unknownRegion ? regs[oi] : r->region;
        char url[900];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/search?term=%s&country=%s&entity=software&limit=50",
            enc, rg);
        int status = 0;
        id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (!root) { if (data) v0(data, "release"); netFail++; continue; }
        id_t arr = isKindOf(root, "NSDictionary")
            ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (!arr || !isKindOf(arr, "NSArray")) {
            if (data) v0(data, "release"); netFail++; continue;
        }
        {   /* 确认总数:resultCount 顶到 limit 说明可能截断,唯一性未证 */
            id_t rc = m1(root, "objectForKey:", ns("resultCount"));
            long total = (rc && isKindOf(rc, "NSNumber"))
                ? (long)mLL(rc, "longLongValue") : countOf(arr);
            if (total >= 50 || countOf(arr) >= 50) netFail++;
        }
        if (arr && isKindOf(arr, "NSArray")) {
            long k = countOf(arr);
            for (long i = 0; i < k; i++) {
                id_t it = atIndex(arr, i);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                const char *nm = utf8(m1(it, "objectForKey:", ns("trackName")));
                if (!bid[0] || strEqNoCase(bid, r->bid)) continue;
                const char *seller = utf8(m1(it, "objectForKey:", ns("sellerName")));
                char snm[96]; stShortName(snm, sizeof(snm), nm);
                if (strcasecmp(nm, r->name) != 0 &&
                    strcasecmp(snm, shortNm) != 0) { /* 短名精确同名算继任 stale.short */
                    /* 繁简/拼音/英文近似候选:归一后相等只提示,不自动换 */
                    char na[192], nb[192];
                    stNormName(r->name, na, sizeof(na));
                    stNormName(nm, nb, sizeof(nb));
                    if (na[0] && !strcmp(na, nb))
                        stSetCandidate(r, 2, bid, nm, rg, seller,
                            "繁简/拼音/英文名近似候选，未自动换，点这一条手动确认");
                    continue;   /* 只认精确同名自动换 */
                }
                /* 开发商校验防同名冒充:两边都有开发商且互不包含则排除自动换;
                   开发商转移/收购的真继任走手动确认入口,不瞎换 */
                if (r->dev[0] && seller[0] && !stNameSame(r->dev, seller)) {
                    stSetCandidate(r, 1, bid, nm, rg, seller,
                        "同名但开发商不同：疑似开发商转移或冒充，未自动换，手动确认");
                    continue;
                }
                int seen = 0;
                for (int q = 0; q < candStored; q++)
                    if (strEqNoCase(candBids[q], bid)) seen = 1;
                if (seen) continue;
                if (candStored < 8)
                    snprintf(candBids[candStored++], 160, "%s", bid);
                cand++;
                if (cand == 1) {
                    snprintf(cbid, sizeof(cbid), "%s", bid);
                    snprintf(cname, sizeof(cname), "%s", nm);
                    snprintf(creg, sizeof(creg), "%s", rg);
                    snprintf(cseller, sizeof(cseller), "%s", seller);
                }
            }
        }
        if (data) v0(data, "release");
    }
    r->candN = cand;
    if (cand == 0 && !r->candBid[0] && r->dev[0] && r->cls == ST_GONE) {
        /* 改名+换ID:原名搜不到,按开发商搜同开发商新应用,只提示手动确认 */
        char denc[512]; urlEncode(r->dev, denc, sizeof(denc));
        char url[900];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/search?term=%s&country=%s&entity=software&limit=50",
            denc, r->region);
        int status = 0;
        id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (root && isKindOf(root, "NSDictionary")) {
            id_t arr = m1(root, "objectForKey:", ns("results"));
            if (arr && isKindOf(arr, "NSArray"))
                for (long i = 0; i < countOf(arr) && !r->candBid[0]; i++) {
                    id_t it = atIndex(arr, i);
                    if (!it || !isKindOf(it, "NSDictionary")) continue;
                    const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                    const char *nm = utf8(m1(it, "objectForKey:", ns("trackName")));
                    const char *seller = utf8(m1(it, "objectForKey:", ns("sellerName")));
                    if (!bid[0] || strEqNoCase(bid, r->bid)) continue;
                    if (!seller[0] || !stNameSame(r->dev, seller)) continue;
                    stSetCandidate(r, 3, bid, nm, r->region, seller,
                        "疑似改名+换ID（同开发商新应用），未自动换，手动确认");
                }
        }
        if (data) v0(data, "release");
    }
    if (cand == 1) {   /* 唯一继任:待自动更换 */
        if (netFail > 0 || probeNetFail > 0) {
            /* 搜索失败/截断/他区探测不完整:唯一性未证,不自动换ID */
            r->cls = ST_UNKNOWN; r->netFail = 1;
            snprintf(r->note, sizeof(r->note),
                "搜索失败、结果可能截断或他区探测不完整，唯一继任未确认，未自动换ID，稍后重试");
        } else if (!r->dev[0] || !cseller[0] || !stNameSame(r->dev, cseller)) {
            /* 开发商不可验证(缺失或完整名对不上):只提示手动,不自动换 */
            r->cls = ST_GONE;
            r->hint = 1;
            snprintf(r->candBid, sizeof(r->candBid), "%s", cbid);
            snprintf(r->candName, sizeof(r->candName), "%s", cname);
            snprintf(r->candRegion, sizeof(r->candRegion), "%s", creg);
            snprintf(r->candDev, sizeof(r->candDev), "%s", cseller);
            snprintf(r->note, sizeof(r->note), "唯一同名候选，但开发商无法核实，未自动换，手动确认");
        } else if (storeReady() &&
                   ids_id_exists(g_store, cbid, unknownRegion ? creg : r->region)) {
            /* 新 ID 已是独立条目:不自动合并,提示手动处理 */
            r->cls = ST_GONE;
            r->hint = 1;
            snprintf(r->candBid, sizeof(r->candBid), "%s", cbid);
            snprintf(r->candName, sizeof(r->candName), "%s", cname);
            snprintf(r->candRegion, sizeof(r->candRegion), "%s", creg);
            snprintf(r->candDev, sizeof(r->candDev), "%s", cseller);
            snprintf(r->note, sizeof(r->note), "候选新 ID 已是库内独立条目，未自动合并，手动确认");
        } else {
            r->cls = ST_NEWID;
            snprintf(r->newBid, sizeof(r->newBid), "%s", cbid);
            snprintf(r->newName, sizeof(r->newName), "%s", cname);
            if (unknownRegion)
                snprintf(r->region, sizeof(r->region), "%s", creg);
        }
    } else if (unknownRegion && cand == 0) {
        /* 未标注+五区 lookup 无+五区继任搜索无:自签/侧载非商店应用,
           商店本来没有,归跳过明示,不和失效混一类不误报;
           全区网络失败才留查不到 */
        if (netFail > 0) { r->cls = ST_UNKNOWN; r->netFail = 1; }
        else if (1) {   /* 公开佐证阶段计数 stale.eta:进队列即计剩余 */
            __sync_fetch_and_add(&g_stPublicTotal, 1); stTickMain();
            StPublicResult pub;
            int pubHit = stPublicQueued(r->bid, &pub);
            __sync_fetch_and_add(&g_stPublicDone, 1); stTickMain();
            if (pubHit > 0) {
                /* 多源命中只作佐证提示,不直接确认真实 ID,待手动确认;
                   来源总数/命中数/失败跳过数行内明示,全名单见日志 */
                r->cls = ST_SKIP_NONSTORE; r->candN = -6;
                snprintf(r->note, sizeof(r->note),
                    "公开佐证%d源命中%d源（%s%s），失败/跳过%d源，未自动确认",
                    pub.total, pub.hitN, pub.firstHit,
                    pub.hitN > 1 ? "等" : "", pub.failN + pub.skipN);
            } else { /* 五区查无+无继任+公开无佐证:不许误跳商店应用,
                    归失效保留明示,可手动确认/忽略/非商店修复 stale.noskip */
            r->cls = ST_GONE;
            if (!r->note[0]) {
                if (pub.disabled)
                    snprintf(r->note, sizeof(r->note),
                        "五区查不到且无同名继任，公开查询未开启未佐证，保留原条目");
                else
                    snprintf(r->note, sizeof(r->note),
                        "五区查不到且无同名继任，公开佐证%d源无命中，失败/跳过%d源，保留原条目",
                        pub.total, pub.failN + pub.skipN);
            }
            }
        }
    } else if (cand > 1) {
        r->cls = ST_GONE;   /* 多候选未换,失效保留;不改写 r->region */
        if (!r->note[0]) snprintf(r->note, sizeof(r->note),
            "同名候选多个，未自动换，保留原条目与原区服标注");
    } else if (netFail > 0 || probeNetFail > 0) {
        /* 已标注区搜索失败且无候选:归查不到,不判失效定案 */
        r->cls = ST_UNKNOWN; r->netFail = 1;
        snprintf(r->note, sizeof(r->note),
            "继任搜索失败或结果可能截断查不到，未判失效定案，稍后重试");
    }
}
/* 未标注区服逐条五区 lookup:哪区查到标哪区回填;五区无再进继任搜索 */
static volatile int g_stNextProbe;
static int *g_stProbeIdx; static int g_stProbeN;
static void stProbeOne(int ri) {
    StaleRow *r = &g_stRows[ri];
    if (r->region[0]) return;   /* 只探未标注;非五区不探测不改写 */
    const char *regs[5] = { "cn", "us", "hk", "tw", "jp" };
    int netFail = 0;
    for (int oi = 0; oi < 5; oi++) {
        char url[700];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/lookup?bundleId=%s&country=%s&entity=software",
            r->bid, regs[oi]);
        int status = 0;
        id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (!root) { if (data) v0(data, "release"); netFail++; continue; }
        id_t arr = isKindOf(root, "NSDictionary")
            ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (!arr || !isKindOf(arr, "NSArray")) {
            if (data) v0(data, "release"); netFail++; continue;
        }
        const char *found = NULL; char foundName[96] = "";
        if (arr && isKindOf(arr, "NSArray")) {
            for (long k = 0; k < countOf(arr); k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                if (!strEqNoCase(bid, r->bid)) continue;
                snprintf(foundName, sizeof(foundName), "%s",
                         utf8(m1(it, "objectForKey:", ns("trackName"))));
                found = foundName; break;
            }
        }
        if (data) v0(data, "release");
        if (found) {
            snprintf(r->region, sizeof(r->region), "%s", regs[oi]);  /* 回填区服 */
            r->cls = stFoundCls(r, found);
            return;
        }
    }
    if (netFail > 0) { r->cls = ST_UNKNOWN; r->netFail = 1; } /* 部分区失败不判查无 stale.ext */
}
static void *stWorker(void *arg) {
    (void)arg;
    for (;;) {
        if (g_stCancel) return NULL;
        int bi = __sync_fetch_and_add(&g_stNextBatch, 1);
        if (bi >= g_stBatchN) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        stBatchRun(&g_stBatches[bi]);
        if (pool) v0(pool, "drain");
    }
    for (;;) {   /* 第二段:未标注区服五区 lookup */
        if (g_stCancel) return NULL;
        int pi = __sync_fetch_and_add(&g_stNextProbe, 1);
        if (pi >= g_stProbeN) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        stProbeOne(g_stProbeIdx[pi]);
        if (pool) v0(pool, "drain");
        __sync_fetch_and_add(&g_stProbeDone, 1);   /* stale.eta */
        __sync_fetch_and_add(&g_stDone, 1);
        stTickMain();
    }
    for (;;) {   /* 第三段:失效条目继任搜索(批次全完才有失效名单,
                    靠协调线程分段起工人,这里只在搜索段被起) */
        if (g_stCancel) return NULL;
        int si = __sync_fetch_and_add(&g_stNextSearch, 1);
        if (si >= g_stSearchN) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        stSearchOne(g_stSearchIdx[si]);
        if (pool) v0(pool, "drain");
        __sync_fetch_and_add(&g_stSearchDone, 1);   /* stale.eta */
        stTickMain();
    }
    return NULL;
}
static void stRunWorkers(int maxWorkers) {
    int nw = maxWorkers < 1 ? 1 : maxWorkers;
    if (nw > 128) nw = 128;   /* 128 路并行口径与搜索一致 */
    if (nw > g_stWorkerCap) nw = g_stWorkerCap;   /* 低电量/发热降并发 */
    unsigned long ths[128];
    int spawned = 0;
    for (int i = 0; i < nw - 1; i++) {
        ths[spawned] = 0;
        if (pthread_create(&ths[spawned], NULL, stWorker, NULL) == 0)
            spawned++;
    }
    stWorker(NULL);
    for (int i = 0; i < spawned; i++) pthread_join(ths[i], NULL);
}
static void *stCoordinator(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    stRunWorkers(g_stBatchN);
    if (!g_stCancel && g_stBatchFail > 0 && g_stBatchFail < g_stBatchTotal) {
        /* 弱网查不到与真查不到区分:失败批次降并发排队重试一次,
           重试后仍失败才留查不到;全批失败不重试(网络不可用) */
        stResourceCap();
        usleep(800000);
        int retryN = 0;
        for (int i = 0; i < g_stBatchN; i++) if (g_stBatches[i].failed) retryN++;
        if (retryN > 0) {
            /* 复用工人池:临时把批次表换成失败子集 */
            StBatch *all = g_stBatches; int allN = g_stBatchN;
            StBatch *sub = (StBatch *)malloc(sizeof(StBatch) * (size_t)retryN);
            if (!sub) appLog(STALE_NAME "重试批次分配失败,失败批次保留查不到未判下架");
            if (sub) {
                int m = 0;
                for (int i = 0; i < allN; i++)
                    if (all[i].failed) {
                        sub[m] = all[i];
                        for (int k = 0; k < sub[m].n; k++)
                            __sync_fetch_and_sub(&g_stDone, 1);
                        m++;
                    }
                g_stBatches = sub; g_stBatchN = retryN; g_stNextBatch = 0;
                g_stBatchFail = 0;
                int saveCap = g_stWorkerCap;
                if (g_stWorkerCap > 4) g_stWorkerCap = 4;   /* 重试降并发防限流 */
                stRunWorkers(retryN);
                g_stWorkerCap = saveCap;
                /* 失败标记回写原表 */
                m = 0;
                for (int i = 0; i < allN; i++)
                    if (all[i].failed) all[i].failed = sub[m++].failed;
                g_stBatches = all; g_stBatchN = allN;
                free(sub);
            }
        }
    }
    if (!g_stCancel) {
        stResourceCap();   /* 每段重估电量/发热 */
        /* 未标注区服(非系统)五区逐区 lookup 回填区服 */
        int pcap = 256, pn = 0, pAllocFail = 0;
        int *pidx = (int *)malloc(sizeof(int) * (size_t)pcap);
        if (!pidx) pAllocFail = 1;
        for (int i = 0; i < g_stN; i++) {
            StaleRow *r = &g_stRows[i];
            if (r->cls != ST_UNKNOWN || r->region[0] ||
                stIsSystemBid(r->bid, r->region)) continue;
            if (pAllocFail) {   /* 分配失败不静默丢:留查不到明示 */
                r->netFail = 1;
                snprintf(r->note, sizeof(r->note),
                         "内存不足未能五区探测，保留查不到，稍后重试");
                continue;
            }
            if (pn >= pcap) {
                int *ni = (int *)realloc(pidx, sizeof(int) * (size_t)(pcap * 2));
                if (!ni) {
                    pAllocFail = 1; r->netFail = 1;
                    snprintf(r->note, sizeof(r->note),
                             "内存不足未能五区探测，保留查不到，稍后重试");
                    continue;
                }
                pidx = ni; pcap *= 2;
            }
            pidx[pn++] = i;
        }
        if (pAllocFail) appLog(STALE_NAME "五区探测索引分配失败,未探测条目保留查不到");
        g_stProbeIdx = pidx; g_stProbeN = pidx ? pn : 0;
        g_stProbeDone = 0; g_stProbeStartAt = dbNow();   /* stale.eta */
        g_stNextProbe = 0; g_stNextBatch = g_stBatchN;
        stTickMain();
        if (g_stProbeN > 0) stRunWorkers(g_stProbeN < 16 ? g_stProbeN : 16) /* 16路防官方限流 */;
        free(pidx); g_stProbeIdx = NULL; g_stProbeN = 0;
    }
    if (!g_stCancel) {
        /* 收集失效条目+未标注五区无果条目做继任搜索 */
        int cap = 256, n = 0, sAllocFail = 0;
        int *idx = (int *)malloc(sizeof(int) * (size_t)cap);
        if (!idx) sAllocFail = 1;
        for (int i = 0; i < g_stN; i++) {
            StaleRow *r = &g_stRows[i];
            int want = r->cls == ST_GONE ||
                (r->cls == ST_UNKNOWN && !r->netFail &&
                 !r->region[0] &&
                 !stIsSystemBid(r->bid, r->region));
            if (!want) continue;
            if (sAllocFail) {   /* 分配失败不静默丢:未搜继任不判失效定案 */
                r->cls = ST_UNKNOWN; r->netFail = 1;
                snprintf(r->note, sizeof(r->note),
                         "内存不足未能搜索继任，保留查不到，稍后重试");
                continue;
            }
            if (n >= cap) {
                int *ni = (int *)realloc(idx, sizeof(int) * (size_t)(cap * 2));
                if (!ni) {
                    sAllocFail = 1;
                    r->cls = ST_UNKNOWN; r->netFail = 1;
                    snprintf(r->note, sizeof(r->note),
                             "内存不足未能搜索继任，保留查不到，稍后重试");
                    continue;
                }
                idx = ni; cap *= 2;
            }
            idx[n++] = i;
        }
        if (sAllocFail) appLog(STALE_NAME "继任搜索索引分配失败,未搜条目保留查不到");
        g_stSearchIdx = idx; g_stSearchN = idx ? n : 0;
        g_stSearchDone = 0; g_stPublicTotal = 0; g_stPublicDone = 0;
        g_stSearchStartAt = dbNow();   /* stale.eta 继任阶段起算 */
        g_stNextSearch = 0; g_stNextBatch = g_stBatchN; g_stNextProbe = g_stProbeN; /* 工人直入搜索段 */
        stTickMain();
        if (g_stSearchN > 0) stRunWorkers(g_stSearchN < 16 ? g_stSearchN : 16);
        free(idx); g_stSearchIdx = NULL; g_stSearchN = 0;
    }
    if (pool) v0(pool, "drain");
    g_stCoordDone = 1;
    stTickMain();   /* 主线程定案:自动更换/保存/刷新 */
    return NULL;
}
/* ---- 自动更换(主线程,覆盖 ID 库) ---- */
static int stAutoFix(void) {
    int needFix = 0;
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        if (r->cls == ST_RENAMED || r->cls == ST_NEWID) needFix++;
        /* 未标注查到区服回填也算覆盖,同走备份 */
        else if ((r->cls == ST_OK) && stRegionKnown(r->region) &&
                 !stRegionKnown(r->origRegion)) needFix++;
        else if (r->cls == ST_SKIP_NONSTORE && r->candN == 0) needFix++;
        else if (r->cls == ST_GONE && r->hint == 4 && r->candRegion[0]) needFix++;
    }
    if (!needFix) return 0;
    if (!stStorageOk("自动更换")) return -1;
    if (!stBackupLib()) {   /* 备份失败不覆盖,防毁库无退路 */
        appLog(STALE_NAME "备份失败,跳过自动更换");
        return -1;
    }
    /* 崩溃半程一致性:更换+绑定/清单迁移+历史+结果同事务落盘,
       中途崩溃整批回滚;事务外只剩快照 txt/excl 文件,提交后补 */
    StaleRow *snap = (StaleRow *)malloc(sizeof(StaleRow) * (size_t)(g_stN > 0 ? g_stN : 1));
    if (snap && g_stN > 0) memcpy(snap, g_stRows, sizeof(StaleRow) * (size_t)g_stN);
    char (*exclNew)[160] = NULL; int exclN = 0;
    stJournalBegin();
    if (ids_store_begin(g_store) != 0) { free(snap); stJournalEnd(); return -1; }
    int fixed = 0, bad = 0;
    for (int i = 0; i < g_stN && !bad; i++) {
        StaleRow *r = &g_stRows[i];
        if (r->cls == ST_GONE && r->hint == 4 && r->candRegion[0] &&
            strcasecmp(r->candRegion, r->region)) {
            /* 区服标注错误纠正:同 ID 迁到查到区服;该区已有同 ID 不合并 */
            if (ids_id_exists(g_store, r->bid, r->candRegion)) {
                snprintf(r->note, sizeof(r->note),
                         "%s已有同 ID 条目，未合并，保留原标注", stRegionName(r->candRegion));
                continue;
            }
            IDSIdEntry e; memset(&e, 0, sizeof(e));
            e.bundle_id = r->bid; e.region = r->candRegion;
            e.input_name = r->candName[0] ? r->candName : r->name;
            e.store_name = e.input_name; e.developer = r->candDev;
            e.version = ""; e.score = -1; e.source = STALE_NAME "纠正区服";
            if (ids_id_upsert(g_store, &e) != 0) { bad = 1; break; }
            if (ids_id_delete(g_store, r->bid, r->origRegion) < 0) { bad = 1; break; }
            ids_selection_replace_bid(g_store, r->bid, r->bid, r->origRegion, r->candRegion);
            stHistoryAdd(r->bid, r->bid, r->name, r->candRegion, "纠正区服标注");
            snprintf(r->region, sizeof(r->region), "%s", r->candRegion);
            r->cls = ST_OK; r->hint = 0; r->candBid[0] = 0; fixed++;
        } else if (r->cls == ST_SKIP_NONSTORE && r->candN == 0) {
            /* 本地修复:图标包 manifest/文件名核对大小写,差异自动纠正 */
            char correct[160] = "";
            for (int k = 0; k < g_mfN && !correct[0]; k++)
                if (strEqNoCase(g_mfBid[k], r->bid) && strcmp(g_mfBid[k], r->bid))
                    snprintf(correct, sizeof(correct), "%s", g_mfBid[k]);
            for (int k = 0; k < g_iconN && !correct[0]; k++)
                if (strEqNoCase(g_iconName[k], r->bid) && strcmp(g_iconName[k], r->bid))
                    snprintf(correct, sizeof(correct), "%s", g_iconName[k]);
            if (correct[0]) {
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = correct; e.region = r->origRegion;
                e.input_name = r->name; e.store_name = r->name; e.score = -1;
                e.source = STALE_NAME "大小写纠正";
                if (ids_id_upsert(g_store, &e) == 0) {
                    ids_id_delete(g_store, r->bid, r->origRegion);
                    ids_binding_replace_bid(g_store, r->bid, correct);
                    ids_selection_replace_bid(g_store, r->bid, correct, r->origRegion, r->origRegion);
                    stHistoryAdd(r->bid, correct, r->name, r->origRegion, "大小写纠正");
                    snprintf(r->newBid, sizeof(r->newBid), "%s", correct);
                    r->fixed = 3; r->cls = ST_FIXED; fixed++;
                }
            }
        } else if (r->cls == ST_OK && stRegionKnown(r->region) &&
            !stRegionKnown(r->origRegion)) {
            /* 区服回填:新行入库+删未标注旧行,名字不变不算更换 */
            IDSIdEntry e; memset(&e, 0, sizeof(e));
            e.bundle_id = r->bid; e.region = r->region;
            e.input_name = r->name; e.store_name = r->name;
            e.developer = ""; e.version = ""; e.score = -1;
            e.source = STALE_NAME "回填区服";
            if (ids_id_upsert(g_store, &e) == 0)
                ids_id_delete(g_store, r->bid, r->origRegion);
        } else if (r->cls == ST_RENAMED && r->newName[0]) {
            IDSIdEntry e; memset(&e, 0, sizeof(e));
            e.bundle_id = r->bid; e.region = r->region;
            e.input_name = "";   /* 只更新商店名,不覆盖用户自定义名 */
            e.store_name = r->newName;
            e.developer = ""; e.version = ""; e.score = -1; e.source = "";
            if (ids_id_upsert(g_store, &e) == 0) {
                if (!stRegionKnown(r->origRegion))
                    ids_id_delete(g_store, r->bid, r->origRegion);
                r->fixed = 1; r->cls = ST_FIXED; fixed++;
            }
        } else if (r->cls == ST_NEWID && r->newBid[0] &&
                   ids_id_exists(g_store, r->newBid, r->region)) {
            /* 新 ID 已是独立条目:不自动合并,降为失效+候选提示手动 */
            r->hint = 1;
            snprintf(r->candBid, sizeof(r->candBid), "%s", r->newBid);
            snprintf(r->candName, sizeof(r->candName), "%s",
                     r->newName[0] ? r->newName : r->name);
            snprintf(r->candRegion, sizeof(r->candRegion), "%s", r->region);
            snprintf(r->note, sizeof(r->note),
                     "候选新 ID 已是库内独立条目，未自动合并，手动确认");
            r->newBid[0] = 0; r->cls = ST_GONE;
        } else if (r->cls == ST_NEWID && r->newBid[0]) {
            /* 换 ID:新条目入库→删旧条目→绑定迁移到新 ID */
            const char *mp = mapGet(r->bid);
            char bindPath[MAX_PATH] = "";
            if (mp) snprintf(bindPath, sizeof(bindPath), "%s", mp);
            IDSIdEntry e; memset(&e, 0, sizeof(e));
            e.bundle_id = r->newBid; e.region = r->region;
            e.input_name = r->newName[0] ? r->newName : r->name;
            e.store_name = e.input_name;
            e.developer = ""; e.version = ""; e.score = -1;
            e.source = STALE_NAME "自动更换";
            if (ids_id_upsert(g_store, &e) != 0) { bad = 1; break; }
            if (ids_id_delete(g_store, r->bid, r->origRegion) < 0) { bad = 1; break; }
            if (!exclHas(r->bid, NULL)) {
                /* 多包绑定全迁移;图标文件不存在不迁防死绑定 */
                if (bindPath[0] && fileOk(bindPath))
                    ids_binding_replace_bid(g_store, r->bid, r->newBid);
            } else {
                char (*nn)[160] = (char (*)[160])realloc(exclNew, sizeof(*exclNew) * (size_t)(exclN + 1));
                if (nn) { exclNew = nn; snprintf(exclNew[exclN++], 160, "%s", r->newBid); }
            }
            ids_selection_replace_bid(g_store, r->bid, r->newBid, r->origRegion, r->region);
            stHistoryAdd(r->bid, r->newBid, r->name, r->region, "自动更换");
            r->fixed = 2; r->cls = ST_FIXED; fixed++;
        }
    }
    if (!bad) {   /* 结果与更换同事务:指纹按事务内新库计算 */
        g_stWhen = (long long)time(NULL);
        g_stResultLibVer = stLibFingerprint();
        stSaveResults();
    }
    if (bad || ids_store_commit(g_store) != 0) {
        ids_store_rollback(g_store);
        if (snap && g_stN > 0) memcpy(g_stRows, snap, sizeof(StaleRow) * (size_t)g_stN);
        free(snap); free(exclNew); stJournalEnd();
        appLog(STALE_NAME "自动更换事务回滚 %s", ids_store_last_error(g_store));
        return -1;
    }
    free(snap);
    stJournalEnd();
    for (int i = 0; i < exclN; i++) if (exclAddMem(exclNew[i], NULL)) exclSave();
    free(exclNew);
    for (int i = 0; i < g_stN; i++)
        if (g_stRows[i].cls == ST_FIXED && g_stRows[i].fixed == 2)
            dbSelRemove(g_stRows[i].bid, g_stRows[i].origRegion);
    loadDbEntries(); mapLoad();
    storeExportIdSnapshot();   /* 覆盖后导出快照 txt 同步刷新 */
    crumbLog(STALE_NAME "自动更换 fixed=%d", fixed);
    return fixed;
}

/* ---- 包写入修复失败接入失效扫描(2026-12-25 用户定) ----
   旧修复只查国区 lookup,查不到就弹「尝试重写」让用户盲重试。
   现失败条目走失效扫描同一套接口按区服修:五区服逐区 lookup 该
   Bundle ID,在哪区查到按哪区补原生图标缓存+标注区服入库;五区都
   查不到走继任搜索(原名唯一精确同名才换新 ID,覆盖前备份可还原,
   绑定迁移);仍无替代/多候选/网络失败保留并明说原因。 */
static void stShowPanel(void);
enum { STR_PENDING = 0, STR_FOUND, STR_NEWID, STR_GONE, STR_NET, STR_SKIP };
typedef struct {
    char bid[160]; char region[8]; char name[96];
    char foundRegion[8]; char foundName[96]; char art[512];
    char newBid[160]; char newRegion[8]; char newArt[512];
    int state; int candN; int iconOk;
} StRepairRow;
static StRepairRow *g_strRows; static int g_strN;
static volatile int g_strRunning, g_strNext, g_strCoordDone;
static void stRepairOne(StRepairRow *r) {
    if (r->region[0] && !stRegionKnown(r->region)) {
        r->state = STR_SKIP; r->candN = -10;   /* 非五区明确跳过,不五区探测改写 */
        return;
    }
    const char *regs[5] = { "cn", "us", "hk", "tw", "jp" };
    const char *order[5]; int on = 0;
    if (stRegionKnown(r->region)) order[on++] = r->region;   /* 标注区服先查 */
    for (int i = 0; i < 5; i++)
        if (!stRegionKnown(r->region) || strcasecmp(regs[i], r->region))
            order[on++] = regs[i];
    int netFail = 0;
    for (int oi = 0; oi < on; oi++) {
        char url[700];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/lookup?bundleId=%s&country=%s&entity=software",
            r->bid, order[oi]);
        int status = 0; id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (!root) { if (data) v0(data, "release"); netFail++; continue; }
        id_t arr = isKindOf(root, "NSDictionary")
            ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (!arr || !isKindOf(arr, "NSArray")) {
            if (data) v0(data, "release"); netFail++; continue;
        }
        int hit = 0;
        if (arr && isKindOf(arr, "NSArray")) {
            for (long k = 0; k < countOf(arr); k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                if (!strEqNoCase(bid, r->bid)) continue;
                snprintf(r->foundRegion, sizeof(r->foundRegion), "%s", order[oi]);
                snprintf(r->foundName, sizeof(r->foundName), "%s",
                         utf8(m1(it, "objectForKey:", ns("trackName"))));
                const char *art = utf8(m1(it, "objectForKey:", ns("artworkUrl100")));
                if (!art[0]) art = utf8(m1(it, "objectForKey:", ns("artworkUrl60")));
                snprintf(r->art, sizeof(r->art), "%s", art);
                hit = 1; break;
            }
        }
        if (data) v0(data, "release");
        if (hit) {
            r->state = STR_FOUND;
            r->iconOk = saveIconFromArt(r->bid, r->art);   /* 按查到区服补原生图标缓存 */
            return;
        }
    }
    if (netFail > 0) { r->state = STR_NET; return; }   /* 任一区失败不判下架/不自动换 */
    /* 五区查无此 ID:继任搜索,原名唯一精确同名才换(同失效扫描口径) */
    if (!r->name[0] || strEqNoCase(r->name, r->bid)) { r->state = STR_GONE; return; }
    char enc[512]; urlEncode(r->name, enc, sizeof(enc));
    int searchNet = 0;
    char seenBids[8][160]; int seenN = 0;
    for (int oi = 0; oi < on; oi++) {
        char url[900];
        snprintf(url, sizeof(url),
            "https://itunes.apple.com/search?term=%s&country=%s&entity=software&limit=50",
            enc, order[oi]);
        int status = 0; id_t data = httpGetSyncStatus(url, &status);
        id_t root = (status != 200) ? NULL : jsonFromData(data);
        if (!root) { if (data) v0(data, "release"); searchNet++; continue; }
        id_t arr = isKindOf(root, "NSDictionary")
            ? m1(root, "objectForKey:", ns("results")) : NULL;
        if (!arr || !isKindOf(arr, "NSArray")) {
            if (data) v0(data, "release"); searchNet++; continue;
        }
        {   /* resultCount 顶到 limit 可能截断:唯一性未证,不自动换 */
            id_t rc = m1(root, "objectForKey:", ns("resultCount"));
            long total = (rc && isKindOf(rc, "NSNumber"))
                ? (long)mLL(rc, "longLongValue") : countOf(arr);
            if (total >= 50 || countOf(arr) >= 50) searchNet++;
        }
        if (arr && isKindOf(arr, "NSArray")) {
            for (long k = 0; k < countOf(arr); k++) {
                id_t it = atIndex(arr, k);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                const char *nm = utf8(m1(it, "objectForKey:", ns("trackName")));
                if (!bid[0] || strEqNoCase(bid, r->bid)) continue;
                if (strcasecmp(nm, r->name) != 0) continue;   /* 只认精确同名 */
                int seen = 0;
                for (int q = 0; q < seenN; q++)
                    if (strEqNoCase(seenBids[q], bid)) seen = 1;
                if (seen) continue;   /* 同候选多区只算一个 */
                if (seenN < 8) snprintf(seenBids[seenN++], 160, "%s", bid);
                r->candN++;
                if (r->candN == 1) {
                    snprintf(r->newBid, sizeof(r->newBid), "%s", bid);
                    snprintf(r->newRegion, sizeof(r->newRegion), "%s", order[oi]);
                    const char *art = utf8(m1(it, "objectForKey:", ns("artworkUrl100")));
                    if (!art[0]) art = utf8(m1(it, "objectForKey:", ns("artworkUrl60")));
                    snprintf(r->newArt, sizeof(r->newArt), "%s", art);
                }
            }
        }
        if (data) v0(data, "release");
    }
    if (r->candN == 1 && searchNet == 0) {
        r->state = STR_NEWID;
        r->iconOk = saveIconFromArt(r->newBid, r->newArt);
        saveIconFromArt(r->bid, r->newArt);   /* 包清单旧 ID 行也显继任原生图标,不再缺图 */
    } else if (searchNet > 0 && r->candN <= 1) r->state = STR_NET;
    else r->state = STR_GONE;   /* 无替代或多候选不瞎换 */
}
static void *stRepairWorker(void *arg) {
    (void)arg;
    for (;;) {
        int i = __sync_fetch_and_add(&g_strNext, 1);
        if (i >= g_strN) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        stRepairOne(&g_strRows[i]);
        if (pool) v0(pool, "drain");
    }
    return NULL;
}
static void *stRepairCoordinator(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    int nw = g_strN < 16 ? g_strN : 16;
    unsigned long ths[16]; int spawned = 0;
    for (int i = 0; i < nw - 1; i++) {
        ths[spawned] = 0;
        if (pthread_create(&ths[spawned], NULL, stRepairWorker, NULL) == 0) spawned++;
    }
    stRepairWorker(NULL);
    for (int i = 0; i < spawned; i++) pthread_join(ths[i], NULL);
    if (pool) v0(pool, "drain");
    g_strCoordDone = 1;
    stTickMain();   /* 主线程定案:入库标注/换ID覆盖/弹窗 */
    return NULL;
}
/* 修复进行中悬浮提示:真玻璃胶囊+转圈,出现弹簧上浮淡入/退出下沉淡出;
   旧版只写 Muse 状态小字,图标页看不见,修复像没动静。结果更新只换字不重启动画,
   连点/重复调用不叠层;退出与结果弹窗入场交叉淡入淡出,不硬切。 */
static id_t g_strPrompt, g_strPromptLabel;
static void stRepairPromptShow(const char *msg) {
    if (g_strPrompt) {   /* 已在显示:只换字,不重启动画不叠层 */
        if (g_strPromptLabel) v1(g_strPromptLabel, "setText:", ns(msg ? msg : ""));
        id_t host0 = topMostView();
        if (host0) v1(host0, "bringSubviewToFront:", g_strPrompt);
        return;
    }
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double pw = W - 64.0; if (pw > 360.0) pw = 360.0;
    double ph = 52.0;
    id_t pill = initFrame(C("UIView"), RECT((W - pw) / 2.0, H - 158.0, pw, ph));
    applyGlass(pill, 26.0, ceCard(), 0.10, 0, ceCard());
    dbRound(pill, 26.0);
    addShadow(pill, 0.12, 22, 8);
    vBool(pill, "setUserInteractionEnabled:", 0);   /* 纯提示不挡页面触摸 */
    id_t sp = initFrame(C("UIActivityIndicatorView"), RECT(18, (ph - 20.0) / 2.0, 20, 20));
    if (sp) {
        v1(sp, "setColor:", ceAccent());
        ceSpinStart(sp);   /* RM 停转静态 */
        v1(pill, "addSubview:", sp);
    }
    g_strPromptLabel = newLabel(pill, 48, 8, pw - 64, ph - 16,
                                msg ? msg : "", 13.5, 0.18, ceInk());
    v1Long(g_strPromptLabel, "setNumberOfLines:", 2);
    v1Long(g_strPromptLabel, "setTextAlignment:", 0);
    g_strPrompt = pill;
    v1(host, "addSubview:", pill);
    /* 出现:0.92缩放+上浮16+淡入,CE_TOOL_OPEN 开启曲线,120帧钉帧(basicAnim内) */
    id_t layer = m0(pill, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        vFloat(layer, "setOpacity:", 1.0f);   /* 模型层定格终态防回弹 */
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0);
        id_t sc = basicAnim("transform.scale", numd(0.92), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0);
        id_t mv = basicAnim("transform.translation.y", numd(16.0), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);
        keepAnim(op); keepAnim(sc); keepAnim(mv);
        id_t tf = ceEaseCurve(1);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("str.prompt.in.op")); }
        if (sc) { if (tf) v1(sc, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sc, ns("str.prompt.in.scale")); }
        if (mv) { if (tf) v1(mv, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", mv, ns("str.prompt.in.y")); }
    }
    crumbLog(STALE_NAME "修复提示出现");
}
static void stRepairPromptHide(void) {
    if (!g_strPrompt) return;
    id_t pill = g_strPrompt;
    g_strPrompt = NULL; g_strPromptLabel = NULL;
    /* 退出:0.94收缩+下沉12+淡出,CE_TOOL_CLOSE 关闭曲线,完成才移除 */
    id_t layer = m0(pill, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        vFloat(layer, "setOpacity:", 0.0f);   /* 定格0,定时迟到不闪现 */
        id_t op = basicAnim("opacity", numd(1.0), numd(0.0), CE_TOOL_CLOSE, 0.0, 0, 0);
        id_t sc = basicAnim("transform.scale", numd(1.0), numd(0.94), CE_TOOL_CLOSE, 0.0, 0, 0);
        id_t mv = basicAnim("transform.translation.y", numd(0.0), numd(12.0), CE_TOOL_CLOSE, 0.0, 0, 0);
        keepAnim(op); keepAnim(sc); keepAnim(mv);
        id_t tf = ceEaseCurve(0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("str.prompt.out.op")); }
        if (sc) { if (tf) v1(sc, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sc, ns("str.prompt.out.scale")); }
        if (mv) { if (tf) v1(mv, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", mv, ns("str.prompt.out.y")); }
    }
    scheduleRemove(pill, CE_TOOL_CLOSE);
    crumbLog(STALE_NAME "修复提示退出");
}
/* 入口:包写入后缺失条目接入失效扫描按区服修复(主线程调用) */
static void stRepairPackMissing(int miss) {
    if (g_strRunning || g_stRunning) {
        dbNote(STALE_NAME "正在进行，稍后再修复");
        rebuildIconList();
        return;
    }
    storeEnsureOpen();
    loadDbEntries();
    StRepairRow *rows = (StRepairRow *)calloc(
        (size_t)(g_mfN > 0 ? g_mfN : 1), sizeof(StRepairRow));
    if (!rows) { rebuildIconList(); return; }
    int n = 0;
    for (int i = 0; i < g_mfN; i++) {
        if (!g_mfBid[i][0]) continue;
        char cp[MAX_PATH]; iconCachePath(g_mfBid[i], cp, sizeof(cp));
        if (fileOk(cp) && dbHasBidRegion(g_mfBid[i], g_mfRegion[i])) continue;
        /* manifest 下标 i 与 DB 下标无关:按 g_mfBid[i] 在 DB 查找对应行取区服。
           DB 查不到不跳过条目本身(缺失正是包修复目标),只用 manifest 区服;
           查到已知区服则以该行区服为准做去重/折叠 */
        char effReg[8];
        snprintf(effReg, sizeof(effReg), "%s", g_mfRegion[i]);
        if (!stRegionKnown(effReg))
            for (int k = 0; k < g_dbN; k++)
                if (strEqNoCase(g_dbBid[k], g_mfBid[i]) &&
                    stRegionKnown(g_dbRegion[k])) {
                    snprintf(effReg, sizeof(effReg), "%s", g_dbRegion[k]);
                    break;
                }
        int dup = 0;
        for (int k = 0; k < n; k++)
            if (strEqNoCase(rows[k].bid, g_mfBid[i]) &&
                !strcasecmp(rows[k].region, effReg)) { dup = 1; break; }
        if (dup) continue;
        if (!stRegionKnown(effReg)) { /* 同bid已有已知区行折叠未标注行 stale.ext */
            int fold = 0;
            for (int k = 0; k < n; k++)
                if (strEqNoCase(rows[k].bid, g_mfBid[i]) && stRegionKnown(rows[k].region)) fold = 1;
            if (fold) continue;
        }
        StRepairRow *r = &rows[n++];
        snprintf(r->bid, sizeof(r->bid), "%s", g_mfBid[i]);
        snprintf(r->region, sizeof(r->region), "%s", effReg);
        snprintf(r->name, sizeof(r->name), "%s", mfRowName(g_mfName[i], g_mfBid[i]));
        r->state = STR_PENDING;
    }
    if (n == 0) {
        free(rows);
        showNotice("修复完成", "该应用包的应用 ID 与原生图标缓存已全部补齐。", 1);
        rebuildIconList();
        return;
    }
    free(g_strRows); g_strRows = rows; g_strN = n;
    g_strNext = 0; g_strCoordDone = 0; g_strRunning = 1;
    char msg[160];
    snprintf(msg, sizeof(msg),
             "有 %d 条未补齐，正在按五区服接入" STALE_NAME "修复…", miss > 0 ? miss : n);
    dbNote(msg);
    stRepairPromptShow(msg);   /* 图标页可见的进行中提示,动画出现 */
    crumbLog(STALE_NAME "修复接入 total=%d", n);
    unsigned long th = 0;
    if (pthread_create(&th, NULL, stRepairCoordinator, NULL) == 0)
        pthread_detach(th);
    else {
        g_strRunning = 0;
        stRepairPromptHide();
        showNotice("修复启动失败", "线程创建失败，稍后再试。", 0);
        rebuildIconList();
    }
}
static void stRepairFinishMain(void) {
    if (!g_strRunning || !g_strCoordDone) return;
    g_strCoordDone = 0; g_strRunning = 0;
    int needNew = 0;
    for (int i = 0; i < g_strN; i++)
        if (g_strRows[i].state == STR_NEWID) needNew++;
    int backupOk = 1;
    if (needNew > 0 && storeReady()) backupOk = stBackupLib();   /* 覆盖前备份可还原 */
    int fixedRegion = 0, fixedNew = 0, gone = 0, multi = 0, net = 0, iconFail = 0, skipped = 0;
    for (int i = 0; i < g_strN; i++) {
        StRepairRow *r = &g_strRows[i];
        if (r->state == STR_FOUND) {
            /* 按查到区服标注入库:空区服旧条目换成该区,异区并存不合并 */
            loadDbEntries();
            int exact = 0, emptyRow = 0;
            for (int k = 0; k < g_dbN; k++) {
                if (!strEqNoCase(g_dbBid[k], r->bid)) continue;
                if (!strcasecmp(g_dbRegion[k], r->foundRegion)) exact = 1;
                if (!g_dbRegion[k][0]) emptyRow = 1;
            }
            int ok = 1;
            if (!exact && storeReady()) {
                if (emptyRow) removeDbEntryByBid(r->bid, "");
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = r->bid; e.region = r->foundRegion;
                e.input_name = r->foundName[0] ? r->foundName : r->name;
                e.store_name = e.input_name;
                e.developer = ""; e.version = ""; e.score = -1;
                e.source = STALE_NAME "按区服修复";
                ok = ids_id_upsert(g_store, &e) == 0;
            }
            if (ok && r->iconOk) fixedRegion++;
            else if (ok) iconFail++;
            else gone++;
        } else if (r->state == STR_SKIP) skipped++;
        else if (r->state == STR_NEWID && backupOk && storeReady() &&
                 ids_id_exists(g_store, r->newBid, r->newRegion)) {
            gone++;   /* 新 ID 已是独立条目:不自动合并,保留原条目待手动 */
            appLog(STALE_NAME "包修复候选已是独立条目,未自动合并");
        } else if (r->state == STR_NEWID && backupOk && storeReady()) {
            const char *mp = mapGet(r->bid);
            char bindPath[MAX_PATH] = "";
            if (mp) snprintf(bindPath, sizeof(bindPath), "%s", mp);
            IDSIdEntry e; memset(&e, 0, sizeof(e));
            e.bundle_id = r->newBid; e.region = r->newRegion;
            e.input_name = r->name; e.store_name = r->name;
            e.developer = ""; e.version = ""; e.score = -1;
            e.source = STALE_NAME "自动更换";
            if (ids_id_upsert(g_store, &e) != 0) { gone++; continue; }
            /* 只删目标 bid+region:先收集待删键,遍历完再删,不边遍历边删,
               同 bid 其他区服条目保留 */
            loadDbEntries();
            char delBid[160] = "", delReg[8] = "";
            for (int k = 0; k < g_dbN; k++)
                if (strEqNoCase(g_dbBid[k], r->bid) &&
                    !strcasecmp(g_dbRegion[k], r->region)) {
                    snprintf(delBid, sizeof(delBid), "%s", g_dbBid[k]);
                    snprintf(delReg, sizeof(delReg), "%s", g_dbRegion[k]);
                    break;
                }
            if (delBid[0] && removeDbEntryByBid(delBid, delReg) < 0) {
                gone++; continue;   /* 旧条目没删掉不报已更换 */
            }
            loadDbEntries();
            if (!exclHas(r->bid, NULL)) {
                if (bindPath[0] && fileOk(bindPath))
                    ids_binding_replace_bid(g_store, r->bid, r->newBid);
                mapLoad();
            } else if (exclHas(r->bid, NULL)) {
                if (exclAddMem(r->newBid, NULL)) exclSave();
            }
            ids_selection_replace_bid(g_store, r->bid, r->newBid, r->region, r->newRegion);
            stHistoryAdd(r->bid, r->newBid, r->name, r->newRegion, "包修复自动更换");
            dbSelRemove(r->bid, r->region);
            fixedNew++;
        } else if (r->state == STR_NET) net++;
        else if (r->candN > 1) multi++;
        else gone++;
    }
    loadDbEntries();
    storeExportIdSnapshot();
    rebuildHomeList();
    rebuildIconList();
    int fixed = fixedRegion + fixedNew;
    int fail = g_strN - fixed;
    crumbLog(STALE_NAME "修复完成 fixed=%d region=%d newid=%d fail=%d gone=%d multi=%d net=%d",
             fixed, fixedRegion, fixedNew, fail, gone, multi, net);
    char body[720];
    int off = snprintf(body, sizeof(body),
        "已按五区服（国/美/港/台/日）接入" STALE_NAME "修复 %d 条"
        "（按区服补齐 %d 条，自动更换新 ID %d 条）。",
        fixed, fixedRegion, fixedNew);
    if (fail > 0) {
        off += snprintf(body + off, sizeof(body) - (size_t)off,
                        "\n仍失败 %d 条：", fail);
        if (gone > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· %d 条五区都查不到且无唯一替代（已下架或 ID 写错，保留原条目）", gone);
        if (multi > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· %d 条同名候选多个，未瞎换（保留原条目）", multi);
        if (net > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· %d 条网络无响应（稍后重新写入可再修）", net);
        if (iconFail > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· %d 条查到了应用但图标下载失败（稍后重新写入可再修）", iconFail);
        if (skipped > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· %d 条区服不在五区校验范围，已跳过未改写", skipped);
        if (!backupOk && needNew > 0)
            off += snprintf(body + off, sizeof(body) - (size_t)off,
                "\n· 备份失败，未自动更换新 ID，ID 库未覆盖");
    } else
        snprintf(body + off, sizeof(body) - (size_t)off,
                 "\n该应用包的应用 ID 与原生图标缓存已全部补齐。");
    stRepairPromptHide();   /* 提示下沉淡出与结果弹窗上浮淡入交叉,不硬切 */
    dbDialogShow(fail > 0 ? "修复完成（部分仍失败）" : "修复完成", body,
                 "知道了", "打开" STALE_NAME, 0, ^(int r) {
                     if (!r) stShowPanel();
                 });
}

/* ---- UI ---- */
static void stRender(void);
static void stIpaCleanupRepair(const char *reason); /* 非商店IPA副本清理(定义在修复段) */
/* 分类归组单一口径 stale.group:未知/越界 cls 一律归查不到组,
   与 stCounts 的 default 计数一致,胶囊数=展开组条数不打架 */
static int stGroupOf(int cls) {
    switch (cls) {
        case ST_OK: return 0;
        case ST_FIXED: case ST_RENAMED: case ST_NEWID: return 1;
        case ST_GONE: return 2;
        case ST_SKIP_SYS: case ST_SKIP_NONSTORE: case ST_SKIP_IGNORED: return 4;
        default: return 3;   /* ST_UNKNOWN 与未知值同组 */
    }
}
/* 单控件全屏页 stale.single:只用一个 UIView 铺满整屏,不拼接
   mask+卡片+底衬三件。旧拼接底部黑角根因:卡片圆角32切出底下
   压暗 mask(0.45深色),dock 上方左右露出黑三角。
   现单页方角不透明实底盖满整屏,dock 提层压在单页之上仍可切换,
   dock 玻璃透出的是同色单页,无接缝无黑角。 */
/* 液态蒙版展开 stale.liquid:像开屏进入主界面,从功能按钮整框出发,
   单控件非等比缩放+位移扩到全屏,圆角反向补偿全程液态圆角收至方角,
   同 ceEaseCurve 开启曲线 120 帧;无锚点回退居中轻缩放淡入。
   只动单控件 layer,不加 mask/玻璃/底衬拼接件。 */
static void stLiquidOpen(id_t page, double W, double H) {
    if (!page) return;
    /* 同网页版按钮 stale.webbtn:从按钮整框液态展开,透明度同ST_ANIM_OPEN
       放慢淡入,不再fadeMaskIn的0.38快淡(用户:动画太快) */
    ceIslandBadgeSync();
    id_t layer = m0(page, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    int fresh = g_anchorValid && (CACurrentMediaTime() - g_anchorAt) < 6.0;
    CGRect_t pf0 = frameOf(page);
    double pcx = pf0.origin.x + W / 2.0, pcy = pf0.origin.y + H / 2.0;
    double acx = pcx, acy = pcy, aw = 0, ah = 0;
    if (fresh && g_anchorRectValid && g_anchorRW > 0 && g_anchorRH > 0) {
        aw = g_anchorRW; ah = g_anchorRH;
        acx = g_anchorRX + aw / 2.0; acy = g_anchorRY + ah / 2.0;
    } else if (fresh) { acx = g_anchorX; acy = g_anchorY; }
    g_anchorValid = 0; g_anchorRectValid = 0;   /* 锚点消费一次防陈旧飞错位 */
    { char ab[128]; snprintf(ab, sizeof(ab), "%.1f,%.1f,%.1f,%.1f", acx, acy, aw, ah);
      objc_setAssociatedObject(page, &kStAnchorKey, ns(ab), 1); } /* 关闭收回同锚点 */
    double sx = aw > 0 ? aw / W : 0.92, sy = ah > 0 ? ah / H : 0.92;
    if (sx < 0.04) sx = 0.04; if (sx > 1.0) sx = 1.0;
    if (sy < 0.04) sy = 0.04; if (sy > 1.0) sy = 1.0;
    double dx = acx - pcx, dy = acy - pcy;
    if (aw <= 0 && fabs(dx) < 1.0 && fabs(dy) < 1.0) dy = 14.0;
    id_t tf = ceEaseCurve(1);
    struct { const char *kp; double from, to; const char *key; } an[4] = {
        { "transform.translation.x", dx, 0.0, "stale.liquid.x" },
        { "transform.translation.y", dy, 0.0, "stale.liquid.y" },
        { "transform.scale.x", sx, 1.0, "stale.liquid.sx" },
        { "transform.scale.y", sy, 1.0, "stale.liquid.sy" },
    };
    for (int i = 0; i < 4; i++) {
        id_t a = basicAnim(an[i].kp, numd(an[i].from), numd(an[i].to),
                           ST_ANIM_OPEN, 0.0, 0, 0);
        if (a) { if (tf) v1(a, "setTimingFunction:", tf);
                 m2(layer, "addAnimation:forKey:", a, ns(an[i].key)); }
    }
    /* 液态圆角:按钮圆角随缩放反向补偿,扩满收至 0 方角无黑角 */
    double gs = sx * sy; if (gs < 0.0016) gs = 0.0016;
    double rFrom = CE_MODAL_RADIUS / __builtin_sqrt(gs);
    double rMax = (W < H ? W : H) / 2.0;
    if (rFrom > rMax) rFrom = rMax;
    mD(layer, "setCornerRadius:", CE_MODAL_RADIUS);   /* 统一展开卡圆角,不再全屏方角 */
    if (respondsTo(layer, "setCornerCurve:")) v1(layer, "setCornerCurve:", ns("continuous"));
    vBool(layer, "setMasksToBounds:", 1);
    id_t ra = basicAnim("cornerRadius", numd(rFrom), numd(CE_MODAL_RADIUS),
                        ST_ANIM_OPEN, 0.0, 0, 0);
    if (ra) { if (tf) v1(ra, "setTimingFunction:", tf);
              m2(layer, "addAnimation:forKey:", ra, ns("stale.liquid.corner")); }
    { id_t op = basicAnim("opacity", numd(0.0), numd(1.0), ST_ANIM_FADE, 0.0, 0, 0); /* stale.animfix 透明度前段完成,不陪跑0.68鬼影 */
      if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                m2(layer, "addAnimation:forKey:", op, ns("stale.liquid.op")); } }
    crumbLog("失效扫描液态蒙版展开 anchor=%.0f,%.0f %.0fx%.0f -> %.0fx%.0f",
             acx - aw / 2.0, acy - ah / 2.0, aw, ah, W, H);
}
/* 子页同统一展开卡框(03:00):详情/更多不再全屏,盖在失效扫描卡同框,
   底边/圆角/动画同其他工具;无主卡时回退统一几何尺寸居中下部 */
static id_t stSinglePage(double W, double H, id_t tint) {
    (void)W; (void)H;
    id_t host = g_stPanel ? m0(g_stPanel, "superview") : topMostView();
    if (!host) return NULL;
    CGRect_t fr;
    if (g_stCard && m0(g_stCard, "superview")) fr = frameOf(g_stCard);
    else { double cw = ctlCardW(), ch = ctlBodyH();
           fr = RECT(CTL_CARD_X, screenBounds().size.h - 210.0 - ch, cw, ch); }
    id_t page = initFrame(C("UIView"), fr);
    v1(page, "setBackgroundColor:", tint ? tint : ceCard());
    vBool(page, "setOpaque:", 1);
    vBool(page, "setClipsToBounds:", 1);
    dbRound(page, CE_MODAL_RADIUS);
    v1(host, "addSubview:", page);
    /* stale.perf3 建完再展开:旧版先启动液态动画再建标题/按钮/分类卡,
       建页同步重活堵住动画首帧=展开卡/闪屏;现调用方建完内容才
       stLiquidOpen,同一runloop内呈现前完成,无全屏闪现 */
    return page;
}

/* 关闭液态蒙版 stale.liquidclose:同网页版按钮收起,单控件反向缩放+位移
   收回打开时的功能按钮整框,圆角反向补偿长回液态圆角,末段淡出,
   ST_ANIM_CLOSE放慢;旧版dismissModal(p,NULL,NULL)卡片为空只剩0.30淡出
   =用户说的关闭没动画。锚点按页存associated,子页/主单页各收各的按钮,
   切dock关全部也走此路;退场期间关交互防连点穿透,模型层定格终态防回弹。 */
static void stLiquidClose(id_t page) {
    if (!page) return;
    if (g_stCloseInstant) { v0(page, "removeFromSuperview"); return; } /* stale.nooverlap */
    dismissKeyboard();
    vBool(page, "setUserInteractionEnabled:", 0);
    CGRect_t pf = frameOf(page);
    double W = pf.size.w, H = pf.size.h;
    if (W <= 0 || H <= 0) { CGRect_t sb = screenBounds(); W = sb.size.w; H = sb.size.h; }
    double pcx = pf.origin.x + W / 2.0, pcy = pf.origin.y + H / 2.0;
    double acx = pcx, acy = pcy, aw = 0, ah = 0;
    id_t av = (id_t)objc_getAssociatedObject(page, &kStAnchorKey);
    const char *as = (av && respondsTo(av, "UTF8String"))
        ? ((const char *(*)(id_t, SEL_T))objc_msgSend)(av, S("UTF8String")) : NULL;
    if (as) sscanf(as, "%lf,%lf,%lf,%lf", &acx, &acy, &aw, &ah);
    double sx = aw > 0 ? aw / W : 0.92, sy = ah > 0 ? ah / H : 0.92;
    if (sx < 0.04) sx = 0.04; if (sx > 1.0) sx = 1.0;
    if (sy < 0.04) sy = 0.04; if (sy > 1.0) sy = 1.0;
    double dx = acx - pcx, dy = acy - pcy;
    if (aw <= 0 && fabs(dx) < 1.0 && fabs(dy) < 1.0) dy = 14.0;
    id_t layer = m0(page, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) {
        v0(page, "removeFromSuperview"); return;
    }
    id_t tf = ceEaseCurve(0);
    struct { const char *kp; double from, to; const char *key; } an[4] = {
        { "transform.translation.x", 0.0, dx, "stale.liquidclose.x" },
        { "transform.translation.y", 0.0, dy, "stale.liquidclose.y" },
        { "transform.scale.x", 1.0, sx, "stale.liquidclose.sx" },
        { "transform.scale.y", 1.0, sy, "stale.liquidclose.sy" },
    };
    for (int i = 0; i < 4; i++) {
        id_t a = basicAnim(an[i].kp, numd(an[i].from), numd(an[i].to),
                           ST_ANIM_CLOSE, 0.0, 0, 0);
        if (a) { if (tf) v1(a, "setTimingFunction:", tf);
                 m2(layer, "addAnimation:forKey:", a, ns(an[i].key)); }
    }
    double gs = sx * sy; if (gs < 0.0016) gs = 0.0016;
    double rEnd = CE_MODAL_RADIUS / __builtin_sqrt(gs);
    double rMax = (W < H ? W : H) / 2.0;
    if (rEnd > rMax) rEnd = rMax;
    vBool(layer, "setMasksToBounds:", 1);
    if (respondsTo(layer, "setCornerCurve:")) v1(layer, "setCornerCurve:", ns("continuous"));
    mD(layer, "setCornerRadius:", rEnd);   /* 模型层定格终态 */
    id_t ra = basicAnim("cornerRadius", numd(CE_MODAL_RADIUS), numd(rEnd),
                        ST_ANIM_CLOSE, 0.0, 0, 0);
    if (ra) { if (tf) v1(ra, "setTimingFunction:", tf);
              m2(layer, "addAnimation:forKey:", ra, ns("stale.liquidclose.corner")); }
    /* 末段才淡出:前段不透明液态蒙版收回露出下层,最后0.18s融掉不硬消失 */
    vFloat(layer, "setOpacity:", 0.0f);
    id_t op = basicAnim("opacity", numd(1.0), numd(0.0), CE_TOOL_PRESS,
                        ST_ANIM_CLOSE - CE_TOOL_PRESS, 0, 0);   /* ai.db102 末段淡出照工具栏按压参数 */
    if (op) { if (tf) v1(op, "setTimingFunction:", tf);
              m2(layer, "addAnimation:forKey:", op, ns("stale.liquidclose.op")); }
    crumbLog("失效扫描液态蒙版收回 anchor=%.0f,%.0f %.0fx%.0f", acx - aw / 2.0, acy - ah / 2.0, aw, ah);
    scheduleRemove(page, ST_ANIM_CLOSE);
}
/* 分类卡预览异步回填 stale.preview:主线程只贴缓存,未命中后台解码
   回主线程贴图;返回分类不再同步解码卡主线程 */
static void stPreviewFillAsync(id_t iv, const char *path) {
    if (!iv || !path || !path[0]) return;
    if (!g_stThumbQ) {
        g_stThumbQ = m0(m0(K("NSOperationQueue"), "alloc"), "init");
        if (g_stThumbQ) { v0(g_stThumbQ, "retain");
            if (respondsTo(g_stThumbQ, "setMaxConcurrentOperationCount:"))
                v1Long(g_stThumbQ, "setMaxConcurrentOperationCount:", 6); }
    }
    if (!g_stThumbQ) return;
    v0(iv, "retain");
    char *pathCopy = strdup(path);
    void (^worker)(void) = ^(void) {
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        id_t th = pathCopy ? rowThumb(pathCopy, 52.0) : NULL;
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq && th) {
            void (^fin)(void) = ^(void) {
                if (g_stPanel && m0(iv, "superview")) { ceCrossfade(iv); v1(iv, "setImage:", th); /* stale.animfix 回填交叉淡化不pop */ id_t _subs=m0(iv,"subviews"); unsigned long _n=_subs?countOf(_subs):0; for(unsigned long _i=0;_i<_n;_i++) v0(atIndex(_subs,_i),"removeFromSuperview"); v1(iv,"setBackgroundColor:",m0(K("UIColor"),"clearColor")); } /* stale.noletter 有图去首字 */
                v0(th, "release"); v0(iv, "release"); free(pathCopy);
            };
            void *cp2 = _Block_copy(fin);
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(mq, S("addOperationWithBlock:"), cp2);
            _Block_release(cp2);
        } else { if (th) v0(th, "release"); v0(iv, "release"); free(pathCopy); }
        if (pool) v0(pool, "drain");
    };
    void *cp = _Block_copy(worker);
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(g_stThumbQ, S("addOperationWithBlock:"), cp);
    _Block_release(cp);
}
static void stClosePanel(void) {
    if (g_actionTarget && respondsTo(K("NSObject"), "cancelPreviousPerformRequestsWithTarget:selector:object:"))
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(K("NSObject"),
            S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doStGridFill:"), NULL); /* stale.animfix 连点返回取消回填防中途闪换 */
    stIpaCleanupRepair("close-panel");   /* 关闭修复即删导入IPA副本释放空间 */
    g_stNonBusy = 0; g_stNonMsg[0] = 0;   /* 关面板复位修复状态 stale.nonreset */
    g_stWinLo = -1; g_stWinHi = -1; g_stGridGen++;
    for (int i = 0; i < g_stCellN; i++) g_stCells[i].cell = -1;
    if (!g_stPanel) return;
    id_t panel = g_stPanel, card = g_stCard;
    g_stPanel = NULL; g_stCard = NULL; g_stScroll = NULL; g_stContent = NULL;
    g_stSubLabel = NULL; g_stProgLabel = NULL; g_stFadeOverlay = NULL;
    g_stProgBar = NULL; g_stProgFill = NULL;
    g_stStartBtn = NULL; g_stCancelBtn = NULL; g_stRestoreBtn = NULL;
    for (int i = 0; i < 5; i++) { g_stCapBg[i] = NULL; g_stCapLab[i] = NULL; g_stCapTap[i] = NULL; }
    g_stIgnoreBtn = NULL; g_stFullBtn = NULL; g_stExportBtn = NULL; g_stUndoBtn = NULL; g_stNonBtn = NULL;
    if (g_stCloseInstant) { v0(panel, "removeFromSuperview"); return; }
    dismissModal(panel, card, dbQuickToolAnchor(14));   /* 统一展开:缩回面板/快捷栏按钮同其他工具 */
}
/* 计数分开:正常/已更换/失效保留/查不到/跳过,汇总对得上总数 */
static void stCounts(int *ok, int *gone, int *ren, int *newid,
                     int *unk, int *fixed, int *skip) {
    *ok = *gone = *ren = *newid = *unk = *fixed = *skip = 0;
    for (int i = 0; i < g_stN; i++) {
        switch (g_stRows[i].cls) {
            case ST_OK: (*ok)++; break;
            case ST_GONE: (*gone)++; break;
            case ST_RENAMED: (*ren)++; break;
            case ST_NEWID: (*newid)++; break;
            case ST_FIXED: (*fixed)++; break;
            case ST_SKIP_SYS: case ST_SKIP_NONSTORE: case ST_SKIP_IGNORED: (*skip)++; break;
            default: (*unk)++; break;
        }
    }
}
/* App 资源库式分类卡:两列大圆角玻璃卡,卡内图标预览,卡下名+条数,
   点卡展开该类全部紧凑行(可滚动)再点收起 */

/* ---- 展开网格虚拟化 stale.virt:573条只建可见区±2行,cell池复用,
   图标走缩略图缓存异步回填(主线程零解码),格子轻背景无逐格真玻璃 ---- */

/* 图标解析链 stale.icon:绑定/包内图 -> 系统随包图 -> 原生缓存 -> 商店下载回填。
   旧网格只查 appicons/<bid>.png,系统图在 sysicons/sys-<bid> 全漏(App Store/设置首字),
   绑定图也不查。中文首字旧版只取1字节成非法UTF-8空白,改取完整UTF-8字符。 */
static void stFirstLetter(const char *name, const char *bid, char *out, size_t cap) {
    const char *src = (name && name[0]) ? name : ((bid && bid[0]) ? bid : "?");
    unsigned char c = (unsigned char)src[0];
    int ln = c < 0x80 ? 1 : (c & 0xE0) == 0xC0 ? 2 : (c & 0xF0) == 0xE0 ? 3 : (c & 0xF8) == 0xF0 ? 4 : 1;
    if (ln > (int)strlen(src)) ln = 1;
    if ((size_t)ln >= cap) ln = (int)cap - 1;
    memcpy(out, src, (size_t)ln); out[ln] = 0;
}
static int stIconPath(StaleRow *r, char *out, size_t cap) {
    if (!r || !r->bid[0]) return 0;
    const char *bp = iconForBid(r->bid, r->name);   /* 绑定图/包内自动匹配优先 */
    if (bp && bp[0] && fileOk(bp)) { snprintf(out, cap, "%s", bp); return 1; }
    if (sysIconIndex(r->bid) >= 0) {                /* 系统随包图61全覆盖 */
        if (sysIconPathForBid(r->bid, out, cap)) return 1;
        kickSysIcons();
    }
    iconCacheInit(); iconCachePath(r->bid, out, cap);   /* 商店原生缓存 */
    if (fileOk(out)) return 1;
    sysIconCachePath(r->bid, out, cap);
    if (fileOk(out)) return 1;
    out[0] = 0; return 0;
}
static char g_stIconTried[256][160]; static int g_stIconTriedN;
static int stIconTried(const char *bid) {
    for (int i = 0; i < g_stIconTriedN; i++) if (!strcmp(g_stIconTried[i], bid)) return 1;
    if (g_stIconTriedN < 256) snprintf(g_stIconTried[g_stIconTriedN++], 160, "%s", bid);
    return 0;
}
static StCell *stCellSlot(int i) {
    if (i < g_stCellN) return &g_stCells[i];
    if (g_stCellN >= ST_GRID_POOL) return NULL;
    StCell *c = &g_stCells[g_stCellN++];
    c->cell = -1;
    c->box = initFrame(C("UIView"), RECT(0, 0, 80, ST_GRID_CELLH)); v0(c->box, "retain");
    v1(c->box, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    c->iv = initFrame(C("UIImageView"), RECT(14, 2, 60, 60)); v0(c->iv, "retain");
    v1Long(c->iv, "setContentMode:", 2);
    vBool(c->iv, "setClipsToBounds:", 1);
    dbRound(c->iv, 12.0);
    /* stale.perf2:不再逐格栅格化(48格各一张离屏位图,绑图即失效重栅=闪屏卡顿);圆角裁剪GPU直合成 */
    v1(c->iv, "setBackgroundColor:", ceTint()); /* 轻背景占位,无真玻璃 */
    vBool(c->iv, "setUserInteractionEnabled:", 0);
    v1(c->box, "addSubview:", c->iv);
    c->letter = newLabel(c->box, 14, 18, 60, 28, "?", 22, 0.34, ceMuted());
    v0(c->letter, "retain");
    v1Long(c->letter, "setTextAlignment:", 1);
    vBool(c->letter, "setUserInteractionEnabled:", 0);
    c->badge = newLabel(c->box, 40, 0, 38, 15, "", 9.5, 0.30, ceAccent());
    v0(c->badge, "retain");
    v1Long(c->badge, "setTextAlignment:", 1);
    vBool(c->badge, "setAdjustsFontSizeToFitWidth:", 1); /* 徽章缩字不截断 stale.badge */
    mD(c->badge, "setMinimumScaleFactor:", 0.7);
    v1(c->badge, "setBackgroundColor:", tinted(ceCard(), 0.88)); /* 轻背景角标,无真玻璃 */
    vBool(c->badge, "setClipsToBounds:", 1);
    dbRound(c->badge, 7.5);
    vBool(c->badge, "setUserInteractionEnabled:", 0);
    c->name = newLabel(c->box, 0, 66, 80, 34, "", 11.5, 0.10, ceInk());
    v0(c->name, "retain");
    v1Long(c->name, "setTextAlignment:", 1);
    v1Long(c->name, "setNumberOfLines:", 2);
    v1Long(c->name, "setLineBreakMode:", 4);
    vBool(c->name, "setAdjustsFontSizeToFitWidth:", 0);
    vBool(c->name, "setUserInteractionEnabled:", 0);
    c->tap = initFrame(C("UIButton"), RECT(0, 0, 80, ST_GRID_CELLH - 4));
    v0(c->tap, "retain");
    v1(c->tap, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (respondsTo(c->tap, "setConfiguration:")) v1(c->tap, "setConfiguration:", NULL);
    vBool(c->tap, "setOpaque:", 0);
    newTap(c->tap, "doMuse:", ST_ROW_TAG0);
    v1(c->box, "addSubview:", c->tap);
    return c;
}
static void stCellBind(StCell *c, int cell) {
    int row = g_stExpIdx[cell];
    StaleRow *r = &g_stRows[row];
    double cellW = (g_stGridCW - 8.0 - (ST_GRID_COLS - 1) * 8.0) / ST_GRID_COLS;
    double cx = 4.0 + (cell % ST_GRID_COLS) * (cellW + 8.0);
    double cy = g_stGridY + (cell / ST_GRID_COLS) * ST_GRID_CELLH;
    c->cell = cell;
    vR(c->box, "setFrame:", RECT(cx, cy, cellW, ST_GRID_CELLH));
    double ix = (cellW - 60.0) / 2.0;
    vR(c->iv, "setFrame:", RECT(ix, 2, 60, 60));
    vR(c->letter, "setFrame:", RECT(ix, 18, 60, 28));
    vR(c->badge, "setFrame:", RECT(ix, 0, 60, 15)); /* 徽章加宽不截断 stale.badge */
    vR(c->name, "setFrame:", RECT(0, 66, cellW, 34));
    vR(c->tap, "setFrame:", RECT(0, 0, cellW, ST_GRID_CELLH - 4));
    v1Long(c->tap, "setTag:", (long)(ST_ROW_TAG0 + row));
    const char *badge = stxBadgeText(r->cls); id_t bcol = stxBadgeColor(r->cls);
    char badgeBuf[64];
    if (g_stExpAgg && cell < g_stExpN && g_stExpAgg[cell] > 1)
        snprintf(badgeBuf, sizeof(badgeBuf), "%s ×%d", badge, g_stExpAgg[cell]);
    else snprintf(badgeBuf, sizeof(badgeBuf), "%s", badge);
    v1(c->badge, "setText:", ns(badgeBuf)); /* 聚合数徽章明示 stale.agg */
    v1(c->badge, "setTextColor:", bcol);
    { char sn[96]; stShortName(sn, sizeof(sn), r->name);
      v1(c->name, "setText:", ns(sn[0] ? sn : r->bid)); } /* 短名显示 stale.short */
    v1(c->tap, "setAccessibilityLabel:", ns(stxRowFullLabel(row)));
    char lt[8]; stFirstLetter(r->name, r->bid, lt, sizeof(lt));
    v1(c->letter, "setText:", ns(lt));
    char ip[MAX_PATH]; int haveIp = stIconPath(r, ip, sizeof(ip));
    id_t img = rowThumbCached(ip, 52.0);   /* stale.perf2:同预览档52/56命中缓存,旧60档必miss全格解码;主线程只贴缓存 */
    if (img) { v1(c->iv, "setImage:", img); v0(img, "release"); vBool(c->letter, "setHidden:", 1); return; }
    v1(c->iv, "setImage:", NULL);
    vBool(c->letter, "setHidden:", 0);
    if (g_stDeferThumb) return;   /* stale.perf2:动画完onStGridFill重绑回填 */
    if (!haveIp) {
        /* 商店下载回填 stale.icon:非系统应用后台lookup补图,成功回主线程贴;
           每bid只试一次防滚动重复请求。 */
        /* 4G 图标下载开关:关且蜂窝网络时不下载图标,只显首字 */
        if (sysIconIndex(r->bid) < 0 &&
            !(g_stCellular && !stKvFlag("cellular_icon", 1)) &&
            !stIconTried(r->bid)) {
            char *bidCopy = strdup(r->bid); int gen2 = g_stGridGen;
            void (^dl)(void) = ^(void) {
                id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
                int ok = bidCopy ? fetchIconForBid(bidCopy) : 0;
                if (ok) {
                    char np[MAX_PATH]; iconCachePath(bidCopy, np, sizeof(np));
                    id_t th = rowThumb(np, 52.0);
                    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
                    if (mq && th) {
                        void (^fin)(void) = ^(void) {
                            if (gen2 == g_stGridGen && c->cell == cell && g_stPanel)
                                { ceCrossfade(c->iv); v1(c->iv, "setImage:", th); vBool(c->letter, "setHidden:", 1); } /* stale.animfix */
                            v0(th, "release"); free(bidCopy);
                        };
                        void *cp3 = _Block_copy(fin);
                        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(mq, S("addOperationWithBlock:"), cp3);
                        _Block_release(cp3);
                    } else { if (th) v0(th, "release"); free(bidCopy); }
                } else free(bidCopy);
                if (pool) v0(pool, "drain");
            };
            if (!g_stThumbQ) {
                g_stThumbQ = m0(m0(K("NSOperationQueue"), "alloc"), "init");
                if (g_stThumbQ) { v0(g_stThumbQ, "retain");
                    if (respondsTo(g_stThumbQ, "setMaxConcurrentOperationCount:"))
                        v1Long(g_stThumbQ, "setMaxConcurrentOperationCount:", 6); }
            }
            if (g_stThumbQ) {
                void *cp4 = _Block_copy(dl);
                ((void (*)(id_t, SEL_T, void *))objc_msgSend)(g_stThumbQ, S("addOperationWithBlock:"), cp4);
                _Block_release(cp4);
            } else free(bidCopy);
        }
        return;
    }
    decodeEnsureWorkers();
    if (!g_stThumbQ) {
        g_stThumbQ = m0(m0(K("NSOperationQueue"), "alloc"), "init");
        if (g_stThumbQ) {
            v0(g_stThumbQ, "retain");
            if (respondsTo(g_stThumbQ, "setMaxConcurrentOperationCount:"))
                v1Long(g_stThumbQ, "setMaxConcurrentOperationCount:", 6);
        }
    }
    if (!g_stThumbQ) return;
    char *pathCopy = strdup(ip);
    int gen = g_stGridGen;
    void (^worker)(void) = ^(void) {
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        id_t th = pathCopy ? rowThumb(pathCopy, 52.0) : NULL;   /* retained,已入缓存 */
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq && th) {
            void (^fin)(void) = ^(void) {
                if (gen == g_stGridGen && c->cell == cell && g_stPanel)
                    { ceCrossfade(c->iv); v1(c->iv, "setImage:", th); vBool(c->letter, "setHidden:", 1); } /* stale.animfix */
                v0(th, "release"); free(pathCopy);
            };
            void *cp2 = _Block_copy(fin);
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(mq, S("addOperationWithBlock:"), cp2);
            _Block_release(cp2);
        } else { if (th) v0(th, "release"); free(pathCopy); }
        if (pool) v0(pool, "drain");
    };
    void *cp = _Block_copy(worker);
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(g_stThumbQ, S("addOperationWithBlock:"), cp);
    _Block_release(cp);
}
static void stGridWindow(void) {   /* 只布局可见行±2行,窗口没变直接返回 */
    if (!g_stPanel || !g_stScroll || !g_stContent || g_stExpandGroup < 0 || g_stExpN <= 0) return;
    double off = contentOffsetOf(g_stScroll).y;
    double vh = frameOf(g_stScroll).size.h;
    int totalRows = (g_stExpN + ST_GRID_COLS - 1) / ST_GRID_COLS;
    int pad = g_stAnimDir == 1 ? 0 : 2;   /* stale.perf2:展开动画期只绑可见行,±2行动画完再填 */
    int r0 = (int)((off - g_stGridY) / ST_GRID_CELLH) - pad; if (r0 < 0) r0 = 0;
    int r1 = (int)((off + vh - g_stGridY) / ST_GRID_CELLH) + pad;
    if (r1 > totalRows - 1) r1 = totalRows - 1;
    int lo = r0 * ST_GRID_COLS, hi = (r1 + 1) * ST_GRID_COLS - 1;
    if (hi >= g_stExpN) hi = g_stExpN - 1;
    if (lo == g_stWinLo && hi == g_stWinHi) return;
    g_stWinLo = lo; g_stWinHi = hi;
    for (int i = 0; i < g_stCellN; i++) {
        StCell *c = &g_stCells[i];
        if (c->cell >= 0 && (c->cell < lo || c->cell > hi)) {
            c->cell = -1;
            if (m0(c->box, "superview")) v0(c->box, "removeFromSuperview");
        }
    }
    for (int cell = lo; cell <= hi; cell++) {
        int have = 0;
        for (int i = 0; i < g_stCellN; i++) if (g_stCells[i].cell == cell) { have = 1; break; }
        if (have) continue;
        StCell *c = NULL;
        for (int i = 0; i < g_stCellN; i++) if (g_stCells[i].cell < 0) { c = &g_stCells[i]; break; }
        if (!c) c = stCellSlot(g_stCellN);
        if (!c) break;
        stCellBind(c, cell);
        v1(g_stContent, "addSubview:", c->box);
    }
}
static int stOnScroll(id_t sv) {   /* 11模块滚动回调转发:失效网格虚拟化窗口 */
    if (!sv || sv != g_stScroll) return 0;
    stGridWindow();
    return 1;
}
static void onStGridFill(id_t self, SEL_T cmd, id_t obj) {   /* 动画后填可见窗 stale.anim */
    (void)self; (void)cmd; (void)obj;
    g_stDeferThumb = 0;   /* stale.perf2:动画完才入队解码/下载回填 */
    if (!g_stPanel) return;
    stGridWindow();
    for (int i = 0; i < g_stCellN; i++) {
        StCell *c = &g_stCells[i];
        if (c->cell >= 0 && c->box && m0(c->box, "superview") && !m0(c->iv, "image"))
            stCellBind(c, c->cell);
    }
}
/* 面板高度按内容收紧 stale.fit:分类卡态不留大片空白,展开网格才放大;
   按钮区随面板底走,scroll 高同步。 */
static void stFitPanel(double contentH) {
    (void)contentH;   /* 全屏页固定几何:不再按内容收紧/放大,滚动区自适应 */
    if (!g_stCard || !g_stScroll) return;
    /* 统一展开界面:卡框由ctlConnectedCard定(底边/衔接尖),渲染不改框 */
    g_stCardW = g_stCtl.cardW; g_stCardH = g_stCtl.bodyH;
    vR(g_stScroll, "setFrame:",
       RECT(12, ST_SCROLL_Y, g_stCardW - 24.0, g_stCardH - ST_SCROLL_Y - 12.0));
}
static int stResultStale(void) {   /* 旧结果失效 stale.old:只认指纹,
    g_dbN 含重复/未确认与去重后 g_stN 本就不等,旧口径恒误报失效。
    stale.perf:指纹=全库列表+qsort,展开/收回每渲染都算必卡;3秒缓存,
    动画期间直接用缓存(卡片态已验过),且不再loadDbEntries重装全库 */
    if (g_stRunning || g_stWhen <= 0 || !g_stResultLibVer) return 0;
    static double lastAt; static int lastRes; static unsigned long long lastVer;
    double now = (double)time(NULL);
    if (lastVer == g_stResultLibVer && now - lastAt < 3.0) return lastRes;
    if (g_stAnimDir && lastVer == g_stResultLibVer) return lastRes;
    lastRes = stLibFingerprint() != g_stResultLibVer;
    lastVer = g_stResultLibVer; lastAt = now;
    return lastRes;
}
static void stHeroFly(id_t v, double dx0, double dy0, double dx1, double dy1,
                      double sc0, double sc1, double delay) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t tf = ceEaseCurve(sc1 < sc0 ? 0 : 1); /* stale.animfix 收回退场曲线,展开入场曲线 */
    struct { const char *kp; double a, b; const char *key; } an[3] = {
        { "transform.translation.x", dx0, dx1, "stale.hero.x" },
        { "transform.translation.y", dy0, dy1, "stale.hero.y" },
        { "transform.scale", sc0, sc1, "stale.hero.sc" },
    };
    for (int i = 0; i < 3; i++) {
        id_t a = basicAnim(an[i].kp, numd(an[i].a), numd(an[i].b),
                           ST_HERO_DUR, delay, 0, 0);
        if (a) { if (tf) v1(a, "setTimingFunction:", tf);
                 m2(layer, "addAnimation:forKey:", a, ns(an[i].key)); }
    }
}
static void stHeroFade(id_t v, double from, double to, double dur, double delay) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    vFloat(layer, "setOpacity:", (float)to); /* stale.animfix 模型层定格终态:延迟淡入不先全显,淡出完不回弹闪现 */
    id_t a = basicAnim("opacity", numd(from), numd(to), dur, delay, 0, 0);
    id_t tf = ceEaseCurve(to < from ? 0 : 1); /* stale.animfix 入退曲线分开 */
    if (a) { if (tf) v1(a, "setTimingFunction:", tf);
             m2(layer, "addAnimation:forKey:", a, ns("stale.hero.op")); }
}
/* stale.perf3 覆盖层去玻璃:旧分类卡真玻璃在淡出覆盖层里逐帧重采样
   背景=展开闪屏卡顿;淡出前摘玻璃层换近白实底,视觉仍是白卡淡出 */
static void stStripGlassTree(id_t v) {
    if (!v) return;
    id_t subs = m0(v, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    int hadGlass = 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (!sv) continue;
        long tg = respondsTo(sv, "tag") ? ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) : 0;
        if (tg == CE_GLASS_TAG) { v0(sv, "removeFromSuperview"); hadGlass = 1; }
        else stStripGlassTree(sv);
    }
    if (hadGlass) v1(v, "setBackgroundColor:", tinted(ceCard(), 0.96));
}
static void stRenderRows(void) {
    double _stT0 = CACurrentMediaTime(); int _stAnim0 = g_stAnimDir;   /* stale.perf3 */
    if (!g_stContent || !g_stScroll) return;
    /* 两卡真隔离 stale.iso2:展开/返回时旧内容整组移入覆盖层保留
       交叉淡出,新内容在下层建;另一卡不被删重建、不整区淡入硬切。
       覆盖层不接触摸,动画完定时移除;连点先清旧覆盖层防叠层 */
    double heroOldOff = contentOffsetOf(g_stScroll).y;
    /* 收回存档:当前网格格子盒/行号/图标中心,渲染后飞回卡内 stale.applibanim */
    id_t heroBox[ST_GRID_POOL]; id_t heroIv[ST_GRID_POOL], heroLetter[ST_GRID_POOL], heroName[ST_GRID_POOL], heroBadge[ST_GRID_POOL]; int heroRow[ST_GRID_POOL];
    double heroCx[ST_GRID_POOL], heroCy[ST_GRID_POOL]; int heroN = 0;
    if (g_stAnimDir == -1) {
        for (int i = 0; i < g_stCellN && heroN < ST_GRID_POOL; i++) {
            StCell *c = &g_stCells[i];
            if (c->cell < 0 || !c->box || !m0(c->box, "superview")) continue;
            CGRect_t bf = frameOf(c->box), ivf = frameOf(c->iv);
            heroBox[heroN] = c->box; heroIv[heroN] = c->iv; heroLetter[heroN] = c->letter;
            heroName[heroN] = c->name; heroBadge[heroN] = c->badge;
            heroRow[heroN] = (g_stExpIdx && c->cell < g_stExpN) ? g_stExpIdx[c->cell] : -1;
            heroCx[heroN] = bf.origin.x + ivf.origin.x + ivf.size.w / 2.0;
            heroCy[heroN] = bf.origin.y + ivf.origin.y + ivf.size.h / 2.0;
            heroN++;
        }
    }
    if (g_stFadeOverlay) { v0(g_stFadeOverlay, "removeFromSuperview"); g_stFadeOverlay = NULL; }
    id_t subs = m0(g_stContent, "subviews");
    if (subs) {
        unsigned long n = countOf(subs);
        id_t *rm = (id_t *)malloc(sizeof(id_t) * (n ? n : 1));
        if (rm) {
            for (unsigned long i = 0; i < n; i++) rm[i] = atIndex(subs, i);
            if (g_stAnimDir && n > 0) {
                CGRect_t of = frameOf(g_stContent);
                id_t overlay = initFrame(C("UIView"), RECT(0, -heroOldOff, of.size.w, of.size.h)); /* stale.animfix 展开重置offset后旧卡不跳位 */
                v1(overlay, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
                vBool(overlay, "setUserInteractionEnabled:", 0);
                /* stale.perf2:覆盖层不再整层栅格化(整屏x3倍位图首帧离屏渲染=点开先卡一下再闪);只淡opacity GPU合成 */
                for (unsigned long i = 0; i < n; i++) v1(overlay, "addSubview:", rm[i]);
                stStripGlassTree(overlay);   /* stale.perf3 */
                v1(g_stScroll, "addSubview:", overlay);
                g_stFadeOverlay = overlay;
                /* 展开时新网格压旧卡之上飞,旧卡在下层淡出 stale.applibanim */
                if (g_stAnimDir == 1) v1(g_stScroll, "bringSubviewToFront:", g_stContent);
            } else {
                for (unsigned long i = 0; i < n; i++) v0(rm[i], "removeFromSuperview");
            }
            free(rm);
        }
    }
    double cw = frameOf(g_stContent).size.w;
    static const struct { const char *title; int cls[3]; } groups[5] = {
        { "正常", { ST_OK, -1, -1 } },
        { "已更换", { ST_FIXED, ST_RENAMED, ST_NEWID } },
        { "失效", { ST_GONE, -1, -1 } },
        { "查不到", { ST_UNKNOWN, -1, -1 } },
        { "跳过", { ST_SKIP_SYS, ST_SKIP_NONSTORE, ST_SKIP_IGNORED } },
    };
    if (g_stN == 0) {
        double sh = frameOf(g_stScroll).size.h;
        double ey = sh > 120.0 ? sh / 2.0 - 34.0 : 10.0;
        id_t el = newLabel(g_stContent, 14, ey, cw - 28, 44,
                 stxEmptyText(),   /* 空库/未扫/扫描中文案分开,不再一律还没有结果 */
                 13.5, 0.08, ceMuted());
        v1Long(el, "setTextAlignment:", 1);
        v1Long(el, "setNumberOfLines:", 0);
        vBool(el, "setAdjustsFontSizeToFitWidth:", 0);
        vR(g_stContent, "setFrame:", RECT(0, 0, cw, sh));
        vSize(g_stScroll, "setContentSize:", (CGSize_t){cw, sh});
        if (g_stFadeOverlay) { v0(g_stFadeOverlay, "removeFromSuperview"); g_stFadeOverlay = NULL; } /* stale.animfix 早退清覆盖层 */
        g_stAnimDir = 0; g_stDeferThumb = 0;
        return;
    }
    /* 资源库形态 stale.card:两列圆角矩形卡(半径24<<高/2,非椭圆;
       旧版btnGhost玻璃配置胶囊形+dbRound只改layer=巨大椭圆),
       卡内四宫格图标,分类名+条数在卡下方,0条不占大卡只小行。
       点卡展开该类图标网格(分类名上方+返回),点应用进操作菜单。 */
    double gap = 14.0, cardW = (cw - 8.0 - gap) / 2.0;   /* 全屏两列正方形圆角盒填满宽度,参考 App 资源库 */
    double cardX0 = (cw - (cardW * 2.0 + gap)) / 2.0; if (cardX0 < 4.0) cardX0 = 4.0;
    double cardH = cardW;   /* 正方形盒:宽=高 stale.square */
    double cardRad = cardW * ST_CARD_RADIUS_FRAC;
    double y = 4.0;
    int gnOf[5];
    for (int g = 0; g < 5; g++) gnOf[g] = 0;
    for (int i = 0; i < g_stN; i++) gnOf[stGroupOf(g_stRows[i].cls)]++;
    if (stResultStale()) {   /* 旧结果失效只显提示+重扫入口,不按旧数误导 stale.old */
        g_stExpandGroup = -1;
        id_t wl = newLabel(g_stContent, 20, 26, cw - 40, 64,
            "ID 库已变，上次结果已失效。\n点下方增量扫描或全量重扫重新校验。",
            14, 0.20, ceInk());
        v1Long(wl, "setTextAlignment:", 1);
        v1Long(wl, "setNumberOfLines:", 0);
        vBool(wl, "setAdjustsFontSizeToFitWidth:", 0);
        vR(g_stContent, "setFrame:", RECT(0, 0, cw, 110));
        vSize(g_stScroll, "setContentSize:", (CGSize_t){cw, 110});
        stFitPanel(110);
        if (g_stFadeOverlay) { v0(g_stFadeOverlay, "removeFromSuperview"); g_stFadeOverlay = NULL; } /* stale.animfix 早退清覆盖层 */
        g_stAnimDir = 0; g_stDeferThumb = 0;
        return;
    }
    int eg = g_stExpandGroup;
    if (eg >= 0 && eg < 5 && gnOf[eg] > 0) {
        /* ---- 展开区:返回+分类名上方,图标网格虚拟化 stale.virt ---- */
        id_t back = btnGhost("‹ 分类", RECT(4, y, 88, 40), 15);
        newTap(back, "doMuse:", 2529);
        v1(g_stContent, "addSubview:", back);
        char gh[224];
        snprintf(gh, sizeof(gh), "%s · %d 条%s", groups[eg].title,
                 gnOf[eg], stxGridQuerySuffix());   /* 搜索过滤中标题明示,防以为条目丢了 */
        id_t gl = newLabel(g_stContent, 102, y + 6, cw - 110, 28, gh, 18, 0.36, ceInk());
        vBool(gl, "setAdjustsFontSizeToFitWidth:", 0);
        y += 52.0;
        free(g_stExpIdx); free(g_stExpAgg);
        g_stExpIdx = (int *)malloc(sizeof(int) * (size_t)(gnOf[eg] > 0 ? gnOf[eg] : 1));
        g_stExpAgg = (int *)calloc((size_t)(gnOf[eg] > 0 ? gnOf[eg] : 1), sizeof(int));
        g_stExpN = 0;
        if (g_stExpIdx) {   /* 聚合 stale.agg:同短名(多区/多ID)展示一条,点开详情列各区。
            stale.perf:旧版每条与已聚合逐个比+重算短名=O(n^2),1055条展开必卡;
            改短名只算一次+哈希表查位 O(n),结果顺序/聚合数不变 */
            int hcap = 16; while (hcap < gnOf[eg] * 2 + 16) hcap <<= 1;
            int *htab = (int *)malloc(sizeof(int) * (size_t)hcap);
            char (*hnames)[96] = (char (*)[96])malloc(96 * (size_t)(gnOf[eg] > 0 ? gnOf[eg] : 1));
            if (htab) for (int i = 0; i < hcap; i++) htab[i] = -1;
            for (int i = 0; i < g_stN; i++) {
                if (stGroupOf(g_stRows[i].cls) != eg || !stxGridMatch(i)) continue;
                char si[96]; stShortName(si, sizeof(si), g_stRows[i].name);
                int found = -1;
                if (si[0] && htab && hnames) {
                    unsigned hh = 5381;
                    for (const unsigned char *q = (const unsigned char *)si; *q; q++)
                        hh = hh * 33 + (unsigned)(*q >= 'A' && *q <= 'Z' ? *q + 32 : *q);
                    unsigned slot = hh & (unsigned)(hcap - 1);
                    while (htab[slot] >= 0) {
                        if (!strcasecmp(si, hnames[htab[slot]])) { found = htab[slot]; break; }
                        slot = (slot + 1) & (unsigned)(hcap - 1);
                    }
                    if (found < 0) {
                        snprintf(hnames[g_stExpN], 96, "%s", si);
                        htab[slot] = g_stExpN;
                    }
                }
                if (found >= 0) { if (g_stExpAgg) g_stExpAgg[found]++; }
                else { g_stExpIdx[g_stExpN] = i;
                       if (g_stExpAgg) g_stExpAgg[g_stExpN] = 1;
                       g_stExpN++; }
            }
            free(htab); free(hnames);
        }
        g_stGridY = y; g_stGridCW = cw;
        g_stWinLo = -1; g_stWinHi = -1; g_stGridGen++;
        for (int i = 0; i < g_stCellN; i++) g_stCells[i].cell = -1;
        int rowsN = (g_stExpN + ST_GRID_COLS - 1) / ST_GRID_COLS;
        y += rowsN * ST_GRID_CELLH + 4.0;
        /* 资源库展开 stale.applibanim:立即填可见窗(只贴缓存不解码),
           前7图标从卡内预览位飞到网格位放大,其余淡入轻缩放,
           返回/标题淡入;旧卡覆盖层在下层淡出。 */
        if (g_stAnimDir == 1) {
            g_stDeferThumb = 1;   /* stale.perf2 */
            if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
                ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                    g_actionTarget, S("performSelector:withObject:afterDelay:"),
                    S("doStGridFill:"), NULL, ST_HERO_DUR + 0.05);
            g_stHeroGroup = eg;
            ceNoAnim(^{ vPoint(g_stScroll, "setContentOffset:", (CGPoint_t){0, 0}); });
            stGridWindow();
            stHeroFade(back, 0.0, 1.0, ST_ANIM_FADE, 0.10);
            stHeroFade(gl, 0.0, 1.0, ST_ANIM_FADE, 0.10);
            for (int i = 0; i < g_stCellN; i++) {
                StCell *c = &g_stCells[i];
                if (c->cell < 0 || !c->box || !m0(c->box, "superview")) continue;
                int row = (g_stExpIdx && c->cell < g_stExpN) ? g_stExpIdx[c->cell] : -1;
                int pi = -1;
                for (int k = 0; k < g_stPrevN[eg]; k++)
                    if (g_stPrevRow[eg][k] == row) { pi = k; break; }
                CGRect_t bf = frameOf(c->box), ivf = frameOf(c->iv);
                double icx = bf.origin.x + ivf.origin.x + ivf.size.w / 2.0;
                double icy = bf.origin.y + ivf.origin.y + ivf.size.h / 2.0;
                if (pi >= 0) {
                    double pcx = g_stPrevFrame[eg][pi][0], pcy = g_stPrevFrame[eg][pi][1];
                    double psz = g_stPrevFrame[eg][pi][2];
                    double dx = pcx - icx, dy = (pcy - heroOldOff) - icy;
                    stHeroFly(c->iv, dx, dy, 0, 0, psz / 60.0, 1.0, 0.0);
                    /* stale.perf:首字隐藏时不挂动画,有图格少3条 */
                    if (!mBool0(c->letter, "isHidden"))
                        stHeroFly(c->letter, dx, dy, 0, 0, psz / 60.0, 1.0, 0.0);
                    stHeroFade(c->name, 0.0, 1.0, ST_ANIM_FADE, 0.12);
                    stHeroFade(c->badge, 0.0, 1.0, ST_ANIM_FADE, 0.12);
                } else {
                    /* stale.perf:非hero整格一层动画(旧版iv/letter/name/badge
                       每格9条,36格324条同帧合成必卡);视觉同淡入轻缩放上浮 */
                    double dl = 0.04 + (c->cell / ST_GRID_COLS) * 0.02;
                    if (dl > 0.12) dl = 0.12; /* stale.animfix stagger总预算对齐hero */
                    /* stale.perf3 非hero只淡入不飞:36格transform+opacity
                       双动画同帧合成卡,hero飞入保留资源库动画 */
                    stHeroFade(c->box, 0.0, 1.0, ST_ANIM_FADE, dl);
                }
            }
        } else {
            stGridWindow();
        }
    } else {
        g_stExpandGroup = -1;
        int slot = 0;
        char zeroLine[160] = ""; size_t zw = 0;
        for (int g = 0; g < 5; g++) {
            if (gnOf[g] == 0) {   /* 0条小行汇总,不占大卡 */
                zw += (size_t)snprintf(zeroLine + zw, sizeof(zeroLine) - zw,
                                       "%s%s 0 条", zw ? " · " : "", groups[g].title);
                continue;
            }
            double cx = cardX0 + (slot % 2) * (cardW + gap);
            double cy = y + (slot / 2) * (cardH + ST_CARD_LABEL_H + gap);
            g_stCardFrame[g][0] = cx; g_stCardFrame[g][1] = cy;
            g_stCardFrame[g][2] = cardW; g_stCardFrame[g][3] = cardH;
            g_stCardFrameOk[g] = 1; g_stPrevN[g] = 0;
            id_t card = initFrame(C("UIView"), RECT(cx, cy, cardW, cardH));
            /* 文件夹控件真玻璃 stale.folderglass:同其他控件UIGlassEffect regular
               白玻璃(用户2026-12-25定类似文件夹控件也要玻璃效果);旧纯白0.96实底
               是下层压暗mask时代防采样深灰,现单页浅色实底(0.97,0.98,1)采样
               不再深灰/露黑,玻璃边缘高光+折射可见。图标在卡上层不被玻璃盖,
               降低透明度时applyGlass回退不透明白底。 */
            applyGlass(card, cardRad, ceCard(), 0.10, 0, ceCard());
            vBool(card, "setUserInteractionEnabled:", 0);
            v1(g_stContent, "addSubview:", card);
            /* 卡内预览按App资源库样式 stale.applib:3大格(左上/右上/左下)
               +右下1小格内2x2迷你图标(第4-7个),同系统资源库文件夹;
               旧版2x2四等格不是资源库样式(用户2026-12-25定3大1小) */
            double igap = 8.0, isz = (cardW - 24.0 - igap) / 2.0; /* 图标填满少留白 stale.fill */
            double gx = cx + (cardW - isz * 2 - igap) / 2.0;
            double gy = cy + (cardH - isz * 2 - igap) / 2.0;
            double mgap = 4.0, msz = (isz - mgap) / 2.0;   /* 右下小格迷你图标 */
            int shownIc = 0;
            for (int i = 0; i < g_stN && shownIc < 7; i++) {
                StaleRow *r = &g_stRows[i];
                if (stGroupOf(r->cls) != g) continue;
                char ip[MAX_PATH]; int haveIp = stIconPath(r, ip, sizeof(ip));
                double ix, iy, csz;
                if (shownIc < 3) {   /* 3大格 */
                    csz = isz;
                    ix = gx + (shownIc % 2) * (isz + igap);
                    iy = gy + (shownIc / 2) * (isz + igap);
                } else {             /* 右下小格2x2迷你 */
                    int mi = shownIc - 3;
                    csz = msz;
                    ix = gx + isz + igap + (mi % 2) * (msz + mgap);
                    iy = gy + isz + igap + (mi / 2) * (msz + mgap);
                }
                id_t iv = initFrame(C("UIImageView"), RECT(ix, iy, csz, csz));
                id_t img = haveIp ? rowThumbCached(ip, 52.0) : NULL; if (!img && haveIp) img = rowThumbCached(ip, 56.0);   /* 只贴缓存 stale.preview,未命中异步回填不解码 */
                if (img) { v1(iv, "setImage:", img); v0(img, "release"); }
                else {   /* stale.noletter 有图标路径只占底色等回填不叠首字,无图才首字 */
                    v1(iv, "setBackgroundColor:", ceTint());
                    if (!haveIp) {
                        char lt[8]; stFirstLetter(r->name, r->bid, lt, sizeof(lt));
                        id_t ll = newLabel(iv, 0, csz / 2.0 - 14, csz, 28, lt,
                                           csz < isz ? 13 : 22, 0.34, ceMuted());
                        v1Long(ll, "setTextAlignment:", 1);
                        vBool(ll, "setUserInteractionEnabled:", 0);
                    }
                }
                v1Long(iv, "setContentMode:", 2);
                vBool(iv, "setClipsToBounds:", 1);
                dbRound(iv, csz * CE_ICON_RADIUS_RATIO);   /* 图标圆角同比例,小格不圆过头 */
                vBool(iv, "setUserInteractionEnabled:", 0);
                v1(g_stContent, "addSubview:", iv);
                if (shownIc < 7) {   /* 预览位存档供展开飞入 stale.applibanim */
                    g_stPrevFrame[g][shownIc][0] = ix + csz / 2.0;
                    g_stPrevFrame[g][shownIc][1] = iy + csz / 2.0;
                    g_stPrevFrame[g][shownIc][2] = csz;
                    g_stPrevRow[g][shownIc] = i;
                    g_stPrevN[g] = shownIc + 1;
                }
                if (!img && haveIp) stPreviewFillAsync(iv, ip);
                shownIc++;
            }
            if (shownIc == 0) {
                id_t el = newLabel(g_stContent, cx + 8, cy + cardH / 2.0 - 10,
                                   cardW - 16, 20, "暂无图标预览", 12, 0.08, ceMuted());
                v1Long(el, "setTextAlignment:", 1);
                vBool(el, "setUserInteractionEnabled:", 0);
            }
            /* 分类名+条数在卡下方(资源库口径),不在卡内 */
            char ct[80];
            snprintf(ct, sizeof(ct), "%s", groups[g].title);
            id_t tl = newLabel(g_stContent, cx + 2, cy + cardH + 4, cardW - 4, 18,
                               ct, 15, 0.34, ceInk());
            vBool(tl, "setAdjustsFontSizeToFitWidth:", 0);
            v1Long(tl, "setTextAlignment:", 1);   /* 卡下文字与卡居中对齐 stale.captap */
            vBool(tl, "setUserInteractionEnabled:", 0);
            char cn[64]; snprintf(cn, sizeof(cn), "%d 条 ›", gnOf[g]);
            id_t nl = newLabel(g_stContent, cx + 2, cy + cardH + 22, cardW - 4, 15,
                               cn, 11.5, 0.06, ceMuted());
            vBool(nl, "setAdjustsFontSizeToFitWidth:", 0);
            v1Long(nl, "setTextAlignment:", 1);
            vBool(nl, "setUserInteractionEnabled:", 0);
            id_t tap = initFrame(C("UIButton"),
                                 RECT(cx, cy, cardW, cardH + ST_CARD_LABEL_H));
            v1(tap, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            if (respondsTo(tap, "setConfiguration:")) v1(tap, "setConfiguration:", NULL);
            vBool(tap, "setOpaque:", 0);
            newTap(tap, "doMuse:", 2520 + g);
            v1(g_stContent, "addSubview:", tap);
            /* 两卡独立隔离 stale.iso:不挂popIn,点一卡另一卡静止 */
            slot++;
        }
        y += ((slot + 1) / 2) * (cardH + ST_CARD_LABEL_H + gap);
        if (zeroLine[0]) {
            id_t zl = newLabel(g_stContent, 6, y, cw - 12, 18, zeroLine,
                               11.5, 0.06, ceMuted());
            vBool(zl, "setAdjustsFontSizeToFitWidth:", 0);
            v1Long(zl, "setTextAlignment:", 1);   /* 0条小行居中排版统一 */
            y += 24.0;
        }
        if (stxAllSkip()) {   /* 全跳过明示:不是失效,不让用户误判全坏了 */
            id_t al = newLabel(g_stContent, 14, y, cw - 28, 36,
                               stxAllSkipText(), 12, 0.06, ceMuted());
            vBool(al, "setAdjustsFontSizeToFitWidth:", 0);
            v1Long(al, "setNumberOfLines:", 0);
            v1Long(al, "setTextAlignment:", 1);
            y += 42.0;
        }
    }
    if (g_stAnimDir) {
        /* 展开 stale.applibanim:旧卡覆盖层下层淡出,图标已飞入网格;
           收回:网格图标反向缩回卡内预览位,其余淡出,卡在下层显现 */
        if (g_stAnimDir == -1 && g_stFadeOverlay && heroN > 0 &&
            g_stHeroGroup >= 0 && g_stHeroGroup < 5 && g_stCardFrameOk[g_stHeroGroup]) {
            int hg = g_stHeroGroup;
            double vh = frameOf(g_stScroll).size.h;
            double newOff = g_stCardFrame[hg][1] - 8.0;
            double maxOff = (y + 4.0) - vh; if (maxOff < 0) maxOff = 0;
            if (newOff < 0) newOff = 0; if (newOff > maxOff) newOff = maxOff;
            { CGRect_t ovf = frameOf(g_stFadeOverlay); /* stale.animfix 收回改offset前补偿覆盖层,旧网格不跳 */
              vR(g_stFadeOverlay, "setFrame:", RECT(ovf.origin.x, newOff - heroOldOff, ovf.size.w, ovf.size.h)); }
            ceNoAnim(^{ vPoint(g_stScroll, "setContentOffset:", (CGPoint_t){0, newOff}); });
            for (int i = 0; i < heroN; i++) {
                int pi = -1;
                for (int k = 0; k < g_stPrevN[hg]; k++)
                    if (g_stPrevRow[hg][k] == heroRow[i]) { pi = k; break; }
                if (pi >= 0) {
                    double pcx = g_stPrevFrame[hg][pi][0], pcy = g_stPrevFrame[hg][pi][1];
                    double psz = g_stPrevFrame[hg][pi][2];
                    /* stale.animfix 返回镜像展开:只飞图标/首字,名徽章先淡出不压扁 */
                    stHeroFly(heroIv[i], 0, newOff - heroOldOff,
                              pcx - heroCx[i], pcy - heroCy[i],
                              1.0, psz / 60.0, 0.0);
                    if (!mBool0(heroLetter[i], "isHidden"))
                        stHeroFly(heroLetter[i], 0, newOff - heroOldOff,
                                  pcx - heroCx[i], pcy - heroCy[i],
                                  1.0, psz / 60.0, 0.0);
                    stHeroFade(heroName[i], 1.0, 0.0, ST_ANIM_FADE_OUT, 0.0);
                    stHeroFade(heroBadge[i], 1.0, 0.0, ST_ANIM_FADE_OUT, 0.0);
                    stHeroFade(heroIv[i], 1.0, 0.0, 0.22, ST_HERO_DUR - 0.22);
                    stHeroFade(heroLetter[i], 1.0, 0.0, 0.22, ST_HERO_DUR - 0.22);
                } else {
                    stHeroFade(heroBox[i], 1.0, 0.0, ST_ANIM_FADE_OUT, 0.0); /* stale.nooverlap stale.animfix */
                }
            }
            id_t osubs = m0(g_stFadeOverlay, "subviews");
            unsigned long on = osubs ? countOf(osubs) : 0;
            for (unsigned long i = 0; i < on; i++) {
                id_t sv = atIndex(osubs, i); int isHero = 0;
                for (int k = 0; k < heroN; k++) if (heroBox[k] == sv) { isHero = 1; break; }
                if (!isHero) stHeroFade(sv, 1.0, 0.0, ST_ANIM_FADE_OUT, 0.0); /* stale.nooverlap stale.animfix */
            }
            scheduleRemove(g_stFadeOverlay, ST_HERO_DUR + 0.02);
            g_stFadeOverlay = NULL;
        } else if (g_stFadeOverlay) {
            id_t layer = m0(g_stFadeOverlay, "layer");
            if (layer && respondsTo(layer, "addAnimation:forKey:")) {
                id_t fd = basicAnim("opacity", numd(1.0), numd(0.0),
                                    ST_ANIM_FADE_OUT, 0.0, 0, 0) /* stale.nooverlap stale.animfix 旧卡淡出统一档 */;
                id_t tf = ceEaseCurve(0); /* stale.animfix 退场曲线 */
                if (fd && tf) v1(fd, "setTimingFunction:", tf);
                keepAnim(fd);
                if (fd) m2(layer, "addAnimation:forKey:", fd, ns("stale.expand.fade"));
                vFloat(layer, "setOpacity:", 0.0f);   /* 定格0防回弹闪现 */
            }
            scheduleRemove(g_stFadeOverlay, ST_ANIM_FADE_OUT + 0.02); /* stale.nooverlap stale.animfix */
            g_stFadeOverlay = NULL;
        }
        g_stAnimDir = 0;
    }
    vR(g_stContent, "setFrame:", RECT(0, 0, cw, y + 4.0));
    vSize(g_stScroll, "setContentSize:", (CGSize_t){cw, y + 4.0});
    stFitPanel(y + 4.0);   /* 按内容收紧,展开网格内容高自然放大 stale.fit */
    crumbLog("失效扫描渲染耗时 stale.perf3 ms=%.0f anim=%d expand=%d n=%d expN=%d",
             (CACurrentMediaTime() - _stT0) * 1000.0, _stAnim0, eg, g_stN, g_stExpN);
}
static void stRender(void) {
    if (!g_stPanel) return;
    int ok, gone, ren, newid, unk, fixed, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fixed, &skip);
    if (g_stSubLabel) {
        char sub[256];
        if (g_stRunning)
            snprintf(sub, sizeof(sub), "正在扫描 ID 库…%s%s",
                     g_stResourceNote[0] ? " · " : "", g_stResourceNote);
        else if (g_stWhen > 0) {
            time_t t = (time_t)g_stWhen;
            struct tm *lt = localtime(&t);
            char ts[32] = "";
            if (lt) strftime(ts, sizeof(ts), "%m-%d %H:%M", lt);
            long long age = (long long)time(NULL) - g_stWhen;
            int libChanged = stResultStale();   /* stale.perf2:旧版每渲染loadDbEntries重装全库+指纹全表qsort,点展开先卡;走3秒缓存 */
            snprintf(sub, sizeof(sub), "上次扫描 %s · 共 %d 条%s%s%s%s", ts, g_stN,
                     age > 7 * 86400 ? " · 已过期建议重扫" : "",
                     libChanged ? " · ID库已变旧结果失效" : "", /* stale.old */
                     g_stPendingNote ? " · 上次更换可能中断请重扫" : "",
                     stTimeAnomaly() ? " · 系统时间异常" : "");
        } else
            snprintf(sub, sizeof(sub), "%s", stxModeHintText());   /* 增量/全量说明接主面板 */
        if (!g_stRunning && g_stWhen > 0 && stResultStale())
            snprintf(sub, sizeof(sub), "ID 库已变，上次结果已失效，请重新扫描");
        v1(g_stSubLabel, "setText:", ns(sub));
    }
    /* 入口去冗余 stale.nocap:删五胶囊,只留分类卡一套入口 */
    for (int i = 0; i < 5; i++) {
        if (g_stCapBg[i]) vBool(g_stCapBg[i], "setHidden:", 1);
        if (g_stCapLab[i]) vBool(g_stCapLab[i], "setHidden:", 1);
        if (g_stCapTap[i]) vBool(g_stCapTap[i], "setHidden:", 1);
    }
    if (0) /* 汇总胶囊已删 stale.nocap */
    {   /* 汇总一行五等分胶囊:固定区 y=58..84,不换行不压进度 */
        const char *names[5] = { "正常", "已更换", "失效", "查不到", "跳过" };
        int vals[5] = { ok, fixed + ren + newid, gone, unk, skip };
        double gap = 6.0;
        double wdt = (g_stCardW - 40.0 - gap * 4.0) / 5.0;
        for (int i = 0; i < 5; i++) {
            if (!g_stCapBg[i] || !g_stCapLab[i]) continue;
            char ct[64];
            snprintf(ct, sizeof(ct), "%s %d", names[i], vals[i]);
            double cx = 20.0 + (double)i * (wdt + gap), cy = 74.0; /* 胶囊下移疏排 stale.top */
            vR(g_stCapBg[i], "setFrame:", RECT(cx, cy, wdt, 26));
            vR(g_stCapLab[i], "setFrame:", RECT(cx, cy + 3, wdt, 20));
            if (g_stCapTap[i]) vR(g_stCapTap[i], "setFrame:", RECT(cx, cy, wdt, 26));
            v1(g_stCapLab[i], "setText:", ns(ct));
            int hot = (i == 2 && vals[i] > 0);
            v1(g_stCapLab[i], "setTextColor:", hot ? ceRed() : ceInk());
            cx += wdt + 6.0;
        }
    }
    if (g_stProgLabel) {
        char p[160];
        if (g_stRunning)
            if (g_stDone >= g_stTotal && !g_stCancel)
                snprintf(p, sizeof(p), "已查 %d / %d · 正在收尾…",
                         g_stDone, g_stTotal);   /* stale.eta 分阶段文案由 extras 覆盖 */
            else
                snprintf(p, sizeof(p), "已查 %d / %d%s", g_stDone, g_stTotal,
                         g_stCancel ? " · 正在取消…" : "");
        else snprintf(p, sizeof(p), "%s", g_stNonMsg);   /* 非商店状态常驻,render不冲掉 stale.nonreset */
        v1(g_stProgLabel, "setText:", ns(p));
        stxOnScanProgress();
    }
    if (g_stProgBar) {
        vBool(g_stProgBar, "setHidden:", !g_stRunning);
        if (g_stRunning && g_stProgFill) {
            double bw = frameOf(g_stProgBar).size.w;
            double frac = g_stTotal > 0
                ? (double)g_stDone / (double)g_stTotal : 0;
            if (frac > 1) frac = 1;
            CGRect_t pf = RECT(0, 0, bw * frac, frameOf(g_stProgBar).size.h);
            if (fabs(frameOf(g_stProgFill).size.w - pf.size.w) > 0.5)
                animFrameEase(g_stProgFill, pf, CE_TOOL_PAGE, 1); /* stale.animfix 进度补间不跳格,呈现位起滑 */
            else vR(g_stProgFill, "setFrame:", pf);
        }
    }
    if (g_stStartBtn) {
        mCN(g_stStartBtn, "setTitle:forState:",
            ns(g_stWhen > 0 || g_stN > 0 ? "增量扫描" : "开始扫描"), 0);
        vBool(g_stStartBtn, "setHidden:", g_stRunning);
    }
    if (g_stCancelBtn) vBool(g_stCancelBtn, "setHidden:", !g_stRunning);
    int showRestore = !g_stRunning && stHasBackup() && fixed > 0;
    if (g_stRestoreBtn) vBool(g_stRestoreBtn, "setHidden:", !showRestore);
    int ignN = stIgnoreCount();
    int showUndo = !g_stRunning && fixed > 0;
    int nonN = 0;
    for (int i = 0; i < g_stN; i++)
        if ((g_stRows[i].cls == ST_SKIP_NONSTORE && (g_stRows[i].candN == 0 || g_stRows[i].candN == -6)) ||
            (g_stRows[i].cls == ST_GONE && !stRegionKnown(g_stRows[i].origRegion))) nonN++; /* stale.noskip */
    int showNon = !g_stRunning && !showRestore && !showUndo && nonN > 0;
    if (g_stNonBtn) {
        vBool(g_stNonBtn, "setHidden:", !showNon);
        mCN(g_stNonBtn, "setTitle:forState:",
            ns(g_stNonBusy ? "修复中…" : "非商店修复"), 0);   /* 取消后复位 stale.nonreset */
    }
    int showIgnore = !g_stRunning && !showRestore && !showUndo && !showNon && (gone > 0 || ignN > 0);
    int staleOld = stResultStale();   /* stale.old 失效只显重扫 */
    if (staleOld) { showRestore = 0; showUndo = 0; showNon = 0; showIgnore = 0; }
    int showFull = !g_stRunning && g_stN > 0 &&
        (staleOld || (!showRestore && !showUndo && !showIgnore && !showNon));
    if (g_stRestoreBtn) vBool(g_stRestoreBtn, "setHidden:", !showRestore);
    if (g_stNonBtn) vBool(g_stNonBtn, "setHidden:", !showNon);
    if (g_stUndoBtn) vBool(g_stUndoBtn, "setHidden:", !showUndo);
    if (g_stFullBtn) vBool(g_stFullBtn, "setHidden:", !showFull);
    if (g_stExportBtn) vBool(g_stExportBtn, "setHidden:", g_stN == 0 || g_stRunning || staleOld); /* 扫描中只显取消,导出完成才显 */
    if (g_stIgnoreBtn) {
        vBool(g_stIgnoreBtn, "setHidden:", !showIgnore);
        mCN(g_stIgnoreBtn, "setTitle:forState:",
            ns(gone > 0 ? "忽略失效" : "恢复忽略"), 0);
    }
    /* stale.topbtn 操作按钮放顶部(功能行下方),底部不再留按钮区;
       还原不显时开始/取消占满整行,显时两钮平分 */
    if (g_stCardW > 0 && (g_stStartBtn || g_stCancelBtn)) {
        double bw = (showRestore || showIgnore || showUndo || showFull || showNon) ? (g_stCardW - 52.0) / 2.0
                                : g_stCardW - 40.0;
        double by = ST_TOP_Y + 112.0;
        if (g_stStartBtn)
            vR(g_stStartBtn, "setFrame:", RECT(20, by, bw, 44));
        if (g_stCancelBtn)
            vR(g_stCancelBtn, "setFrame:", RECT(20, by, bw, 44));
        if (g_stRestoreBtn)
            vR(g_stRestoreBtn, "setFrame:",
               RECT(32 + bw, by, (g_stCardW - 52.0) / 2.0, 44));
        if (g_stIgnoreBtn)
            vR(g_stIgnoreBtn, "setFrame:",
               RECT(32 + bw, by, (g_stCardW - 52.0) / 2.0, 44));
        if (g_stUndoBtn)
            vR(g_stUndoBtn, "setFrame:",
               RECT(32 + bw, by, (g_stCardW - 52.0) / 2.0, 44));
        if (g_stFullBtn)
            vR(g_stFullBtn, "setFrame:",
               RECT(32 + bw, by, (g_stCardW - 52.0) / 2.0, 44));
        if (g_stNonBtn)
            vR(g_stNonBtn, "setFrame:",
               RECT(32 + bw, by, (g_stCardW - 52.0) / 2.0, 44));
    }
    if (g_stPrevRunning >= 0 && g_stPrevRunning != g_stRunning) {
        ceCrossfade(g_stStartBtn); ceCrossfade(g_stCancelBtn); /* stale.animfix 开始/取消显隐交叉淡化不硬切 */
        ceCrossfade(g_stProgBar);
    }
    g_stPrevRunning = g_stRunning;
    if (g_stProgTickOnly) { g_stProgTickOnly = 0; return; } /* stale.animfix tick不全拆重建分类卡防闪 */
    stRenderRows();
}
/* 2.5 ID变更提醒(轻量):维护页读上次扫描时间/失效数,超7天提醒复查。
   不做后台定时扫描(耗电/流量),只在进维护页时提示。 */
static void stLastScanInfo(long long *when, int *gone, int *total) {
    stLoadResults();
    if (when) *when = g_stWhen;
    int g = 0;
    for (int i = 0; i < g_stN; i++) if (g_stRows[i].cls == ST_GONE) g++;
    if (gone) *gone = g;
    if (total) *total = g_stN;
}
static void stShowPanelAnchor(id_t anchor) {
    stLoadResults();
    stNetMonitorStart();
    if (g_stPanel) { stRender(); return; }   /* 连点只刷新不叠面板 */
    /* 失效扫描移植面板适配统一展开界面(2026-12-26 03:00用户定):
       同每日推荐/下载走ctlConnectedCard——x=12宽=W-24主体高ctlBodyH,
       底边停快捷栏上方留空隙,快捷栏打开人字尖衔接按钮顶部,面板打开
       无尖,空快捷栏底边=面板底边,不压暗,presentModal同动画。 */
    /* anchor可空:ctlConnectedCard非Muse页停dock上方 */
    if (!ctlConnectedCard(&g_stCtl, anchor, STALE_NAME, 2500, 2500, ctlBodyH()))
        return;
    id_t panel = g_stCtl.mask, card = g_stCtl.card;
    double W = g_stCtl.cardW, cardH = g_stCtl.bodyH;
    g_stCardW = W; g_stCardH = cardH;
    g_stPanel = panel;
    g_stCard = card;
    double topY = ST_TOP_Y;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, W - 96, 28, STALE_NAME, CE_TOOL_TITLE_FS, 0.36, ceInk());
    id_t close = btnGhost("❌", RECT(W - 50, topY, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭" STALE_NAME));
    newTap(close, "doMuse:", 2500);
    v1(card, "addSubview:", close);
    g_stSubLabel = newLabel(card, 20, topY + 30, W - 40, 30, "", 12.5, 0.06, ceMuted());
    vBool(g_stSubLabel, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_stSubLabel, "setNumberOfLines:", 2);
    for (int i = 0; i < 5; i++) {   /* 汇总胶囊已删入口,保留对象隐藏兼容 render */
        g_stCapBg[i] = initFrame(C("UIView"), RECT(22, topY + 64, 58, 22));
        vBool(g_stCapBg[i], "setHidden:", 1);
        v1(card, "addSubview:", g_stCapBg[i]);
        g_stCapLab[i] = newLabel(card, 22, topY + 64, 58, 18, "", 11.5, 0.20, ceInk());
        vBool(g_stCapLab[i], "setHidden:", 1);
        g_stCapTap[i] = initFrame(C("UIButton"), RECT(22, topY + 64, 58, 26));
        vBool(g_stCapTap[i], "setHidden:", 1);
        newTap(g_stCapTap[i], "doMuse:", 2520 + i);
        v1(card, "addSubview:", g_stCapTap[i]);
    }
    /* 功能行:更多/导出两个真玻璃按钮,差异化排版不挤标题 */
    g_stExportBtn = btnGhost("导出报告", RECT(142, topY + 64, 112, CE_BTN_H), CE_BTN_FS);
    dbRound(g_stExportBtn, CE_BTN_H / 2.0);
    newTap(g_stExportBtn, "doMuse:", 2506);
    v1(card, "addSubview:", g_stExportBtn);
    { id_t more = btnGhost("更多与设置", RECT(20, topY + 64, 112, CE_BTN_H), CE_BTN_FS);
      dbRound(more, CE_BTN_H / 2.0); newTap(more, "doMuse:", 2599);
      v1(card, "addSubview:", more); }
    g_stProgLabel = newLabel(card, 20, topY + 156, W - 40, 34, "", 12.5, 0.06, ceMuted());
    vBool(g_stProgLabel, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_stProgLabel, "setNumberOfLines:", 2); /* 进度两行:已查/剩余预计完整可见 */
    g_stProgBar = initFrame(C("UIView"), RECT(20, topY + 194, W - 40, 6));
    v1(g_stProgBar, "setBackgroundColor:", tinted(ceMuted(), 0.25));
    dbRound(g_stProgBar, 3.0);
    v1(card, "addSubview:", g_stProgBar);
    g_stProgFill = initFrame(C("UIView"), RECT(0, 0, 0, 6));
    v1(g_stProgFill, "setBackgroundColor:", ceAccent());
    dbRound(g_stProgFill, 3.0);
    v1(g_stProgBar, "addSubview:", g_stProgFill);
    double scrollY = ST_SCROLL_Y, btnY = topY + 112.0;   /* 按钮顶部,滚动铺满卡底 */
    id_t scroll = initFrame(C("UIScrollView"),
                            RECT(12, scrollY, W - 24, cardH - 12.0 - scrollY));
    vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
    if (g_actionTarget) v1(scroll, "setDelegate:", g_actionTarget);
    styleScrollIndicator(scroll, 6, 6, 2);
    v1(card, "addSubview:", scroll);
    g_stScroll = scroll;
    id_t content = initFrame(C("UIView"), RECT(0, 0, W - 24, 10));
    v1(scroll, "addSubview:", content);
    g_stContent = content;
    double bw = (W - 52.0) / 2.0;
    g_stStartBtn = btnPrimary("开始扫描", RECT(20, btnY, bw, 44), 16);
    dbRound(g_stStartBtn, 22.0);
    newTap(g_stStartBtn, "doMuse:", 2501);
    v1(card, "addSubview:", g_stStartBtn);
    g_stCancelBtn = btnGhost("取消扫描", RECT(20, btnY, bw, 44), 16);
    dbRound(g_stCancelBtn, 22.0);
    newTap(g_stCancelBtn, "doMuse:", 2502);
    v1(card, "addSubview:", g_stCancelBtn);
    g_stFullBtn = btnGhost("全量重扫", RECT(32 + bw, btnY, bw, 44), 16);
    dbRound(g_stFullBtn, 22.0);
    newTap(g_stFullBtn, "doMuse:", 2505);
    v1(card, "addSubview:", g_stFullBtn);
    g_stUndoBtn = btnGhost("撤销一条", RECT(32 + bw, btnY, bw, 44), 16);
    dbRound(g_stUndoBtn, 22.0);
    newTap(g_stUndoBtn, "doMuse:", 2507);
    v1(card, "addSubview:", g_stUndoBtn);
    g_stNonBtn = btnGhost("非商店修复", RECT(32 + bw, btnY, bw, 44), 16);
    dbRound(g_stNonBtn, 22.0);
    newTap(g_stNonBtn, "doMuse:", 2508);
    v1(card, "addSubview:", g_stNonBtn);
    g_stIgnoreBtn = btnGhost("忽略失效", RECT(32 + bw, btnY, bw, 44), 16);
    dbRound(g_stIgnoreBtn, 22.0);
    newTap(g_stIgnoreBtn, "doMuse:", 2504);
    v1(card, "addSubview:", g_stIgnoreBtn);
    g_stRestoreBtn = btnGhost("还原备份", RECT(32 + bw, btnY, bw, 44), 16);
    dbRound(g_stRestoreBtn, 22.0);
    newTap(g_stRestoreBtn, "doMuse:", 2503);
    v1(card, "addSubview:", g_stRestoreBtn);
    stRender();   /* 内容建完才展开,同其他工具presentModal动画 */
    presentModal(panel, card, anchor);
    crumbLog("失效扫描统一展开界面 面板移植 底边衔接动画同其他工具 quickAnchor=%d", g_stCtl.quickAnchor);
}
static void stShowPanel(void) { stShowPanelAnchor(NULL); }  /* 2.5:维护页入口,无锚点走dock上方定位 */
static int stDevCb(void *ctx, const IDSIdEntry *r, long long c, long long u) {
    (void)ctx; (void)c; (void)u;
    for (int i = 0; i < g_stN; i++)
        if (strEqNoCase(g_stRows[i].bid, r->bundle_id) &&
            !strcasecmp(g_stRows[i].region, r->region))
            snprintf(g_stRows[i].dev, sizeof(g_stRows[i].dev), "%s", r->developer);
    return 0;
}
static int g_stIncremental;   /* 增量:上次正常且7天内不重查 */
static void stStartScanMode(int incremental);
static void stStartScan(void) { stStartScanMode(1); }
static void stStartScanMode(int incremental) {
    if (g_stRunning) { dbNote(STALE_NAME "正在进行"); return; }
    if (!stxDebounce(2501 + incremental, 800)) return;
    loadDbEntries();
    if (g_dbN == 0) {
        showNotice("ID 库为空", "先在查ID页加入应用，再来" STALE_NAME "。", 2);
        return;
    }
    storeEnsureOpen();
    if (!storeReady()) {
        showNotice("仓储不可用", "ID 库仓储打不开，不能" STALE_NAME "。", 2);
        return;
    }
    if (!stStorageOk(STALE_NAME)) return;
    stResourceCap();          /* 低电量/发热降并发 */
    stNetMonitorStart();
    if (stTimeAnomaly())
        snprintf(g_stResourceNote, sizeof(g_stResourceNote),
                 "系统时间异常，过期判定可能不准，请校准时间");
    g_stScanLibVer = stLibFingerprint();   /* 扫描中改库拦截基线 */
    /* 增量模式:上次7天内正常条目不重查,只扫新增/变更/上次异常 */
    g_stIncremental = incremental;
    static char prevOkBid[4096][160]; static char prevOkReg[4096][8];
    static char prevOkName[4096][96];
    int prevOkN = 0;
    if (incremental && g_stWhen > 0 &&
        (long long)time(NULL) - g_stWhen < 7 * 86400) {
        for (int i = 0; i < g_stN && prevOkN < 4096; i++)
            if (g_stRows[i].cls == ST_OK) {
                snprintf(prevOkBid[prevOkN], 160, "%s", g_stRows[i].bid);
                snprintf(prevOkReg[prevOkN], 8, "%s", g_stRows[i].region);
                /* 上次结果名:newName 非空取它(改名后名),否则原名 */
                snprintf(prevOkName[prevOkN], 96, "%s",
                         g_stRows[i].newName[0] ? g_stRows[i].newName
                                                : g_stRows[i].name);
                prevOkN++;
            }
    }
    /* 快照当前库(生成中也可扫:与聊天生成互不干扰) */
    StaleRow *rows = (StaleRow *)calloc((size_t)g_dbN, sizeof(StaleRow));
    if (!rows) return;
    int n = 0;
    for (int i = 0; i < g_dbN; i++) {
        if (!g_dbBid[i][0]) continue;   /* 空 ID 不扫 */
        int dup = 0;   /* 同 ID 同区服去重,同 ID 多区服各扫各区不合并 */
        for (int k = 0; k < n; k++)
            if (strEqNoCase(rows[k].bid, g_dbBid[i]) &&
                !strcasecmp(rows[k].region, g_dbRegion[i])) { dup = 1; break; }
        if (dup) continue;
        StaleRow *r = &rows[n];
        snprintf(r->bid, sizeof(r->bid), "%s", g_dbBid[i]);
        snprintf(r->region, sizeof(r->region), "%s", g_dbRegion[i]);
        snprintf(r->name, sizeof(r->name), "%s", g_dbName[i]);
        snprintf(r->origRegion, sizeof(r->origRegion), "%s", r->region);
        /* 判定优先级:系统应用 > 格式异常 > 用户忽略 > 查商店 */
        if (stIsSystemBid(r->bid, r->region)) r->cls = ST_SKIP_SYS;
        else if (r->region[0] && !stRegionKnown(r->region)) {
            r->cls = ST_SKIP_NONSTORE; r->candN = -10;   /* 非五区明确跳过 */
            snprintf(r->note, sizeof(r->note),
                     "区服 %s 不在五区校验范围，已跳过，未改写标注", r->region);
        } else if (!bidValidLoose(r->bid)) { /* 统一无点号口径 stale.ext */
            r->cls = ST_SKIP_NONSTORE; r->candN = -9;
        } else if (stIgnoredHas(r->bid)) r->cls = ST_SKIP_IGNORED;
        else {
            r->cls = ST_UNKNOWN;
            for (int k = 0; k < prevOkN; k++)
                if (strEqNoCase(prevOkBid[k], r->bid) &&
                    !strcasecmp(prevOkReg[k], r->region) &&
                    /* 名称校验:库内名与上次结果名不一致(商店改名/
                       用户改名/重导入)不跳过,重查防增量漏检改名;
                       任一为空不凭空判同,同样重查 */
                    prevOkName[k][0] && r->name[0] &&
                    stNameSame(prevOkName[k], r->name)) {
                    r->cls = ST_OK; break;
                }
        }
        n++;
    }
    /* 按区服分批(每批 100);系统应用已标跳过,未标注走五区 probe 段 */
    StBatch *batches = NULL; int bn = 0, bcap = 0, batchAllocFail = 0;
    const char *regs[5] = { "cn", "us", "hk", "tw", "jp" };
    for (int ri = 0; ri < 5 && !batchAllocFail; ri++) {
        int *idx = (int *)malloc(sizeof(int) * (size_t)(n > 0 ? n : 1));
        if (!idx) { batchAllocFail = 1; break; }
        int m = 0;
        for (int i = 0; i < n; i++) {
            const char *rg = rows[i].region;
            int match = !strcasecmp(rg, regs[ri]) &&
                        rows[i].cls == ST_UNKNOWN;
            if (match) idx[m++] = i;
        }
        for (int base = 0; base < m; base += 100) {
            if (bn >= bcap) {
                int ncap = bcap ? bcap * 2 : 16;
                StBatch *nb = (StBatch *)realloc(batches,
                    sizeof(StBatch) * (size_t)ncap);
                if (!nb) { batchAllocFail = 1; break; }
                batches = nb; bcap = ncap;
            }
            StBatch *bt = &batches[bn];
            bt->failed = 0;   /* realloc 扩出的槽位未初始化,必须显式清零 */
            bt->n = m - base > 100 ? 100 : m - base;
            bt->idx = (int *)malloc(sizeof(int) * (size_t)bt->n);
            if (!bt->idx) { batchAllocFail = 1; break; }
            memcpy(bt->idx, idx + base, sizeof(int) * (size_t)bt->n);
            snprintf(bt->region, sizeof(bt->region), "%s", regs[ri]);
            bn++;
        }
        free(idx);
    }
    if (batchAllocFail) {   /* 分配失败报错中止,不静默丢批次 */
        for (int i = 0; i < bn; i++) free(batches[i].idx);
        free(batches); free(rows);
        appLog(STALE_NAME "扫描批次分配失败,已中止");
        showNotice(STALE_NAME "启动失败", "内存不足，扫描未开始，ID 库未改动。稍后再试。", 2);
        return;
    }
    int sysN = 0;
    for (int i = 0; i < n; i++)
        if (rows[i].cls != ST_UNKNOWN) sysN++;
    free(g_stRows);
    g_stRows = rows; g_stN = n;
    for (int i = 0; i < g_stBatchN; i++) free(g_stBatches[i].idx);
    free(g_stBatches);
    g_stBatches = batches; g_stBatchN = bn;
    g_stDone = sysN; g_stTotal = n;
    g_stBatchFail = 0; g_stBatchTotal = bn;
    g_stNextBatch = 0; g_stNextSearch = 0; g_stSearchN = 0;
    g_stNextProbe = 0; g_stProbeN = 0;
    g_stProbeDone = 0; g_stSearchDone = 0;   /* stale.eta */
    g_stPublicTotal = 0; g_stPublicDone = 0;
    g_stProbeStartAt = 0; g_stSearchStartAt = 0;
    g_stCancel = 0; g_stCoordDone = 0; g_stRunning = 1;
    ids_id_list(g_store, stDevCb, NULL);
    crumbLog(STALE_NAME "开始 total=%d batches=%d sys=%d incremental=%d",
             n, bn, sysN, g_stIncremental);
    stRender();
    stxOnScanWillStart(incremental);
    unsigned long th = 0;
    if (pthread_create(&th, NULL, stCoordinator, NULL) == 0)
        pthread_detach(th);
    else {
        g_stRunning = 0;
        showNotice(STALE_NAME "启动失败", "线程创建失败，稍后再试。", 0);
        stRender();
    }
}
static void stFinishMain(void) {
    if (!g_stRunning) { stRender(); return; }
    if (!g_stCoordDone) { g_stProgTickOnly = 1; stRender(); return; }   /* 进度 tick stale.animfix */
    g_stCoordDone = 0;
    g_stRunning = 0;
    if (g_stCancel) {
        crumbLog(STALE_NAME "已取消 done=%d/%d", g_stDone, g_stTotal);
        stxOnScanCancelled();
        dbNote(STALE_NAME "已取消，半程结果已保留");
        g_stLoaded = 0; g_stN = 0; g_stWhen = 0;
        stLoadResults();   /* 回到上次保存结果 */
        stRender();
        return;
    }
    if (g_stBatchTotal > 0 && g_stBatchFail >= g_stBatchTotal) {
        /* 全批网络失败:不覆盖上次结果,不自动更换 */
        showNotice(STALE_NAME "失败", "网络请求全部失败，ID 库未改动。", 0);
        stxOnScanFailed();
        g_stLoaded = 0; g_stN = 0; g_stWhen = 0;
        stLoadResults();
        stRender();
        return;
    }
    if (g_stScanLibVer && stLibFingerprint() != g_stScanLibVer) {
        /* 扫描中改库拦截:库已变,本轮结果不覆盖不自动更换,防拿旧快照毁新库 */
        showNotice(STALE_NAME "已拦截",
                   "扫描期间 ID 库被改动，本轮结果未覆盖、未自动更换。重新扫描再定案。", 2);
        g_stLoaded = 0; g_stN = 0; g_stWhen = 0;
        stLoadResults();
        stRender();
        return;
    }
    int fixed = stAutoFix();
    g_stWhen = (long long)time(NULL);
    if (fixed == 0) g_stResultLibVer = stLibFingerprint();
    stSaveResults();
    stxOnScanFinished();
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    crumbLog(STALE_NAME "完成 ok=%d fixed=%d gone=%d unk=%d skip=%d batchFail=%d/%d",
             ok, fx, gone, unk, skip, g_stBatchFail, g_stBatchTotal);
    if (fixed < 0)
        showNotice(STALE_NAME "完成", "备份失败，未自动更换，ID 库未改动。", 2);
    else if (fx > 0 || gone > 0) {
        char msg[200];
        snprintf(msg, sizeof(msg),
                 "已自动更换 %d 条，失效保留 %d 条（无唯一替代）。",
                 fx, gone);
        dbNote(msg);
    } else if (unk > 0)
        dbNote("完成：部分查不到（未判失效），其余正常，稍后重试");
    else dbNote(STALE_NAME "完成，全部正常");
    stRender();
    ceCrossfade(g_stContent); /* stale.animfix 完成落点交叉淡化,不瞬时换表 */
}
static void stSingleFinishMain(void);
static void onStaleScanTick(id_t self, SEL_T cmd, id_t obj) {
    g_stTickPending = 0;
    (void)self; (void)cmd; (void)obj;
    stSingleFinishMain();   /* 单条修复定案 stale.ops */
    stRepairFinishMain();   /* 包修复定案与扫描定案共用主线程 tick */
    stFinishMain();
}
/* 导入 IPA/Info.plist:只提取 Bundle ID+应用名+应用图标存入 ID 库并绑定,
   不保留安装包。选择器 asCopy 把 IPA 复制进沙盒,提取完/取消/关闭修复
   一律删副本与旧临时解压目录释放空间;沙盒外原文件绝不删。 */
static char g_stIpaCopyPath[MAX_PATH];   /* 选择器复制进沙盒的 IPA 副本 */
static int stIpaIsSandboxCopy(const char *path) {
    if (!path || !path[0] || !g_root[0]) return 0;
    size_t n = strlen(g_root);
    return strncmp(path, g_root, n) == 0 && path[n] == '/';
}
static void stIpaCleanupRepair(const char *reason) {
    id_t fm = filesDefaultManager();
    const char *copyState = "absent";
    if (g_stIpaCopyPath[0]) {
        if (!stIpaIsSandboxCopy(g_stIpaCopyPath)) copyState = "kept-outside";
        else if (access(g_stIpaCopyPath, 0) != 0) copyState = "absent";
        else copyState = (fm && removeEntry(fm, g_stIpaCopyPath)) ? "deleted" : "failed";
        g_stIpaCopyPath[0] = 0;
    }
    char tmp[MAX_PATH];
    snprintf(tmp, sizeof(tmp), "%s/ipa-repair-tmp", g_root);
    const char *tmpState = "absent";
    if (access(tmp, 0) == 0)
        tmpState = (fm && removeEntry(fm, tmp)) ? "deleted" : "failed";
    crumbLog("非商店修复清理:%s copy=%s tmp=%s stale.ipa",
             reason ? reason : "?", copyState, tmpState);   /* 不记路径 */
}
/* Info.plist(XML/二进制)解析取 ID+名+图标文件名表;失败返回0 */
static int stPlistIdNameIcon(const unsigned char *buf, size_t len,
                             char *bid, size_t bcap, char *name, size_t ncap,
                             char (*iconNames)[96], int *iconN) {
    *iconN = 0;
    if (bcap) bid[0] = 0;
    if (ncap) name[0] = 0;
    id_t cls = K("NSPropertyListSerialization");
    if (!cls || !buf || !len) return 0;
    id_t data = ((id_t (*)(id_t, SEL_T, const void *, unsigned long))objc_msgSend)(
        K("NSData"), S("dataWithBytes:length:"), buf, (unsigned long)len);
    if (!data) return 0;
    id_t dict = ((id_t (*)(id_t, SEL_T, id_t, long, void *, void *))objc_msgSend)(
        cls, S("propertyListWithData:options:format:error:"), data, 0, NULL, NULL);
    if (!dict || !isKindOf(dict, "NSDictionary")) return 0;
    /* 值先验 NSString 再用:伪造 plist 里塞 NSNumber/NSDictionary/NSArray
       不得当字符串读 */
    id_t bv = m1(dict, "objectForKey:", ns("CFBundleIdentifier"));
    const char *v = isKindOf(bv, "NSString") ? utf8(bv) : "";
    if (v && v[0]) snprintf(bid, bcap, "%s", v);
    id_t nv = m1(dict, "objectForKey:", ns("CFBundleDisplayName"));
    if (!isKindOf(nv, "NSString") || !utf8(nv)[0])
        nv = m1(dict, "objectForKey:", ns("CFBundleName"));
    v = isKindOf(nv, "NSString") ? utf8(nv) : "";
    if (v && v[0]) snprintf(name, ncap, "%s", v);
    id_t icons = m1(dict, "objectForKey:", ns("CFBundleIcons"));
    id_t primary = isKindOf(icons, "NSDictionary")
        ? m1(icons, "objectForKey:", ns("CFBundlePrimaryIcon")) : NULL;
    id_t files = isKindOf(primary, "NSDictionary")
        ? m1(primary, "objectForKey:", ns("CFBundleIconFiles")) : NULL;
    if (isKindOf(files, "NSArray"))
        for (unsigned long i = 0; i < countOf(files) && *iconN < 16; i++) {
            id_t el = atIndex(files, i);
            if (!isKindOf(el, "NSString")) continue;   /* 图标数组元素验类型 */
            const char *fn = utf8(el);
            if (fn && fn[0]) snprintf(iconNames[(*iconN)++], 96, "%s", fn);
        }
    return bid[0] ? 1 : 0;
}
/* zip 中央目录找条目并解到内存(不落盘):wantPlist=1 取 Payload 下 .app 的 Info.plist,
   否则取 .app 内最高清图标 PNG(iconNames 命中优先,其次 AppIcon 名,按解压大小选最大) */
/* zrd64 复用 24 模块定义,勿重复 */
/* zip 中央目录找条目并解到内存(不落盘):wantPlist=1 取 Payload 下 .app 的 Info.plist,
   否则取 .app 内最高清图标 PNG(iconNames 命中优先,其次 AppIcon 名,按解压大小选最大)。
   ZIP64:EOCD 字段饱和(0xFFFF/0xFFFFFFFF)时读 EOCD64 locator+record;
   中央目录条目 extra 0x0001 按序补 usize/csize/loff 饱和字段。 */
static unsigned char *stZipEntryToMem(const char *path, int wantPlist,
                                      char (*iconNames)[96], int iconN,
                                      size_t *outLen) {
    *outLen = 0;
    int fd = open(path, 0);
    if (fd < 0) return NULL;
    long fsz = lseek(fd, 0, SEEK_END);
    if (fsz < 22) { close(fd); return NULL; }
    long tailLen = fsz < 65557 ? fsz : 65557;
    unsigned char *tail = (unsigned char *)malloc((size_t)tailLen);
    if (!tail) { close(fd); return NULL; }
    long eocdOff = -1;
    if (lseek(fd, fsz - tailLen, SEEK_SET) >= 0 &&
        zipReadFull(fd, tail, (size_t)tailLen))
        for (long i = tailLen - 22; i >= 0; i--) {
            if (!(tail[i] == 0x50 && tail[i+1] == 0x4B &&
                  tail[i+2] == 0x05 && tail[i+3] == 0x06)) continue;
            if ((long)zrd16(tail + i + 20) != tailLen - i - 22) continue;
            eocdOff = fsz - tailLen + i;
            break;
        }
    if (eocdOff < 0) { free(tail); close(fd); return NULL; }
    unsigned char *eocd = tail + (eocdOff - (fsz - tailLen));
    unsigned long long cdSize = zrd32(eocd + 12), cdOff = zrd32(eocd + 16);
    unsigned totalEnt = zrd16(eocd + 10);
    int saturated = cdSize == 0xFFFFFFFFULL || cdOff == 0xFFFFFFFFULL ||
                    totalEnt == 0xFFFF;
    free(tail);
    if (saturated) {
        /* EOCD64 locator 紧贴 EOCD 前 20 字节 */
        unsigned char loc[20];
        if (eocdOff < 20 || lseek(fd, eocdOff - 20, SEEK_SET) < 0 ||
            !zipReadFull(fd, loc, 20) ||
            !(loc[0] == 0x50 && loc[1] == 0x4B && loc[2] == 0x06 && loc[3] == 0x07)) {
            close(fd); return NULL;
        }
        unsigned long long e64Off = zrd64(loc + 8);
        unsigned char e64[56];
        if (e64Off > (unsigned long long)fsz - 56 ||
            lseek(fd, (long)e64Off, SEEK_SET) < 0 ||
            !zipReadFull(fd, e64, 56) ||
            !(e64[0] == 0x50 && e64[1] == 0x4B && e64[2] == 0x06 && e64[3] == 0x06)) {
            close(fd); return NULL;
        }
        if (zrd32(e64 + 16) || zrd32(e64 + 20)) { close(fd); return NULL; } /* 多盘不支持 */
        cdSize = zrd64(e64 + 40);
        cdOff = zrd64(e64 + 48);
    }
    if (!cdSize || cdSize > (64ULL << 20) ||
        cdOff > (unsigned long long)fsz || cdSize > (unsigned long long)fsz - cdOff) {
        close(fd); return NULL;
    }
    unsigned char *cd = (unsigned char *)malloc((size_t)cdSize);
    if (!cd) { close(fd); return NULL; }
    if (lseek(fd, (long)cdOff, SEEK_SET) < 0 || !zipReadFull(fd, cd, (size_t)cdSize)) {
        free(cd); close(fd); return NULL;
    }
    unsigned long long bestLoff = 0, bestCsize = 0, bestUsize = 0;
    unsigned short bestMethod = 0;
    int bestScore = -1;
    for (unsigned long long p = 0; p + 46 <= cdSize; ) {
        if (!(cd[p] == 0x50 && cd[p+1] == 0x4B && cd[p+2] == 0x01 && cd[p+3] == 0x02)) break;
        unsigned method = zrd16(cd + p + 10);
        unsigned long long csize = zrd32(cd + p + 20), usize = zrd32(cd + p + 24);
        unsigned nlen = zrd16(cd + p + 28), elen = zrd16(cd + p + 30);
        unsigned clen = zrd16(cd + p + 32);
        unsigned long long loff = zrd32(cd + p + 42);
        if (p + 46 + nlen + elen + clen > cdSize) break;
        /* ZIP64 extra 0x0001:仅饱和字段按 usize,csize,loff,disk 顺序出现 */
        if (usize == 0xFFFFFFFFULL || csize == 0xFFFFFFFFULL ||
            loff == 0xFFFFFFFFULL) {
            const unsigned char *ex = cd + p + 46 + nlen;
            const unsigned char *exEnd = ex + elen;
            int got64 = 0;
            while (ex + 4 <= exEnd) {
                unsigned tag = zrd16(ex), sz = zrd16(ex + 2);
                if (ex + 4 + sz > exEnd) break;
                if (tag == 0x0001) {
                    const unsigned char *q = ex + 4, *qe = q + sz;
                    if (usize == 0xFFFFFFFFULL && q + 8 <= qe) { usize = zrd64(q); q += 8; got64 = 1; }
                    if (csize == 0xFFFFFFFFULL && q + 8 <= qe) { csize = zrd64(q); q += 8; got64 = 1; }
                    if (loff == 0xFFFFFFFFULL && q + 8 <= qe) { loff = zrd64(q); q += 8; got64 = 1; }
                    break;
                }
                ex += 4 + sz;
            }
            if (!got64) { p += 46 + nlen + elen + clen; continue; }
        }
        char nm[512];
        unsigned nl = nlen < sizeof(nm) - 1 ? nlen : sizeof(nm) - 1;
        memcpy(nm, cd + p + 46, nl); nm[nl] = 0;
        p += 46 + nlen + elen + clen;
        unsigned long long capUsize = wantPlist == 2 ? (64ULL << 20) : (8ULL << 20);
        if (usize == 0 || usize > capUsize || csize > capUsize) continue;
        if (method != 0 && method != 8) continue;
        int score = -1;
        if (wantPlist == 2) {          /* Assets.car 图标尽力提取 */
            if (strstr(nm, ".app/Assets.car")) score = 1000 - (int)strlen(nm);
        } else if (wantPlist == 3) {   /* 签名校验:CodeResources 存在性 */
            if (strstr(nm, "_CodeSignature/CodeResources")) score = 10;
        } else if (wantPlist == 4) {
            if (strstr(nm, "embedded.mobileprovision")) score = 10;
        } else if (wantPlist) {
            if (strstr(nm, ".app/Info.plist") &&
                strcmp(nm + strlen(nm) - 11, "/Info.plist") == 0 /* "/Info.plist"长11,旧-15恒不匹配 */)
                score = 1000 - (int)strlen(nm);   /* 最浅层 .app 优先 */
        } else if (strstr(nm, ".app/") && extIs(nm, "png")) {
            const char *base = strrchr(nm, '/');
            base = base ? base + 1 : nm;
            if (strstr(base, "LaunchImage")) continue;
            score = 0;
            for (int i = 0; i < iconN; i++)
                if (strstr(base, iconNames[i])) score = 100;
            if (strstr(base, "AppIcon")) score += 50;
            if (strstr(base, "@3x")) score += 10;
            else if (strstr(base, "@2x")) score += 5;
            score = score * 10000000 + (int)(usize / 1024);   /* 同档取最大图 */
        }
        if (score > bestScore) {
            bestScore = score; bestLoff = loff; bestCsize = csize;
            bestUsize = usize; bestMethod = (unsigned short)method;
        }
    }
    free(cd);
    if (bestScore < 0 || bestLoff > (unsigned long long)fsz - 30) {
        close(fd); return NULL;
    }
    unsigned char lh[30];
    if (lseek(fd, (long)bestLoff, SEEK_SET) < 0 || !zipReadFull(fd, lh, 30) ||
        !(lh[0] == 0x50 && lh[1] == 0x4B && lh[2] == 0x03 && lh[3] == 0x04)) {
        close(fd); return NULL;
    }
    unsigned long long dataOff = bestLoff + 30 + zrd16(lh + 26) + zrd16(lh + 28);
    if (dataOff > (unsigned long long)fsz ||
        bestCsize > (unsigned long long)fsz - dataOff) { close(fd); return NULL; }
    unsigned char *raw = (unsigned char *)malloc(bestCsize ? (size_t)bestCsize : 1);
    if (!raw) { close(fd); return NULL; }
    if (lseek(fd, (long)dataOff, SEEK_SET) < 0 ||
        !zipReadFull(fd, raw, (size_t)bestCsize)) {
        free(raw); close(fd); return NULL;
    }
    close(fd);
    if (bestMethod == 0) { *outLen = (size_t)bestCsize; return raw; }
    unsigned char *out = (unsigned char *)malloc(bestUsize ? (size_t)bestUsize : 1);
    size_t got = 0;
    if (!out || ceInflate(raw, (size_t)bestCsize, out, (size_t)bestUsize, &got) != 0) {
        free(raw); free(out); return NULL;
    }
    free(raw);
    *outLen = got;
    return out;
}
/* Assets.car 尽力提取:扫描内嵌 PNG/JPEG 取最大一张。
   现代 car 多为压缩 rendition(LZFSE/原始像素),扫不到返回 NULL 不假报 */
static unsigned char *stCarIconToMem(const unsigned char *car, size_t len,
                                     size_t *outLen) {
    *outLen = 0;
    if (!car || len < 64) return NULL;
    size_t bestOff = 0, bestLen = 0;
    /* 单趟扫描 O(n):PNG 按 chunk 链跳过整图(不再每候选向后找 IEND
       的 O(n^2));chunk 长度/类型校验顺带滤假头。JPEG 按 marker 段
       跳过,熵数据找 EOI 后整段跳过。 */
    for (size_t i = 0; i + 8 < len; ) {
        if (memcmp(car + i, "\x89PNG\r\n\x1a\n", 8) != 0) { i++; continue; }
        size_t q = i + 8; int ok = 0, first = 1;
        while (q + 12 <= len) {
            unsigned clen = ((unsigned)car[q] << 24) | ((unsigned)car[q + 1] << 16) |
                            ((unsigned)car[q + 2] << 8) | (unsigned)car[q + 3];
            if (clen > (64u << 20) || q + 12 + (size_t)clen > len) break;
            if (first && memcmp(car + q + 4, "IHDR", 4) != 0) break;
            first = 0;
            q += 12 + (size_t)clen;
            if (memcmp(car + q - (size_t)clen - 8, "IEND", 4) == 0) { ok = 1; break; }
        }
        if (ok) {
            size_t total = q - i;
            if (total > bestLen && total < (8u << 20)) {
                bestLen = total; bestOff = i;
            }
            i = q;              /* 整图跳过,图内假 PNG 头不重扫 */
        } else i++;
    }
    if (!bestLen) {   /* JPEG 兜底,同样单趟 */
        for (size_t i = 0; i + 3 < len; ) {
            if (!(car[i] == 0xFF && car[i+1] == 0xD8 && car[i+2] == 0xFF)) { i++; continue; }
            size_t q = i + 2; int ok = 0;
            while (q + 4 <= len) {
                if (car[q] != 0xFF) break;
                unsigned char mk = car[q + 1];
                if (mk == 0xD9) { q += 2; ok = 1; break; }
                if (mk == 0xDA) {   /* SOS 段跳过后熵数据:找 EOI,FF00 转义跳过 */
                    unsigned seg = ((unsigned)car[q + 2] << 8) | (unsigned)car[q + 3];
                    if (seg < 2 || q + 2 + seg > len) break;
                    q += 2 + seg;
                    while (q + 1 < len) {
                        if (car[q] == 0xFF && car[q + 1] == 0xD9) { q += 2; ok = 1; break; }
                        q += (car[q] == 0xFF && car[q + 1] == 0x00) ? 2 : 1;
                    }
                    break;
                }
                unsigned seg = ((unsigned)car[q + 2] << 8) | (unsigned)car[q + 3];
                if (seg < 2 || q + 2 + seg > len) break;
                q += 2 + seg;
            }
            if (ok && q > i) {
                size_t total = q - i;
                if (total > bestLen && total < (8u << 20)) {
                    bestLen = total; bestOff = i;
                }
                i = q;
            } else i++;
        }
    }
    if (!bestLen) return NULL;
    unsigned char *out = (unsigned char *)malloc(bestLen);
    if (!out) return NULL;
    memcpy(out, car + bestOff, bestLen);
    *outLen = bestLen;
    return out;
}
/* 伪造包签名校验提示:无 CodeResources=未签名/签名被剥,重签包也可能缺;
   只提示不拦截,提取 ID 仍以包内 Info.plist 为准 */
static int stIpaSigState(const char *path) {
    size_t l = 0;
    unsigned char *cr = stZipEntryToMem(path, 3, NULL, 0, &l);
    int hasCR = cr != NULL; free(cr);
    l = 0;
    unsigned char *mp = stZipEntryToMem(path, 4, NULL, 0, &l);
    int hasMP = mp != NULL; free(mp);
    return hasCR ? (hasMP ? 2 : 1) : 0;   /* 2签名+描述文件 1仅签名 0无签名 */
}
static void stIpaFinish(const char *bidIn, const char *nameIn,
                        unsigned char *icon, size_t iconLen, int sigState);
static void stNonStatus(const char *txt) {   /* 非商店修复进度:进度区明示+按钮变修复中 */
    snprintf(g_stNonMsg, sizeof(g_stNonMsg), "%s", txt ? txt : "");
    if (g_stProgLabel) v1(g_stProgLabel, "setText:", ns(txt));
    if (g_stProgBar) vBool(g_stProgBar, "setHidden:", 1);
    if (g_stNonBtn) mCN(g_stNonBtn, "setTitle:forState:",
                        ns(g_stNonBusy ? "修复中…" : "非商店修复"), 0);
    crumbLog("非商店修复进度:%s", txt);
}
static void stNonReset(const char *msg) {   /* 取消/失败复位 stale.nonreset:不永久卡修复中 */
    g_stNonBusy = 0;
    stNonStatus(msg);
    stRender();
}
/* IPA 批量导入:多选队列逐个提取,备份一次,汇总一次报 */
static id_t g_stIpaQueue[64]; static int g_stIpaQueueN, g_stIpaQueueIdx;
static int g_stIpaBatch, g_stIpaBatchOk, g_stIpaBatchFail, g_stIpaBatchNew;
static int g_stIpaBatchDropped, g_stIpaBatchSkipped;   /* 超64截断数/选错确认取消数,汇总明示不静默 */
static void stIpaPickedURL(id_t url);
static void stIpaBatchNext(void) {
    if (g_stIpaQueueIdx >= g_stIpaQueueN) {
        g_stIpaBatch = 0; g_stIpaQueueN = 0; g_stIpaQueueIdx = 0;
        char msg[448];
        snprintf(msg, sizeof(msg),
            "批量导入完成：成功 %d 个（新入库 %d 个），失败 %d 个%s%s。安装包副本已逐个删除，不保留。",
            g_stIpaBatchOk, g_stIpaBatchNew, g_stIpaBatchFail,
            g_stIpaBatchSkipped ? "，选错确认时取消跳过 " : "",
            g_stIpaBatchDropped ? "；另有超上限未导入的请分批再选" : "");
        if (g_stIpaBatchSkipped || g_stIpaBatchDropped) {
            size_t w = strlen(msg);
            snprintf(msg + w, sizeof(msg) - w, "（取消 %d 个，超 64 上限未导入 %d 个）",
                     g_stIpaBatchSkipped, g_stIpaBatchDropped);
        }
        g_stNonBusy = 0;
        stNonStatus(msg);
        showNotice("非商店修复完成", msg, g_stIpaBatchFail ? 2 : 1);
        stRender();
        return;
    }
    char msg[160];
    snprintf(msg, sizeof(msg), "批量导入 %d/%d：正在提取 ID、应用名与图标…",
             g_stIpaQueueIdx + 1, g_stIpaQueueN);
    stNonStatus(msg);
    id_t url = g_stIpaQueue[g_stIpaQueueIdx++];
    stIpaPickedURL(url);
    if (url && respondsTo(url, "release")) v0(url, "release");
}
static void stIpaPickedURLs(id_t urls) {
    if (!urls || !respondsTo(urls, "count") || countOf(urls) == 0) {
        stIpaPickedURL(NULL); return;
    }
    if (countOf(urls) == 1) { stIpaPickedURL(atIndex(urls, 0)); return; }
    if (!stStorageOk("批量导入")) { stNonReset("存储不足，批量导入已取消"); return; }
    if (!stBackupLib()) {
        stNonReset("覆盖前备份失败，批量导入未执行");
        showNotice("修复中止", "覆盖前备份失败，未改动 ID 库。", 2);
        return;
    }
    g_stIpaQueueN = 0; g_stIpaQueueIdx = 0;
    g_stIpaBatchOk = 0; g_stIpaBatchFail = 0; g_stIpaBatchNew = 0;
    g_stIpaBatchSkipped = 0;
    g_stIpaBatchDropped = countOf(urls) > 64 ? (int)countOf(urls) - 64 : 0;
    if (g_stIpaBatchDropped) {
        char dm[160];
        snprintf(dm, sizeof(dm), "一次最多 64 个，超出 %d 个未导入，完成后分批再选",
                 g_stIpaBatchDropped);
        dbNote(dm);   /* 明示不静默截断;汇总再报一次 */
        crumbLog(STALE_NAME "IPA批量超上限 dropped=%d", g_stIpaBatchDropped);
    }
    for (unsigned long i = 0; i < countOf(urls) && g_stIpaQueueN < 64; i++) {
        id_t u = atIndex(urls, i);
        if (u && respondsTo(u, "retain")) v0(u, "retain");
        g_stIpaQueue[g_stIpaQueueN++] = u;
    }
    g_stIpaBatch = 1; g_stNonBusy = 1;
    crumbLog(STALE_NAME "IPA批量导入 total=%d", g_stIpaQueueN);
    stIpaBatchNext();
}
static void stIpaPickedURL(id_t url) {
    if (!url) {
        for (int i = g_stIpaQueueIdx; i < g_stIpaQueueN; i++)
            if (g_stIpaQueue[i] && respondsTo(g_stIpaQueue[i], "release"))
                v0(g_stIpaQueue[i], "release");
        g_stIpaBatch = 0; g_stIpaQueueN = 0; g_stIpaQueueIdx = 0;
        stIpaCleanupRepair("cancel");
        stNonReset("未选择文件，修复已取消"); return;
    }
    g_stNonBusy = 1;
    stNonStatus("正在提取 ID、应用名与图标…");
    const char *up = utf8(m0(url, "path"));
    char *pathCopy = up ? strdup(up) : NULL;
    if (pathCopy) snprintf(g_stIpaCopyPath, sizeof(g_stIpaCopyPath), "%s", pathCopy);
    id_t urlKeep = url;
    if (respondsTo(urlKeep, "retain")) v0(urlKeep, "retain");
    /* 后台提取,主线程先画进度;完成回主线程报结果 */
    void (^worker)(void) = ^(void) {
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        char bid[160] = "", name[96] = "";
        char iconNames[16][96]; int iconN = 0;
        unsigned char *icon = NULL; size_t iconLen = 0;
        const char *path = pathCopy ? pathCopy : "";
        int sigState = 0;
        if (respondsTo(urlKeep, "startAccessingSecurityScopedResource"))
            v0(urlKeep, "startAccessingSecurityScopedResource");
        if (path[0]) {
            /* 先当 Info.plist 直读;不行当 IPA 只解 Info.plist 到内存 */
            unsigned char *buf = NULL; size_t blen = 0;
            int fd = open(path, 0);
            long fsz = fd >= 0 ? lseek(fd, 0, SEEK_END) : -1;
            if (fd >= 0 && fsz > 0 && fsz <= (8L << 20) &&
                lseek(fd, 0, SEEK_SET) >= 0) {
                buf = (unsigned char *)malloc((size_t)fsz);
                if (buf && zipReadFull(fd, buf, (size_t)fsz)) blen = (size_t)fsz;
                else { free(buf); buf = NULL; }
            }
            if (fd >= 0) close(fd);
            if (buf) {
                stPlistIdNameIcon(buf, blen, bid, sizeof(bid),
                                  name, sizeof(name), iconNames, &iconN);
                free(buf);
            }
            if (!bid[0]) {
                size_t plen = 0;
                unsigned char *plist = stZipEntryToMem(path, 1, NULL, 0, &plen);
                if (plist) {
                    stPlistIdNameIcon(plist, plen, bid, sizeof(bid),
                                      name, sizeof(name), iconNames, &iconN);
                    free(plist);
                }
            }
            if (bid[0])   /* 图标:包内最高清 PNG 解到内存,不落临时文件 */
                icon = stZipEntryToMem(path, 0, iconNames, iconN, &iconLen);
            if (icon && (iconLen < 8 || memcmp(icon, "\x89PNG", 4) != 0)) {
                free(icon); icon = NULL; iconLen = 0;
            }
            if (bid[0] && !icon) {   /* 无散图:Assets.car 尽力提取 */
                size_t carLen = 0;
                unsigned char *car = stZipEntryToMem(path, 2, NULL, 0, &carLen);
                if (car) {
                    icon = stCarIconToMem(car, carLen, &iconLen);
                    free(car);
                }
            }
        }
        /* 签名检查必须在 stopAccessing 之前:停了安全作用域后
           沙盒外原文件可能读不到,签名会被误报缺失 */
        sigState = path[0] ? stIpaSigState(path) : 0;
        if (respondsTo(urlKeep, "stopAccessingSecurityScopedResource"))
            v0(urlKeep, "stopAccessingSecurityScopedResource");
        stIpaCleanupRepair("extracted");   /* 提取完即删 IPA 副本释放空间 */
        char *bidCopy = strdup(bid), *nameCopy = strdup(name);
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq) {
            void (^fin)(void) = ^(void) {
                stIpaFinish(bidCopy ? bidCopy : "", nameCopy ? nameCopy : "",
                            icon, iconLen, sigState);
                free(bidCopy); free(nameCopy); free(pathCopy);
                if (respondsTo(urlKeep, "release")) v0(urlKeep, "release");
            };
            void *cp2 = _Block_copy(fin);
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(mq, S("addOperationWithBlock:"), cp2);
            _Block_release(cp2);
        } else {
            free(icon); free(bidCopy); free(nameCopy); free(pathCopy);
            if (respondsTo(urlKeep, "release")) v0(urlKeep, "release");
        }
        if (pool) v0(pool, "drain");
    };
    id_t bq = m0(m0(K("NSOperationQueue"), "alloc"), "init");
    if (bq) {
        void *cp = _Block_copy(worker);
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(bq, S("addOperationWithBlock:"), cp);
        _Block_release(cp);
    } else {
        stIpaCleanupRepair("launch-failed");
        stNonReset("修复启动失败，请重试");
        free(pathCopy);
        if (respondsTo(urlKeep, "release")) v0(urlKeep, "release");
    }
}
static void stIpaFinishApply(const char *bidIn, const char *nameIn,
                        unsigned char *icon, size_t iconLen, int sigState) {
    char bid[160]; snprintf(bid, sizeof(bid), "%s", bidIn ? bidIn : "");
    char name[96]; snprintf(name, sizeof(name), "%s", nameIn ? nameIn : "");
    if (!bid[0] || !stBidWellFormed(bid)) {
        free(icon);
        stIpaCleanupRepair("extract-failed");
        if (g_stIpaBatch) { g_stIpaBatchFail++; stIpaBatchNext(); return; }
        g_stNonBusy = 0;
        stNonStatus("提取失败：没提取到 Bundle ID");
        showNotice("提取失败", "没从文件里提取到 Bundle ID，换 IPA 或 Info.plist 再试。导入副本已删除，不保留安装包。", 0);
        stRender();
        return;
    }
    if (!g_stIpaBatch && !stBackupLib()) {
        free(icon);
        g_stNonBusy = 0;
        stIpaCleanupRepair("backup-failed");
        showNotice("修复中止", "覆盖前备份失败，未改动 ID 库。导入副本已删除。", 2);
        return;
    }
    const char *dispName = name[0] ? name : bid;
    int matched = 0, upsertBad = 0;
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        if (r->cls != ST_SKIP_NONSTORE && r->cls != ST_UNKNOWN) continue;
        if (!strEqNoCase(r->bid, bid)) continue;
        matched++;
        if (name[0]) snprintf(r->name, sizeof(r->name), "%s", name);
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = bid; e.region = r->origRegion;
        e.input_name = dispName; e.store_name = dispName; e.score = -1;
        e.source = "IPA提取修复";
        if (ids_id_upsert(g_store, &e) != 0) { upsertBad = 1; break; }
        if (strcmp(r->bid, bid)) {   /* 真实 ID 与库内不一致:修复覆盖 */
            removeDbEntryByBid(r->bid, r->origRegion);
            ids_binding_replace_bid(g_store, r->bid, bid);
            ids_selection_replace_bid(g_store, r->bid, bid, r->origRegion, r->origRegion);
            snprintf(r->newBid, sizeof(r->newBid), "%s", bid);
            stHistoryAdd(r->bid, bid, dispName, r->origRegion, "IPA提取修复");
        }
        r->cls = ST_FIXED;
        r->fixed = 3;
    }
    if (!matched && !upsertBad) {   /* 库内无此条目:提取 ID+名入库确认 */
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = bid; e.region = ""; e.input_name = dispName;
        e.store_name = dispName; e.score = -1; e.source = "IPA提取修复";
        if (ids_id_upsert(g_store, &e) != 0) upsertBad = 1;
    }
    if (upsertBad) {   /* 入库失败停止并报错,不删旧条目/不迁绑定/不报成功 */
        free(icon);
        stIpaCleanupRepair("upsert-failed");
        appLog(STALE_NAME "IPA导入入库失败 %s", ids_store_last_error(g_store));
        if (g_stIpaBatch) { g_stIpaBatchFail++; stIpaBatchNext(); return; }
        g_stNonBusy = 0;
        stNonStatus("导入失败：写入 ID 库失败，已停止");
        showNotice("导入失败", "提取到了 Bundle ID，但写入 ID 库失败，已停止，未报成功。稍后再试。", 0);
        stRender();
        return;
    }
    /* 图标与 ID 绑定:落 Documents/ipa-icons/<bid>.png 后走绑定表,
       列表显示与导出经 iconForBid/mapGet 直接可用 */
    int iconBound = 0;
    if (icon && iconLen > 100) {
        char dir[MAX_PATH], dst[MAX_PATH];
        snprintf(dir, sizeof(dir), "%s/Documents/ipa-icons", g_root);
        mkdir(dir, 0755);
        snprintf(dst, sizeof(dst), "%s/%s.png", dir, bid);
        int fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        int ok = 0;
        if (fd >= 0) {
            size_t off = 0; ok = 1;
            while (off < iconLen) {
                long w = write(fd, icon + off, iconLen - off);
                if (w < 0 && errno == 4) continue;
                if (w <= 0) { ok = 0; break; }
                off += (size_t)w;
            }
            if (close(fd) != 0) ok = 0;
        }
        if (ok && mapSet(bid, dst)) iconBound = 1;
        else unlink(dst);
    }
    free(icon);
    loadDbEntries(); mapLoad(); storeExportIdSnapshot(); stSaveResults();
    char msg[448];
    snprintf(msg, sizeof(msg), "已提取 %s（%s），%s；%s；%s。安装包副本已删除，不保留。",
             dispName, bid,
             matched ? "已修复覆盖对应条目" : "已存入 ID 库",
             iconBound ? "图标已与该 ID 绑定" : "未提取到可用图标，只存 ID 与应用名",
             sigState == 0 ? "未检出签名（未签名/重签/伪造包可能），ID 以包内为准"
             : sigState == 1 ? "签名存在" : "签名与描述文件存在");
    if (g_stIpaBatch) {
        g_stIpaBatchOk++;
        if (!matched) g_stIpaBatchNew++;
        crumbLog(STALE_NAME "批量单项 %s sig=%d", bid, sigState);
        stIpaBatchNext();
        return;
    }
    g_stNonBusy = 0;
    stNonStatus(msg);
    showNotice("非商店修复完成", msg, sigState == 0 ? 2 : 1);
    stRender();
}
/* 选错 IPA 二次确认对比:提取 ID 与待修复条目对不上/无签名时先对比再入库 */
static void stIpaFinish(const char *bidIn, const char *nameIn,
                        unsigned char *icon, size_t iconLen, int sigState) {
    if (!bidIn || !bidIn[0]) {
        stIpaFinishApply(bidIn, nameIn, icon, iconLen, sigState);
        return;
    }
    /* 批量不再绕过选错确认:对不上待修复/无签名逐个弹窗,取消跳过续队列 */
    int matched = 0, pending = 0; char pend[256] = "";
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        if (r->cls != ST_SKIP_NONSTORE && r->cls != ST_UNKNOWN) continue;
        pending++;
        if (!pend[0])
            snprintf(pend, sizeof(pend), "%s（%s）",
                     r->name[0] ? r->name : r->bid, r->bid);
        if (strEqNoCase(r->bid, bidIn)) matched = 1;
    }
    if (matched && sigState > 0) {
        stIpaFinishApply(bidIn, nameIn, icon, iconLen, sigState);
        return;
    }
    char body[720];
    snprintf(body, sizeof(body),
        "提取到：%s\n%s\n签名：%s\n\n待修复条目 %d 条，例如：%s\n\n%s",
        nameIn && nameIn[0] ? nameIn : bidIn, bidIn,
        sigState == 0 ? "未检出（未签名/重签/伪造包可能）" : "存在",
        pending, pend[0] ? pend : "无",
        matched ? "ID 对得上，但签名缺失，确认仍按此包修复？"
                : "提取 ID 与待修复条目对不上，可能选错 IPA。确认仍存入 ID 库？");
    char *bidCopy = strdup(bidIn), *nameCopy = strdup(nameIn ? nameIn : "");
    dbDialogShow("确认这个 IPA？", body, "确认存入", "取消", 1, ^(int pick) {
        if (!pick) {
            free(icon); free(bidCopy); free(nameCopy);
            if (g_stIpaBatch) {   /* 批量取消只跳过这一件,队列继续 */
                g_stIpaBatchSkipped++;
                stIpaBatchNext();
                return;
            }
            g_stNonBusy = 0;
            stNonStatus("已取消，未存入");
            stRender();
            return;
        }
        stIpaFinishApply(bidCopy, nameCopy, icon, iconLen, sigState);
        free(bidCopy); free(nameCopy);
    });
}

/* ---- 展开区逐应用操作 stale.ops:点图标进菜单,按类给操作,
   操作后计数/卡片同步刷新(stRender),有进度与结果反馈 ---- */
static void stRender(void);
static void stRowDetail(int idx) {
    if (idx < 0 || idx >= g_stN) return;
    StaleRow *r = &g_stRows[idx];
    const char *why = "在标注区服商店查到,正常在架。";
    switch (r->cls) {
        case ST_GONE: why = r->candN > 1
            ? "标注区服查不到,同名候选多个,未瞎换,保留原条目。"
            : "五区都查不到且无唯一精确同名替代,已下架或 ID 写错,保留原条目。"; break;
        case ST_UNKNOWN: why = "网络无响应查不到,不判失效。可能是非商店应用,可非商店修复或手动确认。"; break;
        case ST_FIXED: why = r->fixed == 2 ? "已自动更换为新 ID,可撤销这一条。"
            : r->fixed == 3 ? "已自动纠正 ID 大小写。" : "已自动更新为商店新名字,可撤销这一条。"; break;
        case ST_RENAMED: why = "商店已改名,待修复更新名字。"; break;
        case ST_NEWID: why = "找到唯一精确同名继任 ID,待修复更换。"; break;
        case ST_SKIP_SYS: why = "系统应用,商店无独立条目,跳过校验。"; break;
        case ST_SKIP_NONSTORE: why = r->candN == -9 ? "ID 格式异常,跳过校验防误判失效。"
            : r->candN == -8 ? "扩展·跳过:扩展类应用,商店无独立条目。"
            : r->candN == -10 ? "区服不在五区校验范围,明确跳过,未做五区探测、未改写标注。"
            : r->candN == -7 ? "公开佐证命中仅作提示,未自动确认,可手动确认。"
            : "非商店·跳过(自签/企业/第三方),商店查不到属正常;公开来源待确认时可手动确认。"; break;
        case ST_SKIP_IGNORED: why = "你已忽略这一条,后续扫描不再报。可撤销忽略恢复校验。"; break;
        default: break;
    }
    char body[1024];
    snprintf(body, sizeof(body), "%s\n%s · %s%s%s%s\n%s",
             r->name[0] ? r->name : r->bid, r->bid, stRegionName(r->region),
             r->newBid[0] ? "\n新 ID：" : "", r->newBid,
             r->minOs[0] ? " · 需 iOS " : "", why);
    /* minOs 拼在 why 前会错位,单独补一行更清楚 */
    if (r->minOs[0]) {
        size_t w = strlen(body);
        snprintf(body + w, sizeof(body) - w, "\n最低系统 iOS %s", r->minOs);
    }
    if (r->note[0]) {
        size_t w = strlen(body);
        snprintf(body + w, sizeof(body) - w, "\n%s", r->note);
    }
    if (r->candBid[0]) {   /* 未标注候选常归跳过类,详情也要露出候选 */
        size_t w = strlen(body);
        snprintf(body + w, sizeof(body) - w,
                 "\n候选：%s（%s · %s%s%s），点这一条可手动确认更换",
                 r->candName[0] ? r->candName : r->candBid, r->candBid,
                 stRegionName(r->candRegion),
                 r->candDev[0] ? " · " : "", r->candDev);
    }
    {   /* 聚合明细 stale.agg:同短名各区/各ID逐条列 */
        char sn[96]; stShortName(sn, sizeof(sn), r->name);
        int aggN = 0;
        for (int i = 0; i < g_stN; i++) {
            char si[96]; stShortName(si, sizeof(si), g_stRows[i].name);
            if (sn[0] && !strcasecmp(sn, si)) aggN++;
        }
        if (aggN > 1) {
            size_t w = strlen(body);
            w += (size_t)snprintf(body + w, sizeof(body) - w,
                                  "\n聚合 %d 条（同应用多区/多ID）：", aggN);
            for (int i = 0; i < g_stN && w < sizeof(body) - 120; i++) {
                char si[96]; stShortName(si, sizeof(si), g_stRows[i].name);
                if (!sn[0] || strcasecmp(sn, si)) continue;
                w += (size_t)snprintf(body + w, sizeof(body) - w, "\n· %s · %s",
                    g_stRows[i].bid, stRegionName(g_stRows[i].region));
            }
        }
    }
    showNotice("应用详情", body, 3);
}
static int stIgnoreSetOne(int idx, int add) {
    if (idx < 0 || idx >= g_stN || !storeReady()) return 0;
    const char *bid = g_stRows[idx].bid;
    long len = 0; char *old = storeKvGet("stale_scan", "ignore", &len);
    size_t cap = 1024 + (size_t)(len > 0 ? len : 0) + 200;
    char *buf = (char *)malloc(cap);
    if (!buf) { free(old); return 0; }
    size_t w = 0; int present = 0;
    if (old) {
        char *q = old;
        while (*q) {
            char *eol = strchr(q, '\n'); if (eol) *eol = 0;
            if (q[0] && strEqNoCase(q, bid)) present = 1;
            else if (q[0]) w += (size_t)snprintf(buf + w, cap - w, "%s\n", q);
            if (!eol) break; q = eol + 1;
        }
    }
    free(old);
    if (add && !present) w += (size_t)snprintf(buf + w, cap - w, "%s\n", bid);
    int ok = ids_kv_set(g_store, "stale_scan", "ignore", buf,
                        (unsigned long)w) == 0;
    free(buf);
    return ok;
}
static void stUndoOne(int idx) {
    if (idx < 0 || idx >= g_stN || g_stRows[idx].cls != ST_FIXED) return;
    StaleRow *r = &g_stRows[idx];
    if (r->fixed == 2 && r->newBid[0]) {
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = r->bid; e.region = r->origRegion;
        e.input_name = r->name; e.store_name = r->name; e.score = -1;
        ids_id_upsert(g_store, &e);
        removeDbEntryByBid(r->newBid, r->region);
        ids_binding_replace_bid(g_store, r->newBid, r->bid);
        ids_selection_replace_bid(g_store, r->newBid, r->bid, r->region, r->origRegion);
        mapLoad();
        r->cls = ST_GONE;
    } else {
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = r->bid; e.region = r->region;
        e.input_name = ""; e.store_name = r->name; e.score = -1;
        ids_id_upsert(g_store, &e);
        r->cls = ST_RENAMED;
    }
    r->fixed = 0;
    loadDbEntries(); storeExportIdSnapshot(); stSaveResults();
    showNotice("已撤销", "这一条已撤销自动更换,计数与分类已刷新。", 1);
    stRender();
}
static volatile int g_stSingleRunning, g_stSingleDone;
static int g_stSingleIdx = -1;
static StRepairRow g_stSingleRow;
static void *stSingleWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    stRepairOne(&g_stSingleRow);
    if (pool) v0(pool, "drain");
    g_stSingleDone = 1;
    stTickMain();
    return NULL;
}
static void stRepairSingle(int idx) {
    if (idx < 0 || idx >= g_stN || g_stRunning || g_strRunning ||
        g_stSingleRunning) { dbNote("正在进行，稍后再修复"); return; }
    memset(&g_stSingleRow, 0, sizeof(g_stSingleRow));
    snprintf(g_stSingleRow.bid, sizeof(g_stSingleRow.bid), "%s", g_stRows[idx].bid);
    snprintf(g_stSingleRow.region, sizeof(g_stSingleRow.region), "%s", g_stRows[idx].region);
    snprintf(g_stSingleRow.name, sizeof(g_stSingleRow.name), "%s", g_stRows[idx].name);
    g_stSingleIdx = idx; g_stSingleDone = 0; g_stSingleRunning = 1;
    char msg[200];
    snprintf(msg, sizeof(msg), "正在修复 %s（五区复查）…",
             g_stRows[idx].name[0] ? g_stRows[idx].name : g_stRows[idx].bid);
    stRepairPromptShow(msg);   /* 进度反馈:转圈胶囊 */
    unsigned long th = 0;
    if (pthread_create(&th, NULL, stSingleWorker, NULL) == 0) pthread_detach(th);
    else {
        g_stSingleRunning = 0; stRepairPromptHide();
        showNotice("修复启动失败", "线程创建失败，稍后再试。", 0);
    }
}
static void stSingleFinishMain(void) {
    if (!g_stSingleRunning || !g_stSingleDone) return;
    g_stSingleRunning = 0; g_stSingleDone = 0;
    stRepairPromptHide();
    int idx = g_stSingleIdx;
    if (idx < 0 || idx >= g_stN) return;
    StaleRow *r = &g_stRows[idx];
    StRepairRow *x = &g_stSingleRow;
    char body[520];
    if (x->state == STR_FOUND) {
        snprintf(r->region, sizeof(r->region), "%s", x->foundRegion);
        if (x->foundName[0]) snprintf(r->name, sizeof(r->name), "%s", x->foundName);
        r->cls = ST_OK; r->netFail = 0;
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = r->bid; e.region = r->region;
        e.input_name = r->name; e.store_name = r->name; e.score = -1;
        e.source = STALE_NAME "单条修复";
        if (ids_id_upsert(g_store, &e) != 0) {
            r->cls = ST_UNKNOWN; r->netFail = 1;
            showNotice("修复未执行", "写入 ID 库失败，未标正常，稍后再试。", 2);
            loadDbEntries(); stSaveResults(); stRender(); return;
        }
        snprintf(body, sizeof(body), "%s 在%s查到了,已标正常并标注区服。",
                 r->name, stRegionName(r->region));
        showNotice("修复完成", body, 1);
    } else if (x->state == STR_SKIP) {
        r->cls = ST_SKIP_NONSTORE; r->candN = -10;
        snprintf(r->note, sizeof(r->note),
                 "区服 %s 不在五区校验范围，已跳过，未改写标注", r->region);
        showNotice("已跳过", "该区服不在五区校验范围，未做五区探测、未改写标注。", 2);
    } else if (x->state == STR_NEWID && x->newBid[0] &&
               storeReady() && ids_id_exists(g_store, x->newBid, x->newRegion)) {
        /* 新 ID 已是独立条目:不自动合并,提示手动 */
        r->hint = 1;
        snprintf(r->candBid, sizeof(r->candBid), "%s", x->newBid);
        snprintf(r->candName, sizeof(r->candName), "%s", r->name);
        snprintf(r->candRegion, sizeof(r->candRegion), "%s", x->newRegion);
        snprintf(r->note, sizeof(r->note),
                 "候选新 ID 已是库内独立条目，未自动合并，手动确认");
        r->cls = ST_GONE;
        showNotice("未自动更换", "候选新 ID 已是库内独立条目，未自动合并。点这一条可手动确认。", 2);
    } else if (x->state == STR_NEWID && x->newBid[0]) {
        if (!stBackupLib()) {
            showNotice("修复未执行", "覆盖前备份失败，未改动 ID 库。", 2);
            stRender(); return;
        }
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = x->newBid; e.region = x->newRegion;
        e.input_name = r->name; e.store_name = r->name; e.score = -1;
        e.source = STALE_NAME "自动更换";
        if (ids_id_upsert(g_store, &e) != 0) {
            showNotice("修复未执行", "写入新 ID 失败，旧条目未删，ID 库未更换。", 2);
            stRender(); return;
        }
        removeDbEntryByBid(r->bid, r->region);
        ids_binding_replace_bid(g_store, r->bid, x->newBid);
        ids_selection_replace_bid(g_store, r->bid, x->newBid, r->region, x->newRegion);
        stHistoryAdd(r->bid, x->newBid, r->name, x->newRegion, "单条修复更换");
        mapLoad();
        snprintf(r->origRegion, sizeof(r->origRegion), "%s", r->region);
        snprintf(r->newBid, sizeof(r->newBid), "%s", x->newBid);
        snprintf(r->region, sizeof(r->region), "%s", x->newRegion);
        r->cls = ST_FIXED; r->fixed = 2;
        snprintf(body, sizeof(body), "已更换为新 ID %s（%s），覆盖前已备份，可在已更换里撤销。",
                 r->newBid, stRegionName(r->region));
        showNotice("修复完成", body, 1);
    } else if (x->state == STR_NET) {
        r->cls = ST_UNKNOWN; r->netFail = 1;
        showNotice("修复未定案", "五区网络都无响应，未判失效，稍后再修。", 2);
    } else {
        r->cls = ST_GONE;
        showNotice("仍失效", x->candN > 1
            ? "同名候选多个，未瞎换，保留原条目。可忽略这一条。"
            : "五区都查不到且无唯一替代，保留原条目。可忽略这一条。", 2);
    }
    loadDbEntries(); storeExportIdSnapshot(); stSaveResults();
    stRender();   /* 计数/卡片/网格同步刷新 */
}
/* 文件选择器呈现 stale.picker:从顶层已呈现VC(dbRootVC走presented链)
   present,不从rootVC硬present(已有presented时UIKit静默吞掉);
   呈现后验真,没弹重试一次,再失败明示原因,不装死。 */
static id_t g_stPicker;
static int g_stPickerRetry;
static void stNonImportPresent(void) {
    if (!g_stPicker) return;
    id_t host = dbRootVC();
    if (!host) {
        g_stNonBusy = 0;
        stIpaCleanupRepair("picker-no-host");
        showNotice("非商店修复失败", "没有活动窗口，文件选择器弹不出来，稍后再试。", 0);
        v0(g_stPicker, "release"); g_stPicker = NULL;
        stRender(); return;
    }
    if (respondsTo(g_stPicker, "popoverPresentationController")) {
        id_t pop = m0(g_stPicker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:"))
            v1(pop, "setSourceView:", m0(host, "view"));
    }
    crumbLog("非商店文件选择器present host=%s retry=%d stale.picker",
             host ? "topVC" : "none", g_stPickerRetry);
    vPresent(host, "presentViewController:animated:completion:", g_stPicker, 1);
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doStPickerCheck:"), NULL, 0.65);
}
static void onStPickerCheck(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (!g_stPicker) return;
    id_t presenting = respondsTo(g_stPicker, "presentingViewController")
        ? m0(g_stPicker, "presentingViewController") : NULL;
    if (presenting) {   /* 已弹:释放我方retain,系统持有 */
        crumbLog("非商店文件选择器已弹出 stale.picker");
        v0(g_stPicker, "release"); g_stPicker = NULL;
        return;
    }
    if (g_stPickerRetry < 1) {   /* 弹窗退场动画未完被吞:延后重试一次 */
        g_stPickerRetry++;
        crumbLog("非商店文件选择器未弹出,重试 stale.picker");
        if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doStPickerRetry:"), NULL, 0.4);
        return;
    }
    v0(g_stPicker, "release"); g_stPicker = NULL;
    g_stNonBusy = 0;
    stIpaCleanupRepair("picker-not-shown");
    stNonStatus("文件选择器没弹出来，修复未执行");
    showNotice("非商店修复失败",
               "文件选择器没弹出来（呈现被系统拒绝）。关掉其他弹窗后再点一次。", 0);
    stRender();
}
static void onStPickerRetry(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    stNonImportPresent();
}
/* IPA 多选 delegate(本模块自有类):系统回调把全部 URL 交批量队列,
   不走单选回调只取第一个 */
static void onStIpaPickedURLs(id_t self, SEL_T cmd, id_t ctrl, id_t urls) {
    (void)self; (void)cmd; (void)ctrl;
    g_pickMode = 0;
    stIpaPickedURLs(urls);
}
static void onStIpaPickCancel(id_t self, SEL_T cmd, id_t ctrl) {
    (void)self; (void)cmd; (void)ctrl;
    g_pickMode = 0;
    stIpaPickedURL(NULL);   /* 取消复位 stale.nonreset */
}
static id_t stIpaPickerDelegate(void) {
    static id_t delegate;
    if (delegate) return delegate;
    void *cls = objc_allocateClassPair(C("NSObject"), "CEStaleIpaPickerDelegate", 0);
    if (!cls) return g_actionTarget;
    class_addMethod(cls, S("documentPicker:didPickDocumentsAtURLs:"),
                    (void *)onStIpaPickedURLs, "v40@0:8@16@24");
    class_addMethod(cls, S("documentPickerWasCancelled:"),
                    (void *)onStIpaPickCancel, "v32@0:8@16");
    objc_registerClassPair(cls);
    delegate = m0(m0((id_t)cls, "alloc"), "init");
    if (delegate) v0(delegate, "retain");
    return delegate ? delegate : g_actionTarget;
}
static void stNonImportLaunch(void) {
    g_stNonBusy = 1;
    stNonStatus("等待选择 IPA / Info.plist（可多选批量导入，只提取 ID、名、图标，不保留安装包）…");
    g_pickMode = 9;
    static const char *const kIpaTypes[] = {
        "public.data", "public.item", "com.apple.itunes.ipa" };
    id_t picker = ceDocPicker(kIpaTypes, 3);
    if (!picker) {
        stIpaCleanupRepair("picker-create-failed");
        g_stNonBusy = 0;
        stNonStatus("打不开文件选择器，修复未执行");
        showNotice("非商店修复失败", "文件选择器创建失败（系统文档组件不可用）。", 0);
        stRender(); return;
    }
    v1(picker, "setDelegate:", stIpaPickerDelegate());
    vBool(picker, "setAllowsMultipleSelection:", 1);   /* IPA 批量导入可多选 */
    if (g_stPicker) v0(g_stPicker, "release");
    g_stPicker = picker; v0(g_stPicker, "retain");
    g_stPickerRetry = 0;
    /* 菜单/弹窗退场动画期间present会被吞:延0.35s等退场完再弹 */
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doStPickerRetry:"), NULL, 0.35);
    else stNonImportPresent();
}

/* 手动确认候选更换:开发商转移/近似/改名+换ID/纠区统一入口,
   二次确认对比后同事务更换+历史+结果,不自动瞎换 */
static void stApplyCandidate(int idx) {
    if (idx < 0 || idx >= g_stN || g_stRunning) return;
    StaleRow *r = &g_stRows[idx];
    if (!r->candBid[0]) return;
    char body[720];
    snprintf(body, sizeof(body),
        "原条目：%s\n%s · %s%s%s\n\n候选：%s\n%s · %s%s%s\n\n%s\n确认后覆盖 ID 库（已备份可还原），绑定与保存清单同步迁移。",
        r->name[0] ? r->name : r->bid, r->bid, stRegionName(r->region),
        r->dev[0] ? " · " : "", r->dev,
        r->candName[0] ? r->candName : r->candBid, r->candBid,
        stRegionName(r->candRegion), r->candDev[0] ? " · " : "", r->candDev,
        r->note[0] ? r->note : "手动确认更换");
    dbDialogShow("确认更换？", body, "确认更换", "取消", 1, ^(int pick) {
        if (!pick || idx >= g_stN) return;
        StaleRow *row = &g_stRows[idx];
        if (!stStorageOk("手动更换")) return;
        if (!stBackupLib()) {
            showNotice("更换未执行", "覆盖前备份失败，未改动 ID 库。", 2);
            return;
        }
        int sameBid = strEqNoCase(row->candBid, row->bid);
        const char *mp = mapGet(row->bid);
        char bindPath[MAX_PATH] = "";
        if (mp) snprintf(bindPath, sizeof(bindPath), "%s", mp);
        stJournalBegin();
        if (ids_store_begin(g_store) != 0) { stJournalEnd(); return; }
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = row->candBid;
        e.region = row->candRegion[0] ? row->candRegion : row->region;
        e.input_name = row->candName[0] ? row->candName : row->name;
        e.store_name = e.input_name; e.developer = row->candDev;
        e.version = ""; e.score = -1; e.source = STALE_NAME "手动确认更换";
        int bad = ids_id_upsert(g_store, &e) != 0;
        if (!bad && ids_id_delete(g_store, row->bid, row->origRegion) < 0) bad = 1;
        if (!bad && !sameBid && bindPath[0] && fileOk(bindPath))
            ids_binding_replace_bid(g_store, row->bid, row->candBid);
        if (!bad)
            ids_selection_replace_bid(g_store, row->bid, row->candBid,
                                      row->origRegion, e.region);
        if (!bad)
            stHistoryAdd(row->bid, row->candBid, row->name, e.region,
                         sameBid ? "手动纠正区服" : "手动确认更换");
        char oldBid[160], oldReg[8];
        snprintf(oldBid, sizeof(oldBid), "%s", row->bid);
        snprintf(oldReg, sizeof(oldReg), "%s", row->origRegion);
        if (!bad) {
            if (sameBid) {
                snprintf(row->region, sizeof(row->region), "%s", e.region);
                row->cls = ST_OK;
            } else {
                snprintf(row->newBid, sizeof(row->newBid), "%s", row->candBid);
                snprintf(row->region, sizeof(row->region), "%s", e.region);
                row->cls = ST_FIXED; row->fixed = 2;
            }
            row->hint = 0; row->candBid[0] = 0; row->note[0] = 0;
            g_stResultLibVer = stLibFingerprint();
            stSaveResults();   /* 结果与更换同事务 */
        }
        if (bad || ids_store_commit(g_store) != 0) {
            ids_store_rollback(g_store); stJournalEnd();
            showNotice("更换失败", "写入失败已回滚，ID 库未改动。", 0);
            stRender(); return;
        }
        stJournalEnd();
        if (!sameBid) dbSelRemove(oldBid, oldReg);
        loadDbEntries(); mapLoad(); storeExportIdSnapshot();
        showNotice("已更换", "候选已手动确认更换，计数与分类已刷新，可撤销。", 1);
        stRender();
    });
}
static void stRowMenu(int idx) {
    if (idx < 0 || idx >= g_stN || g_stRunning) return;
    StaleRow *r = &g_stRows[idx];
    const char *items[6]; int n = 0;
    /* 未标注区服候选不可达修复:继任搜索找到近似/转移候选但条目归
       跳过·非商店(cand==0)或查不到时,旧菜单无手动确认入口候选白找。
       跳过/查不到类有候选一律首项给手动确认更换。 */
    int candFirst = r->candBid[0] &&
        (r->cls == ST_UNKNOWN || r->cls == ST_SKIP_SYS ||
         r->cls == ST_SKIP_NONSTORE || r->cls == ST_SKIP_IGNORED);
    if (candFirst) items[n++] = "手动确认候选更换";
    switch (r->cls) {
        case ST_GONE:
            if (r->candBid[0]) items[n++] = "手动确认候选更换";
            items[n++] = "修复（五区复查 / 找替代）";
            items[n++] = "忽略这一条";
            items[n++] = "查看原因"; break;
        case ST_UNKNOWN:
            items[n++] = "非商店修复（导入 IPA 提取 ID）";
            items[n++] = "手动确认无误";
            items[n++] = "查看原因"; break;
        case ST_FIXED:
            items[n++] = "撤销这一条更换";
            items[n++] = "查看"; break;
        case ST_RENAMED: case ST_NEWID:
            items[n++] = "修复这一条";
            items[n++] = "查看原因"; break;
        case ST_SKIP_IGNORED:
            items[n++] = "撤销忽略";
            items[n++] = "查看原因"; break;
        case ST_SKIP_SYS: case ST_SKIP_NONSTORE:
            items[n++] = "查看原因";
            if (r->cls == ST_SKIP_NONSTORE) {
                items[n++] = stKvFlag("public_query", 0)
                    ? "公开查询：开（点关）" : "公开查询：关（点开）";
                items[n++] = stKvFlag("cellular_icon", 1)
                    ? "4G下载图标：开（点关）" : "4G下载图标：关（点开）";
                items[n++] = "清理修复缓存";
            }
            break;
        default:
            items[n++] = "查看"; break;
    }
    char title[160];
    snprintf(title, sizeof(title), "%s", r->name[0] ? r->name : r->bid);
    dbMenuShow(title, items, n, ^(int pick) {
        if (pick < 0 || idx >= g_stN) return;
        int cls = g_stRows[idx].cls;
        if (candFirst) {
            if (pick == 0) { stApplyCandidate(idx); return; }
            pick--;   /* 后续分支按无候选首项的原序号走 */
        }
        if (cls == ST_GONE) {
            int off = g_stRows[idx].candBid[0] ? 1 : 0;
            if (off && pick == 0) stApplyCandidate(idx);
            else if (pick == off) stRepairSingle(idx);
            else if (pick == off + 1) {
                if (stIgnoreSetOne(idx, 1)) {
                    g_stRows[idx].cls = ST_SKIP_IGNORED; stSaveResults();
                    showNotice("已忽略", "这一条后续扫描不再报，可在跳过里撤销忽略。", 1);
                } else showNotice("忽略失败", "名单写入失败，未改动。", 0);
                stRender();
            } else stRowDetail(idx);
        } else if (cls == ST_UNKNOWN) {
            if (pick == 0) stNonImportLaunch();
            else if (pick == 1) {
                if (stIgnoreSetOne(idx, 1)) {
                    g_stRows[idx].cls = ST_SKIP_IGNORED; stSaveResults();
                    showNotice("已手动确认", "这一条已加入白名单，后续扫描跳过。", 1);
                } else showNotice("确认失败", "名单写入失败，未改动。", 0);
                stRender();
            } else stRowDetail(idx);
        } else if (cls == ST_FIXED) {
            if (pick == 0) stUndoOne(idx); else stRowDetail(idx);
        } else if (cls == ST_RENAMED || cls == ST_NEWID) {
            if (pick == 0) stRepairSingle(idx); else stRowDetail(idx);
        } else if (cls == ST_SKIP_NONSTORE && pick >= 1) {
            if (pick == 1) {
                int v = !stKvFlag("public_query", 0);
                stKvFlagSet("public_query", v);
                showNotice("公开查询", v ? "已开：非商店 ID 会用公开接口佐证（只发 Bundle ID）"
                                         : "已关：不再发公开查询", 1);
            } else if (pick == 2) {
                int v = !stKvFlag("cellular_icon", 1);
                stKvFlagSet("cellular_icon", v);
                showNotice("4G下载图标", v ? "已开：蜂窝网络也下载图标"
                                           : "已关：蜂窝网络不下载图标，Wi-Fi 正常", 1);
            } else {
                { int rm = stCleanupCaches();
                  showNotice(rm > 0 ? "已清理" : "无需清理",
                             rm > 0 ? "修复副本与缩略图缓存已清理。"
                                    : "缓存本来就是空的，没有可清理的。", 1); }
            }
            stRender();
        } else if (cls == ST_SKIP_IGNORED) {
            if (pick == 0) {
                if (stIgnoreSetOne(idx, 0)) {
                    g_stRows[idx].cls = ST_GONE; stSaveResults();
                    showNotice("已撤销忽略", "这一条恢复校验，归回失效类。", 1);
                } else showNotice("撤销失败", "名单写入失败，未改动。", 0);
                stRender();
            } else stRowDetail(idx);
        } else stRowDetail(idx);
    });
}
static void stHandleTag(long tag) {
    if (g_stRunning && ((tag >= 2520 && tag <= 2524) || tag == 2529 ||
                        (tag >= ST_ROW_TAG0 && tag < ST_ROW_TAG0 + g_stN))) {
        dbNote(STALE_NAME "正在进行，扫完再看分类");   /* 扫描中胶囊/卡/行守卫 stale.guard */
        return;
    }
    if ((tag >= 2520 && tag <= 2524) || tag == 2529) {
        if (CACurrentMediaTime() < g_stAnimUntil) return; /* stale.animfix 动画期防连点 */
    }
    if (tag >= 2520 && tag <= 2524) {   /* 分类卡/顶部胶囊点开直达展开 stale.captap */
        { int ok, gone, ren, newid, unk, fixed, skip;
          stCounts(&ok, &gone, &ren, &newid, &unk, &fixed, &skip);
          int vals[5] = { ok, fixed + ren + newid, gone, unk, skip };
          const char *names[5] = { "正常", "已更换", "失效", "查不到", "跳过" };
          if (vals[tag - 2520] == 0) {
              char m[80]; snprintf(m, sizeof(m), "「%s」分类暂无条目", names[tag - 2520]);
              showNotice(m, "该分类 0 条，扫描后有条目可点开查看。", 2);
              return;
          } }
        g_stExpandGroup = (int)tag - 2520;
        g_stAnimDir = 1; g_stAnimUntil = CACurrentMediaTime() + ST_HERO_DUR;   /* 卡片缩放展开 stale.anim stale.animfix */
        stRender(); return;
    }
    if (tag == 2529) {   /* 返回分类卡,反向衔接 */
    if (g_actionTarget && respondsTo(K("NSObject"), "cancelPreviousPerformRequestsWithTarget:selector:object:"))
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(K("NSObject"),
            S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doStGridFill:"), NULL); /* stale.animfix 连点返回取消回填防中途闪换 */

        g_stExpandGroup = -1;
        g_stAnimDir = -1; g_stAnimUntil = CACurrentMediaTime() + ST_HERO_DUR;
        stRender(); return;
    }
    if (tag >= ST_ROW_TAG0 && tag < ST_ROW_TAG0 + g_stN) {   /* 点单个应用进操作 */
        stRowMenu((int)(tag - ST_ROW_TAG0));
        return;
    }
    if (tag == 2500) { stClosePanel(); return; }
    if (tag == 2501) { stStartScan(); return; }
    if (tag == 2502) {
        if (g_stRunning && !g_stCancel) {
            g_stCancel = 1;
            crumbLog(STALE_NAME "用户取消");
            stRender();
        }
        return;
    }
    if (tag == 2504) {
        if (g_stRunning) return;
        int ok, gone, ren, newid, unk, fixed, skip;
        stCounts(&ok, &gone, &ren, &newid, &unk, &fixed, &skip);
        /* 批量忽略失效加确认:整批失效不再报,误点代价大;恢复忽略同理 */
        if (gone > 0) {
            char body[224];
            snprintf(body, sizeof(body),
                "把 %d 条失效全部加入忽略名单？后续扫描不再报这些失效，"
                "可在跳过分类或更多与设置名单里撤销。", gone);
            dbDialogShow("批量忽略失效？", body, "全部忽略", "取消", 1, ^(int pick) {
                if (!pick || g_stRunning) return;
                int added = stIgnoreGone();
                char msg[96];
                snprintf(msg, sizeof(msg), "已忽略 %d 条失效，下次扫描不再报", added);
                dbNote(msg);
                stRender();
            });
        } else if (stIgnoreCount() > 0) {
            char body[224];
            snprintf(body, sizeof(body),
                "恢复全部 %d 条忽略？下次扫描将重新校验，失效的会重新报出。",
                stIgnoreCount());
            dbDialogShow("恢复忽略？", body, "全部恢复", "取消", 0, ^(int pick) {
                if (!pick || g_stRunning) return;
                ids_kv_delete(g_store, "stale_scan", "ignore");
                dbNote("已恢复忽略，下次扫描重新校验");
                stRender();
            });
        }
        return;
    }
    if (tag == 2505) { stStartScanMode(0); return; }
    if (tag == 2506) {   /* 导出结果:与更多面板同口径脱敏/版权/分享确认,不再绕过 */
        stxShareGuard("扫描结果", ^{
            size_t cap = 65536 + (size_t)g_stN * 600;
            char *buf = (char *)malloc(cap);
            if (!buf) return;
            int ok, gone, ren, newid, unk, fixed, skip;
            stCounts(&ok, &gone, &ren, &newid, &unk, &fixed, &skip);
            int desens = stxOptDesens();
            size_t w = (size_t)snprintf(buf, cap,
                STALE_NAME "结果%s 共%d 正常%d 已更换%d 失效%d 查不到%d 跳过%d\n"
                "图标版权归各应用开发者所有，仅供个人核对，请勿商用或公开分发。\n",
                desens ? "(脱敏)" : "", g_stN, ok, fixed, gone, unk, skip);
            for (int i = 0; i < g_stN; i++) {
                StaleRow *r = &g_stRows[i];
                if (r->cls == ST_OK) continue;
                if (desens) {
                    char mb[200], mn[64], mc[200];
                    stxMaskBid(r->bid, mb, sizeof(mb));
                    stxMaskName(r->name, mn, sizeof(mn));
                    stxMaskBid(r->candBid, mc, sizeof(mc));
                    w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\t%s\t%d\t%s\n",
                                          mn, mb, r->region, r->cls,
                                          r->candBid[0] ? mc : "");
                } else {
                    w += (size_t)snprintf(buf + w, cap - w, "%s\t%s\t%s\t%d\t%s\t%s\n",
                                          r->name, r->bid, r->region, r->cls,
                                          r->note, r->candBid);
                }
                if (w + 640 >= cap) break;
            }
            if (desens) {
                w += (size_t)snprintf(buf + w, cap - w,
                    "\n(脱敏版:换ID历史含完整 ID，已省略)\n");
            } else {
                long hlen = 0; char *hist = storeKvGet("stale_scan", "history", &hlen);
                if (hist && hlen > 0) {
                    w += (size_t)snprintf(buf + w, cap - w, "\n换ID历史\n");
                    size_t room = cap - w - 1;
                    size_t take = (size_t)hlen < room ? (size_t)hlen : room;
                    memcpy(buf + w, hist, take); w += take; buf[w] = 0;
                }
                free(hist);
            }
            id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
            if (pb) v1(pb, "setString:", ns(buf));
            free(buf);
            dbNote(desens ? "扫描结果已复制(脱敏)，可粘贴发送"
                          : "扫描结果已复制，可粘贴发送");
        });
        return;
    }
    if (tag == 2507) {   /* 单条撤销:撤销最近一条自动更换,不整库还原 */
        if (g_stRunning) return;
        for (int i = g_stN - 1; i >= 0; i--) {
            StaleRow *r = &g_stRows[i];
            if (r->cls != ST_FIXED) continue;
            if (r->fixed == 2 && r->newBid[0]) {
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = r->bid; e.region = r->origRegion;
                e.input_name = r->name; e.store_name = r->name; e.score = -1;
                ids_id_upsert(g_store, &e);
                removeDbEntryByBid(r->newBid, r->region);
                ids_binding_replace_bid(g_store, r->newBid, r->bid);
                ids_selection_replace_bid(g_store, r->newBid, r->bid, r->region, r->origRegion);
                mapLoad();
                r->cls = ST_GONE;
            } else {
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = r->bid; e.region = r->region;
                e.input_name = ""; e.store_name = r->name; e.score = -1;
                ids_id_upsert(g_store, &e);
                r->cls = ST_RENAMED;
            }
            r->fixed = 0;
            loadDbEntries(); storeExportIdSnapshot(); stSaveResults();
            dbNote("已撤销一条自动更换");
            break;
        }
        stRender();
        return;
    }
    if (tag == 2508) {   /* 非商店修复:导入 IPA 提取 / 手动确认白名单 */
        if (g_stRunning) return;
        dbDialogShow("非商店修复",
            "自签/企业/第三方应用商店查不到。导入 IPA 只提取 ID、应用名和图标"
            "存入 ID 库并绑定图标,不保留安装包,关闭修复即删副本释放空间"
            "(企业版以提取 ID 为准不猜);或手动确认这些 ID 无误,加入白名单后续扫描跳过。",
            "导入 IPA 修复", "手动确认", 0, ^(int r) {
                if (r) {   /* 手动确认:全部非商店条目入白名单 */
                    stNonStatus("正在手动确认非商店条目…");
                    int added = 0;
                    for (int i = 0; i < g_stN; i++) {
                        StaleRow *row = &g_stRows[i];
                        if (row->cls != ST_SKIP_NONSTORE || (row->candN != 0 && row->candN != -6)) continue;
                        /* 复用忽略名单作白名单,标记已确认 */
                        long len = 0;
                        char *old = storeKvGet("stale_scan", "ignore", &len);
                        size_t cap = 1024 + (size_t)(len > 0 ? len : 0) + 200;
                        char *buf = (char *)malloc(cap);
                        if (!buf) { free(old); break; }
                        size_t w = old && len > 0
                            ? (size_t)snprintf(buf, cap, "%s", old) : 0;
                        free(old);
                        w += (size_t)snprintf(buf + w, cap - w, "%s\n", row->bid);
                        if (ids_kv_set(g_store, "stale_scan", "ignore",
                                       buf, (unsigned long)w) == 0) {
                            row->cls = ST_SKIP_IGNORED; added++;
                        }
                        free(buf);
                    }
                    stSaveResults();
                    char msg[96];
                    snprintf(msg, sizeof(msg),
                             "已手动确认 %d 条非商店应用，后续扫描跳过", added);
                    stNonStatus(msg);
                    showNotice("非商店修复完成", msg, added > 0 ? 1 : 2);
                    stRender();
                    return;
                }
                stNonImportLaunch();   /* 统一呈现链 stale.picker */
            });
        return;
    }
    if (tag == 2503) {
        if (g_stRunning) return;
        dbDialogShow("还原备份？",
            "把 ID 库还原到上次" STALE_NAME "自动更换之前的备份，"
            "自动更换的条目会变回旧 ID/旧名字。",
            "还原", "取消", 1, ^(int r) {
                if (!r) return;
                if (stRestoreLib()) dbNote("已还原备份");
                else showNotice("还原失败", "备份读不到或写入失败，ID 库未改动。", 0);
                stRender();
            });
        return;
    }
}
