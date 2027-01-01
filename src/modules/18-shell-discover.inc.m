
/* ================= 2.5 五页 shell =================
   tab0 查ID（商店推荐/搜索/导入+我的库） tab1 图标包（包列表/绑定/导出）
   tab2 Muse（中间页，编号与旧版一致） tab3 维护（失效扫描+数据维护）
   tab4 我的（分组卡+数据概览,下载管理在通用功能）。发现页已整页删除。
   设计令牌：卡片28 弹窗32 按钮22 行22；一功能一容器，状态大数字 hero。 */
static int g_newTab = -1;  /* 未定位哨兵(2026-12-26真机:初值写2冒充已在Claude页,
                              buildNewPages末尾newShowTab(2)同页早退,strip从未平移,
                              内容停查ID页而dock指示在Claude)。降频判定读
                              g_curDockTab(初值2),不受此哨兵影响。 */
static id_t g_maintPage, g_minePage, g_libraryPage, g_musePageFwd, g_newNav, g_dockBar, g_topFade, g_bottomFade;
static id_t g_dockSeg;   /* 图标 dock:原生 UISegmentedControl 五段(图标+文字),长按液态同未确认/已入库 */
static id_t g_dockLabs[5]; /* dock五段文字标签,选中染墨色 */
static id_t g_dockAvatarBtn, g_dockAvatarImg; /* 2.7 底栏中间当前AI头像 */
static void dockAvatarSync(void); /* 35e 实现:切换AI同步头像+名字 */
static id_t aiAvatarImage(int idx); /* 35e 实现:当前AI官方头像图 */
static id_t g_dockBadge;
static id_t g_dockJump352; static int g_dockJumpTab352 = -1; /* build352 选中圆上跳 */ /* dock未读角标:数字胶囊压Claude段图标右上角 */
static id_t g_dockTextSwitch; /* 我的页外观隐藏底部文字开关 dock.hidetext */
static int g_dockTextHidden, g_dockTextLoaded;
static int g_aiUnread[7]; /* 每AI未读完成回复数 ai.unread:三处角标同源 */
static int g_aiUnreadLoaded;
static int aiCurIdx(void);          /* 当前助手下标(35e) */
static void aiUnreadLoad(void); static int aiUnreadTotal(void); /* 本文件后段实现,页头同步先用 */
static void aiUnreadTopSync(void);  /* 左上角其他AI合计角标(35e) */
static void dbTopUnreadBadgeFront335(void); /* build335 徽标置顶+99+扩宽(32) */
static int g_homeBootBuilt; /* 主页列表已建(开屏延后建/进查ID页建二选一,不重复建) */
static void museEnsure(void);   /* 2.2 Muse 页懒加载（定义在 Muse块） */
static void scanBodyHeal(const char *why); /* ai.db79 查IDbody自愈(22) */
static void dbShowWeb(int on, int automatic);   /* Muse网页层显隐(27) dock.flashpark */
static int dbReplyPendingNow(void);   /* 发送/生成pending(26) send.switch */
static void dbChatStatusRefresh(void);   /* 进Claude页状态重同步(26) send.switch */
static void dbLater(const char *sel, id_t obj, double delay);   /* common modes定时(24) send.switch */
static void dbProxyProbe(const char *reason, int force);   /* 无代理蒙版(35c) */
static void stCloseAllPanels(void);   /* 切dock关失效扫描单页+子页(35d) stale.dockclose */
static void dbQuickDragAbort(const char *why);   /* ai.quicknobubble 中断拖动回原位(24) */
static void dbQuickPageLeave(void);   /* ai.quickpageleave 切页清克隆删除钮只限Chat(24) */
static void dbProxyMaskSync(void);
static void museBuildPage(id_t page, double W, double H);
static int g_museBuilt; static double g_musePageW, g_musePageH;
static id_t g_musePage;   /* build331 前向(定义24):判建页是否还挂在当前页 */
static void museBuildLazy(void) {
    if (!g_musePageFwd) return;
    /* build331 重启空白根因:进程内重建换了新muse页,g_museBuilt仍1、
       g_musePage仍指旧页,新页永不建、消息挂回已销毁旧页,只剩dock。
       建页与当前页不一致即视为未建,重建到新页 */
    if (g_museBuilt && g_musePage == g_musePageFwd) return;
    if (g_museBuilt)
        crumbLog("build331 muse页已换重建 builtPage=%p curPage=%p",
                 (void *)g_musePage, (void *)g_musePageFwd);
    g_museBuilt = 1;
    museBuildPage(g_musePageFwd, g_musePageW, g_musePageH);
}
static void onMuseBuildLazy(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    /* 日志定位开屏卡:Claude页原定开屏0.35s时整页建(头部/气泡/输入栏玻璃),
       主线程整段被占,倒8字放大镜动画掉帧。延到开屏+圆洞退场完再建;
       用户先进Claude页时newShowTab的museBuildLazy兜底,不等这个定时。 */
    if (g_splash || caNow() < g_splashRevealUntil) {
        static int noted;
        if (!noted) { noted = 1; crumbLog("开屏延后重活: Muse页建页等开屏退场完 splash.defer"); }
        if (g_actionTarget && respondsTo(g_actionTarget, "doMuseBuildLazy"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doMuseBuildLazy"), NULL, 0.4);
        return;
    }
    museBuildLazy();
}
static id_t g_pageStrip; static double g_pageW;   /* 五页横向并排容器，背景在 root 独立常驻 */
static volatile int g_dockTransGen;
static int g_dockPending = -1;
static double g_dockFrameT0, g_dockFramePre, g_dockFrameDue; static int g_dockFrameOld, g_dockFrameTab; /* dock.frameperf 切页帧埋点 */


static id_t newLabel(id_t parent, double x, double y, double w, double h,
                     const char *text, double fs, double weight, id_t col) {
    id_t l = initFrame(C("UILabel"), RECT(x, y, w, h));
    v1(l, "setText:", ns(text));
    v1(l, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, weight));
    v1(l, "setTextColor:", col);
    vBool(l, "setAdjustsFontSizeToFitWidth:", 1);
    v1Long(l, "setNumberOfLines:", 0);
    mD(l, "setMinimumScaleFactor:", 0.8);
    v1(parent, "addSubview:", l);
    return l;
}
static id_t newCard(id_t parent, double x, double y, double w, double h, id_t bg) {
    id_t v = initFrame(C("UIView"), RECT(x, y, w, h));
    /* beta1用户拍板:白色卡片容器统一液态玻璃(维护/我的/图标包页同查询页);
       每卡一处采样,行内不逐个玻璃;bg 只作降低透明度回退底。 */
    v1(v, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(v, "setOpaque:", 0);
    applyGlass(v, CE_CARD_RADIUS, NULL, 0.10, 0, bg ? bg : ceCard());
    roundView(v, CE_CARD_RADIUS);
    addShadow(v, 0.05, 16, 4);   /* 视频白卡极柔投影 */
    v1(parent, "addSubview:", v);
    return v;
}
static void newTap(id_t btn, const char *sel, long tag) {
    mLong(btn, "setTag:", tag);
    if (g_actionTarget) vTarget(btn, "addTarget:action:forControlEvents:",
                                 g_actionTarget, S(sel), BTN_EVENT_TOUCH_UP);
}
static id_t newOverlayBtn(id_t parent, double x, double y, double w, double h,
                          const char *sel, long tag) {
    id_t b = initFrame(C("UIButton"), RECT(x, y, w, h));
    v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    /* 覆盖按钮清默认 configuration,防系统在卡内垫内嵌白色矩形背景 */
    if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
    vBool(b, "setOpaque:", 0);
    roundView(b, CE_CARD_RADIUS);
    newTap(b, sel, tag);
    v1(parent, "addSubview:", b);
    return b;
}
static void newRefreshStats(void) {
    /* 计数口径统一：未确认/已入库在查ID页分段标签显示，
       维护/我的页数据概览只读同一数据源，不另算一套 */
}
static void scanRender(void);
static void uiStateSave(void);   /* snapshot(23) */
static void uiStateApplyScroll(void);
static id_t dockPageOf(int tab) {
    /* 0查ID 1图标包 2Muse 3维护 4我的;非法tab不冒充我的页 */
    if (tab < 0 || tab > 4) return NULL;
    return tab == 0 ? g_libraryPage : (tab == 1 ? g_packPage :
           (tab == 2 ? g_musePageFwd : (tab == 3 ? g_maintPage : g_minePage)));
}
static id_t g_dbGenDrawer;   /* 35e通用抽屉(strip上已知chat层,定义在35e) */
static void maintRefreshStats(void);   /* 维护页数据健康卡刷新(20模块) */
static void dbDrawerForceClosedForTab(void);   /* ai.p59 切非聊天页强制收左卡 */
static void aiWebClosePanel(void);
static void aiWebForceRemove(void);             /* ai.p60 网页版层关闭(35e;aiWebShow是按idx打开,传0会误开第0个AI) */
static void mineRefreshStats(void);    /* 我的页数据概览卡刷新(20模块) */
static void packPageEnsure(void);      /* 图标包页懒内嵌(15模块 onOpenIcons) */
static void onDockSettle(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    crumbLog("onDockSettle 入口 tab=%d gen=%d", g_newTab, g_dockTransGen);
    if (g_newTab < 0 || g_newTab > 4) return;   /* 未定位哨兵/非法tab不刷任何页 */
    /* 代次校验：快速连点时只有最后一次 settle 生效，旧回调直接丢弃 */
    if (obj && respondsTo(obj, "intValue") &&
        (int)mLL(obj, "intValue") != g_dockTransGen) return;
    double settleT0 = caNow(); /* dock.frameperf */
    /* 停稳后才刷新数据，滑动中不重建不刷新 */
    for (int i = 0; i < 5; i++) {   /* 停稳隐藏非当前页，玻璃不再五页同采样；Muse 页只隐藏不销毁，登录态/对话保留 */
        id_t pg = dockPageOf(i);
        if (pg) vBool(pg, "setHidden:", i != g_newTab);
    }
    /* ai.p59 切到非聊天页时把左卡真正收掉(不靠侧滑进度),否则它会浮在其他页上面 */
    if (g_newTab != 2) dbDrawerForceClosedForTab();
    /* ai.p60 之前"手动打开网页版"亮起来的网页层也要收掉,否则它盖在其他页上
       (截图里那层"豆包 已登录 云电脑关 红X"就是网页版,不是背景图) */
    if (g_newTab != 2) aiWebForceRemove();   /* 只关网页层,不按idx误开 */
    /* ai.p55 开了网页版再回来,左页抽屉/遮罩这些挂在 strip 上的层还显示着,
       就会隔着半透明卡片透出来(截图里那层"豆包功能/已登录"鬼影)。
       非聊天页时把 strip 里其他层一并藏起来。 */
    /* 只藏已知chat层(通用抽屉挂strip);strip其余子视图不一刀切全藏,
       防误藏其它页新挂层且回Chat无人恢复。抽屉显隐回Chat由抽屉apply按进度重算。 */
    if (g_newTab != 2 && g_dbGenDrawer &&
        m0(g_dbGenDrawer, "superview") == g_pageStrip)
        vBool(g_dbGenDrawer, "setHidden:", 1);
    if (g_topFade) vBool(g_topFade, "setHidden:", g_newTab == 2);
    /* send.switch 发送/生成pending时切到非Claude页:目标页重刷新
       (packsScan/统计/首建,1215张扫描是主线程冻住源)延后,切页动画
       与发送定时器先行不卡死;最多延两轮约1.8秒必执行不永久 stale,
       代次守卫防切回后旧settle误刷。页面本体已显,只是数据稍后到。 */
    if (g_newTab != 2 && dbReplyPendingNow()) {
        static int deferGen = -1, deferN = 0;
        if (deferGen != g_dockTransGen) { deferGen = g_dockTransGen; deferN = 0; }
        if (deferN < 2) {
            deferN++;
            crumbLog("dock settle重刷新延后 tab=%d 第%d轮 send.switch",
                     g_newTab, deferN);
            dbLater("doDockSettle:",
                    mLong(K("NSNumber"), "numberWithInt:", g_dockTransGen),
                    0.9);
            return;
        }
    }
    /* dock.switchperf 切页卡顿(16:49日志):settle在过渡后0.03即同步
       packsScan全量枚举1766张+统计载入,堵dock指示尾帧与点按。
       非Chat页重刷新再延0.4秒,页面先显动画播完,代次守卫防旧回调。 */
    if (g_newTab == 0 || g_newTab == 3 || g_newTab == 4) { /* pack.lag 图标包只建壳不延后,数据填充自延0.34 */
        static int refreshGen = -1;
        if (refreshGen != g_dockTransGen) {
            refreshGen = g_dockTransGen;
            dbLater("doDockSettle:",
                    mLong(K("NSNumber"), "numberWithInt:", g_dockTransGen), 0.4);
            return;
        }
    }
    if (g_newTab == 2) {
        museEnsure();
        /* switch.freeze 进页重活延settle:历史整表渲染/状态刷新/代理探测
           原在隐藏旧页前同步执行,后台回复更新过时整表重建堵切页首帧+
           dock指示拉长卡帧(15:52录像/日志settle迟到约2秒)。现过渡播完
           settle再做,代次守卫防快速切走后旧回调误刷。 */
        dbHistLayoutSync(1); dbScrapeSoon(0.2);
        dbChatStatusRefresh();   /* send.switch 后台降载的状态切回重同步 */
        dbProxyMaskSync(); dbProxyProbe("enter", 0);
    }
    if (g_newTab == 1) { packPageEnsure(); uiStateApplyScroll(); }   /* snapshot 图标包滚动位 */
    if (g_newTab == 3) maintRefreshStats();
    if (g_newTab == 4) mineRefreshStats();
    if (g_newTab == 0 && g_libraryPage) {
        static int makeBuilt;
        if (!makeBuilt) {   /* 首次进查ID才全建；之后数据没脏不重建，落地不卡 */
            makeBuilt = 1; g_homeBootBuilt = 1;
            if (g_scanBody && m0(g_scanBody, "superview")) scanRender();
            if (g_homeList) rebuildHomeList();
            uiStateApplyScroll();   /* snapshot 首建后无动画落滚动位,不上下跳 */
        } else {
            /* ai.db79 每次回查ID页自愈body可见态:首建后不再重渲染,
               离开期间body被清/藏/透明/移层回来整片空白在此兜住 */
            scanBodyHeal("dock-settle");
        }
    }
    crumbLog("dock.frameperf gen=%d %d->%d showPre=%.1f settleLag=%.1f refresh=%.1f first=%d",
             g_dockTransGen, g_dockFrameOld, g_newTab,
             g_dockFramePre * 1000.0,
             g_dockFrameDue ? (settleT0 - g_dockFrameDue) * 1000.0 : 0.0,
             (caNow() - settleT0) * 1000.0, g_iconPageVC ? 0 : 1);
}
/* dock 指示同步:原生分段指示块由系统动画(同未确认/已入库),
   程序切页只写 selectedSegmentIndex;与当前段相同不重设,
   长按拖动中系统正把透镜跟到手指,重设会打断长按液态。 */
/* ai.db79 dock阴影对齐圆角+选中阴影太远太椭修:系统分段选中指示
   自带阴影offset大/半径大,影子离胶囊远且呈椭圆。遍历seg子视图找
   指示块(大尺寸+大圆角),阴影收紧贴胶囊:offset(0,1)半径5,
   shadowPath按指示块bounds+其cornerRadius圆角矩形(与圆角同形对齐,
   不再椭圆外扩),cornerCurve circular与dock同曲线。dock本体影同
   口径:path按bounds+37圆角对齐,offset(0,2)半径8极淡。只动阴影
   属性,不改dock外观/尺寸/长按透镜。 */

/* ai.db80 dock两端圆角白边不对称修:分段显式等宽带小数余数系统取整堆右端,
   右白边比左厚;高光层按屏宽建不跟dock宽;宿主continuous圆角与玻璃胶囊
   circular半圆不一致两端白边形状差。现每次同步强制左右镜像几何:
   seg左右各6/上下各5居中,五段宽按3x像素余数镜像分配(0=4,1=2,中心兜余)
   总和恒=seg宽,标签同累计宽镜像,玻璃/实底恒满bounds,高光左右各28居中,
   宿主/玻璃/实底圆角恒h/2+circular与胶囊同形。只写漂移项防闪,不改外观尺寸。 */
static void dockFrameIfDiff(id_t v, CGRect_t f) {
    if (!v) return;
    CGRect_t c = frameOf(v);
    if (fabs(c.origin.x-f.origin.x)>0.01 || fabs(c.origin.y-f.origin.y)>0.01 ||
        fabs(c.size.w-f.size.w)>0.01 || fabs(c.size.h-f.size.h)>0.01)
        vR(v, "setFrame:", f);
}
static void dockLayerCapsule(id_t v, double r) {
    id_t l = v ? m0(v, "layer") : NULL;
    if (!l) return;
    if (respondsTo(l, "cornerRadius") && fabs(mDouble(l, "cornerRadius")-r)>0.01)
        mD(l, "setCornerRadius:", r);
    if (respondsTo(l, "setCornerCurve:")) v1(l, "setCornerCurve:", ns("circular")); /* ai.db80 两端半圆同胶囊 */
}
/* dock五段宽单一几何:seg左右各6,段宽按3x像素余数镜像分配
   (0=4,1=2,中心兜余),总和恒=seg宽。标签/选中圆/头像/角标
   中心全走此分配累计,不再各算(bw-12)/5等分与段中心错位。 */
static void dockSegWidths(double bw, double widths[5]) {
    double segW = bw - 12.0;
    long totalPx = (long)(segW * 3.0 + 0.5);
    long basePx = totalPx / 5, rem = totalPx - basePx * 5;
    long extra[5] = {0,0,0,0,0};
    if (rem >= 2) { extra[0]++; extra[4]++; rem -= 2; }
    if (rem >= 2) { extra[1]++; extra[3]++; rem -= 2; }
    if (rem == 1) extra[2]++;
    for (int i = 0; i < 5; i++) widths[i] = (basePx + extra[i]) / 3.0;
}
static double dockSegCenterX(double bw, int tab) {
    double widths[5]; dockSegWidths(bw, widths);
    double x = 6.0;
    for (int i = 0; i < tab && i < 5; i++) x += widths[i];
    return x + widths[tab < 0 ? 0 : (tab > 4 ? 4 : tab)] / 2.0;
}
static void dockSymmetryAlign(void) {
    if (!g_dockBar) return;
    CGRect_t bf = frameOf(g_dockBar);
    double bw = bf.size.w, bh = bf.size.h;
    if (bw < 100 || bh < 40) return;
    double r = bh / 2.0;
    dockLayerCapsule(g_dockBar, r);
    dockFrameIfDiff(glassLayerOf(g_dockBar), RECT(0, 0, bw, bh)); /* ai.db80 玻璃恒满dock两端白边同厚 */
    dockLayerCapsule(glassLayerOf(g_dockBar), r);
    { id_t bk = m1(g_dockBar, "viewWithTag:", (id_t)(long)987072);
      dockFrameIfDiff(bk, RECT(0, 0, bw, bh)); dockLayerCapsule(bk, r); }
    { id_t hv = m1(g_dockBar, "viewWithTag:", (id_t)(long)987080);
      if (hv) { dockFrameIfDiff(hv, RECT(28, 1, bw - 56.0, 30)); /* ai.db80 高光左右各28居中跟dock宽 */
        id_t hl = m0(hv, "layer");
        id_t subs = hl ? m0(hl, "sublayers") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t gl = atIndex(subs, i);
            if (gl) vR(gl, "setFrame:", RECT(0, 0, bw - 56.0, 30));
        } } }
    if (!g_dockSeg) return;
    double segW = bw - 12.0;
    dockFrameIfDiff(g_dockSeg, RECT(6, 5, segW, bh - 10.0)); /* ai.db80 seg左右各6上下各5镜像居中 */
    double widths[5], x = 6.0;
    dockSegWidths(bw, widths); /* ai.db80 余数镜像分配不堆右端,几何单一出处 */
    { static double lastSegW = -1;
      if (fabs(segW - lastSegW) > 0.01) { lastSegW = segW;
        if (respondsTo(g_dockSeg, "setWidth:forSegmentAtIndex:"))
            for (int i = 0; i < 5; i++)
                ((void (*)(id_t, SEL_T, double, long))objc_msgSend)(
                    g_dockSeg, S("setWidth:forSegmentAtIndex:"), widths[i], (long)i);
      } }
    for (int i = 0; i < 5; i++) {
        if (g_dockLabs[i]) dockFrameIfDiff(g_dockLabs[i], RECT(x, 38, widths[i], 14)); /* build272 瘦dock标签位 */
        x += widths[i];
    }
}
static void dockShadowAlignView(id_t v, int depth) {
    if (!v || depth > 6) return;
    CGRect_t f = frameOf(v);
    id_t layer = respondsTo(v, "layer") ? m0(v, "layer") : NULL;
    if (layer && f.size.w > 40 && f.size.h > 30 && f.size.h < 74) {
        double cr = respondsTo(layer, "cornerRadius") ? mDouble(layer, "cornerRadius") : 0;
        double so = respondsTo(layer, "shadowOpacity") ? mFloat(layer, "shadowOpacity") : 0; /* ai.db80 shadowOpacity是float不用double通道 */
        if (cr > 10 || so > 0.01) {
            if (cr <= 0 || cr > f.size.h / 2.0) cr = f.size.h / 2.0;
            vSize(layer, "setShadowOffset:", (CGSize_t){0, 1.0});
            mD(layer, "setShadowRadius:", 5.0);
            if (so > 0.18) vFloat(layer, "setShadowOpacity:", 0.18f);
            if (respondsTo(layer, "setCornerCurve:"))
                v1(layer, "setCornerCurve:", ns("circular"));
            if (respondsTo(layer, "setShadowPath:")) {
                id_t bp = mRectD(K("UIBezierPath"),
                                 "bezierPathWithRoundedRect:cornerRadius:",
                                 RECT(0, 0, f.size.w, f.size.h), cr);
                if (bp && respondsTo(bp, "CGPath"))
                    v1(layer, "setShadowPath:", m0(bp, "CGPath"));
            }
        }
    }
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) dockShadowAlignView(atIndex(subs, i), depth + 1);
}
static void dockShadowAlign(void) {
    if (g_dockSeg) dockShadowAlignView(g_dockSeg, 0);
    if (g_dockBar) {
        id_t bl = m0(g_dockBar, "layer");
        CGRect_t bf = frameOf(g_dockBar);
        if (bl && bf.size.w > 0 && bf.size.h > 0) {
            vSize(bl, "setShadowOffset:", (CGSize_t){0, 2.0});
            mD(bl, "setShadowRadius:", 8.0);
            vFloat(bl, "setShadowOpacity:", 0.10f);
            if (respondsTo(bl, "setShadowPath:")) {
                id_t bp = mRectD(K("UIBezierPath"),
                                 "bezierPathWithRoundedRect:cornerRadius:",
                                 RECT(0, 0, bf.size.w, bf.size.h), 37.0);
                if (bp && respondsTo(bp, "CGPath"))
                    v1(bl, "setShadowPath:", m0(bp, "CGPath"));
            }
        }
    }
}

/* build353 DeepSeek dock方案:选中圆44低不透明冷色折射,顶高光底焦散
   双环极轻冷阴影;静止Y-6峰值-22,scale按下0.92峰值1.12静止1.06;
   主弹簧0.38 damping0.58 velocity0.35,标签选中上移;dock底座/分段
   液态玻璃保留五页不变,选中圆走系统UIGlassEffect clear+interactive。 */
static void dockJump353Decor(id_t circ) {
    struct { long tag; double x,y,w,h,r,bw; double cr,cg,cb,ca; } ds[4] = {
        {987354,0,0,44,44,22,0.75, 1.0,1.0,1.0,0.55},      /* build353 外环 */
        {987355,2,2,40,40,20,0.50, 0.55,0.75,1.0,0.28},    /* build353 内环双环 */
        {987356,7,3,30,12,6,0,     1.0,1.0,1.0,0.20},      /* build353 顶高光 */
        {987357,8,35,28,5,2.5,0,   0.55,0.80,1.0,0.18}};   /* build353 底焦散 */
    for (int i = 0; i < 4; i++) {
        if (mLong(circ, "viewWithTag:", ds[i].tag)) continue;
        id_t v = initFrame(C("UIView"), RECT(ds[i].x, ds[i].y, ds[i].w, ds[i].h));
        v1Long(v, "setTag:", ds[i].tag);
        vBool(v, "setUserInteractionEnabled:", 0);
        v1(v, "setBackgroundColor:", ds[i].bw > 0 ? rgbd(0,0,0,0)
                                                  : rgbd(ds[i].cr, ds[i].cg, ds[i].cb, ds[i].ca));
        roundView(v, ds[i].r);
        if (ds[i].bw > 0) {
            id_t l = m0(v, "layer");
            if (l) { mD(l, "setBorderWidth:", ds[i].bw);
                     v1(l, "setBorderColor:", m0(rgbd(ds[i].cr, ds[i].cg, ds[i].cb, ds[i].ca), "CGColor")); }
        }
        v1(circ, "addSubview:", v);
    }
    id_t iv = mLong(circ, "viewWithTag:", 987353);
    if (iv) v1(circ, "bringSubviewToFront:", iv);
}

static void dockPillSync(int tab, int animate);
static void onDockApply(id_t self, SEL_T cmd, id_t obj);
static void dockJump352(int tab, int animate) {
    if (!g_dockBar || !g_dockSeg || tab < 0 || tab > 4) return;
    if (!glassLayerOf(g_dockBar)) /* build380 切回经典重建原玻璃层;2.7底栏浮层液态玻璃 */
        applyLiquidGlass(g_dockBar, 33.0, NULL);
    { CGRect_t sb369=screenBounds(); CGAffine_t tr369=((CGAffine_t (*)(id_t, SEL_T))objc_msgSend)(g_dockBar,S("transform"));
      if (fabs(tr369.tx)<0.01 && fabs(tr369.ty)<0.01)
        vR(g_dockBar,"setFrame:",RECT(12,sb369.size.h-102,sb369.size.w-24,66)); }
    /* build384 切回经典:涂鸦时整层摘除的分段/标签挂回 */
    if (g_dockSeg && m0(g_dockSeg,"superview")!=g_dockBar) v1(g_dockBar,"addSubview:",g_dockSeg);
    for (int i=0;i<5;i++) if (g_dockLabs[i] && m0(g_dockLabs[i],"superview")!=g_dockBar)
        v1(g_dockBar,"addSubview:",g_dockLabs[i]);
    if (g_dockSeg) vBool(g_dockSeg,"setHidden:",0);
    static const char *syms352[5] = {"magnifyingglass", "square.grid.2x2.fill",
        "bubble.left.fill", "checkmark.shield.fill", "person.fill"};
    CGRect_t bf = frameOf(g_dockBar);
    if (bf.size.w < 100) return;
    double cx = dockSegCenterX(bf.size.w, tab); /* 与seg实际段中心/标签同几何 */
    if (!g_dockJump352 || m0(g_dockJump352, "superview") != g_dockBar) {
        id_t circ = initFrame(C("UIView"), RECT(cx - 22, 0, 44, 44)); /* build353 选中圆44 */
        v1Long(circ, "setTag:", 987352);
        vBool(circ, "setUserInteractionEnabled:", 0);
        v1(circ, "setBackgroundColor:", rgbd(0.62, 0.78, 1.0, 0.10)); /* build353 低不透明冷色 */
        roundView(circ, 22.0); vBool(circ, "setClipsToBounds:", 0);
        g_ceLiquidFloat = 1; /* 选中圆浮层液态,不走白卡扁平分支 */
        applyGlassEx(circ, 22.0, rgbd(0.62, 0.78, 1.0, 0.16), 0.0, 1,
                     rgbd(0.78, 0.88, 1.0, 0.28), CE_GLASS_STYLE_REGULAR); /* regular 跟随系统滑杆强度,不写死 clear */
        g_ceLiquidFloat = 0;
        id_t cl = m0(circ, "layer");
        if (cl) { /* build353 极轻冷阴影 */
            v1(cl, "setShadowColor:", m0(rgbd(0.35, 0.55, 0.90, 1.0), "CGColor"));
            vSize(cl, "setShadowOffset:", (CGSize_t){0, 3.0});
            mD(cl, "setShadowRadius:", 6.0);
            vFloat(cl, "setShadowOpacity:", 0.12f);
            id_t bp = mRect(K("UIBezierPath"), "bezierPathWithOvalInRect:",
                            RECT(0, 0, 44, 44));
            if (bp && respondsTo(bp, "CGPath")) v1(cl, "setShadowPath:", m0(bp, "CGPath"));
        }
        id_t iv = initFrame(C("UIImageView"), RECT(11, 11, 22, 22));
        v1Long(iv, "setTag:", 987353);
        vBool(iv, "setUserInteractionEnabled:", 0);
        if (respondsTo(iv, "setContentMode:")) v1Long(iv, "setContentMode:", 1);
        v1(circ, "addSubview:", iv);
        dockJump353Decor(circ);
        v1(g_dockBar, "addSubview:", circ);
        v0(circ, "retain"); g_dockJump352 = circ;
        g_dockJumpTab352 = -1;
    }
    id_t circ = g_dockJump352;
    dockJump353Decor(circ);
    v1(circ, "setBackgroundColor:", rgbd(0.62, 0.78, 1.0, 0.10));
    id_t iv = mLong(circ, "viewWithTag:", 987353);
    if (iv) { id_t im = sfSymbol(syms352[tab], 20.0);
              if (im) v1(iv, "setImage:", im);
              v1(iv, "setTintColor:", ceAccent()); }
    v1(g_dockBar, "bringSubviewToFront:", circ);
    /* 2.7中间头像恒在选中圆之上(选中Chat时圆不盖头像),未读角标再压头像 */
    if (g_dockAvatarBtn && m0(g_dockAvatarBtn, "superview") == g_dockBar)
        v1(g_dockBar, "bringSubviewToFront:", g_dockAvatarBtn);
    if (g_dockBadge && m0(g_dockBadge, "superview") == g_dockBar &&
        !(respondsTo(g_dockBadge, "isHidden") && mBool0(g_dockBadge, "isHidden")))
        v1(g_dockBar, "bringSubviewToFront:", g_dockBadge);
    int changed = (g_dockJumpTab352 != tab);
    g_dockJumpTab352 = tab;
    /* build353 静止Y-6 scale1.06,峰值Y-22 scale1.12,按下scale0.92 */
    CGAffine_t press353 = {0.92,0,0,0.92,0,0};
    CGAffine_t peak353 = {1.12,0,0,1.12,0,-22.0};
    CGAffine_t rest353 = {1.06,0,0,1.06,0,-6.0};
    id_t cls = K("UIView");
    void (^lab353)(void) = ^{ /* build353 标签选中上移 */
        for (int i = 0; i < 5; i++) if (g_dockLabs[i]) {
            CGAffine_t lt = {1,0,0,1,0,(i == tab ? -4.0 : 0.0)};
            ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(g_dockLabs[i], S("setTransform:"), lt);
        }
    };
    if (!animate || !cls ||
        !respondsTo(cls, "animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:")) {
        ceNoAnim(^{ vR(circ, "setFrame:", RECT(cx - 22, 0, 44, 44));
            ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(circ, S("setTransform:"), rest353);
            lab353(); });
        return;
    }
    if (!changed) return; /* 同页同步不打断上跳/长按液态 */
    ceNoAnim(^{ vR(circ, "setFrame:", RECT(cx - 22, 0, 44, 44));
        ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(circ, S("setTransform:"), press353); });
    void (^peakBlk)(void) = ^{
        ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(circ, S("setTransform:"), peak353);
        lab353();
    };
    void (^settleBlk)(signed char) = ^(signed char done) {
        (void)done;
        if (g_dockJumpTab352 != tab) return;
        void (^b2)(void) = ^{
            ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(circ, S("setTransform:"), rest353);
            lab353();
        };
        void *cp2 = _Block_copy(b2);
        ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
            0.32, 0.0, CE_DAWN_DAMPING, 0.35, (1UL<<1)|(1UL<<2), cp2, NULL); /* build353 回落静止 */
        _Block_release(cp2);
    };
    void *cpJ = _Block_copy(peakBlk); void *cpS = _Block_copy(settleBlk);
    ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
        0.38, 0.0, CE_DAWN_DAMPING, 0.35, (1UL<<1)|(1UL<<2), cpJ, cpS); /* build353 主弹簧0.38 damping0.58 velocity0.35 */
    _Block_release(cpJ); _Block_release(cpS);
}
/* 2.7页头同步:维护/我的两页头头像(987410)换当前AI图、
   未读角标(987411)显隐+计数,与dock同轮不漂移。 */
static void pageHeadSyncWalk27(id_t v, int depth, id_t img, int unread) {
    if (!v || depth > 8) return;
    long tg = respondsTo(v, "tag") ? (long)mLL(v, "tag") : 0;
    if (tg == 987410L && img) v1(v, "setImage:", img);
    else if (tg == 987411L) {
        char ut[8]; snprintf(ut, sizeof(ut), "%s", unread > 99 ? "99+" : "");
        if (unread <= 99) snprintf(ut, sizeof(ut), "%d", unread);
        v1(v, "setText:", ns(ut));
        vBool(v, "setHidden:", unread > 0 ? 0 : 1);
    }
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++)
        pageHeadSyncWalk27(atIndex(subs, i), depth + 1, img, unread);
}
static void pageHeadSync27(void) {
    if (!g_rootView) return;
    aiUnreadLoad();
    pageHeadSyncWalk27(g_rootView, 0, aiAvatarImage(aiCurIdx()), aiUnreadTotal());
}
static void dockPillSyncDur(int tab, int animate, double dur) {
    (void)dur;   /* 系统指示动画时长自带,不再自绘胶囊滑移动画 */
    if (!g_dockSeg || tab < 0 || tab > 4) return;
    { static const char *dn[5] = {"查ID", "图标包", "Chat", "维护", "我的"};
      for (int i = 0; i < 5; i++) if (g_dockLabs[i]) {
        v1(g_dockLabs[i], "setText:", ns(dn[i])); /* dock.chat 标签每轮重申,真机可见不残留Claude */
        /* build255 dock标签跟主题:选中主题色,未选次级色 */
        v1(g_dockLabs[i], "setTextColor:", ceDockLab272(i == tab)); /* build272 图标下文字跟主题 */
      } }
    dockSymmetryAlign(); /* ai.db80 每次同步两端白边镜像对齐 */
    dockShadowAlign(); /* ai.db79 每次同步收紧选中阴影对齐圆角,系统重置后补回 */
    dockJump352(tab, animate); /* build353 DeepSeek dock方案,液态玻璃保留 */
    dockAvatarSync(); /* 标签[2]统一当前AI名,不与上面写死的Chat打架 */
    pageHeadSync27(); /* 维护/我的页头头像+未读角标同轮刷新 */
    long cur = respondsTo(g_dockSeg, "selectedSegmentIndex")
             ? (long)mLL(g_dockSeg, "selectedSegmentIndex") : -1;
    if (cur == tab) return;
    if (animate) v1Long(g_dockSeg, "setSelectedSegmentIndex:", tab);
    else ceNoAnim(^{ v1Long(g_dockSeg, "setSelectedSegmentIndex:", tab); });
}
static void dockPillSync(int tab, int animate) {
    dockPillSyncDur(tab, animate, CE_ANIM_CLOSE);
}
/* AI未读角标 ai.unread(2026-12-26用户定):按完成回复计,一条=1;
   dock显全部AI未读总数,左上角显其他AI合计,切换列表显每AI数,
   三处同源 g_aiUnread[6]。当前正看的AI不计,看过清零。 */
static int aiUnreadTotal(void) {
    int t = 0; for (int i = 0; i < 7; i++) t += g_aiUnread[i]; return t;
}
static void aiUnreadSave(void) {
    storeEnsureOpen();
    if (!storeReady()) return;
    char buf[64];
    snprintf(buf, sizeof(buf), "%d,%d,%d,%d,%d,%d,%d",
             g_aiUnread[0], g_aiUnread[1], g_aiUnread[2],
             g_aiUnread[3], g_aiUnread[4], g_aiUnread[5], g_aiUnread[6]);
    ids_kv_set(g_store, "ai_unread", "counts", buf,
               (unsigned long)strlen(buf));
}
static void aiUnreadLoad(void) {
    if (g_aiUnreadLoaded) return;
    g_aiUnreadLoaded = 1;
    storeEnsureOpen();
    if (!storeReady()) return;
    long len = 0;
    char *txt = storeKvGet("ai_unread", "counts", &len);
    if (!txt) return;
    int v[7] = {0, 0, 0, 0, 0, 0, 0};
    int nv = sscanf(txt, "%d,%d,%d,%d,%d,%d,%d",
               &v[0], &v[1], &v[2], &v[3], &v[4], &v[5], &v[6]);
    if (nv == 6 || nv == 7)   /* 旧6家存档兼容,千问从0起 */
        for (int i = 0; i < 7; i++)
            g_aiUnread[i] = v[i] < 0 ? 0 : (v[i] > 999 ? 999 : v[i]);
    free(txt);
}
static void dockBadgeSync(int animate) {
    aiUnreadLoad();
    aiUnreadTopSync();   /* 左上角合计与dock总数同轮刷新,不漂移 */
    dbTopUnreadBadgeFront335();   /* build335 同步重置帧宽后立即置顶/扩宽,不等下一轮布局 */
    if (!g_dockBar) return;
    int total = aiUnreadTotal();
    int show = total > 0 ? 1 : 0;   /* dock显未读总数,切哪页都显 */
    CGRect_t bf = frameOf(g_dockBar);
    double bw = bf.size.w > 0 ? bf.size.w : 360.0;
    double bh = bf.size.h > 0 ? bf.size.h : 64.0;
    double cx = dockSegCenterX(bw, 2) + 13.0;  /* 第2段实际中心,压头像右上 */
    double cy = bh / 2.0 - (g_dockTextHidden ? 11.0 : 22.0); /* dock.hidetext 角标跟随图标右上 */
    char tx[8];
    snprintf(tx, sizeof(tx), "%s", total > 99 ? "99+" : "");
    if (total <= 99) snprintf(tx, sizeof(tx), "%d", total);
    double w = total > 9 ? 26.0 : 18.0, h = 18.0;
    int wasHidden = 1;
    if (!g_dockBadge) {
        id_t dot = initFrame(C("UILabel"), RECT(cx - w / 2, cy - h / 2, w, h));
        if (!dot) return;
        v1(dot, "setBackgroundColor:", ceDockBadge());   /* theme.settings dock角标冻结蓝不跟主题色 */
        v1(dot, "setTextColor:", ceWhite());
        v1(dot, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.42));
        v1Long(dot, "setTextAlignment:", 1);
        vBool(dot, "setAdjustsFontSizeToFitWidth:", 0);
        vBool(dot, "setUserInteractionEnabled:", 0);  /* 不挡dock点按/长按拖动 */
        v1(g_dockBar, "addSubview:", dot);
        v0(dot, "retain");
        g_dockBadge = dot;
    } else if (respondsTo(g_dockBadge, "isHidden")) {
        wasHidden = mBool0(g_dockBadge, "isHidden") ? 1 : 0;
    }
    v1(g_dockBadge, "setText:", ns(tx));
    char al[64];
    snprintf(al, sizeof(al), "AI 有 %d 条未读回复", total);
    v1(g_dockBadge, "setAccessibilityLabel:", ns(al));
    vR(g_dockBadge, "setFrame:", RECT(cx - w / 2, cy - h / 2, w, h));
    roundView(g_dockBadge, h / 2.0);
    { id_t bl = m0(g_dockBadge, "layer");
      if (bl) {
          mD(bl, "setBorderWidth:", 1.8);             /* 白描边:玻璃底座上分得清 */
          v1(bl, "setBorderColor:", m0(rgbd(1, 1, 1, 0.95), "CGColor"));
          vBool(bl, "setMasksToBounds:", 1);
          vFloat(bl, "setShadowOpacity:", 0.25f);
          mD(bl, "setShadowRadius:", 2.0);
          vSize(bl, "setShadowOffset:", (CGSize_t){0, 1.0});
          v1(bl, "setShadowColor:", m0(ceDockBadge(), "CGColor")); /* theme.settings dock不变 */
      } }
    vBool(g_dockBadge, "setHidden:", show ? 0 : 1);
    if (show) v1(g_dockBar, "bringSubviewToFront:", g_dockBadge);
    if (show && animate && wasHidden) {   /* 出现轻弹出,同按钮弹窗动画语言 */
        id_t bl = m0(g_dockBadge, "layer");
        id_t tf = ceEaseCurve(1);
        id_t sc = basicAnim("transform.scale", numd(0.4), numd(1.0),
                            CE_ANIM_CLOSE, 0, 0, 0);
        if (sc) { if (tf) v1(sc, "setTimingFunction:", tf);
                  m2(bl, "addAnimation:forKey:", sc, ns("dock.badge.pop")); }
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0),
                            CE_ANIM_CLOSE, 0, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                  m2(bl, "addAnimation:forKey:", op, ns("dock.badge.op")); }
    }
}
/* dock 文字隐藏(2026-12-26 16:30用户追加,动画要有):我的页外观开关,
   开=只留图标 dock高度恒定74不收高(2026-12-26 16:53用户纠正),关=反向恢复;过渡
   CE_ANIM_PAGE同切页档,frame/标签alpha同动画可打断反向。KV重启保留。 */
static int dockTextHidden(void) {
    if (!g_dockTextLoaded) {
        g_dockTextLoaded = 1;
        storeEnsureOpen();
        if (storeReady()) {
            long len = 0;
            char *txt = storeKvGet("dock", "text_hidden", &len);
            if (txt) { g_dockTextHidden = (txt[0] == '1'); free(txt); }
        }
    }
    return g_dockTextHidden;
}
static void dockTextApply(int animate) {
    int hidden = dockTextHidden();
    if (!g_dockBar) return;
    CGRect_t bf = frameOf(g_dockBar);
    double bottom = bf.origin.y + bf.size.h;   /* 底边锚定,收高向上让位 */
    double bh = CE_DOCK_H;   /* build272 dock高度恒定66,隐藏前后一致 */
    CGRect_t barF = RECT(bf.origin.x, bottom - bh, bf.size.w, bh);
CGRect_t segF = RECT(6, 5, bf.size.w - 12.0, 56);   /* build272 瘦dock */   /* beta1分段与dock同宽口径,左右各6 */
    double iconDy = hidden ? 0.0 : -9.0;   /* build272 瘦dock */       /* 隐藏图标回正中,显示上移给文字让位 */
    double labA = hidden ? 0.0 : 1.0;
    id_t bar = g_dockBar, seg = g_dockSeg;
    void (^layout)(void) = ^{
        /* dock.heightfix 真机:高度恒定74,玻璃层/分段/底座三者同几何显式同步,只标签淡出图标居中。 */
        vR(bar, "setFrame:", barF);
        roundView(bar, bh / 2.0);
        { id_t gv = glassLayerOf(bar);
          if (gv) {
              vR(gv, "setFrame:", RECT(0, 0, bf.size.w, bh));
              id_t gl = m0(gv, "layer");
              if (gl) mD(gl, "setCornerRadius:", bh / 2.0);
              id_t cv = respondsTo(gv, "contentView") ? m0(gv, "contentView") : NULL;
              if (cv) { vR(cv, "setFrame:", RECT(0, 0, bf.size.w, bh));
                        id_t cl = m0(cv, "layer");
                        if (cl) mD(cl, "setCornerRadius:", bh / 2.0); }
          } }
        if (seg) {
            vR(seg, "setFrame:", segF);
            if (respondsTo(seg, "setContentOffset:forSegmentAtIndex:"))
                for (int i = 0; i < 5; i++)
                    ((void (*)(id_t, SEL_T, CGSize_t, long))objc_msgSend)(
                        seg, S("setContentOffset:forSegmentAtIndex:"),
                        (CGSize_t){0, iconDy}, (long)i);
        }
        for (int i = 0; i < 5; i++) if (g_dockLabs[i]) {
            if (!hidden) vBool(g_dockLabs[i], "setHidden:", 0);
            mD(g_dockLabs[i], "setAlpha:", labA);
        }
        dockSymmetryAlign(); /* ai.db80 文字显隐布局后两端白边镜像 */
    };
    id_t cls = K("UIView");
    if (animate && cls &&
        respondsTo(cls, "animateWithDuration:delay:options:animations:completion:")) {
        /* BeginFromCurrentState|AllowUserInteraction:动画中反向拨开关不跳 */
        unsigned long opts = (1UL << 2) | (1UL << 1) | (2UL << 16);
        void (^doneBlk)(signed char) = ^(signed char done) {
            (void)done;
            layout();   /* dock.heightfix 完成重申恒定高度 */
            crumbLog("dock高度=%.0f dock.heightfix", frameOf(bar).size.h);
            if (g_dockTextHidden)
                for (int i = 0; i < 5; i++)
                    if (g_dockLabs[i]) vBool(g_dockLabs[i], "setHidden:", 1);
        };
        void *cpLayout = _Block_copy(layout);
        void *cpDone = _Block_copy(doneBlk);
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            CE_ANIM_PAGE, 0.0, opts, cpLayout, cpDone);
        _Block_release(cpLayout);
        _Block_release(cpDone);
    } else {
        layout();
        if (hidden)
            for (int i = 0; i < 5; i++)
                if (g_dockLabs[i]) vBool(g_dockLabs[i], "setHidden:", 1);
    }
    dockBadgeSync(0);   /* 高度变化角标同轮跟随 */
    dbHistLayoutSync(0);   /* dock.heightfix 页面底部 inset 不变同步 */
}
static void dockTextSet(int hidden, int animate) {
    g_dockTextLoaded = 1;
    g_dockTextHidden = hidden ? 1 : 0;
    storeEnsureOpen();
    if (storeReady())
        ids_kv_set(g_store, "dock", "text_hidden",
                   g_dockTextHidden ? "1" : "0", 1);
    if (g_dockTextSwitch && respondsTo(g_dockTextSwitch, "setOn:animated:"))
        ((void (*)(id_t, SEL_T, int, int))objc_msgSend)(
            g_dockTextSwitch, S("setOn:animated:"), g_dockTextHidden, animate);
    crumbLog("dock文字%s dock.hidetext", g_dockTextHidden ? "隐藏" : "显示");
    dockTextApply(animate);
}
/* 完成回复计未读:正看该AI(tab2+当前助手+前台)不计 ai.unread */
static void aiUnreadMark(int idx) {
    if (idx < 0 || idx > 5) return;
    aiUnreadLoad();
    if (g_curDockTab == 2 && !g_appBackground && idx == aiCurIdx())
        return;   /* 当前正在看的AI不计未读 */
    if (g_aiUnread[idx] < 999) g_aiUnread[idx]++;
    aiUnreadSave();
    crumbLog("AI未读: idx=%d 未读=%d 总数=%d ai.unread",
             idx, g_aiUnread[idx], aiUnreadTotal());
    dockBadgeSync(1);
}
static void aiUnreadClearIdx(int idx) {   /* 看过清零:只清该AI */
    if (idx < 0 || idx > 5) return;
    aiUnreadLoad();
    if (g_aiUnread[idx]) {
        g_aiUnread[idx] = 0;
        aiUnreadSave();
        crumbLog("AI未读清零 idx=%d 总数=%d ai.unread", idx, aiUnreadTotal());
    }
    dockBadgeSync(0);
}
static void dockUnreadClear(void) {       /* 进Claude页只清当前助手 */
    aiUnreadClearIdx(aiCurIdx());
}
static void newShowTab(int tab) {
    g_dockFrameT0 = caNow(); g_dockFrameOld = g_newTab; g_dockFrameTab = tab; /* dock.frameperf */
    crumbLog("newShowTab 入口 tab=%d old=%d query=%d", tab, g_newTab, g_queryState);
    if (tab < 0 || tab > 4) return;
    if (dbDrawerActive() && tab != g_newTab) { /* ai.db17 抽屉打开dock禁用不能跳转 */
        crumbLog("ai.db17 抽屉打开dock禁用 tab=%d cur=%d", tab, g_newTab);
        dockPillSync(g_newTab, 1); return;
    }
    dbDrawerReset(); /* ai.db13 切dock抽屉复位后正常切主界面 */
    stCloseAllPanels();   /* stale.dockclose2 切dock先关失效扫描,查询守卫/同页都不能挡关闭 */
    if (tab != 2) dbQuickPageLeave();   /* ai.quickpageleave 切页清克隆删除钮,只限Chat界面不飞我的页 */
    if (g_queryState == 1 && tab != 0) { dockPillSync(g_newTab, 1); return; }   /* 查询锁页:dock指示同步回当前页 */
    int old = g_newTab;
    if (tab == old && g_pageStrip) {
        /* 同页早退前幂等重申布局(default.selfheal):指示/内容/内部tab
           任一漂移,点当前段即自愈;无动画,不打断长按液态(同段指示不重设) */
        ceNoAnim(^{
            for (int i = 0; i < 5; i++) { id_t pg = dockPageOf(i);
                if (pg) vBool(pg, "setHidden:", i != tab); }
            if (g_topFade) vBool(g_topFade, "setHidden:", tab == 2);
            if (g_pageW > 0) { id_t layer = m0(g_pageStrip, "layer");
                if (layer) m2(layer, "setValue:forKeyPath:",
                              numd(-tab * g_pageW), ns("transform.translation.x")); }
        });
        dockPillSync(tab, 0);
        if (tab == 0) scanBodyHeal("dock-sametab"); /* ai.db80 同页点查ID段自愈空白 */
        if (tab == 2) { dockUnreadClear(); g_museActive = 1; dbAvatarPauseSync();
            /* build331 同页点Chat自愈:冷启动/重启后页未建或挂旧页时补建补挂,
               不再空白进不去(正常已建不重复挂) */
            if (!g_museBuilt || g_musePage != g_musePageFwd) {
                museBuildLazy(); museEnsure();
            } }   /* avatar.live:同页点按重发恢复,动画卡住点一下自愈 */
        return;
    }
    { static const char *tn[5] = {"查ID", "图标包", "Chat", "维护", "我的"}; /* dock.chat 切页日志页名同步 */
      crumbLog("操作: 切到%s页 dock.frameperf", tn[tab]); /* I级同步落盘降T级攒批 */ }       /* 点当前页直接忽略，不走刷新异常路径 */
    if (old == 2 && tab != 2) dbRestoreOnLeave();   /* 回复没完中途切走:记下,切回提示恢复 */
    if (tab != 2) { g_museActive = 0; g_dbInputWantFocus = 0; } /* 切走Muse页收键盘且不记光标意图 */
    dismissKeyboard();
    g_museActive = (tab == 2);
    g_curDockTab = tab;
    if (tab == 2) dockUnreadClear(); else dockBadgeSync(0);
    dbEvalFwdIdle(tab != 2);
    dbAvatarPauseSync();   /* 头像只在Claude页可见时跑rAF/tick heat.avatar */
    if (tab == 1) { packPageEnsure(); rowChunkResumeIfNeeded(); }   /* pack.lag 先建壳再播切页过渡,数据延后填 */
    if (tab == 0 || tab == 1) decodeTimerResume();   /* 查ID网格/图标包缩略图解码 */
    if (tab == 0 || tab == 1 || tab == 2) glassTimerResume();
    if (tab == 2) museBuildLazy();
    if (tab == 2) dbRestoreOnEnter();   /* 中途退出后进入:先提示正在恢复上次会话 */
    /* switch.freeze 历史渲染/状态/代理延settle(见onDockSettle),切页首帧先行不卡 */
    if (tab == 2 && aiCurIdx() > 0) dbShowWeb(0, 0);   /* dock.flashpark 当前非Claude:切回中间页先停放Claude网页层,只显当前助手一层不重叠闪 */
    if (tab == 2) museEnsure();                /* 首次进Muse 页才建 webview 并加载，之后切回不重载 */
    if (g_dockPending >= 0 && g_dockPending != tab) {
        g_dockPending = -1;
        if (g_actionTarget && K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doDockApply:"), NULL);
    }
    /* stale.nooverlap 切页不横滑:旧版strip平移两页同屏重叠+全页玻璃逐帧
       重采样=视频里切页重叠闪/卡;现只显目标页即时定位,胶囊仍滑动,
       无两页同屏、无中间页玻璃重采样。
       stale.nooverlap2 上轮没修净:layer setValue transform触发隐式
       动画(只删dock.strip自命名动画删不掉隐式动画),目标页仍整页
       滑入与背景/dock重叠闪(22:45真机一样没修复)。现CATransaction
       关隐式动画+removeAllAnimations+隐藏/定位同一事务即时完成。 */
    {
        id_t txn = K("CATransaction");
        if (txn && respondsTo(txn, "begin")) v0(txn, "begin");
        if (txn && respondsTo(txn, "setDisableActions:")) vBool(txn, "setDisableActions:", 1);
        ceNoAnim(^{
            for (int i = 0; i < 5; i++) { id_t pg = dockPageOf(i); if (!pg) continue;
                /* dock.noflash 旧页残留入场动画先清,隐藏与显目标同一事务,
                   不让旧动画在新页上回放造成重叠闪 */
                id_t pl = m0(pg, "layer");
                if (pl && respondsTo(pl, "removeAllAnimations")) v0(pl, "removeAllAnimations");
                if (pl) vFloat(pl, "setOpacity:", 1.0f);
                if (i != tab) {   /* switch.freeze 旧页子视图错峰动画一并清,
                                     快速连切不留presentation残影继续采样 */
                    id_t subs = respondsTo(pg, "subviews") ? m0(pg, "subviews") : NULL;
                    unsigned long sn = subs ? countOf(subs) : 0;
                    if (sn > 32) sn = 32;
                    for (unsigned long si = 0; si < sn; si++) {
                        id_t sv = atIndex(subs, si);
                        id_t sl = sv ? m0(sv, "layer") : NULL;
                        if (sl && respondsTo(sl, "removeAnimationForKey:")) {
                            v1(sl, "removeAnimationForKey:", ns("dock.row.x"));
                            v1(sl, "removeAnimationForKey:", ns("dock.row.op"));
                        }
                    }
                }
                vBool(pg, "setHidden:", i != tab); }
            if (g_topFade) vBool(g_topFade, "setHidden:", tab == 2);
            if (g_pageStrip && g_pageW > 0) {
                id_t layer = m0(g_pageStrip, "layer");
                if (layer) {
                    if (respondsTo(layer, "removeAllAnimations")) v0(layer, "removeAllAnimations");
                    m2(layer, "setValue:forKeyPath:", numd(-tab * g_pageW),
                       ns("transform.translation.x"));
                }
            }
        });
        if (txn && respondsTo(txn, "commit")) v0(txn, "commit");
    }
    g_newTab = tab;
    /* 恢复切页过渡(2026-12-26用户定):定位仍即时防两页重叠,
       目标页方向性滑入+淡入+子视图错峰全保留,优化不砍动画。
       dock.noflash 整页0淡入改dock专用轻淡入,修04:18视频切换屏闪 */
    g_dockFramePre = caNow() - g_dockFrameT0; /* dock.frameperf 首帧前同步活 */
    { id_t pg = dockPageOf(tab); if (pg && old >= 0 && old != tab) dockPageTransition(pg, tab > old); }
    /* old=-1 首次定位(启动默认页):开屏盖着即时落位,不播切页过渡 */
    if (!g_pageStrip || g_pageW <= 0) {
        dockPillSync(tab, 1);
        onDockSettle(NULL, NULL,
                     mLong(K("NSNumber"), "numberWithInt:", g_dockTransGen));   /* 无strip兜底五页都刷新,带代次防旧回调 */
        return;
    }
    double dur = CE_ANIM_PAGE;
    dockPillSyncDur(tab, 1, dur);
    int gen = ++g_dockTransGen;
    if (g_actionTarget) {
        /* send.switch settle走common modes,切页动画/tracking期不饿死 */
        g_dockFrameDue = caNow() + dur + 0.03; /* dock.frameperf settleLag基准 */
        dbLater("doDockSettle:",
                mLong(K("NSNumber"), "numberWithInt:", gen), dur + 0.03);
    } else onDockSettle(NULL, NULL,
                        mLong(K("NSNumber"), "numberWithInt:", gen));
    uiStateSave();   /* snapshot 切页落盘 */
}
/* dock 原生分段回调：长按拖动中 valueChanged 连续触发，立即切页会打断
   系统液态玻璃折射。防抖 0.35s，松手停稳后再切页（同主页分段做法）。 */
static void onDockApply(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (dbDrawerActive()) { g_dockPending = -1; dockPillSync(g_newTab, 1); return; } /* ai.db17 抽屉打开dock禁用 */
    if (g_dockPending >= 0 && g_dockPending != g_newTab) newShowTab(g_dockPending);
    else stCloseAllPanels();   /* stale.dockclose2 点当前页也关失效扫描 */
    g_dockPending = -1;
}
/* 同段点按不发 ValueChanged(失效扫描在维护页打开,点维护段无回调),
   TouchUpInside 兜底:点 dock 任意段先关失效扫描 stale.dockclose2 */

static void onDockAvatar(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    newShowTab(2); /* 2.7 点中间头像进 Chat */
}
static void onDockTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    stCloseAllPanels();   /* dock.nopanel 点击只切页/关扫描,不弹功能面板 */
}
static void onDockChanged(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long seg = (sender && respondsTo(sender, "selectedSegmentIndex"))
             ? mLL(sender, "selectedSegmentIndex") : -1;
    if (seg < 0 || seg > 4) return;
    if (dbDrawerActive() && seg != g_newTab) { /* ai.db17 抽屉打开dock禁用不能跳转 */
        g_dockPending = -1; dockPillSync(g_newTab, 1);
        crumbLog("ai.db17 抽屉打开dock禁用 seg=%ld cur=%d", seg, g_newTab);
        return;
    }
    stCloseAllPanels();   /* stale.dockclose2 dock一变先关失效扫描,不等防抖切页 */
    if (g_queryState == 1 && seg != 0) {   /* 查询中不切页:指示弹回查ID页+轻提示,防以为dock坏了 */
        g_dockPending = -1; dockPillSync(g_newTab, 1);
        static double lockNoteAt = 0;
        double nowT = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
        if (nowT - lockNoteAt > 2.0) { lockNoteAt = nowT;
            showNotice("查询中", "查完自动解锁，先等这一批结果出来。", 3); }
        return;
    }
    crumbLog("dock原生分段长按液态同未确认 seg=%ld", seg);
    g_dockPending = (int)seg;
    if (g_actionTarget) {
        if (K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doDockApply:"), NULL);
        /* send.switch apply走common modes,发送后立即点dock不被tracking饿死 */
        dbLater("doDockApply:", NULL, 0.03);   /* 点按近乎立即切，指示与页面同步；长按拖动靠presentation接续 */
    } else onDockApply(NULL, NULL, NULL);
}
/* ---------- 精选图标包目录数据（保留：我的收藏未下载段在读） ----------
   发现页已删，此目录只供「我的收藏/我的下载」展示未下载占位；
   后续接服务器时 GET 目录返回同结构 JSON 替换静态目录。 */
typedef struct {
    const char *id;          /* 商店唯一 ID，服务器目录主键 */
    const char *name;        /* 包名（与本地 图标包/<name> 对应） */
    const char *desc;        /* 一句话介绍 */
    int count;               /* 张数（本地有包时以实际张数为准） */
    const char *coverUrl;    /* 封面图 URL，空=用本地包前 4 张拼封面 */
    const char *downloadUrl; /* zip 下载 URL，空=未上架占位 */
    const char *version;     /* 包版本，服务器更新比对用 */
} StorePack;
static const StorePack g_storePacks[] = {
    {"builtin-hachiware-doodle", BUILTIN_PACK_NAME, "内置小八涂鸦素材，装完就能用", 52, "", "", "1.0"},
    {"hachiware-doodle-500", "小八涂鸦图标包", "500 个涂鸦风图标，文件名按 Bundle ID 绑定", 500, "", "", "1.0"},
    {"coming-soon-1", "更多图标包", "服务器图标包下载筹备中", 0, "", "", ""},
    {"coming-soon-2", "作者精选", "后续上架，敬请期待", 0, "", "", ""},
};
#define STORE_PACK_N (int)(sizeof(g_storePacks) / sizeof(g_storePacks[0]))
static int storeLocalPackIdx(const char *name) {
    for (int i = 0; i < g_packN; i++)
        if (!g_packDisabled[i] && strEqNoCase(g_packName[i], name)) return i;
    return -1;
}
/* ---------- 共用底层（发现页已删，以下被保留页调用，勿删） ----------
   g_vpnField/List/Status/Gen/Busy：线路管理(19/35e)状态；
   discCloseModal：VPN 状态清理+旧弹窗关闭（20 onDiscAction VPN 分发在用）；
   discSaveToAlbum：聊天抠图保存(35e)；discSharePaths：投稿/日志/VPN导出/
   失效扫描/聊天菜单共用系统分享。 */
static id_t g_vpnField, g_vpnList, g_vpnStatus;
static volatile int g_vpnGen, g_vpnBusy;
static id_t g_discMask, g_discCard;
/* 保存到相册完成回调（成功/失败都给明确提示，不静默） */
static void onDiscSaved(id_t self, SEL_T cmd, id_t image, id_t error, void *ctx) {
    (void)self; (void)cmd; (void)image; (void)ctx;
    if (error) showNotice("保存失败", "没能存进相册，请在系统设置里允许本应用添加照片后再试。", 0);
    else showNotice("已保存到相册", "打开相册就能看到，设壁纸时从相册里选这张。", 1);
}
static void discSaveToAlbum(id_t img) {
    if (!img) { showNotice("还没有图片", "先选一张图或等预览生成后再保存。", 2); return; }
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", 1);
    id_t phCls = K("PHPhotoLibrary");
    if (!phCls) { showNotice("保存失败", "相册组件不可用。", 0); return; }
    v0(img, "retain");
    /* UI 提示统一切主队列(授权/完成回调都在任意队列);_Block_copy 的副本
       传给 API 后释放我方引用(API 自己会 copy),防逐次泄漏 */
    void (^noteMain)(const char *, const char *, int) =
        ^(const char *title, const char *msg, int okFlag) {
        void (^note)(void) = ^(void) { showNotice(title, msg, okFlag); };
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq) {
            void *cp = _Block_copy(note);
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                mq, S("addOperationWithBlock:"), cp);
            _Block_release(cp);
        } else note();
    };
    void (^go)(void) = ^(void) {
        id_t lib = m0(phCls, "sharedPhotoLibrary");
        __block int created = 0;   /* change 里到底建没建 creation request */
        void (^change)(void) = ^(void) {
            id_t reqCls = K("PHAssetCreationRequest");
            if (reqCls && respondsTo(reqCls, "creationRequestForAssetFromImage:"))
                created = m1(reqCls, "creationRequestForAssetFromImage:", img) != NULL;
        };
        void (^done)(signed char, id_t) = ^(signed char ok, id_t err) {
            (void)err;
            /* 没建 request 时 performChanges 也会报 ok,不许冒充已保存 */
            if (ok && created)
                noteMain("已保存到相册", "打开相册就能看到，设壁纸时从相册里选这张。", 1);
            else
                noteMain("保存失败", "没能存进相册，请在系统设置里允许本应用添加照片后再试。", 0);
            v0(img, "release");
        };
        if (lib && respondsTo(lib, "performChanges:completionHandler:")) {
            void *cpChange = _Block_copy(change);
            void *cpDone = _Block_copy(done);
            ((void (*)(id_t, SEL_T, void *, void *))objc_msgSend)(
                lib, S("performChanges:completionHandler:"), cpChange, cpDone);
            _Block_release(cpChange);
            _Block_release(cpDone);
        } else {
            v0(img, "release");
            noteMain("保存失败", "相册组件不可用。", 0);
        }
    };
    if (respondsTo(phCls, "requestAuthorizationForAccessLevel:handler:")) {
        void (^handler)(long) = ^(long status) {
            if (status == 3 || status == 4) { go(); return; }
            v0(img, "release");
            noteMain("保存失败", "相册添加权限未授予，请到系统设置允许后重试。", 0);
        };
        void *cpHandler = _Block_copy(handler);
        ((void (*)(id_t, SEL_T, long, void *))objc_msgSend)(
            phCls, S("requestAuthorizationForAccessLevel:handler:"),
            1L /* addOnly */, cpHandler);
        _Block_release(cpHandler);
    } else go();
}
/* 分享一组文件（系统分享面板；文件同时已在沙盒里，分享失败也能去「文件」取） */
static void discSharePaths(id_t *paths, int n) {
    id_t cls = K("UIActivityViewController");
    if (!cls || n <= 0) { showNotice("分享不可用", "系统分享面板打不开，文件已保留在应用内。", 2); return; }
    id_t items = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < n; i++) {
        if (!paths[i]) continue;
        id_t url = m1(K("NSURL"), "fileURLWithPath:", paths[i]);
        if (url) v1(items, "addObject:", url);
    }
    if (!items || countOf(items) == 0) { showNotice("分享不可用", "找不到要分享的文件。", 2); return; }
    id_t vc = m2(m0(cls, "alloc"), "initWithActivityItems:applicationActivities:", items, NULL);
    id_t win = ceKeyWindow();
    
    id_t host = win ? m0(win, "rootViewController") : NULL;
    if (!vc || !host) { showNotice("分享不可用", "没有活动窗口，文件已保留在应用内。", 2); return; }
    if (respondsTo(vc, "popoverPresentationController")) {
        id_t pop = m0(vc, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:")) v1(pop, "setSourceView:", m0(host, "view"));
    }
    vPresent(host, "presentViewController:animated:completion:", vc, 1);
}
