
static int g_iconRebuildBusy = 0, g_iconRebuildPending = 0;   /* P3:与主页重建拆锁,互不误伤 */
static void rebuildIconList(void);
static void onIconRebuildRetry(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_iconRebuildPending) { g_iconRebuildPending = 0; rebuildIconList(); }
}
/* 4.5 ID 列表分帧建行：首屏 14 行同步（转场立刻播），其余每 tick 14 行补齐，
   100 行真玻璃+缩略图不再一帧全建卡住点击。代际取消防旧任务串行。 */
static int g_rowChunkSrc, g_rowChunkCur, g_rowChunkEnd, g_rowChunkGen;
static double g_rowChunkY, g_rowChunkW;
static int g_rowChunkCol;   /* ID 显示网格列游标(与我的库网格同口径) */
static id_t g_rowChunkTimer = NULL;
static void buildRowChunk(int budget) {
    while (budget-- > 0 && g_rowChunkCur < g_rowChunkEnd) {
        int i = g_rowChunkCur++;
        double y = g_rowChunkY, x = iconGridX(g_rowChunkW, g_rowChunkCol);
        if (++g_rowChunkCol >= ICON_GRID_COLS) { g_rowChunkCol = 0; g_rowChunkY += ICON_GRID_PITCH; }
        if (g_rowChunkSrc == 5) {
            int k = g_hitKind[i], hi = g_hitIdx[i];
            if (k == 1) addIconRow(g_rowChunkW, x, y, hi, g_dbName[hi], g_dbBid[hi], iconForBid(g_dbBid[hi], g_dbName[hi]), 1);
            else if (k == 3) addIconRow(g_rowChunkW, x, y, hi, mfRowName(g_mfName[hi], g_mfBid[hi]), g_mfBid[hi], manifestIconFor(g_mfBid[hi], g_mfName[hi]), 3);
            else addIconRow(g_rowChunkW, x, y, hi, g_iconName[hi], "图标包里的图 · 点这张卡绑定给某个 ID", g_iconPath[hi], 2);
        } else if (g_rowChunkSrc == 1) {
            addIconRow(g_rowChunkW, x, y, i, g_dbName[i], g_dbBid[i], iconForBid(g_dbBid[i], g_dbName[i]), 1);
        } else if (g_rowChunkSrc == 2) {
            addIconRow(g_rowChunkW, x, y, i, mfRowName(g_mfName[i], g_mfBid[i]), g_mfBid[i], manifestIconFor(g_mfBid[i], g_mfName[i]), 3);
        }
    }
}
static void rowChunkPark(void) {
    if (g_rowChunkTimer && respondsTo(g_rowChunkTimer, "setFireDate:"))
        v1(g_rowChunkTimer, "setFireDate:", m0(K("NSDate"), "distantFuture"));
}
static void rowChunkTick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    /* 热回调不写面包屑:旧版每16ms同步写日志文件(62次/秒)是发热源 heat.rowchunk */
    if (g_curDockTab != 1 || g_appBackground) { rowChunkPark(); return; }  /* 2.5:tab1=图标包页 */
    /* 切走制作页/退后台停表,回页 rowChunkResumeIfNeeded 续跑不丢进度 */
    /* tick 入口 tryLock:后台正改全局数组时跳过本 tick,定时器下帧续建;
       同步首批在 rebuildIconList 持锁内直调 buildRowChunk,锁只加 tick */
    if (!dataTryLock()) return;
    if (g_packView != 0 || !g_iconScroll) { g_rowChunkCur = g_rowChunkEnd; }
    else buildRowChunk(8);
    dataUnlock();
    if (g_rowChunkCur >= g_rowChunkEnd) rowChunkPark();  /* 建完停表,不再62次/秒空转 */
}
static void rowChunkEnsureTimer(void);
static void rowChunkResumeIfNeeded(void) {
    if (g_rowChunkCur < g_rowChunkEnd) rowChunkEnsureTimer();
}
static void rowChunkEnsureTimer(void) {
    if (g_rowChunkTimer) {   /* 唤醒已停表 */
        if (respondsTo(g_rowChunkTimer, "setFireDate:"))
            v1(g_rowChunkTimer, "setFireDate:", m0(K("NSDate"), "date"));
        return;
    }
    if (!g_actionTarget) return;
    id_t cls = K("NSTimer"); if (!cls) return;
    g_rowChunkTimer = ((id_t(*)(id_t, SEL_T, double, id_t, SEL_T, id_t, signed char))objc_msgSend)(
        cls, S("timerWithTimeInterval:target:selector:userInfo:repeats:"), 0.016, g_actionTarget, S("doRowChunkTick:"), NULL, 1);
    if (!g_rowChunkTimer) return;
    v0(g_rowChunkTimer, "retain");
    id_t rl = m0(K("NSRunLoop"), "mainRunLoop");
    if (rl) m2(rl, "addTimer:forMode:", g_rowChunkTimer, ns("kCFRunLoopCommonModes"));
}
/* 2.7 分组小标题:左标题+右灰提示,同酷安话题/管理分组 */
static void packSectionHeader(double pageW, double y, const char *title, const char *hint) {
    id_t sec = initFrame(C("UILabel"), RECT(12, y, 160, 20));
    v1(sec, "setText:", ns(title));
    v1(sec, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.32));
    v1(sec, "setTextColor:", ceInk());
    v1(g_iconScroll, "addSubview:", sec);
    if (hint && hint[0]) {
        id_t hl = initFrame(C("UILabel"), RECT(pageW - 212, y + 2, 200, 16));
        v1(hl, "setText:", ns(hint));
        v1(hl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.06));
        v1(hl, "setTextColor:", ceMuted());
        v1Long(hl, "setTextAlignment:", 2);
        v1(g_iconScroll, "addSubview:", hl);
    }
}
static void rebuildIconList(void) {
    crumbLog("rebuildIconList 入口 packView=%d iconN=%d", g_packView, g_iconN);
    if (!g_iconScroll) {   /* scroll 未建:保留 pending,不丢刷新 */
        g_iconRebuildPending = 1;
        crumbLog("rebuildIconList 出口 无scroll pending保留"); return;
    }
    if (g_iconRebuildBusy) { g_iconRebuildPending = 1; return; }   /* P3:忙时登记,完工补跑不吞 */
    if (!dataTryLock()) {
        g_iconRebuildPending = 1;
        if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
            if (K("NSObject"))   /* 排队前取消旧 retry 防堆积 */
                ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                    K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                    g_actionTarget, S("doIconRebuildRetry:"), NULL);
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doIconRebuildRetry:"), NULL, 0.25);
        }
        return;
    }
    g_iconRebuildBusy = 1;
    g_rowChunkGen++; g_rowChunkCur = g_rowChunkEnd = 0;   /* 4.5 取消上一批分帧建行 */
    if (g_packView == 2) {
        if (g_skipScanOnce) g_skipScanOnce = 0;   /* 4.5 调用方刚扫过 */
        else scanIconsGrid();                    /* 详情只扫当前包, 不读DB/manifest/全部包 */
    } else if (g_packView == 1) {
        /* 2.4 返回包列表轻量更新: 用已缓存包数据, 不全量重扫/解析(返回卡死根因) */
        if (g_packN == 0) { iconsDirPath(); packsScan(); }
    } else if (g_skipScanOnce) {
        g_skipScanOnce = 0;   /* 4.5 onListToggle 已扫+解析，不再重复一遍（卡顿源） */
    } else {
        loadDbEntries();
        mapLoad();
        scanIcons();
        loadManifest(-1);
    }

    gridResetPool();
    for (int i = 0; i < 32; i++) { gPackSubLabel[i] = NULL; gPackCard[i] = NULL; }
    for (;;) {                              /* 清空旧行 */
        id_t subs = m0(g_iconScroll, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        if (n == 0) break;
        v0(atIndex(subs, n - 1), "removeFromSuperview");
    }

    CGRect_t sb = screenBounds();
    double pageW = sb.size.w;
    double y = 8.0;
    int matched = 0;

    /* 包内缩略图网格（2.7 六列紧凑 · cell 复用池 · 后台解码 · 淡入跟随）
       边距14/列距8,390宽格53.7;大屏格封顶60后边距居中摊开,
       tag 600000+iconIdx 与池复用契约不变(池容量见11 gridLayoutWindow注) */
    if (g_packView == 2) {
        gGridCols = 6;
        gGridGapC = 8.0; gGridSide = 14.0;
        gGridCell = (pageW - gGridSide * 2 - gGridGapC * (gGridCols - 1)) / gGridCols;
        if (gGridCell > 60.0) {
            gGridCell = 60.0;
            gGridSide = (pageW - gGridCell * gGridCols - gGridGapC * (gGridCols - 1)) / 2.0;
        }
        gGridYBase = 10.0;
        gGridRad = gGridCell * CE_ICON_RADIUS_RATIO;
        int total = g_iconN;
        gGridTotal = total;
        if (g_iconSummary) {
            char t[300];
            const char *pn = (g_innerPack >= 0 && g_innerPack < g_packN) ? g_packName[g_innerPack] : "图标包";
            snprintf(t, sizeof(t), "%s · 共 %d 张\n点缩略图绑定 ID；左上「返回」回到包列表", pn, total);
            v1(g_iconSummary, "setText:", ns(t));
        }
        int rows = total < 1 ? 1 : (total + gGridCols - 1) / gGridCols;
        double gridH = gGridYBase + rows * gGridCell + (rows - 1) * gGridGapC + 10.0;
        /* 网格整体白分组卡圆角18垫在图标下面(2.7酷安风) */
        {
            id_t frameCard = initFrame(C("UIView"), RECT(6, 0, pageW - 12, gridH));
            applyGlass(frameCard, 18.0, ceCard(), 0.08, 0, ceCard());
            roundView(frameCard, 18.0);
            { id_t fl = m0(frameCard, "layer");
              if (fl) { mD(fl, "setBorderWidth:", 0.5);
                        v1(fl, "setBorderColor:", m0(tinted(ceMuted(), 0.14), "CGColor")); } }
            addShadow(frameCard, 0.04, 8, 2);
            vBool(frameCard, "setUserInteractionEnabled:", 0);
            v1(g_iconScroll, "addSubview:", frameCard);
        }
        vSize(g_iconScroll, "setContentSize:", (CGSize_t){pageW, gridH});
        gGridActiveGen++;                    /* 旧解码请求作废 */
        vPoint(g_iconScroll, "setContentOffset:", (CGPoint_t){0, 0});
        gridLayoutWindow(g_gridEnterAnim);   /* 3.4 仅进网格淡入；刷新重建直接出图不闪 */
        g_gridEnterAnim = 0;
        /* 全包预取(低优先,不抢可见区):离开页面也继续解码入内存+磁盘缓存,
           重进秒显;旧版只解可见区且过期作废,每次重进从零转圈。
           主线程不再直解首行(全图同步解码冻进页动画),worker 完成即回主线程贴。 */
        { int pre = total < 240 ? total : 240;
          for (int i = 0; i < pre; i++)
              if (!gridCachedThumb(i)) decodeRequestPrio(i, 0); }
        decodeTimerEnsure();
        if (g_mfFixed) vBool(g_mfFixed, "setHidden:", 1);
        if (g_pagerFixed) vBool(g_pagerFixed, "setHidden:", 1);
        { CGRect_t sf = screenBounds(); double st = packScrollTop27(); vR(g_iconScroll, "setFrame:", RECT(0, st, sf.size.w, sf.size.h - st)); }
        g_iconRebuildBusy = 0; dataUnlock();
        if (g_iconRebuildPending) { g_iconRebuildPending = 0; rebuildIconList(); }
        return;
    }

    /* 管理图标包视图 pack.ui:包卡优先,危险操作收纳下方包管理分组 */
    if (g_packView == 1) {
        int userPacks = 0, userIcons = 0, totalIcons = 0;
        for (int i = 0; i < g_packN; i++) totalIcons += g_packIconN[i];
        for (int i = 0; i < g_packN; i++) {
            if (strEqNoCase(g_packName[i], BUILTIN_PACK_NAME)) continue;
            userPacks++;
            userIcons += g_packIconN[i];
        }
        loadDbEntries(); scanIcons(); loadManifest(-1); mapLoad();
        int clearable = mapClearableCount();
        int backupN = mapBackupCount();
        if (g_packN == 0) {
            id_t tip = initFrame(C("UILabel"), RECT(12, y + 8, pageW - 24, 60));
            v1(tip, "setText:", ns("还没有导入图标包。\n点上方的「导入图标 / ZIP」选一个 zip 包，可以反复导入多个，互不覆盖。"));
            v1Long(tip, "setNumberOfLines:", 0);
            v1(tip, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.06));
            v1(tip, "setTextColor:", ceMuted());
            v1(g_iconScroll, "addSubview:", tip);
            y += 76;
        }
        if (g_packN > 0) {
            /* 2.7 顶部横滑话题卡:当前包自动滚入视野,下方包管理行承接写入/删除 */
            packSectionHeader(pageW, y, "图标包", "点卡切换 · 再点进网格");
            y += 26;
            id_t hscroll = initFrame(C("UIScrollView"), RECT(0, y, pageW, PACK_TOPIC_H + 12));
            v1(hscroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            vBool(hscroll, "setOpaque:", 0);
            vBool(hscroll, "setShowsHorizontalScrollIndicator:", 0);
            vBool(hscroll, "setShowsVerticalScrollIndicator:", 0);
            vBool(hscroll, "setDirectionalLockEnabled:", 1);
            v1(g_iconScroll, "addSubview:", hscroll);
            double topicStep = PACK_TOPIC_W + 10.0;
            double topicW = 12.0 + g_packN * topicStep - 10.0 + 12.0;
            for (int i = 0; i < g_packN; i++)
                addPackTopicCard(hscroll, 12.0 + i * topicStep, 6, i);
            vSize(hscroll, "setContentSize:", (CGSize_t){topicW, PACK_TOPIC_H + 12});
            if (g_curPack > 0 && g_curPack < g_packN) {
                double off = 12.0 + g_curPack * topicStep - 12.0;
                double maxOff = topicW - pageW; if (maxOff < 0) maxOff = 0;
                if (off > maxOff) off = maxOff;
                vPoint(hscroll, "setContentOffset:", (CGPoint_t){off, 0});
            }
            y += PACK_TOPIC_H + 12 + 12;
            packSectionHeader(pageW, y, "包管理", "写入ID / 删除");
            y += 26;
            for (int i = 0; i < g_packN; i++) { addPackRow(pageW, y, i); y += PACK_MANAGE_H + 8.0; }
        }
        if (userPacks > 0 || clearable > 0 || backupN > 0) {
            y += 8;
            packSectionHeader(pageW, y, "清理", NULL);
            y += 26;
            if (userPacks > 0) {
                char ct[180];
                snprintf(ct, sizeof(ct), "清空导入的图标包（%d 个 / %d 张）", userPacks, userIcons);
                id_t clrB = btnDanger(ct, RECT(12, y, pageW - 24, 36), 13.0);
                if (g_actionTarget && respondsTo(g_actionTarget, "doClearAllPacks"))
                    vTarget(clrB, "addTarget:action:forControlEvents:", g_actionTarget, S("doClearAllPacks"), BTN_EVENT_TOUCH_UP);
                v1(g_iconScroll, "addSubview:", clrB);
                y += 44;
            }
            if (clearable > 0) {
                char bt[160];
                snprintf(bt, sizeof(bt), "清空所有图标包 ID 绑定（%d 条，只清绑定不删包）", clearable);
                id_t ub = btnDanger(bt, RECT(12, y, pageW - 24, 36), 13.0);
                if (g_actionTarget && respondsTo(g_actionTarget, "doClearAllBindings"))
                    vTarget(ub, "addTarget:action:forControlEvents:", g_actionTarget, S("doClearAllBindings"), BTN_EVENT_TOUCH_UP);
                v1(g_iconScroll, "addSubview:", ub);
                y += 44;
            }
            if (backupN > 0) {
                char rt[160];
                snprintf(rt, sizeof(rt), "恢复图标 ID 绑定（备份 %d 条）", backupN);
                id_t rb = btnGhost(rt, RECT(12, y, pageW - 24, 36), 13.0);
                if (g_actionTarget && respondsTo(g_actionTarget, "doRestoreBindings"))
                    vTarget(rb, "addTarget:action:forControlEvents:", g_actionTarget, S("doRestoreBindings"), BTN_EVENT_TOUCH_UP);
                v1(g_iconScroll, "addSubview:", rb);
                y += 44;
            }
            id_t note = initFrame(C("UILabel"), RECT(12, y, pageW - 24, 18));
            v1(note, "setText:", ns("内置素材包保留 · 清空绑定不删包"));
            v1(note, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.06));
            v1(note, "setTextColor:", ceMuted());
            v1(g_iconScroll, "addSubview:", note);
            y += 26;
        }
        vSize(g_iconScroll, "setContentSize:", (CGSize_t){pageW, y + 16});
        if (g_iconSummary) {
            char t[300];
            snprintf(t, sizeof(t),
                     "%d 个包 · 共 %d 张 · 当前 %s\n点包卡切换当前包",
                     g_packN, totalIcons,
                     g_scopeAll ? "全部包" : (g_curPack >= 0 && g_curPack < g_packN ? g_packName[g_curPack] : "（未选）"));
            v1(g_iconSummary, "setText:", ns(t));
        }
        if (g_mfFixed) vBool(g_mfFixed, "setHidden:", 1);
        if (g_pagerFixed) vBool(g_pagerFixed, "setHidden:", 1);
        { CGRect_t sf = screenBounds(); double st = packScrollTop27(); vR(g_iconScroll, "setFrame:", RECT(0, st, sf.size.w, sf.size.h - st)); }
        g_iconRebuildBusy = 0; dataUnlock();
        if (g_iconRebuildPending) { g_iconRebuildPending = 0; rebuildIconList(); }
        return;
    }

    int src = 0;                            /* 1=数据库 2=图标包manifest 3=只有图标 4=空 */
    g_rowMode = 1;

    /* ID 显示范围：只当前包只列当前包清单里的 ID，全部包才检索所有包；
       数据库整库不再无条件铺出来（图标张数与 ID 条数分开计） */
    if (g_mfN > 0) src = 2;
    else if (g_iconN > 0) src = 3;
    else src = 4;
    int mfNotInDb = 0, mfBidN = 0;
    for (int i = 0; i < g_mfN; i++) if (g_mfBid[i][0]) {
        mfBidN++;
        if (!dbHasBidRegion(g_mfBid[i], g_mfRegion[i])) mfNotInDb++;
    }
    int mfInDb = mfBidN - mfNotInDb;   /* 口径:清单带ID条数=已入库+未入库 mf.count */

    /* 顶部提示 */
    const char *hint = NULL;
    if (src == 2) hint = "下面按当前范围的图标包清单列出 ID。\n点一张卡就能挑图标绑定，长按取消绑定，原图标包不会被改动。";
    else if (src == 3) hint = "当前包内没有 ID（纯素材包）。切到带 ID 的包，或打开「全部包」检索所有图标包的 ID。";
    else if (src == 4) hint = "还没有图标，数据库也空。\n先点「导入图标 / ZIP」，再在查ID页导入名单入库。";
    if (src == 2 && mfNotInDb > 0) {
        /* 固定区：提示+入库按钮钉在顶部栏下方，翻页和滚动都不动，列表从其下方开始 */
        id_t host = m0(g_iconScroll, "superview");
        if (host && (!g_mfFixed || m0(g_mfFixed,"superview")!=host)) { /* build387 固定区认新宿主 */
            g_mfFixed = initFrame(C("UIView"), RECT(0, PACK_MF_FIXED_Y27, pageW, PACK_MF_FIXED_H27));
            v1(g_mfFixed, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            v1(host, "addSubview:", g_mfFixed);
        }
        if (host && g_mfFixed && m0(g_mfFixed,"superview")==host) {
            vR(g_mfFixed, "setFrame:", RECT(0, PACK_MF_FIXED_Y27, pageW, PACK_MF_FIXED_H27));
            for (;;) {
                id_t subs = m0(g_mfFixed, "subviews");
                unsigned long n = subs ? countOf(subs) : 0;
                if (n == 0) break;
                v0(atIndex(subs, n - 1), "removeFromSuperview");
            }
            vBool(g_mfFixed, "setHidden:", 0);
            id_t tip = initFrame(C("UILabel"), RECT(12, 0, pageW - 24, 34));
            v1(tip, "setText:", ns(hint));
            v1Long(tip, "setNumberOfLines:", 2);
            v1(tip, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.06));
            v1(tip, "setTextColor:", ceMuted());
            v1(g_mfFixed, "addSubview:", tip);
            char bt[120];
            snprintf(bt, sizeof(bt), "把清单里未入库的 %d 个 ID 加进数据库", mfNotInDb);
            id_t b = btnPrimary(bt, RECT(12, 40, pageW - 24, 36), 13.5);
            v1Long(b, "setTag:", 0);
            if (g_actionTarget && respondsTo(g_actionTarget, "doMfCommit"))
                vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doMfCommit"), BTN_EVENT_TOUCH_UP);
            v1(g_mfFixed, "addSubview:", b);
            { CGRect_t sf = screenBounds(); vR(g_iconScroll, "setFrame:", RECT(0, PACK_MF_SCROLL27, sf.size.w, sf.size.h - PACK_MF_SCROLL27)); }
        }
    } else {
        if (g_mfFixed) vBool(g_mfFixed, "setHidden:", 1);
        if (g_pagerFixed) vBool(g_pagerFixed, "setHidden:", 1);
        { CGRect_t sf = screenBounds(); double st = packScrollTop27(); vR(g_iconScroll, "setFrame:", RECT(0, st, sf.size.w, sf.size.h - st)); }
        if (hint) {
            id_t tip = initFrame(C("UILabel"), RECT(12, y, pageW - 24, 40));
            v1(tip, "setText:", ns(hint));
            v1Long(tip, "setNumberOfLines:", 2);
            v1(tip, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.06));
            v1(tip, "setTextColor:", ceMuted());
            v1(g_iconScroll, "addSubview:", tip);
            y += 46;
        }
    }

    /* 总条数 / 页数 */

    /* 没搜索时：库里没有 App，就用图标包自带的 manifest 兜底列出来（照样能逐条绑定） */
    if (src == 1 && g_dbN == 0 && g_mfN > 0) src = 2;

    /* 搜索：① 库（主页联网查到并入库的 App）② 图标包 manifest ③ 图标文件名 */
    g_hitN = 0;
    if (g_search[0]) {
        if (g_dbN == 0) loadDbEntries();
        for (int i = 0; i < g_dbN && g_hitN < MAX_HIT; i++) {
            int inScope = 0;
            for (int j = 0; j < g_mfN; j++) if (eqNoCaseN(g_mfBid[j], g_dbBid[i], strlen(g_dbBid[i]) + 1)) { inScope = 1; break; }
            if (!inScope) continue;   /* 搜索也只检索当前范围（只当前包/全部包）的 ID */
            if (containsNoCase(g_dbBid[i], g_search) || containsNoCase(g_dbName[i], g_search)) {
                g_hitKind[g_hitN] = 1;
                g_hitIdx[g_hitN] = i;
                g_hitN++;
            }
        }
        int dbOnly = g_hitN;
        for (int i = 0; i < g_mfN && g_hitN < MAX_HIT; i++) {
            if (!containsNoCase(g_mfBid[i], g_search) && !containsNoCase(g_mfName[i], g_search)) continue;
            int dup = 0;
            for (int j = 0; j < dbOnly; j++)
                if (eqNoCaseN(g_dbBid[g_hitIdx[j]], g_mfBid[i], strlen(g_mfBid[i]) + 1)) { dup = 1; break; }
            if (dup) continue;
            g_hitKind[g_hitN] = 3;
            g_hitIdx[g_hitN] = i;
            g_hitN++;
        }
        for (int i = 0; i < g_iconN && g_hitN < MAX_HIT; i++) {
            if (!containsNoCase(g_iconName[i], g_search)) continue;
            g_hitKind[g_hitN] = 2;
            g_hitIdx[g_hitN] = i;
            g_hitN++;
        }
        src = 5;
    }

    int total = 0;
    if (src == 1) total = g_dbN;
    else if (src == 2) total = g_mfN;
    else if (src == 5) total = g_hitN;
    int pages = total > 0 ? (total + ICON_PAGE_SIZE - 1) / ICON_PAGE_SIZE : 1;
    if (g_page >= pages) g_page = pages - 1;
    if (g_page < 0) g_page = 0;

    /* 全量统计匹配数（不受当前页限制） */
    for (int i = 0; i < total; i++) {
        const char *ic = NULL;
        if (src == 1) ic = iconForBid(g_dbBid[i], g_dbName[i]);
        else if (src == 2) ic = manifestIconFor(g_mfBid[i], g_mfName[i]);
        else if (src == 5) {
            int di = g_hitIdx[i];
            if (g_hitKind[i] == 1) ic = iconForBid(g_dbBid[di], g_dbName[di]);
            else if (g_hitKind[i] == 3) ic = manifestIconFor(g_mfBid[di], g_mfName[di]);
            else ic = g_iconPath[di];
        }
        if (ic) matched++;
    }

    /* 分页条固定：上一页/下一页钉在固定区下方，翻页滚动都不动 */
    if (pages > 1) {
        double pagerY = packPagerY27(src == 2 && mfNotInDb > 0);
        id_t host = m0(g_iconScroll, "superview");
        if (host && (!g_pagerFixed || m0(g_pagerFixed,"superview")!=host)) { /* build387 */
            g_pagerFixed = initFrame(C("UIView"), RECT(0, pagerY, pageW, PACK_PAGER_H27));
            v1(g_pagerFixed, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            v1(host, "addSubview:", g_pagerFixed);
        }
        if (host && g_pagerFixed && m0(g_pagerFixed,"superview")==host) {
            vR(g_pagerFixed, "setFrame:", RECT(0, pagerY, pageW, PACK_PAGER_H27));
            for (;;) {
                id_t subs = m0(g_pagerFixed, "subviews");
                unsigned long n = subs ? countOf(subs) : 0;
                if (n == 0) break;
                v0(atIndex(subs, n - 1), "removeFromSuperview");
            }
            vBool(g_pagerFixed, "setHidden:", 0);
            char pt[80];
            snprintf(pt, sizeof(pt), "%d / %d 页 · 共 %d 条", g_page + 1, pages, total);
            id_t prev = btnOutline("上一页", RECT(12, 3, 72, 32), 13.0);
            vBool(prev, "setEnabled:", g_page > 0);
            mD(prev, "setAlpha:", g_page > 0 ? 1.0 : 0.45);
            if (g_actionTarget && respondsTo(g_actionTarget, "doPrevPage"))
                vTarget(prev, "addTarget:action:forControlEvents:", g_actionTarget, S("doPrevPage"), BTN_EVENT_TOUCH_UP);
            v1(g_pagerFixed, "addSubview:", prev);
            id_t next = btnOutline("下一页", RECT(pageW - 12 - 72, 3, 72, 32), 13.0);
            vBool(next, "setEnabled:", g_page + 1 < pages);
            mD(next, "setAlpha:", g_page + 1 < pages ? 1.0 : 0.45);
            if (g_actionTarget && respondsTo(g_actionTarget, "doNextPage"))
                vTarget(next, "addTarget:action:forControlEvents:", g_actionTarget, S("doNextPage"), BTN_EVENT_TOUCH_UP);
            v1(g_pagerFixed, "addSubview:", next);
            id_t pgl = initFrame(C("UILabel"), RECT(92, 9, pageW - 184, 20));
            v1(pgl, "setText:", ns(pt));
            v1(pgl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.2));
            v1(pgl, "setTextColor:", ceMuted());
            v1Long(pgl, "setTextAlignment:", 1);
            v1(g_pagerFixed, "addSubview:", pgl);
            { CGRect_t sf = screenBounds(); double st = pagerY + PACK_PAGER_H27; vR(g_iconScroll, "setFrame:", RECT(0, st, sf.size.w, sf.size.h - st)); }
        }
    } else if (g_pagerFixed) {
        vBool(g_pagerFixed, "setHidden:", 1);
    }

    int start = g_page * ICON_PAGE_SIZE;
    int end = start + ICON_PAGE_SIZE;
    if (end > total) end = total;

    if (src == 2) g_rowMode = 3;
    /* 4.5 分帧：首屏先建 18 格(六列三行)让转场立刻播，剩余定时器逐帧补 */
    g_rowChunkSrc = src; g_rowChunkCur = start; g_rowChunkEnd = end;
    g_rowChunkY = y; g_rowChunkW = pageW; g_rowChunkCol = 0;
    buildRowChunk(18);
    if (g_rowChunkCur < g_rowChunkEnd) rowChunkEnsureTimer();
    y += (double)((end - start + ICON_GRID_COLS - 1) / ICON_GRID_COLS) * ICON_GRID_PITCH;   /* 网格行推进,底部卡滚得到 */
    /* src==3：图标包只是素材库，不铺成列表；等 App 入库后再按 App 列 */
    vSize(g_iconScroll, "setContentSize:", (CGSize_t){pageW, y + 12});

    if (g_iconSummary) {
        char t[320];
        if (src == 5) {
            if (g_hitN == 0)
                snprintf(t, sizeof(t),
                         "「%s」：库里 %d 条 · 图标包 %d 张，都没对上\n回主页查这个 App 并入库，或用「导入图标/ZIP」补一套图标",
                         g_search, g_dbN, g_iconN);
            else
                snprintf(t, sizeof(t),
                         "「%s」：找到 %d 条，其中 %d 条有图标（库 %d 条 · 图标包 %d 张）\n没图标的点那张卡，从图标包里挑一张",
                         g_search, g_hitN, matched, g_dbN, g_iconN);
        } else if (src == 1)
            snprintf(t, sizeof(t), "已匹配 %d / 共 %d · 图标包 %d 张 · 第 %d/%d 页\nBundle ID 或文件名一致就自动匹配，不一致的点那张卡手动绑定",
                     matched, g_dbN, g_iconN, g_page + 1, pages);
        else if (src == 2)
            snprintf(t, sizeof(t), "%s · 清单 ID %d 条（已入库 %d · 未入库 %d）· 已匹配图标 %d 条 · 第 %d/%d 页\n%s",
                     g_scopeAll ? "全部包" : (g_curPack >= 0 && g_curPack < g_packN ? g_packName[g_curPack] : "当前包"),
                     mfBidN, mfInDb, mfNotInDb, matched, g_page + 1, pages,
                     mfNotInDb > 0 ? "点下方按钮把未入库 ID 加进数据库，点任意一张卡即可挑图标绑定（原包不动）"
                                   : "清单 ID 已全部入库，点任意一张卡即可挑图标绑定（原包不动）");
        else if (src == 3)
            snprintf(t, sizeof(t), "%s · ID 共 0 条 · 图标 %d 张\n当前包是纯素材包，没有 ID；打开「全部包」可检索所有包的 ID",
                     g_scopeAll ? "全部包" : (g_curPack >= 0 && g_curPack < g_packN ? g_packName[g_curPack] : "当前包"), g_iconN);
        else
            snprintf(t, sizeof(t), "已匹配 0 / 共 0 · 还没有图标\n点「导入图标 / ZIP」直接选 zip 包或图片");
        v1(g_iconSummary, "setText:", ns(t));
    }
    traceNum("STEP icons.list.src=", src);
    traceNum("STEP icons.list.db=", g_dbN);
    traceNum("STEP icons.list.mf=", g_mfN);
    traceNum("STEP icons.list.icons=", g_iconN);
    g_iconRebuildBusy = 0; dataUnlock();
    if (g_iconRebuildPending) { g_iconRebuildPending = 0; rebuildIconList(); }
}

/* 搜索门控：仅在「图标包 ID 显示」视图（g_packView==0）打开后可搜索；
   未打开时输入框禁用、占位红字，搜索按钮置灰。 */
static void refreshSearchGate(void) {
    int open = (g_packView == 0);
    if (g_searchField) {
        vBool(g_searchField, "setEnabled:", open);
        /* 没开 ID 显示：搜索框红字加粗提示先开右上方开关 */
        id_t ph = ns(open ? "搜索 App 名 / Bundle ID" : "打开 ID 显示后可搜索");
        id_t col = open ? ceMuted() : ceRed();
        id_t fnt = mDD(K("UIFont"), "systemFontOfSize:weight:", open ? 14.0 : 13.0, open ? 0.05 : 0.55);
        id_t keys[2] = { ns("NSForegroundColorAttributeName"), ns("NSFontAttributeName") };
        id_t vals[2] = { col, fnt };
        id_t attr = ((id_t(*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
            K("NSDictionary"), S("dictionaryWithObjects:forKeys:"),
            arrOf(vals, 2), arrOf(keys, 2));
        id_t asp = ((id_t(*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
            m0(K("NSAttributedString"), "alloc"), S("initWithString:attributes:"), ph, attr);
        v1(g_searchField, "setAttributedPlaceholder:", asp);
        if (asp) v0(asp, "release");   /* setter 已持有 */
    }
    if (g_searchBtn) {
        vBool(g_searchBtn, "setEnabled:", open);
        mCN(g_searchBtn, "setTitleColor:forState:",
            open ? ceInk() : tinted(ceMuted(), 0.75), 0);
    }
}

/* manifest 里的 Bundle ID 一键写入数据库 */
static void onSearch(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点搜索/键盘搜索键先收键盘 */
    if (!g_searchField) return;
    if (g_packView != 0) {
        showNotice("请先打开 ID 显示", "搜索前请先打开上方「图标包 ID 显示」开关，打开后即可按 App 名或 Bundle ID 检索。", 2);
        return;
    }
    id_t ts = m0(g_searchField, "text");
    const char *raw = ts ? utf8(ts) : NULL;
    snprintf(g_search, sizeof(g_search), "%s", raw ? raw : "");
    while (g_search[0] == ' ') memmove(g_search, g_search + 1, strlen(g_search));
    size_t sl = strlen(g_search);
    while (sl > 0 && g_search[sl - 1] == ' ') g_search[--sl] = 0;
    g_page = 0;
    traceNum("STEP icons.search.len=", (int)sl);
    g_skipScanOnce = 1;
    rebuildIconList();
}

static void onPrevPage(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_page > 0) { g_page--; g_skipScanOnce = 1; rebuildIconList(); animePageTransition(g_iconScroll, 0); }
}

static void onNextPage(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    int before = g_page; g_page++;
    g_skipScanOnce = 1;
    rebuildIconList();          /* 越界会在重建里被压回最后一页 */
    if (g_page != before) animePageTransition(g_iconScroll, 1);
}

/* 入库结果实数:新增/已存在跳过/失败及原因/库内总数/还剩未入库。
   旧口径把本次新增数 distinct 误标「已入库 n 条」,且无点号 ID 经
   TSV 解析被静默丢弃 distinct=0 按钮永远剩 N。现清单 bid 已确定,
   直写 upsert 不走 TSV 猜列,无点号合法 ID 照常入库。mf.commit */
typedef struct {
    int total, added, skipped, failed, dbTotal, remain;
    char failWhy[360];
} MfCommitResult;
static int commitManifestToDbEx(MfCommitResult *res) {
    memset(res, 0, sizeof(*res));
    if (g_mfN == 0) return 0;
    storeEnsureOpen();
    if (!storeReady()) {
        snprintf(res->failWhy, sizeof(res->failWhy), "数据库打不开：%s",
                 g_storeErr[0] ? g_storeErr : "仓储不可用");
        return -1;
    }
    loadDbEntries();   /* 入口先刷新库内清单,判重计数不吃旧 g_dbN */
    if (ids_store_begin(g_store) != 0) {
        snprintf(res->failWhy, sizeof(res->failWhy), "数据库事务开启失败");
        return -1;
    }
    int bad = 0;
    for (int i = 0; i < g_mfN && !bad; i++) {
        if (!g_mfBid[i][0]) continue;
        res->total++;
        if (!bidValidLoose(g_mfBid[i])) {
            res->failed++;
            size_t w = strlen(res->failWhy);
            if (w < sizeof(res->failWhy) - 60)
                snprintf(res->failWhy + w, sizeof(res->failWhy) - w,
                         "%s%s（ID 格式不合法）", w ? "、" : "", g_mfBid[i]);
            continue;
        }
        if (dbHasBidRegion(g_mfBid[i], g_mfRegion[i])) { res->skipped++; continue; }
        /* 本批内同 bid+同区重复:前一条刚写未进 g_db 缓存,查 DB 本体 */
        if (ids_id_exists(g_store, g_mfBid[i], g_mfRegion[i])) { res->skipped++; continue; }
        const char *nm2 = mfRowName(g_mfName[i], g_mfBid[i]);
        IDSIdEntry e; memset(&e, 0, sizeof(e));
        e.bundle_id = g_mfBid[i]; e.region = g_mfRegion[i];
        e.input_name = nm2; e.store_name = nm2;
        e.developer = ""; e.version = ""; e.score = -1; e.source = "图标包";
        if (ids_id_upsert(g_store, &e) != 0 ||
            !ids_id_exists(g_store, g_mfBid[i], g_mfRegion[i])) bad = 1;
        else res->added++;
    }
    if (bad || ids_store_commit(g_store) != 0) {
        ids_store_rollback(g_store);
        res->added = 0;
        snprintf(res->failWhy, sizeof(res->failWhy),
                 "写入数据库失败，已回滚，本次一条未加");
        return -1;
    }
    storeExportIdSnapshot();
    loadDbEntries();
    res->dbTotal = (int)ids_id_count(g_store);
    for (int i = 0; i < g_mfN; i++)
        if (g_mfBid[i][0] && !dbHasBidRegion(g_mfBid[i], g_mfRegion[i]))
            res->remain++;
    return res->added;
}
static int commitManifestToDb(void) {
    MfCommitResult r;
    return commitManifestToDbEx(&r);
}

static void closeMfAsk(void);
static void showPackWriteAsk(void);

/* 当前包 manifest 里，ID 未入库 或 本地原生图标缓存缺失 的条目数（增量重写依据） */
static int packMissingCount(void) {
    loadDbEntries();
    int miss = 0;
    for (int i = 0; i < g_mfN; i++) {
        if (!g_mfBid[i][0]) continue;
        char p[MAX_PATH]; iconCachePath(g_mfBid[i], p, sizeof(p));
        int iconMiss = !fileOk(p);
        int idMiss = !dbHasBidRegion(g_mfBid[i], g_mfRegion[i]);
        if (iconMiss || idMiss) miss++;
    }
    return miss;
}

/* 实际写入：先校验后副作用。旧版先置 useRaw/写标记/切当前包再解析,
   解析出 0 条或入库失败时半截状态全留着。现:包存在/目录可写/仓储可用/
   清单有合法 ID 全部验过才动任何持久状态;任一步失败恢复原状态、
   不留标记(原本就有的标记不动)。probe 的 loadManifest 会改 g_mf*
   全局,失败路径靠 rebuildIconList 按恢复后的范围重装,不冒充无痕。 */
static void doPackWriteCommit(int idx) {
    if (idx < 0 || idx >= g_packN) return;
    char raw[MAX_PATH];
    snprintf(raw, sizeof(raw), "%s", g_packRawPath[idx]);
    if (!raw[0] || !dirExists(raw)) {
        showNotice("写入失败", "该图标包的原始目录不存在，无法写入 ID 库，未做任何改动。", 0);
        return;
    }
    char mk[MAX_PATH];
    snprintf(mk, sizeof(mk), "%s/.idicon-written", raw);
    int markerExisted = fileOk(mk);
    if (!markerExisted && access(raw, 2 /*W_OK*/) != 0) {
        showNotice("写入失败", "该图标包目录不可写，无法写入 ID 库，未做任何改动。", 0);
        return;
    }
    storeEnsureOpen();
    if (!storeReady()) {
        showNotice("写入失败", "本地数据库仓储不可用，未写入，未做任何改动。", 0);
        return;
    }
    /* 保存原状态,probe/失败时恢复 */
    int prevCur = g_curPack, prevScope = g_scopeAll, prevSupp = g_mfSuppressed;
    int prevUseRaw = g_packUseRaw[idx];
    char prevPath[MAX_PATH], prevCurRaw[MAX_PATH];
    snprintf(prevPath, sizeof(prevPath), "%s", g_packPath[idx]);
    snprintf(prevCurRaw, sizeof(prevCurRaw), "%s",
             (prevCur >= 0 && prevCur < g_packN) ? g_packRawPath[prevCur] : "");
    /* probe:只解析清单验合法 ID,不置 useRaw/不写标记/不切当前包。
       suppressed 临时放开才看得到清单,失败即恢复。 */
    g_mfSuppressed = 0;
    loadManifest(idx);
    /* packsScan 可能重排下标:按 raw 路径找回本包,找不到按失败处理 */
    if (idx >= g_packN || strcmp(g_packRawPath[idx], raw) != 0) {
        int found = -1;
        for (int i = 0; i < g_packN; i++)
            if (!strcmp(g_packRawPath[i], raw)) { found = i; break; }
        if (found < 0) {
            g_curPack = prevCur; g_scopeAll = prevScope; g_mfSuppressed = prevSupp;
            showNotice("写入失败", "图标包列表已变化，未写入，未做任何改动。", 0);
            rebuildIconList();
            return;
        }
        idx = found;
        prevUseRaw = g_packUseRaw[idx];
        snprintf(prevPath, sizeof(prevPath), "%s", g_packPath[idx]);
    }
    if (prevCurRaw[0] && (prevCur < 0 || prevCur >= g_packN ||
        strcmp(g_packRawPath[prevCur], prevCurRaw) != 0)) {
        prevCur = -1;   /* 原当前包也按路径找回,恢复不指错包 */
        for (int i = 0; i < g_packN; i++)
            if (!strcmp(g_packRawPath[i], prevCurRaw)) { prevCur = i; break; }
    }
    int validN = 0;
    for (int i = 0; i < g_mfN; i++)
        if (g_mfBid[i][0] && bidValidLoose(g_mfBid[i])) validN++;
    if (validN == 0) {
        g_curPack = prevCur; g_scopeAll = prevScope; g_mfSuppressed = prevSupp;
        showNotice("未解析出应用 ID", "该原始包的清单里没有可用的 Bundle ID，无法写入 ID 库，未做任何改动。", 2);
        rebuildIconList();
        return;
    }
    /* 校验全过,才开始副作用:标记文件先写并验成功,失败回滚内存状态 */
    if (!markerExisted) {
        int mfd = open(mk, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        int ok = mfd >= 0 && write(mfd, "1", 1) == 1;
        if (mfd >= 0 && close(mfd) != 0) ok = 0;
        if (!ok) {
            unlink(mk);
            g_curPack = prevCur; g_scopeAll = prevScope; g_mfSuppressed = prevSupp;
            showNotice("写入失败", "写入标记文件失败，未写入 ID 库，未做任何改动。", 0);
            rebuildIconList();
            return;
        }
    }
    g_packUseRaw[idx] = 1;
    snprintf(g_packPath[idx], sizeof(g_packPath[0]), "%s", raw);
    g_curPack = idx;
    g_scopeAll = 0;
    g_mfSuppressed = 0;
    scanIcons();
    g_curPack = idx;   /* packsScan 会按上次使用包重置,这里重新锁定 */
    g_scopeAll = 0;
    loadManifest(idx);
    MfCommitResult cr;
    int n = (g_mfN > 0) ? commitManifestToDbEx(&cr) : -1;
    if (n < 0) {
        /* 入库事务已在 commit 内回滚;这里回滚标记与指向状态 */
        if (!markerExisted) unlink(mk);
        g_packUseRaw[idx] = prevUseRaw;
        snprintf(g_packPath[idx], sizeof(g_packPath[0]), "%s", prevPath);
        g_curPack = prevCur; g_scopeAll = prevScope; g_mfSuppressed = prevSupp;
        char body[500];
        snprintf(body, sizeof(body), "%s\n未写入 ID 库，图标包状态已恢复原样。",
                 (g_mfN > 0 && cr.failWhy[0]) ? cr.failWhy : "清单解析结果已变化");
        showNotice("写入失败", body, 0);
        rebuildIconList();
        return;
    }
    loadDbEntries();
    if (n > 0) rebuildHomeList();
    traceNum("STEP pack.writeid.committed=", n);
    g_repairRetryN = 0;
    g_packRepairActive = 1;          /* 下载完成后在主线程做包级缺失比对，弹成功/失败反馈 */
    startFetchWithProgress();
    refreshPackButtons(0);
    rebuildIconList();
}

static volatile int g_mfCommitBusy;   /* 防连点:处理中按钮禁用+转圈 mf.commit */
static void onMfCommitRun(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_mfSuppressed = 0;
    loadManifest(-1);
    if (g_mfN == 0) {
        g_mfCommitBusy = 0;
        showNotice("没解析出 ID", "图标包的清单里没解析出 Bundle ID，没有可入库的条目。", 2);
        rebuildIconList();
        return;
    }
    MfCommitResult r;
    int n = commitManifestToDbEx(&r);
    g_mfCommitBusy = 0;
    traceNum("STEP mf.committed=", n);
    rebuildHomeList();
    rebuildIconList();   /* 按钮计数同步刷新:未入库0时按钮消失,摘要显已全部入库 */
    char body[760];
    if (n < 0) {
        snprintf(body, sizeof(body), "%s\n清单共 %d 条带 ID，本次未新增。",
                 r.failWhy[0] ? r.failWhy : "写入失败", r.total);
        showNotice("入库失败", body, 0);
        return;
    }
    snprintf(body, sizeof(body),
             "清单共 %d 条带 ID\n本次新增 %d 条 · 已存在跳过 %d 条 · 失败 %d 条%s%s\n"
             "数据库内共 %d 条 · 清单还剩未入库 %d 条",
             r.total, r.added, r.skipped, r.failed,
             r.failed && r.failWhy[0] ? "：" : "",
             r.failed ? r.failWhy : "", r.dbTotal, r.remain);
    showNotice(r.failed ? "入库完成（部分失败）" :
               (r.added ? "入库完成" : "已全部在库"),
               body, r.failed ? 2 : 1);
}
static void onMfCommit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!__sync_bool_compare_and_swap(&g_mfCommitBusy, 0, 1)) return;  /* 连点不重入 */
    trace("STEP mf.commit.enter");
    /* 点按立即处理中:禁用+文案+转圈,延一帧再干活让状态先上屏 */
    if (sender) {
        vBool(sender, "setEnabled:", 0);
        mCN(sender, "setTitle:forState:", ns("正在入库…"), 0);
        CGRect_t bf = frameOf(sender);
        id_t sp = initFrame(C("UIActivityIndicatorView"),
                            RECT(bf.size.w / 2.0 - 62, bf.size.h / 2.0 - 9, 18, 18));
        if (sp) {
            v1(sp, "setColor:", m0(K("UIColor"), "whiteColor"));
            ceSpinStart(sp);   /* RM 停转静态 */
            vBool(sp, "setUserInteractionEnabled:", 0);
            v1(sender, "addSubview:", sp);
        }
    }
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doMfCommitRun:"), NULL, 0.05);
    else onMfCommitRun(NULL, NULL, NULL);
}


/* 导出快照:装载(loadDbEntries/mapLoad/scanIcons/loadManifest 都会改
   g_db/g_map/g_icon/g_mf 全局)+深拷贝在主线程同步完成(见 14 doExportTo),
   主线程其它改全局入口与定时器无法在同步执行中插入,不再靠 dataLock
   (旧版后台持锁装载,但主线程绑定/删除/入库等入口不持锁,照样竞态)。
   worker 只读本快照写文件,不再读 g_db/g_map/g_icon 等全局与 g_exportsDir。 */
typedef struct {
    int dbN, mapN, iconN;
    char (*dbBid)[160]; char (*dbName)[72];
    char (*dbIcon)[MAX_PATH];   /* 持锁装载时 iconForBid 预计算,worker 只读 */
    char (*mapBid)[160]; char (*mapPath)[MAX_PATH];
    char (*iconName)[160]; char (*iconPath)[MAX_PATH];
    char exportsDir[MAX_PATH];   /* exportIconMap 兜底目录也快照,不读全局 */
} ExportSnap;
static void exportSnapFree(ExportSnap *sn) {
    if (!sn) return;
    free(sn->dbBid); free(sn->dbName); free(sn->dbIcon); free(sn->mapBid);
    free(sn->mapPath); free(sn->iconName); free(sn->iconPath); free(sn);
}
static ExportSnap *exportSnapTake(void) {   /* 仅主线程同步调用:装载后立即深拷贝 */
    ExportSnap *sn = (ExportSnap *)calloc(1, sizeof(ExportSnap));
    if (!sn) return NULL;
    sn->dbN = g_dbN < 0 ? 0 : (g_dbN > MAX_DB ? MAX_DB : g_dbN);
    sn->mapN = g_mapN < 0 ? 0 : (g_mapN > MAX_MAP_FWD ? MAX_MAP_FWD : g_mapN);
    sn->iconN = g_iconN < 0 ? 0 : (g_iconN > MAX_ICONS ? MAX_ICONS : g_iconN);
    sn->dbBid = malloc(sizeof(char[160]) * (size_t)(sn->dbN ? sn->dbN : 1));
    sn->dbName = malloc(sizeof(char[72]) * (size_t)(sn->dbN ? sn->dbN : 1));
    sn->dbIcon = malloc(sizeof(char[MAX_PATH]) * (size_t)(sn->dbN ? sn->dbN : 1));
    sn->mapBid = malloc(sizeof(char[160]) * (size_t)(sn->mapN ? sn->mapN : 1));
    sn->mapPath = malloc(sizeof(char[MAX_PATH]) * (size_t)(sn->mapN ? sn->mapN : 1));
    sn->iconName = malloc(sizeof(char[160]) * (size_t)(sn->iconN ? sn->iconN : 1));
    sn->iconPath = malloc(sizeof(char[MAX_PATH]) * (size_t)(sn->iconN ? sn->iconN : 1));
    if (!sn->dbBid || !sn->dbName || !sn->dbIcon || !sn->mapBid || !sn->mapPath ||
        !sn->iconName || !sn->iconPath) { exportSnapFree(sn); return NULL; }
    memcpy(sn->dbBid, g_dbBid, sizeof(char[160]) * (size_t)sn->dbN);
    memcpy(sn->dbName, g_dbName, sizeof(char[72]) * (size_t)sn->dbN);
    memcpy(sn->mapBid, g_mapBid, sizeof(char[160]) * (size_t)sn->mapN);
    memcpy(sn->mapPath, g_mapPath, sizeof(char[MAX_PATH]) * (size_t)sn->mapN);
    memcpy(sn->iconName, g_iconName, sizeof(char[160]) * (size_t)sn->iconN);
    memcpy(sn->iconPath, g_iconPath, sizeof(char[MAX_PATH]) * (size_t)sn->iconN);
    /* 选图等价:旧 snapIconForBid 自行复刻与 iconForBid 不等价
       (丢 manifest 自定义文件名映射、绑定取最旧、无 stem 找回、
       bid/App 名优先级交错)。改持锁期间逐条用原 iconForBid
       预计算路径存快照,worker 只读结果,不再复刻顺序。 */
    for (int i = 0; i < sn->dbN; i++) {
        const char *ic = iconForBid(sn->dbBid[i], sn->dbName[i]);
        snprintf(sn->dbIcon[i], MAX_PATH, "%s", ic ? ic : "");
    }
    snprintf(sn->exportsDir, sizeof(sn->exportsDir), "%s", g_exportsDir);
    if (!g_crcReady) crcInit();   /* 主线程预初始化,worker 只读 CRC 表 */
    return sn;
}
static int snapMapCountBid(ExportSnap *sn, const char *bid) {
    int n = 0;
    for (int i = 0; i < sn->mapN; i++) if (strEqNoCase(sn->mapBid[i], bid)) n++;
    return n;
}
static const char *snapMapGetAt(ExportSnap *sn, const char *bid, int k) {
    for (int i = 0; i < sn->mapN; i++)
        if (strEqNoCase(sn->mapBid[i], bid) && k-- == 0) return sn->mapPath[i];
    return NULL;
}
/* db 第 i 条的预计算图标路径(无则 NULL);map-only bid 走绑定收集,不经此路 */
static const char *snapDbIcon(ExportSnap *sn, int i) {
    if (i < 0 || i >= sn->dbN || !sn->dbIcon[i][0]) return NULL;
    return sn->dbIcon[i];
}

/* ceWriteAll 复用 02 模块定义(同语义),勿重复定义 */
/* 把文件名已经是 Bundle ID 的图标打成 zip（STORE，png 本身已压缩，不再二次压缩） */
static int writeIconsZip(ExportSnap *sn, const char *zipPath, char *message, size_t cap, int *outCount) {
    *outCount = 0;
    /* 单文件原子:写同目录临时件,校验后 rename 替换;失败只删临时件,
       旧 zip 原样保留(追加模式不毁旧成品)。CRC 表已在主线程快照时初始化。 */
    static volatile int zipTmpSeq;
    char tmpPath[MAX_PATH + 48];
    if (snprintf(tmpPath, sizeof(tmpPath), "%s.tmp%lu-%d", zipPath,
                 (unsigned long)pthread_self(),
                 __sync_add_and_fetch(&zipTmpSeq, 1)) >= (int)sizeof(tmpPath)) {
        snprintf(message, cap, "导出路径过长，导出取消"); return -1;
    }
    int fd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) { snprintf(message, cap, "无法创建 zip（exports 目录不可写）"); return -1; }

    int capN = sn->dbN + sn->mapN + 16; if (capN < 1200) capN = 1200; if (capN > 4000) capN = 4000;
    /* P3:原 static 数组并发导出会互踩,改堆分配随调用释放 */
    char (*nm)[180] = (char (*)[180])calloc(capN, sizeof(char[180]));
    unsigned *crcs = (unsigned *)calloc(capN, sizeof(unsigned));
    unsigned *sizes = (unsigned *)calloc(capN, sizeof(unsigned));
    unsigned *offs = (unsigned *)calloc(capN, sizeof(unsigned));
    unsigned *dts = (unsigned *)calloc(capN, sizeof(unsigned));
    unsigned *dds = (unsigned *)calloc(capN, sizeof(unsigned));
    char (*usedSrc)[MAX_PATH] = (char (*)[MAX_PATH])calloc(capN, sizeof(char[MAX_PATH]));
    char (*usedBid)[160] = (char (*)[160])calloc(capN, sizeof(char[160]));
    unsigned char *crcBuf = (unsigned char *)malloc(1 << 16);   /* 私有缓冲,不与全局 g_ioBuf 并发互踩 */
    if (!nm || !crcs || !sizes || !offs || !dts || !dds || !usedSrc || !usedBid || !crcBuf) {
        free(nm); free(crcs); free(sizes); free(offs); free(dts); free(dds);
        free(usedSrc); free(usedBid); free(crcBuf); close(fd); unlink(tmpPath);
        snprintf(message, cap, "内存不足，导出取消"); return -1;
    }
    int rec = 0, skippedNonPng = 0, skippedExtra = 0, skippedBadName = 0, writeErr = 0;
    unsigned offset = 0;
    unsigned char hdr[30];

    int seenSrc = 0;
    int seenBid = 0;
    for (int pass = 0; pass < 2 && rec < capN; pass++) {
        int tot = (pass == 0) ? sn->dbN : sn->mapN;
        for (int i = 0; i < tot && rec < capN; i++) {
            const char *bid = (pass == 0) ? sn->dbBid[i] : sn->mapBid[i];
            if (!bid || !bid[0]) continue;
            int dup = 0;
            for (int k = 0; k < seenBid; k++) if (strEqNoCase(usedBid[k], bid)) { dup = 1; break; }
            if (dup) continue;

            /* 收集该 ID 绑定的全部图标；未手动绑过则回退图标包内同名单张 */
            char srcList[20][MAX_PATH];
            int srcN = 0;
            int mc = snapMapCountBid(sn, bid);
            if (mc > 0) {
                for (int k = 0; k < mc && srcN < 20; k++) {
                    const char *p = snapMapGetAt(sn, bid, k);
                    if (!p || !fileOk(p)) continue;
                    int d = 0;
                    for (int q = 0; q < srcN; q++) if (strEqNoCase(srcList[q], p)) { d = 1; break; }
                    if (!d) snprintf(srcList[srcN++], MAX_PATH, "%s", p);
                }
            } else if (pass == 0) {
                const char *p = snapDbIcon(sn, i);
                if (p && fileOk(p)) { snprintf(srcList[0], MAX_PATH, "%s", p); srcN = 1; }
            }
            if (srcN == 0) continue;
            if (seenBid >= capN) break;   /* 写前查上限:旧版先写后钳,seen 可越界 */
            snprintf(usedBid[seenBid], sizeof(usedBid[0]), "%s", bid);
            seenBid++;

            for (int j = 0; j < srcN && rec < capN; j++) {
                const char *src = srcList[j];
                int sd = 0;
                for (int q = 0; q < seenSrc; q++) if (strEqNoCase(usedSrc[q], src)) { sd = 1; break; }
                if (sd) continue;
                if (seenSrc >= capN) break;
                snprintf(usedSrc[seenSrc], MAX_PATH, "%s", src);
                seenSrc++;

                const char *dot = strrchr(src, '.');
                const char *ext = dot ? dot + 1 : "png";
                if (!strEqNoCase(ext, "png") && !strEqNoCase(ext, "jpg") &&
                    !strEqNoCase(ext, "jpeg")) { skippedNonPng++; continue; }
                int badName = (bid[0] == '.');
                for (const char *q = bid; *q && !badName; q++) {
                    char c = *q;
                    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                          (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_')) badName = 1;
                    if (c == '.' && q[1] == '.') badName = 1;   /* ../ 穿越段 */
                }
                if (badName) { skippedBadName++; continue; }
                char entry[200];
                if (j == 0) snprintf(entry, sizeof(entry), "%s.%s", bid, ext);
                else snprintf(entry, sizeof(entry), "%s_%d.%s", bid, j + 1, ext);
                unsigned nameLen = (unsigned)strlen(entry);

            int in = open(src, 0);
        if (in < 0) continue;
        unsigned crc = 0xFFFFFFFFu, total = 0;
        long got; int readErr = 0;
        for (;;) {
            got = read(in, crcBuf, 1 << 16);
            if (got < 0 && errno == 4) continue;
            if (got < 0) { readErr = 1; break; }   /* read 错误不当 EOF */
            if (got == 0) break;
            crc = crcUpdate(crc, crcBuf, (size_t)got);
            total += (unsigned)got;
        }
        close(in);
        if (readErr) { skippedBadName++; continue; }
        crc ^= 0xFFFFFFFFu;

        unsigned dd = 0, dt = 0;
        unsigned now = nowLocal();
        dosStamp(now, &dd, &dt);

        memset(hdr, 0, sizeof(hdr));
        put32(hdr + 0, 0x04034B50);
        put16(hdr + 4, 20);
        put16(hdr + 6, 0x0800);
        put16(hdr + 8, 0);
        put16(hdr + 10, dt);
        put16(hdr + 12, dd);
        put32(hdr + 14, crc);
        put32(hdr + 18, total);
        put32(hdr + 22, total);
        put16(hdr + 26, nameLen);
        put16(hdr + 28, 0);
        if (!ceWriteAll(fd, hdr, sizeof(hdr)) || !ceWriteAll(fd, entry, nameLen)) { writeErr = 1; break; }

        in = open(src, 0);
        if (in < 0) { writeErr = 1; break; }
        { char *buf = (char *)malloc(1 << 16);
          if (!buf) { close(in); writeErr = 1; break; }
          unsigned wrote = 0;
          for (;;) {
              got = read(in, buf, 1 << 16);
              if (got < 0 && errno == 4) continue;
              if (got < 0) { writeErr = 1; break; }
              if (got == 0) break;
              if (!ceWriteAll(fd, buf, (size_t)got)) { writeErr = 1; break; }
              wrote += (unsigned)got;
          }
          free(buf); close(in);
          if (writeErr || wrote != total) { writeErr = 1; break; } }
        snprintf(nm[rec], sizeof(nm[0]), "%s", entry);
        crcs[rec] = crc; sizes[rec] = total; offs[rec] = offset;
        dts[rec] = dt; dds[rec] = dd;
        offset += (unsigned)sizeof(hdr) + nameLen + total;
            rec++;
            }
        }
    }

    if (rec == 0) {
        close(fd);
        free(nm); free(crcs); free(sizes); free(offs); free(dts); free(dds);
        free(usedSrc); free(usedBid); free(crcBuf);
        unlink(tmpPath);
        snprintf(message, cap, writeErr ? "导出写入失败，已取消（不留坏包）" : "还没有匹配到或绑定过的图标");
        return -1;
    }

    unsigned cdStart = offset, cdSize = 0;
    for (int i = 0; i < rec; i++) {
        unsigned nameLen = (unsigned)strlen(nm[i]);
        unsigned char cd[46];
        memset(cd, 0, sizeof(cd));
        put32(cd + 0, 0x02014B50);
        put16(cd + 4, 0x031E);
        put16(cd + 6, 20);
        put16(cd + 8, 0x0800);
        put16(cd + 10, 0);
        put16(cd + 12, dts[i]);
        put16(cd + 14, dds[i]);
        put32(cd + 16, crcs[i]);
        put32(cd + 20, sizes[i]);
        put32(cd + 24, sizes[i]);
        put16(cd + 28, nameLen);
        put16(cd + 30, 0);
        put16(cd + 32, 0);
        put16(cd + 34, 0);
        put16(cd + 36, 0);
        put32(cd + 38, 0x81A40000u);
        put32(cd + 42, offs[i]);
        if (!ceWriteAll(fd, cd, sizeof(cd)) || !ceWriteAll(fd, nm[i], nameLen)) { writeErr = 1; break; }
        cdSize += (unsigned)sizeof(cd) + nameLen;
    }
    unsigned char eocd[22];
    memset(eocd, 0, sizeof(eocd));
    put32(eocd + 0, 0x06054B50);
    put16(eocd + 8, (unsigned)rec);
    put16(eocd + 10, (unsigned)rec);
    put32(eocd + 12, cdSize);
    put32(eocd + 16, cdStart);
    if (!writeErr && !ceWriteAll(fd, eocd, sizeof(eocd))) writeErr = 1;
    if (close(fd) != 0) writeErr = 1;
    if (!writeErr) {   /* rename 前校验临时件大小与预期一致且 >0 */
        int vfd = open(tmpPath, 0);
        long vsz = vfd >= 0 ? lseek(vfd, 0, SEEK_END) : -1;
        if (vfd >= 0) close(vfd);
        if (vsz <= 0 || vsz != (long)(cdStart + cdSize + 22u)) writeErr = 1;
    }
    if (!writeErr && rename(tmpPath, zipPath) != 0) writeErr = 1;
    if (writeErr) { free(nm); free(crcs); free(sizes); free(offs); free(dts); free(dds);
        free(usedSrc); free(usedBid); free(crcBuf); unlink(tmpPath);
        snprintf(message, cap, "导出写入失败，已取消（不留坏包，旧文件保留）"); return -1; }
    free(nm); free(crcs); free(sizes); free(offs); free(dts); free(dds);
    free(usedSrc); free(usedBid); free(crcBuf);
    *outCount = rec;
    snprintf(message, cap, "%d 个图标，%u 字节%s%s%s%s", rec, cdStart + cdSize + 22u,
             skippedNonPng ? "（非图片已跳过）" : "", skippedExtra ? "（多图只导出主图）" : "",
             skippedBadName ? "（非法名/读失败已跳过）" : "",
             (rec >= capN) ? "（已达上限截断）" : "");
    return 0;
}

/* 导出映射清单：给重签/图标替换工具用。只读快照;txt 写临时件校验后
   rename,失败删临时件不毁旧清单(已匹配图的逐文件拷贝本身走
   copyFileBytes 的临时件+rename;txt 失败时已拷图保留,追加语义)。 */
static int exportIconMap(ExportSnap *sn, const char *dir, char *outPath, size_t cap, int *outTotal, int *outMatched) {
    const char *target = (dir && dir[0]) ? dir : sn->exportsDir;
    if (!target[0]) return -1;
    mkdir(target, 0755);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/图标映射.txt", target);
    static volatile int mapTmpSeq;
    char tmpPath[MAX_PATH + 48];
    if (snprintf(tmpPath, sizeof(tmpPath), "%s.tmp%lu-%d", path,
                 (unsigned long)pthread_self(),
                 __sync_add_and_fetch(&mapTmpSeq, 1)) >= (int)sizeof(tmpPath)) return -1;
    int fd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return -1;
    const char *head = "=== 图标映射清单 ===\n#App名\tBundle ID\t图标文件\t状态\n";
    if (!ceWriteAll(fd, head, strlen(head))) { close(fd); unlink(tmpPath); return -1; }
    char outDir[MAX_PATH];
    snprintf(outDir, sizeof(outDir), "%s/图标包_已匹配", target);
    mkdir(outDir, 0755);
    int matched = 0;
    for (int i = 0; i < sn->dbN; i++) {
        const char *ic = snapDbIcon(sn, i);   /* 与列表 matched 口径一致:预计算非空即匹配 */
        const char *base = "-";
        int copied = 0;
        /* bid 进文件名防穿越:含 / 或 .. 的不拷(清单行照常记录未匹配) */
        int bidSafe = sn->dbBid[i][0] && !strchr(sn->dbBid[i], '/') &&
                      !strstr(sn->dbBid[i], "..");
        if (ic && bidSafe) {
            base = strrchr(ic, '/');
            base = base ? base + 1 : ic;
            const char *ext = strrchr(ic, '.');
            if (ext && (strchr(ext, '/') || strlen(ext) > 8)) ext = ".png";
            char dst[MAX_PATH];
            snprintf(dst, sizeof(dst), "%s/%s%s", outDir, sn->dbBid[i], ext ? ext : ".png");
            if (copyFileBytes(ic, dst) > 0) { matched++; copied = 1; }
            else base = "-";
        }
        char line[MAX_PATH + 300];
        int nw = snprintf(line, sizeof(line), "%s\t%s\t%s\t%s\n",
                         sn->dbName[i], sn->dbBid[i], base,
                         copied ? "已匹配" : (ic ? "复制失败" : "未匹配"));
        if (!ceWriteAll(fd, line, snClamp(nw, sizeof(line)))) { close(fd); unlink(tmpPath); return -1; }
    }
    if (close(fd) != 0) { unlink(tmpPath); return -1; }
    { int vfd = open(tmpPath, 0);
      long vsz = vfd >= 0 ? lseek(vfd, 0, SEEK_END) : -1;
      if (vfd >= 0) close(vfd);
      if (vsz <= 0) { unlink(tmpPath); return -1; } }
    if (rename(tmpPath, path) != 0) { unlink(tmpPath); return -1; }
    if (outPath) snprintf(outPath, cap, "%s", path);
    if (outTotal) *outTotal = sn->dbN;
    if (outMatched) *outMatched = matched;
    return 0;
}
