/* ---------- 失效扫描·体验批(35d,新框架,自包含) ----------
   在 35b 之后、35c 之前 unity 拼接:可直接调用 35b 的 static
   (stRender/stCounts/stSaveResults/stIgnoreGone/stStartScanMode 等)
   与 01/03b 的 KV/弹窗/按钮 helper。本模块不改 35b:需要 35b/36/37/15
   配合的插入点在文件头「钩子清单」列明,由主代理集成;钩子未接时
   本模块的「更多与设置」面板(stxShowExtras)仍可独立完成清单绝大部分。
   UI 口径:深蓝(btnPrimary=CE_PRIMARY 深蓝实心)小圆角(CE_SMALL_RADIUS)
   真玻璃(applyGlass,不加手动白边);无语音播报;状态不只靠颜色(符号+文字)。

   ===== 钩子清单(精确插入点+调用代码,主代理集成,勿在本文件改别处) =====
   H1 入口按钮(35b stShowPanel 内,导出按钮 g_stExportBtn 建好之后):
        id_t more = btnGhost("更多", RECT(W - 32 - 164, 10, 52, 32), 13);
        dbRound(more, CE_SMALL_RADIUS); newTap(more, "doMuse:", 2599);
        v1(card, "addSubview:", more);
      注:入口 tag=2599(STX_TAG_ENTRY,2529 已被 35b 返回分类占用)。
      导出钮在卡内 W-136..W-84,更多钮在其左侧 W-196..W-144 不重叠;
      标题宽 W-180 需同步收至 W-210 防压钮。
   H2 tag 分发(36 onMuseAction 内,失效扫描分发 if 之前或之后):
        if ((tag >= 2530 && tag <= 2599) ||
            (tag >= 20000 && tag < 24000)) { if (stxHandleTag(tag)) return; }
      (20000 段=名单移除/搜索结果行;ST_ROW_TAG0 应用行与之不冲突)
   H3 扫描开始(35b stStartScanMode 开头 g_stRunning 检查之后):
        if (!stxDebounce(2501 + incremental, 800)) return;  // 连点防抖
      同函数末尾 stRender(); 之后、pthread_create 之前:
        stxOnScanWillStart(incremental);
   H4 进度剩余时间(35b stRender 内 g_stProgLabel 赋值之后):
        stxOnScanProgress();   // 把预计剩余追加到进度文案(不覆盖非商店文案)
   H5 扫描定案(35b stFinishMain 三个分支):
        取消分支 dbNote 之前:        stxOnScanCancelled();
        全批失败分支 showNotice 后:  stxOnScanFailed();
        成功分支 stSaveResults() 后、stRender() 前:
                                      stxOnScanFinished();
      (历史对比/完成震动/本地通知/半程清理/耗时学习都在里面)
   H6 展开网格搜索过滤(35b stRenderRows 展开区 g_stExpIdx 填充循环):
        if (inG && stxGridMatch(i)) g_stExpIdx[g_stExpN++] = i;
      同函数空结果文案(g_stN==0 的 el)改为 stxEmptyText();
      分类卡区末尾 zeroLine 之后可加: if (stxAllSkip()) 显示
      stxAllSkipText() 一行(全跳过文案)。展开区标题行 gh 拼
      stxGridQuerySuffix() 显示当前搜索词。
   H7 色盲友好角标+长名(35b stCellBind 内 badge switch 替换为):
        const char *badge = stxBadgeText(r->cls);
        id_t bcol = stxBadgeColor(r->cls);
      同函数 c->name 赋值后加无障碍全名:
        v1(c->tap, "setAccessibilityLabel:", ns(stxRowFullLabel(row)));
      (网格名两行截断,长按/详情走 stxShowRowDetail(idx) 看完整长名;
       stRowMenu 菜单可加一项「完整名称」调 stxShowRowDetail(idx))
   H8 操作后计数即时刷新:35b 各操作已 stRender();批量/名单操作
      在本模块内统一走 stxAfterOp()。35b 单条忽略/撤销/修复定案后
      若 extras 面板开着,补一行 stxRefreshIfOpen(); 即可同步。
   H9 定时自动扫描+通知(37 启动完成、主界面就绪后):
        stxAutoScanCheckOnLaunch();
      (开关开且到期才增量扫;未到期只排到期提醒通知。iOS 不允许
       后台任意跑扫描,口径=打开 App 时到期自动扫+到期本地通知)
   H10 文件导入(15 onPickedURLs/onPickedOne 各加一支,文件头加前向声明
       static void stxImportPickedURL(id_t url);):
        if (g_pickMode == 10) { g_pickMode = 0;
            stxImportPickedURL(atIndex(urls, 0)); return; }   // onPickedURLs
        if (g_pickMode == 10) { g_pickMode = 0;
            stxImportPickedURL(url); return; }                // onPickedOne
       onPickCancel 加: if (g_pickMode == 10) { g_pickMode = 0;
            stxImportPickedURL(NULL); return; }
   H11 大字体/横屏/深色(37 traitCollectionDidChange: 回调末尾):
        stxOnLayoutChange();   // extras/详情面板按新尺寸/字号/深浅重排
      35b 面板本身横屏重排需 stShowPanel 按 screenBounds 重建:
      关后重开即可,本模块不强改 35b 布局。
   H12 增量/全量说明文案(35b stRender 的 g_stSubLabel 未扫描分支):
        snprintf(sub, sizeof(sub), "%s", stxModeHintText());
      说明卡即唯一说明入口(冗余弹窗已删 stx.dedup)。
   ================================================================ */
#define STX_TAG_ENTRY 2599
#define STX_NS "stale_scan"          /* 与 35b 同 KV 命名空间 */
static void stxShowExtras(void);
static int stxHandleTag(long tag);
static void stxRenderExtras(void);
static void stxShowRowDetail(int idx);
static int stxClearGridQueryForScan(void);   /* 搜索词跨扫描清除,定义在搜索段 */
static int g_stxSearchN;   /* 搜索命中数,定义段共用同一变量 */

/* ---- KV 小工具(开关/数值/文本,全走 SQLite KV 不落 JSON) ---- */
static int stxKvInt(const char *key, int def) {
    if (!storeReady()) return def;
    long len = 0; char *t = storeKvGet(STX_NS, key, &len);
    if (!t) return def;
    int v = atoi(t); free(t); return v;
}
static void stxKvSetInt(const char *key, int v) {
    if (!storeReady()) return;
    char b[32]; snprintf(b, sizeof(b), "%d", v);
    ids_kv_set(g_store, STX_NS, key, b, (unsigned long)strlen(b));
}
static double stxKvDouble(const char *key, double def) {
    if (!storeReady()) return def;
    long len = 0; char *t = storeKvGet(STX_NS, key, &len);
    if (!t) return def;
    double v = atof(t); free(t); return v > 0 ? v : def;
}
static void stxKvSetDouble(const char *key, double v) {
    if (!storeReady()) return;
    char b[48]; snprintf(b, sizeof(b), "%.6f", v);
    ids_kv_set(g_store, STX_NS, key, b, (unsigned long)strlen(b));
}
/* 开关口径:震动/大字体默认开,脱敏/定时/通知默认关 */
static int stxOptHaptic(void)  { return stxKvInt("x_haptic", 1); }
static int stxOptBigFont(void) { return stxKvInt("x_bigfont", 1); }
static int stxOptDesens(void)  { return stxKvInt("x_desens", 0); }
static int stxOptAuto(void)    { return stxKvInt("x_auto", 0); }
static int stxOptNotify(void)  { return stxKvInt("x_notify", 0); }
static int stxAutoDays(void) {
    int d = stxKvInt("x_auto_days", 7);
    return (d == 1 || d == 3 || d == 7 || d == 14) ? d : 7;
}

/* ---- 连点防抖:同 tag 在窗口内重复触发直接吞掉 ---- */
static long stxLastTag[64]; static double stxLastAt[64]; static int stxLastN;
static int stxDebounce(long tag, int ms) {
    double now = dbNow();
    for (int i = 0; i < stxLastN; i++)
        if (stxLastTag[i] == tag) {
            if ((now - stxLastAt[i]) * 1000.0 < (double)ms) return 0;
            stxLastAt[i] = now; return 1;
        }
    if (stxLastN < 64) {
        stxLastTag[stxLastN] = tag; stxLastAt[stxLastN] = now; stxLastN++;
    }
    return 1;
}

/* ---- 无障碍:大字体跟随系统/横屏/深色对比度/色盲符号 ---- */
static double stxFontScale(void) {
    if (!stxOptBigFont()) return 1.0;
    id_t app = m0(K("UIApplication"), "sharedApplication");
    id_t cat = (app && respondsTo(app, "preferredContentSizeCategory"))
        ? m0(app, "preferredContentSizeCategory") : NULL;
    const char *s = cat ? utf8(cat) : "";
    if (!s) return 1.0;
    /* UIContentSizeCategory* :只放大不缩小,封顶防布局爆掉 */
    if (strstr(s, "AccessibilityXXXL")) return 1.45;
    if (strstr(s, "AccessibilityXXL")) return 1.38;
    if (strstr(s, "AccessibilityXL")) return 1.32;
    if (strstr(s, "AccessibilityL")) return 1.26;
    if (strstr(s, "AccessibilityM")) return 1.20;
    if (strstr(s, "AccessibilityS")) return 1.15;
    if (strstr(s, "XXXL")) return 1.18;
    if (strstr(s, "XXL")) return 1.12;
    if (strstr(s, "XL")) return 1.06;
    return 1.0;
}
static double stxFS(double base) { return base * stxFontScale(); }
static id_t stxInk(void)   { return ceInk(); }   /* theme.dark 动态色统一 */
static id_t stxMuted(void) { return ceMuted(); }
static id_t stxCardTint(void) {
    return ceCard();   /* theme.dark 卡底动态色 */
}
/* 状态符号+文字:色盲下靠形状/文字区分,不只靠红绿蓝 */
static const char *stxBadgeText(int cls) {
    switch (cls) {
        case ST_OK: return "✓ 正常";
        case ST_GONE: return "✕ 失效";
        case ST_UNKNOWN: return "? 查不到";
        case ST_FIXED: case ST_RENAMED: case ST_NEWID: return "↻ 已更换";
        case ST_SKIP_SYS: return "– 系统"; /* 徽章短原因不截断 stale.badge */
        case ST_SKIP_NONSTORE: return "– 非商店";
        case ST_SKIP_IGNORED: return "– 已忽略";
        default: return "? 查不到";
    }
}
static id_t stxBadgeColor(int cls) {
    switch (cls) {
        case ST_GONE: return ceRed();
        case ST_UNKNOWN: return rgbd(0.85,0.55,0.02,1.0); /* 深橙,深浅底都可读 */
        case ST_OK: case ST_FIXED: case ST_RENAMED: case ST_NEWID:
            return ceAccent();
        default: return stxMuted();
    }
}
static const char *stxRowFullLabel(int idx) {
    static char buf[512];
    if (idx < 0 || idx >= g_stN) return "";
    StaleRow *r = &g_stRows[idx];
    snprintf(buf, sizeof(buf), "%s，%s，%s，%s",
             r->name[0] ? r->name : r->bid, r->bid,
             stRegionName(r->region), stxBadgeText(r->cls));
    return buf;
}

/* ---- 文案:增量/全量说明、空库、全跳过 ---- */
static const char *stxModeHintText(void) {
    return "增量:7天内正常的跳过,只查新增/异常,快;全量:每条都重查,慢但准。"
           "只发 Bundle ID 到苹果接口校验,失效自动更换。";
}
static const char *stxEmptyText(void) {
    loadDbEntries();
    if (g_dbN == 0)
        return "ID 库是空的:先在查ID页加入应用,再回来扫描。";
    if (g_stRunning) return "正在扫描…";
    return "还没有扫描结果,点开始扫描校验 ID 库。";
}
static int stxAllSkip(void) {
    if (g_stN == 0 || g_stRunning) return 0;
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    return skip == g_stN;
}
static const char *stxAllSkipText(void) {
    return "本次全部跳过:都是系统应用、非商店应用或你已忽略的条目,"
           "没有需要向商店校验的 ID。这不是失效。";
}
static void stxStateHint(char *out, size_t cap) {
    loadDbEntries();
    if (g_dbN == 0) { snprintf(out, cap, "%s", stxEmptyText()); return; }
    if (g_stRunning) {
        snprintf(out, cap, "正在扫描 %d / %d 条…", g_stDone, g_stTotal);
        return;
    }
    if (g_stN == 0) { snprintf(out, cap, "%s", stxEmptyText()); return; }
    if (stxAllSkip()) { snprintf(out, cap, "%s", stxAllSkipText()); return; }
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    snprintf(out, cap, "共 %d 条 · ✓正常 %d · ↻已更换 %d · ✕失效 %d · "
             "?查不到 %d · –跳过 %d",
             g_stN, ok, fx + ren + newid, gone, unk, skip);
}

/* ---- 预计耗时/剩余时间:历史每条耗时 EMA 学习,无历史用批次模型 ---- */
static double g_stxScanStartAt; static int g_stxScanMode = 1;
static double stxPerRowSec(void) { return stxKvDouble("x_per_row", 0.0); }
static double stxEstimateSec(int rows, int incremental) {
    if (rows <= 0) return 0;
    double per = stxPerRowSec();
    double est;
    if (per > 0) est = rows * per;
    else {
        /* 模型:每批100条并行lookup约1.5s,未标注五区探测与继任搜索
           按条数摊;增量实际查的少,按三成估 */
        double batches = (rows + 99) / 100;
        est = batches * 1.5 + rows * 0.02 + 2.0;
    }
    if (incremental && g_stWhen > 0 &&
        (long long)time(NULL) - g_stWhen < 7 * 86400)
        est *= 0.45;
    if (est < 3.0) est = 3.0;
    return est;
}
static void stxFmtDur(double sec, char *out, size_t cap) {
    if (sec < 1) sec = 1;   /* stale.eta 未完成不显预计0秒,向上取整 */
    if (sec < 60) snprintf(out, cap, "约 %d 秒", (int)(sec + 0.999));
    else if (sec < 3600)
        snprintf(out, cap, "约 %d 分 %d 秒", (int)sec / 60, (int)sec % 60);
    else snprintf(out, cap, "约 %d 小时 %d 分",
                  (int)sec / 3600, ((int)sec % 3600) / 60);
}
static void stxEstimateText(char *out, size_t cap) {
    loadDbEntries();
    if (g_dbN == 0) { snprintf(out, cap, "ID 库为空,无可扫描条目。"); return; }
    char a[48], b[48];
    stxFmtDur(stxEstimateSec(g_dbN, 1), a, sizeof(a));
    stxFmtDur(stxEstimateSec(g_dbN, 0), b, sizeof(b));
    snprintf(out, cap, "预计耗时:增量%s · 全量%s(按 %d 条与历史速度估,"
             "网络慢时会更久)", a, b, g_dbN);
}
/* 分阶段预计 stale.eta:主扫描/五区探测/继任查找/公开佐证各算剩余,
   当前阶段未完预计至少1秒;全阶段完只显正在收尾不报0秒 */
static int stxStageWorkers(void) {
    int w = g_stWorkerCap;
    if (w > 16) w = 16;
    if (w < 1) w = 1;
    return w;
}
static double stxStageEta(int rem, int done, double startAt, double perItem) {
    if (rem <= 0) return 0;
    double elapsed = startAt > 0 ? dbNow() - startAt : 0;
    double eta;
    if (done > 0 && elapsed > 1.0)
        eta = elapsed / (double)done * (double)rem;   /* 本阶段实测速率 */
    else
        eta = (double)rem * perItem / (double)stxStageWorkers();
    return eta < 1.0 ? 1.0 : eta;
}
static double stxRemainingSec(void) {
    if (!g_stRunning) return -1;
    int searchRem = g_stSearchN - g_stSearchDone;
    if (searchRem > 0) {
        double eta = stxStageEta(searchRem, g_stSearchDone,
                                 g_stSearchStartAt, 3.0);
        int pubRem = g_stPublicTotal - g_stPublicDone;
        if (pubRem > 0) eta += (double)pubRem * 2.0;  /* 公开查询串行排队 */
        return eta < 1.0 ? 1.0 : eta;
    }
    int probeRem = g_stProbeN - g_stProbeDone;
    if (probeRem > 0)
        return stxStageEta(probeRem, g_stProbeDone, g_stProbeStartAt, 2.5);
    int mainRem = g_stTotal - g_stDone;
    if (mainRem > 0) {
        double elapsed = g_stxScanStartAt > 0 ? dbNow() - g_stxScanStartAt : 0;
        double eta;
        if (g_stDone > 0 && elapsed > 1.0)
            eta = elapsed / (double)g_stDone * (double)mainRem;
        else {
            eta = stxEstimateSec(g_stTotal, g_stxScanMode) - elapsed;
        }
        return eta < 1.0 ? 1.0 : eta;
    }
    return 0;   /* 全阶段完:收尾,文案不带预计 */
}
static void stxProgressText(char *out, size_t cap) {
    char dur[48];
    stxFmtDur(stxRemainingSec(), dur, sizeof(dur));
    int searchRem = g_stSearchN - g_stSearchDone;
    int pubRem = g_stPublicTotal - g_stPublicDone;
    int probeRem = g_stProbeN - g_stProbeDone;
    int mainRem = g_stTotal - g_stDone;
    if (g_stCancel)
        snprintf(out, cap, "已查 %d / %d · 正在取消…",
                 g_stDone, g_stTotal);
    else if (searchRem > 0 && pubRem > 0)
        snprintf(out, cap, "已查 %d / %d\n公开佐证剩余 %d 条 · "
                 "继任查找剩余 %d 条 · 预计还需%s",
                 g_stDone, g_stTotal, pubRem, searchRem, dur);
    else if (searchRem > 0)
        snprintf(out, cap, "已查 %d / %d\n继任查找剩余 %d 条 · "
                 "预计还需%s", g_stDone, g_stTotal, searchRem, dur);
    else if (probeRem > 0)
        snprintf(out, cap, "主扫描剩余 %d 条（五区探测 %d 条）\n"
                 "预计还需%s", mainRem > 0 ? mainRem : probeRem,
                 probeRem, dur);
    else if (mainRem > 0)
        snprintf(out, cap, "已查 %d / %d\n主扫描剩余 %d 条 · "
                 "预计还需%s", g_stDone, g_stTotal, mainRem, dur);
    else
        snprintf(out, cap, "已查 %d / %d · 正在收尾…",
                 g_stDone, g_stTotal);
}
static void stxOnScanWillStart(int incremental) {
    /* 搜索词不跨扫描:旧词过滤新结果会像条目丢了,开扫即清并提示 */
    if (stxClearGridQueryForScan())
        dbNote("已清除上次搜索过滤，本次结果完整显示");
    g_stxScanStartAt = dbNow();
    g_stxScanMode = incremental;
    crumbLog(STALE_NAME "体验批 开始 mode=%s total=%d est=%.0fs",
             incremental ? "增量" : "全量", g_stTotal,
             stxEstimateSec(g_stTotal, incremental));
}
static id_t g_stxProgLab; /* stale.animfix extras说明页进度卡常驻引用,tick只刷文案 */
static void stxOnScanProgress(void) {
    if (!g_stRunning) return;
    char p[256];
    stxProgressText(p, sizeof(p));
    if (g_stProgLabel) v1(g_stProgLabel, "setText:", ns(p));
    if (g_stxProgLab && m0(g_stxProgLab, "superview")) {
        char q[320]; snprintf(q, sizeof(q), "%s · 取消后半程结果会保留", p);
        v1(g_stxProgLab, "setText:", ns(q)); /* stale.animfix 不全量重建不打断页签 */
    }
}

/* ---- 扫描历史对比:KV 存最近20次汇总,面板显增减 ---- */
typedef struct { long long when; int total, ok, fx, gone, unk, skip, mode;
                 double dur; } StxHist;
static int stxHistLoad(StxHist *out, int maxN) {
    if (!storeReady()) return 0;
    long len = 0; char *txt = storeKvGet(STX_NS, "x_history", &len);
    if (!txt) return 0;
    int n = 0; char *p = txt;
    while (*p && n < maxN) {
        char *eol = strchr(p, '\n'); if (eol) *eol = 0;
        if (p[0]) {
            StxHist *h = &out[n]; memset(h, 0, sizeof(*h));
            char *f[9]; int fc = stSplit(p, f, 9);
            if (fc >= 7) {
                h->when = atoll(f[0]); h->total = atoi(f[1]);
                h->ok = atoi(f[2]); h->fx = atoi(f[3]);
                h->gone = atoi(f[4]); h->unk = atoi(f[5]);
                h->skip = atoi(f[6]);
                h->mode = fc > 7 ? atoi(f[7]) : 1;
                h->dur = fc > 8 ? atof(f[8]) : 0;
                n++;
            }
        }
        if (!eol) break; p = eol + 1;
    }
    free(txt); return n;
}
static void stxHistRecord(double dur) {
    if (!storeReady() || g_stN == 0 || g_stWhen <= 0) return;
    StxHist hs[20]; int n = stxHistLoad(hs, 20);
    if (n > 0 && hs[0].when == g_stWhen) return;   /* 同一次不重复记 */
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    char buf[4096]; size_t w = 0;
    /* dur 来自 KV atof,极大值 %.1f 单行数百字可撑爆 buf 后下溢续写 */
    w += snClamp(snprintf(buf + w, sizeof(buf) - w,
        "%lld\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%.1f\n",
        g_stWhen, g_stN, ok, fx + ren + newid, gone, unk, skip,
        g_stxScanMode, dur), sizeof(buf) - w);
    for (int i = 0; i < n && i < 19; i++)
        w += snClamp(snprintf(buf + w, sizeof(buf) - w,
            "%lld\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%.1f\n",
            hs[i].when, hs[i].total, hs[i].ok, hs[i].fx, hs[i].gone,
            hs[i].unk, hs[i].skip, hs[i].mode, hs[i].dur), sizeof(buf) - w);
    ids_kv_set(g_store, STX_NS, "x_history", buf, (unsigned long)w);
}
static void stxHistText(char *out, size_t cap) {
    StxHist hs[20]; int n = stxHistLoad(hs, 20);
    if (n == 0) {
        snprintf(out, cap, "暂无历史记录:完成一次扫描后这里对比每次的"
                 "正常/失效/查不到变化。");
        return;
    }
    size_t w = 0;
    for (int i = 0; i < n && i < 5; i++) {
        time_t t = (time_t)hs[i].when; struct tm *lt = localtime(&t);
        char ts[32] = ""; if (lt) strftime(ts, sizeof(ts), "%m-%d %H:%M", lt);
        w += (size_t)snprintf(out + w, cap - w,
            "%s %s 共%d ✓%d ↻%d ✕%d ?%d –%d",
            ts, hs[i].mode ? "增量" : "全量", hs[i].total, hs[i].ok,
            hs[i].fx, hs[i].gone, hs[i].unk, hs[i].skip);
        if (i + 1 < n) {
            int dg = hs[i].gone - hs[i + 1].gone;
            int du = hs[i].unk - hs[i + 1].unk;
            int df = hs[i].fx - hs[i + 1].fx;
            w += (size_t)snprintf(out + w, cap - w,
                " (较上次 失效%+d 查不到%+d 已更换%+d)", dg, du, df);
        }
        if (i + 1 < n && i < 4)
            w += (size_t)snprintf(out + w, cap - w, "\n");
        if (w + 160 >= cap) break;
    }
}

/* ---- 取消保留半程结果:单独存 KV partial,不覆盖上次完整结果 ---- */
static int stxHasPartial(void) {
    if (!storeReady()) return 0;
    return ids_kv_get(g_store, STX_NS, "x_partial", NULL, 0) > 0;
}
static void stxSavePartial(void) {
    if (!storeReady() || g_stN == 0) return;
    size_t cap = 1024 + (size_t)g_stN * 560;
    char *buf = (char *)malloc(cap); if (!buf) return;
    size_t len = (size_t)snprintf(buf, cap, "%lld\t%d\t%d\t%d\n",
        (long long)time(NULL), g_stN, g_stDone, g_stTotal);
    for (int i = 0; i < g_stN; i++) {
        StaleRow *r = &g_stRows[i];
        char nm[96], nn[96];
        stCleanField(nm, sizeof(nm), r->name);
        stCleanField(nn, sizeof(nn), r->newName);
        len += (size_t)snprintf(buf + len, cap - len,
            "%s\t%s\t%s\t%d\t%s\t%s\t%d\t%d\t%s\n",
            r->bid, r->region, nm, r->cls, nn, r->newBid,
            r->fixed, r->candN, r->origRegion);
        if (len + 600 >= cap) break;
    }
    ids_kv_set(g_store, STX_NS, "x_partial", buf, (unsigned long)len);
    free(buf);
    crumbLog(STALE_NAME "半程结果已保留 done=%d/%d", g_stDone, g_stTotal);
}
static int stxRestorePartial(void) {
    if (g_stRunning || !storeReady()) return 0;
    long len = 0; char *txt = storeKvGet(STX_NS, "x_partial", &len);
    if (!txt || len <= 0) { free(txt); return 0; }
    char *p = txt; char *eol = strchr(p, '\n');
    if (!eol) { free(txt); return 0; }
    *eol = 0;
    char *hf[4]; int fc = stSplit(p, hf, 4);
    long long when = fc > 0 ? atoll(hf[0]) : 0;
    p = eol + 1;
    int cap = 256, n = 0;
    StaleRow *rows = (StaleRow *)calloc((size_t)cap, sizeof(StaleRow));
    if (!rows) { free(txt); return 0; }
    while (*p) {
        eol = strchr(p, '\n'); if (eol) *eol = 0;
        if (p[0]) {
            char *f[9]; int c = stSplit(p, f, 9);
            if (c >= 4 && f[0][0]) {
                if (n >= cap) {
                    cap *= 2;
                    StaleRow *nr = (StaleRow *)realloc(rows,
                        sizeof(StaleRow) * (size_t)cap);
                    if (!nr) break;
                    rows = nr;
                }
                StaleRow *r = &rows[n]; memset(r, 0, sizeof(*r));
                snprintf(r->bid, sizeof(r->bid), "%s", f[0]);
                snprintf(r->region, sizeof(r->region), "%s", f[1]);
                snprintf(r->name, sizeof(r->name), "%s", f[2]);
                r->cls = atoi(f[3]);
                if (c > 4) snprintf(r->newName, sizeof(r->newName), "%s", f[4]);
                if (c > 5) snprintf(r->newBid, sizeof(r->newBid), "%s", f[5]);
                if (c > 6) r->fixed = atoi(f[6]);
                if (c > 7) r->candN = atoi(f[7]);
                if (c > 8) snprintf(r->origRegion, sizeof(r->origRegion), "%s", f[8]);
                n++;
            }
        }
        if (!eol) break; p = eol + 1;
    }
    free(txt);
    if (n == 0) { free(rows); return 0; }
    free(g_stRows); g_stRows = rows; g_stN = n; g_stWhen = when;
    g_stExpandGroup = -1;
    stRender();
    dbNote("已恢复半程结果(未扫完,未查条目显示查不到,建议增量续扫)");
    return 1;
}
static void stxDiscardPartial(void) {
    if (storeReady()) ids_kv_delete(g_store, STX_NS, "x_partial");
}

/* ---- 完成震动提示(无语音) ---- */
static void stxHaptic(int kind) {   /* 0成功 1警告 2失败 */
    if (!stxOptHaptic()) return;
    id_t cls = K("UINotificationFeedbackGenerator");
    if (cls) {
        id_t gen = m0(m0(cls, "alloc"), "init");
        if (gen) {
            v0(gen, "prepare");
            if (respondsTo(gen, "notificationOccurred:"))
                v1Long(gen, "notificationOccurred:", kind);
            v0(gen, "release");
            return;
        }
    }
    id_t gen = mLong(m0(K("UIImpactFeedbackGenerator"), "alloc"),
                     "initWithStyle:", 1);
    if (gen) { v0(gen, "prepare"); v0(gen, "impactOccurred"); v0(gen, "release"); }
}

/* ---- 失效本地通知(UserNotifications 运行时加载,失败静默降级) ---- */
static id_t stxNotifCenter(void) {
    dlopen("/System/Library/Frameworks/UserNotifications.framework/"
           "UserNotifications", 1);
    id_t cls = K("UNUserNotificationCenter");
    if (!cls || !respondsTo(cls, "currentNotificationCenter")) return NULL;
    return m0(cls, "currentNotificationCenter");
}
static void stxNotifyRequestAuth(void) {
    id_t center = stxNotifCenter();
    if (!center || !respondsTo(center,
            "requestAuthorizationWithOptions:completionHandler:")) {
        showNotice("通知不可用", "系统通知组件不可用,已关闭本地通知。", 2);
        stxKvSetInt("x_notify", 0);
        return;
    }
    void (^cb)(signed char, id_t) = ^(signed char granted, id_t err) {
        (void)err;
        if (!granted) {
            stxKvSetInt("x_notify", 0);
            crumbLog(STALE_NAME "本地通知未授权");
        }
    };
    void *cp = _Block_copy(cb);
    ((void (*)(id_t, SEL_T, unsigned long, void *))objc_msgSend)(
        center, S("requestAuthorizationWithOptions:completionHandler:"),
        0x07UL /* badge|sound|alert */, cp);
    _Block_release(cp);
}
static void stxNotifySend(const char *title, const char *body,
                          double delaySec, const char *ident) {
    if (!stxOptNotify()) return;
    id_t center = stxNotifCenter();
    id_t contentCls = K("UNMutableNotificationContent");
    id_t reqCls = K("UNNotificationRequest");
    if (!center || !contentCls || !reqCls) return;
    id_t content = m0(m0(contentCls, "alloc"), "init");
    if (!content) return;
    v1(content, "setTitle:", ns(title));
    v1(content, "setBody:", ns(body));
    id_t soundCls = K("UNNotificationSound");
    if (soundCls && respondsTo(soundCls, "defaultSound"))
        v1(content, "setSound:", m0(soundCls, "defaultSound"));
    id_t trigger = NULL;
    if (delaySec >= 1.0) {
        id_t trigCls = K("UNTimeIntervalNotificationTrigger");
        if (trigCls && respondsTo(trigCls,
                "triggerWithTimeInterval:repeats:"))
            trigger = ((id_t (*)(id_t, SEL_T, double, signed char))objc_msgSend)(
                trigCls, S("triggerWithTimeInterval:repeats:"),
                delaySec, (signed char)0);
    }
    if (!respondsTo(reqCls, "requestWithIdentifier:content:trigger:")) {
        v0(content, "release"); return;
    }
    id_t req = ((id_t (*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(
        reqCls, S("requestWithIdentifier:content:trigger:"),
        ns(ident ? ident : "stale-scan"), content, trigger);
    v0(content, "release");
    if (req && respondsTo(center,
            "addNotificationRequest:withCompletionHandler:"))
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            center, S("addNotificationRequest:withCompletionHandler:"),
            req, NULL);
}
static void stxNotifyCancel(const char *ident) {
    id_t center = stxNotifCenter();
    if (!center || !respondsTo(center,
            "removePendingNotificationRequestsWithIdentifiers:")) return;
    id_t arr = m1(K("NSArray"), "arrayWithObject:", ns(ident));
    if (arr) v1(center, "removePendingNotificationRequestsWithIdentifiers:", arr);
}

/* ---- 定时自动扫描:到期打开 App 自动增量扫 + 到期本地通知提醒 ---- */
static long long stxAutoDueAt(void) {
    long long base = g_stWhen > 0 ? g_stWhen
                                  : (long long)stxKvInt("x_auto_base", 0);
    if (base <= 0) return 0;
    return base + (long long)stxAutoDays() * 86400;
}
static void stxAutoScheduleReminder(void) {
    stxNotifyCancel("stale-scan-due");
    if (!stxOptAuto() || !stxOptNotify()) return;
    long long due = stxAutoDueAt();
    double delay = due > 0 ? (double)(due - (long long)time(NULL)) : 0;
    if (delay < 60) return;
    char body[160];
    snprintf(body, sizeof(body), "距上次扫描已 %d 天,打开 IDIconStudio "
             "将自动增量扫描 ID 库。", stxAutoDays());
    stxNotifySend(STALE_NAME "到期提醒", body, delay, "stale-scan-due");
}
static void stxAutoScanCheckOnLaunch(void) {
    storeEnsureOpen();
    stLoadResults();
    if (!stxOptAuto()) return;
    if (g_stRunning) return;
    long long due = stxAutoDueAt();
    if (due > 0 && (long long)time(NULL) < due) {
        stxAutoScheduleReminder();
        return;
    }
    loadDbEntries();
    if (g_dbN == 0) return;   /* 空库不自动扫,也不弹窗打扰 */
    crumbLog(STALE_NAME "定时到期,自动增量扫描 days=%d", stxAutoDays());
    dbNote(STALE_NAME ":定时到期,正在自动增量扫描");
    stStartScanMode(1);
}

/* ---- 扫描定案钩子实现(H5) ---- */
static void stxOnScanFinished(void) {
    double dur = g_stxScanStartAt > 0 ? dbNow() - g_stxScanStartAt : 0;
    if (dur > 0 && g_stTotal > 0) {
        double per = dur / (double)g_stTotal;
        double old = stxPerRowSec();
        stxKvSetDouble("x_per_row", old > 0 ? old * 0.6 + per * 0.4 : per);
    }
    stxHistRecord(dur);
    stxDiscardPartial();               /* 扫完,半程作废 */
    stxKvSetInt("x_auto_base", (int)time(NULL));
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    stxHaptic(gone > 0 ? 1 : 0);
    if (gone > 0 || fx > 0) {
        char body[200];
        snprintf(body, sizeof(body), "已更换 %d 条,失效保留 %d 条,"
                 "查不到 %d 条。打开失效扫描查看。", fx + ren + newid, gone, unk);
        stxNotifySend(STALE_NAME "完成", body, 0, "stale-scan-done");
    }
    stxAutoScheduleReminder();
    g_stxScanStartAt = 0;
}
static void stxOnScanCancelled(void) {
    stxSavePartial();                  /* 保留半程,不覆盖上次完整结果 */
    stxHaptic(1);
    dbNote(STALE_NAME "已取消,半程结果已保留(更多里可恢复)");
    g_stxScanStartAt = 0;
}
static void stxOnScanFailed(void) {
    stxHaptic(2);
    g_stxScanStartAt = 0;
}

/* ---- 操作后计数即时刷新:保存+35b面板+extras面板三处同步 ---- */
static id_t g_stxPanel, g_stxCard, g_stxScroll, g_stxContent, g_stxSub;
static void stxAfterOp(void) {
    stSaveResults();
    stRender();
    if (g_stxPanel) stxRenderExtras();
}
static void stxRefreshIfOpen(void) { if (g_stxPanel) stxRenderExtras(); }

/* ---- 白名单/忽略名单管理(同一名单:忽略失效+手动确认非商店) ---- */
static int stxIgnoreList(char (*out)[160], int maxN) {
    if (!storeReady()) return 0;
    long len = 0; char *txt = storeKvGet(STX_NS, "ignore", &len);
    if (!txt) return 0;
    int n = 0; char *q = txt;
    while (*q && n < maxN) {
        char *eol = strchr(q, '\n'); if (eol) *eol = 0;
        if (q[0]) snprintf(out[n++], 160, "%s", q);
        if (!eol) break; q = eol + 1;
    }
    free(txt); return n;
}
/* 名单真实条数(与stxIgnoreList同口径:非空行):超4096时固定缓冲
   会静默截断,写回即丢数据,故写回/导出一律动态扩容并核对条数。 */
static int stxIgnoreTotal(void) {
    if (!storeReady()) return 0;
    long len = 0; char *txt = storeKvGet(STX_NS, "ignore", &len);
    if (!txt) return 0;
    int n = 0; char *q = txt;
    while (*q) {
        char *eol = strchr(q, '\n'); if (eol) *eol = 0;
        if (q[0]) n++;
        if (!eol) break; q = eol + 1;
    }
    free(txt); return n;
}
/* 动态扩容读全名单(extra=预留追加位),调用方free;条数与真实总数
   不一致(并发改动/截断)或分配失败返回NULL,调用方放弃写回防丢数据 */
static char (*stxIgnoreListDyn(int extra, int *nOut))[160] {
    int total = stxIgnoreTotal();
    /* +1哨兵位:计数后条数若增长,n>total可检出不一致而非截断蒙混 */
    int cap = total + (extra > 0 ? extra : 0) + 1;
    char (*list)[160] = (char (*)[160])malloc((size_t)cap * 160);
    if (!list) return NULL;
    int n = stxIgnoreList(list, cap);
    if (n != total) { free(list); return NULL; }
    if (nOut) *nOut = n;
    return list;
}
static int stxIgnoreWrite(char (*list)[160], int n) {
    if (!storeReady()) return 0;
    size_t cap = 1024 + (size_t)(n > 0 ? n : 1) * 170;
    char *buf = (char *)malloc(cap); if (!buf) return 0;
    size_t w = 0;
    for (int i = 0; i < n; i++)
        w += (size_t)snprintf(buf + w, cap - w, "%s\n", list[i]);
    int ok = ids_kv_set(g_store, STX_NS, "ignore", buf,
                        (unsigned long)w) == 0;
    free(buf); return ok;
}
static int stxIgnoreAdd(const char *bid) {
    if (!bid || !bid[0] || stIgnoredHas(bid)) return 0;
    int n = 0;
    char (*list)[160] = stxIgnoreListDyn(1, &n);   /* 动态扩容,不截断写回 */
    if (!list) return 0;
    snprintf(list[n], 160, "%s", bid);
    int wrote = stxIgnoreWrite(list, n + 1);
    free(list);
    if (!wrote) return 0;
    for (int i = 0; i < g_stN; i++)
        if (strEqNoCase(g_stRows[i].bid, bid) &&
            (g_stRows[i].cls == ST_GONE || g_stRows[i].cls == ST_UNKNOWN ||
             g_stRows[i].cls == ST_SKIP_NONSTORE))
            g_stRows[i].cls = ST_SKIP_IGNORED;
    return 1;
}
static int stxIgnoreRemoveAt(int idx) {
    int n = 0;
    char (*list)[160] = stxIgnoreListDyn(0, &n);   /* 超限不截断写回丢尾部条目 */
    if (!list) return 0;
    if (idx < 0 || idx >= n) { free(list); return 0; }
    char bid[160]; snprintf(bid, sizeof(bid), "%s", list[idx]);
    for (int i = idx; i + 1 < n; i++)
        snprintf(list[i], 160, "%s", list[i + 1]);
    int wrote = stxIgnoreWrite(list, n - 1);
    free(list);
    if (!wrote) return 0;
    for (int i = 0; i < g_stN; i++)
        if (strEqNoCase(g_stRows[i].bid, bid) &&
            g_stRows[i].cls == ST_SKIP_IGNORED)
            g_stRows[i].cls = ST_GONE;   /* 同 35b 撤销忽略口径,下次扫描重定性 */
    return 1;
}

/* ---- 批量忽略/确认/撤销 ---- */
static void stxBatchConfirm(void) {   /* 查不到+非商店待确认 -> 白名单 */
    if (g_stRunning) { dbNote(STALE_NAME "正在进行"); return; }
    int want = 0;
    for (int i = 0; i < g_stN; i++)
        if (g_stRows[i].cls == ST_UNKNOWN ||
            (g_stRows[i].cls == ST_SKIP_NONSTORE &&
             (g_stRows[i].candN == 0 || g_stRows[i].candN == -6))) want++;
    if (want == 0) { dbNote("没有待确认的查不到/非商店条目"); return; }
    char body[256];
    snprintf(body, sizeof(body), "把 %d 条查不到/非商店条目批量加入白名单?"
             "后续扫描将跳过,不再报查不到。可在名单管理里逐条移除。", want);
    dbDialogShow("批量确认", body, "加入白名单", "取消", 0, ^(int r) {
        if (!r) return;
        int added = 0;
        for (int i = 0; i < g_stN; i++) {
            StaleRow *row = &g_stRows[i];
            if (row->cls != ST_UNKNOWN &&
                !(row->cls == ST_SKIP_NONSTORE &&
                  (row->candN == 0 || row->candN == -6))) continue;
            if (stxIgnoreAdd(row->bid)) added++;
            else if (stIgnoredHas(row->bid)) {
                row->cls = ST_SKIP_IGNORED; added++;
            }
        }
        char msg[128];
        snprintf(msg, sizeof(msg), "已批量确认 %d 条,计数已刷新", added);
        dbNote(msg);
        stxHaptic(0);
        stxAfterOp();
    });
}
static void stxBatchUndoFixed(void) {   /* 批量撤销自动更换 */
    if (g_stRunning) { dbNote(STALE_NAME "正在进行"); return; }
    int want = 0;
    for (int i = 0; i < g_stN; i++) if (g_stRows[i].cls == ST_FIXED) want++;
    if (want == 0) { dbNote("没有已自动更换的条目可撤销"); return; }
    char body[256];
    snprintf(body, sizeof(body), "批量撤销 %d 条自动更换?换过的 ID/名字"
             "将恢复为扫描前,失效条目会重新出现。撤销前自动备份 ID 库。", want);
    dbDialogShow("批量撤销更换", body, "全部撤销", "取消", 1, ^(int r) {
        if (!r) return;
        if (!stBackupLib()) {
            showNotice("撤销未执行", "备份失败,未改动 ID 库。", 2);
            return;
        }
        int done = 0;
        for (int i = 0; i < g_stN; i++) {
            StaleRow *row = &g_stRows[i];
            if (row->cls != ST_FIXED) continue;
            if (row->fixed == 2 && row->newBid[0]) {
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = row->bid; e.region = row->origRegion;
                e.input_name = row->name; e.store_name = row->name;
                e.score = -1;
                ids_id_upsert(g_store, &e);
                removeDbEntryByBid(row->newBid, row->region);
                ids_binding_replace_bid(g_store, row->newBid, row->bid);
                ids_selection_replace_bid(g_store, row->newBid, row->bid,
                                          row->region, row->origRegion);
                row->cls = ST_GONE;
            } else {
                IDSIdEntry e; memset(&e, 0, sizeof(e));
                e.bundle_id = row->bid; e.region = row->region;
                e.input_name = ""; e.store_name = row->name; e.score = -1;
                ids_id_upsert(g_store, &e);
                row->cls = ST_RENAMED;
            }
            row->fixed = 0; done++;
        }
        mapLoad(); loadDbEntries(); storeExportIdSnapshot();
        char msg[128];
        snprintf(msg, sizeof(msg), "已批量撤销 %d 条更换,计数已刷新", done);
        dbNote(msg);
        stxHaptic(0);
        stxAfterOp();
    });
}
static void stxBatchUndoIgnore(void) {
    if (g_stRunning) { dbNote(STALE_NAME "正在进行"); return; }
    int n = stIgnoreCount();
    if (n == 0) { dbNote("忽略名单是空的"); return; }
    char body[224];
    snprintf(body, sizeof(body), "清空忽略/白名单共 %d 条?这些条目下次"
             "扫描将重新校验,失效的会重新报出。", n);
    dbDialogShow("批量撤销忽略", body, "全部恢复", "取消", 1, ^(int r) {
        if (!r) return;
        if (storeReady()) ids_kv_delete(g_store, STX_NS, "ignore");
        for (int i = 0; i < g_stN; i++)
            if (g_stRows[i].cls == ST_SKIP_IGNORED)
                g_stRows[i].cls = ST_GONE;
        dbNote("已恢复全部忽略,计数已刷新");
        stxAfterOp();
    });
}

/* ---- 脱敏:ID 只留首段与尾字,名字只留首字 ---- */
static void stxMaskBid(const char *bid, char *out, size_t cap) {
    if (!bid || !bid[0]) { snprintf(out, cap, "***"); return; }
    const char *dot = strchr(bid, '.');
    size_t bl = strlen(bid);
    if (dot && dot != bid)
        snprintf(out, cap, "%.*s.***%c", (int)(dot - bid), bid, bid[bl - 1]);
    else snprintf(out, cap, "%c***%c", bid[0], bl > 1 ? bid[bl - 1] : '*');
}
static void stxMaskName(const char *name, char *out, size_t cap) {
    if (!name || !name[0]) { snprintf(out, cap, "***"); return; }
    char first[8]; stFirstLetter(name, name, first, sizeof(first));
    snprintf(out, cap, "%s***", first);
}

/* ---- 导出文本构建:名单 / 多设备包(ID库+名单) / 扫描结果 ---- */
typedef struct { char *buf; size_t len, cap; int bad; } StxDyn;
static void stxDynAdd(StxDyn *d, const char *s) {
    if (d->bad || !s) return;
    size_t n = strlen(s);
    if (d->len + n + 1 > d->cap) {
        size_t nc = d->cap ? d->cap : 65536;
        while (nc < d->len + n + 1) nc *= 2;
        if (nc > 33554432) { d->bad = 1; return; }   /* 32MB 上限防爆 */
        char *nb = (char *)realloc(d->buf, nc);
        if (!nb) { d->bad = 1; return; }
        d->buf = nb; d->cap = nc;
    }
    memcpy(d->buf + d->len, s, n); d->len += n; d->buf[d->len] = 0;
}
static int stxExportIdCb(void *ctx, const IDSIdEntry *r,
                         long long c, long long u) {
    (void)c; (void)u;
    StxDyn *d = (StxDyn *)ctx;
    char line[1024], in[96], sn[96], dv[96], sr[48];
    stCleanField(in, sizeof(in), r->input_name);
    stCleanField(sn, sizeof(sn), r->store_name);
    stCleanField(dv, sizeof(dv), r->developer);
    stCleanField(sr, sizeof(sr), r->source);
    if (stxOptDesens()) {
        char mb[200], mn[64];
        stxMaskBid(r->bundle_id, mb, sizeof(mb));
        stxMaskName(sn[0] ? sn : in, mn, sizeof(mn));
        snprintf(line, sizeof(line), "%s\t%s\t%s\t%s\t***\t%s\t-1\t%s\n",
                 mb, r->region, mn, mn, r->version, sr);
    } else {
        snprintf(line, sizeof(line), "%s\t%s\t%s\t%s\t%s\t%s\t%.3f\t%s\n",
                 r->bundle_id, r->region, in, sn, dv, r->version,
                 r->score, sr);
    }
    stxDynAdd(d, line);
    return d->bad ? 1 : 0;
}
static char *stxBuildBundle(void) {   /* 调用方 free */
    StxDyn d; memset(&d, 0, sizeof(d));
    char head[512];
    snprintf(head, sizeof(head),
        "# IDIconStudio " STALE_NAME "多设备包 v1%s\n"
        "# 导出时间 %lld · 含 ID 库与忽略/白名单\n"
        "# 图标版权归各应用开发者所有,本包仅供个人备份/多设备同步,"
        "请勿商用或公开分发图标。\n"
        "[ID]\n", stxOptDesens() ? "(脱敏版,仅查看不可导入恢复)" : "",
        (long long)time(NULL));
    stxDynAdd(&d, head);
    if (storeReady()) ids_id_list(g_store, stxExportIdCb, &d);
    stxDynAdd(&d, "[IGNORE]\n");
    int n = 0;
    char (*list)[160] = stxIgnoreListDyn(0, &n);   /* 名单超限不截断导出 */
    if (!list) { free(d.buf); return NULL; }
    for (int i = 0; i < n; i++) {
        char line[220];
        if (stxOptDesens()) {
            char mb[200]; stxMaskBid(list[i], mb, sizeof(mb));
            snprintf(line, sizeof(line), "%s\n", mb);
        } else snprintf(line, sizeof(line), "%s\n", list[i]);
        stxDynAdd(&d, line);
    }
    free(list);
    stxDynAdd(&d, "[END]\n");
    if (d.bad) { free(d.buf); return NULL; }
    return d.buf;
}
static char *stxBuildIgnoreText(void) {
    StxDyn d; memset(&d, 0, sizeof(d));
    stxDynAdd(&d, "# IDIconStudio 忽略/白名单 v1\n[IGNORE]\n");
    int n = 0;
    char (*list)[160] = stxIgnoreListDyn(0, &n);
    if (!list) { free(d.buf); return NULL; }
    for (int i = 0; i < n; i++) {
        char line[220];
        if (stxOptDesens()) {
            char mb[200]; stxMaskBid(list[i], mb, sizeof(mb));
            snprintf(line, sizeof(line), "%s\n", mb);
        } else snprintf(line, sizeof(line), "%s\n", list[i]);
        stxDynAdd(&d, line);
    }
    free(list);
    stxDynAdd(&d, "[END]\n");
    if (d.bad) { free(d.buf); return NULL; }
    return d.buf;
}
/* 分享提醒+版权提示:确认后才复制/分享,防误发完整 ID 库 */
static void stxShareGuard(const char *what, void (^go)(void)) {
    char body[512];
    snprintf(body, sizeof(body),
        "即将导出%s%s。%s\n"
        "图标版权归各应用开发者所有,导出内容仅供个人备份/核对,"
        "请勿商用或公开分发图标。确认接收方无误再继续。",
        what, stxOptDesens() ? "(已脱敏)" : "(未脱敏,含完整 Bundle ID)",
        stxOptDesens() ? "脱敏版只能查看,不能导入恢复。"
                       : "未脱敏版可导入另一台设备恢复,也等于公开你的 ID 库。");
    dbDialogShow("导出提醒", body, "继续导出", "取消", 0, ^(int r) {
        if (r && go) go();
    });
}
static void stxCopyText(const char *txt, const char *okMsg) {
    if (!txt) { showNotice("导出失败", "内容构建失败(可能条目过多)。", 0); return; }
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    if (pb) v1(pb, "setString:", ns(txt));
    dbNote(okMsg);
}
static void stxShareTextFile(const char *txt, const char *fileName) {
    if (!txt) { showNotice("导出失败", "内容构建失败(可能条目过多)。", 0); return; }
    if (!g_exportsDir[0])
        snprintf(g_exportsDir, sizeof(g_exportsDir), "%s/Documents/exports", g_root);
    mkdir(g_exportsDir, 0755);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/%s", g_exportsDir, fileName);
    if (!storeWriteAtomic(path, txt, strlen(txt))) {
        showNotice("导出失败", "文件写入失败。", 0);
        return;
    }
    id_t paths[1] = { ns(path) };
    discSharePaths(paths, 1);   /* 18 模块系统分享面板 */
}

/* ---- 导入:多设备包/名单(剪贴板或文件),合并导入不删现有 ---- */
static int stxBidImportable(const char *bid) {
    if (!bid || !bid[0] || strlen(bid) >= 160) return 0;
    if (strstr(bid, "***")) return 0;          /* 脱敏版不可导入 */
    return stBidWellFormed(bid) || bidValidLoose(bid);
}
/* 区服原文接受:非五区/未知区服(kr/gb/unknown/en-US/sys等)合法
   字符串原样保留,不改写不丢弃;只拒非法形态(超7字节下游region[8]
   会截断改写、空白/控制/标点垃圾)。空串=未标注,照常接受。 */
static int stxRegionImportable(const char *r) {
    if (!r) return 0;
    size_t n = strlen(r);
    if (n > 7) return 0;
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)r[i];
        int okc = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '-' || c == '_' || c >= 0x80;
        if (!okc) return 0;
    }
    return 1;
}
extern double strtod(const char *, char **);
/* score严格解析:整段须为合法数且在0..1(或-1未知);解析失败/尾随
   垃圾/越界一律-1,upsert对score<0不覆盖已有值(atof失败回0会把
   原匹配度冲成0)。 */
static double stxScoreImport(const char *s) {
    if (!s || !s[0]) return -1;
    char *end = NULL;
    double v = strtod(s, &end);
    if (end == s) return -1;
    while (*end == ' ' || *end == '\t' || *end == '\r') end++;
    if (*end) return -1;
    if (v == -1) return -1;
    return (v >= 0 && v <= 1) ? v : -1;   /* NaN/inf/越界也落-1 */
}
static void stxImportText(const char *txt, const char *srcName) {
    if (!txt || !txt[0]) {
        showNotice("导入失败", "没有可导入内容(剪贴板为空或文件为空)。", 0);
        return;
    }
    if (strstr(txt, "脱敏版")) {
        showNotice("导入失败", "这是脱敏版导出,只能查看,不能导入恢复。"
                   "请在原设备关闭脱敏后重新导出。", 2);
        return;
    }
    if (!storeReady()) {
        showNotice("导入失败", "ID 库仓储不可用。", 0);
        return;
    }
    /* 先数一遍再确认,防误粘贴整库 */
    int idLines = 0, igLines = 0, section = 0;
    {
        char *copy = strdup(txt); if (!copy) return;
        char *p = copy;
        while (*p) {
            char *eol = strchr(p, '\n'); if (eol) *eol = 0;
            if (!strcmp(p, "[ID]")) section = 1;
            else if (!strcmp(p, "[IGNORE]")) section = 2;
            else if (!strcmp(p, "[END]")) section = 0;
            else if (p[0] && p[0] != '#') {
                if (section == 1) idLines++;
                else if (section == 2) igLines++;
                else if (stxBidImportable(p)) igLines++; /* 纯名单逐行 */
            }
            if (!eol) break; p = eol + 1;
        }
        free(copy);
    }
    if (idLines == 0 && igLines == 0) {
        showNotice("导入失败", "没识别到 ID 库或名单内容,请确认是本应用"
                   "导出的多设备包/名单文本。", 0);
        return;
    }
    char *owned = strdup(txt);
    if (!owned) return;
    char body[320];
    snprintf(body, sizeof(body), "从%s合并导入:ID 库 %d 条、名单 %d 条。"
             "现有条目保留,同 ID 同区服以导入为准;导入前自动备份,可还原。",
             srcName, idLines, igLines);
    dbDialogShow("确认导入", body, "合并导入", "取消", 0, ^(int r) {
        if (!r) { free(owned); return; }
        if (!stBackupLib()) {
            free(owned);
            showNotice("导入未执行", "备份失败,未改动 ID 库。", 2);
            return;
        }
        int addedId = 0, addedIg = 0, skipped = 0, sec = 0;
        if (ids_store_begin(g_store) != 0) {
            free(owned);
            showNotice("导入失败", "仓储事务开启失败,未改动。", 0);
            return;
        }
        char *p = owned;
        while (*p) {
            char *eol = strchr(p, '\n'); if (eol) *eol = 0;
            size_t ll = strlen(p);
            if (ll && p[ll - 1] == '\r') p[ll - 1] = 0;
            if (!strcmp(p, "[ID]")) sec = 1;
            else if (!strcmp(p, "[IGNORE]")) sec = 2;
            else if (!strcmp(p, "[END]")) sec = 0;
            else if (p[0] && p[0] != '#') {
                if (sec == 1) {
                    char *f[8]; int fc = stSplit(p, f, 8);
                    if (fc >= 2 && stxBidImportable(f[0]) &&
                        stxRegionImportable(f[1])) {
                        IDSIdEntry e; memset(&e, 0, sizeof(e));
                        e.bundle_id = f[0]; e.region = f[1];   /* 区服原文保留 */
                        e.input_name = fc > 2 ? f[2] : "";
                        e.store_name = fc > 3 ? f[3] : "";
                        e.developer = fc > 4 ? f[4] : "";
                        e.version = fc > 5 ? f[5] : "";
                        e.score = fc > 6 ? stxScoreImport(f[6]) : -1;
                        e.source = fc > 7 ? f[7] : "多设备导入";
                        if (ids_id_upsert(g_store, &e) == 0) addedId++;
                        else skipped++;
                    } else skipped++;
                } else if (sec == 2 || stxBidImportable(p)) {
                    /* 名单行可能带 tab 附加列,只取首列 */
                    char *tab = strchr(p, '\t'); if (tab) *tab = 0;
                    if (stxBidImportable(p)) {
                        if (!stIgnoredHas(p)) {
                            /* 事务内直接拼名单 KV,避免逐条读改写 */
                            long len = 0;
                            char *old = storeKvGet(STX_NS, "ignore", &len);
                            size_t cap = (size_t)(len > 0 ? len : 0) + 200;
                            char *buf = (char *)malloc(cap);
                            if (buf) {
                                size_t w = old && len > 0
                                    ? (size_t)snprintf(buf, cap, "%s", old) : 0;
                                w += (size_t)snprintf(buf + w, cap - w,
                                                      "%s\n", p);
                                if (ids_kv_set(g_store, STX_NS, "ignore",
                                               buf, (unsigned long)w) == 0)
                                    addedIg++;
                                else skipped++;
                                free(buf);
                            } else skipped++;
                            free(old);
                        }
                    } else skipped++;
                }
            }
            if (!eol) break; p = eol + 1;
        }
        free(owned);
        if (ids_store_commit(g_store) != 0) {
            ids_store_rollback(g_store);
            showNotice("导入失败", "写入失败已回滚,ID 库未改动。", 0);
            return;
        }
        loadDbEntries(); storeExportIdSnapshot();
        /* 名单导入后同步当前结果分类,计数即时刷新 */
        for (int i = 0; i < g_stN; i++)
            if ((g_stRows[i].cls == ST_GONE ||
                 g_stRows[i].cls == ST_UNKNOWN) &&
                stIgnoredHas(g_stRows[i].bid))
                g_stRows[i].cls = ST_SKIP_IGNORED;
        char msg[192];
        snprintf(msg, sizeof(msg), "导入完成:ID %d 条、名单 %d 条,"
                 "跳过 %d 条无效行", addedId, addedIg, skipped);
        showNotice("导入完成", msg, 1);
        stxHaptic(0);
        stxAfterOp();
    });
}
static void stxImportClipboard(void) {
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    id_t s = pb ? m0(pb, "string") : NULL;
    const char *txt = s ? utf8(s) : NULL;
    stxImportText(txt, "剪贴板");
}
static id_t g_stxPicker;
static void stxImportLaunch(void) {
    static const char *const kTypes[] = {
        "public.plain-text", "public.text", "public.data" };
    id_t picker = ceDocPicker(kTypes, 3);
    if (!picker) {
        showNotice("导入失败", "文件选择器创建失败。", 0);
        return;
    }
    g_pickMode = 10;   /* H10:15 模块分发到 stxImportPickedURL */
    v1(picker, "setDelegate:", g_actionTarget);
    vBool(picker, "setAllowsMultipleSelection:", 0);
    if (g_stxPicker) v0(g_stxPicker, "release");
    g_stxPicker = picker; v0(g_stxPicker, "retain");
    id_t host = dbRootVC();
    if (!host) {
        g_pickMode = 0;
        v0(g_stxPicker, "release"); g_stxPicker = NULL;
        showNotice("导入失败", "没有活动窗口,文件选择器弹不出来。", 0);
        return;
    }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:"))
            v1(pop, "setSourceView:", m0(host, "view"));
    }
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
}
static void stxImportPickedURL(id_t url) {
    if (g_stxPicker) { v0(g_stxPicker, "release"); g_stxPicker = NULL; }
    if (!url) { dbNote("已取消导入"); return; }
    id_t pathObj = respondsTo(url, "path") ? m0(url, "path") : NULL;
    const char *path = pathObj ? utf8(pathObj) : NULL;
    if (!path || !path[0]) {
        showNotice("导入失败", "选中的文件读不到路径。", 0);
        return;
    }
    long len = 0; int missing = 0;
    char *txt = storeReadWhole(path, &len, &missing);
    if (!txt || len <= 0) {
        free(txt);
        showNotice("导入失败", "文件为空或读取失败。", 0);
        return;
    }
    stxImportText(txt, "文件");
    free(txt);
}

/* ---- 展开网格搜索:关键词过滤(H6 接入网格)+ extras 内结果列表 ---- */
static char g_stxGridQuery[128];
static int stxGridMatch(int idx) {
    if (!g_stxGridQuery[0]) return 1;
    if (idx < 0 || idx >= g_stN) return 0;
    StaleRow *r = &g_stRows[idx];
    return strcasestr(r->name, g_stxGridQuery) != NULL ||
           strcasestr(r->bid, g_stxGridQuery) != NULL ||
           strcasestr(r->newBid, g_stxGridQuery) != NULL;
}
static const char *stxGridQuerySuffix(void) {
    static char buf[160];
    if (!g_stxGridQuery[0]) return "";
    snprintf(buf, sizeof(buf), " · 搜索「%s」", g_stxGridQuery);
    return buf;
}
static int stxClearGridQueryForScan(void) {
    int had = g_stxGridQuery[0] != 0;
    g_stxGridQuery[0] = 0;
    g_stxSearchN = 0;
    return had;
}
static int g_stxSearchIdx[200];   /* g_stxSearchN 前置声明在文件头 */
static id_t g_stxSearchField;
static void stxRunSearch(const char *q) {   /* 搜索唯一入口:面板内输入框 */
    snprintf(g_stxGridQuery, sizeof(g_stxGridQuery), "%s", q ? q : "");
    g_stxSearchN = 0;
    for (int i = 0; i < g_stN && g_stxSearchN < 200; i++)
        if (stxGridMatch(i)) g_stxSearchIdx[g_stxSearchN++] = i;
    dismissKeyboard();
    if (g_stxGridQuery[0]) {
        char msg[192];
        snprintf(msg, sizeof(msg), "搜索「%s」命中 %d 条",
                 g_stxGridQuery, g_stxSearchN);
        dbNote(msg);
    } else dbNote("搜索已清除");
    stRender();            /* 展开网格同步过滤 */
    stxRefreshIfOpen();
}

/* ---- 长名完整查看:全名/ID 可选中复制,不截断 ---- */
static id_t g_stxDetailPanel;
static int g_stxDetailIdx = -1;   /* 详情行号:复制钮用固定tag,不把行号编进tag段 */
static void stxCloseDetail(void) {
    if (!g_stxDetailPanel) return;
    id_t p = g_stxDetailPanel; g_stxDetailPanel = NULL; g_stxDetailIdx = -1;
    stLiquidClose(p);   /* 子页关闭液态蒙版收回按钮 stale.liquidclose */
}
static void stxShowRowDetail(int idx) {
    if (idx < 0 || idx >= g_stN) return;
    stxCloseDetail();
    StaleRow *r = &g_stRows[idx];
    id_t card = stSinglePage(0, 0, stxCardTint());   /* 子页同统一展开卡框 */
    if (!card) return;
    CGRect_t cf = frameOf(card);
    double W = cf.size.w, H = cf.size.h, cw = W, ch = H;
    g_stxDetailPanel = card; g_stxDetailIdx = idx;
    newLabel(card, 20, 14, cw - 96, 28, "应用详情",
             stxFS(20), 0.40, stxInk());
    id_t close = btnGhost("❌", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭应用详情"));
    newTap(close, "doMuse:", 2559);
    v1(card, "addSubview:", close);
    char body[1600];
    snprintf(body, sizeof(body),
        "%s\n\n状态:%s\nBundle ID:%s\n区服:%s%s%s%s%s%s\n\n"
        "图标版权归该应用开发者所有,本应用仅显示名称与 ID 供核对。",
        r->name[0] ? r->name : r->bid, stxBadgeText(r->cls), r->bid,
        stRegionName(r->region),
        r->newName[0] ? "\n商店新名:" : "", r->newName,
        r->newBid[0] ? "\n新 Bundle ID:" : "", r->newBid,
        r->minOs[0] ? "\n最低系统 iOS " : "");
    if (r->minOs[0]) {
        size_t w = strlen(body);
        snprintf(body + w, sizeof(body) - w, "%s", r->minOs);
    }
    id_t tv = initFrame(C("UITextView"), RECT(16, 112, cw - 32, ch - 112 - 12));   /* stale.topbtn 按钮顶部,正文铺满到底 */
    v1(tv, "setText:", ns(body));
    v1(tv, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:",
                           stxFS(14.5), 0.06));
    v1(tv, "setTextColor:", stxInk());
    v1(tv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(tv, "setEditable:", 0);
    vBool(tv, "setSelectable:", 1);      /* 长名长按可选中复制 */
    v1(card, "addSubview:", tv);
    id_t copy = btnPrimary("复制 Bundle ID", RECT(20, 56, cw - 40, 44),   /* stale.topbtn */
                           stxFS(16));
    dbRound(copy, CE_SMALL_RADIUS);
    /* 固定tag23999(段尾保留):旧22000+idx在idx>=2000时溢出进
       24000菜单段被误分发;行号走g_stxDetailIdx */
    newTap(copy, "doMuse:", 23999);
    v1(card, "addSubview:", copy);
    stLiquidOpen(card, W, H);   /* 建完再展开 stale.perf3 */
}   /* 单控件已展开,无拼接件 stale.single */

/* ---- extras 面板重做(2026-12-25 用户逐条):高度收紧四角圆角完整,
   顶部页签分段(说明/批量/搜索/名单/设置)一屏一组不滚动,每项
   SF Symbol 图标+文字,功能差异化排版;冗余合并见 stx.dedup ---- */
static double g_stxY, g_stxCW, g_stxContentH;
static int g_stxTab;   /* 0说明 1批量 2搜索 3名单 4设置 */
#define STX_TAB_TAG0 2560
/* 页签常驻 stx.tabslide:轨道+指示胶囊+按钮只建一次跨重建保留,
   切换时指示胶囊弹簧滑到新页签;按钮透明无玻璃,只留轨道一层
   玻璃,去掉轨道+按钮双层玻璃重复 stx.tabnodup */
static id_t g_stxTabTrack, g_stxTabInd, g_stxTabBtns[5];
static int g_stxTabPrev = -1, g_stxTabFade;
static double stxRowH(void) { return stxFontScale() > 1.15 ? 48.0 : 44.0; }
/* 选中/主按钮高光 stx.selgrad:prominentGlass 深蓝底上叠顶部玻璃
   高光渐变(白38%→透明),只作 layer 子层在标题之下,不加手动白边 */
static void stxPrimaryHighlight(id_t b, double w, double h) {
    id_t gcls = K("CAGradientLayer");
    id_t layer = b ? m0(b, "layer") : NULL;
    if (!gcls || !layer || !respondsTo(layer, "insertSublayer:atIndex:")) return;
    id_t g = m0(gcls, "layer");
    if (!g) return;
    vR(g, "setFrame:", RECT(0, 0, w, h));
    mD(g, "setCornerRadius:", h / 2.0);
    vBool(g, "setMasksToBounds:", 1);
    id_t cols[2];
    cols[0] = m0(rgbd(1.0, 1.0, 1.0, 0.38), "CGColor");
    cols[1] = m0(rgbd(1.0, 1.0, 1.0, 0.0), "CGColor");
    v1(g, "setColors:", arrOf(cols, 2));
    id_t locs[2]; locs[0] = numd(0.0); locs[1] = numd(0.55);
    v1(g, "setLocations:", arrOf(locs, 2));
    vPoint(g, "setStartPoint:", (CGPoint_t){0.5, 0.0});
    vPoint(g, "setEndPoint:", (CGPoint_t){0.5, 1.0});
    ((void (*)(id_t, SEL_T, id_t, unsigned int))objc_msgSend)(
        layer, S("insertSublayer:atIndex:"), g, 0);
}
static id_t stxIconBtn(const char *title, const char *sym, double x, double w,
                       long tag, int kind) {   /* kind 0次 1主(深蓝) 2危险红 3禁用(空状态) */
    double h = stxRowH();
    id_t b = kind == 1 ? btnPrimary(title, RECT(x, g_stxY, w, h), stxFS(14))
           : kind == 2 ? btnDanger(title, RECT(x, g_stxY, w, h), stxFS(14))
                       : btnGhost(title, RECT(x, g_stxY, w, h), stxFS(14));
    /* stx.glassbtn:真玻璃胶囊(系统 glass/prominentGlass 配置),
       圆角=半高不再小圆角压扁;图标文字同色(见 btnSetSymbol);
       按压走 makeFilledButton 已挂 doTapDown 弹簧缩放 ceAnim120 */
    dbRound(b, h / 2.0);
    if (sym) btnSetSymbol(b, sym, 14.5,
                          kind == 1 ? ceWhite() : kind == 2 ? ceRed() : ceAccent());
    if (kind == 1) stxPrimaryHighlight(b, w, h);
    if (kind == 3) {   /* 空状态死按钮:0 条禁用置灰,不假装可点 */
        vBool(b, "setEnabled:", 0);
        mD(b, "setAlpha:", 0.45);
    } else newTap(b, "doMuse:", tag);
    v1(g_stxContent, "addSubview:", b);
    return b;
}
static void stxBtnRow(const char *t, const char *sym, long tag, int kind) {
    stxIconBtn(t, sym, 0, g_stxCW, tag, kind);
    g_stxY += stxRowH() + 10;
}
static void stxBtnHalf(const char *t1, const char *s1, long tag1, int k1,
                       const char *t2, const char *s2, long tag2, int k2) {
    double w = (g_stxCW - 10) / 2.0;
    stxIconBtn(t1, s1, 0, w, tag1, k1);
    stxIconBtn(t2, s2, w + 10, w, tag2, k2);
    g_stxY += stxRowH() + 10;
}
/* 说明文字卡:图标+标题+正文,实底小圆角不采样 */
static void stxTextCard(const char *title, const char *sym, const char *text) {
    double bodyH = dbMeasureH(text, g_stxCW - 32, stxFS(12.5));
    double h = 34 + bodyH + 12;
    id_t box = initFrame(C("UIView"), RECT(0, g_stxY, g_stxCW, h));
    v1(box, "setBackgroundColor:",
       ceTint())   /* theme.dark */;
    dbRound(box, CE_SMALL_RADIUS);
    vBool(box, "setUserInteractionEnabled:", 0);
    v1(g_stxContent, "addSubview:", box);
    id_t iv = initFrame(C("UIImageView"), RECT(14, 10, 20, 20));
    id_t img = sfSymbol(sym, 15.0);
    if (img) v1(iv, "setImage:", img);
    v1(iv, "setTintColor:", ceAccent());
    v1Long(iv, "setContentMode:", 1);
    v1(box, "addSubview:", iv);
    id_t tl = newLabel(box, 40, 8, g_stxCW - 54, 22, title, stxFS(14), 0.36, stxInk());
    vBool(tl, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(tl, "setNumberOfLines:", 1);
    id_t bl = newLabel(box, 16, 34, g_stxCW - 32, bodyH, text, stxFS(12.5), 0.06, stxMuted());
    vBool(bl, "setAdjustsFontSizeToFitWidth:", 0);
    if (title && !strcmp(title, "扫描进度")) g_stxProgLab = bl; /* stale.animfix */
    g_stxY += h + 10;
}
/* 开关行:图标+文字+真 UISwitch */
static void stxSwitchRow(const char *label, const char *sym, int on, long tag) {
    double h = stxRowH() > 44.0 ? 42.0 : 36.0;   /* 设置页签一屏不滚动:8开关+并排钮+说明卡 */
    /* stx.switchchip:图标进真玻璃圆片(淡蓝染色),与页签/按钮同语言 */
    id_t chip = initFrame(C("UIView"), RECT(0, g_stxY + (h - 30) / 2.0, 30, 30));
    applyGlass(chip, 15.0, ceTint(), 0.10, 0, ceTint());
    vBool(chip, "setUserInteractionEnabled:", 0);
    v1(g_stxContent, "addSubview:", chip);
    id_t iv = initFrame(C("UIImageView"), RECT(4, 4, 22, 22));
    id_t img = sfSymbol(sym, 14.5);
    if (img) v1(iv, "setImage:", img);
    v1(iv, "setTintColor:", ceAccent());
    v1Long(iv, "setContentMode:", 1);
    vBool(iv, "setUserInteractionEnabled:", 0);
    v1(chip, "addSubview:", iv);
    id_t l = newLabel(g_stxContent, 40, g_stxY + (h - 24) / 2.0,
                      g_stxCW - 40 - 64, 24, label, stxFS(14), 0.20, stxInk());
    vBool(l, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(l, "setNumberOfLines:", 1);
    id_t sw = initFrame(C("UISwitch"), RECT(g_stxCW - 54, g_stxY + (h - 31) / 2.0, 51, 31));
    if (respondsTo(sw, "setOn:animated:"))
        ((void (*)(id_t, SEL_T, int, int))objc_msgSend)(sw, S("setOn:animated:"), on, 0);
    if (respondsTo(sw, "setOnTintColor:")) v1(sw, "setOnTintColor:", cePrimaryBlue());
    mLong(sw, "setTag:", tag);
    if (g_actionTarget)
        vTarget(sw, "addTarget:action:forControlEvents:", g_actionTarget,
                S("doMuse:"), 4096UL);   /* UIControlEventValueChanged */
    v1(sw, "setAccessibilityLabel:", ns(label));
    v1(g_stxContent, "addSubview:", sw);
    g_stxY += h + 2;
}
static void stxRenderTabBar(void) {
    static const char *titles[5] = { "说明", "批量", "搜索", "名单", "设置" };
    static const char *syms[5] = { "info.circle", "rectangle.stack",
        "magnifyingglass", "list.bullet", "gearshape" };
    double tw = (g_stxCW - 4 * 6) / 5.0, th = stxRowH();
    if (!g_stxTabTrack) {
        g_stxTabTrack = initFrame(C("UIView"), RECT(-4, -4, g_stxCW + 8, th + 8));
        v0(g_stxTabTrack, "retain");
        /* stx.tabtrack:唯一一层真玻璃轨道 stx.tabnodup */
        applyGlassUnified(g_stxTabTrack, (th + 8) / 2.0);   /* ai.db102 页签轨道照工具栏容器玻璃 */
        vBool(g_stxTabTrack, "setUserInteractionEnabled:", 0);
        g_stxTabInd = initFrame(C("UIView"),
            RECT(4 + g_stxTab * (tw + 6), 4, tw, th));
        v0(g_stxTabInd, "retain");
        applyGlass(g_stxTabInd, th / 2.0, cePrimaryBlue(), CE_TOOL_GLASS_OVERLAY, 1, cePrimaryBlue());   /* ai.db102 页签选中指示照工具栏染色玻璃,不再实心块 */
        dbRound(g_stxTabInd, th / 2.0);
        vBool(g_stxTabInd, "setUserInteractionEnabled:", 0);
        stxPrimaryHighlight(g_stxTabInd, tw, th);
        v1(g_stxTabTrack, "addSubview:", g_stxTabInd);
        for (int i = 0; i < 5; i++) {
            id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
            v0(b, "retain");
            mCN(b, "setTitle:forState:", ns(titles[i]), 0);
            id_t im = sfSymbol(syms[i], 14.5);
            if (im) mCN(b, "setImage:forState:", im, 0);
            UIEdgeInsets_t ii = {0, -3, 0, 3}, ti = {0, 3, 0, -3};
            vEdge(b, "setImageEdgeInsets:", ii);
            vEdge(b, "setTitleEdgeInsets:", ti);
            id_t lbl = m0(b, "titleLabel");
            if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"),
                "systemFontOfSize:weight:", stxFS(14), 0.30));
            v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
                vTarget(b, "addTarget:action:forControlEvents:",
                        g_actionTarget, S("doTapDown:"), 1UL);
            newTap(b, "doMuse:", STX_TAB_TAG0 + i);
            g_stxTabBtns[i] = b;
        }
    }
    vR(g_stxTabTrack, "setFrame:", RECT(-4, -4, g_stxCW + 8, th + 8));
    v1(g_stxContent, "addSubview:", g_stxTabTrack);
    CGRect_t indTo = RECT(4 + g_stxTab * (tw + 6), 4, tw, th);
    if (g_stxTabPrev >= 0 && g_stxTabPrev != g_stxTab) {
        /* 指示胶囊弹簧滑动 stx.tabslide stale.animfix:不重置到旧页签位,
           animFrameEase 从 presentationLayer 当前呈现位起滑,连点不跳回 */
        animFrameEase(g_stxTabInd, indTo, CE_TOOL_PAGE, 0);   /* ai.db102 页签指示滑动照工具栏切页参数 */
    } else vR(g_stxTabInd, "setFrame:", indTo);
    for (int i = 0; i < 5; i++) {
        id_t b = g_stxTabBtns[i];
        vR(b, "setFrame:", RECT(i * (tw + 6), 0, tw, th));
        id_t col = i == g_stxTab ? ceWhite() : ceAccent();
        mCN(b, "setTitleColor:forState:", col, 0);
        v1(b, "setTintColor:", col);
        id_t iv = m0(b, "imageView");
        if (iv) v1(iv, "setTintColor:", col);
        v1(g_stxContent, "addSubview:", b);
        /* stale.animfix 页签文字色即时切换,只淡内容区防重影 */
    }
    g_stxTabPrev = -1;
    g_stxY = 54;   /* 页内容从页签下方开始 */
}
static void stxRenderExtras(void) {
    if (!g_stxPanel || !g_stxContent || !g_stxCard) return;
    CGRect_t cf = frameOf(g_stxCard);
    double cw = cf.size.w, ch = cf.size.h;   /* 子页同统一展开卡框,不改框 */
    v1(g_stxCard, "setBackgroundColor:", stxCardTint());
    dbRound(g_stxCard, CE_MODAL_RADIUS);
    vBool(g_stxCard, "setClipsToBounds:", 1);
    g_stxCW = cw - 32;
    g_stxContentH = ch - 100;
    vR(g_stxContent, "setFrame:", RECT(16, 88, g_stxCW, g_stxContentH));
    char hint[384]; stxStateHint(hint, sizeof(hint));
    if (g_stxSub) {
        vR(g_stxSub, "setFrame:", RECT(20, 50, cw - 40, 30));
        v1(g_stxSub, "setText:", ns(hint));
        v1(g_stxSub, "setTextColor:", stxMuted());
        v1(g_stxSub, "setFont:", mDD(K("UIFont"),
            "systemFontOfSize:weight:", stxFS(12.5), 0.06));
    }
    /* 清空内容重建(页签切换/操作后计数刷新走这里,一屏一组不滚动) */
    id_t subs = m0(g_stxContent, "subviews");
    if (subs) {
        unsigned long n = countOf(subs);
        id_t *rm = (id_t *)malloc(sizeof(id_t) * (n ? n : 1));
        if (rm) {
            for (unsigned long i = 0; i < n; i++) rm[i] = atIndex(subs, i);
            for (unsigned long i = 0; i < n; i++) v0(rm[i], "removeFromSuperview");
            free(rm);
        }
    }
    g_stxSearchField = NULL; g_stxProgLab = NULL;
    stxRenderTabBar();   /* stx.tabslide 常驻页签+滑动指示 */
    int ok, gone, ren, newid, unk, fx, skip;
    stCounts(&ok, &gone, &ren, &newid, &unk, &fx, &skip);
    (void)ok;
    if (g_stxTab == 0) {   /* ---- 说明 ---- */
        stxTextCard("增量与全量", "arrow.triangle.2.circlepath", stxModeHintText());
        { char est[256]; stxEstimateText(est, sizeof(est));
          stxTextCard("预计耗时", "clock", est); }
        if (g_stRunning) {
            char p[320], prog[256];
            stxProgressText(prog, sizeof(prog));   /* stale.eta 同主面板 */
            snprintf(p, sizeof(p), "%s · 取消后半程结果会保留", prog);
            stxTextCard("扫描进度", "waveform.path.ecg", p);
        }
        if (stxHasPartial())
            stxBtnHalf("恢复半程结果", "arrow.uturn.backward", 2552, 1,
                       "丢弃半程结果", "trash", 2553, 2);
        { char hist[1600]; stxHistText(hist, sizeof(hist));
          stxTextCard("扫描历史对比", "chart.bar", hist); }
        { StxHist hs[1]; int hn = stxHistLoad(hs, 1);
          stxBtnRow("查看完整历史", "clock.arrow.circlepath", 2551,
                    hn > 0 ? 0 : 3); }
    } else if (g_stxTab == 1) {   /* ---- 批量(带条数,危险红字) ---- */
        char t[220];
        snprintf(t, sizeof(t), "✕失效 %d · ?查不到 %d · ↻已更换 %d · 名单 %d 条。"
                 "忽略失效在主面板,此处不重复。", gone, unk, fx, stIgnoreCount());
        stxTextCard("当前计数", "number.circle", t);
        char b1[96], b2[96], b3[96];
        snprintf(b1, sizeof(b1), "批量确认查不到（%d）", unk);
        snprintf(b2, sizeof(b2), "批量撤销更换（%d）", fx);
        snprintf(b3, sizeof(b3), "批量撤销忽略（%d）", stIgnoreCount());
        stxBtnRow(b1, "checkmark.shield", 2532, unk > 0 ? 1 : 3);
        stxBtnRow(b2, "arrow.uturn.backward", 2533, fx > 0 ? 2 : 3);
        stxBtnRow(b3, "eye", 2534, stIgnoreCount() > 0 ? 2 : 3);
        stxTextCard("说明", "info.circle",
            "批量确认把查不到/非商店条目加入白名单后续跳过;撤销类操作"
            "执行前二次确认并自动备份,结果明示条数。");
    } else if (g_stxTab == 2) {   /* ---- 搜索(带输入框) ---- */
        id_t f = initFrame(C("UITextField"), RECT(0, g_stxY, g_stxCW - 92, 44));
        v1(f, "setPlaceholder:", ns("名称或 Bundle ID"));
        if (g_stxGridQuery[0]) v1(f, "setText:", ns(g_stxGridQuery));
        v1Long(f, "setBorderStyle:", 0);
        v1(f, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", stxFS(14), 0.06));
        v1(f, "setTextColor:", stxInk());
        v1Long(f, "setAutocapitalizationType:", 0);
        v1Long(f, "setAutocorrectionType:", 1);
        v1Long(f, "setClearButtonMode:", 3);
        v1Long(f, "setReturnKeyType:", 6);
        glassField(f, CE_SMALL_RADIUS);
        dbRound(f, CE_SMALL_RADIUS);
        id_t pad = initFrame(C("UIView"), RECT(0, 0, 12, 44));
        v1(f, "setLeftView:", pad);
        v1Long(f, "setLeftViewMode:", 3);
        v1(g_stxContent, "addSubview:", f);
        g_stxSearchField = f;
        stxIconBtn("搜索", "magnifyingglass", g_stxCW - 82, 82, 2549,
                   (g_stN > 0 || g_stxGridQuery[0]) ? 1 : 3);
        g_stxY += 54;
        if (g_stxGridQuery[0]) {
            char t[256];
            snprintf(t, sizeof(t), "「%s」命中 %d 条,展开分类网格同步过滤,"
                     "点条目看完整长名。", g_stxGridQuery, g_stxSearchN);
            stxTextCard("搜索结果", "magnifyingglass", t);
        } else {
            stxTextCard("搜索扫描结果", "magnifyingglass",
                "按名称或 Bundle ID 搜索,留空点搜索清除过滤。");
        }
        int maxRows = (int)((g_stxContentH - g_stxY - 54) / (stxRowH() + 8));
        if (maxRows < 0) maxRows = 0;
        int show = g_stxSearchN < maxRows ? g_stxSearchN : maxRows;
        if (show > 200) show = 200;   /* g_stxSearchIdx容量界检 */
        for (int i = 0; i < show; i++) {
            int idx = g_stxSearchIdx[i];
            if (idx < 0 || idx >= g_stN) continue;
            char t[320];
            snprintf(t, sizeof(t), "%s %s", stxBadgeText(g_stRows[idx].cls),
                     g_stRows[idx].name[0] ? g_stRows[idx].name
                                           : g_stRows[idx].bid);
            /* tag编码命中位置i(<=199)不编码全局行号idx:旧22000+idx
               在idx>=2000时溢出进24000菜单段;处理端经g_stxSearchIdx还原 */
            stxIconBtn(t, "app.badge", 0, g_stxCW, 22000 + i, 0);
            g_stxY += stxRowH() + 8;
        }
        if (g_stxSearchN > show) {
            char t[128];
            snprintf(t, sizeof(t), "仅显示前 %d 条,其余 %d 条在展开网格里看。",
                     show, g_stxSearchN - show);
            stxTextCard("更多结果", "ellipsis.circle", t);
        }
    } else if (g_stxTab == 3) {   /* ---- 名单(列表式) ---- */
        static char list[4096][160];   /* 只显示首屏行,计数认真实总数 */
        int n = stxIgnoreList(list, 4096);
        int total = stxIgnoreTotal();
        char t[192];
        snprintf(t, sizeof(t), "共 %d 条:忽略的失效与手动确认的非商店应用"
                 "都在此名单,扫描时跳过。", total);
        stxTextCard("忽略 / 白名单", "list.bullet", t);
        int maxRows = (int)((g_stxContentH - g_stxY - 3 * (stxRowH() + 10)) / (stxRowH() + 8));
        if (maxRows < 0) maxRows = 0;
        int show = n < maxRows ? n : maxRows;
        for (int i = 0; i < show; i++) {
            id_t iv = initFrame(C("UIImageView"),
                                RECT(2, g_stxY + (stxRowH() - 20) / 2.0, 20, 20));
            id_t img = sfSymbol("minus.circle", 15.0);
            if (img) v1(iv, "setImage:", img);
            v1(iv, "setTintColor:", ceMuted());
            v1Long(iv, "setContentMode:", 1);
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(g_stxContent, "addSubview:", iv);
            id_t l = newLabel(g_stxContent, 30, g_stxY + (stxRowH() - 22) / 2.0,
                              g_stxCW - 30 - 92, 22, list[i], stxFS(13), 0.06, stxInk());
            vBool(l, "setAdjustsFontSizeToFitWidth:", 0);
            v1Long(l, "setNumberOfLines:", 1);
            stxIconBtn("移除", "trash", g_stxCW - 82, 82, 20000 + i, 2);
            g_stxY += stxRowH() + 8;
        }
        if (total > show) {
            char t2[128];
            snprintf(t2, sizeof(t2), "仅显示前 %d 条,其余 %d 条导出查看"
                     "或在批量页撤销忽略。", show, total - show);
            stxTextCard("更多条目", "ellipsis.circle", t2);
        }
        /* 冗余合并 stx.dedup:名单导出/导入各只留一个入口,点开选方式 */
        stxBtnHalf("手动添加名单", "plus.circle", 2535, 0,
                   "导出名单", "square.and.arrow.up", 2536, n > 0 ? 0 : 3);
        stxBtnHalf("导入名单 / 包", "square.and.arrow.down", 2537, 0,
                   "导出多设备包", "shippingbox", 2539,
                   (g_dbN > 0 || n > 0) ? 1 : 3);
    } else {   /* ---- 设置(开关行) ---- */
        /* 公开查询/4G图标/清理原只藏在跳过行菜单,现进设置页签明处 */
        stxSwitchRow("公开查询佐证（只发 Bundle ID）", "magnifyingglass.circle",
                     stKvFlag("public_query", 0) /* 默认关,与35b一致 */, 2554);
        stxSwitchRow("4G 下载图标", "antenna.radiowaves.left.and.right",
                     stKvFlag("cellular_icon", 1), 2555);
        stxSwitchRow("导出脱敏（仅查看）", "eye.slash", stxOptDesens(), 2543);
        stxSwitchRow("定时自动扫描", "timer", stxOptAuto(), 2544);
        { char t[96];
          snprintf(t, sizeof(t), "间隔：%d 天", stxAutoDays());
          stxBtnHalf(t, "calendar", 2545, 0,
                     "清理修复缓存", "trash", 2556, 0); }
        stxSwitchRow("失效本地通知", "bell", stxOptNotify(), 2546);
        stxSwitchRow("扫描完成震动", "iphone.radiowaves.left.and.right",
                     stxOptHaptic(), 2547);
        stxSwitchRow("大字体跟随系统", "textformat.size", stxOptBigFont(), 2548);
        if (stxFontScale() <= 1.15)   /* 大字体省说明卡保一屏 */
        stxTextCard("说明", "info.circle",
            "定时到期打开应用自动增量扫,通知只提醒到期/完成。"
            "导出含 ID 库与名单,图标版权归各应用开发者,仅供个人备份,"
            "请勿商用或公开分发。");
    }
    if (g_stxTabFade) {   /* 内容交叉淡入 stx.tabslide:页签层不动 */
        g_stxTabFade = 0;
        id_t subs = m0(g_stxContent, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            if (v == g_stxTabTrack) continue;
            int isTab = 0;
            for (int k = 0; k < 5; k++) if (v == g_stxTabBtns[k]) isTab = 1;
            if (!isTab) ceCrossfade(v);
        }
    }
}
static void stxCloseExtras(void) {
    if (!g_stxPanel) return;
    id_t p = g_stxPanel;
    g_stxPanel = NULL; g_stxCard = NULL; g_stxScroll = NULL;
    g_stxContent = NULL; g_stxSub = NULL; g_stxSearchField = NULL;
    g_stxTabPrev = -1; g_stxTabFade = 0; g_stxProgLab = NULL;
    stLiquidClose(p);   /* 子页关闭液态蒙版收回按钮 stale.liquidclose */
}
/* 切 dock 关全部失效扫描页 stale.dockclose:详情/更多子页/主单页全关,
   扫描后台照跑不取消,重进看结果;没开时全空操作 */
static void stCloseAllPanels(void) {
    if (!g_stPanel && !g_stxPanel && !g_stxDetailPanel) return; /* dock.switchlag2 没开面板不跑关闭/文件清理,切页首帧降载 */
    if (g_stPanel || g_stxPanel || g_stxDetailPanel)
        crumbLog("失效扫描切dock关闭 main=%d extras=%d detail=%d stale.dockclose2",
                 g_stPanel != NULL, g_stxPanel != NULL, g_stxDetailPanel != NULL);
    g_stCloseInstant = 1;   /* stale.nooverlap 切dock即时关,不与切页滑动叠动画闪屏 */
    stxCloseDetail();
    stxCloseExtras();
    stClosePanel();
    g_stCloseInstant = 0;
}
static void stxShowExtras(void) {
    storeEnsureOpen();
    stLoadResults();
    stxHistRecord(0);          /* 打开面板补记上次结果 */
    if (g_stxPanel) { stxRenderExtras(); return; }  /* 连点不叠面板 */
    id_t card = stSinglePage(0, 0, stxCardTint());   /* 子页同统一展开卡框 */
    if (!card) return;
    CGRect_t cf = frameOf(card);
    double W = cf.size.w, H = cf.size.h, cw = W, ch = H;
    g_stxPanel = card;
    g_stxCard = card;
    id_t title = newLabel(card, 20, 14, cw - 96, 28,
                          "更多与设置", stxFS(20), 0.40, stxInk());
    vBool(title, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(title, "setNumberOfLines:", 1);
    id_t close = btnGhost("❌", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭" STALE_NAME "更多与设置"));
    newTap(close, "doMuse:", 2530);
    v1(card, "addSubview:", close);
    g_stxSub = newLabel(card, 20, 50, cw - 40, 30, "", stxFS(12.5), 0.06,
                        stxMuted());
    vBool(g_stxSub, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_stxSub, "setNumberOfLines:", 2);
    /* 一屏一组不滚动:content 为普通容器,不再长滚动菜单 stx.tabs */
    id_t content = initFrame(C("UIView"), RECT(16, 88, cw - 32, ch - 100));
    v1(card, "addSubview:", content);
    g_stxContent = content;
    g_stxScroll = NULL;
    stxRenderExtras();   /* 内容建完才液态展开 stale.perf3 */
    stLiquidOpen(card, W, H);
}
static void stxOnLayoutChange(void) {
    if (g_stxPanel) stxRenderExtras();
}

/* ---- tag 分发(H2 接入 36;入口 2599,面板 2530-2559,动态 20000 段) ---- */
static int stxHandleTag(long tag) {
    if (tag == STX_TAG_ENTRY) {
        if (!stxDebounce(tag, 600)) return 1;
        stxShowExtras();
        return 1;
    }
    if (tag >= 20000 && tag < 22000) {          /* 名单移除 */
        if (!stxDebounce(tag, 600)) return 1;
        int idx = (int)tag - 20000;
        static char list[4096][160];
        int n = stxIgnoreList(list, 4096);
        if (idx < 0 || idx >= n) return 1;
        char bid[160]; snprintf(bid, sizeof(bid), "%s", list[idx]);
        char body[320];
        snprintf(body, sizeof(body), "把 %s 移出忽略/白名单?"
                 "下次扫描将重新校验这一条。", bid);
        dbDialogShow("移除名单条目", body, "移除", "取消", 1, ^(int r) {
            if (!r) return;
            if (stxIgnoreRemoveAt(idx)) dbNote("已移除,计数已刷新");
            else showNotice("移除失败", "名单写入失败,未改动。", 0);
            stxAfterOp();
        });
        return 1;
    }
    if (tag >= 22000 && tag < 24000) {          /* 搜索行/详情复制 */
        if (tag == 23999) {                      /* 详情复制固定tag */
            if (!g_stxDetailPanel || g_stxDetailIdx < 0 ||
                g_stxDetailIdx >= g_stN) return 1;
            if (!stxDebounce(tag, 600)) return 1;
            id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
            if (pb) v1(pb, "setString:", ns(g_stRows[g_stxDetailIdx].bid));
            dbNote("Bundle ID 已复制");
            return 1;
        }
        /* 搜索行tag=22000+命中位置(<=199),经g_stxSearchIdx还原行号;
           界检防越界/陈旧tag,不再把全局行号编进段内溢出到菜单段 */
        int pos = (int)tag - 22000;
        if (pos < 0 || pos >= g_stxSearchN || pos >= 200) return 1;
        int idx = g_stxSearchIdx[pos];
        if (idx < 0 || idx >= g_stN) return 1;
        if (!stxDebounce(tag, 400)) return 1;
        stxShowRowDetail(idx);
        return 1;
    }
    if (tag < 2530 || tag > 2599) return 0;
    if (tag >= STX_TAB_TAG0 && tag < STX_TAB_TAG0 + 5) {   /* 页签 stx.tabs */
        if (!stxDebounce(tag, 120)) return 1;
        int nt = (int)tag - STX_TAB_TAG0;
        if (nt == g_stxTab) return 1;
        g_stxTabPrev = g_stxTab; g_stxTabFade = 1;   /* stx.tabslide */
        g_stxTab = nt;
        dismissKeyboard();
        stxRefreshIfOpen();
        return 1;
    }
    if (!stxDebounce(tag, 500)) return 1;        /* 全面板连点防抖 */
    switch (tag) {
        case 2530: stxCloseExtras(); return 1;
        case 2559: stxCloseDetail(); return 1;
        /* 2531 批量忽略已删 stx.dedup:主面板「忽略失效」唯一入口 */
        case 2532: stxBatchConfirm(); return 1;
        case 2533: stxBatchUndoFixed(); return 1;
        case 2534: stxBatchUndoIgnore(); return 1;
        case 2535:                               /* 手动添加名单 */
            dbPromptShow("添加忽略/白名单(输入 Bundle ID)", "",
                         ^(id_t val) {
                const char *s = val ? utf8(val) : "";
                char bid[160];
                snprintf(bid, sizeof(bid), "%s", s ? s : "");
                /* 去首尾空格 */
                char *b = bid; while (*b == ' ') b++;
                size_t bl = strlen(b);
                while (bl && b[bl - 1] == ' ') b[--bl] = 0;
                if (!stxBidImportable(b)) {
                    showNotice("添加失败", "Bundle ID 格式不对,未添加。", 0);
                    return;
                }
                if (stIgnoredHas(b)) { dbNote("这一条已在名单里"); return; }
                if (stxIgnoreAdd(b)) dbNote("已加入名单,计数已刷新");
                else showNotice("添加失败", "名单写入失败。", 0);
                stxAfterOp();
            });
            return 1;
        case 2536: {   /* 导出名单唯一入口 stx.dedup:点开选复制/分享文件 */
            const char *items[2] = { "复制名单文本", "分享名单文件" };
            dbMenuShow("导出名单", items, 2, ^(int pick) {
                if (pick < 0) return;
                stxShareGuard("忽略/白名单", ^{
                    char *t = stxBuildIgnoreText();
                    if (pick == 0) stxCopyText(t, "名单已复制,可粘贴到另一台设备导入");
                    else stxShareTextFile(t, "idiconstudio-ignore-list.txt");
                    free(t);
                });
            });
            return 1;
        }
        case 2537: {   /* 导入唯一入口 stx.dedup:名单/多设备包同入口选来源 */
            const char *items[2] = { "从剪贴板导入", "从文件导入" };
            dbMenuShow("导入名单 / 多设备包", items, 2, ^(int pick) {
                if (pick == 0) stxImportClipboard();
                else if (pick == 1) stxImportLaunch();
            });
            return 1;
        }
        case 2539: {   /* 导出多设备包唯一入口 stx.dedup:选分享/复制 */
            const char *items[2] = { "分享包文件", "复制包文本" };
            dbMenuShow("导出多设备包", items, 2, ^(int pick) {
                if (pick < 0) return;
                stxShareGuard("多设备包(ID 库+名单)", ^{
                    char *t = stxBuildBundle();
                    if (pick == 0) stxShareTextFile(t, "idiconstudio-device-bundle.txt");
                    else stxCopyText(t, "多设备包已复制,可粘贴到另一台设备导入");
                    free(t);
                });
            });
            return 1;
        }
        /* 2538/2540/2541/2542/2554/2557 已删 stx.dedup:导入导出合并到
           2536/2537/2539 单入口;扫描结果导出只留主面板「导出」 */
        case 2543:
            stxKvSetInt("x_desens", !stxOptDesens());
            dbNote(stxOptDesens() ? "导出脱敏已开启(仅查看)"
                                  : "导出脱敏已关闭(可导入恢复)");
            stxRefreshIfOpen();
            return 1;
        case 2544: {
            int on = !stxOptAuto();
            stxKvSetInt("x_auto", on);
            if (on && stxKvInt("x_auto_base", 0) == 0)
                stxKvSetInt("x_auto_base", (int)time(NULL));
            if (on) stxAutoScheduleReminder();
            else stxNotifyCancel("stale-scan-due");
            dbNote(on ? "定时自动扫描已开启(到期打开应用自动增量扫)"
                      : "定时自动扫描已关闭");
            stxRefreshIfOpen();
            return 1;
        }
        case 2545: {
            int d = stxAutoDays();
            int nd = d == 1 ? 3 : d == 3 ? 7 : d == 7 ? 14 : 1;
            stxKvSetInt("x_auto_days", nd);
            stxAutoScheduleReminder();
            char msg[96];
            snprintf(msg, sizeof(msg), "扫描间隔已设为 %d 天", nd);
            dbNote(msg);
            stxRefreshIfOpen();
            return 1;
        }
        case 2546: {
            int on = !stxOptNotify();
            stxKvSetInt("x_notify", on);
            if (on) {
                stxNotifyRequestAuth();
                stxAutoScheduleReminder();
                dbNote("失效本地通知已开启");
            } else {
                stxNotifyCancel("stale-scan-due");
                stxNotifyCancel("stale-scan-done");
                dbNote("失效本地通知已关闭");
            }
            stxRefreshIfOpen();
            return 1;
        }
        case 2547:
            stxKvSetInt("x_haptic", !stxOptHaptic());
            if (stxOptHaptic()) stxHaptic(0);
            dbNote(stxOptHaptic() ? "完成震动已开启" : "完成震动已关闭");
            stxRefreshIfOpen();
            return 1;
        case 2548:
            stxKvSetInt("x_bigfont", !stxOptBigFont());
            dbNote(stxOptBigFont() ? "大字体跟随系统已开启"
                                   : "大字体跟随系统已关闭");
            stxRefreshIfOpen();
            return 1;
        case 2549: {   /* 搜索唯一入口:读面板输入框,留空=清除 stx.dedup */
            id_t txt = g_stxSearchField ? m0(g_stxSearchField, "text") : NULL;
            stxRunSearch(txt ? utf8(txt) : "");
            return 1;
        }
        case 2551: {                             /* 完整历史 */
            char hist[3200];
            StxHist hs[20]; int n = stxHistLoad(hs, 20);
            if (n == 0) {
                showNotice("扫描历史", "暂无历史记录,完成一次扫描后再看。", 3);
                return 1;
            }
            size_t w = 0;
            for (int i = 0; i < n; i++) {
                time_t t = (time_t)hs[i].when;
                struct tm *lt = localtime(&t);
                char ts[32] = "";
                if (lt) strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M", lt);
                w += (size_t)snprintf(hist + w, sizeof(hist) - w,
                    "%s %s 共%d ✓%d ↻%d ✕%d ?%d –%d%s\n",
                    ts, hs[i].mode ? "增量" : "全量", hs[i].total,
                    hs[i].ok, hs[i].fx, hs[i].gone, hs[i].unk, hs[i].skip,
                    i + 1 < n ? "" : "");
                if (w + 200 >= sizeof(hist)) break;
            }
            showNotice("扫描历史对比", hist, 3);
            return 1;
        }
        case 2552:
            if (stxRestorePartial()) stxRefreshIfOpen();
            else dbNote("没有半程结果可恢复");
            return 1;
        case 2553:
            stxDiscardPartial();
            dbNote("半程结果已丢弃");
            stxRefreshIfOpen();
            return 1;
        case 2554: {   /* 公开查询开关(设置页签) */
            int v = !stKvFlag("public_query", 0) /* 默认关,与35b一致 */;
            stKvFlagSet("public_query", v);
            dbNote(v ? "公开查询已开:非商店 ID 用公开接口佐证(只发 Bundle ID)"
                     : "公开查询已关:不再发公开查询");
            stxRefreshIfOpen();
            return 1;
        }
        case 2555: {   /* 4G下载图标开关(设置页签) */
            int v = !stKvFlag("cellular_icon", 1);
            stKvFlagSet("cellular_icon", v);
            dbNote(v ? "4G下载图标已开:蜂窝网络也下载图标"
                     : "4G下载图标已关:蜂窝网络不下载图标,Wi-Fi 正常");
            stxRefreshIfOpen();
            return 1;
        }
        case 2556: {   /* 清理修复缓存(设置页签) */
            int rm = stCleanupCaches();
            dbNote(rm > 0 ? "已清理修复副本与缩略图缓存"
                          : "缓存本来就是空的，没有可清理的");
            stxRefreshIfOpen();
            return 1;
        }
        default: return 1;
    }
}
