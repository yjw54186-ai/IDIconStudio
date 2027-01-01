/* ===== 移植D(35e):旧AI原生/豆包功能段已删,内容由36b+dualchat驱动;
   本文件只留菜单/每日推荐/下载/快捷短语/三卡框架/左卡框架/切换面板。
   下列全局原散布于已删段,按sixai原样前置(衔接/框架参数不变),
   另加36b接线全局:g_aiStateGen/LoggedIn(切换列表状态)、
   g_daTableScroll(新消息表冻结/手势同旧主滚动)、g_daSwitchPending、
   g_dbLeftRowsH(36b左卡内容高)。g_dbDrawerProgress仍由本文件定义。 ===== */
#define DB_BAR_TAG0 24560
#define DB_BAR_N 21
#define DB_DRAWER_SNAP 0.5 /* ai.db20 松手全开/关闭分界区域 */
#define DB_DRAWER_CLOSE_TAG (DB_BAR_TAG0 + 22)
#define DB_PULL_TAG (DB_BAR_TAG0 + 23) /* ai.db14 下拉刷新加载真实对话 */
#define DB_GEN_TAG0 (DB_BAR_TAG0 + 30) /* ai.db16 通用抽屉行 */
#define DB_STACK_CARD_RADIUS 40.0 /* ai.db52 三卡圆角固定40 */
#define DB_CONV_RADIUS 20.0
static void dbConvRadius(id_t v) { if (v) dbRound(v, DB_CONV_RADIUS); }
/* build204 completion尾巴a11y终态通知已关:落位后延迟回调嫌疑,三处调用全删不再声明 */
static void dbDrawerLockFreeze(void);
static void dbDrawerLockRestore(void);
static void dbLeftCardRefresh(void);   /* 36b 左卡内容(六AI通用) */
static void daLeftRefreshCancel(void); /* build199 36b延后刷新取消 */
static void daCoreCancelDeferred(void); /* build205 36b取消当前VC延迟任务 */
extern int daHostDrawerCloseWindow(void); /* build205 36b定义 */
static int g_aiStateGen[7]; static double g_aiStateGenAt253[7]; /* build253 生成忙超时自清 */            /* 36b 维护:每AI生成中 */
static int g_aiStateLoggedIn[7] = { -1, -1, -1, -1, -1, -1, -1 };
/* build282 登录态:旧零初始化=全员未登录(豆包明明已登录面板显未登录);
   初值-1确认中,上次确认态落盘恢复,桥确认后覆盖。36b维护同数组。 */
const char *daCoreLatestAssistantText(int idx); /* 36b/dualchat C API */
static const char *aiCurName(void);    /* 36b */
static void aiChromeRefresh(void);     /* 36b:头像/云胶囊/开关胶囊刷新 */
static void dbDownloadUrl(const char *url, const char *name, int kind, int thenAction); /* 35 */
static void dbPlayVideoUrl(const char *url, const char *name, const char *posterPath);   /* 35 */
static id_t g_dbBar, g_dbBarBtns[DB_BAR_N];
static id_t g_dbBarMorePanel, g_dbBarMoreBtn;
static id_t g_dbDrawer, g_dbDrawerScroll, g_dbDrawerBtns[40], g_dbDrawerSub, g_dbDrawerTitle; /* ai.sixai 左卡标题按当前AI */
static id_t g_dbGenDrawer, g_dbGenDrawerScroll, g_dbGenDrawerInner; /* ai.db16 左滑通用抽屉 */
static id_t g_dbLeftDim; /* ai.db44 后卡压暗层(中间压暗声明在24) */
static id_t g_dbMainBacking; /* ai.db60 主卡实底背板防透左卡 */
static id_t g_dbGenBtns[16], g_dbDrawerSeam, g_dbDrawerSeamGrad, g_dbDrawerSeamMask, g_dbDrawerBackdrop, g_dbDrawerShadow, g_dbDrawerShadowGrad; /* ai.db65/ai.db18/ai.db21 衔接影层 */
static int g_dbDrawerOpen, g_dbDrawerGestureOn, g_dbDrawerPanIgnore;
static int g_dbDrawerPanActive; /* build184 横滑pan进行中:左卡自愈不得中途解冻 */
static int g_dbLeftBridgePause; /* build204 关抽屉后暂停桥刮取回调入左刷新,打开意图(dbDrawerBuild/set1)清 */
static double g_dbDrawerClosedAt; /* build205 关抽屉时刻,落位后6s消息reload门窗 */
static int g_dbDrawerGen; /* build205 世代号:每次set递增,旧延迟回调凭世代失效(DeepSeek:延迟回调UAF) */
static double g_dbDrawerProgress, g_dbDrawerStartProgress; /* ai.db13 右滑抽屉 */
static double g_dbDrawerTargetProgress; /* ai.db20 手指目标进度,显示进度慢慢跟上 */
static int g_dbDrawerPanDir; /* ai.db19 本次手势方向锁定 1右滑专属 -1左滑通用 */
static int g_dbDrawerAxisLocked; /* ai.db28 横滑锁定后只允许滑,上下滑不触发按钮滚动 */
static id_t g_dbLockViews[160]; static signed char g_dbLockStates[160];
static int g_dbLockN; static CGPoint_t g_dbLockOff[4];
static signed char g_dbLockScrollOn[4];
static id_t g_dbLockScrolls[4]; /* 冻结期 retain 的滚动视图,防重建后恢复碰新视图;第4槽=36b新消息表 */
static id_t g_daTableScroll; /* 36b新消息表(挂载时赋值):三卡手势/冻结/禁用同旧主滚动口径 */
static int g_daSwitchPending; /* build189 切对话:冻结恢复跳过消息表offset,不拽回旧位 */
static double g_dbLeftRowsH; /* 36b左卡真实内容高 */
static double g_dbStackY; /* ai.db29 堆叠上下滑整卡纵向位移 */
static int g_dbStackBucket = 999;
static double g_dbStackBW, g_dbStackBH, g_dbStackDockW;
static double g_dbStackSettleVel; /* ai.db36 DeckTransition交互百分比松手速度继承 */
static double g_dbStackShadowQ = -1, g_dbStackShadowH = -1;
static id_t g_dbStackAnimator; static int g_dbStackAnimating;
/* build202 animator生命周期配平:alloc的+1由全局持有,停旧/完成必须
   release;旧版只置NULL不release且completion的_Block_copy不释放,
   animator<->completion互相retain成环,每次开/关左卡泄漏一整套
   animator+block+捕获对象,反复开关闭环累积。停旧先摘全局再stop
   (stop同步触发旧completion凭代际失效)后release。 */
static void dbStackAnimatorStop(void) {
    if (!g_dbStackAnimator) return;
    id_t oldAnim = g_dbStackAnimator;
    g_dbStackAnimator = NULL;
    if (respondsTo(oldAnim, "stopAnimation:"))
        vBool(oldAnim, "stopAnimation:", 1);
    /* build203 不release animator:关闭吸附完成后2s静默重启反复,
       animator/completion/捕获对象延迟释放疑似野指针;宁可每次开/关
       泄漏一个animator保活,绝不在回调链里释放。 */
}
static double g_dbStackAnimTarget;
static int g_dbStackAnimGen, g_dbStackSide, g_dbStackSettleLock;
/* build204 phys_footprint心跳面包屑:1s一条直写落盘,死点左关闭落位后
   2-4s静默——心跳seq/phys/drawer态最后一行即死亡时刻与内存水位,
   区分jetsam(phys冲高后断)与静默重启(phys平稳中断)。日志384K轮转。 */
static id_t g_ceHeartbeatTimer; static long g_ceHeartbeatSeq;
static void onHeartbeat(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    /* build273 优化发热/架构:心跳自适应采样。抽屉打开/动画中保留1s
       死点定位;静止前台5s一条;后台不查phys不写盘。旧版全天1s
       phys查询+同步日志落盘是常驻唤醒源。 */
    static long tick273;
    tick273++;
    int hot273 = g_dbDrawerOpen || g_dbStackAnimating;
    if (g_appBackground) return;
    if (!hot273 && tick273 % 5 != 0) return;
    double resMB = 0; double physMB = cePhysFootprintMB(&resMB);
    crumbLog("心跳 build273 seq=%ld phys=%.1fMB resident=%.1fMB drawerOpen=%d progress=%.2f anim=%d lock=%d pause=%d bg=%d",
             ++g_ceHeartbeatSeq, physMB, resMB, g_dbDrawerOpen,
             g_dbDrawerProgress, g_dbStackAnimating, g_dbDrawerAxisLocked,
             g_dbLeftBridgePause, g_appBackground);
}
static void ceHeartbeatEnsure(void) {
    if (g_ceHeartbeatTimer || !g_actionTarget) return;
    id_t cls = K("NSTimer"); if (!cls) return;
    g_ceHeartbeatTimer = ((id_t(*)(id_t, SEL_T, double, id_t, SEL_T, id_t, signed char))objc_msgSend)(
        cls, S("timerWithTimeInterval:target:selector:userInfo:repeats:"),
        1.0, g_actionTarget, S("doHeartbeat:"), NULL, 1);
    if (!g_ceHeartbeatTimer) return;
    v0(g_ceHeartbeatTimer, "retain");
    if (respondsTo(g_ceHeartbeatTimer, "setTolerance:"))
        mD(g_ceHeartbeatTimer, "setTolerance:", 0.5); /* build273 合并唤醒省电 */
    id_t rl = m0(K("NSRunLoop"), "mainRunLoop");
    if (rl) m2(rl, "addTimer:forMode:", g_ceHeartbeatTimer, ns("kCFRunLoopCommonModes"));
    crumbLog("心跳已装 build273 自适应1/5s tolerance0.5");
}
static double g_dbStackDockAQ = -1, g_dbStackShadowOQ = -1;
static double g_dbLeftDimAQ = -1; /* ai.db93 中间黑遮罩去掉,只剩左卡压暗量化 */
static double g_dbDrawerBuiltW, g_dbDrawerBuiltH, g_dbDrawerBuiltDW; /* ai.db47 左卡按钮固定跟随左卡:同尺寸不重排 */
static char g_dbDrawerSubCache[220], g_dbDrawerBtnCache[3][220]; /* ai.db47 标题变了才写防按钮抽搐闪烁 */
static double g_dbStackLastP = 999, g_dbStackLastY = 999; /* ai.db49 左右卡快速滑动抽搐卡屏:同进度事件合并 */
static int g_dbStackShadowSide; /* ai.db49 影层frame方向缓存同侧不重设 */
static id_t g_dbShadowMask; static int g_dbShadowMaskSide; static double g_dbShadowMaskH; /* ai.db62 右影mask缓存不重建防闪 */
static id_t g_dbCornerGrads[4]; /* ai.db89 四角阴影过渡:径向渐变补卡角外空白 */
static id_t g_dbEdgeGrads[2]; /* ai.db95 上边下边阴影衔接统一:上/下边影带同衔接影24宽同色阶 */
static id_t g_dbStackSoftColor, g_dbStackInkColor;
static id_t dbStackSoft(void) { /* ai.db35 动态色缓存单例不每帧新建provider */
    if (!g_dbStackSoftColor) { g_dbStackSoftColor = ceSoft(); v0(g_dbStackSoftColor, "retain"); }
    return g_dbStackSoftColor;
}
static void dbStackFixedCorner(id_t view); /* ai.db86 中间卡底部直角修:布局后也重申固定圆角 */
/* ai.db89 圈处异色实底函数已删:卡角空白不再垫底色,只靠阴影过渡 */
static void dbMainCardOpaqueEnsure(double W, double H) {
    /* ai.db60 主卡透左卡根治:主卡内常驻实底背板垫最底+主卡恒实底不透明恒裁剪,
       左卡按钮/顶栏气泡/快捷栏透字全挡在主卡外;布局提层冲不掉背板 */
    if (!g_musePage) return;
    if (W <= 0) W = screenBounds().size.w;
    if (H <= 0) H = screenBounds().size.h;
    v1(g_musePage, "setBackgroundColor:", dbStackSoft());
    vBool(g_musePage, "setOpaque:", 1);
    vBool(g_musePage, "setClipsToBounds:", 1);
    mD(g_musePage, "setAlpha:", 1.0);
    dbStackFixedCorner(g_musePage); /* ai.db86 中间卡四角恒固定40圆角:布局/切AI后底部不再直角 */
    if (!g_dbMainBacking) {
        g_dbMainBacking = initFrame(C("UIView"), RECT(0, -48, W, H + 96)); /* ai.db65 卡上下外扩裁圆角:背板外扩48被主卡固定40圆角裁剪 */
        if (!g_dbMainBacking) return;
        v0(g_dbMainBacking, "retain");
        v1Long(g_dbMainBacking, "setTag:", 987283); /* build280 背景生效时藏背板降载 */
        vBool(g_dbMainBacking, "setUserInteractionEnabled:", 0);
    }
    v1(g_dbMainBacking, "setBackgroundColor:", dbStackSoft());
    vBool(g_dbMainBacking, "setOpaque:", 1);
    vBool(g_dbMainBacking, "setClipsToBounds:", 1);
    { CGRect_t bb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dbMainBacking, S("bounds"));
      if (bb.size.w != W || bb.size.h != H + 96)
          vR(g_dbMainBacking, "setFrame:", RECT(0, -48, W, H + 96)); } /* ai.db65 上下外扩同主题实底 */
    if (m0(g_dbMainBacking, "superview") != g_musePage) {
        if (respondsTo(g_musePage, "insertSubview:atIndex:"))
            ((void (*)(id_t, SEL_T, id_t, long))objc_msgSend)(
                g_musePage, S("insertSubview:atIndex:"), g_dbMainBacking, 0);
        else v1(g_musePage, "addSubview:", g_dbMainBacking);
    } else {
        id_t subs = m0(g_musePage, "subviews");
        if (subs && countOf(subs) && atIndex(subs, 0) != g_dbMainBacking)
            v1(g_musePage, "sendSubviewToBack:", g_dbMainBacking);
    }
    bgInstallChatCard(g_musePage, 1, W, H); /* build280 中卡图在实底上、消息表下 */
}
static int g_dbStackVRebound; /* ai.db29 滑过距离已自动弹回,本指不再拖 */
static int g_dbStackGestureOn, g_dbStackYGen;
static id_t g_dbPullRefresh;
static int g_dbBarShown = -1, g_dbBarExpanded, g_dbBarPanelShown;
static int g_dbBarPanelCollapsing, g_dbBarPanelGen; /* ai.db12 收起动画代际防残影 */
static id_t g_dbBarEmitter, g_dbBarCell; /* ai.db12 粒子发射器(原粒子段头,删段边界补回) */
static int g_dbBarParticleGen;
static char g_dbCtlMode[40] = "", g_dbCtlModel[72] = "";
static int g_dbCloudPageState = -1; /* ai.db3 云三态:-1未确认 0本地 1云开 */
static int g_dbCloudLastKnown = -1; /* ai.db4 -1按lastKnown显本地/云电脑开,不显未确认/问号 */
/* ---------- 菜单扩展(新框架:切换AI助手 + 每日推荐图标包 + 下载管理 + 快捷短语) ----------
   入口:切换AI在左上角,其余在+面板(2026-12-25 23:30用户定),共用脚手架/玻璃/圆角令牌,
   数据一律走 SQLite KV(03b store-glue),不写 JSON 文件落盘。
   每日推荐:精选 iOS 图标包目录(2026-12-25 逐仓实测,见 dp 段),
   预览走 raw 样本图标网格,下载走 codeload zipball 重打包校验,
   不依赖 GitHub API 榜单(多 SVG/代码库且未登录限流)。 */
#define MX_TAG_DAILY_CLOSE   24000
#define MX_TAG_DAILY_REFRESH 24001
#define MX_TAG_DAILY_BACK    24002
#define MX_TAG_DAILY_IMPORT  24003
#define MX_TAG_DAILY_GITHUB  24004
#define MX_TAG_DAILY_ROW0    24010   /* +idx(<32) 图标包行,扩容预留 */
#define MX_TAG_DAILY_TABPACK 24060   /* 内部按钮:今日推荐图标包(24026起让给包行) */
#define MX_TAG_DAILY_TABHOT  24061   /* 内部按钮:热门热闻 */
#define MX_TAG_DAILY_HOTBACK 24062   /* 容器浏览器返回热闻列表 */
#define MX_TAG_DAILY_HOTRELOAD 24063
#define MX_TAG_DAILY_HOTROW0 24070   /* +idx(<10) 热闻行 */
#define MX_TAG_DAILY_REDL    24064   /* 详情:重新下载(确认后覆盖) */
#define MX_TAG_DAILY_SRC_ROW0 24600  /* +src(<64) 搜索注册表行 */
#define MX_TAG_DAILY_DYN_ROW0 24670  /* +i(<30) 动态搜索行 */
#define MX_TAG_DAILY_SRC_IMPORT 24710 /* 远程详情:下载导入 */
#define MX_TAG_DAILY_SRC_OPEN   24711 /* 远程详情:打开原站 */
#define MX_TAG_MENU_DAILY    24050
#define MX_TAG_MENU_DL       24051
#define MX_TAG_MENU_QP       24052
#define MX_TAG_DL_CLOSE      24100
#define MX_TAG_DL_CLEAR      24101
#define MX_TAG_DL_PAN_PARSE  24102
#define MX_TAG_DL_PAN_PASTE  24103
#define MX_TAG_DL_PAN_CLEAR  24104
#define MX_TAG_DL_DIR_PICK   24105   /* 存储路径:选择文件夹 */
#define MX_TAG_DL_DIR_RESET  24106   /* 存储路径:恢复默认 */
#define MX_TAG_DL_ROW0       24110   /* +idx(<100) */
#define MX_TAG_DL_SEL_DELETE 24210   /* build239 长按多选:删除选中 */
#define MX_TAG_DL_DELETE_ALL 24211   /* build239 一键删除全部 */
#define MX_TAG_DL_SEL_CANCEL 24212   /* build239 取消多选 */
#define MX_TAG_DL_SEL_ALL    24213   /* build239 全选/取消全选 */
#define MX_TAG_DL_CAT0       24214   /* +0全部1图片2视频3图标包4文件 */
#define MX_TAG_DL_MORE340    24219   /* build340 下载弹窗分页加载更多 */
#define MX_TAG_QP_CLOSE      24220
#define MX_TAG_QP_ADD        24221
#define MX_TAG_QP_SAVE       24222
#define MX_TAG_QP_CANCEL     24223
#define MX_TAG_QP_MULTI      24224   /* 多选开关 */
#define MX_TAG_QP_FILLM      24225   /* 多选合并填入 */
#define MX_TAG_QP_SENDM      24226   /* 多选合并发送 */
#define MX_TAG_QP_DELM       24227   /* 多选批量删除 */
#define MX_TAG_QP_FILL0      24230   /* +idx(<60) */
#define MX_TAG_QP_SEND0      24300   /* +idx(<60) */
#define MX_TAG_QP_MORE0      24400   /* +idx(<60) */

/* ---------- 共用面板脚手架 ---------- */
typedef struct {
    id_t panel, card, scroll, content, sub, headBtn, titleLbl, closeBtn;
    id_t anchor;   /* build335 展开锚点:内容建完 mxPresent 才用 */
    int presented; /* build335 已展开标记,防重复 present */
    double cardW, cardH, contentW;
    CtlCard ctl;   /* 每工具独立控件状态:每日推荐/下载/切换各一份,不共用 */
    int toolIdx;   /* 快捷工具下标:入场退场现查当前按钮位置 */
} MxPanel;
static MxPanel g_aiPanel;
/* 中间头像状态退让(2026-12-26 01:25用户定):点左上角功能按钮开
   切换助手时,中间头像+状态胶囊组入场/退场和右上角网页版一样——
   复用网页版同一套 dbTopCapWebSync(同 CE_ANIM_OPEN/CLOSE 时长、
   ceEaseCurve 曲线、整组绕胶囊中心缩小上移淡出/落回),不另写动画 */
/* switchfix g_aiTopCapYielded定义前置24模块 */
/* 工具控件统一(2026-12-25 23:40用户定):每日推荐/下载管理/切换助手
   不再居中大卡+压暗,统一显示在快捷栏上方连体位置(x=12,宽=W-24,
   主体高=ctlBodyH,液态玻璃,透明mask不压暗),各工具独立 CtlCard。 */
/* build223 用户令:左上角AI切换界面底色支持液态玻璃。删 ai.db68
   ceCard不透明实底背板(它盖在玻璃层上把液态全糊掉=实色底),
   卡底色改真UIGlassEffect regular白雾(applyGlassUnified同工具栏/
   控制面板容器配方,圆角CE_MODAL_RADIUS,无手动白边,不垫实底);
   降低透明度时applyGlassEx自回退ceCard不透明底。 */
static void mxGlassBacking(id_t card) {
    if (!card) return;
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(card, "setOpaque:", 0);
    applyGlassUnified(card, CE_MODAL_RADIUS);
    vBool(card, "setOpaque:", 0);
}
/* 子功能铺满(2026-12-29用户截图:通用功能打开子功能下方大片留白):
   通用页内展开时卡顶固定在列表卡顶(listTop 150/166,24模块同口径),
   卡高只给ctlBodyH=min(.58H,560)底边够不到dock上方=H-116,下方空一截。
   通用宿主内 wantH 直接给满 (H-116)-listTop,ctlConnectedCard的
   genHost分支只向下钳制,给满即底边贴dock上方铺满;非通用页保持
   统一ctlBodyH不改快捷栏上方几何。 */
/* build340 右卡子功能弹窗展开:子功能内容太多不在右界面同屏铺满
   (同界面建内容+玻璃采样卡死),改 root 层弹窗:四边留边、玻璃
   (ctlGlassCard 现圆角数值不动)+presentModal 影板柔影、上下圆角
   完整不被横条割,内部原 UIScrollView 独立纵滚。36 分派置标志,
   建卡点消费;消费后清 genHost,嵌套确认/菜单挂 root 压弹窗上,
   不再藏右卡内。关闭锚回右卡原行。 */
/* build343 两侧全界面可滑+最低点不低于dock最低点:两侧滚动视口与
   两侧展开卡底边统一钳到dock底边(dock帧y=H-102高CE_DOCK_H,底边
   H-102+CE_DOCK_H),不再满屏H探到dock下方、也不停H-116浪费一截;
   长度按屏高/内容自适应,内容不满屏也给视口+56滚动空间整页可滑。
   dock形态/圆角数值不动,只改两侧视口与展开几何。 */
static double dbSideBottom343(double H) { return H - 102.0 + CE_DOCK_H; }
static void dbSideScroll343(id_t scroll, double w, double H, double contentH) {
    if (!scroll) return;
    double bottom = dbSideBottom343(H);
    /* build344 圆角修:视口延到卡底H由卡40圆角恒裁,底边不再直切在
       dock底割裂圆角;末卡最低点仍不低于dock底,靠底inset补回 */
    vR(scroll, "setFrame:", RECT(0, 0, w, H)); /* build344 视口底=卡底跟随圆角 */
    if (respondsTo(scroll, "setContentInsetAdjustmentBehavior:"))
        v1Long(scroll, "setContentInsetAdjustmentBehavior:", 2);
    { UIEdgeInsets_t ins = {0, 0, H - bottom + 14.0, 0}; /* build344 末卡底=dock底上方14 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          scroll, S("setContentInset:"), ins); }
    double ch = contentH;
    if (ch < H + 56.0) ch = H + 56.0; /* build344 自适应:不满屏整页也可滑 */
    vSize(scroll, "setContentSize:", (CGSize_t){w, ch});
    vBool(scroll, "setScrollEnabled:", 1);
    vBool(scroll, "setUserInteractionEnabled:", 1);
    vBool(scroll, "setAlwaysBounceVertical:", 1);
    vBool(scroll, "setDelaysContentTouches:", 0);
    vBool(scroll, "setCanCancelContentTouches:", 1);
    if (respondsTo(scroll, "setDirectionalLockEnabled:"))
        vBool(scroll, "setDirectionalLockEnabled:", 0);
    if (respondsTo(scroll, "setDecelerationRate:"))
        mD(scroll, "setDecelerationRate:", 0.998);
}
static int g_dbGenPopup340;
static id_t g_dbGenPopupAnchor340;
static void dbGenPopupCard340(id_t mask, id_t card,
                              double *cardW, double *bodyH) {
    if (!g_dbGenPopup340 || !mask || !card) return;
    g_dbGenPopup340 = 0; /* 消费一次,失败/已开不残留到中间入口 */
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double w = W - 24.0; if (w > 560.0) w = 560.0;
    double x = (W - w) / 2.0;
    double top = ceSafeTop() + 64.0;
    double bottom = dbSideBottom343(H); /* build343 展开底=dock底,不低于dock最低点 */
    double h = bottom - top; /* 自适应长度:顶到dock底 */
    if (h < 120.0) h = 120.0; if (top + h > bottom) h = bottom - top;
    if (g_rootView && m0(mask, "superview") != g_rootView) {
        v0(mask, "retain");
        v0(mask, "removeFromSuperview");
        vR(mask, "setFrame:", RECT(0, 0, W, H));
        v1(g_rootView, "addSubview:", mask);
        v0(mask, "release");
    }
    vR(card, "setFrame:", RECT(x, top, w, h));
    if (cardW) *cardW = w;
    if (bodyH) *bodyH = h;
    g_dbGenHostOn = 0; g_dbGenHostMask = NULL; /* 嵌套弹窗挂 root */
    crumbLog("build340 右卡子功能弹窗展开 card=%.0f,%.0f %.0fx%.0f", x, top, w, h);
}
static double mxWantH(void) {
    double h = ctlBodyH();
    if (g_dbGenHostOn) {
        double H = screenBounds().size.h;
        double listTop = ceGenListTop(H);
        double fill = dbSideBottom343(H) - listTop;   /* build343 展开底钳dock底自适应 */
        if (fill > h) h = fill;
    }
    return h;
}
static int mxOpen(MxPanel *p, const char *title, const char *headTitle,
                  long closeTag, long headTag, int toolIdx) {
    if (p->panel) return 0;   /* 已开只刷新,不叠面板 */
    p->toolIdx = toolIdx;
    /* 切换助手入场退场方向(2026-12-26 01:23用户定):入口在左上角,
       从左上角入口整框展开、退场缩回同位,不锚底部+;
       每日推荐/下载按当前快捷按钮位置 */
    id_t anchor = (g_curDockTab != 2) ? NULL
                : (toolIdx == 10 && g_dbTopLeft) ? g_dbTopLeft
                                                  : dbQuickToolAnchor(toolIdx);
    double wantH = mxWantH();   /* 通用页内铺满到dock上方,不留白 */
    if (toolIdx == 10) {
        /* switchfix 切换面板顶边让开头像卡,不压标题;
           2026-12-26 23:18用户定:面板最顶上与网页版展开页最高度
           一模一样——顶边= dbWebFrameShown 的 webY(同公式
           ceHeaderTitleY+60),底边仍停快捷栏顶-16,高度随之拉长,
           六行完整可见不被底边裁(ChatGPT行不再截断)。 */
        double pageH = g_dbPageH > 0 ? g_dbPageH
                                     : screenBounds().size.h;
        double webTopY = ceHeaderTitleY(pageH) + 60.0;
        double quickTop = 0;
        if (g_dbQuickBar && m0(g_dbQuickBar, "window")) {
            CGRect_t qf = frameOf(g_dbQuickBar);
            CGRect_t qr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                g_dbQuickBar, S("convertRect:toView:"),
                RECT(0, 0, qf.size.w, qf.size.h),
                m0(g_dbQuickBar, "window"));
            if (qr.size.h > 0) quickTop = qr.origin.y;
        }
        if (quickTop > webTopY + 240.0)
            wantH = (quickTop - CTL_GAP_H) - webTopY;
        crumbLog("切换AI面板顶边对齐网页版 webTopY=%.0f wantH=%.0f",
                 webTopY, wantH);
    }
    g_ctlAvatarYield = (toolIdx == 10);   /* 头像退让同拍,顶界放行 */
    int ctlOk = ctlConnectedCard(&p->ctl, anchor, title, (int)closeTag,
                                 (int)closeTag, wantH);
    g_ctlAvatarYield = 0;
    if (!ctlOk) return -1;
    p->panel = p->ctl.mask; p->card = p->ctl.card;
    dbGenPopupCard340(p->panel, p->card, &p->ctl.cardW, &p->ctl.bodyH); /* build340 右卡子功能弹窗几何,内容按弹窗宽高建 */
    if (toolIdx == 10) mxGlassBacking(p->card); /* build223 切换AI底色液态玻璃,不垫实底 */
    double cardH = p->ctl.bodyH;
    p->cardW = p->ctl.cardW; p->cardH = cardH;
    p->titleLbl = newLabel(p->card, 20, 14, p->cardW - 190, 28, title, 17.5, 0.36, ceInk());
    if (headTitle && headTitle[0]) {
        p->headBtn = btnGhost(headTitle, RECT(p->cardW - 130, 12, 72, CE_BTN_H), CE_BTN_FS);
        dbConvRadius(p->headBtn);
        newTap(p->headBtn, "doMuse:", headTag);
        v1(p->card, "addSubview:", p->headBtn);
    }
    id_t close = btnGhost("❌", RECT(p->cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    p->closeBtn = close;
    v1(close, "setAccessibilityLabel:", ns("关闭"));
    newTap(close, "doMuse:", closeTag);
    v1(p->card, "addSubview:", close);
    p->sub = newLabel(p->card, 20, 46, p->cardW - 40, 34, "", 12, 0.06, ceMuted());
    vBool(p->sub, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(p->sub, "setNumberOfLines:", 2);
    double scrollY = 84.0;
    /* build335 同心:行圆角20/卡32差12,scroll x8+行内x4=inset12 */
    p->scroll = initFrame(C("UIScrollView"),
                          RECT(8, scrollY, p->cardW - 16, cardH - scrollY - 14));
    vBool(p->scroll, "setShowsHorizontalScrollIndicator:", 0);
    styleScrollIndicator(p->scroll, 6, 6, 2);
    v1(p->card, "addSubview:", p->scroll);
    p->contentW = p->cardW - 16;
    p->content = initFrame(C("UIView"), RECT(0, 0, p->contentW, 10));
    v1(p->scroll, "addSubview:", p->content);
    /* build335 只建壳不展开:调用方内容建完调 mxPresent 单链展开。
       旧版此处先 present,dp/dl/ai 内容后建,建内容耗时吃动画时钟,
       首个渲染帧跳到 easeOut 中段=通用子功能展开抽搐主因 */
    p->anchor = anchor; p->presented = 0;
    return 1;
}
static void mxPresent(MxPanel *p) {
    if (!p->panel || !p->card || p->presented) return;
    p->presented = 1;
    if (p->toolIdx == 10) {   /* switchfix 先退让再呈现,与展开同拍 */
        g_aiTopCapYielded = 1; /* ai.db76 先置退让态,刷新不把当前头像写回 */
        dbTopCapWebSync(1, !g_dbWebVisible); /* build186 恢复2.6原版整组退让动画 */
        crumbLog("左上角切换助手 头像状态同网页版退场 switchfix");
    }
    presentModal(p->panel, p->card, p->anchor);
}
static void mxClose(MxPanel *p) {
    if (p->toolIdx == 10 && g_aiTopCapYielded) {
        /* 头像状态组同网页版入场:从上方落回原位(同网页收起动画) */
        g_aiTopCapYielded = 0;
        if (!g_dbWebVisible) { dbTopCapWebSync(0, 1); dbAvatarAnimRefresh(); } /* build186 2.6原版落回 */
        crumbLog("左上角切换助手关闭 头像状态同网页版入场");
    }
    if (!p->panel) return;
    id_t panel = p->panel, card = p->card;
    p->presented = 0; p->anchor = NULL;
    p->panel = NULL; p->card = NULL; p->scroll = NULL; p->content = NULL;
    p->sub = NULL; p->headBtn = NULL; p->titleLbl = NULL; p->closeBtn = NULL;
    { id_t closeAnchor = (g_curDockTab != 2) ? NULL
                 : (p->toolIdx == 10 && g_dbTopLeft) ? g_dbTopLeft
                                                    : dbQuickToolAnchor(p->toolIdx);
      if (g_dbGenPopupAnchor340 &&
          (p->toolIdx == 8 || p->toolIdx == 9)) {
          closeAnchor = g_dbGenPopupAnchor340; /* build340 弹窗缩回右卡原行 */
          g_dbGenPopupAnchor340 = NULL;
      }
      dismissModal(panel, card, closeAnchor); }   /* 切换助手缩回左上角同位 */
}
static void mxClear(MxPanel *p) {
    if (!p->content) return;
    id_t subs = m0(p->content, "subviews");
    if (!subs) return;
    unsigned long n = countOf(subs);
    id_t *rm = (id_t *)malloc(sizeof(id_t) * (n ? n : 1));
    if (!rm) return;
    for (unsigned long i = 0; i < n; i++) rm[i] = atIndex(subs, i);
    for (unsigned long i = 0; i < n; i++) v0(rm[i], "removeFromSuperview");
    free(rm);
}
static void mxFinish(MxPanel *p, double y) {
    if (!p->content || !p->scroll) return;
    vR(p->content, "setFrame:", RECT(0, 0, p->contentW, y + 8.0));
    vSize(p->scroll, "setContentSize:", (CGSize_t){p->contentW, y + 8.0});
}
/* 行卡圆角(2026-12-26 01:40用户截图:每日推荐控件圆角不对大小不协调):
   旧 mxRow 走 btnGhost 系统玻璃按钮配置,形状被系统定死胶囊(h/2),
   dbConvRadius 的 20 被盖掉,高卡就是大药丸。改普通按钮+自组
   regular 液态玻璃,圆角统一 DB_CONV_RADIUS=20 与历史对话行同口径;
   点按弹簧缩放 doTapDown 同其他按钮。每日推荐/下载/短语/切换行同修。 */
static id_t mxRow(MxPanel *p, double y, double h, long tag, const char *a11y) {
    id_t row = initFrame(C("UIButton"), RECT(4, y, p->contentW - 8, h));
    applyGlassEx(row, DB_CONV_RADIUS, NULL, 0.10, 1, ceCard(),
                 CE_GLASS_STYLE_REGULAR);
    dbConvRadius(row);
    if (a11y) v1(row, "setAccessibilityLabel:", ns(a11y));
    if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
        vTarget(row, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doTapDown:"), 1UL);
    newTap(row, "doMuse:", tag);
    v1(p->content, "addSubview:", row);
    return row;
}
static id_t mxLabel(MxPanel *p, double x, double y, double w, double h,
                    const char *text, double fs, double weight, id_t col,
                    long lines) {
    id_t l = newLabel(p->content, x, y, w, h, text ? text : "", fs, weight, col);
    vBool(l, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(l, "setNumberOfLines:", lines);
    if (lines == 1) v1Long(l, "setLineBreakMode:", 4);
    vBool(l, "setUserInteractionEnabled:", 0);
    return l;
}
static void mxSetSub(MxPanel *p, const char *text) {
    if (p->sub) v1(p->sub, "setText:", ns(text ? text : ""));
}
/* dp.layout 中性按钮:墨字无主题色(紫色只留选中段/排名1-3/今日小标/
   搜索聚焦),真高44热区(makeFilledButton会把34-48压回36,建后复位帧) */
static id_t dpBtn(const char *title, CGRect_t r, double fs, int bold) {
    id_t b = makeFilledButton(title, r, ceControlBg(), ceInk(), fs);
    vR(b, "setFrame:", r);
    roundView(b, r.size.h / 2.0);
    mCN(b, "setTitleColor:forState:", ceInk(), 0);
    mCN(b, "setTitleColor:forState:", ceInk(), 1);
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"),
        "systemFontOfSize:weight:", fs, bold ? 0.38 : 0.26));
    if (title) v1(b, "setAccessibilityLabel:", ns(title));
    return b;
}
/* 主线程回调派发(工人线程完成 -> doMenuExtrasTick:) */
static int mxIsMain(void) {
    id_t th = K("NSThread");
    return !th || mBool0(th, "isMainThread");
}
static void mxTickMain(int kind) {
    if (!g_actionTarget) return;
    mTSel(g_actionTarget,
          "performSelectorOnMainThread:withObject:waitUntilDone:",
          S("doMenuExtrasTick:"),
          mLong(K("NSNumber"), "numberWithInt:", kind), 0);
}
/* 日期:本地年月日 + 日序数(轮换种子,相邻两天推荐必不同) */
static void mxToday(char *out, size_t cap, long *dayNumOut) {
    time_t now = time(NULL);
    struct tm *lt = localtime(&now);
    char buf[32] = "";
    if (lt) strftime(buf, sizeof(buf), "%Y-%m-%d", lt);
    snprintf(out, cap, "%s", buf[0] ? buf : "1970-01-01");
    if (dayNumOut) {
        int y = atoi(out), m = atoi(out + 5), d = atoi(out + 8);
        if (y < 1970 || m < 1 || m > 12 || d < 1 || d > 31)
            { y = 1970; m = 1; d = 1; }
        /* days-from-civil(Howard Hinnant 算法) */
        int yy = m <= 2 ? y - 1 : y;
        int era = (yy >= 0 ? yy : yy - 399) / 400;
        unsigned yoe = (unsigned)(yy - era * 400);
        unsigned mp = (unsigned)((m + 9) % 12);
        unsigned doy = (153 * mp + 2) / 5 + (unsigned)d - 1;
        unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        *dayNumOut = (long)era * 146097L + (long)doe;
    }
}
static void mxFmtWhen(long long epoch, char *out, size_t cap) {
    if (epoch <= 0) { snprintf(out, cap, "时间未知"); return; }
    time_t t = (time_t)epoch;
    struct tm *lt = localtime(&t);
    if (!lt || !strftime(out, cap, "%Y-%m-%d %H:%M", lt))
        snprintf(out, cap, "时间未知");
}
/* GitHub 专用请求:必须带 User-Agent(不带回 403,2026-12-25 实测);
   现有 httpGetSyncStatus 不带头且 5 秒超时,不适用于 GitHub/大 zipball。
   返回 retained data,调用方 release;statusOut 回 HTTP 状态码。 */
static id_t mxHttpGet(const char *urlStr, int *statusOut, double timeout) {
    if (statusOut) *statusOut = 0;
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlStr));
    if (!url) return NULL;
    id_t req = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"),
        S("requestWithURL:cachePolicy:timeoutInterval:"), url, 0UL, timeout);
    if (!req) return NULL;
    m2(req, "setValue:forHTTPHeaderField:",
       ns("IDIconStudio/2.5 (iOS; icon-pack daily)"), ns("User-Agent"));
    m2(req, "setValue:forHTTPHeaderField:",
       ns(strstr(urlStr, "api.github.com")
              ? "application/vnd.github+json" : "*/*"), ns("Accept"));
    int acq = httpAcquire(); /* db115 超时不偷槽 */
    id_t resp = NULL;
    id_t data = acq ? ceHttpSync(req, &resp, timeout + 5.0) : NULL;
    if (statusOut && resp && respondsTo(resp, "statusCode"))
        *statusOut = (int)mLL(resp, "statusCode");
    if (resp) v0(resp, "release");
    if (acq) httpRelease();
    return data;
}

/* 切换 AI 助手前置声明(定义在文末 AI 段,下载/短语隔离守卫要用) */
static void aiSwitchTo(int idx);
static int aiCurIdx(void);
/* ---------- 每日推荐图标包 ----------
   精选目录(2026-12-25 逐仓实测,不是 topic 榜单):国内应用覆盖优先,
   每包均为 iOS IconBundles 结构、文件名 BundleID.png(或 -large 后缀),
   预览样本与张数逐个核过 raw 地址/仓库树/zip 中央目录。
   预览图走 raw.githubusercontent.com 样本图标网格(本地缓存),
   下载走 codeload zipball,不依赖 GitHub API(免未登录限流)。
   导入前重打包:只留 BundleID 命名的 PNG,去 -large/@3x 后缀,
   统一 256x256,超过导入上限自动分包,再走现有 importIconsFromURLs。 */
#define DP_N 19   /* 2026-12-29新增8包实测(见下),行tag预留32 */
#define DP_SAMPLE_MAX 24
#define DP_CHUNK_MAX 1800   /* 现有导入管线单 zip 上限 2000,留余量 */
typedef struct {
    const char *id, *title, *author, *repo, *branch, *desc;
    const char *filter;      /* zip 内只收路径含此段的条目 */
    const char *sampleDir;   /* 预览样本所在目录(仓库内相对路径) */
    const char *samples;     /* 空格分隔的样本文件名,逐个实测可达 */
    int count;               /* 实测 BundleID PNG 张数(约) */
    int kind;                /* 0 GitHub iOS包 1 APK图标包(F-Droid) 2 付费/商店只跳转 */
    const char *apkPkg;      /* kind1:F-Droid 包名,版本走官方 API 动态取 */
    const char *link;        /* kind2:跳转地址,不内置分发 */
} DpPack;
static const DpPack kDpPacks[DP_N] = {
    { "smartisan", "锤子 Smartisan OS 拟物", "Sunbelife",
      "Sunbelife/Snowboard-IconPack-for-Smartisan-OS", "master",
      "国内锤子拟物风，覆盖微信、QQ、微博等国内应用，适配量最大的一套。",
      "IconBundles/", "IconBundles/",
      "com.tencent.xin.png com.tencent.mqq.png com.sina.weibo.png "
      "com.apple.mobilesafari.png com.apple.AppStore.png com.apple.MobileSMS.png "
      "com.apple.camera.png com.apple.Music.png com.apple.Preferences.png "
      "com.apple.mobilecal.png com.apple.mobiletimer.png com.apple.mobileslideshow.png "
      "com.apple.calculator.png com.apple.weather.png com.apple.Maps.png "
      "com.apple.Health.png com.apple.DocumentsApp.png com.apple.mobilemail.png "
      "com.apple.iBooks.png", 2265 },
    { "colorful", "ColorfulOS 彩色", "wei1769",
      "wei1769/ColorfulOS", "master",
      "国内作者的彩色 iOS 图标包，系统应用为主，小而精。",
      "IconBundles/", "Library/Themes/Colorful Icon Theme.theme/IconBundles/",
      "com.apple.AppStore.png com.apple.mobilesafari.png com.apple.MobileSMS.png "
      "com.apple.camera.png com.apple.Preferences.png com.apple.mobileslideshow.png "
      "com.apple.weather.png com.apple.Maps.png com.apple.Health.png "
      "com.apple.DocumentsApp.png com.apple.mobilemail.png com.apple.Home.png "
      "com.apple.iBooks.png", 37 },
    { "delta", "Delta 扁平多彩", "Delta Icons",
      "Delta-Icons/ios", "master",
      "扁平多彩风，含微信、QQ、支付宝、微博等国内应用图标。",
      "Delta Icons.theme/IconBundles/",
      "Library/Themes/Delta Icons.theme/IconBundles/",
      "com.tencent.xin-large.png com.tencent.mqq-large.png "
      "com.alipay.iphoneclient-large.png com.sina.weibo-large.png "
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Music-large.png "
      "com.apple.Preferences-large.png com.apple.mobilecal-large.png "
      "com.apple.mobiletimer-large.png com.apple.mobileslideshow-large.png "
      "com.apple.calculator-large.png com.apple.weather-large.png "
      "com.apple.Maps-large.png com.apple.Health-large.png "
      "com.apple.mobilemail-large.png com.apple.MobileAddressBook-large.png "
      "com.apple.Fitness-large.png com.apple.Home-large.png "
      "com.apple.iBooks-large.png", 832 },
    { "shadowolor", "Shadowolor 粉彩", "n1d3v",
      "n1d3v/Shadowolor", "main",
      "粉彩柔和风 iOS 图标包，系统与常用应用覆盖较全。",
      "IconBundles/", "Shadowolor.theme/IconBundles/",
      "com.apple.mobilesafari.png com.apple.AppStore.png com.apple.mobilephone.png "
      "com.apple.MobileSMS.png com.apple.camera.png com.apple.Music.png "
      "com.apple.Preferences.png com.apple.mobilecal.png com.apple.mobiletimer.png "
      "com.apple.mobileslideshow.png com.apple.calculator.png com.apple.weather.png "
      "com.apple.Maps.png com.apple.Health.png com.apple.DocumentsApp.png "
      "com.apple.mobilemail.png com.apple.MobileAddressBook.png com.apple.Home.png "
      "com.apple.iBooks.png", 164 },
    { "pure26", "Pure26 液态玻璃风", "Astear17",
      "Astear17/Pure26", "main",
      "iOS 26 液态玻璃风 SnowBoard 主题图标，取最新版主题目录。",
      "1.2.0_Rootless/var/jb/Library/Themes/Pure26 Icon.theme/IconBundles/",
      "1.2.0_Rootless/var/jb/Library/Themes/Pure26 Icon.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Music-large.png "
      "com.apple.Preferences-large.png com.apple.mobilecal-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.Maps-large.png "
      "com.apple.Health-large.png com.apple.DocumentsApp-large.png "
      "com.apple.mobilemail-large.png com.apple.MobileAddressBook-large.png "
      "com.apple.Fitness-large.png com.apple.Home-large.png "
      "com.apple.iBooks-large.png", 236 },
    { "ios7", "iOS 7 经典", "smartiphone7",
      "smartiphone7/ios-7-theme", "main",
      "把 iOS 7 经典图标带回新系统，系统应用为主。",
      "IconBundles/", "Library/Themes/iO.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Music-large.png "
      "com.apple.Preferences-large.png com.apple.mobiletimer-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.Maps-large.png "
      "com.apple.Health-large.png com.apple.DocumentsApp-large.png "
      "com.apple.mobilemail-large.png com.apple.MobileAddressBook-large.png "
      "com.apple.Home-large.png com.apple.iBooks-large.png "
      "com.amazon.Amazon-large.png com.apple.Bridge-large.png "
      "com.apple.MobileStore-large.png com.apple.Passbook-large.png "
      "com.apple.VoiceMemos-large.png com.apple.compass-large.png", 59 },
    { "oxygen", "OxygenOS 14 方形", "zero-ahmed",
      "zero-ahmed/OxygenOS14Icons", "main",
      "一加 OxygenOS 14 方形图标风，适配 iOS 主题结构。",
      "IconBundles/", "layout/Library/Themes/OxygenOS14.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.mobilephone-large.png "
      "com.apple.MobileSMS-large.png com.apple.camera-large.png "
      "com.apple.Music-large.png com.apple.Preferences-large.png "
      "com.apple.mobilecal-large.png com.apple.mobiletimer-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.Maps-large.png "
      "com.apple.Health-large.png com.apple.DocumentsApp-large.png "
      "com.apple.mobilemail-large.png com.apple.MobileAddressBook-large.png "
      "com.apple.Fitness-large.png com.apple.Home-large.png "
      "com.apple.iBooks-large.png com.apple.Passbook-large.png "
      "com.apple.Translate-large.png com.apple.VoiceMemos-large.png "
      "com.apple.compass-large.png com.apple.facetime-large.png", 38 },
    { "nightlight", "NightLight 夜光彩色", "YungSpecht",
      "YungSpecht/NightLight", "master",
      "高饱和彩色图标，配深色壁纸效果好，含阿里速卖通等应用。",
      "NightLight Apps.theme/IconBundles/",
      "NightLight/Library/Themes/NightLight Apps.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Music-large.png "
      "com.apple.Preferences-large.png com.apple.mobilecal-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.Maps-large.png "
      "com.apple.Health-large.png com.apple.DocumentsApp-large.png "
      "com.apple.mobilemail-large.png com.apple.MobileAddressBook-large.png "
      "com.apple.Home-large.png com.apple.iBooks-large.png "
      "com.adidas.app-large.png com.adobe.PSMobile-large.png "
      "com.alibaba.iAliexpress-large.png com.amazon.Amazon-large.png "
      "com.amazon.aiv.AIVApp-large.png", 110 },
    /* APK 图标包(2026-12-26 02:47用户定:不用iOS包,apk也可以):
       Delta 安卓版 APK 走 F-Droid 官方仓(国内可达,免登录),包内
       assets/appfilter.xml 给安卓包名->drawable,resources.arsc 给
       drawable->混淆后 res 路径,解析后按安卓包名映射 Bundle ID 导入。
       预览样本走 jsDelivr 镜像仓库 PNG。付费包只跳转不内置。 */
    { "delta-apk", "Delta APK 安卓图标包", "Delta Icons",
      "Delta-Icons/android", "master",
      "安卓 APK 图标包（F-Droid 官方仓下载），一万四千多张粉彩图标，"
      "解析 appfilter 后按安卓包名映射 Bundle ID，国内常用应用优先。",
      "", "app/src/main/res/drawable-nodpi/",
      "we__chat.png qq.png alipay.png weibo.png taobao.png bilibili.png "
      "tiktok.png netease_cloud_music.png gaode_map.png baidu_maps.png "
      "iqiyi.png little_red_book.png qq_music.png genshin_impact.png",
      14595, 1, "website.leifs.delta.foss", "" },
    /* 2026-12-29 新增8包(逐仓实测:仓库树IconBundles/BundleID命名+
       每样本jsDelivr/raw逐个200且PNG魔数;张数=去后缀变体后唯一
       BundleID数。Circo/MaterialOS走F-Droid官方仓API+APK HEAD 200,
       appfilter结构已核:Circo为res/xml二进制AXML,解析见dpApkRepack) */
    { "juice", "Juice Papirus 风", "hwittenborn",
      "hwittenborn/Juice", "main",
      "Linux Papirus 图标移植的 SnowBoard 主题，系统与常用应用覆盖。",
      "Juice.theme/IconBundles/",
      "Build/Library/Themes/Juice.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Preferences-large.png "
      "com.apple.mobilecal-large.png com.apple.mobiletimer-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.reminders-large.png "
      "com.burbn.instagram-large.png net.whatsapp.WhatsApp-large.png "
      "com.spotify.client-large.png com.hammerandchisel.discord-large.png "
      "com.netflix.Netflix-large.png com.google.ios.youtube-large.png "
      "com.google.chrome.ios-large.png org.mozilla.ios.Firefox-large.png",
      59 },
    { "apathy", "Apathy 柔和", "bluegill",
      "bluegill/apathy", "master",
      "经典 WinterBoard/SnowBoard 主题，柔和配色，含微信同类常用应用。",
      "Apathy.theme/IconBundles/", "Apathy.theme/IconBundles/",
      "com.apple.mobilesafari@2x.png com.apple.AppStore@2x.png "
      "com.apple.mobilephone@2x.png com.apple.MobileSMS@2x.png "
      "com.apple.camera@2x.png com.apple.Music@2x.png "
      "com.apple.Preferences@2x.png com.apple.mobilecal@2x.png "
      "com.apple.Maps@2x.png com.apple.Health@2x.png "
      "com.apple.Home@2x.png com.apple.iBooks@2x.png "
      "com.burbn.instagram@2x.png net.whatsapp.WhatsApp@2x.png "
      "com.spotify.client@2x.png com.google.ios.youtube@2x.png "
      "com.google.chrome.ios@2x.png com.facebook.Facebook@2x.png",
      77 },
    { "shitboard", "Shitboard 手绘", "machineonamission",
      "machineonamission/shitboard", "master",
      "社区 SnowBoard 手绘主题，系统与常用应用覆盖较全。",
      "shitboard.theme/IconBundles/",
      "shitboard/Library/Themes/shitboard.theme/IconBundles/",
      "com.apple.mobilesafari-large.png com.apple.AppStore-large.png "
      "com.apple.mobilephone-large.png com.apple.MobileSMS-large.png "
      "com.apple.camera-large.png com.apple.Music-large.png "
      "com.apple.Preferences-large.png com.apple.mobilecal-large.png "
      "com.apple.mobileslideshow-large.png com.apple.calculator-large.png "
      "com.apple.weather-large.png com.apple.Maps-large.png "
      "com.burbn.instagram-large.png net.whatsapp.WhatsApp-large.png "
      "com.spotify.client-large.png com.google.ios.youtube-large.png "
      "com.google.chrome.ios-large.png com.facebook.Facebook-large.png",
      115 },
    { "dope", "Dope 简约", "Thao-Tran",
      "Thao-Tran/dope-theme", "master",
      "简约风小包，系统应用为主。",
      "IconBundles/", "IconBundles/",
      "com.apple.mobilesafari@2x.png com.apple.AppStore@2x.png "
      "com.apple.mobilephone@2x.png com.apple.MobileSMS@2x.png "
      "com.apple.camera@2x.png com.apple.Music@2x.png "
      "com.apple.Preferences@2x.png com.apple.mobilecal@2x.png "
      "com.apple.mobiletimer@2x.png com.apple.mobileslideshow@2x.png "
      "com.apple.calculator@2x.png com.apple.weather@2x.png "
      "com.apple.Maps@2x.png com.apple.mobilemail@2x.png",
      18 },
    { "aurora", "Aurora 极光系统包", "SorenNing",
      "SorenNing/ThemeBoard", "main",
      "ThemeBoard 演示主题 Aurora，12 张系统应用图标小包。",
      "Aurora.theme/IconBundles/", "demo-themes/Aurora.theme/IconBundles/",
      "com.apple.mobilesafari@3x.png com.apple.AppStore@3x.png "
      "com.apple.mobilephone@3x.png com.apple.MobileSMS@3x.png "
      "com.apple.camera@3x.png com.apple.Music@3x.png "
      "com.apple.Preferences@3x.png com.apple.mobilecal@3x.png "
      "com.apple.Maps@3x.png com.apple.mobilemail@3x.png "
      "com.apple.mobiletimer@3x.png com.apple.mobileslideshow@3x.png",
      12 },
    { "noir", "Noir 黑白系统包", "SorenNing",
      "SorenNing/ThemeBoard", "main",
      "ThemeBoard 演示主题 Noir，12 张系统应用图标小包。",
      "Noir.theme/IconBundles/", "demo-themes/Noir.theme/IconBundles/",
      "com.apple.mobilesafari@3x.png com.apple.AppStore@3x.png "
      "com.apple.mobilephone@3x.png com.apple.MobileSMS@3x.png "
      "com.apple.camera@3x.png com.apple.Music@3x.png "
      "com.apple.Preferences@3x.png com.apple.mobilecal@3x.png "
      "com.apple.Maps@3x.png com.apple.mobilemail@3x.png "
      "com.apple.mobiletimer@3x.png com.apple.mobileslideshow@3x.png",
      12 },
    { "materialos-apk", "MaterialOS APK 安卓图标包", "MaterialOS",
      "materialos/android-icon-pack", "master",
      "安卓 APK 图标包（F-Droid 官方仓下载），461 张 Material 风图标，"
      "解析 appfilter 后按安卓包名映射 Bundle ID。",
      "", "app/src/main/res/drawable-nodpi/",
      "chrome.png gmail.png google_maps.png spotify.png telegram.png "
      "instagram.png facebook.png twitter.png netflix.png firefox.png "
      "adobe_reader.png duolingo.png dropbox.png uber.png "
      "amazon_shopping.png calendar.png camera.png calculator.png clock.png",
      461, 1, "org.materialos.icons", "" },
    { "circo-apk", "Circo APK 安卓图标包", "MalcolmScruggs",
      "MalcolmScruggs/CircoIconPack", "master",
      "安卓 APK 图标包（F-Droid 官方仓下载），587 张圆形图标，"
      "解析 appfilter 后按安卓包名映射 Bundle ID。",
      "", "res/drawable-xxxhdpi/",
      "ic_chrome.png ic_gmail.png ic_youtube.png ic_spotify.png "
      "ic_telegram.png ic_whatsapp.png ic_instagram.png ic_facebook.png "
      "ic_twitter.png ic_firefox.png ic_netflix.png ic_amazon_shopping.png "
      "ic_adobe_acrobat.png ic_dropbox.png ic_uber.png ic_ebay.png "
      "ic_discord.png ic_airbnb.png",
      587, 1, "com.mookie.circo", "" },
    { "zhuankuai", "砖块儿「雾光」付费图标包", "砖块儿",
      "zhuankuai.com", "",
      "国内付费图标包，含微信/QQ/支付宝等，付费购买后自行导入，"
      "本应用只跳转购买页，不内置分发。",
      "", "", "", 1498, 2, "", "https://zhuankuai.com/o/bread/uM38PVxqM" },
    { "mi-theme", "小米主题商店图标包", "小米",
      "zhuti.xiaomi.com", "",
      "国内主题商店海量图标，封闭付费格式，本应用只跳转商店，"
      "不内置分发；免费包下载后可走文件导入。",
      "", "", "", 3100, 2, "", "https://zhuti.xiaomi.com" },
};
static MxPanel g_dpPanel;
static int g_dpSel = -1, g_dpImportBusy, g_dpPrevBusy, g_dpPrevPending = -1;
/* 每日推荐内部分页(2026-12-27用户定):整个页面不超最外层容器,
   全部内部完成——0图标包列表 1热门热闻10条 2容器浏览器看热闻;
   点开不退出原界面,容器内切换,关闭/返回回原列表。 */
static int g_dpView = 0;
#define DP_HOT_N 10
typedef struct { char title[240]; char url[700]; char heat[96]; } DpHot;
static DpHot g_dpHot[DP_HOT_N];
static int g_dpHotN, g_dpHotBusy, g_dpHotSel = -1;
static long long g_dpHotAt;
static char g_dpHotErr[220] = "", g_dpHotSrc[60] = "";
static id_t g_dpWeb, g_dpWebBar;   /* 容器浏览器:只挂卡片内,不超外框 */
/* 图标包搜索(2026-12-26 01:41用户定)+界面过渡方向:
   搜索框固定卡片顶栏(不进滚动内容,过滤重渲染不丢焦点),详情隐藏;
   g_dpAnimDir 1=列表进详情前进 -1=返回后退 2=刷新/搜索行错峰入场 */
static id_t g_dpSearch, g_dpSearchBox;   /* 搜索玻璃盒+内嵌输入框 */
static id_t g_dpSeg, g_dpSegLens, g_dpSegBtn[2]; /* 固定铬件分段(滚动区外) */
static id_t g_dpGhost;                    /* 旧内容快照交叉淡出层 */
static int g_dpSegSel = -1;               /* 分段当前选中缓存,-1未建 */
static unsigned g_dpTransGen;             /* dp.layout 连切代次守卫 */
/* dp.crash initFrame 是 autorelease:全局指针必须自己 retain,
   否则关面板父视图释放后成野指针,下次 dpShow removeFromSuperview 闪退 */
static void dpSearchDiscard(void) {
    if (g_dpSearchBox) { id_t o = g_dpSearchBox; g_dpSearchBox = NULL;
        v0(o, "removeFromSuperview"); v0(o, "release"); }
    if (g_dpSearch) { id_t o = g_dpSearch; g_dpSearch = NULL;
        v0(o, "removeFromSuperview"); v0(o, "release"); }
}
static void dpSegDiscard(void) {
    if (g_dpSeg) { id_t o = g_dpSeg; g_dpSeg = NULL;
        v0(o, "removeFromSuperview"); v0(o, "release"); }
    g_dpSegLens = NULL; g_dpSegBtn[0] = NULL; g_dpSegBtn[1] = NULL;
    g_dpSegSel = -1;
}
static void dpGhostDiscard(void) {
    if (g_dpGhost) { id_t o = g_dpGhost; g_dpGhost = NULL;
        v0(o, "removeFromSuperview"); v0(o, "release"); }
}
static void dpChromeDiscard(void) {
    dpGhostDiscard(); dpSearchDiscard(); dpSegDiscard();
}
static char g_dpQuery[128] = "";
static int g_dpAnimDir = 0;
static char g_dpStatus[520] = "", g_dpLastImp[200] = "";
static unsigned g_dpPrevTried[DP_N];
static int g_dpImpIdx = -1, g_dpImpPng = -1, g_dpImpChunks, g_dpImpKept;
static int g_dpSrcImpSel = -1;   /* 远程搜索包导入中下标,进度文案区分真后台 */
/* 下载进度同步下载管理(2026-12-26 02:49用户截图:推荐下载中下载管理无记录) */
static volatile long long g_dpDlGot, g_dpDlTotal;
static char g_dpDlPhase[80] = "";
static char g_dpImpPaths[4][MAX_PATH];
static char g_dpImpErr[420] = "";
static void dpRender(void);
static void dpSubSync(void);
static void dlRecAdd(const char *name, const char *file, long long size,
                     int status, const char *detail);
static int dpTodayIdx(void) {
    char today[16]; long dayNum = 0;
    mxToday(today, sizeof(today), &dayNum);
    long idx = dayNum % DP_N;
    if (idx < 0) idx += DP_N;
    return (int)idx;
}
/* 已下载/已导入状态持久(2026-12-29:已下载点开要显已下载,列表/详情
   一致):SQLite KV daily_pack/downloaded 每行 id|日期|张数|分包数|已导入01。
   判定以分包文件真在为准,记录在文件没了不冒充已下载。 */
static void dpTmpDir(char *out, size_t cap);
static char g_dpDlState[4096] = "";
static int g_dpDlStateLoaded;
static void dpDlStateLoad(void) {
    if (g_dpDlStateLoaded) return;
    g_dpDlStateLoaded = 1;
    storeEnsureOpen();
    if (!storeReady()) return;
    long len = 0;
    char *txt = storeKvGet("daily_pack", "downloaded", &len);
    if (txt) { snprintf(g_dpDlState, sizeof(g_dpDlState), "%s", txt);
               free(txt); }
}
static int dpChunkPaths(int idx, int chunks, char paths[][MAX_PATH]) {
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    for (int i = 0; i < chunks && i < 4; i++) {
        if (i == 0) snprintf(paths[i], MAX_PATH, "%s/%s.zip",
                             dir, kDpPacks[idx].id);
        else snprintf(paths[i], MAX_PATH, "%s/%s-%d.zip",
                      dir, kDpPacks[idx].id, i + 1);
        if (!fileOk(paths[i])) return 0;
    }
    return chunks > 0;
}
/* 返回 0未下载 1已下载可直接导入 2已导入;png/date可空 */
static int dpPackState(int idx, int *pngOut, char *dateOut, size_t dcap,
                       int *chunksOut) {
    dpDlStateLoad();
    if (pngOut) *pngOut = 0;
    if (dateOut && dcap) dateOut[0] = 0;
    if (chunksOut) *chunksOut = 0;
    char buf[4096]; snprintf(buf, sizeof(buf), "%s", g_dpDlState);
    char *save = NULL;
    for (char *line = strtok_r(buf, "\n", &save); line;
         line = strtok_r(NULL, "\n", &save)) {
        char id[64] = "", date[32] = "";
        int png = 0, chunks = 0, imp = 0;
        if (sscanf(line, "%63[^|]|%31[^|]|%d|%d|%d",
                   id, date, &png, &chunks, &imp) < 4) continue;
        if (strcmp(id, kDpPacks[idx].id)) continue;
        char paths[4][MAX_PATH];
        if (!dpChunkPaths(idx, chunks, paths)) return imp ? 2 : 0;
        if (pngOut) *pngOut = png;
        if (dateOut && dcap) snprintf(dateOut, dcap, "%s", date);
        if (chunksOut) *chunksOut = chunks;
        return imp ? 2 : 1;
    }
    /* 旧版只有last_import:同包算已导入(分包还在可直接导入) */
    if (g_dpLastImp[0]) {
        char id[64] = "", date[32] = ""; int png = 0;
        if (sscanf(g_dpLastImp, "%63[^|]|%31[^|]|%d", id, date, &png) == 3 &&
            !strcmp(id, kDpPacks[idx].id)) {
            if (pngOut) *pngOut = png;
            if (dateOut && dcap) snprintf(dateOut, dcap, "%s", date);
            char paths[4][MAX_PATH];
            if (dpChunkPaths(idx, 1, paths)) {
                if (chunksOut) *chunksOut = 1;
                return 2;
            }
            return 2;
        }
    }
    return 0;
}
static void dpDlStateSave(int idx, int png, int chunks, int imported) {
    dpDlStateLoad();
    char today[16]; mxToday(today, sizeof(today), NULL);
    char out[4096] = ""; size_t o = 0;
    char buf[4096]; snprintf(buf, sizeof(buf), "%s", g_dpDlState);
    char *save = NULL;
    for (char *line = strtok_r(buf, "\n", &save); line;
         line = strtok_r(NULL, "\n", &save)) {
        char id[64] = "";
        if (sscanf(line, "%63[^|]", id) == 1 &&
            !strcmp(id, kDpPacks[idx].id)) continue;
        o += (size_t)snprintf(out + o, sizeof(out) - o, "%s\n", line);
        if (o >= sizeof(out) - 200) break;
    }
    snprintf(out + o, sizeof(out) - o, "%s|%s|%d|%d|%d\n",
             kDpPacks[idx].id, today, png, chunks, imported ? 1 : 0);
    snprintf(g_dpDlState, sizeof(g_dpDlState), "%s", out);
    storeEnsureOpen();
    if (storeReady())
        ids_kv_set(g_store, "daily_pack", "downloaded", g_dpDlState,
                   (unsigned long)strlen(g_dpDlState));
}
static int dpSampleList(int idx, char names[][96], int maxN) {
    int n = 0;
    const char *p = kDpPacks[idx].samples;
    while (*p && n < maxN && n < DP_SAMPLE_MAX) {
        while (*p == ' ') p++;
        if (!*p) break;
        int k = 0;
        while (p[k] && p[k] != ' ' && k < 95) { names[n][k] = p[k]; k++; }
        names[n][k] = 0;
        while (p[k] && p[k] != ' ') k++;
        p += k;
        if (names[n][0]) n++;
    }
    return n;
}
static void dpTmpDir(char *out, size_t cap) {
    if (!g_root[0]) preparePaths();
    snprintf(out, cap, "%s/Library/Caches/IDIconStudio", g_root);
    mkdir(out, 0755);
    snprintf(out, cap, "%s/Library/Caches/IDIconStudio/daily-pack", g_root);
    mkdir(out, 0755);
}
static void dpPreviewPath(int idx, const char *sample, char *out, size_t cap) {
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/preview", dir);
    mkdir(out, 0755);
    snprintf(out, cap, "%s/preview/%s-%s", dir, kDpPacks[idx].id, sample);
}
/* URL 路径百分号编码(空格等),样本目录含空格必须编码才可达 */
static void dpEncodePath(const char *in, char *out, size_t cap) {
    size_t o = 0;
    for (size_t i = 0; in[i] && o + 4 < cap; i++) {
        unsigned char c = (unsigned char)in[i];
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '/' || c == '.' || c == '-' ||
            c == '_' || c == '~' || c == '@')
            out[o++] = (char)c;
        else
            o += (size_t)snprintf(out + o, cap - o, "%%%02X", c);
    }
    out[o] = 0;
}
/* 预览提速(2026-12-29灰格慢):旧串行逐张20s+raw再20s,全下完才刷新。
   新:详情包样本最优先->今日包->其余轮换;4并发限流;缓存命中即分批
   刷新显示;每下完4张(或详情包每张)mxTickMain(3)原地填格不全等;
   jsDelivr超时6s失败快速跳raw(6s)再失败跳过本轮不拖队;样本已选
   @2x小图优先(Apathy等),仓库无缩略图变体不编造URL。全程后台线程,
   主线程只做dpFillPreviewsInPlace填图。g_dpPrevTried[DP_N]每包
   unsigned位图,样本<=DP_SAMPLE_MAX=24<32位,DP_N扩容只增数组。 */
#define DP_PREV_WORKERS 4
typedef struct { int idx, i; char name[96]; } DpPrevJob;
static DpPrevJob g_dpPrevJobs[DP_N * DP_SAMPLE_MAX];
static int g_dpPrevJobN, g_dpPrevJobNext, g_dpPrevDoneBatch, g_dpPrevGot;
static int g_dpPrevDetail = -1;
static volatile int g_dpPrevLock;   /* 自旋锁:本文件无pthread.h类型声明 */
static void dpPrevLock(void){while(__sync_lock_test_and_set(&g_dpPrevLock,1))usleep(200);}
static void dpPrevUnlock(void){__sync_lock_release(&g_dpPrevLock);}
static void dpPrevTickLocked(int force) {
    if (force || g_dpPrevDoneBatch >= 4) {
        g_dpPrevDoneBatch = 0;
        mxTickMain(3);   /* 分批渲染:下几张就刷新,不等全队 */
    }
}
static void *dpPreviewWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        dpPrevLock();
        if (g_dpPrevJobNext >= g_dpPrevJobN) {
            dpPrevUnlock(); break;
        }
        DpPrevJob job = g_dpPrevJobs[g_dpPrevJobNext++];
        dpPrevUnlock();
        int idx = job.idx;
        char path[MAX_PATH];
        dpPreviewPath(idx, job.name, path, sizeof(path));
        if (fileOk(path)) {   /* 缓存命中即显(分批刷新) */
            dpPrevLock();
            g_dpPrevDoneBatch++; dpPrevTickLocked(idx == g_dpPrevDetail);
            dpPrevUnlock();
            continue;
        }
        char rel[640], enc[900], url[1200];
        snprintf(rel, sizeof(rel), "%s%s",
                 kDpPacks[idx].sampleDir, job.name);
        dpEncodePath(rel, enc, sizeof(enc));
        snprintf(url, sizeof(url),
                 "https://cdn.jsdelivr.net/gh/%s@%s/%s",
                 kDpPacks[idx].repo, kDpPacks[idx].branch, enc);
        int status = 0;
        id_t data = mxHttpGet(url, &status, 6.0);   /* 超时20->6s */
        if (!data || status != 200) {
            if (data) { v0(data, "release"); data = NULL; }
            snprintf(url, sizeof(url),
                     "https://raw.githubusercontent.com/%s/%s/%s",
                     kDpPacks[idx].repo, kDpPacks[idx].branch, enc);
            data = mxHttpGet(url, &status, 6.0);    /* 失败快速跳过 */
        }
        const unsigned char *b = data
            ? (const unsigned char *)m0(data, "bytes") : NULL;
        int ok = (status == 200 && b && lengthOf(data) > 8 &&
                  b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G' &&
                  saveBytes(path, (const char *)b, (size_t)lengthOf(data)));
        if (data) v0(data, "release");
        dpPrevLock();
        if (ok) { g_dpPrevGot++; g_dpPrevDoneBatch++;
                  dpPrevTickLocked(idx == g_dpPrevDetail); }
        dpPrevUnlock();
    }
    if (pool) v0(pool, "drain");
    return NULL;
}
static void *dpPreviewCoord(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        int detail = g_dpPrevPending;
        g_dpPrevPending = -1;
        g_dpPrevDetail = detail;
        /* 队列:详情包(全样本) -> 今日包 -> 其余轮换(各8张);
           已试/已缓存样本不入队,缓存格渲染时dpThumb即显 */
        dpPrevLock();
        g_dpPrevJobN = 0; g_dpPrevJobNext = 0;
        g_dpPrevDoneBatch = 0; g_dpPrevGot = 0;
        int today = dpTodayIdx();
        for (int pass = -1; pass < DP_N; pass++) {
            int idx = (pass < 0) ? detail : (today + pass) % DP_N;
            if (idx < 0 || idx >= DP_N) continue;
            if (pass >= 0 && idx == detail) continue;
            int maxN = (idx == detail) ? DP_SAMPLE_MAX : 8;
            char names[DP_SAMPLE_MAX][96];
            int n = dpSampleList(idx, names, DP_SAMPLE_MAX);
            if (n > maxN) n = maxN;
            for (int i = 0; i < n; i++) {
                if (g_dpPrevTried[idx] & (1u << i)) continue;
                g_dpPrevTried[idx] |= (1u << i);
                DpPrevJob *j = &g_dpPrevJobs[g_dpPrevJobN++];
                j->idx = idx; j->i = i;
                snprintf(j->name, sizeof(j->name), "%s", names[i]);
            }
        }
        dpPrevUnlock();
        mxTickMain(3);   /* 缓存命中先上屏,不等网络 */
        unsigned long th[DP_PREV_WORKERS]; int started = 0;
        for (int w = 0; w < DP_PREV_WORKERS; w++)
            if (pthread_create(&th[w], NULL, dpPreviewWorker, NULL) == 0)
                started++;
        if (!started) dpPreviewWorker(NULL);
        else for (int w = 0; w < started; w++) pthread_join(th[w], NULL);
        dpPrevLock();
        int got = g_dpPrevGot; g_dpPrevDoneBatch = 0;
        dpPrevUnlock();
        crumbLog("每日推荐预览 got=%d 并发%d", got, DP_PREV_WORKERS);
        mxTickMain(3);
        if (g_dpPrevPending < 0) break;   /* 期间切详情:新一轮详情优先 */
    }
    g_dpPrevBusy = 0; g_dpPrevDetail = -1;
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpEnsurePreviews(int detailIdx) {
    if (detailIdx >= 0) g_dpPrevPending = detailIdx;
    if (g_dpPrevBusy) return;
    g_dpPrevBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpPreviewCoord, NULL) == 0)
        pthread_detach(th);
    else
        g_dpPrevBusy = 0;
}
static void dpRefreshPreviews(void) {
    g_dpAnimDir = 2;   /* 刷新行错峰入场 */
    for (int i = 0; i < DP_N; i++) g_dpPrevTried[i] = 0;
    dpEnsurePreviews(g_dpSel);
    dbNote("正在刷新图标包预览…");
    dpRender();
}
/* 文件名规范化:去 -large/@3x 等后缀,校验 BundleID 形态,输出 <BundleID>.png。
   返回 1 成功;prefOut 回后缀优先级(plain 优先于 -large 优先于 @3x)。 */
static int dpNormBundle(const char *base, char *out, size_t cap, int *prefOut) {
    if (!base || !extIs(base, "png")) return 0;
    char stem[160];
    size_t len = strlen(base);
    if (len <= 4 || len - 4 >= sizeof(stem)) return 0;
    memcpy(stem, base, len - 4); stem[len - 4] = 0;
    static const char *sufs[6] = { "-large", "@3x", "@2x", "@1x",
                                   "~iphone", "~ipad" };
    int pref = 0;
    for (int s = 0; s < 6; s++) {
        size_t sl = strlen(sufs[s]), tl = strlen(stem);
        if (tl > sl && !strcasecmp(stem + tl - sl, sufs[s])) {
            stem[tl - sl] = 0;
            pref = s + 1;
            break;
        }
    }
    int seg = 0, segLen = 0;
    for (size_t i = 0;; i++) {
        char c = stem[i];
        if (c == '.' || c == 0) {
            if (segLen == 0) return 0;
            if (stem[i - 1] == '-') return 0;
            seg++; segLen = 0;
            if (!c) break;
        } else if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                   (c >= '0' && c <= '9') || c == '-') {
            if (segLen == 0 && c == '-') return 0;
            segLen++;
        } else return 0;
    }
    if (seg < 2) return 0;
    if (snprintf(out, cap, "%s.png", stem) >= (int)cap) return 0;
    if (prefOut) *prefOut = pref;
    return 1;
}
typedef struct {
    char name[160];
    unsigned method, csize, usize, loff;
    int pref;
} DpEnt;
static int dpEntCmp(const void *a, const void *b) {
    const DpEnt *x = (const DpEnt *)a, *y = (const DpEnt *)b;
    if (x->pref != y->pref) return x->pref - y->pref;
    return strcasecmp(x->name, y->name);
}
/* PNG 统一 256x256(等比 fit,透明底)。已是 256 或解码失败返回 NULL,
   调用方用原图并计数明示,不假报已统一。 */
static unsigned char *dpResize256(const unsigned char *bytes, size_t len,
                                  size_t *outLen) {
    *outLen = 0;
    if (len < 24) return NULL;
    int isWebp = !memcmp(bytes, "RIFF", 4) && !memcmp(bytes + 8, "WEBP", 4);
    if (bytes[0] != 0x89 && !isWebp) return NULL;
    if (!isWebp) {
        unsigned w = ((unsigned)bytes[16] << 24) | ((unsigned)bytes[17] << 16) |
                     ((unsigned)bytes[18] << 8) | bytes[19];
        unsigned h = ((unsigned)bytes[20] << 24) | ((unsigned)bytes[21] << 16) |
                     ((unsigned)bytes[22] << 8) | bytes[23];
        if (w == 256 && h == 256) return NULL;
    }
    id_t data = ((id_t (*)(id_t, SEL_T, const void *, unsigned long))objc_msgSend)(
        K("NSData"), S("dataWithBytes:length:"), bytes, (unsigned long)len);
    id_t img = data ? m1(K("UIImage"), "imageWithData:", data) : NULL;
    if (!img) return NULL;
    void *ctx = ceBitmapBegin((CGSize_t){256, 256}, 0, 1.0);
    if (!ctx) return NULL;
    CGSize_t is = sizeOf(img);
    double sw = is.w > 0 ? is.w : 256, sh = is.h > 0 ? is.h : 256;
    double k = 256.0 / (sw > sh ? sw : sh);
    double dw = sw * k, dh = sh * k;
    mRect(img, "drawInRect:", RECT((256 - dw) / 2.0, (256 - dh) / 2.0, dw, dh));
    id_t out = ceBitmapEnd(ctx, 1.0);
    id_t png = out ? UIImagePNGRepresentation(out) : NULL;
    if (!png || !lengthOf(png)) return NULL;
    size_t n = (size_t)lengthOf(png);
    unsigned char *buf = (unsigned char *)malloc(n);
    if (!buf) return NULL;
    memcpy(buf, m0(png, "bytes"), n);
    *outLen = n;
    return buf;
}
typedef struct { char name[160]; unsigned crc, size, offset; } DpRec;
static int dpWriteChunk(const char *dir, const DpPack *pack, int chunkIdx,
                        DpRec *recs, int nRec, unsigned cdStart, int fd,
                        char *outPath, size_t cap) {
    (void)dir; (void)pack; (void)chunkIdx; (void)outPath; (void)cap;
    unsigned cdSize = 0;
    for (int i = 0; i < nRec; i++) {
        unsigned nameLen = (unsigned)strlen(recs[i].name);
        unsigned char cd[46];
        memset(cd, 0, sizeof(cd));
        put32(cd + 0, 0x02014B50);
        put16(cd + 4, 0x031E);
        put16(cd + 6, 20);
        put16(cd + 8, 0x0800);
        put32(cd + 16, recs[i].crc);
        put32(cd + 20, recs[i].size);
        put32(cd + 24, recs[i].size);
        put16(cd + 28, nameLen);
        put32(cd + 38, 0x81A40000u);
        put32(cd + 42, recs[i].offset);
        if (!zipWriteAll(fd, cd, sizeof(cd)) ||
            !zipWriteAll(fd, (const unsigned char *)recs[i].name, nameLen))
            return 0;
        cdSize += (unsigned)sizeof(cd) + nameLen;
    }
    unsigned char eocd[22];
    memset(eocd, 0, sizeof(eocd));
    put32(eocd + 0, 0x06054B50);
    put16(eocd + 8, (unsigned)nRec);
    put16(eocd + 10, (unsigned)nRec);
    put32(eocd + 12, cdSize);
    put32(eocd + 16, cdStart);
    return zipWriteAll(fd, eocd, sizeof(eocd));
}
/* ---------- APK 图标包解析(2026-12-26 02:47用户定) ----------
   APK=zip:assets/appfilter.xml 安卓包名->drawable 名;
   resources.arsc:drawable 名->混淆 res 路径(AAPT2 改名,必须解析);
   按下表安卓包名映射 iOS Bundle ID,只导入映射到的,未映射不硬塞。 */
static const char *kDpApkMap[][2] = {
 {"com.tencent.mm","com.tencent.xin"},{"com.tencent.mobileqq","com.tencent.mqq"},
 {"com.eg.android.AlipayGphone","com.alipay.iphoneclient"},{"com.sina.weibo","com.sina.weibo"},
 {"com.taobao.taobao","com.taobao.taobao4iphone"},{"com.jingdong.app.mall","com.360buy.jdmobile"},
 {"com.xunmeng.pinduoduo","com.xunmeng.pinduoduo"},{"tv.danmaku.bili","tv.danmaku.bilianime"},
 {"com.ss.android.ugc.aweme","com.ss.iphone.ugc.Aweme"},{"com.smile.gifmaker","com.jiangjia.gif"},
 {"com.xingin.xhs","com.xingin.discover"},{"com.zhihu.android","com.zhihu.ios"},
 {"com.netease.cloudmusic","com.netease.cloudmusic"},{"com.tencent.qqmusic","com.tencent.QQMusic"},
 {"com.kugou.android","com.kugou.kugou1002"},{"com.autonavi.minimap","com.autonavi.amap"},
 {"com.baidu.BaiduMap","com.baidu.map"},{"com.sankuai.meituan","com.meituan.imeituan"},
 {"me.ele","me.ele.ios.eleme"},{"com.sdu.didi.psnger","com.xiaojukeji.didi"},
 {"ctrip.android.view","ctrip.com"},{"com.MobileTicket","cn.12306.rails12306"},
 {"com.qiyi.video","com.qiyi.iphone"},{"com.youku.phone","com.youku.YouKu"},
 {"com.tencent.qqlive","com.tencent.live4iphone"},{"com.ss.android.article.news","com.ss.iphone.article.News"},
 {"com.netease.newsreader.activity","com.netease.news"},{"com.tencent.news","com.tencent.info"},
 {"com.baidu.searchbox","com.baidu.BaiduMobile"},{"com.tencent.weread","com.tencent.weread"},
 {"com.dianping.v1","com.dianping.dpscope"},{"com.taobao.idlefish","com.taobao.fleamarket"},
 {"com.luojilab.player","com.luojilab.LuoJiFM"},{"fm.xiami.main","fm.xiami.sky"},
 {"com.douban.frodo","com.douban.frodo"},{"com.coolapk.market","com.coolapk.app"},
 {"com.miHoYo.Yuanshen","com.miHoYo.GenshinImpact"},{"com.miHoYo.hkrpg","com.miHoYo.hkrpg"},
 {"com.tencent.ig","com.tencent.ig"},{"com.mojang.minecraftpe","com.mojang.minecraftpe"},
 {"com.roblox.client","com.roblox.robloxmobile"},{"com.supercell.clashofclans","com.supercell.magic"},
 {"com.android.chrome","com.google.chrome.ios"},{"com.google.android.gm","com.google.Gmail"},
 {"com.google.android.youtube","com.google.ios.youtube"},{"com.google.android.apps.maps","com.google.Maps"},
 {"com.google.android.apps.docs","com.google.Drive.iOS"},{"com.google.android.apps.photos","com.google.Photos"},
 {"com.spotify.music","com.spotify.client"},{"org.telegram.messenger","ph.telegra.Telegraph"},
 {"com.whatsapp","net.whatsapp.WhatsApp"},{"com.instagram.android","com.burbn.instagram"},
 {"com.facebook.katana","com.facebook.Facebook"},{"com.twitter.android","com.atebits.Tweetie2"},
 {"com.zhiliaoapp.musically","com.zhiliaoapp.musically"},{"com.netflix.mediaclient","com.netflix.Netflix"},
 {"com.amazon.mShop.android.shopping","com.amazon.Amazon"},{"com.paypal.android.p2pmobile","com.yourcompany.PPClient"},
 {"com.microsoft.office.outlook","com.microsoft.Office.Outlook"},{"com.microsoft.teams","com.microsoft.skype.teams"},
 {"us.zoom.videomeetings","us.zoom.videomeetings"},{"com.discord","com.hammerandchisel.discord"},
 {"com.reddit.frontpage","com.reddit.Reddit"},{"com.pinterest","pinterest"},
 {"com.linkedin.android","com.linkedin.LinkedIn"},{"com.github.android","com.github.stormbreaker.prod"},
 {"notion.id","notion.id"},{"com.Slack","com.tinyspeck.chatlyio"},
 {"com.dropbox.android","com.getdropbox.Dropbox"},{"com.evernote","com.evernote.iPhone.Evernote"},
 {"com.google.android.keep","com.google.keep"},{"com.google.android.apps.translate","com.google.Translate"},
 {"com.google.android.calendar","com.google.calendar"},{"org.mozilla.firefox","org.mozilla.ios.Firefox"},
 {"com.microsoft.emmx","com.microsoft.msedge"},{"com.opera.browser","com.opera.OperaTouch"},
 {"com.brave.browser","com.brave.ios.browser"},{"org.thoughtcrime.securesms","org.whispersystems.signal"},
 {"com.viber.voip","com.viber"},{"jp.naver.line.android","jp.naver.line"},
 {"com.skype.raider","com.skype.skype"},{"com.facebook.orca","com.facebook.Messenger"},
 {"com.snapchat.android","com.toyopagroup.picaboo"},{"tv.twitch.android.app","tv.twitch"},
 {"com.valvesoftware.android.steam.community","com.valvesoftware.steam"},
 {"com.duolingo","com.duolingo.DuolingoMobile"},{"org.khanacademy.android","org.khanacademy"},
 {"com.ted.android","net.ted.TED"},{"bbc.mobile.news.ww","com.bbc.news"},
 {"org.wikipedia","org.wikimedia.wikipedia"},{"com.imdb.mobile","com.imdb.imdb"},
 {"com.shazam.android","com.shazam.Shazam"},{"com.soundcloud.android","com.soundcloud.TouchApp"},
 {"com.aspiro.tidal","com.aspiro.TIDAL"},{"deezer.android.app","com.deezer.Deezer"},
 {"com.audible.application","com.audible.iphone"},{"com.amazon.kindle","com.amazon.Lassen"},
 {"com.goodreads","com.goodreads.goodreads"},{"com.strava","com.strava.stravaride"},
 {"com.fitbit.FitbitMobile","com.fitbit.FitbitMobile"},{"com.myfitnesspal.android","com.myfitnesspal.mfp"},
 {"com.getsomeheadspace.android","com.getsomeheadspace.headspace"},{"com.calm.android","com.calm.Calm"},
 {"com.todoist","com.todoist.ios.Todoist"},{"com.trello","com.fogcreek.trello"},
 {"com.asana.app","com.asana.asana"},{"com.airbnb.android","com.airbnb.app"},
 {"com.booking","com.booking.BookingApp"},{"com.ubercab","com.ubercab.UberClient"},
 {"me.lyft.android","me.lyft.ios"},{"com.dd.doordash","com.dd.doordash"},
 {"com.ubercab.eats","com.ubereats"},{"com.ebay.mobile","com.ebay.iphone"},
 {"com.etsy.android","com.etsy.etsyforios"},{"com.alibaba.aliexpresshd","com.alibaba.iAliexpress"},
 {"com.zzkko","com.zzkko"},{"com.einnovation.temu","com.einnovation.temu"},
 {"com.walmart.android","com.walmart.electronics"},{"com.target.ui","com.target.Target"},
 {"com.bestbuy.android","com.bestbuy.BestBuy"},{"com.costco.app.android","com.costco.costco"},
 {"com.ikea.ikeaapp","com.ikea.ikeaapp"},{"com.adidas.app","com.adidas.app"},
 {"com.google.android.apps.authenticator2","com.google.Authenticator"},
 {"com.microsoft.office.word","com.microsoft.Office.Word"},{"com.microsoft.office.excel","com.microsoft.Office.Excel"},
 {"com.microsoft.office.powerpoint","com.microsoft.Office.Powerpoint"},
 {"com.adobe.reader","com.adobe.Adobe-Reader"},{"com.adobe.psmobile","com.adobe.PSMobile"},
 {"com.canva.editor","com.canva.canvaeditor"},{"com.figma.mirror","com.figma.Figma"},
 {"org.videolan.vlc","org.videolan.vlc-ios"},{"com.mxtech.videoplayer.ad","com.mxtech.videoplayer"},
};
#define DP_APK_MAP_N ((int)(sizeof(kDpApkMap)/sizeof(kDpApkMap[0])))
typedef struct { char path[200]; unsigned method,csize,usize,loff; } DpZipEnt;
static int dpZipList(int fd, long fsz, DpZipEnt **out, int *nOut, long long *shiftOut) {
    long tailLen = fsz < 65557 ? fsz : 65557;
    unsigned char *tail = (unsigned char *)malloc((size_t)(tailLen>0?tailLen:1));
    long eocdOff = -1;
    if (tail && fsz >= 22 && lseek(fd, fsz-tailLen, SEEK_SET) >= 0 &&
        zipReadFull(fd, tail, (size_t)tailLen))
        for (long i = tailLen-22; i >= 0; i--) {
            if (!(tail[i]==0x50&&tail[i+1]==0x4B&&tail[i+2]==0x05&&tail[i+3]==0x06)) continue;
            if ((long)zrd16(tail+i+20) != tailLen-i-22) continue;
            eocdOff = fsz-tailLen+i; break;
        }
    if (eocdOff < 0) { free(tail); return 0; }
    unsigned char *eocd = tail + (eocdOff-(fsz-tailLen));
    unsigned total=zrd16(eocd+10), cdSize=zrd32(eocd+12), cdOff=zrd32(eocd+16);
    long long shift=(long long)eocdOff-((long long)cdOff+cdSize);
    free(tail);
    if (total==0xFFFF || cdSize>(32u<<20)) return 0;
    unsigned char *cd=(unsigned char*)malloc(cdSize?cdSize:1);
    DpZipEnt *ents=(DpZipEnt*)calloc(total?total:1,sizeof(DpZipEnt));
    if (!cd||!ents||lseek(fd,(long)(cdOff+shift),SEEK_SET)<0||!zipReadFull(fd,cd,cdSize)) {
        free(cd);free(ents);return 0;
    }
    int n=0; size_t p=0;
    for (unsigned e=0;e<total;e++) {
        if (p+46>cdSize||!(cd[p]==0x50&&cd[p+1]==0x4B&&cd[p+2]==0x01&&cd[p+3]==0x02)) break;
        unsigned nlen=zrd16(cd+p+28),elen=zrd16(cd+p+30),clen=zrd16(cd+p+32);
        if (p+46+nlen+elen+clen>cdSize) break;
        DpZipEnt *en=&ents[n];
        unsigned cp=nlen<sizeof(en->path)-1?nlen:sizeof(en->path)-1;
        memcpy(en->path,cd+p+46,cp);en->path[cp]=0;
        en->method=zrd16(cd+p+10);en->csize=zrd32(cd+p+20);
        en->usize=zrd32(cd+p+24);en->loff=zrd32(cd+p+42);
        if (nlen<sizeof(en->path)) n++;
        p+=46+nlen+elen+clen;
    }
    free(cd);*out=ents;*nOut=n;*shiftOut=shift;return 1;
}
static unsigned char *dpZipExtract(int fd,long fsz,long long shift,
                                   const DpZipEnt *en,size_t *outLen) {
    *outLen=0;
    if (en->usize==0||en->usize>(64u<<20)||en->csize>(64u<<20)) return NULL;
    long long lhOff=(long long)en->loff+shift; unsigned char lh[30];
    if (lhOff<0||lhOff+30>fsz||lseek(fd,(long)lhOff,SEEK_SET)<0||
        !zipReadFull(fd,lh,30)||!(lh[0]==0x50&&lh[1]==0x4B&&lh[2]==0x03&&lh[3]==0x04))
        return NULL;
    long long dataOff=lhOff+30+zrd16(lh+26)+zrd16(lh+28);
    if (dataOff+en->csize>fsz) return NULL;
    unsigned char *c=(unsigned char*)malloc(en->csize?en->csize:1);
    unsigned char *u=(unsigned char*)malloc(en->usize?en->usize:1);
    if (!c||!u){free(c);free(u);return NULL;}
    size_t ulen=0;
    if (lseek(fd,(long)dataOff,SEEK_SET)>=0&&zipReadFull(fd,c,en->csize)) {
        if (en->method==0&&en->csize==en->usize){memcpy(u,c,en->usize);ulen=en->usize;}
        else if (en->method==8&&ceInflate(c,en->csize,u,en->usize,&ulen)!=0) ulen=0;
    }
    free(c);
    if (!ulen){free(u);return NULL;}
    *outLen=ulen;return u;
}
static const DpZipEnt *dpZipFind(const DpZipEnt *ents,int n,const char *path){
    for(int i=0;i<n;i++) if(!strcmp(ents[i].path,path)) return &ents[i];
    return NULL;
}
/* arsc 字符串池解码(utf8/utf16),返回 malloc 数组 */
static char **dpArscPool(const unsigned char *a,size_t len,size_t o,int *nOut){
    *nOut=0; if(o+28>len) return NULL;
    unsigned hs=zrd16(a+o+2),cnt=zrd32(a+o+8),flags=zrd32(a+o+16);
    unsigned sstart=zrd32(a+o+20);
    if(cnt>200000||o+hs+(size_t)cnt*4>len) return NULL;
    char **strs=(char**)calloc(cnt?cnt:1,sizeof(char*));
    if(!strs) return NULL;
    for(unsigned i=0;i<cnt;i++){
        size_t p=o+sstart+zrd32(a+o+hs+i*4);
        if(p>=len){strs[i]=dbDup("");continue;}
        if(flags&0x100){
            for(int k=0;k<2;k++){ if(p<len&&(a[p]&0x80))p+=2;else p+=1; }
            size_t e=p; while(e<len&&a[e])e++;
            strs[i]=(char*)malloc(e-p+1);
            if(!strs[i]){strs[i]=dbDup("");continue;}
            memcpy(strs[i],a+p,e-p);strs[i][e-p]=0;
        }else{
            if(p+2>len){strs[i]=dbDup("");continue;}
            unsigned ln=zrd16(a+p);p+=2;
            if(ln&0x8000){ln=((ln&0x7fff)<<16)|(p+2<=len?zrd16(a+p):0);p+=2;}
            if(ln>1048576){strs[i]=dbDup("");continue;} char *buf=(char*)malloc((size_t)ln*3+1); if(!buf){strs[i]=dbDup("");continue;} size_t bo=0;
            for(unsigned k=0;k<ln&&p+2<=len;k++,p+=2){
                unsigned ch=zrd16(a+p);
                if(ch<0x80)buf[bo++]=(char)ch;
                else if(ch<0x800){buf[bo++]=(char)(0xC0|(ch>>6));buf[bo++]=(char)(0x80|(ch&63));}
                else{buf[bo++]=(char)(0xE0|(ch>>12));buf[bo++]=(char)(0x80|((ch>>6)&63));buf[bo++]=(char)(0x80|(ch&63));}
            }
            buf[bo]=0;strs[i]=buf;
        }
    }
    *nOut=(int)cnt;return strs;
}
static void dpFreeStrs(char **s,int n){if(!s)return;for(int i=0;i<n;i++)free(s[i]);free(s);}
/* drawable 名 -> res 路径(只收 .png,多配置取最后 nodpi 覆盖) */
typedef struct{char *name;char *path;} DpDraw;
static int dpArscDrawables(const unsigned char *a,size_t len,DpDraw **out,int *nOut){
    *out=NULL;*nOut=0; if(len<12) return 0;
    int gn=0; char **g=dpArscPool(a,len,12,&gn); if(!g) return 0;
    size_t o=12+zrd32(a+12+4);
    DpDraw *draws=NULL;int dn=0,dcap=0;
    while(o+8<=len){
        unsigned typ=zrd16(a+o),hs=zrd16(a+o+2),size=zrd32(a+o+4);
        if(size<8||o+size>len) break;
        if(typ==0x200&&hs>=288){
            unsigned ts=zrd32(a+o+268),ks=zrd32(a+o+276);
            int tn=0,kn=0;char **types=dpArscPool(a,len,o+ts,&tn);
            char **keys=dpArscPool(a,len,o+ks,&kn);
            size_t p=o+hs;
            while(types&&keys&&p+8<=o+size){
                unsigned t2=zrd16(a+p),h2=zrd16(a+p+2),s2=zrd32(a+p+4);
                if(s2<8||p+s2>o+size) break;
                if(t2==0x201&&h2>=20){
                    unsigned id=a[p+8],ec=zrd32(a+p+12),es=zrd32(a+p+16);
                    if(id>=1&&(int)id<=tn&&!strcmp(types[id-1],"drawable")){
                        for(unsigned i=0;i<ec;i++){
                            if(p+h2+(size_t)i*4+4>len) break;
                            unsigned eo=zrd32(a+p+h2+i*4);
                            if(eo==0xFFFFFFFF) continue;
                            size_t ep=p+es+eo; if(ep+16>len) continue;
                            if(zrd16(a+ep+2)&1) continue;
                            unsigned ei=zrd32(a+ep+4);
                            if(a[ep+11]!=3) continue;
                            unsigned vd=zrd32(a+ep+12);
                            if((int)ei>=kn||(int)vd>=gn) continue;
                            if(!extIs(g[vd],"png")) continue;
                            int found=-1;
                            for(int k=0;k<dn;k++)if(!strcmp(draws[k].name,keys[ei])){found=k;break;}
                            if(found>=0){free(draws[found].path);draws[found].path=dbDup(g[vd]);}
                            else{
                                if(dn>=dcap){dcap=dcap?dcap*2:4096;
                                    DpDraw *nd=(DpDraw*)realloc(draws,sizeof(DpDraw)*(size_t)dcap);
                                    if(!nd){dpFreeStrs(types,tn);dpFreeStrs(keys,kn);
                                        dpFreeStrs(g,gn);
                                        for(int k2=0;k2<dn;k2++){free(draws[k2].name);free(draws[k2].path);}
                                        free(draws);return 0;}
                                    draws=nd;}
                                draws[dn].name=dbDup(keys[ei]);
                                draws[dn].path=dbDup(g[vd]);dn++;
                            }
                        }
                    }
                }
                p+=s2;
            }
            dpFreeStrs(types,tn);dpFreeStrs(keys,kn);
            break;
        }
        o+=size;
    }
    dpFreeStrs(g,gn);*out=draws;*nOut=dn;return dn>0;
}
/* 二进制AXML appfilter(Circo等res/xml/appfilter.xml):解析字符串池+
   start-element属性,合成与assets文本版同形行
   ComponentInfo{pkg/...} drawable="名",下游映射循环不变。
   只读校验所有偏移,坏数据返回NULL不崩。 */
static unsigned dpAx32(const unsigned char *b,size_t n,size_t o){
    return (o+4<=n)?zrd32(b+o):0; }
static int dpAxStr(const unsigned char *b,size_t n,size_t poolOff,
                   unsigned poolSize,unsigned idx,char *out,size_t cap){
    if(poolOff+28>n)return 0;
    unsigned count=zrd32(b+poolOff+8),flags=zrd32(b+poolOff+16);
    unsigned strStart=zrd32(b+poolOff+20);
    if(idx>=count)return 0;
    size_t offPos=poolOff+28+(size_t)idx*4;
    if(offPos+4>n)return 0;
    size_t so=poolOff+strStart+zrd32(b+offPos);
    if(so>=poolOff+poolSize||so>=n)return 0;
    size_t o=0;
    if(flags&0x100){ /* UTF-8池:u8len(可双字节)+u8bytelen+bytes */
        unsigned l1=b[so++]; if(l1&0x80){if(so>=n)return 0;so++;}
        if(so>=n)return 0;
        unsigned bl=b[so++]; if(bl&0x80){if(so>=n)return 0;bl=((bl&0x7f)<<8)|b[so++];}
        if(so+bl>n)return 0;
        size_t cp=bl<cap-1?bl:cap-1; memcpy(out,b+so,cp); out[cp]=0; return 1;
    }
    /* UTF-16池:u16len(可双字)+UTF16LE,取ASCII段 */
    if(so+2>n)return 0;
    unsigned len=zrd16(b+so); so+=2;
    if(len&0x8000){ if(so+2>n)return 0;
        len=((len&0x7fff)<<16)|zrd16(b+so); so+=2; }
    for(unsigned k=0;k<len&&so+2<=n;k++,so+=2){
        unsigned ch=zrd16(b+so);
        if(o+1<cap) out[o++]=(ch<128)?(char)ch:'?';
    }
    out[o]=0; return 1;
}
static char *dpAxmlAppfilter(const unsigned char *b,size_t n,size_t *outLen){
    if(!b||n<16||zrd16(b)!=0x0003)return NULL;
    size_t poolOff=0; unsigned poolSize=0;
    size_t o=8;
    while(o+8<=n){
        unsigned type=zrd16(b+o),size=zrd32(b+o+4);
        if(size<8||o+size>n)break;
        if(type==0x0001){poolOff=o;poolSize=size;break;}
        o+=size;
    }
    if(!poolOff)return NULL;
    size_t cap=1<<16,len=0; char *out=(char*)malloc(cap);
    if(!out)return NULL; out[0]=0;
    o=8;
    while(o+8<=n){
        unsigned type=zrd16(b+o),size=zrd32(b+o+4);
        if(size<8||o+size>n)break;
        if(type==0x0102&&size>=36){ /* start element */
            unsigned attrStart=zrd16(b+o+24),attrSize=zrd16(b+o+26);
            unsigned attrCount=zrd16(b+o+28);
            char comp[512]="",draw[160]="";
            for(unsigned a=0;a<attrCount;a++){
                size_t ao=o+16+attrStart+(size_t)a*attrSize;
                if(attrSize<20||ao+20>o+size)break;
                char an[64],av[512];
                if(!dpAxStr(b,n,poolOff,poolSize,dpAx32(b,n,ao+4),an,sizeof(an)))continue;
                unsigned raw=dpAx32(b,n,ao+8);
                if(raw==0xFFFFFFFFu)continue;
                if(!dpAxStr(b,n,poolOff,poolSize,raw,av,sizeof(av)))continue;
                if(!strcmp(an,"component"))snprintf(comp,sizeof(comp),"%s",av);
                else if(!strcmp(an,"drawable"))snprintf(draw,sizeof(draw),"%s",av);
            }
            if(comp[0]&&draw[0]){
                char line[760];
                int ll=snprintf(line,sizeof(line),"%s drawable=\"%s\"\n",comp,draw);
                if(ll>0){
                    if(len+(size_t)ll+1>cap){
                        size_t ncap=cap*2; while(len+(size_t)ll+1>ncap)ncap*=2;
                        char *nb=(char*)realloc(out,ncap);
                        if(!nb){free(out);return NULL;}
                        out=nb;cap=ncap;
                    }
                    memcpy(out+len,line,(size_t)ll);len+=(size_t)ll;out[len]=0;
                }
            }
        }
        o+=size;
    }
    if(!len){free(out);return NULL;}
    if(outLen)*outLen=len;
    return out;
}
static int dpRepackApk(const char *rawPath,const DpPack *pack,
                       char outPaths[][MAX_PATH],int *chunksOut,int *keptOut,
                       char *err,size_t errCap){
    *chunksOut=0;*keptOut=0;
    int fd=open(rawPath,0);
    if(fd<0){snprintf(err,errCap,"下载的 APK 打不开，点重试。");return -1;}
    long fsz=lseek(fd,0,SEEK_END);
    DpZipEnt *ents=NULL;int nEnt=0;long long shift=0;
    if(!dpZipList(fd,fsz,&ents,&nEnt,&shift)){
        close(fd);snprintf(err,errCap,"APK 损坏或不完整，点重试。");return -1;}
    const DpZipEnt *afE=dpZipFind(ents,nEnt,"assets/appfilter.xml");
    int afAxml=0;
    if(!afE){afE=dpZipFind(ents,nEnt,"res/xml/appfilter.xml");afAxml=afE!=NULL;}
    const DpZipEnt *arE=dpZipFind(ents,nEnt,"resources.arsc");
    size_t afLen=0,arLen=0;
    unsigned char *af=afE?dpZipExtract(fd,fsz,shift,afE,&afLen):NULL;
    unsigned char *ar=arE?dpZipExtract(fd,fsz,shift,arE,&arLen):NULL;
    DpDraw *draws=NULL;int dn=0;
    if(!af||!ar||!dpArscDrawables(ar,arLen,&draws,&dn)){
        free(af);free(ar);free(ents);close(fd);
        snprintf(err,errCap,"APK 里没解析到 appfilter/resources.arsc，不能导入，换一个试试。");
        return -1;
    }
    free(ar);
    char *afS=NULL;
    if(afAxml){ /* Circo等:二进制AXML合成文本行 */
        afS=dpAxmlAppfilter(af,afLen,NULL); free(af); af=NULL;
        if(!afS){free(ents);close(fd);
            for(int k=0;k<dn;k++){free(draws[k].name);free(draws[k].path);}
            free(draws);
            snprintf(err,errCap,"APK 的 appfilter 解析失败，不能导入，换一个试试。");
            return -1;}
    } else {
        afS=(char*)malloc(afLen+1);
        if(!afS){free(af);free(ents);close(fd);
            for(int k=0;k<dn;k++){free(draws[k].name);free(draws[k].path);}
            free(draws);snprintf(err,errCap,"内存不足，点重试。");return -1;}
        memcpy(afS,af,afLen);afS[afLen]=0;free(af);
    }
    if(!g_crcReady)crcInit();
    char dir[MAX_PATH];dpTmpDir(dir,sizeof(dir));
    DpRec *recs=(DpRec*)calloc(DP_CHUNK_MAX,sizeof(DpRec));
    if(!recs){free(afS);free(ents);close(fd);
        for(int k=0;k<dn;k++){free(draws[k].name);free(draws[k].path);}
        free(draws);snprintf(err,errCap,"内存不足，点重试。");return -1;}
    int written=0,kept=0,chunk=0,nRec=0,outFd=-1,chunkFail=0;unsigned offset=0;
    id_t pool2=m0(m0(K("NSAutoreleasePool"),"alloc"),"init");
    for(int m=0;m<DP_APK_MAP_N;m++){
        /* appfilter:ComponentInfo{安卓包名/...} drawable="名" */
        char needle[200];snprintf(needle,sizeof(needle),"ComponentInfo{%s/",kDpApkMap[m][0]);
        const char *hit=strstr(afS,needle); if(!hit) continue;
        const char *dr=strstr(hit,"drawable=\""); if(!dr||dr-hit>400) continue;
        dr+=10;const char *de=strchr(dr,'"'); if(!de||de-dr>120) continue;
        char dname[140];memcpy(dname,dr,(size_t)(de-dr));dname[de-dr]=0;
        const char *rpath=NULL;
        for(int k=0;k<dn;k++)if(!strcmp(draws[k].name,dname)){rpath=draws[k].path;break;}
        if(!rpath) continue;
        const DpZipEnt *en=dpZipFind(ents,nEnt,rpath); if(!en) continue;
        size_t ulen=0;unsigned char *udata=dpZipExtract(fd,fsz,shift,en,&ulen);
        if(!udata||ulen<24||udata[0]!=0x89||udata[1]!='P'){free(udata);continue;}
        size_t flen=0;unsigned char *fdata=dpResize256(udata,ulen,&flen);
        const unsigned char *final=fdata?fdata:udata;
        size_t finalLen=fdata?flen:ulen; if(!fdata)kept++;
        char name[180];snprintf(name,sizeof(name),"%s.png",kDpApkMap[m][1]);
        if(outFd<0||nRec>=DP_CHUNK_MAX){
            if(outFd>=0){if(!dpWriteChunk(dir,pack,chunk,recs,nRec,offset,outFd,NULL,0))chunkFail=1;close(outFd);outFd=-1;
                if(chunkFail){free(fdata);free(udata);break;}}
            if(chunk>=4){free(fdata);free(udata);break;}
            if(chunk==0)snprintf(outPaths[chunk],MAX_PATH,"%s/%s.zip",dir,pack->id);
            else snprintf(outPaths[chunk],MAX_PATH,"%s/%s-%d.zip",dir,pack->id,chunk+1);
            outFd=open(outPaths[chunk],O_WRONLY|O_CREAT|O_TRUNC,0644);
            if(outFd<0){free(fdata);free(udata);break;}
            chunk++;nRec=0;offset=0;
        }
        unsigned crc=crcUpdate(0xFFFFFFFFu,final,finalLen)^0xFFFFFFFFu;
        unsigned nameLen=(unsigned)strlen(name);unsigned char hdr[30];
        memset(hdr,0,sizeof(hdr));put32(hdr+0,0x04034B50);put16(hdr+4,20);
        put16(hdr+6,0x0800);put32(hdr+14,crc);put32(hdr+18,(unsigned)finalLen);
        put32(hdr+22,(unsigned)finalLen);put16(hdr+26,nameLen);
        int wok=zipWriteAll(outFd,hdr,sizeof(hdr))&&
                zipWriteAll(outFd,(const unsigned char*)name,nameLen)&&
                zipWriteAll(outFd,final,finalLen);
        free(fdata);free(udata); if(!wok)break;
        DpRec *r=&recs[nRec++];snprintf(r->name,sizeof(r->name),"%s",name);
        r->crc=crc;r->size=(unsigned)finalLen;r->offset=offset;
        offset+=(unsigned)sizeof(hdr)+nameLen+(unsigned)finalLen;written++;
    }
    if(pool2)v0(pool2,"drain");
    if(outFd>=0){if(!dpWriteChunk(dir,pack,chunk,recs,nRec,offset,outFd,NULL,0))chunkFail=1;close(outFd);}
    for(int k=0;k<dn;k++){free(draws[k].name);free(draws[k].path);}
    free(draws);free(afS);free(recs);free(ents);close(fd);
    if(chunkFail){for(int k=0;k<chunk;k++)unlink(outPaths[k]);
        *chunksOut=0;snprintf(err,errCap,"重打包写盘失败，残包已删，点重试。");return -1;}
    *chunksOut=chunk;*keptOut=kept;
    crumbLog("APK图标包解析 mapped=%d drawables=%d",written,dn);
    if(written==0)
        snprintf(err,errCap,"APK 解析到了，但映射表里的国内常用应用一张都没对上，不能导入。");
    return written;
}
/* 重打包:校验 BundleID PNG 数,规范化命名+256,分包写 STORE zip。
   返回写入张数,-1 失败(err 明示)。 */
static int dpRepack(const char *rawPath, const DpPack *pack,
                    char outPaths[][MAX_PATH], int *chunksOut, int *keptOut,
                    char *err, size_t errCap) {
    if (pack->kind == 1)
        return dpRepackApk(rawPath, pack, outPaths, chunksOut, keptOut, err, errCap);
    *chunksOut = 0; *keptOut = 0;
    int fd = open(rawPath, 0);
    if (fd < 0) { snprintf(err, errCap, "下载的 zip 打不开，点重试。"); return -1; }
    long fsz = lseek(fd, 0, SEEK_END);
    long tailLen = fsz < 65557 ? fsz : 65557;
    unsigned char *tail = (unsigned char *)malloc((size_t)(tailLen > 0 ? tailLen : 1));
    long eocdOff = -1;
    if (tail && fsz >= 22 && lseek(fd, fsz - tailLen, SEEK_SET) >= 0 &&
        zipReadFull(fd, tail, (size_t)tailLen)) {
        for (long i = tailLen - 22; i >= 0; i--) {
            if (!(tail[i] == 0x50 && tail[i+1] == 0x4B &&
                  tail[i+2] == 0x05 && tail[i+3] == 0x06)) continue;
            if ((long)zrd16(tail + i + 20) != tailLen - i - 22) continue;
            eocdOff = fsz - tailLen + i;
            break;
        }
    }
    if (eocdOff < 0) {
        free(tail); close(fd);
        snprintf(err, errCap, "下到的 zip 损坏或不完整，点重试。");
        return -1;
    }
    unsigned char *eocd = tail + (eocdOff - (fsz - tailLen));
    unsigned total = zrd16(eocd + 10);
    unsigned cdSize = zrd32(eocd + 12);
    unsigned cdOff = zrd32(eocd + 16);
    long long shift = (long long)eocdOff - ((long long)cdOff + cdSize);
    free(tail);
    if (total == 0xFFFF || cdSize > (16u << 20)) {
        close(fd);
        snprintf(err, errCap, "zip 格式不支持（zip64/中央目录过大），换一个图标包。");
        return -1;
    }
    unsigned char *cd = (unsigned char *)malloc(cdSize ? cdSize : 1);
    DpEnt *ents = (DpEnt *)calloc(8192, sizeof(DpEnt));
    if (!cd || !ents || lseek(fd, (long)(cdOff + shift), SEEK_SET) < 0 ||
        !zipReadFull(fd, cd, cdSize)) {
        free(cd); free(ents); close(fd);
        snprintf(err, errCap, "zip 中央目录损坏，点重试。");
        return -1;
    }
    int nEnt = 0;
    size_t p = 0;
    for (unsigned e = 0; e < total; e++) {
        if (p + 46 > cdSize ||
            !(cd[p] == 0x50 && cd[p+1] == 0x4B && cd[p+2] == 0x01 &&
              cd[p+3] == 0x02)) break;
        unsigned method = zrd16(cd + p + 10);
        unsigned csize = zrd32(cd + p + 20);
        unsigned usize = zrd32(cd + p + 24);
        unsigned nlen = zrd16(cd + p + 28);
        unsigned elen = zrd16(cd + p + 30);
        unsigned clen = zrd16(cd + p + 32);
        unsigned loff = zrd32(cd + p + 42);
        if (p + 46 + nlen + elen + clen > cdSize) break;
        char path[640];
        unsigned cp = nlen < sizeof(path) - 1 ? nlen : sizeof(path) - 1;
        memcpy(path, cd + p + 46, cp); path[cp] = 0;
        p += 46 + nlen + elen + clen;
        if (nlen >= sizeof(path)) continue;
        if (!strstr(path, pack->filter)) continue;
        const char *base = strrchr(path, '/');
        base = base ? base + 1 : path;
        char norm[160]; int pref = 0;
        if (!dpNormBundle(base, norm, sizeof(norm), &pref)) continue;
        if (usize == 0 || usize > (16u << 20) || csize > (16u << 20)) continue;
        if (nEnt >= 8192) break;
        DpEnt *en = &ents[nEnt++];
        snprintf(en->name, sizeof(en->name), "%s", norm);
        en->method = method; en->csize = csize; en->usize = usize;
        en->loff = loff; en->pref = pref;
    }
    free(cd);
    if (nEnt == 0) {
        free(ents); close(fd);
        snprintf(err, errCap,
                 "这个包里没校验到 BundleID 命名的 PNG，不能导入，换一个试试。");
        return -1;
    }
    qsort(ents, (size_t)nEnt, sizeof(DpEnt), dpEntCmp);
    if (!g_crcReady) crcInit();
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    DpRec *recs = (DpRec *)calloc(DP_CHUNK_MAX, sizeof(DpRec));
    if (!recs) { free(ents); close(fd);
        snprintf(err, errCap, "内存不足，点重试。"); return -1; }
    int written = 0, kept = 0, chunk = 0, nRec = 0, outFd = -1, chunkFail = 0;
    unsigned offset = 0;
    char prev[160] = "";
    id_t pool2 = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (int i = 0; i < nEnt; i++) {
        DpEnt *en = &ents[i];
        if (!strcasecmp(en->name, prev)) continue;   /* 同 BundleID 只留一张 */
        snprintf(prev, sizeof(prev), "%s", en->name);
        long long lhOff = (long long)en->loff + shift;
        unsigned char lh[30];
        if (lhOff < 0 || lhOff + 30 > fsz ||
            lseek(fd, (long)lhOff, SEEK_SET) < 0 || !zipReadFull(fd, lh, 30) ||
            !(lh[0] == 0x50 && lh[1] == 0x4B && lh[2] == 0x03 && lh[3] == 0x04))
            continue;
        unsigned lnlen = zrd16(lh + 26), lelen = zrd16(lh + 28);
        long long dataOff = lhOff + 30 + lnlen + lelen;
        if (dataOff + en->csize > fsz) continue;
        unsigned char *cdata = (unsigned char *)malloc(en->csize ? en->csize : 1);
        unsigned char *udata = (unsigned char *)malloc(en->usize ? en->usize : 1);
        if (!cdata || !udata) { free(cdata); free(udata); continue; }
        int ok = lseek(fd, (long)dataOff, SEEK_SET) >= 0 &&
                 zipReadFull(fd, cdata, en->csize);
        size_t ulen = 0;
        if (ok && en->method == 0 && en->csize == en->usize) {
            memcpy(udata, cdata, en->usize); ulen = en->usize;
        } else if (ok && en->method == 8) {
            if (ceInflate(cdata, en->csize, udata, en->usize, &ulen) != 0)
                ulen = 0;
        }
        free(cdata);
        if (!ulen || ulen < 24 || udata[0] != 0x89 || udata[1] != 'P' ||
            udata[2] != 'N' || udata[3] != 'G') { free(udata); continue; }
        size_t flen = 0;
        unsigned char *fdata = dpResize256(udata, ulen, &flen);
        const unsigned char *final = fdata ? fdata : udata;
        size_t finalLen = fdata ? flen : ulen;
        if (!fdata) kept++;
        if (outFd < 0 || nRec >= DP_CHUNK_MAX) {
            if (outFd >= 0) {
                if (!dpWriteChunk(dir, pack, chunk, recs, nRec, offset, outFd,
                                  NULL, 0)) chunkFail = 1;
                close(outFd); outFd = -1;
                if (chunkFail) { free(fdata); free(udata); break; }
            }
            if (chunk >= 4) { free(fdata); free(udata); break; }
            if (chunk == 0)
                snprintf(outPaths[chunk], MAX_PATH, "%s/%s.zip", dir, pack->id);
            else
                snprintf(outPaths[chunk], MAX_PATH, "%s/%s-%d.zip",
                         dir, pack->id, chunk + 1);
            outFd = open(outPaths[chunk], O_WRONLY | O_CREAT | O_TRUNC, 0644);
            if (outFd < 0) { free(fdata); free(udata); break; }
            chunk++; nRec = 0; offset = 0;
        }
        unsigned crc = crcUpdate(0xFFFFFFFFu, final, finalLen) ^ 0xFFFFFFFFu;
        unsigned nameLen = (unsigned)strlen(en->name);
        unsigned char hdr[30];
        memset(hdr, 0, sizeof(hdr));
        put32(hdr + 0, 0x04034B50);
        put16(hdr + 4, 20);
        put16(hdr + 6, 0x0800);
        put32(hdr + 14, crc);
        put32(hdr + 18, (unsigned)finalLen);
        put32(hdr + 22, (unsigned)finalLen);
        put16(hdr + 26, nameLen);
        int wok = zipWriteAll(outFd, hdr, sizeof(hdr)) &&
                  zipWriteAll(outFd, (const unsigned char *)en->name, nameLen) &&
                  zipWriteAll(outFd, final, finalLen);
        free(fdata); free(udata);
        if (!wok) break;
        DpRec *r = &recs[nRec++];
        snprintf(r->name, sizeof(r->name), "%s", en->name);
        r->crc = crc; r->size = (unsigned)finalLen; r->offset = offset;
        offset += (unsigned)sizeof(hdr) + nameLen + (unsigned)finalLen;
        written++;
        if ((written & 63) == 0 && pool2) {
            v0(pool2, "drain");
            pool2 = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        }
    }
    if (pool2) v0(pool2, "drain");
    if (outFd >= 0) {
        if (!dpWriteChunk(dir, pack, chunk, recs, nRec, offset, outFd, NULL, 0))
            chunkFail = 1;
        close(outFd);
    }
    free(recs); free(ents); close(fd);
    if (chunkFail) { for (int k = 0; k < chunk; k++) unlink(outPaths[k]);
        *chunksOut = 0;
        snprintf(err, errCap, "重打包写盘失败，残包已删，点重试。");
        return -1; }
    *chunksOut = chunk; *keptOut = kept;
    if (written == 0)
        snprintf(err, errCap,
                 "下载到了，但没有一张 PNG 通过校验，不能导入，换一个试试。");
    return written;
}
/* appfilter源码zip重打包(2026-12-29搜索扩源):zip内appfilter.xml
   (assets优先,文本版;二进制AXML走dpAxmlAppfilter)+drawable
   PNG/WebP按文件名匹配,安卓包名映射Bundle ID同APK管线。
   返回写入张数,-1失败err明示。 */
static int dpRepackAppfilterZip(const char *rawPath, const DpPack *pack,
                                char outPaths[][MAX_PATH], int *chunksOut,
                                int *keptOut, char *err, size_t errCap) {
    *chunksOut = 0; *keptOut = 0;
    int fd = open(rawPath, 0);
    if (fd < 0) { snprintf(err, errCap, "下载的 zip 打不开，点重试。"); return -1; }
    long fsz = lseek(fd, 0, SEEK_END);
    DpZipEnt *ents = NULL; int nEnt = 0; long long shift = 0;
    if (!dpZipList(fd, fsz, &ents, &nEnt, &shift)) {
        close(fd);
        snprintf(err, errCap, "zip 损坏或不完整，点重试。");
        return -1;
    }
    const DpZipEnt *afE = NULL;
    for (int i = 0; i < nEnt; i++) {
        const char *base = strrchr(ents[i].path, '/');
        base = base ? base + 1 : ents[i].path;
        if (strcmp(base, "appfilter.xml")) continue;
        if (strstr(ents[i].path, "assets/")) { afE = &ents[i]; break; }
        if (!afE) afE = &ents[i];
    }
    size_t afLen = 0;
    unsigned char *af = afE ? dpZipExtract(fd, fsz, shift, afE, &afLen) : NULL;
    if (!af) {
        free(ents); close(fd);
        snprintf(err, errCap,
                 "这个包里没解析到 appfilter.xml，不能导入，换一个或打开原站。");
        return -1;
    }
    char *afS = NULL;
    if (afLen >= 2 && af[0] == 0x03 && af[1] == 0x00) {
        afS = dpAxmlAppfilter(af, afLen, NULL);
        free(af);
        if (!afS) {
            free(ents); close(fd);
            snprintf(err, errCap, "appfilter 解析失败，不能导入，换一个试试。");
            return -1;
        }
    } else {
        afS = (char *)malloc(afLen + 1);
        if (!afS) { free(af); free(ents); close(fd);
            snprintf(err, errCap, "内存不足，点重试。"); return -1; }
        memcpy(afS, af, afLen); afS[afLen] = 0; free(af);
    }
    if (!g_crcReady) crcInit();
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    DpRec *recs = (DpRec *)calloc(DP_CHUNK_MAX, sizeof(DpRec));
    if (!recs) { free(afS); free(ents); close(fd);
        snprintf(err, errCap, "内存不足，点重试。"); return -1; }
    int written = 0, kept = 0, chunk = 0, nRec = 0, outFd = -1, chunkFail = 0;
    unsigned offset = 0;
    id_t pool2 = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (int m = 0; m < DP_APK_MAP_N; m++) {
        char needle[200];
        snprintf(needle, sizeof(needle), "ComponentInfo{%s/", kDpApkMap[m][0]);
        const char *hit = strstr(afS, needle);
        if (!hit) continue;
        const char *dr = strstr(hit, "drawable=\"");
        if (!dr || dr - hit > 400) continue;
        dr += 10;
        const char *de = strchr(dr, '"');
        if (!de || de - dr > 120) continue;
        char dname[140]; memcpy(dname, dr, (size_t)(de - dr)); dname[de - dr] = 0;
        /* drawable文件按basename匹配,优先nodpi/xxxhdpi/xxhdpi */
        const DpZipEnt *en = NULL; int bestScore = -1;
        for (int i = 0; i < nEnt; i++) {
            const char *base = strrchr(ents[i].path, '/');
            base = base ? base + 1 : ents[i].path;
            char wantP[160], wantW[160];
            snprintf(wantP, sizeof(wantP), "%s.png", dname);
            snprintf(wantW, sizeof(wantW), "%s.webp", dname);
            if (strcmp(base, wantP) && strcmp(base, wantW)) continue;
            int score = strstr(ents[i].path, "nodpi") ? 3 :
                        strstr(ents[i].path, "xxxhdpi") ? 2 :
                        strstr(ents[i].path, "xxhdpi") ? 1 : 0;
            if (score > bestScore) { bestScore = score; en = &ents[i]; }
        }
        if (!en) continue;
        size_t ulen = 0;
        unsigned char *udata = dpZipExtract(fd, fsz, shift, en, &ulen);
        if (!udata || ulen < 24) { free(udata); continue; }
        int isPng = udata[0] == 0x89 && udata[1] == 'P';
        int isWebp = ulen > 12 && !memcmp(udata, "RIFF", 4) &&
                     !memcmp(udata + 8, "WEBP", 4);
        if (!isPng && !isWebp) { free(udata); continue; }
        size_t flen = 0;
        unsigned char *fdata = dpResize256(udata, ulen, &flen);
        const unsigned char *final = fdata ? fdata : (isPng ? udata : NULL);
        size_t finalLen = fdata ? flen : ulen;
        if (!final) { free(udata); continue; }  /* WebP转码失败不塞原图 */
        if (!fdata) kept++;
        char name[180];
        snprintf(name, sizeof(name), "%s.png", kDpApkMap[m][1]);
        if (outFd < 0 || nRec >= DP_CHUNK_MAX) {
            if (outFd >= 0) {
                if (!dpWriteChunk(dir, pack, chunk, recs, nRec, offset, outFd,
                                  NULL, 0)) chunkFail = 1;
                close(outFd); outFd = -1;
                if (chunkFail) { free(fdata); free(udata); break; }
            }
            if (chunk >= 4) { free(fdata); free(udata); break; }
            if (chunk == 0)
                snprintf(outPaths[chunk], MAX_PATH, "%s/%s.zip", dir, pack->id);
            else
                snprintf(outPaths[chunk], MAX_PATH, "%s/%s-%d.zip",
                         dir, pack->id, chunk + 1);
            outFd = open(outPaths[chunk], O_WRONLY | O_CREAT | O_TRUNC, 0644);
            if (outFd < 0) { free(fdata); free(udata); break; }
            chunk++; nRec = 0; offset = 0;
        }
        unsigned crc = crcUpdate(0xFFFFFFFFu, final, finalLen) ^ 0xFFFFFFFFu;
        unsigned nameLen = (unsigned)strlen(name);
        unsigned char hdr[30];
        memset(hdr, 0, sizeof(hdr));
        put32(hdr + 0, 0x04034B50); put16(hdr + 4, 20);
        put16(hdr + 6, 0x0800); put32(hdr + 14, crc);
        put32(hdr + 18, (unsigned)finalLen);
        put32(hdr + 22, (unsigned)finalLen);
        put16(hdr + 26, nameLen);
        int wok = zipWriteAll(outFd, hdr, sizeof(hdr)) &&
                  zipWriteAll(outFd, (const unsigned char *)name, nameLen) &&
                  zipWriteAll(outFd, final, finalLen);
        free(fdata); free(udata);
        if (!wok) break;
        DpRec *r = &recs[nRec++];
        snprintf(r->name, sizeof(r->name), "%s", name);
        r->crc = crc; r->size = (unsigned)finalLen; r->offset = offset;
        offset += (unsigned)sizeof(hdr) + nameLen + (unsigned)finalLen;
        written++;
    }
    if (pool2) v0(pool2, "drain");
    if (outFd >= 0) {
        if (!dpWriteChunk(dir, pack, chunk, recs, nRec, offset, outFd, NULL, 0))
            chunkFail = 1;
        close(outFd);
    }
    free(afS); free(recs); free(ents); close(fd);
    if (chunkFail) {
        for (int k = 0; k < chunk; k++) unlink(outPaths[k]);
        *chunksOut = 0;
        snprintf(err, errCap, "重打包写盘失败，残包已删，点重试。");
        return -1;
    }
    *chunksOut = chunk; *keptOut = kept;
    crumbLog("appfilter zip解析 mapped=%d", written);
    if (written == 0)
        snprintf(err, errCap,
                 "解析到了 appfilter，但映射表里的常用应用一张都没对上，不能导入。");
    return written;
}
/* ===== 真后台下载引擎(2026-12-29用户定:切后台继续下,不是回前台才恢复)
   NSURLSession backgroundSessionConfigurationWithIdentifier +
   application:handleEventsForBackgroundURLSession:completionHandler:
   衔接。CEAppDelegate在37模块main()动态建、本文件不能改37,故:
   constructor注册DidFinishLaunching/DidBecomeActive观察者,启动后
   给CEAppDelegate类class_addMethod补handleEvents(系统在
   didFinishLaunching之后才派发它);每次发起下载也补装一次。
   任务落盘(bg-jobs.tsv)+taskDescription=job key,进程被杀后系统
   后台重拉app时重建同identifier session对账:活任务继续、完成
   待处理、消失任务用resumeData/分片已有字节/整包重下兜底。
   限制明示:用户上滑强杀app时iOS取消后台任务且不重拉,下次手动
   打开靠落盘job+resumeData/分片恢复;下载可在后台下完,导入/合并
   等需界面的收尾等回前台(DidBecomeActive)执行,进度不丢。
   附件下载dbDownloadUrl在35模块不在本文件范围,未转换。 */
#define BGDL_ID "com.bsngss.idiconstudio.bgdl"
#define BGDL_MAX 16
#define BGDL_DP 0
#define BGDL_PAN 1
#define BGDL_SEG 2
typedef struct {
    char key[64]; int kind; int state; /* 0下载中 1下完待收尾 2失败待重试 */
    char url[1400]; char referer[1024]; char dest[MAX_PATH];
    char name[200]; int packIdx; int segIdx;
    long long segStart, segEnd, total, got;
    int statusCode; int retries;
} BgJob;
static BgJob g_bgJobs[BGDL_MAX]; static int g_bgJobN, g_bgLoaded;
static id_t g_bgSession, g_bgDelegate;
static void *g_bgSysDone;   /* handleEvents系统completionHandler(Block_copy) */
static volatile int g_bgLock;
static long long g_bgTickAt;
static char g_dlPanStatus[420];
static int g_dlPanBusy;   /* 定义提前:后台引擎进度写它,原定义处已删 */
static char g_bgPanName[200] = "";
static volatile long long g_bgPanGot, g_bgPanTotal;
static void bgLock(void){while(__sync_lock_test_and_set(&g_bgLock,1))usleep(200);}
static void bgUnlock(void){__sync_lock_release(&g_bgLock);}
static void bgJobsPath(char *out, size_t cap) {
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/bg-jobs.tsv", dir);
}
static void bgResumePath(const char *key, char *out, size_t cap) {
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/bg-resume-%s.bin", dir, key);
}
static void bgFieldClean(char *s) {
    for (; *s; s++) if (*s == '\t' || *s == '\n' || *s == '\r') *s = ' ';
}
static void bgJobsSaveLocked(void) {
    char path[MAX_PATH], tmp[MAX_PATH];
    bgJobsPath(path, sizeof(path));
    snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    FILE *fp = fopen(tmp, "wb");
    if (!fp) return;
    for (int i = 0; i < g_bgJobN; i++) {
        BgJob *j = &g_bgJobs[i];
        bgFieldClean(j->url); bgFieldClean(j->referer);
        bgFieldClean(j->dest); bgFieldClean(j->name);
        fprintf(fp, "%s\t%d\t%d\t%s\t%s\t%s\t%s\t%d\t%d\t%lld\t%lld\t%lld\t%lld\t%d\t%d\n",
                j->key, j->kind, j->state, j->url, j->referer, j->dest,
                j->name, j->packIdx, j->segIdx, j->segStart, j->segEnd,
                j->total, j->got, j->statusCode, j->retries);
    }
    fclose(fp);
    rename(tmp, path);
}
static void bgJobsLoadLocked(void) {
    if (g_bgLoaded) return;
    g_bgLoaded = 1;
    char path[MAX_PATH]; bgJobsPath(path, sizeof(path));
    FILE *fp = fopen(path, "rb");
    if (!fp) return;
    char line[4600];
    while (g_bgJobN < BGDL_MAX && fgets(line, sizeof(line), fp)) {
        BgJob *j = &g_bgJobs[g_bgJobN];
        memset(j, 0, sizeof(*j)); j->packIdx = -1; j->segIdx = -1;
        char *f[15]; int nf = 0; char *save = NULL;
        for (char *t = strtok_r(line, "\t\n", &save);
             t && nf < 15; t = strtok_r(NULL, "\t\n", &save)) f[nf++] = t;
        if (nf < 15 || !f[0][0]) continue;
        snprintf(j->key, sizeof(j->key), "%s", f[0]);
        j->kind = atoi(f[1]); j->state = atoi(f[2]);
        snprintf(j->url, sizeof(j->url), "%s", f[3]);
        snprintf(j->referer, sizeof(j->referer), "%s", f[4]);
        snprintf(j->dest, sizeof(j->dest), "%s", f[5]);
        snprintf(j->name, sizeof(j->name), "%s", f[6]);
        j->packIdx = atoi(f[7]); j->segIdx = atoi(f[8]);
        j->segStart = atoll(f[9]); j->segEnd = atoll(f[10]);
        j->total = atoll(f[11]); j->got = atoll(f[12]);
        j->statusCode = atoi(f[13]); j->retries = atoi(f[14]);
        g_bgJobN++;
    }
    fclose(fp);
}
static BgJob *bgFindLocked(const char *key) {
    for (int i = 0; i < g_bgJobN; i++)
        if (!strcmp(g_bgJobs[i].key, key)) return &g_bgJobs[i];
    return NULL;
}
static void bgRemoveLocked(const char *key) {
    for (int i = 0; i < g_bgJobN; i++)
        if (!strcmp(g_bgJobs[i].key, key)) {
            memmove(&g_bgJobs[i], &g_bgJobs[i + 1],
                    sizeof(BgJob) * (size_t)(g_bgJobN - i - 1));
            g_bgJobN--; break;
        }
    char rp[MAX_PATH]; bgResumePath(key, rp, sizeof(rp)); unlink(rp);
    bgJobsSaveLocked();
}
static int bgAppActive(void) {
    id_t app = m0(K("UIApplication"), "sharedApplication");
    if (!app || !respondsTo(app, "applicationState")) return 1;
    return (int)mLL(app, "applicationState") == 0;
}
static void bgProgressTick(BgJob *j) {
    long long now = (long long)(CACurrentMediaTime() * 1000.0);
    if (now - g_bgTickAt < 250) return;
    g_bgTickAt = now;
    if (j->kind == BGDL_DP) {
        g_dpDlGot = j->got; if (j->total > 0) g_dpDlTotal = j->total;
        mxTickMain(7); mxTickMain(4);
    } else {
        long long got = 0, tot = 0;
        bgLock();
        for (int i = 0; i < g_bgJobN; i++)
            if (g_bgJobs[i].kind != BGDL_DP && g_bgJobs[i].state == 0) {
                got += g_bgJobs[i].got;
                if (g_bgJobs[i].kind == BGDL_SEG)
                    tot += g_bgJobs[i].segEnd - g_bgJobs[i].segStart + 1;
                else if (g_bgJobs[i].total > 0) tot += g_bgJobs[i].total;
                snprintf(g_bgPanName, sizeof(g_bgPanName), "%s",
                         g_bgJobs[i].name[0] ? g_bgJobs[i].name : "网盘文件");
            }
        bgUnlock();
        g_bgPanGot = got; g_bgPanTotal = tot;
        if (tot > 0)
            snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                     "后台下载中 %lld%% · %lld/%lld MB（切后台继续下）",
                     got * 100 / tot, got >> 20, tot >> 20);
        else
            snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                     "后台下载中 · %lld MB（总大小未知，切后台继续下）",
                     got >> 20);
        mxTickMain(4);
    }
}
static void bgDidWrite(id_t self, SEL_T cmd, id_t sess, id_t task,
                       long long wrote, long long totalWrote,
                       long long totalExp) {
    (void)self; (void)cmd; (void)sess; (void)wrote;
    const char *key = utf8(m0(task, "taskDescription"));
    if (!key[0]) return;
    BgJob snap; int found = 0;
    bgLock(); bgJobsLoadLocked();
    BgJob *j = bgFindLocked(key);
    if (j) {
        long long cand = totalWrote;
        if (j->kind == BGDL_SEG && j->total < 0)
            cand = (-j->total) + totalWrote;   /* 发起前已有+本任务量 */
        if (cand > j->got) j->got = cand;
        if (j->kind != BGDL_SEG && totalExp > 0) j->total = totalExp;
        snap = *j; found = 1;
    }
    bgUnlock();
    if (found) bgProgressTick(&snap);
}
static void bgDidFinish(id_t self, SEL_T cmd, id_t sess, id_t task,
                        id_t loc) {
    (void)self; (void)cmd; (void)sess;
    const char *key = utf8(m0(task, "taskDescription"));
    const char *lp = loc ? utf8(m0(loc, "path")) : NULL;
    if (!key[0] || !lp) return;
    id_t resp = m0(task, "response");
    int code = (resp && respondsTo(resp, "statusCode"))
                   ? (int)mLL(resp, "statusCode") : 0;
    const char *sug = resp ? utf8(m0(resp, "suggestedFilename")) : NULL;
    bgLock(); bgJobsLoadLocked();
    BgJob *j = bgFindLocked(key);
    if (!j) { bgUnlock(); return; }
    if (code >= 400) {   /* HTTP错误页不落盘冒充文件 */
        j->state = 2; j->statusCode = code; j->retries = 99;
        bgJobsSaveLocked(); bgUnlock();
        mxTickMain(10);
        return;
    }
    if (j->kind == BGDL_SEG && code != 206) {
        j->state = 2; j->statusCode = code;   /* Range被忽略,不拼错字节 */
        bgJobsSaveLocked(); bgUnlock();
        mxTickMain(10);
        return;
    }
    if (sug && sug[0] && !j->name[0])
        snprintf(j->name, sizeof(j->name), "%s", sug);
    char dest[MAX_PATH]; snprintf(dest, sizeof(dest), "%s", j->dest);
    int kind = j->kind;
    bgUnlock();
    int ok = 0;
    if (kind == BGDL_SEG) {
        /* 本任务下的是剩余区间,追加到已有.part */
        FILE *in = fopen(lp, "rb");
        FILE *out = fopen(dest, "ab");
        if (in && out) {
            char buf[65536]; size_t r; ok = 1;
            while ((r = fread(buf, 1, sizeof(buf), in)) > 0)
                if (fwrite(buf, 1, r, out) != r) { ok = 0; break; }
        }
        if (in) fclose(in);
        if (out) fclose(out);
    } else {
        char tmp[MAX_PATH];
        snprintf(tmp, sizeof(tmp), "%s.bgtmp", dest);
        unlink(tmp);
        ok = rename(lp, tmp) == 0 || copyFileBytes(lp, tmp) > 0;
        if (ok) { unlink(dest); ok = rename(tmp, dest) == 0; }
        if (!ok) unlink(tmp);
    }
    bgLock();
    j = bgFindLocked(key);
    if (j) {
        j->statusCode = code;
        if (ok) {
            j->state = 1;
            long long sz = dbFileSize(j->dest);
            if (sz > 0) j->got = (j->kind == BGDL_SEG) ? sz : sz;
            if (j->kind != BGDL_SEG && sz > 0) j->total = sz;
        } else { j->state = 2; }
        bgJobsSaveLocked();
    }
    bgUnlock();
    crumbLog("后台下载下完 key=%s code=%d ok=%d", key, code, ok);
}
static void bgDidComplete(id_t self, SEL_T cmd, id_t sess, id_t task,
                          id_t err) {
    (void)self; (void)cmd; (void)sess;
    const char *key = utf8(m0(task, "taskDescription"));
    if (!key[0]) return;
    bgLock(); bgJobsLoadLocked();
    BgJob *j = bgFindLocked(key);
    if (!j) { bgUnlock(); return; }
    if (err) {
        if (j->state != 1) j->state = 2;
        /* resumeData兜底:系统给就存盘,下次发起downloadTaskWithResumeData */
        id_t ui = respondsTo(err, "userInfo") ? m0(err, "userInfo") : NULL;
        id_t rd = ui ? m1(ui, "objectForKey:",
                          ns("NSURLSessionDownloadTaskResumeData")) : NULL;
        if (rd && lengthOf(rd) > 0) {
            char rp[MAX_PATH]; bgResumePath(key, rp, sizeof(rp));
            saveBytes(rp, (const char *)m0(rd, "bytes"),
                      (size_t)lengthOf(rd));
        }
        bgJobsSaveLocked();
    }
    bgUnlock();
    mxTickMain(10);   /* 主线程收尾:导入/合并/失败明示 */
}
static void bgDidFinishEvents(id_t self, SEL_T cmd, id_t sess) {
    (void)self; (void)cmd; (void)sess;
    if (g_bgSysDone) {
        void (^done)(void) = (void (^)(void))g_bgSysDone;
        g_bgSysDone = NULL;
        done();
        _Block_release(done);
    }
    mxTickMain(10);
}
static void bgHandleEvents(id_t self, SEL_T cmd, id_t app, id_t ident,
                           void (^done)(void)) {
    (void)self; (void)cmd; (void)app;
    crumbLog("handleEventsForBackgroundURLSession %s", utf8(ident));
    if (g_bgSysDone) _Block_release(g_bgSysDone);
    g_bgSysDone = done ? _Block_copy(done) : NULL;
    extern void bgDlEnsure(void);
    bgDlEnsure();   /* 重建同identifier session,系统派发积压回调 */
}
static void bgProcessMain(void);
static void bgReconcile(void);
static void bgLifeNote(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    const char *nm = utf8(m0(note, "name"));
    extern void bgDlEnsure(void);
    bgDlEnsure();
    bgReconcile();   /* 启动/回前台对账:活任务继续,消失任务续传重发起 */
    if (strstr(nm, "DidBecomeActive")) mxTickMain(10);
}
static void bgInstallHandleEvents(void) {
    id_t cls = K("CEAppDelegate");
    if (!cls) return;
    if (respondsTo(cls, "application:handleEventsForBackgroundURLSession:completionHandler:"))
        return;
    class_addMethod((void *)cls,
        S("application:handleEventsForBackgroundURLSession:completionHandler:"),
        (void *)bgHandleEvents, "v40@0:8@16@24@?32");
}
/* delegate 类+五方法一次加齐(2026-12-29实锤修:旧ctor先建类只加
   bgLifeNote并置g_bgDelegate,ensure因if(!g_bgDelegate)跳过四下载
   回调,后台下完无人搬文件/报进度)。ctor与ensure都走本函数:
   类已注册也无条件补加(class_addMethod已有方法返回NO无副作用),
   建实例后逐个respondsTo校验四下载回调+bgLifeNote齐全才算数。 */
static int bgDlDelegateEnsure(int logIt) {
    id_t cls = K("CEBgDlDelegate");
    int fresh = 0;
    if (!cls) {
        void *nc = objc_allocateClassPair(C("NSObject"),
                                          "CEBgDlDelegate", 0);
        if (!nc) return 0;
        cls = (id_t)nc; fresh = 1;
    }
    class_addMethod((void *)cls,
        S("URLSession:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:"),
        (void *)bgDidWrite, "v56@0:8@16@24q32q40q48");
    class_addMethod((void *)cls,
        S("URLSession:downloadTask:didFinishDownloadingToURL:"),
        (void *)bgDidFinish, "v40@0:8@16@24@32");
    class_addMethod((void *)cls,
        S("URLSession:task:didCompleteWithError:"),
        (void *)bgDidComplete, "v40@0:8@16@24@32");
    class_addMethod((void *)cls,
        S("URLSessionDidFinishEventsForBackgroundURLSession:"),
        (void *)bgDidFinishEvents, "v32@0:8@16");
    class_addMethod((void *)cls, S("bgLifeNote:"),
                    (void *)bgLifeNote, "v32@0:8@16");
    if (fresh) objc_registerClassPair((void *)cls);
    if (!g_bgDelegate) {
        g_bgDelegate = m0(m0(cls, "alloc"), "init");
        if (g_bgDelegate) v0(g_bgDelegate, "retain");
    }
    if (!g_bgDelegate) return 0;
    int ok = respondsTo(g_bgDelegate,
               "URLSession:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:") &&
             respondsTo(g_bgDelegate,
               "URLSession:downloadTask:didFinishDownloadingToURL:") &&
             respondsTo(g_bgDelegate,
               "URLSession:task:didCompleteWithError:") &&
             respondsTo(g_bgDelegate,
               "URLSessionDidFinishEventsForBackgroundURLSession:") &&
             respondsTo(g_bgDelegate, "bgLifeNote:");
    if (logIt) crumbLog("后台下载delegate四回调+bgLifeNote %s", ok ? "齐全" : "缺失!");
    return ok;
}
void bgDlEnsure(void) {
    bgInstallHandleEvents();
    if (!bgDlDelegateEnsure(1)) return;   /* 回调不齐不建session假装后台 */
    if (g_bgSession) return;
    id_t cfgCls = K("NSURLSessionConfiguration");
    id_t cfg = (cfgCls && respondsTo(cfgCls,
                    "backgroundSessionConfigurationWithIdentifier:"))
        ? m1(cfgCls, "backgroundSessionConfigurationWithIdentifier:",
             ns(BGDL_ID)) : NULL;
    if (!cfg) return;
    if (respondsTo(cfg, "setSessionSendsLaunchEvents:"))
        vBool(cfg, "setSessionSendsLaunchEvents:", 1);
    if (respondsTo(cfg, "setDiscretionary:"))
        vBool(cfg, "setDiscretionary:", 0);   /* 立即下,切后台继续 */
    if (respondsTo(cfg, "setTimeoutIntervalForResource:"))
        mD(cfg, "setTimeoutIntervalForResource:", 7.0 * 24 * 3600);
    if (respondsTo(cfg, "setHTTPMaximumConnectionsPerHost:"))
        v1Long(cfg, "setHTTPMaximumConnectionsPerHost:", 8);
    id_t sessCls = K("NSURLSession");
    id_t sess = (sessCls && respondsTo(sessCls,
                     "sessionWithConfiguration:delegate:delegateQueue:"))
        ? m3(sessCls, "sessionWithConfiguration:delegate:delegateQueue:",
             cfg, g_bgDelegate, NULL) : NULL;
    if (sess) { g_bgSession = sess; v0(sess, "retain"); }
    crumbLog("后台下载session %s", g_bgSession ? "已建" : "建失败");
}
__attribute__((constructor)) static void bgDlCtor(void) {
    /* 只注册观察者,不做文件IO/不碰未备全局;启动后补handleEvents。
       delegate类在此一次加齐五方法(bgDlDelegateEnsure),不留
       只加bgLifeNote的半成品类给ensure跳过四下载回调。 */
    if (!bgDlDelegateEnsure(0)) return;   /* ctor不落盘日志,ensure时校验留痕 */
    id_t nc2 = m0(K("NSNotificationCenter"), "defaultCenter");
    if (!nc2 || !g_bgDelegate) return;
    const char *names[2] = { "UIApplicationDidFinishLaunchingNotification",
                             "UIApplicationDidBecomeActiveNotification" };
    for (int i = 0; i < 2; i++)
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc2, S("addObserver:selector:name:object:"), g_bgDelegate,
            S("bgLifeNote:"), ns(names[i]), NULL);
}
static int bgStartTask(BgJob *j) {
    bgDlEnsure();
    if (!g_bgSession) return 0;
    id_t task = NULL;
    char rp[MAX_PATH]; bgResumePath(j->key, rp, sizeof(rp));
    if (j->kind != BGDL_SEG && fileOk(rp) &&
        respondsTo(g_bgSession, "downloadTaskWithResumeData:")) {
        id_t rd = m1(K("NSData"), "dataWithContentsOfFile:", ns(rp));
        if (rd && lengthOf(rd) > 0)
            task = m1(g_bgSession, "downloadTaskWithResumeData:", rd);
        if (task) crumbLog("后台下载resumeData续传 key=%s", j->key);
    }
    if (!task) {
        id_t u = m1(K("NSURL"), "URLWithString:", ns(j->url));
        if (!u) return 0;
        id_t req = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))
            objc_msgSend)(K("NSMutableURLRequest"),
            S("requestWithURL:cachePolicy:timeoutInterval:"),
            u, 0UL, 600.0);
        if (!req) return 0;
        m2(req, "setValue:forHTTPHeaderField:",
           ns(j->kind == BGDL_DP
                  ? "IDIconStudio/2.5 (iOS; icon-pack daily)"
                  : "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) "
                    "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 "
                    "Mobile/15E148 Safari/604.1"),
           ns("User-Agent"));
        if (j->referer[0] && j->kind != BGDL_DP)
            m2(req, "setValue:forHTTPHeaderField:", ns(j->referer),
               ns("Referer"));
        if (j->kind == BGDL_SEG) {
            long long have = dbFileSize(j->dest);
            if (have < 0) have = 0;
            if (have > j->segEnd - j->segStart + 1) {
                unlink(j->dest); have = 0;
            }
            j->got = have;
            j->total = -have;   /* 负数标记发起前已有量,进度合成用 */
            char range[80];
            snprintf(range, sizeof(range), "bytes=%lld-%lld",
                     j->segStart + have, j->segEnd);
            m2(req, "setValue:forHTTPHeaderField:", ns(range), ns("Range"));
        }
        if (!respondsTo(g_bgSession, "downloadTaskWithRequest:"))
            return 0;
        task = m1(g_bgSession, "downloadTaskWithRequest:", req);
    }
    if (!task) return 0;
    v1(task, "setTaskDescription:", ns(j->key));
    j->state = 0;
    bgLock();
    { BgJob *st = bgFindLocked(j->key);
      if (st) { st->state = 0; st->got = j->got; st->total = j->total; } }
    bgJobsSaveLocked(); bgUnlock();
    v0(task, "resume");
    return 1;
}
static int bgAddJob(BgJob *job) {
    bgLock(); bgJobsLoadLocked();
    BgJob *old = bgFindLocked(job->key);
    if (old && old->state == 0) { bgUnlock(); return 2; } /* 已在下不重复 */
    if (old) { *old = *job; }
    else {
        if (g_bgJobN >= BGDL_MAX) { bgUnlock(); return 0; }
        g_bgJobs[g_bgJobN++] = *job;
        old = &g_bgJobs[g_bgJobN - 1];
    }
    BgJob snap = *old;
    bgJobsSaveLocked();
    bgUnlock();
    return bgStartTask(&snap) ? 1 : 0;
}
static void bgReconcile(void) {
    bgDlEnsure();
    if (!g_bgSession) return;
    bgLock(); bgJobsLoadLocked(); bgUnlock();
    if (!respondsTo(g_bgSession, "getAllTasksWithCompletionHandler:"))
        return;
    void (^done)(id_t) = ^(id_t tasks) {
        char alive[BGDL_MAX][64]; int na = 0;
        for (unsigned long i = 0; tasks && i < countOf(tasks) &&
             na < BGDL_MAX; i++) {
            const char *k = utf8(m0(atIndex(tasks, i),
                                    "taskDescription"));
            if (k[0]) snprintf(alive[na++], 64, "%s", k);
        }
        BgJob restart[BGDL_MAX]; int nr = 0;
        bgLock();
        for (int i = 0; i < g_bgJobN; i++) {
            BgJob *j = &g_bgJobs[i];
            if (j->state != 0) continue;
            int found = 0;
            for (int a = 0; a < na; a++)
                if (!strcmp(alive[a], j->key)) found = 1;
            if (!found && nr < BGDL_MAX) restart[nr++] = *j;
        }
        bgUnlock();
        for (int i = 0; i < nr; i++) {
            crumbLog("后台下载对账重发起 key=%s", restart[i].key);
            bgStartTask(&restart[i]);
        }
        mxTickMain(10);
    };
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
        g_bgSession, S("getAllTasksWithCompletionHandler:"),
        _Block_copy(done));
}

/* 流式下载到文件+实时进度:downloadTask 轮询 countOfBytesReceived,
   进度同步下载管理(g_dpDlGot/Total)与推荐详情,0.25秒节流刷新 */
static int dpDownloadFile(const char *urlStr, const char *path, int *statusOut) {
    if (statusOut) *statusOut = 0;
    id_t sess = m0(K("NSURLSession"), "sharedSession");
    id_t u = m1(K("NSURL"), "URLWithString:", ns(urlStr));
    id_t req = u ? ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"), S("requestWithURL:cachePolicy:timeoutInterval:"),
        u, 0UL, 600.0) : NULL;
    if (req) m2(req, "setValue:forHTTPHeaderField:",
                ns("IDIconStudio/2.5 (iOS; icon-pack daily)"), ns("User-Agent"));
    if (!sess || !req || !respondsTo(sess, "downloadTaskWithRequest:completionHandler:"))
        return 0;
    __block int done = 0, ok = 0, code = 0;
    char *pathCopy = dbDup(path);
    void (^fin)(id_t, id_t, id_t) = ^(id_t loc, id_t resp, id_t err) {
        code = resp && respondsTo(resp, "statusCode") ? (int)mLL(resp, "statusCode") : 0;
        const char *lp = loc ? utf8(m0(loc, "path")) : NULL;
        if (!err && lp && code == 200)
            ok = rename(lp, pathCopy) == 0 || copyFileBytes(lp, pathCopy) > 0;
        done = 1;
    };
    void *handler = _Block_copy(fin);
    id_t task = ((id_t (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        sess, S("downloadTaskWithRequest:completionHandler:"), req, handler);
    _Block_release(handler);
    if (!task) { free(pathCopy); return 0; }
    v0(task, "resume");
    long long lastTick = 0;
    while (!done) {
        if (respondsTo(task, "countOfBytesReceived"))
            g_dpDlGot = mLL(task, "countOfBytesReceived");
        if (respondsTo(task, "countOfBytesExpectedToReceive")) {
            long long exp = mLL(task, "countOfBytesExpectedToReceive");
            if (exp > 0) g_dpDlTotal = exp;
        }
        long long now = (long long)time(NULL) * 1000;
        if (now - lastTick >= 250) { lastTick = now; mxTickMain(4); mxTickMain(7); }
        usleep(120000);
    }
    if (statusOut) *statusOut = code;
    free(pathCopy);
    return ok;
}
static char g_dpBgRaw[MAX_PATH];   /* 后台下完待解析的raw路径 */
static int g_dpForceDl;            /* 重新下载确认后强制重下,不走已下载直导入 */
static void *dpImportWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    const DpPack *pack = &kDpPacks[g_dpImpIdx];
    if (g_dpBgRaw[0]) {   /* 真后台已下完:只解析重打包,回前台收尾 */
        char raw[MAX_PATH];
        snprintf(raw, sizeof(raw), "%s", g_dpBgRaw);
        g_dpBgRaw[0] = 0;
        g_dpImpErr[0] = 0; g_dpImpPng = -1; g_dpImpChunks = 0; g_dpImpKept = 0;
        snprintf(g_dpDlPhase, sizeof(g_dpDlPhase), "下载完成 · 正在解析导入");
        mxTickMain(4);
        if (dbFileSize(raw) > (160LL << 20)) {
            snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                     "下载文件超过 160MB 导入上限，不能导入。");
        } else {
            g_dpImpPng = dpRepack(raw, pack, g_dpImpPaths, &g_dpImpChunks,
                                  &g_dpImpKept, g_dpImpErr,
                                  sizeof(g_dpImpErr));
        }
        unlink(raw);
        mxTickMain(2);
        if (pool) v0(pool, "drain");
        return NULL;
    }
    g_dpImpErr[0] = 0; g_dpImpPng = -1; g_dpImpChunks = 0; g_dpImpKept = 0;
    g_dpDlGot = 0; g_dpDlTotal = 0;
    snprintf(g_dpDlPhase, sizeof(g_dpDlPhase), "%s",
             pack->kind == 1 ? "每日推荐 · APK 图标包" : "每日推荐图标包");
    mxTickMain(4);
    char url[500];
    if (pack->kind == 1) {
        /* F-Droid 官方 API 取最新版本码,再拼官方仓 APK 直链 */
        char api[300];
        snprintf(api, sizeof(api), "https://f-droid.org/api/v1/packages/%s", pack->apkPkg);
        int ast = 0; id_t ad = mxHttpGet(api, &ast, 30.0);
        long vcode = 0;
        if (ad && ast == 200) {
            const char *b = (const char *)m0(ad, "bytes");
            char tmp[2048]; size_t n = lengthOf(ad) < 2047 ? lengthOf(ad) : 2047;
            memcpy(tmp, b, n); tmp[n] = 0;
            const char *k = strstr(tmp, "suggestedVersionCode");
            if (k) { k = strchr(k, ':'); if (k) vcode = atol(k + 1); }
        }
        if (ad) v0(ad, "release");
        if (vcode <= 0)
            snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                     "F-Droid 版本查询失败（HTTP %d），检查网络后重试。", ast);
        else
            snprintf(url, sizeof(url), "https://f-droid.org/repo/%s_%ld.apk",
                     pack->apkPkg, vcode);
    } else {
        snprintf(url, sizeof(url),
                 "https://codeload.github.com/%s/zip/refs/heads/%s",
                 pack->repo, pack->branch);
    }
    int status = 0;
    if (!g_dpImpErr[0]) {
        char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
        char raw[MAX_PATH];
        snprintf(raw, sizeof(raw), "%s/%s-raw.%s", dir, pack->id,
                 pack->kind == 1 ? "apk" : "zip");
        /* 真后台下载:落盘job+background session,切后台继续下;
           下完bgProcessMain回前台拉起解析。session建不起来才
           回落旧前台流式下载(dpDownloadFile)不明示假后台。 */
        BgJob job; memset(&job, 0, sizeof(job));
        snprintf(job.key, sizeof(job.key), "dp-%s", pack->id);
        job.kind = BGDL_DP; job.packIdx = g_dpImpIdx; job.segIdx = -1;
        snprintf(job.url, sizeof(job.url), "%s", url);
        snprintf(job.dest, sizeof(job.dest), "%s", raw);
        snprintf(job.name, sizeof(job.name), "%s", pack->title);
        int bgRc = bgAddJob(&job);
        if (bgRc > 0) {
            snprintf(g_dpStatus, sizeof(g_dpStatus),
                     "正在后台下载「%s」，切后台也会继续下，下完自动校验导入。",
                     pack->title);
            mxTickMain(4); mxTickMain(7);
            if (pool) v0(pool, "drain");
            return NULL;   /* g_dpImportBusy保持,完成走bgProcessMain */
        }
        if (!dpDownloadFile(url, raw, &status)) {
            snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                     "下载失败（HTTP %d），检查网络后点「下载并导入」重试。", status);
            unlink(raw);
        } else if (dbFileSize(raw) > (160LL << 20)) {
            snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                     "下载文件超过 160MB 导入上限，不能导入。");
            unlink(raw);
        } else {
            snprintf(g_dpDlPhase, sizeof(g_dpDlPhase), "下载完成 · 正在解析导入");
            mxTickMain(4);
            g_dpImpPng = dpRepack(raw, pack, g_dpImpPaths, &g_dpImpChunks,
                                  &g_dpImpKept, g_dpImpErr, sizeof(g_dpImpErr));
            unlink(raw);
        }
    }
    crumbLog("每日推荐下载 id=%s status=%d png=%d chunks=%d err=%s",
             pack->id, status, g_dpImpPng, g_dpImpChunks, g_dpImpErr);
    mxTickMain(2);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpImportDoneMain(void) {
    g_dpImportBusy = 0;
    /* 进度同步收尾:完成/失败都进下载管理,不再无记录 */
    if (g_dpImpIdx >= 0 && g_dpImpIdx < DP_N) {
        char nm[220], dt[300];
        snprintf(nm, sizeof(nm), "%s", kDpPacks[g_dpImpIdx].title);
        if (g_dpImpErr[0] || g_dpImpPng <= 0) {
            snprintf(dt, sizeof(dt), "每日推荐 · %s",
                     g_dpImpErr[0] ? g_dpImpErr : "导入失败");
            dlRecAdd(nm, "", g_dpDlGot, 1, dt);
        } /* 成功记录等importIconsFromURLs rc==1后再记,不假报已导入 */
    }
    if (g_dpImpErr[0] || g_dpImpPng <= 0 || g_dpImpChunks <= 0) {
        snprintf(g_dpStatus, sizeof(g_dpStatus), "%s",
                 g_dpImpErr[0] ? g_dpImpErr : "导入没启动，点重试。");
        dpRender();
        return;
    }
    id_t arr = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < g_dpImpChunks; i++) {
        id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(g_dpImpPaths[i]));
        if (url) v1(arr, "addObject:", url);
    }
    int rc = arr && countOf(arr) ? importIconsFromURLs(arr) : 2;
    dpDlStateSave(g_dpImpIdx, g_dpImpPng, g_dpImpChunks, rc == 1);
    { char nm2[220], dt2[300];
      snprintf(nm2, sizeof(nm2), "%s", kDpPacks[g_dpImpIdx].title);
      if (rc == 1) {
          snprintf(dt2, sizeof(dt2), "每日推荐 · 已导入 %d 张", g_dpImpPng);
          dlRecAdd(nm2, "", g_dpDlGot, 4, dt2);
      } else {
          snprintf(dt2, sizeof(dt2), "每日推荐 · 导入未完成（%s）",
                   rc == 0 ? "有图标包正在导入" : "导入启动失败");
          dlRecAdd(nm2, "", g_dpDlGot, 1, dt2);
      } }
    if (rc == 1) {
        char today[16]; mxToday(today, sizeof(today), NULL);
        snprintf(g_dpLastImp, sizeof(g_dpLastImp), "%s|%s|%d",
                 kDpPacks[g_dpImpIdx].id, today, g_dpImpPng);
        storeEnsureOpen();
        if (storeReady())
            ids_kv_set(g_store, "daily_pack", "last_import",
                       g_dpLastImp, (unsigned long)strlen(g_dpLastImp));
        snprintf(g_dpStatus, sizeof(g_dpStatus),
                 "校验通过：%d 张 BundleID PNG 已统一 256×256%s，"
                 "分 %d 包交给导入管线，结果看图标包页「%s」。",
                 g_dpImpPng,
                 g_dpImpKept ? "（少数原图保留）" : "",
                 g_dpImpChunks, kDpPacks[g_dpImpIdx].id);
    } else if (rc == 0)
        snprintf(g_dpStatus, sizeof(g_dpStatus),
                 "校验通过：%d 张 BundleID PNG，但有图标包正在导入，"
                 "等它完成后再点一次「下载并导入」（不用重新下载）。",
                 g_dpImpPng);
    else
        snprintf(g_dpStatus, sizeof(g_dpStatus),
                 "导入启动失败，点「下载并导入」重试。");
    dpRender();
}
static void dpStartImport(int idx);
static void dpRedownloadTap(int idx) {
    if (idx < 0 || idx >= DP_N || kDpPacks[idx].kind == 2) return;
    if (g_dpImportBusy) {
        char t[160];
        if (g_dpDlTotal > 0)
            snprintf(t, sizeof(t), "正在后台下载 %lld%%，下完自动导入，不用重复点",
                     g_dpDlGot * 100 / g_dpDlTotal);
        else
            snprintf(t, sizeof(t), "正在后台下载中，下完自动导入，不用重复点");
        dbNote(t);
        return;
    }
    int png = 0; char date[32] = "";
    int st = dpPackState(idx, &png, date, sizeof(date), NULL);
    char msg[520];
    if (st > 0)
        snprintf(msg, sizeof(msg),
                 "「%s」已%s（%s · %d 张）。重新下载会从源站拉最新包，"
                 "新包校验通过后才覆盖已下载分包；下载/校验失败保留旧包。"
                 "已导入到图标库的图标不会被删。",
                 kDpPacks[idx].title, st == 2 ? "导入" : "下载",
                 date[0] ? date : "日期未知", png);
    else
        snprintf(msg, sizeof(msg),
                 "重新下载「%s」？新包校验通过后才覆盖，失败保留现状。",
                 kDpPacks[idx].title);
    dbDialogShow("重新下载", msg, "重新下载并覆盖", "取消", 0, ^(int r) {
        if (!r) return;
        g_dpForceDl = 1;
        dpStartImport(idx);
    });
}
static void dpStartImport(int idx) {
    if (idx < 0 || idx >= DP_N) return;
    if (kDpPacks[idx].kind == 2) {   /* 付费只跳转不内置 */
        openURLString(kDpPacks[idx].link);
        dbNote("已跳转购买/商店页，付费包不内置分发");
        return;
    }
    if (g_dpImportBusy) {
        dbNote("正在后台下载上一个图标包，下完自动校验导入，稍等再点");
        return;
    }
    /* 已下载(持久状态+分包真在):主按钮直接导入,不误触重下;
       重新下载走详情独立入口+确认覆盖(g_dpForceDl) */
    if (!g_dpForceDl) {
        int png = 0, chunks = 0;
        int st = dpPackState(idx, &png, NULL, 0, &chunks);
        char paths[4][MAX_PATH];
        if (st > 0 && chunks > 0 && dpChunkPaths(idx, chunks, paths)) {
            g_dpImpIdx = idx; g_dpImpPng = png > 0 ? png : kDpPacks[idx].count;
            g_dpImpChunks = chunks; g_dpImpErr[0] = 0; g_dpImpKept = 0;
            for (int i = 0; i < chunks; i++)
                snprintf(g_dpImpPaths[i], MAX_PATH, "%s", paths[i]);
            dpImportDoneMain();
            return;
        }
        if (g_dpImpIdx == idx && g_dpImpPng > 0 && g_dpImpChunks > 0 &&
            fileOk(g_dpImpPaths[0])) {
            dpImportDoneMain();
            return;
        }
    }
    g_dpForceDl = 0;
    g_dpSrcImpSel = -1;
    g_dpImpIdx = idx;
    g_dpImportBusy = 1;
    snprintf(g_dpStatus, sizeof(g_dpStatus),
             "正在后台下载「%s」（约 %d 张），下完自动校验 BundleID 并统一 256×256…",
             kDpPacks[idx].title, kDpPacks[idx].count);
    dpRender();
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpImportWorker, NULL) == 0)
        pthread_detach(th);
    else {
        g_dpImportBusy = 0;
        snprintf(g_dpStatus, sizeof(g_dpStatus),
                 "后台线程启动失败，点「下载并导入」重试。");
        dpRender();
    }
}
/* 每日推荐性能/闪屏(2026-12-26 02:45用户定:有点卡+动画不协调
   偶尔闪屏,优化不砍动画):旧版64张预览图每次重渲染主线程全尺寸
   解码、行/标题/图标各自动画错峰、预览下完整页重建。改:缩略图
   走 roundedThumb 缓存(解码缩图一次)、标题图标并入行卡整行同
   动画、下载完原地填图不重建、搜索输入防抖合并重渲染。 */
#define DP_IV_MAX 256
static id_t g_dpIv[DP_IV_MAX];
static short g_dpIvIdx[DP_IV_MAX], g_dpIvSample[DP_IV_MAX];
static double g_dpIvCell[DP_IV_MAX];
static int g_dpIvN;
static void dpIvClear(void) { /* dp.crash 预览格全局持有,重建/关闭逐个释放 */
    for (int i = 0; i < g_dpIvN; i++)
        if (g_dpIv[i]) { v0(g_dpIv[i], "release"); g_dpIv[i] = NULL; }
    g_dpIvN = 0;
}
static id_t dpThumb(const char *path, double cell) {
    char key[MAX_PATH + 40];
    snprintf(key, sizeof(key), "%s|%.0f|%.1f", path, cell, 12.0);
    id_t hit = m1(thumbCache(), "objectForKey:", ns(key));
    if (hit) return hit;
    if (!fileOk(path)) return NULL;
    id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(path));
    return img ? roundedThumb(path, img, cell, 12.0) : NULL;
}
static void dpFillPreviewsInPlace(void) {
    if (!g_dpPanel.panel || !g_dpIvN) { dpRender(); return; }
    for (int i = 0; i < g_dpIvN; i++) {
        id_t iv = g_dpIv[i];
        if (!iv || !m0(iv, "superview") || m0(iv, "image")) continue;
        char names[DP_SAMPLE_MAX][96];
        int n = dpSampleList(g_dpIvIdx[i], names, DP_SAMPLE_MAX);
        if (g_dpIvSample[i] >= n) continue;
        char path[MAX_PATH];
        dpPreviewPath(g_dpIvIdx[i], names[g_dpIvSample[i]], path, sizeof(path));
        id_t th = dpThumb(path, g_dpIvCell[i]);
        if (th) v1(iv, "setImage:", th);
    }
}
/* 预览网格:样本图标真实图,未下到显占位底,点按不拦截行/按钮 */
static double dpPreviewGrid(id_t parent, int idx, double x, double y, int cols,
                            double cell, double gap, int maxN) {
    char names[DP_SAMPLE_MAX][96];
    int n = dpSampleList(idx, names, DP_SAMPLE_MAX);
    if (n > maxN) n = maxN;
    for (int i = 0; i < n; i++) {
        double cx = x + (i % cols) * (cell + gap);
        double cy = y + (i / cols) * (cell + gap);
        id_t iv = initFrame(C("UIImageView"), RECT(cx, cy, cell, cell));
        v1(iv, "setBackgroundColor:", tinted(ceMuted(), 0.10)); /* dp.layout 占位中性,紫色限用 */
        v1Long(iv, "setContentMode:", 1);   /* aspectFit,不裁图标 */
        vBool(iv, "setUserInteractionEnabled:", 0);
        char path[MAX_PATH];
        dpPreviewPath(idx, names[i], path, sizeof(path));
        id_t th = dpThumb(path, cell);
        if (th) v1(iv, "setImage:", th);
        v1(parent, "addSubview:", iv);
        if (g_dpIvN < DP_IV_MAX) {
            v0(iv, "retain"); /* dp.crash */
            g_dpIv[g_dpIvN] = iv; g_dpIvIdx[g_dpIvN] = (short)idx;
            g_dpIvSample[g_dpIvN] = (short)i; g_dpIvCell[g_dpIvN] = cell;
            g_dpIvN++;
        }
    }
    int rows = n > 0 ? (n + cols - 1) / cols : 0;
    return rows > 0 ? rows * cell + (rows - 1) * gap : 0;
}
static id_t g_dpImpBtn;
static void dpImpBtnSet(id_t b) { /* dp.crash 按钮全局持有,换新释放旧 */
    if (b) v0(b, "retain");
    if (g_dpImpBtn) v0(g_dpImpBtn, "release");
    g_dpImpBtn = b;
}
static void dpProgressTick(void) {
    if (!g_dpImpBtn || !g_dpPanel.panel) return;
    char t[120];
    const char *verb = (g_dpSrcImpSel >= 0 && g_dpImpIdx < 0)
                       ? "下载中" : "后台下载中";
    if (g_dpDlTotal > 0)
        snprintf(t, sizeof(t), "%s %lld%% · %lld/%lld MB", verb,
                 g_dpDlGot * 100 / g_dpDlTotal,
                 g_dpDlGot >> 20, g_dpDlTotal >> 20);
    else
        snprintf(t, sizeof(t), "%s · %lld MB（总大小未知）", verb,
                 g_dpDlGot >> 20);
    btnRetitle(g_dpImpBtn, t);
}
static void dpRenderDetail(int idx) {
    const DpPack *pack = &kDpPacks[idx];
    double cw = g_dpPanel.contentW, y = 2;
    id_t back = dpBtn("‹ 图标包列表", RECT(4, y, 136, 44), 14, 0);
    v1(back, "setAccessibilityLabel:", ns("返回图标包列表"));
    newTap(back, "doMuse:", MX_TAG_DAILY_BACK);
    v1(g_dpPanel.content, "addSubview:", back);
    if (idx == dpTodayIdx()) {
        id_t tl2 = mxLabel(&g_dpPanel, cw - 116, y + 11, 112, 22,
                           "今日推荐包", 13, 0.38, ceAccent(), 1);
        v1Long(tl2, "setTextAlignment:", 2);
    }
    y += 54;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 30, pack->title, 20, 0.42, ceInk(), 1);
    y += 34;
    char line[360];
    snprintf(line, sizeof(line), "%s · 约 %d 张 · %s",
             pack->author, pack->count, pack->repo);
    mxLabel(&g_dpPanel, 4, y, cw - 8, 20, line, 13, 0.10, ceMuted(), 1);
    y += 26;
    double descH = dbMeasureH(pack->desc, cw - 8, 14.0);
    if (descH > 90) descH = 90;
    mxLabel(&g_dpPanel, 4, y, cw - 8, descH, pack->desc, 14, 0.06, ceInk(), 0);
    y += descH + 12;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 20, "图标预览", 14, 0.34, ceInk(), 1);
    y += 26;
    double cell = (cw - 8 - 5 * 8) / 6.0;
    y += dpPreviewGrid(g_dpPanel.content, idx, 4, y, 6, cell, 8, DP_SAMPLE_MAX) + 14;
    /* 上次导入记录(SQLite KV 纯文本) */
    {
        char idbuf[64] = "", datebuf[32] = "";
        int cnt = 0;
        const char *bar1 = strchr(g_dpLastImp, '|');
        const char *bar2 = bar1 ? strchr(bar1 + 1, '|') : NULL;
        if (bar1 && bar2 && bar1 - g_dpLastImp < 63 &&
            bar2 - bar1 - 1 < 31) {
            memcpy(idbuf, g_dpLastImp, (size_t)(bar1 - g_dpLastImp));
            memcpy(datebuf, bar1 + 1, (size_t)(bar2 - bar1 - 1));
            cnt = atoi(bar2 + 1);
        }
        if (cnt > 0 && !strcmp(idbuf, pack->id)) {
            char t[200];
            snprintf(t, sizeof(t), "上次导入：%s · %d 张", datebuf, cnt);
            mxLabel(&g_dpPanel, 4, y, cw - 8, 20, t, 12.5, 0.10, ceMuted(), 1);
            y += 26;
        }
    }
    if (g_dpStatus[0]) {
        double sh = dbMeasureH(g_dpStatus, cw - 8, 13.0);
        if (sh > 120) sh = 120;
        mxLabel(&g_dpPanel, 4, y, cw - 8, sh, g_dpStatus, 13, 0.10,
                g_dpImportBusy ? ceInk() : ceMuted(), 0);
        y += sh + 12;
    }
    int dpSt = pack->kind == 2 ? 0 : dpPackState(idx, NULL, NULL, 0, NULL);
    int dpDownloading = g_dpImportBusy && g_dpImpIdx == idx;
    if (dpSt > 0 && !dpDownloading) {
        char t[160];
        snprintf(t, sizeof(t), dpSt == 2
                 ? "已导入 · 已下载分包还在，可直接导入或重新下载最新包"
                 : "已下载 · 可直接导入，不用重新下载");
        mxLabel(&g_dpPanel, 4, y, cw - 8, 20, t, 12.5, 0.30,
                ceAccent(), 1);
        y += 26;
    }
    char impTitle[120];
    if (dpDownloading && g_dpDlTotal > 0)
        snprintf(impTitle, sizeof(impTitle), "后台下载中 %lld%% · %lld/%lld MB",
                 g_dpDlGot * 100 / g_dpDlTotal,
                 g_dpDlGot >> 20, g_dpDlTotal >> 20);
    else if (dpDownloading)
        snprintf(impTitle, sizeof(impTitle), "后台下载中 · %lld MB（总大小未知）",
                 g_dpDlGot >> 20);
    else
        snprintf(impTitle, sizeof(impTitle), "%s",
                 pack->kind == 2 ? "去购买/打开商店（不内置）" :
                 dpSt > 0 ? "已下载 · 直接导入" :
                 pack->kind == 1 ? "下载 APK 并导入（映射 Bundle ID）" :
                 "下载并导入（256 PNG）");
    id_t imp = dpBtn(impTitle, RECT(4, y, cw - 8, 44), 15, 1);
    dpImpBtnSet(imp);
    newTap(imp, "doMuse:", MX_TAG_DAILY_IMPORT);
    v1(g_dpPanel.content, "addSubview:", imp);
    y += 58;
    if (dpSt > 0 && !dpDownloading) {
        /* 重新下载独立次级入口,与直接导入分开防误触,点后确认覆盖口径 */
        id_t redl = dpBtn("重新下载最新包…", RECT(4, y, cw - 8, 44), 14, 0);
        v1(redl, "setAccessibilityLabel:",
           ns("重新下载最新包，需要确认后覆盖已下载分包"));
        newTap(redl, "doMuse:", MX_TAG_DAILY_REDL);
        v1(g_dpPanel.content, "addSubview:", redl);
        y += 58;
    }
    double bw = (cw - 16) / 2.0;
    id_t gh = dpBtn(pack->kind == 1 ? "在 F-Droid 打开" :
                    pack->kind == 2 ? "打开链接" : "在 GitHub 打开",
                    RECT(4, y, bw, 44), 14, 0);
    newTap(gh, "doMuse:", MX_TAG_DAILY_GITHUB);
    v1(g_dpPanel.content, "addSubview:", gh);
    id_t back2 = dpBtn("‹ 图标包列表", RECT(12 + bw, y, bw, 44), 14, 0);
    v1(back2, "setAccessibilityLabel:", ns("返回图标包列表"));
    newTap(back2, "doMuse:", MX_TAG_DAILY_BACK);
    v1(g_dpPanel.content, "addSubview:", back2);
    y += 56;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 52,
            pack->kind == 1 ?
            "APK 解析 appfilter+resources.arsc，按安卓包名映射 Bundle ID，"
            "只导入映射到的国内常用应用，统一 256×256。进度同步下载管理。" :
            pack->kind == 2 ?
            "付费/商店包只跳转不内置分发，购买下载后走文件导入。" :
            "下载后只保留 BundleID 命名的 PNG，去掉 -large/@3x 后缀，"
            "统一 256×256 再导入；张数超上限自动分包。校验不过会明示原因。",
            11.5, 0.06, ceMuted(), 3);
    y += 60;
    mxFinish(&g_dpPanel, y);
}
/* 搜索匹配:标题/作者/仓库/id/描述,ASCII不分大小写,中文子串 */
static int dpMatch(const DpPack *pack) {
    if (!g_dpQuery[0]) return 1;
    const char *fields[5] = {pack->title, pack->author, pack->repo,
                             pack->id, pack->desc};
    for (int f = 0; f < 5; f++) {
        const char *h = fields[f];
        if (!h) continue;
        if (strstr(h, g_dpQuery)) return 1;
        for (const char *p = h; *p; p++) {
            const char *a = p, *b = g_dpQuery;
            while (*a && *b) {
                char ca = *a, cb = *b;
                if (ca >= 'A' && ca <= 'Z') ca += 32;
                if (cb >= 'A' && cb <= 'Z') cb += 32;
                if (ca != cb) break;
                a++; b++;
            }
            if (!*b) return 1;
        }
    }
    return 0;
}
static void onDpSearchRender(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_dpPanel.panel) dpRender();
}
static void onDpSearchEdit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    const char *t = sender ? utf8(m0(sender, "text")) : "";
    snprintf(g_dpQuery, sizeof(g_dpQuery), "%s", t ? t : "");
    g_dpAnimDir = 2;   /* 过滤后行错峰入场,不整页横移打断打字 */
    /* 防抖:连打合并一次重渲染,不每键重建8行玻璃卡卡顿闪屏 */
    if (g_actionTarget && K("NSObject")) {
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doDpSearchRender:"), NULL);
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doDpSearchRender:"), NULL, 0.12);
    } else dpRender();
}
/* ---------- 图标包搜索多来源(2026-12-29用户定:本地19包之外扩源) ----------
   来源注册表54个,2026-12-29逐个curl验证可达(证据:GitHub36仓
   codeload HEAD 200+trees API分类IconBundles/appfilter/drawable
   张数;F-Droid13包API suggestedVersionCode+APK HEAD 200;
   vivo/三星/IzzyOnDroid主题源GET 200;F-Droid搜索API与GitHub
   搜索API GET 200)。与本地DP_N=19去重(repo/apkPkg),不改本地
   轮换/已下载状态/真后台下载/下载分类:远程下载走dpDownloadFile
   流式+dpRepack/dpRepackAppfilterZip+importIconsFromURLs现有
   管线,记录detail带「每日推荐·图标包搜索」进下载管理图标包类。
   kind:0 GitHub iOS IconBundles 1 F-Droid APK 2 只跳转(商店/
   矢量源,明示) 3 GitHub appfilter源码zip 4 GitHub PNG包尝试
   校验导入 5 F-Droid搜索API(动态) 6 GitHub搜索API(动态)。
   搜索:注册表即时匹配,命中源并发4校验(6s超时,失败跳过下载
   并明示),动态两源按词拉取合并去重;结果缓存本会话。圆角全
   复用mxRow/dpBtn现值,不新增圆角。 */
#define DP_SRC_N 54
#define DP_SRC_SAMPLE_MAX 4
typedef struct {
    const char *id, *title, *author, *repo, *branch, *desc, *kw;
    const char *samples;   /* |分隔的仓库内样本路径(F-Droid为图标URL) */
    int count, kind;
    const char *apkPkg, *link;
} DpSrc;
static const DpSrc kDpSrc[DP_SRC_N] = {
 /* F-Droid APK(13):API+APK HEAD实测200 */
 { "fd-appstract","Appstract 抽象","Appstract","f-droid.org","","F-Droid 抽象手绘图标包，590 张。","抽象 abstract 手绘","https://ftp.fau.de/fdroid/repo/dev.appstract.iconpack/en-US/icon_WxvZqJsrxYyAF6bR-eDUPd1ITQ_1S3NsnBEnIJij_3g=.png",590,1,"dev.appstract.iconpack","" },
 { "fd-dollphone","Dollphone 可爱","Dollphone","f-droid.org","","F-Droid 可爱风图标包。","可爱 cute 粉","https://ftp.fau.de/fdroid/repo/me.x2gd4.dollphone/en-US/icon_QVIUZtAfzMLqWRDI8zy7I8FJTQBsp-k0s-OBHnkIb_M=.png",0,1,"me.x2gd4.dollphone","" },
 { "fd-mbestyle","MBE Style 描边","MBE","f-droid.org","","F-Droid MBE 描边风图标包。","描边 mbe 线条","https://ftp.fau.de/fdroid/repo/icons/me.iacn.mbestyle.27.png",0,1,"me.iacn.mbestyle","" },
 { "fd-snow","Snow 单色","Baitmooth","f-droid.org","","F-Droid 单色图标包。","单色 黑白 snow 雪","https://ftp.fau.de/fdroid/repo/org.baitmooth.snow/en-US/icon_iuWwCFSE1qyaUQa9CacrxzcbO_O-Rn8hAu95XJNRjnQ=.png",0,1,"org.baitmooth.snow","" },
 { "fd-acrylicons","Mondstern 亚克力","Mondstern","f-droid.org","","F-Droid 亚克力艺术风图标包。","亚克力 acrylic 艺术","https://ftp.fau.de/fdroid/repo/de.moooon.acrylicons/en-US/icon_tQbq0hw4x9qY5IPNCbKJxwNEcnlolT7LVeylJMr02gc=.png",0,1,"de.moooon.acrylicons","" },
 { "fd-arcticons","Arcticons 线条","Arcticons Team","f-droid.org","","F-Droid 单色线条图标包，深色桌面适配，覆盖量大。","线条 单色 arcticons 深色","https://ftp.fau.de/fdroid/repo/com.donnnno.arcticons/en-US/icon_JihEdjaYKIdDjLJ8bn2d_NecBrI7KmFuhrhCdF1gEgw=.png",0,1,"com.donnnno.arcticons","" },
 { "fd-arcticons-you","Arcticons Material You","Arcticons Team","f-droid.org","","F-Droid 线条图标包 Material You 配色版。","线条 material you 莫奈","https://ftp.fau.de/fdroid/repo/com.donnnno.arcticons.you/en-US/icon_v70iuNoce0ngwUroSPfpb9aVA8os66YWFK9JbnKF1qM=.png",0,1,"com.donnnno.arcticons.you","" },
 { "fd-arcticons-black","Arcticons Black 黑线","Arcticons Team","f-droid.org","","F-Droid 黑色线条图标包，浅色桌面适配。","线条 黑色 black 浅色","https://ftp.fau.de/fdroid/repo/com.donnnno.arcticons.light/en-US/icon_Bz8J_TnTPwBYoEt7Eu6zAO9x1FtOp1Dj_3D3UAdZfUI=.png",0,1,"com.donnnno.arcticons.light","" },
 { "fd-arcticons-dn","Arcticons Day & Night","Arcticons Team","f-droid.org","","F-Droid 线条图标包深浅双版。","线条 深浅 day night","https://ftp.fau.de/fdroid/repo/com.donnnno.arcticons.daynight/en-US/icon_JnrpLN0uWozsTKGKxrGL_nJbTdbdG6_jMCKA6JRk7eI=.png",0,1,"com.donnnno.arcticons.daynight","" },
 { "fd-cuscon","Cuscon 多彩","Cuscon","f-droid.org","","F-Droid 多彩动态感图标包。","多彩 cuscon","https://ftp.fau.de/fdroid/repo/com.froxot.cuscon.foss/en-US/icon_z_3TFjp61mPLG2xmrNnQzX54aQDtcQrM5crwFuOp4dc=.png",0,1,"com.froxot.cuscon.foss","" },
 { "fd-paper","Paper 纸感","Paper","f-droid.org","","F-Droid 纸感图标主题。","纸 paper","https://ftp.fau.de/fdroid/repo/icons/com.kn.paper_foss_theme.34.png",0,1,"com.kn.paper_foss_theme","" },
 { "fd-ameixa","Ameixa 极简","xphnx","f-droid.org","","F-Droid 极简 Material 风图标包。","极简 material ameixa","https://ftp.fau.de/fdroid/repo/org.xphnx.ameixa/en-US/icon_CQLCGleZNBzDPRNp1ADs121TecVHFmUbe-Au-4qXF08=.png",0,1,"org.xphnx.ameixa","" },
 { "fd-ameixa-mono","Ameixa Monochrome 灰","xphnx","f-droid.org","","F-Droid Ameixa 灰色单色版。","灰 单色 monochrome","",0,1,"org.xphnx.ameixamonochrome","" },
 /* GitHub appfilter源码zip(17):trees实测appfilter+drawable张数 */
 { "gh-oblatum","Oblatum","Oblatum","Oblatum/Oblatum_IconPack","master","GitHub appfilter 图标包，1331 张 drawable。","oblatum 安卓","app/src/main/res/drawable-nodpi/a_1more_assistant.png",1331,3,"","" },
 { "gh-mcf","MCF Material","l3lackcurtains","l3lackcurtains/MCF-icon-pack-android-app","master","GitHub Material 风 appfilter 图标包，3440 张。","material mcf 西瓜","app/src/main/res/drawable-nodpi/a_9gag.png",3440,3,"","" },
 { "gh-raphael","Raphael 手绘","srvraj311","srvraj311/Raphael-Icon-Pack","master","GitHub 手绘 appfilter 图标包，528 张。","手绘 raphael","app/src/main/res/drawable-nodpi/a8_ball_pool.png",528,3,"","" },
 { "gh-stone-plus","Stone Plus","a-Little-Design","a-Little-Design/stone-plus-iconpack","main","GitHub Blueprint appfilter 图标包。","stone 石头 blueprint","app/src/main/res/drawable-nodpi/adaptive_one.png",56,3,"","" },
 { "gh-color-stone","COLOR STONE","Creative-COLOR-Design","Creative-COLOR-Design/COLOR-STONE-Iconpack","main","GitHub Blueprint appfilter 图标包彩色版。","stone 彩色 blueprint","app/src/main/res/drawable-nodpi/adaptive_one.png",56,3,"","" },
 { "gh-tata","IconPack AndroidX","TataAdiN","TataAdiN/IconPack-AndroidX","master","GitHub appfilter 图标包，115 张。","androidx","app/src/main/res/drawable-hdpi/adsense.png",115,3,"","" },
 { "gh-retro","Retro 复古","AWragg2020","AWragg2020/Retro-Icon-Pack","master","GitHub 复古 appfilter 图标包，430 张。","复古 retro","MainActivity/bin/res/crunch/drawable-hdpi/adobe_acrobat.png",430,3,"","" },
 { "gh-abstractum","Abstractum 几何","OmEgA-ChAoS","OmEgA-ChAoS/Abstractum","main","GitHub 极简几何 appfilter 图标包，1464 张 PNG。","几何 极简 abstractum","app/src/main/res/drawable/abstractum_about.png",1464,3,"","" },
 { "gh-pixsoft","Pixsoft 柔和","nzyz","nzyz/pixsoft","main","GitHub 柔和 appfilter 图标包，融合 iOS 与 Pixel 风。","柔和 pixel ios","android/app/src/main/res/drawable-nodpi/amazon.png",127,3,"","" },
 { "gh-shapeicons","ShapeIcons 形状","drake-lol","drake-lol/ShapeIcons","main","GitHub 可换底形 appfilter 图标包。","形状 shape","app/src/main/res/drawable-nodpi/icon_browser.png",25,3,"","" },
 { "gh-neobold","Neo Bold 粉彩","sindriax","sindriax/neobold","main","GitHub 粉彩 appfilter 图标包，819 张。","粉彩 pastel neobold","app/src/main/res/drawable-nodpi/ic_accuweather.png",819,3,"","" },
 { "gh-iosiconpack","iOS 六代风","SysAdminDoc","SysAdminDoc/iOSIconPack","master","GitHub 六代 iOS 风格 appfilter 图标包，367 张。","ios 苹果 六代","app/src/main/res/drawable-xxxhdpi/ios14_appstore.png",367,3,"","" },
 { "gh-blackshield","Blackshield 黑钢","Blackshield","Blackshield-Company/blackshield-icon-pack","main","GitHub 黑钢风 appfilter 图标包，4824 张 WebP。","黑色 黑钢 dark webp","app/src/red/res/drawable-xxxhdpi/ic_1money.webp",4824,3,"","" },
 { "gh-1dynasty","IconPack Template 模板包","the1dynasty","the1dynasty/IconPack-Template","master","GitHub 经典 appfilter 模板包，123 张。","模板 template","IconPack-Template/res/drawable-xxhdpi/ic_allapps.png",123,3,"","" },
 { "gh-win95","Win95 复古","sindriax","sindriax/win95-mode","main","GitHub Windows 95 风 appfilter 图标包，345 张。","win95 windows 复古 95","app/src/main/res/drawable-nodpi/ic_1password.png",345,3,"","" },
 { "gh-candybar","CandyBar 示例包","zixpo","zixpo/candybar","main","GitHub CandyBar 面板示例 appfilter 图标包，168 张。","candybar 示例","app/src/main/res/drawable-nodpi-v5/icon_1.png",168,3,"","" },
 { "gh-adaptikons","Adaptikons 莫奈","TolLescnq7","TolLescnq7/Adaptikons","master","GitHub Material You appfilter 图标包。","莫奈 material you","app/src/main/res/drawable-nodpi/clock_bg.png",97,3,"","" },
 /* GitHub iOS IconBundles(1) */
 { "gh-okapi","Okapi LineX/LineBit iOS","JustAnOkapi","JustAnOkapi/Okapi-Icons-Bulk","master","GitHub SnowBoard 主题，LineX/LineBit 移植，388 张 IconBundles。","ios snowboard linex linebit 线条","Okapi Icons/Calendar - Dynamic Light Blue.theme/IconBundles/com.apple.mobilecal-large.png",388,0,"","" },
 /* GitHub PNG包尝试校验(8):无appfilter/BundleID命名不全,下载后校验明示 */
 { "gh-suru","Suru","J1PH","J1PH/Suru_icon-pack-android","master","GitHub Suru PNG 图标包，199 张，命名非 BundleID 时校验会明示。","suru","res/drawable-hdpi-v4/abc_btn_check_to_on_mtrl_000.png",199,4,"","" },
 { "gh-flag","国旗图标包","Andras-Simon","Andras-Simon/AndroidFlagIconPack","master","GitHub 241 国旗 PNG 包，1205 张多密度。","国旗 flag 国家","res/drawable-hdpi/ic_flag_flat_AD.png",1205,4,"","" },
 { "gh-responsive","Responsive Drawable","kabirpofficial","kabirpofficial/Android-Responsive-Icon-Pack","main","GitHub drawable PNG 包，311 张。","responsive drawable","Responsive-Icon-Pack/drawable-hdpi/activity.png",311,4,"","" },
 { "gh-translucent","Translucent 半透明 iOS","subordination","subordination/Translucent","master","GitHub WinterBoard 半透明主题，164 张 PNG。","半透明 translucent ios winterboard","",164,4,"","" },
 { "gh-fluent","Fluent 微软风","danielecamnasio","danielecamnasio/fluent-icon","main","GitHub Fluent 风 PNG 图标包，77 张。","fluent 微软 microsoft","",77,4,"","" },
 { "gh-pureicon","Pure 轻雨补全","lzcapp","lzcapp/PureIcon_Completion_Project","main","GitHub Pure 轻雨图标包补全计划，31 张 PNG。","pure 轻雨","",31,4,"","" },
 { "gh-tv-minimal","TV 极简","hqn-scl","hqn-scl/android-tv-minimalist-icon-pack","main","GitHub Android TV 极简 PNG 图标包，164 张。","tv 电视 极简","",164,4,"","" },
 { "gh-meeye","Meeye","yeyebbc","yeyebbc/meeye_iconpack_play_store_code","master","GitHub CandyBar 图标包源码，drawable 较少。","meeye candybar","app/src/main/res/drawable-hdpi-v26/ic_foreground.png",13,3,"","" },
 /* 矢量源只跳转(7):SVG为主,本应用不直接导入,明示跳转 */
 { "gh-papirus","Papirus","PapirusDevelopmentTeam","PapirusDevelopmentTeam/papirus_icons","master","GitHub Papirus 图标包，源站以 SVG 为主，只跳转不直接导入。","papirus svg 矢量","app/src/main/res/drawable/home_image.png",0,2,"","https://github.com/PapirusDevelopmentTeam/papirus_icons" },
 { "gh-macaron","Macaron 马卡龙","goescat","goescat/Macaron-icons","master","GitHub 马卡龙扁平柔和图标，源站 SVG 为主，只跳转。","马卡龙 macaron 扁平 柔和 svg","",0,2,"","https://github.com/goescat/Macaron-icons" },
 { "gh-catppuccin","Catppuccin 粉彩","Mouadhbendjedidi","Mouadhbendjedidi/catppuccin-iconpack","main","GitHub Catppuccin 粉彩图标，源站 SVG 为主，只跳转。","catppuccin 粉彩 svg","",0,2,"","https://github.com/Mouadhbendjedidi/catppuccin-iconpack" },
 { "gh-lawnicons","Lawnicons","LawnchairLauncher","LawnchairLauncher/lawnicons","develop","GitHub Lawnchair 单色图标，源站 SVG 为主，只跳转。","lawnicons 单色 svg lawnchair","",0,2,"","https://github.com/LawnchairLauncher/lawnicons" },
 { "gh-gameicons","Game 游戏图标","Nieobie","Nieobie/game-icon-pack","main","GitHub 800+ 圆角游戏图标，源站 SVG 为主，只跳转。","游戏 game svg","",0,2,"","https://github.com/Nieobie/game-icon-pack" },
 { "gh-iconbrew","Icon Brew","elrumo","elrumo/icon-brew","master","GitHub 开源图标集，源站 SVG 为主，只跳转。","brew svg 开源","",0,2,"","https://github.com/elrumo/icon-brew" },
 { "gh-hometint","HomeTint 莫奈","ShiomiMio","ShiomiMio/HomeTint","main","GitHub Monet/彩色图标库，源站为图标库格式，只跳转。","莫奈 monet hometint","app/src/main/res/drawable-nodpi/author_avatar.webp",0,2,"","https://github.com/ShiomiMio/HomeTint" },
 /* 自适应图标源只跳转(3) */
 { "gh-obsession","Obsession 暗黑","maxew6","maxew6/obsession-theme-pack","master","GitHub 暗黑自适应图标包，源站为自适应 XML，只跳转。","暗黑 dark 自适应","",0,2,"","https://github.com/maxew6/obsession-theme-pack" },
 { "gh-android1","Android 1.0 复古","IsabelleBradley","IsabelleBradley1000000000000000000000/android-1-0-retro-icon-pack","main","GitHub Android 1.0 复古斜面图标，源站自适应 XML，只跳转。","复古 android 1.0","",0,2,"","https://github.com/IsabelleBradley1000000000000000000000/android-1-0-retro-icon-pack" },
 { "gh-rukamori","ArchiveTune 社区包","rukamori","rukamori/IconPack","main","GitHub ArchiveTune 社区图标合集，源站 SVG/PNG 混合，只跳转。","archivetune 社区","",0,2,"","https://github.com/rukamori/IconPack" },
 /* 主题商店/第三方仓只跳转(3):GET实测200 */
 { "store-vivo","vivo 主题商店","vivo","theme.vivo.com.cn","","国内主题商店海量图标，封闭格式只跳转，下载后可走文件导入。","vivo 主题 商店 国内","",0,2,"","https://theme.vivo.com.cn" },
 { "store-samsung","三星 Galaxy Store","Samsung","galaxystore.samsung.com","","三星主题/图标商店，封闭格式只跳转。","三星 samsung galaxy 商店","",0,2,"","https://galaxystore.samsung.com" },
 { "store-izzy","IzzyOnDroid 第三方仓","IzzyOnDroid","apt.izzysoft.de","","F-Droid 兼容第三方仓，含图标包，只跳转浏览。","izzyondroid fdroid 第三方仓","",0,2,"","https://apt.izzysoft.de/fdroid/" },
 /* 动态搜索源(2):按词实时拉取合并 */
 { "dyn-fdroid","F-Droid 搜索","F-Droid","search.f-droid.org","","按关键词实时查 F-Droid 图标包，结果可直接下载 APK 导入。","fdroid 搜索 动态","",0,5,"","" },
 { "dyn-github","GitHub 搜索","GitHub","api.github.com","","按关键词实时查 GitHub 图标包仓库，结果下载后校验导入，限流时明示跳过。","github 搜索 动态","",0,6,"","" },
};
static int g_dpSrcSel = -1;          /* >=0注册表 <1000;>=1000动态下标+1000 */
static signed char g_dpSrcState[DP_SRC_N]; /* 0未校验1校验中2可达3失败跳过 */
static int g_dpSrcBusy;
static char g_dpSrcStatus[300] = "";
#define DP_DYN_MAX 24
typedef struct {
    char title[140], author[80], repo[160], branch[40], desc[300];
    char apkPkg[120], icon[500]; int kind; /* 1 F-Droid 4 GitHub尝试 */
} DpDyn;
static DpDyn g_dpDyn[DP_DYN_MAX];
static int g_dpDynN, g_dpDynBusy, g_dpDynFail;
static char g_dpDynQuery[128] = "";
static void dpSrcRenderDetail(void);
static double dpSrcRenderRows(double y, int localShown, int *shownOut);
static int dpTextMatch(const char *q, const char *h) {
    if (!q || !q[0]) return 1;
    if (!h) return 0;
    if (strstr(h, q)) return 1;
    for (const char *p = h; *p; p++) {
        const char *a = p, *b = q;
        while (*a && *b) {
            char ca = *a, cb = *b;
            if (ca >= 'A' && ca <= 'Z') ca += 32;
            if (cb >= 'A' && cb <= 'Z') cb += 32;
            if (ca != cb) break;
            a++; b++;
        }
        if (!*b) return 1;
    }
    return 0;
}
static int dpSrcMatch(const DpSrc *s) {
    if (!g_dpQuery[0]) return 0;
    const char *f[7] = {s->title, s->author, s->repo, s->id, s->desc,
                        s->kw, s->apkPkg};
    for (int i = 0; i < 7; i++) if (dpTextMatch(g_dpQuery, f[i])) return 1;
    return 0;
}
static int dpSrcDupLocal(const DpSrc *s) {
    for (int i = 0; i < DP_N; i++) {
        if (s->repo[0] && !strcmp(s->repo, kDpPacks[i].repo)) return 1;
        if (s->apkPkg[0] && kDpPacks[i].apkPkg &&
            !strcmp(s->apkPkg, kDpPacks[i].apkPkg)) return 1;
    }
    return 0;
}
static const char *dpSrcKindName(int kind) {
    return kind == 0 ? "GitHub iOS主题仓" : kind == 1 ? "F-Droid APK" :
           kind == 3 ? "GitHub appfilter" : kind == 4 ? "GitHub PNG包" :
           kind == 5 ? "F-Droid搜索" : kind == 6 ? "GitHub搜索" : "主题源跳转";
}
/* 命中源并发校验:4工人6s超时,失败标3跳过下载明示;结果会话缓存 */
static int g_dpSrcQueue[DP_SRC_N], g_dpSrcQn, g_dpSrcQnext, g_dpSrcDoneBatch;
static volatile int g_dpSrcLock;
static void dpSrcLock(void){while(__sync_lock_test_and_set(&g_dpSrcLock,1))usleep(200);}
static void dpSrcUnlock(void){__sync_lock_release(&g_dpSrcLock);}
static int dpSrcVerifyOne(const DpSrc *s) {
    char url[900], enc[700];
    if (s->kind == 1)
        snprintf(url, sizeof(url), "https://f-droid.org/api/v1/packages/%s",
                 s->apkPkg);
    else if (s->kind == 2 && s->link[0])
        snprintf(url, sizeof(url), "%s", s->link);
    else if (s->samples[0] && strncmp(s->samples, "http", 4)) {
        char first[400]; snprintf(first, sizeof(first), "%s", s->samples);
        char *bar = strchr(first, '|'); if (bar) *bar = 0;
        dpEncodePath(first, enc, sizeof(enc));
        snprintf(url, sizeof(url), "https://cdn.jsdelivr.net/gh/%s@%s/%s",
                 s->repo, s->branch, enc);
    } else
        snprintf(url, sizeof(url),
                 "https://raw.githubusercontent.com/%s/%s/README.md",
                 s->repo, s->branch);
    int st = 0; id_t d = mxHttpGet(url, &st, 6.0);
    int ok = (d && st >= 200 && st < 400 && lengthOf(d) > 0);
    if (d) v0(d, "release");
    return ok;
}
static void *dpSrcVerifyWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        dpSrcLock();
        if (g_dpSrcQnext >= g_dpSrcQn) { dpSrcUnlock(); break; }
        int idx = g_dpSrcQueue[g_dpSrcQnext++];
        dpSrcUnlock();
        int ok = dpSrcVerifyOne(&kDpSrc[idx]);
        dpSrcLock();
        g_dpSrcState[idx] = ok ? 2 : 3;
        if (++g_dpSrcDoneBatch >= 4) { g_dpSrcDoneBatch = 0; mxTickMain(13); }
        dpSrcUnlock();
    }
    if (pool) v0(pool, "drain");
    return NULL;
}
static void *dpSrcVerifyCoord(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    unsigned long th[4]; int started = 0;
    for (int w = 0; w < 4; w++)
        if (pthread_create(&th[w], NULL, dpSrcVerifyWorker, NULL) == 0) started++;
    if (!started) dpSrcVerifyWorker(NULL);
    else for (int w = 0; w < started; w++) pthread_join(th[w], NULL);
    g_dpSrcBusy = 0;
    mxTickMain(13);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpSrcEnsureVerify(void) {
    if (g_dpSrcBusy || !g_dpQuery[0]) return;
    dpSrcLock(); g_dpSrcQn = 0; g_dpSrcQnext = 0; g_dpSrcDoneBatch = 0;
    for (int i = 0; i < DP_SRC_N; i++) {
        if (kDpSrc[i].kind >= 5) continue;
        if (g_dpSrcState[i] != 0) continue;
        if (!dpSrcMatch(&kDpSrc[i]) || dpSrcDupLocal(&kDpSrc[i])) continue;
        g_dpSrcState[i] = 1;
        g_dpSrcQueue[g_dpSrcQn++] = i;
    }
    dpSrcUnlock();
    if (!g_dpSrcQn) return;
    g_dpSrcBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpSrcVerifyCoord, NULL) == 0)
        pthread_detach(th);
    else g_dpSrcBusy = 0;
}
/* 动态源JSON字段抽取(只读扫描,转义简化,坏数据跳过不崩) */
static int dpJsonStr(const char *from, const char *key, char *out, size_t cap) {
    char pat[64]; snprintf(pat, sizeof(pat), "\"%s\"", key);
    const char *k = strstr(from, pat);
    if (!k) return 0;
    k = strchr(k + strlen(pat), ':');
    if (!k) return 0;
    k++;
    while (*k == ' ' || *k == '\t') k++;
    if (*k != '"') return 0;
    k++;
    size_t o = 0;
    while (*k && *k != '"' && o + 1 < cap) {
        if (*k == '\\' && k[1]) {
            k++;
            if (*k == 'u') { /* \uXXXX 简化为?不编造字符 */
                if (o + 1 < cap) out[o++] = '?';
                k += 5; continue;
            }
            out[o++] = (*k == 'n' || *k == 't') ? ' ' : *k;
            k++;
        } else out[o++] = *k++;
    }
    out[o] = 0;
    return o > 0;
}
static void dpDynAdd(DpDyn *hit) {
    if (g_dpDynN >= DP_DYN_MAX) return;
    for (int i = 0; i < DP_N; i++) {
        if (hit->repo[0] && !strcmp(hit->repo, kDpPacks[i].repo)) return;
        if (hit->apkPkg[0] && kDpPacks[i].apkPkg &&
            !strcmp(hit->apkPkg, kDpPacks[i].apkPkg)) return;
    }
    for (int i = 0; i < DP_SRC_N; i++) {
        if (hit->repo[0] && !strcmp(hit->repo, kDpSrc[i].repo)) return;
        if (hit->apkPkg[0] && kDpSrc[i].apkPkg[0] &&
            !strcmp(hit->apkPkg, kDpSrc[i].apkPkg)) return;
    }
    for (int i = 0; i < g_dpDynN; i++) {
        if (hit->repo[0] && !strcmp(hit->repo, g_dpDyn[i].repo)) return;
        if (hit->apkPkg[0] && !strcmp(hit->apkPkg, g_dpDyn[i].apkPkg)) return;
    }
    g_dpDyn[g_dpDynN++] = *hit;
}
static void dpEncodeQuery(const char *in, char *out, size_t cap) {
    size_t o = 0;
    for (size_t i = 0; in[i] && o + 4 < cap; i++) {
        unsigned char c = (unsigned char)in[i];
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.')
            out[o++] = (char)c;
        else o += (size_t)snprintf(out + o, cap - o, "%%%02X", c);
    }
    out[o] = 0;
}
static void *dpDynWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    char q[128], enc[400], url[900];
    snprintf(q, sizeof(q), "%s", g_dpDynQuery);
    dpEncodeQuery(q, enc, sizeof(enc));
    g_dpDynFail = 0;
    /* F-Droid搜索API */
    snprintf(url, sizeof(url),
             "https://search.f-droid.org/api/search_apps?q=%s%%20icon%%20pack", enc);
    int st = 0; id_t d = mxHttpGet(url, &st, 8.0);
    if (d && st == 200) {
        const char *b = (const char *)m0(d, "bytes");
        size_t n = lengthOf(d);
        char *txt = (char *)malloc(n + 1);
        if (txt && b) {
            memcpy(txt, b, n); txt[n] = 0;
            const char *p = txt;
            while ((p = strstr(p, "\"name\"")) && g_dpDynN < DP_DYN_MAX) {
                DpDyn hit; memset(&hit, 0, sizeof(hit)); hit.kind = 1;
                char u[500] = "";
                dpJsonStr(p, "name", hit.title, sizeof(hit.title));
                dpJsonStr(p, "summary", hit.desc, sizeof(hit.desc));
                dpJsonStr(p, "icon", hit.icon, sizeof(hit.icon));
                dpJsonStr(p, "url", u, sizeof(u));
                const char *pk = strstr(u, "/packages/");
                if (pk) snprintf(hit.apkPkg, sizeof(hit.apkPkg), "%s", pk + 10);
                char *sl = strchr(hit.apkPkg, '/'); if (sl) *sl = 0;
                snprintf(hit.author, sizeof(hit.author), "F-Droid搜索");
                if (hit.title[0] && hit.apkPkg[0] &&
                    (strstr(hit.title, "Icon") || strstr(hit.desc, "icon") ||
                     strstr(hit.desc, "Icon")))
                    dpDynAdd(&hit);
                p += 6;
            }
            free(txt);
        }
    } else g_dpDynFail |= 1;
    if (d) v0(d, "release");
    /* GitHub搜索API(未登录搜索限流,失败明示跳过) */
    snprintf(url, sizeof(url),
             "https://api.github.com/search/repositories?q=%s+icon+pack&per_page=15&sort=stars",
             enc);
    d = mxHttpGet(url, &st, 8.0);
    if (d && st == 200) {
        const char *b = (const char *)m0(d, "bytes");
        size_t n = lengthOf(d);
        char *txt = (char *)malloc(n + 1);
        if (txt && b) {
            memcpy(txt, b, n); txt[n] = 0;
            const char *p = txt;
            while ((p = strstr(p, "\"full_name\"")) && g_dpDynN < DP_DYN_MAX) {
                DpDyn hit; memset(&hit, 0, sizeof(hit)); hit.kind = 4;
                dpJsonStr(p, "full_name", hit.repo, sizeof(hit.repo));
                dpJsonStr(p, "description", hit.desc, sizeof(hit.desc));
                dpJsonStr(p, "default_branch", hit.branch, sizeof(hit.branch));
                const char *sl = strchr(hit.repo, '/');
                snprintf(hit.title, sizeof(hit.title), "%s",
                         sl ? sl + 1 : hit.repo);
                snprintf(hit.author, sizeof(hit.author), "%.*s",
                         sl ? (int)(sl - hit.repo) : 0, hit.repo);
                if (!hit.branch[0])
                    snprintf(hit.branch, sizeof(hit.branch), "main");
                if (hit.repo[0]) dpDynAdd(&hit);
                p += 11;
            }
            free(txt);
        }
    } else g_dpDynFail |= 2;
    if (d) v0(d, "release");
    g_dpDynBusy = 0;
    crumbLog("图标包动态搜索 q=%s hits=%d fail=%d", q, g_dpDynN, g_dpDynFail);
    mxTickMain(13);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpDynEnsure(void) {
    if (!g_dpQuery[0] || g_dpDynBusy) return;
    if (!strcmp(g_dpDynQuery, g_dpQuery)) return;
    snprintf(g_dpDynQuery, sizeof(g_dpDynQuery), "%s", g_dpQuery);
    g_dpDynN = 0; g_dpDynFail = 0; g_dpDynBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpDynWorker, NULL) == 0) pthread_detach(th);
    else g_dpDynBusy = 0;
}
/* 远程预览:样本走jsDelivr文件CDN/raw回落,F-Droid走图标URL */
static void dpSrcPreviewPath(const char *id, int i, char *out, size_t cap) {
    char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/preview", dir); mkdir(out, 0755);
    snprintf(out, cap, "%s/preview/src-%s-%d.png", dir, id, i);
}
static int g_dpSrcPrevBusy, g_dpSrcPrevSel = -2;
static void *dpSrcPreviewWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    int sel = g_dpSrcPrevSel;
    char id[80] = "", repo[160] = "", branch[40] = "", samples[1200] = "";
    if (sel >= 1000 && sel - 1000 < g_dpDynN) {
        DpDyn *h = &g_dpDyn[sel - 1000];
        snprintf(id, sizeof(id), "dyn-%s", h->apkPkg[0] ? h->apkPkg : h->repo);
        for (char *p = id; *p; p++) if (*p == '/') *p = '-';
        snprintf(samples, sizeof(samples), "%s", h->icon);
    } else if (sel >= 0 && sel < DP_SRC_N) {
        snprintf(id, sizeof(id), "%s", kDpSrc[sel].id);
        snprintf(repo, sizeof(repo), "%s", kDpSrc[sel].repo);
        snprintf(branch, sizeof(branch), "%s", kDpSrc[sel].branch);
        snprintf(samples, sizeof(samples), "%s", kDpSrc[sel].samples);
    }
    char *save = NULL; int i = 0;
    for (char *tok = strtok_r(samples, "|", &save); tok && i < DP_SRC_SAMPLE_MAX;
         tok = strtok_r(NULL, "|", &save), i++) {
        char path[MAX_PATH]; dpSrcPreviewPath(id, i, path, sizeof(path));
        if (fileOk(path)) continue;
        char enc[700], url[1200];
        int st = 0; id_t d = NULL;
        if (!strncmp(tok, "http", 4)) {
            d = mxHttpGet(tok, &st, 6.0);
        } else {
            dpEncodePath(tok, enc, sizeof(enc));
            snprintf(url, sizeof(url), "https://cdn.jsdelivr.net/gh/%s@%s/%s",
                     repo, branch, enc);
            d = mxHttpGet(url, &st, 6.0);
            if (!d || st != 200) {
                if (d) { v0(d, "release"); d = NULL; }
                snprintf(url, sizeof(url),
                         "https://raw.githubusercontent.com/%s/%s/%s",
                         repo, branch, enc);
                d = mxHttpGet(url, &st, 6.0);
            }
        }
        const unsigned char *b = d ? (const unsigned char *)m0(d, "bytes") : NULL;
        if (d && st == 200 && b && lengthOf(d) > 8)
            saveBytes(path, (const char *)b, (size_t)lengthOf(d));
        if (d) v0(d, "release");
    }
    g_dpSrcPrevBusy = 0;
    mxTickMain(13);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpSrcEnsurePreview(int sel) {
    if (g_dpSrcPrevBusy) return;
    g_dpSrcPrevSel = sel; g_dpSrcPrevBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpSrcPreviewWorker, NULL) == 0)
        pthread_detach(th);
    else g_dpSrcPrevBusy = 0;
}
/* 远程下载导入:复用现有管线,Busy守卫与本地导入互斥不冲突 */
static char g_dpSrcImpTitle[180] = "", g_dpSrcImpErr[420] = "";
static char g_dpSrcImpPaths[4][MAX_PATH];
static int g_dpSrcImpPng = -1, g_dpSrcImpChunks, g_dpSrcImpKept;
static int dpRepackAppfilterZip(const char *rawPath, const DpPack *pack,
                                char outPaths[][MAX_PATH], int *chunksOut,
                                int *keptOut, char *err, size_t errCap);
static void *dpSrcImportWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    int sel = g_dpSrcImpSel;
    char id[80] = "", title[180] = "", repo[160] = "", branch[40] = "";
    char apkPkg[120] = ""; int kind = 4;
    if (sel >= 1000 && sel - 1000 < g_dpDynN) {
        DpDyn *h = &g_dpDyn[sel - 1000];
        snprintf(id, sizeof(id), "dyn-%s", h->apkPkg[0] ? h->apkPkg : h->repo);
        for (char *p = id; *p; p++) if (*p == '/') *p = '-';
        snprintf(title, sizeof(title), "%s", h->title);
        snprintf(repo, sizeof(repo), "%s", h->repo);
        snprintf(branch, sizeof(branch), "%s", h->branch);
        snprintf(apkPkg, sizeof(apkPkg), "%s", h->apkPkg);
        kind = h->kind;
    } else if (sel >= 0 && sel < DP_SRC_N) {
        snprintf(id, sizeof(id), "%s", kDpSrc[sel].id);
        snprintf(title, sizeof(title), "%s", kDpSrc[sel].title);
        snprintf(repo, sizeof(repo), "%s", kDpSrc[sel].repo);
        snprintf(branch, sizeof(branch), "%s", kDpSrc[sel].branch);
        snprintf(apkPkg, sizeof(apkPkg), "%s", kDpSrc[sel].apkPkg);
        kind = kDpSrc[sel].kind;
    }
    snprintf(g_dpSrcImpTitle, sizeof(g_dpSrcImpTitle), "%s", title);
    g_dpSrcImpErr[0] = 0; g_dpSrcImpPng = -1; g_dpSrcImpChunks = 0;
    g_dpSrcImpKept = 0; g_dpDlGot = 0; g_dpDlTotal = 0;
    snprintf(g_dpDlPhase, sizeof(g_dpDlPhase), "每日推荐 · 图标包搜索下载");
    mxTickMain(4);
    char url[600] = "";
    if (kind == 1) {
        char api[300];
        snprintf(api, sizeof(api), "https://f-droid.org/api/v1/packages/%s", apkPkg);
        int ast = 0; id_t ad = mxHttpGet(api, &ast, 30.0);
        long vcode = 0;
        if (ad && ast == 200) {
            const char *b = (const char *)m0(ad, "bytes");
            char tmp[2048]; size_t n = lengthOf(ad) < 2047 ? lengthOf(ad) : 2047;
            if (b) { memcpy(tmp, b, n); tmp[n] = 0;
                const char *k = strstr(tmp, "suggestedVersionCode");
                if (k) { k = strchr(k, ':'); if (k) vcode = atol(k + 1); } }
        }
        if (ad) v0(ad, "release");
        if (vcode <= 0)
            snprintf(g_dpSrcImpErr, sizeof(g_dpSrcImpErr),
                     "F-Droid 版本查询失败（HTTP %d），检查网络后重试。", ast);
        else
            snprintf(url, sizeof(url), "https://f-droid.org/repo/%s_%ld.apk",
                     apkPkg, vcode);
    } else {
        snprintf(url, sizeof(url),
                 "https://codeload.github.com/%s/zip/refs/heads/%s",
                 repo, branch);
    }
    if (!g_dpSrcImpErr[0]) {
        char dir[MAX_PATH]; dpTmpDir(dir, sizeof(dir));
        char raw[MAX_PATH];
        snprintf(raw, sizeof(raw), "%s/%s-raw.%s", dir, id,
                 kind == 1 ? "apk" : "zip");
        int status = 0;
        if (!dpDownloadFile(url, raw, &status)) {
            snprintf(g_dpSrcImpErr, sizeof(g_dpSrcImpErr),
                     "下载失败（HTTP %d），检查网络后重试，或点开原站跳转。", status);
            unlink(raw);
        } else if (dbFileSize(raw) > (160LL << 20)) {
            snprintf(g_dpSrcImpErr, sizeof(g_dpSrcImpErr),
                     "下载文件超过 160MB 导入上限，不能导入。");
            unlink(raw);
        } else {
            DpPack pack; memset(&pack, 0, sizeof(pack));
            pack.id = id; pack.title = title; pack.repo = repo;
            pack.branch = branch; pack.apkPkg = apkPkg;
            pack.filter = (kind == 0) ? "IconBundles/" : "";
            pack.kind = (kind == 1) ? 1 : 0;
            snprintf(g_dpDlPhase, sizeof(g_dpDlPhase), "下载完成 · 正在解析导入");
            mxTickMain(4);
            if (kind == 3)
                g_dpSrcImpPng = dpRepackAppfilterZip(raw, &pack, g_dpSrcImpPaths,
                    &g_dpSrcImpChunks, &g_dpSrcImpKept,
                    g_dpSrcImpErr, sizeof(g_dpSrcImpErr));
            else
                g_dpSrcImpPng = dpRepack(raw, &pack, g_dpSrcImpPaths,
                    &g_dpSrcImpChunks, &g_dpSrcImpKept,
                    g_dpSrcImpErr, sizeof(g_dpSrcImpErr));
            unlink(raw);
        }
    }
    crumbLog("图标包搜索下载 id=%s png=%d err=%s", id, g_dpSrcImpPng, g_dpSrcImpErr);
    mxTickMain(12);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpSrcImportDoneMain(void) {
    g_dpImportBusy = 0;
    char dt[340];
    if (g_dpSrcImpErr[0] || g_dpSrcImpPng <= 0 || g_dpSrcImpChunks <= 0) {
        snprintf(dt, sizeof(dt), "每日推荐 · 图标包搜索 · %s",
                 g_dpSrcImpErr[0] ? g_dpSrcImpErr : "导入失败");
        dlRecAdd(g_dpSrcImpTitle, "", g_dpDlGot, 1, dt);
        snprintf(g_dpStatus, sizeof(g_dpStatus), "%s",
                 g_dpSrcImpErr[0] ? g_dpSrcImpErr : "导入没启动，点重试。");
        dpRender();
        return;
    }
    id_t arr = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < g_dpSrcImpChunks; i++) {
        id_t u = m1(K("NSURL"), "fileURLWithPath:", ns(g_dpSrcImpPaths[i]));
        if (u) v1(arr, "addObject:", u);
    }
    int rc = arr && countOf(arr) ? importIconsFromURLs(arr) : 2;
    if (rc == 1) {
        snprintf(dt, sizeof(dt), "每日推荐 · 图标包搜索 · 已导入 %d 张",
                 g_dpSrcImpPng);
        dlRecAdd(g_dpSrcImpTitle, "", g_dpDlGot, 4, dt);
        snprintf(g_dpStatus, sizeof(g_dpStatus),
                 "校验通过：%d 张 PNG 已统一 256×256%s，分 %d 包交给导入管线，"
                 "结果看图标包页。", g_dpSrcImpPng,
                 g_dpSrcImpKept ? "（少数原图保留）" : "", g_dpSrcImpChunks);
    } else {
        snprintf(dt, sizeof(dt), "每日推荐 · 图标包搜索 · 导入未完成（%s）",
                 rc == 0 ? "有图标包正在导入" : "导入启动失败");
        dlRecAdd(g_dpSrcImpTitle, "", g_dpDlGot, 1, dt);
        snprintf(g_dpStatus, sizeof(g_dpStatus), "%s",
                 rc == 0 ? "校验通过，但有图标包正在导入，等它完成后再点一次。"
                         : "导入启动失败，点重试。");
    }
    dpRender();
}
static void dpSrcStartImport(int sel) {
    if (g_dpImportBusy) {
        dbNote("正在后台下载上一个图标包，下完自动校验导入，稍等再点");
        return;
    }
    int kind = -1;
    if (sel >= 1000 && sel - 1000 < g_dpDynN) kind = g_dpDyn[sel - 1000].kind;
    else if (sel >= 0 && sel < DP_SRC_N) {
        kind = kDpSrc[sel].kind;
        if (g_dpSrcState[sel] == 3) {
            dbNote("这个来源刚校验失败已跳过下载，点「打开原站」跳转");
            return;
        }
    }
    if (kind == 2 || kind >= 5 || kind < 0) return;
    g_dpSrcImpSel = sel;
    g_dpImpIdx = -1;   /* 远程包不冒充本地真后台行 */
    g_dpImportBusy = 1;
    snprintf(g_dpStatus, sizeof(g_dpStatus),
             "正在下载并校验导入，下完自动统一 256×256…");
    dpRender();
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpSrcImportWorker, NULL) == 0)
        pthread_detach(th);
    else {
        g_dpImportBusy = 0;
        snprintf(g_dpStatus, sizeof(g_dpStatus), "后台线程启动失败，点重试。");
        dpRender();
    }
}
static void dpSrcOpenOrigin(int sel) {
    char url[700] = "";
    if (sel >= 1000 && sel - 1000 < g_dpDynN) {
        DpDyn *h = &g_dpDyn[sel - 1000];
        if (h->kind == 1)
            snprintf(url, sizeof(url), "https://f-droid.org/packages/%s/", h->apkPkg);
        else
            snprintf(url, sizeof(url), "https://github.com/%s", h->repo);
    } else if (sel >= 0 && sel < DP_SRC_N) {
        const DpSrc *s = &kDpSrc[sel];
        if (s->link[0]) snprintf(url, sizeof(url), "%s", s->link);
        else if (s->kind == 1)
            snprintf(url, sizeof(url), "https://f-droid.org/packages/%s/", s->apkPkg);
        else
            snprintf(url, sizeof(url), "https://github.com/%s", s->repo);
    }
    if (url[0]) openURLString(url);
}
/* 远程详情:预览网格+能力明示+下载/跳转,圆角复用dpBtn/mxRow现值 */
static void dpSrcRenderDetail(void) {
    int sel = g_dpSrcSel;
    char title[180] = "", line[420] = "", desc[420] = "", id[80] = "";
    int kind = 2, count = 0, state = 2;
    if (sel >= 1000 && sel - 1000 < g_dpDynN) {
        DpDyn *h = &g_dpDyn[sel - 1000];
        snprintf(title, sizeof(title), "%s", h->title);
        snprintf(line, sizeof(line), "%s · %s · %s", h->author,
                 dpSrcKindName(h->kind == 1 ? 1 : 4),
                 h->kind == 1 ? h->apkPkg : h->repo);
        snprintf(desc, sizeof(desc), "%s", h->desc[0] ? h->desc : "动态搜索结果，下载后校验结构，不通过会明示原因。");
        snprintf(id, sizeof(id), "dyn-%s", h->apkPkg[0] ? h->apkPkg : h->repo);
        for (char *p = id; *p; p++) if (*p == '/') *p = '-';
        kind = h->kind;
    } else if (sel >= 0 && sel < DP_SRC_N) {
        const DpSrc *s = &kDpSrc[sel];
        snprintf(title, sizeof(title), "%s", s->title);
        if (s->count > 0)
            snprintf(line, sizeof(line), "%s · 约 %d 张 · %s · %s",
                     s->author, s->count, dpSrcKindName(s->kind),
                     s->kind == 1 ? s->apkPkg : s->repo);
        else
            snprintf(line, sizeof(line), "%s · %s · %s", s->author,
                     dpSrcKindName(s->kind),
                     s->kind == 1 ? s->apkPkg : s->repo);
        snprintf(desc, sizeof(desc), "%s", s->desc);
        snprintf(id, sizeof(id), "%s", s->id);
        kind = s->kind; count = s->count; state = g_dpSrcState[sel];
    } else { g_dpSrcSel = -1; dpRender(); return; }
    (void)count;
    double cw = g_dpPanel.contentW, y = 2;
    id_t back = dpBtn("‹ 图标包列表", RECT(4, y, 136, 44), 14, 0);
    v1(back, "setAccessibilityLabel:", ns("返回图标包列表"));
    newTap(back, "doMuse:", MX_TAG_DAILY_BACK);
    v1(g_dpPanel.content, "addSubview:", back);
    y += 54;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 30, title, 20, 0.42, ceInk(), 1);
    y += 34;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 20, line, 13, 0.10, ceMuted(), 1);
    y += 26;
    double descH = dbMeasureH(desc, cw - 8, 14.0);
    if (descH > 90) descH = 90;
    mxLabel(&g_dpPanel, 4, y, cw - 8, descH, desc, 14, 0.06, ceInk(), 0);
    y += descH + 12;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 20, "图标预览", 14, 0.34, ceInk(), 1);
    y += 26;
    double cell = (cw - 8 - 5 * 8) / 6.0;
    int shownPrev = 0;
    for (int i = 0; i < DP_SRC_SAMPLE_MAX; i++) {
        char path[MAX_PATH]; dpSrcPreviewPath(id, i, path, sizeof(path));
        if (!fileOk(path)) continue;
        double cx = 4 + (shownPrev % 6) * (cell + 8);
        double cy = y + (shownPrev / 6) * (cell + 8);
        id_t iv = initFrame(C("UIImageView"), RECT(cx, cy, cell, cell));
        v1(iv, "setBackgroundColor:", tinted(ceMuted(), 0.10));
        v1Long(iv, "setContentMode:", 1);
        vBool(iv, "setUserInteractionEnabled:", 0);
        id_t th = dpThumb(path, cell);
        if (th) v1(iv, "setImage:", th);
        v1(g_dpPanel.content, "addSubview:", iv);
        shownPrev++;
    }
    if (shownPrev) y += cell + 14;
    else {
        mxLabel(&g_dpPanel, 4, y, cw - 8, 20,
                g_dpSrcPrevBusy ? "预览加载中…" :
                "这个来源没有可直接预览的样本图，下载导入后看图标库，或打开原站看。",
                12.5, 0.10, ceMuted(), 1);
        y += 26;
    }
    if (state == 3) {
        mxLabel(&g_dpPanel, 4, y, cw - 8, 20,
                "源站刚校验失败，已跳过下载，可打开原站跳转。", 12.5, 0.30,
                ceAccent(), 1);
        y += 26;
    }
    if (g_dpStatus[0]) {
        double sh = dbMeasureH(g_dpStatus, cw - 8, 13.0);
        if (sh > 120) sh = 120;
        mxLabel(&g_dpPanel, 4, y, cw - 8, sh, g_dpStatus, 13, 0.10,
                g_dpImportBusy ? ceInk() : ceMuted(), 0);
        y += sh + 12;
    }
    char impTitle[140];
    if (g_dpImportBusy && g_dpSrcImpSel == sel && g_dpDlTotal > 0)
        snprintf(impTitle, sizeof(impTitle), "下载中 %lld%% · %lld/%lld MB",
                 g_dpDlGot * 100 / g_dpDlTotal, g_dpDlGot >> 20,
                 g_dpDlTotal >> 20);
    else if (g_dpImportBusy && g_dpSrcImpSel == sel)
        snprintf(impTitle, sizeof(impTitle), "下载中 · %lld MB（总大小未知）",
                 g_dpDlGot >> 20);
    else
        snprintf(impTitle, sizeof(impTitle), "%s",
                 kind == 2 ? "打开原站（只跳转，不内置）" :
                 state == 3 ? "源站校验失败 · 打开原站" :
                 kind == 1 ? "下载 APK 并导入（映射 Bundle ID）" :
                 kind == 3 ? "下载并导入（appfilter 映射）" :
                 kind == 0 ? "下载并导入（256 PNG）" :
                             "下载并尝试校验导入");
    id_t imp = dpBtn(impTitle, RECT(4, y, cw - 8, 44), 15, 1);
    dpImpBtnSet(imp);
    newTap(imp, "doMuse:", (kind == 2 || state == 3) ?
           MX_TAG_DAILY_SRC_OPEN : MX_TAG_DAILY_SRC_IMPORT);
    v1(g_dpPanel.content, "addSubview:", imp);
    y += 58;
    double bw = (cw - 16) / 2.0;
    id_t gh = dpBtn(kind == 1 ? "在 F-Droid 打开" : "打开原站",
                    RECT(4, y, bw, 44), 14, 0);
    newTap(gh, "doMuse:", MX_TAG_DAILY_SRC_OPEN);
    v1(g_dpPanel.content, "addSubview:", gh);
    id_t back2 = dpBtn("‹ 图标包列表", RECT(12 + bw, y, bw, 44), 14, 0);
    v1(back2, "setAccessibilityLabel:", ns("返回图标包列表"));
    newTap(back2, "doMuse:", MX_TAG_DAILY_BACK);
    v1(g_dpPanel.content, "addSubview:", back2);
    y += 56;
    mxLabel(&g_dpPanel, 4, y, cw - 8, 52,
            kind == 1 ? "APK 解析 appfilter+resources.arsc，按安卓包名映射 Bundle ID，只导入映射到的常用应用，统一 256×256。进度同步下载管理。" :
            kind == 3 ? "源码 zip 解析 appfilter.xml，按安卓包名映射 Bundle ID，统一 256×256 再导入；映射不到会明示。" :
            kind == 2 ? "这个来源是商店/矢量/自适应格式，本应用不能直接导入，只跳转原站；下载到文件后可走文件导入。" :
                        "下载后只保留校验通过的 PNG，统一 256×256 再导入；结构不符会明示原因，不假报成功。",
            11.5, 0.06, ceMuted(), 3);
    y += 60;
    mxFinish(&g_dpPanel, y);
}
/* 搜索结果行:状态行明示来源数/校验/失败/去重,行复用mxRow圆角 */
static double dpSrcRenderRows(double y, int localShown, int *shownOut) {
    double cw = g_dpPanel.contentW;
    int shown = 0;
    if (!g_dpQuery[0]) {
        char hint[220];
        snprintf(hint, sizeof(hint),
                 "搜索可查 %d 个来源：GitHub主题仓 · F-Droid · appfilter · 主题商店，"
                 "本地 %d 包之外合并去重。", DP_SRC_N, DP_N);
        mxLabel(&g_dpPanel, 4, y + 4, cw - 8, 36, hint, 12, 0.10, ceMuted(), 2);
        *shownOut = 0;
        return y + 44;
    }
    dpSrcEnsureVerify();
    dpDynEnsure();
    int gh = 0, fd = 0, af = 0, jump = 0, dynSrc = 0;
    for (int i = 0; i < DP_SRC_N; i++) {
        int k = kDpSrc[i].kind;
        if (k == 1) fd++; else if (k == 3) af++;
        else if (k == 2) jump++; else if (k >= 5) dynSrc++; else gh++;
    }
    int matched = 0, okN = 0, failN = 0, pendN = 0;
    for (int i = 0; i < DP_SRC_N; i++) {
        if (kDpSrc[i].kind >= 5) continue;
        if (!dpSrcMatch(&kDpSrc[i]) || dpSrcDupLocal(&kDpSrc[i])) continue;
        matched++;
        if (g_dpSrcState[i] == 2) okN++;
        else if (g_dpSrcState[i] == 3) failN++;
        else pendN++;
    }
    char st[420];
    snprintf(st, sizeof(st),
             "来源 %d 个（GitHub %d · F-Droid %d · appfilter %d · 跳转 %d · 动态搜索 %d）"
             "· 本地命中 %d · 注册表命中 %d（可达 %d · 校验中 %d · 失败跳过 %d）"
             "· 动态命中 %d%s%s",
             DP_SRC_N, gh, fd, af, jump, dynSrc, localShown, matched,
             okN, pendN, failN, g_dpDynN,
             g_dpDynBusy ? "（动态搜索中）" : "",
             g_dpDynFail ? "（动态源失败已跳过）" : "");
    double sh = dbMeasureH(st, cw - 8, 12.0);
    if (sh > 54) sh = 54;
    mxLabel(&g_dpPanel, 4, y + 2, cw - 8, sh, st, 12, 0.10, ceMuted(), 3);
    y += sh + 10;
    for (int i = 0; i < DP_SRC_N; i++) {
        const DpSrc *s = &kDpSrc[i];
        if (s->kind >= 5) continue;
        if (!dpSrcMatch(s) || dpSrcDupLocal(s)) continue;
        id_t row = mxRow(&g_dpPanel, y, 64, MX_TAG_DAILY_SRC_ROW0 + i, s->title);
        double rowW = cw - 8;
        id_t tl = newLabel(row, 16, 8, rowW - 32, 24, s->title, 16, 0.36, ceInk());
        v1Long(tl, "setNumberOfLines:", 1);
        v1Long(tl, "setLineBreakMode:", 4);
        vBool(tl, "setUserInteractionEnabled:", 0);
        char line[360];
        snprintf(line, sizeof(line), "%s · %s%s · %s", s->author,
                 dpSrcKindName(s->kind),
                 s->count > 0 ? "" : "",
                 g_dpSrcState[i] == 3 ? "源站校验失败·已跳过下载" :
                 g_dpSrcState[i] == 2 ? "源站可达" : "源站校验中");
        if (s->count > 0) {
            char line2[420];
            snprintf(line2, sizeof(line2), "%s · 约 %d 张 · %s · %s",
                     s->author, s->count, dpSrcKindName(s->kind),
                     g_dpSrcState[i] == 3 ? "源站校验失败·已跳过下载" :
                     g_dpSrcState[i] == 2 ? "源站可达" : "源站校验中");
            snprintf(line, sizeof(line), "%s", line2);
        }
        id_t sl = newLabel(row, 16, 34, rowW - 32, 18, line, 12, 0.10, ceMuted());
        v1Long(sl, "setNumberOfLines:", 1);
        v1Long(sl, "setLineBreakMode:", 4);
        vBool(sl, "setUserInteractionEnabled:", 0);
        y += 74; shown++;
    }
    for (int i = 0; i < g_dpDynN; i++) {
        DpDyn *h = &g_dpDyn[i];
        id_t row = mxRow(&g_dpPanel, y, 64, MX_TAG_DAILY_DYN_ROW0 + i, h->title);
        double rowW = cw - 8;
        id_t tl = newLabel(row, 16, 8, rowW - 32, 24, h->title, 16, 0.36, ceInk());
        v1Long(tl, "setNumberOfLines:", 1);
        v1Long(tl, "setLineBreakMode:", 4);
        vBool(tl, "setUserInteractionEnabled:", 0);
        char line[360];
        snprintf(line, sizeof(line), "%s · 动态搜索 · %s", h->author,
                 h->kind == 1 ? h->apkPkg : h->repo);
        id_t sl = newLabel(row, 16, 34, rowW - 32, 18, line, 12, 0.10, ceMuted());
        v1Long(sl, "setNumberOfLines:", 1);
        v1Long(sl, "setLineBreakMode:", 4);
        vBool(sl, "setUserInteractionEnabled:", 0);
        y += 74; shown++;
    }
    *shownOut = shown;
    return y;
}
/* dp 切页/布局 DawnUI:展开 --dawn-spring,旧快照退场 --dawn-exit;
   切热闻/详情内容缓升、切回缓降,搜索框收展与内容挤动同曲线
   同时长(0.46)对齐。 */
#define DP_SLOW_DUR 0.46
static id_t dpSlowCurve(void) { return ceEaseCurve(1); }
static id_t dpExitCurve(void) { return ceEaseCurve(0); }
/* dp.layout 统一时钟:单曲线 easeInOut(0.45,0,0.55,1) 0.46s,
   滑块横滑+搜索右收左展+列表让位+内容缓升(+20)/缓降(-18)同帧起步
   (basicAnim 对齐 120Hz 帧边界);Reduce Motion 只 0.12 淡入。
   滚动区 frame 一步到位,不逐帧 bounds 动画;旧内容快照交叉淡出
   不露空帧;连切代次守卫+presentation 起步不跳变。 */
static double dpAnimDur(void) {
    return UIAccessibilityIsReduceMotionEnabled() ? 0.12 : DP_SLOW_DUR;
}
static void dpAddBasic(id_t layer, const char *keyPath, double from,
                       double to, double dur, double delay,
                       const char *name) {
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t a = basicAnim(keyPath, numd(from), numd(to), dur, delay, 0, 0);
    if (!a) return;
    /* opacity 退场(1->0)走 dawn-exit,其余展开/位移走 dawn-spring */
    id_t tf = (!strcmp(keyPath, "opacity") && to < from)
              ? dpExitCurve() : dpSlowCurve();
    if (tf) v1(a, "setTimingFunction:", tf);
    m2(layer, "addAnimation:forKey:", a, ns(name));
}
static double dpPresVal(id_t layer, const char *keyPath, double fallback) {
    id_t pres = layer && respondsTo(layer, "presentationLayer")
        ? m0(layer, "presentationLayer") : NULL;
    id_t v = pres && respondsTo(pres, "valueForKeyPath:")
        ? m1(pres, "valueForKeyPath:", ns(keyPath)) : NULL;
    return v && respondsTo(v, "doubleValue") ? mDouble(v, "doubleValue")
                                             : fallback;
}
static void dpAddKeyOpacity(id_t layer, double a0, double a1, double a2,
                            double t1, double dur, const char *name) {
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t cls = K("CAKeyframeAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:")) {
        dpAddBasic(layer, "opacity", a0, a2, dur, 0.0, name);
        return;
    }
    id_t a = m1(cls, "animationWithKeyPath:", ns("opacity"));
    if (!a) return;
    ceAnim120(a);
    id_t vals[3] = {numd(a0), numd(a1), numd(a2)};
    id_t times[3] = {numd(0.0), numd(t1), numd(1.0)};
    v1(a, "setValues:", arrOf(vals, 3));
    v1(a, "setKeyTimes:", arrOf(times, 3));
    v1(a, "setCalculationMode:", ns("linear"));
    mD(a, "setDuration:", dur);
    mD(a, "setBeginTime:", ceAnimBeginTime(0.0));
    v1(a, "setFillMode:", ns("backwards"));
    id_t tf = dpSlowCurve();
    if (tf) v1(a, "setTimingFunction:", tf);
    m2(layer, "addAnimation:forKey:", a, ns(name));
}
static void dpCrossfade(id_t v, double dur) {
    id_t layer = v ? m0(v, "layer") : NULL;
    id_t cls = K("CATransition");
    if (!layer || !cls || !respondsTo(cls, "animation")) return;
    id_t tr = m0(cls, "animation");
    if (!tr) return;
    ceAnim120(tr);
    v1(tr, "setType:", ns("fade"));
    mD(tr, "setDuration:", dur);
    mD(tr, "setBeginTime:", ceAnimBeginTime(0.0));
    id_t tf = dpSlowCurve();
    if (tf) v1(tr, "setTimingFunction:", tf);
    m2(layer, "addAnimation:forKey:", tr, ns("dp.layout.fade"));
}
/* dir 1=缓升(切热闻/进详情) -1=缓降(切回图标包/返回) 2=刷新轻升;
   单层淡入 0.90->1,行只错峰位移不叠 opacity,只动可见行封顶 */
static void dpSlowTransition(id_t view, int dir) {
    if (!view) return;
    int reduce = UIAccessibilityIsReduceMotionEnabled();
    double dur = dpAnimDur();
    double dy = reduce ? 0.0 : (dir < 0 ? -18.0 : (dir == 2 ? 12.0 : 20.0));
    id_t layer = m0(view, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        double presY = dpPresVal(layer, "transform.translation.y", 0.0);
        double presOp = dpPresVal(layer, "opacity", 1.0);
        if (respondsTo(layer, "removeAnimationForKey:")) {
            v1(layer, "removeAnimationForKey:", ns("dp.slow.y"));
            v1(layer, "removeAnimationForKey:", ns("dp.slow.op"));
            v1(layer, "removeAnimationForKey:", ns("dock.page.x"));
            v1(layer, "removeAnimationForKey:", ns("dock.page.op"));
        }
        vFloat(layer, "setOpacity:", 1.0f);
        if (!reduce) {
            double fromY = (presY > 0.5 || presY < -0.5) ? presY : dy;
            if (fromY > 24.0) fromY = 24.0;
            if (fromY < -24.0) fromY = -24.0;
            dpAddBasic(layer, "transform.translation.y", fromY, 0.0,
                       dur, 0.0, "dp.slow.y");
        }
        double fromOp = presOp < 0.90 ? 0.90 : (presOp > 1.0 ? 1.0 : presOp);
        if (presOp >= 0.995) fromOp = 0.90;
        dpAddBasic(layer, "opacity", fromOp, 1.0, dur, 0.0, "dp.slow.op");
    }
    if (reduce) return;
    id_t subs = respondsTo(view, "subviews") ? m0(view, "subviews") : NULL;
    if (!subs) return;
    double offY = 0.0, viewH = frameOf(view).size.h;
    if (view == g_dpPanel.content && g_dpPanel.scroll) {
        offY = contentOffsetOf(g_dpPanel.scroll).y;
        viewH = frameOf(g_dpPanel.scroll).size.h;
    }
    unsigned long n = countOf(subs);
    int vis = 0;
    for (unsigned long i = 0; i < n && vis < 8; i++) {
        id_t v = atIndex(subs, i);
        if (!v) continue;
        if ((respondsTo(v, "isHidden") && mBool0(v, "isHidden")) ||
            (respondsTo(v, "alpha") && mDouble(v, "alpha") < 0.05)) continue;
        CGRect_t f = frameOf(v);
        if (f.size.h > viewH * 0.9 && viewH > 0) continue;
        if (f.origin.y + f.size.h < offY || f.origin.y > offY + viewH)
            continue;   /* 只错峰可见行 */
        id_t vl = m0(v, "layer");
        if (!vl) continue;
        double delay = 0.02 * (double)vis;
        if (delay > 0.14) delay = 0.14;
        dpAddBasic(vl, "transform.translation.y", dy * 0.45, 0.0,
                   dur, delay, "dp.slow.row.y");
        vis++;
    }
}
/* 旧内容快照:重建前拍滚动区,新内容建好后快照同曲线淡出,
   双层交叉不露空帧;快照不挡触摸,播完自移除(代次无关,各清各的) */
static void dpGhostCapture(void) {
    if (!g_dpPanel.card || !g_dpPanel.scroll || !g_dpPanel.content) return;
    if (mBool0(g_dpPanel.scroll, "isHidden")) return;
    id_t subs = m0(g_dpPanel.content, "subviews");
    if (!subs || !countOf(subs)) return;
    if (!respondsTo(g_dpPanel.scroll, "snapshotViewAfterScreenUpdates:"))
        return;
    dpGhostDiscard();
    id_t snap = ((id_t (*)(id_t, SEL_T, int))objc_msgSend)(
        g_dpPanel.scroll, S("snapshotViewAfterScreenUpdates:"), 0);
    if (!snap) return;
    v0(snap, "retain");
    vR(snap, "setFrame:", frameOf(g_dpPanel.scroll));
    vBool(snap, "setUserInteractionEnabled:", 0);
    v1(g_dpPanel.card, "addSubview:", snap);
    g_dpGhost = snap;
}
static void dpGhostFadeOut(void) {
    if (!g_dpGhost) return;
    id_t ghost = g_dpGhost; g_dpGhost = NULL;
    double dur = dpAnimDur();
    id_t layer = m0(ghost, "layer");
    double presOp = dpPresVal(layer, "opacity", 1.0);
    mD(ghost, "setAlpha:", 0.0);
    dpAddBasic(layer, "opacity", presOp, 0.0, dur, 0.0, "dp.layout.ghost");
    id_t cls = K("UIView");
    if (cls && respondsTo(cls,
            "animateWithDuration:delay:options:animations:completion:")) {
        ((void (*)(id_t, SEL_T, double, double, unsigned long,
                   void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            dur + 0.03, 0.0, (1UL << 1) | (1UL << 2),
            (void *)(void (^)(void))^{},
            (void *)(void (^)(int))^(int fin) { (void)fin;
                v0(ghost, "removeFromSuperview"); v0(ghost, "release"); });
    } else { v0(ghost, "removeFromSuperview"); v0(ghost, "release"); }
}
/* ---------- 固定铬件:标题/副题/分段/搜索(滚动区外,边距16) ---------- */
#define DP_SEG_Y 70.0
#define DP_SEARCH_Y 122.0
static void dpSegEnsure(void) {
    if (g_dpSeg || !g_dpPanel.card) return;
    double w = g_dpPanel.cardW - 32.0, half = w / 2.0;
    g_dpSeg = initFrame(C("UIView"), RECT(16, DP_SEG_Y, w, 44));
    if (!g_dpSeg) return;
    v0(g_dpSeg, "retain");
    applyGlassEx(g_dpSeg, 22, NULL, 0.10, 0, ceCard(),
                 CE_GLASS_STYLE_REGULAR);
    g_dpSegLens = initFrame(C("UIView"), RECT(3, 3, half - 6, 38));
    v1(g_dpSegLens, "setBackgroundColor:", tinted(ceAccent(), 0.16));
    roundView(g_dpSegLens, 19);
    { id_t ll = m0(g_dpSegLens, "layer");
      if (ll) { mD(ll, "setBorderWidth:", 1.0);
                v1(ll, "setBorderColor:",
                   m0(tinted(ceAccent(), 0.38), "CGColor")); } }
    vBool(g_dpSegLens, "setUserInteractionEnabled:", 0);
    v1(g_dpSeg, "addSubview:", g_dpSegLens);
    const char *titles[2] = {"图标包", "热闻"};
    long tags[2] = {MX_TAG_DAILY_TABPACK, MX_TAG_DAILY_TABHOT};
    for (int i = 0; i < 2; i++) {
        id_t b = initFrame(C("UIButton"), RECT(i * half, 0, half, 44));
        mCN(b, "setTitle:forState:", ns(titles[i]), 0);
        v1(b, "setAccessibilityLabel:", ns(titles[i]));
        if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
            vTarget(b, "addTarget:action:forControlEvents:",
                    g_actionTarget, S("doTapDown:"), 1UL);
        newTap(b, "doMuse:", tags[i]);
        v1(g_dpSeg, "addSubview:", b);
        g_dpSegBtn[i] = b;
    }
    v1(g_dpPanel.card, "addSubview:", g_dpSeg);
    g_dpSegSel = -1;
}
static void dpSegSync(int sel, int animated) {
    dpSegEnsure();
    if (!g_dpSeg) return;
    double w = g_dpPanel.cardW - 32.0, half = w / 2.0;
    vR(g_dpSeg, "setFrame:", RECT(16, DP_SEG_Y, w, 44));
    int changed = (sel != g_dpSegSel);
    CGRect_t lensTo = RECT(3 + sel * half, 3, half - 6, 38);
    id_t ll = m0(g_dpSegLens, "layer");
    double presX = dpPresVal(ll, "position.x",
                             frameOf(g_dpSegLens).origin.x + (half - 6) / 2.0);
    vR(g_dpSegLens, "setFrame:", lensTo);
    if (changed && g_dpSegSel >= 0 && animated) {
        if (UIAccessibilityIsReduceMotionEnabled())
            dpAddBasic(ll, "opacity", 0.55, 1.0, 0.12, 0.0,
                       "dp.layout.lens.op");
        else
            dpAddBasic(ll, "position.x", presX,
                       lensTo.origin.x + lensTo.size.w / 2.0,
                       DP_SLOW_DUR, 0.0, "dp.layout.lens.x");
    }
    for (int i = 0; i < 2; i++) {
        id_t b = g_dpSegBtn[i];
        if (!b) continue;
        vR(b, "setFrame:", RECT(i * half, 0, half, 44));
        if (changed && g_dpSegSel >= 0 && animated)
            dpCrossfade(b, dpAnimDur());
        mCN(b, "setTitleColor:forState:",
            i == sel ? ceAccent() : ceMuted(), 0);
        mCN(b, "setTitleColor:forState:",
            i == sel ? ceAccent() : ceMuted(), 1);
        id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
        if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"),
            "systemFontOfSize:weight:", 15.0, i == sel ? 0.42 : 0.10));
        if (respondsTo(b, "setAccessibilityTraits:"))
            ((void (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                b, S("setAccessibilityTraits:"), i == sel ? 1UL : 0UL);
    }
    g_dpSegSel = sel;
    if (g_dpPanel.card) v1(g_dpPanel.card, "bringSubviewToFront:", g_dpSeg);
}
static void onDpSearchFocus(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_dpSearchBox) return;
    id_t l = m0(g_dpSearchBox, "layer");
    if (l) { mD(l, "setBorderWidth:", 1.5);
             v1(l, "setBorderColor:", m0(ceAccent(), "CGColor")); }
}
static void onDpSearchBlur(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_dpSearchBox) return;
    id_t l = m0(g_dpSearchBox, "layer");
    if (l) mD(l, "setBorderWidth:", 0.0);
}
static void dpSearchEnsure(int list) {
    if (g_dpSearchBox || !g_dpPanel.card) return;
    double w = g_dpPanel.cardW - 32.0;
    g_dpSearchBox = initFrame(C("UIView"), RECT(16, DP_SEARCH_Y, w, 44));
    if (!g_dpSearchBox) return;
    v0(g_dpSearchBox, "retain");
    applyGlassEx(g_dpSearchBox, 22, NULL, 0.10, 0, ceCard(),
                 CE_GLASS_STYLE_REGULAR);
    roundView(g_dpSearchBox, 22);
    { id_t l = m0(g_dpSearchBox, "layer");
      if (l) { vPoint(l, "setAnchorPoint:", (CGPoint_t){1.0, 0.5});
               vPoint(l, "setPosition:",
                      (CGPoint_t){16.0 + w, DP_SEARCH_Y + 22.0}); } }
    g_dpSearch = initFrame(C("UITextField"), RECT(16, 0, w - 32, 44));
    if (g_dpSearch) v0(g_dpSearch, "retain"); /* dp.crash 全局持有 */
    { char ph[120];
      snprintf(ph, sizeof(ph), "搜索图标包（%d个来源：名称/作者/仓库）", DP_SRC_N);
      v1(g_dpSearch, "setPlaceholder:", ns(ph)); }
    v1(g_dpSearch, "setFont:",
       mDD(K("UIFont"), "systemFontOfSize:weight:", 15.0, 0.06));
    v1(g_dpSearch, "setTextColor:", ceInk());
    v1(g_dpSearch, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1Long(g_dpSearch, "setClearButtonMode:", 1);
    v1Long(g_dpSearch, "setReturnKeyType:", 6);
    if (g_dpQuery[0]) v1(g_dpSearch, "setText:", ns(g_dpQuery));
    if (g_actionTarget) {
        vTarget(g_dpSearch, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doDpSearchEdit:"), 131072UL);
        vTarget(g_dpSearch, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doDpSearchFocus:"), 65536UL);
        vTarget(g_dpSearch, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doDpSearchBlur:"), 262144UL);
        if (respondsTo(g_dpSearch, "setDelegate:"))
            v1(g_dpSearch, "setDelegate:", g_actionTarget);
    }
    v1(g_dpSearchBox, "addSubview:", g_dpSearch);
    v1(g_dpPanel.card, "addSubview:", g_dpSearchBox);
    if (!list) {
        vBool(g_dpSearchBox, "setHidden:", 1);
        mD(g_dpSearchBox, "setAlpha:", 0.0);
        CGAffine_t tr = {0.08, 0, 0, 1.0, 0, 0};
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dpSearchBox, S("setTransform:"), tr);
    }
}
/* 搜索框仅图标包列表:右收左展(锚右缘),文字先淡防压扁,
   切热闻/详情收键盘,展开不自动聚焦 */
static void dpSearchSync(int list, int animated, unsigned gen) {
    dpSearchEnsure(list);
    if (!g_dpSearchBox) return;
    if (!list && g_dpSearch) v0(g_dpSearch, "resignFirstResponder");
    double w = g_dpPanel.cardW - 32.0;
    id_t box = g_dpSearchBox;
    { id_t l = m0(box, "layer");
      if (l) { vPoint(l, "setAnchorPoint:", (CGPoint_t){1.0, 0.5});
               vPoint(l, "setPosition:",
                      (CGPoint_t){16.0 + w, DP_SEARCH_Y + 22.0}); } }
    vR(box, "setBounds:", RECT(0, 0, w, 44));
    if (g_dpSearch) vR(g_dpSearch, "setFrame:", RECT(16, 0, w - 32, 44));
    int reduce = UIAccessibilityIsReduceMotionEnabled();
    double dur = dpAnimDur();
    id_t bl = m0(box, "layer");
    id_t fl = g_dpSearch ? m0(g_dpSearch, "layer") : NULL;
    if (!animated) {
        CGAffine_t tr = {list ? 1.0 : 0.08, 0, 0, 1.0, 0, 0};
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            box, S("setTransform:"), tr);
        mD(box, "setAlpha:", list ? 1.0 : 0.0);
        if (g_dpSearch) mD(g_dpSearch, "setAlpha:", 1.0);
        vBool(box, "setHidden:", list ? 0 : 1);
        return;
    }
    double presScale = dpPresVal(bl, "transform.scale.x", list ? 0.08 : 1.0);
    double presOp = dpPresVal(bl, "opacity", list ? 0.0 : 1.0);
    if (list) vBool(box, "setHidden:", 0);
    CGAffine_t tr = {list ? 1.0 : 0.08, 0, 0, 1.0, 0, 0};
    ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
        box, S("setTransform:"), tr);
    mD(box, "setAlpha:", list ? 1.0 : 0.0);
    if (g_dpSearch) mD(g_dpSearch, "setAlpha:", 1.0);
    if (reduce) {
        dpAddBasic(bl, "opacity", list ? 0.90 : presOp,
                   list ? 1.0 : 0.0, dur, 0.0, "dp.layout.search.op");
    } else if (list) {
        dpAddBasic(bl, "transform.scale.x", presScale, 1.0,
                   dur, 0.0, "dp.layout.search.sx");
        dpAddKeyOpacity(bl, presOp, presOp, 1.0, 0.20, dur,
                        "dp.layout.search.op");
        dpAddKeyOpacity(fl, 0.0, 0.0, 1.0, 0.65, dur,
                        "dp.layout.search.text");
    } else {
        dpAddBasic(bl, "transform.scale.x", presScale, 0.08,
                   dur, 0.0, "dp.layout.search.sx");
        dpAddKeyOpacity(bl, presOp, presOp, 0.0, 0.80, dur,
                        "dp.layout.search.op");
        dpAddKeyOpacity(fl, 1.0, 0.0, 0.0, 0.35, dur,
                        "dp.layout.search.text");
    }
    if (!list) {
        id_t cls = K("UIView");
        if (cls && respondsTo(cls,
                "animateWithDuration:delay:options:animations:completion:")) {
            ((void (*)(id_t, SEL_T, double, double, unsigned long,
                       void *, void *))objc_msgSend)(
                cls, S("animateWithDuration:delay:options:animations:completion:"),
                dur + 0.03, 0.0, (1UL << 1) | (1UL << 2),
                (void *)(void (^)(void))^{},
                (void *)(void (^)(int))^(int fin) { (void)fin;
                    if (gen == g_dpTransGen && box == g_dpSearchBox &&
                        !(g_dpView == 0 &&
                          !(g_dpSel >= 0 && g_dpSel < DP_N) &&
                          g_dpSrcSel < 0))
                        vBool(box, "setHidden:", 1); });
        }
    }
    if (g_dpPanel.card) v1(g_dpPanel.card, "bringSubviewToFront:", box);
}
/* 铬件同步:标题伞名不随板块变,关闭中性✕热区44,边距16对齐,
   滚动区 frame 一步到位(列表让位靠内容缓升/快照交叉) */
static void dpChromeSync(int animated, unsigned gen) {
    if (!g_dpPanel.card) return;
    double cw = g_dpPanel.cardW;
    if (g_dpPanel.titleLbl)
        vR(g_dpPanel.titleLbl, "setFrame:", RECT(16, 12, cw - 190, 28));
    if (g_dpPanel.sub) {
        vR(g_dpPanel.sub, "setFrame:", RECT(16, 42, cw - 32, 20));
        v1Long(g_dpPanel.sub, "setNumberOfLines:", 1);
        v1Long(g_dpPanel.sub, "setLineBreakMode:", 4);
    }
    if (g_dpPanel.headBtn) {
        vR(g_dpPanel.headBtn, "setFrame:", RECT(cw - 126, 10, 68, 44));
        mCN(g_dpPanel.headBtn, "setTitleColor:forState:", ceInk(), 0);
        mCN(g_dpPanel.headBtn, "setTitleColor:forState:", ceInk(), 1);
        roundView(g_dpPanel.headBtn, 22);
    }
    if (g_dpPanel.closeBtn) {
        /* build335 同心:关闭钮44圆角22/卡32差10,右上 inset10 */
        vR(g_dpPanel.closeBtn, "setFrame:", RECT(cw - 54, 10, 44, 44));
        btnRetitle(g_dpPanel.closeBtn, "✕");
        mCN(g_dpPanel.closeBtn, "setTitleColor:forState:", ceInk(), 0);
        mCN(g_dpPanel.closeBtn, "setTitleColor:forState:", ceInk(), 1);
        id_t lbl = respondsTo(g_dpPanel.closeBtn, "titleLabel")
            ? m0(g_dpPanel.closeBtn, "titleLabel") : NULL;
        if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"),
            "systemFontOfSize:weight:", 16.0, 0.30));
        roundView(g_dpPanel.closeBtn, 22);
    }
    int list = g_dpView == 0 && !(g_dpSel >= 0 && g_dpSel < DP_N) && g_dpSrcSel < 0;
    dpSegSync(g_dpView == 0 ? 0 : 1, animated);
    dpSearchSync(list, animated, gen);
    if (g_dpPanel.scroll) {
        double sy = list ? DP_SEARCH_Y + 52.0 : DP_SEARCH_Y;
        vR(g_dpPanel.scroll, "setFrame:",
           RECT(8, sy, cw - 16, g_dpPanel.cardH - sy - 14));
    }
}
static void dpAnimApply(void) {
    if (!g_dpPanel.content || !g_dpAnimDir) return;
    dpSlowTransition(g_dpPanel.content, g_dpAnimDir);
    g_dpAnimDir = 0;
}

/* ---------- 热门热闻(2026-12-27用户定:列10条,点开容器内访问) ----------
   真实热榜公开源:主今日头条 hot-board(匿名JSON,Title/Url/HotValue/
   Label),备百度热搜 api/board(word/url/hotTag);失败明说不编造。 */
static void dpHotSet(DpHot *dst, int i, const char *title, const char *url,
                     const char *heat) {
    if (i < 0 || i >= DP_HOT_N || !title || !title[0]) return;
    snprintf(dst[i].title, sizeof(dst[i].title), "%s", title);
    if (url && url[0] == '/')
        snprintf(dst[i].url, sizeof(dst[i].url),
                 "https://www.toutiao.com%s", url);
    else
        snprintf(dst[i].url, sizeof(dst[i].url), "%s", url ? url : "");
    snprintf(dst[i].heat, sizeof(dst[i].heat), "%s", heat ? heat : "");
}
static int dpHotParseToutiao(id_t data, DpHot *dst) {
    if (!data || lengthOf(data) < 2) return 0;
    id_t root = storeJsonParseBytes((const char *)m0(data, "bytes"),
                                    (long)lengthOf(data), 0);
    id_t arr = root && isKindOf(root, "NSDictionary")
        ? m1(root, "objectForKey:", ns("data")) : NULL;
    if (!arr || !isKindOf(arr, "NSArray")) return 0;
    int n = 0;
    for (unsigned long i = 0; i < countOf(arr) && n < DP_HOT_N; i++) {
        id_t d = atIndex(arr, i);
        if (!d || !isKindOf(d, "NSDictionary")) continue;
        const char *title = utf8(m1(d, "objectForKey:", ns("Title")));
        const char *url = utf8(m1(d, "objectForKey:", ns("Url")));
        if (!title[0] || !url[0]) continue;
        id_t hv = m1(d, "objectForKey:", ns("HotValue"));
        long long hot = hv && respondsTo(hv, "longLongValue")
            ? (long long)mLL(hv, "longLongValue") : 0;
        const char *label = utf8(m1(d, "objectForKey:", ns("Label")));
        char heat[96];
        if (hot >= 10000)
            snprintf(heat, sizeof(heat), "热度 %lld万%s%s",
                     hot / 10000, label[0] ? " · " : "", label);
        else if (hot > 0)
            snprintf(heat, sizeof(heat), "热度 %lld%s%s",
                     hot, label[0] ? " · " : "", label);
        else
            snprintf(heat, sizeof(heat), "热度 —%s%s",
                     label[0] ? " · " : "", label);
        dpHotSet(dst, n++, title, url, heat);
    }
    return n;
}
static int dpHotParseBaidu(id_t data, DpHot *dst) {
    if (!data || lengthOf(data) < 2) return 0;
    id_t root = storeJsonParseBytes((const char *)m0(data, "bytes"),
                                    (long)lengthOf(data), 0);
    id_t d0 = root && isKindOf(root, "NSDictionary")
        ? m1(root, "objectForKey:", ns("data")) : NULL;
    id_t cards = d0 && isKindOf(d0, "NSDictionary")
        ? m1(d0, "objectForKey:", ns("cards")) : NULL;
    id_t card0 = cards && isKindOf(cards, "NSArray") && countOf(cards)
        ? atIndex(cards, 0) : NULL;
    id_t arr = card0 && isKindOf(card0, "NSDictionary")
        ? m1(card0, "objectForKey:", ns("content")) : NULL;
    if (arr && isKindOf(arr, "NSArray") && countOf(arr)) {
        id_t first = atIndex(arr, 0);
        id_t inner = first && isKindOf(first, "NSDictionary")
            ? m1(first, "objectForKey:", ns("content")) : NULL;
        if (inner && isKindOf(inner, "NSArray")) arr = inner;
    }
    if (!arr || !isKindOf(arr, "NSArray")) return 0;
    int n = 0;
    for (unsigned long i = 0; i < countOf(arr) && n < DP_HOT_N; i++) {
        id_t d = atIndex(arr, i);
        if (!d || !isKindOf(d, "NSDictionary")) continue;
        const char *title = utf8(m1(d, "objectForKey:", ns("word")));
        const char *url = utf8(m1(d, "objectForKey:", ns("url")));
        if (!title[0]) continue;
        char heat[96];
        snprintf(heat, sizeof(heat), "热搜第%d位", n + 1);
        dpHotSet(dst, n++, title, url, heat);
    }
    return n;
}
static void *dpHotWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    int status = 0, n = 0;
    /* 本地缓冲解析,不在工人线程写g_dpHot与主线程渲染竞态 */
    DpHot *newHot = (DpHot *)calloc(DP_HOT_N, sizeof(DpHot));
    char src[60] = "";
    id_t data = mxHttpGet(
        "https://www.toutiao.com/hot-event/hot-board/?origin=toutiao_pc",
        &status, 12.0);
    if (data && status == 200 && newHot) n = dpHotParseToutiao(data, newHot);
    if (data) v0(data, "release");
    if (n > 0) snprintf(src, sizeof(src), "今日头条热榜");
    if (n <= 0) {
        data = mxHttpGet(
            "https://top.baidu.com/api/board?platform=wise&tab=realtime",
            &status, 12.0);
        if (data && status == 200 && newHot) n = dpHotParseBaidu(data, newHot);
        if (data) v0(data, "release");
        if (n > 0) snprintf(src, sizeof(src), "百度热搜");
    }
    crumbLog("热门热闻拉取 src=%s n=%d status=%d", src, n, status);
    char *srcDup = (char *)malloc(60); if (srcDup) snprintf(srcDup, 60, "%s", src);
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (mq) {   /* 回主线程换入:成功换新表,失败保留旧列表只记错误 */
        ((void (*)(id_t, SEL_T, void (^)(void)))objc_msgSend)(
            mq, S("addOperationWithBlock:"), _Block_copy(^{
                if (n > 0 && newHot) {
                    memcpy(g_dpHot, newHot, sizeof(g_dpHot));
                    g_dpHotN = n;
                    g_dpHotAt = (long long)time(NULL);
                    snprintf(g_dpHotSrc, sizeof(g_dpHotSrc), "%s", srcDup ? srcDup : "");
                    g_dpHotErr[0] = 0;
                } else
                    snprintf(g_dpHotErr, sizeof(g_dpHotErr),
                             "热榜没拉到（网络或源站问题，状态码 %d），点重试，不编造条目。",
                             status);
                free(newHot); free(srcDup);
                g_dpHotBusy = 0;
                mxTickMain(8);
            }));
    } else { free(newHot); free(srcDup); g_dpHotBusy = 0; mxTickMain(8); }
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dpHotEnsure(int force) {
    if (g_dpHotBusy) return;
    if (!force && g_dpHotN > 0 &&
        (long long)time(NULL) - g_dpHotAt < 600) return;
    g_dpHotBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dpHotWorker, NULL) == 0)
        pthread_detach(th);
    else g_dpHotBusy = 0;
}
/* 容器浏览器:只在卡片内切换,不超最外层空间,不跳外部浏览器;
   返回回热闻列表,右上×关整个每日推荐。 */
static void dpWebTeardown(void) {
    if (g_dpWeb) { v0(g_dpWeb, "stopLoading"); v0(g_dpWeb, "removeFromSuperview"); v0(g_dpWeb, "release"); g_dpWeb = NULL; }
    if (g_dpWebBar) { v0(g_dpWebBar, "removeFromSuperview"); v0(g_dpWebBar, "release"); g_dpWebBar = NULL; }
    if (g_dpPanel.scroll) vBool(g_dpPanel.scroll, "setHidden:", 0);
}
/* 返回热闻列表:网页层同曲线淡出,列表在下方缓降入,不突然消失 */
static void dpWebFadeOut(void) {
    id_t web = g_dpWeb, bar = g_dpWebBar;
    g_dpWeb = NULL; g_dpWebBar = NULL;
    if (!web && !bar) return;
    double dur = dpAnimDur();
    if (web) { v0(web, "stopLoading"); mD(web, "setAlpha:", 0.0);
        dpAddBasic(m0(web, "layer"), "opacity", 1.0, 0.0, dur, 0.0,
                   "dp.layout.web.op");
        vBool(web, "setUserInteractionEnabled:", 0); }
    if (bar) { mD(bar, "setAlpha:", 0.0);
        dpAddBasic(m0(bar, "layer"), "opacity", 1.0, 0.0, dur, 0.0,
                   "dp.layout.webbar.op");
        vBool(bar, "setUserInteractionEnabled:", 0); }
    id_t cls = K("UIView");
    if (cls && respondsTo(cls,
            "animateWithDuration:delay:options:animations:completion:")) {
        ((void (*)(id_t, SEL_T, double, double, unsigned long,
                   void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            dur + 0.03, 0.0, (1UL << 1) | (1UL << 2),
            (void *)(void (^)(void))^{},
            (void *)(void (^)(int))^(int fin) { (void)fin;
                if (web) { v0(web, "removeFromSuperview"); v0(web, "release"); }
                if (bar) { v0(bar, "removeFromSuperview"); v0(bar, "release"); } });
    } else {
        if (web) { v0(web, "removeFromSuperview"); v0(web, "release"); }
        if (bar) { v0(bar, "removeFromSuperview"); v0(bar, "release"); }
    }
}
static void dpWebShow(int idx) {
    if (!g_dpPanel.card || idx < 0 || idx >= g_dpHotN) return;
    const char *url = g_dpHot[idx].url;
    if (strncmp(url, "http://", 7) && strncmp(url, "https://", 8)) {
        dbNote("这条热闻没有可打开的链接");
        return;
    }
    g_dpHotSel = idx;
    g_dpView = 2;
    dpWebTeardown();
    unsigned gen = ++g_dpTransGen;
    dpGhostCapture();
    dpSubSync();
    dpChromeSync(1, gen);
    double cw = g_dpPanel.cardW, ch = g_dpPanel.cardH;
    double x = 16, y = DP_SEARCH_Y, w = cw - 32, h = ch - y - 14;
    if (w < 100 || h < 160) { g_dpView = 1; dpRender(); return; }
    g_dpWebBar = initFrame(C("UIView"), RECT(x, y, w, 44));
    v0(g_dpWebBar, "retain");
    id_t back = dpBtn("‹ 热闻列表", RECT(0, 0, 124, 44), 14, 0);
    newTap(back, "doMuse:", MX_TAG_DAILY_HOTBACK);
    v1(g_dpWebBar, "addSubview:", back);
    id_t tl = newLabel(g_dpWebBar, 132, 10, w - 132 - 76, 24,
                       g_dpHot[idx].title, 13.5, 0.30, ceInk());
    vBool(tl, "setUserInteractionEnabled:", 0);
    id_t rl = dpBtn("刷新", RECT(w - 68, 0, 68, 44), 14, 0);
    newTap(rl, "doMuse:", MX_TAG_DAILY_HOTRELOAD);
    v1(g_dpWebBar, "addSubview:", rl);
    v1(g_dpPanel.card, "addSubview:", g_dpWebBar);
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 1);
    id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
    if (!wkCls || !cfgCls) {
        dbNote("容器浏览器打不开，稍后再试");
        g_dpView = 1; dpWebTeardown(); dpRender();
        return;
    }
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    /* 热闻视频支持 daily.hotvideo(2026-12-27用户定:同聊天视频口径):内联播放不跳
       全屏劫持、画中画、免手势自动播放、JS开窗在容器内 */
    if (respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    if (respondsTo(cfg, "setAllowsPictureInPictureMediaPlayback:"))
        vBool(cfg, "setAllowsPictureInPictureMediaPlayback:", 1);
    if (respondsTo(cfg, "setMediaTypesRequiringUserActionForPlayback:"))
        ((void (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            cfg, S("setMediaTypesRequiringUserActionForPlayback:"), 0);
    id_t prefs = respondsTo(cfg, "preferences") ? m0(cfg, "preferences") : NULL;
    if (prefs && respondsTo(prefs, "setJavaScriptCanOpenWindowsAutomatically:"))
        vBool(prefs, "setJavaScriptCanOpenWindowsAutomatically:", 1);
    id_t web = m0(wkCls, "alloc");
    web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        web, S("initWithFrame:configuration:"),
        RECT(x, y + 52, w, h - 52), cfg);
    if (!web) { g_dpView = 1; dpWebTeardown(); dpRender(); return; }
    g_dpWeb = web;   /* alloc持有,teardown release */
    if (respondsTo(web, "setCustomUserAgent:"))
        v1(web, "setCustomUserAgent:", ns(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) "
            "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 "
            "Mobile/15E148 Safari/604.1")); /* 热闻统一移动UA,不按条目下标 */
    id_t layer = m0(web, "layer");
    if (layer) {
        mD(layer, "setCornerRadius:", 20.0);
        vBool(layer, "setMasksToBounds:", 1);
    }
    v1(g_dpPanel.card, "addSubview:", web);
    if (g_dpPanel.scroll) vBool(g_dpPanel.scroll, "setHidden:", 1);
    dpSlowTransition(web, 1); /* dp.noflash 热闻详情缓升轻淡入 */
    dpSlowTransition(g_dpWebBar, 1);
    dpGhostFadeOut();
    id_t u = m1(K("NSURL"), "URLWithString:", ns(url));
    id_t req = u ? m1(K("NSURLRequest"), "requestWithURL:", u) : NULL;
    if (req) v1(web, "loadRequest:", req);
    crumbLog("热闻容器内打开 idx=%d", idx);
}
static void dpRenderHot(void) {
    double cw = g_dpPanel.contentW, y = 2;
    if (g_dpHotBusy && g_dpHotN <= 0) {
        mxLabel(&g_dpPanel, 4, y + 16, cw - 8, 44,
                "正在拉热榜…", 14, 0.10, ceMuted(), 2);
        mxFinish(&g_dpPanel, y + 70);
        return;
    }
    if (g_dpHotN <= 0) {
        mxLabel(&g_dpPanel, 4, y + 16, cw - 8, 66,
                g_dpHotErr[0] ? g_dpHotErr : "热榜暂无数据，点下方重试。",
                14, 0.10, ceMuted(), 3);
        id_t retry = dpBtn("重试", RECT(4, y + 92, cw - 8, 44), 14, 1);
        newTap(retry, "doMuse:", MX_TAG_DAILY_REFRESH);
        v1(g_dpPanel.content, "addSubview:", retry);
        mxFinish(&g_dpPanel, y + 146);
        return;
    }
    if (g_dpHotErr[0]) {   /* 刷新失败保留旧列表+重试,不清空 */
        id_t retry = dpBtn("刷新失败，点此重试",
                           RECT(4, y, cw - 8, 44), 14, 0);
        newTap(retry, "doMuse:", MX_TAG_DAILY_REFRESH);
        v1(g_dpPanel.content, "addSubview:", retry);
        y += 54;
    }
    for (int i = 0; i < g_dpHotN; i++) {
        id_t row = mxRow(&g_dpPanel, y, 64, MX_TAG_DAILY_HOTROW0 + i,
                         g_dpHot[i].title);
        double rowW = cw - 8;
        char rank[16];
        snprintf(rank, sizeof(rank), "%d", i + 1);
        id_t rl = newLabel(row, 16, 16, 34, 32, rank, 20, 0.42,
                           i < 3 ? ceAccent() : ceMuted());
        vBool(rl, "setUserInteractionEnabled:", 0);
        id_t tl = newLabel(row, 56, 10, rowW - 56 - 36, 26,
                           g_dpHot[i].title, 15, 0.30, ceInk());
        v1Long(tl, "setNumberOfLines:", 1); /* 长标题单行截断不压热度行 */
        v1Long(tl, "setLineBreakMode:", 4);
        vBool(tl, "setUserInteractionEnabled:", 0);
        id_t hl = newLabel(row, 56, 38, rowW - 56 - 36, 18,
                           g_dpHot[i].heat, 12, 0.10, ceMuted());
        v1Long(hl, "setNumberOfLines:", 1);
        v1Long(hl, "setLineBreakMode:", 4);
        vBool(hl, "setUserInteractionEnabled:", 0);
        id_t ch = newLabel(row, rowW - 32, 20, 16, 24, "›",
                           20, 0.10, ceMuted());
        vBool(ch, "setUserInteractionEnabled:", 0);
        y += 74;
    }
    mxFinish(&g_dpPanel, y);
}
/* 副标题一行:图标包 日期·今日轮换;热闻 来源·前N条·更新时间。
   标题伞名「每日推荐」不随板块变;文案变化交叉淡化不突然换字 */
static char g_dpSubShown[420] = "";
static void dpSubSync(void) {
    char today[16]; mxToday(today, sizeof(today), NULL);
    char sub[420];
    if (g_dpView == 0)
        snprintf(sub, sizeof(sub), "%s · 今日轮换", today);
    else if (g_dpHotN > 0 && g_dpHotAt > 0) {
        char when[40]; mxFmtWhen(g_dpHotAt, when, sizeof(when));
        const char *hm = strlen(when) > 11 ? when + 11 : when;
        snprintf(sub, sizeof(sub), "%s · 前%d条 · 更新 %s",
                 g_dpHotSrc[0] ? g_dpHotSrc : "今日头条热榜",
                 g_dpHotN, hm);
    } else
        snprintf(sub, sizeof(sub), "今日头条热榜 · 前10条 · 更新中");
    if (strcmp(sub, g_dpSubShown)) {
        if (g_dpSubShown[0] && g_dpPanel.sub)
            dpCrossfade(g_dpPanel.sub, dpAnimDur());
        snprintf(g_dpSubShown, sizeof(g_dpSubShown), "%s", sub);
        mxSetSub(&g_dpPanel, sub);
    }
}
static void dpRender(void) {
    if (!mxIsMain()) { mxTickMain(3); return; }   /* 后台线程不碰布局,回主线程 */
    if (!g_dpPanel.panel) {
        dpChromeDiscard(); dpIvClear(); dpImpBtnSet(NULL);
        g_dpSubShown[0] = 0;
        return; } /* dp.crash 面板已关全局视图全释放,不留野指针 */
    if (g_dpView == 2) {   /* 容器浏览器中不重建列表,不退出原界面 */
        dpSubSync();
        dpChromeSync(0, g_dpTransGen);
        return;
    }
    int dir = g_dpAnimDir;
    /* build335 首开(未 present)不叠 dpSlowTransition 第二链:
       展开动画本身即入场,两链时长/曲线不一致=抽搐;内部切页保留 */
    int firstOpen = g_dpPanel.panel && !g_dpPanel.presented;
    if (firstOpen) { dir = 0; g_dpAnimDir = 0; }
    else if (!dir) dir = g_dpAnimDir = 2;   /* 任何重建都有过渡,不突然换内容 */
    int animated = (dir == 1 || dir == -1);
    unsigned gen = ++g_dpTransGen;   /* 连切代次守卫 */
    if (animated) dpGhostCapture();  /* 旧内容快照交叉淡出不露空帧 */
    dpIvClear(); dpImpBtnSet(NULL); /* dp.crash 重建前释放旧格/旧按钮 */
    mxClear(&g_dpPanel);
    if (g_dpPanel.scroll) vBool(g_dpPanel.scroll, "setHidden:", 0);
    dpSubSync();
    dpChromeSync(animated, gen);
    double cw = g_dpPanel.contentW, y = 2;
    if (g_dpView == 1) {
        dpRenderHot();
        dpAnimApply();
        if (animated) dpGhostFadeOut();
        return;
    }
    if (g_dpSrcSel >= 0) {
        dpSrcRenderDetail();
        dpAnimApply();
        if (animated) dpGhostFadeOut();
        return;
    }
    if (g_dpSel >= 0 && g_dpSel < DP_N) {
        dpRenderDetail(g_dpSel);
        dpAnimApply();
        if (animated) dpGhostFadeOut();
        return;
    }
    int todayIdx = dpTodayIdx();
    /* 今日推荐包摘到列表首行,卡上小标「今日推荐包 ›」;
       所有卡同高同图标尺寸,图标格按卡内宽算满8列不溢出右缘 */
    double cell = (cw - 40 - 7 * 8) / 8.0;
    double rowH = 96;
    int shown = 0;
    for (int pass = 0; pass < DP_N; pass++) {
        int idx = (todayIdx + pass) % DP_N;
        const DpPack *pack = &kDpPacks[idx];
        if (!dpMatch(pack)) continue;
        int isToday = (idx == todayIdx);
        id_t row = mxRow(&g_dpPanel, y, rowH, MX_TAG_DAILY_ROW0 + idx, pack->title);
        double rowW = cw - 8;
        /* 标题/图标并入行卡:整行一个动画单元,不各自动画不协调 */
        id_t tl = newLabel(row, 16, 8, rowW - 32 - (isToday ? 112 : 0), 24,
                           pack->title, 16, 0.36, ceInk());
        v1Long(tl, "setNumberOfLines:", 1);
        v1Long(tl, "setLineBreakMode:", 4);
        vBool(tl, "setUserInteractionEnabled:", 0);
        if (isToday) {
            id_t badge = newLabel(row, rowW - 128, 10, 112, 20,
                                  "今日推荐包 ›", 12.5, 0.38, ceAccent());
            v1Long(badge, "setTextAlignment:", 2);
            vBool(badge, "setUserInteractionEnabled:", 0);
        }
        char line[360];
        int rowSt = pack->kind == 2 ? 0
                    : dpPackState(idx, NULL, NULL, 0, NULL);
        if (g_dpImportBusy && g_dpImpIdx == idx && g_dpDlTotal > 0)
            snprintf(line, sizeof(line), "%s · 约 %d 张 · 后台下载中 %lld%%",
                     pack->author, pack->count,
                     g_dpDlGot * 100 / g_dpDlTotal);
        else if (g_dpImportBusy && g_dpImpIdx == idx)
            snprintf(line, sizeof(line), "%s · 约 %d 张 · 后台下载中",
                     pack->author, pack->count);
        else if (rowSt == 2)
            snprintf(line, sizeof(line), "%s · 约 %d 张 · 已导入",
                     pack->author, pack->count);
        else if (rowSt == 1)
            snprintf(line, sizeof(line), "%s · 约 %d 张 · 已下载",
                     pack->author, pack->count);
        else
            snprintf(line, sizeof(line), "%s · 约 %d 张",
                     pack->author, pack->count);
        id_t sl = newLabel(row, 16, 32, rowW - 32, 16, line,
                           12, 0.10, ceMuted());
        v1Long(sl, "setNumberOfLines:", 1);
        v1Long(sl, "setLineBreakMode:", 4);
        vBool(sl, "setUserInteractionEnabled:", 0);
        dpPreviewGrid(row, idx, 16, 52, 8, cell, 8, 8);
        y += rowH + 10;
        shown++;
    }
    { int srcShown = 0;
      y = dpSrcRenderRows(y, shown, &srcShown);
      shown += srcShown; }
    if (!shown)
        mxLabel(&g_dpPanel, 4, y + 16, cw - 8, 44,
                "没搜到这个图标包，换个关键词试试。", 14, 0.10,
                ceMuted(), 2);
    mxFinish(&g_dpPanel, y);
    dpAnimApply();
    if (animated) dpGhostFadeOut();
}
static void dpShow(void) {
    if (!g_dpImportBusy) { g_dpSel = -1; g_dpSrcSel = -1; g_dpStatus[0] = 0; g_dpQuery[0] = 0; }
    g_dpView = 0; g_dpHotSel = -1; dpWebTeardown();
    dpChromeDiscard(); dpIvClear(); dpImpBtnSet(NULL);
    g_dpSubShown[0] = 0;
    g_dpAnimDir = 2; /* dp.crash 重开先释放旧铬件/搜索框/预览格 */
    /* 重开回列表看今日推荐,不停在上次详情;下载中保留详情与进度 */
    int opened = mxOpen(&g_dpPanel, "每日推荐", "刷新",
                        MX_TAG_DAILY_CLOSE, MX_TAG_DAILY_REFRESH, 9);
    if (opened < 0) { dbNote("面板打不开，稍后再试"); return; }
    storeEnsureOpen();
    if (storeReady() && !g_dpLastImp[0]) {
        long len = 0;
        char *txt = storeKvGet("daily_pack", "last_import", &len);
        if (txt) {
            snprintf(g_dpLastImp, sizeof(g_dpLastImp), "%s", txt);
            free(txt);
        }
    }
    bgReconcile();
    dpRender();
    mxPresent(&g_dpPanel);   /* build335 内容建完才展开 */
    dpEnsurePreviews(-1);
}

/* ---------- 下载管理 ----------
   记录存 SQLite KV(ns=muse_downloads),文件在 Documents/muse-downloads。
   完成/失败/取消由下载链钩子写入;目录里已有但无记录的文件也列出
   (状态标已完成),记录在但文件没了标文件已不在,不假装还在。 */
#define DL_REC_MAX 100
#define DL_LIST_MAX 100   /* 行 tag 24110+i 不与快捷短语段重叠 */
typedef struct {
    char name[200]; char file[200]; long long size; long long when;
    int status;   /* 0已完成 1失败 2已取消 */
    char detail[300];
    char url[1024];   /* 3.0 原始下载链接,重下载用;旧记录为空 */
    int kind;         /* 3.0 附件种类 1图 2文件 3视频 */
} DlRec;
static MxPanel g_dlPanel;
static int g_dlShown340 = 30; /* build340 弹窗内分页窗,防100玻璃行同步建卡死 */
static DlRec g_dlRecs[DL_REC_MAX]; static int g_dlRecN, g_dlRecLoaded;
static int g_dlRecTrimmed; /* 落盘超上限/坏状态被修剪,下次保存回写收敛 */
typedef struct { DlRec rec; int exists; int fromDir; } DlItem;
static DlItem g_dlItems[DL_LIST_MAX]; static int g_dlItemN;
/* build239 长按选中删除:长按行进多选并选中该行,点行勾选/取消;
   选中态按条目身份(name/file/when/status/fromDir)跨 dlBuildList
   重排保留,不按下标硬套(下载进度刷新/排序变化不串选)。
   下载中(status=3)不可选,防删正在写的文件。 */
static int g_dlSelMode;
static unsigned char g_dlSel[DL_LIST_MAX];
static DlItem g_dlSelSnap[DL_LIST_MAX]; static int g_dlSelSnapN;
static int g_dlLongSuppressIdx = -1;
static double g_dlLongSuppressUntil;
static void dlRender(void);
static void dlDeleteSelected(void);
static void dlDeleteAll(void);
static int dlSameItem(const DlItem *a, const DlItem *b) {
    return a && b && a->rec.status == b->rec.status &&
           a->rec.when == b->rec.when && a->fromDir == b->fromDir &&
           !strcmp(a->rec.name, b->rec.name) &&
           !strcmp(a->rec.file, b->rec.file);
}
static int dlSelCount(void) {
    int n = 0;
    for (int i = 0; i < g_dlItemN; i++) if (g_dlSel[i]) n++;
    return n;
}
static int dlSelectableCount(void) {
    int n = 0;
    for (int i = 0; i < g_dlItemN; i++)
        if (g_dlItems[i].rec.status != 3) n++;
    return n;
}
static void dlSelReset(void) {
    g_dlSelMode = 0;
    memset(g_dlSel, 0, sizeof(g_dlSel));
    g_dlSelSnapN = 0;
}
/* dlBuildList 前快照已选条目,重建后按身份回填勾选 */
static void dlSelSnapshot(void) {
    g_dlSelSnapN = 0;
    if (!g_dlSelMode) return;
    for (int i = 0; i < g_dlItemN && g_dlSelSnapN < DL_LIST_MAX; i++)
        if (g_dlSel[i] && g_dlItems[i].rec.status != 3)
            g_dlSelSnap[g_dlSelSnapN++] = g_dlItems[i];
}
static void dlSelRestore(void) {
    memset(g_dlSel, 0, sizeof(g_dlSel));
    if (!g_dlSelMode) { g_dlSelSnapN = 0; return; }
    unsigned char used[DL_LIST_MAX];
    memset(used, 0, sizeof(used));
    for (int i = 0; i < g_dlItemN; i++) {
        if (g_dlItems[i].rec.status == 3) continue;
        for (int k = 0; k < g_dlSelSnapN; k++) {
            if (used[k]) continue;
            if (dlSameItem(&g_dlItems[i], &g_dlSelSnap[k])) {
                g_dlSel[i] = 1; used[k] = 1; break;
            }
        }
    }
    g_dlSelSnapN = 0;
}
static void dlAttachRowLong(id_t row) {
    if (!row || !g_actionTarget ||
        !respondsTo(g_actionTarget, "doDlRowLong:") ||
        !K("UILongPressGestureRecognizer")) return;
    id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
    lp = lp ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        lp, S("initWithTarget:action:"), g_actionTarget,
        S("doDlRowLong:")) : NULL;
    if (!lp) return;
    mD(lp, "setMinimumPressDuration:", 0.45);
    vBool(lp, "setCancelsTouchesInView:", 1);   /* 长按进多选不误触点行菜单 */
    v1(row, "addGestureRecognizer:", lp);
    v0(lp, "release");   /* addGestureRecognizer 已持有 */
}
static void dlPanRenderCard(double *yInOut);
static void dlDirRenderCard(double *yInOut);   /* 存储路径设置卡 */
static void dlDirPickTap(void);
static void dlDirResetTap(void);
static void dlPanParseTap(void);
static void dlPanPasteTap(void);
/* dlDir() 在 03b:存储路径设置指定文件夹优先,失效回落 muse-downloads */
/* build335 返回落盘结果:删记录保存失败必须明示,不假成功后重启复活 */
static int dlRecSave(void) {
    storeEnsureOpen();
    if (!storeReady()) return 0;
    id_t arr = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < g_dlRecN; i++) {
        DlRec *r = &g_dlRecs[i];
        id_t d = m0(K("NSMutableDictionary"), "dictionary");
        m2(d, "setObject:forKey:", ns(r->name), ns("name"));
        m2(d, "setObject:forKey:", ns(r->file), ns("file"));
        m2(d, "setObject:forKey:",
           mLong(K("NSNumber"), "numberWithLong:", (long)r->size), ns("size"));
        m2(d, "setObject:forKey:",
           mLong(K("NSNumber"), "numberWithLong:", (long)r->when), ns("when"));
        m2(d, "setObject:forKey:",
           mLong(K("NSNumber"), "numberWithLong:", (long)r->status),
           ns("status"));
        m2(d, "setObject:forKey:", ns(r->detail), ns("detail"));
        m2(d, "setObject:forKey:", ns(r->url), ns("url"));
        m2(d, "setObject:forKey:",
           mLong(K("NSNumber"), "numberWithLong:", (long)r->kind), ns("kind"));
        v1(arr, "addObject:", d);
    }
    id_t data = m3(K("NSJSONSerialization"),
                   "dataWithJSONObject:options:error:", arr, NULL, NULL);
    if (!data) return 0;
    if (ids_kv_set(g_store, "muse_downloads", "records",
                   (const void *)m0(data, "bytes"),
                   (unsigned long)lengthOf(data)) != 0)
        return 0;
    g_dlRecTrimmed = 0;
    return 1;
}
static void dlRecLoad(void) {
    if (g_dlRecLoaded) return;
    g_dlRecLoaded = 1;
    storeEnsureOpen();
    if (!storeReady()) return;
    long len = 0;
    char *txt = storeKvGet("muse_downloads", "records", &len);
    if (!txt) return;
    id_t arr = storeJsonParseBytes(txt, len, 0);
    free(txt);
    if (!arr || !isKindOf(arr, "NSArray")) return;
    for (unsigned long i = 0; i < countOf(arr) && g_dlRecN < DL_REC_MAX; i++) {
        id_t d = atIndex(arr, i);
        if (!d || !isKindOf(d, "NSDictionary")) continue;
        DlRec *r = &g_dlRecs[g_dlRecN];
        memset(r, 0, sizeof(*r));
        snprintf(r->name, sizeof(r->name), "%s",
                 utf8(m1(d, "objectForKey:", ns("name"))));
        snprintf(r->file, sizeof(r->file), "%s",
                 utf8(m1(d, "objectForKey:", ns("file"))));
        /* build335 路径口径:记录file只认下载目录顶层文件名。旧记录若存
           绝对/相对路径(沙盒迁移后容器UUID已变),只取basename再按当前
           dlDir/默认目录定位;否则拼dir/绝对路径恒不存在,列表误报文件
           已不在、删除校验也假通过。归一化后下次保存回写收敛。 */
        { const char *bn = strrchr(r->file, '/');
          if (bn && bn[1]) memmove(r->file, bn + 1, strlen(bn + 1) + 1);
          else if (bn) r->file[0] = 0; }
        if (!r->name[0] && !r->file[0]) continue;
        if (!r->name[0]) snprintf(r->name, sizeof(r->name), "%s", r->file);
        { id_t v;
          v = m1(d, "objectForKey:", ns("size"));
          r->size = (v && respondsTo(v, "longValue"))
                        ? (long long)mLL(v, "longValue") : 0;
          v = m1(d, "objectForKey:", ns("when"));
          r->when = (v && respondsTo(v, "longValue"))
                        ? (long long)mLL(v, "longValue") : 0;
          v = m1(d, "objectForKey:", ns("status"));
          r->status = (v && respondsTo(v, "longValue"))
                          ? (int)mLL(v, "longValue") : 0; }
        snprintf(r->detail, sizeof(r->detail), "%s",
                 utf8(m1(d, "objectForKey:", ns("detail"))));
        snprintf(r->url, sizeof(r->url), "%s",
                 utf8(m1(d, "objectForKey:", ns("url"))));
        { id_t v = m1(d, "objectForKey:", ns("kind"));
          r->kind = (v && respondsTo(v, "longValue"))
                        ? (int)mLL(v, "longValue") : 0; }
        /* 状态只认 0完成/1失败/2取消/4已导入;3是内存下载中,落盘出现即坏数据按失败;
           size/when 负数钳0,防坏记录污染列表与清理判定 */
        if (r->status != 0 && r->status != 1 && r->status != 2 &&
            r->status != 4) { r->status = 1; g_dlRecTrimmed = 1; }
        if (r->size < 0) { r->size = 0; g_dlRecTrimmed = 1; }
        if (r->when < 0) { r->when = 0; g_dlRecTrimmed = 1; }
        g_dlRecN++;
    }
    if (countOf(arr) > (unsigned long)g_dlRecN &&
        g_dlRecN >= DL_REC_MAX) g_dlRecTrimmed = 1; /* 超上限截断,回写收敛 */
}
static void dlRecAddMain(const char *name, const char *file, long long size,
                         int status, const char *detail) {
    /* build335 写入同口径:file只存顶层文件名,不存绝对/相对路径 */
    char fileBuf[200];
    snprintf(fileBuf, sizeof(fileBuf), "%s", file ? file : "");
    { const char *bn = strrchr(fileBuf, '/');
      if (bn && bn[1]) memmove(fileBuf, bn + 1, strlen(bn + 1) + 1);
      else if (bn) fileBuf[0] = 0; }
    file = fileBuf;
    dlRecLoad();
    /* 同文件完成记录/同名失败记录只留最新一条,不堆重复 */
    for (int i = 0; i < g_dlRecN; i++) {
        int same = (status == 0 && file && file[0] &&
                    !strcmp(g_dlRecs[i].file, file)) ||
                   /* 失败/取消只互顶;4已导入只被同名4顶,不被失败记录吞掉
                      (与 dlClearFailed 保留4口径一致) */
                   ((((status == 1 || status == 2) &&
                     (g_dlRecs[i].status == 1 || g_dlRecs[i].status == 2)) ||
                    (status == 4 && g_dlRecs[i].status == 4)) &&
                    name && !strcmp(g_dlRecs[i].name, name));
        if (same) {
            memmove(&g_dlRecs[i], &g_dlRecs[i + 1],
                    sizeof(DlRec) * (size_t)(g_dlRecN - i - 1));
            g_dlRecN--; i--;
        }
    }
    while (g_dlRecN >= DL_REC_MAX) {
        /* 上限淘汰与清理口径一致:先最旧失败/取消,再最旧完成,已导入最后动;
           原直接截尾会把最旧已导入标记静默丢掉 */
        int victim = -1;
        for (int pass = 0; pass < 3 && victim < 0; pass++)
            for (int i = g_dlRecN - 1; i >= 0; i--) {
                int st = g_dlRecs[i].status;
                if ((pass == 0 && (st == 1 || st == 2)) ||
                    (pass == 1 && st == 0) || pass == 2) { victim = i; break; }
            }
        if (victim < 0) break;
        memmove(&g_dlRecs[victim], &g_dlRecs[victim + 1],
                sizeof(DlRec) * (size_t)(g_dlRecN - victim - 1));
        g_dlRecN--;
    }
    memmove(&g_dlRecs[1], &g_dlRecs[0], sizeof(DlRec) * (size_t)g_dlRecN);
    DlRec *r = &g_dlRecs[0];
    memset(r, 0, sizeof(*r));
    snprintf(r->name, sizeof(r->name), "%s", name && name[0] ? name : "附件");
    snprintf(r->file, sizeof(r->file), "%s", file ? file : "");
    r->size = size; r->when = (long long)time(NULL); r->status = status;
    snprintf(r->detail, sizeof(r->detail), "%s", detail ? detail : "");
    if (status == 0 && g_dbDlUrl[0]) {   /* 3.0 重下载链接/种类随记录 */
        snprintf(r->url, sizeof(r->url), "%s", g_dbDlUrl);
        r->kind = g_dbDlKind;
    }
    g_dlRecN++;
    dlRecSave();
    crumbLog("下载管理记录 name=%s status=%d size=%lld", r->name, status, size);
    if (g_dlPanel.panel) dlRender();
}
static void dlRecAdd(const char *name, const char *file, long long size,
                     int status, const char *detail) {
    if (mxIsMain()) { dlRecAddMain(name, file, size, status, detail); return; }
    /* 后台回调统一切主线程,防g_dlRecs/dlRender跨线程竞态 */
    char *nc = dbDup(name ? name : ""), *fc = dbDup(file ? file : "");
    char *dc = dbDup(detail ? detail : "");
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (!mq) { free(nc); free(fc); free(dc); return; }
    ((void (*)(id_t, SEL_T, void (^)(void)))objc_msgSend)(
        mq, S("addOperationWithBlock:"), _Block_copy(^{
            dlRecAddMain(nc, fc, size, status, dc);
            free(nc); free(fc); free(dc);
        }));
}
/* 下载链钩子(24 dbDlFail/dbDlCancel、35 dbDlFinishAsk 调用) */
static void dlRecOnDone(const char *path, const char *name) {
    if (!path || !path[0]) return;
    const char *bn = strrchr(path, '/');
    bn = bn ? bn + 1 : path;
    dlRecAdd(name && name[0] ? name : bn, bn, dbFileSize(path), 0, "");
}
static void dlRecOnFail(const char *name, const char *detail) {
    dlRecAdd(name, "", 0, 1, detail);
}
static void dlRecOnCancel(const char *name) {
    dlRecAdd(name, "", 0, 2, "用户取消");
}
static long long dlFileMtime(const char *path) {
    id_t attrs = m2(filesDefaultManager(),
                    "attributesOfItemAtPath:error:", ns(path), NULL);
    id_t dateObj = attrs ? m1(attrs, "objectForKey:",
                              ns("NSFileModificationDate")) : NULL;
    if (!dateObj || !respondsTo(dateObj, "timeIntervalSince1970")) return 0;
    return (long long)mDouble(dateObj, "timeIntervalSince1970");
}
static void dlBuildList(void) {
    dlRecLoad();
    g_dlItemN = 0;
    /* 每日推荐/APK 下载中实时行(02:49:下载中下载管理显无记录) */
    if (g_dpImportBusy && g_dpImpIdx >= 0 && g_dpImpIdx < DP_N) {
        DlItem *it = &g_dlItems[g_dlItemN];
        memset(it, 0, sizeof(*it));
        snprintf(it->rec.name, sizeof(it->rec.name), "%s",
                 kDpPacks[g_dpImpIdx].title);
        it->rec.size = g_dpDlGot;
        it->rec.when = (long long)time(NULL);
        it->rec.status = 3;   /* 下载中(仅内存,不落盘) */
        snprintf(it->rec.detail, sizeof(it->rec.detail), "%s",
                 g_dpDlPhase[0] ? g_dpDlPhase : "每日推荐图标包");
        it->exists = 1;
        g_dlItemN++;
    }
    if (g_dlPanBusy && !g_dpImportBusy) {
        /* 网盘后台下载实时行:百分比与状态行同口径 */
        DlItem *it = &g_dlItems[g_dlItemN];
        memset(it, 0, sizeof(*it));
        snprintf(it->rec.name, sizeof(it->rec.name), "%s",
                 g_bgPanName[0] ? g_bgPanName : "网盘文件");
        it->rec.size = g_bgPanGot;
        it->rec.when = (long long)time(NULL);
        it->rec.status = 3;
        snprintf(it->rec.detail, sizeof(it->rec.detail), "%s",
                 g_dlPanStatus[0] ? g_dlPanStatus : "网盘直链后台下载");
        it->exists = 1;
        g_dlItemN++;
    }
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    for (int i = 0; i < g_dlRecN && g_dlItemN < DL_LIST_MAX; i++) {
        DlItem *it = &g_dlItems[g_dlItemN];
        memset(it, 0, sizeof(*it));
        it->rec = g_dlRecs[i];
        if (it->rec.file[0]) {
            char p[MAX_PATH];
            dlFilePath(it->rec.file, p, sizeof(p));
            /* build335 空文件也算存在(fileOk要求非空会误报文件已不在);
               真目录不算文件。dlPathIsDir是03b真判目录(NSFileManager
               isDirectory),dirExists只是access存在判定不能判目录。 */
            it->exists = access(p, F_OK) == 0 && !dlPathIsDir(p);
            if (it->exists) {
                long long sz = dbFileSize(p);
                if (sz >= 0) it->rec.size = sz;
            }
        }
        g_dlItemN++;
    }
    /* 目录已有文件补列(旧版下载/手动放进来的),不与记录重复。
       build335 当前存储路径+默认目录都扫:换过路径后默认目录旧副本
       也列出计数真实,一键删除同扫两处不留隐形残留。 */
    char defDir[MAX_PATH]; dlDefaultDir(defDir, sizeof(defDir));
    for (int pass = 0; pass < 2; pass++) {
    const char *scanDir = pass == 0 ? dir : defDir;
    if (pass == 1 && (!defDir[0] || !strcmp(defDir, dir))) break;
    id_t list = m2(filesDefaultManager(),
                   "contentsOfDirectoryAtPath:error:", ns(scanDir), NULL);
    for (unsigned long i = 0; list && i < countOf(list) &&
         g_dlItemN < DL_LIST_MAX; i++) {
        const char *nm = utf8(atIndex(list, i));
        if (!nm[0] || nm[0] == '.' || !strcmp(nm, "下载说明.txt")) continue;
        char p[MAX_PATH];
        snprintf(p, sizeof(p), "%s/%s", scanDir, nm);
        /* build335 根因:dirExists=access(F_OK)存在即真,拿它判目录会把
           每个真实文件都当目录跳过(目录补列永不出现);改真判目录 */
        if (dlPathIsDir(p)) continue;
        int dup = 0;
        for (int k = 0; k < g_dlItemN; k++)
            if (!strcmp(g_dlItems[k].rec.file, nm)) { dup = 1; break; }
        if (dup) continue;
        DlItem *it = &g_dlItems[g_dlItemN];
        memset(it, 0, sizeof(*it));
        snprintf(it->rec.name, sizeof(it->rec.name), "%s", nm);
        snprintf(it->rec.file, sizeof(it->rec.file), "%s", nm);
        it->rec.size = dbFileSize(p);
        it->rec.when = dlFileMtime(p);
        it->rec.status = 0;
        it->exists = 1; it->fromDir = 1;
        g_dlItemN++;
    }
    }
    /* build335 无扩展名占位名(image等)按魔数定类:kind未记/目录补列
       的图视频不落文件类显名字,只读文件头12字节,每条一次 */
    for (int i = 0; i < g_dlItemN; i++) {
        DlItem *it = &g_dlItems[i];
        if (it->rec.kind != 0 || it->rec.status == 3 ||
            !it->exists || !it->rec.file[0]) continue;
        const char *nm = it->rec.file;
        if (extIs(nm, "png") || extIs(nm, "jpg") || extIs(nm, "jpeg") ||
            extIs(nm, "webp") || extIs(nm, "gif") || extIs(nm, "heic") ||
            extIs(nm, "heif") || extIs(nm, "bmp") || extIs(nm, "mp4") ||
            extIs(nm, "mov") || extIs(nm, "m4v") || extIs(nm, "mkv") ||
            extIs(nm, "zip") || extIs(nm, "apk")) continue;
        char p[MAX_PATH]; dlFilePath(nm, p, sizeof(p));
        FILE *fp = fopen(p, "rb");
        if (!fp) continue;
        unsigned char mg[12] = {0};
        size_t mgN = fread(mg, 1, sizeof(mg), fp);
        fclose(fp);
        if ((mgN >= 3 && mg[0] == 0xFF && mg[1] == 0xD8 && mg[2] == 0xFF) ||
            (mgN >= 8 && !memcmp(mg, "\x89PNG\r\n\x1a\n", 8)) ||
            (mgN >= 6 && (!memcmp(mg, "GIF87a", 6) ||
                          !memcmp(mg, "GIF89a", 6))) ||
            (mgN >= 12 && !memcmp(mg, "RIFF", 4) &&
             !memcmp(mg + 8, "WEBP", 4)) ||
            (mgN >= 2 && mg[0] == 'B' && mg[1] == 'M') ||
            (mgN >= 12 && !memcmp(mg + 4, "ftyp", 4) &&
             (!memcmp(mg + 8, "heic", 4) || !memcmp(mg + 8, "heix", 4) ||
              !memcmp(mg + 8, "mif1", 4) || !memcmp(mg + 8, "avif", 4))))
            it->rec.kind = 1;
        else if ((mgN >= 12 && !memcmp(mg + 4, "ftyp", 4)) ||
                 (mgN >= 4 && mg[0] == 0x1A && mg[1] == 0x45 &&
                  mg[2] == 0xDF && mg[3] == 0xA3))
            it->rec.kind = 3;
    }
    /* 按时间倒序(插入排序,条数小) */
    for (int i = 1; i < g_dlItemN; i++) {
        DlItem tmp = g_dlItems[i];
        int j = i - 1;
        while (j >= 0 && g_dlItems[j].rec.when < tmp.rec.when) {
            g_dlItems[j + 1] = g_dlItems[j]; j--;
        }
        g_dlItems[j + 1] = tmp;
    }
}
static const char *dlStatusText(DlItem *it) {
    if (it->rec.status == 1) return "失败";
    if (it->rec.status == 2) return "已取消";
    if (it->rec.status == 3) return "下载中";
    if (it->rec.status == 4) return "已导入";
    return it->exists ? "已下载" : "文件已不在";
}
/* build239 删除工具栏:非多选显长按提示+一键删除;
   多选显全选/删除选中(N)/取消,空选删除钮变淡且点按明示先选 */
/* 下载管理分类(2026-12-29):全部/图片/视频/图标包/文件容器收纳;
   图片视频只显缩略图不显名字(image同名无意义),点开走现有
   dlOpenFile预览形态动画不变;文件/图标包保留名字。
   缩略图后台2并发解码/抽帧,主线程分批贴图,分类切换不卡。 */
static int g_dlCat;   /* 0全部 1图片 2视频 3图标包 4文件 */
static int dlItemCat(DlItem *it) {
    /* build335 file与name扩展名都看(file=image无扩展名但name带.jpg
       时仍归图片);无扩展名靠dlBuildList魔数嗅探填kind */
    const char *nm = it->rec.file[0] ? it->rec.file : it->rec.name;
    const char *an = it->rec.name;
    if (it->rec.kind == 1 || extIs(nm, "png") || extIs(nm, "jpg") ||
        extIs(nm, "jpeg") || extIs(nm, "webp") || extIs(nm, "gif") ||
        extIs(nm, "heic") || extIs(nm, "heif") || extIs(nm, "bmp") ||
        extIs(an, "png") || extIs(an, "jpg") || extIs(an, "jpeg") ||
        extIs(an, "webp") || extIs(an, "gif") || extIs(an, "heic") ||
        extIs(an, "heif") || extIs(an, "bmp"))
        return 1;
    if (it->rec.kind == 3 || extIs(nm, "mp4") || extIs(nm, "mov") ||
        extIs(nm, "m4v") || extIs(nm, "mkv") ||
        extIs(an, "mp4") || extIs(an, "mov") || extIs(an, "m4v") ||
        extIs(an, "mkv"))
        return 2;
    if (it->rec.status == 4 || extIs(nm, "zip") || extIs(nm, "apk") ||
        extIs(an, "zip") || extIs(an, "apk") ||
        strstr(it->rec.detail, "每日推荐") ||
        strstr(it->rec.detail, "图标包"))
        return 3;
    return 4;
}
#define DL_IV_MAX 100
static id_t g_dlIv[DL_IV_MAX];
static char g_dlIvPath[DL_IV_MAX][MAX_PATH];
static double g_dlIvCell[DL_IV_MAX];
static int g_dlIvKind[DL_IV_MAX], g_dlIvN, g_dlIvGen;
static void dlIvClear(void) {
    g_dlIvGen++;
    for (int i = 0; i < g_dlIvN; i++)
        if (g_dlIv[i]) { v0(g_dlIv[i], "release"); g_dlIv[i] = NULL; }
    g_dlIvN = 0;
}
typedef struct { char path[MAX_PATH]; int kind, gen, slot; } DlThumbJob;
static DlThumbJob g_dlThumbJobs[DL_IV_MAX];
static int g_dlThumbJobN, g_dlThumbNext, g_dlThumbBusy;
static id_t g_dlThumbDone[DL_IV_MAX];
static int g_dlThumbDoneSlot[DL_IV_MAX], g_dlThumbDoneGen[DL_IV_MAX];
static int g_dlThumbDoneN;
static volatile int g_dlThumbLock;
static void dlThumbLock(void){while(__sync_lock_test_and_set(&g_dlThumbLock,1))usleep(200);}
static void dlThumbUnlock(void){__sync_lock_release(&g_dlThumbLock);}
static id_t dlVideoThumb(const char *path) {
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
    id_t assetCls = K("AVURLAsset"), genCls = K("AVAssetImageGenerator");
    if (!assetCls || !genCls) return NULL;
    id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(path));
    id_t asset = url ? m2(assetCls, "URLAssetWithURL:options:", url, NULL) : NULL;
    id_t gen = asset ? m1(genCls, "assetImageGeneratorWithAsset:", asset) : NULL;
    if (!gen) return NULL;
    if (respondsTo(gen, "setAppliesPreferredTrackTransform:"))
        vBool(gen, "setAppliesPreferredTrackTransform:", 1);
    if (respondsTo(gen, "setMaximumSize:"))
        vSize(gen, "setMaximumSize:", (CGSize_t){360, 360});
    CeCMTime t = { 600, 600, 1, 0 };
    void *cg = ((void *(*)(id_t, SEL_T, CeCMTime, void *, void *))objc_msgSend)(
        gen, S("copyCGImageAtTime:actualTime:error:"), t, NULL, NULL);
    if (!cg) return NULL;
    id_t img = ((id_t (*)(id_t, SEL_T, void *, double, long))objc_msgSend)(
        K("UIImage"), S("imageWithCGImage:scale:orientation:"), cg, 2.0, 0L);
    void *cf = dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", 2);
    void (*rel)(void *) = cf ? (void (*)(void *))dlsym(cf, "CFRelease") : NULL;
    if (rel) rel(cg);
    return img;
}
static void *dlThumbWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        dlThumbLock();
        if (g_dlThumbNext >= g_dlThumbJobN) { dlThumbUnlock(); break; }
        DlThumbJob job = g_dlThumbJobs[g_dlThumbNext++];
        dlThumbUnlock();
        id_t img = (job.kind == 2)
            ? dlVideoThumb(job.path)
            : m1(K("UIImage"), "imageWithContentsOfFile:", ns(job.path));
        if (img) v0(img, "retain");
        dlThumbLock();
        if (img && g_dlThumbDoneN < DL_IV_MAX) {
            g_dlThumbDone[g_dlThumbDoneN] = img;
            g_dlThumbDoneSlot[g_dlThumbDoneN] = job.slot;
            g_dlThumbDoneGen[g_dlThumbDoneN] = job.gen;
            g_dlThumbDoneN++;
        } else if (img) v0(img, "release");
        dlThumbUnlock();
        mxTickMain(11);
    }
    if (pool) v0(pool, "drain");
    return NULL;
}
static void *dlThumbCoord(void *arg) {
    (void)arg;
    unsigned long th[2]; int started = 0;
    for (int i = 0; i < 2; i++)
        if (pthread_create(&th[i], NULL, dlThumbWorker, NULL) == 0)
            started++;
    if (!started) dlThumbWorker(NULL);
    else for (int i = 0; i < started; i++) pthread_join(th[i], NULL);
    g_dlThumbBusy = 0;
    return NULL;
}
static void dlThumbFillMain(void) {
    int filled = 0;
    dlThumbLock();
    while (g_dlThumbDoneN > 0 && filled < 6) {
        id_t img = g_dlThumbDone[0];
        int slot = g_dlThumbDoneSlot[0], gen = g_dlThumbDoneGen[0];
        memmove(&g_dlThumbDone[0], &g_dlThumbDone[1],
                sizeof(id_t) * (size_t)(g_dlThumbDoneN - 1));
        memmove(&g_dlThumbDoneSlot[0], &g_dlThumbDoneSlot[1],
                sizeof(int) * (size_t)(g_dlThumbDoneN - 1));
        memmove(&g_dlThumbDoneGen[0], &g_dlThumbDoneGen[1],
                sizeof(int) * (size_t)(g_dlThumbDoneN - 1));
        g_dlThumbDoneN--;
        dlThumbUnlock();
        if (gen == g_dlIvGen && slot >= 0 && slot < g_dlIvN &&
            g_dlIv[slot] && m0(g_dlIv[slot], "superview")) {
            id_t th = roundedThumb(g_dlIvPath[slot], img,
                                   g_dlIvCell[slot], 12.0);
            if (th) v1(g_dlIv[slot], "setImage:", th);
            filled++;
        }
        if (img) v0(img, "release");
        dlThumbLock();
    }
    int more = g_dlThumbDoneN > 0;
    dlThumbUnlock();
    if (more) mxTickMain(11);
}
static void dlThumbQueue(void) {
    dlThumbLock();
    g_dlThumbJobN = 0; g_dlThumbNext = 0;
    for (int i = 0; i < g_dlIvN; i++) {
        if (!g_dlIv[i] || m0(g_dlIv[i], "image")) continue;
        DlThumbJob *j = &g_dlThumbJobs[g_dlThumbJobN++];
        snprintf(j->path, sizeof(j->path), "%s", g_dlIvPath[i]);
        j->kind = g_dlIvKind[i]; j->gen = g_dlIvGen; j->slot = i;
    }
    int n = g_dlThumbJobN;
    dlThumbUnlock();
    if (!n || g_dlThumbBusy) return;
    g_dlThumbBusy = 1;
    unsigned long th = 0;
    if (pthread_create(&th, NULL, dlThumbCoord, NULL) == 0)
        pthread_detach(th);
    else g_dlThumbBusy = 0;
}
static void dlRenderDeleteBar(double *yInOut) {
    if (g_dlItemN <= 0) return;
    double cw = g_dlPanel.contentW, y = *yInOut;
    if (!g_dlSelMode) {
        mxLabel(&g_dlPanel, 20, y + 8, cw - 148, 20,
                "长按文件可选中，多选后删除", 12.5, 0.08, ceMuted(), 1);
        id_t all = btnDanger("一键删除", RECT(cw - 112, y, 108, CE_BTN_H),
                             CE_BTN_FS);
        dbConvRadius(all);
        v1(all, "setAccessibilityLabel:",
           ns("一键删除全部下载文件和记录"));
        newTap(all, "doMuse:", MX_TAG_DL_DELETE_ALL);
        v1(g_dlPanel.content, "addSubview:", all);
        *yInOut = y + 46;
        return;
    }
    int sel = dlSelCount(), selectable = dlSelectableCount();
    double gap = 8, x = 4;   /* build335 同心 inset12(scroll x8+内x4) */
    double wAll = 92, wCancel = 64;
    double wDel = cw - 8 - wAll - wCancel - gap * 2;
    if (wDel < 110) wDel = 110;
    id_t allBtn = btnGhost(sel > 0 && sel >= selectable ? "取消全选" : "全选",
                           RECT(x, y, wAll, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(allBtn);
    newTap(allBtn, "doMuse:", MX_TAG_DL_SEL_ALL);
    v1(g_dlPanel.content, "addSubview:", allBtn);
    x += wAll + gap;
    char delTitle[48];
    snprintf(delTitle, sizeof(delTitle), "删除选中（%d）", sel);
    id_t delBtn = btnDanger(delTitle, RECT(x, y, wDel, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(delBtn);
    if (sel <= 0 && respondsTo(delBtn, "setAlpha:"))
        ((void (*)(id_t, SEL_T, double))objc_msgSend)(delBtn, S("setAlpha:"),
                                                      0.45);
    newTap(delBtn, "doMuse:", MX_TAG_DL_SEL_DELETE);
    v1(g_dlPanel.content, "addSubview:", delBtn);
    x += wDel + gap;
    id_t cancel = btnGhost("取消", RECT(x, y, wCancel, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(cancel);
    newTap(cancel, "doMuse:", MX_TAG_DL_SEL_CANCEL);
    v1(g_dlPanel.content, "addSubview:", cancel);
    *yInOut = y + 46;
}
static void dlRender(void) {
    if (!mxIsMain()) { mxTickMain(4); return; }
    if (!g_dlPanel.panel) return;
    dlSelSnapshot();
    dlBuildList();
    dlSelRestore();
    if (g_dlItemN == 0) dlSelReset();
    int done = 0, fail = 0;
    long long total = 0;
    int catN[5] = {0, 0, 0, 0, 0};
    for (int i = 0; i < g_dlItemN; i++) {
        catN[0]++; catN[dlItemCat(&g_dlItems[i])]++;
        if ((g_dlItems[i].rec.status == 0 && g_dlItems[i].exists) ||
            g_dlItems[i].rec.status == 4) {
            done++; total += g_dlItems[i].rec.size > 0
                                 ? g_dlItems[i].rec.size : 0;
        } else if (g_dlItems[i].rec.status == 1 ||
                   g_dlItems[i].rec.status == 2) fail++;
    }
    char tot[40]; dbFmtSize((unsigned long long)total, tot, sizeof(tot));
    char sub[640];
    if (g_dlSelMode)
        snprintf(sub, sizeof(sub),
                 "多选删除 · 已选 %d 项 · 点按勾选/取消 · 下载中的不能选",
                 dlSelCount());
    else
        snprintf(sub, sizeof(sub),
                 "全部助手共用 · 已下载 %d 个（%s）· 失败/取消 %d 条",
                 done, tot, fail);
    mxSetSub(&g_dlPanel, sub);
    if (g_dlPanel.headBtn)
        vBool(g_dlPanel.headBtn, "setHidden:",
              (!g_dlSelMode && fail > 0) ? 0 : 1);
    dlIvClear();
    mxClear(&g_dlPanel);
    double cw = g_dlPanel.contentW, y = 6;
    dlDirRenderCard(&y);
    dlPanRenderCard(&y);
    /* 分类容器:全部/图片/视频/图标包/文件,带计数,切换只重排本页 */
    {
        static const char *catNames[5] =
            { "全部", "图片", "视频", "图标包", "文件" };
        double gap = 6, bw = (cw - 8 - gap * 4) / 5.0;
        for (int c = 0; c < 5; c++) {
            char t[40];
            snprintf(t, sizeof(t), "%s %d", catNames[c], catN[c]);
            id_t b = (c == g_dlCat)
                ? btnPrimary(t, RECT(4 + c * (bw + gap), y, bw, 36), 13)
                : btnGhost(t, RECT(4 + c * (bw + gap), y, bw, 36), 13);
            dbConvRadius(b);
            v1(b, "setAccessibilityLabel:", ns(t));
            newTap(b, "doMuse:", MX_TAG_DL_CAT0 + c);
            v1(g_dlPanel.content, "addSubview:", b);
        }
        y += 44;
    }
    dlRenderDeleteBar(&y);
    int shown = 0;
    for (int i = 0; i < g_dlItemN; i++)
        if (g_dlCat == 0 || dlItemCat(&g_dlItems[i]) == g_dlCat) shown++;
    if (shown == 0) {
        mxLabel(&g_dlPanel, 20, y + 10, cw - 40, 64,
                g_dlItemN == 0
                    ? "还没有下载记录。在任意助手对话里点附件下载后，"
                      "文件会出现在这里，可以打开、分享、删除或重新下载。"
                    : "这个分类下还没有下载文件，换个分类看看。",
                14, 0.08, ceMuted(), 0);
        mxFinish(&g_dlPanel, y + 90);
        return;
    }
    if (g_dlCat == 1 || g_dlCat == 2) {
        /* 图片/视频:只预览缩略图不显名字,点开展开现有预览 */
        int cols = 4;
        double gap = 8, cell = (cw - 8 - gap * (cols - 1)) / cols;
        int pos = 0;
        for (int i = 0; i < g_dlItemN; i++) {
            DlItem *it = &g_dlItems[i];
            if (dlItemCat(it) != g_dlCat) continue;
            if (pos >= g_dlShown340) break; /* build340 分页窗 */
            double tx = 4 + (pos % cols) * (cell + gap);
            double ty = y + (pos / cols) * (cell + gap);
            pos++;
            char a11y[300];
            /* build335 图片/视频不显名字(含无障碍):image等占位名去掉 */
            snprintf(a11y, sizeof(a11y), "%s，%s%s",
                     g_dlCat == 2 ? "视频" : "图片",
                     dlStatusText(it),
                     g_dlSelMode ? (g_dlSel[i] ? "，已选中" : "，未选中")
                                 : "，点开预览，长按选中删除");
            id_t tile = initFrame(C("UIButton"),
                                  RECT(tx, ty, cell, cell));
            applyGlassEx(tile, DB_CONV_RADIUS, NULL, 0.10, 1, ceCard(),
                         CE_GLASS_STYLE_REGULAR);
            dbConvRadius(tile);
            v1(tile, "setAccessibilityLabel:", ns(a11y));
            if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
                vTarget(tile, "addTarget:action:forControlEvents:",
                        g_actionTarget, S("doTapDown:"), 1UL);
            newTap(tile, "doMuse:", MX_TAG_DL_ROW0 + i);
            v1(g_dlPanel.content, "addSubview:", tile);
            dlAttachRowLong(tile);
            id_t iv = initFrame(C("UIImageView"),
                                RECT(tx + 4, ty + 4, cell - 8, cell - 8));
            v1(iv, "setBackgroundColor:", tinted(ceMuted(), 0.10));
            v1Long(iv, "setContentMode:", 1);
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(g_dlPanel.content, "addSubview:", iv);
            if (it->exists && it->rec.file[0] &&
                g_dlIvN < DL_IV_MAX) {
                char path[MAX_PATH];
                dlFilePath(it->rec.file, path, sizeof(path));
                v0(iv, "retain");
                g_dlIv[g_dlIvN] = iv;
                snprintf(g_dlIvPath[g_dlIvN], MAX_PATH, "%s", path);
                g_dlIvCell[g_dlIvN] = cell - 8;
                g_dlIvKind[g_dlIvN] = g_dlCat;
                g_dlIvN++;
            }
            if (g_dlCat == 2) {
                id_t play = initFrame(C("UIImageView"),
                    RECT(tx + cell / 2 - 14, ty + cell / 2 - 14, 28, 28));
                id_t sym = sfSymbol("play.circle.fill", 28.0);
                if (sym) v1(play, "setImage:", sym);
                v1(play, "setTintColor:", rgbd(1, 1, 1, 0.92));
                vBool(play, "setUserInteractionEnabled:", 0);
                v1(g_dlPanel.content, "addSubview:", play);
            }
            /* 状态徽标:已下载/下载中百分比/失败,不显名字 */
            char badge[80] = "";
            if (it->rec.status == 3) {
                long long got = g_dpImportBusy ? g_dpDlGot : g_bgPanGot;
                long long tot2 = g_dpImportBusy ? g_dpDlTotal : g_bgPanTotal;
                if (tot2 > 0)
                    snprintf(badge, sizeof(badge), "下载中 %lld%%",
                             got * 100 / tot2);
                else
                    snprintf(badge, sizeof(badge), "下载中");
            } else if (it->rec.status == 1) snprintf(badge, sizeof(badge), "失败");
            else if (it->rec.status == 2) snprintf(badge, sizeof(badge), "已取消");
            else if (!it->exists) snprintf(badge, sizeof(badge), "文件已不在");
            else snprintf(badge, sizeof(badge), "已下载");
            id_t bl = newLabel(g_dlPanel.content, tx + 6,
                               ty + cell - 24, cell - 12, 18,
                               badge, 11, 0.30,
                               it->rec.status == 1 ? ceRed() : ceAccent());
            v1Long(bl, "setTextAlignment:", 1);
            vBool(bl, "setUserInteractionEnabled:", 0);
            if (g_dlSelMode) {
                id_t chk = initFrame(C("UIImageView"),
                                     RECT(tx + 6, ty + 6, 26, 26));
                id_t sym = sfSymbol(g_dlSel[i]
                    ? "checkmark.circle.fill" : "circle", 24.0);
                if (sym) v1(chk, "setImage:", sym);
                v1(chk, "setTintColor:",
                   g_dlSel[i] ? ceAccent() : rgbd(0.62, 0.64, 0.68, 1.0));
                vBool(chk, "setUserInteractionEnabled:", 0);
                v1(g_dlPanel.content, "addSubview:", chk);
            }
        }
        y += ((pos + cols - 1) / cols) * (cell + gap) + 6;
        if (shown > pos) { /* build340 加载下一页,不整表一次建完 */
            char moreT[96];
            snprintf(moreT, sizeof(moreT), "加载更多（已显 %d / 共 %d）", pos, shown);
            id_t moreR = mxRow(&g_dlPanel, y, 48, MX_TAG_DL_MORE340, moreT);
            if (moreR) { id_t ml = newLabel(moreR, 16, 13, cw - 40, 22, moreT, 14, 0.30, ceAccent());
                         if (ml) { v1Long(ml, "setTextAlignment:", 1);
                                   vBool(ml, "setUserInteractionEnabled:", 0); } }
            y += 56;
        }
        mxFinish(&g_dlPanel, y);
        dlThumbQueue();
        return;
    }
    int rendered340 = 0;
    for (int i = 0; i < g_dlItemN; i++) {
        DlItem *it = &g_dlItems[i];
        int cat = dlItemCat(it);
        if (g_dlCat != 0 && cat != g_dlCat) continue;
        if (rendered340 >= g_dlShown340) break; /* build340 分页窗 */
        rendered340++;
        char a11y[300];
        /* build335 图片/视频在全部列表也不显名字(image占位名去掉),
           只缩略图预览+状态;文件/图标包保留名字 */
        snprintf(a11y, sizeof(a11y), "%s，%s%s",
                 cat == 1 ? "图片" : cat == 2 ? "视频" : it->rec.name,
                 dlStatusText(it),
                 g_dlSelMode ? (g_dlSel[i] ? "，已选中" : "，未选中")
                             : "，长按选中删除");
        id_t row = mxRow(&g_dlPanel, y, 62, MX_TAG_DL_ROW0 + i, a11y);
        dlAttachRowLong(row);
        double textX = g_dlSelMode ? 52 : 20;
        /* 图片/视频行恒带缩略图(多选态勾选框右侧,不再只剩image名字);
           图标包类型标,文件行保留名字为主。行高/圆角不动。 */
        if ((cat == 1 || cat == 2) &&
            it->exists && it->rec.file[0]) {
            double ivX = g_dlSelMode ? 52 : 14;
            id_t iv = initFrame(C("UIImageView"), RECT(ivX, y + 9, 44, 44));
            v1(iv, "setBackgroundColor:", tinted(ceMuted(), 0.10));
            v1Long(iv, "setContentMode:", 1);
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(g_dlPanel.content, "addSubview:", iv);
            if (g_dlIvN < DL_IV_MAX) {
                char path[MAX_PATH];
                dlFilePath(it->rec.file, path, sizeof(path));
                v0(iv, "retain");
                g_dlIv[g_dlIvN] = iv;
                snprintf(g_dlIvPath[g_dlIvN], MAX_PATH, "%s", path);
                g_dlIvCell[g_dlIvN] = 44;
                g_dlIvKind[g_dlIvN] = cat;
                g_dlIvN++;
            }
            if (cat == 2) {
                id_t play = initFrame(C("UIImageView"),
                    RECT(ivX + 10, y + 19, 24, 24));
                id_t sym = sfSymbol("play.circle.fill", 24.0);
                if (sym) v1(play, "setImage:", sym);
                v1(play, "setTintColor:", rgbd(1, 1, 1, 0.92));
                vBool(play, "setUserInteractionEnabled:", 0);
                v1(g_dlPanel.content, "addSubview:", play);
            }
            textX = ivX + 54;
        } else if (!g_dlSelMode && cat == 3) {
            id_t iv = initFrame(C("UIImageView"), RECT(20, y + 15, 32, 32));
            id_t sym = sfSymbol("archivebox.fill", 28.0);
            if (sym) v1(iv, "setImage:", sym);
            v1(iv, "setTintColor:", ceAccent());
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(g_dlPanel.content, "addSubview:", iv);
            textX = 62;
        }
        double textW = cw - textX - 20;
        if (g_dlSelMode) {
            int picked = g_dlSel[i] ? 1 : 0;
            id_t chk = initFrame(C("UIButton"), RECT(10, y + 13, 36, 36));
            if (respondsTo(chk, "setConfiguration:"))
                v1(chk, "setConfiguration:", NULL);
            v1(chk, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            id_t sym = sfSymbol(picked ? "checkmark.circle.fill" : "circle",
                                24.0);
            if (sym) mCN(chk, "setImage:forState:", sym, 0);
            v1(chk, "setTintColor:",
               picked ? ceAccent() : rgbd(0.62, 0.64, 0.68, 1.0));
            v1(chk, "setAccessibilityLabel:",
               ns(picked ? "取消选中这个文件" : "选中这个文件"));
            newTap(chk, "doMuse:", MX_TAG_DL_ROW0 + i);
            v1(g_dlPanel.content, "addSubview:", chk);
        }
        /* build335 图片/视频不建名字标签,只留缩略图+下方状态行 */
        if (cat != 1 && cat != 2)
            mxLabel(&g_dlPanel, textX, y + 7, textW, 22, it->rec.name,
                    15, 0.30,
                    (g_dlSelMode && g_dlSel[i]) ? ceAccent() : ceInk(), 1);
        char when[40], sz[40], line[420];
        mxFmtWhen(it->rec.when, when, sizeof(when));
        dbFmtSize((unsigned long long)(it->rec.size > 0 ? it->rec.size : 0),
                  sz, sizeof(sz));
        if (it->rec.status == 3) {
            long long got = g_dpImportBusy ? g_dpDlGot : g_bgPanGot;
            long long tot2 = g_dpImportBusy ? g_dpDlTotal : g_bgPanTotal;
            if (tot2 > 0)
                snprintf(line, sizeof(line),
                         "后台下载中 %lld%% · %lld/%lld MB · %s",
                         got * 100 / tot2, got >> 20, tot2 >> 20,
                         it->rec.detail);
            else
                snprintf(line, sizeof(line),
                         "后台下载中 · %lld MB（总大小未知）· %s",
                         got >> 20, it->rec.detail);
        } else if (it->rec.status != 0 && it->rec.detail[0]) {
            char d1[160];
            snprintf(d1, sizeof(d1), "%s", it->rec.detail);
            char *nl = strchr(d1, '\n');
            if (nl) *nl = 0;
            snprintf(line, sizeof(line), "%s · %s · %s",
                     dlStatusText(it), when, d1);
        } else if (it->rec.detail[0]) {
            snprintf(line, sizeof(line), "%s · %s · %s · %s",
                     dlStatusText(it), sz, when, it->rec.detail);
        } else {
            snprintf(line, sizeof(line), "%s · %s · %s",
                     dlStatusText(it), sz, when);
        }
        mxLabel(&g_dlPanel, textX,
                (cat == 1 || cat == 2) ? y + 21 : y + 33,
                textW, 20, line, 12, 0.06,
                it->rec.status == 1 ? ceRed() : it->rec.status == 3 ? ceAccent() : ceMuted(), 1);
        y += 70;
    }
    if (shown > rendered340) { /* build340 加载下一页 */
        char moreT[96];
        snprintf(moreT, sizeof(moreT), "加载更多（已显 %d / 共 %d）",
                 rendered340, shown);
        id_t moreR = mxRow(&g_dlPanel, y, 48, MX_TAG_DL_MORE340, moreT);
        if (moreR) { id_t ml = newLabel(moreR, 16, 13, cw - 40, 22, moreT, 14, 0.30, ceAccent());
                     if (ml) { v1Long(ml, "setTextAlignment:", 1);
                               vBool(ml, "setUserInteractionEnabled:", 0); } }
        y += 56;
    }
    mxFinish(&g_dlPanel, y);
    dlThumbQueue();
}
/* build433 下载管理截断根因:mxOpen 的 wantH=ctlBodyH(min(0.58H,560)),
   ctlConnectedCard 再按原生快捷栏锚点算 bodyBottom/topLimit 钳高——
   网页界面恒盖原生时锚点几何是网页下的旧快捷栏,钳出的 bodyH 可小到
   120 下限,scroll 视口只剩 cardH-98,屏上只见标题+「存储路径」一行,
   内容其实在 contentSize 里但视口太矮看不见也滚不动。下载管理内容
   长(存储路径+网盘解析+分类+列表),直接展开到可用全高:
   顶=safeTop+12,底=dock 上方(H-116),scroll 同步拉满并保滚动。
   通用宿主弹窗(build340)已是全高几何,不动。 */
static void dlExpandPanel433(void) {
    MxPanel *p = &g_dlPanel;
    if (!p->panel || !p->card || g_dbGenHostOn) return;
    CGRect_t sb = screenBounds();
    double top = ceSafeTop() + 12.0;
    double bottom = sb.size.h - 116.0;
    double h = bottom - top;
    if (h < 320.0) return;   /* 横屏小高保持原几何,不硬撑 */
    CGRect_t cf = frameOf(p->card);
    if (cf.size.h >= h - 1.0 && cf.origin.y <= top + 1.0) return;
    vR(p->card, "setFrame:", RECT(cf.origin.x, top, cf.size.w, h));
    p->cardH = h;
    p->ctl.bodyH = h;
    if (p->scroll) {
        vR(p->scroll, "setFrame:",
           RECT(8, 84, p->cardW - 16, h - 84 - 14));
        vBool(p->scroll, "setScrollEnabled:", 1);
        vBool(p->scroll, "setAlwaysBounceVertical:", 1);
        vBool(p->scroll, "setUserInteractionEnabled:", 1);
    }
    /* 人字尖命中区按旧 bodyH 定位,拉高后会落在卡中间挡触摸:隐藏
       (关闭钮/遮罩都在,不依赖尖部收起) */
    if (p->ctl.pillHit) vBool(p->ctl.pillHit, "setHidden:", 1);
    /* 系统级材质:卡底走 applyGlassUnified(UIGlassEffect 优先,
       无则 UIBlurEffect systemUltraThinMaterial,降低透明度回退实底);
       ctlGlassCard 已垫则不重复垫。 */
    if (!glassLayerOf(p->card)) applyGlassUnified(p->card, CE_MODAL_RADIUS);
    crumbLog("下载管理展开全高 top=%.0f h=%.0f 旧高=%.0f dl.expand433",
             top, h, cf.size.h);
}
static void dlShow(void) {
    int opened = mxOpen(&g_dlPanel, "下载管理", "清理失败",
                        MX_TAG_DL_CLOSE, MX_TAG_DL_CLEAR, 8);
    if (opened < 0) { dbNote("面板打不开，稍后再试"); return; }
    dlExpandPanel433();
    if (opened > 0) { dlSelReset(); g_dlShown340 = 30; } /* 新开面板不带陈旧勾选/分页窗复位build340 */
    bgReconcile();
    dlRender();
    mxPresent(&g_dlPanel);   /* build335 内容建完才展开 */
}
static id_t g_dlDocCtl;   /* 打开文件预览控制器,保活到下次打开 */
static void dlOpenFile(const char *path, const char *name) {
    if (!path || !fileOk(path)) {
        showNotice("文件已不在", "这个文件已经不在下载目录里了。", 2);
        return;
    }
    /* build335 name可能是image等无扩展名占位名:扩展名看name+路径,
       都没有按魔数定类;预览仍走原图片/视频界面与动画,不改形态 */
    const char *pn = strrchr(path, '/');
    pn = pn && pn[1] ? pn + 1 : path;
    int isImg = extIs(name, "png") || extIs(name, "jpg") ||
                extIs(name, "jpeg") || extIs(name, "webp") ||
                extIs(name, "gif") || extIs(name, "heic") ||
                extIs(name, "heif") || extIs(name, "bmp") ||
                extIs(pn, "png") || extIs(pn, "jpg") ||
                extIs(pn, "jpeg") || extIs(pn, "webp") ||
                extIs(pn, "gif") || extIs(pn, "heic") ||
                extIs(pn, "heif") || extIs(pn, "bmp");
    int isVid = extIs(name, "mp4") || extIs(name, "mov") ||
                extIs(name, "m4v") || extIs(pn, "mp4") ||
                extIs(pn, "mov") || extIs(pn, "m4v");
    if (!isImg && !isVid && !extIs(name, "zip") && !extIs(pn, "zip")) {
        FILE *fp = fopen(path, "rb");
        unsigned char mg[12] = {0};
        size_t mgN = fp ? fread(mg, 1, sizeof(mg), fp) : 0;
        if (fp) fclose(fp);
        if ((mgN >= 3 && mg[0] == 0xFF && mg[1] == 0xD8 && mg[2] == 0xFF) ||
            (mgN >= 8 && !memcmp(mg, "\x89PNG\r\n\x1a\n", 8)) ||
            (mgN >= 6 && (!memcmp(mg, "GIF87a", 6) ||
                          !memcmp(mg, "GIF89a", 6))) ||
            (mgN >= 12 && !memcmp(mg, "RIFF", 4) &&
             !memcmp(mg + 8, "WEBP", 4)) ||
            (mgN >= 12 && !memcmp(mg + 4, "ftyp", 4) &&
             (!memcmp(mg + 8, "heic", 4) || !memcmp(mg + 8, "heix", 4) ||
              !memcmp(mg + 8, "mif1", 4) || !memcmp(mg + 8, "avif", 4))))
            isImg = 1;
        else if (mgN >= 12 && !memcmp(mg + 4, "ftyp", 4))
            isVid = 1;
    }
    if (isImg) {
        mxClose(&g_dlPanel);
        dbShowImageFileGroup(path, -1, -1);
        return;
    }
    if (isVid) {
        mxClose(&g_dlPanel);
        dbPlayVideoUrl(path, name, NULL);
        return;
    }
    if (extIs(name, "zip")) {
        mxClose(&g_dlPanel);
        dbZipImportFlow(path, name);   /* zip 打开=解析导入(现有管线) */
        return;
    }
    id_t cls = K("UIDocumentInteractionController");
    id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(path));
    id_t ctl = (cls && url && respondsTo(cls, "interactionControllerWithURL:"))
        ? m1(cls, "interactionControllerWithURL:", url) : NULL;
    if (ctl) {
        if (g_dlDocCtl) v0(g_dlDocCtl, "release");
        g_dlDocCtl = ctl; v0(ctl, "retain");
        if (respondsTo(ctl, "setDelegate:"))
            v1(ctl, "setDelegate:", g_actionTarget);
        int ok = respondsTo(ctl, "presentPreviewAnimated:")
            ? (int)mBool(ctl, "presentPreviewAnimated:", (id_t)1) : 0;
        if (ok) return;
        /* 预览打不开退到打开方式菜单,再不行分享面板 */
        CGRect_t sb = screenBounds();
        id_t host = topMostView();
        if (host && respondsTo(ctl, "presentOpenInMenuFromRect:inView:animated:")) {
            int ok2 = (int)((signed char (*)(id_t, SEL_T, CGRect_t, id_t, int))
                objc_msgSend)(ctl,
                    S("presentOpenInMenuFromRect:inView:animated:"),
                    RECT(sb.size.w / 2 - 10, sb.size.h / 2 - 10, 20, 20),
                    host, 1);
            if (ok2) return;
        }
    }
    id_t p = ns(path);
    discSharePaths(&p, 1);
}
static void dlRedownload(DlItem *it) {
    /* 重新下载重新设计:已下载主入口是打开/预览,重新下载是菜单
       次级项且必须确认覆盖口径;失败重试可直接点;下载中不重复发起 */
    if (g_dbDlActive || g_dlPanBusy || g_dpImportBusy) {
        char t[180];
        long long got = g_dpImportBusy ? g_dpDlGot : g_bgPanGot;
        long long tot = g_dpImportBusy ? g_dpDlTotal : g_bgPanTotal;
        if (tot > 0)
            snprintf(t, sizeof(t),
                     "正在后台下载 %lld%%，等下完或取消后再重新下载这个",
                     got * 100 / tot);
        else
            snprintf(t, sizeof(t), "正在下载中，等下完或取消后再重新下载这个");
        dbNote(t);
        return;
    }
    if (!it->rec.url[0]) {
        showNotice("没有原始链接",
                   "这条旧记录没存下载链接。回对应 AI 的对话里点附件重新下载。", 2);
        return;
    }
    DlItem *copy = (DlItem *)malloc(sizeof(DlItem));
    if (!copy) { dbNote("内存不足，稍后再试"); return; }
    *copy = *it;
    if (it->exists && it->rec.status == 0) {
        char sz[40], when[40], msg[560];
        dbFmtSize((unsigned long long)(it->rec.size > 0 ? it->rec.size : 0),
                  sz, sizeof(sz));
        mxFmtWhen(it->rec.when, when, sizeof(when));
        { int c0 = dlItemCat(it);
          snprintf(msg, sizeof(msg),
                 "「%s」已下载（%s · %s）。重新下载会从原始链接再拉一份，"
                 "同名文件可能被覆盖；新下载完成前旧文件仍可打开。"
                 "只是想看文件请点「打开/预览」，不用重新下载。",
                 c0 == 1 ? "图片" : c0 == 2 ? "视频" : it->rec.name,
                 sz, when); }
        dbDialogShow("重新下载", msg, "重新下载并覆盖", "取消", 0, ^(int r) {
            if (r) {
                mxClose(&g_dlPanel);
                dbDownloadUrl(copy->rec.url, copy->rec.name,
                              copy->rec.kind, 1);
            }
            free(copy);
        });
        return;
    }
    mxClose(&g_dlPanel);
    dbDownloadUrl(copy->rec.url, copy->rec.name, copy->rec.kind, 1);
    free(copy);
}
static int dlUnlinkDownloadFile(const char *file, char *why, size_t whyCap);
static void dlDeleteItem(DlItem *it) {
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    char name[200], file[200];
    int cat = dlItemCat(it);
    /* build335 图片/视频删除确认不显image等占位名 */
    snprintf(name, sizeof(name), "%s",
             cat == 1 ? "图片" : cat == 2 ? "视频" : it->rec.name);
    snprintf(file, sizeof(file), "%s", it->rec.file);
    long long when = it->rec.when;
    int status = it->rec.status;
    char msg[420];
    snprintf(msg, sizeof(msg), "删除「%s」？%s", name,
             file[0] ? "文件会从下载目录里删掉，记录一并清除。"
                     : "这条记录会清除。");
    char *nameCopy = dbDup(it->rec.name), *fileCopy = dbDup(file);
    char *dirCopy = dbDup(dir);
    dbDialogShow("删除下载", msg, "删除", "取消", 1, ^(int r) {
        if (!r) { free(nameCopy); free(fileCopy); free(dirCopy); return; }
        (void)dirCopy;
        /* build335 单删与多选/一键同路:本体+缩略图缓存+记录全删,
           失败逐条明示原因保留记录,不假报已删 */
        char why[200] = "";
        if (fileCopy[0] && !dlUnlinkDownloadFile(fileCopy, why, sizeof(why))) {
            dlRender();
            char t[320];
            snprintf(t, sizeof(t), "文件没删掉：%s，记录已保留，可重试",
                     why[0] ? why : "未知原因");
            dbNote(t);
            free(nameCopy); free(fileCopy); free(dirCopy);
            return;
        }
        dlRecLoad();
        int removed = 0;
        for (int i = g_dlRecN - 1; i >= 0; i--) {
            /* 同文件多条记录一并清(文件已删,留着只会显文件已不在);
               无文件记录按身份精确匹配;记录已不存在视为已删幂等 */
            int hit = (fileCopy[0] && !strcmp(g_dlRecs[i].file, fileCopy)) ||
                      (g_dlRecs[i].when == when &&
                       g_dlRecs[i].status == status &&
                       !strcmp(g_dlRecs[i].name, nameCopy) &&
                       !strcmp(g_dlRecs[i].file, fileCopy));
            if (!hit) continue;
            memmove(&g_dlRecs[i], &g_dlRecs[i + 1],
                    sizeof(DlRec) * (size_t)(g_dlRecN - i - 1));
            g_dlRecN--; removed++;
        }
        int saved = (removed == 0 && !g_dlRecTrimmed) ? 1 : dlRecSave();
        if (saved && removed > 0) {
            int expectN = g_dlRecN;
            g_dlRecLoaded = 0; g_dlRecN = 0; dlRecLoad();
            if (g_dlRecN > expectN) saved = 0;
        }
        dlRender();
        dbNote(saved ? "已删除"
                     : "文件已删，但记录保存失败，重启后可能再出现，可重试删除");
        free(nameCopy); free(fileCopy); free(dirCopy);
    });
}
/* build239 批量删除核心:单删/多选/一键共用同一路。
   只删下载目录顶层同名文件(当前存储路径+默认目录两处同名都清,
   防换路径后旧副本又冒出来);是目录/下载说明不删。删失败保留
   记录并逐条明示原因,不假报全删。文件/记录已不存在视为已删。
   build335 根因修复:旧版拿dirExists(access存在即真)判目录,
   每个真实文件都被当目录跳过,unlink永不执行=多选/一键全删不掉;
   改dlPathIsDir(03b,NSFileManager isDirectory)真判目录。 */
/* 缩略图缓存清除(删本体前调用,键含mtime/size删后算不出):
   内存NSCache键口径同roundedThumb(16),下载管理只用44行图与
   分类格图两种尺寸、半径12;磁盘缩略图同thumbDiskPath(11)口径。 */
static void dlThumbEvictPath(const char *path) {
    if (!path || !path[0] || access(path, F_OK) != 0) return;
    id_t attrs = m2(filesDefaultManager(),
                    "attributesOfItemAtPath:error:", ns(path), NULL);
    id_t dateObj = attrs ? m1(attrs, "objectForKey:",
                              ns("NSFileModificationDate")) : NULL;
    id_t sizeNum = attrs ? m1(attrs, "objectForKey:", ns("NSFileSize"))
                         : NULL;
    double mt = dateObj ? mDouble(dateObj, "timeIntervalSince1970") : 0;
    long long fsz = sizeNum ? mLL(sizeNum, "longLongValue") : 0;
    double sizes[2];
    sizes[0] = 44.0;
    double cw = g_dlPanel.contentW;
    sizes[1] = cw > 0 ? (cw - 16.0 - 24.0) / 4.0 - 8.0 : 0;
    id_t cache = thumbCache();
    for (int i = 0; i < 2; i++) {
        double s = sizes[i];
        if (s <= 0 || (i == 1 && s == sizes[0])) continue;
        char key[MAX_PATH + 80];
        snprintf(key, sizeof(key), "%s|%.0f|%.1f|%.3f|%lld",
                 path, s, 12.0, mt, fsz);
        if (cache && respondsTo(cache, "removeObjectForKey:"))
            v1(cache, "removeObjectForKey:", ns(key));
        int px = (int)(s * ceScreenScale() + 0.5);
        if (px < 32) px = 32;
        char disk[MAX_PATH];
        if (thumbDiskPath(path, px, 12.0, disk, sizeof(disk)))
            unlink(disk);
    }
}
static int dlUnlinkOne(const char *path, char *why, size_t whyCap) {
    if (why && whyCap) why[0] = 0;
    if (!path || !path[0]) {
        if (why && whyCap) snprintf(why, whyCap, "路径为空");
        return 0;
    }
    if (access(path, F_OK) != 0) return 1;   /* 已不在=达成(幂等) */
    if (dlPathIsDir(path)) {                 /* 真目录不递归删 */
        if (why && whyCap) snprintf(why, whyCap, "是文件夹，不删目录");
        return 0;
    }
    dlThumbEvictPath(path);
    if (unlink(path) == 0) return 1;
    if (errno == 2) return 1;                /* ENOENT 并发已删=达成 */
    if (why && whyCap)
        snprintf(why, whyCap, "%s（errno %d）", strerror(errno), errno);
    return 0;
}
static int dlUnlinkDownloadFile(const char *file, char *why, size_t whyCap) {
    if (why && whyCap) why[0] = 0;
    /* 记录file偶带路径:只取顶层文件名删,不因带斜杠整条删不掉;
       目录穿越仍靠basename+顶层限定防住 */
    if (file && strchr(file, '/')) {
        const char *bn = strrchr(file, '/');
        file = bn ? bn + 1 : file;
    }
    if (!file || !file[0] ||
        !strcmp(file, ".") || !strcmp(file, "..")) {
        if (why && whyCap) snprintf(why, whyCap, "文件名无效");
        return 0;
    }
    if (!strcmp(file, "下载说明.txt")) {
        if (why && whyCap) snprintf(why, whyCap, "下载说明是系统文件，不删");
        return 0;
    }
    char dir[MAX_PATH], def[MAX_PATH], p[MAX_PATH];
    dlDir(dir, sizeof(dir));
    dlDefaultDir(def, sizeof(def));
    if (!dir[0] && !def[0]) {
        if (why && whyCap) snprintf(why, whyCap, "下载目录定位失败");
        return 0;
    }
    int ok = 1;
    char w1[200] = "";
    if (dir[0]) {
        snprintf(p, sizeof(p), "%s/%s", dir, file);
        if (!dlUnlinkOne(p, w1, sizeof(w1))) ok = 0;
    }
    if (def[0] && strcmp(def, dir)) {
        char w2[200] = "";
        snprintf(p, sizeof(p), "%s/%s", def, file);
        if (!dlUnlinkOne(p, w2, sizeof(w2))) {
            ok = 0;
            if (!w1[0]) snprintf(w1, sizeof(w1), "%s", w2);
        }
    }
    if (!ok && why && whyCap)
        snprintf(why, whyCap, "%s", w1[0] ? w1 : "未知原因");
    return ok;
}
static int dlRecMatchesItem(const DlRec *r, const DlItem *it) {
    return r && it && r->when == it->rec.when &&
           r->status == it->rec.status &&
           !strcmp(r->name, it->rec.name) &&
           !strcmp(r->file, it->rec.file);
}
/* build335 失败逐条原因(确认框明示,不只报个数);图片/视频不显占位名 */
static char g_dlDelWhy[2400];
static int g_dlDelWhyN;
static void dlDelWhyAdd(const char *label, const char *why) {
    if (g_dlDelWhyN >= 12) return;
    size_t used = strlen(g_dlDelWhy);
    if (used + 80 >= sizeof(g_dlDelWhy)) return;
    snprintf(g_dlDelWhy + used, sizeof(g_dlDelWhy) - used,
             "· %s：%s\n", label && label[0] ? label : "文件",
             why && why[0] ? why : "未知原因");
    g_dlDelWhyN++;
}
static const char *dlItemLabel(DlItem *it, char *buf, size_t cap) {
    int cat = dlItemCat(it);
    snprintf(buf, cap, "%s",
             cat == 1 ? "图片" : cat == 2 ? "视频" : it->rec.name);
    return buf;
}
static void dlPerformDelete(DlItem *items, int n, int deleteAll,
                            int *deletedOut, int *failedOut) {
    unsigned char handled[DL_LIST_MAX], consumed[DL_LIST_MAX];
    memset(handled, 0, sizeof(handled));
    memset(consumed, 0, sizeof(consumed));
    g_dlDelWhy[0] = 0; g_dlDelWhyN = 0;
    int deleted = 0, failed = 0;
    for (int i = 0; i < n && i < DL_LIST_MAX; i++) {
        char label[200]; dlItemLabel(&items[i], label, sizeof(label));
        if (items[i].rec.status == 3) {
            failed++;
            dlDelWhyAdd(label, "下载中，等下载完再删");
            continue;
        }
        char why[200] = "";
        if (items[i].rec.file[0] &&
            !dlUnlinkDownloadFile(items[i].rec.file, why, sizeof(why))) {
            failed++;
            dlDelWhyAdd(label, why);
            continue;
        }
        /* 真删校验:当前路径+默认目录两处都查,删后还真在=失败明示,
           不假报成功后列表又冒出来(旧版dirExists误判使校验恒假) */
        if (items[i].rec.file[0]) {
            const char *bn = strrchr(items[i].rec.file, '/');
            bn = bn && bn[1] ? bn + 1 : items[i].rec.file;
            char dir[MAX_PATH], def[MAX_PATH], p[MAX_PATH];
            dlDir(dir, sizeof(dir)); dlDefaultDir(def, sizeof(def));
            int still = 0;
            if (dir[0]) {
                snprintf(p, sizeof(p), "%s/%s", dir, bn);
                if (access(p, F_OK) == 0 && !dlPathIsDir(p)) still = 1;
            }
            if (!still && def[0] && strcmp(def, dir)) {
                snprintf(p, sizeof(p), "%s/%s", def, bn);
                if (access(p, F_OK) == 0 && !dlPathIsDir(p)) still = 1;
            }
            if (still) {
                failed++;
                dlDelWhyAdd(label, "删除后文件仍在下载目录");
                continue;
            }
        }
        handled[i] = 1;
        deleted++;
    }
    if (deleteAll) {
        /* 一键删除含列表上限外/无记录目录文件:当前路径+默认目录
           两处顶层都扫真删,隐藏分片(.pan-/.bg-)与下载说明保留,
           真目录跳过,删不掉逐条明示 */
        char dir[MAX_PATH], def[MAX_PATH];
        dlDir(dir, sizeof(dir)); dlDefaultDir(def, sizeof(def));
        for (int pass = 0; pass < 2; pass++) {
            const char *scanDir = pass == 0 ? dir : def;
            if (!scanDir[0] || (pass == 1 && !strcmp(def, dir))) continue;
            id_t list = m2(filesDefaultManager(),
                           "contentsOfDirectoryAtPath:error:",
                           ns(scanDir), NULL);
            for (unsigned long i = 0; list && i < countOf(list); i++) {
                const char *nm = utf8(atIndex(list, i));
                if (!nm[0] || nm[0] == '.' ||
                    !strcmp(nm, "下载说明.txt")) continue;
                char p[MAX_PATH];
                snprintf(p, sizeof(p), "%s/%s", scanDir, nm);
                if (dlPathIsDir(p)) continue;
                int inItems = 0;
                for (int k = 0; k < n && k < DL_LIST_MAX; k++) {
                    const char *bn = strrchr(items[k].rec.file, '/');
                    bn = bn && bn[1] ? bn + 1 : items[k].rec.file;
                    if (!strcmp(bn, nm)) inItems = 1;
                }
                if (inItems) continue;
                char why[200] = "";
                if (dlUnlinkDownloadFile(nm, why, sizeof(why)) &&
                    access(p, F_OK) != 0) deleted++;
                else {
                    failed++;
                    dlDelWhyAdd(nm, why[0] ? why : "删除后仍在");
                }
            }
        }
    }
    dlRecLoad();
    int recRemoved = 0;
    for (int i = g_dlRecN - 1; i >= 0; i--) {
        int match = -1, sameFile = 0;
        for (int k = 0; k < n && k < DL_LIST_MAX; k++) {
            if (!handled[k]) continue;
            if (!consumed[k] &&
                dlRecMatchesItem(&g_dlRecs[i], &items[k])) {
                match = k; break;
            }
            /* build335 同文件多条记录:本体已删,余下记录一并清,
               不留文件已不在的僵尸行冒充没删掉 */
            if (g_dlRecs[i].file[0] && items[k].rec.file[0] &&
                !strcmp(g_dlRecs[i].file, items[k].rec.file))
                sameFile = 1;
        }
        if (match < 0 && !sameFile && !deleteAll) continue;
        if (match < 0 && !sameFile && deleteAll && g_dlRecs[i].file[0]) {
            char why[200] = "";
            if (!dlUnlinkDownloadFile(g_dlRecs[i].file, why, sizeof(why))) {
                failed++;   /* 列表外记录文件删不掉,记录保留可重试 */
                char label[200];
                DlItem tmp; memset(&tmp, 0, sizeof(tmp));
                tmp.rec = g_dlRecs[i];
                dlDelWhyAdd(dlItemLabel(&tmp, label, sizeof(label)), why);
                continue;
            }
        }
        if (match >= 0) consumed[match] = 1;
        memmove(&g_dlRecs[i], &g_dlRecs[i + 1],
                sizeof(DlRec) * (size_t)(g_dlRecN - i - 1));
        g_dlRecN--;
        recRemoved++;
        if (match < 0 && deleteAll) deleted++;  /* 一键含列表外记录 */
    }
    if (recRemoved > 0 || g_dlRecTrimmed) {
        int saved = dlRecSave();
        /* 落盘校验:保存返回值+强制重读,删掉的还在=保存失败明示,
           防重启后记录复活冒充删完又显示 */
        int expectN = g_dlRecN;
        g_dlRecLoaded = 0; g_dlRecN = 0;
        dlRecLoad();
        if (!saved || g_dlRecN > expectN) {
            int bad = g_dlRecN > expectN ? g_dlRecN - expectN : 1;
            failed += bad;
            dlDelWhyAdd("下载记录", "保存失败，重启后可能再出现，可重试删除");
            crumbLog("下载删除落盘校验失败 saved=%d 期望%d实际%d",
                     saved, expectN, g_dlRecN);
        }
    }
    if (deletedOut) *deletedOut = deleted;
    if (failedOut) *failedOut = failed;
    crumbLog("build239 下载批量删除 all=%d 删=%d 失败=%d 剩记录=%d",
             deleteAll, deleted, failed, g_dlRecN);
}
static void dlDeleteConfirm(DlItem *items, int n, int deleteAll) {
    if (!items || n <= 0) { free(items); return; }
    int fileN = 0;
    long long total = 0;
    for (int i = 0; i < n; i++) {
        if (items[i].rec.file[0] && items[i].exists) fileN++;
        if (items[i].rec.size > 0) total += items[i].rec.size;
    }
    char sz[40], body[420];
    dbFmtSize((unsigned long long)total, sz, sizeof(sz));
    if (deleteAll)
        snprintf(body, sizeof(body),
                 "一键删除全部 %d 项？其中 %d 个文件（%s）会从下载目录"
                 "删掉，下载记录一并清除，删了不能恢复。"
                 "下载中的不会删。", n, fileN, sz);
    else
        snprintf(body, sizeof(body),
                 "删除选中的 %d 项？其中 %d 个文件（%s）会从下载目录"
                 "删掉，记录一并清除，删了不能恢复。", n, fileN, sz);
    dbDialogShow(deleteAll ? "一键删除" : "删除选中", body,
                 "删除", "取消", 1, ^(int r) {
        if (!r) { free(items); return; }
        int deleted = 0, failed = 0;
        dlPerformDelete(items, n, deleteAll, &deleted, &failed);
        free(items);
        if (failed <= 0) dlSelReset();
        dlRender();   /* 立即按磁盘+记录重建列表,计数即时真实 */
        /* 删后复核:一键删除后仍有可删项=没删干净,明示不假成功 */
        if (deleteAll && failed <= 0) {
            int remain = dlSelectableCount();
            if (remain > 0) {
                failed = remain;
                dlDelWhyAdd("列表复核", "删除后仍有可删项留在列表");
            }
        }
        if (failed > 0) {
            /* build335 失败逐条明示原因(最多列12条),保留在列表可重试 */
            char t[2800];
            snprintf(t, sizeof(t),
                     "已删除 %d 项，%d 项没删掉已保留在列表，可重试：\n%s%s",
                     deleted, failed, g_dlDelWhy,
                     failed > g_dlDelWhyN ? "· 其余同类原因略\n" : "");
            dbDialogShow("删除结果", t, "知道了", NULL, 0,
                         ^(int rr) { (void)rr; });
            return;
        }
        char t[220];
        snprintf(t, sizeof(t), deleteAll ? "已一键删除 %d 项，列表已清空"
                                         : "已删除选中的 %d 项",
                 deleted);
        dbNote(t);
    });
}
static void dlDeleteSelected(void) {
    dlSelSnapshot();
    dlBuildList();
    dlSelRestore();
    int sel = dlSelCount();
    if (sel <= 0) { dbNote("先长按或点按选中要删除的文件"); return; }
    DlItem *items = (DlItem *)malloc(sizeof(DlItem) * (size_t)sel);
    if (!items) { dbNote("内存不足，稍后再试"); return; }
    int n = 0;
    for (int i = 0; i < g_dlItemN; i++)
        if (g_dlSel[i] && g_dlItems[i].rec.status != 3)
            items[n++] = g_dlItems[i];
    dlDeleteConfirm(items, n, 0);
}
static void dlDeleteAll(void) {
    dlBuildList();
    int selectable = dlSelectableCount();
    if (selectable <= 0) {
        dbNote(g_dlItemN > 0 ? "下载中的不能删，等下载完再一键删除"
                             : "还没有下载文件可删");
        return;
    }
    DlItem *items = (DlItem *)malloc(sizeof(DlItem) * (size_t)selectable);
    if (!items) { dbNote("内存不足，稍后再试"); return; }
    int n = 0;
    for (int i = 0; i < g_dlItemN; i++)
        if (g_dlItems[i].rec.status != 3) items[n++] = g_dlItems[i];
    dlDeleteConfirm(items, n, 1);
}
static void dlSelToggle(int idx) {
    if (idx < 0 || idx >= g_dlItemN) return;
    if (g_dlItems[idx].rec.status == 3) {
        dbNote("下载中的不能选中删除，等下载完再删");
        return;
    }
    g_dlSel[idx] = g_dlSel[idx] ? 0 : 1;
    dlRender();
    crumbLog("build239 下载多选勾选 idx=%d 已选=%d", idx, dlSelCount());
}
static void dlSelAllToggle(void) {
    int sel = dlSelCount(), selectable = dlSelectableCount();
    int target = (sel > 0 && sel >= selectable) ? 0 : 1;
    for (int i = 0; i < g_dlItemN; i++)
        g_dlSel[i] = (target && g_dlItems[i].rec.status != 3) ? 1 : 0;
    dlRender();
    crumbLog("build239 下载多选全选 target=%d 已选=%d", target,
             dlSelCount());
}
/* 长按行:进多选并选中该行(已在多选则补选该行) */
static void onDlRowLong(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    if (state != 1) return;   /* Began 只进一次 */
    id_t v = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    long tag = (v && respondsTo(v, "tag")) ? (long)m0(v, "tag") : -1;
    int idx = (int)(tag - MX_TAG_DL_ROW0);
    if (idx < 0 || idx >= g_dlItemN) return;
    if (g_dlItems[idx].rec.status == 3) {
        dbNote("下载中的不能选中删除，等下载完再删");
        return;
    }
    g_dlSelMode = 1;
    g_dlSel[idx] = 1;
    g_dlLongSuppressIdx = idx;
    g_dlLongSuppressUntil = CACurrentMediaTime() + 1.2;
    dlRender();
    crumbLog("build239 下载长按选中 idx=%d 已选=%d", idx, dlSelCount());
}
/* 下载管理里已下载 IPA 的安装入口:本地文件直签(IDSignBridge
   支持 file:// 后不重新下载),阶段/失败如实提示。 */
static void dlSignInstallLocal(const char *path, const char *name) {
    if (!path || !fileOk(path)) {
        showNotice("文件已不在", "这个 IPA 已经不在下载目录里了。", 2);
        return;
    }
    id_t cls = K("IDSignBridge");
    const char *sel = "signInstallWithUrl:name:bundleId:version:completion:";
    if (!cls || !respondsTo(cls, sel)) {
        showNotice("签名模块不可用", "此安装包不含签名模块，无法签名安装。", 2);
        return;
    }
    mxClose(&g_dlPanel);
    dbNote("开始签名安装，进度在提示里看…");
    (void)name; /* 不拿文件名改 App 显示名,包内 Info.plist 为准 */
    void (^done)(id_t) = ^(id_t json) {
        const char *j = json ? utf8(json) : "";
        if (!j) j = "";
        if (strstr(j, "\"stage\":\"done\"") ||
            strstr(j, "\"stage\": \"done\""))
            dbNote("签名完成，已拉起系统安装确认");
        else if (strstr(j, "\"ok\":false") ||
                 strstr(j, "\"ok\": false")) {
            /* error 字段原文透出,不吞原因 */
            const char *e = strstr(j, "\"error\"");
            char msg[420];
            snprintf(msg, sizeof(msg), "签名安装失败：%s",
                     e ? e : "未知原因");
            showNotice("签名安装", msg, 2);
        }
    };
    ((void (*)(id_t, SEL_T, id_t, id_t, id_t, id_t, void *))objc_msgSend)(
        cls, S(sel), ns(path), ns(""), ns(""), ns(""),
        (void *)done);
    crumbLog("下载管理 IPA 签名安装 dl.signinstall");
}
static void dlRowMenu(int idx) {
    if (idx < 0 || idx >= g_dlItemN) return;
    DlItem it = g_dlItems[idx];   /* 拷贝:菜单期间列表可能刷新 */
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    char path[MAX_PATH] = "";
    if (it.rec.file[0])
        dlFilePath(it.rec.file, path, sizeof(path));
    (void)dir;
    const char *items[7];
    int n = 0, act[7];
    if (it.exists) { int c0 = dlItemCat(&it);
                     items[n] = (c0 == 1 || c0 == 2) ? "预览" : "打开";
                     act[n++] = 0;
                     items[n] = "分享"; act[n++] = 1;
                     /* 已下载 IPA 直接签名安装(本地文件,不重新下载) */
                     if (extIs(it.rec.file[0] ? it.rec.file : it.rec.name,
                               "ipa")) {
                         items[n] = "签名安装"; act[n++] = 5; } }
    items[n] = (it.exists && it.rec.status == 0) ? "重新下载…" : "失败重试";
    act[n++] = 2;
    items[n] = "删除"; act[n++] = 3;
    items[n] = "取消"; act[n++] = 4;
    char *pc = dbDup(path);
    DlItem *copy = (DlItem *)malloc(sizeof(DlItem));
    if (copy) *copy = it;
    int *actCopy = (int *)malloc(sizeof(int) * 7);
    if (actCopy) memcpy(actCopy, act, sizeof(int) * 7);
    /* build335 菜单标题图片/视频不显image占位名,文件/图标包保留 */
    { int c0 = dlItemCat(&it);
      dbMenuShow(c0 == 1 ? "图片" : c0 == 2 ? "视频" : it.rec.name,
                 items, n, ^(int r) {
        if (r >= 0 && r < n && copy && actCopy) {
            if (actCopy[r] == 0)
                dlOpenFile(pc, copy->rec.file[0] ? copy->rec.file
                                                 : copy->rec.name);
            else if (actCopy[r] == 1) {
                if (fileOk(pc)) { id_t p = ns(pc); discSharePaths(&p, 1); }
                else showNotice("文件已不在",
                                "这个文件已经不在下载目录里了。", 2);
            }
            else if (actCopy[r] == 2) dlRedownload(copy);
            else if (actCopy[r] == 3) dlDeleteItem(copy);
            else if (actCopy[r] == 5) dlSignInstallLocal(pc, copy->rec.name);
        }
        free(pc); free(copy); free(actCopy);
    }); }
}
static void dlClearFailed(void) {
    dlRecLoad();
    int removed = 0;
    for (int i = 0; i < g_dlRecN; i++) {
        if (g_dlRecs[i].status == 1 || g_dlRecs[i].status == 2) { /* 保留4已导入 */
            memmove(&g_dlRecs[i], &g_dlRecs[i + 1],
                    sizeof(DlRec) * (size_t)(g_dlRecN - i - 1));
            g_dlRecN--; i--; removed++;
        }
    }
    if (removed > 0 || g_dlRecTrimmed) dlRecSave();
    dlRender();
    char t[120];
    snprintf(t, sizeof(t), removed > 0
                 ? "已清理 %d 条失败/取消记录" : "没有失败/取消记录可清理",
             removed);
    dbNote(t);
}


/* ---------- 网盘直链解析下载(下载管理子功能) ----------
   粘贴分享链接(可带提取码)解析直链下载进 muse-downloads 并记录。
   支持:文件直链、蓝奏云公开分享、公开分享页内嵌直链/JSON 下载地址。
   百度/阿里/夸克/UC/迅雷/微云等需登录的网盘不绕过登录/付费限制:
   页面解析不到公开直链时明示失败原因并记录,不假报成功。 */
static id_t g_dlPanView;
static id_t g_dlPanPh;   /* 智能提示占位(灰字,输入即消失,非真文字) */
static char g_dlPanText[2048];
/* g_dlPanStatus定义提前到后台下载引擎段 */
/* 占位显隐:空显灰字提示,有字隐藏;同步真实文本 */
void dlPanTextChanged(id_t tv) {
    if (!tv || tv != g_dlPanView) return;
    const char *t = utf8(m0(tv, "text"));
    snprintf(g_dlPanText, sizeof(g_dlPanText), "%s", t ? t : "");
    if (g_dlPanPh) vBool(g_dlPanPh, "setHidden:", g_dlPanText[0] ? 1 : 0);
}
/* 存储路径设置(2026-12-26 03:27用户定):下载管理内显示当前路径,
   点选择文件夹调系统文件选择指定文件夹,书签存 SQLite KV,
   后续下载存指定文件夹;恢复默认回 muse-downloads。
   展开界面/按钮同其他工具统一令牌(CE_BTN_H/CE_BTN_FS/btnPrimary/btnGhost) */
static void dlDirRenderCard(double *yInOut) {
    double cw = g_dlPanel.contentW, y = *yInOut;
    mxLabel(&g_dlPanel, 20, y, cw - 40, 24, "存储路径",
            16, 0.36, ceInk(), 1);
    y += 28;
    char disp[MAX_PATH + 220], line[MAX_PATH + 260];
    dlDirDisplay(disp, sizeof(disp));
    snprintf(line, sizeof(line), "当前路径：%s", disp);
    { /* build332 自定义长路径按估宽给行数,不2行截断看不全 */
      double estW = 0;
      for (const unsigned char *q = (const unsigned char *)line; *q; ) {
          if (*q < 0x80) { estW += 6.6; q++; }
          else if ((*q & 0xE0) == 0xC0) { estW += 12; q += 2; }
          else if ((*q & 0xF0) == 0xE0) { estW += 12; q += 3; }
          else { estW += 12; q += 4; }
      }
      int lines = (int)(estW / (cw - 40)) + 1;
      if (lines < 2) lines = 2; if (lines > 4) lines = 4;
      mxLabel(&g_dlPanel, 20, y, cw - 40, lines * 18, line, 12, 0.06,
              ceMuted(), lines);
      y += lines * 18 + 4; }
    double bw = (cw - 16) / 2.0;
    id_t pick = btnPrimary("选择文件夹", RECT(4, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(pick);
    newTap(pick, "doMuse:", MX_TAG_DL_DIR_PICK);
    v1(g_dlPanel.content, "addSubview:", pick);
    id_t reset = btnGhost("恢复默认", RECT(12 + bw, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(reset);
    if (!dlDirIsCustom() && respondsTo(reset, "setAlpha:"))
        ((void (*)(id_t, SEL_T, double))objc_msgSend)(reset, S("setAlpha:"), 0.45);
    newTap(reset, "doMuse:", MX_TAG_DL_DIR_RESET);
    v1(g_dlPanel.content, "addSubview:", reset);
    y += 46;
    /* 选当前文件夹说明(2026-12-26 03:37用户:点文件夹一直进下一级,
       不让选这个文件夹):系统选择器点文件夹=进入,选当前文件夹靠
       右上角「打开」,必须明示免得一直点到最后一个目录 */
    mxLabel(&g_dlPanel, 20, y, cw - 40, 34,
            "选法：点文件夹进入，进到目标文件夹后点右上角「打开」，就是选当前文件夹。",
            12, 0.06, ceMuted(), 2);
    y += 40;
    *yInOut = y;
}
static void dlDirPickTap(void) {
    /* 系统文件选择指定文件夹:public.folder + asCopy=NO,
       拿安全作用域原 URL 才能存书签长期写;复制模式只给副本没用 */
    static const char *const kFolderTypes[] = { "public.folder" };
    id_t picker = ceDocPickerEx(kFolderTypes, 1, 0);
    if (!picker) { dbNote("系统文件选择器打不开，稍后再试"); return; }
    v1(picker, "setDelegate:", g_actionTarget);
    vBool(picker, "setAllowsMultipleSelection:", 0);
    id_t window = ceKeyWindow();
    id_t host = window ? m0(window, "rootViewController") : NULL;
    if (!host) { dbNote("系统文件选择器打不开，稍后再试"); return; }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:"))
            v1(pop, "setSourceView:", m0(host, "view"));
    }
    /* 取消/下拉关闭(2026-12-26 03:36截图:文件夹模式无取消钮,
       点打开选完系统不自动关,困在选择器返回不了):
       pageSheet+非模态锁定,下拉手势可关;presentationController
       delegate 收下拉取消复位;打开/取消回调里主动 dismiss。 */
    if (respondsTo(picker, "setModalPresentationStyle:"))
        ((void (*)(id_t, SEL_T, long))objc_msgSend)(
            picker, S("setModalPresentationStyle:"), 1); /* pageSheet */
    if (respondsTo(picker, "setModalInPresentation:"))
        vBool(picker, "setModalInPresentation:", 0);
    if (respondsTo(picker, "sheetPresentationController")) {
        id_t sheet = m0(picker, "sheetPresentationController");
        if (sheet && respondsTo(sheet, "setPrefersGrabberVisible:"))
            vBool(sheet, "setPrefersGrabberVisible:", 1);
    }
    if (respondsTo(picker, "presentationController")) {
        id_t pc = m0(picker, "presentationController");
        if (pc && respondsTo(pc, "setDelegate:"))
            v1(pc, "setDelegate:", g_actionTarget);
    }
    /* 选择器内悬浮提示(03:37):点文件夹只会进入下一级,选当前
       文件夹必须点右上角「打开」;提示条不挡触摸,贴底部上方 */
    { id_t pv = m0(picker, "view");
      if (pv) {
          CGRect_t sb = screenBounds();
          double bw2 = sb.size.w - 32;
          id_t banner = initFrame(C("UIView"),
                                  RECT(16, sb.size.h - 190, bw2, 52));
          if (banner) {
              applyGlass(banner, 26, ceCard(), 0.10, 0, ceCard());
              vBool(banner, "setUserInteractionEnabled:", 0);
              id_t bl = newLabel(banner, 14, 6, bw2 - 28, 40,
                  "进到目标文件夹后，点右上角「打开」= 选当前文件夹",
                  13, 0.36, ceInk());
              if (bl) {
                  v1Long(bl, "setTextAlignment:", 1);
                  v1Long(bl, "setNumberOfLines:", 2);
              }
              v1(pv, "addSubview:", banner);
          }
      } }
    g_pickMode = 11;
    crumbLog("下载存储路径:调系统文件选择指定文件夹 选当前文件夹点打开");
    dbNote("进到目标文件夹后，点右上角「打开」就是选当前文件夹");
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
}
static void dlDirPickedURL(id_t url) {
    if (!url) { dbNote("已取消选择文件夹"); return; }
    if (dlDirSetPicked(url)) {
        char disp[MAX_PATH + 220], t[MAX_PATH + 300];
        dlDirDisplay(disp, sizeof(disp));
        snprintf(t, sizeof(t), "存储路径已设置：%s，后续下载存这里", disp);
        dbNote(t);
        if (g_dlPanel.panel) dlRender();
    } else {
        showNotice("存储路径设置失败",
                   "这个文件夹存不了书签或不可写，换一个文件夹再试。", 2);
    }
}
static void dlDirResetTap(void) {
    if (!dlDirIsCustom()) { dbNote("已经是默认路径 muse-downloads"); return; }
    dlDirResetDefault();
    dbNote("存储路径已恢复默认 muse-downloads");
    if (g_dlPanel.panel) dlRender();
}
static void dlPanRenderCard(double *yInOut) {
    /* 文字统一:左对齐线 x=20(标题/占位/状态/空态/行名),字号 16/14/12 */
    double cw = g_dlPanel.contentW, y = *yInOut;
    mxLabel(&g_dlPanel, 20, y, cw - 40, 24, "网盘直链解析下载",
            16, 0.36, ceInk(), 1);
    y += 28;
    g_dlPanView = initFrame(C("UITextView"), RECT(4, y, cw - 8, 72));
    v1(g_dlPanView, "setFont:",
       mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.06));
    v1(g_dlPanView, "setTextColor:", ceInk());
    v1(g_dlPanView, "setTintColor:", ceAccent());
    v1(g_dlPanView, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (respondsTo(g_dlPanView, "setTextContainerInset:")) {
        UIEdgeInsets_t ins = { 12.0, 12.0, 12.0, 12.0 };
        ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
            g_dlPanView, S("setTextContainerInset:"), ins);
    }
    { id_t tc = m0(g_dlPanView, "textContainer");
      if (tc) ((void (*)(id_t, SEL_T, double))objc_msgSend)(
          tc, S("setLineFragmentPadding:"), 0.0); }
    applyGlass(g_dlPanView, DB_CONV_RADIUS, ceCard(), 0.10, 0, ceCard());
    dbConvRadius(g_dlPanView);
    v1(g_dlPanView, "setText:", ns(g_dlPanText));
    if (g_actionTarget && respondsTo(g_dlPanView, "setDelegate:"))
        v1(g_dlPanView, "setDelegate:", g_actionTarget);
    v1(g_dlPanView, "setAccessibilityLabel:", ns("网盘分享链接输入框"));
    v1(g_dlPanel.content, "addSubview:", g_dlPanView);
    g_dlPanPh = newLabel(g_dlPanel.content, 20, y + 12, cw - 40, 20,
                         "粘贴网盘分享链接，可带提取码",
                         14, 0.06, ceMuted());
    vBool(g_dlPanPh, "setAdjustsFontSizeToFitWidth:", 0);
    vBool(g_dlPanPh, "setUserInteractionEnabled:", 0);
    vBool(g_dlPanPh, "setHidden:", g_dlPanText[0] ? 1 : 0);
    y += 80;
    double bw = (cw - 24) / 3.0;
    id_t paste = btnGhost("从剪贴板粘贴", RECT(4, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(paste);
    newTap(paste, "doMuse:", MX_TAG_DL_PAN_PASTE);
    v1(g_dlPanel.content, "addSubview:", paste);
    id_t clear = btnGhost("清空链接", RECT(12 + bw, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(clear);
    newTap(clear, "doMuse:", MX_TAG_DL_PAN_CLEAR);
    v1(g_dlPanel.content, "addSubview:", clear);
    id_t parse = btnPrimary(g_dlPanBusy ? "解析下载中…" : "解析并下载",
                            RECT(20 + bw * 2, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(parse);
    newTap(parse, "doMuse:", MX_TAG_DL_PAN_PARSE);
    v1(g_dlPanel.content, "addSubview:", parse);
    y += 50;
    { /* build332 失败原因长文按估宽给行数,不2行截断吞尾 */
      const char *st = g_dlPanStatus[0] ? g_dlPanStatus :
          "支持文件直链、蓝奏云与公开分享页；需登录的网盘解析不到会明示原因。";
      double estW = 0;
      for (const unsigned char *q = (const unsigned char *)st; *q; ) {
          if (*q < 0x80) { estW += 6.6; q++; }
          else if ((*q & 0xE0) == 0xC0) { estW += 12; q += 2; }
          else if ((*q & 0xF0) == 0xE0) { estW += 12; q += 3; }
          else { estW += 12; q += 4; }
      }
      int lines = (int)(estW / (cw - 40)) + 1;
      if (lines < 2) lines = 2; if (lines > 4) lines = 4;
      mxLabel(&g_dlPanel, 20, y, cw - 40, lines * 18, st, 12, 0.06,
              ceMuted(), lines);
      y += lines * 18 + 8; }
    *yInOut = y;
}
static void dlPanClearTap(void) {
    g_dlPanText[0] = 0;
    g_dlPanStatus[0] = 0;
    dlRender();
    dbNote("已清空链接");
}
static void dlPanPasteTap(void) {
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    const char *t = pb ? utf8(m0(pb, "string")) : NULL;
    if (!t || !t[0]) { dbNote("剪贴板里没有文字链接"); return; }
    snprintf(g_dlPanText, sizeof(g_dlPanText), "%s", t);
    dlRender();
    dbNote("已粘贴分享链接");
}
static int dlPanExtract(const char *text, char *url, size_t ucap,
                        char *code, size_t ccap) {
    url[0] = 0; code[0] = 0;
    if (!text) return 0;
    const char *h = strstr(text, "https://");
    const char *h2 = strstr(text, "http://");
    if (!h || (h2 && h2 < h)) h = h2;
    if (!h) return 0;
    size_t n = 0;
    while (h[n] && h[n] != ' ' && h[n] != '\n' && h[n] != '\r' &&
           h[n] != '\t' && h[n] != '"' && h[n] != '\'' && h[n] != '<' &&
           h[n] != '>' && n + 1 < ucap) n++;
    memcpy(url, h, n); url[n] = 0;
    while (n > 0 && strchr(").,;", url[n - 1])) url[--n] = 0;
    const char *keys[] = { "提取码", "访问码", "密码", "pwd=", "code=", NULL };
    for (int i = 0; keys[i] && !code[0]; i++) {
        const char *k = strstr(text, keys[i]);
        if (!k) continue;
        k += strlen(keys[i]);
        while (*k == ' ' || *k == ':' || *k == '=') k++;
        if (!strncmp(k, "：", 3)) k += 3;
        size_t m = 0;
        while (k[m] && ((k[m] >= '0' && k[m] <= '9') ||
               (k[m] >= 'a' && k[m] <= 'z') ||
               (k[m] >= 'A' && k[m] <= 'Z')) && m + 1 < ccap) m++;
        if (m >= 3) { memcpy(code, k, m); code[m] = 0; }
    }
    return url[0] != 0;
}
static void dlPanHost(const char *url, char *out, size_t cap) {
    const char *h = strstr(url, "://");
    h = h ? h + 3 : url;
    size_t n = 0;
    while (h[n] && h[n] != '/' && h[n] != '?' && h[n] != ':' && n + 1 < cap) n++;
    memcpy(out, h, n); out[n] = 0;
}
static char *dlPanFetch(const char *url, const char *referer,
                        const char *postBody, int *statusOut,
                        char *ctOut, size_t ctCap) {
    if (statusOut) *statusOut = 0;
    if (ctOut && ctCap) ctOut[0] = 0;
    id_t u = m1(K("NSURL"), "URLWithString:", ns(url));
    if (!u) return NULL;
    id_t req = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"),
        S("requestWithURL:cachePolicy:timeoutInterval:"), u, 0UL, 30.0);
    if (!req) return NULL;
    m2(req, "setValue:forHTTPHeaderField:",
       ns("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) "
          "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 "
          "Mobile/15E148 Safari/604.1"), ns("User-Agent"));
    if (referer && referer[0])
        m2(req, "setValue:forHTTPHeaderField:", ns(referer), ns("Referer"));
    if (postBody) {
        v1(req, "setHTTPMethod:", ns("POST"));
        m2(req, "setValue:forHTTPHeaderField:",
           ns("application/x-www-form-urlencoded"), ns("Content-Type"));
        v1(req, "setHTTPBody:",
           m2(K("NSData"), "dataWithBytes:length:", (id_t)postBody,
              (id_t)(unsigned long)strlen(postBody)));
    }
    int acq = httpAcquire();
    id_t resp = NULL;
    id_t data = acq ? ceHttpSync(req, &resp, 35.0) : NULL;
    if (statusOut && resp && respondsTo(resp, "statusCode"))
        *statusOut = (int)mLL(resp, "statusCode");
    if (ctOut && ctCap && resp) {
        id_t ct = m1(resp, "valueForHTTPHeaderField:", ns("Content-Type"));
        snprintf(ctOut, ctCap, "%s", utf8(ct));
    }
    if (resp) v0(resp, "release");
    if (acq) httpRelease();
    if (!data) return NULL;
    unsigned long len = lengthOf(data);
    if (len > (8UL << 20)) { v0(data, "release"); return NULL; }
    char *out = (char *)malloc(len + 1);
    if (out) {
        memcpy(out, m0(data, "bytes"), len); out[len] = 0;
    }
    v0(data, "release");
    return out;
}
static void dlPanUnescape(char *s) {
    char *r = s, *w = s;
    while (*r) {
        if (r[0] == '\\' && r[1] == '/') { *w++ = '/'; r += 2; }
        else if (!strncmp(r, "&amp;", 5)) { *w++ = '&'; r += 5; }
        else if (!strncmp(r, "\\u0026", 6)) { *w++ = '&'; r += 6; }
        else *w++ = *r++;
    }
    *w = 0;
}
static int dlPanFileExt(const char *url) {
    char low[1024];
    snprintf(low, sizeof(low), "%s", url);
    for (char *q = low; *q; q++)
        if (*q >= 'A' && *q <= 'Z') *q += 32;
    char *qm = strchr(low, '?'); if (qm) *qm = 0;
    const char *exts[] = { ".zip", ".ipa", ".apk", ".rar", ".7z", ".pdf",
        ".mp4", ".mov", ".mp3", ".png", ".jpg", ".jpeg", ".dmg", ".exe",
        ".tar", ".gz", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx",
        ".txt", ".epub", NULL };
    size_t len = strlen(low);
    for (int i = 0; exts[i]; i++) {
        size_t el = strlen(exts[i]);
        if (len > el && !strcmp(low + len - el, exts[i])) return 1;
    }
    return 0;
}
static int dlPanLoginHost(const char *host) {
    const char *hs[] = { "pan.baidu.com", "aliyundrive.com", "alipan.com",
        "pan.quark.cn", "drive.uc.cn", "pan.xunlei.com", "weiyun.com",
        "123pan.com", "123684.com", NULL };
    for (int i = 0; hs[i]; i++)
        if (strstr(host, hs[i])) return 1;
    return 0;
}
/* 从分享页 HTML/JSON 里挑最像文件直链的候选 */
static int dlPanPickCandidate(const char *html, const char *shareHost,
                              char *out, size_t cap) {
    int best = -1;
    const char *p = html;
    while ((p = strstr(p, "http")) != NULL) {
        if (strncmp(p, "https://", 8) && strncmp(p, "http://", 7)) { p += 4; continue; }
        char cand[1024]; size_t n = 0;
        while (p[n] && p[n] != '"' && p[n] != '\'' && p[n] != '<' &&
               p[n] != '>' && p[n] != ' ' && p[n] != '\\' &&
               n + 1 < sizeof(cand)) n++;
        memcpy(cand, p, n); cand[n] = 0;
        dlPanUnescape(cand);
        p += n > 0 ? n : 4;
        char host[160]; dlPanHost(cand, host, sizeof(host));
        if (!strcmp(host, shareHost) && !dlPanFileExt(cand)) continue;
        if (strstr(cand, ".css") || strstr(cand, ".js") ||
            strstr(cand, "favicon") || strstr(cand, "/logo")) continue;
        int score = 0;
        if (dlPanFileExt(cand)) score += 60;
        if (strstr(cand, "download")) score += 30;
        if (strstr(cand, "sign=") || strstr(cand, "token")) score += 10;
        if (score > best && score >= 30) {
            best = score;
            snprintf(out, cap, "%s", cand);
        }
    }
    return best >= 30;
}
static int dlPanVar(const char *html, const char *name,
                    char *out, size_t cap) {
    const char *p = html;
    size_t nl = strlen(name);
    while ((p = strstr(p, name)) != NULL) {
        /* 词边界:sign不被websign截胡,ajaxdata不被xajaxdata截胡 */
        int idc0 = (name[0] >= 'a' && name[0] <= 'z') ||
                   (name[0] >= 'A' && name[0] <= 'Z') || name[0] == '_';
        int idc1 = (name[nl - 1] >= 'a' && name[nl - 1] <= 'z') ||
                   (name[nl - 1] >= 'A' && name[nl - 1] <= 'Z') ||
                   (name[nl - 1] >= '0' && name[nl - 1] <= '9') ||
                   name[nl - 1] == '_';
        char before = p > html ? p[-1] : 0, after = p[nl];
        int bId = (before >= 'a' && before <= 'z') ||
                  (before >= 'A' && before <= 'Z') ||
                  (before >= '0' && before <= '9') || before == '_';
        int aId = (after >= 'a' && after <= 'z') ||
                  (after >= 'A' && after <= 'Z') ||
                  (after >= '0' && after <= '9') || after == '_';
        if ((idc0 && bId) || (idc1 && aId)) { p += nl; continue; }
        const char *q = p + nl;
        while (*q == ' ' || *q == '=') q++;
        if (*q == '\'' || *q == '"') {
            q++;
            size_t n = 0;
            while (q[n] && q[n] != '\'' && q[n] != '"' && n + 1 < cap) n++;
            if (n > 0) { memcpy(out, q, n); out[n] = 0; return 1; }
        }
        p += nl;
    }
    return 0;
}
static void dlPanFormEnc(const char *in, char *out, size_t cap) {
    size_t w = 0;
    for (const unsigned char *p = (const unsigned char *)(in ? in : "");
         *p && w + 4 < cap; p++) {
        unsigned char c = *p;
        int unres = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                    (c >= '0' && c <= '9') || c == '-' || c == '_' ||
                    c == '.' || c == '~';
        if (unres) out[w++] = (char)c;
        else w += (size_t)snprintf(out + w, cap - w, "%%%02X", c);
    }
    out[w] = 0;
}
static int dlPanResolveLanzou(const char *url, const char *code,
                              char *direct, size_t dcap,
                              char *err, size_t ecap) {
    int status = 0;
    char *html = dlPanFetch(url, NULL, NULL, &status, NULL, 0);
    if (!html) {
        snprintf(err, ecap, "蓝奏分享页打不开（HTTP %d）", status);
        return 0;
    }
    char host[160]; dlPanHost(url, host, sizeof(host));
    char fnUrl[1024] = "";
    const char *fr = strstr(html, "iframe");
    if (fr) {
        const char *src = strstr(fr, "src=");
        if (src) {
            src += 4;
            while (*src == ' ' || *src == '"' || *src == '\'') src++;
            size_t n = 0;
            while (src[n] && src[n] != '"' && src[n] != '\'' &&
                   src[n] != ' ' && n + 1 < sizeof(fnUrl)) n++;
            char rel[512]; memcpy(rel, src, n); rel[n] = 0;
            if (!strncmp(rel, "http", 4)) snprintf(fnUrl, sizeof(fnUrl), "%s", rel);
            else snprintf(fnUrl, sizeof(fnUrl), "https://%s%s%s", host,
                          rel[0] == '/' ? "" : "/", rel);
        }
    }
    free(html);
    if (!fnUrl[0]) {
        snprintf(err, ecap, code[0]
            ? "蓝奏链接需提取码验证，页面没给出下载入口，核对提取码后重试"
            : "蓝奏页面没找到下载入口，可能已失效或需提取码");
        return 0;
    }
    char *fn = dlPanFetch(fnUrl, url, NULL, &status, NULL, 0);
    if (!fn) {
        snprintf(err, ecap, "蓝奏下载页打不开（HTTP %d）", status);
        return 0;
    }
    char sign[256] = "", ajax[256] = "", websign[256] = "", ves[32] = "1";
    dlPanVar(fn, "sign", sign, sizeof(sign));
    dlPanVar(fn, "ajaxdata", ajax, sizeof(ajax));
    dlPanVar(fn, "websign", websign, sizeof(websign));
    dlPanVar(fn, "ves", ves, sizeof(ves));
    free(fn);
    if (!sign[0]) {
        snprintf(err, ecap, "蓝奏下载页没解析到签名，可能需提取码或链接已失效");
        return 0;
    }
    char eSign[768], eAjax[768], eWeb[768], eVes[96], ePwd[256];
    dlPanFormEnc(sign, eSign, sizeof(eSign));
    dlPanFormEnc(ajax, eAjax, sizeof(eAjax));
    dlPanFormEnc(websign, eWeb, sizeof(eWeb));
    dlPanFormEnc(ves, eVes, sizeof(eVes));
    dlPanFormEnc(code, ePwd, sizeof(ePwd));
    char body[3072];
    snprintf(body, sizeof(body),
             "action=downprocess&sign=%s&ajaxdata=%s&websign=%s&ves=%s&pwd=%s",
             eSign, eAjax, eWeb, eVes, ePwd);
    char api[512];
    snprintf(api, sizeof(api), "https://%s/ajaxm.php", host);
    char *js = dlPanFetch(api, fnUrl, body, &status, NULL, 0);
    if (!js) {
        snprintf(err, ecap, "蓝奏解析接口无响应（HTTP %d）", status);
        return 0;
    }
    char dom[512] = "", surl[512] = "";
    dlPanVar(js, "\"dom\"", dom, sizeof(dom));
    dlPanVar(js, "\"url\"", surl, sizeof(surl));
    dlPanUnescape(dom); dlPanUnescape(surl);
    free(js);
    if (!dom[0] || !surl[0]) {
        snprintf(err, ecap, "蓝奏解析失败，可能提取码不对或链接已失效");
        return 0;
    }
    snprintf(direct, dcap, "%s/file/%s", dom, surl);
    return 1;
}
static void dlPanSanitizeName(const char *in, char *out, size_t cap) {
    snprintf(out, cap, "%s", in && in[0] ? in : "网盘文件");
    for (char *q = out; *q; q++)
        if (*q == '/' || *q == '\\' || *q == ':' || *q == '\n') *q = '_';
    if (!strchr(out, '.')) {
        size_t l = strlen(out);
        snprintf(out + l, cap - l, ".bin");
    }
}
static void dlPanFinish(int ok, const char *msg) {
    g_dlPanBusy = 0;
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus), "%s", msg);
    mxTickMain(4);
}
static unsigned long long dlPanHash64(const char *s) {
    unsigned long long h = 1469598103934665603ULL;
    while (*s) { h ^= (unsigned char)*s++; h *= 1099511628211ULL; }
    return h;
}
static void dlPanDownloadSingle(const char *direct, const char *referer,
                          const char *shareUrl) {
    (void)shareUrl;
    /* 真后台下载:background session+落盘job,切后台继续下;
       完成bgProcessMain落盘改名+记录。进度百分比写状态行。 */
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    BgJob job; memset(&job, 0, sizeof(job));
    snprintf(job.key, sizeof(job.key), "pan-%016llx",
             dlPanHash64(direct));
    job.kind = BGDL_PAN; job.packIdx = -1; job.segIdx = -1;
    snprintf(job.url, sizeof(job.url), "%s", direct);
    snprintf(job.referer, sizeof(job.referer), "%s",
             referer ? referer : "");
    snprintf(job.dest, sizeof(job.dest), "%s/.bg-%s.part", dir, job.key);
    snprintf(job.name, sizeof(job.name), "%s", "网盘文件");
    int rc = bgAddJob(&job);
    if (rc == 2) {
        snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                 "这个文件已在后台下载中 %lld%%，切后台也会继续下。",
                 g_bgPanTotal > 0 ? g_bgPanGot * 100 / g_bgPanTotal : 0);
        mxTickMain(4);
        return;
    }
    if (rc <= 0) {
        dlRecAdd("网盘文件", "", 0, 1, "网盘直链 · 后台下载通道不可用");
        dlPanFinish(0, "后台下载通道不可用，已记录到下载管理。");
        return;
    }
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
             "后台下载中 0%%（切后台继续下，进度不丢）");
    mxTickMain(4);
}

/* 多线程分片并发下载:合法范围内拉满带宽,不破解网盘限速/会员校验;
   服务端限速时速度以服务端为准,状态明示。支持 Range 才分片,
   分片文件保留实现断点续传,下完合并清理。 */
#define DL_PAN_THREADS 8
typedef struct {
    char url[1400]; char referer[1024]; char name[200];
    long long total; long long done; long long started;
    long long lastTick; int fail; int resumed;
    long long segStart[DL_PAN_THREADS], segEnd[DL_PAN_THREADS];
    char segPath[DL_PAN_THREADS][MAX_PATH];
    char etag[256]; char lastMod[128]; char metaPath[MAX_PATH];
    int threads;
} DlPanJob;
static DlPanJob g_dlPanJob;
static id_t dlPanRangeFetch(const char *url, const char *referer,
                            long long from, long long to,
                            int *statusOut, char *nameOut, size_t nameCap,
                            long long *totalOut,
                            char *etagOut, size_t etagCap,
                            char *lastModOut, size_t lastModCap) {
    if (statusOut) *statusOut = 0;
    id_t u = m1(K("NSURL"), "URLWithString:", ns(url));
    if (!u) return NULL;
    id_t req = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"),
        S("requestWithURL:cachePolicy:timeoutInterval:"), u, 0UL, 120.0);
    if (!req) return NULL;
    m2(req, "setValue:forHTTPHeaderField:",
       ns("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) "
          "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 "
          "Mobile/15E148 Safari/604.1"), ns("User-Agent"));
    if (referer && referer[0])
        m2(req, "setValue:forHTTPHeaderField:", ns(referer), ns("Referer"));
    char range[80];
    snprintf(range, sizeof(range), "bytes=%lld-%lld", from, to);
    m2(req, "setValue:forHTTPHeaderField:", ns(range), ns("Range"));
    int acq = httpAcquire();
    id_t resp = NULL;
    id_t data = acq ? ceHttpSync(req, &resp, 125.0) : NULL;
    if (statusOut && resp && respondsTo(resp, "statusCode"))
        *statusOut = (int)mLL(resp, "statusCode");
    if (nameOut && nameCap && resp) {
        const char *sug = utf8(m0(resp, "suggestedFilename"));
        if (sug && sug[0]) snprintf(nameOut, nameCap, "%s", sug);
    }
    if (totalOut && resp) {
        id_t cr = m1(resp, "valueForHTTPHeaderField:", ns("Content-Range"));
        const char *crs = utf8(cr);
        const char *slash = crs ? strrchr(crs, '/') : NULL;
        if (slash && slash[1]) *totalOut = atoll(slash + 1);
        else {
            id_t cl = m1(resp, "valueForHTTPHeaderField:", ns("Content-Length"));
            if (cl) *totalOut = atoll(utf8(cl));
        }
    }
    if (etagOut && etagCap && resp) {
        const char *e = utf8(m1(resp, "valueForHTTPHeaderField:",
                                ns("ETag")));
        snprintf(etagOut, etagCap, "%s", e ? e : "");
    }
    if (lastModOut && lastModCap && resp) {
        const char *lm = utf8(m1(resp, "valueForHTTPHeaderField:",
                                 ns("Last-Modified")));
        snprintf(lastModOut, lastModCap, "%s", lm ? lm : "");
    }
    if (resp) v0(resp, "release");
    if (acq) httpRelease();
    return data;
}
static void dlPanSpeedStatus(void) {
    long long now = (long long)time(NULL);
    long long last = __sync_fetch_and_add(&g_dlPanJob.lastTick, 0);
    if (now == last) return;
    if (!__sync_bool_compare_and_swap(&g_dlPanJob.lastTick, last, now)) return;
    long long done = __sync_fetch_and_add(&g_dlPanJob.done, 0);
    long long elapsed = now - g_dlPanJob.started;
    if (elapsed < 1) elapsed = 1;
    char doneS[40], totS[40], spdS[40];
    dbFmtSize((unsigned long long)done, doneS, sizeof(doneS));
    dbFmtSize((unsigned long long)g_dlPanJob.total, totS, sizeof(totS));
    dbFmtSize((unsigned long long)(done / elapsed), spdS, sizeof(spdS));
    int pct = g_dlPanJob.total > 0
        ? (int)(done * 100 / g_dlPanJob.total) : 0;
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
             "多线程下载中 %d%% · %s/%s · %s/s · %d 线程%s",
             pct, doneS, totS, spdS, g_dlPanJob.threads,
             g_dlPanJob.resumed ? " · 断点续传" : "");
    mxTickMain(4);
}
typedef struct { int idx; } DlPanSegArg;
static void *dlPanSegWorker(void *arg) {
    int idx = ((DlPanSegArg *)arg)->idx;
    free(arg);
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    long long start = g_dlPanJob.segStart[idx];
    long long end = g_dlPanJob.segEnd[idx];
    long long have = dbFileSize(g_dlPanJob.segPath[idx]);
    if (have < 0) have = 0;
    if (have > end - start + 1) { unlink(g_dlPanJob.segPath[idx]); have = 0; }
    if (have > 0) {
        g_dlPanJob.resumed = 1;
        __sync_fetch_and_add(&g_dlPanJob.done, (long)have);
    }
    FILE *fp = fopen(g_dlPanJob.segPath[idx], have > 0 ? "ab" : "wb");
    if (!fp) { __sync_fetch_and_add(&g_dlPanJob.fail, 1); goto out; }
    {
        long long pos = start + have;
        int retries = 0;
        while (pos <= end) {
            long long chunkEnd = pos + (2LL << 20) - 1;
            if (chunkEnd > end) chunkEnd = end;
            int status = 0; char etagNow[256] = "";
            id_t data = dlPanRangeFetch(g_dlPanJob.url, g_dlPanJob.referer,
                                        pos, chunkEnd, &status,
                                        NULL, 0, NULL,
                                        etagNow, sizeof(etagNow),
                                        NULL, 0);
            long long want = chunkEnd - pos + 1;
            /* 下载途中文件被换(ETag变)不许把新旧字节拼一起 */
            int etagBad = g_dlPanJob.etag[0] && etagNow[0] &&
                          strcmp(g_dlPanJob.etag, etagNow) != 0;
            if (!data || status != 206 || etagBad ||
                (long long)lengthOf(data) != want) {
                if (data) v0(data, "release");
                if (++retries > 3) {
                    __sync_fetch_and_add(&g_dlPanJob.fail, 1);
                    break;
                }
                usleep(400000);
                continue;
            }
            retries = 0;
            fwrite(m0(data, "bytes"), 1, (size_t)want, fp);
            fflush(fp);
            v0(data, "release");
            __sync_fetch_and_add(&g_dlPanJob.done, (long)want);
            pos = chunkEnd + 1;
            dlPanSpeedStatus();
        }
    }
    fclose(fp);
out:
    if (pool) v0(pool, "drain");
    return NULL;
}
/* 续传身份:分片文件名只作定位,能不能续由 meta 校验决定——完整 URL、
   总大小、分片布局必须全等,ETag/Last-Modified 两边都有时必须全等。
   只认 32 位 hash 时碰撞/同链换文件会把别人的分片拼进来。 */
static void dlPanMetaWrite(void) {
    FILE *fp = fopen(g_dlPanJob.metaPath, "wb");
    if (!fp) return;
    char etag[256], lm[128];
    snprintf(etag, sizeof(etag), "%s", g_dlPanJob.etag);
    snprintf(lm, sizeof(lm), "%s", g_dlPanJob.lastMod);
    for (char *q = etag; *q; q++) if (*q == '\n' || *q == '\r') *q = ' ';
    for (char *q = lm; *q; q++) if (*q == '\n' || *q == '\r') *q = ' ';
    long long segLen = g_dlPanJob.threads > 0
        ? (g_dlPanJob.total + g_dlPanJob.threads - 1) / g_dlPanJob.threads
        : 0;
    fprintf(fp, "v1\nurl=%s\ntotal=%lld\nthreads=%d\nsegLen=%lld\n"
                "etag=%s\nlastmod=%s\n",
            g_dlPanJob.url, g_dlPanJob.total, g_dlPanJob.threads,
            segLen, etag, lm);
    fclose(fp);
}
static int dlPanMetaValid(long long segLen) {
    FILE *fp = fopen(g_dlPanJob.metaPath, "rb");
    if (!fp) return 0;
    char buf[4096];
    size_t n = fread(buf, 1, sizeof(buf) - 1, fp);
    fclose(fp);
    if (n == 0) return 0;
    buf[n] = 0;
    char url[1400] = "", etag[256] = "", lm[128] = "";
    long long total = -1, mSegLen = -1; int threads = -1;
    char *save = NULL;
    for (char *line = strtok_r(buf, "\n", &save); line;
         line = strtok_r(NULL, "\n", &save)) {
        size_t L = strlen(line);
        if (L && line[L - 1] == '\r') line[L - 1] = 0;
        if (!strncmp(line, "url=", 4))
            snprintf(url, sizeof(url), "%s", line + 4);
        else if (!strncmp(line, "total=", 6)) total = atoll(line + 6);
        else if (!strncmp(line, "threads=", 8)) threads = atoi(line + 8);
        else if (!strncmp(line, "segLen=", 7)) mSegLen = atoll(line + 7);
        else if (!strncmp(line, "etag=", 5))
            snprintf(etag, sizeof(etag), "%s", line + 5);
        else if (!strncmp(line, "lastmod=", 8))
            snprintf(lm, sizeof(lm), "%s", line + 8);
    }
    if (strcmp(url, g_dlPanJob.url) != 0) return 0;
    if (total != g_dlPanJob.total || threads != g_dlPanJob.threads ||
        mSegLen != segLen) return 0;
    if (etag[0] && g_dlPanJob.etag[0] &&
        strcmp(etag, g_dlPanJob.etag) != 0) return 0;
    if (lm[0] && g_dlPanJob.lastMod[0] &&
        strcmp(lm, g_dlPanJob.lastMod) != 0) return 0;
    return 1;
}
static void dlPanDownload(const char *direct, const char *referer,
                          const char *shareUrl) {
    /* 先探 Range:服务端不支持/文件小走单线程,不假装多线程 */
    int status = 0; long long total = 0; char sug[200] = "";
    char probeEtag[256] = "", probeLm[128] = "";
    id_t probe = dlPanRangeFetch(direct, referer, 0, 0, &status,
                                 sug, sizeof(sug), &total,
                                 probeEtag, sizeof(probeEtag),
                                 probeLm, sizeof(probeLm));
    if (probe) v0(probe, "release");
    if (status != 206 || total < (8LL << 20)) {
        dlPanDownloadSingle(direct, referer, shareUrl);
        return;
    }
    memset(&g_dlPanJob, 0, sizeof(g_dlPanJob));
    snprintf(g_dlPanJob.url, sizeof(g_dlPanJob.url), "%s", direct);
    snprintf(g_dlPanJob.referer, sizeof(g_dlPanJob.referer), "%s",
             referer ? referer : "");
    dlPanSanitizeName(sug, g_dlPanJob.name, sizeof(g_dlPanJob.name));
    snprintf(g_dlPanJob.etag, sizeof(g_dlPanJob.etag), "%s", probeEtag);
    snprintf(g_dlPanJob.lastMod, sizeof(g_dlPanJob.lastMod), "%s", probeLm);
    g_dlPanJob.total = total;
    g_dlPanJob.started = (long long)time(NULL);
    int threads = (int)(total / (4LL << 20));
    if (threads < 2) threads = 2;
    if (threads > DL_PAN_THREADS) threads = DL_PAN_THREADS;
    g_dlPanJob.threads = threads;
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    unsigned long long hash = dlPanHash64(direct);
    long long segLen = (total + threads - 1) / threads;
    snprintf(g_dlPanJob.metaPath, MAX_PATH, "%s/.pan-%016llx.meta",
             dir, hash);
    for (int i = 0; i < threads; i++) {
        g_dlPanJob.segStart[i] = segLen * i;
        g_dlPanJob.segEnd[i] = segLen * (i + 1) - 1;
        if (g_dlPanJob.segEnd[i] >= total) g_dlPanJob.segEnd[i] = total - 1;
        snprintf(g_dlPanJob.segPath[i], MAX_PATH,
                 "%s/.pan-%016llx-%d.part", dir, hash, i);
    }
    /* 续传校验:meta 身份对不上(含旧版无 meta 的分片)一律删分片重下,
       不拿 hash 碰撞/同链换文件的旧字节拼新文件;对得上才保留已下字节 */
    if (!dlPanMetaValid(segLen)) {
        for (int i = 0; i < DL_PAN_THREADS; i++) {
            char stale[MAX_PATH];
            snprintf(stale, sizeof(stale), "%s/.pan-%016llx-%d.part",
                     dir, hash, i);
            unlink(stale);
        }
    }
    dlPanMetaWrite();
    /* 真后台分片:每片一个background downloadTask带Range头,切后台
       继续下;已有.part字节续传(Range从已有量起),下完追加落盘,
       全片到齐bgProcessMain验大小合并。session不可用才回落旧
       前台分片工人,不假装后台。 */
    {
        int bgStarted = 0, bgFailed = 0;
        for (int i = 0; i < threads; i++) {
            BgJob job; memset(&job, 0, sizeof(job));
            snprintf(job.key, sizeof(job.key), "panseg-%016llx-%d",
                     hash, i);
            job.kind = BGDL_SEG; job.packIdx = -1; job.segIdx = i;
            snprintf(job.url, sizeof(job.url), "%s", direct);
            snprintf(job.referer, sizeof(job.referer), "%s",
                     referer ? referer : "");
            snprintf(job.dest, sizeof(job.dest), "%s",
                     g_dlPanJob.segPath[i]);
            snprintf(job.name, sizeof(job.name), "%s", g_dlPanJob.name);
            job.segStart = g_dlPanJob.segStart[i];
            job.segEnd = g_dlPanJob.segEnd[i];
            int rc = bgAddJob(&job);
            if (rc > 0) bgStarted++;
            else { bgFailed = 1; break; }
        }
        if (bgStarted > 0 && !bgFailed) {
            snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                     "后台多线程下载中 0%% · %d 线程（切后台继续下，"
                     "服务端限速时以服务端速度为准）", threads);
            mxTickMain(4);
            return;   /* g_dlPanBusy保持,合并走bgProcessMain */
        }
        if (bgStarted > 0) {   /* 部分片已进后台,不再前台重复下 */
            snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                     "后台分片发起不完整，已发起 %d/%d 片，"
                     "回前台自动对账补齐。", bgStarted, threads);
            mxTickMain(4);
            bgReconcile();
            return;
        }
    }
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
             "%d 线程分片下载中…服务端限速时以服务端速度为准", threads);
    mxTickMain(4);
    unsigned long th[DL_PAN_THREADS];
    int created[DL_PAN_THREADS] = {0};
    for (int i = 0; i < threads; i++) {
        DlPanSegArg *a = (DlPanSegArg *)malloc(sizeof(DlPanSegArg));
        if (!a) { __sync_fetch_and_add(&g_dlPanJob.fail, 1); continue; }
        a->idx = i;
        if (pthread_create(&th[i], NULL, dlPanSegWorker, a) == 0)
            created[i] = 1;
        else { free(a); __sync_fetch_and_add(&g_dlPanJob.fail, 1); }
    }
    for (int i = 0; i < threads; i++)
        if (created[i]) pthread_join(th[i], NULL);
    if (g_dlPanJob.fail > 0) {
        dlRecAdd(g_dlPanJob.name, "", 0, 1,
                 "网盘直链 · 多线程下载中断，分片保留可断点续传");
        dlPanFinish(0, "下载中断，分片已保留，再点解析并下载可断点续传。");
        return;
    }
    char name[200];
    snprintf(name, sizeof(name), "%s", g_dlPanJob.name);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/%s", dir, name);
    if (fileOk(path)) {
        char stem[160]; snprintf(stem, sizeof(stem), "%s", name);
        char *dot = strrchr(stem, '.'); char ext[32] = "";
        if (dot) { snprintf(ext, sizeof(ext), "%s", dot); *dot = 0; }
        for (int i = 2; i < 100; i++) {
            snprintf(name, sizeof(name), "%s-%d%s", stem, i, ext);
            snprintf(path, sizeof(path), "%s/%s", dir, name);
            if (!fileOk(path)) break;
        }
    }
    /* 合并前逐片验精确大小:短片+长片凑够总大小也算坏,不拼 */
    for (int i = 0; i < threads; i++) {
        long long wantSeg = g_dlPanJob.segEnd[i] - g_dlPanJob.segStart[i] + 1;
        if (dbFileSize(g_dlPanJob.segPath[i]) != wantSeg) {
            unlink(g_dlPanJob.segPath[i]); /* 坏片删掉,续传只重下这一片 */
            dlRecAdd(name, "", 0, 1,
                     "网盘直链 · 分片大小不符，已删坏片可续传");
            dlPanFinish(0, "分片大小不符，坏片已删除，再点解析可续传补齐。");
            return;
        }
    }
    FILE *out = fopen(path, "wb");
    int ok = out != NULL;
    for (int i = 0; ok && i < threads; i++) {
        FILE *in = fopen(g_dlPanJob.segPath[i], "rb");
        if (!in) { ok = 0; break; }
        char buf[65536]; size_t r;
        while ((r = fread(buf, 1, sizeof(buf), in)) > 0)
            if (fwrite(buf, 1, r, out) != r) { ok = 0; break; }
        fclose(in);
    }
    if (out) fclose(out);
    if (!ok || dbFileSize(path) != total) {
        unlink(path);
        dlRecAdd(name, "", 0, 1, "网盘直链 · 合并失败，分片保留可续传");
        dlPanFinish(0, "合并失败，分片已保留，再点解析可断点续传。");
        return;
    }
    for (int i = 0; i < threads; i++) unlink(g_dlPanJob.segPath[i]);
    unlink(g_dlPanJob.metaPath);
    long long elapsed = (long long)time(NULL) - g_dlPanJob.started;
    if (elapsed < 1) elapsed = 1;
    char spdS[40];
    dbFmtSize((unsigned long long)(total / elapsed), spdS, sizeof(spdS));
    dlRecAdd(name, name, total, 0, "网盘直链解析下载 · 多线程分片");
    char msg[360];
    snprintf(msg, sizeof(msg),
             "已下载「%s」到下载目录 · 平均 %s/s · %d 线程。",
             name, spdS, threads);
    dlPanFinish(1, msg);
}
/* 后台下载收尾(主线程):下完待处理/失败重试。app在后台被系统
   重拉时只落盘不做导入合并,回前台DidBecomeActive再处理。 */
static void bgFinalName(char *name, size_t cap, char *path, size_t pcap) {
    char dir[MAX_PATH]; dlDir(dir, sizeof(dir));
    char clean[200]; dlPanSanitizeName(name, clean, sizeof(clean));
    snprintf(name, cap, "%s", clean);
    snprintf(path, pcap, "%s/%s", dir, name);
    if (fileOk(path)) {
        char stem[160]; snprintf(stem, sizeof(stem), "%s", name);
        char *dot = strrchr(stem, '.'); char ext[32] = "";
        if (dot) { snprintf(ext, sizeof(ext), "%s", dot); *dot = 0; }
        for (int i = 2; i < 100; i++) {
            snprintf(name, cap, "%s-%d%s", stem, i, ext);
            snprintf(path, pcap, "%s/%s", dir, name);
            if (!fileOk(path)) break;
        }
    }
}
static void bgSegGroupDone(BgJob *segs, int n) {
    /* 全片到齐:逐片验精确大小再合并,坏片删掉明示可续传 */
    long long total = 0;
    for (int i = 0; i < n; i++)
        total += segs[i].segEnd - segs[i].segStart + 1;
    for (int i = 0; i < n; i++) {
        long long want = segs[i].segEnd - segs[i].segStart + 1;
        if (dbFileSize(segs[i].dest) != want) {
            unlink(segs[i].dest);
            dlRecAdd(segs[i].name, "", 0, 1,
                     "网盘直链 · 分片大小不符，已删坏片可续传");
            dlPanFinish(0, "分片大小不符，坏片已删除，再点解析可续传补齐。");
            return;
        }
    }
    char name[200], path[MAX_PATH];
    snprintf(name, sizeof(name), "%s", segs[0].name);
    bgFinalName(name, sizeof(name), path, sizeof(path));
    FILE *out = fopen(path, "wb");
    int ok = out != NULL;
    for (int i = 0; ok && i < n; i++) {
        FILE *in = fopen(segs[i].dest, "rb");
        if (!in) { ok = 0; break; }
        char buf[65536]; size_t r;
        while ((r = fread(buf, 1, sizeof(buf), in)) > 0)
            if (fwrite(buf, 1, r, out) != r) { ok = 0; break; }
        fclose(in);
    }
    if (out) fclose(out);
    if (!ok || dbFileSize(path) != total) {
        unlink(path);
        dlRecAdd(name, "", 0, 1, "网盘直链 · 合并失败，分片保留可续传");
        dlPanFinish(0, "合并失败，分片已保留，再点解析可断点续传。");
        return;
    }
    for (int i = 0; i < n; i++) unlink(segs[i].dest);
    { /* meta与分片同目录同hash */
        char meta[MAX_PATH];
        snprintf(meta, sizeof(meta), "%s", segs[0].dest);
        char *dash = strrchr(meta, '-');
        if (dash) { snprintf(dash, sizeof(meta) - (size_t)(dash - meta), ".meta"); unlink(meta); } /* build422 dash近缓冲尾时strcpy越界 */
    }
    dlRecAdd(name, name, total, 0, "网盘直链解析下载 · 后台多线程分片");
    char msg[360];
    snprintf(msg, sizeof(msg), "已下载「%s」到下载目录（后台下载完成）。",
             name);
    dlPanFinish(1, msg);
}
static void bgProcessMain(void) {
    if (!mxIsMain()) { mxTickMain(10); return; }
    if (!bgAppActive()) return;   /* 后台只落盘,回前台收尾 */
    BgJob snap[BGDL_MAX]; int n = 0;
    bgLock(); bgJobsLoadLocked();
    for (int i = 0; i < g_bgJobN; i++) snap[n++] = g_bgJobs[i];
    bgUnlock();
    /* 分片组:同hash前缀全done才合并;有失败先重试该片 */
    for (int i = 0; i < n; i++) {
        if (snap[i].kind != BGDL_SEG) continue;
        char prefix[64];
        snprintf(prefix, sizeof(prefix), "%s", snap[i].key);
        char *dash = strrchr(prefix, '-');
        if (dash) *dash = 0;
        int seen = 0;
        for (int k = 0; k < i; k++) {
            char p2[64]; snprintf(p2, sizeof(p2), "%s", snap[k].key);
            char *d2 = strrchr(p2, '-'); if (d2) *d2 = 0;
            if (snap[k].kind == BGDL_SEG && !strcmp(p2, prefix)) seen = 1;
        }
        if (seen) continue;
        BgJob segs[DL_PAN_THREADS]; int sn = 0, allDone = 1, anyFail = 0;
        for (int k = 0; k < n; k++) {
            char p2[64]; snprintf(p2, sizeof(p2), "%s", snap[k].key);
            char *d2 = strrchr(p2, '-'); if (d2) *d2 = 0;
            if (snap[k].kind != BGDL_SEG || strcmp(p2, prefix)) continue;
            if (sn < DL_PAN_THREADS) segs[sn++] = snap[k];
            if (snap[k].state != 1) allDone = 0;
            if (snap[k].state == 2) anyFail = 1;
        }
        /* 按segIdx排序合并 */
        for (int a = 1; a < sn; a++) {
            BgJob t = segs[a]; int b = a - 1;
            while (b >= 0 && segs[b].segIdx > t.segIdx) {
                segs[b + 1] = segs[b]; b--;
            }
            segs[b + 1] = t;
        }
        if (allDone && sn > 0) {
            bgLock();
            for (int k = 0; k < sn; k++) bgRemoveLocked(segs[k].key);
            bgUnlock();
            g_bgPanGot = 0; g_bgPanTotal = 0;
            bgSegGroupDone(segs, sn);
        } else if (anyFail) {
            int retried = 0;
            for (int k = 0; k < sn; k++) {
                if (segs[k].state != 2) continue;
                if (segs[k].retries < 3 && segs[k].statusCode < 400) {
                    BgJob r = segs[k]; r.retries++; r.state = 0;
                    bgLock();
                    BgJob *st = bgFindLocked(r.key);
                    if (st) { st->retries = r.retries; st->state = 0; }
                    bgJobsSaveLocked(); bgUnlock();
                    if (bgStartTask(&r)) retried++;
                }
            }
            if (!retried) {
                bgLock();
                for (int k = 0; k < sn; k++) bgRemoveLocked(segs[k].key);
                bgUnlock();
                g_bgPanGot = 0; g_bgPanTotal = 0;
                dlRecAdd(segs[0].name, "", 0, 1,
                         "网盘直链 · 后台分片下载失败，分片保留可断点续传");
                dlPanFinish(0, "后台下载失败，分片已保留，"
                               "再点解析并下载可断点续传。");
            }
        }
    }
    for (int i = 0; i < n; i++) {
        BgJob *j = &snap[i];
        if (j->kind == BGDL_SEG || j->state == 0) continue;
        if (j->state == 2 && j->retries < 3 && j->statusCode < 400) {
            BgJob r = *j; r.retries++; r.state = 0;
            bgLock();
            BgJob *st = bgFindLocked(r.key);
            if (st) { st->retries = r.retries; st->state = 0; }
            bgJobsSaveLocked(); bgUnlock();
            crumbLog("后台下载失败重试 key=%s 第%d次", r.key, r.retries);
            bgStartTask(&r);
            continue;
        }
        bgLock(); bgRemoveLocked(j->key); bgUnlock();
        if (j->kind == BGDL_DP) {
            if (j->packIdx < 0 || j->packIdx >= DP_N) continue;
            g_dpImpIdx = j->packIdx;
            g_dpDlGot = j->got; g_dpDlTotal = j->total;
            if (j->state == 1 && fileOk(j->dest)) {
                g_dpImportBusy = 1;
                snprintf(g_dpBgRaw, sizeof(g_dpBgRaw), "%s", j->dest);
                unsigned long th = 0;
                if (pthread_create(&th, NULL, dpImportWorker, NULL) == 0)
                    pthread_detach(th);
                else {
                    g_dpBgRaw[0] = 0;
                    snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                             "后台已下完但解析线程启动失败，点重新下载重试。");
                    dpImportDoneMain();
                }
            } else {
                snprintf(g_dpImpErr, sizeof(g_dpImpErr),
                         "下载失败（HTTP %d），检查网络后点「重新下载」重试。",
                         j->statusCode);
                g_dpImpPng = -1; g_dpImpChunks = 0;
                dpImportDoneMain();
            }
        } else if (j->kind == BGDL_PAN) {
            g_bgPanGot = 0; g_bgPanTotal = 0;
            if (j->state == 1 && fileOk(j->dest)) {
                char name[200], path[MAX_PATH];
                snprintf(name, sizeof(name), "%s",
                         j->name[0] ? j->name : "网盘文件");
                bgFinalName(name, sizeof(name), path, sizeof(path));
                if (rename(j->dest, path) != 0 &&
                    copyFileBytes(j->dest, path) <= 0) {
                    dlRecAdd(name, "", 0, 1, "网盘直链 · 落盘失败");
                    dlPanFinish(0, "下载到了但落盘失败，检查存储空间后重试。");
                } else {
                    unlink(j->dest);
                    dlRecAdd(name, name, dbFileSize(path), 0,
                             "网盘直链解析下载 · 后台下载");
                    char msg[360];
                    snprintf(msg, sizeof(msg),
                             "已下载「%s」到下载目录（后台下载完成）。", name);
                    dlPanFinish(1, msg);
                }
            } else {
                unlink(j->dest);
                char why[220];
                snprintf(why, sizeof(why), "网盘直链 · 后台下载失败 HTTP %d",
                         j->statusCode);
                dlRecAdd(j->name[0] ? j->name : "网盘文件", "", 0, 1, why);
                char msg[300];
                snprintf(msg, sizeof(msg),
                         "后台下载失败（HTTP %d），已记录，可换链接重试。",
                         j->statusCode);
                dlPanFinish(0, msg);
            }
        }
    }
}
static void *dlPanWorker(void *arg) {
    char *text = (char *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    char url[1024], code[64], direct[1400] = "", err[320] = "";
    if (!dlPanExtract(text, url, sizeof(url), code, sizeof(code))) {
        dlRecAdd("网盘链接", "", 0, 1, "网盘直链 · 没找到 http 链接");
        dlPanFinish(0, "没找到链接，把完整分享链接粘进来再点解析。");
        free(text);
        if (pool) v0(pool, "drain");
        return NULL;
    }
    char host[160]; dlPanHost(url, host, sizeof(host));
    int ok = 0;
    if (strstr(host, "lanzou")) {
        ok = dlPanResolveLanzou(url, code, direct, sizeof(direct),
                                err, sizeof(err));
    } else if (dlPanFileExt(url)) {
        snprintf(direct, sizeof(direct), "%s", url);
        ok = 1;
    } else {
        int status = 0; char ct[120];
        char *html = dlPanFetch(url, NULL, NULL, &status, ct, sizeof(ct));
        if (!html) {
            snprintf(err, sizeof(err), "分享页打不开（HTTP %d）", status);
        } else if (ct[0] && !strstr(ct, "html") && !strstr(ct, "json") &&
                   !strstr(ct, "text")) {
            snprintf(direct, sizeof(direct), "%s", url);
            ok = 1;
            free(html);
        } else {
            ok = dlPanPickCandidate(html, host, direct, sizeof(direct));
            free(html);
            if (!ok)
                snprintf(err, sizeof(err), dlPanLoginHost(host)
                    ? "这个网盘需登录官方账号才能下载，公开页解析不到直链，"
                      "不绕过登录；可在官方 App 下载后导入"
                    : "分享页里没解析到文件直链，可能需登录/提取码或链接已失效");
        }
    }
    free(text);
    if (!ok) {
        char detail[420];
        snprintf(detail, sizeof(detail), "网盘直链 · %s", err);
        dlRecAdd("网盘链接", "", 0, 1, detail);
        dlPanFinish(0, err);
        if (pool) v0(pool, "drain");
        return NULL;
    }
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus), "已解析直链，下载中…");
    mxTickMain(4);
    dlPanDownload(direct, url, url);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void dlPanParseTap(void) {
    if (g_dlPanBusy) { dbNote("正在解析下载，稍等"); return; }
    const char *t = g_dlPanView ? utf8(m0(g_dlPanView, "text")) : "";
    if (!t || !strstr(t, "http")) {
        dbNote("先粘贴网盘分享链接");
        return;
    }
    snprintf(g_dlPanText, sizeof(g_dlPanText), "%s", t);
    g_dlPanBusy = 1;
    snprintf(g_dlPanStatus, sizeof(g_dlPanStatus), "解析直链中…");
    dlRender();
    char *copy = dbDup(g_dlPanText);
    unsigned long th = 0;
    if (!copy || pthread_create(&th, NULL, dlPanWorker, copy) != 0) {
        free(copy);
        g_dlPanBusy = 0;
        snprintf(g_dlPanStatus, sizeof(g_dlPanStatus),
                 "后台线程启动失败，点「解析并下载」重试。");
        dlRender();
        return;
    }
    pthread_detach(th);
}

/* ---------- 快捷短语 ----------
   存 SQLite KV(ns=quick_phrases)。点按行填入输入框(已有内容则换行追加),
   行尾「发送」填入后直接发送(连同输入框现有内容,与按发送键同口径),
   「⋯」编辑/删除,右上角新增。 */
#define QP_MAX 60
static MxPanel g_qpPanel;
static char *g_qp[QP_MAX]; static int g_qpN, g_qpLoaded;
static int g_qpEditIdx = -2;   /* -2列表 -1新增 >=0编辑下标 */
static id_t g_qpEditView;
/* 快捷短语多选(2026-12-26 02:21用户定):勾选多条按勾选顺序合并
   填入/发送,多选模式可批量删除。逻辑优化:模式切换/新增/编辑/
   关闭都清勾选防陈旧下标;批量删除先确认再从大到小删防下标错位;
   合并跳过已删下标,空选不动作只提示。 */
static int g_qpMulti, g_qpPick[QP_MAX], g_qpPickN;
static id_t g_qpMultiBtn, g_qpFootBar;
static id_t g_qpFootFill, g_qpFootSend, g_qpFootDel;
static int qpPickPos(int idx) {
    for (int i = 0; i < g_qpPickN; i++) if (g_qpPick[i] == idx) return i;
    return -1;
}
static void qpMultiReset(void) { g_qpMulti = 0; g_qpPickN = 0; }
static void qpRender(void);
static int qpSave(void) {   /* 1=存上 0=没存上,调用方不得假报已保存 */
    storeEnsureOpen();
    if (!storeReady()) { dbNote("仓储不可用，快捷短语没存上"); return 0; }
    id_t arr = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < g_qpN; i++) v1(arr, "addObject:", ns(g_qp[i]));
    id_t data = m3(K("NSJSONSerialization"),
                   "dataWithJSONObject:options:error:", arr, NULL, NULL);
    if (!data || ids_kv_set(g_store, "quick_phrases", "all",
                            (const void *)m0(data, "bytes"),
                            (unsigned long)lengthOf(data)) != 0) {
        dbNote("快捷短语没存上，稍后再试");
        return 0;
    }
    return 1;
}
static void qpLoad(void) {
    if (g_qpLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;   /* 失败不置loaded,下次重试防假空覆盖 */
    g_qpLoaded = 1;
    long len = 0;
    char *txt = storeKvGet("quick_phrases", "all", &len);
    if (!txt) return;
    id_t arr = storeJsonParseBytes(txt, len, 0);
    free(txt);
    if (!arr || !isKindOf(arr, "NSArray")) return;
    for (unsigned long i = 0; i < countOf(arr) && g_qpN < QP_MAX; i++) {
        const char *t = utf8(atIndex(arr, i));
        if (t && t[0]) g_qp[g_qpN++] = dbDup(t);
    }
}
static void qpRenderEditor(void) {
    double cw = g_qpPanel.contentW, y = 6;
    mxLabel(&g_qpPanel, 16, y, cw - 32, 22,
            g_qpEditIdx >= 0 ? "编辑快捷短语" : "新增快捷短语",
            15, 0.34, ceInk(), 1);
    y += 30;
    g_qpEditView = initFrame(C("UITextView"), RECT(8, y, cw - 16, 150));
    v1(g_qpEditView, "setFont:",
       mDD(K("UIFont"), "systemFontOfSize:weight:", 15.0, 0.06));
    v1(g_qpEditView, "setTextColor:", ceInk());
    v1(g_qpEditView, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    /* 光标往后挪两个空格符(2026-12-26 00:59用户截图):默认左内边距
       0+lineFragmentPadding5 光标贴左边缘。textContainerInset 左加
       约两空格宽(12pt),光标与文字同步右移,右/上下同步留白不贴边 */
    { UIEdgeInsets_t qpIns = { 12.0, 12.0, 12.0, 12.0 };
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          g_qpEditView, S("setTextContainerInset:"), qpIns); }
    applyGlass(g_qpEditView, DB_CONV_RADIUS, ceCard(), 0.10, 0, ceCard());
    dbConvRadius(g_qpEditView);
    if (g_qpEditIdx >= 0 && g_qpEditIdx < g_qpN)
        v1(g_qpEditView, "setText:", ns(g_qp[g_qpEditIdx]));
    v1(g_qpPanel.content, "addSubview:", g_qpEditView);
    y += 162;
    double bw = (cw - 24) / 2.0;
    id_t cancel = btnGhost("取消", RECT(8, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(cancel);
    newTap(cancel, "doMuse:", MX_TAG_QP_CANCEL);
    v1(g_qpPanel.content, "addSubview:", cancel);
    id_t save = btnPrimary("保存", RECT(16 + bw, y, bw, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(save);
    newTap(save, "doMuse:", MX_TAG_QP_SAVE);
    v1(g_qpPanel.content, "addSubview:", save);
    y += 56;
    mxLabel(&g_qpPanel, 16, y, cw - 32, 20,
            "保存后点按填入、「发送」直接发出、「多选」勾选多条合并或批量删除。",
            11.5, 0.06, ceMuted(), 1);
    mxFinish(&g_qpPanel, y + 28);
    g_dbKbForModal = 1; dbChatLayout();   /* 编辑键盘不抬聊天输入栏;beta1死规矩不自动弹,手动点编辑框才弹 */
}
static void qpRender(void) {
    if (!mxIsMain()) { mxTickMain(5); return; }
    if (!g_qpPanel.panel) return;
    qpLoad();
    char sub[220];
    if (g_qpMulti)
        snprintf(sub, sizeof(sub),
                 "多选模式 · 已选 %d 条 · 点按勾选/取消 · 底部合并填入/发送/删除",
                 g_qpPickN);
    else
        snprintf(sub, sizeof(sub),
                 "共 %d 条 · 点按填入输入框 ·「发送」直接发出 ·「⋯」编辑/删除 ·「多选」批量操作",
                 g_qpN);
    mxSetSub(&g_qpPanel, sub);
    mxClear(&g_qpPanel);
    g_qpEditView = NULL;
    if (g_qpMultiBtn) {
        btnRetitle(g_qpMultiBtn, g_qpMulti ? "取消多选" : "多选");
        vBool(g_qpMultiBtn, "setHidden:", g_qpEditIdx != -2 ? 1 : 0);
    }
    if (g_qpFootBar) {
        int showFoot = g_qpMulti && g_qpEditIdx == -2;
        vBool(g_qpFootBar, "setHidden:", showFoot ? 0 : 1);
        if (showFoot) {
            char t[48];
            snprintf(t, sizeof(t), "填入（%d）", g_qpPickN);
            if (g_qpFootFill) btnRetitle(g_qpFootFill, t);
            snprintf(t, sizeof(t), "发送（%d）", g_qpPickN);
            if (g_qpFootSend) btnRetitle(g_qpFootSend, t);
            snprintf(t, sizeof(t), "删除（%d）", g_qpPickN);
            if (g_qpFootDel) btnRetitle(g_qpFootDel, t);
            double a = g_qpPickN > 0 ? 1.0 : 0.4;   /* 空选变淡不留死按钮感 */
            if (g_qpFootFill) mD(g_qpFootFill, "setAlpha:", a);
            if (g_qpFootSend) mD(g_qpFootSend, "setAlpha:", a);
            if (g_qpFootDel) mD(g_qpFootDel, "setAlpha:", a);
        }
    }
    if (g_qpEditIdx != -2) { qpRenderEditor(); return; }
    double cw = g_qpPanel.contentW, y = 6;
    if (g_qpN == 0) {
        qpMultiReset();
        mxLabel(&g_qpPanel, 16, y + 10, cw - 32, 64,
                "还没有快捷短语。点右上角「新增」，把常用话存进来，"
                "以后点一下就填入输入框或直接发送。",
                14, 0.08, ceMuted(), 0);
        mxFinish(&g_qpPanel, y + 90);
        return;
    }
    for (int i = 0; i < g_qpN; i++) {
        double textW = g_qpMulti ? cw - 84 : cw - 170;
        double h = dbMeasureH(g_qp[i], textW, 14.5);
        if (h < 24) h = 24;
        if (h > 72) h = 72;
        double rowH = h + 24;
        mxRow(&g_qpPanel, y, rowH, MX_TAG_QP_FILL0 + i, g_qp[i]);
        if (g_qpMulti) {   /* 勾选圈:选中蓝勾,未选灰圈;点行/点圈都切换 */
            int picked = qpPickPos(i) >= 0;
            id_t chk = initFrame(C("UIButton"),
                                 RECT(10, y + (rowH - 36) / 2.0, 36, 36));
            if (respondsTo(chk, "setConfiguration:"))
                v1(chk, "setConfiguration:", NULL);
            v1(chk, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            id_t sym = sfSymbol(picked ? "checkmark.circle.fill" : "circle",
                                24.0);
            if (sym) mCN(chk, "setImage:forState:", sym, 0);
            v1(chk, "setTintColor:",
               picked ? ceAccent() : rgbd(0.62, 0.64, 0.68, 1.0));
            v1(chk, "setAccessibilityLabel:",
               ns(picked ? "取消勾选这条短语" : "勾选这条短语"));
            newTap(chk, "doMuse:", MX_TAG_QP_FILL0 + i);
            v1(g_qpPanel.content, "addSubview:", chk);
        }
        mxLabel(&g_qpPanel, g_qpMulti ? 52 : 20, y + 12, textW, h, g_qp[i],
                14.5, 0.10, ceInk(), 3);
        if (g_qpMulti) { y += rowH + 8; continue; }   /* 多选藏单条发送/⋯ */
        id_t send = btnPrimary("发送",
                               RECT(cw - 138, y + (rowH - CE_BTN_H) / 2.0, 64, CE_BTN_H),
                               CE_BTN_FS);
        dbConvRadius(send);
        newTap(send, "doMuse:", MX_TAG_QP_SEND0 + i);
        v1(g_qpPanel.content, "addSubview:", send);
        id_t more = btnGhost("⋯",
                             RECT(cw - 66, y + (rowH - CE_BTN_H) / 2.0, 46, CE_BTN_H),
                             16);
        dbConvRadius(more);
        v1(more, "setAccessibilityLabel:", ns("编辑或删除这条短语"));
        newTap(more, "doMuse:", MX_TAG_QP_MORE0 + i);
        v1(g_qpPanel.content, "addSubview:", more);
        y += rowH + 8;
    }
    mxFinish(&g_qpPanel, g_qpMulti ? y + 54 : y);   /* 底部多选栏让位 */
}
/* 快捷短语调整大小控件里(2026-12-25 23:28用户定):和按钮衔接形状的
   连体控件(ctlConnectedCard),不压暗背景;顶部抓手拖动调整大小
   (拖上变大/拖下变小),高度存 SQLite KV 重启保留 */
static id_t g_qpAnchor;
static double g_qpBodyH, g_qpResizeStartH;
static CtlCard g_qpCtl;   /* 快捷短语独立控件状态 */
static void qpClosePanel(void) {
    qpMultiReset();   /* 关闭清多选,重开不带陈旧勾选 */
    g_qpMultiBtn = NULL; g_qpFootBar = NULL;
    g_qpFootFill = NULL; g_qpFootSend = NULL; g_qpFootDel = NULL;
    mxClose(&g_qpPanel);
    if (g_qpAnchor) { v0(g_qpAnchor, "release"); g_qpAnchor = NULL; }
}
static void onQpResizePan(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !g_qpPanel.card) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    CGPoint_t tr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        sender, S("translationInView:"), g_qpPanel.card);
    if (state == 1) { g_qpResizeStartH = g_qpBodyH; return; }
    double H = screenBounds().size.h;
    double nh = g_qpResizeStartH - tr.y;   /* 拖上变大,拖下变小 */
    if (nh < 280.0) nh = 280.0;
    if (nh > H - 190.0) nh = H - 190.0;
    g_qpBodyH = nh;
    ctlShapeApply(&g_qpCtl, g_qpPanel.card, nh);      /* 连体形状随大小形变,颈部不脱节 */
    g_qpPanel.cardH = nh;
    if (g_qpPanel.scroll)
        vR(g_qpPanel.scroll, "setFrame:",
           RECT(8, 84, g_qpPanel.cardW - 16, nh - 84 - 14));
    if (g_qpFootBar)
        vR(g_qpFootBar, "setFrame:",
           RECT(12, nh - 54, g_qpPanel.cardW - 24, 48));
    if (state == 3 || state == 4) {
        char buf[32]; snprintf(buf, sizeof(buf), "%.0f", nh);
        storeEnsureOpen();
        if (storeReady())
            ids_kv_set(g_store, "quick_phrases", "height", buf,
                       (unsigned long)strlen(buf));
        crumbLog("快捷短语控件调整大小 bodyH=%.0f", nh);
    }
}
static void qpShowAnchor(id_t sender) {
    if (g_qpPanel.panel) { g_qpEditIdx = -2; qpClosePanel(); return; }
    g_qpEditIdx = -2; qpMultiReset();
    dismissKeyboard();
    (void)sender; g_qpPanel.toolIdx = 6;
    g_qpAnchor = m0(dbQuickToolAnchor(6), "retain");
    double bodyH = mxWantH();   /* 通用页内铺满(同mxOpen);拖调仅当次 */
    if (!ctlConnectedCard(&g_qpCtl, dbQuickToolAnchor(6),
                          "快捷短语", MX_TAG_QP_CLOSE, MX_TAG_QP_CLOSE,
                          bodyH)) {
        dbNote("面板打不开，稍后再试");
        if (g_qpAnchor) { v0(g_qpAnchor, "release"); g_qpAnchor = NULL; }
        return;
    }
    id_t mask = g_qpCtl.mask, card = g_qpCtl.card;
    double cardW = g_qpCtl.cardW, bh = g_qpCtl.bodyH;
    g_qpBodyH = bh;
    g_qpPanel.panel = mask; g_qpPanel.card = card;
    g_qpPanel.cardW = cardW; g_qpPanel.cardH = bh;
    /* 顶部抓手:拖动调整大小 */
    id_t grab = initFrame(C("UIView"), RECT(cardW / 2.0 - 60, 2, 120, 22));
    v1(grab, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    id_t bar = initFrame(C("UIView"), RECT(36, 7, 48, 5));
    v1(bar, "setBackgroundColor:", rgbd(0.55, 0.58, 0.64, 0.55));
    roundView(bar, 2.5); vBool(bar, "setUserInteractionEnabled:", 0);
    v1(grab, "addSubview:", bar);
    if (g_actionTarget) {
        id_t pan = m0(K("UIPanGestureRecognizer"), "alloc");
        pan = pan ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            pan, S("initWithTarget:action:"), g_actionTarget,
            S("doQpResizePan:")) : NULL;
        if (pan) v1(grab, "addGestureRecognizer:", pan);
    }
    v1(card, "addSubview:", grab);
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cardW - 268, 28, "快捷短语", CE_TOOL_TITLE_FS, 0.36, ceInk());
    g_qpMultiBtn = btnGhost("多选", RECT(cardW - 206, 12, 68, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(g_qpMultiBtn);
    newTap(g_qpMultiBtn, "doMuse:", MX_TAG_QP_MULTI);
    v1(card, "addSubview:", g_qpMultiBtn);
    g_qpPanel.headBtn = btnGhost("新增", RECT(cardW - 130, 12, 72, CE_BTN_H), CE_BTN_FS);
    dbConvRadius(g_qpPanel.headBtn);
    newTap(g_qpPanel.headBtn, "doMuse:", MX_TAG_QP_ADD);
    v1(card, "addSubview:", g_qpPanel.headBtn);
    id_t close = btnGhost("❌", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭"));
    newTap(close, "doMuse:", MX_TAG_QP_CLOSE);
    v1(card, "addSubview:", close);
    g_qpPanel.sub = newLabel(card, 20, 50, cardW - 40, 34, "", 12, 0.06, ceMuted());
    vBool(g_qpPanel.sub, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_qpPanel.sub, "setNumberOfLines:", 2);
    g_qpPanel.scroll = initFrame(C("UIScrollView"),
                                 RECT(8, 84, cardW - 16, bh - 84 - 14));
    vBool(g_qpPanel.scroll, "setShowsHorizontalScrollIndicator:", 0);
    styleScrollIndicator(g_qpPanel.scroll, 6, 6, 2);
    v1(card, "addSubview:", g_qpPanel.scroll);
    g_qpPanel.contentW = cardW - 16;
    g_qpPanel.content = initFrame(C("UIView"),
                                  RECT(0, 0, g_qpPanel.contentW, 10));
    v1(g_qpPanel.scroll, "addSubview:", g_qpPanel.content);
    /* 多选底部栏:合并填入/发送/批量删除,多选模式才显 */
    /* build335 同心:底栏钮圆角20/卡32差12,左右底 inset12 */
    g_qpFootBar = initFrame(C("UIView"), RECT(12, bh - 54, cardW - 24, 48));
    v1(g_qpFootBar, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    { double fw = (cardW - 24 - 16) / 3.0;
      g_qpFootFill = btnGhost("填入（0）", RECT(0, 6, fw, CE_BTN_H), CE_BTN_FS);
      dbConvRadius(g_qpFootFill);
      newTap(g_qpFootFill, "doMuse:", MX_TAG_QP_FILLM);
      v1(g_qpFootBar, "addSubview:", g_qpFootFill);
      g_qpFootSend = btnPrimary("发送（0）", RECT(fw + 8, 6, fw, CE_BTN_H), CE_BTN_FS);
      dbConvRadius(g_qpFootSend);
      newTap(g_qpFootSend, "doMuse:", MX_TAG_QP_SENDM);
      v1(g_qpFootBar, "addSubview:", g_qpFootSend);
      g_qpFootDel = btnDanger("删除（0）", RECT((fw + 8) * 2, 6, fw, CE_BTN_H), CE_BTN_FS);
      dbConvRadius(g_qpFootDel);
      newTap(g_qpFootDel, "doMuse:", MX_TAG_QP_DELM);
      v1(g_qpFootBar, "addSubview:", g_qpFootDel); }
    vBool(g_qpFootBar, "setHidden:", 1);
    v1(card, "addSubview:", g_qpFootBar);
    qpRender();   /* build335 内容建完才展开 */
    presentModal(mask, card, dbQuickToolAnchor(6));
}
static void qpShow(void) { qpShowAnchor(dbQuickToolAnchor(6)); }
static void qpFill(int idx, int sendNow);
static void qpFillGo(int idx, int sendNow) {
    qpLoad();
    if (idx < 0 || idx >= g_qpN) return;
    if (!g_dbInput) { dbNote("输入框还没就绪，稍后再试"); return; }
    const char *cur = utf8(m0(g_dbInput, "text"));
    int hasCur = 0;
    if (cur) for (const char *q = cur; *q; q++)
        if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t')
            { hasCur = 1; break; }
    char *joined;
    if (hasCur) {
        size_t cap = strlen(cur) + strlen(g_qp[idx]) + 2;
        joined = (char *)malloc(cap);
        if (joined) snprintf(joined, cap, "%s\n%s", cur, g_qp[idx]);
    } else {
        joined = dbDup(g_qp[idx]);
    }
    if (!joined) { dbNote("内存不足，稍后再试"); return; }
    qpClosePanel();
    dbInputSetText(joined, sendNow ? 0 : 1);
    free(joined);
    if (sendNow) dbSendCurrentInput();
    else dbNote("已填入输入框");
}
static void qpFill(int idx, int sendNow) {
    /* 共用原生界面:快捷短语填当前助手输入框,直接发送走当前助手
       管线,不切回 Muse、不串发 */
    qpFillGo(idx, sendNow);
}
static void qpPickToggle(int idx) {
    qpLoad();
    if (idx < 0 || idx >= g_qpN) return;
    int pos = qpPickPos(idx);
    if (pos >= 0) {
        memmove(&g_qpPick[pos], &g_qpPick[pos + 1],
                sizeof(int) * (g_qpPickN - pos - 1));
        g_qpPickN--;
    } else if (g_qpPickN < QP_MAX) g_qpPick[g_qpPickN++] = idx;
    qpRender();
    crumbLog("快捷短语多选勾选 idx=%d 已选=%d", idx, g_qpPickN);
}
static void qpFillMulti(int sendNow) {
    qpLoad();
    if (g_qpPickN <= 0) { dbNote("先勾选短语"); return; }
    if (!g_dbInput) { dbNote("输入框还没就绪，稍后再试"); return; }
    size_t cap = 2;
    for (int i = 0; i < g_qpPickN; i++) {
        int idx = g_qpPick[i];
        if (idx >= 0 && idx < g_qpN) cap += strlen(g_qp[idx]) + 1;
    }
    const char *cur = utf8(m0(g_dbInput, "text"));
    int hasCur = 0;
    if (cur) for (const char *q = cur; *q; q++)
        if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t')
            { hasCur = 1; break; }
    if (hasCur) cap += strlen(cur) + 1;
    char *joined = (char *)malloc(cap);
    if (!joined) { dbNote("内存不足，稍后再试"); return; }
    size_t wlen = 0; joined[0] = 0;
    if (hasCur) { size_t cl = strlen(cur);
                  memcpy(joined, cur, cl); wlen = cl; joined[wlen] = 0; }
    int wrote = hasCur;
    for (int i = 0; i < g_qpPickN; i++) {   /* 按勾选顺序合并,换行分隔 */
        int idx = g_qpPick[i];
        if (idx < 0 || idx >= g_qpN) continue;   /* 已删下标跳过 */
        if (wrote) joined[wlen++] = '\n';
        size_t pl = strlen(g_qp[idx]);
        memcpy(joined + wlen, g_qp[idx], pl); wlen += pl; joined[wlen] = 0;
        wrote = 1;
    }
    if (!wrote) { free(joined); dbNote("先勾选短语"); return; }
    int n = g_qpPickN;
    qpClosePanel();
    dbInputSetText(joined, sendNow ? 0 : 1);
    free(joined);
    crumbLog("快捷短语多选合并%s n=%d 按勾选顺序", sendNow ? "发送" : "填入", n);
    if (sendNow) dbSendCurrentInput();
    else dbNote("已合并填入输入框");
}
static void qpDeleteMulti(void) {
    qpLoad();
    if (g_qpPickN <= 0) { dbNote("先勾选短语"); return; }
    int n = g_qpPickN;
    char body[96];
    snprintf(body, sizeof(body), "删除已选的 %d 条快捷短语？删了不能恢复。", n);
    dbDialogShow("批量删除快捷短语", body, "删除", "取消", 1, ^(int rr) {
        if (!rr) return;
        /* 从大到小删,下标不互相错位 */
        int idxs[QP_MAX], m = 0;
        for (int i = 0; i < g_qpPickN; i++)
            if (g_qpPick[i] >= 0 && g_qpPick[i] < g_qpN) idxs[m++] = g_qpPick[i];
        for (int i = 0; i < m; i++)
            for (int j = i + 1; j < m; j++)
                if (idxs[j] > idxs[i]) { int t = idxs[i]; idxs[i] = idxs[j]; idxs[j] = t; }
        for (int i = 0; i < m; i++) {
            int idx = idxs[i];
            if (idx < 0 || idx >= g_qpN) continue;
            free(g_qp[idx]);
            memmove(&g_qp[idx], &g_qp[idx + 1],
                    sizeof(char *) * (g_qpN - idx - 1));
            g_qpN--;
        }
        qpMultiReset();
        qpSave();
        qpRender();
        crumbLog("快捷短语多选批量删除 n=%d 剩=%d", m, g_qpN);
        dbNote("已批量删除快捷短语");
    });
}
static void qpSaveEdit(void) {
    const char *raw = g_qpEditView ? utf8(m0(g_qpEditView, "text")) : "";
    /* 首尾空白修剪(UTF-8 安全:只剪 ASCII 空白) */
    while (*raw == ' ' || *raw == '\n' || *raw == '\r' || *raw == '\t')
        raw++;
    size_t len = strlen(raw);
    while (len > 0 && (raw[len-1] == ' ' || raw[len-1] == '\n' ||
                       raw[len-1] == '\r' || raw[len-1] == '\t'))
        len--;
    if (len == 0) { dbNote("短语是空的，先写一句再保存"); return; }
    if (len > 2000) { dbNote("短语太长了（上限 2000 字），删减后再保存"); return; }
    char *text = (char *)malloc(len + 1);
    if (!text) { dbNote("内存不足，稍后再试"); return; }
    memcpy(text, raw, len); text[len] = 0;
    for (int i = 0; i < g_qpN; i++) {
        if (i != g_qpEditIdx && !strcmp(g_qp[i], text)) {
            free(text);
            dbNote("已经有一条一模一样的短语了");
            return;
        }
    }
    if (g_qpEditIdx >= 0 && g_qpEditIdx < g_qpN) {
        free(g_qp[g_qpEditIdx]);
        g_qp[g_qpEditIdx] = text;
    } else {
        if (g_qpN >= QP_MAX) {
            free(text);
            dbNote("快捷短语最多 60 条，先删一条再新增");
            return;
        }
        g_qp[g_qpN++] = text;
    }
    g_qpEditIdx = -2;
    int saved = qpSave();
    qpRender();
    if (saved) dbNote("已保存快捷短语");
}
static void qpMoreMenu(int idx) {
    qpLoad();
    if (idx < 0 || idx >= g_qpN) return;
    const char *items[4] = { "填入输入框", "直接发送", "编辑", "删除" };
    /* 取消靠点背景/菜单外关闭(dbMenuShow 自带) */
    dbMenuShow(g_qp[idx], items, 4, ^(int r) {
        if (r == 0) qpFill(idx, 0);
        else if (r == 1) qpFill(idx, 1);
        else if (r == 2) { g_qpEditIdx = idx; qpRender(); }
        else if (r == 3) {
            if (idx < 0 || idx >= g_qpN) return;
            dbDialogShow("删除快捷短语", g_qp[idx], "删除", "取消", 1,
                         ^(int rr) {
                if (!rr || idx < 0 || idx >= g_qpN) return;
                free(g_qp[idx]);
                memmove(&g_qp[idx], &g_qp[idx + 1],
                        sizeof(char *) * (size_t)(g_qpN - idx - 1));
                g_qpN--;
                qpSave();
                qpRender();
                dbNote("已删除快捷短语");
            });
        }
    });
}


/* ---------- 切换 AI 助手(原生界面重做,2026-12-25) ----------
   Muse/豆包/DeepSeek/Kimi/Gemini/ChatGPT 共用同一套原生聊天界面
   (气泡/输入栏/附件托盘/语音/头像胶囊全复用 Muse 页),只是数据
   来源不同:非 Muse 助手各有一个后台常驻 WKWebView 只作数据接口
   (刮消息/注入发送/停止/历史),界面层不露网页;点「网页版」才打开
   该助手登录/手动层(无刷新/回 Muse 钮,关掉停留当前助手,切换只
   走切换面板)。每助手独立持久数据仓 + 独立 SQLite 缓存键 + 独立
   session(消息/托盘/草稿/生成/发送/历史),切换只换显示状态快照,
   各自历史/缓存/发送不串;下载统一进同一个下载管理。
   代理口径(2026-12-25用户定):Muse/Gemini/ChatGPT 需代理,同
   Muse 代理检测蒙版;豆包/DeepSeek/Kimi 国产免代理,不盖蒙版。
   非 Muse 头像用官方图标(2026-12-25用户定,除 Muse 外豆包/
   DeepSeek/Kimi/Gemini/ChatGPT 随包 aiicons/ai-<key>.png,商店
   官方 artwork;个人头像口径作废,顶部/消息行/菜单/切换面板统一)。
   豆包云电脑开关保留。切换先确认弹窗+扩散蒙版提示保留。
   delegate 口径:不挂 Muse 导航 delegate(注入桥/抓 cookie/串下载);
   只挂通用 UI delegate + 本模块轻量导航 delegate。 */
#define MX_TAG_AI_CLOSE   24500
#define MX_TAG_AI_ROW0    24510   /* +idx(<8) */
#define MX_TAG_MENU_AI    24053
#define MX_TAG_AIWEB_CLOSE 24520
#define MX_TAG_AI_CLOUD   24523
#define MX_TAG_SOUND      24544   /* ai.p23 右上角喇叭;24544避开抠图色板24536-24541 */

#define MX_TAG_AI_VOICE   24524   /* 语音播报喇叭开关 */
typedef struct {
    const char *key; const char *name; const char *url; const char *note;
    const char *glyph; double cr, cg, cb;   /* 静态头像字标+底色 */
    int needsProxy;                          /* 1=同 Muse 代理检测蒙版 */
    int voiceReply;                          /* 1=支持语音播报回复,显示喇叭开关 */
} MxAssistant;
/* 非 Muse 头像静态字标,无动态状态环/连接点/呼吸动画(区别 Muse) */
static const MxAssistant kMxAssistants[] = {
    { "muse", "Muse", "",
      "原生聊天页 · 需代理 · 历史与附件下载都在这里", "M",
      0.16, 0.42, 0.95, 1, 0 },
    { "doubao", "豆包", "https://www.doubao.com/chat/",
      "原生界面 · 免代理 · 首次需登录 · 云电脑下载文件", "豆",
      0.13, 0.62, 0.55, 0, 1 },
    { "deepseek", "DeepSeek", "https://chat.deepseek.com/",
      "原生界面 · 免代理 · 首次需登录 · 历史保存在 DeepSeek 账号", "D",
      0.30, 0.36, 0.92, 0, 0 },
    { "kimi", "Kimi", "https://www.kimi.com/",
      "原生界面 · 免代理 · 首次需登录 · 历史保存在 Kimi 账号", "K",
      0.55, 0.35, 0.90, 0, 0 },
    { "gemini", "Gemini", "https://gemini.google.com/app",
      "暂未适配，遇到问题及时反馈 · 需代理", "G",
      0.20, 0.45, 0.95, 1, 1 },
    { "chatgpt", "ChatGPT", "https://chatgpt.com/",
      "暂未适配，遇到问题及时反馈 · 需代理", "C",
      0.05, 0.55, 0.48, 1, 1 },
    { "qianwen", "千问", "https://www.qianwen.com/",
      "原生界面 · 免代理 · 首次需登录 · 历史保存在千问账号", "千",
      0.42, 0.30, 0.95, 0, 1 },
};
#define MX_AI_N 7   /* build435 千问第7家追加末位 */
static int aiNeedsProxyIdx(int idx) {
    return idx >= 0 && idx < MX_AI_N && kMxAssistants[idx].needsProxy;
}
/* build226 用户令:Gemini/ChatGPT 暂未适配,切换时提示遇到问题及时反馈
   (行注/确认弹窗/切换蒙版三处,不拦切换) */
static int aiUnadaptedIdx(int idx) { return idx == 4 || idx == 5; }
static id_t g_aiAvatarImg[MX_AI_N];
static id_t aiAvatarImage(int idx) {
    /* Muse 以官方智能体头像为主:同源官方 poster(dbAvatarImg/
       muse-avatar3.img,avatarUrl 变化后抓图更新),永不落蓝色 M 字标。
       未就绪显上次官方 poster,不显 M。消息行 Muse 同走此 poster。 */
    if (idx == 0) return dbAvatarImg();
    if (idx < 0 || idx >= MX_AI_N) return NULL;
    if (g_aiAvatarImg[idx]) return g_aiAvatarImg[idx];
    /* 官方图标随包:aiicons/ai-<key>.png(商店官方 artwork 256),
       不再读个人头像缓存(旧 ai-avatar-*.img 弃用防豆字/错图) */
    char name[64];
    snprintf(name, sizeof(name), "ai-%s", kMxAssistants[idx].key);
    id_t bnd = m0(K("NSBundle"), "mainBundle");
    id_t ap = bnd ? m3(bnd, "pathForResource:ofType:inDirectory:",
                       ns(name), ns("png"), ns("aiicons")) : NULL;
    id_t img = ap ? m1(K("UIImage"), "imageWithContentsOfFile:", ap) : NULL;
    if (img) { v0(img, "retain"); g_aiAvatarImg[idx] = img; }
    return img;
}
/* 静态头像 chip:官方图标全幅圆裁,缺图才字标兜底;不挂动画/状态点。
   头像容器隔离(2026-12-26 02:23用户视频:串容器看头像):顶部实时
   头像是整页 WebView 圆裁容器(avatar.fullpage),托管进面板小 chip
   会把整页内容缩放错位、Muse 行串成用户照片且顶部托管串位。
   改隔离:Muse chip 只用官方智能体头像 poster(dbAvatarImg 同源),
   豆包等用随包官方图标;顶部实时头像永不离开顶部,不再托管。 */
static int g_aiAvatarHosted;
static id_t g_aiAvatarHostChip;
static CGRect_t g_aiAvatarHostSavedFrame;
/* build388 启动闪退根因:32模块声明+调用aiAvatarLiveRestore但全仓无定义,
   动态查找链接放行,软重启/启动布局头像宿主离窗时调用即dyld abort
   (Symbol not found),点图标进不去。补真实现:挂回聊天页顶部。 */
static void aiAvatarLiveRestore(void) {
    g_aiAvatarHosted = 0;
    g_aiAvatarHostChip = NULL;
    /* build422 webui overlay托管中不抢回原生页:抢回后网页rect
       去重不再重报,实时头像留在隐藏原生页恒不显示 */
    if (g_wuiAvatarOn) return;
    if (!g_dbTitleAvatar || !g_musePage) return;
    if (m0(g_dbTitleAvatar, "superview") == g_musePage) return;
    v1(g_musePage, "addSubview:", g_dbTitleAvatar);
    { CGAffine_t idt422={1,0,0,1,0,0}; ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(g_dbTitleAvatar,S("setTransform:"),idt422); } /* build422 清overlay缩放 */
    if (g_aiAvatarHostSavedFrame.size.w > 0 &&
        g_aiAvatarHostSavedFrame.size.h > 0)
        vR(g_dbTitleAvatar, "setFrame:", g_aiAvatarHostSavedFrame);
}
/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 4612-4646 ===== */
/* 2.7 底栏中间头像:当前AI头像+名字,切换同步 */
static void dockAvatarSync(void) {
    if (!g_dockAvatarImg) return;
    int idx = aiCurIdx();
    id_t img = aiAvatarImage(idx);
    if (img) v1(g_dockAvatarImg, "setImage:", img);
    if (g_dockLabs[2]) v1(g_dockLabs[2], "setText:", ns(kMxAssistants[idx].name));
    if (g_dockAvatarBtn) {
        char ab[96]; snprintf(ab, sizeof(ab), "%s,点按进 Chat", kMxAssistants[idx].name);
        v1(g_dockAvatarBtn, "setAccessibilityLabel:", ns(ab));
    }
    /* Muse 实时头像呼吸/思考脉冲;其余五家官方静态图标无动画 */
    { id_t al = m0(g_dockAvatarImg, "layer");
      if (al) {
        if (idx == 0 && UIAccessibilityIsReduceMotionEnabled()) {
            /* RM 头像呼吸停:摘已在跑的旧动画,静态头像 */
            if (respondsTo(al, "removeAnimationForKey:"))
                v1(al, "removeAnimationForKey:", ns("dock.avatar.breath"));
        } else if (idx == 0) {
            double dur = g_dbGen ? 0.55 : 1.60; /* 生成中思考脉冲加快 */
            id_t pa = basicAnim("transform.scale", numd(1.0), numd(1.07), dur, 0.0, 1, 1.0e30);
            if (pa) m2(al, "addAnimation:forKey:", pa, ns("dock.avatar.breath"));
        } else if (respondsTo(al, "removeAnimationForKey:")) {
            v1(al, "removeAnimationForKey:", ns("dock.avatar.breath"));
        }
      } }
}
static id_t aiAvatarChip(id_t parent, double x, double y, double d, int idx) {
    const MxAssistant *a = &kMxAssistants[idx];
    id_t chip = initFrame(C("UIView"), RECT(x, y, d, d));
    applyGlass(chip, d / 2.0, rgbd(a->cr, a->cg, a->cb, 1.0), 0.0, 0,
               rgbd(a->cr, a->cg, a->cb, 1.0));
    dbRound(chip, d / 2.0);
    vBool(chip, "setUserInteractionEnabled:", 0);
    id_t avImg = aiAvatarImage(idx);
    if (avImg) {
        id_t iv = initFrame(C("UIImageView"), RECT(0, 0, d, d));
        v1(iv, "setImage:", avImg);
        v1Long(iv, "setContentMode:", 2);   /* aspectFill */
        vBool(iv, "setClipsToBounds:", 1);
        dbRound(iv, d / 2.0);
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(chip, "addSubview:", iv);
        if (parent) v1(parent, "addSubview:", chip);
        return chip;
    }
    if (idx == 0) {
        /* poster 也取不到(随包图缺失)仍不落 M:玻璃圆+状态点,
           实时容器托管后自显;顶部保持实时动画。 */
        if (parent) v1(parent, "addSubview:", chip);
        return chip;
    }
    id_t gl = newLabel(chip, 0, (d - d * 0.52) / 2.0 - 1, d, d * 0.52,
                       a->glyph, d * 0.44, 0.42,
                       m0(K("UIColor"), "whiteColor"));
    v1Long(gl, "setTextAlignment:", 1);
    vBool(gl, "setAdjustsFontSizeToFitWidth:", 0);
    vBool(gl, "setUserInteractionEnabled:", 0);
    if (parent) v1(parent, "addSubview:", chip);
    return chip;
}
/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 5729-5940 ===== */
static void dbBarParticleFloat(id_t o, const char *sel, double v) {
    if (o && respondsTo(o, sel))
        ((void (*)(id_t, SEL_T, float))objc_msgSend)(o, S(sel), (float)v);
}
static int dbBarParticleBudget(void) {
    if (UIAccessibilityIsReduceMotionEnabled()) return 0; /* ai.db12 ReduceMotion降级不发粒子 */
    id_t pi = K("NSProcessInfo") ? m0(K("NSProcessInfo"), "processInfo") : NULL;
    int low = (pi && respondsTo(pi, "isLowPowerModeEnabled"))
        ? (int)mLL(pi, "isLowPowerModeEnabled") : 0;
    return low ? 16 : 42; /* ai.db12 低电量粒子减半,寿命0.45s同屏约19颗封顶 */
}
static void dbBarParticleStopLater(double delay) {
    int gen = ++g_dbBarParticleGen;
    dbLater("doDbBarParticleHide:",
            mLong(K("NSNumber"), "numberWithInt:", gen), delay);
}
static void onDbBarParticleHide(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj && respondsTo(obj, "intValue")
        ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_dbBarParticleGen || !g_dbBarEmitter) return;
    dbBarParticleFloat(g_dbBarEmitter, "setBirthRate:", 0.0);
    /* 尾巴粒子活完再摘层,不残影不常驻 */
    int gen2 = ++g_dbBarParticleGen;
    dbLater("doDbBarParticleRemove:",
            mLong(K("NSNumber"), "numberWithInt:", gen2), 0.55);
}
static void onDbBarParticleRemove(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj && respondsTo(obj, "intValue")
        ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_dbBarParticleGen || !g_dbBarEmitter) return;
    v0(g_dbBarEmitter, "removeFromSuperlayer"); /* ai.db12 粒子层摘除不常驻 */
}
static void dbBarParticleAt(double x, double y, double angle, double spin) {
    int budget = dbBarParticleBudget();
    if (!budget || !g_musePage) return;
    if (!g_dbBarEmitter) {
        g_dbBarEmitter = m0(K("CAEmitterLayer"), "layer");
        if (!g_dbBarEmitter) return;
        v0(g_dbBarEmitter, "retain");
        g_dbBarCell = m0(K("CAEmitterCell"), "emitterCell");
        if (!g_dbBarCell) { v0(g_dbBarEmitter, "release");
                            g_dbBarEmitter = NULL; return; } /* ai.db101 半建发射器不留 */
        v0(g_dbBarCell, "retain");
        id_t img = m1(K("UIImage"), "systemImageNamed:", ns("circle.fill"));
        if (img) v1(g_dbBarCell, "setContents:", m0(img, "CGImage"));
        v1(g_dbBarCell, "setColor:", m0(ceAccent(), "CGColor"));
        dbBarParticleFloat(g_dbBarCell, "setLifetime:", 0.45);
        dbBarParticleFloat(g_dbBarCell, "setLifetimeRange:", 0.15);
        mD(g_dbBarCell, "setVelocity:", 46.0);
        mD(g_dbBarCell, "setVelocityRange:", 26.0);
        mD(g_dbBarCell, "setEmissionRange:", 6.2832);
        dbBarParticleFloat(g_dbBarCell, "setScale:", 0.16);
        dbBarParticleFloat(g_dbBarCell, "setScaleRange:", 0.07);
        dbBarParticleFloat(g_dbBarCell, "setAlphaSpeed:", -1.8);
        id_t cells[1] = { g_dbBarCell };
        v1(g_dbBarEmitter, "setEmitterCells:", arrOf(cells, 1));
        v1(g_dbBarEmitter, "setEmitterShape:", ns("point"));
        mD(g_dbBarEmitter, "setZPosition:", 999.0);
    }
    /* ai.db101 粒子色跟随当前主题(旧版建时定色,切主题仍旧色) */
    v1(g_dbBarCell, "setColor:", m0(ceAccent(), "CGColor"));
    id_t host = m0(g_musePage, "layer");
    if (host && m0(g_dbBarEmitter, "superlayer") != host)
        v1(host, "addSublayer:", g_dbBarEmitter);
    vPoint(g_dbBarEmitter, "setEmitterPosition:", (CGPoint_t){x, y});
    mD(g_dbBarCell, "setEmissionLongitude:", angle); /* ai.db12 拖动方向决定发射朝向 */
    dbBarParticleFloat(g_dbBarCell, "setSpin:", spin); /* ai.db12 拖动速度决定粒子旋转 */
    dbBarParticleFloat(g_dbBarCell, "setSpinRange:", 2.4);
    dbBarParticleFloat(g_dbBarCell, "setBirthRate:", (double)budget);
    dbBarParticleFloat(g_dbBarEmitter, "setBirthRate:", 1.0);
}
/* 2026-12-28 左右卡按钮抄查ID页胶囊按压:transform.scale 0.96<->1.0,
   CE_TOOL_PRESS时长+CE_ANIME_EXPO曲线(chipSetSel同参数),旧粒子全砍 */
static void onDaCardPress(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    int down = respondsTo(sender, "isHighlighted") && mBool0(sender, "isHighlighted");
    double sc = down ? 0.96 : 1.0;
    id_t bl = m0(sender, "layer");
    double cur = 1.0;
    id_t pres = bl && respondsTo(bl, "presentationLayer") ? m0(bl, "presentationLayer") : NULL;
    id_t cv = pres ? m1(pres, "valueForKeyPath:", ns("transform.scale")) : NULL;
    if (cv && respondsTo(cv, "doubleValue")) cur = mDouble(cv, "doubleValue");
    CGAffine_t tr = {sc, 0, 0, sc, 0, 0};
    ceNoAnim(^{ ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(sender, S("setTransform:"), tr); });
    if (bl && respondsTo(bl, "addAnimation:forKey:")) {
        id_t a = ceAnimeAnim("transform.scale", cur, sc, CE_TOOL_PRESS, 0, CE_ANIME_EXPO);
        if (a) m2(bl, "addAnimation:forKey:", a, ns("anime.card.sc"));
    }
}
static void daCardPressAttach(id_t b) {
    if (!b || !g_actionTarget) return;
    vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget,
            S("doDaCardPress:"), 1UL | 64UL | 128UL | 256UL);
    /* 按压灰层砍:showsTouch灰晕关,图/字按压不变淡,只留0.96缩放 */
    if (respondsTo(b, "setShowsTouchWhenHighlighted:"))
        vBool(b, "setShowsTouchWhenHighlighted:", 0);
    if (respondsTo(b, "setAdjustsImageWhenHighlighted:"))
        vBool(b, "setAdjustsImageWhenHighlighted:", 0);
    if (respondsTo(b, "titleColorForState:")) {
        id_t tc = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            b, S("titleColorForState:"), 0UL);
        if (tc) mCN(b, "setTitleColor:forState:", tc, 1);
    }
}
static void onDbBarParticleDown(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !g_musePage) return;
    /* ai.db101 粒子坐标全层级转换:旧版只加一层superview偏移,
       左页行(卡/host/滚动/抽屉多层嵌套)粒子飞到错位 */
    CGRect_t bf = frameOf(sender);
    CGPoint_t c = {bf.size.w / 2.0, bf.size.h / 2.0};
    if (respondsTo(sender, "convertPoint:toView:"))
        c = ((CGPoint_t (*)(id_t, SEL_T, CGPoint_t, id_t))objc_msgSend)(
            sender, S("convertPoint:toView:"), c, g_musePage);
    else { c.x += bf.origin.x; c.y += bf.origin.y; }
    dbBarParticleAt(c.x, c.y, -1.5708, 3.2);
    dbBarParticleStopLater(0.22); /* ai.db12 点按短簇即停 */
}
static void onDbBarParticlePan(id_t self, SEL_T cmd, id_t g) {
    (void)self; (void)cmd;
    if (!g || !g_musePage) return;
    long st = (long)mLL(g, "state");
    if (st == 3 || st == 4 || st == 5) { /* ended/cancelled/failed */
        dbBarParticleStopLater(0.05); return;
    }
    CGPoint_t p = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        g, S("locationInView:"), g_musePage);
    CGPoint_t v = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        g, S("velocityInView:"), g_musePage);
    double speed = sqrt(v.x * v.x + v.y * v.y);
    double angle = speed > 30.0 ? atan2(v.y, v.x) : -1.5708;
    double spin = speed / 90.0; if (spin > 9.0) spin = 9.0;
    if (v.x < 0) spin = -spin; /* ai.db12 左右拖旋转方向跟手 */
    dbBarParticleAt(p.x, p.y, angle, spin);
    /* ai.db101 拖动每帧排一个定时器浪费主线程:0.3s内只续一次,
       停手后最迟0.9+0.3s停发,视觉无差 */
    { static double lastStopSched;
      double nowS = CACurrentMediaTime();
      if (nowS - lastStopSched > 0.3) {
          lastStopSched = nowS;
          dbBarParticleStopLater(0.9); /* ai.db12 停手自动停发,拖动续命 */
      } }
}
/* ai.db3 iOS26-27全机型:断点XS<375/S<390/M<430/L430-439/XL>=440;
   Pro Max 430-440优先6胶囊,其余兼容不溢出。safeArea不写死。 */
static UIEdgeInsets_t dbSafeInsets(void) {
    UIEdgeInsets_t z = {0,0,0,0};
    id_t views[3] = {g_musePage, g_mainWindow, g_rootView};
    for (int i = 0; i < 3; i++) {
        id_t v = views[i];
        if (v && respondsTo(v, "safeAreaInsets")) {
            UIEdgeInsets_t ins = ((UIEdgeInsets_t(*)(id_t, SEL_T))objc_msgSend)(v, S("safeAreaInsets"));
            if (ins.top > z.top) z.top = ins.top;
            if (ins.left > z.left) z.left = ins.left;
            if (ins.right > z.right) z.right = ins.right;
            if (ins.bottom > z.bottom) z.bottom = ins.bottom;
        }
    }
    return z;
}
/* ai.p16 把任意深层子视图(含滚动容器内的行)换算到 rootView 坐标:
   逐层累加父视图 origin,滚动容器扣 contentOffset,锚点定位才跟按钮一致 */
/* 移植D:豆包旧功能行刮取/锚点菜单声明已删,左卡行由36b sideItems驱动 */
/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 6260-7563 ===== */
static double dbDrawerWidth(void) {
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    double w = W * 0.78; if (w > 320.0) w = 320.0; if (w < 260.0) w = 260.0;
    return w;
}
/* 移植D:旧对话/工作模式变量已删,左卡由36b六AI通用内容驱动 */
static void dbDrawerRefresh(void) {
    if (!g_dbDrawer) return;
    if (g_dbDrawerTitle) { /* ai.sixai 标题=当前AI名,六家同形态(36b左卡同口径) */
        const char *tn = kMxAssistants[aiCurIdx()].name;
        if (strcmp(g_dbDrawerBtnCache[0], tn)) { /* ai.db47 标题变了才写左卡按钮不抽搐 */
            snprintf(g_dbDrawerBtnCache[0], sizeof(g_dbDrawerBtnCache[0]), "%s", tn);
            v1(g_dbDrawerTitle, "setText:", ns(tn)); } }
    if (g_dbDrawerSub) { /* 36b左卡副行口径,不再报豆包模式/云电脑(旧功能已删) */
        const char *t0 = "左侧功能 · 历史对话";
        if (strcmp(g_dbDrawerSubCache, t0)) {
            snprintf(g_dbDrawerSubCache, sizeof(g_dbDrawerSubCache), "%s", t0);
            v1(g_dbDrawerSub, "setText:", ns(t0)); }
    }
}
static int dbDrawerActive(void) { /* ai.db17 抽屉打开dock禁用不能跳转 */
    return g_dbDrawerOpen != 0 || fabs(g_dbDrawerProgress) > 0.001;
}
/* ai.p14 左页功能面板统一贴被点的行弹出:抽屉开着时用抽屉行当锚 */
static int dbDrawerIsOpen(void) { /* ai.db29 堆叠状态:左右任一全开 */
    return g_dbDrawerOpen != 0 && fabs(g_dbDrawerProgress) > 0.9;
}
/* ai.p5 圆角阴影路径走CG直建,不依赖UIBezierPath */
extern void *CGPathCreateWithRoundedRect(CGRect_t, double, double, const void *);
extern void CGPathRelease(void *);
static void dbDrawerBackdropEnsure(double W, double H) {
    (void)W; (void)H;
    /* ai.db95 主对话最底层遮罩去掉+通用最底层遮罩去掉:全屏底遮罩
       不再创建,旧的直接摘除;主对话/通用卡角只靠衔接影+上下影过渡,
       ai.db18 底部主题底填满/ai.db65 上下留白第一种旧口径作废 */
    if (g_dbDrawerBackdrop) {
        v0(g_dbDrawerBackdrop, "removeFromSuperview");
        v0(g_dbDrawerBackdrop, "release");
        g_dbDrawerBackdrop = NULL;
    }
    /* ai.db89 圈处底色去掉阴影过渡补四角 ai.db93 右界面最底层遮罩去掉:不建不藏,变量已删
       ai.db65 上下留白第一种:背景同主题色填满上下外扩(旧口径作废,不再建底) */
}
static void dbStackFixedCorner(id_t view) {
    /* ai.db52 三卡圆角固定40:只在切换段校准一次,同值不重设防抽搐 */
    if (!view) return;
    id_t layer = m0(view, "layer");
    if (!layer) return;
    if (respondsTo(layer, "cornerRadius")) {
        double curR = ((double (*)(id_t, SEL_T))objc_msgSend)(layer, S("cornerRadius"));
        if (fabs(curR - DB_STACK_CARD_RADIUS) >= 0.01)
            mD(layer, "setCornerRadius:", DB_STACK_CARD_RADIUS);
    } else mD(layer, "setCornerRadius:", DB_STACK_CARD_RADIUS);
    if (respondsTo(layer, "setCornerCurve:"))
        v1(layer, "setCornerCurve:", ns("continuous"));
    if (respondsTo(layer, "setMaskedCorners:"))
        v1Long(layer, "setMaskedCorners:", 15); /* ai.db22 三卡四角圆角一模一样 */
    /* ai.db88 聊天界面圆角修:清残留layer.mask,防旧mask盖住四角裁剪底部直角 */
    if (respondsTo(layer, "mask") && m0(layer, "mask"))
        v1(layer, "setMask:", NULL);
    vBool(layer, "setMasksToBounds:", 1);
    vBool(view, "setClipsToBounds:", 1); /* ai.db88 四角恒裁剪 */
}
static void dbPageGlassPlate(id_t card) {
    /* ai.p2 页面卡去矩形底:卡本体不再铺 ceSoft 实色矩形,改垫同圆角液态玻璃,
       底色全清+四角40连续圆角恒裁剪,圆角外面不再露出方形矩形底色;
       玻璃层垫最底,内容照常在上层,字压得住 */
    if (!card) return;
    /* ai.p6 页面卡必须有可读底:磨砂层万一没出来(机型/系统差异)也不能透明,
       先垫一层 90% 卡片白,模糊层再叠上去做雾面;两者都按40圆角裁剪 */
    v1(card, "setBackgroundColor:", tinted(ceCard(), 0.90));
    vBool(card, "setOpaque:", 0);
    vBool(card, "setClipsToBounds:", 1);
    dbStackFixedCorner(card);
    /* ai.p4 大卡不再用 UIGlassEffect(整屏尺寸的液态玻璃着色器在真机上不稳,
       且系统玻璃为控件设计);改系统 UIBlurEffect 磨砂背板+极淡白雾,
       同 40 圆角裁剪,外观仍是毛玻璃卡,圆角外不再露任何矩形 */
    id_t bv = m1(card, "viewWithTag:", (id_t)(long)987710);
    if (!bv) {
        id_t fxCls = K("UIBlurEffect");
        id_t veCls = K("UIVisualEffectView");
        id_t eff = NULL;
        if (fxCls && respondsTo(fxCls, "effectWithStyle:"))
            eff = mLong(fxCls, "effectWithStyle:", 11); /* systemUltraThinMaterialLight */
        if (!eff && fxCls) eff = mLong(fxCls, "effectWithStyle:", 1);
        if (eff && veCls && respondsTo(veCls, "initWithEffect:")) {
            bv = m1(veCls, "initWithEffect:", eff);
            if (bv) {
                v1Long(bv, "setTag:", 987710);
                vBool(bv, "setUserInteractionEnabled:", 0);
                v1Long(bv, "setAutoresizingMask:", 18);
                if (respondsTo(card, "insertSubview:atIndex:"))
                    mCN(card, "insertSubview:atIndex:", bv, 0);
                else v1(card, "addSubview:", bv);
                v0(bv, "release");
                id_t cv = respondsTo(bv, "contentView") ? m0(bv, "contentView") : bv;
                id_t mist = initFrame(C("UIView"), RECT(0, 0, 1, 1));
                if (cv && mist) {
                    v1Long(mist, "setTag:", 987711);
                    v1Long(mist, "setAutoresizingMask:", 18);
                    vBool(mist, "setUserInteractionEnabled:", 0);
                    v1(mist, "setBackgroundColor:", tinted(ceCard(), 0.10));
                    v1(cv, "addSubview:", mist);
                }
            }
        }
    }
    if (bv) {
        CGRect_t bf = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(card, S("bounds"));
        vR(bv, "setFrame:", RECT(0, 0, bf.size.w, bf.size.h));
        vBool(bv, "setClipsToBounds:", 1);
        id_t bl = m0(bv, "layer");
        if (bl) {
            mD(bl, "setCornerRadius:", DB_STACK_CARD_RADIUS);
            if (respondsTo(bl, "setCornerCurve:")) v1(bl, "setCornerCurve:", ns("continuous"));
            vBool(bl, "setMasksToBounds:", 1);
        }
        id_t cv2 = respondsTo(bv, "contentView") ? m0(bv, "contentView") : NULL;
        id_t mist2 = cv2 ? m1(cv2, "viewWithTag:", (id_t)(long)987711) : NULL;
        if (mist2) vR(mist2, "setFrame:", RECT(0, 0, bf.size.w, bf.size.h));
    }
    id_t layer = m0(card, "layer");
    if (layer) vFloat(layer, "setShadowOpacity:", 0.0f);
}
static void dbInnerClearStyle(id_t v) {
    /* ai.p2 内层/滚动容器只清底+同圆角裁剪,不重复叠玻璃(双层毛玻璃会发白发闷) */
    if (!v) return;
    v1(v, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(v, "setOpaque:", 0);
    vBool(v, "setClipsToBounds:", 1);
    dbStackFixedCorner(v);
}
static void dbGenDrawerFullStyle(id_t card) {
    /* ai.db59 右卡直接全屏铺满不固定位置:滑动过程保留跟手,全开W×H盖住中间不露
       ai.db63 上下两边圆角做圆角平移不缩放:右卡也要圆角,固定40四角裁剪,
       整卡只平移进出,上下圆角随卡平移不缩放不变形 */
    if (!card) return;
    dbPageGlassPlate(card); /* ai.p2 右卡/左卡实色矩形底改液态玻璃底板,圆角外不露方角 */
    /* ai.p8 右通用页仍透出聊天字:90%白不够实,右卡直接改完全不透明卡片底,
       模糊层留着不影响(压在实底上等于白),圆角40裁剪不变 */
    v1(card, "setBackgroundColor:", ceCard());
    id_t layer = m0(card, "layer");
    if (layer) mD(layer, "setBorderWidth:", 0.0);
    { CGRect_t b = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(card, S("bounds"));
      bgInstallChatCard(card, 2, b.size.w, b.size.h); } /* build280 右卡统一卡bounds */
}
static void dbDrawerCardStyle(id_t card) {
    /* ai.db22 三界面同尺寸同圆角主题深色跟随:左/中/右整卡W×H,四角同一40连续圆角,
       背景统一动态ceSoft(系统深色/设置深色/主题色自动跟随),卡本体零投影无黑底
       ai.db52 左/右卡圆角固定40不随进度缩放改变 */
    if (!card) return;
    dbPageGlassPlate(card); /* ai.p2 左卡同理:去实色矩形底,垫同圆角玻璃 */
    { CGRect_t b = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(card, S("bounds"));
      bgInstallChatCard(card, 0, b.size.w, b.size.h); } /* build280 左卡统一卡bounds */
}
/* ai.db34 GitHub iOS堆叠同款单transform layout:三卡位置缩放只走这一个函数,
   --x/--y/--s等价物,拖动吸附展开同一套变换,不再各卡各算 */
static CGAffine_t dbStackLayout(double scale, double x, double y, double refW) {
    return (CGAffine_t){scale, 0, 0, scale, x + (1.0 - scale) * refW / 2.0, y};
}
/* ai.db36 三者一起推倒重来:MXCardLayout单布局属性插值(后卡按深度缩放错位80
   重叠压住)+PanoramicView整屏同尺寸画布一滑切换(左/中/右全尺寸不裁宽不压扁)
   +DeckTransition交互百分比驱动(presenting等比缩小圆角,松手速度继承finish/cancel)。
   唯一进度p算全部卡属性,拖动吸附回弹共用,每帧只写transform/opacity,圆角固定不写。 */
typedef struct {
    double mainScale, mainX, mainRadius;
    double leftScale, leftX, leftRadius;
    double rightScale, rightX, rightRadius;
    double shadowOpacity, dockAlpha;
} DbStackAttrs;
static DbStackAttrs dbStackAttrs(double progress, double W, double dw) {
    DbStackAttrs a; double ap = fabs(progress);
    double ease = ap > 1 ? 1 : ap; /* ai.db36 DeckTransition百分比线性插值缓动只在spring */
    double lp0 = progress > 0 ? ease : 0;
    double over = progress > 1 ? progress - 1.0 : 0;
    a.mainScale = 1.0; /* ai.db63 中间卡圆角平移不缩放:scale恒1上下圆角随卡平移 */
    /* ai.db73 dock左右滑动都跟随动画一致:中间卡左右镜像平移(右滑+dw/左滑-dw,
       过冲同镜像),dock同中间tx平移,两边露出/遮挡幅度一致不再一边全露一边只露一钮 */
    a.mainX = progress > 0 ? dw * lp0 + over * W * 0.5
            : progress < 0 ? -dw * ease - (ap > 1 ? ap - 1.0 : 0.0) * W * 0.5 : 0.0;
    a.mainRadius = DB_STACK_CARD_RADIUS; /* ai.db52 中间卡圆角固定40不随进度改变 */
    /* ai.db36 MXCardLayout后卡深度:左卡0.86深度位随露出长到与主卡同0.92,错位80归零 */
    a.leftScale = 1.0; /* ai.db63 左卡圆角平移不缩放:scale恒1上下圆角随卡平移 ai.db37 左卡scale全开1圆角40 */
    a.leftX = -80.0 * (1.0 - lp0); /* ai.db34 80px步进:后卡每层错80跟随归零 */
    /* ai.db52 三张卡片圆角固定不变:左卡恒定40,不做圆角过渡动画 */
    a.leftRadius = DB_STACK_CARD_RADIUS; /* ai.db52 左卡圆角固定40不随进度改变 */
    /* ai.db36 PanoramicView右卡整屏画布滑入完全盖住,Deck式0.94长到1 */
    a.rightScale = 1.0; /* ai.db63 右卡圆角平移不缩放:scale恒1 ai.db59 右卡全屏铺满scale恒1上下不留隙 */
    a.rightX = progress < -1 ? -W - (ap - 1.0) * W * 0.5
                             : -W * ap; /* ai.db59 滑动保留1:1跟手不固定位置,全开x=0盖住中间 */
    a.rightRadius = DB_STACK_CARD_RADIUS; /* ai.db63 右卡也要圆角固定40平移不缩放 */
    a.shadowOpacity = ease; /* ai.db54 阴影渐变由深到浅:渐变层opacity随进度,色阶深浅在渐变内不再均匀色 */
    a.dockAlpha = 1.0; /* ai.db44 dock颜色不置灰与主界面一致只禁用功能不消失 */
    return a;
}
/* ai.db47 全面检查三界面抽搐卡屏:层级已在顶不重排,无条件bringToFront
   跨bucket重排正是三卡/按钮闪一帧根因之一 */
static void dbBringFrontIfNeeded(id_t parent, id_t view) {
    if (!parent || !view || m0(view, "superview") != parent) return;
    id_t subs = m0(parent, "subviews"); unsigned long n = subs ? countOf(subs) : 0;
    if (n && atIndex(subs, n - 1) != view) v1(parent, "bringSubviewToFront:", view);
}
/* ai.db49 左右卡快速滑动抽搐卡屏:已在目标下层不重复insertSubview重排层级 */
static void dbInsertBelowIfNeeded(id_t parent, id_t view, id_t below) {
    if (!parent || !view || !below || m0(below, "superview") != parent) return;
    if (m0(view, "superview") == parent) {
        id_t subs = m0(parent, "subviews"); unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 1; i < n; i++)
            if (atIndex(subs, i) == below && atIndex(subs, i - 1) == view) return;
    } else v0(view, "removeFromSuperview");
    if (respondsTo(parent, "insertSubview:belowSubview:"))
        ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
            parent, S("insertSubview:belowSubview:"), view, below);
}
static void dbStackInterfaceRestore(void) {
    /* ai.db53 界面啥也没了只剩dock修回:pageStrip/左右卡/影/底禁止负zPosition,
       负值会把整页压到root超铺背景层后面只剩dock;全回0靠sibling顺序,dock最后提层 */
    id_t vs[5] = {g_dbDrawerBackdrop, g_pageStrip, g_dbDrawerShadow, g_dbGenDrawer, g_dockBar};
    for (int i = 0; i < 5; i++) if (vs[i]) {
        id_t lay = m0(vs[i], "layer");
        if (lay && respondsTo(lay, "zPosition")) {
            double cz = ((double (*)(id_t, SEL_T))objc_msgSend)(lay, S("zPosition"));
            if (cz != 0.0) mD(lay, "setZPosition:", 0.0); } }
    if (g_pageStrip) { vBool(g_pageStrip, "setHidden:", 0); mD(g_pageStrip, "setAlpha:", 1.0); }
    if (g_musePage) mD(g_musePage, "setAlpha:", 1.0); /* ai.db53 主界面不透明不消失 */
}
static double g_dbDockTxQ = 9999, g_dbDockTyQ = 9999; /* ai.db70 dock闪修:同位不重写transform/alpha/影 */
static id_t g_dbDockClipMask; static double g_dbDockClipQ = -9999; /* ai.db75 dock两边统一固定跟随中间:右滑同左滑tx=中间卡,左滑进第三卡按第三卡左缘裁剪dock不压第三卡 */
static void dbDockRootEnsure(double W, double H) {
    /* ai.db71 查dock是否挂豆包容器里移出到根跟随中间:dock建在root,
       若被重挂进pageStrip/musePage等豆包容器,容器平移裁剪会带dock闪/消失,
       且bringFront守卫因父视图不对直接放弃。结构段强制移回root最上,
       帧复位canonical dock位,随后transform同中间卡跟随,不改外观尺寸 */
    if (!g_dockBar || !g_rootView) return;
    if (m0(g_dockBar, "superview") != g_rootView) {
        v0(g_dockBar, "removeFromSuperview");
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dockBar, S("setTransform:"), (CGAffine_t){1.0,0,0,1.0,0,0});
        g_dbDockTxQ = 9999; g_dbDockTyQ = 9999;
        vR(g_dockBar, "setFrame:",
           RECT(CE_DOCK_MARGIN, H - 102.0, W - CE_DOCK_MARGIN * 2.0, CE_DOCK_H)); /* build272 瘦dock底边不变 */
        v1(g_rootView, "addSubview:", g_dockBar); /* ai.db71 dock移出豆包容器挂root */
    }
    dbBringFrontIfNeeded(g_rootView, g_dockBar);
    /* ai.db72 评审团定版dock层级:恒root最上跟随中间完整,堆叠期实底不透右卡半压透出,静止玻璃原样
       ai.db74 方案一dock被通用半压透出修完整跟随中间:实底垫玻璃层下无效
       (UIGlassEffect采样dock身后通用卡/中间卡,衔接线两侧明暗劈开半透),
       实底必须盖在玻璃层上、seg/标签下,堆叠期整颗dock实底完整不透,
       仍同中间卡tx/ty平移跟随;静止藏实底恢复玻璃原样 */
    { id_t bk = m1(g_dockBar, "viewWithTag:", (id_t)(long)987072);
      CGRect_t bb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dockBar, S("bounds"));
      if (!bk) {
        bk = initFrame(C("UIView"), RECT(0, 0, bb.size.w, bb.size.h));
        v1Long(bk, "setTag:", 987072);
        v1Long(bk, "setAutoresizingMask:", 18);
        vBool(bk, "setUserInteractionEnabled:", 0);
        vBool(bk, "setHidden:", 1);
        v1(g_dockBar, "addSubview:", bk); /* ai.db74 先挂入再按玻璃/seg序定位 */
      }
      v1(bk, "setBackgroundColor:", ceCard()); /* ai.db74 实底动态色深浅跟随不透 */
      vBool(bk, "setOpaque:", 1);
      { CGRect_t bf2 = frameOf(bk);
        if (bf2.origin.x != 0 || bf2.origin.y != 0 ||
            bf2.size.w != bb.size.w || bf2.size.h != bb.size.h)
            vR(bk, "setFrame:", RECT(0, 0, bb.size.w, bb.size.h)); } /* ai.db74 实底恒满dock bounds不留半截 */
      roundView(bk, 37.0);
      /* ai.db74 层序:玻璃(987001) < 实底(987072) < seg/标签;已对序不重排防闪 */
      { id_t subs = m0(g_dockBar, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        long bkI = -1, glI = -1, segI = -1;
        for (unsigned long i = 0; i < n; i++) { id_t sv = atIndex(subs, i);
            if (sv == bk) bkI = (long)i;
            else if (g_dockSeg && sv == g_dockSeg) segI = (long)i;
            else if (sv && respondsTo(sv, "tag") &&
                     ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == CE_GLASS_TAG)
                glI = (long)i; }
        if (bkI >= 0 && ((glI >= 0 && bkI < glI) || (segI >= 0 && bkI > segI))) {
            if (segI >= 0 && respondsTo(g_dockBar, "insertSubview:belowSubview:"))
                ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                    g_dockBar, S("insertSubview:belowSubview:"), bk, g_dockSeg);
            else if (glI >= 0 && respondsTo(g_dockBar, "insertSubview:aboveSubview:"))
                ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                    g_dockBar, S("insertSubview:aboveSubview:"), bk,
                    m1(g_dockBar, "viewWithTag:", (id_t)(long)CE_GLASS_TAG));
        } }
    }
}
static void dbGenDrawerChatEnsure(double W, double H) {
    /* ai.db73 右通用功能只属chat界面模块:挂pageStrip内chat页槽(musePage上层),
       不挂软件root最上层容器;五页切换随chat页走,非chat页不出现不盖其他页。
       帧在chat槽右侧一页(3W),transform右移入盖chat,与左卡同属chat模块。 */
    if (!g_dbGenDrawer || !g_pageStrip || !g_musePage) return;
    if (m0(g_dbGenDrawer, "superview") != g_pageStrip) {
        v0(g_dbGenDrawer, "removeFromSuperview");
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dbGenDrawer, S("setTransform:"), (CGAffine_t){1.0,0,0,1.0,0,0});
        vR(g_dbGenDrawer, "setFrame:", RECT(W * 3, 0, W, H)); /* build172 四角内缩5不贴屏边被切 */
        if (m0(g_musePage, "superview") == g_pageStrip &&
            respondsTo(g_pageStrip, "insertSubview:aboveSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                g_pageStrip, S("insertSubview:aboveSubview:"),
                g_dbGenDrawer, g_musePage); /* ai.db73 右通用只在chat模块内盖中间卡 */
        else v1(g_pageStrip, "addSubview:", g_dbGenDrawer);
        g_dbStackShadowSide = 0; /* 影层随之重挂chat内 */
    }
}
static void dbDrawerApply(double progress) {
    /* ai.db16 双向抽屉 ai.db16 两边圆角一样 ai.db16 通用抽屉右侧露出裁剪
       ai.db13 主界面缩放圆角跟随 ai.db13 dock跟随主界面右移 ai.db15 主界面实底圆角跟随 ai.db15 抽屉在pageStrip上层按露出宽度裁剪 ai.db17 衔接循序渐进:左QQ半遮大圆角渐变阴影,右完整界面切换不半遮,
       背景以主界面主题ceSoft为准,dock打开禁用 */
    /* ai.db35 评审团网上对照苹果堆叠后台推倒重来:单进度驱动,拖动1:1无transition,
       每帧段只写transform/opacity,圆角固定不写;层级重排/全屏背景/frame/静态layer
       全部进切换段只在方向/阈值/W/H变化时做一次,不再每帧全量重排抽帧 */
    /* ai.db25 右拉到位置拉不动自动回弹衔接处:允许橡皮筋过冲到1.055,松手弹回1衔接位 */
    if (progress < -1.055) progress = -1.055; if (progress > 1.055) progress = 1.055; /* ai.db48 两侧边界橡皮筋过冲封顶回弹不抽 */
    g_dbDrawerProgress = progress;
    double ap = fabs(progress);
    double easeAp = ap > 1 ? 1 : ap; /* ai.db25 过冲时缩放阴影封顶圆角固定不继续变形 */
    double ease = easeAp; /* ai.db17 阴影透明循序渐进圆角固定 ai.db35 评审:apply内全线性插值缓动只放settle曲线,不先平移后缩圆 */
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    double H = g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h;
    /* ai.db18 苹果切换后台堆叠:前景卡缩小后层卡视差放大,QQ式大圆角;左半遮右完整切换 */
    /* ai.db22 主中间:右滑右移露左卡;左滑只微退缩小,右卡整卡滑入完全盖住中间,不再主卡整页让位留缝 */
    /* ai.db33 照搬iOS堆叠后台运行逻辑:卡片同尺寸、只等比缩放绝不非等比压扁,
       整叠横向平移+后卡视差慢移,前卡压后卡,圆角恒定视觉值,无淡入无压暗 */
    double dw = dbDrawerWidth();
    DbStackAttrs at = dbStackAttrs(progress, W, dw); /* ai.db36 单进度全卡属性 */
    double scale = at.mainScale; /* ai.db33 等比缩放 */
    double dx = at.mainX; /* ai.db33 过冲只中间卡动 */
    (void)at.mainRadius; /* ai.db52 三卡圆角固定40不补偿缩放,切换段一次校准 */
    int side = progress > 0.001 ? 1 : progress < -0.001 ? -1 : 0;
    if (side) g_dbStackSide = side;
    /* ai.db43 关闭方向三卡transform补齐:settle到0时按上次方向继续驱动左/右卡与影 */
    int effSide = side ? side : (g_dbStackAnimating ? g_dbStackSide : 0);
    int bucket = effSide * 10 + (progress > 0.9 ? 1 : 0) + (progress < -0.9 ? 2 : 0);
    int structural = bucket != g_dbStackBucket || W != g_dbStackBW || H != g_dbStackBH;
    /* build342 首触解锁:左全开落位后滚动/交互残留禁用,旧靠衔接处
       滑几下触发冻结/恢复才解锁。静止全开每帧核对,禁用即强制开
       (只在状态不对时写,不进每帧重排),首触直接上下滑。右同。 */
    if (!g_dbStackAnimating && !g_dbDrawerAxisLocked) {
        if (progress > 0.99 && g_dbDrawer && g_dbDrawerScroll) {
            int di = respondsTo(g_dbDrawer, "isUserInteractionEnabled") ? mBool0(g_dbDrawer, "isUserInteractionEnabled") : 1;
            int si = respondsTo(g_dbDrawerScroll, "isUserInteractionEnabled") ? mBool0(g_dbDrawerScroll, "isUserInteractionEnabled") : 1;
            int se = respondsTo(g_dbDrawerScroll, "isScrollEnabled") ? mBool0(g_dbDrawerScroll, "isScrollEnabled") : 1;
            if (!di || !si || !se) {
                vBool(g_dbDrawer, "setUserInteractionEnabled:", 1);
                vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1);
                vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
                vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
                crumbLog("build342 左落位解锁 drawer=%d scrollInteract=%d scrollEnabled=%d", di, si, se);
            }
        }
        if (progress < -0.99 && g_dbGenDrawer && g_dbGenDrawerScroll) {
            int di = respondsTo(g_dbGenDrawer, "isUserInteractionEnabled") ? mBool0(g_dbGenDrawer, "isUserInteractionEnabled") : 1;
            int si = respondsTo(g_dbGenDrawerScroll, "isUserInteractionEnabled") ? mBool0(g_dbGenDrawerScroll, "isUserInteractionEnabled") : 1;
            int se = respondsTo(g_dbGenDrawerScroll, "isScrollEnabled") ? mBool0(g_dbGenDrawerScroll, "isScrollEnabled") : 1;
            if (!di || !si || !se) {
                vBool(g_dbGenDrawer, "setUserInteractionEnabled:", 1);
                vBool(g_dbGenDrawerScroll, "setUserInteractionEnabled:", 1);
                vBool(g_dbGenDrawerScroll, "setScrollEnabled:", 1);
                vBool(g_dbGenDrawerScroll, "setAlwaysBounceVertical:", 1); /* build343 右同左 */
                crumbLog("build342 右落位解锁 drawer=%d scrollInteract=%d scrollEnabled=%d", di, si, se);
            }
        }
    }
    /* ai.db49 快速滑动触摸采样快于刷新:同进度/同纵移/同bucket事件合并,不重复写transform抽搐 */
    if (!structural && fabs(progress - g_dbStackLastP) < 0.0004 &&
        fabs(g_dbStackY - g_dbStackLastY) < 0.01) return;
    g_dbStackLastP = progress; g_dbStackLastY = g_dbStackY;
    if (structural) { /* ai.db35 切换段:只在跨界时跑,不进每帧 */
        if (effSide != 0 && g_dbSheetMask) dbAttachSheetClose(-2); /* build177 左右卡打开先关控制面板防叠印,三卡位移压暗参数不动 */
        g_dbStackBucket = bucket; g_dbStackBW = W; g_dbStackBH = H;
        g_dbStackShadowQ = -1; /* ai.db52 圆角固定无量化缓存,切换段校准三卡 */
        int settling = g_dbStackAnimating; /* ai.db35 吸附动画中不提前藏卡,完成才藏 ai.db43 settle门 */
        dbDrawerBackdropEnsure(W, H);
        /* build172 四页+三卡四角:strip内每页同40半径四角裁剪,静止滑动都不切 */
        if (g_pageStrip) { id_t psubs = m0(g_pageStrip, "subviews");
            unsigned long pn = psubs ? countOf(psubs) : 0;
            for (unsigned long pi = 0; pi < pn; pi++) {
                id_t pv = atIndex(psubs, pi);
                if (pv && pv != g_dbDrawerShadow) dbStackFixedCorner(pv);
            } }
        if (g_dbDrawerBackdrop)
            vBool(g_dbDrawerBackdrop, "setHidden:", ap <= 0.001 && !settling);
        if (g_rootView)
            v1(g_rootView, "setBackgroundColor:",
               effSide != 0 ? m0(K("UIColor"), "clearColor") : dbStackSoft());
            /* ai.db91 主界面最底层矩形底色去掉:堆叠期根底透明不垫矩形底色,
               回中间恢复主题软色,卡角空白只靠上版阴影过渡 */
        if (g_musePage) {
            dbMainCardOpaqueEnsure(W, H); /* ai.db60 主卡恒实底背板不透左卡不透气泡 */
            id_t layer = m0(g_musePage, "layer");
            if (layer) {
                /* ai.db52 中间卡圆角固定40不随进度缩放屏幕改变,恒裁剪不突然出现圆角 */
                dbStackFixedCorner(g_musePage);
                /* ai.db18 阴影只能两界面垂直衔接处:卡片本体不投上下/底部阴影 */
                vFloat(layer, "setShadowOpacity:", 0.0f);
                mD(layer, "setShadowRadius:", 0.0);
                /* ai.db86 最外一圈描边环去掉:整卡发丝边把圆角轮廓勾得太明显,
                   衔接只靠朦胧渐变影,不勾边不显圆角环 */
                mD(layer, "setBorderWidth:", 0.0);
            }
            vBool(g_musePage, "setClipsToBounds:", 1); /* ai.db52 中间卡固定圆角恒裁剪 */
            /* ai.db43 a11y被压卡隐藏:右卡全开盖住中间时中间不进无障碍树 */
            vBool(g_musePage, "setAccessibilityElementsHidden:",
                  progress < -0.9 && !g_dbStackAnimating);
        }
        dbDockRootEnsure(W, H); /* ai.db71 dock恒挂root跟随中间不挂豆包容器 */
        if (g_dockBar) {
            CGRect_t db2 = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dockBar, S("bounds"));
            g_dbStackDockW = db2.size.w; /* ai.db35 dock宽取bounds缓存,不读缩放后frame漂移 */
            /* ai.db17 dock禁用:抽屉拖动/打开中不可点不变灰跳转,收起恢复 */
            /* ai.db43 dock全程可见只禁用:settle未完不提前开放,seg同步disabled trait */
            vBool(g_dockBar, "setUserInteractionEnabled:", ap <= 0.001 && !settling);
            /* ai.db64 dock跟随中间界面平移:同中间卡tx/ty只平移不缩放,
               底边不因缩放抬高,alpha恒1不变色不消失只禁用功能 */
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                g_dockBar, S("setTransform:"), (CGAffine_t){1.0, 0, 0, 1.0, dx, g_dbStackY});
            mD(g_dockBar, "setAlpha:", 1.0);
            vBool(g_dockBar, "setHidden:", 0); /* ai.db69 dock不能消失跟随中间:进右卡/点右卡也不消失 */
            vBool(g_dockBar, "setAccessibilityElementsHidden:", 0); /* ai.db69 dock恒可见无障碍不藏 */
            if (g_dockSeg) vBool(g_dockSeg, "setEnabled:", 1); /* ai.db44 dock不置灰:seg恒enabled保原色,禁用只靠dockBar交互关 */
        }
        if (g_dbDrawer) {
            /* ai.db21 左卡不完全显示被主界面压住:与主界面同尺寸同圆角整卡,
               垫在pageStrip里musePage下层重叠,主卡右移才露出左部,不再上层裁剪矩形 */
            if (effSide > 0) dbDrawerCardStyle(g_dbDrawer); /* ai.db52 左卡圆角固定40 ai.db37 左卡scale全开1圆角40 ai.db33 左卡同尺寸同圆角等比 */
            dbInsertBelowIfNeeded(g_pageStrip, g_dbDrawer, g_musePage); /* ai.db49 已在主卡下不重排 */
            { CGRect_t lb2 = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dbDrawer, S("bounds"));
              if (lb2.size.w != W || lb2.size.h != H)
                  vR(g_dbDrawer, "setFrame:", RECT(W * 2, 0, W, H)); } /* build172 左卡四角内缩完整 */ /* ai.db49 同尺寸不重设frame */
            vBool(g_dbDrawer, "setClipsToBounds:", 1); /* ai.db60 左卡裁剪按钮不半露穿帮 */
            dbStackFixedCorner(g_dbDrawer); /* build172 左卡四角同半径恒裁 */
            /* build197 滚动控件自身不套40圆角掩膜,空间归控件本身 */ if (g_dbDrawerScroll) { id_t sl197=m0(g_dbDrawerScroll,"layer"); if(sl197){mD(sl197,"setCornerRadius:",0.0); vBool(sl197,"setMasksToBounds:",0);} }
            vBool(g_dbDrawer, "setOpaque:", 1);
            if (g_dbDrawerScroll) { vBool(g_dbDrawerScroll, "setClipsToBounds:", 1);
                /* ai.db66 左卡底部AI创作被切只露半行修可滚完整:dock已随中间卡移走,
                   左列表视口延到屏底安全区上方不再收到dock上方126切半行 */
                { UIEdgeInsets_t safe2 = dbSafeInsets();
                  (void)safe2;
                  dbSideScroll343(g_dbDrawerScroll, dw, H,
                      g_dbLeftRowsH > 0 ? g_dbLeftRowsH : 1212); /* build343 左全界面滑视口底=dock底 */
                  if (progress > 0.5 && !g_dbStackAnimating) {
                      vBool(g_dbDrawerScroll, "setScrollEnabled:", 1); /* ai.db66 左卡全开滚动恢复不被冻结残留 */
                      vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1); }
                  /* build178 左卡滚动不延迟吞tap */
                  if (respondsTo(g_dbDrawerScroll, "setDelaysContentTouches:"))
                      vBool(g_dbDrawerScroll, "setDelaysContentTouches:", 0);
                  if (respondsTo(g_dbDrawerScroll, "setCanCancelContentTouches:"))
                      vBool(g_dbDrawerScroll, "setCanCancelContentTouches:", 1); } }
            /* ai.db61 已建左按钮同步左对齐不截断(同尺寸跳过重建也不漏) */
            for (int i = 0; i < DB_BAR_N; i++) if (g_dbDrawerBtns[i]) {
                v1Long(g_dbDrawerBtns[i], "setContentHorizontalAlignment:", 1);
                UIEdgeInsets_t ii2 = {0, 16, 0, 0}, ti2 = {0, 24, 0, 0};
                vEdge(g_dbDrawerBtns[i], "setImageEdgeInsets:", ii2);
                vEdge(g_dbDrawerBtns[i], "setTitleEdgeInsets:", ti2);
                id_t ll = m0(g_dbDrawerBtns[i], "titleLabel");
                if (ll) { v1Long(ll, "setLineBreakMode:", 5);
                    vBool(ll, "setAdjustsFontSizeToFitWidth:", 1); } }
            vBool(g_dbDrawer, "setHidden:", effSide <= 0);
            /* ai.db43 settle交互门:吸附未完成左卡不提前可点 */
            vBool(g_dbDrawer, "setUserInteractionEnabled:", progress > 0.5 && !g_dbStackAnimating); /* build178 吸附落点进度口径放宽,防左卡整卡不可点 */
            vBool(g_dbDrawer, "setAccessibilityElementsHidden:",
                  !(progress > 0.9 && !g_dbStackAnimating));
        }
        /* ai.db21 阴影柔和无黑色矩形底色:删接缝渐变条不用DeepSeek丑阴影,
           只留主卡下独立柔影层,圆角shadowPath+大模糊低透明,影落左卡衔接侧渐隐 */
        /* build382 衔接处阴影加回来:影层重建(原build344整段停用且视图已删),
           渐变衔接影+左角影+上下边影恢复,参数沿用停用前朦胧色阶 */
        if (!g_dbDrawerShadow && effSide != 0) {
            g_dbDrawerShadow = initFrame(C("UIView"), RECT(W * 2, 0, W, H));
            if (g_dbDrawerShadow) {
                v0(g_dbDrawerShadow, "retain");
                vBool(g_dbDrawerShadow, "setUserInteractionEnabled:", 0);
                v1(g_dbDrawerShadow, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
                vBool(g_dbDrawerShadow, "setOpaque:", 0);
                g_dbStackShadowSide = 0;
            }
        }
        if (g_dbDrawerShadow) { /* build382 衔接影恢复 */
            v1(g_dbDrawerShadow, "setBackgroundColor:",
               m0(K("UIColor"), "clearColor")); /* ai.db21 无底色填充只有柔影 */
            vBool(g_dbDrawerShadow, "setOpaque:", 0);
            if (effSide < 0) {
                /* ai.db22 右卡柔影:影层垫右卡下、压中间卡上,左缘柔影无黑色矩形 */
                dbGenDrawerChatEnsure(W, H); /* ai.db73 右通用先收回chat模块影再同挂chat内 */
                dbInsertBelowIfNeeded(g_pageStrip, g_dbDrawerShadow, g_dbGenDrawer); /* ai.db73 右影同属chat模块不挂root */
                if (g_dbStackShadowSide != -1) { g_dbStackShadowSide = -1;
                    vR(g_dbDrawerShadow, "setFrame:", RECT(W * 3, 0, W, H)); } /* ai.db73 右影chat槽右侧帧 ai.db22 右卡W×H不裁剪宽 ai.db35 右卡frame固定位移进transform */
            } else if (effSide > 0) {
                dbInsertBelowIfNeeded(g_pageStrip, g_dbDrawerShadow, g_musePage);
                if (g_dbStackShadowSide != 1) { g_dbStackShadowSide = 1;
                    vR(g_dbDrawerShadow, "setFrame:", RECT(W * 2, 0, W, H)); }
            }
            id_t sl = m0(g_dbDrawerShadow, "layer");
            if (sl) {
                vBool(sl, "setMasksToBounds:", 0);
                /* ai.db33 阴影只要衔接处一点点跟随不要大阴影 ai.db43 阴影沿卡片边缘圆角轮廓
                   ai.db54 阴影参考图渐变衔接影:不用均匀色CALayer影,
                   改CAGradientLayer贴前卡左缘由深到浅渐变(衔接处最深.30,
                   向后卡方向.16/.05/0逐级变浅消失),参考iOS堆叠后台 */
                vFloat(sl, "setShadowOpacity:", 0.0f); /* ai.db54 均匀影关掉只留渐变 */
                if (!g_dbDrawerShadowGrad) {
                    id_t gcls2 = K("CAGradientLayer");
                    g_dbDrawerShadowGrad = gcls2 ? m0(gcls2, "layer") : NULL;
                    if (g_dbDrawerShadowGrad) {
                        v0(g_dbDrawerShadowGrad, "retain");
                        vPoint(g_dbDrawerShadowGrad, "setStartPoint:", (CGPoint_t){1.0, 0.5});
                        vPoint(g_dbDrawerShadowGrad, "setEndPoint:", (CGPoint_t){0.0, 0.5});
                        id_t gc[4];
                        gc[0] = m0(rgbd(0, 0, 0, 0.11), "CGColor"); /* ai.db86 衔接影朦胧渐变感:最深只.11不勾轮廓 */
                        gc[1] = m0(rgbd(0, 0, 0, 0.05), "CGColor"); /* ai.db86 朦胧渐变中段再减淡 */
                        gc[2] = m0(rgbd(0, 0, 0, 0.012), "CGColor"); /* ai.db86 朦胧渐变尾段近乎消失无硬边 */
                        gc[3] = m0(rgbd(0, 0, 0, 0.0), "CGColor"); /* ai.db54 远离衔接渐隐为零 */
                        v1(g_dbDrawerShadowGrad, "setColors:", arrOf(gc, 4));
                        id_t gl2[4];
                        gl2[0] = mD(K("NSNumber"), "numberWithDouble:", 0.0);
                        gl2[1] = mD(K("NSNumber"), "numberWithDouble:", 0.4); /* ai.db86 色阶拉开朦胧渐变 */
                        gl2[2] = mD(K("NSNumber"), "numberWithDouble:", 0.8); /* ai.db86 尾段拉长渐隐无界 */
                        gl2[3] = mD(K("NSNumber"), "numberWithDouble:", 1.0);
                        v1(g_dbDrawerShadowGrad, "setLocations:", arrOf(gl2, 4));
                        v1(sl, "addSublayer:", g_dbDrawerShadowGrad);
                    }
                }
                if (g_dbDrawerShadowGrad) {
                    /* ai.db61 压暗渐变过宽收窄:渐变带24宽贴前卡左缘外,
                       mask按固定40圆角轮廓裁上下角,渐变沿卡边缘收住不探方角 */
                    /* ai.db65 已建渐变同步新色阶防旧包色阶残留 */
                    { id_t nc[4]; nc[0]=m0(rgbd(0,0,0,0.11),"CGColor"); nc[1]=m0(rgbd(0,0,0,0.05),"CGColor"); /* ai.db86 已建渐变同步朦胧色阶防旧深色残留 */
                      nc[2]=m0(rgbd(0,0,0,0.012),"CGColor"); nc[3]=m0(rgbd(0,0,0,0.0),"CGColor");
                      v1(g_dbDrawerShadowGrad, "setColors:", arrOf(nc, 4));
                      id_t nl[4]; nl[0]=mD(K("NSNumber"),"numberWithDouble:",0.0);
                      nl[1]=mD(K("NSNumber"),"numberWithDouble:",0.4);
                      nl[2]=mD(K("NSNumber"),"numberWithDouble:",0.8);
                      nl[3]=mD(K("NSNumber"),"numberWithDouble:",1.0);
                      v1(g_dbDrawerShadowGrad, "setLocations:", arrOf(nl, 4)); }
                    vR(g_dbDrawerShadowGrad, "setFrame:", RECT(-24, 0, 24, H)); /* ai.db86 影带24宽更淡更朦胧:宽而淡渐变感不显轮廓 */
                    /* ai.db62 右边阴影闪不丝滑根治:mask按侧+高缓存复用,
                       结构段跨界不重建CAShapeLayer不闪一帧 */
                    if (!g_dbShadowMask || g_dbShadowMaskSide != effSide + 400 || /* ai.db86 mask换代强制重建防旧硬弧mask残留 ai.db88 mask换代防旧渐隐残留 */
                        g_dbShadowMaskH != H) {
                    /* ai.db86 衔接影朦胧渐变感:mask不再用CAShape硬弧裁圆角
                       (硬弧把上下圆角轮廓勾得太明显、底部留直角楔),
                       改纵向渐变mask上下64渐隐,影到卡角自然消失无轮廓无直角 */
                    id_t mk = m0(K("CAGradientLayer"), "layer");
                    if (mk) {
                        vR(mk, "setFrame:", RECT(0, 0, 24, H)); /* ai.db86 影mask同24宽上下渐隐 */
                        vPoint(mk, "setStartPoint:", (CGPoint_t){0.5, 0.0});
                        vPoint(mk, "setEndPoint:", (CGPoint_t){0.5, 1.0});
                        id_t mc2[4];
                        mc2[0] = m0(rgbd(0, 0, 0, 0.0), "CGColor");
                        mc2[1] = m0(rgbd(0, 0, 0, 1.0), "CGColor");
                        mc2[2] = m0(rgbd(0, 0, 0, 1.0), "CGColor");
                        mc2[3] = m0(rgbd(0, 0, 0, 0.0), "CGColor");
                        v1(mk, "setColors:", arrOf(mc2, 4));
                        { double fade = H > 160 ? 40.0 / H : 0.2; /* ai.db88 底部圆角影修:影渐隐贴40圆角弧底不提前消失留白楔 */
                          id_t ml[4];
                          ml[0] = mD(K("NSNumber"), "numberWithDouble:", 0.0);
                          ml[1] = mD(K("NSNumber"), "numberWithDouble:", fade);
                          ml[2] = mD(K("NSNumber"), "numberWithDouble:", 1.0 - fade);
                          ml[3] = mD(K("NSNumber"), "numberWithDouble:", 1.0);
                          v1(mk, "setLocations:", arrOf(ml, 4)); }
                        if (g_dbShadowMask) v0(g_dbShadowMask, "release");
                        g_dbShadowMask = mk; v0(mk, "retain");
                        g_dbShadowMaskSide = effSide + 400; g_dbShadowMaskH = H; /* ai.db88 mask换代防旧64渐隐残留 */
                        v1(g_dbDrawerShadowGrad, "setMask:", mk);
                    } }
                }
            }
            /* ai.db89 四角阴影过渡补空白:中间左上左下+第三页左上左下同口径(影层右滑跟中间/左滑跟第三页,四角全补),圈处底色去掉后卡角外露空白不再实底,
               四角各一径向渐变影(同衔接影色阶.11/.05/.012/0朦胧渐变),
               圆心=固定40圆角弧心,弧边最深向外渐隐到零,跟前卡同transform
               同移同缩回弹;影层在前卡下,卡内部分被卡盖住只露角外过渡 */
            { double ccx[4] = {40.0, W - 40.0, 40.0, W - 40.0};
              double ccy[4] = {40.0, 40.0, H - 40.0, H - 40.0};
              for (int ci = 0; ci < 4; ci++) {
                  /* ai.db91 阴影改回上版最底层遮罩删掉:角影保持db90只补左侧两角
                     (中间左上左下/第三页左上左下同影层),右角影藏掉;
                     本轮只删最底层遮罩/矩形底色,阴影参数不动上版 */
                  if (ci == 1 || ci == 3) {
                      if (g_dbCornerGrads[ci])
                          vFloat(g_dbCornerGrads[ci], "setOpacity:", 0.0f);
                      continue;
                  }
                  if (!g_dbCornerGrads[ci]) {
                      id_t cg = m0(K("CAGradientLayer"), "layer");
                      if (!cg) continue;
                      v0(cg, "retain"); g_dbCornerGrads[ci] = cg;
                      v1(cg, "setType:", ns("radial")); /* ai.db89 四角径向影 */
                      vPoint(cg, "setStartPoint:", (CGPoint_t){0.5, 0.5});
                      vPoint(cg, "setEndPoint:", (CGPoint_t){1.0, 1.0});
                      if (sl) v1(sl, "addSublayer:", cg);
                  }
                  id_t cg = g_dbCornerGrads[ci];
                  if (sl && m0(cg, "superlayer") != sl) v1(sl, "addSublayer:", cg);
                  vR(cg, "setFrame:", RECT(ccx[ci] - 64, ccy[ci] - 64, 128, 128)); /* ai.db95 上下阴影与衔接影一样:角影半径64=弧40+影带24同衔接影宽 */
                  { id_t cc[5];
                    cc[0] = m0(rgbd(0, 0, 0, 0.11), "CGColor"); /* ai.db95 上下阴影与衔接影一样同色阶.11/.05/.012/0 */
                    cc[1] = m0(rgbd(0, 0, 0, 0.11), "CGColor"); /* ai.db89 弧边同衔接影最深 */
                    cc[2] = m0(rgbd(0, 0, 0, 0.05), "CGColor");
                    cc[3] = m0(rgbd(0, 0, 0, 0.012), "CGColor");
                    cc[4] = m0(rgbd(0, 0, 0, 0.0), "CGColor");
                    v1(cg, "setColors:", arrOf(cc, 5));
                    id_t cl[5];
                    cl[0] = mD(K("NSNumber"), "numberWithDouble:", 0.0);
                    cl[1] = mD(K("NSNumber"), "numberWithDouble:", 0.625); /* ai.db95 40/64弧边,弧外24带同衔接影色阶位置 */
                    cl[2] = mD(K("NSNumber"), "numberWithDouble:", 0.775); /* ai.db95 弧外0.4处.05同衔接影 */
                    cl[3] = mD(K("NSNumber"), "numberWithDouble:", 0.925); /* ai.db95 弧外0.8处.012同衔接影 */
                    cl[4] = mD(K("NSNumber"), "numberWithDouble:", 1.0);
                    v1(cg, "setLocations:", arrOf(cl, 5)); }
                  vFloat(cg, "setOpacity:", 1.0f);
              } }
            /* ai.db95 上边下边阴影衔接统一:上边/下边影带与衔接影
               同24宽同色阶.11/.05/.012/0同位置0/.4/.8/1,贴前卡
               上下边向外渐隐,回弹露边时与左右衔接影一套朦胧渐变 */
            for (int ei = 0; ei < 2; ei++) {
                if (!g_dbEdgeGrads[ei]) {
                    id_t eg = m0(K("CAGradientLayer"), "layer");
                    if (!eg) continue;
                    v0(eg, "retain"); g_dbEdgeGrads[ei] = eg;
                    if (sl) v1(sl, "addSublayer:", eg);
                }
                id_t eg = g_dbEdgeGrads[ei];
                if (sl && m0(eg, "superlayer") != sl) v1(sl, "addSublayer:", eg);
                vR(eg, "setFrame:", ei == 0 ? RECT(40, -24, W - 80, 24)
                                            : RECT(40, H, W - 80, 24));
                vPoint(eg, "setStartPoint:", (CGPoint_t){0.5, ei == 0 ? 1.0 : 0.0});
                vPoint(eg, "setEndPoint:", (CGPoint_t){0.5, ei == 0 ? 0.0 : 1.0});
                { id_t ec[4];
                  ec[0] = m0(rgbd(0, 0, 0, 0.11), "CGColor");
                  ec[1] = m0(rgbd(0, 0, 0, 0.05), "CGColor");
                  ec[2] = m0(rgbd(0, 0, 0, 0.012), "CGColor");
                  ec[3] = m0(rgbd(0, 0, 0, 0.0), "CGColor");
                  v1(eg, "setColors:", arrOf(ec, 4));
                  id_t el[4];
                  el[0] = mD(K("NSNumber"), "numberWithDouble:", 0.0);
                  el[1] = mD(K("NSNumber"), "numberWithDouble:", 0.4);
                  el[2] = mD(K("NSNumber"), "numberWithDouble:", 0.8);
                  el[3] = mD(K("NSNumber"), "numberWithDouble:", 1.0);
                  v1(eg, "setLocations:", arrOf(el, 4)); }
                vFloat(eg, "setOpacity:", 1.0f);
            }
            mD(g_dbDrawerShadow, "setAlpha:", easeAp); /* ai.db62 显影前先落当前alpha不闪 */
            if (g_dbDrawerShadowGrad) vFloat(g_dbDrawerShadowGrad, "setOpacity:", 1.0f) /* ai.db80 opacity float通道 */;
            vBool(g_dbDrawerShadow, "setHidden:", effSide == 0);
        }
        if (g_dbGenDrawer) { /* ai.db17 右完整界面:整屏宽 ai.db22 右卡同尺寸整卡滑入完全盖住中间 */
            if (effSide < 0) {
                dbGenDrawerFullStyle(g_dbGenDrawer); /* ai.db59 右卡全屏铺满盖住中间不露 */
                if (g_dbGenDrawerInner) {
                    { CGRect_t ib = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dbGenDrawerInner, S("bounds"));
                      if (ib.size.w != W || ib.size.h != H) {
                          v1(g_dbGenDrawerInner, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
                          vR(g_dbGenDrawerInner, "setFrame:", RECT(0, 0, W, H)); } }
                    dbInnerClearStyle(g_dbGenDrawerInner); /* ai.p2 内层只清底不再叠第二层玻璃 */
                }
            }
            dbGenDrawerChatEnsure(W, H); /* ai.db73 右通用只属chat不挂软件最上层 */
            { CGRect_t rb2 = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dbGenDrawer, S("bounds"));
              if (rb2.size.w != W || rb2.size.h != H)
                  vR(g_dbGenDrawer, "setFrame:", RECT(W * 3, 0, W, H)); } /* build172 右卡四角内缩完整 */ /* ai.db73 右卡chat槽右侧W×H位移进transform ai.db22 右卡W×H不裁剪宽 ai.db35 右卡frame固定位移进transform */
            if (g_dbGenDrawerScroll) {
                /* ai.db78 通用整页滚动同dock发现页:页头分组卡随滚,dock悬浮让位
                   ai.db88 通用上下底色补圆角:滚动区底同主题软色+四角固定40裁剪,
                   上下回弹/顶底露底不再白方角,底色随卡圆角收住 */
                v1(g_dbGenDrawerScroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* ai.p2 滚动区不垫实底,圆角只裁内容 */
                dbStackFixedCorner(g_dbGenDrawerScroll);
                if (g_dbGenDrawerInner) dbStackFixedCorner(g_dbGenDrawerInner);
                { CGSize_t cs343 = respondsTo(g_dbGenDrawerScroll, "contentSize")
                      ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(g_dbGenDrawerScroll, S("contentSize"))
                      : (CGSize_t){0, 0};
                  dbSideScroll343(g_dbGenDrawerScroll, W, H, cs343.h); } /* build343 右全界面滑视口底=dock底 */ }
            vBool(g_dbGenDrawer, "setHidden:", effSide >= 0);
            /* ai.db43 settle交互门:吸附未完成右卡不提前可点 */
            vBool(g_dbGenDrawer, "setUserInteractionEnabled:", progress < -0.9 && !g_dbStackAnimating);
            vBool(g_dbGenDrawer, "setAccessibilityElementsHidden:",
                  !(progress < -0.9 && !g_dbStackAnimating));
        }
        /* ai.db21 接缝渐变矩形已删:不再bringSubviewToFront深色条压界面 */
        if (g_dbDrawerSeam) vBool(g_dbDrawerSeam, "setHidden:", 1);
        /* ai.db33 一层层打地基:主题底色最底层不压控件,卡片居中,每页控件浮最上层
           ai.db95 主对话/通用最底层遮罩去掉:无全屏底遮罩可沉底 */
        /* ai.db47 三界面不抽搐:层级守卫提层,左卡按钮始终跟随左边卡片固定
           (按钮在左卡滚动区内位置恒定,不提滚动区盖压暗/不重排按钮) */
        dbBringFrontIfNeeded(g_rootView, g_pageStrip); /* ai.db73 chat模块整体在root内,dock其上跟随中间 */
        dbBringFrontIfNeeded(g_dbGenDrawer, g_dbGenDrawerInner);
        dbBringFrontIfNeeded(g_dbGenDrawerInner, g_dbGenDrawerScroll);
        if (effSide < 0) dbBringFrontIfNeeded(g_pageStrip, g_dbGenDrawer); /* ai.db73 右通用在chat内盖中间不挂root最上 */
        /* ai.db78 通用子菜单在通用内:子菜单mask恒压通用列表上,回中间关宿主恢复root弹窗
           build335 回主闪退根因:g_dbGenHostMask是裸指针,通用内弹窗(下载删除确认/
           行菜单)mask会覆盖它,弹窗退场scheduleRemove摘除+下一弹窗modalExitingSet
           release后该mask已dealloc,此处再发superview消息即UAF。修:只做指针比对
           查它是否仍在通用卡子视图里(在=父视图retain着可安全发消息),不在则清
           陈旧指针,绝不dereference已退场mask。 */
        if (g_dbGenHostOn && g_dbGenHostMask && g_dbGenDrawer) {
            id_t gsubs = m0(g_dbGenDrawer, "subviews");
            unsigned long gn = gsubs ? countOf(gsubs) : 0;
            int hostAlive = 0;
            for (unsigned long gi = 0; gi < gn; gi++)
                if (atIndex(gsubs, gi) == g_dbGenHostMask) { hostAlive = 1; break; }
            if (hostAlive)
                dbBringFrontIfNeeded(g_dbGenDrawer, g_dbGenHostMask);
            else {
                g_dbGenHostMask = NULL;
                crumbLog("build335 通用宿主mask已退场清陈旧指针防回主UAF");
            }
        }
        if (progress >= -0.001 && g_dbGenHostOn) {
            g_dbGenHostOn = 0; g_dbGenHostAnchor = NULL; g_dbGenHostMask = NULL;
            crumbLog("ai.db78 回中间通用宿主关,弹窗恢复root");
        }
        /* ai.db44 中间界面被压暗修回:堆叠时后卡压暗,右卡进场中间压暗/左卡在主卡后压暗
           ai.db46 被压暗底色不能抽搐闪烁平滑跟随:压暗层恒挂卡内不切hidden
           (hidden切换+bringToFront+frame重置正是跨bucket闪一帧的根因),
           只靠alpha连续归零;压暗底色始终绑定中间卡片位置跟随:
           中间压暗恒为中间卡子层、自身transform恒等,随中间卡
           transform同移同缩同回弹,位置永远与中间卡重合不脱节不滞后 */
        /* ai.db93 中间最底层黑遮罩去掉:不再建黑遮罩视图盖中间卡,
           抽屉开中间功能禁用改逐控件关交互(原db56/57/58逻辑保留),
           输入框点不到键盘不弹出,回中间恢复;左卡压暗保留不动 */
        /* ai.db56 抽屉开输入框快捷栏输入栏按钮全部禁用:布局提层可能把输入栏/
           快捷栏提到压暗层上,故逐个关交互(回中间恢复),点输入框不弹键盘 */
        { id_t mainOff[7] = {g_dbInputBar, g_dbInput, g_dbQuickBar, g_dbTray,
                             g_dbChatScroll, g_dbVoiceBar, g_daTableScroll};
          for (int i = 0; i < 7; i++) if (mainOff[i])
              vBool(mainOff[i], "setUserInteractionEnabled:", effSide == 0); }
        /* ai.db58 切完卡中间卡功能全禁用:顶栏头像状态左右钮云钮语音钮横幅
           全关交互(布局提层到压暗上也不漏),回中间只恢复可交互件 */
        { id_t mainOff2[12] = {g_dbBanner, g_dbTopCap, g_dbTopSubTap,
                g_dbAvatarBackdrop, g_dbTitleAvatar, g_dbTopLeft, g_dbTopRight,
                g_dbWebCloseBtn, g_dbAvatarTap, g_dbVoiceBtn, g_dbCloudTopBtn,
                g_dbStatus};
          for (int i = 0; i < 12; i++) if (mainOff2[i])
              vBool(mainOff2[i], "setUserInteractionEnabled:", 0);
          if (effSide == 0) { id_t mainOn[8] = {g_dbBanner, g_dbTopSubTap,
                g_dbTopLeft, g_dbTopRight, g_dbWebCloseBtn, g_dbAvatarTap,
                g_dbVoiceBtn, g_dbCloudTopBtn};
            for (int i = 0; i < 8; i++) if (mainOn[i])
                vBool(mainOn[i], "setUserInteractionEnabled:", 1); } }
        /* ai.db57 抽屉开冻结主滚动:对话记录上下滑不动(scrollEnabled关,
           LockRestore恢复滚动后此处结构段再关),回中间恢复滚动 */
        if (g_dbChatScroll) vBool(g_dbChatScroll, "setScrollEnabled:", effSide == 0);
        if (g_daTableScroll) vBool(g_daTableScroll, "setScrollEnabled:", effSide == 0); /* 3.0 新消息表同冻结 */
        if (effSide != 0) dismissKeyboard(); /* ai.db55 抽屉打开收键盘不自动弹 */
        if (!g_dbLeftDim && g_dbDrawer) { g_dbLeftDim = initFrame(C("UIView"), RECT(0, 0, W, H));
            if (g_dbLeftDim) { v0(g_dbLeftDim, "retain"); vBool(g_dbLeftDim, "setUserInteractionEnabled:", 0);
                vBool(g_dbLeftDim, "setOpaque:", 0);
                mD(g_dbLeftDim, "setAlpha:", 0.0); g_dbLeftDimAQ = 0.0;
                v1(g_dbLeftDim, "setBackgroundColor:", m0(K("UIColor"), "blackColor")); v1(g_dbDrawer, "addSubview:", g_dbLeftDim); } }
        if (g_dbLeftDim && g_dbDrawer && m0(g_dbLeftDim, "superview") != g_dbDrawer)
            v1(g_dbDrawer, "addSubview:", g_dbLeftDim);
        if (g_dbLeftDim) { CGRect_t lb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dbLeftDim, S("bounds"));
            if (lb.size.w != W || lb.size.h != H) vR(g_dbLeftDim, "setFrame:", RECT(0, 0, W, H));
            dbBringFrontIfNeeded(g_dbDrawer, g_dbLeftDim); /* ai.db47 左压暗恒盖按钮上方不在顶才提 */
            dbStackFixedCorner(g_dbLeftDim); /* ai.db52 左压暗层圆角固定40与左卡一致不探出竖条 */ }
        /* ai.db69 dock不能消失跟随中间界面:进右卡/点右卡也不消失,
           dock恒在右卡与衔接影之上最上层,alpha恒1不淡出不被盖;
           平移同中间卡tx/ty(左开随中间右移/右开随中间左移镜像一致 ai.db73),
           只禁用功能不变色不抬高,回中间恢复可点 */
        dbStackInterfaceRestore();
        dbBringFrontIfNeeded(g_rootView, g_dockBar); /* ai.db69 dock恒最上不被右卡盖住消失 */
        if (g_dockBar) { vBool(g_dockBar, "setHidden:", 0);
            mD(g_dockBar, "setAlpha:", 1.0); }
    }
    /* ai.db35 每帧段:只动transform/opacity,隐藏侧整段跳过
       ai.db49 左右卡快速滑动不抽搐:拖动期整段禁隐式动画,transform/圆角/影/压暗同帧落位不滞后追赶 */
    id_t stackTxn = NULL;
    if (!g_dbStackAnimating) { stackTxn = K("CATransaction");
        if (stackTxn) { v0(stackTxn, "begin"); vBool(stackTxn, "setDisableActions:", 1); } }
    /* ai.db33 回弹只中间卡动左卡不动:g_dbStackY只加主卡/dock/衔接小影 */
    CGAffine_t tr = dbStackLayout(scale, dx, g_dbStackY, W); /* ai.db34 单transform layout主卡 */
    if (g_musePage)
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_musePage, S("setTransform:"), tr);
    /* ai.db52 三卡圆角固定不变每帧不写:左/中/右恒定40,不随进度/缩放/屏幕圆角改变,
       压暗层与影轮廓同固定40,切换段已校准,每帧只动transform/opacity防抽搐 */
    /* ai.db58 dock动画跟随中间页不消失不抬高不变色
       ai.db64 dock跟随中间界面平移:每帧同中间卡tr.tx/tr.ty平移,
       scale恒1不缩放不抬高,alpha恒1不变色不消失,吸附同animator曲线 */
    if (g_dockBar) { /* ai.db70 中间dock闪修:切其他AI滑动同位不重写,玻璃不重采样闪 */
        if (fabs(tr.tx - g_dbDockTxQ) > 0.01 || fabs(tr.ty - g_dbDockTyQ) > 0.01) {
            g_dbDockTxQ = tr.tx; g_dbDockTyQ = tr.ty;
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                g_dockBar, S("setTransform:"), (CGAffine_t){1.0, 0, 0, 1.0, tr.tx, tr.ty});
        }
        if (mDouble(g_dockBar, "alpha") != 1.0) mD(g_dockBar, "setAlpha:", 1.0);
        { id_t bk = m1(g_dockBar, "viewWithTag:", (id_t)(long)987072);
          /* ai.db74 吸附回中间途中实底不提前藏:animator以target=0调apply,
             只看progress会开滑即露玻璃半压透出;落位静止才藏恢复玻璃 */
          int wantHide = (fabs(progress) < 0.001 && !g_dbStackAnimating) ? 1 : 0; /* ai.db72 堆叠期实底完整静止玻璃原样 */
          if (bk && (mBool0(bk, "isHidden") ? 1 : 0) != wantHide)
              vBool(bk, "setHidden:", wantHide); }
        /* ai.db75 dock两边统一固定跟随中间界面+dock不压第三卡:
           两边tx恒=中间卡tr.tx(右滑+dw/左滑-dw镜像),dock相对中间位置恒定;
           不一致根因是左滑第三卡走整屏W盖中间,dock在root最上却浮在第三卡上
           只露一截。现按第三卡左缘裁剪dock:被第三卡盖住部分不显示,
           视觉上dock随中间一起被第三卡盖住,同右滑dock只在中间卡面上;
           拖动禁隐式动画1:1跟手,吸附mask frame同animator曲线插值,
           回中间/右滑侧摘mask恢复长按透镜不裁。层级不动不闪。 */
        { id_t dl = m0(g_dockBar, "layer");
          if (dl && effSide < 0) {
              CGRect_t db3 = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(g_dockBar, S("bounds"));
              double genLeft = W + at.rightX; /* ai.db75 第三卡左缘视觉位 */
              double visW = genLeft - (CE_DOCK_MARGIN + tr.tx);
              if (visW < 0) visW = 0; if (visW > db3.size.w) visW = db3.size.w;
              if (!g_dbDockClipMask) {
                  g_dbDockClipMask = m0(m0(K("CALayer"), "alloc"), "init");
                  if (g_dbDockClipMask) { v0(g_dbDockClipMask, "retain");
                      id_t blk = m0(K("UIColor"), "blackColor");
                      if (blk) v1(g_dbDockClipMask, "setBackgroundColor:", m0(blk, "CGColor"));
                      g_dbDockClipQ = -9999; }
              }
              if (g_dbDockClipMask) {
                  if (respondsTo(dl, "mask") && m0(dl, "mask") != g_dbDockClipMask)
                      v1(dl, "setMask:", g_dbDockClipMask); /* ai.db75 dock裁剪mask只左滑侧挂 */
                  if (fabs(visW - g_dbDockClipQ) > 0.01 || g_dbStackAnimating) {
                      g_dbDockClipQ = visW;
                      vR(g_dbDockClipMask, "setFrame:",
                         RECT(visW - db3.size.w, -8, db3.size.w, db3.size.h + 16));
                  }
              }
          } else if (dl && g_dbDockClipMask && respondsTo(dl, "mask") &&
                     m0(dl, "mask") == g_dbDockClipMask) {
              v1(dl, "setMask:", NULL); g_dbDockClipQ = -9999; /* ai.db75 回中间摘dock裁剪恢复透镜 */
          } }
    }
    /* ai.db44 后卡压暗跟随右边界面进入进度曲线实时改变:中间作后卡压暗.22,回中归零
       ai.db45 左边界面压暗从暗到明跟随切换进度:左卡被主卡压住时最暗.22,
       随右滑切换进度smoothstep实时变浅,全开归零;左滑收回反向实时变暗 */
    { double dimCurve = ease * ease * (3.0 - 2.0 * ease); /* smoothstep与切换同进度实时 */
      /* ai.db46 压暗平滑跟随不抽搐:alpha量化0.0025变了才写(同影opacity口径),
         拖动期禁隐式动画1:1跟手不滞后回弹,吸附期留给animator同曲线插值;
         压暗底色绑定中间卡位置:中间压暗在中间卡内随卡transform走,此处不设自身位移 */
      /* ai.db93 中间/右界面最底层黑遮罩去掉:只剩左卡压暗跟随进度 */
      double leftDimA = 0.0; (void)dimCurve; /* build344 两侧最底层阴影去掉含左卡压暗 */
      double lq = (double)(long)(leftDimA / 0.0025 + 0.5) * 0.0025;
      if (lq != g_dbLeftDimAQ) {
          id_t dimTxn = NULL;
          if (!g_dbStackAnimating) { dimTxn = K("CATransaction");
              if (dimTxn) { v0(dimTxn, "begin"); vBool(dimTxn, "setDisableActions:", 1); } }
          if (g_dbLeftDim && lq != g_dbLeftDimAQ) { g_dbLeftDimAQ = lq;
              mD(g_dbLeftDim, "setAlpha:", lq); }
          if (dimTxn) v0(dimTxn, "commit");
      } }
    if (effSide > 0 && g_dbDrawer) {
        /* ai.db33 左卡不被主卡缩放裁切压扁:与主卡同尺寸同等比缩放,
           后卡视差慢移从-56归零,主卡右移dw露出左卡功能区,回弹左卡不动 */
        double lscale = at.leftScale; /* ai.db36 MX后卡深度缩放长到同主卡 */
        double ltx = at.leftX;
        CGAffine_t dt2 = dbStackLayout(lscale, ltx, 0, W); /* ai.db34 单transform layout左卡 */
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dbDrawer, S("setTransform:"), dt2); /* ai.db33 左卡不淡入实底显现靠主卡移开 */
        (void)at.leftRadius; /* ai.db52 左卡圆角固定40每帧不写 */
    }
    if (g_dbDrawerShadow && effSide != 0) { /* build382 衔接影每帧跟随恢复 */
        /* ai.db43 中间左滑进右卡也有衔接阴影跟随:影贴右卡边缘轮廓同transform */
        if (effSide < 0) {
            double sscale = at.rightScale; /* ai.db33 右卡等比放大到1完全盖住 */
            CGAffine_t idt = dbStackLayout(sscale, at.rightX, 0, W); /* ai.db36 右影跟右卡同属性 */ /* ai.db34 单transform layout右影 ai.db33 回弹只中间右影不动 */
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                g_dbDrawerShadow, S("setTransform:"), idt);
        } else {
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                g_dbDrawerShadow, S("setTransform:"), tr); /* ai.db42 苹果后台两卡衔接阴影贴边短柔跟主卡同移同缩回弹同动 ai.db43 沿主卡圆角轮廓 */
        }
        id_t sl = m0(g_dbDrawerShadow, "layer");
        if (sl) {
            /* ai.db43 影opacity量化0.0025细化,路径常量化切换段已建每帧不重建 */
            double oq = (double)(long)(at.shadowOpacity / 0.0025 + 0.5) * 0.0025;
            if (oq != g_dbStackShadowOQ || g_dbStackAnimating) { g_dbStackShadowOQ = oq;
              /* ai.db62 右影丝滑:影alpha写UIView走吸附动画同曲线插值,
                 不写CALayer opacity瞬间跳变闪;深浅色阶恒定由深到浅 */
              mD(g_dbDrawerShadow, "setAlpha:", oq);
              if (g_dbDrawerShadowGrad) vFloat(g_dbDrawerShadowGrad, "setOpacity:", 1.0f) /* ai.db80 opacity float通道 */; }
            (void)g_dbStackShadowQ; (void)g_dbStackShadowH;
        }
    }
    if (effSide < 0 && g_dbGenDrawer) {
        double rscale = at.rightScale; /* ai.db33 右卡等比scale.94到1完全盖住中间 */
        CGAffine_t rt = dbStackLayout(rscale, at.rightX, 0, W); /* ai.db36 Panoramic整屏画布右卡 */ /* ai.db34 单transform layout右卡 ai.db33 回弹只中间卡动右卡不动 */
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            g_dbGenDrawer, S("setTransform:"), rt);
        (void)at.rightRadius; /* ai.db52 右卡圆角固定40每帧不写 */
    }
    /* ai.p5 卡外阴影不再新建影板视图(闪退根因:运行中往pageStrip插新视图触发
       UIKit层级异常):直接复用已存在的柔影层,g_dbDrawerShadow本来就跟前卡
       同frame同transform,只把它的矩形渐变条关掉,改成同40圆角的shadowPath,
       四角直边落在同一圈柔影上,圆角处也有影,色阶与衔接影一致 .115 */
    if (0 && g_dbDrawerShadow && effSide != 0) { /* build344 卡外影板停用 */
        id_t sl = m0(g_dbDrawerShadow, "layer");
        if (sl) {
            /* ai.p9 卡改实底后原来的渐变衔接影被关掉,外侧就看不到影了:
               影色加深到.20、半径收到14、下移4,并把影层自身alpha按进度给满
               (旧代码把UIView alpha压到0.11级,叠上影色等于看不见) */
            v1(sl, "setShadowColor:", m0(rgbd(0, 0, 0, 0.20), "CGColor"));
            vFloat(sl, "setShadowOpacity:", 1.0f);
            mD(sl, "setShadowRadius:", 14.0);
            vSize(sl, "setShadowOffset:", (CGSize_t){0, 4});
            { double sp2 = g_dbDrawerProgress; if (sp2 < 0) sp2 = -sp2;
              if (sp2 > 1.0) sp2 = 1.0;
              if (sp2 < 0.08) sp2 *= 0.08 / 0.08; /* 起步即有影,不做突兀跳变 */
              mD(g_dbDrawerShadow, "setAlpha:", sp2); }
            { CGRect_t bb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(
                                g_dbDrawerShadow, S("bounds"));
              if (bb.size.w > 4 && bb.size.h > 4) {
                  void *sp = CGPathCreateWithRoundedRect(
                      RECT(0, 0, bb.size.w, bb.size.h),
                      DB_STACK_CARD_RADIUS, DB_STACK_CARD_RADIUS, NULL);
                  if (sp) { v1(sl, "setShadowPath:", (id_t)sp); CGPathRelease(sp); }
              } }
        }
        if (g_dbDrawerShadowGrad) vFloat(g_dbDrawerShadowGrad, "setOpacity:", 0.0f);
        for (int ci = 0; ci < 4; ci++)
            if (g_dbCornerGrads[ci]) vFloat(g_dbCornerGrads[ci], "setOpacity:", 0.0f);
        for (int ei = 0; ei < 2; ei++)
            if (g_dbEdgeGrads[ei]) vFloat(g_dbEdgeGrads[ei], "setOpacity:", 0.0f);
    }
    if (stackTxn) v0(stackTxn, "commit"); /* ai.db49 拖动同帧落位 */
}
/* ai.p59 非聊天页:把左卡彻底收起并隐藏,不依赖手势进度,防止它浮在别的页上 */
static void dbDrawerForceClosedForTab(void) {
    /* 切离聊天页:停animator+清键盘锁+恢复主卡/右卡/dock,不只藏左卡 */
    ++g_dbStackAnimGen;   /* 旧completion凭代际失效 */
    dbStackAnimatorStop(); /* build202 */
    g_dbStackAnimating = 0;
    g_dbStackSettleLock = 0;
    g_dbDrawerProgress = 0.0;
    g_dbDrawerTargetProgress = 0.0;
    g_dbDrawerOpen = 0;
    g_dbLeftBridgePause = 1; /* build204 切页强关同暂停桥回调入左刷新 */
    g_dbStackY = 0;
    ceLeftKbLockSet(0);
    if (g_dbDrawer || g_dbGenDrawer) {
        dbDrawerLockRestore();   /* 恢复三卡子控件/滚动/dock交互(内含apply) */
        g_dbStackBucket = 999;
        dbDrawerApply(0.0);      /* 主卡transform/dock跟随/右卡隐藏全恢复 */
    }
    dbStackInterfaceRestore();
    if (g_dockBar) { vBool(g_dockBar, "setHidden:", 0);
        mD(g_dockBar, "setAlpha:", 1.0);
        vBool(g_dockBar, "setUserInteractionEnabled:", 1); }
    if (g_dbDrawer) vBool(g_dbDrawer, "setHidden:", 1);
    if (g_dbGenDrawer) vBool(g_dbGenDrawer, "setHidden:", 1);
    if (g_dbDrawerShadow) vBool(g_dbDrawerShadow, "setHidden:", 1);
    if (g_dbDrawerBackdrop) vBool(g_dbDrawerBackdrop, "setHidden:", 1);
}
static void dbDrawerSet(int open, int animate) {
    g_dbDrawerOpen = open;
    /* ai.p17 进左页立刻上键盘锁并收掉已升的键盘;回聊天页解锁 */
    if (open == 1 || open == -1) { ceLeftKbLockSet(1); dismissKeyboard(); }
    else { ceLeftKbLockSet(0); daLeftRefreshCancel(); } /* build199 关抽屉取消左卡延后拆建 */
    /* ai.db20 open -1通用 0关 1专属全开,无中间档;其它值一律关 */
    if (open != -1 && open != 1) open = 0;
    /* build204 关抽屉(含右卡)即暂停桥刮取回调入左刷新,左全开才恢复;
       落位后2-4s延迟回调链(桥刮取->左刷新/refreshSoon延后)在此截断 */
    g_dbLeftBridgePause = (open == 1) ? 0 : 1;
    ++g_dbDrawerGen; /* build205 世代递增:关前排的延迟回调全失效 */
    if (open == 0) g_dbDrawerClosedAt = CACurrentMediaTime(); /* build205 */
    if (open == 0) daCoreCancelDeferred(); /* build205 取消VC侧refreshSoon/hostRefreshLeft/doReload延迟任务 */
    crumbLog("抽屉set build204 open=%d pause=%d progress=%.2f animate=%d",
             open, g_dbLeftBridgePause, g_dbDrawerProgress, animate);
    double target = (double)open;
    g_dbDrawerTargetProgress = target; /* ai.db19 吸附目标与手指目标一致 */
    /* ai.db43 animator代际先递增再停旧:stop同步触发的旧completion凭代际失效 */
    int gen = ++g_dbStackAnimGen;
    dbStackAnimatorStop(); /* build202 */
    if (!animate || UIAccessibilityIsReduceMotionEnabled()) {
        g_dbStackAnimating = 0; g_dbDrawerProgress = target; g_dbStackLastP = 999;
        if (g_dbStackSettleLock) { g_dbStackSettleLock = 0; dbDrawerLockRestore(); } /* ai.db49 落位只跑一次切换段不双跑卡屏 */
        else { g_dbStackBucket = 999; dbDrawerApply(target); }
        /* build204 a11y终态通知已关(无动画落位) */
        return;
    }
    /* ai.db35 吸附动画期间离散属性不提前跳变:藏卡/清底/恢复dock等完成回调 */
    g_dbStackAnimating = 1; g_dbStackAnimTarget = target;
    /* ai.db43 settle交互门:吸附期间冻结三卡子控件与dock,完成才恢复不提前可点 */
    if (!g_dbDrawerAxisLocked) { dbDrawerLockFreeze(); g_dbStackSettleLock = 1; }
    /* ai.db26 GitHub参数:普通settle 380ms cubic-bezier(.2,.7,.2,1),
       右拉限位回弹420ms cubic-bezier(.32,.72,0,1)+spring response.34 damping.83,
       阴影一模一样短柔不变 */
    int rebound = (open == 1 && g_dbDrawerProgress > 1.001); /* ai.db25 自动回弹衔接处 ai.db26 右拉限位回弹衔接 */
    double dur = 0.42; /* ai.db34 420ms cubic-bezier(.32,.72,0,1) GitHub同款展开吸附 */
    { double dist = fabs(target - g_dbDrawerProgress); /* ai.db35 吸附时长按距离缩放不走满程顿挫 */
      if (dist < 1.0) dur = 0.42 * (dist < 0.35 ? 0.35 : dist); }
    id_t animCls = K("UIViewPropertyAnimator");
    id_t timing = NULL;
    { /* ai.db36 DeckTransition spring吸附速度继承:initialVelocity按剩余距离归一钳制 */
        id_t spCls2 = K("UISpringTimingParameters");
        if (spCls2 && respondsTo(spCls2, "alloc")) {
            id_t sp2 = m0(spCls2, "alloc");
            double dist2 = target - g_dbDrawerProgress;
            double rel = fabs(dist2) > 0.01 ? g_dbStackSettleVel / dist2 : 0;
            if (rel > 3.0) rel = 3.0; if (rel < -3.0) rel = -3.0;
            if (sp2 && respondsTo(sp2, "initWithMass:stiffness:damping:initialVelocity:"))
                timing = ((id_t (*)(id_t, SEL_T, double, double, double, CGPoint_t))objc_msgSend)(
                    sp2, S("initWithMass:stiffness:damping:initialVelocity:"),
                    1.0, 300.0, 29.8, (CGPoint_t){rel, 0.0}); /* ai.db33 dampingRatio.86 */
        }
    }
    if (!timing) { /* ai.db34 cubic-bezier(.32,.72,0,1)主曲线420ms */
        id_t cuCls = K("UICubicTimingParameters");
        if (cuCls && respondsTo(cuCls, "alloc")) {
            id_t cu = m0(cuCls, "alloc");
            if (cu && respondsTo(cu, "initWithControlPoint1:controlPoint2:"))
                timing = ((id_t (*)(id_t, SEL_T, CGPoint_t, CGPoint_t))objc_msgSend)(
                    cu, S("initWithControlPoint1:controlPoint2:"),
                    (CGPoint_t){0.32, 0.72}, (CGPoint_t){0.0, 1.0});
        }
    }
    if (!timing) { /* ai.db33 自有spring damping.86兜底 */
        id_t spCls = K("UISpringTimingParameters");
        if (spCls && respondsTo(spCls, "alloc")) {
            id_t sp = m0(spCls, "alloc");
            if (sp && respondsTo(sp, "initWithMass:stiffness:damping:initialVelocity:"))
                timing = ((id_t (*)(id_t, SEL_T, double, double, double, CGPoint_t))objc_msgSend)(
                    sp, S("initWithMass:stiffness:damping:initialVelocity:"),
                    1.0, 300.0, 29.8, (CGPoint_t){0.0, 0.0}); /* ai.db33 dampingRatio.86 */
        }
    }
    int started = 0;
    if (animCls && timing && respondsTo(animCls, "alloc")) {
        id_t anim = m0(animCls, "alloc");
        if (anim && respondsTo(anim, "initWithDuration:timingParameters:")) {
            anim = ((id_t (*)(id_t, SEL_T, double, id_t))objc_msgSend)(
                anim, S("initWithDuration:timingParameters:"), dur, timing);
            if (timing) { v0(timing, "release"); timing = NULL; } /* build202 timing alloc配平 */
            if (anim && respondsTo(anim, "addAnimations:") &&
                respondsTo(anim, "startAnimation")) {
                v1(anim, "addAnimations:", (id_t)(void *)^{ dbDrawerApply(target); });
                if (respondsTo(anim, "addCompletion:")) {
                    void *compBlk = _Block_copy(^(long pos) {
                        (void)pos;
                        if (gen != g_dbStackAnimGen) return; /* ai.db43 旧animator迟到回调不改状态 */
                        if (g_dbStackAnimator == anim) g_dbStackAnimator = NULL;
                        /* build203 完成不autorelease,animator保活防延迟野指针 */
                        crumbLog("抽屉吸附完成 build204 target=%.2f pause=%d", target, g_dbLeftBridgePause);
                        g_dbStackAnimating = 0;
                        if (g_dbStackSettleLock) { g_dbStackSettleLock = 0;
                            dbDrawerLockRestore(); } /* ai.db35 完成才藏卡恢复 ai.db49 完成才藏卡恢复且只跑一次切换段 */
                        else { g_dbStackBucket = 999; dbDrawerApply(target); }
                        if (target == 0.0) daLeftRefreshCancel(); /* build203 关落位取消延后拆建 */
                        crumbLog("抽屉落位恢复完成 build204 target=%.2f pause=%d", target, g_dbLeftBridgePause);
                        /* build204 completion尾巴a11y通知已关 */
                    });
                    v1(anim, "addCompletion:", (id_t)compBlk);
                    _Block_release(compBlk); /* build202 animator已copy,我方引用配平 */
                }
                g_dbStackAnimator = anim; /* ai.db35 吸附可打断,全局持有alloc的+1 */
                /* build205 completion捕获全局保活:落位回调碰的视图先retain不release,
                   宁泄漏不让延迟回调踩已释放对象(DeepSeek UAF口径) */
                { id_t keep[6] = {g_dbDrawer, g_dbDrawerScroll, g_dbGenDrawer,
                                  g_dockBar, g_dbDrawerShadow, g_musePage};
                  for (int ki = 0; ki < 6; ki++) if (keep[ki]) v0(keep[ki], "retain"); }
                v0(anim, "startAnimation");
                started = 1;
            } else if (anim) v0(anim, "release"); /* build202 建不成配平 */
        } else if (anim) v0(anim, "release");
    }
    if (timing) { v0(timing, "release"); timing = NULL; } /* build202 未用timing配平 */
    if (!started) {
        id_t cls = K("UIView");
        if (cls && respondsTo(cls, "animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"))
            ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
                cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
                dur, 0.0, 0.86, rebound ? 0.34 : 0.15, 6UL, /* ai.db33 回退spring damping.86 ai.db43 BeginFromCurrentState|AllowUserInteraction可抓回 */
                (void *)^{ dbDrawerApply(target); },
                (void *)^(int fin) { (void)fin; /* build202 栈block交UIKit copy,不再_Block_copy泄漏 */
                    if (gen != g_dbStackAnimGen) return; /* ai.db43 fallback旧回调失效 */
                    g_dbStackAnimating = 0;
                    if (g_dbStackSettleLock) { g_dbStackSettleLock = 0;
                        dbDrawerLockRestore(); } /* ai.db49 fallback落位只跑一次切换段 */
                    else { g_dbStackBucket = 999; dbDrawerApply(target); }
                    /* build204 fallback尾巴a11y通知已关 */ });
        else { g_dbStackAnimating = 0;
            if (g_dbStackSettleLock) { g_dbStackSettleLock = 0; dbDrawerLockRestore(); }
            else { g_dbStackBucket = 999; dbDrawerApply(target); } }
    }
    crumbLog("双向抽屉 open=%d ai.db16 ai.db20 target=%.2f", open, target);
}
static void dbDrawerReset(void) { /* ai.db13 切dock/切AI复位 */
    dbStackInterfaceRestore(); /* ai.db53 切dock/切AI自愈:界面不消失只剩dock时立即恢复 */
    if (g_dbDrawerOpen || fabs(g_dbDrawerProgress) > 0.001) dbDrawerSet(0, 1);
}
/* ai.db28 滑动主界面不触发主功能:横滑锁定瞬间冻结三卡滚动并停用三卡子控件,
   手指按住上下滑也只跟横向进度,不滚消息不点按钮不长按;松手/取消才恢复原状态 */
static void dbDrawerLockFreeze(void) {
    if (g_dbDrawerAxisLocked) return;
    /* 上次冻结若没走恢复就被清标志,残留 retain 先释放,不叠加泄漏/覆盖数组 */
    for (int i = 0; i < g_dbLockN && i < 160; i++)
        g_dbLockViews[i] = NULL; /* build203 残留retain保活不release */
    for (int i = 0; i < 4; i++) g_dbLockScrolls[i] = NULL;
    g_dbDrawerAxisLocked = 1; g_dbLockN = 0;
    id_t scrolls[4] = {g_daTableScroll, g_dbChatScroll, g_dbDrawerScroll, g_dbGenDrawerScroll}; /* 3.0 新消息表同冻结 */
    for (int i = 0; i < 4; i++) {
        g_dbLockScrolls[i] = scrolls[i];
        if (scrolls[i]) v0(scrolls[i], "retain");
        g_dbLockOff[i] = scrolls[i] ? contentOffsetOf(scrolls[i]) : (CGPoint_t){0, 0};
        g_dbLockScrollOn[i] = (scrolls[i] && respondsTo(scrolls[i], "isScrollEnabled"))
            ? mBool0(scrolls[i], "isScrollEnabled") : 1;
        if (scrolls[i]) vBool(scrolls[i], "setScrollEnabled:", 0); /* ai.db28 横滑锁定冻结滚动 */
    }
    id_t cards[3] = {g_musePage, g_dbDrawer, g_dbGenDrawer};
    for (int c = 0; c < 3; c++) {
        if (!cards[c]) continue;
        id_t subs = respondsTo(cards[c], "subviews") ? m0(cards[c], "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 0; i < n && g_dbLockN < 160; i++) {
            id_t v = atIndex(subs, i);
            if (!v || v == g_dbDrawerShadow || v == g_dbDrawerBackdrop) continue;
            int dup = 0;
            for (int k = 0; k < g_dbLockN; k++) if (g_dbLockViews[k] == v) dup = 1;
            if (dup) continue;
            g_dbLockViews[g_dbLockN] = v; v0(v, "retain"); /* 冻结期防子控件被释放成野指针 */
            g_dbLockStates[g_dbLockN] = respondsTo(v, "isUserInteractionEnabled")
                ? mBool0(v, "isUserInteractionEnabled") : 1;
            g_dbLockN++;
            vBool(v, "setUserInteractionEnabled:", 0); /* ai.db28 滑动只允许滑不触发按钮 */
        }
    }
    if (g_dockBar) vBool(g_dockBar, "setUserInteractionEnabled:", 0);
    if (g_dockSeg) vBool(g_dockSeg, "setEnabled:", 1); /* ai.db44 dock只禁用功能不置灰:父层交互关真拦,seg保原色 */
    dismissKeyboard();
}
static void dbDrawerLockRestore(void) {
    if (!g_dbDrawerAxisLocked) return;
    g_dbDrawerAxisLocked = 0;
    /* 先快照并清空全局再逐个恢复:恢复途中若重入冻结,不会覆盖正在遍历的
       数组/重复 release;滚动视图用冻结时 retain 的那份,不碰重建后的新视图 */
    id_t views[160]; signed char states[160];
    int n = g_dbLockN; if (n > 160) n = 160; if (n < 0) n = 0;
    for (int i = 0; i < n; i++) {
        views[i] = g_dbLockViews[i]; states[i] = g_dbLockStates[i];
        g_dbLockViews[i] = NULL;
    }
    g_dbLockN = 0;
    id_t scrolls[4]; CGPoint_t offs[4]; signed char scrollOn[4];
    for (int i = 0; i < 4; i++) {
        scrolls[i] = g_dbLockScrolls[i]; g_dbLockScrolls[i] = NULL;
        offs[i] = g_dbLockOff[i]; scrollOn[i] = g_dbLockScrollOn[i];
    }
    for (int i = 0; i < 4; i++) if (scrolls[i]) {
        CGPoint_t co = contentOffsetOf(scrolls[i]);
        /* build189 切对话跳过消息表offset冻结:新对话贴底位不被拽回旧位 */
        if (!(i == 0 && g_daSwitchPending) &&
            (fabs(co.x - offs[i].x) > 0.5 || fabs(co.y - offs[i].y) > 0.5))
            vPoint(scrolls[i], "setContentOffset:", offs[i]); /* ai.db28 上下滑不乱套偏移冻结 ai.db49 同偏移不重写防落位跳 */
        vBool(scrolls[i], "setScrollEnabled:", scrollOn[i]);
        /* build203 冻结retain不release:重建摘除后release可能dealloc
           仍被全局引用的视图,关闭落位后延迟野指针;保活泄漏换不崩 */
    }
    for (int i = 0; i < n; i++)
        if (views[i]) {
            vBool(views[i], "setUserInteractionEnabled:", states[i]);
            /* build203 同上不release冻结视图 */
        }
    /* build178 左卡打开落位强制恢复左卡/滚动交互:冻结时记录态可能为0
       (关态结构段关过),按记录恢复会整卡点不动、个别行能点 */
    if (g_dbDrawerProgress > 0.5 && g_dbDrawer) {
        vBool(g_dbDrawer, "setUserInteractionEnabled:", 1);
        if (g_dbDrawerScroll) {
            vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1);
            vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
            vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
        }
    }
    if (g_dbDrawerProgress < -0.5 && g_dbGenDrawer) {
        vBool(g_dbGenDrawer, "setUserInteractionEnabled:", 1);
        if (g_dbGenDrawerScroll) {
            vBool(g_dbGenDrawerScroll, "setUserInteractionEnabled:", 1);
            vBool(g_dbGenDrawerScroll, "setScrollEnabled:", 1);
        }
    }
    /* build189 进度0强制开:冻结记录态为禁用时按记录恢复=永久动不了 */
    if (fabs(g_dbDrawerProgress) <= 0.001) {
        id_t mainOn3[7] = {g_dbInputBar, g_dbInput, g_dbQuickBar, g_dbTray,
                           g_dbChatScroll, g_dbVoiceBar, g_daTableScroll};
        for (int i = 0; i < 7; i++) if (mainOn3[i])
            vBool(mainOn3[i], "setUserInteractionEnabled:", 1);
        if (g_dbChatScroll) vBool(g_dbChatScroll, "setScrollEnabled:", 1);
        if (g_daTableScroll) vBool(g_daTableScroll, "setScrollEnabled:", 1);
    }
    /* ai.db43 dock纵滑后恢复:强制切换段重算dock可用态,不因bucket未变永久禁用 */
    g_dbStackBucket = 999;
    dbDrawerApply(g_dbDrawerProgress); /* dock/左右卡可用态按当前进度恢复 */
}
static void dbDrawerLockHoldOffsets(void) {
    if (!g_dbDrawerAxisLocked) return;
    id_t scrolls[4] = {g_dbLockScrolls[0], g_dbLockScrolls[1],
                       g_dbLockScrolls[2], g_dbLockScrolls[3]};
    for (int i = 0; i < 4; i++) if (scrolls[i]) {
        if (i == 0 && g_daSwitchPending) continue; /* build189 切对话不冻结offset */
        CGPoint_t o = contentOffsetOf(scrolls[i]);
        if (fabs(o.x - g_dbLockOff[i].x) > 0.5 || fabs(o.y - g_dbLockOff[i].y) > 0.5)
            vPoint(scrolls[i], "setContentOffset:", g_dbLockOff[i]);
    }
}
static id_t dbDrawerPanAttach(id_t view) {
    /* ai.db22 三卡都挂同一右滑/左滑pan:中间左滑进右卡,右卡上右滑回中间,左卡上左滑回中间 */
    if (!view || !g_actionTarget) return NULL;
    id_t gs = respondsTo(view, "gestureRecognizers")
        ? m0(view, "gestureRecognizers") : NULL;
    unsigned long n = gs ? countOf(gs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t g = atIndex(gs, i);
        const char *gn = (g && respondsTo(g, "name")) ? utf8(m0(g, "name")) : NULL;
        if (gn && strstr(gn, "db.drawer.pan")) return g;
    }
    id_t pan = m0(K("UIPanGestureRecognizer"), "alloc");
    pan = pan ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        pan, S("initWithTarget:action:"), g_actionTarget,
        S("doDbDrawerPan:")) : NULL;
    if (!pan) return NULL;
    vBool(pan, "setCancelsTouchesInView:", 1); /* ai.db28 横滑开始取消按钮触摸不触发功能 */
    vBool(pan, "setDelaysTouchesBegan:", 0);
    vBool(pan, "setDelaysTouchesEnded:", 1); /* ai.db28 松手前不把触摸还给按钮 */
    v1(pan, "setDelegate:", g_actionTarget);
    if (respondsTo(pan, "setName:")) v1(pan, "setName:", ns("db.drawer.pan"));
    if (respondsTo(pan, "setMaximumNumberOfTouches:"))
        v1Long(pan, "setMaximumNumberOfTouches:", 1);
    v1(view, "addGestureRecognizer:", pan);
    v0(pan, "release");
    return pan;
}
static void dbDrawerScrollRequireFail(id_t scroll, id_t pan) {
    /* ai.db28 滚动等抽屉pan判定:横向抽屉赢滚动失败,纵向抽屉失败滚动才滚 */
    if (!scroll || !pan || !respondsTo(scroll, "panGestureRecognizer")) return;
    id_t sp = m0(scroll, "panGestureRecognizer");
    if (sp && respondsTo(sp, "requireGestureRecognizerToFail:"))
        v1(sp, "requireGestureRecognizerToFail:", pan);
}
static id_t dbStackVPanAttach(id_t view) {
    if (!view || !g_actionTarget) return NULL;
    id_t gs = respondsTo(view, "gestureRecognizers") ? m0(view, "gestureRecognizers") : NULL;
    unsigned long n = gs ? countOf(gs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t g = atIndex(gs, i);
        const char *gn = (g && respondsTo(g, "name")) ? utf8(m0(g, "name")) : NULL;
        if (gn && strstr(gn, "db.stack.vpan")) return g;
    }
    id_t pan = m0(K("UIPanGestureRecognizer"), "alloc");
    pan = pan ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        pan, S("initWithTarget:action:"), g_actionTarget, S("doDbStackVPan:")) : NULL;
    if (!pan) return NULL;
    vBool(pan, "setCancelsTouchesInView:", 1); /* ai.db29 上下滑不触发功能 */
    vBool(pan, "setDelaysTouchesEnded:", 1);
    v1(pan, "setDelegate:", g_actionTarget);
    if (respondsTo(pan, "setName:")) v1(pan, "setName:", ns("db.stack.vpan"));
    if (respondsTo(pan, "setMaximumNumberOfTouches:"))
        v1Long(pan, "setMaximumNumberOfTouches:", 1);
    v1(view, "addGestureRecognizer:", pan);
    v0(pan, "release");
    return pan;
}
static void dbStackYRebound(int restoreLock) {
    /* ai.db29 滑一定距离自动弹回原位,不关闭堆叠(progress不变) */
    double from = g_dbStackY;
    if (fabs(from) < 0.5) { g_dbStackY = 0; dbDrawerApply(g_dbDrawerProgress);
        if (restoreLock) dbDrawerLockRestore(); return; }
    id_t cls = K("UIView");
    if (cls && respondsTo(cls, "animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:")) {
        ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
            0.42, 0.0, 0.86, 0.34, 6UL, /* ai.db48 回弹从当前态接续可打断不跳变 ai.db33 damping.86 */
            (void *)^{ g_dbStackY = 0; dbDrawerApply(g_dbDrawerProgress); },
            (void *)NULL);
        if (restoreLock && g_actionTarget &&
            respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
            ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doDbStackYRestore:"),
                mLong(K("NSNumber"), "numberWithLong:", ++g_dbStackYGen), 0.44);
    } else { g_dbStackY = 0; dbDrawerApply(g_dbDrawerProgress);
        if (restoreLock) dbDrawerLockRestore(); } /* else归外层animate判定,不再绑restoreLock内层if */
}
static void onDbStackYRestore(id_t self, SEL_T cmd, id_t genObj) {
    (void)self; (void)cmd;
    long gen = genObj ? (long)mLL(genObj, "longValue") : 0;
    if (gen == g_dbStackYGen && !g_dbStackGestureOn) {
        g_dbStackY = 0; dbDrawerLockRestore(); /* ai.db29 松手弹回原位恢复按钮滚动 */
    }
}
static void onDbStackVPan(id_t self, SEL_T cmd, id_t g) {
    (void)self; (void)cmd;
    if (!g || !dbDrawerIsOpen()) return;
    if (g_dbStackAnimating) return; /* ai.db43 settle期间上下滑不解冻不抢吸附 */
    long st = (long)mLL(g, "state");
    CGPoint_t tr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        g, S("translationInView:"), g_rootView);
    if (st == 1) {
        if (g_dbDrawerAxisLocked) { /* 上一回弹未完先归位再冻 */
            g_dbStackY = 0; dbDrawerLockRestore(); }
        g_dbStackVRebound = 0; g_dbStackGestureOn = 1; g_dbStackYGen++;
        dbDrawerLockFreeze(); /* ai.db29 堆叠上下滑冻结按钮滚动 */
        return;
    }
    if (st == 2) {
        if (g_dbStackVRebound) return; /* 已弹回本指不再拖 */
        dbDrawerLockHoldOffsets();
        if (fabs(tr.y) >= 120.0) { /* ai.db33 上下滑过120自动弹回 ai.db29 滑一定距离自动弹回原位 */
            g_dbStackVRebound = 1;
            dbStackYRebound(0); /* 不关堆叠,锁留到松手防触发 */
            return;
        }
        double raw = tr.y * 0.55; /* ai.db33 上下跟手阻尼只中间卡 */
        /* ai.db48 边界回弹不抽搐:软橡皮筋渐近66无硬钳折点,回弹中间卡片整个回弹
           (主卡transform含压暗/内容整卡同动,影同transform跟随) */
        g_dbStackY = raw / (1.0 + fabs(raw) / 132.0);
        dbDrawerApply(g_dbDrawerProgress); /* progress不变不关闭堆叠 */
        return;
    }
    if (st == 3 || st == 4 || st == 5) {
        g_dbStackVRebound = 0; g_dbStackGestureOn = 0;
        dbStackYRebound(1); /* ai.db29 松手弹回原位恢复按钮滚动 */
    }
}
/* ai.db27 左界面按钮无阴影矩形框:行直接浮在最底层左卡上,透明无底
   无玻璃胶囊阴影/描边,上下底部不加阴影框,不盖中间层 */
static void dbDrawerStripShadow(id_t v) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (layer) {
        vFloat(layer, "setShadowOpacity:", 0.0f);
        mD(layer, "setShadowRadius:", 0.0);
        vSize(layer, "setShadowOffset:", (CGSize_t){0, 0});
        if (respondsTo(layer, "setShadowPath:"))
            v1(layer, "setShadowPath:", NULL);
        mD(layer, "setBorderWidth:", 0.0);
    }
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) dbDrawerStripShadow(atIndex(subs, i));
}
/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 8491-8853 ===== */
static void dbDrawerBuild(void) {
    if (!g_rootView || !g_musePage) return;
    g_dbLeftBridgePause = 0; /* build204 打开意图(手势began/历史入口)恢复桥回调入左刷新,松手关回由set0再暂停 */
    if (g_dbPullRefresh && g_dbChatScroll && m0(g_dbPullRefresh,"superview")!=g_dbChatScroll) {
        if (respondsTo(g_dbChatScroll,"setRefreshControl:"))
            v1(g_dbChatScroll,"setRefreshControl:",g_dbPullRefresh);
        else v1(g_dbChatScroll,"addSubview:",g_dbPullRefresh); } /* build387 pull-refresh挂新scroll */
    if (!g_dbPullRefresh && g_dbChatScroll && g_actionTarget) { /* ai.db14 下拉刷新 */
        g_dbPullRefresh = m0(m0(K("UIRefreshControl"), "alloc"), "init");
        if (g_dbPullRefresh) {
            v0(g_dbPullRefresh, "retain");
            v1Long(g_dbPullRefresh, "setTag:", DB_PULL_TAG); /* build253 setTag要NSInteger非NSNumber指针 */
            vTarget(g_dbPullRefresh, "addTarget:action:forControlEvents:",
                    g_actionTarget, S("doMuse:"), 4096UL); /* ValueChanged */
            if (respondsTo(g_dbChatScroll, "setRefreshControl:"))
                v1(g_dbChatScroll, "setRefreshControl:", g_dbPullRefresh);
            else v1(g_dbChatScroll, "addSubview:", g_dbPullRefresh);
        }
    }
    double H = g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h;
    double dw = dbDrawerWidth();
    UIEdgeInsets_t safe = dbSafeInsets();
    /* ai.db47 左卡按钮始终跟随左边卡片固定+切换来回不抽搐不卡:
       三卡已建且尺寸未变时build直接跳过,不重排按钮frame/标题/图标,
       不重置bucket强制切换段,不重跑apply;来回滑动只走每帧transform */
    { double fullW0 = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
      if (g_dbDrawer && g_dbGenDrawer && g_dbDrawerScroll && g_dbGenDrawerScroll &&
          g_pageStrip && m0(g_dbDrawer,"superview")==g_pageStrip &&
          m0(g_dbGenDrawer,"superview")==g_pageStrip &&
          g_dbPullRefresh && g_dbChatScroll && m0(g_dbPullRefresh,"superview")==g_dbChatScroll &&
          g_dbDrawerBuiltW == fullW0 && g_dbDrawerBuiltH == H && g_dbDrawerBuiltDW == dw) { /* build387 同尺寸早退验宿主 */
          /* ai.db75 第三卡所有AI都能滑开:同尺寸跳过重建时三卡pan幂等重挂,
             切AI/重排丢手势也不只剩豆包能滑,左滑通用不分AI */
          dbDrawerPanAttach(g_musePage);
          dbDrawerPanAttach(g_dbDrawer);
          dbDrawerPanAttach(g_dbGenDrawer);
          dbDrawerScrollRequireFail(g_daTableScroll, dbDrawerPanAttach(g_musePage)); /* 3.0 新表同接线 */
          dbDrawerPanAttach(g_dbDrawer); /* build342 左滚动不再require抽屉pan失败:串行等待使纵滑触摸被抽屉pan判定吞掉,同右弹窗滚动直接竞争方向门 */
          dbDrawerScrollRequireFail(g_daTableScroll, dbStackVPanAttach(g_musePage));
          bgInstallChatCard(g_dbDrawer, 0, fullW0, H); /* build280 同尺寸不重建也补挂/同步 */
          bgInstallChatCard(g_musePage, 1, fullW0, H);
          bgInstallChatCard(g_dbGenDrawer, 2, fullW0, H);
          dbLeftCardRefresh(); /* ai.sixai 切AI后左卡换该家内容(36b签名门,没变不拆建) */
          dbDrawerRefresh(); return; } }
    if (!g_dbDrawer) {
        double fullW = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
        g_dbDrawer = initFrame(C("UIView"), RECT(fullW * 2, 0, fullW, H));
        v0(g_dbDrawer, "retain");
        dbPageGlassPlate(g_dbDrawer);          /* 玻璃底板照旧 */
        v1(g_dbDrawer, "setBackgroundColor:", ceSoft());   /* 底色同主界面 */
        bgInstallChatCard(g_dbDrawer, 0, fullW, H); /* build280 左卡背景统一 */
        vBool(g_dbDrawer, "setHidden:", 1);
        /* ai.db21 整卡进pageStrip垫musePage下层被主界面压住,露出部在strip内可点不被吞 */
        if (g_pageStrip && g_musePage &&
            m0(g_musePage, "superview") == g_pageStrip &&
            respondsTo(g_pageStrip, "insertSubview:belowSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                g_pageStrip, S("insertSubview:belowSubview:"),
                g_dbDrawer, g_musePage);
        else
            v1(g_rootView, "addSubview:", g_dbDrawer);
        g_dbDrawerTitle = newLabel(g_dbDrawer, 38, safe.top + 18, dw - 190, 32,
                 aiCurName(), 26.0, 0.50, ceInk());
        if (g_dbDrawerTitle) v0(g_dbDrawerTitle, "retain"); /* build199 全局标题强持有 */
        { id_t dot = initFrame(C("UIView"), RECT(22, safe.top + 34, 8, 8));
          if (dot) { v1Long(dot, "setTag:", 987340L); /* build340 页头入滚动认领 */
                     v1(dot, "setBackgroundColor:", ceAccent());
                     dbRound(dot, 4.0);
                     vBool(dot, "setUserInteractionEnabled:", 0);
                     v1(g_dbDrawer, "addSubview:", dot); } }
        g_dbDrawerSub = newLabel(g_dbDrawer, 22, safe.top + 56, dw - 44, 18,
                                 "左侧功能 · 历史对话", 12.5, 0.16, ceMuted());
        if (g_dbDrawerSub) v0(g_dbDrawerSub, "retain"); /* build199 全局副行强持有 */
        /* ai.db15 去关闭按钮:左滑/点功能/切dock即收抽屉 */
        /* ai.db27 底部AI创作资料库显示全可滚:滚动区铺到屏底不被底框裁,
           透明无影浮在最底层左卡上,底部inset让末行完整滚出 */
        g_dbDrawerScroll = initFrame(C("UIScrollView"),
            RECT(0, 0, dw, H)); /* build344 左视口底=卡底圆角跟随 */
        v0(g_dbDrawerScroll, "retain");
        v1(g_dbDrawerScroll, "setBackgroundColor:",
           m0(K("UIColor"), "clearColor"));
        vBool(g_dbDrawerScroll, "setOpaque:", 0);
        dbDrawerStripShadow(g_dbDrawerScroll);
        vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
        vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
        if (respondsTo(g_dbDrawerScroll, "setDirectionalLockEnabled:"))
            vBool(g_dbDrawerScroll, "setDirectionalLockEnabled:", 1);
        vBool(g_dbDrawerScroll, "setShowsVerticalScrollIndicator:", 0);
        vBool(g_dbDrawerScroll, "setDelaysContentTouches:", 0); /* ai.db15 按钮点按不延迟不被滚动吞 */
        vBool(g_dbDrawerScroll, "setCanCancelContentTouches:", 1);
        { UIEdgeInsets_t ins = {0, 0, H - dbSideBottom343(H) + 14.0, 0}; /* build344 末卡底=dock底上方14 */ /* build195 inset统一56 */ /* ai.db66 末行完整滚出留白24 ai.db39 dock不压左列表末行 ai.db38 dock原地,左列表末行滚到dock上方 */
          ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
              g_dbDrawerScroll, S("setContentInset:"), ins); }
        v1(g_dbDrawer, "addSubview:", g_dbDrawerScroll);
        dbLeftCardRefresh();   /* 3.0 六AI通用左卡:sideItems+历史对话 */
        crumbLog("左卡已建 ai=%s", aiCurName());
    }
    vR(g_dbDrawer, "setFrame:", RECT((g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w) * 2, 0, (g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w), H)); /* ai.db21 整卡同主界面尺寸 */
    /* ai.db37 重建去重:左列表只留首20行/首2标题,多余双份摘除防文字重影 */
    if (g_dbDrawerScroll) { id_t subs = m0(g_dbDrawerScroll, "subviews");
        unsigned long n = subs ? countOf(subs) : 0; int kept = 0;
        for (unsigned long i = 0; i < n; i++) { id_t v = atIndex(subs, i);
            if (v && respondsTo(v, "isKindOfClass:") &&
                ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(v, S("isKindOfClass:"), C("UIButton"))) {
                if (++kept > 160) v0(v, "removeFromSuperview"); } } } /* 3.0 左卡 sideItems+历史行可超20 */
    if (g_dbDrawer) { id_t subs = m0(g_dbDrawer, "subviews");
        unsigned long n = subs ? countOf(subs) : 0; int kept = 0;
        for (unsigned long i = 0; i < n; i++) { id_t v = atIndex(subs, i);
            if (v && v != g_dbDrawerScroll && respondsTo(v, "isKindOfClass:") &&
                ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(v, S("isKindOfClass:"), C("UILabel"))) {
                if (++kept > 2) v0(v, "removeFromSuperview"); } } }
    if (g_dbDrawerScroll) { /* ai.db27 随屏重排仍铺底+末行留白,不回裁切框 */
        dbSideScroll343(g_dbDrawerScroll, dw, H,
            g_dbLeftRowsH > 0 ? g_dbLeftRowsH : 1212); /* build343 左视口底=dock底 */
        v1(g_dbDrawerScroll, "setBackgroundColor:",
           m0(K("UIColor"), "clearColor"));
        dbDrawerStripShadow(g_dbDrawerScroll);
        /* build343 内容高/inset已由dbSideScroll343统一自适应 */
        for (int i = 0; i < DB_BAR_N; i++) if (g_dbDrawerBtns[i]) {
            CGRect_t bf = frameOf(g_dbDrawerBtns[i]);
            vR(g_dbDrawerBtns[i], "setFrame:",
               RECT(16, bf.origin.y, dw - 32, 52));
            dbDrawerStripShadow(g_dbDrawerBtns[i]);
        }
    }
    /* ai.db78 通用UI布局参考dock发现页:分组卡行已建只保可见可点,不重写标题图标不改框防与卡内标签叠字 */
    for (int pos = 0; pos < 16 && pos < DB_GEN_SHOW_N; pos++) if (g_dbGenBtns[pos]) {
        mD(g_dbGenBtns[pos], "setAlpha:", 1.0);
        vBool(g_dbGenBtns[pos], "setHidden:", 0);
        vBool(g_dbGenBtns[pos], "setUserInteractionEnabled:", 1);
    }
    if (g_dbGenDrawerScroll) { /* ai.db78 通用整页滚动同dock页:页头分组卡随滚,dock悬浮让位 */
        double fullW2 = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
        { CGSize_t cs343 = respondsTo(g_dbGenDrawerScroll, "contentSize")
              ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(g_dbGenDrawerScroll, S("contentSize"))
              : (CGSize_t){0, 0};
          dbSideScroll343(g_dbGenDrawerScroll, fullW2, H, cs343.h); } /* build343 右视口底=dock底 */
    }
    if (!g_dbGenDrawer) { /* ai.db16 左滑通用功能,所有AI通用,无关闭按钮 */
        g_dbGenDrawer = initFrame(C("UIView"), RECT((g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w) * 3, 0, (g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w), H)); /* ai.db73 右通用建在chat槽右侧同尺寸 */
        v0(g_dbGenDrawer, "retain");
        dbPageGlassPlate(g_dbGenDrawer); /* ai.p2 右卡建卡即玻璃底板,不再铺实色矩形底 */
        v1(g_dbGenDrawer, "setBackgroundColor:", ceCard()); /* ai.p8 右卡建卡即实底不透明 */
        bgInstallChatCard(g_dbGenDrawer, 2,
                          (g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w), H); /* build280 右卡背景统一 */
        vBool(g_dbGenDrawer, "setHidden:", 1);
        /* ai.db73 右通用建时即进pageStrip chat槽musePage上层:只属chat不挂软件最上层 */
        if (g_pageStrip && g_musePage && m0(g_musePage, "superview") == g_pageStrip &&
            respondsTo(g_pageStrip, "insertSubview:aboveSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                g_pageStrip, S("insertSubview:aboveSubview:"), g_dbGenDrawer, g_musePage);
        else if (g_pageStrip) v1(g_pageStrip, "addSubview:", g_dbGenDrawer);
        g_dbGenDrawerInner = initFrame(C("UIView"), RECT(0, 0, (g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w), H)); /* ai.db17 右完整界面整屏宽 ai.db22 内层同尺寸不偏移裁剪 */
        v0(g_dbGenDrawerInner, "retain");
        v1(g_dbGenDrawer, "addSubview:", g_dbGenDrawerInner);
        double fullW = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w; /* ai.db17 右完整界面 */
        /* ai.db78 通用UI布局参考dock发现页:整页滚动+页头(身份色圆点/30大标题/灰副题)
           +分组标签+分组卡(图标底/标题/副题/›/分隔线),同维护/我的页排版尺寸间距 */
        g_dbGenDrawerScroll = initFrame(C("UIScrollView"), RECT(0, 0, fullW, H)); /* build344 右视口底=卡底圆角跟随 */
        v0(g_dbGenDrawerScroll, "retain");
        vBool(g_dbGenDrawerScroll, "setShowsVerticalScrollIndicator:", 0);
        vBool(g_dbGenDrawerScroll, "setAlwaysBounceVertical:", 1); /* build340 整页上下滑 */
        vBool(g_dbGenDrawerScroll, "setCanCancelContentTouches:", 1);
        if (respondsTo(g_dbGenDrawerScroll, "setDecelerationRate:"))
            mD(g_dbGenDrawerScroll, "setDecelerationRate:", 0.998);
        vBool(g_dbGenDrawerScroll, "setDelaysContentTouches:", 0);
        v1(g_dbGenDrawerScroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        { UIEdgeInsets_t ins3 = {0, 0, H - dbSideBottom343(H) + 14.0, 0}; /* build344 末卡底=dock底上方14 */
          ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
              g_dbGenDrawerScroll, S("setContentInset:"), ins3); }
        v1(g_dbGenDrawerInner, "addSubview:", g_dbGenDrawerScroll);
        double margin = CE_PAGE_MARGIN, cw = fullW - margin * 2;
        int compact = (H < 740.0);
        { id_t dot = initFrame(C("UIView"), RECT(margin + 2, compact ? 52 : 66, 8, 8));
          v1(dot, "setBackgroundColor:", ceAccent()); roundView(dot, 4);
          vBool(dot, "setClipsToBounds:", 1); vBool(dot, "setUserInteractionEnabled:", 0);
          v1(g_dbGenDrawerScroll, "addSubview:", dot); }
        newLabel(g_dbGenDrawerScroll, margin + 16, compact ? 44 : 58, cw - 20, 40,
                 "通用功能", 30, 0.42, ceInk()); /* ai.db78 页头大标题同dock页 */
        newLabel(g_dbGenDrawerScroll, margin + 16, compact ? 86 : 100, cw - 20, 22,
                 "所有 AI 通用 · 子菜单就在本页展开", 13, 0.06, ceMuted());
        double gy = ceGenListTop(H) - 32.0;   /* build335 与展开卡同公式保同心 */
        newLabel(g_dbGenDrawerScroll, margin + 4, gy, cw - 8, 24,
                 "通用工具", 15, 0.36, ceInk()); /* ai.db78 分组标签同dock页 */
        gy += 32;
        static const char *kGenSubs[5] = {"下载记录 · 存储路径 · 文件管理",
            "每日图标包推荐 · 导入绑定", "订阅解析 · 节点管理 · 测速导出",
            "选图抠主体 · 换背景 · 保存导出", "选图换 Chat 背景 · 缩放 · 恢复默认"}; /* build278 */
        /* 右卡铺满:分组卡底边贴dock上方(H-116),行高均分剩余高,
           不再5行挤顶部下方半屏空白;行内元素随行高垂直居中 */
        double rh = (dbSideBottom343(H) - 14.0 - gy) / DB_GEN_SHOW_N; /* build343 行高自适应卡底=dock底-14 */
        if (rh < 62) rh = 62;
        double cardH = rh * DB_GEN_SHOW_N;
        id_t gcard = newCard(g_dbGenDrawerScroll, margin, gy, cw, cardH, ceCard());
        addShadow(gcard, 0.30, 16, 5); /* build340 大卡玻璃+柔影同左卡,圆角读现值零改 */
        for (int pos = 0; pos < DB_GEN_SHOW_N; pos++) { /* ai.db78 通用只留四行分组卡 */
            int idx = kGenShow[pos]; double ry = pos * rh;
            if (pos > 0) { id_t sep = initFrame(C("UIView"), RECT(62, ry, cw - 62 - 16, 0.5));
                v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.20));
                vBool(sep, "setUserInteractionEnabled:", 0); v1(gcard, "addSubview:", sep); }
            id_t chip = initFrame(C("UIView"), RECT(14, ry + (rh - 36) / 2, 36, 36));
            v1(chip, "setBackgroundColor:", tinted(ceAccent(), 0.14));
            roundView(chip, 18); vBool(chip, "setClipsToBounds:", 1);
            vBool(chip, "setUserInteractionEnabled:", 0); v1(gcard, "addSubview:", chip);
            id_t iv = initFrame(C("UIImageView"), RECT(8, 8, 20, 20));
            { id_t im = sfSymbol(kSheetSyms[idx], 18.0); if (im) v1(iv, "setImage:", im); }
            v1(iv, "setTintColor:", ceAccent()); v1Long(iv, "setContentMode:", 1);
            vBool(iv, "setUserInteractionEnabled:", 0); v1(chip, "addSubview:", iv);
            newLabel(gcard, 62, ry + rh / 2 - 26, cw - 106, 24, kSheetQuickLabels[idx], 15.5, 0.34, ceInk());
            { id_t sl = newLabel(gcard, 62, ry + rh / 2 + 2, cw - 106, 18, kGenSubs[pos], 12, 0.06, ceMuted());
              if (sl) { v1Long(sl, "setNumberOfLines:", 1); v1Long(sl, "setLineBreakMode:", 4);
                        vBool(sl, "setAdjustsFontSizeToFitWidth:", 0); } }
            newLabel(gcard, cw - 34, ry + rh / 2 - 13, 20, 26, "›", 20, 0.2, ceMuted());
            id_t b = newOverlayBtn(gcard, 0, ry, cw, rh, "doMuse:", DB_GEN_TAG0 + pos);
            if (b) { char ab[160]; snprintf(ab, sizeof(ab), "%s，%s",
                         kSheetQuickLabels[idx], kGenSubs[pos]);
                     v1(b, "setAccessibilityLabel:", ns(ab));
                     daCardPressAttach(b); /* 右卡抄查ID胶囊按压,旧粒子砍 */
                     vBool(b, "setUserInteractionEnabled:", 1); }
            if (pos < 16) g_dbGenBtns[pos] = b;
        }
        gy += cardH + 14;
        dbSideScroll343(g_dbGenDrawerScroll, fullW, H, gy); /* build343 内容自适应不满屏也可滑 */
        crumbLog("build278 通用抽屉已建 rows=%d 含Chat换背景 分组卡布局参考dock页", DB_GEN_SHOW_N);
    }
    id_t panMid = dbDrawerPanAttach(g_musePage); /* ai.db22 中间卡pan */
    id_t panLeft = dbDrawerPanAttach(g_dbDrawer); /* ai.db22 左卡pan左滑回中间 */
    id_t panRight = dbDrawerPanAttach(g_dbGenDrawer); /* ai.db22 右卡pan右滑回中间 */
    dbDrawerScrollRequireFail(g_dbChatScroll, panMid); /* ai.db28 主滚动不与横滑同抢 */
    dbDrawerScrollRequireFail(g_daTableScroll, panMid); /* 3.0 新消息表不与横滑同抢 */
    (void)panLeft; /* build342 左滚动同右弹窗:不串行等抽屉pan,纵向scroll先began横向抽屉pan方向门began,独占防同抢 */
    (void)panRight; /* build343 右滚动同左:不串行等抽屉pan,方向门竞争纵滚直接began */
    id_t vpanMid = dbStackVPanAttach(g_musePage); /* ai.db29 堆叠上下滑整卡 */
    /* build343 右卡不再挂堆叠vpan:整卡上下滑与右全界面纵滚同抢是右滑不动根源之一,纵滚归右滚动区 */
    dbDrawerScrollRequireFail(g_dbChatScroll, vpanMid);
    dbDrawerScrollRequireFail(g_daTableScroll, vpanMid);
    g_dbDrawerGestureOn = 1;
    g_dbDrawerBuiltW = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    g_dbDrawerBuiltH = H; g_dbDrawerBuiltDW = dw; /* ai.db47 建完记尺寸下次同尺寸跳过 */
    dbLeftCardRefresh(); /* build340 尺寸变化也搬页头入滚动+按新宽重排(签名门防重复拆建) */
    dbDrawerRefresh();
    g_dbStackBucket = 999; /* ai.db35 build/重排后强制切换段重确立层级 */
    g_dbStackDockAQ = -1; g_dbStackShadowOQ = -1; /* ai.db52 圆角固定无量化缓存,重建只失效影/dock缓存 */
    dbDrawerApply(g_dbDrawerProgress);
}
static void onDbDrawerPan(id_t self, SEL_T cmd, id_t g) {
    (void)self; (void)cmd;
    if (!g || !g_musePage) return;
    if (dbRecordingLock263()) { /* build263 录音禁左右滑:已开始的横滑停住回起始位,不跟手不吸附切换 */
        if (g_dbDrawerPanActive) {
            g_dbDrawerPanActive = 0; g_dbDrawerPanIgnore = 1;
            dbDrawerLockRestore();
            dbDrawerSet(g_dbDrawerStartProgress, 1);
            crumbLog("build263 录音禁左右滑 pan停回起始位");
        }
        return;
    }
    if (g_curDockTab != 2 || g_dbWebVisible || g_dbSheetMask) {
        g_dbDrawerPanActive = 0; /* build184 */
        dbDrawerLockRestore();
        if (fabs(g_dbDrawerProgress) > 0) dbDrawerSet(0, 1);
        return;
    }
    long st = (long)mLL(g, "state");
    CGPoint_t tr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        g, S("translationInView:"), g_rootView);
    CGPoint_t vel = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        g, S("velocityInView:"), g_rootView);
    if (st == 1 && dbVideoEdgeOnlyLock() &&
        respondsTo(g, "locationInView:")) {
        /* build221 防御:委托门外仍began时按起点复核,中间起点整指忽略,
           不冻结不吸附;左右24pt边缘起点照常进三卡横滑。 */
        CGPoint_t loc = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
            g, S("locationInView:"), NULL);
        double startX = loc.x - tr.x;
        double sw = screenBounds().size.w;
        if (sw > DB_VIDEO_EDGE_PAN_W * 2.0 &&
            startX > DB_VIDEO_EDGE_PAN_W &&
            startX < sw - DB_VIDEO_EDGE_PAN_W) {
            g_dbDrawerPanIgnore = 1;
            g_dbDrawerPanActive = 0;
            return;
        }
    }
    if (st == 1) { /* began */
        if (g_dbStackAnimating) { /* ai.db35 吸附可打断:抓回当前呈现进度不跳变 */
            double cur = g_dbDrawerProgress;
            double pw = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
            if (g_dbStackSide < 0 && g_dbGenDrawer) {
                /* ai.db43 右卡吸附中抓回presentation反解:tx与scale双解钳制防NaN */
                id_t rl = m0(g_dbGenDrawer, "layer");
                id_t pres = rl && respondsTo(rl, "presentationLayer")
                    ? m0(rl, "presentationLayer") : NULL;
                if (pres && respondsTo(pres, "affineTransform")) {
                    CGAffine_t pt = ((CGAffine_t (*)(id_t, SEL_T))objc_msgSend)(
                        pres, S("affineTransform"));
                    if (pt.a == pt.a && pt.tx == pt.tx && pt.a > 0.5 && pt.a < 1.1) {
                        double rightX = pt.tx - (1.0 - pt.a) * pw / 2.0;
                        double ap = -rightX / pw; /* ai.db59 右卡全屏1:1抓回反解 */
                        if (ap < 0) ap = 0; if (ap > 1) ap = 1;
                        cur = -ap;
                    }
                }
            } else {
                id_t layer = g_musePage ? m0(g_musePage, "layer") : NULL;
                id_t pres = layer && respondsTo(layer, "presentationLayer")
                    ? m0(layer, "presentationLayer") : NULL;
                if (pres && respondsTo(pres, "affineTransform")) {
                    CGAffine_t pt = ((CGAffine_t (*)(id_t, SEL_T))objc_msgSend)(
                        pres, S("affineTransform"));
                    if (pt.a == pt.a && pt.tx == pt.tx) {
                        double pdx = pt.tx - (1.0 - pt.a) * pw / 2.0;
                        cur = pdx / dbDrawerWidth();
                        if (cur < 0) cur = 0; if (cur > 1) cur = 1;
                    }
                }
            }
            /* ai.db43 代际先递增再停旧animator,清引用,settle锁转交本次手势 */
            g_dbStackAnimGen++;
            dbStackAnimatorStop(); /* build202 */
            { id_t hosts[5] = {g_musePage, g_dbDrawer, g_dbGenDrawer,
                               g_dbDrawerShadow, g_dockBar};
              for (int i = 0; i < 5; i++) if (hosts[i]) {
                  id_t hl = m0(hosts[i], "layer");
                  if (hl && respondsTo(hl, "removeAllAnimations"))
                      v0(hl, "removeAllAnimations"); }
              if (g_dbDockClipMask && respondsTo(g_dbDockClipMask, "removeAllAnimations"))
                  v0(g_dbDockClipMask, "removeAllAnimations"); /* ai.db75 抓回清dock裁剪动画不滞后 */
              g_dbDockClipQ = -9999; }
            g_dbStackAnimating = 0; g_dbStackSettleLock = 0; /* ai.db49 快速抓回不强制切换段重排抽搐 */
            g_dbStackLastP = 999; dbDrawerApply(cur);
        }
        g_dbDrawerStartProgress = g_dbDrawerProgress;
        g_dbDrawerTargetProgress = g_dbDrawerProgress;
        g_dbDrawerPanDir = g_dbDrawerStartProgress > 0.001 ? 1
                         : g_dbDrawerStartProgress < -0.001 ? -1 : 0;
        g_dbDrawerPanIgnore = 0;
        g_dbDrawerPanActive = 1; /* build184 横滑进行中自愈不解冻 */
        dbDrawerBuild();
        dbDrawerLockFreeze(); /* ai.db28 横滑锁定后上下滑不乱套 */
        return;
    }
    if (st == 2) { /* changed:横向跟手,纵向滚动不抢 */
        if (!g_dbDrawerPanIgnore &&
            fabs(tr.y) > fabs(tr.x) * 1.4 && fabs(tr.y) > 18.0 &&
            fabs(g_dbDrawerProgress - g_dbDrawerStartProgress) < 0.01)
            g_dbDrawerPanIgnore = 1;
        if (g_dbDrawerPanIgnore) { g_dbDrawerPanActive = 0;
            dbDrawerLockRestore(); return; } /* build184 纵向占优放行列表纵滚 */
        /* ai.db49 滚动已冻结偏移不会变,快速滑动每事件不再读三滚动偏移 */
        /* ai.db19 8pt迟滞连续扣除不再跳变,右滑从最开始慢慢显示 */
        double tx = tr.x;
        if (g_dbDrawerStartProgress == 0) {
            if (fabs(tx) <= 8.0) return;
            tx -= tx > 0 ? 8.0 : -8.0;
        }
        /* ai.sixai 左卡六AI都能右滑开(对话列表),右卡左滑通用;手势参数不变,只拆豆包门 */
        if (!g_dbDrawerPanDir) { g_dbDrawerPanDir = tx > 0 ? 1 : -1;
            dismissKeyboard(); } /* ai.db35 收键盘只在方向锁定一次,不每帧 */
        double panW = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
        /* ai.db17 右完整界面按整屏跟手;ai.db20 右滑阻尼1.12慢慢露,按住丝滑跟手可悬停 */
        double denom = g_dbDrawerPanDir < 0 ? panW : dbDrawerWidth(); /* ai.db35 1:1跟手去掉1.12阻尼 */
        double tp = g_dbDrawerStartProgress + tx / denom;
        if (g_dbDrawerPanDir > 0 && tp < 0) tp = 0; /* ai.db19 方向锁定不串通用侧 */
        if (g_dbDrawerPanDir < 0 && tp > 0) tp = 0;
        if (tp < -1) { /* ai.db48 左拉到边界软橡皮筋回弹不硬钳抽搐 */
            double excessL = -1.0 - tp;
            tp = -1.0 - 0.055 * excessL / (excessL + 0.18); }
        if (tp > 1) { /* ai.db25 右拉到位置拉不动:越拉阻力越大橡皮筋过冲,效果一模一样 */
            double excess = tp - 1.0;
            tp = 1.0 + 0.055 * excess / (excess + 0.18); /* ai.db33 橡皮筋过冲 */
        }
        g_dbDrawerTargetProgress = tp;
        /* ai.db20 显示进度低通跟随手指目标:按住丝滑跟手,手指停住即悬停当前堆叠位不自动吸附
           ai.db35 评审推倒低通:苹果堆叠拖动1:1跟手无transition,低通在120Hz采样下
           造成滞后追赶抽帧,改显示进度=手指目标进度 */
        dbDrawerApply(tp);
        return;
    }
    if (st == 3 || st == 4 || st == 5) {
        g_dbDrawerPanActive = 0; /* build184 松手清活跃,吸附锁由settle接管 */
        if (g_dbDrawerPanIgnore) { dbDrawerLockRestore(); return; }
        dbDrawerLockHoldOffsets();
        double panW2 = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
        double denom = g_dbDrawerPanDir < 0 ? panW2 : dbDrawerWidth();
        int open = 0;
        if (st == 4 || st == 5) {
            /* ai.db43 cancel不带快甩速度:回起始档,不用ended投影判定 */
            open = g_dbDrawerStartProgress > 0.5 ? 1
                 : g_dbDrawerStartProgress < -0.5 ? -1 : 0;
        } else {
            /* ai.db43 速度左右归一progress/s:投影p+vel/denom*0.12分界0.5无中间档 */
            double proj = g_dbDrawerTargetProgress + vel.x / denom * 0.12;
            if (g_dbDrawerPanDir > 0 || g_dbDrawerTargetProgress > 0.001)
                open = proj >= DB_DRAWER_SNAP ? 1 : 0; /* ai.db20 滑过区域松手自动弹到最右边全开 ai.db20 没过区域松手弹回关闭,不要中间档停留 */
            else if (g_dbDrawerPanDir < 0 || g_dbDrawerTargetProgress < -0.001)
                open = proj <= -DB_DRAWER_SNAP ? -1 : 0; /* ai.db22 左滑过区域右卡全盖,右滑过区域回中间 */
        }
        /* ai.db28 松手恢复按钮滚动原状态 ai.db49 左右卡快速滑动松手不先恢复再冻结:锁直接转交吸附,完成才恢复,
           省一轮子控件遍历/偏移重写/切换段,落位不卡一帧 */
        if (g_dbDrawerAxisLocked) g_dbStackSettleLock = 1;
        g_dbStackSettleVel = (st == 4 || st == 5) ? 0 : vel.x / denom; /* ai.db36 松手速度继承不顿挫 */
        dbDrawerSet(open, 1); /* ai.db13 松手平滑吸附 ai.db20 松手只两档全开或关闭 */
        g_dbStackSettleVel = 0;
    }
}
/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 10120-10560 ===== */
/* ---------- 自动朗读喇叭开关(2026-12-25用户定) ----------
   支持播报的助手(豆包/Gemini/ChatGPT)右上角显示喇叭,位置不变;
   状态按助手存 SQLite KV(ai_voice/<key>),重启保留;关立即停播,
   切助手停播不串。DeepSeek/Kimi/Muse 无此开关不显示。
   喇叭锁色叠层:玻璃只画淡蓝圆底不带图,speaker.wave.2.fill/
   speaker.slash.fill 烘蓝色(#377AF6)AlwaysOriginal 独立 UIImageView
   叠层(dbBottomIconOverlay tag 987002),开/关只换叠层图不重设
   configuration——符号塞玻璃配置会被系统重绘成黑(bottom.iconoverlay)。
   豆包以网页播报为真源:原生点喇叭只点豆包网页喇叭一次,验证
   aria-pressed/aria-label/图标状态变化后回写原生图标和 KV,验证不到
   明示失败不假报;开网页层/刮取时读网页喇叭状态同步原生,
   generation 防回环。豆包音频来自网页版输出,不是系统 TTS:只点
   网页自动朗读开关,网页自己出声,永不原生 TTS 兜底/双读;
   验证不到明示失败不假报。打开/关闭弹顶部居中提示
   「已开启自动朗读/已关闭自动朗读」,同豆包网页版提示。
   Gemini/ChatGPT 无网页自动朗读开关,仍原生朗读。 */
static int g_aiVoiceOn[MX_AI_N], g_aiVoiceLoaded;
static int g_aiVoiceFallback[MX_AI_N];   /* 豆包网页播报不可靠时原生兜底 */
static int g_aiVoiceUiIdx = -2, g_aiVoiceUiOn = -1, g_aiVoiceUiSup = -1;
static id_t g_aiVoiceUiBtn;   /* 按钮重建后缓存失效,防图标停旧态反复翻 */
static int g_aiVoiceToggling;
static int g_aiVoiceGen;      /* toggle/sync 代次,防回环与迟到回调串话 */
static double g_aiVoiceSyncAt;
static id_t g_aiSynth;
static int g_aiVoicePendingDesired = -1, g_aiVoicePendingGen = -1;
static int aiVoiceSupported(int idx) {
    return idx > 0 && idx < MX_AI_N && kMxAssistants[idx].voiceReply;
}
static void aiVoiceLoad(void) {
    if (g_aiVoiceLoaded) return;
    storeEnsureOpen();
    if (!storeReady()) return;   /* 仓储未就绪不标记已加载,防状态先关后开翻转 */
    g_aiVoiceLoaded = 1;
    for (int i = 1; i < MX_AI_N; i++) {
        long len = 0;
        char *txt = storeKvGet("ai_voice", kMxAssistants[i].key, &len);
        if (txt) { g_aiVoiceOn[i] = !strcmp(txt, "1"); free(txt); }
        txt = storeKvGet("ai_voice_fb", kMxAssistants[i].key, &len);
        if (txt) { g_aiVoiceFallback[i] = !strcmp(txt, "1"); free(txt); }
    }
}
static int aiVoiceOn(int idx) {
    if (!aiVoiceSupported(idx)) return 0;
    aiVoiceLoad();
    return g_aiVoiceOn[idx];
}
static void aiVoiceSave(int idx) {
    storeEnsureOpen();
    if (!storeReady()) return;
    ids_kv_set(g_store, "ai_voice", kMxAssistants[idx].key,
               g_aiVoiceOn[idx] ? "1" : "0", 1);
    ids_kv_set(g_store, "ai_voice_fb", kMxAssistants[idx].key,
               g_aiVoiceFallback[idx] ? "1" : "0", 1);
}

static id_t g_aiVoiceToast;   /* 全局 retain 保活,防自动移除后悬空 */
static void aiVoiceToast(int on) {
    /* 同豆包网页版:顶部居中白胶囊「已开启自动朗读/已关闭自动朗读」 */
    if (!g_dbVoiceBtn) return;
    id_t host = respondsTo(g_dbVoiceBtn, "superview")
              ? m0(g_dbVoiceBtn, "superview") : NULL;
    if (!host) return;
    if (g_aiVoiceToast) {
        if (K("NSObject")) ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_aiVoiceToast, S("removeFromSuperview"), NULL);
        v0(g_aiVoiceToast, "removeFromSuperview");
        v0(g_aiVoiceToast, "release");
        g_aiVoiceToast = NULL;
    }
    CGRect_t hf = frameOf(host);
    double W = hf.size.w > 0 ? hf.size.w : screenBounds().size.w;
    CGRect_t bf = frameOf(g_dbVoiceBtn);
    double tw = 176.0, th = 46.0;
    double ty = bf.origin.y + bf.size.h + 14.0;
    if (ty < 96.0) ty = 96.0;
    id_t pill = initFrame(C("UIView"), RECT((W - tw) / 2.0, ty, tw, th));
    if (!pill) return;
    v1(pill, "setBackgroundColor:", ceCard());
    roundView(pill, 14.0);
    addShadow(pill, 0.16, 18.0, 6.0);
    vBool(pill, "setUserInteractionEnabled:", 0);
    id_t l = initFrame(C("UILabel"), RECT(8, 0, tw - 16, th));
    v1(l, "setText:", ns(on ? "已开启自动朗读" : "已关闭自动朗读"));
    v1(l, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 16.0, 0.30));
    v1(l, "setTextColor:", ceInk());
    v1Long(l, "setTextAlignment:", 1);
    v1(pill, "addSubview:", l);
    v1(host, "addSubview:", pill);
    v1(host, "bringSubviewToFront:", pill);
    g_aiVoiceToast = pill;
    v0(pill, "retain");
    crumbLog("自动朗读提示 on=%d", on);
    id_t layer = m0(pill, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t a = basicAnim("opacity", numd(0.0), numd(1.0), CE_ANIM_OPEN, 0, 0, 0);
        if (a) { id_t tf = ceEaseCurve(1); if (tf) v1(a, "setTimingFunction:", tf);
                 m2(layer, "addAnimation:forKey:", a, ns("voice.toast.in")); }
        vFloat(layer, "setOpacity:", 0.0f);
        id_t o = basicAnim("opacity", numd(1.0), numd(0.0), CE_ANIM_CLOSE, 1.5, 0, 0);
        if (o) m2(layer, "addAnimation:forKey:", o, ns("voice.toast.out"));
    }
    scheduleRemove(pill, 1.5 + CE_ANIM_CLOSE);
}
/* 豆包网页音频出声:playback 会话(静音开关下也出声),不是系统 TTS */
static void aiVoiceRefreshUI(void) {
    if (!g_dbVoiceBtn) return;
    int idx = aiCurIdx();
    int sup = aiVoiceSupported(idx);
    int on = sup ? aiVoiceOn(idx) : 0;
    /* 状态没变不重设:布局/刮取高频刷新反复换图会让喇叭闪开/关 */
    if (g_dbVoiceBtn == g_aiVoiceUiBtn && idx == g_aiVoiceUiIdx &&
        sup == g_aiVoiceUiSup && on == g_aiVoiceUiOn)
        return;
    g_aiVoiceUiBtn = g_dbVoiceBtn;
    g_aiVoiceUiIdx = idx; g_aiVoiceUiSup = sup; g_aiVoiceUiOn = on;
    vBool(g_dbVoiceBtn, "setHidden:", sup ? 0 : 1);
    if (!sup) return;
    mCN(g_dbVoiceBtn, "setTitle:forState:", ns(""), 0);
    /* 与豆包网页版喇叭一致:蓝色实心喇叭,开=双声波弧
       speaker.wave.2.fill,关=斜杠 speaker.slash.fill,同蓝色锁色叠层 */
    id_t sym = sfSymbol(on ? "speaker.wave.2.fill"
                           : "speaker.slash.fill", 19.0);   /* 小圆喇叭图标不溢出 */
    int hasOverlay = 0;
    id_t subs = respondsTo(g_dbVoiceBtn, "subviews")
                    ? m0(g_dbVoiceBtn, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && respondsTo(sv, "tag") &&
            ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987002L)
            hasOverlay = 1;
    }
    if (!hasOverlay) {
        /* 首次:玻璃配置只画淡蓝圆底,图标走叠层;之后只换叠层图 */
        mCN(g_dbVoiceBtn, "setImage:forState:", sym, 0);
        dbBottomGlassBtnColor(g_dbVoiceBtn, ceAccent());
    } else {
        dbBottomIconOverlay(g_dbVoiceBtn, sym, ceAccent());
    }
    v1(g_dbVoiceBtn, "setAccessibilityLabel:",
       ns(on ? "已开启自动朗读，点按关闭" : "已关闭自动朗读，点按开启"));
}
static void aiVoiceStop(void) {
    if (g_aiSynth && respondsTo(g_aiSynth, "stopSpeakingAtBoundary:"))
        ((signed char (*)(id_t, SEL_T, long))objc_msgSend)(
            g_aiSynth, S("stopSpeakingAtBoundary:"), 0L);
}
/* 合成器 delegate 完成回调(37 注册):播完/取消记日志,不串助手 */
static void onAiVoiceSynthDone(id_t self, SEL_T cmd, id_t synth,
                               id_t utt) {
    (void)self; (void)cmd; (void)synth; (void)utt;
    crumbLog("语音播报完成回调");
}
static void onAiVoiceSynthCancel(id_t self, SEL_T cmd, id_t synth,
                                 id_t utt) {
    (void)self; (void)cmd; (void)synth; (void)utt;
    crumbLog("语音播报取消回调");
}
/* 原生 TTS 真出声:AVAudioSession playback 类别(静音开关下也出声)+
   激活,合成器常驻持有不释放,rate/volume/pitch 都是 float ABI,
   utterance 语言按正文,delegate 完成回调。 */
static void aiVoiceSpeakNative(int idx, const char *text) {
    if (idx == 1) return;   /* 豆包只走网页音频,永不系统 TTS */
    if (!aiVoiceOn(idx) || !text || !text[0]) return;
    /* 清 markdown 符号防朗读出星号井号,截断防超长回复读不停 */
    char buf[4096]; size_t o = 0; int hasCjk = 0;
    for (size_t i = 0; text[i] && o < sizeof(buf) - 4; i++) {
        unsigned char c = (unsigned char)text[i];
        if (c >= 0xE0) hasCjk = 1;
        if (c == '#' || c == '*' || c == '`' || c == '>' || c == '|')
            continue;
        buf[o++] = (char)c;
    }
    buf[o] = 0;
    while (o > 0 && (buf[o - 1] == ' ' || buf[o - 1] == '\n')) buf[--o] = 0;
    if (!o) return;
    @try {
        dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
        int sessOk = ceAudioPlaybackSpeaker("native-tts"); /* ai.db118 原生TTS同走扬声器 */
        crumbLog("语音播报音频会话 playback speaker ok=%d", sessOk);
        if (!g_aiSynth) {
            id_t cls = K("AVSpeechSynthesizer");
            if (!cls) { crumbLog("语音播报不可用:无 AVSpeechSynthesizer"); return; }
            g_aiSynth = m0(m0(cls, "alloc"), "init");
            if (g_aiSynth) v0(g_aiSynth, "retain");   /* 持有不释放 */
            if (g_aiSynth && g_actionTarget &&
                respondsTo(g_aiSynth, "setDelegate:"))
                v1(g_aiSynth, "setDelegate:", g_actionTarget);
        }
        if (!g_aiSynth) return;
        aiVoiceStop();   /* 新回复打断旧播报,不叠读 */
        id_t uttCls = K("AVSpeechUtterance");
        id_t utt = uttCls ? m1(uttCls, "speechUtteranceWithString:", ns(buf)) : NULL;
        if (!utt) return;
        id_t voiceCls = K("AVSpeechSynthesisVoice");
        id_t voice = voiceCls ? m1(voiceCls, "voiceWithLanguage:",
                                   ns(hasCjk ? "zh-CN" : "en-US")) : NULL;
        if (voice && respondsTo(utt, "setVoice:")) v1(utt, "setVoice:", voice);
        if (respondsTo(utt, "setRate:")) ((void (*)(id_t, SEL_T, float))objc_msgSend)(utt, S("setRate:"), 0.52f); /* rate是float,mD双精度ABI错位可崩 */
        if (respondsTo(utt, "setVolume:")) ((void (*)(id_t, SEL_T, float))objc_msgSend)(utt, S("setVolume:"), 1.0f);
        if (respondsTo(utt, "setPitchMultiplier:")) ((void (*)(id_t, SEL_T, float))objc_msgSend)(utt, S("setPitchMultiplier:"), 1.0f);
        v1(g_aiSynth, "speakUtterance:", utt);
        crumbLog("语音播报原生朗读 idx=%d 字数=%d speaking=%d", idx,
                 (int)o,
                 respondsTo(g_aiSynth, "isSpeaking")
                     ? (int)mBool0(g_aiSynth, "isSpeaking") : -1);
    } @catch (...) { crumbLog("语音播报异常已兜底 idx=%d", idx); }
}
/* 豆包网页喇叭 JS:找播报钮(排除语音输入/麦克风),读/点一次。
   返回 ON/OFF/UNKNOWN/NOT_FOUND + label 诊断(截断)。 */
/* 开启后异步延迟朗读最近一条确认出声(不在点击同步链) */
static void aiVoiceSpeakLatestLater(int idx) {
    dbLater("doMenuExtrasTick:",
            mLong(K("NSNumber"), "numberWithInt:", 200 + idx), 0.35);
}
static void aiVoiceSpeakLatest(int idx) {
    if (!aiVoiceOn(idx)) return;
    const char *t = daCoreLatestAssistantText(idx);
    aiVoiceSpeakNative(idx, t && t[0] ? t : "已开启自动朗读");
}
/* 新回复完成触发:六AI统一原生 TTS 自动朗读(单条网页朗读走 bridge) */
static void aiVoiceToggle(void) {
    if (g_aiVoiceToggling) return;
    int idx = aiCurIdx();
    if (!aiVoiceSupported(idx)) return;
    g_aiVoiceToggling = 1;
    g_aiVoiceGen++;
    @try {
        aiVoiceLoad();
        int desired = g_aiVoiceOn[idx] ? 0 : 1;
        g_aiVoiceOn[idx] = desired;
        g_aiVoiceFallback[idx] = 0;
        aiVoiceSave(idx);
        g_aiVoiceUiIdx = -2;
        aiVoiceRefreshUI();
        crumbLog("自动朗读开关 idx=%d on=%d", idx, desired);
        aiVoiceToast(desired);
        if (!desired) aiVoiceStop();
        else aiVoiceSpeakLatestLater(idx);
    } @catch (...) {
        crumbLog("语音播报开关异常已兜底");
    }
    g_aiVoiceToggling = 0;
}

/* ===== 3.0 保留段:原 35e-menu-extras.inc.m 16791-17729 ===== */
/* ---------- 切换面板 ---------- */
static const char *aiStateText(int idx) {
    /* build282 登录态恢复:未确认过的AI先读上次落盘态,不默认未登录 */
    static int liRestored282;
    if (!liRestored282) { liRestored282 = 1;
        id_t ud282 = m0(K("NSUserDefaults"), "standardUserDefaults");
        for (int i282 = 0; i282 < 7; i282++) {
            if (g_aiStateLoggedIn[i282] != -1 || !ud282 ||
                !respondsTo(ud282, "integerForKey:")) continue;
            char k282[40];
            snprintf(k282, sizeof(k282), "ceAiLoggedIn282_%d", i282);
            long v282 = ((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
                ud282, S("integerForKey:"), ns(k282));
            if (v282 == 1 || v282 == 2)
                g_aiStateLoggedIn[i282] = v282 == 2 ? 1 : 0;
        }
        crumbLog("build282 登录态恢复 %d/%d/%d/%d/%d/%d",
                 g_aiStateLoggedIn[0], g_aiStateLoggedIn[1],
                 g_aiStateLoggedIn[2], g_aiStateLoggedIn[3],
                 g_aiStateLoggedIn[4], g_aiStateLoggedIn[5]);
    }
    int cur = idx == aiCurIdx();
    if (idx >= 0 && idx < 7 && g_aiStateGen[idx])
        return cur ? "● 当前 · 正在回复/发送" : "○ 后台回复中";
    int li = (idx >= 0 && idx < 7) ? g_aiStateLoggedIn[idx] : -1;
    if (li == 1) return cur ? "● 当前 · 已登录" : "○ 已登录";
    if (li == 0) return cur ? "● 当前 · 未登录" : "○ 未登录";
    return cur ? "● 当前 · 登录态确认中" : "○ 登录态确认中";
}
/* 左上角未读角标 ai.unread:汉堡钮右上数字胶囊,显其他AI合计,
   与dock总数同色同形;当前助手未读不进左上角(正看已清零)。 */
static id_t g_aiTopUnreadBadge;
static void aiUnreadTopSync(void) {
    if (!g_dbTopLeft || !g_musePage) return;
    int other = 0;
    for (int i = 0; i < MX_AI_N; i++)
        if (i != aiCurIdx()) other += g_aiUnread[i];
    if (!g_aiTopUnreadBadge) {
        id_t b = initFrame(C("UILabel"), RECT(0, 0, 18, 18));
        if (!b) return;
        v1(b, "setBackgroundColor:", cePrimaryBlue()); /* theme.settings 角标实心保白字对比 */
        v1(b, "setTextColor:", ceWhite());
        v1(b, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.42));
        v1Long(b, "setTextAlignment:", 1);
        vBool(b, "setAdjustsFontSizeToFitWidth:", 0);
        vBool(b, "setUserInteractionEnabled:", 0);   /* 不挡汉堡钮点按 */
        v1(g_musePage, "addSubview:", b);
        v0(b, "retain");
        g_aiTopUnreadBadge = b;
    }
    char tx[8];
    if (other > 99) snprintf(tx, sizeof(tx), "99+");
    else snprintf(tx, sizeof(tx), "%d", other);
    v1(g_aiTopUnreadBadge, "setText:", ns(tx));
    char al[80];
    snprintf(al, sizeof(al), "其他 AI 有 %d 条未读回复，点按切换", other);
    v1(g_aiTopUnreadBadge, "setAccessibilityLabel:", ns(al));
    CGRect_t bf = frameOf(g_dbTopLeft);
    double w = other > 9 ? 26.0 : 18.0, h = 18.0;
    vR(g_aiTopUnreadBadge, "setFrame:",
       RECT(bf.origin.x + bf.size.w - w / 2 - 2.0,
            bf.origin.y - h / 2 + 2.0, w, h));
    roundView(g_aiTopUnreadBadge, h / 2.0);
    { id_t bl = m0(g_aiTopUnreadBadge, "layer");
      if (bl) {
          mD(bl, "setBorderWidth:", 1.8);
          v1(bl, "setBorderColor:", m0(rgbd(1, 1, 1, 0.95), "CGColor"));
          vBool(bl, "setMasksToBounds:", 1);
      } }
    vBool(g_aiTopUnreadBadge, "setHidden:", other > 0 ? 0 : 1);
    if (other > 0 && m0(g_aiTopUnreadBadge, "superview") == g_musePage)
        v1(g_musePage, "bringSubviewToFront:", g_aiTopUnreadBadge);
}
static void aiRender(void) {
    if (!mxIsMain()) { mxTickMain(6); return; }
    if (!g_aiPanel.panel) return;
    char sub[320];
    snprintf(sub, sizeof(sub),
             "当前助手：%s · 同一原生界面，各自历史/缓存/发送不串",
             kMxAssistants[aiCurIdx()].name);
    mxSetSub(&g_aiPanel, sub);
    mxClear(&g_aiPanel);
    double cw = g_aiPanel.contentW, y = 6;
    for (int i = 0; i < MX_AI_N; i++) {
        int cur = (i == aiCurIdx());
        mxRow(&g_aiPanel, y, 68, MX_TAG_AI_ROW0 + i, kMxAssistants[i].name);
        aiAvatarChip(g_aiPanel.content, 16, y + 14, 40, i);
        mxLabel(&g_aiPanel, 64, y + 9, 22, 24, cur ? "●" : "○",
                15, 0.30, cur ? ceAccent() : ceMuted(), 1);
        mxLabel(&g_aiPanel, 88, y + 8, cw - 262, 24, kMxAssistants[i].name,
                16.5, cur ? 0.40 : 0.24, ceInk(), 1);
        id_t st = mxLabel(&g_aiPanel, cw - 190, y + 10, 170, 20,
                          aiStateText(i),
                          12, 0.10, cur ? ceAccent() : ceMuted(), 1);
        v1Long(st, "setTextAlignment:", 2);
        mxLabel(&g_aiPanel, 88, y + 38,
                g_aiUnread[i] > 0 ? cw - 196 : cw - 108, 20,
                kMxAssistants[i].note, 12, 0.06, ceMuted(), 1);
        if (g_aiUnread[i] > 0) {   /* 切换列表每AI未读数 ai.unread */
            char ut[24];
            if (g_aiUnread[i] > 99) snprintf(ut, sizeof(ut), "未读 99+");
            else snprintf(ut, sizeof(ut), "未读 %d", g_aiUnread[i]);
            id_t up = mxLabel(&g_aiPanel, cw - 92, y + 36, 72, 20, ut,
                              11.5, 0.40, ceWhite(), 1);
            v1Long(up, "setTextAlignment:", 1);
            v1(up, "setBackgroundColor:", cePrimaryBlue()); /* theme.settings 角标实心 */
            roundView(up, 10.0);
            vBool(up, "setClipsToBounds:", 1);
        }
        y += 76;
    }
    mxLabel(&g_aiPanel, 16, y + 4, cw - 32, 44,
            "豆包/DeepSeek/Kimi/千问 免代理；Muse/Gemini/ChatGPT 需代理"
            "（同 Muse 检测）。下载统一进下载管理。",
            11.5, 0.06, ceMuted(), 2);
    mxFinish(&g_aiPanel, y + 56);
}
static void aiPanelRefresh269(void) {
    if (g_aiPanel.panel) aiRender();   /* build269 快照落盘后面板头像同步 */
}
static void aiShow(void) {
    dbAvatarSnapSync269();   /* build282 退让前先排快照,完成重渲染同步 */
    int opened = mxOpen(&g_aiPanel, "切换 AI 助手", NULL,
                        MX_TAG_AI_CLOSE, 0, 10);
    if (opened < 0) { dbNote("面板打不开，稍后再试"); return; }
    aiRender();
    mxPresent(&g_aiPanel);   /* build335 内容建完才展开 */
}

/* ---------- 切换蒙版提示(扩散圆,保留) ---------- */
static id_t g_aiSwitchMask;
static int g_aiSwitchGen;
static void aiSwitchCircle(id_t mask, double fromR, double toR, double dur) {
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double cx = W / 2.0, cy = H / 2.0 - 40.0;
    id_t layer = m0(mask, "layer");
    if (!layer) return;
    id_t pFrom = mRectD(K("UIBezierPath"),
                        "bezierPathWithRoundedRect:cornerRadius:",
                        RECT(cx - fromR, cy - fromR, fromR * 2, fromR * 2),
                        fromR);
    id_t pTo = mRectD(K("UIBezierPath"),
                      "bezierPathWithRoundedRect:cornerRadius:",
                      RECT(cx - toR, cy - toR, toR * 2, toR * 2), toR);
    id_t shape = m0(m0(K("CAShapeLayer"), "alloc"), "init");
    if (!shape || !pFrom || !pTo) return;
    vR(shape, "setFrame:", RECT(0, 0, W, H));
    id_t black = m0(K("UIColor"), "blackColor");
    if (black) v1(shape, "setFillColor:", m0(black, "CGColor"));
    v1(shape, "setPath:", m0(pTo, "CGPath"));
    v1(layer, "setMask:", shape);
    id_t pa = basicAnim("path", m0(pFrom, "CGPath"), m0(pTo, "CGPath"),
                        dur, 0.0, 0, 0);
    if (pa) { v1(pa, "setFillMode:", ns("both"));
              vBool(pa, "setRemovedOnCompletion:", 0);
              keepAnim(pa);
              m2(shape, "addAnimation:forKey:", pa, ns("ai.switch.circle")); }
}
static double aiSwitchREnd(void) {
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double cx = W / 2.0, cy = H / 2.0 - 40.0, r = 0;
    double corners[4][2] = {{0, 0}, {W, 0}, {0, H}, {W, H}};
    for (int i = 0; i < 4; i++) {
        double d = sqrt((corners[i][0] - cx) * (corners[i][0] - cx) +
                        (corners[i][1] - cy) * (corners[i][1] - cy));
        if (d > r) r = d;
    }
    return r + 12.0;
}
static void aiSwitchMaskShow(int idx) {
    id_t host = g_rootView ? g_rootView : topMostView(); /* ai.db40 切回豆包蒙版背景修回:蒙版挂根视图不挂会被隐藏的抽屉/右卡 */
    if (!host) return;
    if (g_aiSwitchMask) {
        v0(g_aiSwitchMask, "removeFromSuperview");
        v0(g_aiSwitchMask, "release");
        g_aiSwitchMask = NULL;
    }
    int gen = ++g_aiSwitchGen;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    if (!mask) return;
    /* 不叠玻璃:applyGlass 的 effect 子层会盖住头像/文字(真机大圆遮挡) */
    v1(mask, "setBackgroundColor:", ceSoft()); /* ai.db40 蒙版背景实底随主题不透明不消失 theme.dark 蒙版随主题 */
    vBool(mask, "setOpaque:", 1);
    vBool(mask, "setUserInteractionEnabled:", 1);
    char title[120];
    snprintf(title, sizeof(title), "切换到 %s", kMxAssistants[idx].name);
    v1(mask, "setAccessibilityLabel:", ns(title));
    double cy = H / 2.0 - 40.0;
    aiAvatarChip(mask, W / 2.0 - 36, cy - 86, 72, idx);
    id_t tl = newLabel(mask, 20, cy - 2, W - 40, 32, title,
                       22, 0.42, ceInk());
    v1Long(tl, "setTextAlignment:", 1);
    vBool(tl, "setAdjustsFontSizeToFitWidth:", 0);
    id_t sl = newLabel(mask, 20, cy + 34, W - 40, 22,
                       aiUnadaptedIdx(idx)
                           ? "暂未适配 · 遇到问题及时反馈"
                           : aiNeedsProxyIdx(idx)
                           ? "原生界面 · 需代理 · 历史保留"
                           : "原生界面 · 免代理 · 历史保留",
                       13, 0.08, ceMuted());
    v1Long(sl, "setTextAlignment:", 1);
    vBool(sl, "setAdjustsFontSizeToFitWidth:", 0);
    v1(host, "addSubview:", mask);
    v1(host, "bringSubviewToFront:", mask);
    v0(mask, "retain");
    g_aiSwitchMask = mask;
    aiSwitchCircle(mask, 15.0, aiSwitchREnd(), 0.45);
    dbLater("doAiSwitchAnim:", mLong(K("NSNumber"), "numberWithInt:",
                                     gen * 10 + 1), 0.80);
    crumbLog("AI助手切换蒙版提示 %s", title);
}
static void onAiSwitchAnim(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int v = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : 0;
    int gen = v / 10, phase = v % 10;
    if (gen != g_aiSwitchGen || !g_aiSwitchMask) return;
    if (phase == 1) {
        id_t mask = g_aiSwitchMask;
        CGRect_t sb = screenBounds();
        double W = sb.size.w, H = sb.size.h;
        double cx = W / 2.0, cy = H / 2.0 - 40.0;
        double rEnd = aiSwitchREnd();
        id_t layer = m0(mask, "layer");
        id_t shape = m0(m0(K("CAShapeLayer"), "alloc"), "init");
        id_t bpS = mRect(K("UIBezierPath"), "bezierPathWithRect:",
                         RECT(0, 0, W, H));
        id_t cS = mRectD(K("UIBezierPath"),
                         "bezierPathWithRoundedRect:cornerRadius:",
                         RECT(cx - 15, cy - 15, 30, 30), 15.0);
        id_t bpE = mRect(K("UIBezierPath"), "bezierPathWithRect:",
                         RECT(0, 0, W, H));
        id_t cE = mRectD(K("UIBezierPath"),
                         "bezierPathWithRoundedRect:cornerRadius:",
                         RECT(cx - rEnd, cy - rEnd, rEnd * 2, rEnd * 2),
                         rEnd);
        if (bpS && cS) v1(bpS, "appendPath:", cS);
        if (bpE && cE) v1(bpE, "appendPath:", cE);
        if (layer && shape && bpS && bpE) {
            vR(shape, "setFrame:", RECT(0, 0, W, H));
            v1(shape, "setFillRule:", ns("even-odd"));
            id_t black = m0(K("UIColor"), "blackColor");
            if (black) v1(shape, "setFillColor:", m0(black, "CGColor"));
            v1(shape, "setPath:", m0(bpE, "CGPath"));
            v1(layer, "setMask:", shape);
            id_t pa = basicAnim("path", m0(bpS, "CGPath"),
                                m0(bpE, "CGPath"), 0.85, 0.0, 0, 0);
            if (pa) { v1(pa, "setFillMode:", ns("both"));
                      vBool(pa, "setRemovedOnCompletion:", 0);
                      keepAnim(pa);
                      m2(shape, "addAnimation:forKey:", pa,
                         ns("ai.switch.reveal")); }
            id_t host = m0(mask, "superview");
            if (host) {
                id_t ring = m0(m0(K("CAShapeLayer"), "alloc"), "init");
                if (ring && cS && cE) {
                    vR(ring, "setFrame:", RECT(0, 0, W, H));
                    v1(ring, "setPath:", m0(cE, "CGPath"));
                    id_t clear = m0(K("UIColor"), "clearColor");
                    if (clear) v1(ring, "setFillColor:",
                                  m0(clear, "CGColor"));
                    v1(ring, "setStrokeColor:",
                       m0(rgbd(0.45, 0.75, 1.0, 0.55), "CGColor"));
                    mD(ring, "setLineWidth:", 2.0);
                    v1(m0(host, "layer"), "addSublayer:", ring);
                    id_t ra = basicAnim("path", m0(cS, "CGPath"),
                                        m0(cE, "CGPath"), 0.85, 0.0, 0, 0);
                    if (ra) { v1(ra, "setFillMode:", ns("both"));
                              vBool(ra, "setRemovedOnCompletion:", 0);
                              keepAnim(ra);
                              m2(ring, "addAnimation:forKey:", ra,
                                 ns("ai.switch.ring")); }
                    id_t rop = basicAnim("opacity", numd(1.0), numd(0.0),
                                         0.30, 0.55, 0, 0);
                    if (rop) { v1(rop, "setFillMode:", ns("both"));
                               vBool(rop, "setRemovedOnCompletion:", 0);
                               keepAnim(rop);
                               m2(ring, "addAnimation:forKey:", rop,
                                  ns("ai.switch.ringop")); }
                    ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                        ring, S("performSelector:withObject:afterDelay:"),
                        S("removeFromSuperlayer"), NULL, 0.90);
                }
            }
        }
        dbLater("doAiSwitchAnim:", mLong(K("NSNumber"), "numberWithInt:",
                                         gen * 10 + 2), 0.90);
    } else if (phase == 2) {
        v0(g_aiSwitchMask, "removeFromSuperview");
        v0(g_aiSwitchMask, "release");
        g_aiSwitchMask = NULL;
    }
}

/* ---------- 切换:左上角切换控件驱动新核心(六AI独立会话/网页) ---------- */
void daCoreSwitchTo(int idx);
static void aiSwitchTo(int idx) {
    if (idx < 0 || idx >= MX_AI_N) return;
    int was = aiCurIdx();
    mxClose(&g_aiPanel);
    if (idx == was) {
        aiUnreadClearIdx(idx);
        char t[120];
        snprintf(t, sizeof(t), "当前就是 %s", kMxAssistants[idx].name);
        dbNote(t);
        return;
    }
    if (g_dbWebVisible) aiWebClosePanel();
    dbDrawerReset();
    /* ai.db40 切回蒙版背景修回:根/主卡/堆叠底恢复主题实底,不留透明无背景 */
    dbDrawerBackdropEnsure(g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w,
                           g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h);
    if (g_dbDrawerBackdrop) vBool(g_dbDrawerBackdrop, "setHidden:", 0);
    if (g_rootView) v1(g_rootView, "setBackgroundColor:", ceSoft());
    if (g_musePage) v1(g_musePage, "setBackgroundColor:", ceSoft());
    aiVoiceStop();
    g_aiVoiceGen++;
    daCoreSwitchTo(idx);   /* 核心:保存草稿/换消息表/换网页/状态回写 */
    aiUnreadClearIdx(idx);
    aiChromeRefresh();
    dockAvatarSync(); /* 2.7 底栏头像同步 */
    aiSwitchMaskShow(idx);
    dbAvatarAnimRefresh();
    crumbLog("AI助手切换 %s -> %s", kMxAssistants[was].key,
             kMxAssistants[idx].key);
}
/* 点切换先弹窗确认(保留),确认后扩散圆蒙版提示 */
static int g_aiConfirmBusy;
static void aiConfirmSwitch(int idx) {
    if (idx < 0 || idx >= MX_AI_N || g_aiConfirmBusy) return;
    g_aiConfirmBusy = 1;
    if (idx == aiCurIdx()) { g_aiConfirmBusy = 0; aiSwitchTo(idx); return; }
    char title[120], body[420];
    snprintf(title, sizeof(title), "切换到 %s？", kMxAssistants[idx].name);
    snprintf(body, sizeof(body),
             "%s 用同一原生界面，历史/缓存/发送与%s互不串；"
             "正在回复的助手在后台继续。%s确认切换吗？",
             kMxAssistants[idx].name, kMxAssistants[aiCurIdx()].name,
             aiUnadaptedIdx(idx)
                 ? "该助手暂未适配，遇到问题及时反馈；需走 Network Hub 线路。"
                 : aiNeedsProxyIdx(idx)
                 ? "该助手需走 Network Hub 线路。"
                 : "该助手免代理。");
    g_dbDlgKeepKb = 1;   /* beta1切换确认:键盘开着保持/关着不自动弹 */
    dbDialogShow(title, body, "切换", "取消", 0, ^(int r) {
        g_aiConfirmBusy = 0;
        if (r) aiSwitchTo(idx);
    });
}
/* 冷启动恢复上次助手:核心挂载时已按保存的当前AI恢复,此处只刷铬件 */
/* ---------- 菜单扩展总分发 ---------- */
static void mxTickDispatch(int kind);
static int g_mxTickPending = 0, g_mxTickScheduled = 0;
static void onMenuExtrasTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int kind = obj && respondsTo(obj, "intValue")
        ? (int)mLL(obj, "intValue") : 0;
    /* build335 展开动画窗内异步 reload 合并延后到展开结束,
       不在 0.38s 展开中重建抢帧;点按同步 render 不走这里 */
    if (kind == 99) {
        g_mxTickScheduled = 0;
        if (ceExpandBusy()) {
            g_mxTickScheduled = 1;
            dbLater("doMenuExtrasTick:", mLong(K("NSNumber"), "numberWithInt:", 99), ceExpandRemain() + 0.02);
            return;
        }
        int pend = g_mxTickPending; g_mxTickPending = 0;
        for (int k = 2; k <= 13; k++)
            if (pend & (1 << k)) mxTickDispatch(k);
        return;
    }
    if ((kind == 2 || kind == 3 || kind == 4 || kind == 7 ||
         kind == 8 || kind == 10 || kind == 11 || kind == 12 ||
         kind == 13) && ceExpandBusy()) {
        g_mxTickPending |= (1 << kind);
        if (!g_mxTickScheduled) {
            g_mxTickScheduled = 1;
            dbLater("doMenuExtrasTick:", mLong(K("NSNumber"), "numberWithInt:", 99), ceExpandRemain() + 0.02);
        }
        return;
    }
    mxTickDispatch(kind);
}
static void mxTickDispatch(int kind) {
    if (kind == 2) dpImportDoneMain();
    else if (kind == 3) dpFillPreviewsInPlace();   /* 预览下到原地填图,不整页重建闪屏 */
    else if (kind == 4) { dlRender(); }   /* 网盘解析/下载状态刷新 */
    else if (kind == 7) { dpProgressTick(); }
    else if (kind == 10) { bgProcessMain(); }
    else if (kind == 11) { dlThumbFillMain(); }
    else if (kind == 12) { dpSrcImportDoneMain(); }   /* 远程搜索包导入收尾 */
    else if (kind == 13) { if (g_dpPanel.panel && g_dpView == 0) { g_dpAnimDir = 2; dpRender(); } } /* 搜索校验/动态/预览回主线程 */   /* 下载缩略图分批贴图 */   /* 后台下载收尾 */   /* 推荐下载进度同步详情按钮 */
    else if (kind == 8) { if (g_dpPanel.panel && g_dpView == 1) { g_dpAnimDir = 2; dpRender(); } }   /* 热榜拉到回主线程刷新轻升 */
    else if (kind == 5) { qpRender(); }
    else if (kind == 6) { aiRender(); }
    else if (kind == 9) { dbChatStatusRefresh(); } /* ai.db5 瞬时短词到期隐藏 */
    else if (kind >= 200 && kind < 200 + MX_AI_N) {
        aiVoiceSpeakLatest(kind - 200);   /* 开喇叭异步朗读最近一条 */
    }
}
static id_t mxDocPreviewVC(id_t self, SEL_T cmd, id_t ctl) {
    (void)self; (void)cmd; (void)ctl;
    return dbRootVC();
}
static int cutHandleTag(long tag);
static int clrHandleTag(long tag);
static int daLeftHandleTag(long tag);   /* 36b 左卡行分发 */
static int mxHandleTag(long tag) {
    if (tag >= 24840 && tag < 25060) return daLeftHandleTag(tag);
    if (tag == MX_TAG_SOUND) { aiVoiceToggle(); return 1; }   /* 右上角喇叭=自动朗读开关 */
    if (tag >= 24530 && tag <= 24541) { if (cutHandleTag(tag)) return 1; }
    if (tag >= 24542 && tag <= 24543) { if (clrHandleTag(tag)) return 1; }
    if (tag == MX_TAG_MENU_AI) { aiShow(); return 1; }
    if (tag == MX_TAG_MENU_DAILY) { dpShow(); return 1; }
    if (tag == MX_TAG_MENU_DL) { dlShow(); return 1; }
    if (tag == MX_TAG_MENU_QP) { qpShow(); return 1; }
    if (tag == MX_TAG_AI_CLOSE) { mxClose(&g_aiPanel); return 1; }
    if (tag >= MX_TAG_AI_ROW0 && tag < MX_TAG_AI_ROW0 + MX_AI_N) {
        aiConfirmSwitch((int)(tag - MX_TAG_AI_ROW0));
        return 1;
    }
    if (tag == MX_TAG_AIWEB_CLOSE) {
        aiWebClosePanel();   /* 关登录层停留当前助手,不切回上一个 */
        return 1;
    }
    if (tag == MX_TAG_AI_CLOUD) { aiCloudToggle(); return 1; }
    if (tag == MX_TAG_AI_VOICE) { aiVoiceToggle(); return 1; }
    if (tag == MX_TAG_DAILY_CLOSE) {
        dpWebTeardown(); dpChromeDiscard(); dpIvClear(); dpImpBtnSet(NULL);
        g_dpSubShown[0] = 0;
        g_dpView = 0; mxClose(&g_dpPanel); return 1; /* dp.crash */
    }
    if (tag == MX_TAG_DAILY_REFRESH) {
        if (g_dpView == 1) { g_dpAnimDir = 2; dpHotEnsure(1); dpRender(); }
        else if (g_dpView == 2 && g_dpWeb) v0(g_dpWeb, "reload");
        else dpRefreshPreviews();
        return 1;
    }
    if (tag == MX_TAG_DAILY_TABPACK) {
        if (g_dpView == 0) return 1;   /* 点已选段无动作,今日包在首行 */
        int wasWeb = (g_dpView == 2);
        g_dpView = 0; g_dpSel = -1; g_dpSrcSel = -1; g_dpAnimDir = -1;
        if (g_dpPanel.scroll) vPoint(g_dpPanel.scroll, "setContentOffset:", (CGPoint_t){0,0});
        dpRender();
        if (wasWeb) dpWebFadeOut();
        return 1;
    }
    if (tag == MX_TAG_DAILY_TABHOT) {
        if (g_dpView != 0) return 1;   /* 热闻已选(含详情)无动作 */
        g_dpView = 1; g_dpSel = -1; g_dpAnimDir = 1;
        if (g_dpPanel.scroll) vPoint(g_dpPanel.scroll, "setContentOffset:", (CGPoint_t){0,0});
        dpHotEnsure(0); dpRender();
        return 1;
    }
    if (tag == MX_TAG_DAILY_HOTBACK) {
        g_dpView = 1; g_dpAnimDir = -1; dpRender(); dpWebFadeOut();
        return 1;
    }
    if (tag == MX_TAG_DAILY_HOTRELOAD) {
        if (g_dpWeb) v0(g_dpWeb, "reload");
        return 1;
    }
    if (tag >= MX_TAG_DAILY_HOTROW0 &&
        tag < MX_TAG_DAILY_HOTROW0 + DP_HOT_N) {
        dpWebShow((int)(tag - MX_TAG_DAILY_HOTROW0));
        return 1;
    }
    if (tag == MX_TAG_DAILY_BACK) {
        g_dpSel = -1; g_dpSrcSel = -1; g_dpStatus[0] = 0; g_dpAnimDir = -1; dpRender(); return 1;
    }
    if (tag >= MX_TAG_DAILY_SRC_ROW0 && tag < MX_TAG_DAILY_SRC_ROW0 + DP_SRC_N) {
        g_dpSrcSel = (int)(tag - MX_TAG_DAILY_SRC_ROW0);
        g_dpSel = -1; g_dpStatus[0] = 0; g_dpAnimDir = 1; dpRender();
        dpSrcEnsurePreview(g_dpSrcSel);
        return 1;
    }
    if (tag >= MX_TAG_DAILY_DYN_ROW0 && tag < MX_TAG_DAILY_DYN_ROW0 + DP_DYN_MAX) {
        int di = (int)(tag - MX_TAG_DAILY_DYN_ROW0);
        if (di < g_dpDynN) {
            g_dpSrcSel = 1000 + di;
            g_dpSel = -1; g_dpStatus[0] = 0; g_dpAnimDir = 1; dpRender();
            dpSrcEnsurePreview(g_dpSrcSel);
        }
        return 1;
    }
    if (tag == MX_TAG_DAILY_SRC_IMPORT) { dpSrcStartImport(g_dpSrcSel); return 1; }
    if (tag == MX_TAG_DAILY_SRC_OPEN) { dpSrcOpenOrigin(g_dpSrcSel); return 1; }
    if (tag == MX_TAG_DAILY_IMPORT) { dpStartImport(g_dpSel); return 1; }
    if (tag == MX_TAG_DAILY_REDL) { dpRedownloadTap(g_dpSel); return 1; }
    if (tag == MX_TAG_DAILY_GITHUB) {
        if (g_dpSel >= 0 && g_dpSel < DP_N) {
            char url[400];
            if (kDpPacks[g_dpSel].kind == 1)
                snprintf(url, sizeof(url), "https://f-droid.org/packages/%s/",
                         kDpPacks[g_dpSel].apkPkg);
            else if (kDpPacks[g_dpSel].kind == 2)
                snprintf(url, sizeof(url), "%s", kDpPacks[g_dpSel].link);
            else
                snprintf(url, sizeof(url), "https://github.com/%s",
                         kDpPacks[g_dpSel].repo);
            openURLString(url);
        }
        return 1;
    }
    if (tag >= MX_TAG_DAILY_ROW0 && tag < MX_TAG_DAILY_ROW0 + DP_N) {
        int idx = (int)(tag - MX_TAG_DAILY_ROW0);
        g_dpSel = idx; g_dpStatus[0] = 0; g_dpAnimDir = 1; dpRender();
        dpEnsurePreviews(idx);
        return 1;
    }
    if (tag == MX_TAG_DL_CLOSE) { dlSelReset(); mxClose(&g_dlPanel); return 1; }
    if (tag == MX_TAG_DL_CLEAR) { dlClearFailed(); return 1; }
    if (tag == MX_TAG_DL_SEL_DELETE) { dlDeleteSelected(); return 1; }
    if (tag == MX_TAG_DL_DELETE_ALL) { dlDeleteAll(); return 1; }
    if (tag == MX_TAG_DL_SEL_CANCEL) { dlSelReset(); dlRender(); return 1; }
    if (tag == MX_TAG_DL_SEL_ALL) { dlSelAllToggle(); return 1; }
    if (tag == MX_TAG_DL_PAN_PARSE) { dlPanParseTap(); return 1; }
    if (tag == MX_TAG_DL_PAN_PASTE) { dlPanPasteTap(); return 1; }
    if (tag == MX_TAG_DL_PAN_CLEAR) { dlPanClearTap(); return 1; }
    if (tag == MX_TAG_DL_DIR_PICK) { dlDirPickTap(); return 1; }
    if (tag == MX_TAG_DL_DIR_RESET) { dlDirResetTap(); return 1; }
    if (tag == MX_TAG_DL_MORE340) { g_dlShown340 += 30; dlRender(); return 1; }
    if (tag >= MX_TAG_DL_CAT0 && tag < MX_TAG_DL_CAT0 + 5) {
        g_dlCat = (int)(tag - MX_TAG_DL_CAT0);
        g_dlShown340 = 30; /* build340 切分类分页窗复位 */
        dlRender();   /* 分类切换只重排已建列表,缩略图后台贴 */
        return 1;
    }
    if (tag >= MX_TAG_DL_ROW0 && tag < MX_TAG_DL_ROW0 + DL_LIST_MAX) {
        int idx = (int)(tag - MX_TAG_DL_ROW0);
        if (idx == g_dlLongSuppressIdx &&
            CACurrentMediaTime() < g_dlLongSuppressUntil) return 1;
        if (g_dlSelMode) dlSelToggle(idx);
        else if ((g_dlCat == 1 || g_dlCat == 2) &&
                 idx >= 0 && idx < g_dlItemN &&
                 g_dlItems[idx].exists && g_dlItems[idx].rec.file[0]) {
            /* 图片/视频格点开展开预览:现有预览界面与动画不变 */
            char path[MAX_PATH];
            dlFilePath(g_dlItems[idx].rec.file, path, sizeof(path));
            dlOpenFile(path, g_dlItems[idx].rec.file);
        }
        else dlRowMenu(idx);
        return 1;
    }
    if (tag == MX_TAG_QP_CLOSE) {
        g_qpEditIdx = -2; qpClosePanel();
        if (g_dbKbH <= 0) g_dbKbForModal = 0;
        return 1;
    }
    if (tag == MX_TAG_QP_ADD) {
        qpLoad();
        if (g_qpN >= QP_MAX) dbNote("快捷短语最多 60 条，先删一条再新增");
        else { qpMultiReset(); g_qpEditIdx = -1; qpRender(); }
        return 1;
    }
    if (tag == MX_TAG_QP_MULTI) {
        qpLoad();
        if (g_qpN <= 0) { dbNote("还没有快捷短语，先新增"); return 1; }
        if (g_qpMulti) qpMultiReset();
        else { g_qpMulti = 1; g_qpPickN = 0; }
        qpRender();
        crumbLog("快捷短语多选模式 on=%d", g_qpMulti);
        return 1;
    }
    if (tag == MX_TAG_QP_FILLM) { qpFillMulti(0); return 1; }
    if (tag == MX_TAG_QP_SENDM) { qpFillMulti(1); return 1; }
    if (tag == MX_TAG_QP_DELM) { qpDeleteMulti(); return 1; }
    if (tag == MX_TAG_QP_SAVE) { qpSaveEdit(); return 1; }
    if (tag == MX_TAG_QP_CANCEL) { g_qpEditIdx = -2; qpRender(); return 1; }
    if (tag >= MX_TAG_QP_FILL0 && tag < MX_TAG_QP_FILL0 + QP_MAX) {
        int qi = (int)(tag - MX_TAG_QP_FILL0);
        if (g_qpMulti) qpPickToggle(qi);   /* 多选点行只勾选不填入 */
        else qpFill(qi, 0);
        return 1;
    }
    if (tag >= MX_TAG_QP_SEND0 && tag < MX_TAG_QP_SEND0 + QP_MAX) {
        qpFill((int)(tag - MX_TAG_QP_SEND0), 1); return 1;
    }
    if (tag >= MX_TAG_QP_MORE0 && tag < MX_TAG_QP_MORE0 + QP_MAX) {
        qpMoreMenu((int)(tag - MX_TAG_QP_MORE0)); return 1;
    }
    return 0;
}

/* ---------- 线路管理(2026-12-26 03:03用户定名) ----------
   代理切换+订阅解析合并:订阅解析/节点列表测延迟/导出粘小火箭,
   只解析管理不建隧道,沿用 19-vpn 逻辑不冗余;发现页被锁住的
   订阅解析入口已删。适配统一展开界面同每日推荐/失效扫描。 */
static CtlCard g_vpnCtl;
static id_t g_vpnPanel, g_vpnCard;
static void vpnClosePanel(void) {
    if (!g_vpnPanel) return;
    vpnPersistFieldOnClose(); /* ai.db87 关面板保存订阅URL */
    id_t panel = g_vpnPanel, card = g_vpnCard;
    g_vpnPanel = NULL; g_vpnCard = NULL;
    g_vpnField = NULL; g_vpnStatus = NULL; g_vpnList = NULL;
    dismissKeyboard();
    { id_t ca = g_dbGenPopupAnchor340 ? g_dbGenPopupAnchor340
                                      : dbQuickToolAnchor(15);
      g_dbGenPopupAnchor340 = NULL;
      dismissModal(panel, card, ca); } /* build340 弹窗缩回右卡原行 */
    crumbLog("线路管理关闭 缩回面板/快捷栏按钮");
}
static void vpnShowPanelAnchor(id_t anchor) {
    if (g_vpnPanel) return;   /* 连点不叠面板 */
    if (!anchor) anchor = dbQuickToolAnchor(15);
    /* ai.db87 线路管理窗口拉高:主体高屏高72%上限720,动画同通用一致 */
    double vpnWantH = screenBounds().size.h * 0.72;
    if (vpnWantH > 720.0) vpnWantH = 720.0;
    if (vpnWantH < mxWantH()) vpnWantH = mxWantH();   /* 通用页内铺满 */
    if (!ctlConnectedCard(&g_vpnCtl, anchor, "Network Hub 线路", 24360, 24360, vpnWantH))
        return;
    g_vpnPanel = g_vpnCtl.mask; g_vpnCard = g_vpnCtl.card;
    dbGenPopupCard340(g_vpnPanel, g_vpnCard, &g_vpnCtl.cardW, &g_vpnCtl.bodyH); /* build340 弹窗 */
    double W = g_vpnCtl.cardW, cardH = g_vpnCtl.bodyH;
    newLabel(g_vpnCard, 20, 14, W - 96, 28, "Network Hub 线路", 17.5, 0.36, ceInk());
    id_t close = btnGhost("❌", RECT(W - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭线路管理"));
    newTap(close, "doMuse:", 24360);
    v1(g_vpnCard, "addSubview:", close);
    vpnBuildInto(g_vpnCard, W, cardH, 54.0);
    presentModal(g_vpnPanel, g_vpnCard, anchor);
    crumbLog("线路管理统一展开界面 面板第三行补满 quickAnchor=%d", g_vpnCtl.quickAnchor);
}

/* ---------- 抠图换背景(2026-12-26 03:06用户选120) ----------
   面板第四行第一个。选图Vision前景实例蒙版抠主体,背景透明/纯色/
   图片三选,保存相册/导出分享PNG。适配统一展开界面同其他工具:
   ctlConnectedCard同尺寸底边顶边圆角标题❌按钮动画。 */
#define CUT_TAG_CLOSE 24530
#define CUT_TAG_SRC   24531
#define CUT_TAG_BGIMG 24532
#define CUT_TAG_SAVE  24533
#define CUT_TAG_EXPORT 24534
#define CUT_TAG_TRANS 24535
#define CUT_TAG_COLOR0 24536   /* +idx(<6) */
static void dbOpenPhotoPickerEx(int mode, int limit, int dest);
extern void CFRelease(const void *cf);
static CtlCard g_cutCtl;
static id_t g_cutPanel, g_cutCard, g_cutPreview, g_cutStatus;
static id_t g_cutSrc, g_cutFg, g_cutBgImg, g_cutOut;
static int g_cutBgIdx = -1;   /* -1透明 -2背景图 0..5纯色 */
static volatile int g_cutGen, g_cutBusy;
static const double kCutBgRGB[6][3] = {
    {1,1,1}, {0.09,0.09,0.10}, {0.62,0.78,0.94},
    {0.98,0.78,0.85}, {0.68,0.90,0.80}, {0.99,0.90,0.66}};
static const char *kCutBgNames[6] = {"纯白","深空黑","奶蓝","樱粉","薄荷绿","奶油黄"};
static void cutSetImg(id_t *slot, id_t img) {
    if (*slot == img) return;
    if (img) v0(img, "retain");
    if (*slot) v0(*slot, "release");
    *slot = img;
}
static void cutStatus(const char *t) {
    if (g_cutStatus) v1(g_cutStatus, "setText:", ns(t ? t : ""));
}
static id_t cutNormalize(id_t img) {   /* 方向烘焙+限2048,防Vision吃横图 */
    if (!img) return NULL;
    CGSize_t is = sizeOf(img);
    if (is.w <= 0 || is.h <= 0) return NULL;
    double k = 2048.0 / (is.w > is.h ? is.w : is.h);
    if (k > 1.0) k = 1.0;
    double w = is.w * k, h = is.h * k;
    void *bctx = ceBitmapBegin((CGSize_t){w, h}, 0, 1.0);
    if (!bctx) return NULL;
    mRect(img, "drawInRect:", RECT(0, 0, w, h));
    return ceBitmapEnd(bctx, 1.0);
}
static id_t cutComposite(void) {
    if (!g_cutFg) return NULL;
    CGSize_t is = sizeOf(g_cutFg);
    if (is.w <= 0 || is.h <= 0) return NULL;
    void *bctx = ceBitmapBegin(is, 0, 1.0);
    if (!bctx) return NULL;
    if (g_cutBgIdx == -2 && g_cutBgImg) {
        CGSize_t bs = sizeOf(g_cutBgImg);
        double k = (is.w / bs.w) > (is.h / bs.h) ? (is.w / bs.w) : (is.h / bs.h);
        double dw = bs.w * k, dh = bs.h * k;
        mRect(g_cutBgImg, "drawInRect:",
              RECT((is.w - dw) / 2.0, (is.h - dh) / 2.0, dw, dh));
    } else if (g_cutBgIdx >= 0 && g_cutBgIdx < 6) {
        const double *c = kCutBgRGB[g_cutBgIdx];
        id_t bg = rgbd(c[0], c[1], c[2], 1.0);
        if (bg && respondsTo(bg, "setFill")) v0(bg, "setFill");
        id_t rect = mRect(K("UIBezierPath"), "bezierPathWithRect:",
                          RECT(0, 0, is.w, is.h));
        if (rect) v0(rect, "fill");
    }
    mRect(g_cutFg, "drawInRect:", RECT(0, 0, is.w, is.h));
    return ceBitmapEnd(bctx, 1.0);
}
static void cutRefresh(const char *note) {
    id_t out = cutComposite();
    cutSetImg(&g_cutOut, out);
    if (g_cutPreview) {
        v1(g_cutPreview, "setImage:", g_cutOut ? g_cutOut : g_cutSrc);
        v1(g_cutPreview, "setBackgroundColor:",
           g_cutBgIdx >= 0 && g_cutBgIdx < 6
               ? rgbd(kCutBgRGB[g_cutBgIdx][0], kCutBgRGB[g_cutBgIdx][1],
                      kCutBgRGB[g_cutBgIdx][2], 1.0)
               : ceTint());
    }
    if (note) cutStatus(note);
}
static void cutRunVision(id_t src, int gen) {
    dlopen("/System/Library/Frameworks/Vision.framework/Vision", RTLD_NOW_LAZY);
    dlopen("/System/Library/Frameworks/CoreImage.framework/CoreImage", RTLD_NOW_LAZY);
    id_t reqCls = K("VNGenerateForegroundInstanceMaskRequest");
    id_t handlerCls = K("VNImageRequestHandler");
    void *cg = src && respondsTo(src, "CGImage") ? (void *)m0(src, "CGImage") : NULL;
    id_t fg = NULL;
    if (reqCls && handlerCls && cg) {
        id_t req = m0(m0(reqCls, "alloc"), "init");
        id_t handler = m0(handlerCls, "alloc");
        handler = m2(handler, "initWithCGImage:options:",
                     (id_t)cg, m0(K("NSDictionary"), "dictionary"));
        id_t reqs = m0(K("NSMutableArray"), "array");
        if (req) v1(reqs, "addObject:", req);
        int ok = 0;
        if (handler && respondsTo(handler, "performRequests:error:"))
            ok = ((int (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
                     handler, S("performRequests:error:"), reqs, NULL);
        id_t results = ok && req && respondsTo(req, "results")
                       ? m0(req, "results") : NULL;
        id_t obs = results && countOf(results) ? atIndex(results, 0) : NULL;
        id_t all = obs && respondsTo(obs, "allInstances")
                   ? m0(obs, "allInstances") : NULL;
        if (obs && all && handler &&
            respondsTo(obs, "generateMaskedImageOfInstances:fromRequestHandler:croppedToInstancesExtent:error:")) {
            void *pb = ((void *(*)(id_t, SEL_T, id_t, id_t, int, void *))objc_msgSend)(
                obs, S("generateMaskedImageOfInstances:fromRequestHandler:croppedToInstancesExtent:error:"),
                all, handler, 0, NULL);
            if (pb) {
                id_t ci = m1(K("CIImage"), "imageWithCVPixelBuffer:", (id_t)pb);
                id_t ctx = m0(K("CIContext"), "context");
                if (ci && ctx && respondsTo(ctx, "createCGImage:fromRect:")) {
                    CGRect_t ext = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(ci, S("extent"));
                    void *outCg = ((void *(*)(id_t, SEL_T, id_t, CGRect_t))objc_msgSend)(
                        ctx, S("createCGImage:fromRect:"), ci, ext);
                    if (outCg) {
                        fg = m1(K("UIImage"), "imageWithCGImage:", (id_t)outCg);
                        CGImageRelease(outCg);
                    }
                }
                CFRelease(pb);
            }
        }
    }
    if (fg) v0(fg, "retain");
    void (^done)(void) = ^(void) {
        g_cutBusy = 0;
        if (gen != g_cutGen) { if (fg) v0(fg, "release"); return; }
        if (fg) {
            cutSetImg(&g_cutFg, fg); v0(fg, "release");
            cutRefresh("抠好了 · 选背景色或背景图，再保存/导出");
            crumbLog("抠图换背景 Vision抠主体成功");
        } else {
            if (!reqCls) { /* legacy.cutout:VNGenerateForegroundInstanceMaskRequest 是 iOS17+,旧系统明说 */
                cutStatus("抠图需 iOS 17 以上 · 当前系统不支持");
                showNotice("抠图不支持", "主体抠图需要 iOS 17 以上系统，当前系统用不了这一项，其他功能照常。", 2);
            } else {
                cutStatus("没抠出主体 · 换一张主体清楚的图再试");
                showNotice("没抠出主体", "这张图没识别到前景主体，换一张主体清楚的图再试。", 2);
            }
            crumbLog("抠图换背景 Vision无主体/不可用");
        }
    };
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (mq) ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                mq, S("addOperationWithBlock:"), _Block_copy(done));
    else done();
}
static void cutPickedURL(id_t url, int dest) {
    const char *p = url ? utf8(m0(url, "path")) : NULL;
    id_t raw = p ? m1(K("UIImage"), "imageWithContentsOfFile:", ns(p)) : NULL;
    id_t img = cutNormalize(raw);
    if (!img) { showNotice("图片读不出来", "换一张图再试。", 2); return; }
    if (dest == 7) {   /* 背景图 */
        cutSetImg(&g_cutBgImg, img); g_cutBgIdx = -2;
        cutRefresh(g_cutFg ? "已换背景图 · 可保存/导出" : "背景图已选 · 再选要抠的图");
        crumbLog("抠图换背景 背景图已选");
        return;
    }
    cutSetImg(&g_cutSrc, img);
    cutSetImg(&g_cutFg, NULL); cutSetImg(&g_cutOut, NULL);
    if (g_cutPreview) v1(g_cutPreview, "setImage:", img);
    cutStatus("正在抠主体…");
    g_cutBusy = 1;
    int gen = ++g_cutGen;
    v0(img, "retain");
    id_t queue = m0(m0(K("NSOperationQueue"), "alloc"), "init");
    void (^work)(void) = ^(void) { cutRunVision(img, gen); v0(img, "release"); };
    if (queue && respondsTo(queue, "addOperationWithBlock:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            queue, S("addOperationWithBlock:"), _Block_copy(work));
    else work();
}
static void cutClosePanel(void) {
    if (!g_cutPanel) return;
    g_cutGen++; g_cutBusy = 0;
    id_t panel = g_cutPanel, card = g_cutCard;
    g_cutPanel = NULL; g_cutCard = NULL; g_cutPreview = NULL; g_cutStatus = NULL;
    { id_t ca = g_dbGenPopupAnchor340 ? g_dbGenPopupAnchor340
                                      : dbQuickToolAnchor(16);
      g_dbGenPopupAnchor340 = NULL;
      dismissModal(panel, card, ca); } /* build340 弹窗缩回右卡原行 */
    crumbLog("抠图换背景关闭 缩回面板/快捷栏按钮");
}
static int cutHandleTag(long tag) {
    if (tag == CUT_TAG_CLOSE) { cutClosePanel(); return 1; }
    if (tag == CUT_TAG_SRC) { dbOpenPhotoPickerEx(1, 1, 6); return 1; }
    if (tag == CUT_TAG_BGIMG) { dbOpenPhotoPickerEx(1, 1, 7); return 1; }
    if (tag == CUT_TAG_TRANS) {
        g_cutBgIdx = -1; cutRefresh("透明背景 · 保存为 PNG 保留透明"); return 1;
    }
    if (tag >= CUT_TAG_COLOR0 && tag < CUT_TAG_COLOR0 + 6) {
        g_cutBgIdx = (int)(tag - CUT_TAG_COLOR0);
        char t[80]; snprintf(t, sizeof(t), "背景：%s · 可保存/导出", kCutBgNames[g_cutBgIdx]);
        cutRefresh(t); return 1;
    }
    if (tag == CUT_TAG_SAVE) {
        if (!g_cutOut) { showNotice("还没有结果", "先选图抠主体，再保存。", 2); return 1; }
        discSaveToAlbum(g_cutOut); return 1;
    }
    if (tag == CUT_TAG_EXPORT) {
        if (!g_cutOut) { showNotice("还没有结果", "先选图抠主体，再导出。", 2); return 1; }
        id_t data = UIImagePNGRepresentation(g_cutOut);
        if (!data) { showNotice("导出失败", "图片编码失败，再试一次。", 0); return 1; }
        if (!g_exportsDir[0]) snprintf(g_exportsDir, sizeof(g_exportsDir), "%s/Documents/exports", g_root);
        mkdir(g_exportsDir, 0755);
        char path[MAX_PATH];
        snprintf(path, sizeof(path), "%s/cutout-%ld.png", g_exportsDir,
                 (long)(dbNow() * 1000.0) % 100000000L);
        if (!m2(data, "writeToFile:atomically:", ns(path), (id_t)1)) {
            showNotice("导出失败", "文件写不进去，再试一次。", 0); return 1;
        }
        id_t p = ns(path); discSharePaths(&p, 1);
        crumbLog("抠图换背景 导出PNG分享");
        return 1;
    }
    return 0;
}
static void cutShowPanelAnchor(id_t anchor) {
    if (g_cutPanel) return;
    if (!anchor) anchor = dbQuickToolAnchor(16);
    if (!ctlConnectedCard(&g_cutCtl, anchor, "抠图换背景", CUT_TAG_CLOSE,
                          CUT_TAG_CLOSE, mxWantH())) return;
    g_cutPanel = g_cutCtl.mask; g_cutCard = g_cutCtl.card;
    dbGenPopupCard340(g_cutPanel, g_cutCard, &g_cutCtl.cardW, &g_cutCtl.bodyH); /* build340 弹窗 */
    double W = g_cutCtl.cardW, bh = g_cutCtl.bodyH;
    newLabel(g_cutCard, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, W - 96, 28,
             "抠图换背景", CE_TOOL_TITLE_FS, 0.36, ceInk());
    id_t close = btnGhost("❌", RECT(W - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭抠图换背景"));
    newTap(close, "doMuse:", CUT_TAG_CLOSE);
    v1(g_cutCard, "addSubview:", close);
    g_cutStatus = newLabel(g_cutCard, 20, 42, W - 40, 20,
                           g_cutFg ? "抠好了 · 选背景再保存/导出" : "选一张图，自动抠主体换背景",
                           12.5, 0.06, ceMuted());
    double prevY = 68.0, prevH = bh - prevY - 154.0;   /* build335 末行钮底 inset14 */
    if (prevH < 160.0) prevH = 160.0;
    g_cutPreview = initFrame(C("UIImageView"), RECT(14, prevY, W - 28, prevH));
    v1Long(g_cutPreview, "setContentMode:", 1);   /* aspectFit */
    vBool(g_cutPreview, "setClipsToBounds:", 1);
    roundView(g_cutPreview, 22.0);
    v1(g_cutCard, "addSubview:", g_cutPreview);
    double y = prevY + prevH + 12.0;
    double bw = (W - 28.0 - 8.0) / 2.0;   /* build335 同心 inset14 */
    id_t b1 = btnPrimary("选图抠主体", RECT(14, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(b1, "doMuse:", CUT_TAG_SRC); v1(g_cutCard, "addSubview:", b1);
    id_t b2 = btnGhost("选背景图", RECT(14 + bw + 8, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(b2, "doMuse:", CUT_TAG_BGIMG); v1(g_cutCard, "addSubview:", b2);
    y += CE_BTN_H + 10.0;
    double sw = (W - 28.0 - 6.0 * 8.0) / 7.0;
    id_t tb = btnGhost("透明", RECT(14, y, sw, CE_BTN_H), 12.5);
    newTap(tb, "doMuse:", CUT_TAG_TRANS); v1(g_cutCard, "addSubview:", tb);
    for (int i = 0; i < 6; i++) {
        id_t cb = btnGhost(kCutBgNames[i],
                           RECT(14 + (sw + 8.0) * (i + 1), y, sw, CE_BTN_H), 12.5);
        newTap(cb, "doMuse:", CUT_TAG_COLOR0 + i);
        v1(g_cutCard, "addSubview:", cb);
    }
    y += CE_BTN_H + 10.0;
    id_t s1 = btnPrimary("保存到相册", RECT(14, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(s1, "doMuse:", CUT_TAG_SAVE); v1(g_cutCard, "addSubview:", s1);
    id_t s2 = btnGhost("导出分享", RECT(14 + bw + 8, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(s2, "doMuse:", CUT_TAG_EXPORT); v1(g_cutCard, "addSubview:", s2);
    cutRefresh(NULL);
    presentModal(g_cutPanel, g_cutCard, anchor);
    crumbLog("抠图换背景统一展开界面 面板第四行第一个 quickAnchor=%d", g_cutCtl.quickAnchor);
}

/* ---------- 清空编辑(2026-12-26 03:11用户:再加一个清空消息编辑内容) ----------
   一键清输入框文字+附件托盘+草稿,适配统一展开界面/按钮:
   同 ctlConnectedCard 卡尺寸底边圆角动画,标题/❌/按钮统一令牌。
   面板第四行第二个(下标17),可长按勾选进快捷栏。 */
#define CLR_TAG_CLOSE 24542
#define CLR_TAG_CLEAR 24543
static CtlCard g_clrCtl;
static id_t g_clrPanel, g_clrCard, g_clrStatus, g_clrBtn;
static void clrStatusRefresh(void) {
    const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
    long chars = t ? (long)strlen(t) : 0;
    char buf[160];
    if (chars > 0 || g_dbTrayN > 0 || g_dbDraftText)
        snprintf(buf, sizeof(buf), "当前编辑：文字 %ld 字节 · 附件 %d 个%s",
                 chars, g_dbTrayN, g_dbDraftText ? " · 有草稿" : "");
    else snprintf(buf, sizeof(buf), "当前编辑是空的，没有可清空的内容");
    if (g_clrStatus) v1(g_clrStatus, "setText:", ns(buf));
    if (g_clrBtn) mD(g_clrBtn, "setAlpha:",
                     (chars > 0 || g_dbTrayN > 0 || g_dbDraftText) ? 1.0 : 0.45);
}
static void clrClosePanel(void) {
    if (!g_clrPanel) return;
    id_t panel = g_clrPanel, card = g_clrCard;
    g_clrPanel = NULL; g_clrCard = NULL; g_clrStatus = NULL; g_clrBtn = NULL;
    dismissModal(panel, card, dbQuickToolAnchor(17));
    crumbLog("清空编辑关闭 缩回面板/快捷栏按钮");
}
static int clrHandleTag(long tag) {
    if (tag == CLR_TAG_CLOSE) { clrClosePanel(); return 1; }
    if (tag == CLR_TAG_CLEAR) {
        const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
        int had = (t && t[0]) || g_dbTrayN > 0 || g_dbDraftText != NULL;
        int trayN = g_dbTrayN;
        g_dbTrayN = 0; g_dbTrayFailed = 0;
        dbTrayRefresh();
        if (g_dbInput) { v1(g_dbInput, "setText:", ns(""));
            vPoint(g_dbInput, "setContentOffset:", (CGPoint_t){0, 0}); }
        dbDraftClear();
        g_dbInputExtra = 0;
        dbInputRefresh(); dbChatLayout(); dbSendBtnRefresh();
        clrStatusRefresh();
        dbNote(had ? "已清空编辑内容" : "编辑内容本来就是空的");
        crumbLog("清空编辑 一键清输入框文字+附件托盘+草稿 had=%d tray=%d", had, trayN);
        return 1;
    }
    return 0;
}
static void clrShowPanelAnchor(id_t anchor) {
    if (g_clrPanel) return;
    if (!anchor) anchor = dbQuickToolAnchor(17);
    if (!ctlConnectedCard(&g_clrCtl, anchor, "清空编辑", CLR_TAG_CLOSE,
                          CLR_TAG_CLOSE, mxWantH())) return;
    g_clrPanel = g_clrCtl.mask; g_clrCard = g_clrCtl.card;
    double W = g_clrCtl.cardW, bh = g_clrCtl.bodyH;
    newLabel(g_clrCard, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, W - 96, 28,
             "清空编辑", CE_TOOL_TITLE_FS, 0.36, ceInk());
    id_t close = btnGhost("❌", RECT(W - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭清空编辑"));
    newTap(close, "doMuse:", CLR_TAG_CLOSE);
    v1(g_clrCard, "addSubview:", close);
    g_clrStatus = newLabel(g_clrCard, 20, 56, W - 40, 44,
                           "", 14, 0.06, ceMuted());
    newLabel(g_clrCard, 20, 108, W - 40, 44,
             "点下面按钮，一键清掉输入框文字和附件托盘里的全部附件。已发送的消息不受影响。",
             13, 0.06, ceMuted());
    double bw = (W - 28.0 - 8.0) / 2.0;   /* build335 同心 inset14 */
    double y = bh - CE_BTN_H - 14.0;
    g_clrBtn = btnPrimary("清空编辑", RECT(14, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(g_clrBtn, "doMuse:", CLR_TAG_CLEAR);
    v1(g_clrCard, "addSubview:", g_clrBtn);
    id_t cancel = btnGhost("取消", RECT(14 + bw + 8, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(cancel, "doMuse:", CLR_TAG_CLOSE);
    v1(g_clrCard, "addSubview:", cancel);
    clrStatusRefresh();
    presentModal(g_clrPanel, g_clrCard, anchor);
    crumbLog("清空编辑统一展开界面 面板第四行第二个 quickAnchor=%d", g_clrCtl.quickAnchor);
}

/* build335 展开自适应避让:键盘升降/快捷栏行高变/横竖屏/安全区变时
   重算展开卡 frame——顶不压头像胶囊、底不压快捷栏/输入栏、宽封顶
   居中(通用内同心 W-8),圆角数值不动;与键盘同 duration 同拍。
   签名(W/H/键盘/快捷栏顶)不变不重算,布局每轮调用不抖。 */
static void dbToolAdaptOne(CtlCard *ctl, id_t card, MxPanel *p,
                           double wantH, int avatarYield, double dur) {
    if (!ctl || !card || !m0(card, "superview")) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double top, bottom, x, w;
    if (g_dbGenHostOn) {
        top = ceGenListTop(H) - 8.0; bottom = H - 122.0;
        x = 4.0; w = W - 8.0;
    } else {
        top = ceHeaderTitleY(H) + (avatarYield ? 60.0 : 134.0);
        double quickTop = H - 232.0;
        if (g_dbQuickBar && m0(g_dbQuickBar, "window")) {
            CGRect_t qf = frameOf(g_dbQuickBar);
            CGRect_t qr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                g_dbQuickBar, S("convertRect:toView:"),
                RECT(0, 0, qf.size.w, qf.size.h), m0(g_dbQuickBar, "window"));
            if (qr.size.h > 0) quickTop = qr.origin.y;
        }
        if (g_dbSheetQuickLifted && g_dbSheetQuickLiftY > 0 &&
            g_dbSheetQuickLiftY < quickTop)
            quickTop = g_dbSheetQuickLiftY;
        bottom = quickTop - 16.0;
        w = W - 24.0; if (w > 560.0) w = 560.0;
        x = (W - w) / 2.0;
    }
    double space = bottom - top;
    if (space < 120.0) space = 120.0;
    double bodyH = wantH > 0 ? wantH : ctlBodyH();
    if (bodyH > space) bodyH = space;
    double y = bottom - bodyH;
    if (y < top) y = top;
    int widthChanged = fabs(w - ctl->cardW) > 1.0;
    ctl->cardW = w;
    double fullH = ctlCoverCardH(ctl->quickAnchor, bodyH, ctl->coverDy,
                                 ctl->anchorDy, ctl->anchorH, w,
                                 ctl->px0, ctl->anchorW);
    CGRect_t nf = RECT(x, bottom - fullH, w, fullH);
    (void)y;
    CGRect_t cf = frameOf(card);
    if (fabs(cf.origin.x - nf.origin.x) < 0.5 &&
        fabs(cf.origin.y - nf.origin.y) < 0.5 &&
        fabs(cf.size.w - w) < 0.5 && fabs(cf.size.h - fullH) < 0.5 &&
        !widthChanged)
        return;
    if (dur > 0.01) {
        /* 与键盘同 duration 同拍:position+bounds 两条 basicAnim 单起点 */
        id_t layer = m0(card, "layer");
        ceAnimPinBegin();
        if (layer && respondsTo(layer, "addAnimation:forKey:")) {
            CGPoint_t fp = {cf.origin.x + cf.size.w / 2.0,
                            cf.origin.y + cf.size.h / 2.0};
            CGPoint_t tp = {nf.origin.x + nf.size.w / 2.0,
                            nf.origin.y + nf.size.h / 2.0};
            id_t pa = basicAnim("position", valPoint(fp), valPoint(tp),
                                dur, 0, 0, 0);
            if (pa) m2(layer, "addAnimation:forKey:", pa, ns("af.pos"));
            id_t sa = basicAnim("bounds.size",
                                valSize((CGSize_t){cf.size.w, cf.size.h}),
                                valSize((CGSize_t){nf.size.w, nf.size.h}),
                                dur, 0, 0, 0);
            if (sa) m2(layer, "addAnimation:forKey:", sa, ns("af.bnd"));
        }
        ceAnimPinEnd();
        vR(card, "setFrame:", nf);
    } else vR(card, "setFrame:", nf);
    ctlShapeApply(ctl, card, bodyH);   /* 形状/尖随新高,底边锚定 */
    if (p) {
        p->cardW = w; p->cardH = bodyH; p->contentW = w - 16.0;
        if (p->scroll)
            vR(p->scroll, "setFrame:",
               RECT(8, frameOf(p->scroll).origin.y, w - 16.0,
                    bodyH - frameOf(p->scroll).origin.y - 14.0));
        if (p == &g_qpPanel && g_qpFootBar)
            vR(g_qpFootBar, "setFrame:", RECT(12, bodyH - 54.0, w - 24.0, 48));
    }
    if (widthChanged) {   /* 宽变内容按新宽重排,同心 inset 不变 */
        if (p == &g_dpPanel) dpRender();
        else if (p == &g_dlPanel) dlRender();
        else if (p == &g_aiPanel) aiRender();
        else if (p == &g_qpPanel) qpRender();
    }
}
static void dbToolAdaptiveLayout(void) {
    static double lastW = 0, lastH = 0, lastKb = -1, lastQuick = 0;
    CGRect_t sb = screenBounds();
    double quickTop = g_dbQuickBar ? frameOf(g_dbQuickBar).origin.y : 0;
    if (fabs(sb.size.w - lastW) < 0.5 && fabs(sb.size.h - lastH) < 0.5 &&
        fabs(g_dbKbH - lastKb) < 0.5 && fabs(quickTop - lastQuick) < 0.5)
        return;
    lastW = sb.size.w; lastH = sb.size.h;
    lastKb = g_dbKbH; lastQuick = quickTop;
    double dur = g_dbToolAdaptDur; g_dbToolAdaptDur = 0.0;
    if (g_dpPanel.panel)
        dbToolAdaptOne(&g_dpPanel.ctl, g_dpPanel.card, &g_dpPanel,
                       g_dbGenHostOn ? mxWantH() : ctlBodyH(), 0, dur);
    if (g_dlPanel.panel)
        dbToolAdaptOne(&g_dlPanel.ctl, g_dlPanel.card, &g_dlPanel,
                       g_dbGenHostOn ? mxWantH() : ctlBodyH(), 0, dur);
    if (g_aiPanel.panel)
        dbToolAdaptOne(&g_aiPanel.ctl, g_aiPanel.card, &g_aiPanel,
                       g_aiPanel.cardH, 1, dur);
    if (g_qpPanel.panel)
        dbToolAdaptOne(&g_qpCtl, g_qpPanel.card, &g_qpPanel,
                       g_qpBodyH, 0, dur);
    if (g_vpnPanel) {
        double vh = sb.size.h * 0.72; if (vh > 720.0) vh = 720.0;
        if (g_dbGenHostOn && vh < mxWantH()) vh = mxWantH();
        dbToolAdaptOne(&g_vpnCtl, g_vpnCard, NULL, vh, 0, dur);
    }
    if (g_cutPanel)
        dbToolAdaptOne(&g_cutCtl, g_cutCard, NULL, mxWantH(), 0, dur);
    if (g_clrPanel)
        dbToolAdaptOne(&g_clrCtl, g_clrCard, NULL, mxWantH(), 0, dur);
}
