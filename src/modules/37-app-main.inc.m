
/* build333 软重启标志:buildUI复用现窗口只换根VC+跳开屏,finishBootUI
   不弹历史/不跑启动重活。iOS不许App杀进程自重启,进程内重建界面与
   聊天页资源+恢复当前页/AI即上限,不假装系统级重启。 */
static int g_ceSoftRestart333;
static int g_ceSafeLaunch389; /* build389 启动崩循环兜底:上次未到稳定点则本轮跳开屏/重活/自动扫描 */
static void buildUI(void) {
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double margin = CE_PAGE_MARGIN;   /* beta1五页边距12与dock对齐 */
    double cw = W - margin * 2;

    /* 黑边根因修复：无 windowScene 的 UIWindow 在新系统上会被按兼容尺寸收缩。
       优先 initWithWindowScene: 绑定当前 scene，再铺满 scene 窗口 bounds。 */
    id_t win = NULL;
    /* build333 软重启复用现窗口:旧路隐藏旧窗+新建窗口,新窗装配期
       无可见窗口/旧全局指旧树易崩=点重启直接退出不回来。同窗换根
       VC,窗口恒可见,旧树在新根装上后由系统释放。 */
    if (g_ceSoftRestart333 && g_mainWindow) win = g_mainWindow;
    id_t app = m0(K("UIApplication"), "sharedApplication");
    id_t scenes = (app && respondsTo(app, "connectedScenes")) ? m0(app, "connectedScenes") : NULL;
    id_t scene = g_scene ? g_scene : ((scenes && respondsTo(scenes, "anyObject")) ? m0(scenes, "anyObject") : NULL);
    if (!win && scene && respondsTo((id_t)C("UIWindow"), "alloc")) {
        id_t w = m0((id_t)C("UIWindow"), "alloc");
        if (w && respondsTo(w, "initWithWindowScene:"))
            win = m1(w, "initWithWindowScene:", scene);
    }
    if (!win) win = initFrame(C("UIWindow"), sb);
    vR(win, "setFrame:", sb);
    v1Long(win, "setAutoresizingMask:", 18);   /* flexibleWidth|flexibleHeight */
    id_t vc = m0(m0(g_rootVCCls, "alloc"), "init");
    g_mainWindow = win;
    ceThemeApplyToWindow(win);   /* theme.dark 首帧即按存档主题,无浅闪 */
    v1(win, "setRootViewController:", vc);
    v1(win, "setBackgroundColor:", ceSplashBGColor()); /* build425 */
    traceRect("UI screen", sb);
    traceFrame("UI window", win);

    id_t root = m0(vc, "view");
    g_rootView = root;
    installKeyboardTap(root);   /* 点空白收键盘（控件触摸由 delegate 放行） */
    vR(root, "setFrame:", sb);
    v1Long(root, "setAutoresizingMask:", 18);
    v1(root, "setBackgroundColor:", ceSplashBGColor()); /* build425 */
    traceFrame("UI root", root);
    /* 超铺背景：四边各多铺 8pt，系统若把窗口内缩几 pt，露出的也是 App 底色不是黑边 */
    {
        id_t over = initFrame(C("UIView"), RECT(-8, -8, W + 16, H + 16));
        v1(over, "setBackgroundColor:", ceSplashBGColor()); /* build425 */
        v1Long(over, "setAutoresizingMask:", 18);
        v1(root, "addSubview:", over);
    }
    /* build425 首帧接管(DawnUI 设计):开屏在建五页/网页等重活之前
       先挂上并 flush 提交首帧,系统静态启动图只露进程拉起那一下,
       之后全程主题开屏动画(render server 播,主线程建页不挡);
       旧路 makeKeyAndVisible 后同步建完整页才挂开屏,中间整屏
       奶油空白。软重启/安全启动不挂。 */
    if (!g_ceSoftRestart333 && !g_ceSafeLaunch389) showSplash();
    v0(win, "makeKeyAndVisible");
    { id_t cat = K("CATransaction");
      if (cat && respondsTo(cat, "flush")) v0(cat, "flush"); }
    trace("STEP ui.bg.begin");
    installDotsBackground(root, W, H);            /* 2.5视频皮浅蓝灰底 */
    trace("STEP ui.bg.ok");

    id_t cText = ceInk();
    id_t cSubText   = ceMuted();
    id_t cCardBg  = ceCard();
    id_t cAccent  = ceAccent();
    (void)m0(K("UIColor"), "whiteColor");

    /* 2.5视频式页头:身份色小圆点+左对齐大标题+灰副题,去眉题竖线旧皮 */
    {
        { id_t bar = initFrame(C("UIView"), RECT(CE_DOCK_MARGIN, 66, 8, 8));
          v1(bar, "setBackgroundColor:", ceAccent());
          roundView(bar, 4); vBool(bar, "setClipsToBounds:", 1);
          vBool(bar, "setUserInteractionEnabled:", 0);
          v1(root, "addSubview:", bar); }
        id_t eye = initFrame(C("UILabel"), RECT(margin + 16, 44, cw - 20, 12)); vBool(eye, "setHidden:", 1);
        { id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
          id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:", 9.0, 0.34);
          if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
          if (attrs) { m2(attrs, "setObject:forKey:", ceAccent(), ns("NSColor"));
                       m2(attrs, "setObject:forKey:", numd(2.2), ns("NSKern")); }
          id_t at = m0((id_t)C("NSAttributedString"), "alloc");
          at = (at && respondsTo(at, "initWithString:attributes:"))
              ? m2(at, "initWithString:attributes:", ns("IDICONSTUDIO · BUNDLE ID"), attrs) : NULL;
          if (at) v1(eye, "setAttributedText:", m0(at, "autorelease"));
          else v1(eye, "setText:", ns("IDICONSTUDIO · BUNDLE ID")); }
        vBool(eye, "setUserInteractionEnabled:", 0);
        v1(root, "addSubview:", eye);
        g_titleLabel = initFrame(C("UILabel"), RECT(CE_DOCK_MARGIN + 16, 54, cw - 20, 42));
        { id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
          id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:", 30.0, 0.42);
          if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
          if (attrs) { m2(attrs, "setObject:forKey:", ceInk(), ns("NSColor"));
                       m2(attrs, "setObject:forKey:", numd(0.2), ns("NSKern")); }
          id_t mat = m0((id_t)C("NSMutableAttributedString"), "alloc");
          mat = (mat && respondsTo(mat, "initWithString:attributes:"))
              ? m2(mat, "initWithString:attributes:", ns("查ID"), attrs) : NULL;
          if (mat) {
              mat = m0(mat, "autorelease");
              id_t dattrs = m0(K("NSMutableDictionary"), "dictionary");
              if (dattrs && font) m2(dattrs, "setObject:forKey:", font, ns("NSFont"));
              if (dattrs) m2(dattrs, "setObject:forKey:", ceAccent(), ns("NSColor"));
              id_t dot = m0((id_t)C("NSAttributedString"), "alloc");
              dot = (dot && respondsTo(dot, "initWithString:attributes:"))
                  ? m2(dot, "initWithString:attributes:", ns("."), dattrs) : NULL;
              if (dot && respondsTo(mat, "appendAttributedString:"))
                  v1(mat, "appendAttributedString:", m0(dot, "autorelease"));
              v1(g_titleLabel, "setAttributedText:", mat);
          } else v1(g_titleLabel, "setText:", ns("查ID")); }
        vBool(g_titleLabel, "setUserInteractionEnabled:", 0);
        v1(root, "addSubview:", g_titleLabel);
    }

    /* 必看·版本介绍只留「我的」页一处，制作页不重复入口 */

    g_statusLabel = initFrame(C("UILabel"), RECT(CE_DOCK_MARGIN, 94, cw - 20, 16));   /* beta1副题左线对齐dock */
    v1(g_statusLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.1));
    v1(g_statusLabel, "setTextColor:", cSubText);
    v1(root, "addSubview:", g_statusLabel);

    /* 输入卡：60 高，内边距 12，输入框 38 */
    double inputTop = 114.0, cardH = 60.0; /* 输入卡已整合进商店搜索页签，此处仅留内部字段 */
    id_t inputCard = initFrame(C("UIView"), RECT(margin, inputTop, cw, cardH));
    g_inputCard = inputCard;
    applyGlass(inputCard, CE_CARD_RADIUS, ceCard(), 0.10, 0, cCardBg);
    roundView(inputCard, CE_CARD_RADIUS);
    addShadow(inputCard, CE_CARD_SHADOW, 16, 5);
    vBool(inputCard, "setHidden:", 1);   /* 不再显示：查询整合进内嵌商店搜索页签 */
    v1(root, "addSubview:", inputCard);

    double pad = 12.0, qBtnW = 68.0, fieldH = 38.0;
    double fieldY = (cardH - fieldH) / 2.0;
    g_inputField = initFrame(C("UITextField"), RECT(pad, fieldY, cw - pad * 2 - qBtnW - 8, fieldH));
    v1(g_inputField, "setPlaceholder:", ns("输入 App 名字或 Bundle ID，空格或 / 分隔多个"));
    v1(g_inputField, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.05));
    vBool(g_inputField, "setAdjustsFontSizeToFitWidth:", 1);
    mD(g_inputField, "setMinimumFontSize:", 11.0);
    v1(g_inputField, "setTextColor:", cText);
    v1Long(g_inputField, "setBorderStyle:", 0);
    v1Long(g_inputField, "setClearButtonMode:", 1);
    v1Long(g_inputField, "setReturnKeyType:", 9);
    v1Long(g_inputField, "setAutocorrectionType:", 1);
    v1Long(g_inputField, "setAutocapitalizationType:", 0);
    glassField(g_inputField, 13);
    /* 开始输入即取消空输入的红色/抖动提示 */
    vTarget(g_inputField, "addTarget:action:forControlEvents:", g_actionTarget, S("doFieldEdit"), 131072UL);  /* EditingChanged = 1<<17 */
    if (g_actionTarget) vTarget(g_inputField, "addTarget:action:forControlEvents:", g_actionTarget, S("doQuery"), 524288UL);  /* 键盘前往键 */
    if (g_actionTarget && respondsTo(g_actionTarget, "doInputChanged:"))
        vTarget(g_inputField, "addTarget:action:forControlEvents:", g_actionTarget, S("doInputChanged:"), 131072UL);  /* 输入变化：已入库实时定位 */
    id_t lpad = initFrame(C("UIView"), RECT(0, 0, 11, fieldH));
    v1(g_inputField, "setLeftView:", lpad);
    v1Long(g_inputField, "setLeftViewMode:", 3);
    v1(inputCard, "addSubview:", g_inputField);

    id_t queryBtn = btnPrimary("查询", RECT(cw - pad - qBtnW, fieldY, qBtnW, fieldH), 16.0);
    v1(inputCard, "addSubview:", queryBtn);

    /* 底部操作区：主入口 / 2×2 网格 / 危险操作，全部贴底算，最大化结果区；小屏自动收一档 */
    int compact = (H < 740.0);
    (void)compact;
    double resultTop = 114.0;   /* 标题区收紧，商店占满到 dock 上方 */
    double bodyH = (H - 112.0) - 10.0 - resultTop;   /* 2.5:图标包升格tab1,查ID页不再放主按钮 */
    if (bodyH < 120.0) bodyH = 120.0;   /* 小屏也不许结果卡压住主按钮 */

    double qcw = W - CE_DOCK_MARGIN * 2;   /* beta1查询页与dock同宽同左右边 */
    id_t resultCard = initFrame(C("UIView"), RECT(CE_DOCK_MARGIN, resultTop, qcw, bodyH));
    g_homeCard = resultCard; g_homeCardW = qcw; g_homeListTop = 66.0;
    g_homeLogH = 26.0; g_homeInset = 10.0; g_homeBodyH = bodyH;
    /* 制作页背景不割裂:主体不再垫整块玻璃卡,透明透出 root 常驻背景,
       只有胶囊/行/底栏控件各自液态玻璃,背景连贯滑过 */
    v1(resultCard, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(resultCard, "setOpaque:", 0);
    vBool(resultCard, "setClipsToBounds:", 0);   /* 制作页滚动扩到dock下不裁切 */
    v1(root, "addSubview:", resultCard);

    /* 汇总框：所有非列表信息都收在这一块 */
    double inset = 10.0, sumH = compact ? 36.0 : 46.0;
    double sw = cw - inset * 2;
    id_t sumBox = initFrame(C("UIView"), RECT(inset, inset, sw, sumH));
    applyGlass(sumBox, CE_ROW_RADIUS, ceTint(), 0.10, 0, ceTint());
    roundView(sumBox, CE_ROW_RADIUS);
    vBool(sumBox, "setHidden:", 1);   /* 统计卡去掉：计数只在我的库分段标签 */
    v1(resultCard, "addSubview:", sumBox);

    g_homeSum = initFrame(C("UILabel"), RECT(12, 3, sw - 24 - 118, sumH - 6));
    v1(g_homeSum, "setText:", ns("数据库为空"));
    v1(g_homeSum, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.5, 0.26));
    v1(g_homeSum, "setTextColor:", cText);
    vBool(g_homeSum, "setAdjustsFontSizeToFitWidth:", 1);
    v1(sumBox, "addSubview:", g_homeSum);

    g_homeSumSub = initFrame(C("UILabel"), RECT(sw - 12 - 118, 3, 118, sumH - 6));
    v1(g_homeSumSub, "setText:", ns("点行勾选 · 可多选"));
    v1(g_homeSumSub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.5, 0.08));
    v1(g_homeSumSub, "setTextColor:", cSubText);
    v1Long(g_homeSumSub, "setTextAlignment:", 2);
    v1(sumBox, "addSubview:", g_homeSumSub);

    /* 列表：只放 应用名 + Bundle ID（+ 官方图标） */
    double logH = 26.0;
    double listTop = inset + sumH + 10.0;
    double listH = bodyH - listTop - logH - inset - 8.0;
    if (listH < 90) listH = 90;
    g_homeListH = listH;
    g_homeList = initFrame(C("UIScrollView"), RECT(0, listTop, cw, listH));
    v1(g_homeList, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    styleScrollIndicator(g_homeList, 4, 4, 2);
    kbScroll(g_homeList);
    v1(resultCard, "addSubview:", g_homeList);

    /* 底部一行摘要：只留最近一条关键信息，长清单不再铺满界面 */
    id_t logBox = initFrame(C("UIView"), RECT(inset + 2, listTop + listH + 6.0, sw - 4, logH));
    g_homeLogBox = logBox;
    g_homeListTop = listTop; g_homeLogH = logH; g_homeInset = inset; g_homeBodyH = bodyH;
    v1(logBox, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(logBox, "setHidden:", 1);   /* sig/日志行去掉，状态走标题区与弹窗 */
    v1(resultCard, "addSubview:", logBox);

    id_t dot = initFrame(C("UIView"), RECT(2, 10, 6, 6));
    v1(dot, "setBackgroundColor:", tinted(cAccent, 0.55));
    roundView(dot, 3);
    v1(logBox, "addSubview:", dot);

    g_logLabel = initFrame(C("UILabel"), RECT(16, 2, sw - 28, logH - 4));
    v1(g_logLabel, "setText:", ns("准备就绪"));
    v1(g_logLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.06));
    v1(g_logLabel, "setTextColor:", cSubText);
    vBool(g_logLabel, "setAdjustsFontSizeToFitWidth:", 1);
    mD(g_logLabel, "setMinimumScaleFactor:", 0.9);
    v1(logBox, "addSubview:", g_logLabel);

    id_t target = g_actionTarget;
    if (target && respondsTo(target, "doQuery"))
        vTarget(queryBtn, "addTarget:action:forControlEvents:", target, S("doQuery"), BTN_EVENT_TOUCH_UP);

    /* 联系方式挪到「我的」页，制作页底部只干活 */

    /* 入场：错峰淡入上移，主按钮最后落位 */
    trace("STEP ui.layout.ok");
    popIn(resultCard, 0.05, 14);
    /* 图标包主按钮不动:不加入场位移,落位即原位 */

    buildNewPages(root, W, H);                   /* 2.5五页 + 底部悬浮导航 */
    scanEmbedInit(g_homeCard);                   /* 简易官方 App Store 内嵌查ID页主体 */
    if (g_ceSoftRestart333) {
        /* build333 软重启不播开屏:界面已重建直接可用,开屏盖住像退出卡住 */
        crumbLog("build333 软重启跳开屏 tab=%d ai=%s", g_newTab, aiCurName());
        return;
    }
    /* 离线版:无登录/注册/激活/游客,直接进主界面 */
    /* 去冗余:死代码34函数+冗余资源已清理,功能不变 */
    /* 去冗余:死代码34函数+冗余资源已清理,功能不变 */
    if (!g_ceSafeLaunch389) { /* build425 开屏已首帧挂好,提最前;没挂上兜底补挂 */
        if (g_splash) v1(root, "bringSubviewToFront:", g_splash);
        else showSplash();
    }
}

static signed char appLaunched(id_t self, SEL_T cmd, id_t app, id_t options) {
    (void)self; (void)cmd; (void)app; (void)options;
    { id_t ud389=m0(K("NSUserDefaults"),"standardUserDefaults");
      if (ud389 && respondsTo(ud389,"integerForKey:")) {
        long g389=((long(*)(id_t,SEL_T,id_t))objc_msgSend)(ud389,S("integerForKey:"),ns("ce.launch.guard389"));
        g_ceSafeLaunch389 = (g389>=1);
        ((void(*)(id_t,SEL_T,long,id_t))objc_msgSend)(ud389,S("setInteger:forKey:"),g389+1,ns("ce.launch.guard389"));
        if (respondsTo(ud389,"synchronize")) m0(ud389,"synchronize");
      } }
    preparePaths();
    ceInstallFocusGate431();   /* build431 焦点门+小按钮触控区启动即装 */
    ceHeartbeatEnsure();   /* build204 phys_footprint心跳1s面包屑 */
    storeEnsureOpen();   /* P2:启动早期打开 SQLite 仓储+旧数据迁移(数据正确性,不延后) */
    pendRestoreOnce();   /* 未确认 ID 启动恢复(落盘持久化,杀进程不丢) */
    installDiagnostics();
    /* 重活延后首帧后:内置包释放/名单模板/容器全盘扫描/上次轨迹
       不堵 appLaunched 与开屏首帧,finishBootUI 按开屏退场时刻排程;
       内置包在图标页另有按需 ensureBuiltinPack 兜底(13) */
    {
        id_t nc = m0(K("NSNotificationCenter"), "defaultCenter");
        if (nc && g_actionTarget && respondsTo(g_actionTarget, "doGlassChanged:")) {
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
                nc, S("addObserver:selector:name:object:"), g_actionTarget, S("doGlassChanged:"),
                ns("UIAccessibilityReduceTransparencyStatusDidChangeNotification"), NULL);
        }
    }
    /* UI 等 scene 连接后建（window 绑 scene 才不被系统内缩出黑边）；
       0.6s 内 scene 没来则走兜底，避免黑屏。 */
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doFallbackBuild"), NULL, 2.0);
    trace("STEP ui.ready");
    return 1;
}
static int g_bootHeavyDone;
static void onBootHeavy(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_bootHeavyDone) return;
    if (g_splash || caNow() < g_splashRevealUntil) {
        /* 开屏动画未退完不抢主线程,0.4s 后再试(动画不砍不卡) */
        if (g_actionTarget && respondsTo(g_actionTarget, "doBootHeavy"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doBootHeavy"), NULL, 0.4);
        return;
    }
    g_bootHeavyDone = 1;
    crumbLog("开屏延后重活: 内置包/模板/容器扫描 splash.defer");
    ensureNamesTemplate();
    ensureBuiltinPack();          /* 内置素材包首次自动释放 */
    loadPreviousTrace();
    scanContainer();
    traceNum("STEP boot.scan.count=", g_count);
}

static void onBootDeferred(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_homeBootBuilt) return;
    if (g_splash || caNow() < g_splashRevealUntil) {
        if (g_actionTarget && respondsTo(g_actionTarget, "doBootDeferred"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doBootDeferred"), NULL, 0.4);
        return;
    }
    g_homeBootBuilt = 1;
    { id_t ud389=m0(K("NSUserDefaults"),"standardUserDefaults"); if(ud389) ((void(*)(id_t,SEL_T,long,id_t))objc_msgSend)(ud389,S("setInteger:forKey:"),(long)0,ns("ce.launch.guard389")); }
    crumbLog("开屏延后重活: 主页列表开屏退场后建 splash.defer");
    rebuildHomeList();
    rebuildLog();
}
static void finishBootUI(void) {
    if (g_ceSoftRestart333) {
        /* build333 软重启收尾:主页列表延一帧重建,不跑
           启动重活(内置包/容器扫描已做过),界面先可用 */
        if (g_actionTarget && respondsTo(g_actionTarget, "doBootDeferred"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doBootDeferred"), NULL, 0.05);
        crumbLog("build333 软重启收尾延后建主页列表");
        return;
    }
    /* 日志定位开屏卡:主页204条列表原在开屏装好后立刻同步重建,堵住首帧
       解冻定时,静态覆盖层停住像卡死。延到开屏+退场完;先跳过先进制作页
       由onDockSettle建,g_homeBootBuilt防重复。ID 数据默认保留。 */
    if (g_splash && g_actionTarget && respondsTo(g_actionTarget, "doBootDeferred")) {
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doBootDeferred"), NULL, 0.4);
    } else {
        g_homeBootBuilt = 1;
        rebuildHomeList();
        rebuildLog();
    }
    if (g_storeErr[0])   /* P2:仓储打开失败界面提示,旧文件不动 */
        showNotice("本地数据库提示", g_storeErr, 2);
    if (g_ceSafeLaunch389) { /* build389 安全启动跳容器扫描等重活 */ }
    else if (g_actionTarget && respondsTo(g_actionTarget, "doBootHeavy"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doBootHeavy"), NULL, g_splash ? 0.4 : 0.05);
    else onBootHeavy(NULL, NULL, NULL);
    /* 移植C:代理蒙版/探活已删(35c 不再 include),登录态由新核心网页桥判定 */
    if (!g_ceSafeLaunch389) stxAutoScanCheckOnLaunch(); /* build389 */
    if (g_ceSafeLaunch389) { id_t ud389=m0(K("NSUserDefaults"),"standardUserDefaults"); if(ud389) ((void(*)(id_t,SEL_T,long,id_t))objc_msgSend)(ud389,S("setInteger:forKey:"),(long)0,ns("ce.launch.guard389")); }
}
static void onFallbackBuild(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_uiBuilt) return;
    g_uiBuilt = 1;               /* 先置位再建，防布局回调重入重复建 window */
    buildUI();
    finishBootUI();
}
/* 灵动岛/锁屏/外部 idstudio://player 入口:动态调 Swift 桥展开播放器,
   本地包无桥时静默。DawnUI 播放器内页。 */
static void ceOpenPlayerURL(id_t url) {
    if (!url || !respondsTo(url, "absoluteString")) return;
    id_t s = m0(url, "absoluteString");
    const char *u = s && respondsTo(s, "UTF8String") ?
        (const char *)((void *(*)(id_t, SEL_T))objc_msgSend)(s, S("UTF8String")) : NULL;
    /* 只认 idstudio://player 精确入口(可带 ?/# 参数);旧版前缀匹配
       会把 idstudio://playerXYZ 也当播放器入口误开 */
    crumbLog("openURL recv %s", u ? u : "(null)");
    if (!u || (strcmp(u, "idstudio://player") &&
               strncmp(u, "idstudio://player?", 18) &&
               strncmp(u, "idstudio://player#", 18))) return;
    /* build431 灵动岛双入口去重:同一次点按可能经 scene
       openURLContexts + AppDelegate openURL + 冷启动 URLContexts
       多路投递,旧版每路都 presentFromURL 叠弹。1.5s 内同入口
       只认首路;用户收起后真再点岛间隔远超此窗,不受影响。 */
    { static double lastPlayerURL431;
      double now431 = CACurrentMediaTime();
      if (now431 - lastPlayerURL431 < 1.5) {
          crumbLog("openURL player 去重跳过双入口投递");
          return;
      }
      lastPlayerURL431 = now431; }
    id_t cls = C("IDMusicBridge");
    if (cls && respondsTo(cls, "presentFromURL")) {
        crumbLog("openURL player %s", u);
        v0(cls, "presentFromURL");
    } else if (cls && respondsTo(cls, "present")) {
        crumbLog("openURL player(旧桥) %s", u);
        v0(cls, "present");
    } else crumbLog("openURL player 无桥 cls=%p", (void *)cls);
}
static void ceHandleURLContexts(id_t contexts) {
    if (!contexts || !respondsTo(contexts, "allObjects")) return;
    id_t arr = m0(contexts, "allObjects");
    long n = arr && respondsTo(arr, "count") ?
        (long)((long (*)(id_t, SEL_T))objc_msgSend)(arr, S("count")) : 0;
    for (long i = 0; i < n; i++) {
        id_t ctx = ((id_t (*)(id_t, SEL_T, long))objc_msgSend)(
            arr, S("objectAtIndex:"), i);
        if (ctx && respondsTo(ctx, "URL")) ceOpenPlayerURL(m0(ctx, "URL"));
    }
}
static void sceneOpenURLs(id_t self, SEL_T cmd, id_t scene, id_t contexts) {
    (void)self; (void)cmd; (void)scene;
    ceHandleURLContexts(contexts);
}
/* Live Activity 无 URL 时系统投 NSUserActivityTypeLiveActivity。
   此前 scene/app delegate 均未实现 continue,点岛只回原页。
   不写死常量字符串值:按 activityType 含 LiveActivity/widget 判定,
   并记录原值供真机日志核对。 */
static void ceHandleUserActivity(id_t activity) {
    if (!activity) return;
    const char *type = NULL;
    if (respondsTo(activity, "activityType")) {
        id_t t = m0(activity, "activityType");
        if (t && respondsTo(t, "UTF8String"))
            type = (const char *)((void *(*)(id_t, SEL_T))objc_msgSend)(t, S("UTF8String"));
    }
    crumbLog("userActivity recv %s", type ? type : "(null)");
    if (type && !strstr(type, "LiveActivity") && !strstr(type, "live-activity") &&
        !strstr(type, "widget")) return;
    id_t cls = C("IDMusicBridge");
    if (cls && respondsTo(cls, "handleLiveActivityTap")) v0(cls, "handleLiveActivityTap");
    else if (cls && respondsTo(cls, "presentFromURL")) v0(cls, "presentFromURL");
}
static void ceHandleUserActivities(id_t activities) {
    if (!activities || !respondsTo(activities, "allObjects")) return;
    id_t arr = m0(activities, "allObjects");
    long n = arr && respondsTo(arr, "count") ?
        (long)((long (*)(id_t, SEL_T))objc_msgSend)(arr, S("count")) : 0;
    for (long i = 0; i < n; i++)
        ceHandleUserActivity(((id_t (*)(id_t, SEL_T, long))objc_msgSend)(
            arr, S("objectAtIndex:"), i));
}
static void sceneWillContinueActivity(id_t self, SEL_T cmd, id_t scene, id_t type) {
    (void)self; (void)cmd; (void)scene;
    const char *t = type && respondsTo(type, "UTF8String") ?
        (const char *)((void *(*)(id_t, SEL_T))objc_msgSend)(type, S("UTF8String")) : NULL;
    crumbLog("scene willContinueUserActivity %s", t ? t : "(null)");
}
static void sceneContinueActivity(id_t self, SEL_T cmd, id_t scene, id_t activity) {
    (void)self; (void)cmd; (void)scene;
    ceHandleUserActivity(activity);
}
static signed char appContinueActivity(id_t self, SEL_T cmd, id_t app, id_t activity, id_t handler) {
    (void)self; (void)cmd; (void)app; (void)handler;
    ceHandleUserActivity(activity);
    return 1;
}
/* build431 兜底:无 scene 转发时(冷启动/系统直投)AppDelegate 也收 URL */
static signed char appOpenURL(id_t self, SEL_T cmd, id_t app, id_t url, id_t opts) {
    (void)self; (void)cmd; (void)app; (void)opts;
    ceOpenPlayerURL(url);
    return 1;
}
static void sceneConnect(id_t self, SEL_T cmd, id_t scene, id_t session, id_t options) {
    (void)self; (void)cmd; (void)session;
    g_scene = scene;
    /* scene 已连上：取消兜底定时，杜绝双建 UI 竞态 */
    if (g_actionTarget && K("NSObject") &&
        respondsTo(K("NSObject"), "cancelPreviousPerformRequestsWithTarget:selector:object:")) {
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doFallbackBuild"), NULL);
    }
    if (!g_uiBuilt) {
        g_uiBuilt = 1;
        buildUI();
        finishBootUI();
    } else if (g_mainWindow && scene && respondsTo(g_mainWindow, "setWindowScene:")) {
        /* 兜底先建了 UI：把已有 window 补绑到 scene，不重建 */
        v1(g_mainWindow, "setWindowScene:", scene);
    }
    /* 冷启动经 idstudio://player(灵动岛/锁屏)进来:UI 建好后展开播放器 */
    if (options && respondsTo(options, "URLContexts"))
        ceHandleURLContexts(m0(options, "URLContexts"));
    if (options && respondsTo(options, "userActivities"))
        ceHandleUserActivities(m0(options, "userActivities"));
    /* 冷启动只装播放器生命周期观察者,不因已有 Live Activity 自动弹播放器 */
    { id_t cls = C("IDMusicBridge");
      if (cls && respondsTo(cls, "prepareLiveActivityJump"))
          v0(cls, "prepareLiveActivityJump"); }
}
/* UIWindowSceneDelegate 的 window 属性：系统会读写，裸 NSObject 没有会抛异常。
   单 scene，存全局即可。 */
static id_t sceneWindowGet(id_t self, SEL_T cmd) { (void)self; (void)cmd; return g_mainWindow; }
static void sceneWindowSet(id_t self, SEL_T cmd, id_t w) {
    (void)self; (void)cmd;
    if (w) g_mainWindow = w;
}
static id_t appSceneConfig(id_t self, SEL_T cmd, id_t app, id_t session, id_t options) {
    (void)self; (void)cmd; (void)app; (void)options;
    id_t role = session && respondsTo(session, "role") ? m0(session, "role") : ns("UIWindowSceneSessionRoleApplication");
    id_t cfgCls = K("UISceneConfiguration");
    if (!cfgCls) return NULL;
    id_t cfg = m0(cfgCls, "alloc");
    cfg = m2(cfg, "initWithName:sessionRole:", ns("Default Configuration"), role);
    if (cfg && C("CESceneDelegate") && respondsTo(cfg, "setDelegateClass:"))
        v1(cfg, "setDelegateClass:", (id_t)C("CESceneDelegate"));
    return cfg;
}
static void onTraitRefresh(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    static int lastDark297 = -1;
    int dark = ceThemeIsDark();
    if (lastDark297 >= 0 && dark != lastDark297 && ceThemeMode() == 0)
        ceThemeBumpGen297(); /* 跟随系统明暗翻转:新代次全刷 */
    lastDark297 = dark;
    if (g_rootView) ceThemeOnTraitChange(g_rootView);
    /* 离层六家DA/iconPage视图直接设override:网页prefers-color-scheme
       与动态色不等挂载即翻(原分帧调度入栈前动作,2.7 B4 搬此) */
    for (int i = 0; i < 6; i++) if (g_daVC[i] &&
        respondsTo(g_daVC[i], "isViewLoaded") && mBool0(g_daVC[i], "isViewLoaded")) {
        id_t dv = m0(g_daVC[i], "view");
        if (!dv) continue;
        if (respondsTo(dv, "setOverrideUserInterfaceStyle:"))
            v1Long(dv, "setOverrideUserInterfaceStyle:", ceEffectiveStyle387());
        if (respondsTo(dv, "setNeedsLayout")) v0(dv, "setNeedsLayout");
    }
    if (g_iconPageVC && respondsTo(g_iconPageVC, "isViewLoaded") &&
        mBool0(g_iconPageVC, "isViewLoaded")) {
        id_t iv333 = m0(g_iconPageVC, "view");
        if (iv333 && respondsTo(iv333, "setOverrideUserInterfaceStyle:"))
            v1Long(iv333, "setOverrideUserInterfaceStyle:", ceEffectiveStyle387());
    }
    ceRedThemeRefresh255(); /* dock/输入栏烘色同步,不等分帧 */
    themeRowSync(); /* 我的页外观主题行副标题跟随 */
}
static void rootTraitChanged(id_t self, SEL_T cmd, id_t prev) {
    (void)cmd;
    /* 明暗未变的trait(尺寸类/字体)只走布局,不刷主题 */
    if (prev && self && respondsTo(prev, "userInterfaceStyle") &&
        respondsTo(self, "traitCollection")) {
        id_t tc = m0(self, "traitCollection");
        if (tc && respondsTo(tc, "userInterfaceStyle") &&
            mLL(prev, "userInterfaceStyle") == mLL(tc, "userInterfaceStyle")) {
            stxOnLayoutChange();
            return;
        }
    }
    /* 瘦身入口:根底+DA/icon override+dock/输入栏烘色,动态色系统自适应 */
    onTraitRefresh(NULL, NULL, NULL);
    stxOnLayoutChange();
}
/* P2:ids_store 已由 03b 胶水真实接入,P1 符号保活表退场 */
/* 我的页「重启 App」build333 软重启:iOS 不允许 App 杀进程后自拉起,
   退出式重启只会停在桌面等点图标。改进程内软重启:同窗口重建根
   页面/五页/dock/聊天页资源,恢复当前页与当前 AI,六家网页与登录态
   保活不重登。窗口恒可见不隐藏,旧树新根装上后释放,不退出不黑屏。
   能做到:界面/聊天资源全重建+状态恢复;做不到:系统级杀进程重开
   (进程内缓存/网页进程不销毁),文案已明示。 */
static int g_ceRestarting333;
static int g_ceRestartTab333 = 2;
static void onSoftRestart333(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    int tab333 = g_ceRestartTab333;
    if (tab333 < 0 || tab333 > 4) tab333 = 2;
    crumbLog("build333 软重启重建开始 tab=%d ai=%s", tab333, aiCurName());
    /* 代次bump让新树烘色与dock同步签名失效必重跑 */
    ceThemeBumpGen297();
    /* 页/弹窗/dock/主题面板旧指针复位:新树装配逐个重指,不指旧树 */
    g_newTab = -1; g_museBuilt = 0; g_musePage = NULL; g_musePageFwd = NULL;
    g_homeBootBuilt = 0; g_dockPending = -1; g_pageStrip = NULL;
    g_libraryPage = NULL; g_packPage = NULL; g_maintPage = NULL; g_minePage = NULL;
    g_dockBar = NULL; g_dockBarFwd = NULL; g_dockSeg = NULL; g_dockBadge = NULL;
    g_topFade = NULL; g_bottomFade = NULL; g_splash = NULL;
    g_mineMask = NULL; g_mineCard = NULL;
    g_ceThemeRowSub = NULL; g_ceThemeRowBtn = NULL;
    g_iconPageVC = NULL; g_packFilled = 0; /* 图标包页VC随旧树走,新页懒重建不留空白 */
    g_scanBody = NULL; g_scanHead = NULL; g_scanFixed = NULL; /* 查ID嵌入随旧树走,新卡重建 */
    g_scanFooter = NULL; g_scanStatus = NULL;
    /* build386 闪退根因:底栏常驻钮/筛选框/形态键不复位,软重启(切主题)
       后s_footKey命中早退五钮不重建,全局悬空切分段即UAF闪退 */
    g_footAdd = NULL; g_footSave = NULL; g_footJoin = NULL; g_libFilterF = NULL;
    g_footBatch[0] = g_footBatch[1] = g_footBatch[2] = NULL;
    g_footLibW = 0; g_footLibTab = -1; g_footKey386 = -1;
    /* build388 审计补漏:图标包固定区/pager/云电脑钮无retain仅旧树持有,
       软重启不复位进页读superview/isHidden即UAF闪退 */
    g_mfFixed = NULL; g_pagerFixed = NULL; g_dbCloudBtn = NULL;
    /* build387 软重启全量复位:弹窗/MxPanel/CtlCard/注册表旧指针不留新树。
       只置空不release(leak-safe,无计数证据不提前释放成UAF)。 */
    dbQuickDragAbort("soft-restart"); g_dbQuickDragActive = 0;
    mxClose(&g_aiPanel); mxClose(&g_dpPanel); mxClose(&g_dlPanel);
    qpClosePanel(); cutClosePanel(); clrClosePanel();
    stCloseAllPanels(); phCtlClose(); refBubbleClose(); fileClose(); camClose();
    daRunPreviewClose(); daLinkClose(); daSourcesClose();
    daLeftFuncPopupClose340(); dbIdMenuClose();
    for (int guard387 = 0; guard387 < 16 &&
         (g_dbDlgCb || g_dbPromptCb || g_dbMenuCb || g_dbDlgQN > 0); guard387++) {
        if (g_dbDlgCb) { void (^cb387)(int) = g_dbDlgCb; g_dbDlgCb = NULL;
            cb387(0); _Block_release(cb387); continue; }
        if (g_dbPromptCb) { void (^cb387)(id_t) = g_dbPromptCb; g_dbPromptCb = NULL;
            cb387(NULL); _Block_release(cb387); continue; }
        if (g_dbMenuCb) { void (^cb387)(int) = g_dbMenuCb; g_dbMenuCb = NULL;
            cb387(-1); _Block_release(cb387); continue; }
        if (g_dbDlgQN > 0) {
            DbDlgQ q387 = g_dbDlgQueue[0];
            memmove(&g_dbDlgQueue[0], &g_dbDlgQueue[1],
                    sizeof(DbDlgQ) * (size_t)(g_dbDlgQN - 1));
            g_dbDlgQN--;
            if (q387.cb) { q387.cb(0); _Block_release(q387.cb); }
            free(q387.t); free(q387.b); free(q387.b1); free(q387.b2);
        }
    }
    if (g_dbDlgCb) { _Block_release(g_dbDlgCb); g_dbDlgCb = NULL; }
    if (g_dbPromptCb) { _Block_release(g_dbPromptCb); g_dbPromptCb = NULL; }
    if (g_dbMenuCb) { _Block_release(g_dbMenuCb); g_dbMenuCb = NULL; }
    while (g_dbDlgQN > 0) {
        DbDlgQ q387 = g_dbDlgQueue[0];
        memmove(&g_dbDlgQueue[0], &g_dbDlgQueue[1],
                sizeof(DbDlgQ) * (size_t)(g_dbDlgQN - 1));
        g_dbDlgQN--;
        if (q387.cb) _Block_release(q387.cb);
        free(q387.t); free(q387.b); free(q387.b1); free(q387.b2);
    }
    modalExitingSet(NULL);
    g_dbGenHostOn = 0;
    g_dbGenHostView = g_dbGenHostAnchor = g_dbGenHostMask = NULL;
    g_dbGenPopup340 = 0; g_dbGenPopupAnchor340 = NULL;
    g_okMask = g_exMask = g_aboutMask = g_dupMask = g_unbindMask = NULL;
    g_mfAskMask = g_packRepairMask = NULL;
    g_fetchMask = g_fetchCard = g_fetchBarFill = g_fetchPctLabel = NULL;
    g_delMask = g_packDropCard = g_packDropBg = g_batchMask = NULL;
    g_packDropOpen = 0;
    g_rnMask = g_rnField = NULL;
    g_chMask = g_chCard = g_chAnchor = g_chGrid = g_chPageLabel = NULL;
    g_chPrevBtn = g_chNextBtn = NULL; g_chGen++;
    g_idMask = g_idCard = g_idAnchor = g_idScroll = g_idSearchField = NULL;
    g_idGen++;
    g_exField = g_dupField = NULL;
    g_discMask = g_discCard = NULL;
    g_detailMask = NULL;
    g_coMask = g_coScroll = g_coFilterF = g_coFootBtn = NULL;
    g_qhMenuMask = g_qhMenuCard = NULL;
    g_impMask = g_pasteView = NULL;
    g_loadingMask = NULL;
    g_mineNameF = g_mineAuthorF = g_mineFileLabel = NULL;
    g_bgPreviewIV = g_bgScaleLab = g_bgScaleSlider = g_bgPreviewLab = NULL;
    g_glassToneSlider = g_glassToneLab = NULL;
    memset(g_glassSamples, 0, sizeof(g_glassSamples));
    for (int i = 0; i < 5; i++) { g_bgPageBtns[i] = NULL; g_previewSegBtns[i] = NULL; }
    g_previewMini = g_previewLab = g_bgPreviewWrap = g_bgDefaultBg = NULL;
    g_dbEmojiPanel257 = g_dbEmojiSend257 = NULL; g_dbEmojiOpen257 = 0;
    g_dbDlgMask = g_dbMenuMask = g_dbPromptField = NULL; g_dbKbForModal = 0;
    g_dbConvPanel = g_dbConvSearch = g_dbConvScroll = g_dbConvContent = NULL;
    g_dbPreview = g_dbVideoPlayer = g_dbVideoBtn = NULL;
    g_dbPreviewMsg = g_dbPreviewAtt = g_dbPreviewPrev = g_dbPreviewNext = -1;
    g_dbVideoPlaying = 0;
    g_dbSheetMask = g_dbSheetCard = g_dbSheetScroll = g_dbSheetDots = NULL;
    memset(g_dbSheetBadges, 0, sizeof(g_dbSheetBadges));
    memset(g_dbSheetBoxes, 0, sizeof(g_dbSheetBoxes));
    memset(g_dbSheetHits, 0, sizeof(g_dbSheetHits));
    memset(g_dbSheetTileIcons, 0, sizeof(g_dbSheetTileIcons));
    memset(g_dbSheetTileLabels, 0, sizeof(g_dbSheetTileLabels));
    g_dbSheetAddBtn = g_dbSheetOkBtn = g_dbSheetClearBtn = NULL;
    g_dbSheetHintLbl = g_dbSheetEmptyLbl = NULL;
    g_dbSheetPresented = 0; g_dbSheetQuickLifted = 0; g_dbSheetQuickHome = NULL;
    g_dbQuickEditBar = g_dbQuickEditDelBtn = NULL;
    g_dbDlPill = g_dbDlPillLabel = NULL;
    g_dbBarMorePanel = g_dbBarMoreBtn = NULL;
    g_pvCard = g_pvTitle = g_pvHost = g_pvAct = NULL;
    g_pvPrevB = g_pvNextB = g_pvCount = g_pvCloseB = NULL;
    g_stPanel = g_stCard = g_stScroll = g_stContent = NULL;
    g_stSubLabel = g_stProgLabel = g_stProgBar = g_stProgFill = NULL;
    g_stFadeOverlay = NULL;
    g_stStartBtn = g_stCancelBtn = g_stRestoreBtn = g_stIgnoreBtn = NULL;
    g_stFullBtn = g_stExportBtn = g_stUndoBtn = g_stNonBtn = NULL;
    memset(g_stCapBg, 0, sizeof(g_stCapBg));
    memset(g_stCapLab, 0, sizeof(g_stCapLab));
    memset(g_stCapTap, 0, sizeof(g_stCapTap));
    for (int i = 0; i < g_stCellN; i++) g_stCells[i].cell = -1;
    g_stxPanel = g_stxCard = g_stxScroll = g_stxContent = g_stxSub = NULL;
    g_stxSearchField = NULL; g_stxDetailPanel = NULL; g_stxProgLab = NULL;
    g_stxTabTrack = g_stxTabInd = NULL;
    memset(g_stxTabBtns, 0, sizeof(g_stxTabBtns));
    memset(&g_aiPanel, 0, sizeof(g_aiPanel));
    memset(&g_dpPanel, 0, sizeof(g_dpPanel));
    memset(&g_dlPanel, 0, sizeof(g_dlPanel));
    memset(&g_qpPanel, 0, sizeof(g_qpPanel));
    memset(&g_qpCtl, 0, sizeof(g_qpCtl));
    memset(&g_cutCtl, 0, sizeof(g_cutCtl));
    memset(&g_clrCtl, 0, sizeof(g_clrCtl));
    memset(&g_stCtl, 0, sizeof(g_stCtl));
    memset(&g_phCtl, 0, sizeof(g_phCtl));
    memset(&g_fileCtl, 0, sizeof(g_fileCtl));
    memset(&g_daRunCtl, 0, sizeof(g_daRunCtl));
    memset(&g_daLinkCtl, 0, sizeof(g_daLinkCtl));
    memset(&g_daSrcCtl, 0, sizeof(g_daSrcCtl));
    memset(&g_dbIdCtl, 0, sizeof(g_dbIdCtl));
    if (!g_camMask) memset(&g_camCtl, 0, sizeof(g_camCtl));
    g_aiTopCapYielded = 0;
    g_dpSeg = g_dpSegLens = NULL;
    memset(g_dpSegBtn, 0, sizeof(g_dpSegBtn));
    g_dpSegSel = -1; g_dpImpBtn = NULL;
    g_qpEditView = NULL;
    g_qpMultiBtn = g_qpFootBar = NULL;
    g_qpFootFill = g_qpFootSend = g_qpFootDel = NULL;
    g_cutPanel = g_cutCard = g_cutPreview = g_cutStatus = NULL;
    g_clrPanel = g_clrCard = g_clrStatus = g_clrBtn = NULL;
    g_phPickerVC = NULL;
    g_phSegHi = NULL; g_phSegLab[0] = NULL; g_phSegLab[1] = NULL;
    g_refMask = g_refCard = g_refAnchorBtn = g_refTitleLab = NULL;
    g_refConfirmBtn = g_refSegPhoto = g_refSegColl = g_refScroll = NULL;
    g_refHeadLab = g_refPillHit = NULL;
    memset(g_refCells, 0, sizeof(g_refCells));
    memset(g_refBadges, 0, sizeof(g_refBadges));
    memset(g_refRings, 0, sizeof(g_refRings));
    if (!g_camMask) {
        g_camCard = g_camAnchor = g_camConfirmView = NULL;
        g_camShutterBtn = g_camModePhotoBtn = g_camModeVideoBtn = NULL;
        g_camStateLab = NULL;
    }
    g_fileMask = g_fileCard = g_fileAnchor = g_fileScroll = NULL;
    g_fileTitleLab = g_fileConfirmBtn = g_fileBackBtn = NULL;
    g_filePickerVC = NULL;
    g_daRunMask = g_daRunCard = g_daRunWeb = NULL;
    g_daLinkMask = g_daLinkCard = g_daLinkWeb = NULL;
    g_daSrcMask = g_daSrcCard = NULL;
    g_daFuncPopMask = g_daFuncPopCard = NULL;
    g_dbIdMenuMask = g_dbIdMenuCard = NULL;
    g_contactToast = NULL;
    g_aiVoiceToast = NULL;
    g_aiSwitchMask = NULL;
    g_glassRowN = 0;
    g_dpIvN = 0; memset(g_dpIv, 0, sizeof(g_dpIv));
    g_dlIvGen++; g_dlIvN = 0; memset(g_dlIv, 0, sizeof(g_dlIv));
    g_dlThumbDoneN = 0; memset(g_dlThumbDone, 0, sizeof(g_dlThumbDone));
    g_rowChunkGen++; g_rowChunkCur = g_rowChunkEnd = 0; rowChunkPark();
    memset(gPackSubLabel, 0, sizeof(gPackSubLabel));
    memset(gPackCard, 0, sizeof(gPackCard));
    g_listBtn = g_iconSummary = g_searchField = g_searchBtn = NULL;
    g_packPickBtn = g_packMapBtn = g_backBtn = g_packBtn = g_scopeBtn = NULL;
    g_iconScroll = NULL;
    g_scanFixedFwd = NULL;
    g_dbDrawerBuiltW = g_dbDrawerBuiltH = g_dbDrawerBuiltDW = 0;
    g_dbStackBucket = 999; g_dbStackBW = g_dbStackBH = 0;
    g_dbStackLastP = 999; g_dbStackLastY = 999;
    dbDrawerReset(); /* 左卡抽屉态复位,新Chat页不带旧抽屉位 */
    g_ceSoftRestart333 = 1;
    buildUI();          /* 同窗口换新根VC+五页+dock,跳开屏 */
    finishBootUI();     /* 软重启收尾:延帧建主页列表,不弹历史/重活 */
    g_ceSoftRestart333 = 0;
    glassRowsReclaim(); /* 旧树玻璃行离树注销释放,不占注册表 */
    /* 恢复当前页:buildNewPages已按snapshot落页,再显式对齐一次;
       Chat页补建补挂六家当前AI(网页/消息/登录态保活),其余页
       聊天资源由doMuseBuildLazy延后装配照常加载 */
    newShowTab(tab333);
    if (tab333 == 2) {
        museEnsure();
        aiWebRestoreChatPage();
    }
    dockPillSync(tab333, 0);
    ceThemeApplyAll();  /* 新根/窗口明暗override重申,首帧即对 */
    g_ceRestarting333 = 0;
    crumbLog("build333 软重启完成 tab=%d ai=%s", tab333, aiCurName());
    dbDrawerToast("已重新加载");
}
static void ceHardRestart(void) {
    if (g_ceRestarting333) return; /* 防连点重入拆建 */
    g_ceRestarting333 = 1;
    g_ceRestartTab333 = (g_newTab >= 0 && g_newTab <= 4) ? g_newTab : 2;
    /* 落盘当前页/AI/玻璃/背景设置,重建后按存档恢复 */
    uiStateSave();
    daSaveCur();
    glassToneFlush();
    bgCfgFlush();
    crumbLog("build333 软重启排程 tab=%d ai=%s", g_ceRestartTab333, aiCurName());
    /* 延一帧等确认弹窗收完再拆建,不在弹窗动画/点按处理中换根 */
    dbLater("doSoftRestart333:", NULL, 0.25);
}
int main(int argc, char *argv[]) {
    signal(SIGPIPE, SIG_IGN);   /* 局域网客户端断开不杀进程 */
    void *delCls = objc_allocateClassPair(C("NSObject"), "CEAppDelegate", 0);
    { void *pr = objc_getProtocol("UIApplicationDelegate");
      if (pr) class_addProtocol(delCls, pr); }
    class_addMethod(delCls, S("application:didFinishLaunchingWithOptions:"), (void *)appLaunched, "c32@0:8@16@24");
    class_addMethod(delCls, S("application:openURL:options:"), (void *)appOpenURL, "c40@0:8@16@24@32");
    class_addMethod(delCls, S("application:continueUserActivity:restorationHandler:"), (void *)appContinueActivity, "c40@0:8@16@24@32");
    class_addMethod(delCls, S("application:configurationForConnectingSceneSession:options:"), (void *)appSceneConfig, "@40@0:8@16@24@32");
    objc_registerClassPair(delCls);

    void *sceneCls = objc_allocateClassPair(C("NSObject"), "CESceneDelegate", 0);
    /* 关键修复：scene delegate 必须声明 conformance 并提供 window 属性，
       裸 NSObject 在系统接 scene 时会抛异常闪退（1.7 打不开根因）。 */
    { void *pr = objc_getProtocol("UIWindowSceneDelegate");
      if (pr) class_addProtocol(sceneCls, pr);
      void *pr2 = objc_getProtocol("UISceneDelegate");
      if (pr2) class_addProtocol(sceneCls, pr2); }
    class_addMethod(sceneCls, S("scene:willConnectToSession:options:"), (void *)sceneConnect, "v40@0:8@16@24@32");
    class_addMethod(sceneCls, S("scene:openURLContexts:"), (void *)sceneOpenURLs, "v32@0:8@16@24");
    class_addMethod(sceneCls, S("scene:willContinueUserActivityWithType:"), (void *)sceneWillContinueActivity, "v32@0:8@16@24");
    class_addMethod(sceneCls, S("scene:continueUserActivity:"), (void *)sceneContinueActivity, "v32@0:8@16@24");
    class_addMethod(sceneCls, S("window"), (void *)sceneWindowGet, "@16@0:8");
    class_addMethod(sceneCls, S("setWindow:"), (void *)sceneWindowSet, "v24@0:8@16");
    objc_registerClassPair(sceneCls);

    void *rootCls = objc_allocateClassPair(C("UIViewController"), "CERootVC", 0);
    class_addMethod(rootCls, S("viewDidLayoutSubviews"), (void *)onRootLayout, "v16@0:8");
    class_addMethod(rootCls, S("traitCollectionDidChange:"), (void *)rootTraitChanged, "v24@0:8@16");
    objc_registerClassPair(rootCls);
    g_rootVCCls = (id_t)rootCls;

    void *tgtCls = objc_allocateClassPair(C("NSObject"), "CEActionTarget", 0);
    class_addMethod(tgtCls, S("doQuery"), (void *)onQuery, "v24@0:8@16");
    class_addMethod(tgtCls, S("doImport"), (void *)onImportPicker, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCommit"), (void *)onCommitDb, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMfCommit"), (void *)onMfCommit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMfCommitRun:"), (void *)onMfCommitRun, "v24@0:8@16");
    class_addMethod(tgtCls, S("doForceCommit"), (void *)onForceCommit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRenameOK"), (void *)onRenameOK, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChooseIcon:"), (void *)onChooseIcon, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChooserClose"), (void *)onChooserClose, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChooserPrev"), (void *)onChooserPrev, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChooserNext"), (void *)onChooserNext, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChooserFile"), (void *)onChooserFile, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPickId:"), (void *)onPickId, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIdPickerClose"), (void *)onIdPickerClose, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIdFilter"), (void *)onIdFilterChange, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIdReloadList"), (void *)onIdReloadList, "v24@0:8@16");
    class_addMethod(tgtCls, S("doSearch"), (void *)onSearch, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPrevPage"), (void *)onPrevPage, "v24@0:8@16");
    class_addMethod(tgtCls, S("doNextPage"), (void *)onNextPage, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRenameCancel"), (void *)onRenameCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doClear"), (void *)onClearDb, "v24@0:8@16");
    class_addMethod(tgtCls, S("doUnbindConfirm"), (void *)onUnbindConfirm, "v24@0:8@16");
    class_addMethod(tgtCls, S("doUnbindCancel"), (void *)onUnbindCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFetchProgressOpen"), (void *)onFetchProgressOpen, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFetchProgressTick"), (void *)onFetchProgressTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeIcons"), (void *)onHomeIcons, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFetchProgressDone"), (void *)onFetchProgressDone, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMfAskYes"), (void *)onMfAskYes, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMfAskNo"), (void *)onMfAskNo, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPackWriteYes"), (void *)onPackWriteYes, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPackWriteNo"), (void *)onPackWriteNo, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIcons"), (void *)onOpenIcons, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPacks"), (void *)onPacks, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPickPack"), (void *)togglePackDrop, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPickPackRow"), (void *)onPickPackRow, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPickPackClose"), (void *)onPickPackClose, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScopeAll"), (void *)onScopeAll, "v24@0:8@16");
    class_addMethod(tgtCls, S("doListToggle"), (void *)onListToggle, "v24@0:8@16");
    class_addMethod(tgtCls, S("doClearAllPacks"), (void *)onClearAllPacks, "v24@0:8@16");
    class_addMethod(tgtCls, S("doConfirmTick:"), (void *)onConfirmTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doExportIds"), (void *)onExportIdList, "v24@0:8@16");
    class_addMethod(tgtCls, S("doExportFinished:"), (void *)onExportFinished, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeRebuildRetry:"), (void *)onHomeRebuildRetry, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIconRebuildRetry:"), (void *)onIconRebuildRetry, "v24@0:8@16");
    class_addMethod(tgtCls, S("doImportDone:"), (void *)onImportDone, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIconPick"), (void *)onIconPick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIconMap"), (void *)onIconMap, "v24@0:8@16");
    class_addMethod(tgtCls, S("doExportOK"), (void *)onExportOK, "v24@0:8@16");
    class_addMethod(tgtCls, S("doOkClose"), (void *)onOkClose, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDupCancel"), (void *)onDupCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDupOverwrite"), (void *)onDupOverwrite, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDupAppend"), (void *)onDupAppend, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDupRenameNew"), (void *)onDupRenameNew, "v24@0:8@16");
    class_addMethod(tgtCls, S("doTidyOld"), (void *)onTidyOld, "v24@0:8@16");
    class_addMethod(tgtCls, S("doExportCancel"), (void *)onExportCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBind:"), (void *)onBindRow, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIconRowLong:"), (void *)onIconRowLong, "v24@0:8@16");
    class_addMethod(tgtCls, S("doClearAllBindings"), (void *)onClearAllBindings, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRestoreBindings"), (void *)onRestoreBindings, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDecodeTick:"), (void *)decodeTimerTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRowChunkTick:"), (void *)rowChunkTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("scrollViewDidScroll:"), (void *)onScrollDidScroll, "v24@0:8@16");
    class_addMethod(tgtCls, S("doGlassChanged:"), (void *)onGlassChanged, "v24@0:8@16");
    class_addMethod(tgtCls, S("doGlassTick:"), (void *)glassRowsTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFallbackBuild"), (void *)onFallbackBuild, "v24@0:8@16");
    class_addMethod(tgtCls, S("doSplashOut"), (void *)onSplashOut, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBootDeferred"), (void *)onBootDeferred, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBootHeavy"), (void *)onBootHeavy, "v24@0:8@16");
    class_addMethod(tgtCls, S("doTapDown:"), (void *)onTapDown, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFootPressDown:"), (void *)onFootPressDown, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFootPressUp:"), (void *)onFootPressUp, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFootFlashRestore:"), (void *)onFootFlashRestore, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAnchorDown:"), (void *)onAnchorDown, "v24@0:8@16");
    class_addMethod(tgtCls, S("doFieldEdit"), (void *)onFieldEdit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doContact:"), (void *)onContact, "v24@0:8@16");
    class_addMethod(tgtCls, S("doContactLongPress:"), (void *)onContactLongPress, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeCopy:"), (void *)onHomeCopy, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPendTap:"), (void *)onPendTap, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeDelete:"), (void *)onHomeDelete, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeCardLong:"), (void *)onHomeCardLong, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDlRowLong:"), (void *)onDlRowLong, "v24@0:8@16");   /* build239 下载长按多选 */
    class_addMethod(tgtCls, S("doDelConfirm"), (void *)onDelConfirm, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDelCancel"), (void *)onDelCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPendSelectAll:"), (void *)onPendSelectAll, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPendInvert:"), (void *)onPendInvert, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeTab:"), (void *)onHomeTab, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIndexTap:"), (void *)onIndexTap, "v24@0:8@16");
    class_addMethod(tgtCls, S("doInputChanged:"), (void *)onInputChanged, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDbChunk:"), (void *)onDbChunk, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRegToggle:"), (void *)onRegToggle, "v24@0:8@16");
    class_addMethod(tgtCls, S("doSegRebuild:"), (void *)onSegRebuild, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAbout"), (void *)onAbout, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAboutClose"), (void *)onAboutClose, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHomeReload"), (void *)onHomeReload, "v24@0:8@16");
    class_addMethod(tgtCls, S("doStaleScanTick"), (void *)onStaleScanTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doStPickerCheck:"), (void *)onStPickerCheck, "v24@0:8@16");
    class_addMethod(tgtCls, S("doStPickerRetry:"), (void *)onStPickerRetry, "v24@0:8@16");
    class_addMethod(tgtCls, S("doStGridFill:"), (void *)onStGridFill, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMaintRow:"), (void *)onMaintRow, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPackRefresh"), (void *)onPackRefresh, "v24@0:8@16");
    class_addMethod(tgtCls, S("doPackFill:"), (void *)onPackFill, "v24@0:8@16");   /* pack.lag */
    class_addMethod(tgtCls, S("doDiscSaved:didFinishSavingWithError:contextInfo:"), (void *)onDiscSaved, "v40@0:8@16@24^v32");
    class_addMethod(tgtCls, S("doDbSaved:didFinishSavingWithError:contextInfo:"), (void *)onDbSavedToAlbum, "v40@0:8@16@24^v32");
    class_addMethod(tgtCls, S("doDockChanged:"), (void *)onDockChanged, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDockTap:"), (void *)onDockTap, "v24@0:8@16");   /* stale.dockclose2 */
    class_addMethod(tgtCls, S("doDockAvatar:"), (void *)onDockAvatar, "v24@0:8@16"); /* 2.7 底栏头像 */
    class_addMethod(tgtCls, S("doTraitRefresh:"), (void *)onTraitRefresh, "v24@0:8@16"); /* theme.switchperf */
    class_addMethod(tgtCls, S("doSoftRestart333:"), (void *)onSoftRestart333, "v24@0:8@16"); /* build333 软重启 */
    class_addMethod(tgtCls, S("doChipLensTap:"), (void *)onChipLensTap, "v24@0:8@16");
    class_addMethod(tgtCls, S("doChipLensLong:"), (void *)onChipLensLong, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDockApply:"), (void *)onDockApply, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDockSettle:"), (void *)onDockSettle, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBatch:"), (void *)onBatch, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDbTap:"), (void *)onDbTap, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBatchDelConfirm"), (void *)onBatchDelConfirm, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBatchDelCancel"), (void *)onBatchDelCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanAction:"), (void *)onScanAction, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanLongPress:"), (void *)onScanLongPress, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanTick"), (void *)onScanTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanRefresh"), (void *)onScanRefresh, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanIcons"), (void *)onScanIcons, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanSwitchSettle:"), (void *)onScanSwitchSettle, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanDetailReady"), (void *)onScanDetailReady, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanCopyBid:"), (void *)onScanCopyBid, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanSearchEdit"), (void *)onScanSearchEdit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanSearchFire"), (void *)onScanSearchFire, "v24@0:8@16");
    class_addMethod(tgtCls, S("doScanSearchGo"), (void *)onScanSearchGo, "v24@0:8@16");
    class_addMethod(tgtCls, S("doLibFilterEdit"), (void *)onLibFilterEdit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doLibRebuild"), (void *)onLibRebuild, "v24@0:8@16");
    class_addMethod(tgtCls, S("doLibFilterGo"), (void *)onLibFilterGo, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCoRefresh"), (void *)onCoRefresh, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCoRefreshFlush"), (void *)onCoRefreshFlush, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCoIcons"), (void *)onCoIcons, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCoMore"), (void *)onCoMore, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCoLongPress:"), (void *)onCoLongPress, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRingPress:"), (void *)onRingPress, "v24@0:8@16");

    class_addMethod(tgtCls, S("doMineRow:"), (void *)onMineRow, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMineAction:"), (void *)onMineAction, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBgSlider:"), (void *)onBgSlider, "v24@0:8@16");
    class_addMethod(tgtCls, S("doBgPinch:"), (void *)onBgPinch, "v24@0:8@16");
    class_addMethod(tgtCls, S("doGlassToneSlider:"), (void *)onGlassToneSlider, "v24@0:8@16");
    class_addMethod(tgtCls, S("doKeyboardTap:"), (void *)onKeyboardTap, "v24@0:8@16");
    class_addMethod(tgtCls, S("gestureRecognizer:shouldReceiveTouch:"), (void *)kbShouldReceiveTouch, "c32@0:8@16@24");
    class_addMethod(tgtCls, S("doMineReturn:"), (void *)onMineReturn, "v24@0:8@16");
    class_addMethod(tgtCls, S("doRenameReturn:"), (void *)onRenameReturn, "v24@0:8@16");
    class_addMethod(tgtCls, S("doIdFilterReturn:"), (void *)onIdFilterReturn, "v24@0:8@16");
    class_addMethod(tgtCls, S("doExportReturn:"), (void *)onExportReturn, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDupReturn:"), (void *)onDupReturn, "v24@0:8@16");
    /* 2.2 Muse 页：工具条 + WKWebView delegates（类型编码按 Darwin 真实签名） */
    class_addMethod(tgtCls, S("doMuse:"), (void *)onMuseAction, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMenuExtrasTick:"), (void *)onMenuExtrasTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAiSwitchAnim:"), (void *)onAiSwitchAnim, "v24@0:8@16");
    class_addMethod(tgtCls, S("documentInteractionControllerViewControllerForPreview:"), (void *)mxDocPreviewVC, "@24@0:8@16");
    class_addMethod(tgtCls, S("doMuseBuildLazy"), (void *)onMuseBuildLazy, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDpSearchEdit:"), (void *)onDpSearchEdit, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDpSearchRender:"), (void *)onDpSearchRender, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDpSearchFocus:"), (void *)onDpSearchFocus, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDpSearchBlur:"), (void *)onDpSearchBlur, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSaveCacheLater:"), (void *)onMuseSaveCacheLater, "v24@0:8@16");   /* send.switch */
    class_addMethod(tgtCls, S("doAvatarRefresh:"), (void *)onAvatarRefresh, "v24@0:8@16");
    /* build226 抄 beta1 db119 原行:ceAvatar 头像定位回报注册(sixai 移植漏注册,
       JS found 永不到原生,头像恒白圆) */
    class_addMethod(tgtCls, S("userContentController:didReceiveScriptMessage:"), (void *)dbScriptMessage, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("doAvatarNameRefreshDone:"), (void *)onAvatarNameRefreshDone, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAvatarConnHide:"), (void *)onAvatarConnHide, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseVoiceTick:"), (void *)onMuseVoiceTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHoldVoice:event:"), (void *)onHoldVoice256, "v32@0:8@16@24"); /* build256 按住滑动三态 */
    class_addMethod(tgtCls, S("doHoldVoiceArm275:"), (void *)onHoldVoiceArm275, "v24@0:8@16"); /* build275 按满0.30s触发 */
    class_addMethod(tgtCls, S("doEmojiLong258:"), (void *)onEmojiLong258, "v24@0:8@16"); /* build258 表情长按收藏 */
    class_addMethod(tgtCls, S("doBtnAnimDone260:"), (void *)onBtnAnimDone260, "v24@0:8@16"); /* build260 按钮动画收尾 */
    class_addMethod(tgtCls, S("speechSynthesizer:didFinishSpeechUtterance:"), (void *)onAiVoiceSynthDone, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("speechSynthesizer:didCancelSpeechUtterance:"), (void *)onAiVoiceSynthCancel, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("textViewDidChange:"), (void *)onMuseInputChanged, "v24@0:8@16");
    class_addMethod(tgtCls, S("textView:shouldChangeTextInRange:replacementText:"), (void *)onMuseInputShouldChange253, "c48@0:8@16{NSRange=QQ}24@40"); /* build253 输入法发送钮 */
    class_addMethod(tgtCls, S("textViewDidBeginEditing:"), (void *)onMuseInputBegin, "v24@0:8@16");
    class_addMethod(tgtCls, S("textViewDidEndEditing:"), (void *)onMuseInputEnd273, "v24@0:8@16"); /* build273 光标消失解除发送锁 */
    class_addMethod(tgtCls, S("textViewShouldBeginEditing:"), (void *)onMuseInputShouldBegin, "c24@0:8@16"); /* kb.manualgate */
    class_addMethod(tgtCls, S("doMuseKb:"), (void *)onMuseKb, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseKeepInput272:"), (void *)onMuseKeepInput272, "v24@0:8@16"); /* build272 发送保留输入 */
    class_addMethod(tgtCls, S("doMuseArrowFix308:"), (void *)onMuseArrowFix308, "v24@0:8@16"); /* build308 箭头固定解锁 */
    class_addMethod(tgtCls, S("doMuseDlTick:"), (void *)onMuseDlTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCapFitDone:"), (void *)onCapFitDone, "v24@0:8@16");
    class_addMethod(tgtCls, S("picker:didFinishPicking:"), (void *)onPhPicked, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("doMuseSheetAct:"), (void *)onMuseSheetAct, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSheetPan:"), (void *)onMuseSheetPan, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSheetLong:"), (void *)onMuseSheetLong, "v24@0:8@16");
    class_addMethod(tgtCls, S("doQuickEditBlank:"), (void *)onQuickEditBlank, "v24@0:8@16");
    class_addMethod(tgtCls, S("doQuickEditPan:"), (void *)onQuickEditPan, "v24@0:8@16");
    class_addMethod(tgtCls, S("doQuickAbsorb:"), (void *)onQuickAbsorb, "v24@0:8@16");   /* ai.quicknobubble 第二指吸附 */
    class_addMethod(tgtCls, S("doQuickDelFade:"), (void *)onQuickDelFade, "v24@0:8@16");   /* ai.quickdelfade */
    class_addMethod(tgtCls, S("doQuickParticleTick:"), (void *)onQuickParticleTick, "v24@0:8@16");   /* ai.quickparticle 磁吸粒子 */
    class_addMethod(tgtCls, S("doQuickOrbRestore:"), (void *)onQuickOrbRestore, "v24@0:8@16");   /* ai.quickorb 落位显原按钮 */
    class_addMethod(tgtCls, S("gestureRecognizer:shouldRecognizeSimultaneouslyWithGestureRecognizer:"), (void *)kbSimultaneous, "c32@0:8@16@24");
    class_addMethod(tgtCls, S("gestureRecognizerShouldBegin:"), (void *)kbShouldBegin, "c24@0:8@16"); /* ai.db28 横滑锁定方向判定 */
    class_addMethod(tgtCls, S("doMuseQuickDown:"), (void *)onMuseQuickDown, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDaCardPress:"), (void *)onDaCardPress, "v24@0:8@16");
    class_addMethod(tgtCls, S("doDbBarParticleDown:"), (void *)onDbBarParticleDown, "v24@0:8@16"); /* ai.db12 */
    class_addMethod(tgtCls, S("doDbBarParticlePan:"), (void *)onDbBarParticlePan, "v24@0:8@16"); /* ai.db12 */
    class_addMethod(tgtCls, S("doDbBarParticleHide:"), (void *)onDbBarParticleHide, "v24@0:8@16"); /* ai.db12 */
    class_addMethod(tgtCls, S("doDbBarParticleRemove:"), (void *)onDbBarParticleRemove, "v24@0:8@16"); /* ai.db12 */
    class_addMethod(tgtCls, S("doDbDrawerPan:"), (void *)onDbDrawerPan, "v24@0:8@16"); /* ai.db13 */
    class_addMethod(tgtCls, S("doDbStackVPan:"), (void *)onDbStackVPan, "v24@0:8@16"); /* ai.db29 堆叠上下滑整卡回弹 */
    class_addMethod(tgtCls, S("doDbStackYRestore:"), (void *)onDbStackYRestore, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseQuickDragOut:"), (void *)onMuseQuickDragOut, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSheetQuickHome:"), (void *)onMuseSheetQuickHome, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSheetFlyStep:"), (void *)onMuseSheetFlyStep, "v24@0:8@16");
    class_addMethod(tgtCls, S("doMuseSheetClearStep:"), (void *)onMuseSheetClearStep, "v24@0:8@16");
    class_addMethod(tgtCls, S("imagePickerController:didFinishPickingMediaWithInfo:"), (void *)onCameraPicked, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("imagePickerControllerDidCancel:"), (void *)onCameraCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("captureOutput:didFinishProcessingPhoto:error:"), (void *)onCamPhoto, "v40@0:8@16@24@32");
    class_addMethod(tgtCls, S("captureOutput:didFinishRecordingToOutputFileAtURL:fromConnections:error:"), (void *)onCamMovie, "v48@0:8@16@24@32@40");
    class_addMethod(tgtCls, S("doQpResizePan:"), (void *)onQpResizePan, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCamTick:"), (void *)onCamTick, "v24@0:8@16");
    class_addMethod(tgtCls, S("doCamOrient:"), (void *)onCamOrientLater, "v24@0:8@16"); /* camflip.coord 2.5聊天搬入 */
    class_addMethod(tgtCls, S("doMuseLife:"), (void *)onMuseLife, "v24@0:8@16");
    class_addMethod(tgtCls, S("doAppLife:"), (void *)onAppLife, "v24@0:8@16");
    class_addMethod(tgtCls, S("doHeartbeat:"), (void *)onHeartbeat, "v24@0:8@16"); /* build204 phys心跳 */
    class_addMethod(tgtCls, S("viewForZoomingInScrollView:"), (void *)dbZoomView, "@24@0:8@16");
    /* TLS定案:下载通道证书挑战,scoped只放*.metaaivm.com,主网页默认 */
    /* UIDocumentPickerDelegate 回调（iOS 11+ / 旧版 / 取消），全挂在同一个 target 上 */
    class_addMethod(tgtCls, S("documentPicker:didPickDocumentsAtURLs:"), (void *)onPickedURLs, "v40@0:8@16@24");
    class_addMethod(tgtCls, S("documentPicker:didPickDocumentAt:"), (void *)onPickedOne, "v32@0:8@16@24");
    class_addMethod(tgtCls, S("documentPickerWasCancelled:"), (void *)onPickCancel, "v24@0:8@16");
    class_addMethod(tgtCls, S("presentationControllerDidDismiss:"), (void *)onPresentDismiss, "v24@0:8@16"); /* 下载路径选择器下拉取消(03:36) */
    /* UIDocumentBrowserViewControllerDelegate(文件 App 浏览界面) */
    class_addMethod(tgtCls, S("documentBrowser:didPickDocumentsAtURLs:"), (void *)onDocBrowserPicked, "v40@0:8@16@24");
    class_addMethod(tgtCls, S("documentBrowser:didImportDocumentAtURL:toDestinationURL:"), (void *)onDocBrowserImported, "v48@0:8@16@24@32");
    class_addMethod(tgtCls, S("documentBrowser:failedToImportDocumentAtURL:error:"), (void *)onDocBrowserImportFailed, "v48@0:8@16@24@32");
    /* 旧的 ZIP / 分享 / 局域网 / 重扫 / 本机清单 入口已从界面移除，不再注册 */
    objc_registerClassPair(tgtCls);
    g_actionTarget = m0((id_t)tgtCls, "alloc");
    g_actionTarget = m0(g_actionTarget, "init");
    {   /* 生命周期/内存警告全局注册,不依赖 Muse 页已构建 */
        id_t nc = m0(K("NSNotificationCenter"), "defaultCenter");
        const char *life[6] = { "UIApplicationDidEnterBackgroundNotification",
            "UIApplicationWillResignActiveNotification",
            "UIApplicationDidBecomeActiveNotification",
            "UIApplicationWillEnterForegroundNotification",
            "UIApplicationDidReceiveMemoryWarningNotification",
            "UIApplicationWillTerminateNotification" }; /* build204 终止也留面包屑 */
        if (nc) for (int li = 0; li < 6; li++)
            ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
                nc, S("addObserver:selector:name:object:"), g_actionTarget,
                S("doAppLife:"), ns(life[li]), NULL);
    }

    return UIApplicationMain(argc, argv, NULL, (void *)ns("CEAppDelegate"));
}
