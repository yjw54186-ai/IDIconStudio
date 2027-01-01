
/* ===== 2.5.beta1 合并 2.4 查询页框架(2026-12-26用户定):ref5 容器体系 =====
   只合并查询页 UI 层:白大圆角卡(深色走 ceCard 动态色);一页一主题色,
   绿/橙只作已入库/未确认语义小标签,装饰紫粉已清;底层不动。 */
static id_t glassLayerOf(id_t host);
static id_t refGreen(void)  { return ceDynA(0.055,0.624,0.306,1, 0.220,0.820,0.460,1); }
static id_t refOrange(void) { return ceDynA(0.898,0.475,0.106,1, 1.000,0.620,0.300,1); }
static id_t ref5Track(void)  { return ceTint(); }
static id_t ref5Inner(void)  { return ceDynA(0.941,0.949,0.973,1, 0.160,0.180,0.230,1); }
static id_t ref5Muted(void)  { return ceMuted(); }
static id_t ref5Orange(void) { return refOrange(); }
/* beta1用户拍板:白色容器全改液态玻璃(覆盖内容卡不透明旧口径)。
   每张大卡一处玻璃采样,格/行内不逐个玻璃;极浅雾保文字可读,
   跟随系统玻璃强度/主题/深色,回退不透明 ceCard。 */
static id_t ref5WhiteCard(id_t parent, double x, double y, double w, double h, double radius) {
    id_t card = initFrame(C("UIView"), RECT(x, y, w, h));
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(card, "setOpaque:", 0);
    /* beta1空格底色修:统一regular玻璃(不随滑杆翻clear与托盘两种材质);
       去阴影——卡建时高140后被拉高,shadowPath停在旧高,底部压出
       一条深边(真机黑底边),且视口圆角裁切内阴影必成硬线。
       2.6底色露边修(2026-12-27真机左下圆角楔形白边):玻璃上叠的
       0.18底衬整删——底衬走continuous连续圆角,比玻璃
       cornerConfiguration圆弧外凸,四角(尤其整卡左下)露楔形底色;
       卡面只剩玻璃本体,无多余底色,圆角与玻璃形状天然对齐。 */
    /* 2.7定版:内容卡白卡(applyGlass扁平分支),浮层才走applyGlassUnified液态 */
    applyGlass(card, radius, NULL, 0.10, 0, ceCard());
    roundView(card, radius);
    { id_t cl0 = m0(card, "layer");   /* 四角固定圆角:宿主圆弧与玻璃cornerConfiguration同曲线,不continuous外凸 */
      if (cl0 && respondsTo(cl0, "setCornerCurve:")) v1(cl0, "setCornerCurve:", ns("circular")); }
    { /* ai.db81 推荐页卡片下黑色底色/两边底色矩形/网格卡圆角下矩形:
         玻璃系统阴影在卡左右与底部探出成深色矩形边。宿主+玻璃层+
         contentView 三层阴影全清(opacity/radius/offset/color/path),
         宿主按同圆角裁切,阴影探不出卡外;圆角与玻璃同值一致。 */
      id_t layers[3]; int ln = 0;
      layers[ln++] = m0(card, "layer");
      id_t gv = glassLayerOf(card);
      if (gv) { layers[ln++] = m0(gv, "layer");
                id_t cv = respondsTo(gv, "contentView") ? m0(gv, "contentView") : NULL;
                if (cv) layers[ln++] = m0(cv, "layer"); }
      for (int li = 0; li < ln; li++) { id_t cl = layers[li]; if (!cl) continue;
          vFloat(cl, "setShadowOpacity:", 0.0f);
          mD(cl, "setShadowRadius:", 0.0);
          if (respondsTo(cl, "setShadowOffset:"))
              vSize(cl, "setShadowOffset:", (CGSize_t){0, 0});
          if (respondsTo(cl, "setShadowColor:"))
              v1(cl, "setShadowColor:", m0(m0(K("UIColor"), "clearColor"), "CGColor"));
          if (respondsTo(cl, "setShadowPath:")) v1(cl, "setShadowPath:", NULL); }
      vBool(card, "setClipsToBounds:", 1);
      id_t hl = m0(card, "layer");
      if (hl) vBool(hl, "setMasksToBounds:", 1); }
    vBool(card, "setUserInteractionEnabled:", 0);
    if (parent) v1(parent, "addSubview:", card);
    return card;
}
/* ref5 眉题+超大标题:返回占用高 */
/* ref5 状态徽标胶囊:浅底+状态色字,只作状态不作入口 */
/* ---------- 主页结果：只列「应用名 + Bundle ID」，其余信息收在一个框里 ---------- */
static void clearSubviews(id_t v) {
    if (!v) return;
    for (int guard = 0; guard < 4096; guard++) {
        id_t subs = m0(v, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        if (n == 0) break;
        v0(atIndex(subs, n - 1), "removeFromSuperview");
    }
}
/* 空状态抖固定:清列表时保留常驻空提示,不摘下再重挂(摘挂=图层重建闪跳) */
static void clearSubviewsKeep(id_t v, id_t keep) {
    if (!v) return;
    id_t subs = m0(v, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = n; i > 0; i--) {
        id_t sub = atIndex(subs, i - 1);
        if (sub && sub != keep) v0(sub, "removeFromSuperview");
    }
}

/* ---------- 未确认结果：查询完就能在列表里看到，入库前是浅蓝「未确认」样式 ---------- */
static char (*g_pendNm)[200];  /* 输入名：写入数据库第一列 */
static char (*g_pendShop)[200];/* 商店里的 App 名：列表上显示这个 */
static char (*g_pendRegion)[8]; /* 区服：cn/us/hk/tw/jp */
static int g_regCollapsed[7];          /* 区服分组折叠状态 */
static char g_pendFilter[128];         /* 未确认内搜索过滤词 */
static int  g_pendInit;              /* 选择状态是否已初始化 */

static int pendEnsureCap(int need) {   /* 多批无总上限:倍增扩容全部未确认数组 */
    if (need <= g_pendCap) return 1;
    int cap = g_pendCap ? g_pendCap : 1024;
    while (cap < need) { if (cap > 1 << 29) return 0; cap *= 2; }
    void *a;
    a = realloc(g_pendDup, (size_t)cap * sizeof(int)); if (!a) return 0; g_pendDup = a;
    a = realloc(g_pendSel, (size_t)cap * sizeof(int)); if (!a) return 0; g_pendSel = a;
    a = realloc(g_pendOrder, (size_t)cap * sizeof(int)); if (!a) return 0; g_pendOrder = a;
    a = realloc(g_pendRow, (size_t)cap * sizeof(*g_pendRow)); if (!a) return 0; g_pendRow = a;
    a = realloc(g_pendBid, (size_t)cap * sizeof(*g_pendBid)); if (!a) return 0; g_pendBid = a;
    a = realloc(g_pendNm, (size_t)cap * sizeof(*g_pendNm)); if (!a) return 0; g_pendNm = a;
    a = realloc(g_pendShop, (size_t)cap * sizeof(*g_pendShop)); if (!a) return 0; g_pendShop = a;
    a = realloc(g_pendRegion, (size_t)cap * sizeof(*g_pendRegion)); if (!a) return 0; g_pendRegion = a;
    for (int i = g_pendCap; i < cap; i++) { g_pendSel[i] = 0; g_pendDup[i] = 0; }
    g_pendCap = cap;
    return 1;
}
static const char *pendDisplayName(int i) {
    if (i < 0 || i >= g_pendCap) return "";
    return g_pendShop[i][0] ? g_pendShop[i] : g_pendNm[i];
}

/* 未确认：第一条（查询返回的最高分）置顶，其余按名称 A-Z，写进 g_pendOrder */
static int pendOrderCmp(const void *a, const void *b) {
    return nameCompareNoCase(pendDisplayName(*(const int *)a),
                             pendDisplayName(*(const int *)b));
}
static void buildPendOrder(void) {
    if (g_pendN < 0) g_pendN = 0;
    int n = g_pendN;
    if (n <= 0) return;
    if (!pendEnsureCap(n)) return;
    g_pendOrder[0] = 0;
    for (int i = 1; i < n; i++) g_pendOrder[i] = i;
    if (n > 2) qsort(g_pendOrder + 1, (size_t)(n - 1), sizeof(int), pendOrderCmp);   /* 万条不卡:O(n log n) */
}
/* 联网没查到的名字：单独提示「可能已下架」 */
static void missAdd(const char *nm) {
    if (!nm || !nm[0]) return;
    for (int i = 0; i < g_missN && i < 12; i++)
        if (strcmp(g_missNm[i], nm) == 0) return;
    if (g_missN >= 12) return;
    snprintf(g_missNm[g_missN], sizeof(g_missNm[0]), "%s", nm);
    g_missN++;
}
static int  g_homeAnim = 1;            /* 1 = 本次重建允许入场动画（每次重建都播,恢复全部过渡） */

/* 查询出一批新候选时调用：全部不勾选，由用户逐条点选 */
static void pendSelReset(void) {
    for (int i = 0; i < 7; i++) g_regCollapsed[i] = 0;
    g_pendFilter[0] = 0;
    for (int i = 0; i < g_pendCap; i++) g_pendSel[i] = 0;
    g_pendInit = 1;
}
static int pendSelCount(void) {
    int c = 0;
    for (int i = 0; i < g_pendN; i++) if (g_pendSel[i]) c++;
    return c;
}
/* 已入库勾选:身份 bid+区服,同 bid 两区各自勾选互不连带 */
static char (*g_dbSelBid)[160];
static char (*g_dbSelRegion)[8];
static int g_dbSelCap;
static int g_dbSelN;
static int dbSelContains(const char *bid, const char *region) {
    if (!bid || !bid[0]) return 0;
    if (!region) region = "";
    for (int i = 0; i < g_dbSelN; i++)
        if (strEqNoCase(g_dbSelBid[i], bid) && dbRegionEq(g_dbSelRegion[i], region)) return 1;
    return 0;
}
static void dbSelAdd(const char *bid, const char *region) {
    if (!bid || !bid[0] || dbSelContains(bid, region)) return;
    if (g_dbSelN >= g_dbSelCap) {
        int cap = g_dbSelCap ? g_dbSelCap * 2 : 1024;
        void *a = realloc(g_dbSelBid, (size_t)cap * sizeof(*g_dbSelBid)); if (!a) return; g_dbSelBid = a;
        a = realloc(g_dbSelRegion, (size_t)cap * sizeof(*g_dbSelRegion)); if (!a) return; g_dbSelRegion = a;
        g_dbSelCap = cap;
    }
    snprintf(g_dbSelBid[g_dbSelN], sizeof(g_dbSelBid[0]), "%s", bid);
    snprintf(g_dbSelRegion[g_dbSelN], 8, "%s", region ? region : "");
    g_dbSelN++;
}
static void dbSelRemove(const char *bid, const char *region) {
    if (!region) region = "";
    for (int i = 0; i < g_dbSelN; i++)
        if (strEqNoCase(g_dbSelBid[i], bid) && dbRegionEq(g_dbSelRegion[i], region)) {
            g_dbSelN--;
            if (i != g_dbSelN) {
                snprintf(g_dbSelBid[i], sizeof(g_dbSelBid[0]), "%s", g_dbSelBid[g_dbSelN]);
                snprintf(g_dbSelRegion[i], 8, "%s", g_dbSelRegion[g_dbSelN]);
            }
            g_dbSelBid[g_dbSelN][0] = 0; g_dbSelRegion[g_dbSelN][0] = 0;
            return;
        }
}
static void dbSelClearAll(void) { g_dbSelN = 0; }
static int dbSelCount(void) {   /* 只数仍在库里的，删后计数自动对齐 */
    int c = 0;
    for (int i = 0; i < g_dbSelN; i++)
        for (int k = 0; k < g_dbN; k++)
            if (strEqNoCase(g_dbSelBid[i], g_dbBid[k]) &&
                dbRegionEq(g_dbSelRegion[i], g_dbRegion[k])) { c++; break; }
    return c;
}

static void pendLoad(void) {
    pendRestoreOnce();   /* 启动恢复兜底:仓储晚就绪时在此补恢复,只跑一次 */
    g_pendN = 0;
    const char *p = g_batch;
    while (p && *p) {
        if (!pendEnsureCap(g_pendN + 1)) break;
        const char *eol = strchr(p, '\n');
        size_t ll = eol ? (size_t)(eol - p + 1) : strlen(p);
        if (ll > 1 && *p != '#' && *p != '=' && *p != '-' && *p != '>' && *p != ' ') {
            const char *end2 = p + ll;
            const char *t1 = findTab(p, end2);
            if (t1) {
                const char *t2 = findTab(t1 + 1, end2);
                const char *b0 = t1 + 1;
                const char *b1 = t2 ? t2 : end2;
                size_t bl = (size_t)(b1 - b0);
                size_t nl2 = (size_t)(t1 - p);
                if (bl > 2 && bl < 150 && nl2 > 0 && nl2 < 190) {
                    int gi = g_pendN;
                    memcpy(g_pendNm[gi], p, nl2);
                    g_pendNm[gi][nl2] = 0;
                    memcpy(g_pendBid[gi], b0, bl);
                    g_pendBid[gi][bl] = 0;
                    g_pendShop[gi][0] = 0;
                    const char *t3 = t2 ? findTab(t2 + 1, end2) : NULL;   /* 第 3 列：商店名 */
                    if (t2) {
                        const char *s0 = t2 + 1;
                        const char *s1 = t3 ? t3 : end2;
                        size_t sl = (size_t)(s1 - s0);
                        if (sl > 0 && sl < 190) { memcpy(g_pendShop[gi], s0, sl); g_pendShop[gi][sl] = 0; }
                    }
                    g_pendRegion[gi][0] = 0;
                    { const char *tabs[8]; int tc = 0; const char *q = p;
                      while (q < end2 && tc < 8) { if (*q == '\t') tabs[tc++] = q; q++; }
                      if (tc >= 6) { const char *r0 = tabs[5] + 1; size_t rl2 = (size_t)(end2 - r0);
                          while (rl2 > 0 && (r0[rl2-1] == '\n' || r0[rl2-1] == '\r')) rl2--;
                          if (rl2 > 0 && rl2 < 8) { memcpy(g_pendRegion[gi], r0, rl2); g_pendRegion[gi][rl2] = 0;
                              for (int ci = 0; g_pendRegion[gi][ci]; ci++) { char ch = g_pendRegion[gi][ci];
                                  if (ch >= 'A' && ch <= 'Z') g_pendRegion[gi][ci] = ch + 32; }
                              const char *rc = g_pendRegion[gi];
                              if (strcmp(rc,"cn")&&strcmp(rc,"us")&&strcmp(rc,"hk")&&strcmp(rc,"tw")&&strcmp(rc,"jp")&&strcmp(rc,"sys"))
                                  g_pendRegion[gi][0] = 0; } } }
                    size_t rl = ll < sizeof(g_pendRow[0]) - 2 ? ll : sizeof(g_pendRow[0]) - 2;
                    memcpy(g_pendRow[gi], p, rl);
                    g_pendRow[gi][rl] = 0;
                    g_pendN++;
                }
            }
        }
        if (!eol) break;
        p = eol + 1;
    }
    if (g_pendN > 0 && !g_pendInit) pendSelReset();   /* 兜底：初始化选择状态（全不勾） */
}

/* 一行 = 应用名 + Bundle ID（+ 官方图标）；pending=1 是未确认样式 */
/* 图标不加载/选中闪根治:我的库行图标登记表,下载完原地回填不整表重建;
   点选只原地换边框/勾选圈,不重建列表(重建=图标回占位+整屏闪+卡)。 */
#define HOME_ICON_MAX 4224
/* 2.6切换卡顿优化:未确认表0.8秒内不重复解析(写路径仍pendLoad强刷) */
static void pendLoadThrottled(void) {
    static double s_at;
    id_t d = m0(K("NSDate"), "date");
    double now = d ? ((double(*)(id_t, SEL_T))objc_msgSend)(d, S("timeIntervalSince1970")) : 0;
    if (s_at > 0 && now - s_at < 0.8) return;
    s_at = now; pendLoad();
}
/* 2.6切换卡根治:切换动画窗(点按~0.55s)内主线程只保动画,
   图标回填/网格追加/读库降预算或延后,动画不砍不闪。 */
static double g_scanAnimUntil;
static int scanAnimBusy(void) { return CACurrentMediaTime() < g_scanAnimUntil; }
static id_t g_homeIconViews[HOME_ICON_MAX];
static char g_homeIconBid[HOME_ICON_MAX][160];
static int g_homeIconN;
static int g_homeIconAllFilled;   /* heat.fill2:全登记图标已贴图,滚动不再全表扫描 */
static volatile int g_homeIconTickPending;
static int homeIconVisible(int i) {
    if (!g_homeList || !g_homeIconViews[i]) return 1;
    id_t card = m0(g_homeIconViews[i], "superview");
    if (!card) return 0;
    CGRect_t f = frameOf(card);
    CGPoint_t off = contentOffsetOf(g_homeList);
    CGRect_t b = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(g_homeList, S("bounds"));
    return (f.origin.y + f.size.h >= off.y - 160.0 &&
            f.origin.y <= off.y + b.size.h + 320.0) ? 1 : 0;
}
/* 未确认图标速度根治:搜索/公司系暖的是46档,我的库贴42档,缓存键带尺寸
   对不上;图标文件已在本地时kickIconFetch又跳过下载,旧版没人暖42档=
   未确认列表永远转圈。文件在、缓存未命中时后台并行暖42档再回填。 */
#define HOME_WARM_MAX 96
static char g_homeWarmPath[HOME_WARM_MAX][MAX_PATH];
static int g_homeWarmN;
static volatile int g_homeWarmRunning;
static void homeIconTick(void);
typedef struct { int n; char path[HOME_WARM_MAX][MAX_PATH]; } HomeWarmJob;
static void *homeWarmWorker(void *arg) {
    HomeWarmJob *j = (HomeWarmJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (int i = 0; i < j->n; i++) {
        id_t w = rowThumb(j->path[i], 42.0);
        if (w) v0(w, "release");
        if ((i & 7) == 7) homeIconTick();   /* 每8张先回填一批,不等整批 */
    }
    if (pool) v0(pool, "drain");
    free(j);
    g_homeWarmRunning = 0;
    homeIconTick();
    return NULL;
}
static void homeWarmKick(void) {
    if (g_homeWarmN <= 0) return;
    if (!__sync_bool_compare_and_swap(&g_homeWarmRunning, 0, 1)) return;
    HomeWarmJob *j = (HomeWarmJob *)calloc(1, sizeof(HomeWarmJob));
    if (!j) { g_homeWarmRunning = 0; return; }
    j->n = g_homeWarmN;
    memcpy(j->path, g_homeWarmPath, sizeof(j->path));
    g_homeWarmN = 0;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, homeWarmWorker, j) == 0) pthread_detach(th);
    else { free(j); g_homeWarmRunning = 0; }
}
static void homeWarmQueue(const char *ip) {
    if (!ip || !ip[0] || g_homeWarmN >= HOME_WARM_MAX) return;
    for (int i = 0; i < g_homeWarmN; i++)
        if (strcmp(g_homeWarmPath[i], ip) == 0) return;
    snprintf(g_homeWarmPath[g_homeWarmN++], MAX_PATH, "%s", ip);
}
static void homeFillIcons(void) {
    if (g_appBackground) return;   /* 后台不16ms自续填图,回前台已排doHomeIcons heat.homefill */
    if (g_homeIconAllFilled) return;   /* heat.fill2:全满后滚动触发零扫描;新行登记清零 */
    /* 快照随用随取:只给可见±预取区贴图,离屏行不解码不占缓存;游标轮转防队尾饿死 */
    static int cursor = 0, missRounds = 0;
    int filled = 0, more = 0, checked = 0, missingAny = 0, fullPass = 1;
    for (int step = 0; step < g_homeIconN && checked < 128; step++) {
        int i = (cursor + step) % (g_homeIconN > 0 ? g_homeIconN : 1);
        if (!g_homeIconViews[i] || !g_homeIconBid[i][0]) continue;
        if (respondsTo(g_homeIconViews[i], "image") && m0(g_homeIconViews[i], "image")) continue;
        missingAny++;
        if (!homeIconVisible(i)) continue;
        checked++;
        char ip[MAX_PATH]; iconCachePath(g_homeIconBid[i], ip, sizeof(ip));
        if (!fileOk(ip) && sysIconIndex(g_homeIconBid[i]) >= 0)
            sysIconPathForBid(g_homeIconBid[i], ip, sizeof(ip));
        if (!fileOk(ip)) continue;
        id_t img = rowThumbCached(ip, 42.0);
        if (!img) { /* 文件已到但42档没暖:入后台暖队列,暖好tick回填 */
            homeWarmQueue(ip); more = 1; continue;
        }
        if (filled >= 16) { more = 1; fullPass = 0; v0(img, "release"); cursor = i; break; }
        iconSetImage(g_homeIconViews[i], img); v0(img, "release"); filled++;
    }
    if (checked >= 128 && g_homeIconN > 0) {
        cursor = (cursor + 128) % g_homeIconN; more = 1;
    }
    if (fullPass && checked < 128 && !missingAny && g_homeIconN > 0) g_homeIconAllFilled = 1;   /* heat.fill2:整圈扫完才算全满 */
    homeWarmKick();
    if (filled > 0) missRounds = 0;
    else if (more) missRounds++;
    if (more && missRounds < 24 && g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doHomeIcons"), NULL, 0.016);
}
static void onHomeIcons(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_homeIconTickPending = 0;
    homeFillIcons();
}
static void homeIconTick(void) {
    if (!__sync_bool_compare_and_swap(&g_homeIconTickPending, 0, 1)) return;
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:",
              S("doHomeIcons"), NULL, 0);
    else g_homeIconTickPending = 0;
}
#define HOME_CARD_TAG_BASE 740000L
/* 子视图/tip tag迁独立段:卡tag=740000+idx(idx<MAX_DB 3200)及pending 840000+,
   旧741001/741003/741004/742000与idx=1001/1003/1004/2000的卡撞tag,
   viewWithTag会把卡本身误认成图标/徽标/胶囊/tip */
#define HOME_RING_TAG 1741001L
#define HOME_ICON_TAG 1741004L
#define HOME_PILL_TAG 1741003L
#define HOME_SELTIP_TAG 1742000L
static void homePaintRow(id_t card, int sel, int pending, int dup) {
    if (!card) return;
    /* p1风格(2026-12-26用户定:全部统一):无白卡,选中=图标蓝框2.5+右上蓝勾徽标,
       同公司系网格coPaintCell口径;未选无徽标不占位 */
    id_t iv = mLong(card, "viewWithTag:", HOME_ICON_TAG);
    if (iv) {
        id_t il = m0(iv, "layer");
        if (il) { mD(il, "setBorderWidth:", sel ? 2.5 : 0.0);
                  if (sel) v1(il, "setBorderColor:", m0(ceAccent(), "CGColor")); }
        id_t badge = mLong(card, "viewWithTag:", HOME_RING_TAG);
        if (sel && !badge) {
            CGRect_t f = frameOf(iv);
            badge = initFrame(C("UILabel"), RECT(f.origin.x + f.size.w - 20, 0, 20, 20));
            v1Long(badge, "setTag:", HOME_RING_TAG);
            v1(badge, "setText:", ns("✓"));
            v1(badge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.4));
            v1(badge, "setTextColor:", ceWhite());
            v1Long(badge, "setTextAlignment:", 1);
            v1(badge, "setBackgroundColor:", cePrimaryBlue());
            roundView(badge, 10); vBool(badge, "setClipsToBounds:", 1);
            v1(card, "addSubview:", badge);
            v1(card, "bringSubviewToFront:", badge);
        } else if (!sel && badge) v0(badge, "removeFromSuperview");
    }
    if (pending) {
        id_t pl = mLong(card, "viewWithTag:", HOME_PILL_TAG);
        if (pl) {
            v1(pl, "setText:", ns(sel ? "已确认" : (dup ? "已在库" : "未确认")));
            v1(pl, "setTextColor:", sel ? ceAccent() : (dup ? ceAccent() : ceRed()));
        }
    }
}
static void homeSelTipRefresh(void) {
    if (!g_homeList) return;
    id_t tip = mLong(g_homeList, "viewWithTag:", HOME_SELTIP_TAG);
    if (!tip) return;
    char t[120];
    if (g_homeTab == 0)
        snprintf(t, sizeof(t), "已选 %d 条 · 底部可全选/反选/删除选中", pendSelCount());
    else
        snprintf(t, sizeof(t), "已选 %d 条 · 点卡勾选，底部可全选/反选/删除选中", dbSelCount());
    ceSetLabelText(tip, t);
}
static void homePaintAll(void) {
    if (!g_homeList) return;
    id_t subs = m0(g_homeList, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long k = 0; k < n; k++) {
        id_t card = atIndex(subs, (long)k);
        long tag = card && respondsTo(card, "tag") ? (long)m0(card, "tag") : 0;
        if (tag < HOME_CARD_TAG_BASE) continue;
        long rel = tag - HOME_CARD_TAG_BASE;
        if (rel >= 100000L && rel < 100000L + g_pendCap) {
            int i = (int)(rel - 100000L);
            if (i >= 0 && i < g_pendN)
                homePaintRow(card, g_pendSel[i], 1, g_pendDup[i]);
        } else if (rel >= 0 && rel < g_dbCap) {
            int i = (int)rel;
            if (i >= 0 && i < g_dbN)
                homePaintRow(card, dbSelContains(g_dbBid[i], g_dbRegion[i]), 0, 0);
        } /* 其余tag(tip等独立段)不是卡,不paint */
    }
    homeSelTipRefresh();
}
/* 我的库网格:p1风格统一(2026-12-26用户定:全部用公司系网格风格,
   白卡风格改掉)——无白卡透明格,5列,图标居中+名字两行,
   选中图标蓝框+右上蓝勾徽标,状态条半透白胶囊压图标底部
   (未确认/已在库/已确认/区服),同coRenderGridInto几何:
   格宽=可用宽/列数,图标=格宽-16封顶54,格高=图标+42。
   功能不变:点格勾选、长按复制/删除、字母分组/索引、底部批量。
   几何单一出处:列数/格高只改这里,调用方排版共用。 */
#define HOME_GRID_COLS 5
#define HOME_GRID_GAP  0.0
#define HOME_GRID_CELL_H 84.0   /* 2.7定版紧凑网格:格高96->84(11共用此常量排Y) */
#define HOME_GRID_PITCH (HOME_GRID_CELL_H + HOME_GRID_GAP)
static double homeGridCellW(double pageW) {
    /* 左边距16与整页对齐+右侧给字母索引留24,索引条不压格子 */
    return (pageW - 16.0 - 24.0) / HOME_GRID_COLS;
}
static double homeGridX(double pageW, int col) {
    return 16.0 + col * homeGridCellW(pageW);
}
static void addAppRow(double pageW, double x, double y, const char *nm, const char *bid, const char *disp,
                      int pending, long tagValue, int animIdx) {
    id_t cLabel = ceInk();
    double cellW = homeGridCellW(pageW), cellH = HOME_GRID_CELL_H;
    double iconS = cellW - 16.0; if (iconS > 48.0) iconS = 48.0; if (iconS < 44.0) iconS = 44.0; /* 2.7图标封顶48 */
    double ix = (cellW - iconS) / 2.0;

    int isDupNow = (pending && animIdx >= 0 && animIdx < g_pendCap) ? g_pendDup[animIdx] : 0;
    int isSelNow = pending ? ((animIdx >= 0 && animIdx < g_pendCap) ? g_pendSel[animIdx] : 0)
                           : dbSelContains(bid, (animIdx >= 0 && animIdx < g_dbN)
                                                 ? g_dbRegion[animIdx] : "");

    /* p1风格:透明格无白卡无玻璃无阴影,同公司系网格 */
    id_t card = initFrame(C("UIView"), RECT(x, y, cellW, cellH));
    v1Long(card, "setTag:", HOME_CARD_TAG_BASE + (pending ? 100000L + (long)animIdx : (long)animIdx));
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(card, "setOpaque:", 0);
    v1(g_homeList, "addSubview:", card);
    if (!pending && g_homeAnim && animIdx < 15) animeFadeIn(card, animeGridDelay(animIdx, HOME_GRID_COLS), 10);

    char ip[MAX_PATH];
    iconCachePath(bid, ip, sizeof(ip));   /* 真Bundle ID查图标 */
    if (!fileOk(ip) && sysIconIndex(bid) >= 0) { sysIconPathForBid(bid, ip, sizeof(ip)); kickSysIcons(); }
    id_t img = fileOk(ip) ? rowThumbCached(ip, 56.0) : NULL;   /* 主线程只贴缓存,解码后台暖,复用缩略图管线 */
    id_t iv = initFrame(C("UIImageView"), RECT(ix, 4, iconS, iconS));
    v1Long(iv, "setTag:", HOME_ICON_TAG);
    v1(iv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(iv, "setOpaque:", 0);
    v1Long(iv, "setContentMode:", 2);
    roundView(iv, iconS * CE_ICON_RADIUS_RATIO); vBool(iv, "setClipsToBounds:", 1);
    if (isSelNow) {
        id_t il = m0(iv, "layer");
        if (il) { mD(il, "setBorderWidth:", 2.0);
                  v1(il, "setBorderColor:", m0(ceAccent(), "CGColor")); }
    }
    v1(card, "addSubview:", iv);
    if (g_homeIconN < HOME_ICON_MAX) {
        iconViewSlotSet(&g_homeIconViews[g_homeIconN], iv);   /* 登记表保活防野指针 */
        snprintf(g_homeIconBid[g_homeIconN], 160, "%s", bid ? bid : "");
        g_homeIconN++; g_homeIconAllFilled = 0;   /* heat.fill2 新行登记重新允许扫描 */
    }
    if (img) { iconSetImage(iv, img); v0(img, "release"); }
    else { addIconLoading(iv, iconS); if (fileOk(ip)) homeIconTick(); }

    /* 状态条:半透白胶囊压图标底部,同p1已在未确认片
       (未确认显状态,已入库显区服;勾选刷新认 HOME_PILL_TAG) */
    const char *subTxt = disp && disp[0] ? disp : (bid ? bid : "");
    if (!pending) { const char *sep = strstr(subTxt, " · "); if (sep) subTxt = sep + 3; }
    if (pending || subTxt[0]) {
        id_t subL = initFrame(C("UILabel"), RECT(ix + 2, 4 + iconS - 16, iconS - 4, 15));
        if (pending) v1Long(subL, "setTag:", HOME_PILL_TAG);
        v1(subL, "setText:", ns(pending ? (isSelNow ? "已确认" : (isDupNow ? "已在库" : "未确认")) : subTxt));
        v1(subL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 9.0, 0.3));
        v1(subL, "setTextColor:", (pending && !isSelNow && !isDupNow) ? ceRed() : ceAccent());
        v1Long(subL, "setTextAlignment:", 1);
        v1Long(subL, "setLineBreakMode:", 4);
        v1(subL, "setBackgroundColor:", tinted(ceCard(), 0.86));
        roundView(subL, 7.5); vBool(subL, "setClipsToBounds:", 1);
        v1(card, "addSubview:", subL);
    }

    /* 选中:右上蓝勾徽标,同p1;未选无徽标 */
    if (isSelNow) {
        id_t badge = initFrame(C("UILabel"), RECT(ix + iconS - 20, 0, 20, 20));
        v1Long(badge, "setTag:", HOME_RING_TAG);
        v1(badge, "setText:", ns("✓"));
        v1(badge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.4));
        v1(badge, "setTextColor:", ceWhite());
        v1Long(badge, "setTextAlignment:", 1);
        v1(badge, "setBackgroundColor:", cePrimaryBlue());
        roundView(badge, 10); vBool(badge, "setClipsToBounds:", 1);
        v1(card, "addSubview:", badge);
    }

    /* 应用名:图标下方两行居中,同p1字号 */
    id_t nameL = initFrame(C("UILabel"), RECT(2, iconS + 6, cellW - 4, 26)); /* 格高84内两行名 */
    v1(nameL, "setText:", ns(nm && nm[0] ? nm : "(未命名)"));
    v1(nameL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.5, 0.05));
    v1(nameL, "setTextColor:", cLabel);
    v1(nameL, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); vBool(nameL, "setOpaque:", 0);
    v1Long(nameL, "setTextAlignment:", 1);
    v1Long(nameL, "setNumberOfLines:", 2);
    v1Long(nameL, "setLineBreakMode:", 4);   /* truncatingTail */
    v1(card, "addSubview:", nameL);

    /* 点格勾选/取消;长按出复制/删除菜单(无「…」钮,长按同菜单) */
    id_t btn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(btn, "setFrame:", RECT(0, 0, cellW, cellH));
    v1(btn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1Long(btn, "setTag:", tagValue);
    if (pending) {
        if (g_actionTarget && respondsTo(g_actionTarget, "doPendTap:"))
            vTarget(btn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPendTap:"), BTN_EVENT_TOUCH_UP);
    } else if (g_actionTarget && respondsTo(g_actionTarget, "doDbTap:")) {
        vTarget(btn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDbTap:"), BTN_EVENT_TOUCH_UP);
    }
    v1(card, "addSubview:", btn);
    if (g_actionTarget && respondsTo(g_actionTarget, "doHomeCardLong:")) {
        id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
        lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            lp, S("initWithTarget:action:"), g_actionTarget, S("doHomeCardLong:")) : NULL;
        if (lp) {
            mD(lp, "setMinimumPressDuration:", 0.45);
            vBool(lp, "setCancelsTouchesInView:", 1);   /* 长按出菜单不误勾选 */
            v1(btn, "addGestureRecognizer:", lp);
            v0(lp, "release");   /* addGestureRecognizer 已持有 */
        }
    }
    { id_t badgeF = mLong(card, "viewWithTag:", HOME_RING_TAG); if (badgeF) v1(card, "bringSubviewToFront:", badgeF); } /* 蓝勾徽标提最前,不被整格按钮盖 */
}

static void addHomeRow(double pageW, double x, double y, int i) {
    if (i < 0 || i >= g_dbN || i >= g_dbCap || !g_homeList) return;
    {
        static const char *kDbRegName[6] = { "国区", "美区", "港区", "台区", "日区", "" };
        static const char *kDbRegCode[5] = { "cn", "us", "hk", "tw", "jp" };
        const char *rn = "";
        for (int r2 = 0; r2 < 5; r2++) if (!strcmp(g_dbRegion[i], kDbRegCode[r2])) rn = kDbRegName[r2];
        char sub2[220];
        if (rn[0]) snprintf(sub2, sizeof(sub2), "%s · %s", g_dbBid[i], rn);
        else snprintf(sub2, sizeof(sub2), "%s", g_dbBid[i]);
        addAppRow(pageW, x, y, g_dbName[i], g_dbBid[i], sub2, 0, (long)i, i);
    }
}



/* 液态玻璃效果调整(2026-12-26 04:00用户截图定):我的页滑杆透明<->色调,
   全局调整所有玻璃不透明度,实时预览,重启保留,恢复默认。
   tone 0=透明 0.5=默认(现行观感) 1=色调(白雾加浓保对比);
   存 Documents/glass-tone.cfg,重启读回。 */
static double g_glassTone = 0.5; static int g_glassToneLoaded;
static void glassToneLoad(void) {
    if (g_glassToneLoaded) return; g_glassToneLoaded = 1;
    if (!g_root[0]) preparePaths();
    char p[MAX_PATH]; snprintf(p, sizeof(p), "%s/Documents/glass-tone.cfg", g_root);
    FILE *fp = fopen(p, "r"); if (!fp) return;
    double v = 0.5; char buf[64] = {0};
    extern int sscanf(const char *, const char *, ...);
    if (fread(buf, 1, sizeof(buf) - 1, fp) > 0 && sscanf(buf, "%lf", &v) == 1 &&
        v >= 0.0 && v <= 1.0) g_glassTone = v;
    fclose(fp);
}
static double glassToneVal(void) { glassToneLoad(); return g_glassTone; }
static void glassToneSave(void) {
    if (!g_root[0]) preparePaths();
    char p[MAX_PATH], dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents", g_root); mkdir(dir, 0755);
    snprintf(p, sizeof(p), "%s/Documents/glass-tone.cfg", g_root);
    FILE *fp = fopen(p, "w"); if (!fp) return;
    fprintf(fp, "%.3f\n", g_glassTone); fclose(fp);
}
static int g_glassToneGen; static int g_glassToneDirty; static double g_glassToneSaveAt;
static void glassToneFlush(void) {   /* perf.tone:退后台/恢复默认时落盘 */
    if (!g_glassToneDirty) return;
    g_glassToneDirty = 0; glassToneSave();
}
static void glassToneSet(double v) {
    glassToneLoad();
    if (v < 0.0) v = 0.0; if (v > 1.0) v = 1.0;
    if (fabs(v - g_glassTone) > 0.001) g_glassToneGen++;
    g_glassTone = v; g_glassToneDirty = 1;
    /* perf.tone:滑杆连续回调不再每帧fopen写盘+同步日志,0.8s至多落一次;
       实时预览/全局刷新照常,动画不砍。 */
    double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (now - g_glassToneSaveAt >= 0.8) { g_glassToneSaveAt = now; glassToneFlush(); }
}
/* 白雾有效浓度:默认0.5原样;往透明端线性减到0;往色调端加浓封顶0.65。
   2026-12-26真机:旧斜率0.70/封顶0.50在系统色调偏不透明时被盖住,
   滑杆肉眼无差;加大斜率与封顶,透明端另靠clear样式切换出可见变化。 */
static double glassOverlayEff(double overlay) {
    double t = glassToneVal();
    if (t <= 0.5) return overlay * (t / 0.5);
    double e = overlay + (t - 0.5) * 1.10;
    return e > 0.65 ? 0.65 : e;
}
/* glass.unify 普通玻璃按钮不再垫白面,底色置空跟随系统 */

/* 液态玻璃材质：优先系统 UIGlassEffect（iOS 26+，跟随系统透明度设置），
   不可用回退 ultraThin 毛玻璃；系统开「降低透明度」返回 NULL 走不透明底。
   所有新 API 先 respondsToSelector 探测再调，探测不到就回退，绝不硬调。 */
static id_t glassEffectEx(long style, int interactive, id_t tint) {
    if (UIAccessibilityIsReduceTransparencyEnabled()) return NULL;
    id_t gc = K("UIGlassEffect");
    if (gc) {
        id_t eff = NULL;
        /* 官方透折射:UIGlassEffect.Style clear=1(很透、边缘折射,tab bar 长按透镜),
           regular=0 是雾面毛玻璃,长按盖在图标/文字上就是一整块白。
           交互透镜一律 clear,静态玻璃 regular;clear 建不出才回 regular。
           style>=0 时显式指定样式,与 interactive 解耦:系统玻璃按钮
           (glassButtonConfiguration)就是 regular 样式+可交互,不是 clear;
           展开控件要和快捷工具按钮同色同液态,必须走 regular+interactive,
           旧版 interactive=1 被绑死 clear,尖部采样浅蓝背景发白发淡,
           和按钮的雾面白玻璃完全两种材质(2026-12-26 00:54真机截图)。 */
        /* 默认 regular:系统按 Liquid Glass 滑杆(透明↔色调)与
           降低透明度自动渲染;不写死 clear 冒充跟随系统。
           仅调用方显式 style=clear 的透镜才用 clear。 */
        long gstyle = style >= 0 ? style : CE_GLASS_STYLE_REGULAR;
        if (respondsTo(gc, "glassEffectWithStyle:")) eff = mLong(gc, "glassEffectWithStyle:", gstyle);
        if (!eff && gstyle == CE_GLASS_STYLE_CLEAR && respondsTo(gc, "glassEffectWithStyle:"))
            eff = mLong(gc, "glassEffectWithStyle:", 0);
        if (!eff && respondsTo(gc, "effectWithStyle:")) eff = mLong(gc, "effectWithStyle:", gstyle);
        if (!eff) {
            id_t a = m0(gc, "alloc");
            if (a && respondsTo(a, "initWithStyle:")) eff = mLong(a, "initWithStyle:", gstyle);
            else if (a && respondsTo(a, "init")) eff = m0(a, "init");
        }
        if (eff && isKindOf(eff, "UIVisualEffect")) {
            /* iOS27 真接口:UIGlassEffect.isInteractive, setter=setIsInteractive:
               旧代码写 setInteractive:(不存在) respondsTo 恒假,长按折射从未开启=根因 */
            if (respondsTo(eff, "setIsInteractive:")) vBool(eff, "setIsInteractive:", interactive ? 1 : 0);
            else if (respondsTo(eff, "setInteractive:")) vBool(eff, "setInteractive:", interactive ? 1 : 0);
            { static int logged; if (!logged && interactive) { logged = 1;
                crumbLog("UIGlassEffect clear透折射 style=%ld isInteractive=%d setter=%d",
                         respondsTo(eff, "style") ? (long)mLL(eff, "style") : -1,
                         respondsTo(eff, "isInteractive") ? (mBool0(eff, "isInteractive") ? 1 : 0) : -1,
                         respondsTo(eff, "setIsInteractive:") ? 1 : 0); } }
            if (tint && isKindOf(tint, "UIColor") && respondsTo(eff, "setTintColor:"))
                v1(eff, "setTintColor:", tint);
            return eff;
        }
    }
    id_t fxCls = K("UIBlurEffect");
    if (fxCls && respondsTo(fxCls, "effectWithStyle:")) {
        id_t b = mLong(fxCls, "effectWithStyle:", 11);   /* systemUltraThinMaterialLight */
        if (!b) b = mLong(fxCls, "effectWithStyle:", 1);
        if (b && isKindOf(b, "UIVisualEffect")) return b;
    }
    return NULL;
}
/* ===== 统一液态玻璃组件 =====
   applyGlass(host,...)：在 host 最底层垫 UIVisualEffectView 玻璃层（tag 标记），
   玻璃层 userInteraction=NO 不挡触摸，按钮/行本体照常接收点击；
   tint=语义色（主蓝/危险红/成功绿/普通白），overlay=玻璃上垫的半透语义色浓度（保文字可读）；
   降低透明度或无可用材质时移除玻璃层、host 回不透明底 opaque。
   参数存 associated object，系统透明度变化时 refreshGlassTree 原地刷新，不重建页面防闪屏。 */
/* CE_GLASS_TAG 见 01 令牌配置中心 */
static char kGlassTint, kGlassOverlay, kGlassInter, kGlassOpaque, kGlassRadius, kGlassStyle;
/* 2.7定版浮层液态玻璃开关:applyLiquidGlass/applyGlassUnified置旗调
   applyGlassEx走其下真液态玻璃实现;其余applyGlass/applyGlassRow
   内容卡走扁平白卡。kCeLiquidMark记在宿主上:主题/透明度刷新
   (refreshGlassOne297)直调applyGlassEx无旗,靠标记保留玻璃不刷回白卡。 */
static int g_ceLiquidFloat;
static char kCeLiquidMark;
static id_t glassLayerOf(id_t host) {
    if (!host) return NULL;
    id_t subs = respondsTo(host, "subviews") ? m0(host, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && respondsTo(sv, "tag") && ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == CE_GLASS_TAG)
            return sv;
    }
    return NULL;
}
/* build387 按压判重键(原10c小八分发,2.7随涂鸦删除搬此):13 onTapDown
   查此键决定是否叠tap缩放;无写入方时恒走tapFeedback。 */
static char kXB383Press;
/* build385 文字实测宽(sizeWithAttributes,失败按字宽估算兜底;原10c搬此,
   22b/23 仍用) */
static double xb385TextW(const char *title,double fs,double weight){
    if(!title||!title[0]) return 0;
    if(fs<=0) fs=15.0;
    id_t font=mDD(K("UIFont"),"systemFontOfSize:weight:",fs,weight);
    id_t attrs=m0(K("NSMutableDictionary"),"dictionary");
    if(attrs&&font) m2(attrs,"setObject:forKey:",font,ns("NSFont"));
    id_t s=ns(title);
    if(s&&attrs&&respondsTo(s,"sizeWithAttributes:")){
        CGSize_t sz=((CGSize_t(*)(id_t,SEL_T,id_t))objc_msgSend)(s,S("sizeWithAttributes:"),attrs);
        if(sz.w>0) return sz.w;
    }
    double w=0; for(const unsigned char *p=(const unsigned char*)title;*p;){
        if(*p>=0xE0){ w+=fs; p+=3; } else if(*p>=0xC0){ w+=fs*0.8; p+=2; }
        else { w+=fs*0.55; p++; } }
    return w;
}
static void applyGlassEx(id_t host, double radius, id_t tint, double overlay, int interactive, id_t opaque, long style) {
    if (!host) return;
    /* 闪退根治(2026-12-25真机CRASH):host本身是UIVisualEffectView时
       直接insertSubview玻璃层=NSInternalInconsistencyException崩。
       误传玻璃层进来一律改挂其contentView,全仓同类调用防同崩。 */
    if (isKindOf(host, "UIVisualEffectView") && respondsTo(host, "contentView")) {
        id_t cv = m0(host, "contentView");
        if (cv) host = cv;
    }
    if (g_ceLiquidFloat) objc_setAssociatedObject(host, &kCeLiquidMark, numd(1.0), 1);
    if (!g_ceLiquidFloat && !objc_getAssociatedObject(host, &kCeLiquidMark)) {
      /* 2.7 酷安风扁平白卡:摘液态玻璃层,饱和tint实心/其余白卡,圆角封顶20(胶囊保持) */
      id_t gv0 = glassLayerOf(host);
      if (gv0) v0(gv0, "removeFromSuperview");
      id_t bg27 = ceCard();
      if (tint) { id_t rt = ceResolved(tint);
        if (rt && respondsTo(rt, "CGColor") &&
            CGColorGetNumberOfComponents(m0(rt, "CGColor")) >= 3) {
          const double *tc = CGColorGetComponents(m0(rt, "CGColor"));
          double mx = tc[0], mn = tc[0];
          if (tc[1] > mx) mx = tc[1]; if (tc[2] > mx) mx = tc[2];
          if (tc[1] < mn) mn = tc[1]; if (tc[2] < mn) mn = tc[2];
          if (mx - mn > 0.18 && CGColorGetAlpha(m0(rt, "CGColor")) >= 0.20) bg27 = tint;
        } }
      v1(host, "setBackgroundColor:", bg27);
      CGRect_t hf27 = frameOf(host);
      double r27 = radius;
      if (hf27.size.h > 0 && r27 < hf27.size.h / 2.0 && r27 > 20.0) r27 = 20.0;
      id_t hl27 = m0(host, "layer");
      if (hl27) { mD(hl27, "setCornerRadius:", r27);
        if (respondsTo(hl27, "setCornerCurve:")) v1(hl27, "setCornerCurve:", ns("continuous")); }
      objc_setAssociatedObject(host, &kGlassTint, tint, 1);
      objc_setAssociatedObject(host, &kGlassOpaque, opaque, 1);
      objc_setAssociatedObject(host, &kGlassRadius, numd(radius), 1);
      objc_setAssociatedObject(host, &kGlassOverlay, numd(overlay), 1);
      objc_setAssociatedObject(host, &kGlassInter, numd(interactive ? 1 : 0), 1);
      objc_setAssociatedObject(host, &kGlassStyle, numd((double)style), 1);
      return;
    }
    /* 2.7定版浮层圆角封顶:非胶囊封顶20(展开面板散写28不再巨型圆角),
       胶囊(底栏/输入栏/搜索钮radius>=高/2-0.5)保持。 */
    { CGRect_t hfL = frameOf(host);
      double mnL = hfL.size.w < hfL.size.h ? hfL.size.w : hfL.size.h;
      if (radius > 20.0 && !(mnL > 0 && radius >= mnL / 2.0 - 0.5)) radius = 20.0; }
    /* 垫色封顶：旧版 0.42~0.58 半透实色垫在玻璃上，把折射/透明全盖住，看着就是实色按钮。
       语义色改走玻璃自身 tintColor，垫色只留极淡一层保对比。 */
    /* 2.0 无色液态玻璃：忽略语义 tint/垫色，透明胶囊透出下层、边缘高光；
       overlay 只留极淡白雾；降低透明度回退不透明浅灰。 */
    /* 3.7 全量真玻璃：尊重调用方 tint——饱和色走玻璃 tintColor（彩色按钮），
       白/淡色/NULL 走无色透明玻璃；白雾垫层封顶 0.10，旧版 0.35~0.55 白雾
       盖在玻璃上把折射全糊掉，看着就是白卡（绑定行/弹窗/主页卡同病）。 */
    id_t origTint = tint;   /* theme.settings 存档原tint,雾色处理不覆盖(石墨灰切回可逆) */
    if (tint) tint = ceResolved(tint);   /* theme.dark 动态 tint 按生效 trait 解析再判饱和 */
    if (tint && respondsTo(tint, "CGColor") &&
        CGColorGetNumberOfComponents(m0(tint, "CGColor")) >= 3) {
        /* 灰度色只有2个分量,读 tc[2] 越界;分量不足按无色玻璃处理 */
        const double *tc = CGColorGetComponents(m0(tint, "CGColor"));
        double mx = tc[0], mn = tc[0];
        if (tc[1] > mx) mx = tc[1]; if (tc[2] > mx) mx = tc[2];
        if (tc[1] < mn) mn = tc[1]; if (tc[2] < mn) mn = tc[2];
        /* +面板整块蓝色根因(2026-12-25 23:48真机):淡蓝tint alpha=0.10
           只看RGB饱和度被误判彩色实心,alpha强升0.80整块变蓝。
           淡色保留原alpha,只有实心彩色才升0.80保饱和。 */
        { double ta = CGColorGetAlpha(m0(tint, "CGColor"));
          /* 彩色tint alpha随全局色调缩放:透明端变透/色调端变浓,
             旧版恒0.80滑杆对彩色按钮无作用(2026-12-26真机) */
          double base = ta < 0.20 ? ta : 0.80;
          double scaled = base * (0.55 + 0.90 * glassToneVal());
          if (scaled < 0.35) scaled = 0.35; if (scaled > 0.95) scaled = 0.95;
          tint = (mx - mn > 0.18) ? tinted(tint, ta < 0.20 ? ta : scaled) : NULL; }
    } else tint = NULL;
    if (overlay > CE_TOOL_GLASS_OVERLAY) overlay = CE_TOOL_GLASS_OVERLAY;   /* ai.db102 垫色封顶同工具栏容器白雾 */
    /* clear 交互透镜零白雾,否则折射被垫层糊掉;regular 样式(同系统
       玻璃按钮)保留白雾 tint,雾面白与按钮一致,不发白发淡 */
    if (interactive && style != CE_GLASS_STYLE_REGULAR) overlay = 0.0;
    /* 白矩形框根治:白雾不再垫 contentView——它是矩形层,不跟玻璃圆角形状,
       真机在每张卡/按钮里留一圈隐隐约约的白色矩形边。白雾改走玻璃自身
       tintColor(白+overlay alpha),跟随 cornerConfiguration 圆角形状出色,
       contentView 恒透明,矩形边无从产生。彩色 tint 已有则不叠白。 */
    { double effOv = glassOverlayEff(overlay);   /* 全局色调:白雾浓度随滑杆 */
      if (!tint && effOv > 0.004) tint = ceGlassMist(effOv); }   /* theme.dark 深雾 */
    opaque = opaque ? ceThemeOpaque(opaque) : ceCard();   /* theme.dark 浅垫底归一动态,降低透明度不留白 */
    /* 强度由 regular 玻璃本体跟随系统滑杆 + 白雾 overlay 插值,
       不再低 tone 切 clear(那是写死透明档,与系统设置叠加失真) */
    long effStyle = style;
    id_t eff = glassEffectEx(effStyle, interactive, tint);
    id_t gv = glassLayerOf(host);
    if (!eff || !K("UIVisualEffectView")) {
        if (gv) v0(gv, "removeFromSuperview");
        v1(host, "setBackgroundColor:", opaque ? opaque : ceCard());
        return;
    }
    CGRect_t hf = frameOf(host);
    if (!gv) {
        gv = m0((id_t)C("UIVisualEffectView"), "alloc");
        gv = (gv && respondsTo(gv, "initWithEffect:")) ? m1(gv, "initWithEffect:", eff) : NULL;
        if (gv) gv = m0(gv, "autorelease");   /* init 后再 autorelease，顺序不可反 */
        if (!gv) { v1(host, "setBackgroundColor:", opaque ? opaque : ceCard()); return; }
        v1Long(gv, "setTag:", CE_GLASS_TAG);
        vBool(gv, "setUserInteractionEnabled:", 0);          /* 不挡触摸 */
        v1Long(gv, "setAutoresizingMask:", 18);              /* 跟随 host 尺寸 */
        if (respondsTo(host, "insertSubview:atIndex:"))
            mCN(host, "insertSubview:atIndex:", gv, 0);      /* 垫在所有内容下面 */
        else v1(host, "addSubview:", gv);
    } else {
        /* 根因修复（2026-12-24 切换闪屏）：旧版每次 applyGlass 都新建 UIGlassEffect
           并 setEffect:，系统对新 effect 首帧材质淡入=按钮闪。已有同类 effect 时
           只改它的 tint/interactive，不换 effect 对象，玻璃不重采样不淡入。 */
        id_t oldEff = respondsTo(gv, "effect") ? m0(gv, "effect") : NULL;
        int sameKind = oldEff && eff &&
            ((isKindOf(oldEff, "UIGlassEffect") && isKindOf(eff, "UIGlassEffect")) ||
             (isKindOf(oldEff, "UIBlurEffect") && isKindOf(eff, "UIBlurEffect")));
        /* regular<->clear 样式不同必须换 effect 对象,原地改 tint/interactive
           变不了透度,旧雾面白块会一直留着 */
        if (sameKind && isKindOf(oldEff, "UIGlassEffect") &&
            respondsTo(oldEff, "style") && respondsTo(eff, "style") &&
            mLL(oldEff, "style") != mLL(eff, "style")) sameKind = 0;
        if (sameKind) {
            /* 气泡抽搐根治：同色 tint 不重设。旧版每次 applyGlass 都 setTintColor:
               一个新颜色对象（值相同），系统按材质变更重采样，底色从无到有淡入。 */
            id_t oldTint = respondsTo(oldEff, "tintColor") ? m0(oldEff, "tintColor") : NULL;
            int tintSame = 0;
            if (!tint && (!oldTint || CGColorGetAlpha(m0(oldTint, "CGColor")) < 0.01)) tintSame = 1;
            if (tint && oldTint && respondsTo(tint, "CGColor") && respondsTo(oldTint, "CGColor") &&
                CGColorGetNumberOfComponents(m0(tint, "CGColor")) >= 3 &&
                CGColorGetNumberOfComponents(m0(oldTint, "CGColor")) >= 3) {
                const double *a = CGColorGetComponents(m0(tint, "CGColor"));
                const double *b = CGColorGetComponents(m0(oldTint, "CGColor"));
                if (a && b && fabs(a[0]-b[0])<0.004 && fabs(a[1]-b[1])<0.004 &&
                    fabs(a[2]-b[2])<0.004 &&
                    fabs(CGColorGetAlpha(m0(tint,"CGColor"))-CGColorGetAlpha(m0(oldTint,"CGColor")))<0.004)
                    tintSame = 1;
            }
            if (respondsTo(oldEff, "setIsInteractive:") &&
                (!respondsTo(oldEff, "isInteractive") ||
                 (mBool0(oldEff, "isInteractive") ? 1 : 0) != (interactive ? 1 : 0)))
                vBool(oldEff, "setIsInteractive:", interactive ? 1 : 0);
            if (!tintSame && respondsTo(oldEff, "setTintColor:"))
                v1(oldEff, "setTintColor:", tint ? tint : m0(K("UIColor"), "clearColor"));
        } else if (respondsTo(gv, "setEffect:")) {
            v1(gv, "setEffect:", eff);
        }
    }
    { CGRect_t gf = frameOf(gv);
      if (gf.origin.x != 0 || gf.origin.y != 0 ||
          gf.size.w != hf.size.w || gf.size.h != hf.size.h)
          vR(gv, "setFrame:", RECT(0, 0, hf.size.w, hf.size.h)); }
    /* 系统级液态玻璃形状走 cornerConfiguration(胶囊/统一圆角),clipsToBounds 必须关:
       旧版 clips+layer.cornerRadius 把玻璃裁成普通圆角块,长按折射/放大被裁掉,
       看着就是普通毛玻璃。无 UIGlassEffect 的毛玻璃回退才用裁剪圆角。 */
    { id_t curEff = respondsTo(gv, "effect") ? m0(gv, "effect") : NULL;
      int realGlass = curEff && isKindOf(curEff, "UIGlassEffect");
      id_t ccCls = K("UICornerConfiguration");
      if (realGlass && ccCls && respondsTo(gv, "setCornerConfiguration:")) {
          id_t cc = NULL;
          if (radius >= hf.size.h / 2.0 - 0.5 && respondsTo(ccCls, "capsuleConfiguration"))
              cc = m0(ccCls, "capsuleConfiguration");
          else if (respondsTo(ccCls, "configurationWithUniformRadius:") && K("UICornerRadius") &&
                   respondsTo(K("UICornerRadius"), "fixedRadius:"))
              cc = m1(ccCls, "configurationWithUniformRadius:",
                      mD(K("UICornerRadius"), "fixedRadius:", radius));
          if (cc) v1(gv, "setCornerConfiguration:", cc);
          vBool(gv, "setClipsToBounds:", 0);
          id_t gl2 = respondsTo(gv, "layer") ? m0(gv, "layer") : NULL;
          if (gl2) { vBool(gl2, "setMasksToBounds:", 0); mD(gl2, "setBorderWidth:", 0.0); }
      } else {
          vBool(gv, "setClipsToBounds:", 1);
          id_t gl = respondsTo(gv, "layer") ? m0(gv, "layer") : NULL;
          if (gl) {
              mD(gl, "setCornerRadius:", radius);
              if (respondsTo(gl, "setCornerCurve:")) v1(gl, "setCornerCurve:", ns("continuous"));
              vBool(gl, "setMasksToBounds:", 1);
              mD(gl, "setBorderWidth:", 0.0);
          }
      } }
    id_t content = respondsTo(gv, "contentView") ? m0(gv, "contentView") : NULL;
    if (content) {
        /* 不动 contentView frame：它是 effectView 内部布局，改 frame 会压扁玻璃采样区 */
        v1Long(content, "setAutoresizingMask:", 18);
        vBool(content, "setUserInteractionEnabled:", 0);
        /* 白矩形框根治:contentView 恒透明(白雾已改走玻璃 tintColor),
           旧版矩形白垫层整层删除;再按玻璃同圆角裁剪兜底,系统内部给
           contentView 垫任何底色也出不了矩形边。 */
        v1(content, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(content, "setOpaque:", 0);
        vBool(content, "setClipsToBounds:", 1);
        id_t cl = respondsTo(content, "layer") ? m0(content, "layer") : NULL;
        if (cl) {
            mD(cl, "setCornerRadius:", radius);
            if (respondsTo(cl, "setCornerCurve:")) v1(cl, "setCornerCurve:", ns("continuous"));
            vBool(cl, "setMasksToBounds:", 1);
            mD(cl, "setBorderWidth:", 0.0);
            v1(cl, "setBackgroundColor:", m0(m0(K("UIColor"), "clearColor"), "CGColor"));
        }
    }
    /* legacy.blurtint:旧系统高斯模糊(UIBlurEffect)没有 tintColor,饱和 tint
       会被吞掉变白雾(彩色按钮/选中态丢色、白字看不清)。模糊层 contentView
       垫一层同色半透 overlay(跟随圆角裁切),透出模糊又保对比;
       iOS26 真玻璃不走此路,视觉零变化。 */
    if (content) {
        id_t curEff2 = respondsTo(gv, "effect") ? m0(gv, "effect") : NULL;
        int isBlur = curEff2 && isKindOf(curEff2, "UIBlurEffect");
        id_t tov = mLong(content, "viewWithTag:", 987003L);
        if (isBlur && tint) {
            if (!tov) {
                tov = initFrame(C("UIView"), RECT(0, 0, hf.size.w, hf.size.h));
                v1Long(tov, "setTag:", 987003L);
                v1Long(tov, "setAutoresizingMask:", 18);
                vBool(tov, "setUserInteractionEnabled:", 0);
                v1(content, "addSubview:", tov);
            }
            double ta2 = respondsTo(tint, "CGColor") ? CGColorGetAlpha(m0(tint, "CGColor")) : 0.3;
            v1(tov, "setBackgroundColor:", ta2 > 0.60 ? tinted(tint, 0.60) : tint);
            vR(tov, "setFrame:", RECT(0, 0, hf.size.w, hf.size.h));
            vBool(tov, "setHidden:", 0);
        } else if (tov) vBool(tov, "setHidden:", 1);
    }
    v1(host, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    /* 宿主层圆角与玻璃形状同值,两套圆角叠不出双边框感 */
    { id_t hl2 = respondsTo(host, "layer") ? m0(host, "layer") : NULL;
      if (hl2) {
          mD(hl2, "setCornerRadius:", radius);
          if (respondsTo(hl2, "setCornerCurve:")) v1(hl2, "setCornerCurve:", ns("continuous"));
          mD(hl2, "setBorderWidth:", 0.0);
      } }
    if (interactive) {  /* 透镜宿主不带阴影/描边黑边,折射边缘干净 */
        id_t hl = respondsTo(host, "layer") ? m0(host, "layer") : NULL;
        if (hl) { vFloat(hl, "setShadowOpacity:", 0.0f); mD(hl, "setBorderWidth:", 0.0); }
        vBool(host, "setOpaque:", 0);
    }
    /* 存参数供系统透明度变化时原地刷新（RETAIN_NONATOMIC=1） */
    objc_setAssociatedObject(gv, &kGlassTint, origTint, 1); /* theme.settings 原tint存档 */
    objc_setAssociatedObject(gv, &kGlassOverlay, numd(overlay), 1);
    objc_setAssociatedObject(gv, &kGlassInter, numd(interactive ? 1.0 : 0.0), 1);
    objc_setAssociatedObject(gv, &kGlassOpaque, opaque, 1);
    objc_setAssociatedObject(gv, &kGlassRadius, numd(radius), 1);
    objc_setAssociatedObject(gv, &kGlassStyle, numd((double)style), 1);
}
static void applyGlassUnified(id_t host, double radius);
static void applyGlass(id_t host, double radius, id_t tint, double overlay, int interactive, id_t opaque) {
    /* 2.7定版:applyGlass=内容白卡,显式调用即摘浮层液态标记
       (刷新路径直调applyGlassEx不经此,标记保留不刷回白卡) */
    if (host) objc_setAssociatedObject(host, &kCeLiquidMark, NULL, 1);
    applyGlassEx(host, radius, tint, overlay, interactive, opaque, -1);
}
/* glass.unify 三处同配方(2026-12-26 20:45截图95AB:头像胶囊/工具面板/
   输入栏液态不一样):根因三条路径——胶囊/输入栏style=-1滑杆<0.30被翻
   clear高透、面板显式regular雾面+interactive=1、胶囊dbRound裁边+阴影
   输入栏roundView不裁。统一容器配方:显式regular(滑杆不翻样式)+
   interactive=0(容器不抢透镜,内部按钮系统配置管)+tint=nil只留同浓度
   白雾overlay0.10随滑杆同幅变化+降低透明度回退ceCard,跟随系统
   UIGlassEffect本体深浅/色调。长按透镜仍clear档不并入容器档。 */
static void applyGlassUnified(id_t host, double radius) {
    /* 2.7定版:浮层统一液态玻璃(底栏/顶部胶囊/快捷输入栏/展开面板/
       表情面板/抽屉卡/弹窗外框/搜索钮),半透明模糊+高光描边;
       内容卡走applyGlass白卡,不再混用。配方同ai.db102工具栏容器。 */
    g_ceLiquidFloat = 1;
    applyGlassEx(host, radius, NULL, CE_TOOL_GLASS_OVERLAY, 0, ceCard(), CE_GLASS_STYLE_REGULAR);
    g_ceLiquidFloat = 0;
}
/* 浮层液态玻璃(带tint版):底栏/选中圆等需语义染色的浮层用。 */
static void applyLiquidGlass(id_t host, double radius, id_t tint) {
    g_ceLiquidFloat = 1;
    applyGlassEx(host, radius, tint, 0.10, 0, ceCard(), CE_GLASS_STYLE_REGULAR);
    g_ceLiquidFloat = 0;
}
/* 胶囊选中切换闪根因:摘旧玻璃+新建 UIGlassEffect 首帧材质淡入。
   改新旧玻璃交叉淡化(同弹窗 dur 优雅曲线):新层淡入盖旧层,
   旧层淡出后移除;连点多层各自退场不串。初建无旧层直接 applyGlass。 */
/* 深蓝实心填充层(2026-12-25 真机:区服/页签选中仍浅蓝根因):
   applyGlass 饱和 tint 只走 UIGlassEffect tintColor(0.80 alpha 玻璃染色),
   垫在浅色轨道/背景上被稀释成浅蓝,不是 p2 主按钮的深蓝实心;
   prominentGlass/分段靠 baseBackgroundColor/selectedSegmentTintColor 实色才深。
   选中指示/徽章/回退主按钮在玻璃层上(aboveGlass=1,指示无文字)或玻璃与
   文字之间(aboveGlass=0,按钮)垫一层 CE_PRIMARY 实心,色值只走令牌。 */
#define CE_PRIMARY_FILL_TAG 987002L
static void cePrimarySolidFill(id_t host, double radius, int aboveGlass) {
    if (!host) return;
    if (isKindOf(host, "UIVisualEffectView") && respondsTo(host, "contentView")) {
        id_t cv = m0(host, "contentView");
        if (cv) host = cv;   /* 同applyGlass:effectView本身不许直接加子视图 */
    }
    id_t fill = mLong(host, "viewWithTag:", CE_PRIMARY_FILL_TAG);
    CGRect_t hf = frameOf(host);
    if (!fill) {
        fill = initFrame(C("UIView"), RECT(0, 0, hf.size.w, hf.size.h));
        v1Long(fill, "setTag:", CE_PRIMARY_FILL_TAG);
        v1Long(fill, "setAutoresizingMask:", 18);
        vBool(fill, "setUserInteractionEnabled:", 0);
        if (aboveGlass) v1(host, "addSubview:", fill);
        else if (respondsTo(host, "insertSubview:atIndex:"))
            mCN(host, "insertSubview:atIndex:", fill, glassLayerOf(host) ? 1L : 0L);
        else v1(host, "addSubview:", fill);
    }
    vBool(fill, "setHidden:", 0);   /* 复用曾被隐藏的填充层必须重新显示 */
    vR(fill, "setFrame:", RECT(0, 0, hf.size.w, hf.size.h));
    v1(fill, "setBackgroundColor:", cePrimaryBlue());
    roundView(fill, radius); vBool(fill, "setClipsToBounds:", 1);
}
/* 交互玻璃透镜触摸:UIGlassEffect interactive 只认玻璃视图自己的触摸,
   玻璃层 userInteraction=NO 时长按永远不折射(旧版 dock/胶囊长按没系统效果根因)。
   透镜宿主(指示/胶囊)开触摸,手势挂宿主/父容器照常收到,内容层不挡。 */
static void glassLensTouch(id_t host) {
    if (!host) return;
    vBool(host, "setUserInteractionEnabled:", 1);
    vBool(host, "setClipsToBounds:", 0);
    id_t gv = glassLayerOf(host);
    if (gv) {
        vBool(gv, "setUserInteractionEnabled:", 1);
        vBool(gv, "setClipsToBounds:", 0);
        id_t content = respondsTo(gv, "contentView") ? m0(gv, "contentView") : NULL;
        if (content) vBool(content, "setUserInteractionEnabled:", 0);
    }
}
/* 系统玻璃按钮配置(iOS26+):glass/prominentGlass 自带长按折射/放大/回弹,
   是按钮的系统级液态玻璃正路;旧版自垫玻璃层+关触摸只有静态毛玻璃。
   不可用/降低透明度返回 0,调用方回退 applyGlass。 */
static char kBtnCfgFs, kBtnCfgProm, kBtnCfgTint, kBtnCfgFg;
static int glassBtnConfig(id_t b, const char *title, double fs, double weight,
                          int prominent, id_t tint, id_t fg) {
    if (!b || UIAccessibilityIsReduceTransparencyEnabled()) return 0;
    id_t cfgCls = K("UIButtonConfiguration");
    const char *sel = prominent ? "prominentGlassButtonConfiguration" : "glassButtonConfiguration";
    if (!cfgCls || !respondsTo(cfgCls, sel) || !respondsTo(b, "setConfiguration:")) return 0;
    id_t cfg = m0(cfgCls, sel);
    if (!cfg) return 0;
    if (respondsTo(cfg, "setCornerStyle:")) v1Long(cfg, "setCornerStyle:", 4); /* Capsule=4 */
    if (respondsTo(cfg, "setTitle:")) v1(cfg, "setTitle:", ns(title));
    if (fg && respondsTo(cfg, "setBaseForegroundColor:")) v1(cfg, "setBaseForegroundColor:", fg);
    /* prominentGlass 的玻璃色走 baseBackgroundColor(系统折射带色),
       只 setTintColor 只染文字/图标,玻璃本体不变色 */
    /* 状态切换必须清旧底:prominent 深蓝切回普通玻璃时只换新 cfg 不清
       baseBackgroundColor/实心填充层,真机残留深蓝底+蓝字看不清(范围钮)。
       普通态显式置空底色,填充层一律隐藏,配置路径自己管底色。 */
    if (respondsTo(cfg, "setBaseBackgroundColor:"))
        v1(cfg, "setBaseBackgroundColor:",
           (prominent && tint) ? tint : NULL);   /* glass.unify 普通玻璃按钮底色置空跟随系统,不垫白面 */
    { id_t fill = mLong(b, "viewWithTag:", CE_PRIMARY_FILL_TAG);
      if (fill) vBool(fill, "setHidden:", 1); }
    if (respondsTo(cfg, "setTitleLineBreakMode:")) v1Long(cfg, "setTitleLineBreakMode:", 4);
    if (respondsTo(cfg, "setContentInsets:")) {
        UIEdgeInsets_t ins = { 0, 4, 0, 4 };
        ((void(*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(cfg, S("setContentInsets:"), ins);
    }
    /* 字号/字重/字色走 attributedTitle,配置刷新不冲掉 */
    { id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
      id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:", fs, weight);
      if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
      if (attrs && fg) m2(attrs, "setObject:forKey:", fg, ns("NSColor"));
      id_t at = m0((id_t)C("NSAttributedString"), "alloc");
      at = (at && respondsTo(at, "initWithString:attributes:"))
          ? m2(at, "initWithString:attributes:", ns(title), attrs) : NULL;
      if (at) { at = m0(at, "autorelease");
                if (respondsTo(cfg, "setAttributedTitle:")) v1(cfg, "setAttributedTitle:", at); } }
    v1(b, "setConfiguration:", cfg);
    /* scope.titleforce:真机范围钮样式/顶部已切全部包,文字仍停只当前包——
       只写 configuration.title/attributedTitle 时旧 setTitle 通道标题残留盖住新字。
       配置后强制三通道同字:legacy title+attributedTitle+configuration。 */
    ceNoAnim(^{
        mCN(b, "setTitle:forState:", ns(title), 0);
        mCN(b, "setTitle:forState:", ns(title), 1);
        mCN(b, "setTitle:forState:", ns(title), 2);
        mCN(b, "setTitle:forState:", ns(title), 4);
    });
    vBool(b, "setClipsToBounds:", 0);   /* 长按系统透镜不被切割,与其他按钮一致 bottom.longpress */
    { id_t bl2 = m0(b, "layer"); if (bl2) vBool(bl2, "setMasksToBounds:", 0); }
    objc_setAssociatedObject(b, &kBtnCfgFs, numd(fs), 1);
    objc_setAssociatedObject(b, &kBtnCfgProm, numd(prominent ? 1.0 : 0.0), 1);
    objc_setAssociatedObject(b, &kBtnCfgTint, tint, 1);
    objc_setAssociatedObject(b, &kBtnCfgFg, fg, 1);
    if (tint) v1(b, "setTintColor:", tint);
    v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (fg) { mCN(b, "setTitleColor:forState:", fg, 0);
              mCN(b, "setTitleColor:forState:", fg, 1); }   /* 深蓝底必白字,普通态蓝字,不残留旧字色 */
    return 1;
}
/* 动态标题按钮(发送ID库条数/包名/整理确认等)换字同步玻璃配置,
   只 setTitle 会被 configuration.attributedTitle 盖住显示旧字。 */
static void btnRetitle(id_t b, const char *title) {
    if (!b || !title) return;
    /* 数字闪根治:同字不动;换字只原地改现有 configuration 的标题,
       不整按钮交叉淡化、不重建玻璃配置(两者都是闪+卡)。 */
    id_t cur = respondsTo(b, "currentTitle") ? m0(b, "currentTitle") : NULL;
    id_t cfg = respondsTo(b, "configuration") ? m0(b, "configuration") : NULL;
    id_t cfgT = (cfg && respondsTo(cfg, "title")) ? m0(cfg, "title") : NULL;
    /* btn.titleforce2 三通道同字才算同字:旧版只改configuration,
       legacy标题停在发送ID库,系统状态/配置刷新时两字来回变
       (22:45真机当前已入库/发送ID库来回变,不是闪) */
    if (cur && !strcmp(utf8(cur), title) &&
        (!cfgT || !strcmp(utf8(cfgT), title))) return;
    if (cfg && respondsTo(cfg, "copy")) {
        id_t nc = m0(cfg, "copy");
        if (nc) {
            ceNoAnim(^{
                if (respondsTo(nc, "setTitle:")) v1(nc, "setTitle:", ns(title));
                id_t fs = objc_getAssociatedObject(b, &kBtnCfgFs);
                id_t fg = objc_getAssociatedObject(b, &kBtnCfgFg);
                id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
                id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:",
                                fs ? mDouble(fs, "doubleValue") : 14.0, 0.30);
                if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
                if (attrs && fg) m2(attrs, "setObject:forKey:", fg, ns("NSColor"));
                id_t at = m0((id_t)C("NSAttributedString"), "alloc");
                at = (at && respondsTo(at, "initWithString:attributes:"))
                   ? m2(at, "initWithString:attributes:", ns(title), attrs) : NULL;
                if (at) { at = m0(at, "autorelease");
                          if (respondsTo(nc, "setAttributedTitle:"))
                              v1(nc, "setAttributedTitle:", at); }
                v1(b, "setConfiguration:", nc);
                /* legacy三通道强制同字 btn.titleforce2:普通/高亮/
                   禁用/选中全写,状态切换不再露旧字发送ID库 */
                mCN(b, "setTitle:forState:", ns(title), 0);
                mCN(b, "setTitle:forState:", ns(title), 1);
                mCN(b, "setTitle:forState:", ns(title), 2);
                mCN(b, "setTitle:forState:", ns(title), 4);
                if (at && respondsTo(b, "setAttributedTitle:forState:")) {
                    mCN(b, "setAttributedTitle:forState:", at, 0);
                    mCN(b, "setAttributedTitle:forState:", at, 1);
                    mCN(b, "setAttributedTitle:forState:", at, 2);
                    mCN(b, "setAttributedTitle:forState:", at, 4);
                }
            });
            v0(nc, "release");
            return;
        }
    }
    ceSetButtonTitle(b, title);
}
/* 二次确认统一口径(confirm.arm):待确认时按钮本身变红实心白字+倒计时,
   不靠顶部小灰字;超时自动恢复原标题原样式;执行前 disarm 停倒计时。
   同一时刻只许一个待确认,新 arm 先恢复旧的。restoreKind:0危险红字 1幽灵蓝字 */
static id_t g_confirmBtn; static double g_confirmDeadline; static int g_confirmGen;
static char g_confirmBase[160], g_confirmRestore[200]; static int g_confirmKind; static double g_confirmFs;
static void btnConfirmStyle(id_t b, const char *title, int armed) {
    if (!b) return;
    double fs = g_confirmFs > 0 ? g_confirmFs : 13.5;
    if (armed) {
        if (!glassBtnConfig(b, title, fs, 0.40, 0, ceRed(), ceRed())) {
            applyGlass(b, frameOf(b).size.h / 2.0, NULL, 0.0, 1, ceCard());
            v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        }
    } else if (g_confirmKind == 1) {
        if (!glassBtnConfig(b, title, fs, 0.30, 0, ceAccent(), ceAccent())) {
            applyGlass(b, frameOf(b).size.h / 2.0, NULL, 0.10, 1, ceCard());
            v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));   /* 清 armed 红底残留,防红底蓝字 */
        }
    } else {
        if (!glassBtnConfig(b, title, fs, 0.30, 0, ceRed(), ceRed())) {
            applyGlass(b, frameOf(b).size.h / 2.0, NULL, 0.10, 1, ceCard());
            v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));   /* 清 armed 红底残留,防红底红字 */
        }
    }
    /* legacy.btnconfirm:无玻璃配置回退路径 glassBtnConfig 没设字,旧系统补标题防旧字 */
    if (!K("UIGlassEffect") || UIAccessibilityIsReduceTransparencyEnabled()) {
        mCN(b, "setTitle:forState:", ns(title), 0);
        mCN(b, "setTitle:forState:", ns(title), 1);
    }
    mCN(b, "setTitleColor:forState:", armed ? ceRed() : (g_confirmKind == 1 ? ceAccent() : ceRed()), 0);
    roundView(b, frameOf(b).size.h / 2.0);
}
static void btnConfirmDisarm(int restore) {
    g_confirmGen++;
    if (g_confirmBtn) {
        if (restore) { btnConfirmStyle(g_confirmBtn, g_confirmRestore, 0);
            if (g_iconSummary) v1(g_iconSummary, "setTextColor:", ceMuted()); }
        v0(g_confirmBtn, "release"); g_confirmBtn = NULL;
    }
    g_confirmDeadline = 0;
}
static void onConfirmTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (!g_confirmBtn) return;
    double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    double left = g_confirmDeadline - now;
    if (left <= 0) { btnConfirmDisarm(1); return; }   /* 超时恢复原样 */
    char t[220]; int sec = (int)(left + 0.999); if (sec < 1) sec = 1;
    snprintf(t, sizeof(t), "%s（%ds）", g_confirmBase, sec);
    btnRetitle(g_confirmBtn, t);
    if (g_actionTarget)
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doConfirmTick:"), NULL, 0.25);
}
static int btnConfirmArmedFor(id_t b) { return b && g_confirmBtn == b; }   /* beta1确认绑按钮身份,重建新钮不绕过 */
static void btnConfirmArm(id_t b, const char *armedBase, const char *restoreTitle, int restoreKind, double fs) {
    if (!b) return;
    if (g_confirmBtn && g_confirmBtn != b) btnConfirmDisarm(1);
    if (g_confirmBtn == b) btnConfirmDisarm(0);
    g_confirmBtn = b; v0(b, "retain");
    snprintf(g_confirmBase, sizeof(g_confirmBase), "%s", armedBase ? armedBase : "再点一次确认");
    snprintf(g_confirmRestore, sizeof(g_confirmRestore), "%s", restoreTitle ? restoreTitle : "");
    g_confirmKind = restoreKind; g_confirmFs = fs;
    g_confirmDeadline = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970") + 5.0;
    char t[220]; snprintf(t, sizeof(t), "%s（5s）", g_confirmBase);
    btnConfirmStyle(b, t, 1);   /* 红实心白字,按钮本身就是提示 */
    if (g_actionTarget)
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doConfirmTick:"), NULL, 0.25);
}
/* 列表行专用（3.5 真系统液态玻璃）：每行都挂 UIGlassEffect 玻璃层，
   但只有可见区±一屏的行显示玻璃参与 backdrop 折射采样，离屏行隐藏玻璃层、
   回半透白底（快速滑入时不空白），看门狗定时器按滚动位置切换。
   100 行/页时同屏真玻璃约 10~20 行，滚动不卡；不再用半透白冒充玻璃。
   降低透明度时 glassEffect 返回 NULL，applyGlass 自动回不透明底。 */
/* CE_GLASS_ROW_MAX 见 01 令牌配置中心(初始容量)。
   登记表动态扩容:旧版固定 640 满后新行直接失管(玻璃 alpha 不再
   随滚动切换,离屏常驻 backdrop 采样/可见行不亮)。满时先回收
   已离树(superview 为空)槽位,仍满翻倍扩容;扩容失败才淘汰最旧
   离屏行给新行腾位,新行永不失管。登记 retain/注销 release 配对。 */
static id_t *g_glassRows = NULL;
static int g_glassRowN = 0;
static int g_glassRowCap = 0;
/* 注销第 i 槽:释放登记表 retain,末槽补位。调用方保证 i 合法。 */
static void glassRowUnregisterAt(int i) {
    id_t host = g_glassRows[i];
    g_glassRows[i] = g_glassRows[--g_glassRowN];
    g_glassRows[g_glassRowN] = NULL;
    /* build205 注销不release:全扫约4.8s一轮落在左关死点窗,
       注册表retain保活宁泄漏,不让延迟全扫dealloc宿主(UAF口径) */
    (void)host;
}
/* 回收已离树行槽位(superview 为空=已从列表移除),返回回收数 */
static int glassRowsReclaim(void) {
    int freed = 0;
    for (int i = g_glassRowN - 1; i >= 0; i--) {
        id_t host = g_glassRows[i];
        id_t sv = (host && respondsTo(host, "superview")) ? m0(host, "superview") : NULL;
        if (!host || !sv) { glassRowUnregisterAt(i); freed++; }
    }
    return freed;
}
static id_t g_glassTimer = NULL;
static char kGlassRowState;   /* 1=真玻璃显示中 0=离屏降级 */
static char kGlassRowToneGen; /* perf.glassrows:行已刷到的色调代次 */
static void glassRowSetState(id_t host, int on) {
    id_t st = objc_getAssociatedObject(host, &kGlassRowState);
    int cur = st ? (int)mDouble(st, "doubleValue") : -1;
    id_t gv = glassLayerOf(host);
    /* heat.glassalpha:降低透明度时applyGlass摘玻璃层,恢复时新建层alpha恒1;
       离屏行cur=0/on=0旧版直接return,alpha永不恢复0=全表backdrop采样。
       早退须alpha与目标一致才算已到位。 */
    if (cur == on && gv && respondsTo(gv, "alpha") &&
        ((on && mDouble(gv, "alpha") > 0.99) ||
         (!on && mDouble(gv, "alpha") < 0.01))) return;
    objc_setAssociatedObject(host, &kGlassRowState, numd(on ? 1.0 : 0.0), 1);
    /* 不再 setHidden 切换：玻璃层 unhide 首帧材质淡入=底色从无到有。
       离屏降级改 alpha 0 停放 heat.glass2:alpha 0.01 仍进合成树,
       全部注册行持续 backdrop 采样是常驻发热源;alpha 0
       被合成器整层剔除零采样,±1屏预热行仍 alpha1,滚入视口前已亮,
       关隐式动画瞬时切换,视觉不变。 */
    if (gv) {
        id_t txn = K("CATransaction");
        if (txn && respondsTo(txn, "begin")) v0(txn, "begin");
        if (txn && respondsTo(txn, "setDisableActions:")) vBool(txn, "setDisableActions:", 1);
        vBool(gv, "setHidden:", 0);
        mD(gv, "setAlpha:", on ? 1.0 : 0.0);   /* heat.glass2 离屏零采样 */
        if (txn && respondsTo(txn, "commit")) v0(txn, "commit");
    }
    if (!gv) { /* 2.7白卡行无玻璃层:恒实心白卡,不走离屏半透降级底 */
        v1(host, "setBackgroundColor:", ceCard());
    } else if (on) {
        v1(host, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    } else {
        v1(host, "setBackgroundColor:",
           UIAccessibilityIsReduceTransparencyEnabled()
               ? ceCard()
               : tinted(ceCard(), 0.55));   /* theme.dark 离屏行底随主题 */
    }
    id_t l = respondsTo(host, "layer") ? m0(host, "layer") : NULL;
    if (l) {
        mD(l, "setBorderWidth:", 0.0);                  /* 5.0 去手动白边，只留系统玻璃高光 */
    }
}
static void glassTimerPark(void) {
    if (g_glassTimer && respondsTo(g_glassTimer, "setFireDate:"))
        v1(g_glassTimer, "setFireDate:", m0(K("NSDate"), "distantFuture"));
}
static void glassRowsTick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    /* glassRowsTick 热回调不写面包屑;不可见停表不空转 heat.glass
       可见时恒0.4s不降频(用户口径),回页 glassTimerResume 唤醒 */
    if (g_appBackground || g_glassRowN == 0) { glassTimerPark(); return; }
    { extern int daHostDrawerCloseWindow(void); /* build205 左关落位后6s窗park玻璃tick,全扫不落死点窗 */
      if (daHostDrawerCloseWindow()) return; }
    if (g_curDockTab > 2) {
        /* 维护/我的页:只有弹窗等可见玻璃行宿主时才跑,无可见行停表省电 */
        int anyVis = 0;
        for (int i = 0; i < g_glassRowN && !anyVis; i++) {
            id_t h = g_glassRows[i]; int vis = h ? 1 : 0;
            for (int up = 0; h && up < 30; up++) {
                if (respondsTo(h, "isHidden") && mBool0(h, "isHidden")) { vis = 0; break; }
                h = respondsTo(h, "superview") ? m0(h, "superview") : NULL;
            }
            if (vis && h) anyVis = 1;   /* 走到根仍未隐藏=可见宿主 */
        }
        if (!anyVis) { glassTimerPark(); return; }
    }
    /* heat.glass2:静止时不每0.4s全表扫描(逐行 superview/frame/
       subviews 找玻璃层)。以首个存活行的滚动区 bounds+行数为签名,
       未变直接返回;每12 tick(约5s)强制扫一轮清离树行防滞留。
       滚动/增删行签名必变,下一 tick 照常纠正,视觉不变。 */
    { static unsigned long long lastSig = 0;
      static int lastN = -1, idleTicks = 0;
      /* heat.glasssig:多列表(主页/扫描/网格各一滚动区)旧签名只看最后一行
         所属滚动区,滚其它列表签名不变最迟约5s才纠正alpha。现签名汇所有
         不同superview的bounds+行数+降低透明度标志,任一列表滚动即变。 */
      unsigned long long sig = 1469598103934665603ULL;
      id_t seenSv[16]; int seenN = 0;
      for (int i = 0; i < g_glassRowN; i++) {
          id_t host = g_glassRows[i];
          id_t sv = (host && respondsTo(host, "superview")) ? m0(host, "superview") : NULL;
          if (!sv) continue;
          int dup = 0;
          for (int k = 0; k < seenN; k++) if (seenSv[k] == sv) { dup = 1; break; }
          if (dup) continue;
          if (seenN < 16) seenSv[seenN++] = sv;
          CGRect_t b0 = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(sv, S("bounds"));
          unsigned long long parts[3] = { (unsigned long long)(unsigned long)sv,
              (unsigned long long)(long long)(b0.origin.y * 2.0),
              (unsigned long long)(long long)(b0.size.h * 2.0) };
          for (int k = 0; k < 3; k++) { sig ^= parts[k] + 0x9e3779b97f4a7c15ULL; sig *= 1099511628211ULL; }
      }
      sig ^= UIAccessibilityIsReduceTransparencyEnabled() ? 0x51abULL : 0ULL;
      if (sig == lastSig && g_glassRowN == lastN && ++idleTicks < 12) return;
      lastSig = sig; lastN = g_glassRowN; idleTicks = 0; }
    crumbLog("玻璃全扫 build205 rows=%d", g_glassRowN);
    id_t lastSv = NULL; CGRect_t lastVb = {{0,0},{0,0}};   /* bounds缓存:同滚动区行共用,不逐行msgSend */
    for (int i = g_glassRowN - 1; i >= 0; i--) {
        id_t host = g_glassRows[i];
        id_t sv = (host && respondsTo(host, "superview")) ? m0(host, "superview") : NULL;
        if (!host || !sv) {                     /* 已离树：注销并释放注册表 retain */
            glassRowUnregisterAt(i);
            continue;
        }
        CGRect_t hf = frameOf(host);
        if (sv != lastSv) { lastSv = sv; lastVb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(sv, S("bounds")); }
        CGRect_t vb = lastVb;
        /* bounds.origin 即滚动 contentOffset；可见区上下各放宽一屏预热玻璃 */
        double lo = vb.origin.y - vb.size.h, hi = vb.origin.y + vb.size.h * 2.0;
        int on = (hf.origin.y + hf.size.h >= lo && hf.origin.y <= hi) ? 1 : 0;
        if (on) {   /* perf.glassrows:可见行色调过期才补刷这一行 */
            id_t rg = objc_getAssociatedObject(host, &kGlassRowToneGen);
            int rgen = rg ? (int)mDouble(rg, "doubleValue") : -1;
            if (rgen != g_glassToneGen) {
                refreshGlassTree(host);
                objc_setAssociatedObject(host, &kGlassRowToneGen,
                                         numd((double)g_glassToneGen), 1);
            }
        }
        glassRowSetState(host, on);
    }
}
static void glassTimerEnsure(void);
static void glassTimerResume(void) {
    if (g_glassTimer) {
        if (respondsTo(g_glassTimer, "setFireDate:"))
            v1(g_glassTimer, "setFireDate:", m0(K("NSDate"), "date"));
        return;
    }
    glassTimerEnsure();
}
static void glassTimerEnsure(void) {
    if (g_glassTimer) { glassTimerResume(); return; }
    if (!g_actionTarget) return;
    id_t cls = K("NSTimer"); if (!cls) return;
    g_glassTimer = ((id_t(*)(id_t, SEL_T, double, id_t, SEL_T, id_t, signed char))objc_msgSend)(
        cls, S("timerWithTimeInterval:target:selector:userInfo:repeats:"), 0.4, g_actionTarget, S("doGlassTick:"), NULL, 1); /* 优化不砍动画:恒0.4,靠bounds缓存降开销 */
    if (!g_glassTimer) return;
    v0(g_glassTimer, "retain");
    if (respondsTo(g_glassTimer, "setTolerance:"))
        mD(g_glassTimer, "setTolerance:", 0.15); /* build273 优化发热:合并唤醒,周期/视觉不变 */
    id_t rl = m0(K("NSRunLoop"), "mainRunLoop");
    if (rl) m2(rl, "addTimer:forMode:", g_glassTimer, ns("kCFRunLoopCommonModes"));
}
static void applyGlassRow(id_t host, double radius, id_t tint, double overlay, id_t opaque, int rowTotal) {
    if (!host) return;
    objc_setAssociatedObject(host, &kCeLiquidMark, NULL, 1); /* 行卡白卡,同applyGlass */
    (void)rowTotal;   /* 3.5 不再按总行数降级，可见性由看门狗管 */
    applyGlassEx(host, radius, NULL, CE_TOOL_GLASS_OVERLAY, 0, ceCard(), CE_GLASS_STYLE_REGULAR); /* ai.db75 聊天气泡液态玻璃同状态胶囊:统一regular白玻璃配方不随滑杆翻clear ai.db102 同工具栏白雾 */
    int dup = 0;
    for (int i = 0; i < g_glassRowN; i++) if (g_glassRows[i] == host) { dup = 1; break; }
    if (!dup) {
        if (g_glassRowN >= g_glassRowCap) glassRowsReclaim();   /* 先回收离树槽位 */
        if (g_glassRowN >= g_glassRowCap) {
            int newCap = g_glassRowCap > 0 ? g_glassRowCap * 2 : CE_GLASS_ROW_MAX;
            id_t *grown = (id_t *)realloc(g_glassRows, sizeof(id_t) * (size_t)newCap);
            if (grown) { g_glassRows = grown; g_glassRowCap = newCap; }
        }
        if (g_glassRowN >= g_glassRowCap && g_glassRowN > 0) {
            /* 扩容失败兜底:淘汰最旧的离屏行(状态 0)给新行腾位,
               没有离屏行才淘汰最旧行;新行不失管 */
            int evict = 0;
            for (int i = 0; i < g_glassRowN; i++) {
                id_t st = g_glassRows[i]
                    ? objc_getAssociatedObject(g_glassRows[i], &kGlassRowState) : NULL;
                if (!st || mDouble(st, "doubleValue") < 0.5) { evict = i; break; }
            }
            glassRowUnregisterAt(evict);
        }
        if (g_glassRowN < g_glassRowCap) {
            v0(host, "retain");                 /* 注册表持有，离树注销时释放防野指针 */
            g_glassRows[g_glassRowN++] = host;
        }
    }
    /* 初始态：同批前 18 行大概率在首屏先亮真玻璃，其余先降级，看门狗 0.1s 内按实际位置纠正 */
    glassRowSetState(host, frameOf(host).origin.y < 1400.0 ? 1 : 0); /* 3.7 按位置亮玻璃：旧版按累计注册数，绑定弹窗行永远被关玻璃 */
    glassTimerEnsure();
}
/* 系统透明度/降低透明度变化：遍历整棵视图树原地刷新玻璃层，不重建页面（防闪屏） */
static id_t g_dockBarFwd;
/* build297 单玻璃刷新:themeOnly时无色/淡色玻璃不重刷——UIGlassEffect
   与动态白雾tint系统按trait自适应,旧整树applyGlassEx逐个重采样=
   卡+材质淡入空白;只有饱和tint(烘死resolved)与降低透明度回退才重刷。
   返回是否下钻子视图。 */
static int refreshGlassOne297(id_t sv, int themeOnly) {
    if (!sv) return 0;
    if (respondsTo(sv, "tag") &&
        ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == CE_GLASS_TAG) {
        id_t host = respondsTo(sv, "superview") ? m0(sv, "superview") : NULL;
        if (host) {
            id_t tint = objc_getAssociatedObject(sv, &kGlassTint);
            if (themeOnly && !UIAccessibilityIsReduceTransparencyEnabled()) { /* build369 */
                double r=0,g=0,b=0,a=0;
                int saturated = 0;
                if (tint && ceColorRGBA(tint, &r, &g, &b, &a) && a >= 0.20) {
                    double mx = r, mn = r;
                    if (g > mx) mx = g; if (b > mx) mx = b;
                    if (g < mn) mn = g; if (b < mn) mn = b;
                    saturated = (mx - mn > 0.18);
                }
                if (!saturated) {
                    /* build297 不走applyGlassEx全尾;只单点更新雾tint,
                       动态tint不重解析也不停旧雾色,无材质淡入空白 */
                    id_t eff297 = respondsTo(sv, "effect") ? m0(sv, "effect") : NULL;
                    id_t ov297 = objc_getAssociatedObject(sv, &kGlassOverlay);
                    id_t inter297 = objc_getAssociatedObject(sv, &kGlassInter);
                    id_t sty297 = objc_getAssociatedObject(sv, &kGlassStyle);
                    double ovv = ov297 ? mDouble(ov297, "doubleValue") : 0.4;
                    if (ovv > CE_TOOL_GLASS_OVERLAY) ovv = CE_TOOL_GLASS_OVERLAY;
                    if (inter297 && mDouble(inter297, "doubleValue") > 0.5 &&
                        (!sty297 || (long)mDouble(sty297, "doubleValue") != CE_GLASS_STYLE_REGULAR))
                        ovv = 0.0;
                    double effOv297 = glassOverlayEff(ovv);
                    if (eff297 && respondsTo(eff297, "setTintColor:"))
                        v1(eff297, "setTintColor:", effOv297 > 0.004
                           ? ceGlassMist(effOv297) : m0(K("UIColor"), "clearColor"));
                    return 0;
                }
            }
            id_t ov = objc_getAssociatedObject(sv, &kGlassOverlay);
            id_t inter = objc_getAssociatedObject(sv, &kGlassInter);
            id_t opaque = objc_getAssociatedObject(sv, &kGlassOpaque);
            id_t rad = objc_getAssociatedObject(sv, &kGlassRadius);
            id_t sty = objc_getAssociatedObject(sv, &kGlassStyle);
            applyGlassEx(host,
                       rad ? mDouble(rad, "doubleValue") : 14.0,
                       tint,
                       ov ? mDouble(ov, "doubleValue") : 0.4,
                       (inter && mDouble(inter, "doubleValue") > 0.5) ? 1 : 0,
                       opaque,
                       sty ? (long)mDouble(sty, "doubleValue") : -1);
            return 0;
        }
    }
    /* build333 主题切换(themeOnly)不再逐按钮copy configuration+
       setConfiguration:全树每按钮一次配置拷贝+触发布局是卡屏大头;
       配置底色动态色系统自翻,烘色由色族换新(20)处理。降低透明度
       变化(themeOnly=0)照旧清底。 */
    if (!themeOnly && isKindOf(sv, "UIButton") &&
        objc_getAssociatedObject(sv, &kBtnCfgProm) &&
        respondsTo(sv, "configuration")) {
        id_t cfg = m0(sv, "configuration");
        id_t prom = objc_getAssociatedObject(sv, &kBtnCfgProm);
        if (cfg && respondsTo(cfg, "copy") &&
            !(prom && mDouble(prom, "doubleValue") > 0.5) &&
            !(respondsTo(cfg, "baseBackgroundColor") &&
              !m0(cfg, "baseBackgroundColor"))) { /* build297 已空不copy重排 */
            id_t nc = m0(cfg, "copy");
            if (nc && respondsTo(nc, "setBaseBackgroundColor:")) {
                v1(nc, "setBaseBackgroundColor:", NULL);
                if (respondsTo(sv, "setConfiguration:"))
                    v1(sv, "setConfiguration:", nc);
                v0(nc, "release");
            }
        }
    }
    return 1;
}
static void refreshGlassTree(id_t v) {
    if (!v || !respondsTo(v, "subviews")) return;
    id_t subs = m0(v, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (!sv) continue;
        if (respondsTo(sv, "isHidden") && mBool0(sv, "isHidden")) continue;
        if (objc_getAssociatedObject(sv, &kGlassRowState)) continue;
        if (refreshGlassOne297(sv, 0)) refreshGlassTree(sv);
    }
}
static void onGlassChanged(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd; (void)note;
    if (g_rootView) refreshGlassTree(g_rootView);
    if (g_dockBarFwd) applyGlassUnified(g_dockBarFwd, CE_DOCK_H / 2.0);   /* dock 与 + 面板同一块玻璃 */ /* dock.glass 降低透明度恢复重申 */
    if (g_iconPageVC && respondsTo(g_iconPageVC, "view")) refreshGlassTree(m0(g_iconPageVC, "view"));
    /* heat.glassalpha:刷新重建的玻璃层alpha恒1,按登记状态立即恢复
       离屏0/可见1,不等看门狗签名(多列表/停表时可能滞后) */
    for (int i = 0; i < g_glassRowN; i++) {
        id_t host = g_glassRows[i];
        if (!host) continue;
        id_t st = objc_getAssociatedObject(host, &kGlassRowState);
        if (!st) continue;
        int on = mDouble(st, "doubleValue") > 0.5 ? 1 : 0;
        id_t gv = glassLayerOf(host);
        if (gv) {
            vBool(gv, "setHidden:", 0);
            mD(gv, "setAlpha:", on ? 1.0 : 0.0);
        }
        if (!gv) v1(host, "setBackgroundColor:", ceCard()); /* 2.7白卡行刷新后仍实心白 */
        else if (!on)
            v1(host, "setBackgroundColor:",
               UIAccessibilityIsReduceTransparencyEnabled()
                   ? ceCard()
                   : tinted(ceCard(), 0.55));   /* theme.dark 离屏行底随主题 */
    }
    glassTimerResume();
}
