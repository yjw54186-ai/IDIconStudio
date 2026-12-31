/* ================= 深色主题 theme.dark (2026-12-26) =================
   口径:全软件跟随 iOS 深色;设置三选 跟随系统/深色/浅色 持久化
   (2.7 主界面 webui 落盘,原生侧只读档)。实现:UIWindow.
   overrideUserInterfaceStyle(0跟随/1浅/2深)驱动 trait,语义色全部
   走 UIColor 动态色(colorWithDynamicProvider:)——已建界面切主题
   自动变色不重建;玻璃材质由系统按 trait 自行变暗。
   2.7 B4:旧全树重染/扫换/分帧调度已删,只留动态色、色板、UD 键、
   代次与根底色;CGColor 冻结层渐变色表 ceThemeGradColors 保留供
   建层时取色。ceWhite 保留字面白:只用于蓝/红实心上的白字与装饰
   高光,禁止作卡底。 */
#define CE_THEME_KEY "ce.theme.mode"   /* NSUserDefaults:0跟随 1浅色 2深色 */
static int g_ceThemeMode = -1;         /* -1未读 */
static id_t g_ceThemeRowSub;           /* theme.settings 我的页外观主题行副标题(36捕获,20同步) */
static id_t g_ceThemeRowBtn;           /* theme.settings 行整行按钮(无障碍标签同步) */
static void ceRedThemeRefresh255(void); /* build255 红圈输入栏+dock跟主题(36实现) */
/* 主题代次:明暗/主题色变化 bump,烘色签名(32/36/36b)据此失效重跑 */
static int g_ceThemeGen297 = 1;
static int ceThemeBumpGen297(void) { return ++g_ceThemeGen297; }
static void dbShowWeb(int on, int automatic); /* 36b实现:主题弹窗前收浏览器层 */
static int g_dbWebVisible; /* 36b网页层可见态(前置声明供20主题弹窗判) */
/* build272 整体瘦+等比适配:以402pt宽为基准,窄屏等比收细,宽屏微放大封顶;
   输入栏/圆钮/快捷胶囊/顶部胶囊同比例,不各瘦各的 */
static double ceSlimScale272(double W) {
    if (W < 200.0) W = 402.0;
    double s = W / 402.0;
    if (s < 0.90) s = 0.90;
    if (s > 1.04) s = 1.04;
    return s;
}
static id_t ceRawColor(double r, double g, double b, double a) {
    return ((id_t(*)(id_t, SEL_T, double, double, double, double))objc_msgSend)(
        K("UIColor"), S("colorWithRed:green:blue:alpha:"), r, g, b, a);
}
static int ceThemeMode(void) {
    if (g_ceThemeMode < 0) {
        g_ceThemeMode = 0;
        id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
        if (ud && respondsTo(ud, "integerForKey:")) {
            long v = ((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
                ud, S("integerForKey:"), ns(CE_THEME_KEY));
            if (v == 1 || v == 2) g_ceThemeMode = (int)v;
        }
    }
    return g_ceThemeMode;
}
/* 当前生效是否深色:强制模式直接定;跟随读窗口 trait,无窗口读系统 trait */
static int ceThemeColorIdx(void);
static long ceEffectiveStyle387(void){ return (long)ceThemeMode(); } /* 2.7 */ /* build387 涂鸦恒浅色落窗trait */
static volatile int g_ceThemeDarkCache = -1;
static int ceThemeIsDark(void) {
    /* 2.7 涂鸦恒浅已删 */
    int mode = ceThemeMode();
    if (mode == 2) { g_ceThemeDarkCache = 1; return 1; }
    if (mode == 1) { g_ceThemeDarkCache = 0; return 0; }
    if (!pthread_main_np()) {   /* 后台只读缓存,不遍历 UIKit scene */
        int cached = g_ceThemeDarkCache;
        return cached >= 0 ? cached : 0;
    }
    id_t w = ceKeyWindow();
    id_t tc = (w && respondsTo(w, "traitCollection")) ? m0(w, "traitCollection") : NULL;
    if (!tc && respondsTo(K("UITraitCollection"), "currentTraitCollection"))
        tc = m0(K("UITraitCollection"), "currentTraitCollection");
    int dark = (tc && respondsTo(tc, "userInterfaceStyle") &&
            mLL(tc, "userInterfaceStyle") == 2) ? 1 : 0;
    g_ceThemeDarkCache = dark;
    return dark;
}

/* ---------- 图标图片深色压暗 theme.darkicon (19:28用户定) ----------
   深色下搜索图标/手动导入图标图片变深:图标位 UIImageView(20-96pt
   近方形)盖一层黑 alpha0.26 遮罩,白底图标不再刺眼;浅色自动摘除。
   setImage: 钩子管后建/复用图标,扫换管已建图标与圆角同步。
   大图(预览/背景/聊天图)不压,只压图标位。 */
#define CE_THEME_DIM_TAG 987010L
static void ceThemeDimIcon(id_t iv) {
    if (iv && respondsTo(iv, "tag")) { long tg280 = ((long (*)(id_t, SEL_T))objc_msgSend)(iv, S("tag"));
        if (tg280 >= 987279L && tg280 <= 987282L) return; } /* build280 背景图不压暗不清opaque */
    /* theme.nomask 图标去背景遮罩防黑矩形 theme.perf setImage钩子高频:不再盖压暗层,清旧罩+透明底 */
    if (!iv || !isKindOf(iv, "UIImageView")) return;
    /* 只摘直接子视图里的旧罩:viewWithTag 递归会误摘后代同 tag 视图 */
    id_t subs0 = respondsTo(iv, "subviews") ? m0(iv, "subviews") : NULL;
    unsigned long sn0 = subs0 ? countOf(subs0) : 0;
    for (unsigned long i = 0; i < sn0; i++) {
        id_t ov = atIndex(subs0, i);
        if (ov && respondsTo(ov, "tag") &&
            ((long (*)(id_t, SEL_T))objc_msgSend)(ov, S("tag")) == CE_THEME_DIM_TAG)
            v0(ov, "removeFromSuperview");
    }
    if (respondsTo(iv, "setBackgroundColor:"))
        v1(iv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(iv, "setOpaque:", 0);
}
static void *g_ceThemeSetImageOrig;
static void ceThemeSetImage(id_t self, SEL_T cmd, id_t img) {
    if (g_ceThemeSetImageOrig)
        ((void (*)(id_t, SEL_T, id_t))g_ceThemeSetImageOrig)(self, cmd, img);
    if (pthread_main_np()) ceThemeDimIcon(self);   /* theme.darkicon 后建图标即时压暗 */
}
static int g_ceThemeDimInstalled;
static void ceThemeInstallImageDim(void) {
    if (g_ceThemeDimInstalled) return;
    void *cls = C("UIImageView");
    void *m = cls ? class_getInstanceMethod(cls, S("setImage:")) : NULL;
    if (!m) return;
    void *orig = method_getImplementation(m);
    if (!orig || orig == (void *)ceThemeSetImage) return;
    g_ceThemeSetImageOrig = orig;
    class_replaceMethod(cls, S("setImage:"), (void *)ceThemeSetImage, "v24@0:8@16");
    g_ceThemeDimInstalled = 1;
}

static id_t ceDynA(double,double,double,double,double,double,double,double); /* build253 前置声明 */
static id_t ceSoft(void); /* build401 窗底=主题派生页底 */
static id_t ceSplashBGColor(void); /* build425 17实现:启动主题底 */
static void ceThemeApplyToWindow(id_t win) {
    ceThemeInstallImageDim();   /* theme.darkicon */
    /* build253 切主题白屏:目标底色先于trait落窗,首帧不露白;
       跟随系统时IsDark读旧trait,底色用动态色自动跟随 */
    if (win && respondsTo(win, "setBackgroundColor:"))
        v1(win, "setBackgroundColor:", ceSplashBGColor()); /* build425 窗底=开屏主题底首帧不露奶油 */
    if (win && respondsTo(win, "setOverrideUserInterfaceStyle:"))
        v1Long(win, "setOverrideUserInterfaceStyle:", ceEffectiveStyle387()); /* build387 */
}
static void ceThemeApplyAll(void) {
    ceForEachWindow(^(id_t w, void *ctx) { (void)ctx; ceThemeApplyToWindow(w); }, NULL);
}
/* 动态色:provider 按 trait 出浅/深两套,系统在 trait 变化时自动重解析 */
static id_t ceDynA(double lr, double lg, double lb, double la,
                   double dr, double dg, double db, double da) {
    id_t cls = K("UIColor");
    if (cls && respondsTo(cls, "colorWithDynamicProvider:")) {
        id_t (^prov)(id_t) = ^id_t(id_t tc) {
            int dark = (tc && respondsTo(tc, "userInterfaceStyle") &&
                        mLL(tc, "userInterfaceStyle") == 2);
            return dark ? ceRawColor(dr, dg, db, da)
                        : ceRawColor(lr, lg, lb, la);
        };
        id_t c = ((id_t (*)(id_t, SEL_T, void *))objc_msgSend)(
            cls, S("colorWithDynamicProvider:"), (void *)prov);
        if (c) return c;
    }
    return ceThemeIsDark() ? ceRawColor(dr, dg, db, da)
                           : ceRawColor(lr, lg, lb, la);
}
/* ---------- 语义色板 build401:中性色全部由当前主题色派生
   (provider 每次解析读主题索引,同 ceAccent 口径),原生面板与
   网页 --bg/--card/--ink/--sub 同族,不再蓝灰中性+主题色两张皮。
   kind:5墨 6次级 7页底 8卡 9玻璃填充片 10玻璃雾 ---------- */
static id_t ceThemeDyn340A(int kind, double a);
static id_t ceInk(void)   { return ceThemeDyn340A(5, 1); }
static id_t ceMuted(void) { return ceThemeDyn340A(6, 1); }
static id_t ceSoft(void)  { return ceThemeDyn340A(7, 1); }
static id_t ceTint(void);              /* theme.settings 浅块/轨道跟随主题色洗色(下方定义) */
static id_t ceCard(void)  { return ceThemeDyn340A(8, 1); } /* 卡/弹窗实底 */
static id_t ceGlassFill(void) { return ceThemeDyn340A(9, 0.62); }
/* ---------- theme.settings 主题色色板(2026-12-26用户定:每界面颜色统一,
   按钮跟随主题色;build255用户改令dock+输入栏一并跟随) 每色三值:实心(浅深通用,白字压它)/
   浅色文字/深色文字(提亮保对比);0号经典蓝逐值等于现行主蓝零变化。
   危险红语义色不进主题;build255 dock角标同跟主题色。 ---------- */
#define CE_THEME_COLOR_KEY "ce.theme.color"
#define CE_THEME_COLOR_N 9 /* build369 加自嘲熊/小八涂鸦 */
static const char *g_cePaletteNames[CE_THEME_COLOR_N] =
    {"预览绿", "葡萄紫", "海盐青", "珊瑚橙", "玫瑰红", "石墨灰", "黑色", "经典蓝", "青柠绿"};
static const double g_cePaletteSolid[CE_THEME_COLOR_N][3] = {
    {0.204,0.780,0.349}, {0.427,0.290,0.784},
    {0.055,0.486,0.525}, {0.706,0.325,0.035}, {0.761,0.094,0.357},
    {0.227,0.227,0.235}, {0.020,0.020,0.020}, {CE_PRIMARY_R, CE_PRIMARY_G, CE_PRIMARY_B}, {0.475,0.702,0.106}}; /* 2.7 酷安绿默认 */
static const double g_cePaletteLight[CE_THEME_COLOR_N][3] = {
    {0.204,0.780,0.349}, {0.427,0.290,0.784},
    {0.055,0.486,0.525}, {0.706,0.325,0.035}, {0.761,0.094,0.357},
    {0.278,0.333,0.412}, {0.000,0.000,0.000}, {CE_PRIMARY_R, CE_PRIMARY_G, CE_PRIMARY_B}, {0.392,0.612,0.055}}; /* 2.7 */
static const double g_cePaletteDark[CE_THEME_COLOR_N][3] = {
    {0.204,0.780,0.349}, {0.608,0.494,0.871}, {0.184,0.702,0.745},
    {0.910,0.541,0.290}, {0.910,0.365,0.541}, {0.820,0.820,0.839},
    {0.920,0.920,0.940}, {0.350,0.580,1.000}, {0.600,0.855,0.263}};
static int g_ceThemeColor = -1;        /* -1未读 */
static int g_ceThemeColorGen;          /* theme.settings 换色代次 */
static int ceThemeColorIdx(void) {
    if (g_ceThemeColor < 0) {
        g_ceThemeColor = 0; /* build431 默认预览绿:仅从未选过主题时 */
        id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
        if (ud && respondsTo(ud, "integerForKey:")) {
            /* build431 迁移修正:旧版首次启动无条件强制预览绿并落盘,
               覆盖用户已选的黑色等主题。现只认已存选择(九色索引或
               自定义 webColor 任一存在=选过),从未选过才用默认绿,
               且不把默认值写成"已选",用户之后选择照常落盘生效。 */
            if (m1(ud,"objectForKey:",ns(CE_THEME_COLOR_KEY))) {
              long v = ((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
                  ud, S("integerForKey:"), ns(CE_THEME_COLOR_KEY));
              if (v >= 0 && v < CE_THEME_COLOR_N) g_ceThemeColor = (int)v;
            }
            if (respondsTo(ud, "setInteger:forKey:") &&
                !m1(ud,"objectForKey:",ns("ce.theme.preview431")))
              ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                  ud, S("setInteger:forKey:"), (long)1, ns("ce.theme.preview431"));
        }
    }
    return g_ceThemeColor;
}
static int ceDoodle369(void) { return 0; } /* 2.7 涂鸦主题已删,恒关 */
static const char *ceThemeColorName(int idx) {
    return (idx >= 0 && idx < CE_THEME_COLOR_N) ? g_cePaletteNames[idx] : g_cePaletteNames[0];
}
static id_t cePaletteSolidColor(int idx) {   /* 色板圆点直取各色,不走ceAccent防全同色 */
    if (idx < 0 || idx >= CE_THEME_COLOR_N) idx = 0;
    const double *c = g_cePaletteSolid[idx];
    return ceRawColor(c[0], c[1], c[2], 1);
}
/* build340 主题色不实时根因:旧ceAccent/ceTint等动态色provider捕获
   建时旧色族浅/深值,只随trait翻明暗;切主题色trait不变,系统不重解析,
   且扫换把动态色整类跳过=已建界面全留旧色须重启。改provider每次
   解析读当前主题色索引(身份不变:accent/sel/selTint/dockLab不混),
   扫换对命中动态色原地重应用同对象强制按新索引重解析(20)。 */
static void ceThemeDynVals340(int kind, int dark, double *o) {
    int i = ceThemeColorIdx();
    const double *L = g_cePaletteLight[i], *D = g_cePaletteDark[i];
    const double *c = g_cePaletteSolid[i];
    if (kind == 1) {            /* tint洗色 */
        if (dark) { o[0]=c[0]*0.35+0.033; o[1]=c[1]*0.35+0.039; o[2]=c[2]*0.35+0.059; }
        else { o[0]=1-(1-c[0])*0.13; o[1]=1-(1-c[1])*0.13; o[2]=1-(1-c[2])*0.13; }
    } else if (kind == 2) {     /* sel:经典蓝(7)墨色,余跟主题 */
        if (i == 7) { if (dark) { o[0]=0.960; o[1]=0.970; o[2]=1.000; }
                      else { o[0]=0.075; o[1]=0.082; o[2]=0.106; } }
        else { const double *v = dark ? D : L; o[0]=v[0]; o[1]=v[1]; o[2]=v[2]; }
    } else if (kind == 3) {     /* selTint:经典蓝(7)中性灰,余tint */
        if (i == 7) { if (dark) { o[0]=0.230; o[1]=0.235; o[2]=0.255; }
                      else { o[0]=0.905; o[1]=0.910; o[2]=0.925; } }
        else ceThemeDynVals340(1, dark, o);
    } else if (kind == 4) {     /* dockLab未选:次级混主题色 */
        if (dark) { o[0]=0.720+(D[0]-0.720)*0.45; o[1]=0.760+(D[1]-0.760)*0.45;
                    o[2]=0.840+(D[2]-0.840)*0.45; }
        else { o[0]=0.360+(L[0]-0.360)*0.55; o[1]=0.390+(L[1]-0.390)*0.55;
               o[2]=0.450+(L[2]-0.450)*0.55; }
    } else if (kind >= 5 && kind <= 10) { /* build401 中性色=主题色混中性基 */
        static const double baseL[6][3] = {
            {0.090,0.090,0.100},{0.420,0.430,0.450},{0.955,0.955,0.960},
            {1.000,1.000,1.000},{1.000,1.000,1.000},{1.000,1.000,1.000}};
        static const double baseD[6][3] = {
            {0.960,0.960,0.970},{0.720,0.730,0.750},{0.050,0.050,0.060},
            {0.110,0.110,0.120},{1.000,1.000,1.000},{0.150,0.150,0.160}};
        static const double mixL[6] = {0.14,0.20,0.07,0.03,0.07,0.07};
        static const double mixD[6] = {0.10,0.18,0.12,0.10,0.10,0.28};
        const double *b = dark ? baseD[kind-5] : baseL[kind-5];
        double m = dark ? mixD[kind-5] : mixL[kind-5];
        for (int k = 0; k < 3; k++) o[k] = b[k] + (c[k] - b[k]) * m;
    } else { const double *v = dark ? D : L; o[0]=v[0]; o[1]=v[1]; o[2]=v[2]; }
    o[3] = 1;
}
static id_t ceThemeDyn340A(int kind, double a) {
    id_t cls = K("UIColor");
    if (cls && respondsTo(cls, "colorWithDynamicProvider:")) {
        id_t (^prov)(id_t) = ^id_t(id_t tc) {
            int dark = (tc && respondsTo(tc, "userInterfaceStyle") &&
                        mLL(tc, "userInterfaceStyle") == 2);
            double o[4]; ceThemeDynVals340(kind, dark, o);
            /* 玻璃填充片深色只留极淡一层(旧口径 0.62->0.075) */
            double aa = (kind == 9 && dark) ? a * 0.12 : a;
            return ceRawColor(o[0], o[1], o[2], aa);
        };
        id_t col = ((id_t (*)(id_t, SEL_T, void *))objc_msgSend)(
            cls, S("colorWithDynamicProvider:"), (void *)prov);
        if (col) return col;
    }
    double o[4]; ceThemeDynVals340(kind, ceThemeIsDark(), o);
    return ceRawColor(o[0], o[1], o[2], a);
}
static id_t ceThemeDyn340(int kind) { return ceThemeDyn340A(kind, 1); }
static id_t ceAccent(void){ return ceThemeDyn340(0); } /* 深色提亮保字对比 */
/* 实心填充色(主按钮/分段选中/开关):浅深同值保白字,函数名保留免全仓churn */
static id_t cePrimaryBlue(void) { return cePaletteSolidColor(ceThemeColorIdx()); }
/* build255 dock角标跟主题色(用户改令,取代冻结蓝) */
static id_t ceDockBadge(void){ return ceAccent(); }
static id_t ceTint(void) { return ceThemeDyn340(1); } /* 主题色浅洗,provider读当前色 */
/* build262 底部选择色不能是蓝色:经典蓝主题时选中胶囊中性灰/选中字墨色,
   其他主题色跟随主题(ceTint/ceAccent);深浅动态同口径 */
static id_t ceSel262(void) { return ceThemeDyn340(2); }
static id_t ceSelTint262(void) { return ceThemeDyn340(3); }
/* build272 图标下文字跟主题(dock五段标签):选中同build262(经典蓝墨色
   非蓝、其他主题色跟主题),未选=次级色混主题色(浅55%/深45%),
   标签带主题色相不再纯灰;深浅动态。开关不跟主题不在此列。 */
static id_t ceDockLab272(int sel) {
    return sel ? ceSel262() : ceThemeDyn340(4);
}
static id_t ceRed(void)   { return ceDynA(0.902,0.400,0.400,1, 0.980,0.460,0.460,1); }
/* controlbg 控件面统一白:卡/独立控件同ceCard白,内嵌轨道才ceSoft凹槽 */
static id_t ceControlBg(void){ return ceCard(); }
 /* build401 卡色带alpha */
/* controlbg 页色动态:图标底/字形跟随页色,深色提亮不发灰;选中/开关仍主蓝 */
/* theme.settings 页身份色退役:维护橙/我的绿统一跟随主题色(每界面颜色统一) */
static id_t ceMaintAccent(void){ return ceAccent(); }
static id_t ceMineAccent(void){ return ceAccent(); }
static id_t ceWhite(void) { return ceRawColor(1.0, 1.0, 1.0, 1.0); } /* 字面白:实心底白字/高光 */
/* 玻璃雾:浅色白雾,深色深蓝灰雾(玻璃本体系统已变暗,雾不再留白) */
static id_t ceGlassMist(double a) {
    return ceThemeDyn340A(10, a); /* build401 雾色跟主题,不再深蓝灰 */
}
/* 任意颜色按当前生效 trait 解析(读分量前必走,否则动态色分量口径不定) */
static id_t ceResolved(id_t color) {
    if (!color || !respondsTo(color, "resolvedColorWithTraitCollection:")) return color;
    /* theme.perf trait集合缓存:扫换逐色解析不再逐个分配 */
    static id_t tcLight, tcDark;
    int dark = ceThemeIsDark();
    id_t tc = dark ? tcDark : tcLight;
    if (!tc) {
        id_t tcCls = K("UITraitCollection");
        if (!tcCls || !respondsTo(tcCls, "traitCollectionWithUserInterfaceStyle:"))
            return color;
        tc = mLong(tcCls, "traitCollectionWithUserInterfaceStyle:", dark ? 2L : 1L);
        if (tc) { v0(tc, "retain"); if (dark) tcDark = tc; else tcLight = tc; }
    }
    id_t r = tc ? m1(color, "resolvedColorWithTraitCollection:", tc) : NULL;
    return r ? r : color;
}
/* 分量读取:灰度色补齐三通道;返回 0=读不到 */
static int ceColorRGBA(id_t color, double *r, double *g, double *b, double *a) {
    id_t c = ceResolved(color);
    if (!c || !respondsTo(c, "CGColor")) return 0;
    void *cg = (void *)m0(c, "CGColor");
    if (!cg) return 0;
    const double *cs = CGColorGetComponents(cg);
    unsigned long n = CGColorGetNumberOfComponents(cg);
    if (!cs) return 0;
    if (n == 4) { *r = cs[0]; *g = cs[1]; *b = cs[2]; *a = cs[3]; }
    else if (n == 3) { *r = cs[0]; *g = cs[1]; *b = cs[2]; *a = 1; }
    else if (n == 2) { *r = *g = *b = cs[0]; *a = cs[1]; }
    else return 0;
    return 1;
}
/* 浅色实底归一:降低透明度回退/玻璃 opaque 传了写死浅色时,
   换动态版(浅=原色,深=同色相压暗),防深色留白块。饱和彩色不动。 */
static id_t ceThemeOpaque(id_t color) {
    double r, g, b, a;
    if (!color || !ceColorRGBA(color, &r, &g, &b, &a)) return color;
    double lum = 0.299 * r + 0.587 * g + 0.114 * b;
    double mx = r, mn = r;
    if (g > mx) mx = g; if (b > mx) mx = b;
    if (g < mn) mn = g; if (b < mn) mn = b;
    if (lum < 0.80 || mx - mn > 0.30) return color;
    return ceDynA(r, g, b, a,
                  0.030 + r * 0.10, 0.040 + g * 0.10, 0.060 + b * 0.12, a);
}
/* ---------- CGColor 冻结层重染(按 layer name) ---------- */
static id_t ceThemeGradColors(const char *name, int dark) {
    double cs[3][4];
    if (!strcmp(name, "ce.bg.grad")) {          /* 页背景渐变 */
        double L[3][4] = {{0.910,0.925,0.961,1},{0.949,0.957,0.976,1},{0.969,0.973,0.984,1}};
        double D[3][4] = {{0.030,0.040,0.070,1},{0.045,0.055,0.085,1},{0.060,0.070,0.105,1}};
        memcpy(cs, dark ? D : L, sizeof(cs));
    } else if (!strcmp(name, "ce.splash.grad")) { /* 开屏渐变 */
        double L[3][4] = {{0.875,0.930,1.0,1},{0.980,0.990,1.0,1},{0.895,0.940,1.0,1}};
        double D[3][4] = {{0.040,0.060,0.110,1},{0.070,0.090,0.150,1},{0.045,0.065,0.115,1}};
        memcpy(cs, dark ? D : L, sizeof(cs));
    } else if (!strcmp(name, "ce.topfade")) {   /* 顶部护栏渐变 */
        double L[3][4] = {{0.961,0.973,0.992,0.45},{0.961,0.973,0.992,0},{0,0,0,0}};
        double D[3][4] = {{0.045,0.055,0.085,0.55},{0.045,0.055,0.085,0},{0,0,0,0}};
        memcpy(cs, dark ? D : L, sizeof(cs));
        id_t arr = m0(K("NSMutableArray"), "array");
        if (!arr) return NULL;
        for (int i = 0; i < 2; i++)
            v1(arr, "addObject:", m0(ceRawColor(cs[i][0],cs[i][1],cs[i][2],cs[i][3]), "CGColor"));
        return arr;
    } else if (!strcmp(name, "ce.dock.hilite")) { /* dock.glass 弱环境高光 */
        double L[3][4] = {{1,1,1,0.18},{1,1,1,0},{0,0,0,0}};
        double D[3][4] = {{1,1,1,0.08},{1,1,1,0},{0,0,0,0}};
        memcpy(cs, dark ? D : L, sizeof(cs));
        id_t arr = m0(K("NSMutableArray"), "array");
        if (!arr) return NULL;
        for (int i = 0; i < 2; i++)
            v1(arr, "addObject:", m0(ceRawColor(cs[i][0],cs[i][1],cs[i][2],cs[i][3]), "CGColor"));
        return arr;
    } else return NULL;
    id_t arr = m0(K("NSMutableArray"), "array");
    if (!arr) return NULL;
    for (int i = 0; i < 3; i++)
        v1(arr, "addObject:", m0(ceRawColor(cs[i][0],cs[i][1],cs[i][2],cs[i][3]), "CGColor"));
    return arr;
}
/* trait 入口瘦身:只同步根底色;动态色/玻璃系统同帧自适应,
   DA/iconPage 离层 override 与 dock 烘色在 37 onTraitRefresh。 */
static void ceThemeOnTraitChange(id_t root) {
    if (!root) return;
    if (respondsTo(root, "setBackgroundColor:"))
        v1(root, "setBackgroundColor:",
           ceDynA(0.949,0.957,0.976,1, 0.045,0.055,0.085,1));
}
static const char *ceThemeModeName(int mode) {
    return mode == 2 ? "深色" : (mode == 1 ? "浅色" : "跟随系统");
}

static void ceThemeSubtitle(char *buf, unsigned long n) {
    snprintf(buf, n, "%s · %s", ceThemeModeName(ceThemeMode()),
             ceThemeColorName(ceThemeColorIdx()));
}
