
/* 空输入报错后，恢复输入框边框与状态条默认样式 */
static void restoreFieldStyle(void) {
    if (g_inputField) {
        id_t l = respondsTo(g_inputField, "layer") ? m0(g_inputField, "layer") : NULL;
        if (l) {
            mD(l, "setBorderWidth:", 0.0);              /* 5.0 去手动白边，只留系统玻璃高光 */
        }
    }
    if (g_statusLabel) {
        v1(g_statusLabel, "setTextColor:", ceMuted());
        v1(g_statusLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.1));
    }
}

/* 根 VC 布局：跟随窗口 bounds 铺满整屏，防止系统安全区/机型差异把 view 收缩出上下黑边 */
static void onRootLayout(id_t self, SEL_T _cmd) {
    (void)_cmd;
    id_t v = m0(self, "view");
    if (!v) return;
    id_t win = m0(v, "window");
    CGRect_t sb = screenBounds();
    if (win && respondsTo(win, "windowScene")) {
        id_t sc = m0(win, "windowScene");
        id_t cs = sc ? m0(sc, "coordinateSpace") : NULL;
        if (cs && respondsTo(cs, "bounds")) {
            CGRect_t cb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(cs, S("bounds"));
            if (cb.size.w > 0 && cb.size.h > 0) sb = cb;   /* 以 scene 实际尺寸为准 */
        }
    }
    if (win) { CGRect_t wf = frameOf(win);
        if (wf.size.w != sb.size.w || wf.size.h != sb.size.h) vR(win, "setFrame:", sb); }
    vR(v, "setFrame:", sb);                       /* 强制铺满主屏幕 bounds，不跟随可能被系统收缩的 window */
    if (g_splash) { vR(g_splash, "setFrame:", sb);  /* 开屏跟随真实尺寸,不留右/底露主页(2026-12-25真机) */
        /* ai.db32 开屏卡住不动修退场:dock/主页不得压开屏,布局每轮提最前全屏盖住 */
        if (respondsTo(v, "bringSubviewToFront:")) v1(v, "bringSubviewToFront:", g_splash); }
    { static id_t s_root387; static long s_rootSig387 = -1;
      long rsig387 = g_ceThemeGen297 * 1000000L + (long)sb.size.w * 1000L + (long)sb.size.h;
      if (s_root387 != v || rsig387 != s_rootSig387) {
          s_root387 = v; s_rootSig387 = rsig387;
          v1(v, "setBackgroundColor:", ceSplashBGColor()); } } /* build425 根底=开屏主题底,退场/间隙不露奶油 */
    /* 日志降噪(2026-12-25日志审计):onRootLayout每轮布局都刷ROOT两行,
       尺寸没变不重复记,只在真变化时记(布局循环排查仍看得到变化) */
    { static double lw, lh;
      if (sb.size.w != lw || sb.size.h != lh) {
          lw = sb.size.w; lh = sb.size.h;
          traceFrame("ROOT view", v);
          if (win) traceFrame("ROOT window", win);
      } }
    ceIslandBadgeSync();   /* 安全区就绪/变化时挂岛位截图标记并置顶 */
}

/* 启动动画退场:中心圆洞扩散,圆内直接露出底下主页界面(不是纯色圆盖上去)。
   开屏层挂 even-odd 反向 mask:全屏矩形挖掉中心圆,动画圆半径到盖满四角,
   主页在洞内原样显形、随洞扩大铺满,过渡完移除开屏层。 */
static void onSplashOut(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    id_t sp = g_splash;
    if (!sp) return;
    g_splash = NULL;
    g_splashRevealUntil = caNow() + 0.45;
    if (g_actionTarget)
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doSplashOut"), NULL);
    /* build421 DawnUI:不透明整层上滑退场,不淡出/不圆洞,底下工作台已就绪,零重影错位 */
    CGRect_t f = frameOf(sp);
    id_t layer = m0(sp, "layer");
    if (layer) {
        if (UIAccessibilityIsReduceMotionEnabled()) {
            /* RM 开屏退场静态淡化,不上滑 */
            vFloat(layer, "setOpacity:", 0.0f);
            id_t a = basicAnim("opacity", numd(1.0), numd(0.0), 0.30, 0.0, 0, 0);
            if (a) { v1(a, "setFillMode:", ns("both")); vBool(a, "setRemovedOnCompletion:", 0);
                     m2(layer, "addAnimation:forKey:", a, ns("sp421.out")); }
        } else {
            /* DawnUI 关闭统一 dawn-exit(basicAnim 默认曲线)上滑离场 */
            id_t a = basicAnim("position.y", numd(f.size.h/2.0), numd(-f.size.h/2.0), 0.42, 0.0, 0, 0);
            if (a) { v1(a, "setFillMode:", ns("both")); vBool(a, "setRemovedOnCompletion:", 0);
                     m2(layer, "addAnimation:forKey:", a, ns("sp421.out")); }
        }
    }
    scheduleRemove(sp, 0.48);
    crumbLog("开屏421:上滑退场进工作台");
}
/* 启动动画:高级液态玻璃铭牌(推倒重来,见 showSplash 内注释)。 */
/* 开屏空白修复:系统启动图LaunchBg与开屏核心构图一致(眉题/主卡/名字/标语同位),
   核心元素不再从透明淡入,启动图直接衔接动画,不再先闪一屏空白渐变。
   启动动画合入(2026-12-25 预览定稿):叠层主体卡+四小图标(QQ p2/微信/抖音/应用商店,
   大小不一无圈线)+液态玻璃放大镜倒8字慢速游走(把手固定右下45°)+名字逐字升起扫光
   +标语+三张动态功能卡(图标各有功能动画,高亮跟放大镜走)+点击屏幕跳过小字。
   总时长3.85s,点按跳过,圆洞扩散退场。真UIGlassEffect折射由系统实时产生。 */
static void splashAnim(id_t layer, const char *kp, id_t from, id_t to,
                       double dur, double delay, int autorev, double repeat,
                       const char *key) {
    if (!layer) return;
    /* RM 开屏元素静态落版,不飞入/旋转(模型层即终态) */
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    id_t a = basicAnim(kp, from, to, dur, delay, autorev, repeat);
    if (!a) return;
    { id_t tf = ceEaseCurve(1);   /* DawnUI 开屏展开弹簧 */
      if (tf) v1(a, "setTimingFunction:", tf); }
    v1(a, "setFillMode:", ns("both"));
    vBool(a, "setRemovedOnCompletion:", 0);
    m2(layer, "addAnimation:forKey:", a, ns(key));
}
static id_t splashLabel(id_t parent, CGRect_t r, const char *text,
                        double fs, double weight, id_t col) {
    id_t l = initFrame(C("UILabel"), r);
    if (!l || !parent) return l; /* build422 addSubview:nil抛异常 */
    v1(l, "setText:", ns(text));
    v1(l, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, weight));
    v1(l, "setTextColor:", col);
    v1Long(l, "setTextAlignment:", 1);
    vBool(l, "setUserInteractionEnabled:", 0);
    v1(parent, "addSubview:", l);
    return l;
}
/* splash.syslens 系统级高透液态玻璃(11:56真机:放大镜还是没有高透玻璃):
   根因:旧镜片走通用 applyGlass 自垫 UIVisualEffectView,再叠三层手绘镜缘/
   白高光团/亮点/把手白描边+阴影,手绘层盖在玻璃上把高透感糊成雾面盘;
   且容器 opacity 动画做组透明离屏合成,backdrop 折射被压平。
   改:镜片/把手直接用系统 clearGlassButtonConfiguration(系统 clear 液态
   玻璃控件,同系统按钮高透折射),零 tint/零手绘叠层/零描边阴影;
   无此配置回退直建 UIGlassEffect clear(style=1,isInteractive=1,tint=nil)
   的 UIVisualEffectView+capsule cornerConfiguration,不经通用垫层逻辑。
   移动中折射跟随:不栅格化、不做组 opacity 动画,位置动画在容器层,
   玻璃 backdrop 每帧按新位置实时采样(网页/图标在镜下移动同样折射)。 */
/* build422 开屏+App图标跟随主题色(DawnUI 设计):落盘读
   ce.theme.webColor hex(自定义色原样,38 wuiTheme 落盘)/
   ce.theme.color 九色索引/ce.theme.mode 明暗,原生首帧即当前主题,
   不先绿后变。元素色全由主题派生:底=奶油/深底混主题洗色,
   气泡=主题实心,四卡=主题色相邻色阶同族扇面,字=主题混墨/白。 */
/* 对比度钳制(build435):白色/极浅主题色作强调色会白底白字,
   亮度>0.55 换成文字色 ink 作按钮底(浅 #17181c/深 #f2f2f4),普通色不动;
   深色极暗提亮到 0.06。
   网页 applyTheme/原生播放器 IDDawnTheme 同口径。 */
double pow(double, double); /* 无 math.h,同 24 手写声明口径 */
static double ceRelLum435(double r, double g, double b) {
    double v[3] = {r, g, b}, w[3] = {0.2126, 0.7152, 0.0722}, s = 0;
    for (int i = 0; i < 3; i++)
        s += w[i] * (v[i] <= 0.03928 ? v[i] / 12.92
                                     : pow((v[i] + 0.055) / 1.055, 2.4));
    return s;
}
static void ceClampAccent435(double *o) {
    if (ceRelLum435(o[0], o[1], o[2]) > 0.55) {
        if (ceThemeIsDark()) { o[0]=242/255.0; o[1]=242/255.0; o[2]=244/255.0; }
        else { o[0]=23/255.0; o[1]=24/255.0; o[2]=28/255.0; }
    }
    if (ceThemeIsDark() && ceRelLum435(o[0], o[1], o[2]) < 0.06) {
        double lo = 0, hi = 1;
        for (int i = 0; i < 24; i++) { double t = (lo + hi) / 2;
            if (ceRelLum435(o[0]+(1-o[0])*t, o[1]+(1-o[1])*t,
                            o[2]+(1-o[2])*t) < 0.06) lo = t; else hi = t; }
        for (int i = 0; i < 3; i++) o[i] += (1 - o[i]) * hi;
    }
}
static void ceSplashThemeRGB(double *o) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    const char *hex = ud ? utf8(m1(ud, "objectForKey:",
                                   ns("ce.theme.webColor"))) : "";
    if (hex && hex[0] == '#' && strlen(hex) == 7) {
        long rgb = strtol(hex + 1, NULL, 16);
        o[0] = ((rgb >> 16) & 255) / 255.0;
        o[1] = ((rgb >> 8) & 255) / 255.0;
        o[2] = (rgb & 255) / 255.0;
        ceClampAccent435(o);
        return;
    }
    int idx = ceThemeColorIdx();
    if (idx < 0 || idx >= CE_THEME_COLOR_N) idx = 0;
    const double *c = g_cePaletteSolid[idx];
    o[0] = c[0]; o[1] = c[1]; o[2] = c[2];
    ceClampAccent435(o);
}
static void ceMix3(double *o, const double *a, const double *b, double t) {
    for (int k = 0; k < 3; k++) o[k] = a[k] + (b[k] - a[k]) * t;
}
/* build425 启动首帧主题底(DawnUI 设计):系统 UILaunchScreen 只能静态
   LaunchColor(浅奶油/深灰,读不了存档主题,九色做不到),极限做法=
   窗口/根/开屏首帧全用此主题底,开屏底再从 LaunchColor 潮汐过渡到
   此色无缝接管;浅混20%(黑主题10%防脏灰)深混28%,一眼认出主题。 */
static void ceSplashBGRGB(double *o) {
    double th[3]; ceSplashThemeRGB(th);
    double lum = 0.299*th[0] + 0.587*th[1] + 0.114*th[2];
    if (ceThemeIsDark()) { double deep[3]={0.055,0.055,0.065}; ceMix3(o,deep,th,0.28); }
    else { double cream[3]={0.969,0.965,0.914}; ceMix3(o,cream,th,lum<0.10?0.10:0.20); }
}
static id_t ceSplashBGColor(void) {
    double bg[3]; ceSplashBGRGB(bg);
    return rgbd(bg[0],bg[1],bg[2],1.0);
}
/* 主题色 HSL 色相平移出卡片色阶;低饱和(石墨/黑)走灰阶明度步 */
static void ceSplashCardRGB(const double *th, int i, int dark, double *o) {
    double mx = th[0], mn = th[0];
    if (th[1] > mx) mx = th[1]; if (th[2] > mx) mx = th[2];
    if (th[1] < mn) mn = th[1]; if (th[2] < mn) mn = th[2];
    double l = (mx + mn) / 2.0, d = mx - mn;
    double s = d < 1e-6 ? 0 : (l > 0.5 ? d / (2.0 - mx - mn) : d / (mx + mn));
    double h = 0;
    if (d >= 1e-6) {
        if (mx == th[0]) h = 60.0 * ((th[1] - th[2]) / d) + (th[1] < th[2] ? 360.0 : 0);
        else if (mx == th[1]) h = 60.0 * ((th[2] - th[0]) / d) + 120.0;
        else h = 60.0 * ((th[0] - th[1]) / d) + 240.0;
    }
    static const double off[4] = {-18, 0, 18, 36}; /* build425 四卡收紧同族,不再彩虹 */
    static const double lit[4] = {0.54, 0.47, 0.58, 0.62};
    static const double gray[4] = {0.42, 0.30, 0.55, 0.66};
    double hh = h + off[i]; while (hh < 0) hh += 360.0; while (hh >= 360.0) hh -= 360.0;
    double ss = s < 0.12 ? s : (s < 0.45 ? 0.45 : (s > 0.85 ? 0.85 : s));
    double ll = (s < 0.12 ? gray[i] : lit[i]) + (dark ? 0.05 : 0);
    if (ll > 0.72) ll = 0.72;
    double c = (1.0 - (2.0 * ll - 1.0 < 0 ? 1.0 - 2.0 * ll : 2.0 * ll - 1.0)) * ss;
    double frac422 = hh / 60.0 - (int)(hh / 60.0);
    double x = c * ((int)(hh / 60.0) % 2 ? 1.0 - frac422 : frac422);
    double m = ll - c / 2.0, r = 0, g = 0, b = 0;
    int seg = (int)(hh / 60.0) % 6;
    if (seg == 0) { r = c; g = x; } else if (seg == 1) { r = x; g = c; }
    else if (seg == 2) { g = c; b = x; } else if (seg == 3) { g = x; b = c; }
    else if (seg == 4) { r = x; b = c; } else { r = c; b = x; }
    o[0] = r + m; o[1] = g + m; o[2] = b + m;
}
/* build422 App 图标跟随主题色:iOS alternate icons,九色各一版方案B
   (奶油底卡片扇+ID气泡,气泡/ID/底纹换主题色);0 酷安绿=主图标
   本体(setAlternateIconName:nil)。声明见 Info.plist
   CFBundleAlternateIcons + Assets.xcassets 各 appiconset +
   cloud/project.yml ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES。
   系统切换必弹窗(iOS 强制,无公开 API 可免),故只在真换色且目标
   图标与当前不同时切,并防抖 0.8s:连点色卡探索只在停下后弹一次;
   切明暗模式/重选同色不切不弹窗。无 entitlement 要求,企业签/
   自签可用(重签须保留 Info.plist 声明与图标文件)。 */
static const char *g_ceAltIconNames[CE_THEME_COLOR_N] = {
    NULL, "IDStudioIconPurple", "IDStudioIconTeal", "IDStudioIconOrange",
    "IDStudioIconRose", "IDStudioIconGraphite", "IDStudioIconBlack",
    "IDStudioIconBlue", "IDStudioIconLime"};
static int g_ceAltIconGen422;
static void ceApplyAlternateIconForTheme(int idx) {
    if (idx < 0 || idx >= CE_THEME_COLOR_N) idx = 0;
    const char *want = g_ceAltIconNames[idx];
    id_t app = m0(K("UIApplication"), "sharedApplication");
    if (!app || !respondsTo(app, "setAlternateIconName:completionHandler:"))
        return;
    if (respondsTo(app, "supportsAlternateIcons") &&
        !((signed char (*)(id_t, SEL_T))objc_msgSend)(
            app, S("supportsAlternateIcons"))) {
        crumbLog("图标422:系统不支持 alternate icons idx=%d", idx);
        return;
    }
    const char *cur = respondsTo(app, "alternateIconName")
        ? utf8(m0(app, "alternateIconName")) : "";
    if ((want && cur && !strcmp(want, cur)) || (!want && (!cur || !cur[0])))
        return;   /* 已是目标图标,不切不弹窗 */
    int gen = ++g_ceAltIconGen422;
    extern void dispatch_after(unsigned long long, void *, void (^)(void));
    extern char _dispatch_main_q;
    dispatch_after(dispatch_time(0, 800LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        if (gen != g_ceAltIconGen422) return;   /* 连点只认最后一色 */
        id_t a2 = m0(K("UIApplication"), "sharedApplication");
        if (!a2) return;
        const char *c2 = respondsTo(a2, "alternateIconName")
            ? utf8(m0(a2, "alternateIconName")) : "";
        if ((want && c2 && !strcmp(want, c2)) || (!want && (!c2 || !c2[0])))
            return;
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            a2, S("setAlternateIconName:completionHandler:"),
            want ? ns(want) : NULL,
            (void *)^(id_t err) {
                crumbLog("图标422:切换 %s %s", want ? want : "(主图标)",
                         err ? utf8(m0(err, "localizedDescription")) : "ok");
            });
    });
}
/* build421 开屏(DawnUI 设计,批准元素编排原生首帧实现):
   打开先播开屏再进工作台,不直接进聊天;卡片四边飞入成行+气泡
   ID+品牌落版,不透明整层盖住网页,退场上滑零重影。点按跳过。
   build422 全元素颜色跟随主题色+深浅色(见上方派生)。 */
static void showSplash(void) {
    if (!g_rootView || g_splash) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h, cx = W/2.0;
    id_t sp = initFrame(C("UIView"), sb);
    if (!sp) return; /* build422 建不出开屏直接进工作台,不留空全局 */
    v1Long(sp, "setAutoresizingMask:", 18);
    /* build422 首帧即当前主题:落盘 hex/索引+明暗现算,不先绿后变;
       浅底=LaunchColor 奶油混主题洗色(与系统启动图同族不跳色),
       深底=深灰混主题(LaunchColor 深色变体同明度) */
    double th[3]; ceSplashThemeRGB(th);
    int dark422 = ceThemeIsDark();
    double cream422[3] = {0.969,0.965,0.914}, deep422[3] = {0.055,0.055,0.065};
    double bg422[3], bub422[3], id422[3], line422[3], ink422[3], sub422[3];
    double lum422 = 0.299*th[0] + 0.587*th[1] + 0.114*th[2];
    if (dark422) {
        double white422[3] = {1,1,1};
        ceMix3(bg422, deep422, th, 0.28); /* build425 与 ceSplashBGRGB 同口径 */
        ceMix3(bub422, th, white422, 0.10);          /* 深底上提亮一档 */
        ceMix3(id422, th, (double[]){0,0,0}, 0.18);  /* 白圆内 ID 字压深保对比 */
        ceMix3(line422, white422, th, 0.30);
        ceMix3(ink422, white422, th, 0.38); /* build425 标题认主题 */
        ceMix3(sub422, (double[]){0.62,0.64,0.66}, th, 0.30);
    } else {
        ceMix3(bg422, cream422, th, lum422 < 0.10 ? 0.10 : 0.20); /* build425 */
        bub422[0]=th[0]; bub422[1]=th[1]; bub422[2]=th[2];
        ceMix3(id422, th, (double[]){0,0,0}, 0.18);
        ceMix3(line422, (double[]){1,1,1}, th, 0.35);
        ceMix3(ink422, (double[]){0.10,0.13,0.11}, th, 0.58); /* build425 */
        ceMix3(sub422, (double[]){0.42,0.45,0.43}, th, 0.45); /* build425 */
    }
    v1(sp, "setBackgroundColor:", rgbd(bg422[0],bg422[1],bg422[2],1.0));
    vBool(sp, "setOpaque:", 1);
    vBool(sp, "setUserInteractionEnabled:", 1);
    v1(g_rootView, "addSubview:", sp);
    v1(g_rootView, "bringSubviewToFront:", sp);
    g_splash = sp;
    /* build425 DawnUI 潮汐接管:底色模型层=主题底,动画从系统静态
       LaunchColor 原色过渡过来,启动图与首帧同色起步不跳色,0.55s
       涨成主题色;RM 走 basicAnim 0.12s 短淡同理。 */
    { id_t layer = m0(sp, "layer");
      const double *lc = dark422 ? deep422 : cream422;
      id_t from = m0(rgbd(lc[0],lc[1],lc[2],1), "CGColor");
      id_t to = m0(rgbd(bg422[0],bg422[1],bg422[2],1), "CGColor");
      id_t a = (layer && from && to) ? basicAnim("backgroundColor", from, to, 0.55, 0.0, 0, 0) : NULL;
      if (a) { id_t tf = ceEaseCurve(1); if (tf) v1(a, "setTimingFunction:", tf);
               v1(a, "setFillMode:", ns("both")); vBool(a, "setRemovedOnCompletion:", 0);
               m2(layer, "addAnimation:forKey:", a, ns("sp425.tide")); } }
    const char *glyph[4] = {"\xe2\x9c\xa6","\xe2\x97\x89","\xe2\x99\xa5","\xe2\x99\xaa"};
    double col[4][3];
    for (int i=0;i<4;i++) ceSplashCardRGB(th, i, dark422, col[i]);
    double fromX[4] = {-W*.55, W*.2, W*.6, -W*.5};
    double fromY[4] = {-H*.32, -H*.5, -H*.28, H*.4};
    double cs = 74, gap = 16; if (cs*4+gap*3 > W-32) cs = (W-32-gap*3)/4.0; if (cs < 40) cs = 40; double total = cs*4+gap*3, y0 = H*0.34; /* build422 窄屏卡片不溢出 */
    /* build425 DawnUI 主题光晕:卡片/气泡后一团主题色柔光淡入,
       首帧即认主题;纯圆角视图无渐变层冻结色。 */
    { double gd = W*0.94; if (gd > 420) gd = 420;
      id_t glow = initFrame(C("UIView"), RECT(cx-gd/2, y0+cs/2-gd/2+40, gd, gd));
      if (glow) { v1(glow,"setBackgroundColor:",rgbd(th[0],th[1],th[2],dark422?0.20:0.15));
        roundView(glow,gd/2); vBool(glow,"setUserInteractionEnabled:",0);
        v1(sp,"addSubview:",glow);
        splashAnim(m0(glow,"layer"),"opacity",numd(0),numd(1),0.8,0.05,0,0,"sp425.glow"); } }
    for (int i=0;i<4;i++) {
        double x = cx-total/2 + i*(cs+gap);
        id_t card = initFrame(C("UIView"), RECT(x,y0,cs,cs));
        if (!card) continue;
        v1(card,"setBackgroundColor:",rgbd(col[i][0],col[i][1],col[i][2],1));
        roundView(card,20);
        vBool(card,"setUserInteractionEnabled:",0);
        v1(sp,"addSubview:",card);
        splashLabel(card,RECT(0,14,cs,46),glyph[i],34,0.3,ceWhite());
        id_t layer=m0(card,"layer");
        splashAnim(layer,"position.x",numd(x+cs/2+fromX[i]),numd(x+cs/2),0.85,0.05*i+0.05,0,0,"sp421.x");
        splashAnim(layer,"position.y",numd(y0+cs/2+fromY[i]),numd(y0+cs/2),0.85,0.05*i+0.05,0,0,"sp421.y");
        splashAnim(layer,"transform.rotation",numd(i%2?0.5:-0.6),numd(0),0.85,0.05*i+0.05,0,0,"sp421.r");
    }
    double bw=300,bh=104,bx=cx-bw/2,by=y0+cs+36;
    if (bw > W-32) { bw = W-32; bx = cx-bw/2; } /* build422 窄屏 */
    id_t bub=initFrame(C("UIView"),RECT(bx,by,bw,bh));
    if (!bub) { g_splash = NULL; scheduleRemove(sp, 1.75); return; } /* build422 先清全局防悬空 */
    v1(bub,"setBackgroundColor:",rgbd(bub422[0],bub422[1],bub422[2],1));
    roundView(bub,34); vBool(bub,"setUserInteractionEnabled:",0);
    { /* build422 气泡发丝边:黑主题深底/青柠浅底都与底色分得开 */
      id_t bl = m0(bub, "layer");
      double bd422[3]; ceMix3(bd422, bub422, (double[]){1,1,1}, dark422 ? 0.28 : 0.35);
      if (bl) { mD(bl, "setBorderWidth:", 1.0);
                v1(bl, "setBorderColor:",
                   m0(rgbd(bd422[0],bd422[1],bd422[2],1), "CGColor")); } }
    v1(sp,"addSubview:",bub);
    id_t idc=initFrame(C("UIView"),RECT(18,19,66,66));
    v1(idc,"setBackgroundColor:",ceWhite()); roundView(idc,33);
    if (idc) { vBool(idc,"setUserInteractionEnabled:",0); v1(bub,"addSubview:",idc); } /* build422 */
    splashLabel(idc,RECT(0,16,66,34),"ID",26,0.45,rgbd(id422[0],id422[1],id422[2],1));
    for (int i=0;i<2;i++) {
        id_t ln=initFrame(C("UIView"),RECT(100,28+i*26,i?88:128,14));
        if (!ln) continue; /* build422 addSubview:nil抛异常 */
        v1(ln,"setBackgroundColor:",i?rgbd(line422[0],line422[1],line422[2],1):ceWhite());
        roundView(ln,7); vBool(ln,"setUserInteractionEnabled:",0);
        v1(bub,"addSubview:",ln);
    }
    splashAnim(m0(bub,"layer"),"position.y",numd(by+bh/2+H*.36),numd(by+bh/2),0.7,0.5,0,0,"sp421.bub");
    splashLabel(sp,RECT(0,by+bh+44,W,40),"IDIconStudio",32,0.45,rgbd(ink422[0],ink422[1],ink422[2],1));
    splashLabel(sp,RECT(0,by+bh+88,W,22),"\xe6\x9f\xa5 ID \xc2\xb7 \xe5\x9b\xbe\xe6\xa0\x87\xe5\x8c\x85 \xc2\xb7 AI \xe8\x81\x8a\xe5\xa4\xa9",14,0,rgbd(sub422[0],sub422[1],sub422[2],1));
    if (g_actionTarget && K("UITapGestureRecognizer")) {
        id_t tap=((id_t (*)(id_t,SEL_T,id_t,SEL_T))objc_msgSend)(
            m0(K("UITapGestureRecognizer"),"alloc"),S("initWithTarget:action:"),
            g_actionTarget,S("doSplashOut"));
        if (tap) v1(sp,"addGestureRecognizer:",tap);
    }
    if (g_actionTarget && respondsTo(g_actionTarget,"doSplashOut"))
        ((void(*)(id_t,SEL_T,SEL_T,id_t,double,id_t))objc_msgSend)(
            g_actionTarget,S("performSelector:withObject:afterDelay:inModes:"),
            S("doSplashOut"),NULL,1.75,arrOf((id_t[]){ns("kCFRunLoopCommonModes")},1));
    { extern void dispatch_after(unsigned long long, void *, void (^)(void));
      extern char _dispatch_main_q;
      id_t spCap = sp; v0(spCap, "retain");
      dispatch_after(dispatch_time(0, 2350LL*1000000LL), (void *)&_dispatch_main_q, ^{
          if (g_splash == spCap) { g_splash = NULL; v0(spCap, "removeFromSuperview"); }
          v0(spCap, "release");
      }); } /* build422 硬上限:doSplashOut调度/点按任一失效也不卡死全屏拦截层,且清全局防悬空 */
    crumbLog("开屏422:DawnUI元素编排原生首帧 主题#%02x%02x%02x %s",
             (int)(th[0]*255+0.5), (int)(th[1]*255+0.5),
             (int)(th[2]*255+0.5), dark422 ? "dark" : "light");
}
