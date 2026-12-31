/* 胶囊数量显示：就绪=实际数，校验中=名字+小转圈，失败=重试(点胶囊重校验)。
   原地换字不整页重建，固定宽高不跳宽。 */
static id_t g_coChipBtn[13], g_coChipSpin[13], g_coChipTrack[13], g_coChipBox;
static int g_coChipRegion = -1, g_coChipSel[13];
static double g_coChipBuiltW = 0, g_coChipX[13], g_coChipW[13];
static id_t g_importBtn; static double g_importBuiltW = 0;
static id_t g_recChipBtn[CAT_N], g_recChipSpin[CAT_N], g_recChipTrack[CAT_N], g_recStrip;
static int g_recChipRegion = -1, g_recChipSel[CAT_N];
static double g_recStripBuiltW = 0, g_recChipX[CAT_N], g_recChipW[CAT_N];
static char g_chipLastTitle[26][80];
static int g_chipLastLoading[26] = {-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
                                    -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1};
static int g_coIdx = -2;
/* untemplated-ui精修:制作页无障碍标签/选中态,触控区与视觉分离 */
static void ceA11y(id_t v, const char *label, int selected) {
    if (!v) return;
    if (label && respondsTo(v, "setAccessibilityLabel:"))
        v1(v, "setAccessibilityLabel:", ns(label));
    if (respondsTo(v, "setAccessibilityTraits:"))
        ((void(*)(id_t, SEL_T, unsigned long long))objc_msgSend)(
            v, S("setAccessibilityTraits:"), selected ? 17ULL : 1ULL); /* Button|Selected */
}
static id_t plainChip(id_t parent, double x, double y, double w, double h,
                      const char *title, int sel, long tag, double fs);
static void chipApply(id_t btn, id_t spin, int idx, int region) {
    if (!btn) return;
    int ac = coActualCount(idx, region);
    int st = idx == -2 ? 2 : coStateOf(idx, region);
    char lb[80];
    int loading = ac < 0 && st != 3;
    if (ac >= 0) snprintf(lb, sizeof(lb), "%s %d", coNameOf(idx), ac);
    else if (st == 3) snprintf(lb, sizeof(lb), "%s 重试", coNameOf(idx));
    else snprintf(lb, sizeof(lb), "%s", coNameOf(idx));
    /* 零闪：标题/转圈没变就不碰按钮，后台逐个回填时反复 setTitle 同一串
       会让系统按钮标题反复淡入，整排文字淡到看不见。 */
    int slot = idx + 2;
    if (slot >= 0 && slot < 26 && !strcmp(g_chipLastTitle[slot], lb) &&
        g_chipLastLoading[slot] == loading) return;
    if (slot >= 0 && slot < 26) {
        snprintf(g_chipLastTitle[slot], 80, "%s", lb);
        g_chipLastLoading[slot] = loading;
    }
    /* 转圈叠加右上角、不占标题位：旧版右 inset 预留把文字顶偏贴左=错位。
       标题/转圈变更关隐式动画，数量回填只换字不淡入不移位。 */
    const char *lb2 = lb;
    ceNoAnim(^{
        mCN(btn, "setTitle:forState:", ns(lb2), 0);
        if (spin) {
            vBool(spin, "setHidden:", !loading);
            if (loading) ceSpinStart(spin); else v0(spin, "stopAnimating");   /* RM 停转静态 */
        }
    });
}
/* 胶囊透镜:交互玻璃垫在文字下层,文字在玻璃上层清晰显示;
   旧版透镜盖文字上层把胶囊字全盖没。titleLabel 不认触摸,
   触摸穿过文字直达透镜玻璃,长按照样折射/放大;
   点按/长按松手转发按钮动作,长按拖到同排邻居松手选邻居(跟手选)。 */
static void chipLensRaiseText(id_t btn) {
    if (!btn) return;
    id_t lbl = respondsTo(btn, "titleLabel") ? m0(btn, "titleLabel") : NULL;
    if (lbl) {
        vBool(lbl, "setUserInteractionEnabled:", 0);
        v1(btn, "bringSubviewToFront:", lbl);
    }
    id_t iv = respondsTo(btn, "imageView") ? m0(btn, "imageView") : NULL;
    if (iv) {
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(btn, "bringSubviewToFront:", iv);
    }
}
static char kChipLensBtn;
static void chipLensStyle(id_t lens, int sel) {
    if (!lens) return;
    /* 顶部动画卡闪根治:透镜 clear 交互玻璃只建一次不重建 effect;
       选中时透镜玻璃 tint 同步深蓝——clear 透镜盖在深蓝指示/overlay 上
       会把实心蓝折射稀释成浅蓝(真机区服/页签漏改另一半根因),
       applyGlass 同类 effect 只原地改 tint 不重采样不闪。长按折射保留。 */
    applyGlass(lens, frameOf(lens).size.h / 2.0, sel ? ceCard() : NULL, 0.0, 1, ref5Track()); /* beta1 ref5透镜跟随白选中 */
    glassLensTouch(lens);
    { id_t btn = objc_getAssociatedObject(lens, &kChipLensBtn);
      if (btn) chipLensRaiseText(btn); }
}
static id_t chipLensOf(id_t btn) {
    if (!btn || !respondsTo(btn, "subviews")) return NULL;
    id_t subs = m0(btn, "subviews"); unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        if (v && objc_getAssociatedObject(v, &kChipLensBtn) == btn) return v;
    }
    return NULL;
}
static void onChipLensTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    id_t lens = sender && respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    id_t btn = lens ? objc_getAssociatedObject(lens, &kChipLensBtn) : NULL;
    if (btn) noteAnchor(btn);
    if (btn && respondsTo(btn, "sendActionsForControlEvents:"))
        v1Long(btn, "sendActionsForControlEvents:", 64); /* TouchUpInside */
}
static void onChipLensLong(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    id_t lens0 = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    id_t btn0 = lens0 ? objc_getAssociatedObject(lens0, &kChipLensBtn) : NULL;
    if (state == 1) {   /* 长按开始:透镜升到文字上层,系统玻璃折射文字(同 tab bar) */
        if (btn0 && lens0) v1(btn0, "bringSubviewToFront:", lens0);
        crumbLog("胶囊长按系统透镜升层");
        return;
    }
    if (state == 2) return;
    if (btn0) {         /* 松手/取消:透镜回垫底,文字回上层不被盖 */
        if (lens0 && respondsTo(btn0, "insertSubview:atIndex:"))
            mCN(btn0, "insertSubview:atIndex:", lens0, 0);
        chipLensRaiseText(btn0);
    }
    if (state != 3) return;   /* 折射/放大由系统玻璃接管,只在松手定选 */
    id_t btn = btn0;
    if (!btn) return;
    id_t parent = respondsTo(btn, "superview") ? m0(btn, "superview") : NULL;
    id_t target = btn;
    if (parent) {
        CGPoint_t loc = ((CGPoint_t(*)(id_t, SEL_T, id_t))objc_msgSend)(
            sender, S("locationInView:"), parent);
        id_t subs = m0(parent, "subviews"); unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            if (!v || !isKindOf(v, "UIButton")) continue;
            CGRect_t vf = frameOf(v);
            if (loc.x >= vf.origin.x && loc.x <= vf.origin.x + vf.size.w &&
                loc.y >= vf.origin.y && loc.y <= vf.origin.y + vf.size.h) { target = v; break; }
        }
    }
    crumbLog("胶囊长按跟手定选 tag=%ld", (long)((long(*)(id_t, SEL_T))objc_msgSend)(target, S("tag")));
    noteAnchor(target);
    if (respondsTo(target, "sendActionsForControlEvents:"))
        v1Long(target, "sendActionsForControlEvents:", 64);
}
/* 胶囊选中态原地换玻璃材质（applyGlass 走 setEffect 不重建），只动单个胶囊 */
static void chipSetSel(id_t track, id_t btn, id_t spin, int *selSlot, int sel, double fs) {
    if (!track || *selSlot == sel) return;
    if (!m0(track, "superview")) return;   /* 闪退防御:轨道已摘除不碰,防悬空 */

    *selSlot = sel;
    /* 轨道玻璃恒定不重建;选中蓝底是预建 overlay 子视图 alpha 动画,
       不摘旧玻璃不新建 effect,动画不卡不闪。 */
    { id_t ov = mLong(track, "viewWithTag:", 733001L);
      if (!ov) {
          CGRect_t tf = frameOf(track);
          ov = initFrame(C("UIView"), RECT(0, 0, tf.size.w, tf.size.h));
          v1Long(ov, "setTag:", 733001L);
          v1(ov, "setBackgroundColor:", ceCard()); /* beta1 ref5胶囊选中白底 */
          roundView(ov, tf.size.h / 2.0); vBool(ov, "setClipsToBounds:", 1);
          vBool(ov, "setUserInteractionEnabled:", 0);
          mD(ov, "setAlpha:", 0.0);
          v1(track, "addSubview:", ov);
      }
      id_t layer = m0(ov, "layer");
      double from = 0;
      id_t pres = layer && respondsTo(layer, "presentationLayer")
                ? m0(layer, "presentationLayer") : NULL;
      if (pres && respondsTo(pres, "opacity"))
          from = ((float(*)(id_t, SEL_T))objc_msgSend)(pres, S("opacity"));
      else if (respondsTo(ov, "alpha")) from = mDouble(ov, "alpha");
      mD(ov, "setAlpha:", sel ? 1.0 : 0.0);
      if (layer && respondsTo(layer, "addAnimation:forKey:")) {
          id_t a = ceAnimeAnim("opacity", from, sel ? 1.0 : 0.0, CE_TOOL_PRESS, 0, CE_ANIME_EXPO);   /* ai.db102 胶囊选中淡入照工具栏按压参数 */
          if (a) m2(layer, "addAnimation:forKey:", a, ns("anime.chip.ov"));
      } }
    if (btn) {
        ceA11y(btn, NULL, sel);
        mCN(btn, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 0);
        mCN(btn, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 1);
        (void)fs;   /* 字重恒定：选中换字重会让文字跳宽=闪，只换字色 */
    }
    if (spin) v1(spin, "setColor:", sel ? ceAccent() : ref5Muted());
    { id_t lens = chipLensOf(btn); if (lens) chipLensStyle(lens, sel); }
    if (sel && btn) {   /* 制作页anime:选中胶囊elastic轻弹 */
        id_t bl = m0(btn, "layer");
        if (bl && respondsTo(bl, "addAnimation:forKey:")) {
            id_t sc = ceAnimeAnim("transform.scale", 0.96, 1.0, CE_TOOL_PRESS, 0, CE_ANIME_EXPO);   /* ai.db102 胶囊选中轻弹照工具栏按压参数 */
            if (sc) m2(bl, "addAnimation:forKey:", sc, ns("anime.chip.sc"));
        }
    }
}
/* 公司系胶囊常驻盒：13 个玻璃轨道+按钮+转圈只建一次，body 重渲染整盒保留
   不销毁重建（新建 UIGlassEffect 首帧材质/标题淡入=整排闪）。 */
/* 推荐类目横滑常驻条：同理只建一次，选中/数量原地更新，滚动位保留 */
/* 弹窗状态 */
static id_t g_coMask, g_coScroll, g_coFilterF, g_coFootBtn;
static void scanRenderBody(void);
static ScanItem *scanCurItems(int *n);
static int g_coRegion, g_coShown;
static int g_coKickCovered = 0;
static char g_snapSel[8192]; static int g_snapSelPending;
static int g_snapSelCoIdx = -99, g_snapSelRegion = -1;   /* snapshot选中所属组/区服,匹配才应用 */   /* snapshot 待恢复选中bid表(逗号分隔),应用一次清 */
static int g_snapRestoreShown;   /* snapshot 恢复已建格数,首建封顶放行防深滚空白 */   /* switchghost 图标已暖覆盖格数,追加不重复起批 */
static int g_coForceOnceIdx = -99;   /* 失败态点胶囊重试:延后到settle再force,不堵点击帧 */   /* -2系统应用 0..11公司系 12..23推荐类目 */
static int g_sysSel[96];
static char g_coFilter[128];
static ScanItem *g_coRender; static int g_coRenderN, g_coRenderState;
static int g_coView[CO_MAX_APPS]; static int g_coViewN;
static id_t g_coIconViews[CO_MAX_APPS];
static id_t g_coCellViews[CO_MAX_APPS];   /* 格登记表:全选重绘不再viewWithTag递归全网格 */
static char g_coIconTid[CO_MAX_APPS][24];
static char g_coIconBid[CO_MAX_APPS][64];
static volatile int g_coIconGen;
typedef struct { char tid[24]; char bid[160]; char art[700]; char name[120]; int gen; } CoIconJob;
typedef struct { CoIconJob jobs[CO_MAX_APPS]; int n; volatile int next; volatile int refs; } CoIconBatch;
static void *coIconWorker(void *arg) {
    CoIconBatch *b = (CoIconBatch *)arg;
    /* 热工人不写面包屑:32路逐个写日志抢锁堵主线程(真机日志整屏coIconWorker) */
    for (;;) {
        int i = __sync_fetch_and_add(&b->next, 1);
        if (i >= b->n) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        CoIconJob *j = &b->jobs[i];
        if (j->gen == g_coIconGen) {
            char p[MAX_PATH];
            if (iconUnifiedPath(j->tid, j->bid, p, sizeof(p))) {
                iconUnifiedWarmSize(j->tid, j->bid, 56.0);
                if (j->gen == g_coIconGen) scanMainTick("doCoIcons");
            } else {
                id_t data = NULL; int ok = 0;
                for (int t = 0; t < 3 && j->gen == g_coIconGen; t++) {   /* 有限重试3次 heat.retry:失败退避防重试风暴 */
                    data = httpGetFast(j->art, 4, j->gen);
                    if (iconDataOk(data)) { ok = 1; break; }
                    if (data) { v0(data, "release"); data = NULL; }
                    if (t < 2) usleep((unsigned)(300000 * (t + 1)));   /* heat.retry 退避 */ 
                }
                if (ok && j->gen == g_coIconGen) iconUnifiedSaveSize(j->tid, j->bid, data, 56.0);
                else if (j->gen == g_coIconGen) iconFailMark(j->tid, j->bid, j->name);
                if (j->gen == g_coIconGen) scanMainTick("doCoIcons");
                if (data) v0(data, "release");
            }
        }
        if (pool) v0(pool, "drain");
    }
    if (__sync_sub_and_fetch(&b->refs, 1) == 0) free(b);
    return NULL;
}
static void coKickIcons(void) {
    CoIconBatch *b = (CoIconBatch *)calloc(1, sizeof(CoIconBatch));
    if (!b) return;
    int kickN = (g_coShown > 24 ? g_coShown : 24) + 24; /* switchghost 只暖可见+24缓冲 */
    if (kickN > 72) kickN = 72;   /* switchghost 暖批封顶72,旧版shown+48达162格32路解码抢切换帧 */
    if (kickN > g_coViewN) kickN = g_coViewN;
    g_coKickCovered = kickN;   /* switchghost 记录覆盖,追加片内不重复起批作废在途工人 */
    for (int vi = 0; vi < kickN && b->n < CO_MAX_APPS; vi++) {
        ScanItem *it = &g_coRender[g_coView[vi]];
        if ((!it->tid[0] && !it->bid[0]) || !it->art[0]) continue;
        char p[MAX_PATH];
        if (iconUnifiedPath(it->tid, it->bid, p, sizeof(p))) {
            id_t hit = rowThumbCached(p, 56.0);
            if (hit) { v0(hit, "release"); continue; } }
        int dupJ = 0;   /* 同 tid/bid 只下一次,重复格回填时共用缓存 */
        for (int k = 0; k < b->n; k++)
            if ((it->tid[0] && !strcmp(b->jobs[k].tid, it->tid)) ||
                (it->bid[0] && strEqNoCase(b->jobs[k].bid, it->bid))) { dupJ = 1; break; }
        if (dupJ) continue;
        if (iconFailName(it->tid, it->bid, NULL, 0)) continue;   /* 终态期内不重复下 */
        CoIconJob *j = &b->jobs[b->n++];
        snprintf(j->tid, sizeof(j->tid), "%s", it->tid);
        snprintf(j->bid, sizeof(j->bid), "%s", it->bid);
        snprintf(j->art, sizeof(j->art), "%s", it->art);
        snprintf(j->name, sizeof(j->name), "%s", it->name);
    }
    {
        static unsigned long lastSig = 0; static double lastAt = 0;
        unsigned long sig = 1469598103UL + (unsigned long)b->n +
                            (unsigned long)(g_coIdx + 2) * 1000003UL +
                            (unsigned long)g_coRegion * 9176UL;
        for (int i = 0; i < b->n; i++) sig = iconJobsSig(b->jobs[i].tid, b->jobs[i].bid, sig);
        double now = CACurrentMediaTime();
        if (b->n > 0 && sig == lastSig && now - lastAt < 2.0) { free(b); return; }   /* 窗口缩短:代次作废后不被15s去重挡住重拉 */
        lastSig = sig; lastAt = now;
    }
    g_coIconGen++;
    for (int i = 0; i < b->n; i++) b->jobs[i].gen = g_coIconGen;
    int workers = b->n < 32 ? b->n : 32;   /* 图标下载32路并行(原6路:134张4G下整屏转圈;CDN小图,连接上限64) */
    if (workers == 0) { free(b); return; }
    b->refs = workers;
    for (int w = 0; w < workers; w++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, coIconWorker, b) == 0) pthread_detach(th);
        else if (__sync_sub_and_fetch(&b->refs, 1) == 0) { free(b); return; }
    }
}
static void coFillIcons(void) {
    if (g_appBackground || g_curDockTab != 0) return;   /* heat.cofill 查ID=tab0:不可见不16ms自续 */
    /* 搜索闪退根治:网格不在屏上(已切搜索结果/我的库)绝不回填。
       图标视图只靠父视图持有,body清掉网格后登记表若不清就是野指针,
       后台图标一完成派发doCoIcons就碰已释放视图闪退(腾讯系网格点搜索)。 */
    if (!g_coMask && g_scanTab != 1 && !(g_scanTab == 2 && g_searchView == 0)) return;
    if (g_scanBody && (mDouble(g_scanBody, "alpha") < 0.99 || mBool0(g_scanBody, "isHidden")))
        scanBodyHeal("co-more"); /* ai.db80 评审S1:增量追加前查alpha/hidden不建隐形格 */
    /* 图标加载不挡按钮:游标分片扫描,每次最多查48格/贴8张就让出主线程给
       触摸与底色动画;旧版每次全扫200格逐格stat文件,图标逐个完成逐个
       触发全扫=主线程被回填占满,点胶囊底色排队(按钮延迟主因之一)。
       还剩可贴的下一帧续贴,游标轮转保证后下载的也能轮到。 */
    static int cursor = 0;
    int filled = 0, more = 0, checked = 0;
    int animBusy = scanAnimBusy();
    int checkedCap = animBusy ? 48 : 160;   /* 切换动画期回填降预算保帧,动画后恢复 */
    int filledCap = animBusy ? 8 : 32;
    for (int step = 0; step < CO_MAX_APPS && checked < checkedCap; step++) {
        int i = (cursor + step) % CO_MAX_APPS;
        if (!g_coIconViews[i]) continue;
        if (!m0(g_coIconViews[i], "superview")) continue;   /* 已摘下不碰 */
        if (respondsTo(g_coIconViews[i], "image") && m0(g_coIconViews[i], "image")) continue;
        checked++;
        char p[MAX_PATH];
        if (!iconUnifiedPath(g_coIconTid[i], g_coIconBid[i], p, sizeof(p))) {
            char fn[120];
            if (iconFailName(g_coIconTid[i], g_coIconBid[i], fn, sizeof(fn)))
                addIconFailed(g_coIconViews[i], 56.0, fn);   /* 失败终态首字,不转圈 */
            continue;
        }
        id_t img = rowThumbCached(p, 56.0);
        if (!img && g_coIconBid[i][0] && sysIconIndex(g_coIconBid[i]) >= 0)
            img = rowThumb(p, 56.0);   /* 系统随包图本地同步解码，保证回填必达 */
        if (img) {
            if (filled >= filledCap) { more = 1; v0(img, "release"); cursor = i; break; }
            iconSetImage(g_coIconViews[i], img); v0(img, "release"); filled++;
        }
        if (step == CO_MAX_APPS - 1) cursor = 0;
        else if (checked >= checkedCap) { cursor = (i + 1) % CO_MAX_APPS; more = 1; }
    }
    if (more && g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doCoIcons"), NULL, animBusy ? 0.12 : 0.016);   /* switchghost 动画窗回填续贴降频保帧 */
}
static int coSelCount(void) {
    int c = 0;
    for (int i = 0; i < g_coRenderN; i++) if (g_coRender[i].sel) c++;
    return c;
}
static void coSyncSelBack(void) {   /* 渲染快照勾选写回缓存，切换系别再回来保留 */
    if (g_coIdx == -2) {
        for (int i = 0; i < g_coRenderN && i < 96; i++) g_sysSel[i] = g_coRender[i].sel;
        return;
    }
    if (g_coIdx < 0) return;
    coLock();
    if (g_coIdx < 0) g_coIdx = 0; if (g_coIdx >= CO_TOTAL) g_coIdx = CO_TOTAL - 1;
        if (g_coRegion < 0) g_coRegion = 0; if (g_coRegion >= 5) g_coRegion = 4;   /* beta1下标钳制 */
        CoCache *cc = &g_coCache[g_coIdx][g_coRegion];
    if (cc->items) {
        int n = cc->n < g_coRenderN ? cc->n : g_coRenderN;
        for (int i = 0; i < n; i++)
            if (!strcmp(cc->items[i].tid, g_coRender[i].tid)) cc->items[i].sel = g_coRender[i].sel;
    }
    coUnlock();
}
static double coRenderGridInto(id_t parent, double y0, double w);
/* 增量追加状态:doCoMore只建新格,不整网格重建(按钮延迟主因:旧版80ms一次
   清空重建90/150/187格,点击排在重建后面底色迟迟不跟) */
static int g_coAppendFrom = -1;
static id_t g_coGridParent; static double g_coGridY0, g_coGridW;
static id_t g_qhGridCard, g_qhGridInner;   /* beta1 图标整体容器身份 */
static id_t g_qhRingStrip, g_qhRingCount, g_qhGridTitle, g_qhMetricVal, g_qhMetricFill;
static int qhSwitchInPlace(void);   /* ai.db81 22b:只更新选中态+列表原地重载 */
static double g_qhGridCardY;
/* 酷安紧凑版(2026-12-31定版):浅灰底+白分组卡圆角16-18+紧凑高密度。
   网格容器几何三处共用(22b建卡/原地切换、22增量追加),改一处全同步。 */
#define QH_GRID_PADX 10.0
#define QH_GRID_TOP  36.0
#define QH_GRID_BOT  10.0
static void qhStroke(id_t v, id_t col, double wdt) {
    id_t l = v ? m0(v, "layer") : NULL;
    if (!l) return;
    mD(l, "setBorderWidth:", wdt);
    v1(l, "setBorderColor:", m0(col, "CGColor"));
}
/* 白分组卡:实底ceCard(深色动态)+0.5中性描边,不上玻璃采样 */
static id_t qhWhiteCard(id_t parent, double x, double y, double w, double h, double radius) {
    id_t card = initFrame(C("UIView"), RECT(x, y, w, h));
    v1(card, "setBackgroundColor:", ceCard());
    roundView(card, radius); vBool(card, "setClipsToBounds:", 1);
    qhStroke(card, tinted(ceInk(), 0.08), 0.5);
    vBool(card, "setUserInteractionEnabled:", 0);
    if (parent) v1(parent, "addSubview:", card);
    return card;
}
static int g_coGridKey = -1, g_coGridShown = 0;
static int g_coMorePending = 0;   /* switchghost 追加单链:全入口只留一个待追加 */
/* switchghost 单链调度:旧版重建/动画窗/封顶等待三入口各排doCoMore,
   真机日志两条链交错(cur连建到114又重置48再连建120)同帧抢主线程。
   排新片前一律取消旧的,全程只有一条追加链。 */
static void coScheduleMore(double delay) {
    if (!g_actionTarget || !respondsTo(g_actionTarget, "doCoMore")) return;
    if (K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doCoMore"), NULL);
    g_coMorePending = 1;
    ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("doCoMore"), NULL, delay);
}
static void coPaintCell(int vi) {
    if (!g_coGridParent || vi < 0 || vi >= g_coViewN) return;
    id_t cell = (vi < CO_MAX_APPS && g_coCellViews[vi] && m0(g_coCellViews[vi], "superview") == g_coGridParent) ? g_coCellViews[vi] : mLong(g_coGridParent, "viewWithTag:", 730000L + vi);
    if (!cell) return;
    ScanItem *it = &g_coRender[g_coView[vi]];
    id_t iv = mLong(cell, "viewWithTag:", 731001L);
    if (iv) {
        id_t il = m0(iv, "layer");
        if (il) mD(il, "setBorderWidth:", 0.0);   /* beta1去椭圆底:图标本体无边 */
        { id_t ring = mLong(cell, "viewWithTag:", 731000L);   /* beta1选中描边环原地刷 */
          if (ring) { mD(ring, "setAlpha:", it->sel ? 1.0 : 0.0);
                      id_t rl2 = m0(ring, "layer");
                      if (rl2) v1(rl2, "setBorderColor:", m0(ceAccent(), "CGColor")); } }
        id_t badge = mLong(cell, "viewWithTag:", 731002L);
        if (it->sel && !badge) {
            CGRect_t f = frameOf(iv);
            badge = initFrame(C("UILabel"), RECT(f.origin.x + f.size.w - 17, 0, 18, 18));
            v1Long(badge, "setTag:", 731002L);
            v1(badge, "setText:", ns("✓"));
            v1(badge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.4));
            v1(badge, "setTextColor:", ceWhite());
            v1Long(badge, "setTextAlignment:", 1);
            v1(badge, "setBackgroundColor:", cePrimaryBlue());
            roundView(badge, 9); vBool(badge, "setClipsToBounds:", 1);
            v1(cell, "addSubview:", badge);
            { id_t bl3 = m0(badge, "layer");
              if (bl3 && respondsTo(bl3, "addAnimation:forKey:")) {
                  id_t sc3 = ceAnimeAnim("transform.scale", 0.6, 1.0, 0.18, 0, CE_ANIME_EXPO);
                  if (sc3) m2(bl3, "addAnimation:forKey:", sc3, ns("beta1.badge")); } }
        } else if (!it->sel && badge) v0(badge, "removeFromSuperview");
        /* 加入未确认后原地刷状态片 pend512:不清网格重建整页。
           已入库优先,其次已在未确认(同区服,新加的在尾部倒序先命中) */
        { const char *rg0 = g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion];
          int inLib = dbHasBidRegion(it->bid, rg0); int inPend = 0;
          if (!inLib) { const char *rg = rg0;
              for (int k = g_pendN - 1; k >= 0; k--)
                  if (strEqNoCase(g_pendBid[k], it->bid) && !strcmp(g_pendRegion[k], rg)) { inPend = 1; break; } }
          id_t tag = mLong(cell, "viewWithTag:", 731003L);
          if ((inLib || inPend) && !tag) {
              CGRect_t f = frameOf(iv);
              tag = initFrame(C("UILabel"), RECT(f.origin.x + 2, 4 + f.size.w - 16, f.size.w - 4, 15));
              v1Long(tag, "setTag:", 731003L);
              v1(tag, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 9.5, 0.3));
              v1(tag, "setTextColor:", inLib ? refGreen() : ref5Orange());
              v1Long(tag, "setTextAlignment:", 1);
              v1(tag, "setBackgroundColor:", tinted(inLib ? refGreen() : ref5Orange(), 0.14));
              roundView(tag, 7); vBool(tag, "setClipsToBounds:", 1);
              v1(cell, "addSubview:", tag);
          }
          if (tag && (inLib || inPend)) v1(tag, "setText:", ns(inLib ? "已入库" : "在未确认"));
          else if (tag) v0(tag, "removeFromSuperview");
          { id_t nm2 = mLong(cell, "viewWithTag:", 731004L);
            if (nm2) v1(nm2, "setTextColor:", it->sel ? ceAccent() : ceInk());
            id_t ob2 = mLong(cell, "viewWithTag:", 610L + g_coView[vi]);
            char al[220]; snprintf(al, sizeof(al), "%s，%s%s", it->name,
                inLib ? "已入库" : (inPend ? "已在未确认" : (it->sel ? "已选中" : "未选中")),
                inLib ? "，不可选中，长按看详情" : "，点按切换选中，长按看详情");
            ceA11y(ob2, al, it->sel); }
        }
    }
}
static void coPaintAll(void) {
    int shown = g_coGridShown > 0 ? g_coGridShown : g_coViewN;
    if (shown > g_coViewN) shown = g_coViewN;
    for (int vi = 0; vi < shown; vi++) coPaintCell(vi);
}
static id_t g_footJoin;
static void scanFootJoinRefresh(void);
static void footFlash(id_t b, const char *confirmTitle);   /* 23模块:工具条点完确认态 */
static void coRenderFoot(void) {
    scanFootJoinRefresh();
    if (!g_coFootBtn) return;
    char t[80];
    snprintf(t, sizeof(t), "添加选中到未确认（%d）", coSelCount());
    btnRetitle(g_coFootBtn, t);
}
/* 离开网格(点搜索/切我的库/关弹窗)同步清图标登记+网格身份+待追加回调,
   后台图标工人完成时只会看到空登记表,不再碰已释放的格子视图。 */
static void coIconRegistryClear(void) {
    for (int i = 0; i < CO_MAX_APPS; i++) { iconViewSlotSet(&g_coIconViews[i], NULL); iconViewSlotSet(&g_coCellViews[i], NULL); g_coIconTid[i][0] = 0; g_coIconBid[i][0] = 0; }
    g_coGridParent = NULL; g_coGridShown = 0; g_coGridKey = -1; g_coAppendFrom = -1;
    g_coMorePending = 0; g_coKickCovered = 0;   /* switchghost 离开网格清单链/覆盖 */
    g_qhGridCard = NULL; g_qhGridInner = NULL;   /* beta1 图标容器随body清防野指针 */
    g_qhGridTitle = NULL; g_qhRingStrip = NULL; g_qhRingCount = NULL;
    g_qhMetricVal = NULL; g_qhMetricFill = NULL;   /* 随body清,原地刷不碰已释放层 */
    if (g_actionTarget && K("NSObject")) {
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doCoIcons"), NULL);
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doCoMore"), NULL);
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doCoRefreshFlush"), NULL);
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doScanIcons"), NULL);
    }
}
static double coRenderGridInto(id_t parent, double y0, double w) {
    if (!parent || g_coIdx < -2) return 0;   /* 渲染热路径不写日志 */
    if (!g_coRender) g_coRender = (ScanItem *)calloc(CO_MAX_APPS, sizeof(ScanItem));
    if (!g_coRender) return 0;
    if (g_coIdx == -2) {   /* 系统应用：内置名录61条，与区服无关 */
        g_coRenderState = 2; g_coRenderN = 0;
        for (int i = 0; i < SYS_APP_N && g_coRenderN < CO_MAX_APPS; i++) {
            ScanItem *it = &g_coRender[g_coRenderN];
            memset(it, 0, sizeof(*it));
            snprintf(it->name, sizeof(it->name), "%s", kSystemApps[i].cn);
            snprintf(it->artist, sizeof(it->artist), "Apple 系统应用");
            snprintf(it->bid, sizeof(it->bid), "%s", kSystemApps[i].bid);
            it->sel = (i < 96) ? g_sysSel[i] : 0;
            g_coRenderN++;
        }
    } else {
        coLock();
        if (g_coIdx < 0) g_coIdx = 0; if (g_coIdx >= CO_TOTAL) g_coIdx = CO_TOTAL - 1;
        if (g_coRegion < 0) g_coRegion = 0; if (g_coRegion >= 5) g_coRegion = 4;   /* beta1下标钳制 */
        CoCache *cc = &g_coCache[g_coIdx][g_coRegion];
        g_coRenderState = cc->state;
        int cn = cc->n; if (cn < 0) cn = 0; if (cn > CO_MAX_APPS) cn = CO_MAX_APPS;
        if (cc->items && cn > 0) memcpy(g_coRender, cc->items, sizeof(ScanItem) * (size_t)cn);
        g_coRenderN = cc->items ? cn : 0;
        cc->lastUse = scanNow();   /* P3:LRU 正在看的组不被淘汰 */
        coUnlock();
    }
    /* 过滤视图 */
    g_coViewN = 0;
    for (int i = 0; i < g_coRenderN; i++) {
        if (g_coFilter[0] && !strcasestr(g_coRender[i].name, g_coFilter) &&
            !strcasestr(g_coRender[i].bid, g_coFilter)) continue;
        g_coView[g_coViewN++] = i;
    }
    loadDbEntriesThrottled(); pendLoadThrottled(); /* 2.6切换不卡:不每片重读库/未确认 */
    if (g_snapSelPending && g_snapSel[0] && g_coIdx == g_snapSelCoIdx &&
        (g_coIdx == -2 || g_coRegion == g_snapSelRegion)) {   /* 组/区服匹配才应用,不串组回勾 */
        for (int i = 0; i < g_coRenderN; i++) {
            char needle[180]; snprintf(needle, sizeof(needle), ",%s,", g_coRender[i].bid);
            if (g_coRender[i].bid[0] && strstr(g_snapSel, needle)) g_coRender[i].sel = 1;
        }
        g_snapSelPending = 0; g_snapSel[0] = 0;
    }
    int appendFrom = g_coAppendFrom; g_coAppendFrom = -1;
    if (appendFrom > 0 && appendFrom >= g_coViewN) appendFrom = -1;
    if (appendFrom < 0) {
        if (parent == g_coScroll) clearSubviews(g_coScroll);   /* 内嵌时调用方已清body */
        for (int i = 0; i < CO_MAX_APPS; i++) { iconViewSlotSet(&g_coIconViews[i], NULL); iconViewSlotSet(&g_coCellViews[i], NULL); g_coIconTid[i][0] = 0; g_coIconBid[i][0] = 0; }
    }   /* 追加模式:已有格/图标登记全保留,只建appendFrom之后的新格 */
    if (g_coRenderState == 1 && g_coRenderN == 0) {
        char tip[160];
        snprintf(tip, sizeof(tip), "正在按%s校验上架情况（批量 lookup）…", kScanRegionName[g_coRegion]);
        newLabel(parent, 4, y0 + 6, w - 8, 22, tip, 13, 0.1, ceMuted());
        if (parent == g_coScroll) vSize(g_coScroll, "setContentSize:", (CGSize_t){w, 60});
        g_coGridParent = NULL; g_coGridShown = 0; g_coGridKey = -1;   /* beta1空态清网格身份防悬空 */
        coRenderFoot();
        return 40;
    }
    if (g_coRenderN == 0) {
        newLabel(parent, 4, y0 + 6, w - 8, 48,
                 g_coRenderState == 3 ? "校验失败（网络超时或被限流），点上方胶囊重试。"
                                      : "已按开发商与内置名单校验，该区服确实没有上架应用。",
                 13, 0.1, ceMuted());
        if (parent == g_coScroll) vSize(g_coScroll, "setContentSize:", (CGSize_t){w, 70});
        g_coGridParent = NULL; g_coGridShown = 0; g_coGridKey = -1;
        coRenderFoot();
        return 60;
    }
    if (g_coViewN == 0) {
        newLabel(parent, 4, y0 + 6, w - 8, 22, "没有匹配的应用，换个筛选词。", 13, 0.1, ceMuted());
        if (parent == g_coScroll) vSize(g_coScroll, "setContentSize:", (CGSize_t){w, 50});
        g_coGridParent = NULL; g_coGridShown = 0; g_coGridKey = -1;
        coRenderFoot();
        return 40;
    }
    int cols = w >= 380 ? 6 : 5;               /* 大屏6列小屏5列 */
    double cellW = w / cols, iconS = cellW - 16;
    if (iconS > 54) iconS = 54;
    if (iconS < 44) iconS = 44;
    double cellH = iconS + 38;   /* beta1 名字贴紧图标成一体 */
    /* 预览滑动不抽搐:全量shown重建不缩回24。旧式 g_coShown<g_coViewN 才用
       g_coShown,增量建满(g_coShown==g_coViewN,如系统应用61)后任一后台刷新
       重建就缩回24格,contentSize骤短把滚动位钳回/回弹,再逐片长回=
       上下抽搐且停下跳到别的图标。shown只增不缩,封顶到当前总数。 */
    int showCap = appendFrom > 0 ? g_coViewN : (g_coShown > 0 ? 48 : 18);
    if (appendFrom <= 0 && g_snapRestoreShown > showCap) showCap = g_snapRestoreShown;   /* snapshot 深滚恢复首建够格不空白 */
    int show = g_coShown > 0 ? (g_coShown < g_coViewN ? g_coShown : g_coViewN)
                             : (g_coViewN < 18 ? g_coViewN : 18); /* 首帧18格,动画期不抢帧 */
    if (show > showCap) show = showCap;   /* 整建封顶48格可见+缓冲,旧版刷新重建187格全量建视图=卡 */
    if (appendFrom <= 0) g_coShown = show;
    if (appendFrom > show) appendFrom = show;
    for (int vi = appendFrom > 0 ? appendFrom : 0; vi < show; vi++) {
        int i = g_coView[vi];
        ScanItem *it = &g_coRender[i];
        double cx = (vi % cols) * cellW, cy = y0 + (vi / cols) * cellH;
        id_t cell = initFrame(C("UIView"), RECT(cx, cy, cellW, cellH));
        v1Long(cell, "setTag:", 730000L + vi);
        v1(cell, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(cell, "setOpaque:", 0);
        v1(parent, "addSubview:", cell);
        if (vi < CO_MAX_APPS) iconViewSlotSet(&g_coCellViews[vi], cell);
        { double ix0 = (cellW - iconS) / 2.0;   /* beta1去椭圆底:未选无底,选中主题色2pt描边环间隔2 */
          id_t ring = initFrame(C("UIView"), RECT(ix0 - 2, 4, iconS + 4, iconS + 4));
          v1Long(ring, "setTag:", 731000L);
          v1(ring, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
          roundView(ring, iconS * CE_ICON_RADIUS_RATIO + 2.0);
          id_t bl = m0(ring, "layer");
          if (bl) { mD(bl, "setBorderWidth:", 2.0);
                    v1(bl, "setBorderColor:", m0(ceAccent(), "CGColor")); }
          mD(ring, "setAlpha:", it->sel ? 1.0 : 0.0);
          vBool(ring, "setUserInteractionEnabled:", 0);
          v1(cell, "addSubview:", ring); }
        /* 制作页anime入场:首屏格stagger对角波纹(back/elastic),
           追加格轻弹;超30格不挂动画防整页重建卡顿 */
        if (appendFrom <= 0 && vi < 12 && CACurrentMediaTime() > g_scanSoftUntil)
            animeFadeIn(cell, animeGridDelay(vi, cols), 10.0); /* ai.db81 原地切换不入场闪 */
        double ix = (cellW - iconS) / 2.0;
        id_t iv = initFrame(C("UIImageView"), RECT(ix, 6, iconS, iconS));
        v1Long(iv, "setTag:", 731001L);
        v1(iv, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* 图标去灰底,透明角透背景 */
        vBool(iv, "setOpaque:", 0);
        v1Long(iv, "setContentMode:", 2);
        roundView(iv, iconS * CE_ICON_RADIUS_RATIO); vBool(iv, "setClipsToBounds:", 1);
        /* beta1图标本体无边,选中靠描边环+勾 */
        v1(cell, "addSubview:", iv);
        iconViewSlotSet(&g_coIconViews[vi], iv);   /* 登记表保活防野指针 */
        snprintf(g_coIconTid[vi], 24, "%s", it->tid);
        snprintf(g_coIconBid[vi], 64, "%s", it->bid);
        {   /* 真实图标：缓存/打包图命中直贴，未就绪转圈+加载中，后台取图回填 */
            char p[MAX_PATH]; int have = 0;
            if (g_coIdx == -2) have = sysIconPathForBid(it->bid, p, sizeof(p));
            else have = iconUnifiedPath(it->tid, it->bid, p, sizeof(p));
            /* 系统图标是随包本地 180px 小图，同步降采样直贴，不留转圈/灰块终态；
               公司系网络图标仍只查内存缓存，后台回填。 */
            id_t img = have ? (g_coIdx == -2 ? rowThumb(p, 56.0) : rowThumbCached(p, 56.0)) : NULL;
            if (img) { iconSetImage(iv, img); v0(img, "release"); }
            else if (iconFailName(it->tid, it->bid, NULL, 0)) addIconFailed(iv, iconS, it->name);
            else addIconLoading(iv, iconS);
        }
        int inLib = dbHasBidRegion(it->bid, g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion]);
        int inPend = 0;
        if (!inLib) for (int k = 0; k < g_pendN; k++)
            if (strEqNoCase(g_pendBid[k], it->bid) &&
                !strcmp(g_pendRegion[k], g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion])) { inPend = 1; break; }
        if (it->sel) {
            id_t badge = initFrame(C("UILabel"), RECT(ix + iconS - 20, 0, 20, 20));
            v1Long(badge, "setTag:", 731002L);
            v1(badge, "setText:", ns("✓"));
            v1(badge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.4));
            v1(badge, "setTextColor:", ceWhite());
            v1Long(badge, "setTextAlignment:", 1);
            v1(badge, "setBackgroundColor:", cePrimaryBlue());  /* beta1主题色选中勾 */
            roundView(badge, 9); vBool(badge, "setClipsToBounds:", 1);
            v1(cell, "addSubview:", badge);
        }
        if (inLib || inPend) {
            id_t tag = initFrame(C("UILabel"), RECT(ix + 2, 4 + iconS - 15, iconS - 4, 14));
            v1Long(tag, "setTag:", 731003L);   /* 原地刷状态片认这个tag pend512 */
            v1(tag, "setText:", ns(inLib ? "已入库" : "在未确认"));
            v1(tag, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 9.5, 0.3));
            v1(tag, "setTextColor:", inLib ? refGreen() : ref5Orange());
            v1Long(tag, "setTextAlignment:", 1);
            v1(tag, "setBackgroundColor:", tinted(inLib ? refGreen() : ref5Orange(), 0.14)); /* beta1状态小标签 */
            roundView(tag, 7); vBool(tag, "setClipsToBounds:", 1);
            v1(cell, "addSubview:", tag);
        }
        id_t nm = newLabel(cell, 2, iconS + 7, cellW - 4, 26, it->name, 11.0, it->sel ? 0.34 : 0.16, it->sel ? ceAccent() : ceInk());
        v1Long(nm, "setTag:", 731004L); /* 选中名变蓝,状态不只靠边框 */
        v1(nm, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); vBool(nm, "setOpaque:", 0);
        v1Long(nm, "setNumberOfLines:", 2);
        v1Long(nm, "setLineBreakMode:", 4); /* build332 长名两行尾截断,不挤第三行 */
        v1Long(nm, "setTextAlignment:", 1);
        id_t ob = newOverlayBtn(cell, 0, 0, cellW, cellH, "doScanAction:", 610 + i);
        { char al[220]; snprintf(al, sizeof(al), "%s，%s%s", it->name,
              inLib ? "已入库" : (inPend ? "已在未确认" : (it->sel ? "已选中" : "未选中")),
              inLib ? "，不可选中，长按看详情" : "，点按切换选中，长按看详情");
          ceA11y(ob, al, it->sel); }
        if (g_actionTarget && respondsTo(g_actionTarget, "doCoLongPress:")) {
            id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
            lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
                lp, S("initWithTarget:action:"), g_actionTarget, S("doCoLongPress:")) : NULL;
            if (lp) {
                mD(lp, "setMinimumPressDuration:", 0.45);
                vBool(lp, "setCancelsTouchesInView:", 1);
                v1(ob, "addGestureRecognizer:", lp); v0(lp, "release");
            }
        }
    }
    /* 预览滑动不抽搐:contentSize首帧就按全部格数定高,增量建格只补视图
       不再逐片长高。旧版高度随show分步增长,滑到底先回弹、长高后又能
       继续滑,停下位置被回弹/钳制改掉,不保留最后显示的预览图标。 */
    int rows = (g_coViewN + cols - 1) / cols;
    if (parent == g_coScroll) vSize(g_coScroll, "setContentSize:", (CGSize_t){w, rows * cellH + 10});
    /* 记录网格身份供doCoMore增量追加校验,身份变了(切系/区服/筛选)不追加 */
    g_coGridParent = parent; g_coGridY0 = y0; g_coGridW = w; g_coGridShown = show;
    g_coGridKey = (g_coIdx + 2) * 100000 + g_coRegion * 10000 + g_coViewN * 10 +
                  (g_coFilter[0] ? 1 : 0);
    if (appendFrom < 0) {   /* 追加时不重启图标批次,不作废在途回填 */
        if (g_coIdx == -2) kickSysIcons(); else if (g_coIdx >= 0) coKickIcons();
    }
    coRenderFoot();
    if (show < g_coViewN && g_actionTarget) {
        /* 只留一个待追加:多次重建各排一个doCoMore会同帧连建多片堵滚动,
           旧身份的排队回调还会误触发整建兜底。排新片前先取消旧的。 */
        double appendDelay = g_scanAnimUntil - CACurrentMediaTime() + 0.02;
        if (appendDelay < 0.16) appendDelay = 0.16;   /* switchghost 片间隔0.12->0.16,建格不连帧 */
        coScheduleMore(appendDelay); /* switchghost 单链:追加等切换动画播完再建,不抢帧 */
    }
    return rows * cellH + 10;
}
static void coRenderGrid(void) {   /* 弹窗旧路径保留兼容（现已内嵌，基本不用） */
    if (g_coScroll) coRenderGridInto(g_coScroll, 0, frameOf(g_coScroll).size.w);
}
static void coClose(void) {
    dismissKeyboard();
    coSyncSelBack();
    g_coIconGen++;   /* 校验代次按组独立，关弹窗不作废后台校验 */
    if (g_coMask) coIconRegistryClear();   /* 弹窗格子随mask释放,登记先清防野指针 */
    if (g_coMask) { fadeMaskOut(g_coMask); g_coMask = NULL; g_coScroll = NULL; g_coFilterF = NULL; g_coFootBtn = NULL; }
}
/* 批量添加进未确认 pend512:512路并行预检一次落批;点完原地刷勾选/
   状态片,不再 rebuildHomeList 整表+scanRenderBody 整页同步重建。
   我的库不在当前页时不建它的行,切过去 scanShowLibrary/切换settle
   本来就会 rebuildHomeList,数字不会旧。 */
static void coAddSelected(void) {
    int selN = coSelCount();
    if (selN == 0) { showNotice("还没勾选", "点图标勾选要添加的应用，或点全选。", 2); return; }
    ScanItem *items[CO_MAX_APPS]; int n = 0;
    for (int i = 0; i < g_coRenderN && n < CO_MAX_APPS; i++)
        if (g_coRender[i].sel && g_coRender[i].bid[0]) items[n++] = &g_coRender[i];
    const char *region = g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion];
    int added = 0, dupLib = 0, dupPend = 0, full = 0;
    pendAddBatch512(items, n, region, &added, &dupLib, &dupPend, &full);
    for (int i = 0; i < g_coRenderN; i++) g_coRender[i].sel = 0;
    coSyncSelBack();
    coPaintAll(); coRenderFoot();   /* 原地清勾+刷已在未确认片,不整页重建 */
    if (g_scanTab == 3) rebuildHomeList();
    char msg[240];
    snprintf(msg, sizeof(msg), "新增未确认 %d 条 · 已在库 %d · 已在未确认 %d%s",
             added, dupLib, dupPend, full ? " · 未确认已满，部分未添加" : "");
    showNotice("添加完成", msg, added > 0 ? 1 : 2);
    if (added > 0) footFlash(g_footJoin, "已加入 ✓");
}
static void coRerenderKeepOffset(void) {
    id_t sv = g_coMask ? g_coScroll : g_scanBody;
    double off = 0;
    if (sv) { CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(sv, S("contentOffset")); off = o.y; }
    if (g_coMask) coRenderGrid(); else if (!qhSwitchInPlace()) scanRenderBody(); /* ai.db81 原地重载不重建整页 */
    if (sv) {   /* 同scanRenderBody:没漂移不写回,不打断拖动/惯性 */
        CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(sv, S("contentOffset"));
        double dy = o.y - off; if (dy < 0) dy = -dy;
        if (dy > 0.5) vPoint(sv, "setContentOffset:", (CGPoint_t){0, off}); /* beta1眉题左裁修:横向偏移归零,不左移切字 */
    }
}
static void onCoRefreshFlush(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    { static int offDefer = 0;   /* 离开查ID页延后,回页再刷;封顶防无限排 */
      if (g_curDockTab != 0 && !g_coMask) {
          if (offDefer < 25 && g_actionTarget &&
              respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
              offDefer++;
              ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                  g_actionTarget, S("performSelector:withObject:afterDelay:"),
                  S("doCoRefreshFlush"), NULL, 0.4);
              return;
          }
          offDefer = 0; return;   /* 封顶丢弃,回页settle自愈 */
      }
      offDefer = 0; }
    /* 胶囊原地换数字/转圈/重试，不整页重建防抽搐；只有当前选中组校验完才刷网格 */
    if (g_scanTab == 2 && g_coChipRegion == g_scanRegion)
        for (int i = 0; i < 13; i++)
            chipApply(g_coChipBtn[i], g_coChipSpin[i], i == 0 ? -2 : i - 1, g_scanRegion);
    if (g_scanTab == 1 && g_recChipRegion == g_scanRegion)
        for (int i = 0; i < CAT_N; i++)
            chipApply(g_recChipBtn[i], g_recChipSpin[i], COMPANY_N + i, g_scanRegion);
    {   /* 预览滑动不抽搐:拖动/惯性滑动中不整建网格,延后到停稳再刷。
           校验逐组完成逐组整建会清掉正在看的格子并改contentSize,手指下
           上下抽搐、停下跳位;胶囊数字已在上面原地更新,不受延后影响。 */
        id_t sv = g_coMask ? g_coScroll : g_scanBody;
        if (scanAnimBusy() && g_actionTarget &&
            respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
            /* switchghost 动画窗内校验完成不整建48格抢帧/ prolong旧快照重影,
               胶囊数字已原地更新,网格延到动画窗后补刷 */
            if (K("NSObject"))
                ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                    K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                    g_actionTarget, S("doCoRefreshFlush"), NULL);
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doCoRefreshFlush"), NULL, g_scanAnimUntil - CACurrentMediaTime() + 0.02);
            return;
        }
        if (sv && (mBool0(sv, "isDragging") || mBool0(sv, "isDecelerating")) &&
            g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
            if (K("NSObject"))
                ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                    K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                    g_actionTarget, S("doCoRefreshFlush"), NULL);
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doCoRefreshFlush"), NULL, 0.30);
            return;
        }
    }
    if (g_coMask) { coRerenderKeepOffset(); return; }
    if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) {
        /* 当前组已就绪且数量与上次渲染不同才重建网格：旧版靠全局 lastDone 判定，
           24 组 staggered 回填时反复整页重建=按钮区跟着闪。 */
        static long s_gridKey = -1;
        int ac = coActualCount(g_coIdx, g_scanRegion);
        long key = (((long)(g_coIdx + 2) * 1000L + g_scanRegion) * 100000L + (ac + 1)) * 100L + ceThemeColorIdx(); /* build387 key含主题防新旧格混杂 */
        if (ac >= 0 && key != s_gridKey) {
            /* ai.db80 评审S1:去重键真重建后才落,数量相等不消费key防空白态永不自愈 */
            if (g_coRenderN != ac) { coRerenderKeepOffset(); s_gridKey = key; }
            else if (g_scanBody && mDouble(g_scanBody, "alpha") < 0.99) coRerenderKeepOffset();
            else s_gridKey = key;
        }
        else if (ac < 0 && coStateOf(g_coIdx, g_scanRegion) == 3 &&
                 g_coLastDoneIdx == g_coIdx && g_coLastDoneRegion == g_scanRegion)
            coRerenderKeepOffset();
    }
}
static void onCoRefresh(id_t self, SEL_T cmd, id_t obj) {
    crumbLog("onCoRefresh 回调入口 tab=%d", g_curDockTab);
    (void)self; (void)cmd; (void)obj;
    /* 回填节流合并：24 组校验逐个完成逐个刷=逐帧闪；合并 120ms 一帧更新 */
    if (!g_actionTarget) { onCoRefreshFlush(self, cmd, obj); return; }
    if (K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doCoRefreshFlush"), NULL);
    ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("doCoRefreshFlush"), NULL, 0.12);
}
static void onCoIcons(id_t self, SEL_T cmd, id_t obj) {
    g_iconTickPendingCo = 0;   /* 热回调不写面包屑,防图标风暴堵主线程 */
    (void)self; (void)cmd; (void)obj;
    coFillIcons();
}
static void scanBodyHeal(const char *why); /* ai.db80 追加路径自愈前置声明 */
static void onCoMore(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_coMorePending = 0;   /* switchghost 单链入口清待办,重排走coScheduleMore */
    { static int offDefer = 0;   /* 离开查ID页不建格,延后回页续;封顶丢弃 */
      if (g_curDockTab != 0 && !g_coMask) {
          if (offDefer < 75) { offDefer++; coScheduleMore(0.4); }
          else offDefer = 0;
          return;
      }
      offDefer = 0; }
    /* 日志定位开屏卡:网格增量追加原在开屏期每0.07s建18格(玻璃+图标),
       与倒8字放大镜抢主线程。开屏+退场完再续建,格子进度不丢。 */
    if (g_splash || caNow() < g_splashRevealUntil ||
        (g_scanBody && (mBool0(g_scanBody, "isDragging") || mBool0(g_scanBody, "isDecelerating")))) {
        coScheduleMore(0.4);   /* switchghost 单链重排 */
        return;
    }
    if (!g_coMask && g_scanTab != 1 && !(g_scanTab == 2 && g_searchView == 0)) return;
    if (scanAnimBusy()) {   /* 动画窗内不追加建格,窗后补跑 */
        coScheduleMore(g_scanAnimUntil - CACurrentMediaTime() + 0.02);   /* switchghost 单链重排 */
        return;
    }
    int cur = g_coGridShown > 0 ? g_coGridShown : (g_coShown > 0 ? g_coShown : 18);
    /* 只建可见+缓冲:旧版切换后0.12s一片连建到187格(真机日志同秒6片),
       主线程被建格/贴图占满动画掉帧。滚近已建底700pt内才续建。 */
    if (!g_coMask && g_scanBody && cur >= 36) {   /* switchghost 封顶门36格起判可见范围 */
        CGPoint_t off = contentOffsetOf(g_scanBody);
        CGRect_t bb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("bounds"));
        double builtBottom = g_qhGridCardY + QH_GRID_TOP + ((cur + 5) / 6) * 82.0;
        if (off.y + bb.size.h + 184.0 < builtBottom) {   /* switchghost 缓冲700->184(2行):旧版视口956+700使48封顶失效连建到114格 */
            coScheduleMore(0.30);   /* switchghost 单链封顶等待,滚近再续建 */
            return;
        }
    }
    if (cur >= g_coViewN) return;
    g_coShown = cur + 12 > g_coViewN ? g_coViewN : cur + 12;   /* 2.6切换不卡:每片12格错峰,不整建 */
    int key = ((g_coIdx + 2) * 100000 + g_coRegion * 10000 + g_coViewN * 10 +
              (g_coFilter[0] ? 1 : 0)) * 100 + ceThemeColorIdx(); /* build387 */
    if (!g_coFilter[0] && g_coGridParent && key == g_coGridKey &&
        (g_coGridParent == g_scanBody || g_coGridParent == g_coScroll ||
         (g_qhGridInner && g_coGridParent == g_qhGridInner))) {
        /* 增量追加:只建新30格,已有格/已贴图标/滚动位全不动,
           主线程每片只忙一小段,点击与底色动画随时插队出帧 */
        g_coAppendFrom = cur;
        crumbLog("网格增量追加 cur=%d shown=%d coIdx=%d", cur, g_coShown, g_coIdx);
        double gh = coRenderGridInto(g_coGridParent, g_coGridY0, g_coGridW);
        if (g_qhGridInner && g_coGridParent == g_qhGridInner && g_qhGridCard) {
            /* beta1 图标整体容器随追加长高,滚动高同步,不与底部动作容器重叠 */
            CGRect_t cf2 = frameOf(g_qhGridCard);
            double cardH = QH_GRID_TOP + gh + QH_GRID_BOT;
            vR(g_qhGridInner, "setFrame:", RECT(QH_GRID_PADX, QH_GRID_TOP, g_coGridW, gh));
            vR(g_qhGridCard, "setFrame:", RECT(cf2.origin.x, g_qhGridCardY, cf2.size.w, cardH));
            if (g_scanBody) vSize(g_scanBody, "setContentSize:",
                                  (CGSize_t){cf2.size.w, g_qhGridCardY + cardH + 14});
        } else if (g_coGridParent == g_scanBody)
            vSize(g_scanBody, "setContentSize:", (CGSize_t){g_coGridW, g_coGridY0 + gh + 10});
        if (g_coIdx >= 0 && g_coShown + 12 > g_coKickCovered) coKickIcons();   /* switchghost 超覆盖才暖下一批,不每片起批作废工人 */
        return;
    }
    coRerenderKeepOffset();   /* 身份对不上才整建兜底 */
}
static void onCoLongPress(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !respondsTo(sender, "state")) return;
    if (mLL(sender, "state") != 1) return;   /* Began 才触发一次 */
    id_t view = m0(sender, "view");
    long t = (view && respondsTo(view, "tag")) ? (long)m0(view, "tag") : -1;
    int idx = (int)(t - 610);
    if (idx < 0 || idx >= g_coRenderN) return;
    if (g_coIdx == -2) {   /* 系统应用长按直接复制 Bundle ID */
        id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
        if (pb) v1(pb, "setString:", ns(g_coRender[idx].bid));
        showNotice("已复制 Bundle ID", g_coRender[idx].bid, 1);
        return;
    }
    g_detailItem = g_coRender[idx];
    g_detailRegion = g_coRegion;
    g_detailGen++;
    scanShowDetail();
    if (!g_detailItem.hasDetail) {   /* 内置数据无详情字段，异步 lookup 补 */
        DetailJob *j = (DetailJob *)calloc(1, sizeof(DetailJob));
        if (j) {
            snprintf(j->tid, sizeof(j->tid), "%s", g_detailItem.tid);
            j->region = g_coRegion; j->gen = g_detailGen;
            unsigned long th = 0;
            if (pthread_create(&th, NULL, detailWorker, j) == 0) pthread_detach(th);
            else free(j);
        }
    }
}
/* ---- UI 渲染 ---- */
static void scanRender(void);
/* beta1 合并2.4查询框架(22b实现):大卡/圆环/菜单/整卡容器 */
static double qhHeroAndCards(id_t parent, double y, double w,
                             const char *eyebrow, const char *title,
                             int selN, int showHabit);
static void qhParkFixedChips(void);
static void qhMenuClose(void);
static double qhGridSection(id_t parent, double y, double w, const char *ttl);
static id_t qhSectionCard(id_t parent, double y, double w, double h);
static id_t g_qhMenuBtn;   /* 右上区服菜单胶囊常驻,标题原地换防闪 */
static id_t plainChip(id_t parent, double x, double y, double w, double h,
                      const char *title, int sel, long tag, double fs) {
    /* 纯透明按钮：蓝底只由滑动指示承担。旧版 btnGhost 自带玻璃底盖在指示
       上面，蓝底沉到最底层看不见/发灰——层级统一：轨道<指示<透明按钮文字。 */
    id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(b, "setFrame:", RECT(x, y, w, h));
    v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    mCN(b, "setTitle:forState:", ns(title), 0);
    mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 0); /* beta1 ref5白选中深字 */
    mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 1); /* 按压不压暗 */
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) { v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.30));
               vBool(lbl, "setAdjustsFontSizeToFitWidth:", 1);   /* 装不下缩字不截断（哔哩哔哩系） */
               if (respondsTo(lbl, "setMinimumScaleFactor:")) mD(lbl, "setMinimumScaleFactor:", 0.78);
               v1Long(lbl, "setLineBreakMode:", 4); }
    newTap(b, "doScanAction:", tag);
    ceA11y(b, title, sel);
    v1(parent, "addSubview:", b);
    return b;
}
/* 二选一滑动指示（当前区服/五区服合并）：轨道+蓝指示+透明文字，
   指示从上次位置滑过去，层级不沉底不盖字。prevX 跨重建保存位置。 */
typedef struct { id_t box, ind, btn[2]; double builtW; int sel; } ScanPairBox;
static ScanPairBox g_pairModeBox;
static void scanPairBtnStyle(id_t b, int sel) {
    if (!b) return;
    ceA11y(b, NULL, sel);
    mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 0); /* beta1 ref5 */
    mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 1);
    { id_t lens = chipLensOf(b); if (lens) chipLensStyle(lens, sel); }
    /* 指示滑动承担蓝底;字重恒定只换字色,透镜 tint 跟随选中防稀释深蓝 */
}
/* 二选一常驻盒：玻璃轨道/指示/按钮只建一次，body 重渲染整盒保留，
   只滑指示+换字色，不销毁重建防整排闪。 */
static double g_pairModeX = -1;
static id_t g_headBtnR[5], g_headBtnT[3], g_headSeg; /* beta1顶部原生液态分段同dock */
static double g_headBuiltW = 0;
static int g_headSelR[5] = {-1,-1,-1,-1,-1}, g_headSelT[3] = {-1,-1,-1};
static double g_headToRx = -1e9, g_headToTx = -1e9;
/* 酷安文字tab槽位:左对齐紧凑三段,下划线宽26居中槽内 */
static double scanHeadTabX(int i) { return 14.0 + (i == 0 ? 0 : i == 1 ? 54.0 : 108.0); }
static double scanHeadTabW(int i) { return i == 2 ? 66.0 : 54.0; }
static void scanRenderHead(void) {
    if (!g_scanHead) return;
    double cw = g_scanCardW;
    /* 酷安紧凑版:横向文字tab(推荐/搜索/我的库,选中加粗+主题色下划线
       3pt圆角,未选灰字)+右区服胶囊。按钮tag211/212/213直达
       onScanAction原切换链路;onScanHeadSeg保留注册入口不再挂控件。 */
    int tabPos = g_scanTab - 1; if (tabPos < 0) tabPos = 0; if (tabPos > 2) tabPos = 2;
    int built = (g_headBtnT[0] && g_qhMenuBtn && fabs(g_headBuiltW - cw) < 0.5 &&
                 m0(g_headBtnT[0], "superview") == g_scanHead &&
                 m0(g_qhMenuBtn, "superview") == g_scanHead);
    if (!built) {
        clearSubviews(g_scanHead);
        g_headBtnT[0] = g_headBtnT[1] = g_headBtnT[2] = NULL;
        g_scanIndT = NULL; g_headSeg = NULL; g_qhMenuBtn = NULL;
        g_headBuiltW = cw;
        const char *tt[3] = { "推荐", "搜索", "我的库" };
        for (int i = 0; i < 3; i++) {
            g_headBtnT[i] = plainChip(g_scanHead, scanHeadTabX(i), 4,
                                      scanHeadTabW(i), 38, tt[i], i == tabPos,
                                      211 + i, 15.0);
            v0(g_headBtnT[i], "retain");   /* 常驻防clearSubviews后野指针,同区服钮口径 */
        }
        /* 主题色下划线:单条滑动指示(g_scanIndT),圆角1.5 */
        g_scanIndT = initFrame(C("UIView"),
            RECT(scanHeadTabX(tabPos) + (scanHeadTabW(tabPos) - 26.0) / 2.0, 42, 26, 3));
        v1(g_scanIndT, "setBackgroundColor:", ceAccent());
        roundView(g_scanIndT, 1.5); vBool(g_scanIndT, "setClipsToBounds:", 1);
        vBool(g_scanIndT, "setUserInteractionEnabled:", 0);
        v1(g_scanHead, "addSubview:", g_scanIndT);
        char mt[64];
        snprintf(mt, sizeof(mt), "%s%s ⌄", kScanRegionName[g_scanRegion],
                 g_searchMode ? " · 五区" : "");
        g_qhMenuBtn = plainChip(g_scanHead, cw - 118, 8, 104, 34, mt, 1, 883, 12.5);
        v0(g_qhMenuBtn, "retain");
        ceA11y(g_qhMenuBtn, "区服与查询方式菜单", 0);
    }
    /* tab选中态原地刷:字色/字重/下划线滑动,不重建 */
    for (int i = 0; i < 3; i++) {
        id_t b = g_headBtnT[i]; if (!b) continue;
        int sel = (i == tabPos);
        ceA11y(b, NULL, sel);
        mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 0);
        mCN(b, "setTitleColor:forState:", sel ? ceInk() : ref5Muted(), 1);
        id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
        if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:",
                                         15.0, sel ? 0.42 : 0.16));
    }
    if (g_scanIndT && m0(g_scanIndT, "superview") == g_scanHead) {
        v1(g_scanIndT, "setBackgroundColor:", ceAccent());
        CGRect_t to = RECT(scanHeadTabX(tabPos) + (scanHeadTabW(tabPos) - 26.0) / 2.0, 42, 26, 3);
        CGRect_t cur = frameOf(g_scanIndT);
        if (fabs(cur.origin.x - to.origin.x) > 0.5)
            animeFrameEase(g_scanIndT, to, CE_TOOL_PAGE);
    }
    if (g_qhMenuBtn) {
        /* 区服胶囊液态玻璃感:半透明白底+1pt描边手动实现
           (无applyLiquidGlass声明,不走applyGlass白卡) */
        vR(g_qhMenuBtn, "setFrame:", RECT(cw - 118, 8, 104, 34));
        v1(g_qhMenuBtn, "setBackgroundColor:", tinted(ceCard(), 0.62));
        roundView(g_qhMenuBtn, 17); vBool(g_qhMenuBtn, "setClipsToBounds:", 1);
        qhStroke(g_qhMenuBtn, tinted(ceInk(), 0.14), 1.0);
        char mt[64];
        snprintf(mt, sizeof(mt), "%s%s ⌄", kScanRegionName[g_scanRegion],
                 g_searchMode ? " · 五区" : "");
        id_t cur = m0(g_qhMenuBtn, "currentTitle");
        const char *cs = cur ? (const char *)m0(cur, "UTF8String") : NULL;
        if (!cs || strcmp(cs, mt) != 0)
            mCN(g_qhMenuBtn, "setTitle:forState:", ns(mt), 0);
        mCN(g_qhMenuBtn, "setTitleColor:forState:", ceInk(), 0);
        mCN(g_qhMenuBtn, "setTitleColor:forState:", ceInk(), 1);
        id_t ml = respondsTo(g_qhMenuBtn, "titleLabel") ? m0(g_qhMenuBtn, "titleLabel") : NULL;
        if (ml) v1(ml, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.30));
    }
}
/* beta1分段拖动折射:按住左右滑,玻璃指示跟手形变,松手吸附落点选中 */
static void onScanAction(id_t self, SEL_T cmd, id_t sender);
/* beta1顶部原生分段定选:透镜拖动/点按松手由系统发ValueChanged */
/* beta1圆环按压:环底缩放跟手,松手恢复(拖动滚动由strip接管) */
static void onRingPress(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    long t = respondsTo(sender, "tag") ? (long)m0(sender, "tag") : -1;
    int i = (t >= 870) ? (int)(t - 870) : (int)(t - 850);
    id_t sup = m0(sender, "superview");
    id_t bgc = (sup && i >= 0) ? mLong(sup, "viewWithTag:", 732000L + i) : NULL;
    if (!bgc) return;
    /* down/up由sender的highlighted区分:按下时1,松手0 */
    int down = respondsTo(sender, "isHighlighted") && mBool0(sender, "isHighlighted");
    double sc = down ? 1.04 : 1.0;   /* chip按压轻缩放 */
    /* ai.db81 按压缩放走动画从当前值接续,不瞬跳抽搐;模型值同步落位 */
    id_t bl = m0(bgc, "layer");
    double cur = 1.0;
    id_t pres = bl && respondsTo(bl, "presentationLayer") ? m0(bl, "presentationLayer") : NULL;
    id_t cv = pres ? m1(pres, "valueForKeyPath:", ns("transform.scale")) : NULL;
    if (cv && respondsTo(cv, "doubleValue")) cur = mDouble(cv, "doubleValue");
    CGAffine_t tr = {sc, 0, 0, sc, 0, 0};
    ceNoAnim(^{ ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(bgc, S("setTransform:"), tr); });
    if (bl && respondsTo(bl, "addAnimation:forKey:")) {
        id_t a = basicAnim("transform.scale", numd(cur), numd(sc), CE_TOOL_PRESS, 0.0, 0, 0);   /* ai.db102 按压缩放照工具栏按压参数 */
        if (a) { id_t tf = ceEaseCurve(1); if (tf) v1(a, "setTimingFunction:", tf);
                 m2(bl, "addAnimation:forKey:", a, ns("ring.press")); }
    }
}

static void scanRow(id_t parent, double y, double w, ScanItem *it, int idx, int showRank) {
    /* idx: 0..SCAN_MAX-1 搜索结果；SCAN_MAX..+59 名单结果显示序（合 2.1 修复：
       旧名单行 idx=-1 图标登记/勾选全被挡、整行 tag 无 handler，空白+点不中） */
    int isFound = idx >= SCAN_MAX;
    int shown = isFound ? idx - SCAN_MAX : idx;
    id_t card = initFrame(C("UIView"), RECT(0, y, w, 56));
    v1Long(card, "setTag:", 732000L + idx);
    /* 全软件液态：行卡真玻璃，applyGlassRow 只让可见区±一屏折射、离屏温热降级 */
    v1(card, "setBackgroundColor:", ref5Inner()); /* 酷安:白分组卡内浅灰行 */
    { id_t cl0 = m0(card, "layer");   /* beta1 列表容器内行描边分清子容器 */
      if (cl0 && !it->sel) { mD(cl0, "setBorderWidth:", 0.5);
                             v1(cl0, "setBorderColor:", m0(ref5Track(), "CGColor")); } }
    if (it->sel) { id_t cl = m0(card, "layer");
        if (cl) { mD(cl, "setBorderWidth:", 1.6);
                  v1(cl, "setBorderColor:", m0(ceAccent(), "CGColor")); } }
    roundView(card, 14); vBool(card, "setClipsToBounds:", 1);
    v1(parent, "addSubview:", card);
    double x = 12;
    if (showRank) {
        char rk[12]; snprintf(rk, sizeof(rk), "%d", it->rank);
        id_t rl = newLabel(card, x, 15, 30, 26, rk, 15, 0.4, it->rank <= 3 ? ceAccent() : ceMuted());
        v1Long(rl, "setTextAlignment:", 1);
        x += 34;
    }
    id_t iv = initFrame(C("UIImageView"), RECT(x, 6, 44, 44));
    v1(iv, "setBackgroundColor:", tinted(ceTint(), 0.35));  /* 图片占位半透，不垫实底；图本身不加玻璃 */
    v1Long(iv, "setContentMode:", 2);
    roundView(iv, 44.0 * CE_ICON_RADIUS_RATIO); vBool(iv, "setClipsToBounds:", 1);   /* 圆角=边长*0.24同网格 */
    v1(card, "addSubview:", iv);
    if (idx >= 0 && idx < SCAN_MAX + FOUND_SHOW_MAX) {
        iconViewSlotSet(&g_scanIconViews[idx], iv);   /* 登记表保活防野指针 */
        snprintf(g_scanIconTid[idx], 24, "%s", it->tid);
        snprintf(g_scanIconBid[idx], 160, "%s", it->bid);
        char p[MAX_PATH];
        id_t img = iconUnifiedPath(it->tid, it->bid, p, sizeof(p))
                       ? rowThumbCached(p, 46.0) : NULL;
        if (img) { iconSetImage(iv, img); v0(img, "release"); }
        else if (iconFailName(it->tid, it->bid, NULL, 0)) addIconFailed(iv, 44, it->name);
        else addIconLoading(iv, 44);
    }
    const char *reg0 = kScanRegion[isFound ? g_companyRegion : g_scanRegion];
    int inLib = it->bid[0] && dbHasBidRegion(it->bid, reg0);
    int inPend = 0;
    if (!inLib && it->bid[0]) {
        const char *reg = reg0;
        for (int k = 0; k < g_pendN; k++)
            if (strEqNoCase(g_pendBid[k], it->bid) && !strcmp(g_pendRegion[k], reg)) { inPend = 1; break; }
    }
    double tx = x + 54;
    double tw = w - tx - (inLib || inPend ? 138 : 58);
    { id_t nl = newLabel(card, tx, 7, tw, 20, it->name, 14.0, 0.3, ceInk());
      if (nl) { v1Long(nl, "setNumberOfLines:", 1); v1Long(nl, "setLineBreakMode:", 4); } }
    { id_t al = newLabel(card, tx, 29, tw, 16, it->artist, 11.0, 0.04, ceMuted());
      if (al) { v1Long(al, "setNumberOfLines:", 1); v1Long(al, "setLineBreakMode:", 4); } }
    if (inLib || inPend) {
        id_t tag = initFrame(C("UILabel"), RECT(w - 130, 18, 74, 20)); /* 已在未确认不挤字 */
        v1(tag, "setText:", ns(inLib ? "已入库" : "已在未确认"));
        v1(tag, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.5, 0.3));
        v1(tag, "setTextColor:", inLib ? refGreen() : ref5Orange());
        v1Long(tag, "setTextAlignment:", 1);
        v1(tag, "setBackgroundColor:", tinted(inLib ? refGreen() : ref5Orange(), 0.14));
        roundView(tag, 10); vBool(tag, "setClipsToBounds:", 1);
        v1(card, "addSubview:", tag);
    }
    long togTag = isFound ? 900 + shown : 400 + idx;
    id_t ck = btnGhost(inLib ? "✓" : (it->sel ? "✓" : "○"), RECT(w - 52, 8, 40, 40), 15);
    newTap(ck, "doScanAction:", togTag);
    if (inLib) { vBool(ck, "setEnabled:", 0); mD(ck, "setAlpha:", 0.45); }
    { char al[220]; snprintf(al, sizeof(al), "%s，%s", it->name,
          inLib ? "已入库" : (it->sel ? "已选中，点按取消" : "未选中，点按选中"));
      ceA11y(ck, al, it->sel); }
    v1(card, "addSubview:", ck);
    /* 点行勾选/取消（与勾选圈同 tag）；长按看详情 */
    id_t ob = newOverlayBtn(card, 0, 0, w - 58, 56, "doScanAction:", togTag);
    { char al[260]; snprintf(al, sizeof(al), "%s，%s%s", it->name,
          inLib ? "已入库" : (inPend ? "已在未确认" : (it->sel ? "已选中" : "未选中")),
          inLib ? "，不可选中，长按看详情" : "，点按切换选中，长按看详情");
      ceA11y(ob, al, it->sel); }
    if (g_actionTarget && respondsTo(g_actionTarget, "doScanLongPress:")) {
        id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
        lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            lp, S("initWithTarget:action:"), g_actionTarget, S("doScanLongPress:")) : NULL;
        if (lp) {
            mD(lp, "setMinimumPressDuration:", 0.45);
            vBool(lp, "setCancelsTouchesInView:", 1);
            v1(ob, "addGestureRecognizer:", lp); v0(lp, "release");
        }
    }
}
static void scanPaintRow(id_t card, int sel, int inLib, long togTag) {
    if (!card) return;
    id_t cl = m0(card, "layer");
    if (cl) { mD(cl, "setBorderWidth:", sel ? 2.0 : 0.5);
              v1(cl, "setBorderColor:", m0(sel ? ceAccent() : ref5Track(), "CGColor")); }
    /* 勾选钮与整行 overlay 同 tag:按位置找右侧勾选钮,不误改 overlay 标题 */
    id_t subs = m0(card, "subviews");
    unsigned long cnt = subs ? countOf(subs) : 0;
    double cw = frameOf(card).size.w;
    for (unsigned long k = 0; k < cnt; k++) {
        id_t v = atIndex(subs, (long)k);
        if (!v || !isKindOf(v, "UIButton")) continue;
        if ((long)m0(v, "tag") != togTag) continue;
        if (frameOf(v).origin.x < cw - 64.0) continue;
        ceSetButtonTitle(v, inLib ? "✓" : (sel ? "✓" : "○"));
        break;
    }
}
static void scanPaintAllRows(void) {
    if (!g_scanBody) return;
    int n = 0; ScanItem *items = scanCurItems(&n);
    /* beta1 行已装进列表容器,viewWithTag递归找,不再只扫body直属子视图 */
    int paintN = (g_scanTab == 2 && g_searchView == 2) ? SCAN_MAX + g_foundViewN : n;
    for (int idx = (g_scanTab == 2 && g_searchView == 2) ? SCAN_MAX : 0; idx < paintN; idx++) { /* 只刷当前结果行,不递归找110个tag */
        id_t card = mLong(g_scanBody, "viewWithTag:", 732000L + idx);
        if (!card) continue;
        if (idx >= SCAN_MAX) {
            int shown = idx - SCAN_MAX;
            if (shown >= 0 && shown < g_foundViewN) {
                ScanItem *it = &g_scanFound[g_foundView[shown]];
                scanPaintRow(card, it->sel, dbHasBidRegion(it->bid, kScanRegion[g_companyRegion]), 900 + shown);
            }
        } else if (idx < n) {
            scanPaintRow(card, items[idx].sel, dbHasBidRegion(items[idx].bid, kScanRegion[g_scanRegion]), 400 + idx);
        }
    }
}
static void scanSkeleton(id_t parent, double w, const char *tip) {
    newLabel(parent, 16, 12, w - 32, 20, tip, 12.5, 0.1, ceMuted());
    for (int i = 0; i < 10; i++) {
        id_t bar = initFrame(C("UIView"), RECT(12, 40 + i * 62, w - 24, 56));
        v1(bar, "setBackgroundColor:", ref5Inner());
        roundView(bar, 14); vBool(bar, "setClipsToBounds:", 1);
        v1(parent, "addSubview:", bar);
        id_t ic = initFrame(C("UIView"), RECT(12, 6, 44, 44));
        v1(ic, "setBackgroundColor:", tinted(ceTint(), 0.45)); roundView(ic, 11);
        v1(bar, "addSubview:", ic);
        id_t l1 = initFrame(C("UIView"), RECT(66, 12, w * 0.45, 14));
        v1(l1, "setBackgroundColor:", tinted(ceTint(), 0.45)); roundView(l1, 7);
        v1(bar, "addSubview:", l1);
        id_t l2 = initFrame(C("UIView"), RECT(66, 32, w * 0.3, 11));
        v1(l2, "setBackgroundColor:", tinted(ceTint(), 0.45)); roundView(l2, 5);
        v1(bar, "addSubview:", l2);
    }
    /* parent是普通UIView容器(调用方sub),没有setContentSize:——旧版在此必崩。
       滚动内容高由调用方对g_scanBody(UIScrollView)设置,不在这里设。 */
}
static ScanItem *scanCurItems(int *n) {
    /* 渲染只读主线程快照：worker 更新缓存/搜索结果不会撕裂正在渲染的字符串。
       勾选状态按 trackId 跨快照保留。 */
    searchLock();
    if (g_searchVer != g_searchRenderVer) {
        int sn = g_searchN; if (sn < 0) sn = 0; if (sn > SCAN_MAX) sn = SCAN_MAX;
        memcpy(g_searchRender, g_searchItems, sizeof(ScanItem) * (size_t)sn);
        g_searchRenderN = sn; g_searchRenderVer = g_searchVer;
    }
    searchUnlock();
    *n = g_searchRenderN; return g_searchRender;
}
static void scanLayout(void) {
    if (!g_scanBody || !g_homeCard) return;
    CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(g_homeCard, S("frame"));
    double cw = cf.size.w, ch = cf.size.h;
    g_scanCardW = cw;
    double footH = g_scanTab == 3 ? CE_MAKE_FOOT_LIB_H : CE_MAKE_FOOT_H;
    if (g_scanHead) {   /* 酷安紧凑:白分组卡头条圆角16,文字tab+区服胶囊 */
        vR(g_scanHead, "setFrame:", RECT(0, 0, cw, CE_MAKE_HEAD_H));
        { id_t gl = glassLayerOf(g_scanHead); if (gl) v0(gl, "removeFromSuperview"); }
        v1(g_scanHead, "setBackgroundColor:", ceCard());
        vBool(g_scanHead, "setOpaque:", 1);
        roundView(g_scanHead, 16); vBool(g_scanHead, "setClipsToBounds:", 1);
        qhStroke(g_scanHead, tinted(ceInk(), 0.08), 0.5);
    }
    /* beta1 固定区:推荐0(类目进圆环卡)/搜索54(只搜索大卡)/我的库52(分段) */
    g_scanFixedH = g_scanTab == 1 ? 0.0 : (g_scanTab == 2 ? 54.0 : 52.0);
    if (g_scanFixed) {
        vR(g_scanFixed, "setFrame:", RECT(0, CE_MAKE_HEAD_H, cw, g_scanFixedH));
        vBool(g_scanFixed, "setHidden:", 0);
    }
    double bodyTop = CE_MAKE_HEAD_H + g_scanFixedH;
    /* beta1真机修:网格容器与分段行留缝12,与底部工具条到dock间距
       (homeCard底H-122到dock顶H-110=12)上下对齐,不贴死重叠 */
    g_scanBodyY = bodyTop + 12.0;
    g_scanBodyH = ch - bodyTop - 12.0 - footH - 6.0;
    if (g_scanBodyH < 120) g_scanBodyH = 120;
    vR(g_scanBody, "setFrame:", RECT(0, g_scanBodyY, cw, g_scanBodyH));   /* beta1滚动视口与dock同宽 */
    if (g_homeList) vR(g_homeList, "setFrame:", RECT(0, g_scanBodyY, cw, g_scanBodyH));
    vBool(g_scanBody, "setShowsVerticalScrollIndicator:", 0);
    if (g_homeList) vBool(g_homeList, "setShowsVerticalScrollIndicator:", 0);
    v1(g_scanBody, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_scanBody, "setOpaque:", 0);
    if (respondsTo(g_scanBody, "setAlwaysBounceHorizontal:"))
        vBool(g_scanBody, "setAlwaysBounceHorizontal:", 0);
    if (g_homeList) {
        v1(g_homeList, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_homeList, "setOpaque:", 0);
        { id_t hl385 = m0(g_homeList, "layer");
          if (hl385) mD(hl385, "setBorderWidth:", 0); }
        if (respondsTo(g_homeList, "setAlwaysBounceHorizontal:"))
            vBool(g_homeList, "setAlwaysBounceHorizontal:", 0);
    }
    { /* 2.6四角圆角统一(2026-12-27用户定:卡片上边圆角和下边一样):
         滚动视口四角同28固定圆角常驻,卡片进出上下同弧;眉题靠
         顶部contentInset16避开左上弧,不切字。 */
      roundView(g_scanBody, 18); vBool(g_scanBody, "setClipsToBounds:", 1);
      { id_t bl = m0(g_scanBody, "layer");
        if (bl) { vBool(bl, "setMasksToBounds:", 1);
                  if (respondsTo(bl, "setMaskedCorners:")) v1Long(bl, "setMaskedCorners:", 15) /* 四角固定圆角一致 */; } }
      if (g_homeList) { roundView(g_homeList, 28); vBool(g_homeList, "setClipsToBounds:", 1);
          id_t hl = m0(g_homeList, "layer");
          if (hl) { vBool(hl, "setMasksToBounds:", 1);
                    if (respondsTo(hl, "setMaskedCorners:")) v1Long(hl, "setMaskedCorners:", 15); } }
      UIEdgeInsets_t ins = { 16.0, 0.0, 28.0, 0.0 }; /* 顶部16避四角弧切眉题 */   /* beta1内容卡左右边与dock齐平 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(g_scanBody, S("setContentInset:"), ins);
      if (g_homeList) { UIEdgeInsets_t ins2 = { 6.0, 0.0, 6.0, 0.0 };
          ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(g_homeList, S("setContentInset:"), ins2); }
      if (respondsTo(g_scanBody, "setContentInsetAdjustmentBehavior:"))
          v1Long(g_scanBody, "setContentInsetAdjustmentBehavior:", 2);
      if (g_homeList && respondsTo(g_homeList, "setContentInsetAdjustmentBehavior:"))
          v1Long(g_homeList, "setContentInsetAdjustmentBehavior:", 2); }
    if (g_scanFooter) {   /* 酷安紧凑:底栏容器透明,按钮本身成卡(主实心/次白描边) */
        vR(g_scanFooter, "setFrame:", RECT(0, ch - footH, cw, footH));
        { id_t gl = glassLayerOf(g_scanFooter); if (gl) v0(gl, "removeFromSuperview"); }
        v1(g_scanFooter, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_scanFooter, "setOpaque:", 0);
        vBool(g_scanFooter, "setClipsToBounds:", 0);
        roundView(g_scanFooter, 0);
        { id_t fl = m0(g_scanFooter, "layer");
          if (fl) { mD(fl, "setBorderWidth:", 0.0); mD(fl, "setShadowOpacity:", 0.0); } }
        /* beta1三段统一:推荐/搜索/我的库同一套托盘底衬(同底色/描边/
           圆角),我的库筛选框+五按钮与推荐四钮同在托盘体系,不出现
           一页白托盘一页裸按钮。底衬为footer兄弟层,clearSubviews不误伤。 */
        static id_t g_scanTrayBg;
        if (g_scanTrayBg && m0(g_scanTrayBg,"superview") != g_homeCard)
            v1(g_homeCard, "addSubview:", g_scanTrayBg); /* build387 软重启托盘底衬重挂新卡 */
        if (!g_scanTrayBg) {
            g_scanTrayBg = initFrame(C("UIView"), RECT(0, ch - footH, cw, footH));
            vBool(g_scanTrayBg, "setUserInteractionEnabled:", 0);
            v0(g_scanTrayBg, "retain");
            v1(g_homeCard, "addSubview:", g_scanTrayBg);
        }
        vR(g_scanTrayBg, "setFrame:", RECT(0, ch - footH, cw, footH));
        /* 2.6底色露边修:托盘0.18底衬清掉(层保留防布局引用),
           continuous圆角衬底比托盘玻璃圆弧外凸露楔形边。 */
        v1(g_scanTrayBg, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_scanTrayBg, "setOpaque:", 0);
        roundView(g_scanTrayBg, 0);
        { id_t tl = m0(g_scanTrayBg, "layer");
          if (tl) mD(tl, "setBorderWidth:", 0.0); } /* beta1底衬不描边,防双线 */
        if (m0(g_scanTrayBg, "superview") == g_homeCard) {
            v1(g_homeCard, "bringSubviewToFront:", g_scanTrayBg);
            v1(g_homeCard, "bringSubviewToFront:", g_scanFooter);
        }
    }
    /* beta1暗底裁切修:上下暗渐隐罩整删,不压文字不切半 */
    { id_t subs = m0(g_homeCard, "subviews"); unsigned long nn = subs ? countOf(subs) : 0;
      id_t last = nn ? atIndex(subs, nn - 1) : NULL;
      if (g_scanFooter && last != g_scanFooter) {
          if (g_scanHead) v1(g_homeCard, "bringSubviewToFront:", g_scanHead);
          if (g_scanFixed) v1(g_homeCard, "bringSubviewToFront:", g_scanFixed);
          v1(g_homeCard, "bringSubviewToFront:", g_scanFooter);
      } }
    if (g_libSeg) vBool(g_libSeg, "setHidden:", g_scanTab != 3);
    vBool(g_scanBody, "setHidden:", g_scanTab == 3);
    if (g_homeList) vBool(g_homeList, "setHidden:", g_scanTab != 3);
}
/* 搜索头常驻盒：导入名单按钮+搜索框+搜索按钮只建一次，body 重渲染整盒保留
   （玻璃按钮/输入框反复销毁重建=闪+丢焦点）。占位符随模式原地换。 */
static id_t g_searchHeadBox;
static double g_searchHeadBuiltW = 0;
static int g_searchHeadMode = -1;
static double searchHeadEnsure(double y, double w) {
    if (!g_searchHeadBox || g_searchHeadBuiltW != w) {
        if (g_searchHeadBox) { v0(g_searchHeadBox, "removeFromSuperview"); v0(g_searchHeadBox, "release"); g_searchHeadBox = NULL; }
        g_searchHeadBox = initFrame(C("UIView"), RECT(0, y, w, 50)); v0(g_searchHeadBox, "retain"); /* beta1搜索玻璃条与dock同宽 */
        g_searchHeadBuiltW = w; g_searchHeadMode = -1;
        applyGlassUnified(g_searchHeadBox, 25.0);   /* beta1评审:搜索属功能层玻璃 */
        roundView(g_searchHeadBox, 25);
        { /* ai.db79 输入框底色一致:玻璃上内容下垫实底,输入时键盘
             白底不再透过玻璃把框染白,不输入/输入同色。
             build293 底色不对根因:垫层写死ceCard纯白,主题紫时整条搜索栏
             仍白底、只有搜索字跟主题。改ceTint主题洗色(浅=主题向白洗/
             深=主题压暗),与选中胶囊/轨道同源;旧洗色在换色扫换色族
             kind2内,换主题即时重染不重启。 */
          id_t bk79 = initFrame(C("UIView"), RECT(0, 0, w, 50));
          v1Long(bk79, "setTag:", 987079L);
          v1(bk79, "setBackgroundColor:", ceTint()); /* build293 搜索栏底色跟主题ceTint */
          vBool(bk79, "setOpaque:", 1);
          vBool(bk79, "setUserInteractionEnabled:", 0);
          v1Long(bk79, "setAutoresizingMask:", 18);
          roundView(bk79, 25);
          if (respondsTo(g_searchHeadBox, "insertSubview:atIndex:"))
              mCN(g_searchHeadBox, "insertSubview:atIndex:", bk79, 1L);
          else v1(g_searchHeadBox, "addSubview:", bk79); }
        g_scanSearchF = acctField(g_searchHeadBox, 6, 3, w - 102, "输入词筛选当前系，点搜索查商店", 0);
        ceA11y(g_scanSearchF, "搜索或筛选应用", 0);
        vTarget(g_scanSearchF, "addTarget:action:forControlEvents:", g_actionTarget, S("doScanSearchEdit"), 131072UL);
        vTarget(g_scanSearchF, "addTarget:action:forControlEvents:", g_actionTarget, S("doScanSearchGo"), 524288UL);
        id_t sb = btnRefPrimary("搜索", RECT(w - 90, 3, 84, 44), 14.0); /* beta1主题色染色玻璃,与搜索框同高44 */
        newTap(sb, "doScanAction:", 260); v1(g_searchHeadBox, "addSubview:", sb);
    }
    vR(g_searchHeadBox, "setFrame:", RECT(0, y, w, 50));
    /* build293 常驻盒不重建:每次显框按当前主题重染垫层,不留旧底色 */
    { id_t bk293 = mLong(g_searchHeadBox, "viewWithTag:", 987079L);
      if (bk293) { vBool(bk293, "setHidden:", 0);
                   v1(bk293, "setBackgroundColor:", ceTint()); } }
    { id_t sep385 = mLong(g_searchHeadBox, "viewWithTag:", 987385L);
      if (sep385) v0(sep385, "removeFromSuperview"); /* build387 涂鸦分隔线残留摘除 */
      if (!glassLayerOf(g_searchHeadBox)) applyGlassUnified(g_searchHeadBox, 25.0); }
    if (g_scanFixed && m0(g_searchHeadBox, "superview") != g_scanFixed) v1(g_scanFixed, "addSubview:", g_searchHeadBox);
    if (g_searchHeadMode != g_searchMode && g_scanSearchF) {
        g_searchHeadMode = g_searchMode;
        v1(g_scanSearchF, "setPlaceholder:", ns(g_searchMode
            ? "输入名字，五区服合并查询（空格或 / 分隔可批量）"
            : "输入词筛选当前系，点搜索查商店"));
    }
    if (g_scanSearchF && !mBool0(g_scanSearchF, "isFirstResponder")) {
        const char *cur = utf8(m0(g_scanSearchF, "text"));
        if (!cur) cur = "";
        if (strcmp(cur, g_searchWord)) v1(g_scanSearchF, "setText:", ns(g_searchWord));
    }
    if (g_scanSearchF) { vR(g_scanSearchF, "setFrame:", RECT(6, 3, w - 102, 44));
        v1(g_scanSearchF, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_scanSearchF, "setOpaque:", 0); /* ai.db79 输入框本体恒透明底色只走实底垫层 */
        { id_t gl = glassLayerOf(g_scanSearchF); if (gl) v0(gl, "removeFromSuperview"); } }
    return 50;
}
/* body 清理保留常驻盒（推荐条/公司胶囊/二选一/搜索头），其余照常重建 */
static void scanBodyClearKeep(void) {
    if (!g_scanBody) return;
    id_t keep[4] = { g_recStrip, g_coChipBox, g_pairModeBox.box, g_searchHeadBox };
    for (;;) {
        id_t subs = m0(g_scanBody, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        id_t victim = NULL;
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            int kept = 0;
            for (int k = 0; k < 4; k++) if (keep[k] && v == keep[k]) kept = 1;
            if (!kept) { victim = v; break; }
        }
        if (!victim) break;
        v0(victim, "removeFromSuperview");
    }
    glassRowsPrune();   /* 旧行同帧注销释放,不等看门狗,搜索清屏不留玻璃行登记 */
    /* 根因修复：常驻盒不用 hidden 切换——玻璃视图 unhide 首帧材质淡入=整排闪。
       非当前页签的盒子停到内容区外（y=-900，仍在层级里玻璃保持温热），
       回到该页签时 ensure 函数 setFrame 恢复原位，不经历 unhide。 */
    {
        id_t boxes[5] = { g_recStrip, g_coChipBox, g_searchHeadBox, g_pairModeBox.box, g_importBtn };
        int active[5] = { g_scanTab == 1, g_scanTab == 2, g_scanTab == 2, g_scanTab == 2, g_scanTab == 2 };
        for (int k = 0; k < 5; k++) {
            if (!boxes[k] || active[k]) continue;
            CGRect_t f = frameOf(boxes[k]);
            if (f.origin.y > -800.0) vR(boxes[k], "setFrame:", RECT(f.origin.x, -900.0, f.size.w, f.size.h));
        }
    }
}
static void scanRenderBodyInner(void);
/* ai.db79 查ID推荐搜索空白自愈:日志证网格在建(shown=42)但body整片空白,
   头/搜索/底钮正常。进页/重渲染后强制body可见态:父视图回homeCard、
   hidden/alpha/opacity复位、摘mask、transform回单位、层序压homeList/
   托盘底衬且在头/固定/底栏下、offset钳回内容内;子视图只剩常驻盒
   (hero/网格没建上)则整段重建一次。诊断面包屑留帧/透明/子视图数/
   offset/contentSize,真机仍空白时日志可定死是哪一态。 */
static int scanBodyContentN(void) {
    if (!g_scanBody) return 0;
    id_t keep[4] = { g_recStrip, g_coChipBox, g_pairModeBox.box, g_searchHeadBox };
    id_t subs = m0(g_scanBody, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    int c = 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i); int kept = 0;
        for (int k = 0; k < 4; k++) if (keep[k] && v == keep[k]) kept = 1;
        if (!kept) c++;
    }
    return c;
}
static void scanBodyHeal(const char *why) {
    /* ai.db80 我的库homeList同被opacity毒化,tab3也自愈alpha不早退 */
    if (g_scanTab == 3 && g_homeList) {
        if (mDouble(g_homeList, "alpha") < 0.99) {
            id_t hl = m0(g_homeList, "layer");
            if (hl && respondsTo(hl, "removeAnimationForKey:")) {
                v1(hl, "removeAnimationForKey:", ns("scan.o"));
                v1(hl, "removeAnimationForKey:", ns("dock.row.op"));
            }
            mD(g_homeList, "setAlpha:", 1.0);
            if (hl) vFloat(hl, "setOpacity:", 1.0f);
            crumbLog("ai.db80 我的库homeList alpha自愈 why=%s", why ? why : "");
        }
        vBool(g_homeList, "setHidden:", 0);
    }
    if (!g_scanBody || !g_homeCard || g_scanTab == 3) return;
    CGRect_t bf = frameOf(g_scanBody);
    double alpha = respondsTo(g_scanBody, "alpha") ? mDouble(g_scanBody, "alpha") : 1.0;
    int hid = mBool0(g_scanBody, "isHidden") ? 1 : 0;
    int inHome = (m0(g_scanBody, "superview") == g_homeCard) ? 1 : 0;
    int cn = scanBodyContentN();
    CGPoint_t off = contentOffsetOf(g_scanBody);
    CGSize_t cs = ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentSize"));
    int bad = (!inHome || hid || alpha < 0.99 || bf.size.w < 100 || bf.size.h < 100 ||
               bf.origin.y < 0 || off.x != 0 || cn == 0);
    if (bad)
        crumbLog("ai.db79 查IDbody自愈 why=%s tab=%d inHome=%d hid=%d alpha=%.2f frame=%.0f,%.0f,%.0f,%.0f contentN=%d off=%.0f,%.0f cs=%.0f,%.0f",
                 why ? why : "", g_scanTab, inHome, hid, alpha,
                 bf.origin.x, bf.origin.y, bf.size.w, bf.size.h, cn,
                 off.x, off.y, cs.w, cs.h);
    if (!inHome) v1(g_homeCard, "addSubview:", g_scanBody);
    vBool(g_scanBody, "setHidden:", 0);
    /* ai.db80 查ID空白未修根治:日志alpha=0.00每轮render复现,旧自愈只写
       setAlpha模型值,残留opacity动画(fill forwards/迟到回放)下一帧又把
       presentation压回0整片空白。alpha异常时先清body全部残留过渡动画
       (scan/dock.row/page.row)再无条件复位alpha+layer opacity,动画正常
       时(alpha>=0.99)不碰不砍过渡。 */
    if (alpha < 0.99) {
        id_t bl0 = m0(g_scanBody, "layer");
        if (bl0 && respondsTo(bl0, "removeAnimationForKey:")) {
            const char *keys[7] = {"scan.x","scan.y","scan.o","dock.row.x",
                                   "dock.row.op","page.row.x","page.row.op"};
            for (int i = 0; i < 7; i++) v1(bl0, "removeAnimationForKey:", ns(keys[i]));
        }
        mD(g_scanBody, "setAlpha:", 1.0); /* ai.db80 清残留动画后alpha无条件复位 */
        if (bl0) vFloat(bl0, "setOpacity:", 1.0f); /* ai.db80 opacity是float,mD double通道写1.0恒变0空白根因 */
    }
    { id_t bl = m0(g_scanBody, "layer");
      if (bl) {
          if (respondsTo(bl, "opacity") && mFloat(bl, "opacity") < 0.99f)
              vFloat(bl, "setOpacity:", 1.0f); /* ai.db80 float通道读opacity */
          if (respondsTo(bl, "mask") && m0(bl, "mask"))
              v1(bl, "setMask:", NULL); /* ai.db79 body无合法mask,误挂摘掉 */
      } }
    { CGAffine_t tr = ((CGAffine_t (*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("transform"));
      if (tr.a != 1.0 || tr.b != 0 || tr.c != 0 || tr.d != 1.0 || tr.tx != 0 || tr.ty != 0)
          ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
              g_scanBody, S("setTransform:"), (CGAffine_t){1.0,0,0,1.0,0,0}); }
    if (bf.size.w < 100 || bf.size.h < 100 || bf.origin.y < 0) scanLayout();
    /* ai.db80 评审S1:层序只在异常时重排,每render无条件bringFront触发玻璃重采样整排闪 */
    if (bad) {
        v1(g_homeCard, "bringSubviewToFront:", g_scanBody);
        if (g_scanHead) v1(g_homeCard, "bringSubviewToFront:", g_scanHead);
        if (g_scanFixed) v1(g_homeCard, "bringSubviewToFront:", g_scanFixed);
        if (g_scanFooter) v1(g_homeCard, "bringSubviewToFront:", g_scanFooter);
    }
    { /* offset钳回内容内,不停在内容外空白区 */
      CGRect_t bb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("bounds"));
      UIEdgeInsets_t ins = ((UIEdgeInsets_t (*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentInset"));
      double minY = -ins.top;
      double maxY = cs.h + ins.bottom - bb.size.h;
      if (maxY < minY) maxY = minY;
      double ty = off.y; if (ty < minY) ty = minY; if (ty > maxY) ty = maxY;
      if (ty != off.y || off.x != 0)
          vPoint(g_scanBody, "setContentOffset:", (CGPoint_t){0.0, ty});
    }
}
static void scanRenderBody(void) {
    /* 2.6切换保位(2026-12-27用户定:点公司系自动弹到最顶部没动画):
       公司系/推荐类目/顶部三段/区服同页切换一律保留滚动位,不回顶;
       新内容更短时按新contentSize钳制到可滚范围,不露空白。
       我的库(tab3)走g_homeList自有保位,这里不碰g_scanBody偏移,
       切回推荐/搜索仍停在离开时的位置。 */
    static int s_bodyKey = -1;
    int key = g_scanTab * 100000 + g_searchView * 10000 + (g_coIdx + 2) * 100 +
              g_scanRegion * 10 + g_searchMode;
    double keepOff = -1;
    int sameKey = (key == s_bodyKey);
    (void)sameKey;   /* 保位不再分同/异key:切换与同视图刷新同口径 */
    if (g_scanBody && g_scanTab != 3) {
        CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentOffset"));
        keepOff = o.y;
    }
    s_bodyKey = key;
    scanRenderBodyInner();
    if (g_scanBody && g_scanTab != 3 && keepOff > -1.0e9) {
        /* 预览滑动不抽搐:只在滚动位真被改动(>0.5pt)时才写回。
           无条件setContentOffset同值也会打断拖动/惯性减速,滑着滑着被
           后台刷新定住再弹开;没漂移就完全不碰,保留最后显示的预览位置。
           keepOff<=0(顶部回弹区)同理不强拉回-6。 */
        CGSize_t cs = ((CGSize_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentSize"));
        CGRect_t bb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("bounds"));
        UIEdgeInsets_t ins = ((UIEdgeInsets_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentInset"));
        double minY = -ins.top;
        double maxY = cs.h + ins.bottom - bb.size.h;
        if (maxY < minY) maxY = minY;
        double ty = keepOff;
        if (ty < minY) ty = minY;
        if (ty > maxY) ty = maxY;   /* 切换保位钳制:新组更短停在底,不跳顶不露空 */
        CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentOffset"));
        double dy = o.y - ty; if (dy < 0) dy = -dy;
        double dx = o.x - 0.0; if (dx < 0) dx = -dx;
        if (dy > 0.5 || dx > 0.5)
            vPoint(g_scanBody, "setContentOffset:", (CGPoint_t){0.0, ty});
    }
    /* ai.db79 渲染后自愈:内容没建上(只剩常驻盒)整段重建一次再验 */
    { CGSize_t cs2 = g_scanBody ? ((CGSize_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentSize")) : (CGSize_t){0,0};
      if (g_scanBody && g_scanTab != 3 && (scanBodyContentN() == 0 || cs2.h < 10.0)) {
        /* ai.db80 DeepSeek清单:content高0/无cell旧frame残留整段重建一次 */
        crumbLog("ai.db79 查IDbody渲染后为空重建 tab=%d csH=%.0f", g_scanTab, cs2.h);
        scanRenderBodyInner();
      } }
    scanBodyHeal("render");
}
/* beta1 查询页已选真实计数(只读现有勾选源,不改计数口径) */
static int ref5QuerySelCount(void) {
    if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) {
        int idx = g_scanTab == 1 ? COMPANY_N + g_recCat : g_coIdx;
        if (idx == -2) { int c = 0; for (int i = 0; i < 96; i++) if (g_sysSel[i]) c++; return c; }
        if (idx < 0 || idx >= CO_TOTAL) return 0;
        int c = 0; coLock();
        CoCache *cc = &g_coCache[idx][g_scanRegion];
        if (cc->items) for (int i = 0; i < cc->n; i++) if (cc->items[i].sel) c++;
        coUnlock(); return c;
    }
    if (g_scanTab == 2 && g_searchView == 2) {
        int c = 0;
        for (int i = 0; i < g_companyTotal; i++)
            if ((g_scanState[i] == 1 || g_scanState[i] == 3) && g_scanFound[i].sel) c++;
        return c;
    }
    int n = 0; ScanItem *items = scanCurItems(&n); int c = 0;
    for (int i = 0; i < n; i++) if (items[i].sel) c++;
    return c;
}
static void scanRenderBodyInner(void) {
    if (!g_scanBody) return;   /* 渲染热路径不写日志 */
    scanBodyClearKeep();   /* 常驻盒保留不重建，防胶囊整排闪 */
    for (int i = 0; i < SCAN_MAX + FOUND_SHOW_MAX; i++) { iconViewSlotSet(&g_scanIconViews[i], NULL); g_scanIconTid[i][0] = 0; g_scanIconBid[i][0] = 0; }
    /* 本次不渲染公司系/推荐网格(搜索结果/名单/我的库):旧网格格子已被
       scanBodyClearKeep摘下释放,图标登记必须同帧清掉,否则后台回填闪退 */
    if (!(g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0))) coIconRegistryClear();
    double w = g_scanCardW;   /* beta1内容宽=dock宽 */
    double y = 0;
    if (g_scanTab == 3) { vSize(g_scanBody, "setContentSize:", (CGSize_t){w, 1}); return; }
    /* beta1 合并2.4框架:眉题大标题+大卡大数字+圆环入口+指标小卡 */
    loadDbEntriesThrottled(); pendLoadThrottled(); /* 切换不全量读SQLite/解析未确认,写路径仍强刷 */
    qhParkFixedChips();   /* 旧胶囊盒停屏外,入口迁圆环/菜单 */
    coValidateAll(g_scanRegion);
    { const char *eb = g_scanTab == 1 ? "查询 · 推荐"
                     : g_searchView == 2 ? "查询 · 名单" : "查询 · 搜索";
      const char *tt = g_scanTab == 1 ? "推荐"
                     : g_searchView == 2 ? "名单扫描"
                     : g_searchView == 1 ? "搜索结果" : "搜索";
      int showHabit = (g_scanTab == 1 || g_searchView == 0);
      y += qhHeroAndCards(g_scanBody, y, w, eb, tt, ref5QuerySelCount(), showHabit); }
    if (g_scanTab == 1) {   /* 推荐：类目胶囊横滑 + 内嵌网格（内置数据本地秒显） */
        if (g_recCat < 0) g_recCat = 0; if (g_recCat >= CAT_N) g_recCat = CAT_N - 1;
        g_coIdx = COMPANY_N + g_recCat; g_coRegion = g_scanRegion;
        coLoadBuiltin(); coLoadRegion(g_coIdx, g_coRegion, g_coForceOnceIdx == g_coIdx ? 1 : 0); g_coForceOnceIdx = -99;
        coValidateAll(g_scanRegion);   /* 其余类目胶囊数量后台逐个校验 */
        /* beta1 类目入口在圆环卡,固定条已停屏外 */
        int ac = coActualCount(g_coIdx, g_scanRegion);
        char ttl[200];
        if (ac >= 0)
            snprintf(ttl, sizeof(ttl), "%s · %s %d 个 · 点选，长按详情",
                     kCategories[g_recCat], kScanRegionName[g_scanRegion], ac);
        else if (coStateOf(g_coIdx, g_scanRegion) == 3)
            snprintf(ttl, sizeof(ttl), "%s · %s校验失败，点上方胶囊重试",
                     kCategories[g_recCat], kScanRegionName[g_scanRegion]);
        else
            snprintf(ttl, sizeof(ttl), "%s · %s校验中…（按该区上架情况显示）",
                     kCategories[g_recCat], kScanRegionName[g_scanRegion]);
        double gh = qhGridSection(g_scanBody, y, w, ttl);   /* beta1 图标整体装容器 */
        vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + gh + 14});
        return;
    } else {   /* 搜索：模式 + 系统应用/12公司系胶囊 + 导入名单 + 搜索框 + 中间区 */
        /* 固定头:二选一/公司系/导入/搜索钉住,列表只滚下方结果 */
        if (g_searchView == 1) crumbLog("搜索渲染 入口 loading=%d mode=%d", g_searchLoading, g_searchMode);
        coValidateAll(g_scanRegion);
        /* beta1 固定区只留搜索大卡;模式/导入进菜单,公司系进圆环 */
        searchHeadEnsure(2, w);
        if (g_searchView == 1) crumbLog("搜索渲染 固定头完成");
        if (g_searchView == 2) {   /* 名单扫描进度/结果（原公司系页） */
            if (g_companyRunning || g_companySummary[0]) {
                char st[220];
                snprintf(st, sizeof(st), "%s · %s区扫描中 已完成 %d/%d · 已新增 %d",
                         g_scanTitle, kScanRegionName[g_companyRegion],
                         g_companyDone, g_companyTotal, g_addedN);
                id_t listCard = qhSectionCard(g_scanBody, y, w, 140);   /* beta1 名单单独容器 */
                double ly = 14;
                newLabel(listCard, 16, ly, w - 172, 22, g_companyRunning ? st : g_companySummary, 13, 0.25, ceInk());
                if (g_companyRunning) {
                    (void)plainChip(listCard, w - 96, ly - 4, 80, 32, "取消", 0, 220, 13.5);
                } else {
                    id_t gb = btnRefPrimary("去我的库查看", RECT(w - 146, ly - 4, 130, 34), 13.5);
                    newTap(gb, "doScanAction:", 221); v1(listCard, "addSubview:", gb);
                }
                ly += 44;
                loadDbEntriesThrottled(); pendLoadThrottled();
                int shown = 0, foundN = 0;
                static ScanItem foundItems[FOUND_SHOW_MAX];
                g_foundViewN = 0;
                for (int i = 0; i < g_companyTotal; i++) {
                    if (g_scanState[i] == 1 || g_scanState[i] == 3) {
                        foundN++;
                        if (shown < FOUND_SHOW_MAX) {
                            g_foundView[shown] = i; g_foundViewN = shown + 1;
                            foundItems[shown] = g_scanFound[i];
                            scanRow(listCard, ly, w - 24, &g_scanFound[i], SCAN_MAX + shown, 0);
                            { id_t rc = mLong(listCard, "viewWithTag:", 732000L + SCAN_MAX + shown);
                              if (rc) { CGRect_t rf = frameOf(rc);
                                        vR(rc, "setFrame:", RECT(12, rf.origin.y, rf.size.w, rf.size.h)); } }
                            ly += 62; shown++;
                        }
                    }
                }
                scanKickIcons(foundItems, shown);
                if (foundN > shown) {
                    char more[160]; snprintf(more, sizeof(more), "已找到 %d 个，只显示前 %d 个；点行勾选、长按看详情，全部都在「我的库 · 未确认」里。", foundN, shown);
                    newLabel(listCard, 16, ly + 2, w - 32, 20, more, 12, 0.05, ceMuted()); ly += 26;
                }
                if (shown == 0 && g_companyRunning) {
                    newLabel(listCard, 16, ly + 6, w - 32, 20, "结果逐个回来就逐个显示，不用等全部扫完…", 12, 0.05, ceMuted());
                    ly += 30;
                }
                double cardH = ly + 4;
                vR(listCard, "setFrame:", RECT(0, y, w, cardH));
                y += cardH;
            } else {
                id_t tipCard = qhSectionCard(g_scanBody, y, w, 56);
                newLabel(tipCard, 16, 17, w - 32, 22, "点上方公司系看应用网格，或导入名单扫描。", 12.5, 0.05, ceMuted());
                y += 56;
            }
            vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + 14});
            return;
        }
        if (g_searchView == 0) {   /* 公司系/系统应用内嵌网格（不弹窗） */
            if (g_coIdx >= 0) { g_coRegion = g_scanRegion; coLoadRegion(g_coIdx, g_coRegion, g_coForceOnceIdx == g_coIdx ? 1 : 0); g_coForceOnceIdx = -99; }
            int ac = coActualCount(g_coIdx, g_scanRegion);
            char ttl[160];
            if (g_coIdx == -2)
                snprintf(ttl, sizeof(ttl), "系统应用 · %d 个 · 与区服无关，点选，长按复制 ID", ac);
            else if (ac >= 0)
                snprintf(ttl, sizeof(ttl), "%s · %s %d 个 · 点选，长按详情", coNameOf(g_coIdx), kScanRegionName[g_scanRegion], ac);
            else if (coStateOf(g_coIdx, g_scanRegion) == 3)
                snprintf(ttl, sizeof(ttl), "%s · %s校验失败，点上方胶囊重试", coNameOf(g_coIdx), kScanRegionName[g_scanRegion]);
            else
                snprintf(ttl, sizeof(ttl), "%s · %s校验中…（按该区上架情况显示）", coNameOf(g_coIdx), kScanRegionName[g_scanRegion]);
            if (g_coFilter[0]) {
                char ttl2[220]; snprintf(ttl2, sizeof(ttl2), "%s · 筛选「%s」", ttl, g_coFilter);
                snprintf(ttl, sizeof(ttl), "%s", ttl2);
            }
            double gh = qhGridSection(g_scanBody, y, w, ttl);   /* beta1 图标整体装容器 */
            vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + gh + 14});
            return;
        }
        if (g_searchMode == 1) {
            id_t noteCard = qhSectionCard(g_scanBody, y, w, 76);
            newLabel(noteCard, 16, 14, w - 32, 48,
                     "五区服合并：五区结果合并进「我的库 · 未确认」，每区至少 4 条、按区服分组；搜系统应用关键词只出系统应用。",
                     12.5, 0.05, ceMuted());
            vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + 90});
            return;
        }
        if (g_searchLoading) {
            id_t sub = qhSectionCard(g_scanBody, y, w, 720);   /* beta1 骨架单独容器 */
            scanSkeleton(sub, w, "搜索中…");
            vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + 734});
            crumbLog("搜索渲染 骨架屏完成");
            return;
        }
        int sn = 0; scanCurItems(&sn);
        if (sn == 0) {
            id_t emptyCard = qhSectionCard(g_scanBody, y, w, 76);
            newLabel(emptyCard, 16, 14, w - 32, 48,
                     g_searchErr[0] ? g_searchErr : "输入名字点搜索，或点上方公司系看应用网格。",
                     12.5, 0.05, g_searchErr[0] ? ceRed() : ceMuted());
            vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + 90});
            return;
        }
    }
    int n = 0; ScanItem *items = scanCurItems(&n);
    loadDbEntriesThrottled(); pendLoadThrottled();
    /* beta1 搜索结果整体装容器:标题+行同卡,行是卡内子容器 */
    { char rt[64]; snprintf(rt, sizeof(rt), "搜索结果 · %d 个 · 点选，长按详情", n);
      id_t resCard = qhSectionCard(g_scanBody, y, w, 140);
      newLabel(resCard, 16, 13, w - 32, 20, rt, 13, 0.34, ceInk());
      double ly = 44;
      for (int i = 0; i < n; i++) {
          scanRow(resCard, ly, w - 24, &items[i], i, 0);
          id_t rc = mLong(resCard, "viewWithTag:", 732000L + i);
          if (rc) { CGRect_t rf = frameOf(rc);
                    vR(rc, "setFrame:", RECT(12, rf.origin.y, rf.size.w, rf.size.h)); }
          ly += 62;
      }
      double cardH = ly + 4;
      vR(resCard, "setFrame:", RECT(0, y, w, cardH));
      y += cardH; }
    vSize(g_scanBody, "setContentSize:", (CGSize_t){w, y + 14});
    crumbLog("搜索渲染 结果行完成 n=%d", n);
    scanKickIcons(items, n);
}
/* ---------- 保存当前所选:命名清单,发送ID库下拉复用 ----------
   P2 存储走 SQLite selections/selection_items 表(旧
   Documents/saved-id-selections/ 仅迁移源,保留不删)。
   同名覆盖整份替换/追加合并去重;最新在下。 */
#define SAVED_SEL_MAX 200
#define SAVED_ITEM_MAX 3200
typedef struct { char name[200]; char bid[160]; char region[8]; } SavedItem;
typedef struct { char name[256]; char file[80]; int count; long updated; } SavedSel;   /* 256:120 截断长清单名会身份失效(同前缀两份撞名/删错份) */
static SavedItem *g_savedPend; static int g_savedPendN;
typedef struct { SavedSel *out; int cap; int total; } SavedLoadCtx;
static int g_savedSelLoadErr;   /* 最近一次 savedSelLoad 是否读失败(与空清单区分) */
static int savedSelLoadCb(void *ctx, const char *name, long cnt,
                          long long updated) {
    SavedLoadCtx *c = (SavedLoadCtx *)ctx;
    if (c->cap <= 0) return 1;
    /* 环形写入:ids_selection_list 按 updated 升序(旧->新),超过 cap 时
       保留最新 cap 份;旧版写满就停,>200 份时最新清单永远看不见 */
    SavedSel *slot = &c->out[c->total % c->cap];
    snprintf(slot->name, sizeof(slot->name), "%s", name);
    slot->file[0] = 0;
    slot->count = (int)cnt;
    slot->updated = (long)updated;
    c->total++;
    return 0;
}
static int savedSelLoad(SavedSel *out, int cap) {
    g_savedSelLoadErr = 0;
    storeEnsureOpen();
    if (!storeReady() || !out || cap <= 0) { g_savedSelLoadErr = 1; return 0; }
    SavedLoadCtx c = { out, cap, 0 };
    if (ids_selection_list(g_store, savedSelLoadCb, &c) != 0) {
        g_savedSelLoadErr = 1; return 0;
    }
    if (c.total <= cap) return c.total;
    /* 环形转正:最旧的保留份在 total%cap 处,旋到下标 0(旧上新下不变) */
    SavedSel *tmp = (SavedSel *)malloc(sizeof(SavedSel) * (size_t)cap);
    if (tmp) {
        int start = c.total % cap;
        for (int i = 0; i < cap; i++) tmp[i] = out[(start + i) % cap];
        memcpy(out, tmp, sizeof(SavedSel) * (size_t)cap);
        free(tmp);
    }
    return cap;
}
typedef struct { SavedItem *out; int cap; int n; } SavedItemsCtx;
static int savedItemsCb(void *ctx, const IDSIdEntry *r,
                        long long created, long long updated) {
    (void)created; (void)updated;
    SavedItemsCtx *c = (SavedItemsCtx *)ctx;
    if (c->n >= c->cap) return 1;
    /* 条目名以保存时的 name 为准:保存时写进 selection_items.name 的是
       store_name,ID 库的 input_name(用户当时输入词)不许劫持清单条目名 */
    const char *nm = r->store_name[0] ? r->store_name : r->input_name;
    snprintf(c->out[c->n].name, sizeof(c->out[0].name), "%s",
             nm[0] ? nm : r->bundle_id);
    snprintf(c->out[c->n].bid, sizeof(c->out[0].bid), "%s", r->bundle_id);
    snprintf(c->out[c->n].region, 8, "%s", r->region);
    c->n++;
    return 0;
}
/* P2:按清单名读(旧版按 sel-*.txt 文件名,已退场)。
   返回 -1=读失败(库没开/查询出错),0=清单确实为空,调用方必须区分:
   追加保存读失败时中止,绝不拿空清单覆盖旧清单 */
static int savedItemsRead(const char *name, SavedItem *out, int cap) {
    storeEnsureOpen();
    if (!storeReady() || !name || !name[0] || !out || cap <= 0) return -1;
    SavedItemsCtx c = { out, cap, 0 };
    if (ids_selection_load(g_store, name, savedItemsCb, &c) != 0) return -1;
    return c.n;
}
static void savedAddItem(SavedItem *arr, int *n, const char *name,
                         const char *bid, const char *region) {
    /* 身份 bid+区服:同名不同 ID、同 ID 不同区都并存,绝不按名字合并 */
    if (!bid || !bid[0] || *n >= SAVED_ITEM_MAX) return;
    if (!region) region = "";
    for (int i = 0; i < *n; i++)
        if (strEqNoCase(arr[i].bid, bid) && dbRegionEq(arr[i].region, region)) return;
    snprintf(arr[*n].name, sizeof(arr[*n].name), "%s", name && name[0] ? name : bid);
    snprintf(arr[*n].bid, sizeof(arr[*n].bid), "%s", bid);
    snprintf(arr[*n].region, 8, "%s", region); (*n)++;
}
static int savedCollectCurrent(SavedItem *arr) {
    int n = 0; loadDbEntries(); pendLoad();
    if (g_scanTab == 3 && g_homeTab == 0) {
        for (int i = 0; i < g_pendN && i < PEND_MAX; i++)
            if (g_pendSel[i]) savedAddItem(arr, &n, pendDisplayName(i), g_pendBid[i], g_pendRegion[i]);
    } else if (g_scanTab == 3) {
        for (int i = 0; i < g_dbN; i++)
            if (dbSelContains(g_dbBid[i], g_dbRegion[i]))
                savedAddItem(arr, &n, g_dbName[i], g_dbBid[i], g_dbRegion[i]);
    } else if (g_scanTab == 2 && g_searchView == 2) {
        for (int i = 0; i < g_companyTotal; i++)
            if ((g_scanState[i] == 1 || g_scanState[i] == 3) && g_scanFound[i].sel)
                savedAddItem(arr, &n, g_scanFound[i].name, g_scanFound[i].bid, kScanRegion[g_companyRegion]);
    } else if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) {
        for (int i = 0; i < g_coRenderN; i++)
            if (g_coRender[i].sel) savedAddItem(arr, &n, g_coRender[i].name, g_coRender[i].bid,
                                            g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion]);
    } else {
        int sn = 0; ScanItem *items = scanCurItems(&sn);
        for (int i = 0; i < sn; i++)
            if (items[i].sel) savedAddItem(arr, &n, items[i].name, items[i].bid, kScanRegion[g_scanRegion]);
    }
    return n;
}
static void savedSelCommit(const char *name, int mode) {   /* 0新建/覆盖 1追加 */
    static SavedSel arr[SAVED_SEL_MAX];
    int n = savedSelLoad(arr, SAVED_SEL_MAX), idx = -1;
    if (g_savedSelLoadErr) {
        showNotice("保存失败", "清单列表没读出来，没敢覆盖，再试一次。", 0); return;
    }
    for (int i = 0; i < n; i++) if (strEqNoCase(arr[i].name, name)) { idx = i; break; }
    SavedItem *items = (SavedItem *)calloc(SAVED_ITEM_MAX, sizeof(SavedItem));
    if (!items) { showNotice("保存失败", "内存不够,稍后再试。", 0); return; }
    int cnt = 0;
    if (mode == 1 && idx >= 0) {
        cnt = savedItemsRead(arr[idx].name, items, SAVED_ITEM_MAX);
        if (cnt < 0) { free(items);
            showNotice("保存失败", "旧清单没读出来，没敢覆盖，再试一次。", 0); return; }
    }
    for (int i = 0; i < g_savedPendN; i++)
        savedAddItem(items, &cnt, g_savedPend[i].name, g_savedPend[i].bid, g_savedPend[i].region);
    if (idx < 0 && n >= SAVED_SEL_MAX) { free(items);
        showNotice("保存的清单太多了", "已达上限,先覆盖一份旧的。", 2); return; }
    /* P2:整份清单一个事务写进 selections 表,不再写 index.tsv+sel 文件 */
    storeEnsureOpen();
    int ok = 0;
    if (storeReady()) {
        IDSIdEntry *rows = (IDSIdEntry *)calloc(
            (size_t)(cnt > 0 ? cnt : 1), sizeof(IDSIdEntry));
        if (rows) {
            for (int i = 0; i < cnt; i++) {
                rows[i].bundle_id = items[i].bid;
                rows[i].region = items[i].region;
                rows[i].input_name = items[i].name;
                rows[i].store_name = items[i].name;
                rows[i].developer = ""; rows[i].version = "";
                rows[i].score = -1; rows[i].source = "保存清单";
            }
            /* 同名大小写不敏感改名:先存新名、成功后再删旧名(旧版先删后存,
               存失败旧清单也已经没了);删旧名失败要据实提示两份并存 */
            ok = ids_selection_save(g_store, name, rows, cnt) == 0;
            if (ok && idx >= 0 && strcmp(arr[idx].name, name) &&
                ids_selection_delete(g_store, arr[idx].name) != 0)
                ok = 2;   /* 新名已存好,旧名没删掉 */
            free(rows);
        }
    }
    free(items);
    if (!ok) { showNotice("保存失败", "清单没写进数据库,再试一次。", 0); return; }
    if (ok == 2) {
        showNotice("已保存，但旧名没删掉",
                   "新清单已存好，旧的大小写版本还留着，发送 ID 库里会出现两份，手动确认后再覆盖一次。", 2);
        appLog("保存当前所选: %s mode=%d count=%d 旧名删除失败", name, mode, cnt);
        return;
    }
    char msg[420];
    snprintf(msg, sizeof(msg), "「%s」共 %d 条,点 Chat 页「发送 ID 库」就能选它发送。", name, cnt);
    showNotice(mode == 1 ? "已追加保存" : "已保存当前所选", msg, 1);
    appLog("保存当前所选: %s mode=%d count=%d", name, mode, cnt);
    /* beta1:保存真成功后工具条保存钮短暂变「已保存 ✓」(起名弹窗阶段不提前报) */
    if (g_scanFooter) {
        id_t sb = ((id_t(*)(id_t, SEL_T, long))objc_msgSend)(g_scanFooter, S("viewWithTag:"), 273L);
        if (sb) footFlash(sb, "已保存 ✓");
    }
}
static void savedSelFlow(void) {
    dismissKeyboard();
    if (!g_savedPend) g_savedPend = (SavedItem *)calloc(SAVED_ITEM_MAX, sizeof(SavedItem));
    if (!g_savedPend) return;
    g_savedPendN = savedCollectCurrent(g_savedPend);
    if (g_savedPendN <= 0) {
        showNotice("还没勾选", "先勾选要保存的应用,再点「保存当前所选」。", 2); return;
    }
    char title[160];
    snprintf(title, sizeof(title), "保存当前所选 · %d 条\n给这份清单起个名字", g_savedPendN);
    dbPromptShow(title, "", ^(id_t val) {
        const char *raw = val ? utf8(val) : NULL;
        char name[256] = {0};
        if (raw) {
            while (*raw == ' ' || *raw == '\t') raw++;
            size_t rawL = strlen(raw);
            while (rawL && (raw[rawL-1] == ' ' || raw[rawL-1] == '\t' ||
                            raw[rawL-1] == '\n' || raw[rawL-1] == '\r')) rawL--;
            if (rawL >= sizeof(name)) {   /* 超长不截断保存,截断会撞名/身份失效 */
                showNotice("清单名太长", "名字太长了，缩短一点再保存。", 2);
                return;
            }
            memcpy(name, raw, rawL); name[rawL] = 0;
            for (char *q = name; *q; q++)
                if (*q == '\t' || *q == '\n' || *q == '\r' || *q == '/' || *q == '\\') *q = ' ';
        }
        if (!name[0]) return;   /* 取消/空名不保存 */
        static SavedSel arr[SAVED_SEL_MAX];
        int n = savedSelLoad(arr, SAVED_SEL_MAX), dup = -1;
        for (int i = 0; i < n; i++) if (strEqNoCase(arr[i].name, name)) { dup = i; break; }
        if (dup < 0) { savedSelCommit(name, 0); return; }
        char *nameCopy = (char *)malloc(strlen(name) + 1);
        if (!nameCopy) return; memcpy(nameCopy, name, strlen(name) + 1);
        char ttl[380];
        snprintf(ttl, sizeof(ttl), "「%s」已存在 · %d 条", name, arr[dup].count);
        const char *opts[3] = { "覆盖这份清单", "追加到这份清单", "取消" };
        dbMenuShow(ttl, opts, 3, ^(int r) {
            if (r == 0) savedSelCommit(nameCopy, 0);
            else if (r == 1) savedSelCommit(nameCopy, 1);
            free(nameCopy);
        });
    });
}

