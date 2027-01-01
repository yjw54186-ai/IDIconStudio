static void footFlash(id_t b, const char *confirmTitle);   /* 23模块:工具条确认态 */
static void showSpin(int on) {
    if (!g_homeCard) return;
    if (!g_spinBox) {
        g_spinBox = initFrame(C("UIView"), RECT(0, 0, 120, 64));
        applyGlass(g_spinBox, 18.0, ceCard(), 0.10, 0, tinted(ceCard(), 0.10));
        roundView(g_spinBox, 18.0);
        id_t sp = initFrame(C("UIActivityIndicatorView"), RECT(44, 8, 32, 32));
        v1Long(sp, "setActivityIndicatorViewStyle:", 101);   /* large */
        v1(sp, "setColor:", ceAccent());
        ceSpinStart(sp);   /* RM 停转静态 */
        v1(g_spinBox, "addSubview:", sp);
        id_t lb = initFrame(C("UILabel"), RECT(0, 42, 120, 16));
        v1(lb, "setText:", ns("加载中…"));
        v1(lb, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.2));
        v1(lb, "setTextColor:", ceMuted());
        v1Long(lb, "setTextAlignment:", 1);
        v1(g_spinBox, "addSubview:", lb);
        v1(g_homeCard, "addSubview:", g_spinBox);
        v0(g_spinBox, "retain");   /* 跨 remove 复用，防野指针 */
    }
    if (!m0(g_spinBox, "superview")) v1(g_homeCard, "addSubview:", g_spinBox);
    CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(g_homeCard, S("bounds"));
    vR(g_spinBox, "setFrame:", RECT((cf.size.w - 120) / 2.0, cf.size.h / 2.0 - 20, 120, 64));
    vBool(g_spinBox, "setHidden:", on ? 0 : 1);
    if (on) v1(g_homeCard, "bringSubviewToFront:", g_spinBox);
}
static void buildDbChunk(int gen) {
    if (gen != g_chunkGen || g_homeTab != 1 || !g_homeList) { showSpin(0); return; }
    if (g_chunkTotal > g_dbN) g_chunkTotal = g_dbN;   /* 后台重读改小 g_dbN 时钳制 */
    if (g_chunkTotal < 0) g_chunkTotal = 0;
    if (g_chunkK < 0) g_chunkK = 0;
    int end = g_chunkK + 24;   /* 小块续建不堵帧 */
    if (end > g_chunkTotal) end = g_chunkTotal;
    for (; g_chunkK < end; g_chunkK++) {
        int i = (g_chunkK >= 0 && g_chunkK < g_dbCap) ? g_dbOrder[g_chunkK] : -1;
        if (i < 0 || i >= g_dbN || i >= g_dbCap) continue;   /* 越界条目跳过不崩 */
        int grp = keyFirstLetter(g_dbKey[i]);
        if (grp != g_chunkGrp) {
            if (g_chunkCol > 0) { g_chunkY += HOME_GRID_PITCH; g_chunkCol = 0; }   /* 上组尾行占满才起新组 */
            g_chunkGrp = grp;
            char gl[4];
            if (grp == 26) snprintf(gl, sizeof(gl), "#");
            else snprintf(gl, sizeof(gl), "%c", (char)('A' + grp));
            id_t gh = initFrame(C("UILabel"), RECT(14, g_chunkY + 4, g_chunkW - 28, 24));
            v1(gh, "setText:", ns(gl));
            v1(gh, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.32));
            v1(gh, "setTextColor:", ceAccent());
            v1(g_homeList, "addSubview:", gh);
            g_chunkY += 30.0;
        }
        addHomeRow(g_chunkW, homeGridX(g_chunkW, g_chunkCol), g_chunkY, i);
        if (++g_chunkCol >= HOME_GRID_COLS) { g_chunkCol = 0; g_chunkY += HOME_GRID_PITCH; }
    }
    if (g_chunkK < g_chunkTotal) {
        showSpin(1);
        if (g_actionTarget)
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doDbChunk:"), NULL, 0.01);
    } else showSpin(0);
}
static void onDbChunk(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    /* tick 入口 tryLock:后台正改全局数组时跳过本 tick(不推进进度,
       下一 tick 续建);同步首批在 rebuildHomeList 持锁内直调 buildDbChunk,
       故锁只加 tick 包装,不加 buildDbChunk 本体防自死锁 */
    if (!dataTryLock()) {
        if (g_actionTarget) {
            if (K("NSObject"))
                ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                    K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                    g_actionTarget, S("doDbChunk:"), NULL);
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doDbChunk:"), NULL, 0.05);
        }
        return;
    }
    buildDbChunk(g_chunkGen);
    dataUnlock();
}
static int g_homeRebuildBusy, g_homeRebuildPending;
static void rebuildHomeList(void);
static void onHomeRebuildRetry(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_homeRebuildPending) { g_homeRebuildPending = 0; rebuildHomeList(); }
}
static void glassRowsPrune(void) {
    for (int i = g_glassRowN - 1; i >= 0; i--) {
        id_t host = g_glassRows[i];
        if (!host || !m0(host, "superview")) {
            if (host) v0(host, "release");
            g_glassRows[i] = g_glassRows[--g_glassRowN];
        }
    }
}
/* 空状态文案唯一出处:重建与分段同帧同步共用,不各写一份 */
static const char *libEmptyTipText(int tab) {
    return tab == 0 ? "还没有未确认结果，去搜索页点公司系或搜一个。"
                    : "还没有入库的 App，在未确认里勾选后点「添加到 ID 库」。";
}
static void rebuildHomeList(void) {
    crumbLog("rebuildHomeList 入口 homeTab=%d dbN=%d pendN=%d", g_homeTab, g_dbN, g_pendN);
    if (!g_homeList) {   /* list 未建:保留 pending,建好后下次重建不丢刷新 */
        g_homeRebuildPending = 1;
        crumbLog("rebuildHomeList 出口 无list pending保留"); return;
    }
    if (g_homeRebuildBusy) { g_homeRebuildPending = 1; return; }   /* 重入合并，防嵌套重建 */
    if (!dataTryLock()) {   /* P3:后台正改全局数组,延后补跑不读半更新 */
        g_homeRebuildPending = 1;
        if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
            /* 排队前先取消旧 retry,防多次失败堆积一串补跑 */
            if (K("NSObject"))
                ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                    K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                    g_actionTarget, S("doHomeRebuildRetry:"), NULL);
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doHomeRebuildRetry:"), NULL, 0.25);
        }
        return;
    }
    g_homeRebuildBusy = 1;
    /* 取消分段切换的延迟重建：本次重建已包含最新分区，待执行的再跑一遍只会闪屏 */
    if (g_actionTarget && K("NSObject")) {
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doSegRebuild:"), NULL);
        g_segSwitching = 0;   /* 本次重建已含最新分区,取消延迟重建时同步清标志防永久拦截 */
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doDbChunk:"), NULL);
        g_chunkGen++;   /* 旧分块代次作废，迟到回调直接返回 */
    }
    /* 勾选/入库都会重建列表：先记住滚动位置，重建完再放回去，避免视图跳回顶部 */
    CGPoint_t keepOff = (CGPoint_t){0.0, 0.0};
    if (respondsTo(g_homeList, "contentOffset")) {
        keepOff = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(g_homeList, S("contentOffset"));
        if (keepOff.y < 0.0) keepOff.y = 0.0;
    }
    for (int i = 0; i < HOME_ICON_MAX; i++) iconViewSlotSet(&g_homeIconViews[i], NULL);
    g_homeIconN = 0;   /* 行重建才重置图标登记,点选原地刷不重置;登记保活逐个释放 */
    if (g_actionTarget && respondsTo(g_homeList, "setDelegate:") &&
        !m0(g_homeList, "delegate"))
        v1(g_homeList, "setDelegate:", g_actionTarget);   /* 滚动到哪贴哪,快照随用随取 */
    if (g_libSeg) v0(g_libSeg, "retain");   /* 分段常驻复用:清子视图前保活,数字不闪 */
    if (scanAnimBusy()) { loadDbEntriesThrottled(); pendLoadThrottled(); } /* 切换动画期不全量读SQLite/解析未确认 */
    else { loadDbEntries(); pendLoad(); }
    buildDbOrder();
    buildPendOrder();
    clearSubviewsKeep(g_homeList, g_libEmptyTip);   /* 空提示常驻不摘挂,位置纹丝不动 */
    glassRowsPrune();   /* 旧行立即注销释放,不等0.4秒tick(杀后台内存) */

    CGRect_t sb = screenBounds();
    double pageW = g_homeCardW > 0 ? g_homeCardW : (sb.size.w - CE_DOCK_MARGIN * 2.0); /* beta1与dock同宽 */
    int total = g_dbN;
    g_homePage = 0;                      /* 改为滚动展示，不再分页 */

    double y = 14.0;                      /* 顶部留白，分段不被商店卡顶边裁切 */

    /* 分区切换条 2.7：系统原生 UISegmentedControl。
       iOS 26/27 上原生分段自带液态玻璃指示块 + 长按拖动折射跟手（系统行为），
       文字由系统渲染在玻璃之上，选中深色粗字、未选中灰字，一眼可辨。
       旧自定义玻璃指示块盖在文字上层把选中字洗淡、长按折射靠手动模拟，已弃用。
       历史 SIGABRT 避坑（本工程手写 objc_msgSend + 无 ARC）：
       ① initWithItems: 必须传 NSArray<NSString*>，传 C 数组/char* 必崩；
       ② addTarget 的 selector 必须已在 CEActionTarget 注册（doHomeTab: 已注册），
          注册前先 respondsTo 校验；
       ③ alloc/init 后 addSubview 由父视图持有，随后 release 平衡引用计数，
          不留野指针（g_segInd 置空，旧长按滑动回调直接返回）；
       ④ selectedSegmentIndex 只写 0/1 合法下标；⑤ 只在主线程 UI 重建路径创建。 */
    {
        double segX = 0.0, segW = pageW, segH = 44.0;   /* beta1分段与dock同宽触控44 */
        g_segX = segX; g_segW = segW; g_segH = segH; g_segPad = 4.0;
        g_segBW = (segW - 8.0) / 2.0;
        g_segInd = NULL;
        char lp[40], hp[40];
        snprintf(lp, sizeof(lp), "未确认 · %d", g_pendN);
        snprintf(hp, sizeof(hp), "已入库 · %d", total);
        id_t seg = g_libSeg;   /* 常驻复用,只原地换标题数字,不销毁重建 */
        int segReused = seg ? 1 : 0;
        if (!seg) {
            id_t segCls = K("UISegmentedControl");
            id_t items = m0(K("NSMutableArray"), "array");
            if (items) {
                v1(items, "addObject:", ns(lp));
                v1(items, "addObject:", ns(hp));
            }
            if (segCls && items && respondsTo(segCls, "alloc")) {
                seg = m0(segCls, "alloc");
                if (seg && respondsTo(seg, "initWithItems:"))
                    seg = m1(seg, "initWithItems:", items);
                else seg = NULL;
            }
            g_libSeg = seg;
        }
        if (seg) {
            if (segReused) {
                const char *lp2 = lp, *hp2 = hp;
                ceNoAnim(^{
                    if (respondsTo(seg, "setTitle:forSegmentAtIndex:"))
                        ((void(*)(id_t, SEL_T, id_t, long))objc_msgSend)(
                            seg, S("setTitle:forSegmentAtIndex:"), ns(lp2), 0L);
                    if (respondsTo(seg, "setTitle:forSegmentAtIndex:"))
                        ((void(*)(id_t, SEL_T, id_t, long))objc_msgSend)(
                            seg, S("setTitle:forSegmentAtIndex:"), ns(hp2), 1L);
                });
            }
            /* 分段钉固定区(卡内x30对齐原视觉位),不随列表滑动 */
            vR(seg, "setFrame:", g_scanFixedFwd ? RECT(0, 4, segW, segH) : RECT(segX, y, segW, segH));
            v1Long(seg, "setAutoresizingMask:", 2);          /* flexibleWidth */
            vBool(seg, "setClipsToBounds:", 0);              /* 长按玻璃放大不被裁 */
            /* 4.9 按钮风格回 3.7：分段底槽浅蓝灰半透，选中块浅灰 #E9E9EC，tint 主蓝。 */
            /* 未确认/已入库配色:未选透出液态玻璃,选中蓝玻璃+白字 */
            /* 原生分段自带系统液态玻璃指示块+长按拖动折射,不再自垫玻璃层盖住它 */
            if (respondsTo(seg, "setBackgroundColor:"))
                v1(seg, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            if (respondsTo(seg, "setSelectedSegmentTintColor:"))
                v1(seg, "setSelectedSegmentTintColor:", cePrimaryBlue());  /* 全局统一:分段选中深蓝实心同主按钮 */
            if (respondsTo(seg, "setTintColor:"))
                v1(seg, "setTintColor:", cePrimaryBlue());
            /* 文字属性：NSFontAttributeName 的值是 "NSFont"、NSForegroundColorAttributeName
               的值是 "NSColor"（写常量名本身会被系统忽略）。 */
            for (int st = 0; !segReused && st < 2; st++) {
                int sel = (st == 1);
                id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
                if (!attrs) continue;
                id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:", 13.5, sel ? 0.32 : 0.08);
                id_t col = sel ? rgbd(1.0, 1.0, 1.0, 1.0)            /* 选中蓝底白字 */
                               : ceInk();        /* 未选玻璃深字 */
                if (font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
                if (col)  m2(attrs, "setObject:forKey:", col,  ns("NSColor"));
                /* UIControlStateNormal=0, UIControlStateSelected=4 */
                mCN(seg, "setTitleTextAttributes:forState:", attrs, sel ? 4UL : 0UL);
                if (sel) mCN(seg, "setTitleTextAttributes:forState:", attrs, 5UL); /* Selected|Highlighted 防按压闪字 */
            }
            { long want = (g_homeTab == 1) ? 1 : 0;
              long cur = respondsTo(seg, "selectedSegmentIndex")
                       ? mLL(seg, "selectedSegmentIndex") : -1;
              if (cur != want) ceNoAnim(^{ v1Long(seg, "setSelectedSegmentIndex:", want); }); }
            if (!segReused && g_actionTarget && respondsTo(g_actionTarget, "doHomeTab:"))
                /* UIControlEventValueChanged = 1<<12 */
                vTarget(seg, "addTarget:action:forControlEvents:",
                        g_actionTarget, S("doHomeTab:"), 4096UL);
            { id_t segHost387 = g_scanFixedFwd ? g_scanFixedFwd : g_homeList;
              if (segHost387 && m0(seg,"superview")!=segHost387)
                  v1(segHost387,"addSubview:",seg); } /* build387 库分段认新宿主 */
            v0(seg, "release");      /* 父视图持有;平衡alloc/保活retain */
        }
        g_segPrevTab = g_homeTab;
        if (!g_scanFixedFwd) y += segH + 6.0; /* 固定时列表从分段下方开始 */
    }

    /* 一、未确认区（查询完立刻可见，点「追加入库」后转为正式条目） */
    if (g_homeTab == 0) {
        if (g_pendN > 0) {
        char selTip[80];
        snprintf(selTip, sizeof(selTip), "已选 %d 条 · 底部可全选/反选/删除选中", pendSelCount());
        id_t selL = initFrame(C("UILabel"), RECT(14, y, pageW - 28, 18));
        v1Long(selL, "setTag:", HOME_SELTIP_TAG);
        v1(selL, "setText:", ns(selTip));
        v1(selL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.2));
        v1(selL, "setTextColor:", ceAccent());
        v1(g_homeList, "addSubview:", selL);
        y += 24.0;

        /* 失败条目手动追加入口：仅当存在失败清单时显示，直接强制写入数据库 */
        if (g_failN > 0) {
            char ft[60];
            snprintf(ft, sizeof(ft), "追加 %d 条失败条目", g_failN);
            id_t fBtn = btnTeal(ft, RECT(14, y, pageW - 28.0, 34.0), 12.5);
            if (g_actionTarget && respondsTo(g_actionTarget, "doForceCommit"))
                vTarget(fBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doForceCommit"), BTN_EVENT_TOUCH_UP);
            v1(g_homeList, "addSubview:", fBtn);
            y += 40.0;
        }

        int pendShown = 0;
        for (int i = 0; i < g_pendN; i++)
            g_pendDup[i] = dbHasBidRegion(g_pendBid[i], g_pendRegion[i]); /* 哈希O(1),旧版pend*db双循环;同bid异区不算已入库 */
        {
            static const char *kRegCode[7] = { "cn", "us", "hk", "tw", "jp", "sys", "" };
            static const char *kRegName[7] = { "国区", "美区", "港区", "台区", "日区", "系统应用", "其他区服" };
            for (int rg = 0; rg < 7; rg++) {
                int first = 1, gcol = 0;
                for (int k = 0; k < g_pendN; k++) {
                    int i = g_pendOrder[k];
                    int match = (rg < 6) ? (strcmp(g_pendRegion[i], kRegCode[rg]) == 0)
                                         : (g_pendRegion[i][0] == 0);
                    if (!match) continue;
                    if (g_pendFilter[0] &&
                        !strcasestr(pendDisplayName(i), g_pendFilter) &&
                        !strcasestr(g_pendBid[i], g_pendFilter) &&
                        !strstr(kRegName[rg], g_pendFilter) &&
                        !strcasestr(kRegCode[rg], g_pendFilter)) continue;
                    if (first) {
                        first = 0;
                        char ht[64];
                        int regCnt = 0;
                        for (int kk = 0; kk < g_pendN; kk++) {
                            int ii = g_pendOrder[kk];
                            int mm = (rg < 6) ? (strcmp(g_pendRegion[ii], kRegCode[rg]) == 0)
                                              : (g_pendRegion[ii][0] == 0);
                            if (mm && (!g_pendFilter[0] ||
                                strcasestr(pendDisplayName(ii), g_pendFilter) ||
                                strcasestr(g_pendBid[ii], g_pendFilter) ||
                                strstr(kRegName[rg], g_pendFilter) ||
                                strcasestr(kRegCode[rg], g_pendFilter))) regCnt++;
                        }
                        snprintf(ht, sizeof(ht), "%s %s · %d 条", (g_regCollapsed[rg] && !g_pendFilter[0]) ? "▸" : "▾", kRegName[rg], regCnt);
                        id_t gh = initFrame(C("UIButton"), RECT(14, y + 2, pageW - 28, 22));
                        ((void(*)(id_t, SEL_T, id_t, long))objc_msgSend)(gh, S("setTitle:forState:"), ns(ht), 0L);
                        ((void(*)(id_t, SEL_T, id_t, long))objc_msgSend)(gh, S("setTitleColor:forState:"), ceAccent(), 0L);
                        id_t tl = m0(gh, "titleLabel");
                        if (tl) v1(tl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.32));
                        v1Long(gh, "setContentHorizontalAlignment:", 1);
                        v1Long(gh, "setTag:", 500000 + rg);
                        if (g_actionTarget)
                            vTarget(gh, "addTarget:action:forControlEvents:", g_actionTarget, S("doRegToggle:"), BTN_EVENT_TOUCH_UP);
                        v1(g_homeList, "addSubview:", gh);
                        y += 30.0;
                    }
                    if (g_regCollapsed[rg] && !g_pendFilter[0]) continue;
                    pendShown++;
                    addAppRow(pageW, homeGridX(pageW, gcol), y, pendDisplayName(i), g_pendBid[i], g_pendBid[i], 1, 100000L + (long)i, i);
                    if (++gcol >= HOME_GRID_COLS) { gcol = 0; y += HOME_GRID_PITCH; }
                }
                if (gcol > 0) y += HOME_GRID_PITCH;   /* 组尾不满行也占一行高 */
            }
        }
        if (g_pendFilter[0] && pendShown == 0 && g_pendN > 0) {
            id_t nh = initFrame(C("UILabel"), RECT(14, y, pageW - 28, 22));
            v1(nh, "setText:", ns("没有匹配的结果，清空输入框看全部"));
            v1(nh, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.0));
            v1(nh, "setTextColor:", ceMuted());
            v1(g_homeList, "addSubview:", nh);
            y += 24.0;
        }
        y += 6.0;
        }
    }

    /* 二、已入库条目（单独分区，按名称 A-Z 排序，字母分组头） */
    if (g_homeTab == 1) {
        if (total > 0) {
            char selTip[80];
            snprintf(selTip, sizeof(selTip), "已选 %d 条 · 点卡勾选，底部可全选/反选/删除选中", dbSelCount());
            id_t selL = initFrame(C("UILabel"), RECT(14, y, pageW - 28, 18));
            v1Long(selL, "setTag:", HOME_SELTIP_TAG);
        v1Long(selL, "setTag:", HOME_SELTIP_TAG);
            v1(selL, "setText:", ns(selTip));
            v1(selL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.2));
            v1(selL, "setTextColor:", ceAccent());
            v1(g_homeList, "addSubview:", selL);
            y += 24.0;
        }
        for (int g = 0; g < 27; g++) g_grpY[g] = -1;
        double yy = y; int cg = -1, ccol = 0;
        for (int k = 0; k < total; k++) {
            int grp = keyFirstLetter(g_dbKey[g_dbOrder[k]]);
            if (grp != cg) {
                if (ccol > 0) { yy += HOME_GRID_PITCH; ccol = 0; }
                cg = grp; g_grpY[grp] = yy; yy += 30.0;
            }
            if (++ccol >= HOME_GRID_COLS) { ccol = 0; yy += HOME_GRID_PITCH; }
        }
        if (ccol > 0) yy += HOME_GRID_PITCH;
        g_chunkGen++;
        g_chunkK = 0; g_chunkTotal = total; g_chunkGrp = -1; g_chunkCol = 0;
        g_chunkY = y; g_chunkW = pageW;
        if (total > 100) showSpin(1);
        buildDbChunk(g_chunkGen);   /* 首批 60 行立即显示，余下分块续建 */
        y = yy;
    } else { g_chunkGen++; showSpin(0); }

    /* 三、没查到：联网没有结果的名字，直接告诉用户去查是否下架（归未确认分区） */
    if (g_homeTab == 0 && g_missN > 0) {
        id_t mh = initFrame(C("UILabel"), RECT(14, y, 220, 18));
        char mht[48];
        snprintf(mht, sizeof(mht), "未查到 · %d 个名字", g_missN);
        v1(mh, "setText:", ns(mht));
        v1(mh, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.2));
        v1(mh, "setTextColor:", ceRed());
        v1(g_homeList, "addSubview:", mh);
        y += 23.0;

        for (int i = 0; i < g_missN; i++) {
            id_t nl = initFrame(C("UILabel"), RECT(14, y, pageW - 28, 17));
            v1(nl, "setText:", ns(g_missNm[i]));
            v1(nl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.08));
            v1(nl, "setTextColor:", ceInk());
            vBool(nl, "setAdjustsFontSizeToFitWidth:", 1);
            mD(nl, "setMinimumScaleFactor:", 0.85);
            v1(g_homeList, "addSubview:", nl);
            y += 21.0;
        }

        id_t note = initFrame(C("UILabel"), RECT(14, y + 2, pageW - 28, 34));
        v1(note, "setText:", ns("请检查该应用在 App Store 是否下架，下架应用无法查询。"));
        v1(note, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.5, 0.05));
        v1(note, "setTextColor:", ceMuted());
        v1Long(note, "setNumberOfLines:", 2);
        v1(g_homeList, "addSubview:", note);
        y += 36.0;

        id_t tip2 = initFrame(C("UILabel"), RECT(14, y, pageW - 28, 17));
        v1(tip2, "setText:", ns("可以换个写法再查：英文名、开发商名更容易命中"));
        v1(tip2, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.5, 0.05));
        v1(tip2, "setTextColor:", ceAccent());
        v1Long(tip2, "setNumberOfLines:", 1);
        vBool(tip2, "setAdjustsFontSizeToFitWidth:", 1);
        mD(tip2, "setMinimumScaleFactor:", 0.85);
        v1(g_homeList, "addSubview:", tip2);
        y += 26.0;
    }

    /* 四、空态：按分区给对应提示。空状态固定不抽搐:常驻标签只建一次,
       重建只原地换字不销毁重建(销毁重建+入场=闪跳),位置钉死不随内容 y 走,
       无入场动画;空时关滚动与纵向回弹、偏移钉回静止位,拖动/切换都不跳。 */
    int libEmpty = (g_homeTab == 0 && g_pendN == 0 && g_missN == 0) ||
                   (g_homeTab == 1 && total == 0);
    if (libEmpty) {
        double emptyY = g_scanFixedFwd ? 16.0 : 62.0;   /* 固定位:分段固定头下/旧布局分段下 */
        /* 空状态抖固定:单行定高20(原56高多行垂直居中,两文案行数不同基线就跳),
           y+18保持原视觉位;两文案同框同基线,只换字不动位 */
        CGRect_t tipF = RECT(14, emptyY + 18.0, pageW - 28, 20.0);
        if (!g_libEmptyTip) {
            g_libEmptyTip = initFrame(C("UILabel"), tipF);
            v1Long(g_libEmptyTip, "setNumberOfLines:", 1);
            vBool(g_libEmptyTip, "setAdjustsFontSizeToFitWidth:", 1);
            mD(g_libEmptyTip, "setMinimumScaleFactor:", 0.85);
            v1(g_libEmptyTip, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.08));
            v1(g_libEmptyTip, "setTextColor:", ceMuted());
            vBool(g_libEmptyTip, "setUserInteractionEnabled:", 0);
            v0(g_libEmptyTip, "retain");   /* 常驻:有内容摘下也不释放,下次原地复用 */
        }
        { CGRect_t cur = frameOf(g_libEmptyTip);
          if (cur.origin.x != tipF.origin.x || cur.origin.y != tipF.origin.y ||
              cur.size.w != tipF.size.w || cur.size.h != tipF.size.h)
              ceNoAnim(^{ vR(g_libEmptyTip, "setFrame:", tipF); }); }
        /* 摘掉任何残留位移动画(整表滑入/入场),空提示不跟任何动画走 */
        { id_t tl = m0(g_libEmptyTip, "layer");
          if (tl && respondsTo(tl, "removeAllAnimations")) v0(tl, "removeAllAnimations");
          id_t ll = m0(g_homeList, "layer");
          if (ll && respondsTo(ll, "removeAnimationForKey:"))
              v1(ll, "removeAnimationForKey:", ns("page.x")); }
        ceSetLabelText(g_libEmptyTip, libEmptyTipText(g_homeTab));
        if (m0(g_libEmptyTip, "superview") != g_homeList)
            v1(g_homeList, "addSubview:", g_libEmptyTip);
        y = emptyY + 58.0;
    } else if (g_libEmptyTip && m0(g_libEmptyTip, "superview")) {
        v0(g_libEmptyTip, "removeFromSuperview");   /* 有内容摘下,常驻保留不销毁 */
    }
    if (g_homeList) {   /* 空状态固定:空时不滚不回弹,有内容恢复 */
        vBool(g_homeList, "setScrollEnabled:", libEmpty ? 0 : 1);
        if (respondsTo(g_homeList, "setAlwaysBounceVertical:"))
            vBool(g_homeList, "setAlwaysBounceVertical:", libEmpty ? 0 : 1);
        if (libEmpty && respondsTo(g_homeList, "setContentOffset:"))
            ceNoAnim(^{ vPoint(g_homeList, "setContentOffset:", (CGPoint_t){0.0, -6.0}); });
    }

    /* 统计卡已砍：未确认/已入库计数只看分段标签一处，不重复占位 */
    double listTop = g_homeListTop > 0 ? g_homeListTop : 66.0;
    double logH = g_homeLogH > 0 ? g_homeLogH : 26.0;
    double inset = g_homeInset > 0 ? g_homeInset : 10.0;
    double availH = g_homeBodyH - 80.0 - 136.0;   /* 商店头 80 + 我的库工具栏 136 */
    if (availH < 90) availH = 90;

    double listH = availH > 90.0 ? availH : 90.0;

    vSize(g_homeList, "setContentSize:", (CGSize_t){pageW, y + 8.0});
    if (!libEmpty && keepOff.y > 1.0 && respondsTo(g_homeList, "setContentOffset:")) { /* 空状态偏移已钉死,不恢复旧滚动位 */
        CGSize_t cs = g_homeListH > 0 ? (CGSize_t){0.0, g_homeListH} : (CGSize_t){0.0, 0.0};
        double maxY = (y + 8.0) - cs.h;
        if (maxY < 0.0) maxY = 0.0;
        double ty = keepOff.y > maxY ? maxY : keepOff.y;
        vPoint(g_homeList, "setContentOffset:", (CGPoint_t){0.0, ty});
    }

    /* 结果卡固定占满中间区域：卡底距主按钮 10pt，不再留出大片空档 */
    if (g_homeList) vR(g_homeList, "setFrame:", RECT(0, listTop, pageW, listH));
    if (g_homeLogBox) vR(g_homeLogBox, "setFrame:", RECT(inset + 2, listTop + listH + 6.0, pageW - inset * 2 - 4, logH));
    if (g_scanBody) scanLayout();   /* 内嵌商店：列表与商店主体同区，页签决定显隐 */

    /* 右侧 A-Z 快速定位条：只列存在的分组，点字母滚到该组（已入库分区才显示） */
    if (g_indexBar) { clearSubviewsKeep(g_indexBar, glassLayerOf(g_indexBar)); vBool(g_indexBar, "setHidden:", 1); }   /* switchfix 索引玻璃层常驻不闪 */
    if (g_homeTab == 1 && g_homeCard) {
        int present[27], pn = 0;
        for (int g = 0; g < 27; g++) if (g_grpY[g] >= 0) present[pn++] = g;
        if (pn > 1) {
            CGRect_t lf = frameOf(g_homeList);   /* switchfix 索引条以真实列表frame居中不被页脚压 */
            double barW = 22.0;
            double itemH = (double)(int)((lf.size.h - 28.0) / pn);
            if (itemH > 16.0) itemH = 16.0; if (itemH < 6.0) itemH = 6.0;   /* switchfix 索引小屏压缩不溢出列表 */
            double barH = itemH * pn + 12.0;
            double barY = lf.origin.y + (lf.size.h - barH) / 2.0;
            id_t bar = g_indexBar ? g_indexBar
                                  : initFrame(C("UIView"), RECT(pageW - barW - 2.0, barY, barW, barH));
            vR(bar, "setFrame:", RECT(pageW - barW - 2.0, barY, barW, barH));
            applyGlassUnified(bar, barW / 2.0);   /* switchfix 索引胶囊同统一玻璃配方 */
            vBool(bar, "setHidden:", 0);
            for (int k = 0; k < pn; k++) {
                char gl[4];
                if (present[k] == 26) snprintf(gl, sizeof(gl), "#");
                else snprintf(gl, sizeof(gl), "%c", (char)('A' + present[k]));
                id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
                vR(b, "setFrame:", RECT(0, 6.0 + itemH * k, barW, itemH));
                mCN(b, "setTitle:forState:", ns(gl), 0UL);
                mCN(b, "setTitleColor:forState:", ceMuted(), 0UL);   /* switchfix 索引常态动态灰不吃系统蓝 */
                /* switchfix 索引按压只靠tint跟主题色,扫换可更新 */
                v1(b, "setTintColor:", ceAccent());
                { char a11y[32]; snprintf(a11y, sizeof(a11y), "跳到 %s 组", gl); v1(b, "setAccessibilityLabel:", ns(a11y)); }
                id_t tl = m0(b, "titleLabel");
                if (tl) v1(tl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", itemH < 13.0 ? 9.5 : 10.5, 0.25));
                v1Long(b, "setTag:", 400000L + present[k]);
                if (g_actionTarget && respondsTo(g_actionTarget, "doIndexTap:"))
                    vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doIndexTap:"), BTN_EVENT_TOUCH_UP);
                v1(bar, "addSubview:", b);
            }
            if (!m0(bar, "superview")) v1(g_homeCard, "addSubview:", bar);
            v1(g_homeCard, "bringSubviewToFront:", bar);   /* switchfix 索引条提层不被页脚压 */
            if (!g_indexBar) v0(bar, "retain");   /* 跨 remove 复用防野指针 */
            g_indexBar = bar;
        }
    }

    g_homeAnim = 1;   /* 恢复全部过渡:每次重建卡片都入场,不只首次 */
    if (g_homeSum) {
        char t[80];
        if (total > 0 && g_pendN > 0) snprintf(t, sizeof(t), "共 %d 条应用 · %d 条未确认", total, g_pendN);
        else if (total > 0) snprintf(t, sizeof(t), "共 %d 条应用", total);
        else if (g_pendN > 0) snprintf(t, sizeof(t), "%d 条未确认", g_pendN);
        else snprintf(t, sizeof(t), "数据库为空");
        ceSetLabelText(g_homeSum, t);
    }
    kickIconFetch();                             /* 缺图的自动补，补完会自己刷回来 */
    if (g_homeSumSub) {
        char st2[80];
        if (g_homeTab == 1) snprintf(st2, sizeof(st2), "共 %d 条 · 上下滑动", total);
        else if (g_pendN > 3) snprintf(st2, sizeof(st2), "共 %d 条 · 上下滑动", g_pendN);
        else snprintf(st2, sizeof(st2), "点卡勾选 · 可多选");
        ceSetLabelText(g_homeSumSub, st2);
    }
    newRefreshStats();
    g_dbQuickSkipLoad = 1;   /* 本次已 loadDbEntries,不重复读文件 */
    dbQuickRefresh();     /* 发送 ID 库数字与库同步,清空/删除后不残留 */
    scanRenderFooter();   /* 我的库工具栏随分段切换（未确认多一个添加到 ID 库） */
    g_homeRebuildBusy = 0;
    dataUnlock();
    if (g_homeRebuildPending) { g_homeRebuildPending = 0; rebuildHomeList(); }
}

/* 点未确认行：切换勾选状态（可多选），不立刻入库 */
static void onPendTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1L;
    int pi = (idx >= 100000L && idx < 200000L) ? (int)(idx - 100000L) : -1;
    if (pi < 0 || pi >= g_pendN) return;
    g_pendSel[pi] = g_pendSel[pi] ? 0 : 1;
    pickFxSel(m0(sender, "superview"), g_pendSel[pi]);   /* 选中特效照面板 */
    traceNum("STEP pend.tap=", pi);
    homePaintRow(m0(sender, "superview"), g_pendSel[pi], 1, g_pendDup[pi]);
    homeSelTipRefresh();
    if (g_statusLabel) {
        char t[140];
        snprintf(t, sizeof(t), "已勾选 %d / %d 条 · 点「添加到 ID 库」写入", pendSelCount(), g_pendN);
        ceSetLabelText(g_statusLabel, t);
    }
}

/* 长按滑动选择：state 1=开始 2=移动 3=结束 4/5=取消/失败
   2.5: 拖动只改 center 不改 frame——带 transform 时 frame 未定义, 旧版 setFrame
   后再 setTransform 导致指示块漂到中间盖住两边文字。放大 1.15 浮起折射下层。 */
static void onSegRebuild(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_scanAnimUntil = CACurrentMediaTime() + 0.45;   /* 我的库切换动画窗降预算 */
    rebuildHomeList();
    animePageTransition(g_homeList, g_homeTab ? 1 : 0);   /* 制作页anime分页:expo滑入+stagger错峰,不整表闪 */
    g_segSwitching = 0;
}
/* 已入库搜索定位：按输入首字母（中文转拼音）滚到最近的排序分类 */
static void locateNearestGroup(const char *typed) {
    if (!typed || !typed[0] || !g_homeList || g_homeTab != 1) return;
    char key[80]; makePinyinKey(typed, key, sizeof(key));
    int want = keyFirstLetter(key);
    int best = -1;
    for (int g = want; g < 27; g++) if (g_grpY[g] >= 0) { best = g; break; }
    if (best < 0) for (int g = want - 1; g >= 0; g--) if (g_grpY[g] >= 0) { best = g; break; }
    if (best < 0) return;
    double ty = g_grpY[best] - 62.0;
    if (ty < 0) ty = 0;
    ((void(*)(id_t, SEL_T, CGPoint_t, int))objc_msgSend)(
        g_homeList, S("setContentOffset:animated:"), (CGPoint_t){-8.0, ty}, 1);
}
static void onRegToggle(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long tag = sender ? ((long(*)(id_t, SEL_T))objc_msgSend)(sender, S("tag")) : 0;
    int rg = (int)(tag - 500000);
    if (g_pendFilter[0]) return;
    if (rg >= 0 && rg < 7) { g_regCollapsed[rg] = !g_regCollapsed[rg]; rebuildHomeList(); }
}
static void onInputChanged(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_inputField) return;
    if (g_homeTab == 1) { locateNearestGroup(utf8(m0(g_inputField, "text"))); return; }
    {
        const char *tx = utf8(m0(g_inputField, "text"));
        while (*tx == ' ' || *tx == '\t') tx++;
        snprintf(g_pendFilter, sizeof(g_pendFilter), "%s", tx);
        size_t fl = strlen(g_pendFilter);
        while (fl > 0 && (g_pendFilter[fl-1] == ' ' || g_pendFilter[fl-1] == '\t')) g_pendFilter[--fl] = 0;
    }
    rebuildHomeList();
}

/* A-Z 索引条：点字母滚到对应分组 */
static void onIndexTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !g_homeList) return;
    long grp = mLL(sender, "tag") - 400000L;
    if (grp < 0 || grp > 26 || g_grpY[grp] < 0) return;
    double ty = g_grpY[grp] - 62.0;   /* 分段条下方露出组头 */
    if (ty < 0) ty = 0;
    ((void(*)(id_t, SEL_T, CGPoint_t, int))objc_msgSend)(
        g_homeList, S("setContentOffset:animated:"), (CGPoint_t){-8.0, ty}, 1);
}

static void onLibRebuild(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_scanTab == 3) rebuildHomeList();
}
/* 切换主页分区：未确认 / 已入库（2.7 原生 UISegmentedControl 回调） */
static void onHomeTab(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long seg = -1;
    if (sender && respondsTo(sender, "selectedSegmentIndex")) {
        seg = mLL(sender, "selectedSegmentIndex");
    }
    if (seg < 0) {
        long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1L;
        seg = (idx == 310001L) ? 1 : 0;
    }
    int nt = (seg == 1) ? 1 : 0;
    if (nt == g_homeTab) {
        /* 拖回原分区：取消待执行的重建，同分区不重建防整表闪一下 */
        if (g_actionTarget && K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doSegRebuild:"), NULL);
        g_segSwitching = 0;
        return;
    }
    g_homeTab = nt;
    g_segPrevTab = nt;
    /* 空对空切换:空提示文字同帧跟随分段,不等0.35防抖重建后才跳变(抖感来源) */
    if (g_libEmptyTip && g_homeList && m0(g_libEmptyTip, "superview") == g_homeList &&
        g_pendN == 0 && g_missN == 0 && g_dbN == 0)
        ceSetLabelText(g_libEmptyTip, libEmptyTipText(nt));
    g_segSwitching = 1;   /* 重建完成前拦截批量/入库，防按新分段操作旧画面 */
    /* 原生长按拖动中 valueChanged 会连续触发：立即 rebuildHomeList 会摘掉控件、
       打断系统液态玻璃拖动折射。防抖 0.35s，拖动停稳/松手后再重建列表；
       期间再次触发先取消上一个待执行请求，只留最后一次。 */
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
        if (K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doSegRebuild:"), NULL);
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doSegRebuild:"), NULL, 0.18);   /* 防抖缩短:拖动停稳即建,不等0.35显卡 */
    } else { rebuildHomeList(); animePageTransition(g_homeList, nt ? 1 : 0); g_segSwitching = 0; }
}

/* 全选：勾选当前全部未确认条目 */
static void onPendSelectAll(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    for (int i = 0; i < g_pendN; i++) g_pendSel[i] = 1;
    tapFeedback(m0(sender, "superview"));
    homePaintAll();   /* 原地刷,不重建不闪图标 */
    if (g_statusLabel) {
        char t[140];
        snprintf(t, sizeof(t), "已全选 %d 条 · 点「添加到 ID 库」写入", g_pendN);
        ceSetLabelText(g_statusLabel, t);
    }
}

/* 反选：已勾选的取消、未勾选的勾上 */
static void onPendInvert(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    for (int i = 0; i < g_pendN; i++) g_pendSel[i] = g_pendSel[i] ? 0 : 1;
    tapFeedback(m0(sender, "superview"));
    homePaintAll();
    if (g_statusLabel) {
        char t[140];
        snprintf(t, sizeof(t), "已反选 · 现在勾选 %d / %d 条", pendSelCount(), g_pendN);
        ceSetLabelText(g_statusLabel, t);
    }
}


/* ---------- 制作页批量操作：全选 / 反选 / 删除选中（作用于当前分段） ---------- */
id_t g_batchMask;
static int g_batchDelTab = -1;   /* 待确认删除的分段：0未确认 1已入库 */
static void onDbTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (idx < 0 || idx >= g_dbN || !g_dbBid[idx][0]) return;
    if (dbSelContains(g_dbBid[idx], g_dbRegion[idx])) dbSelRemove(g_dbBid[idx], g_dbRegion[idx]);
    else dbSelAdd(g_dbBid[idx], g_dbRegion[idx]);
    tapFeedback(m0(sender, "superview"));
    homePaintRow(m0(sender, "superview"), dbSelContains(g_dbBid[idx], g_dbRegion[idx]), 0, 0);
    homeSelTipRefresh();
    if (g_statusLabel) {
        char t[120];
        snprintf(t, sizeof(t), "已勾选 %d / %d 条", dbSelCount(), g_dbN);
        ceSetLabelText(g_statusLabel, t);
    }
}
static void batchCloseConfirm(void) {
    if (g_batchMask) { fadeMaskOut(g_batchMask); g_batchMask = NULL; }
    g_batchDelTab = -1;
}
static void batchShowDeleteConfirm(int tab, int n) {
    batchCloseConfirm();
    g_batchDelTab = tab;
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_batchMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);
    double cw2 = W - 76.0, cardH = 240.0;
    id_t card = initFrame(C("UIView"), RECT((W - cw2) / 2.0, (H - cardH) / 2.0 - 20.0, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);
    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("删除选中的条目？"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", ceInk());
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);
    char sub[320];
    if (tab == 1)
        snprintf(sub, sizeof(sub), "将从 ID 库删除选中的 %d 条，其图标绑定一并解除。\n没勾选的不会动，删除后可重新查询入库。", n);
    else
        snprintf(sub, sizeof(sub), "将删掉未确认里选中的 %d 条候选。\n没勾选的保留，已入库的条目不受影响。", n);
    id_t sl = initFrame(C("UILabel"), RECT(20, 66, cw2 - 40, 60));
    v1(sl, "setText:", ns(sub));
    v1(sl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(sl, "setTextColor:", ceMuted());
    v1Long(sl, "setNumberOfLines:", 3);
    v1Long(sl, "setTextAlignment:", 1);
    v1(card, "addSubview:", sl);
    double btnW = (cw2 - 40.0) / 2.0;   /* build335 同心 inset14 */
    id_t delBtn = btnDanger("删除选中", RECT(14, 186, btnW, 44), 15.0);
    id_t cancelBtn = btnSecondary("取消", RECT(26 + btnW, 186, btnW, 44), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doBatchDelConfirm"))
        vTarget(delBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doBatchDelConfirm"), BTN_EVENT_TOUCH_UP);
    if (g_actionTarget && respondsTo(g_actionTarget, "doBatchDelCancel"))
        vTarget(cancelBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doBatchDelCancel"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", delBtn);
    v1(card, "addSubview:", cancelBtn);
    presentModal(mask, card, NULL);
}
static void onBatchDelCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    batchCloseConfirm();
}
static void onBatchDelConfirm(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    int tab = g_batchDelTab;
    batchCloseConfirm();
    int removed = 0, delFail = 0;
    if (tab == 1) {
        /* 先抄选中 BID 再逐条删（删一条库就变，不能边遍历边按下标删） */
        char (*bids)[160] = (char (*)[160])malloc((size_t)(g_dbN > 0 ? g_dbN : 1) * sizeof(*bids));
        char (*regs)[8] = (char (*)[8])malloc((size_t)(g_dbN > 0 ? g_dbN : 1) * sizeof(*regs));
        if (!bids || !regs) { free(bids); free(regs); return; }
        int bn = 0;
        loadDbEntries();
        for (int i = 0; i < g_dbN && bn < g_dbN; i++)
            if (dbSelContains(g_dbBid[i], g_dbRegion[i])) {
                snprintf(bids[bn], sizeof(bids[0]), "%s", g_dbBid[i]);
                snprintf(regs[bn], 8, "%s", g_dbRegion[i]); bn++;
            }
        for (int i = 0; i < bn; i++) {
            int rc = removeDbEntryByBid(bids[i], regs[i]);
            if (rc > 0) removed++;
            else if (rc < 0) { delFail++; continue; }   /* 删失败:绑定/勾选保留 */
            loadDbEntries();   /* 同 bid 还有异区条目时绑定保留 */
            if (!dbHasBid(bids[i]) && !mapRemoveBid(bids[i])) delFail++;
            dbSelRemove(bids[i], regs[i]);
        }
        free(bids); free(regs);
        loadDbEntries();
    } else if (tab == 0) {
        /* 未确认：用未勾选行重建批次，勾选清零，计数同步 */
        char *nb = (char *)malloc(g_batchCap + 1024); if (!nb) return;
        size_t len = 0; int keep = 0;
        for (int i = 0; i < g_pendN; i++) {
            if (g_pendSel[i]) { removed++; continue; }
            size_t rl = strlen(g_pendRow[i]);
            if (len + rl + 2 >= g_batchCap + 1024) break;
            memcpy(nb + len, g_pendRow[i], rl); len += rl;
            if (rl == 0 || nb[len - 1] != '\n') nb[len++] = '\n';
            keep++;
        }
        nb[len] = 0;
        if (batchEnsure(len + 1)) memcpy(g_batch, nb, len + 1);
        free(nb);
        g_pendingCount = keep;
        g_pendingLen = len;
        pendPersist();   /* 删除选中后剩余未确认同步落盘 */
        pendSelReset();
    } else return;
    rebuildHomeList();
    if (g_statusLabel) {
        char t[160];
        if (delFail > 0)
            snprintf(t, sizeof(t), "已删除选中 %d 条，%d 条删除失败已保留", removed, delFail);
        else
            snprintf(t, sizeof(t), "已删除选中 %d 条", removed);
        v1(g_statusLabel, "setText:", ns(t));
    }
    if (delFail > 0) {
        char lm[200];
        snprintf(lm, sizeof(lm),
                 "已删除选中的已入库条目 %d 条；%d 条删除失败（数据库未改动），已保留可重试。\n",
                 removed, delFail);
        logSet(lm);
    } else
        logSet(tab == 1 ? "已删除选中的已入库条目，绑定一并解除。\n"
                        : "已删除选中的未确认候选，其余保留。\n");
}
/* tag: 0全选 1反选 2删除选中 */
static void onBatch(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (g_segSwitching) return;
    if (g_queryState == 1) { showNotice("正在查询中", "这一批查完再批量操作。", 3); return; }
    dismissKeyboard();
    long t = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    tapFeedback(m0(sender, "superview"));
    if (g_homeTab == 0) {
        if (g_pendN == 0) { showNotice("还没有未确认条目", "先查询 App，结果出来后勾选再批量操作。", 2); return; }
        if (t == 0) { onPendSelectAll(self, cmd, sender); footFlash(sender, "全选 ✓"); return; }
        if (t == 1) { onPendInvert(self, cmd, sender); footFlash(sender, "反选 ✓"); return; }
        if (t == 2) {
            int n = pendSelCount();
            if (n == 0) { showNotice("还没勾选", "点卡勾选要删的候选，或先点「全选」。", 2); return; }
            batchShowDeleteConfirm(0, n);
            return;
        }
    } else {
        if (g_dbN == 0) loadDbEntries();   /* 点选热路径不全文件重读 */
        if (g_dbN == 0) { showNotice("ID 库还是空的", "在未确认里勾选并点「添加到 ID 库」后，这里才能批量操作。", 2); return; }
        if (t == 0) {
            for (int i = 0; i < g_dbN; i++) dbSelAdd(g_dbBid[i], g_dbRegion[i]);
        } else if (t == 1) {
            char (*bids)[160] = (char (*)[160])malloc((size_t)(g_dbN > 0 ? g_dbN : 1) * sizeof(*bids));
            char (*regs)[8] = (char (*)[8])malloc((size_t)(g_dbN > 0 ? g_dbN : 1) * sizeof(*regs));
            if (!bids || !regs) { free(bids); free(regs); return; }
            int bn = 0;
            for (int i = 0; i < g_dbN && bn < g_dbN; i++)
                if (!dbSelContains(g_dbBid[i], g_dbRegion[i])) {
                    snprintf(bids[bn], sizeof(bids[0]), "%s", g_dbBid[i]);
                    snprintf(regs[bn], 8, "%s", g_dbRegion[i]); bn++;
                }
            g_dbSelN = 0;
            for (int i = 0; i < bn; i++) dbSelAdd(bids[i], regs[i]);
            free(bids); free(regs);
        } else if (t == 2) {
            int n = dbSelCount();
            if (n == 0) { showNotice("还没勾选", "点卡勾选要删的条目，或先点「全选」。", 2); return; }
            batchShowDeleteConfirm(1, n);
            return;
        } else return;
        homePaintAll();
        footFlash(sender, t == 0 ? "全选 ✓" : "反选 ✓");
        if (g_statusLabel) {
            char tx[120];
            snprintf(tx, sizeof(tx), "%s · 已勾选 %d / %d 条",
                     t == 0 ? "已全选" : "已反选", dbSelCount(), g_dbN);
            ceSetLabelText(g_statusLabel, tx);
        }
    }
}

static void onHomeCopy(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    const char *copyBid = NULL;
    if (idx >= 200000L) {                        /* 未确认行右侧胶囊：复制 ID */
        int pi = (int)(idx - 200000L);
        if (pi >= 0 && pi < g_pendN) copyBid = g_pendBid[pi];
    } else if (idx >= 100000L) {                 /* 兼容：整行旧 tag */
        int pi = (int)(idx - 100000L);
        if (pi >= 0 && pi < g_pendN) copyBid = g_pendBid[pi];
    } else if (idx >= 0 && idx < g_dbN) {
        copyBid = g_dbBid[idx];
    }
    if (!copyBid || !copyBid[0]) return;
    tapFeedback(m0(sender, "superview"));
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    if (pb && respondsTo(pb, "setString:")) v1(pb, "setString:", ns(copyBid));
    if (g_statusLabel) {
        char t[220];
        snprintf(t, sizeof(t), "已复制 Bundle ID：%s", copyBid);
        v1(g_statusLabel, "setText:", ns(t));
    }
}

static void onHomeDelete(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    int di = (int)(idx - 300000L);
    if (di < 0 || di >= g_dbN) return;
    snprintf(g_pendDelBid, sizeof(g_pendDelBid), "%s", g_dbBid[di]);
    snprintf(g_pendDelRegion, sizeof(g_pendDelRegion), "%s", g_dbRegion[di]);
    showDelConfirm();
}
/* 网格卡菜单:右上「…」与长按同入口,复制/删除收进菜单不压文字;
   动作复用 onHomeCopy/onHomeDelete 原逻辑(tag 口径不变),功能不变。 */
static void showHomeCardMenu(int pending, int idx) {
    const char *name = pending
        ? ((idx >= 0 && idx < g_pendN) ? pendDisplayName(idx) : "未确认条目")
        : ((idx >= 0 && idx < g_dbN) ? g_dbName[idx] : "已入库条目");
    const char *bid = pending
        ? ((idx >= 0 && idx < g_pendN) ? g_pendBid[idx] : "")
        : ((idx >= 0 && idx < g_dbN) ? g_dbBid[idx] : "");
    if (!bid[0]) return;
    char ttl[300]; snprintf(ttl, sizeof(ttl), "%s\n%s", name, bid);
    char *ttlCopy = (char *)malloc(strlen(ttl) + 1);
    if (!ttlCopy) return; memcpy(ttlCopy, ttl, strlen(ttl) + 1);
    /* 回调捕获条目身份(bid+区服)不捕获裸下标:菜单打开期间列表
       变化(刷新/删除/筛选)后按下标记忆会作用到别的条目。执行时
       按身份找回当前下标,找不到取消不执行。 */
    char *bidCopy = (char *)malloc(strlen(bid) + 1);
    const char *region = pending ? g_pendRegion[idx] : g_dbRegion[idx];
    char *regionCopy = (char *)malloc(strlen(region) + 1);
    if (!bidCopy || !regionCopy) { free(ttlCopy); free(bidCopy); free(regionCopy); return; }
    memcpy(bidCopy, bid, strlen(bid) + 1);
    memcpy(regionCopy, region, strlen(region) + 1);
    const char *items[2] = { "复制 Bundle ID", "删除" };
    dbMenuShow(ttlCopy, items, pending ? 1 : 2, ^(int r) {
        free(ttlCopy);
        if (r < 0) { free(bidCopy); free(regionCopy); return; }
        int cur = -1;
        if (pending) {
            for (int i = 0; i < g_pendN; i++)
                if (strEqNoCase(g_pendBid[i], bidCopy) &&
                    dbRegionEq(g_pendRegion[i], regionCopy)) { cur = i; break; }
        } else {
            for (int i = 0; i < g_dbN; i++)
                if (strEqNoCase(g_dbBid[i], bidCopy) &&
                    dbRegionEq(g_dbRegion[i], regionCopy)) { cur = i; break; }
        }
        free(bidCopy); free(regionCopy);
        if (cur < 0) {   /* 条目已不在列表:取消,不作用到别的条目 */
            showNotice("条目已变化", "列表已更新，这条已不在当前列表，未执行。", 0);
            return;
        }
        id_t fake = mLong(K("UIButton"), "buttonWithType:", 1);
        if (r == 0) {
            v1Long(fake, "setTag:", pending ? 200000L + (long)cur : (long)cur);
            onHomeCopy(NULL, NULL, fake);
        } else if (!pending) {
            v1Long(fake, "setTag:", 300000L + (long)cur);
            onHomeDelete(NULL, NULL, fake);   /* 走原删除确认弹窗 */
        }
    });
}
static void onHomeCardLong(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    if (state != 1) return;   /* Began 只弹一次 */
    id_t v = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    long idx = (v && respondsTo(v, "tag")) ? (long)m0(v, "tag") : -1;
    if (idx >= 100000L) showHomeCardMenu(1, (int)(idx - 100000L));
    else if (idx >= 0) showHomeCardMenu(0, (int)idx);
}
static void onDelConfirm(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeDelConfirm();
    int delFail = 0;
    if (g_pendDelBid[0]) {
        int rc = removeDbEntryByBid(g_pendDelBid, g_pendDelRegion);
        loadDbEntries();
        if (rc < 0) delFail = 1;                 /* 删失败:绑定保留,不报已删除 */
        else if (!dbHasBid(g_pendDelBid) && !mapRemoveBid(g_pendDelBid)) delFail = 1;
    }
    g_pendDelBid[0] = 0;
    rebuildHomeList();
    if (delFail) {
        logSet("删除失败：数据库未改动，该条目已保留，可重试。\n");
        if (g_statusLabel) ceSetLabelText(g_statusLabel, "删除失败 · 条目已保留");
    }
}
static void onDelCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeDelConfirm();
    g_pendDelBid[0] = 0;
}

static void onHomeReload(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    homeFillIcons();   /* 图标补完只原地回填,绝不整表重建闪屏 */
}

/* 重建列表 */
static void packSubText(int i, char *sub, int cap) {
    int cur = (i == g_curPack && !g_scopeAll) ? 1 : 0;
    if (g_packDisabled[i])
        snprintf(sub, cap, "已停用 · 点「恢复」重新加载");
    else if (g_packIconN[i] > 0)
        snprintf(sub, cap, "%d 张图标%s%s", g_packIconN[i],
                 g_packUseRaw[i] ? " · 已入库" : "", cur ? " · 当前使用" : "");
    else
        snprintf(sub, cap, "根目录散图%s", cur ? " · 当前使用" : "");
}
/* 包管理行副标题:不带「当前使用」(管理行不登记 gPackSubLabel,
   原地切包只更新话题卡,带当前态会在管理行留 stale 文案) */
static void packManageSubText(int i, char *sub, int cap) {
    if (g_packDisabled[i])
        snprintf(sub, cap, "已停用 · 点「恢复」重新加载");
    else if (g_packIconN[i] > 0)
        snprintf(sub, cap, "%d 张图标%s", g_packIconN[i],
                 g_packUseRaw[i] ? " · 已入库" : " · 未写入ID");
    else
        snprintf(sub, cap, "根目录散图");
}
/* 切包原地更新：只改副标题/选中描边/顶部摘要，不重建整页（闪屏根因就是整页重建+popIn） */
static void updatePackSelectionInPlace(void) {
    for (int i = 0; i < g_packN && i < 32; i++) {
        if (gPackSubLabel[i]) {
            char sub[200]; packSubText(i, sub, sizeof(sub));
            v1(gPackSubLabel[i], "setText:", ns(sub));
            int cur = (i == g_curPack && !g_scopeAll) ? 1 : 0;
            v1(gPackSubLabel[i], "setTextColor:",
               g_packDisabled[i] ? ceMuted() : ((cur || g_packUseRaw[i]) ? ceAccent() /* beta1当前使用收口主题色 */ : ceMuted()));
        }
        if (gPackCard[i]) {
            id_t l = m0(gPackCard[i], "layer");
            if (l) {
                int cur = (i == g_curPack && !g_scopeAll) ? 1 : 0;
                /* 2.7 话题卡:当前包主题色1.6描边(酷安绿随主题),非当前发丝灰边 */
                mD(l, "setBorderWidth:", cur ? 1.6 : 0.5);
                v1(l, "setBorderColor:", m0(cur ? ceAccent() : tinted(ceMuted(), 0.16), "CGColor"));
                addShadow(gPackCard[i], cur ? 0.12 : 0.04, 8, 2);
            }
            id_t curBadge = mLong(gPackCard[i], "viewWithTag:", 987210L);
            if (curBadge) {
                int cur = (i == g_curPack && !g_scopeAll) ? 1 : 0;
                vBool(curBadge, "setHidden:", cur ? 0 : 1);
            }
        }
    }
    if (g_iconSummary && g_packView == 1) {
        char t[300]; int totalIcons = 0;
        for (int i = 0; i < g_packN; i++) totalIcons += g_packIconN[i]; /* pack.ui 共张数恒为全部包合计,不随范围变 */
        snprintf(t, sizeof(t),
                 "%d 个包 · 共 %d 张 · 当前 %s\n点包卡切换当前包" /* pack.ui 摘要口径统一 */,
                 g_packN, totalIcons,
                 g_scopeAll ? "全部包" : (g_curPack >= 0 && g_curPack < g_packN ? g_packName[g_curPack] : "（未选）"));
        v1(g_iconSummary, "setText:", ns(t));
    }
}
/* 包封面异步回填:旧版 addPackRow 主线程 rowThumb 同步解码整页封面
   (每包最多 4 张),进包列表卡帧。现主线程只贴缓存,未命中占位+
   后台 worker 暖缓存,解好经 doDecodeTick 回主线程贴图;登记表
   retain iv,行已移除(superview 空)即注销释放,不贴到别的行。 */
static void decodeTimerEnsure(void);
#define COVER_FILL_MAX 288   /* 2.7 话题卡2x2+管理行单图,32包*(4+1)=160,留余量 */
typedef struct { id_t iv; char path[MAX_PATH]; double size; int tries; } CoverFill;
static CoverFill gCoverFill[COVER_FILL_MAX];
static int gCoverFillN;
static char gCoverWarmPath[COVER_FILL_MAX][MAX_PATH];
static double gCoverWarmSize[COVER_FILL_MAX];
static int gCoverWarmN;
static volatile int gCoverWarmRunning;
static void coverWarmKick(void);
static void *coverWarmWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        /* 取一批快照后清队列,主线程新登记进下一批(dqLock 护队列) */
        static char batchPath[COVER_FILL_MAX][MAX_PATH];
        static double batchSize[COVER_FILL_MAX];
        dqLock();
        int bn = gCoverWarmN;
        if (bn > COVER_FILL_MAX) bn = COVER_FILL_MAX;
        for (int i = 0; i < bn; i++) {
            snprintf(batchPath[i], MAX_PATH, "%s", gCoverWarmPath[i]);
            batchSize[i] = gCoverWarmSize[i];
        }
        gCoverWarmN = 0;
        dqUnlock();
        if (bn == 0) break;
        for (int i = 0; i < bn; i++) {
            id_t w = rowThumb(batchPath[i], batchSize[i]);   /* 后台解码入缓存 */
            if (w) v0(w, "release");
        }
        if (g_actionTarget &&
            respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
            mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:",
                  S("doDecodeTick:"), NULL, 0);
        if (gCoverWarmN == 0) break;
    }
    if (pool) v0(pool, "drain");
    gCoverWarmRunning = 0;
    if (gCoverWarmN > 0) coverWarmKick();   /* 收尾竞态:新登记不丢 */
    return NULL;
}
static void coverWarmKick(void) {
    if (gCoverWarmN <= 0) return;
    if (!__sync_bool_compare_and_swap(&gCoverWarmRunning, 0, 1)) return;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, coverWarmWorker, NULL) == 0) pthread_detach(th);
    else gCoverWarmRunning = 0;
}
/* 封面 iv 是否还在图标页滚动树上:话题卡多嵌一层横滑 scroll,
   只看直接 superview 判不出整卡已被 rebuild 摘掉,stale 登记会
   累积占满登记表;沿链认 g_iconScroll 为活。 */
static int coverIvAlive(id_t iv) {
    if (!iv) return 0;
    if (!g_iconScroll) return m0(iv, "superview") ? 1 : 0;
    id_t cur = iv;
    for (int d = 0; d < 8 && cur; d++) {
        if (cur == g_iconScroll) return 1;
        cur = m0(cur, "superview");
    }
    return 0;
}
static void coverFillRegister(id_t iv, const char *path, double size) {
    if (!iv || !path || !path[0]) return;
    decodeEnsureWorkers();   /* 建 dqLock 条件对象+cgResolve,worker 解码要用 */
    if (gCoverFillN >= COVER_FILL_MAX) {
        /* 满:先清已离树登记,仍满放弃登记(占位保留,不卡主线程) */
        for (int i = gCoverFillN - 1; i >= 0; i--)
            if (!coverIvAlive(gCoverFill[i].iv)) {
                if (gCoverFill[i].iv) v0(gCoverFill[i].iv, "release");
                gCoverFill[i] = gCoverFill[--gCoverFillN];
            }
        if (gCoverFillN >= COVER_FILL_MAX) return;
    }
    CoverFill *e = &gCoverFill[gCoverFillN++];
    e->iv = iv; v0(iv, "retain");
    snprintf(e->path, sizeof(e->path), "%s", path);
    e->size = size; e->tries = 0;
    dqLock();
    int queued = 0;
    for (int i = 0; i < gCoverWarmN; i++)
        if (strcmp(gCoverWarmPath[i], path) == 0 && gCoverWarmSize[i] == size) queued = 1;
    if (!queued && gCoverWarmN < COVER_FILL_MAX) {
        snprintf(gCoverWarmPath[gCoverWarmN], MAX_PATH, "%s", path);
        gCoverWarmSize[gCoverWarmN] = size;
        gCoverWarmN++;
    }
    dqUnlock();
    coverWarmKick();
    decodeTimerEnsure();   /* 看门狗回填兜底,worker 完成也会直达 tick */
}
/* 主线程回填(挂 decodeTimerTick):只查缓存贴图,失败占位不卡 */
static void coverFillTick(void) {
    if (gCoverFillN == 0) return;
    int workerIdle = !gCoverWarmRunning && gCoverWarmN == 0;
    for (int i = gCoverFillN - 1; i >= 0; i--) {
        CoverFill *e = &gCoverFill[i];
        int drop = 0;
        if (!coverIvAlive(e->iv)) drop = 1;   /* 卡/行已移除 */
        else {
            id_t img = rowThumbCached(e->path, e->size);
            if (img) { iconSetImage(e->iv, img); v0(img, "release"); drop = 1; }
            else if (workerIdle && ++e->tries > 3) {
                id_t spin = mLong(e->iv, "viewWithTag:", ICON_LOADING_TAG);
                if (spin) v0(spin, "removeFromSuperview");   /* 解不出留占位底 */
                drop = 1;
            }
        }
        if (drop) {
            if (e->iv) v0(e->iv, "release");
            gCoverFill[i] = gCoverFill[--gCoverFillN];
        }
    }
}
/* 包封面:topic=1 时 2x2 马赛克(单图大图),topic=0 管理行单图。
   主线程只贴缓存,未命中占位+后台回填登记(coverFillRegister),
   图标圆角裁切;停用包无封面只留浅底。 */
static void addPackCover(id_t card, double x, double y, double w, double h, int i, int topic) {
    char cov[4][MAX_PATH];
    int cn = g_packDisabled[i] ? 0 : packCoverPaths(i, cov);
    double rad = topic ? 14.0 : 12.0;
    id_t cover = initFrame(C("UIView"), RECT(x, y, w, h));
    applyGlass(cover, rad, ceTint(), 0.08, 0, ceSoft());
    roundView(cover, rad);
    id_t covL = m0(cover, "layer");
    if (covL) vBool(covL, "setMasksToBounds:", 1);
    vBool(cover, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", cover);
    if (cn <= 0) return;
    if (!topic || cn == 1) {
        double isz = h - (topic ? 24.0 : 8.0);
        if (isz > 60.0) isz = 60.0;
        id_t civ = rowThumbCached(cov[0], isz);
        id_t iv = initFrame(C("UIImageView"), RECT((w - isz) / 2.0, (h - isz) / 2.0, isz, isz));
        v1Long(iv, "setContentMode:", 1);
        ivRoundMask(iv, isz * CE_ICON_RADIUS_RATIO);
        v1(cover, "addSubview:", iv);
        if (civ) { iconSetImage(iv, civ); v0(civ, "release"); }
        else { addIconLoading(iv, isz); coverFillRegister(iv, cov[0], isz); }
        return;
    }
    double isz = 36.0, gap = 6.0;
    double ox = (w - isz * 2 - gap) / 2.0, oy = (h - isz * 2 - gap) / 2.0;
    for (int k = 0; k < cn; k++) {
        double ix = ox + (k % 2) * (isz + gap), iy = oy + (k / 2) * (isz + gap);
        id_t civ = rowThumbCached(cov[k], isz);
        id_t iv = initFrame(C("UIImageView"), RECT(ix, iy, isz, isz));
        v1Long(iv, "setContentMode:", 1);
        ivRoundMask(iv, isz * CE_ICON_RADIUS_RATIO);
        v1(cover, "addSubview:", iv);
        if (civ) { iconSetImage(iv, civ); v0(civ, "release"); }
        else { addIconLoading(iv, isz); coverFillRegister(iv, cov[k], isz); }
    }
}
/* 2.7 横滑话题卡(132x146,白卡圆角18):封面2x2+包名+数量/匹配状态,
   当前包主题色描边+「当前」小徽章。登记 gPackCard/gPackSubLabel
   (前32)供 updatePackSelectionInPlace 原地更新;整卡 pick tag
   5*100000+i(点选/再点进网格,同旧包行契约)。 */
#define PACK_TOPIC_W 132.0
#define PACK_TOPIC_H 146.0
static void addPackTopicCard(id_t host, double x, double y, int i) {
    int cur = (i == g_curPack && !g_scopeAll) ? 1 : 0;
    id_t card = initFrame(C("UIView"), RECT(x, y, PACK_TOPIC_W, PACK_TOPIC_H));
    applyGlassRow(card, 18.0, ceCard(), 0.10, ceCard(), g_packN);
    roundView(card, 18.0);
    { id_t cl0 = m0(card, "layer");
      if (cl0) { mD(cl0, "setBorderWidth:", cur ? 1.6 : 0.5);
                 v1(cl0, "setBorderColor:",
                    m0(cur ? ceAccent() : tinted(ceMuted(), 0.16), "CGColor")); } }
    addShadow(card, cur ? 0.12 : 0.04, 8, 2);
    v1(host, "addSubview:", card);
    if (i >= 0 && i < 32) gPackCard[i] = card;

    addPackCover(card, 10, 10, PACK_TOPIC_W - 20, 84, i, 1);

    id_t curBadge = initFrame(C("UILabel"), RECT(PACK_TOPIC_W - 46, 16, 36, 16));
    v1Long(curBadge, "setTag:", 987210L);
    v1(curBadge, "setText:", ns("当前"));
    v1(curBadge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 9.5, 0.34));
    v1(curBadge, "setTextColor:", ceWhite());
    v1Long(curBadge, "setTextAlignment:", 1);
    v1(curBadge, "setBackgroundColor:", ceAccent());
    roundView(curBadge, 8.0); vBool(curBadge, "setClipsToBounds:", 1);
    vBool(curBadge, "setHidden:", cur ? 0 : 1);
    vBool(curBadge, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", curBadge);

    id_t nmL = initFrame(C("UILabel"), RECT(10, 100, PACK_TOPIC_W - 20, 20));
    v1(nmL, "setText:", ns(g_packName[i]));
    v1(nmL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.28));
    v1(nmL, "setTextColor:", ceInk());
    vBool(nmL, "setAdjustsFontSizeToFitWidth:", 1);
    mD(nmL, "setMinimumScaleFactor:", 0.82);
    v1Long(nmL, "setNumberOfLines:", 1);
    v1Long(nmL, "setLineBreakMode:", 4);
    v1(card, "addSubview:", nmL);

    char sub[200]; packSubText(i, sub, sizeof(sub));
    id_t subL = initFrame(C("UILabel"), RECT(10, 121, PACK_TOPIC_W - 20, 16));
    vBool(subL, "setAdjustsFontSizeToFitWidth:", 1);
    mD(subL, "setMinimumScaleFactor:", 0.82);
    v1Long(subL, "setNumberOfLines:", 1);
    v1Long(subL, "setLineBreakMode:", 4);
    v1(subL, "setText:", ns(sub));
    v1(subL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.06));
    v1(subL, "setTextColor:", g_packDisabled[i] ? ceMuted()
                              : ((cur || g_packUseRaw[i]) ? ceAccent() : ceMuted()));
    if (i >= 0 && i < 32) gPackSubLabel[i] = subL;
    v1(card, "addSubview:", subL);

    id_t pick = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(pick, "setFrame:", RECT(0, 0, PACK_TOPIC_W, PACK_TOPIC_H));
    v1(pick, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1Long(pick, "setTag:", (long)(5 * 100000 + i));
    if (g_actionTarget && respondsTo(g_actionTarget, "doBind:"))
        vTarget(pick, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", pick);
}
/* 包管理行(话题卡下方,高64白分组卡圆角16):单图封面48+包名/状态+
   写入ID/恢复/删除紧凑胶囊钮。tag 契约不变:5选包/7写入/8恢复/4删包。
   本行不登记 gPackCard/gPackSubLabel(登记归话题卡,防互相覆盖)。 */
#define PACK_MANAGE_H 64.0
static void addPackRow(double pageW, double y, int i) {
    double rowH = PACK_MANAGE_H, rowW = pageW - 24.0;

    id_t card = initFrame(C("UIView"), RECT(12, y, rowW, rowH));
    applyGlassRow(card, 16.0, ceCard(), 0.10, ceCard(), g_packN);
    roundView(card, 16.0);
    { id_t cl0 = m0(card, "layer");
      if (cl0) { mD(cl0, "setBorderWidth:", 0.5);
                 v1(cl0, "setBorderColor:", m0(tinted(ceMuted(), 0.14), "CGColor")); } }
    addShadow(card, 0.04, 8, 2);
    v1(g_iconScroll, "addSubview:", card);

    addPackCover(card, 8, 8, 48, 48, i, 0);

    double btnsW = g_packDisabled[i] ? 96.0 : 142.0;   /* 恢复88+边距 / 写入76+删52+距 */
    double packTextW = rowW - 64 - btnsW;
    if (packTextW < 56.0) packTextW = 56.0;
    id_t nmL = initFrame(C("UILabel"), RECT(64, 12, packTextW, 20));
    v1(nmL, "setText:", ns(g_packName[i]));
    v1(nmL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.5, 0.26));
    v1(nmL, "setTextColor:", ceInk());
    vBool(nmL, "setAdjustsFontSizeToFitWidth:", 1);
    mD(nmL, "setMinimumScaleFactor:", 0.85);
    v1Long(nmL, "setNumberOfLines:", 1);
    v1Long(nmL, "setLineBreakMode:", 4);
    v1(card, "addSubview:", nmL);

    char sub[200]; packManageSubText(i, sub, sizeof(sub));
    id_t subL = initFrame(C("UILabel"), RECT(64, 34, packTextW, 16));
    vBool(subL, "setAdjustsFontSizeToFitWidth:", 1);
    mD(subL, "setMinimumScaleFactor:", 0.85);
    v1Long(subL, "setNumberOfLines:", 1);
    v1Long(subL, "setLineBreakMode:", 4);
    v1(subL, "setText:", ns(sub));
    v1(subL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.06));
    v1(subL, "setTextColor:", (!g_packDisabled[i] && g_packUseRaw[i]) ? ceAccent() : ceMuted());
    v1(card, "addSubview:", subL);

    id_t pick = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(pick, "setFrame:", RECT(0, 0, rowW - btnsW, rowH));
    v1(pick, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1Long(pick, "setTag:", (long)(5 * 100000 + i));
    if (g_actionTarget && respondsTo(g_actionTarget, "doBind:"))
        vTarget(pick, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", pick);

    /* 写入/重写 ID：从 A 原始包恢复 ID 命名、补写缺失 ID 库条目并下载缺失原生图标缓存 */
    id_t writeB;
    if (g_packDisabled[i]) {
        writeB = btnPrimary("恢复", RECT(rowW - 96, 16, 88, 32), 13.0);
    } else if (!g_packRawPath[i][0]) {
        writeB = btnSecondary("无原始包", RECT(rowW - 142, 16, 76, 32), 12.0);
        vBool(writeB, "setEnabled:", 0);
        applyGlass(writeB, 16.0, ceMuted(), 0.10, 0, tinted(ceMuted(), 0.18));
        mCN(writeB, "setTitleColor:forState:", ceMuted(), 0);
    } else if (g_packUseRaw[i]) {
        writeB = btnPrimary("重新写入ID", RECT(rowW - 142, 16, 76, 32), 11.5);
    } else {
        writeB = btnPrimary("写入ID", RECT(rowW - 142, 16, 76, 32), 13.0);
    }
    v1Long(writeB, "setTag:", (long)((g_packDisabled[i] ? 8 : 7) * 100000 + i));
    if (g_actionTarget && respondsTo(g_actionTarget, "doBind:"))
        vTarget(writeB, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", writeB);

    if (!g_packDisabled[i]) {
        id_t delB = btnDanger("删除", RECT(rowW - 60, 16, 52, 32), 13.0);
        v1Long(delB, "setTag:", (long)(4 * 100000 + i));
        if (g_actionTarget && respondsTo(g_actionTarget, "doBind:"))
            vTarget(delB, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
        v1(card, "addSubview:", delB);
    }
}

/* ---- 2.6 后台降采样解码（性能大改） ----
   旧版主线程同步解码（首屏90张+timer drain）是滚动卡顿主因。
   现在 3 个后台 pthread 用 ImageIO CGImageSourceCreateThumbnailAtIndex 降采样
   （线程安全，不碰 UIKit 绘制上下文），CoreGraphics 位图上下文烘焙圆角，
   结果回主线程后每帧最多贴 6 张。ImageIO/CoreGraphics 经 dlopen+dlsym 动态取，
   不依赖链接期 framework。 */
extern void *dlopen(const char *path, int mode);
extern void *dlsym(void *handle, const char *symbol);
#define RTLD_NOW_LAZY 1
typedef void *(*CGSrcCreateURLFn)(void *url, void *opts);
typedef void *(*CGSrcThumbFn)(void *src, unsigned long idx, void *opts);
typedef void (*CFReleaseFn)(void *cf);
typedef void *(*CGCSCreateFn)(void);
typedef void *(*CGBitmapCreateFn)(void *data, unsigned long w, unsigned long h,
    unsigned long bpc, unsigned long bpr, void *cs, unsigned int info);
typedef void *(*CGPathRoundedFn)(CGRect_t rect, double cw, double ch, const void *transform);
typedef void (*CGCtxPathFn)(void *ctx, void *path);
typedef void (*CGCtxVoidFn)(void *ctx);
typedef void (*CGCtxImageFn)(void *ctx, CGRect_t rect, void *img);
typedef void *(*CGCtxImageCreateFn)(void *ctx);
typedef unsigned long (*CGImageDimFn)(void *img);
static CGSrcCreateURLFn pCGSrcCreate;
static CGSrcThumbFn pCGSrcThumb;
static CFReleaseFn pCFRelease;
static CGCSCreateFn pCGCSCreate;
static CGBitmapCreateFn pCGBitmapCreate;
static CGPathRoundedFn pCGPathRounded;
static CGCtxPathFn pCGCtxAddPath;
static CGCtxVoidFn pCGCtxClip;
static CGCtxImageFn pCGCtxDrawImage;
static CGCtxImageCreateFn pCGCtxCreateImage;
static CGImageDimFn pCGImageW, pCGImageH;
static int gCGReady = 0;
static double gScreenScale = 3.0;   /* 主线程缓存，后台解码不碰 UIScreen */
static void cgResolve(void) {
    if (gCGReady) return;
    gCGReady = 1;
    void *io = dlopen("/System/Library/Frameworks/ImageIO.framework/ImageIO", RTLD_NOW_LAZY);
    void *cg = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_NOW_LAZY);
    void *cf = dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", RTLD_NOW_LAZY);
    if (io) {
        pCGSrcCreate = (CGSrcCreateURLFn)dlsym(io, "CGImageSourceCreateWithURL");
        pCGSrcThumb = (CGSrcThumbFn)dlsym(io, "CGImageSourceCreateThumbnailAtIndex");
    }
    if (cf) pCFRelease = (CFReleaseFn)dlsym(cf, "CFRelease");
    if (cg) {
        pCGCSCreate = (CGCSCreateFn)dlsym(cg, "CGColorSpaceCreateDeviceRGB");
        pCGBitmapCreate = (CGBitmapCreateFn)dlsym(cg, "CGBitmapContextCreate");
        pCGPathRounded = (CGPathRoundedFn)dlsym(cg, "CGPathCreateWithRoundedRect");
        pCGCtxAddPath = (CGCtxPathFn)dlsym(cg, "CGContextAddPath");
        pCGCtxClip = (CGCtxVoidFn)dlsym(cg, "CGContextClip");
        pCGCtxDrawImage = (CGCtxImageFn)dlsym(cg, "CGContextDrawImage");
        pCGCtxCreateImage = (CGCtxImageCreateFn)dlsym(cg, "CGBitmapContextCreateImage");
        pCGImageW = (CGImageDimFn)dlsym(cg, "CGImageGetWidth");
        pCGImageH = (CGImageDimFn)dlsym(cg, "CGImageGetHeight");
        if (!pCFRelease) pCFRelease = (CFReleaseFn)dlsym(cg, "CFRelease");
    }
}
/* ---- 磁盘缩略图缓存:App 重启后进包详情也秒显,不再全量重解码 ----
   key=FNV1a64(源路径|源mtime|源大小|px|圆角),源图一变 key 就变自动失效;
   存 Library/Caches/IDIconStudio/thumbs/<hash>.png(已降采样+圆角烘焙的成品),
   上限 3000 张/128MB,超限按 mtime 删最旧;内存警告只清内存层不清磁盘层。 */
static unsigned long long thumbFnv(const char *s) {
    unsigned long long h = 1469598103934665603ULL;
    while (*s) { h ^= (unsigned char)*s++; h *= 1099511628211ULL; }
    return h;
}
static void thumbDiskDir(char *out, size_t cap) {
    snprintf(out, cap, "%s/Library/Caches/IDIconStudio/thumbs", g_root);
}
static int thumbDiskPath(const char *path, int px, double radius, char *out, size_t cap) {
    if (!path || !path[0] || !g_root[0]) return 0;
    id_t attrs = m2(filesDefaultManager(), "attributesOfItemAtPath:error:", ns(path), NULL);
    if (!attrs) return 0;
    id_t dateObj = m1(attrs, "objectForKey:", ns("NSFileModificationDate"));
    id_t sizeNum = m1(attrs, "objectForKey:", ns("NSFileSize"));
    double mt = dateObj ? mDouble(dateObj, "timeIntervalSince1970") : 0;
    long long fsz = sizeNum ? mLL(sizeNum, "longLongValue") : 0;
    char key[MAX_PATH + 96];
    snprintf(key, sizeof(key), "%s|%.3f|%lld|%d|%.1f", path, mt, fsz, px, radius);
    char dir[MAX_PATH]; thumbDiskDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/%016llx.png", dir, thumbFnv(key));
    return 1;
}
static void thumbDiskEnsureDir(void) {
    static volatile int done;
    if (done) return;
    char d[MAX_PATH];
    snprintf(d, sizeof(d), "%s/Library", g_root); mkdir(d, 0755);
    snprintf(d, sizeof(d), "%s/Library/Caches", g_root); mkdir(d, 0755);
    snprintf(d, sizeof(d), "%s/Library/Caches/IDIconStudio", g_root); mkdir(d, 0755);
    thumbDiskDir(d, sizeof(d)); mkdir(d, 0755);
    done = 1;
}
typedef struct { char name[80]; double mt; long long sz; } ThumbDiskEnt;
static int thumbDiskEntCmp(const void *a, const void *b) {
    double d = ((const ThumbDiskEnt *)a)->mt - ((const ThumbDiskEnt *)b)->mt;
    return d < 0 ? -1 : (d > 0 ? 1 : 0);
}
static void thumbDiskTrim(void) {   /* worker 内偶尔跑:超 3000张/128MB 删最旧到 2400张/96MB */
    char dir[MAX_PATH]; thumbDiskDir(dir, sizeof(dir));
    id_t list = m2(filesDefaultManager(), "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    unsigned long n = list ? countOf(list) : 0;
    if (n <= 3000) {
        /* 张数没超再看总量,小目录直接返回不做全量 stat */
        if (n <= 600) return;
    }
    ThumbDiskEnt *ents = (ThumbDiskEnt *)malloc(sizeof(ThumbDiskEnt) * (n ? n : 1));
    if (!ents) return;
    unsigned long m = 0; long long total = 0;
    for (unsigned long i = 0; i < n; i++) {
        const char *name = utf8(atIndex(list, i));
        if (!name[0] || strlen(name) >= sizeof(ents[0].name)) continue;
        char full[MAX_PATH]; snprintf(full, sizeof(full), "%s/%s", dir, name);
        id_t attrs = m2(filesDefaultManager(), "attributesOfItemAtPath:error:", ns(full), NULL);
        if (!attrs) continue;
        id_t dateObj = m1(attrs, "objectForKey:", ns("NSFileModificationDate"));
        id_t sizeNum = m1(attrs, "objectForKey:", ns("NSFileSize"));
        snprintf(ents[m].name, sizeof(ents[m].name), "%s", name);
        ents[m].mt = dateObj ? mDouble(dateObj, "timeIntervalSince1970") : 0;
        ents[m].sz = sizeNum ? mLL(sizeNum, "longLongValue") : 0;
        total += ents[m].sz; m++;
    }
    if (m > 3000 || total > 128LL * 1024 * 1024) {
        qsort(ents, m, sizeof(ThumbDiskEnt), thumbDiskEntCmp);
        for (unsigned long i = 0; i < m && (m - i > 2400 || total > 96LL * 1024 * 1024); i++) {
            char full[MAX_PATH]; snprintf(full, sizeof(full), "%s/%s", dir, ents[i].name);
            if (unlink(full) == 0) total -= ents[i].sz;
        }
    }
    free(ents);
}
static volatile int gThumbDiskWrites;
static void thumbDiskStore(const char *diskPath, id_t img) {
    if (!diskPath[0] || !img) return;
    thumbDiskEnsureDir();
    id_t data = UIImagePNGRepresentation(img);
    if (data) m2(data, "writeToFile:atomically:", ns(diskPath), (id_t)1);
    if ((__sync_add_and_fetch(&gThumbDiskWrites, 1) % 256) == 0) thumbDiskTrim();
}
/* 后台线程内调用：降采样到 px + 圆角烘焙，返回 retain 过的 UIImage（调用方负责 release） */
static id_t decodeThumbBG(const char *path, double size, double radius) {
    /* cgResolve 只在主线程 decodeEnsureWorkers 里做，worker 不并发 dlopen */
    double scale = gScreenScale;
    int px = (int)(size * scale + 0.5); if (px < 32) px = 32;
    char diskPath[MAX_PATH]; diskPath[0] = 0;
    if (thumbDiskPath(path, px, radius, diskPath, sizeof(diskPath))) {
        id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(diskPath));
        if (data && mLL(data, "length") > 0) {
            id_t img = ((id_t(*)(id_t, SEL_T, id_t, double))objc_msgSend)(
                K("UIImage"), S("imageWithData:scale:"), data, scale);
            if (img) { v0(img, "retain"); return img; }
            unlink(diskPath);   /* 磁盘缩略图损坏:删掉走源图解码重建 */
        }
    }
    if (pCGSrcCreate && pCGSrcThumb && pCFRelease) {
        id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(path));
        void *src = url ? pCGSrcCreate((void *)url, NULL) : NULL;
        if (src) {
            id_t opts = m0(m0(K("NSMutableDictionary"), "alloc"), "init");
            id_t yes = mLong(K("NSNumber"), "numberWithBool:", 1);
            m2(opts, "setObject:forKey:", yes, ns("kCGImageSourceCreateThumbnailFromImageAlways"));
            m2(opts, "setObject:forKey:", yes, ns("kCGImageSourceCreateThumbnailWithTransform"));
            m2(opts, "setObject:forKey:", yes, ns("kCGImageSourceShouldCacheImmediately"));
            m2(opts, "setObject:forKey:", mLong(K("NSNumber"), "numberWithInt:", px),
               ns("kCGImageSourceThumbnailMaxPixelSize"));
            void *thumb = pCGSrcThumb(src, 0, (void *)opts);
            v0(opts, "release");
            pCFRelease(src);
            if (thumb) {
                void *outImg = thumb;
                /* 圆角烘焙：CG 位图上下文（线程安全），cell 上无 mask/阴影/玻璃 */
                if (pCGCSCreate && pCGBitmapCreate && pCGPathRounded && pCGCtxAddPath &&
                    pCGCtxClip && pCGCtxDrawImage && pCGCtxCreateImage) {
                    void *cs = pCGCSCreate();
                    void *ctx = cs ? pCGBitmapCreate(NULL, (unsigned long)px, (unsigned long)px,
                        8, 0, cs, 1 /* kCGImageAlphaPremultipliedLast */) : NULL;
                    if (ctx) {
                        double rpx = radius * scale;
                        void *pathRef = pCGPathRounded(RECT(0, 0, px, px), rpx, rpx, NULL);
                        if (pathRef) { pCGCtxAddPath(ctx, pathRef); pCGCtxClip(ctx); pCFRelease(pathRef); }
                        double sw = pCGImageW ? (double)pCGImageW(thumb) : px;
                        double sh = pCGImageH ? (double)pCGImageH(thumb) : px;
                        if (sw <= 0) sw = px; if (sh <= 0) sh = px;
                        double k = px / (sw > sh ? sw : sh);
                        /* CGContext 坐标原点左下，等比居中绘制无需翻转（图片本身方向由 DrawImage 处理） */
                        pCGCtxDrawImage(ctx, RECT((px - sw*k)/2.0, (px - sh*k)/2.0, sw*k, sh*k), thumb);
                        void *baked = pCGCtxCreateImage(ctx);
                        if (baked) outImg = baked;
                        pCFRelease(ctx);
                    }
                    if (cs) pCFRelease(cs);
                }
                id_t img = ((id_t(*)(id_t, SEL_T, void *, double, long))objc_msgSend)(
                    K("UIImage"), S("imageWithCGImage:scale:orientation:"), outImg, scale, 0L);
                if (outImg != thumb) pCFRelease(outImg);
                pCFRelease(thumb);
                if (img) { v0(img, "retain"); thumbDiskStore(diskPath, img); return img; }
            }
        }
    }
    /* 兜底：ImageIO 不可用时后台读原图（UIImage 文件加载线程安全，不做绘制） */
    id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(path));
    if (img) v0(img, "retain");
    return img;
}
static volatile int gDrainScheduled;
static void decodeScheduleDrain(void) {   /* worker 完成即回主线程贴图,不等 0.4s 看门狗(旧:6张/0.4s=15张/秒,52张要3.5秒) */
    if (!g_actionTarget) return;
    if (!__sync_bool_compare_and_swap(&gDrainScheduled, 0, 1)) return;   /* 合并,防刷屏 */
    if (respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:",
              S("doDecodeTick:"), NULL, 0);
    else __sync_lock_release(&gDrainScheduled);
}
static void *decodeWorkerMain(void *arg) {
    (void)arg;
    for (;;) {
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        DecodeReq req; int have = 0;
        dqLock();
        while (gDQTail <= gDQHead) v0(gDQCondObj, "wait");   /* heat.decode2:纯条件等待,去0.5s超时唤醒(8工人空闲16唤醒/秒);入队持锁broadcast不丢信号 */
        /* 可见区(prio=1)优先、其内最新先解;预取(prio=0)垫后,不抢首屏 */
        int pick = gDQTail - 1;
        for (int i = gDQTail - 1; i >= gDQHead; i--)
            if (gDQ[i % DECODE_Q].prio > 0) { pick = i; break; }
        req = gDQ[pick % DECODE_Q]; have = 1;
        for (int i = pick; i < gDQTail - 1; i++) gDQ[i % DECODE_Q] = gDQ[(i + 1) % DECODE_Q];
        gDQTail--;
        dqUnlock();
        /* 代次过期也照样解码入缓存(旧:直接丢弃,离开页面未解完的全部作废,
           每次重进从零加载);贴不贴由 drain 按代次决定,缓存跨页保留。 */
        if (have) {
            id_t img = decodeThumbBG(req.path, req.cell, req.rad);
            if (img) {
                dqLock();
                if (gDoneN < DECODE_Q) {
                    DecodeDone *d = &gDone[gDoneN++];
                    d->idx = req.idx; d->gen = req.gen; d->img = img;
                    snprintf(d->key, sizeof(d->key), "%s|%.0f|%.1f", req.path, req.cell, req.rad);
                } else v0(img, "release");
                dqUnlock();
                decodeScheduleDrain();
            }
        }
        if (pool) v0(pool, "drain");
    }
    return NULL;
}
static volatile int gDecodeInitLock;
static void decodeEnsureWorkers(void) {
    /* 初始化串行化:旧 CAS 赢家建 cond 前输家已返回并 dqLock(no-op)/
       dqUnlock(对未锁 cond 解锁抛异常),且并发入队无锁。持自旋锁完成
       建 cond+起 worker 后才放行;worker 首步 dqLock 与本锁无环。 */
    while (!__sync_bool_compare_and_swap(&gDecodeInitLock, 0, 1)) usleep(200);
    if (gDecodeStarted) { __sync_lock_release(&gDecodeInitLock); return; }
    if (!gDQCondObj) { gDQCondObj = m0(m0(K("NSCondition"), "alloc"), "init"); v0(gDQCondObj, "retain"); }
    gScreenScale = ceScreenScale();
    cgResolve();
    /* 本地文件解码无网络限制:按 CPU 核数拉满(夹 4~8 路,旧版恒 3 路),
       ImageIO 降采样线程安全,8 路解 52 张 256px 图是毫秒级。 */
    unsigned long cores = 4;
    id_t pi = m0(K("NSProcessInfo"), "processInfo");
    if (pi && respondsTo(pi, "activeProcessorCount"))
        cores = ((unsigned long(*)(id_t, SEL_T))objc_msgSend)(pi, S("activeProcessorCount"));
    int workers = cores < 4 ? 4 : (cores > 6 ? 6 : (int)cores);   /* perf.decode:6路足够喂满网格,留核给合成/网页不抢帧发热 */
    int spawned = 0;
    for (int i = 0; i < workers; i++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, decodeWorkerMain, NULL) == 0) { pthread_detach(th); spawned++; }
    }
    if (spawned > 0) gDecodeStarted = 1;   /* 全失败不置位,下次请求重试,不永久卡死队列 */
    __sync_lock_release(&gDecodeInitLock);
    crumbLog("decodeWorkers=%d/%d cores=%lu", spawned, workers, cores);
}
static void decodeTimerEnsure(void);
static void decodeRequestPrio(int idx, int prio) {
    if (idx < 0 || idx >= g_iconN) return;
    decodeEnsureWorkers();
    decodeTimerEnsure();   /* heat.decode2:停表后新请求唤醒看门狗收割/兜底 */
    dqLock();
    for (int i = gDQHead; i < gDQTail; i++)
        if (gDQ[i % DECODE_Q].idx == idx && gDQ[i % DECODE_Q].gen == gGridActiveGen) {
            if (prio > gDQ[i % DECODE_Q].prio) gDQ[i % DECODE_Q].prio = prio;   /* 预取升级可见 */
            dqUnlock(); return;
        }
    for (int i = 0; i < gDoneN; i++)
        if (gDone[i].idx == idx && gDone[i].gen == gGridActiveGen) { dqUnlock(); return; }
    if (gDQHead == gDQTail && gDQHead > 1000000) { gDQHead = 0; gDQTail = 0; }
    if (gDQTail - gDQHead >= DECODE_Q - 1) gDQHead++;   /* 满了丢最旧的（多半已滚走） */
    DecodeReq *r = &gDQ[gDQTail % DECODE_Q];
    r->idx = idx; r->gen = gGridActiveGen; r->prio = prio; r->cell = gGridCell; r->rad = gGridRad;
    snprintf(r->path, MAX_PATH, "%s", g_iconPath[idx]);
    gDQTail++;
    v0(gDQCondObj, "broadcast");   /* 多 worker 全唤醒,signal 只醒一个会串行化 */
    dqUnlock();
}
static void decodeRequest(int idx) { decodeRequestPrio(idx, 1); }
/* 主线程收割：只贴图入缓存，每 tick 预算 ≤6 张 */
static id_t thumbCache(void);
static id_t gridThumbCache(void) { return thumbCache(); }
static id_t gridCachedThumb(int idx);
static int gridDrainDecoded(void) {
    int budget = 128, done = 0;   /* 主线程只贴图(setImage),整屏可见区一次贴完;旧预算6张是慢的主因 */
    while (budget-- > 0) {
        DecodeDone d; int have = 0;
        dqLock();
        if (gDoneN > 0) { d = gDone[0]; memmove(&gDone[0], &gDone[1], sizeof(DecodeDone) * (unsigned long)(gDoneN - 1)); gDoneN--; have = 1; }
        dqUnlock();
        if (!have) break;
        if (!d.img) continue;
        /* 先入缓存再判代次:过期结果也保留,重进同包直接命中秒显(旧:过期直接释放) */
        if (respondsTo(gridThumbCache(), "setObject:forKey:cost:"))
            ((void(*)(id_t, SEL_T, id_t, id_t, unsigned long))objc_msgSend)(
                gridThumbCache(), S("setObject:forKey:cost:"), d.img, ns(d.key),
                (unsigned long)(54.0 * ceScreenScale() * 54.0 * ceScreenScale() * 4.0));   /* perf.thumbcap:真实像素cost,旧恒200KB虚高一倍提前淘汰 */
        else m2(gridThumbCache(), "setObject:forKey:", d.img, ns(d.key));
        if (d.gen != gGridActiveGen) { v0(d.img, "release"); continue; }
        for (int j = 0; j < gPoolN; j++)
            if (gPool[j].idx == d.idx && gPool[j].iv && gPool[j].inScroll) {
                iconSetImage(gPool[j].iv, d.img); gPool[j].loaded = 1;
            }
        v0(d.img, "release");
        done++;
    }
    return done;
}
static id_t gridCachedThumb(int idx) {
    char key[MAX_PATH + 40];
    snprintf(key, sizeof(key), "%s|%.0f|%.1f", g_iconPath[idx], gGridCell, gGridRad);
    return m1(gridThumbCache(), "objectForKey:", ns(key));
}
/* 占位图：一次性预烘焙圆角浅色块，cell 未出图时贴它，无 mask 无阴影 */
static id_t gGridPlaceholder = NULL;
static int gGridPlaceholderDark = -1;
static id_t gridPlaceholder(void) {
    /* theme.dark 占位图烘焙色随主题,切主题重烘不留浅/深残块 */
    if (gGridPlaceholder && gGridPlaceholderDark != ceThemeIsDark()) {
        v0(gGridPlaceholder, "release"); gGridPlaceholder = NULL;
    }
    if (gGridPlaceholder) return gGridPlaceholder;
    gGridPlaceholderDark = ceThemeIsDark();
    double size = gGridCell > 0 ? gGridCell : 74.0;
    void *bctx = ceBitmapBegin((CGSize_t){size, size}, 0, 0.0); if (!bctx) return NULL;
    id_t pp = mRectD(K("UIBezierPath"), "bezierPathWithRoundedRect:cornerRadius:",
                     RECT(0, 0, size, size), gGridRad);
    if (pp) v0(pp, "addClip");
    id_t c = ceTint();
    if (c && respondsTo(c, "setFill")) v0(c, "setFill");
    id_t bp = mRect(K("UIBezierPath"), "bezierPathWithRect:", RECT(0, 0, size, size));
    if (bp && respondsTo(bp, "fill")) v0(bp, "fill");
    gGridPlaceholder = ceBitmapEnd(bctx, 0.0);
    if (gGridPlaceholder) v0(gGridPlaceholder, "retain");
    return gGridPlaceholder;
}

/* ---- cell 复用池 ---- */
static int gGridRetry[GRID_POOL];   /* 每槽后台重排次数,布局换格清零 */
static GridSlot *poolSlot(int i) {
    if (i < gPoolN) return &gPool[i];
    if (gPoolN >= GRID_POOL) return NULL;
    GridSlot *sl = &gPool[gPoolN++];
    sl->idx = -1; sl->inScroll = 0;
    sl->box = initFrame(C("UIView"), RECT(0, 0, gGridCell, gGridCell)); v0(sl->box, "retain");
    v0(sl->box, "retain");
    v1(sl->box, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    sl->iv = m0(m0(K("UIImageView"), "alloc"), "init");
    v0(sl->iv, "retain");
    vR(sl->iv, "setFrame:", RECT(0, 0, gGridCell, gGridCell));
    v1Long(sl->iv, "setContentMode:", 1);
    v1(sl->box, "addSubview:", sl->iv);
    sl->btn = mLong(K("UIButton"), "buttonWithType:", 1);
    v0(sl->btn, "retain");
    vR(sl->btn, "setFrame:", RECT(0, 0, gGridCell, gGridCell));
    v1(sl->btn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doBind:"))
        vTarget(sl->btn, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
    v1(sl->box, "addSubview:", sl->btn);
    return sl;
}
static void gridClearCellAnim(id_t box) {
    id_t layer = box ? m0(box, "layer") : NULL;
    if (layer && respondsTo(layer, "removeAllAnimations")) v0(layer, "removeAllAnimations");
}
static void gridResetPool(void) {
    gGridWinLo = -1; gGridWinHi = -1;
    for (int i = 0; i < gPoolN; i++) {
        gPool[i].idx = -1; gPool[i].inScroll = 0;
        gridClearCellAnim(gPool[i].box);
        if (gPool[i].box && m0(gPool[i].box, "superview")) v0(gPool[i].box, "removeFromSuperview");
    }
}
/* 2.6 只布局可见行+缓冲；窗口没变直接返回，不再每帧全池扫描。
   2.7 六列:缓冲收至±1行且按滚动区真实高算可见行(旧版用整屏高
   多算约3行);池 GRID_POOL=65(03号)在高屏六列下只够可见行,
   故下方先铺可见行再铺缓冲行,池满只缺缓冲不缺可见。
   协调者应把 03 GRID_POOL 扩到>=102(17行x6)恢复缓冲余量。 */
static void gridLayoutWindow(int firstLoad) {
    if (!g_iconScroll || gGridCols <= 0 || gGridTotal <= 0) return;
    double off = contentOffsetOf(g_iconScroll).y;
    double viewH = frameOf(g_iconScroll).size.h;
    if (viewH <= 0) viewH = screenBounds().size.h;
    double rowH = gGridCell + gGridGapC;
    int totalRows = (gGridTotal + gGridCols - 1) / gGridCols;
    int vr0 = (int)((off - gGridYBase) / rowH); if (vr0 < 0) vr0 = 0;
    int vr1 = (int)((off + viewH - gGridYBase) / rowH);
    if (vr1 > totalRows - 1) vr1 = totalRows - 1;
    int r0 = vr0 - 1; if (r0 < 0) r0 = 0;
    int r1 = vr1 + 1; if (r1 > totalRows - 1) r1 = totalRows - 1;
    int lo = r0 * gGridCols, hi = (r1 + 1) * gGridCols - 1;
    if (hi >= gGridTotal) hi = gGridTotal - 1;
    if (!firstLoad && lo == gGridWinLo && hi == gGridWinHi) return;
    gGridWinLo = lo; gGridWinHi = hi;
    int vlo = vr0 * gGridCols, vhi = (vr1 + 1) * gGridCols - 1;
    if (vhi >= gGridTotal) vhi = gGridTotal - 1;
    /* 回收窗口外 cell */
    for (int i = 0; i < gPoolN; i++) {
        if (gPool[i].idx >= 0 && (gPool[i].idx < lo || gPool[i].idx > hi)) {
            gPool[i].idx = -1; gPool[i].inScroll = 0;
            gridClearCellAnim(gPool[i].box);
            v0(gPool[i].box, "removeFromSuperview");
        }
    }
    double now = CACurrentMediaTime();
    for (int pass = 0; pass < 2; pass++)
    for (int k = pass ? lo : vlo; k <= (pass ? hi : vhi); k++) {
        if (pass && k >= vlo && k <= vhi) continue;   /* 可见行已铺 */
        int have = 0;
        for (int i = 0; i < gPoolN; i++) if (gPool[i].idx == k) { have = 1; break; }
        if (have) continue;
        GridSlot *sl = NULL;
        for (int i = 0; i < gPoolN; i++) if (gPool[i].idx < 0) { sl = &gPool[i]; break; }
        if (!sl) sl = poolSlot(gPoolN);
        if (!sl) break;
        int cc = k % gGridCols, rr = k / gGridCols;
        sl->idx = k;
        gGridRetry[sl - gPool] = 0;   /* 槽位换格重试计数清零 */
        /* 3.2 无 transform：cell 正常 frame 布局。复用前清掉旧入场动画，
           避免带 transform 时 setFrame 错乱重叠（旧浪涌残留是错乱源）。 */
        gridClearCellAnim(sl->box);
        vR(sl->box, "setFrame:", RECT(gGridSide + cc * rowH, gGridYBase + rr * rowH, gGridCell, gGridCell));
        vR(sl->iv, "setFrame:", RECT(0, 0, gGridCell, gGridCell));
        vR(sl->btn, "setFrame:", RECT(0, 0, gGridCell, gGridCell));
        v1Long(sl->btn, "setTag:", (long)(6 * 100000 + k));
        id_t img = gridCachedThumb(k);
        { id_t oldLoad = mLong(sl->iv, "viewWithTag:", ICON_LOADING_TAG);
          if (oldLoad) v0(oldLoad, "removeFromSuperview"); }
        if (img) iconSetImage(sl->iv, img);
        else { v1(sl->iv, "setImage:", gridPlaceholder()); addIconLoading(sl->iv, gGridCell); }
        sl->loaded = img ? 1 : 0; sl->reqAt = now;
        if (!img) decodeRequest(k);          /* 后台解码，滚动中主线程零 IO/零解码 */
        sl->inScroll = 1;
        v1(g_iconScroll, "addSubview:", sl->box);
        /* 3.2 简单跟随加载：新进入视口一次性淡入+轻微上移（CAAnimation，
           模型层 opacity/transform 不动，播完自动移除）；首屏按行列轻错峰。 */
        {
            /* 制作页anime入场:首屏网格stagger对角波纹,滚动新格轻弹入 */
            double delay = firstLoad ? animeGridDelay(k % 36, gGridCols) : 0.0;
            if (firstLoad && k < gGridCols * 3) animeFadeIn(sl->box, delay, 10.0);
        }
    }
}

/* 3.2 删浪涌 CADisplayLink 引擎：transform 每帧变换是 cell 错乱重叠与卡顿源。
   贴图只靠看门狗定时器收割（后台解码 + 主线程小预算贴图）。 */
static id_t gDecodeTimer = NULL;
/* gGridRetry 定义在 cell 复用池处:每槽后台重排次数,防坏图无限重解 */
static void decodeTimerPark(void) {
    if (gDecodeTimer && respondsTo(gDecodeTimer, "setFireDate:"))
        v1(gDecodeTimer, "setFireDate:", m0(K("NSDate"), "distantFuture"));
}
static void decodeTimerTick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    __sync_lock_release(&gDrainScheduled);
    /* decodeTimerTick 热回调不写面包屑;后台/切走制作页停表 heat.decode
       可见恒0.4s;worker完成 decodeScheduleDrain 直达主线程不靠看门狗 */
    if (g_appBackground || g_curDockTab > 1) { decodeTimerPark(); return; }
    gridDrainDecoded();   /* 不在详情页也收割入缓存,离开未解完的不再作废;贴图由代次+pool守卫 */
    coverFillTick();      /* 包封面后台解好回填(只查缓存贴图) */
    if (g_packView != 2 || !g_iconScroll) {
        if (gDoneN == 0 && gCoverFillN == 0) decodeTimerPark();   /* 无活停表,新请求唤醒 */
        return;
    }
    /* heat.decode2:全部贴完且队列空就停表,不再每0.4s扫池空转;
       新 cell 入窗 decodeRequest 已唤醒(见 decodeRequestPrio)。 */
    { int pending = 0;
      dqLock(); pending = (gDoneN > 0 || gDQTail > gDQHead); dqUnlock();
      if (!pending) {
          int unloaded = 0;
          for (int i = 0; i < gPoolN; i++)
              if (gPool[i].idx >= 0 && gPool[i].inScroll && !gPool[i].loaded) { unloaded = 1; break; }
          if (!unloaded) { decodeTimerPark(); return; }
      } }
    /* 兜底：占位超过 0.6s 还没图（后台链断/请求丢失/解码失败），
       重新入队后台 worker 解码,主线程绝不直解(旧版 imageWithContentsOfFile
       +roundedThumb 全图同步解码+绘制抢帧)。失败保留占位,每槽最多
       重排 8 次,超限停转圈留占位不无限重解坏图。滚动中不重排,
       停下后看门狗自然补上;动画参数不动。 */
    if (mBool0(g_iconScroll, "isDragging") || mBool0(g_iconScroll, "isDecelerating")) return;
    double now = CACurrentMediaTime(); int budget = 8;
    for (int i = 0; i < gPoolN && budget > 0; i++) {
        GridSlot *sl = &gPool[i];
        if (sl->idx < 0 || !sl->inScroll || sl->loaded) continue;
        id_t img = gridCachedThumb(sl->idx);
        if (img) { iconSetImage(sl->iv, img); sl->loaded = 1; continue; }
        if (now - sl->reqAt < 0.6) continue;
        if (gGridRetry[i] >= 8) {
            sl->loaded = 1;                   /* 占位定格,不再空转看门狗 */
            id_t spin = mLong(sl->iv, "viewWithTag:", ICON_LOADING_TAG);
            if (spin) v0(spin, "removeFromSuperview");
            continue;
        }
        gGridRetry[i]++;
        sl->reqAt = now;
        decodeRequestPrio(sl->idx, 1);        /* 走已有 decode worker */
        budget--;
    }
}
static void decodeTimerEnsure(void);
static void decodeTimerResume(void) {
    if (gDecodeTimer) {
        if (respondsTo(gDecodeTimer, "setFireDate:"))
            v1(gDecodeTimer, "setFireDate:", m0(K("NSDate"), "date"));
        return;
    }
    decodeTimerEnsure();
}
static void decodeTimerEnsure(void) {
    if (gDecodeTimer) { decodeTimerResume(); return; }
    if (!g_actionTarget) return;
    id_t cls = K("NSTimer"); if (!cls) return;
    gDecodeTimer = ((id_t(*)(id_t, SEL_T, double, id_t, SEL_T, id_t, signed char))objc_msgSend)(
        cls, S("timerWithTimeInterval:target:selector:userInfo:repeats:"), 0.4, g_actionTarget, S("doDecodeTick:"), NULL, 1); /* 优化不砍动画:恒0.4,靠预算贴图降开销 */
    if (!gDecodeTimer) return;
    v0(gDecodeTimer, "retain");
    if (respondsTo(gDecodeTimer, "setTolerance:"))
        mD(gDecodeTimer, "setTolerance:", 0.15); /* build273 优化发热:合并唤醒,周期/视觉不变 */
    id_t rl = m0(K("NSRunLoop"), "mainRunLoop");
    if (rl) m2(rl, "addTimer:forMode:", gDecodeTimer, ns("kCFRunLoopCommonModes"));
}
static int stOnScroll(id_t sv);   /* 失效扫描虚拟网格窗口(35b) */
static int dbAttachSheetOnScroll(id_t sv);   /* 24 +附件面板分页页点 */
static int refOnScroll(id_t sv);   /* 36 图片/精选集虚拟窗口滚动续载 */
static void onScrollDidScroll(id_t self, SEL_T cmd, id_t sv) {
    (void)self; (void)cmd;
    if (dbAttachSheetOnScroll(sv)) return;
    if (refOnScroll(sv)) return;
    if (stOnScroll(sv)) return;   /* 失效扫描展开网格:只补可见窗 stale.virt */
    if (dbChatUserScrolled(sv)) return;   /* 锁住:只认用户拖动/惯性改贴底态 */
    if (sv && sv == g_homeList) {
        static double lastFill = 0;
        double now = CACurrentMediaTime();
        if (now - lastFill > 0.15) { lastFill = now; homeFillIcons(); }
        return;
    }
    /* 3.2 滚动系统原生，只在布局窗口变化时补 cell（窗口没变 gridLayoutWindow 直接返回） */
    if (g_packView == 2) gridLayoutWindow(0);
}
