double daToggleRowH(void);   /* 36b 开关胶囊行高(无开关 AI 为 0) */
static void daToggleCapsulesRefresh(void); /* 36b 开关胶囊快捷栏行首定位 */
static void aiAvatarLiveRestore(void);     /* 35e 实时头像托管恢复顶部(sixai 禁区) */
/* ===== 移植B:32 几何/动画保留 sixai;网页层层级/消息布局接线照 3.0 ===== */
/* ---------- 页面构建/布局/键盘 ---------- */
/* 右上胶囊内按钮去自身玻璃:只留外层一颗胶囊,不双层套娃不协调 */
static void dbStripBtnGlass(id_t b) {
    if (!b) return;
    id_t subs = respondsTo(b, "subviews") ? m0(b, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && respondsTo(sv, "tag") &&
            ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987001L)
            v0(sv, "removeFromSuperview");
    }
    if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
    v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
}
/* 底部按钮液态(11:07截图圈选:+/麦克风/发送/垃圾桶/录音停止/录音发送):
   与右上角一致的液态玻璃+蓝图标 ceAccent,去黑图标/陶土/灰/红实心圆。
   11:10真机:文字和图标颜色没了,只剩白圆。根因:旧版把 UIVisualEffectView
   玻璃层塞进 UIButton 内部当子视图,按钮的 imageView/titleLabel 被玻璃层
   盖住/洗掉(右上角是玻璃容器+透明按钮,文字在玻璃之上,所以没事)。
   改走系统 glassButtonConfiguration(同 btnGhost/右上角质感):玻璃由系统
   画在按钮背景,图标/文字恒在玻璃之上,长按自带系统液态折射放大,
   baseForegroundColor 锁蓝,普通/按压态都不丢色。bottom.glass2
   11:14改跟随问问Muse:问问=btnGhost->glassBtnConfig(glassButtonConfiguration/
   Capsule/baseForeground蓝/contentInsets{0,4,0,4}/字重0.30),底部按钮逐项对齐,
   不再按右上角clear透玻璃。符号图走AlwaysTemplate+preferredSymbolConfiguration,
   否则配置里图标不吃baseForeground、真机只剩白圆没图标。bottom.askglass */
/* 11:53真机录音条图标仍黑(垃圾桶/停止/发送,麦克风同病):符号图塞进
   glassButtonConfiguration 后系统按 preferredSymbolConfiguration 重绘符号,
   baseForegroundColor 与 imageWithTintColor 烘色都被冲成默认黑。
   改:玻璃配置只画玻璃底不带图,彩色图标走独立 UIImageView 叠层
   (烘色+AlwaysOriginal,系统无从重绘),恒蓝/录音停止恒红。bottom.iconoverlay */
static void dbBottomIconOverlay(id_t b, id_t img, id_t fg) {
    if (!b) return;
    id_t ov = NULL;
    id_t subs = respondsTo(b, "subviews") ? m0(b, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && respondsTo(sv, "tag") &&
            ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987002L) { ov = sv; break; }
    }
    if (!img) { if (ov) vBool(ov, "setHidden:", 1); return; }
    id_t baked = img;
    if (respondsTo(baked, "imageWithTintColor:"))
        baked = m1(baked, "imageWithTintColor:", fg);
    if (baked && respondsTo(baked, "imageWithRenderingMode:"))
        baked = mLong(baked, "imageWithRenderingMode:", 1); /* AlwaysOriginal 锁色 */
    if (!baked) baked = img;
    CGSize_t isz = respondsTo(baked, "size")
        ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(baked, S("size"))
        : (CGSize_t){20, 20};
    CGRect_t bf = frameOf(b);
    double bw = bf.size.w > 4 ? bf.size.w : 40.0;
    double bh = bf.size.h > 4 ? bf.size.h : 40.0;
    if (!ov) {
        ov = initFrame(C("UIImageView"),
                       RECT((bw - isz.w) / 2.0, (bh - isz.h) / 2.0, isz.w, isz.h));
        if (!ov) return;
        v1Long(ov, "setTag:", 987002L);
        vBool(ov, "setUserInteractionEnabled:", 0); /* 不挡点按/长按拖动 */
        v1Long(ov, "setAutoresizingMask:", 45); /* 四边弹性边距恒居中 */
        v1(b, "addSubview:", ov);
    } else {
        vR(ov, "setFrame:", RECT((bw - isz.w) / 2.0, (bh - isz.h) / 2.0, isz.w, isz.h));
    }
    vBool(ov, "setHidden:", 0);
    mD(ov, "setAlpha:", 1.0);
    v1(ov, "setImage:", baked);
    v1(b, "bringSubviewToFront:", ov);
}
static void dbBottomGlassBtnColor(id_t b, id_t fg) {
    if (!fg) fg = ceAccent();
    if (!b) return;
    { static int logged; if (!logged) { logged = 1; crumbLog("bottom.iconoverlay 底部按钮玻璃底+彩色图标叠层锁色 长按折射"); } }
    /* 先摘旧版塞进按钮的玻璃子层,防继续盖图标 */
    { id_t subs = respondsTo(b, "subviews") ? m0(b, "subviews") : NULL;
      unsigned long n = subs ? countOf(subs) : 0;
      for (unsigned long i = 0; i < n; i++) {
          id_t sv = atIndex(subs, i);
          if (sv && respondsTo(sv, "tag") &&
              ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987001L)
              v0(sv, "removeFromSuperview");
      } }
    id_t img = respondsTo(b, "currentImage") ? m0(b, "currentImage") : NULL;
    id_t ttl = respondsTo(b, "currentTitle") ? m0(b, "currentTitle") : NULL;
    const char *tt = ttl ? utf8(ttl) : "";
    int hasTitle = tt && tt[0];
    id_t cfgCls = K("UIButtonConfiguration");
    if (!UIAccessibilityIsReduceTransparencyEnabled() && cfgCls &&
        respondsTo(cfgCls, "glassButtonConfiguration") &&
        respondsTo(b, "setConfiguration:")) {
        id_t cfg = m0(cfgCls, "glassButtonConfiguration");
        if (cfg) {
            if (respondsTo(cfg, "setCornerStyle:")) v1Long(cfg, "setCornerStyle:", 4); /* Capsule */
            if (respondsTo(cfg, "setBaseForegroundColor:"))
                v1(cfg, "setBaseForegroundColor:", fg);
            /* 11:53真机仍黑:符号图进配置被系统重绘成黑,烘色也冲掉。
               配置不带图(玻璃只做底),图标走独立叠层锁色 bottom.iconoverlay */
            if (respondsTo(cfg, "setImage:")) v1(cfg, "setImage:", NULL);
            if (respondsTo(cfg, "setTitle:"))
                v1(cfg, "setTitle:", hasTitle ? ttl : ns(""));
            if (hasTitle) {   /* 字号沿用按钮现字体,颜色锁蓝不被配置刷新冲掉 */
                id_t lbl0 = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
                id_t font0 = (lbl0 && respondsTo(lbl0, "font")) ? m0(lbl0, "font") : NULL;
                double fsz = (font0 && respondsTo(font0, "pointSize"))
                    ? mDouble(font0, "pointSize") : 15.5;
                id_t font = mDD(K("UIFont"), "systemFontOfSize:weight:", fsz, 0.30); /* 同问问字重 */
                id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
                if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
                if (attrs) m2(attrs, "setObject:forKey:", fg, ns("NSColor"));
                id_t at = m0((id_t)C("NSAttributedString"), "alloc");
                at = (at && respondsTo(at, "initWithString:attributes:"))
                    ? m2(at, "initWithString:attributes:", ttl, attrs) : NULL;
                if (at) { at = m0(at, "autorelease");
                          if (respondsTo(cfg, "setAttributedTitle:"))
                              v1(cfg, "setAttributedTitle:", at); }
            }
            if (respondsTo(cfg, "setContentInsets:")) {
                UIEdgeInsets_t ins = { 0, 4, 0, 4 };  /* 同问问 glassBtnConfig */
                ((void(*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
                    cfg, S("setContentInsets:"), ins);
            }
            v1(b, "setConfiguration:", cfg);
            v1(b, "setTintColor:", fg);
            mCN(b, "setTitleColor:forState:", fg, 0);
            mCN(b, "setTitleColor:forState:", fg, 1);   /* 长按/按压不丢色 */
            v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* ai.db75 快捷胶囊全透明底只留液态玻璃配置 */
            vBool(b, "setOpaque:", 0);
            vBool(b, "setClipsToBounds:", 0);   /* 长按透镜不被切割,同问问 bottom.longpress */
            { id_t bl3 = m0(b, "layer"); if (bl3) vBool(bl3, "setMasksToBounds:", 0); }
            { id_t iv = respondsTo(b, "imageView") ? m0(b, "imageView") : NULL;
              if (iv) vBool(iv, "setHidden:", 1); /* 配置图已摘,防黑图残影 */ }
            dbBottomIconOverlay(b, img, fg);
            return;
        }
    }
    /* 回退(降低透明度/无系统玻璃配置):玻璃垫底后把图标/文字提到最前并锁蓝 */
    if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
    applyGlass(b, 20.0, ceCard(), 0.10, 1, ceCard());
    roundView(b, 20.0);   /* 回退也不裁长按透镜 bottom.longpress */
    vBool(b, "setClipsToBounds:", 0);
    v1(b, "setTintColor:", fg);
    mCN(b, "setTitleColor:forState:", fg, 0);
    mCN(b, "setTitleColor:forState:", fg, 1);
    { id_t iv = respondsTo(b, "imageView") ? m0(b, "imageView") : NULL;
      if (iv) vBool(iv, "setHidden:", 1); }
    dbBottomIconOverlay(b, img, fg);
    {
      id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
      if (lbl) { vBool(lbl, "setHidden:", 0); mD(lbl, "setAlpha:", 1.0);
                 v1(lbl, "setTextColor:", fg);
                 v1(b, "bringSubviewToFront:", lbl); } }
}
static void dbBottomGlassBtn(id_t b) { dbBottomGlassBtnColor(b, ceAccent()); }
/* build271 左圆不闪:玻璃圆常驻(麦克风钮),发送钮透明叠其上只换
   图标叠层。旧版两颗玻璃钮同位互换hidden+ceSwapIn(opacity0->1/
   scale0.86)+ceCrossfade+每次setConfiguration重套玻璃,输入首字
   左圆必闪一下。现只换987002图标叠层图,不碰configuration/
   hidden/alpha/transform,玻璃本体一帧不动。 */
static id_t dbLeftOverlay273(id_t b) {
    if (!b) return NULL;
    id_t subs = respondsTo(b, "subviews") ? m0(b, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && respondsTo(sv, "tag") &&
            ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987002L)
            return sv;
    }
    return NULL;
}
static void dbLeftIcon271(id_t b, const char *sym, double pt) {
    if (!b) return;
    id_t im = sym ? sfSymbol(sym, pt) : NULL;
    /* build273 双向过渡:同叠层换图(↑↔■/声波↔键盘)先挂fade,
       只动图标叠层,常驻玻璃圆不参与不闪 */
    { id_t ov273 = dbLeftOverlay273(b);
      if (ov273 && im && !mBool0(ov273, "isHidden")) {
          id_t layer273 = m0(ov273, "layer");
          id_t cls273 = K("CATransition");
          if (layer273 && cls273 && respondsTo(cls273, "animation") &&
              respondsTo(layer273, "addAnimation:forKey:")) {
              id_t tr273 = m0(cls273, "animation");
              if (tr273) { ceAnim120(tr273);
                  v1(tr273, "setType:", ns("fade"));
                  mD(tr273, "setDuration:", 0.12); /* build304 残影:左圆换图fade减半,双图重叠窗缩短 */
                  mD(tr273, "setBeginTime:", ceAnimBeginTime(0.0));
                  id_t tf273 = ceEaseCurve(0);
                  if (tf273) v1(tr273, "setTimingFunction:", tf273);
                  m2(layer273, "addAnimation:forKey:", tr273,
                     ns("build273.left.icon.fade")); } } } }
    mCN(b, "setImage:forState:", im, 0);
    { id_t iv = respondsTo(b, "imageView") ? m0(b, "imageView") : NULL;
      if (iv) vBool(iv, "setHidden:", 1); /* 只显锁色叠层,防双图 */ }
    /* build284 主题色统一(用户改令:不是统一固定色,是统一主题色):
       左圆(声波/键盘/↑/■)唯一色源ceAccent,经典蓝主题=蓝、
       其他主题=该主题色、黑色主题=黑/深色提亮;不再ceSel262
       经典蓝墨色例外,否则有时蓝有时黑 */
    dbBottomIconOverlay(b, im, ceAccent());
}
static void dbLeftOverlayHidden271(id_t b, int hid) {
    id_t ov = dbLeftOverlay273(b);
    if (ov) vBool(ov, "setHidden:", hid);
}
/* build273 双向过渡:声波↔发送两叠层同拍交叉淡化(0.24s easeInOut),
   正反向同一曲线同一时长;玻璃圆常驻不动。布局已定终hidden后调用,
   动画期两叠层都显、alpha从旧态到新态,下轮布局再按终态藏退场件。 */
static void dbLeftBidirectional273(int oldState, int newState) {
    if (oldState < 0 || oldState == newState || !g_dbMicBtn || !g_dbSendBtn)
        return;
    id_t micOv = dbLeftOverlay273(g_dbMicBtn);
    id_t sendOv = dbLeftOverlay273(g_dbSendBtn);
    if (!micOv || !sendOv) return;
    double micFrom = oldState == 0 ? 1.0 : 0.0;
    double sendFrom = oldState == 0 ? 0.0 : 1.0;
    double micTo = newState == 0 ? 1.0 : 0.0;
    double sendTo = newState == 0 ? 0.0 : 1.0;
    if (micFrom == micTo && sendFrom == sendTo) return; /* ↑↔■走叠层fade */
    vBool(micOv, "setHidden:", 0); vBool(sendOv, "setHidden:", 0);
    mD(micOv, "setAlpha:", micFrom); mD(sendOv, "setAlpha:", sendFrom);
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls, "animateWithDuration:delay:options:animations:completion:")) {
        mD(micOv, "setAlpha:", micTo); mD(sendOv, "setAlpha:", sendTo);
        return;
    }
    /* build304 残影根因:两叠层同拍交叉淡化中段双图同显=残影。
       改先后淡化:退场0.10s先走,入场延迟0.08s再进,任一时刻
       至多一图占主导,不双影;玻璃圆仍常驻不动。 */
    unsigned long optsOut304 = (1UL << 16) | (1UL << 2) | (1UL << 1);   /* DawnUI 退场 dawn-exit */
    unsigned long optsIn304 = (2UL << 16) | (1UL << 2) | (1UL << 1);    /* DawnUI 入场 easeOut 近似弹簧尾 */
    id_t outOv304 = micTo > micFrom ? sendOv : micOv;
    id_t inOv304 = micTo > micFrom ? micOv : sendOv;
    double outTo304 = micTo > micFrom ? sendTo : micTo;
    double inTo304 = micTo > micFrom ? micTo : sendTo;
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        0.10, 0.0, optsOut304, (void *)^{
            mD(outOv304, "setAlpha:", outTo304);
        }, NULL);
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        0.14, 0.08, optsIn304, (void *)^{
            mD(inOv304, "setAlpha:", inTo304);
        }, NULL);
    crumbLog("build304 左圆先后淡化不残影 %d->%d", oldState, newState);
}
/* build335 左上角未读徽标置顶:徽标(35e建,g_musePage子层,压汉堡钮
   右上角)不在下方提层名单,每轮布局汉堡钮(实底ceCard)/头像组/
   展开层(tag987020)后提即把徽标下半压住;aiUnreadTopSync只在
   未读变化时bring一次,挡不住下一轮布局。修:每轮提层收尾把徽标
   再提最前+layer zPosition 900(高于头像/展开/网页层z0,低于确认
   弹窗mask z9999),此后任何同父提层(网页展开36b再提汉堡钮等)
   都压不过z;抽屉开徽标随g_musePage transform同移,dock在root
   底部不重叠,主题切换不改层级。只动徽标层级/宽度,不动左上角
   按钮位置/动画/圆角数值。指针前向声明(定义35e,同g_musePage
   16/18前向口径);徽标retain常驻,superview不是当前页不发提层。 */
static id_t g_aiTopUnreadBadge;   /* 前向(定义35e):左上角未读徽标 */
static void dbTopUnreadBadgeFront335(void) {
    if (!g_musePage || !g_aiTopUnreadBadge) return;
    if (m0(g_aiTopUnreadBadge, "superview") != g_musePage) return;
    /* 数字完整不裁切:99+三字原宽26+1.8边框贴边,扩到34右缘锚定
       原位只向左扩,高18/圆角半径h/2不变;行断改裁剪防省略号,
       字号自适应只作仍超宽时的兜底(正常不触发)。 */
    const char *tx = utf8(m0(g_aiTopUnreadBadge, "text"));
    unsigned long tl = tx ? strlen(tx) : 0;
    double wantW = tl >= 3 ? 34.0 : (tl == 2 ? 26.0 : 18.0);
    CGRect_t bf = frameOf(g_aiTopUnreadBadge);
    if (bf.size.w < wantW - 0.5 && bf.size.h > 0) {
        vR(g_aiTopUnreadBadge, "setFrame:",
           RECT(bf.origin.x + bf.size.w - wantW, bf.origin.y,
                wantW, bf.size.h));
        roundView(g_aiTopUnreadBadge, bf.size.h / 2.0);
    }
    v1Long(g_aiTopUnreadBadge, "setLineBreakMode:", 2); /* ByClipping */
    vBool(g_aiTopUnreadBadge, "setAdjustsFontSizeToFitWidth:", 1);
    if (respondsTo(g_aiTopUnreadBadge, "setMinimumScaleFactor:"))
        mD(g_aiTopUnreadBadge, "setMinimumScaleFactor:", 0.8);
    { id_t bl = m0(g_aiTopUnreadBadge, "layer");
      if (bl && respondsTo(bl, "setZPosition:"))
          mD(bl, "setZPosition:", 900.0); }
    v1(g_musePage, "bringSubviewToFront:", g_aiTopUnreadBadge);
}
/* 悬浮顶部:头像/名状态胶囊/左右按钮浮在滚动区之上,消息透过玻璃滑过不割开 */
static void dbBringHeaderFront(void) {
    if (!g_musePage) return;
    id_t front[19] = { g_dbQuickBar, g_dbTray, g_dbInputBar, g_dbBanner,
                       g_dbTopCap, g_dbTitleLabel, g_dbStatus, g_dbTopSubTap,
                       g_dbAvatarBackdrop, g_dbTitleAvatar, g_dbAvatarRing, /* build386 时间圈62<头像68,必须在头像之上否则全被盖 */
                       g_dbAvatarDot, g_dbAvatarConnBadge,
                       g_dbTopLeft, g_dbTopRight, g_dbWebCloseBtn,
                       g_dbAvatarTap, g_dbVoiceBtn, g_dbCloudTopBtn };
    /* cloud.topfront:云电脑钮提层防全屏滚动区/气泡盖住吃点(喇叭已移除留空位) */
    /* 实时头像托管中(菜单/切换面板 chip 内)不提层回页;宿主已离窗则恢复顶部 */
    if (g_dbTitleAvatar && m0(g_dbTitleAvatar, "superview") &&
        m0(g_dbTitleAvatar, "superview") != g_musePage &&
        !m0(g_dbTitleAvatar, "window"))
        aiAvatarLiveRestore();
    for (int i = 0; i < 19; i++) {
        /* 浏览器移植(3.0 build186):网页版浮最上层,展开时头像+状态胶囊组
           已按 sixai 原动画退让,不再被每轮布局提回压住网页窗;
           快捷/输入/左右钮照常提层。几何/动画不改,只改层级接线。 */
        if (g_dbWebVisible && i >= 4 && i <= 12) continue;
        if (g_dbWebVisible && i == 16) continue;   /* 头像点按层同组退让 */
        if (front[i] && m0(front[i], "superview") == g_musePage)
            v1(g_musePage, "bringSubviewToFront:", front[i]);
    }
    /* 网页版/收起按钮浮最上层不被气泡压:左右上角最后再提一次
       (对话面板/弹窗仍在其上,见下) */
    if (g_dbTopLeft && m0(g_dbTopLeft, "superview") == g_musePage)
        v1(g_musePage, "bringSubviewToFront:", g_dbTopLeft);
    if (g_dbTopRight && m0(g_dbTopRight, "superview") == g_musePage)
        v1(g_musePage, "bringSubviewToFront:", g_dbTopRight);
    if (g_dbCloudTopBtn && m0(g_dbCloudTopBtn, "superview") == g_musePage)
        v1(g_musePage, "bringSubviewToFront:", g_dbCloudTopBtn);
    /* build335 展开层(tag987020)提回原生控件之上:旧版每轮布局
       把头像/快捷栏/输入栏提 front 压住展开卡=重叠抢点;展开卡
       frame 已避让三者,层级在其上只保展开内容完整可点 */
    { id_t subs = m0(g_musePage, "subviews");
      unsigned long sn = subs ? countOf(subs) : 0;
      for (unsigned long si = 0; si < sn; si++) {
          id_t sv = atIndex(subs, si);
          if (sv && respondsTo(sv, "tag") &&
              (long)m0(sv, "tag") == 987020L)
              v1(g_musePage, "bringSubviewToFront:", sv);
      } }
    /* conv.topmost:布局每轮提悬浮头后,对话列表面板再提回最顶层盖头像/输入栏/dock */
    if (g_dbConvPanel) { id_t sup = m0(g_dbConvPanel, "superview");
        if (sup) v1(sup, "bringSubviewToFront:", g_dbConvPanel); }
    /* 确认弹窗在菜单面板之上:布局提面板后把弹窗再提回最顶,不压底层 */
    if (g_dbDlgMask) { id_t sup = m0(g_dbDlgMask, "superview");
        if (sup) v1(sup, "bringSubviewToFront:", g_dbDlgMask); }
    dbAvatarAnimRefresh();   /* 切回页面/重排后补回被系统清掉的头像动画 */
    dbTopUnreadBadgeFront335();   /* build335 收尾置顶:展开层/头像层提层后不压徽标 */
}
static int g_dbTrayAnimNext, g_dbInputAnimNext;
static void dbPopAnim(id_t v, double delay) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t tf = ceEaseCurve(1);
    id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_OPEN, delay, 0, 0);
    if (op && tf) v1(op, "setTimingFunction:", tf);
    if (op) m2(layer, "addAnimation:forKey:", op, ns("pop.op"));
    id_t ty = basicAnim("transform.translation.y", numd(12.0), numd(0.0), CE_TOOL_OPEN, delay, 0, 0);
    if (ty && tf) v1(ty, "setTimingFunction:", tf);
    if (ty) m2(layer, "addAnimation:forKey:", ty, ns("pop.y"));
    id_t sc = basicAnim("transform.scale", numd(0.94), numd(1.0), CE_TOOL_OPEN, delay, 0, 0);
    if (sc && tf) v1(sc, "setTimingFunction:", tf);
    if (sc) m2(layer, "addAnimation:forKey:", sc, ns("pop.sc"));
}
static void dbToolAdaptiveLayout(void);   /* 35e build335 */
static double g_dbToolAdaptDur = 0.0;
static void dbChatLayout(void);
static void dbChatLayoutAnimated(void) {
    id_t views[3] = { g_dbInputBar, g_dbQuickBar, g_dbTray }; /* 附件托盘在快捷栏上方左侧,随栏一起动画 tray.aboveQuick */
    CGRect_t oldF[3]; int had[3];
    for (int i = 0; i < 3; i++) { had[i] = views[i] && m0(views[i], "superview") != NULL;
        oldF[i] = had[i] ? frameOf(views[i]) : (CGRect_t){{0,0},{0,0}}; }
    dbChatLayout();
    for (int i = 0; i < 3; i++) {
        if (!had[i] || !views[i]) continue;
        CGRect_t nf = frameOf(views[i]);
        if (fabs(nf.origin.y - oldF[i].origin.y) < 0.5 &&
            fabs(nf.size.h - oldF[i].size.h) < 0.5) continue;
        vR(views[i], "setFrame:", oldF[i]);
        animFrameEase(views[i], nf, CE_TOOL_OPEN, 1);
    }
}
/* 名状态胶囊跟随内容自适应(12:13截图红圈):旧版写死196宽,
   "楚雨荨/已登录·连接成功"只占中间一小截,两边大片空玻璃。
   现按名字/状态两行实测文字宽取大者+左右内边距定宽,居中;
   状态变长(思考中秒数/网络未通长句)胶囊平滑长宽,变短收窄,
   不再写死。文字居中不拉伸,只动玻璃胶囊和点按层。 cap.fit */
static double dbTopCapFitW(double W) {
    /* ai.db70 胶囊固定宽:不再随名字/状态morph重排掉帧,固定196(窄屏钳W-216),
       文字在固定宽内居中截断,切AI/状态变胶囊几何恒定不闪 */
    double capW = 196.0;
    double maxW = W - 216.0;
    if (maxW < 132.0) maxW = 132.0;
    if (capW > maxW) capW = maxW;
    return capW;
}
/* 状态胶囊变宽闪屏根治(12:21真机:从小变大/从大变小都闪屏卡一下):
   旧版 animFrameEase 动画玻璃宿主 bounds.size——UIGlassEffect 每帧按新
   bounds 重采样 backdrop+阴影离屏重绘,120帧下掉帧卡一下;玻璃子层靠
   autoresizing 瞬跳终宽、名字/状态文字也瞬跳终宽(长文先整行冒出小胶囊
   外、短文先截断),只有外框在补间,三者不同步=闪。shadowPath 还停在
   建页196宽,影子与胶囊对不上。改同气泡生长/弹窗展开的合成变形:
   终宽一次定格(玻璃 bounds 不再变、不重采样),玻璃+点按层走
   transform.scale.x 从旧视觉宽变形到终宽(纯合成,折射随形拉伸同液态
   变形);文字不拉伸,走遮罩同曲线揭示/收拢(变大逐字露出、变小逐字
   收进,不先冒出/先截断);阴影路径同步终宽随形缩放。 cap.morph */
static int g_dbCapFitGen;
static double g_dbCapFitToW = -1.0, g_dbCapFitCapY = -1.0, g_dbCapFitPageW = 0.0;
static double dbCapVisualW(id_t v, double modelW) {
    id_t layer = v ? m0(v, "layer") : NULL;
    id_t pres = (layer && respondsTo(layer, "presentationLayer"))
        ? m0(layer, "presentationLayer") : NULL;
    if (pres) { CGRect_t pf = frameOf(pres);
        if (pf.size.w > 0) return pf.size.w; }   /* 连变时从当前视觉宽接续,不跳 */
    return modelW;
}
static void dbCapFitClear(void) {
    id_t labs[2] = { g_dbTitleLabel, g_dbStatus };
    for (int i = 0; i < 2; i++) {
        id_t l = labs[i] ? m0(labs[i], "layer") : NULL;
        if (l && respondsTo(l, "setMask:")) v1(l, "setMask:", NULL);
    }
    id_t vs[2] = { g_dbTopCap, g_dbTopSubTap };
    for (int i = 0; i < 2; i++) {
        id_t l = vs[i] ? m0(vs[i], "layer") : NULL;
        if (l && respondsTo(l, "removeAnimationForKey:")) {
            v1(l, "removeAnimationForKey:", ns("capfit.scalex"));
            v1(l, "removeAnimationForKey:", ns("capfit.corner"));
        }
    }
}
static void onCapFitDone(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = (obj && respondsTo(obj, "intValue")) ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_dbCapFitGen || g_dbCapFitToW <= 0) return;   /* 已被新变形接管 */
    double capW = g_dbCapFitToW, capY = g_dbCapFitCapY, W = g_dbCapFitPageW;
    g_dbCapFitToW = -1.0;
    dbCapFitClear();   /* 遮罩/变形动画收尾,文字落终宽不再被裁 */
    if (g_dbTitleLabel) vR(g_dbTitleLabel, "setFrame:",
        RECT((W - (capW - 16.0)) / 2.0, capY + 13.0 * ceSlimScale272(W), capW - 16.0, 20));
    if (g_dbStatus) vR(g_dbStatus, "setFrame:",
        RECT((W - (capW - 16.0)) / 2.0, capY + 34.0 * ceSlimScale272(W), capW - 16.0, 15));
}
static void dbCapScaleX(id_t v, double sx, int cornerComp) {
    id_t layer = v ? m0(v, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t tf = ceEaseCurve(1);   /* 同原变宽的开启曲线,节奏不变 */
    id_t a = basicAnim("transform.scale.x", numd(sx), numd(1.0),
                       CE_TOOL_CLOSE, 0.0, 0, 0);
    if (a) { if (tf) v1(a, "setTimingFunction:", tf);
             m2(layer, "addAnimation:forKey:", a, ns("capfit.scalex")); }
    if (cornerComp) {   /* 横向缩放把26圆角压扁/拉长,反向补偿同气泡 */
        double rFrom = 26.0 / sx; if (rFrom > 31.0) rFrom = 31.0;
        if (rFrom < 9.0) rFrom = 9.0;
        mD(layer, "setCornerRadius:", 26.0);
        id_t ca = basicAnim("cornerRadius", numd(rFrom), numd(26.0),
                            CE_TOOL_CLOSE, 0.0, 0, 0);
        if (ca) { if (tf) v1(ca, "setTimingFunction:", tf);
                  m2(layer, "addAnimation:forKey:", ca, ns("capfit.corner")); }
    }
}
static void dbCapLabelMask(id_t label, double labelW, double fromW,
                           double toW, double h) {
    id_t layer = label ? m0(label, "layer") : NULL;
    if (!layer || !respondsTo(layer, "setMask:")) return;
    id_t mask = respondsTo(layer, "mask") ? m0(layer, "mask") : NULL;
    if (!mask) {
        mask = m0(m0(K("CALayer"), "alloc"), "init");
        if (!mask) return;
        id_t black = m0(K("UIColor"), "blackColor");
        if (black) v1(mask, "setBackgroundColor:", m0(black, "CGColor"));
        mD(mask, "setCornerRadius:", 6.0);
        v1(layer, "setMask:", mask);
    }
    /* 模型层定格终宽,动画只走 bounds.size 合成裁切,文字本体不拉伸 */
    vR(mask, "setFrame:", RECT((labelW - toW) / 2.0, 0, toW, h));
    id_t a = basicAnim("bounds.size", valSize((CGSize_t){fromW, h}),
                       valSize((CGSize_t){toW, h}), CE_TOOL_CLOSE, 0.0, 0, 0);
    if (a) { id_t tf = ceEaseCurve(1);
             if (tf) v1(a, "setTimingFunction:", tf);
             m2(mask, "addAnimation:forKey:", a, ns("capfit.mask")); }
}


/* build260 输入栏按钮动画重做(对视频逐帧):旧版整栏ceCrossfade淡入+
   缩放0.86、胶囊宽/表情圆/快捷栏hidden瞬跳,视频全没有。视频口径:
   整栏随键盘/面板同拍平移,胶囊宽平滑伸缩,表情图标从胶囊内滑出
   成独立圆(回程滑回),左图标原地换形不缩放,文字/按住说话只交叉
   淡化,面板开时胶囊内表情换键盘图标,关面板面板下滑不瞬隐。
   统一0.30s easeInOut一拍:快照旧帧->布局取终帧->同曲线动画。 */
static int g_dbBtnGen260, g_dbEmojiTrans260; /* 1面板升 2面板降 */
static double g_dbBtnAnimUntil260;
static int g_dbBtnFinalPass303; /* build303 dbBtnRun取终帧那一趟布局放行写帧 */
static double g_dbKbAnimUntil338; /* build338 键盘动画期布局守卫截止 */
static double g_dbKbTarget338 = -1; /* build338 键盘动画目标高去重 */
static int g_dbSuppressCore305; /* build305 取终帧不推消息inset,气泡不先跳终位再回旧位 */
void daCoreLayoutChatAnim305(double dur305);
static void dbChatLayout(void);
/* build325 +面板开合:布局取终inset但抑制消息表先跳,同runloop
   按面板动画时长推终值,气泡与快捷栏同拍升/落。 */
void dbChatLayoutAnim325(double dur325) {
    g_dbSuppressCore305 = 1; dbChatLayout(); g_dbSuppressCore305 = 0;
    daCoreLayoutChatAnim305(dur325);
}
static CGRect_t g_dbEmojiPanelPres303; static int g_dbEmojiPanelPresValid303;
static id_t g_dbBtnViews260[12];
static CGRect_t g_dbBtnOldF260[12]; static int g_dbBtnOldHid260[12];
static double g_dbBtnOldA260[12];
static void dbBtnViews260(void) {
    g_dbBtnViews260[0]=g_dbInputCapsule253; g_dbBtnViews260[1]=g_dbMicBtn;
    g_dbBtnViews260[2]=g_dbEmojiBtn253;    g_dbBtnViews260[3]=g_dbEmojiCircle254;
    g_dbBtnViews260[4]=g_dbHoldBtn254;     g_dbBtnViews260[5]=g_dbInput;
    g_dbBtnViews260[6]=g_dbInputPh;        g_dbBtnViews260[7]=g_dbPlusBtn;
    g_dbBtnViews260[8]=g_dbSendBtn;        g_dbBtnViews260[9]=g_dbQuickBar;
    /* build303 跟随展开根因:中间这一坨(输入栏本体)不在动画名单,
       布局把barY瞬写终位=中间消失最底出现;快捷栏在名单但布局
       每轮重写终帧同样打断。输入栏+附件托盘一并入同拍动画,
       与面板顶边同曲线同时长跟随,不再瞬移。 */
    g_dbBtnViews260[10]=g_dbInputBar;      g_dbBtnViews260[11]=g_dbTray;
}
static void dbBtnSnap260(void) {
    dbBtnViews260();
    /* build303 连点改向:面板从呈现高度接续展开/收缩,不从0/满高跳起 */
    g_dbEmojiPanelPresValid303 = 0;
    if (g_dbEmojiPanel257 && !mBool0(g_dbEmojiPanel257,"isHidden") &&
        CACurrentMediaTime() < g_dbBtnAnimUntil260) {
        id_t ply = m0(g_dbEmojiPanel257,"layer");
        id_t ppr = (ply&&respondsTo(ply,"presentationLayer"))?m0(ply,"presentationLayer"):NULL;
        if (ppr) { CGRect_t pf = frameOf(ppr);
            if (pf.size.w>0) { g_dbEmojiPanelPres303 = pf;
                               g_dbEmojiPanelPresValid303 = 1; } }
    }
    for (int i=0;i<12;i++) { id_t v=g_dbBtnViews260[i];
        g_dbBtnOldF260[i]=v?frameOf(v):(CGRect_t){{0,0},{0,0}};
        /* 连点改向从呈现帧接续,不从模型终帧跳起(同animFrameEase) */
        id_t ly=v?m0(v,"layer"):NULL;
        id_t pr=(ly&&respondsTo(ly,"presentationLayer"))?m0(ly,"presentationLayer"):NULL;
        if (pr) { CGRect_t pf=frameOf(pr);
            if (pf.size.w>0&&pf.size.h>0) g_dbBtnOldF260[i]=pf; }
        g_dbBtnOldHid260[i]=(!v||mBool0(v,"isHidden"))?1:0;
        g_dbBtnOldA260[i]=1.0;
        if (pr && respondsTo(pr,"opacity"))
            g_dbBtnOldA260[i]=(double)((float (*)(id_t,SEL_T))objc_msgSend)(pr,S("opacity")); /* 改向淡化接续不跳alpha,opacity是float */
        else if (v && respondsTo(v,"alpha"))
            g_dbBtnOldA260[i]=mDouble(v,"alpha"); }
}
static int dbBtnIs260(id_t v) {
    if (!v || CACurrentMediaTime()>=g_dbBtnAnimUntil260) return 0;
    dbBtnViews260();
    for (int i=0;i<12;i++) if (g_dbBtnViews260[i]==v) return 1;
    return 0;
}
static void dbBtnHidden260(id_t v,int hid) {
    if (!v) return;
    if (hid && dbBtnIs260(v)) return; /* 动画中不许布局把退场件瞬隐 */
    vBool(v,"setHidden:",hid);
}
static void onBtnAnimDone260(id_t self,SEL_T cmd,id_t obj) {
    (void)self;(void)cmd;
    int gen=(obj&&respondsTo(obj,"intValue"))?(int)mLL(obj,"intValue"):-1;
    if (gen!=g_dbBtnGen260) return;
    g_dbBtnAnimUntil260=0; g_dbEmojiTrans260=0;
    dbBtnViews260();
    for (int i=0;i<12;i++) if (g_dbBtnViews260[i])
        mD(g_dbBtnViews260[i],"setAlpha:",1.0);
    if (g_dbEmojiPanel257 && !g_dbEmojiOpen257)
        vBool(g_dbEmojiPanel257,"setHidden:",1);
    dbChatLayout(); /* 终态hidden/帧一次定格 */
    crumbLog("build260 输入栏按钮动画收尾 gen=%d",gen);
}
static void dbBtnRun260(void) {
    dbBtnViews260();
    int gen=++g_dbBtnGen260;
    g_dbBtnAnimUntil260=CACurrentMediaTime()+0.40;
    /* build303 消息inset同拍跟随:旧inset先记,终帧布局后回旧值再
       在动画块里推终值,末条气泡随快捷栏一起升/降不瞬跳 */
    double oldBot303=g_dbBottomInset, oldTop303=g_dbTopInset;
    g_dbSuppressCore305=1;
    g_dbBtnFinalPass303=1; dbChatLayout(); g_dbBtnFinalPass303=0;
    g_dbSuppressCore305=0;
    double newBot303=g_dbBottomInset, newTop303=g_dbTopInset;
    CGRect_t toF[12],fromF[12],endF[12]; double fromA[12],toA[12]; int show[12];
    for (int i=0;i<12;i++) { id_t v=g_dbBtnViews260[i];
        toF[i]=v?frameOf(v):(CGRect_t){{0,0},{0,0}};
        int newHid=(!v||mBool0(v,"isHidden"))?1:0;
        /* 布局守卫下退场件仍显,终hidden按状态重判:帧外推断不可靠,
           用旧显+新帧:hold/input/emoji对互斥由下方特判,其余以
           isHidden为准(入场件布局已显,退场件守卫未隐) */
        show[i]=(v&&(!g_dbBtnOldHid260[i]||!newHid))?1:0;
        fromF[i]=g_dbBtnOldHid260[i]?toF[i]:g_dbBtnOldF260[i];
        endF[i]=toF[i];
        fromA[i]=g_dbBtnOldHid260[i]?0.0:g_dbBtnOldA260[i];
        toA[i]=newHid?0.0:1.0;
        if (g_dbBtnOldHid260[i]&&newHid) show[i]=0;
    }
    /* 退场判定修正:守卫使退场件isHidden=0,toA误判1。按模式互斥定终态 */
    int holdNow=g_dbHoldVoice254?1:0;
    toA[3]=holdNow?1.0:0.0;                 /* 表情圆只在按住模式 */
    toA[4]=holdNow?1.0:0.0;                 /* 按住胶囊 */
    toA[2]=holdNow?0.0:1.0;                 /* 胶囊内表情/键盘 */
    toA[5]=holdNow?0.0:1.0;                 /* 输入框 */
    if (holdNow) toA[6]=0.0;                /* 占位 */
    toA[9]=holdNow?0.0:1.0;                 /* 快捷栏 */
    if (g_dbRightState==0||holdNow) toA[8]=0.0; /* 发送 */
    for (int i=0;i<12;i++) if (g_dbBtnViews260[i]&&toA[i]>0) show[i]=1;
    /* 表情图标滑出/滑回:两件同中心互换位,玻璃圆淡入淡出 */
    if (!g_dbBtnOldHid260[2]&&holdNow) {
        CGRect_t o=g_dbBtnOldF260[2];
        fromF[3]=RECT(o.origin.x+o.size.w/2-27,o.origin.y+o.size.h/2-27,54,54);
        endF[2]=toF[3]; fromA[3]=0.0;
    } else if (!g_dbBtnOldHid260[3]&&!holdNow) {
        CGRect_t o=g_dbBtnOldF260[3];
        fromF[2]=RECT(o.origin.x+o.size.w/2-20,o.origin.y+o.size.h/2-20,40,40);
        endF[3]=toF[2]; fromA[2]=0.0;
    }
    /* build304 残影根因:快捷栏退场下滑16pt+整栏0.34s交叉淡化,
       玻璃胶囊先融进浅底、紫字后消失,下滑又拖过消息底排
       (复制/朗读/运行)=文字残影重叠。改原地先后淡化:
       退场不下滑、入场不上滑,alpha见下方先后淡化。 */
    if (toA[9]==0.0&&!g_dbBtnOldHid260[9])
        endF[9]=g_dbBtnOldF260[9];
    if (toA[9]>0&&g_dbBtnOldHid260[9])
        fromF[9]=toF[9];
    /* build303 托盘入场从跟随位淡入:与输入栏同位移,不在终位冒出 */
    if (show[11] && g_dbBtnOldHid260[11] && toA[11]>0)
        fromF[11]=RECT(toF[11].origin.x,
                       toF[11].origin.y-(endF[10].origin.y-fromF[10].origin.y),
                       toF[11].size.w,toF[11].size.h);
    /* 面板同拍展开/收缩 build303:底边钉dock上方8pt恒定,只长高/
       收缩,顶边升/降,内容裁剪揭示;旧版整块下滑盖dock再消失。
       输入栏底恒贴面板顶边上方同曲线跟随(终态留8,始态留4)。 */
    id_t panel=g_dbEmojiPanel257; CGRect_t pFrom={{0,0},{0,0}},pTo={{0,0},{0,0}};
    int panelAnim=(panel&&g_dbEmojiTrans260!=0)?1:0;
    if (panelAnim) { CGRect_t pFull=frameOf(panel);
        double pBot=pFull.origin.y+pFull.size.h;
        if (g_dbEmojiPanelPresValid303)
            pBot=g_dbEmojiPanelPres303.origin.y+g_dbEmojiPanelPres303.size.h;
        if (g_dbEmojiTrans260==1) { pTo=pFull;
            pFrom=g_dbEmojiPanelPresValid303 ? g_dbEmojiPanelPres303
                  : RECT(pTo.origin.x,pBot,pTo.size.w,0.0);
        } else { pFrom=g_dbEmojiPanelPresValid303 ? g_dbEmojiPanelPres303 : pFull;
            pTo=RECT(pFrom.origin.x,pBot,pFrom.size.w,0.0); }
        vBool(panel,"setHidden:",0); mD(panel,"setAlpha:",1.0);
        vBool(panel,"setClipsToBounds:",1); /* 收缩裁内容不溢到dock上 */
        vR(panel,"setFrame:",pFrom); }
    for (int i=0;i<12;i++) { id_t v=g_dbBtnViews260[i]; if (!v) continue;
        if (show[i]) { vBool(v,"setHidden:",0);
            vR(v,"setFrame:",fromF[i]); mD(v,"setAlpha:",fromA[i]); } }
    /* build304 残影:切按住/文字时inset旧版终帧布局即瞬改,消息
       底排立刻钻到还在淡出的快捷栏文字下重叠。inset一律先回
       旧值,面板同拍推终值,模式切换等退场淡化后延迟推终值。 */
    int insetAnim304 = fabs(newBot303-oldBot303)>0.5 ? 1 : 0;
    if (insetAnim304) {
        /* build305 气泡过渡:取终帧已抑制daCore,气泡还在旧位;
           只回宿主inset变量不反推消息表,下方主动画同拍推终值。 */
        g_dbBottomInset=oldBot303; g_dbTopInset=oldTop303;
        if (g_dbChatScroll && respondsTo(g_dbChatScroll,"setContentInset:")) {
            UIEdgeInsets_t ins303={oldTop303,0,oldBot303,0};
            ((void (*)(id_t,SEL_T,UIEdgeInsets_t))objc_msgSend)(
                g_dbChatScroll,S("setContentInset:"),ins303); }
    }
    id_t cls=K("UIView");
    if (!cls||!respondsTo(cls,"animateWithDuration:delay:options:animations:completion:")) {
        g_dbBtnAnimUntil260=0; g_dbEmojiTrans260=0; dbChatLayout(); return; }
    /* block捕获数组按值拷贝,同dbKbLayoutAnimated口径 */
    id_t v0=g_dbBtnViews260[0],v1=g_dbBtnViews260[1],v2=g_dbBtnViews260[2],
         v3=g_dbBtnViews260[3],v4=g_dbBtnViews260[4],v5=g_dbBtnViews260[5],
         v6=g_dbBtnViews260[6],v7=g_dbBtnViews260[7],v8=g_dbBtnViews260[8],
         v9=g_dbBtnViews260[9],v10=g_dbBtnViews260[10],v11=g_dbBtnViews260[11];
    CGRect_t e0=endF[0],e1=endF[1],e2=endF[2],e3=endF[3],e4=endF[4],
             e5=endF[5],e6=endF[6],e7=endF[7],e8=endF[8],e9=endF[9],
             e10=endF[10],e11=endF[11];
    double a0=toA[0],a1=toA[1],a2=toA[2],a3=toA[3],a4=toA[4],
           a5=toA[5],a6=toA[6],a7=toA[7],a8=toA[8],a9=toA[9],
           a10=toA[10],a11=toA[11];
    int s0=show[0],s1=show[1],s2=show[2],s3=show[3],s4=show[4],
        s5=show[5],s6=show[6],s7=show[7],s8=show[8],s9=show[9],
        s10=show[10],s11=show[11];
    /* build304 残影:alpha变化件不进主帧动画同拍交叉淡化(占位
       「可按住 转文字」与「按住 说话」同位双字、快捷紫字残留),
       主动画只走帧,alpha下方先后淡化。 */
    int g0=fabs(toA[0]-fromA[0])>0.01,g1=fabs(toA[1]-fromA[1])>0.01,
        g2=fabs(toA[2]-fromA[2])>0.01,g3=fabs(toA[3]-fromA[3])>0.01,
        g4=fabs(toA[4]-fromA[4])>0.01,g5=fabs(toA[5]-fromA[5])>0.01,
        g6=fabs(toA[6]-fromA[6])>0.01,g7=fabs(toA[7]-fromA[7])>0.01,
        g8=fabs(toA[8]-fromA[8])>0.01,g9=fabs(toA[9]-fromA[9])>0.01,
        g10=fabs(toA[10]-fromA[10])>0.01,g11=fabs(toA[11]-fromA[11])>0.01;
    id_t pan=panel; CGRect_t panTo=pTo; int panAnim=panelAnim;
    unsigned long opts=(2UL<<16)|(1UL<<2)|(1UL<<1); /* easeInOut+当前态+可交互 */
    if (insetAnim304) {
        /* build305 气泡过渡同拍:主动画启动前同runloop推终inset,
           消息表以同0.34 easeInOut跟随升/落(表情展开收缩/快捷栏
           消失出现同起同止),不再延迟0.10后突然顶/落。 */
        g_dbBottomInset=newBot303; g_dbTopInset=newTop303;
        daCoreLayoutChatAnim305(0.34);
    }
    ((void (*)(id_t,SEL_T,double,double,unsigned long,void*,void*))objc_msgSend)(
        cls,S("animateWithDuration:delay:options:animations:completion:"),
        0.34,0.0,opts,(void*)^{
            if (s0&&v0){vR(v0,"setFrame:",e0);if(!g0)mD(v0,"setAlpha:",a0);}
            if (s1&&v1){vR(v1,"setFrame:",e1);if(!g1)mD(v1,"setAlpha:",a1);}
            if (s2&&v2){vR(v2,"setFrame:",e2);if(!g2)mD(v2,"setAlpha:",a2);}
            if (s3&&v3){vR(v3,"setFrame:",e3);if(!g3)mD(v3,"setAlpha:",a3);}
            if (s4&&v4){vR(v4,"setFrame:",e4);if(!g4)mD(v4,"setAlpha:",a4);}
            if (s5&&v5){vR(v5,"setFrame:",e5);if(!g5)mD(v5,"setAlpha:",a5);}
            if (s6&&v6){vR(v6,"setFrame:",e6);if(!g6)mD(v6,"setAlpha:",a6);}
            if (s7&&v7){vR(v7,"setFrame:",e7);if(!g7)mD(v7,"setAlpha:",a7);}
            if (s8&&v8){vR(v8,"setFrame:",e8);if(!g8)mD(v8,"setAlpha:",a8);}
            if (s9&&v9){vR(v9,"setFrame:",e9);if(!g9)mD(v9,"setAlpha:",a9);}
            if (s10&&v10){vR(v10,"setFrame:",e10);if(!g10)mD(v10,"setAlpha:",a10);}
            if (s11&&v11){vR(v11,"setFrame:",e11);if(!g11)mD(v11,"setAlpha:",a11);}
            if (panAnim&&pan) vR(pan,"setFrame:",panTo);
            if (insetAnim304) { /* build305 旧滚动区inset同拍动画,消息表已同拍推 */
                if (g_dbChatScroll && respondsTo(g_dbChatScroll,"setContentInset:")) {
                    UIEdgeInsets_t ins303={newTop303,0,newBot303,0};
                    ((void (*)(id_t,SEL_T,UIEdgeInsets_t))objc_msgSend)(
                        g_dbChatScroll,S("setContentInset:"),ins303); } }
        },NULL);
    /* build304 先后淡化不残影:退场0.12s先走,入场延迟0.10s
       0.18s再进;同位双字/快捷紫字不再中段同显。 */
    for (int i=0;i<12;i++) { id_t v=g_dbBtnViews260[i];
        if (!v||!show[i]||fabs(toA[i]-fromA[i])<=0.01) continue;
        double aTo=toA[i]; int entering304=toA[i]>fromA[i]?1:0;
        unsigned long o304=entering304?((1UL<<16)|(1UL<<2)|(1UL<<1))
                                      :((2UL<<16)|(1UL<<2)|(1UL<<1));
        ((void (*)(id_t,SEL_T,double,double,unsigned long,void*,void*))objc_msgSend)(
            cls,S("animateWithDuration:delay:options:animations:completion:"),
            entering304?0.18:0.12,entering304?0.10:0.0,o304,(void*)^{
                mD(v,"setAlpha:",aTo);
            },NULL);
    }
    /* build305 删build304延迟推inset:延迟后短动画=气泡突然顶/落 */
    dbLater("doBtnAnimDone260:",mLong(K("NSNumber"),"numberWithInt:",gen),0.36);
    crumbLog("build305 气泡过渡同拍跟随 insetAnim=%d panel=%d bot=%.0f->%.0f",insetAnim304,panelAnim,oldBot303,newBot303);
    crumbLog("build304 残影先后淡化 insetAnim=%d panel=%d",insetAnim304,panelAnim);
    crumbLog("build303 跟随展开 输入栏跟面板顶边 panelH=%.0f->%.0f barY=%.0f->%.0f",
             pFrom.size.h,pTo.size.h,fromF[10].origin.y,endF[10].origin.y);
    crumbLog("build260 输入栏按钮动画 hold=%d emoji=%d trans=%d",
             holdNow,g_dbEmojiOpen257,g_dbEmojiTrans260);
}

/* build257 微信表情面板(视频看完):点表情钮开面板替键盘,最近使用+所有
   表情网格,底部删除+发送(空灰有字主题色);点输入框回键盘,面板开时
   点表情钮切回键盘;按住模式点表情圆先回文字模式再开面板 */
static const char *kEmoji257[] = {
 "😀","😁","😂","🤣","😊","😍","😘","😎","🤔","😅","😭","😡",
 "👍","👎","👏","🙏","💪","👌","✌️","🤝","❤️","💔","🔥","✨",
 "🎉","🎁","🌹","🍺","☕","🍚","🐶","🐱","🐷","🌞","🌙","⭐",
 "😴","🤒","😷","🥳","😱","🙄","😏","🤗","😇","🥰","😋","🤤",
 "🚗","✈️","🏠","💰","📱","💻","⏰","✅","❌","❓","💯","🆗"};
static char g_emojiRecent257[8][16]; static int g_emojiRecentN257;
/* build258 页签实功能:0搜索(分类筛选)1全部2收藏(长按切换,持久化)
   3自定义(持久化)4动物5添加(把输入框文字存自定义);面板与键盘同高 */
static int g_emojiTab258 = 1, g_emojiSearchCat258 = -1;
static double g_emojiKbH258 = 358.0; /* 上次键盘高,面板+dock=键盘高输入不跳 */
static char g_emojiFav258[32][32]; static int g_emojiFavN258 = -1;
static char g_emojiCustom258[32][64]; static int g_emojiCustomN258 = -1;
static const char *kEmojiAnimal258[] = {"🐶","🐱","🐭","🐹","🐰","🦊","🐻","🐼","🐨","🐯","🦁","🐮","🐷","🐸","🐵","🐔","🐧","🐦","🦆","🦉","🐴","🦄","🐝","🦋","🐢","🐙","🦀","🐠"};
static double dbEmojiPanelH258(void) {
    double h = g_emojiKbH258 - 108.0; /* 面板抬dock上,总高=键盘高 */
    if (h < 220.0) h = 220.0; if (h > 340.0) h = 340.0; return h;
}
static void dbEmojiListLoad258(char *arr, int stride, int *np, const char *key) {
    if (*np >= 0) return; *np = 0;
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    const char *t = ud ? utf8(m1(ud, "stringForKey:", ns(key))) : NULL;
    if (!t || !t[0]) return;
    char buf[4096]; snprintf(buf, sizeof(buf), "%s", t);
    for (char *tok = strtok(buf, "\n"); tok && *np < 32; tok = strtok(NULL, "\n"))
        if (tok[0]) { snprintf(arr + (*np) * stride, stride, "%s", tok); (*np)++; }
}
static void dbEmojiListSave258(char *arr, int stride, int n, const char *key) {
    char buf[4096]; buf[0] = 0;
    for (int i = 0; i < n; i++) { if (i) strncat(buf, "\n", sizeof(buf)-strlen(buf)-1);
        strncat(buf, arr + i * stride, sizeof(buf)-strlen(buf)-1); }
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (ud) m2(ud, "setObject:forKey:", ns(buf), ns(key));
}
static void dbEmojiLists258(void) {
    dbEmojiListLoad258(&g_emojiFav258[0][0], 32, &g_emojiFavN258, "emojiFav258");
    dbEmojiListLoad258(&g_emojiCustom258[0][0], 64, &g_emojiCustomN258, "emojiCustom258");
}
static int dbEmojiCat258(int i) { /* 搜索分类:0笑脸1手势爱心2庆祝食物3自然动物4物品符号 */
    if (i < 12) return 0; if (i < 24) return 1; if (i < 36) return 2;
    if (i < 48) return 0; return 4;
}
static void dbEmojiSendRefresh257(void) {
    if (!g_dbEmojiSend257) return;
    const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
    int has = (t && t[0]) ? 1 : 0;
    v1(g_dbEmojiSend257, "setBackgroundColor:", has ? ceAccent() : ceSoft());
    mCN(g_dbEmojiSend257, "setTitleColor:forState:",
        has ? m0(K("UIColor"), "whiteColor") : ceMuted(), 0);
}
static id_t dbEmojiBtn257(id_t parent, double x, double y, double s,
                          const char *title, long tag, double fs) {
    id_t b = initFrame(C("UIButton"), RECT(x, y, s, s));
    mCN(b, "setTitle:forState:", ns(title), 0);
    { id_t lbl = m0(b, "titleLabel");
      if (lbl) v1(lbl, "setFont:", mD(K("UIFont"), "systemFontOfSize:", fs)); }
    newTap(b, "doMuse:", tag);
    if (tag >= 25700 && g_actionTarget) { /* build258 长按收藏/取消 */
        id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
        lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            lp, S("initWithTarget:action:"), g_actionTarget, S("doEmojiLong258:")) : NULL;
        if (lp) { mD(lp, "setMinimumPressDuration:", 0.45);
                  v1(b, "addGestureRecognizer:", lp); v0(lp, "release"); } }
    v1(parent, "addSubview:", b);
    return b;
}
static void dbEmojiRebuild257(void) {
    if (!g_dbEmojiPanel257) return;
    { /* build259 重建保留玻璃层:旧版全删子视图把CE_GLASS_TAG玻璃一并摘掉,
         面板只剩透明底;只清内容,玻璃缺失时补回 */
      id_t subs = m0(g_dbEmojiPanel257, "subviews");
      unsigned long sn = subs ? countOf(subs) : 0;
      for (unsigned long i = sn; i-- > 0; ) {
          id_t sv = atIndex(subs, i);
          if (sv && mLL(sv, "tag") != CE_GLASS_TAG)
              v0(sv, "removeFromSuperview"); } }
    double W = g_dbPageW > 24.0 ? g_dbPageW - 24.0 : frameOf(g_dbEmojiPanel257).size.w; /* build262 菜单宽不超dock(W-24) */
    v1(g_dbEmojiPanel257, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* build257 全液态玻璃不压暗 */
    vBool(g_dbEmojiPanel257, "setOpaque:", 0);
    if (!glassLayerOf(g_dbEmojiPanel257)) applyGlassUnified(g_dbEmojiPanel257, 28.0); /* build259 玻璃补回 */
    dbEmojiLists258();
    double PH = dbEmojiPanelH258() - 8.0; /* build262 菜单底与dock留8不贴,顶位不变 */
    { const char *tabs[6] = {"🔍","😊","❤️","🎨","🐰","➕"}; /* build258 页签实功能按钮 */
      for (int i = 0; i < 6; i++) {
          dbEmojiBtn257(g_dbEmojiPanel257, 14 + i * 52, 2, 44, tabs[i], 25910 + i, 19);
          if (i == g_emojiTab258) { id_t ul = initFrame(C("UIView"), RECT(14 + i * 52 + 10, 44, 24, 2.5));
              v1(ul, "setBackgroundColor:", ceSel262()); dbRound(ul, 1.25); /* build262 页签选中非蓝跟主题 */
              v1(g_dbEmojiPanel257, "addSubview:", ul); } } }
    id_t scroll = initFrame(C("UIScrollView"), RECT(0, 50, W, PH - 50 - 6)); /* build258 删删除发送行,网格到底 */
    vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
    v1(g_dbEmojiPanel257, "addSubview:", scroll);
    double cell = (W - 16) / 8.0, y = 4;
    int n = (int)(sizeof(kEmoji257) / sizeof(kEmoji257[0]));
    if (g_emojiTab258 == 0) { /* 搜索:分类筛选 */
        const char *cats[5] = {"笑脸","手势","庆祝","食物","物品"};
        for (int i = 0; i < 5; i++) {
            id_t cb = dbEmojiBtn257(scroll, 14 + i * 76, y, 68, cats[i], 25930 + i, 14);
            vR(cb, "setFrame:", RECT(14 + i * 76, y, 68, 32));
            if (i == g_emojiSearchCat258) { v1(cb, "setBackgroundColor:", ceSel262()); /* build262 分类选中非蓝跟主题 */
                mCN(cb, "setTitleColor:forState:", m0(K("UIColor"), "whiteColor"), 0); dbRound(cb, 16.0); } }
        y += 40;
        int shown = 0;
        for (int i = 0; i < n; i++) {
            int cat = (i >= 24 && i < 30) ? 2 : (i >= 30 && i < 36) ? 3 : dbEmojiCat258(i);
            if (g_emojiSearchCat258 >= 0 && cat != g_emojiSearchCat258) continue;
            dbEmojiBtn257(scroll, 8 + (shown % 8) * cell, y + (shown / 8) * cell, cell,
                          kEmoji257[i], 25700 + i, 28); shown++; }
        y += ((shown + 7) / 8) * cell + 8;
    } else if (g_emojiTab258 == 2) { /* 收藏 */
        newLabel(scroll, 16, y, 260, 20, g_emojiFavN258 ? "收藏(长按取消)" : "暂无收藏,长按表情收藏", 12.5, 0.06, ceMuted()); y += 24;
        for (int i = 0; i < g_emojiFavN258; i++)
            dbEmojiBtn257(scroll, 8 + (i % 8) * cell, y + (i / 8) * cell, cell, g_emojiFav258[i], 25820 + i, 28);
        y += ((g_emojiFavN258 + 7) / 8) * cell + 8;
    } else if (g_emojiTab258 == 3) { /* 自定义 */
        newLabel(scroll, 16, y, 280, 20, g_emojiCustomN258 ? "自定义(长按删除)" : "暂无自定义,点➕添加输入框文字", 12.5, 0.06, ceMuted()); y += 24;
        for (int i = 0; i < g_emojiCustomN258; i++)
            dbEmojiBtn257(scroll, 8 + (i % 4) * (cell * 2), y + (i / 4) * cell, cell * 2, g_emojiCustom258[i], 25860 + i, 20);
        y += ((g_emojiCustomN258 + 3) / 4) * cell + 8;
    } else if (g_emojiTab258 == 4) { /* 动物 */
        newLabel(scroll, 16, y, 120, 20, "动物表情", 12.5, 0.06, ceMuted()); y += 24;
        int an = (int)(sizeof(kEmojiAnimal258) / sizeof(kEmojiAnimal258[0]));
        for (int i = 0; i < an; i++)
            dbEmojiBtn257(scroll, 8 + (i % 8) * cell, y + (i / 8) * cell, cell, kEmojiAnimal258[i], 25940 + i, 28);
        y += ((an + 7) / 8) * cell + 8;
    } else { /* 全部+最近 */
        if (g_emojiRecentN257 > 0) {
            newLabel(scroll, 16, y, 120, 20, "最近使用", 12.5, 0.06, ceMuted()); y += 24;
            for (int i = 0; i < g_emojiRecentN257; i++)
                dbEmojiBtn257(scroll, 8 + i * cell, y, cell, g_emojiRecent257[i], 25800 + i, 28);
            y += cell + 6;
        }
        newLabel(scroll, 16, y, 200, 20, "所有表情(长按收藏)", 12.5, 0.06, ceMuted()); y += 24;
        for (int i = 0; i < n; i++)
            dbEmojiBtn257(scroll, 8 + (i % 8) * cell, y + (i / 8) * cell, cell,
                          kEmoji257[i], 25700 + i, 28);
        y += ((n + 7) / 8) * cell + 8;
    }
    vSize(scroll, "setContentSize:", (CGSize_t){W, y});
    g_dbEmojiSend257 = NULL; /* build258 删删除发送行 */
}
static void dbEmojiClose257(void) {
    /* build260 只改状态+图标,面板下滑由调用方dbBtnRun260同拍执行 */
    if (g_dbEmojiOpen257) g_dbEmojiTrans260 = 2;
    g_dbEmojiOpen257 = 0;
    if (g_dbEmojiBtn253) btnSetSymbol(g_dbEmojiBtn253, "face.smiling", 27.0, ceAccent());
}
static void dbEmojiToggle257(void) {
    dbBtnSnap260();
    /* build301 表情禁键盘根因:旧关闭分支点表情钮主动becomeFirstResponder
       唤起输入框/键盘,打开分支又不清焦点意图,发送保留/弹窗恢复等延迟
       还焦点凭旧意图把键盘顶回来。用户令点这个按钮禁止唤起输入框:
       开/关表情一律清意图+作废延迟还焦点+resign,永不become;
       要键盘只能手动点输入框(onMuseInputBegin照常关面板升键盘)。 */
    g_dbInputWantFocus = 0; g_dbInputManualTapAt = 0; g_dbKeepInputGen272++;
    if (g_dbEmojiOpen257) { /* 面板开时再点=只关面板,不唤键盘 */
        dbEmojiClose257();
        if (g_dbInput) v0(g_dbInput, "resignFirstResponder");
        crumbLog("build301 表情禁键盘 关面板不唤输入框");
        dbBtnRun260(); return;
    }
    if (g_dbHoldVoice254) { g_dbHoldVoice254 = 0;
        if (g_dbMicBtn) { dbLeftIcon271(g_dbMicBtn, "dot.radiowaves.left.and.right", 24.0); /* build271 只换图标不重套玻璃 */ } }
    if (!g_dbEmojiPanel257 && g_musePage) {
        g_dbEmojiPanel257 = initFrame(C("UIView"), RECT(0, 0, 400, 308));
        applyGlassUnified(g_dbEmojiPanel257, 28.0); /* build257 全液态玻璃 */
        roundView(g_dbEmojiPanel257, 28.0);
        vBool(g_dbEmojiPanel257, "setClipsToBounds:", 1); /* build303 展开裁剪不盖dock */
        v1(g_dbEmojiPanel257, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_dbEmojiPanel257, "setOpaque:", 0);
        vBool(g_dbEmojiPanel257, "setHidden:", 1);
        v1(g_rootView ? g_rootView : g_musePage, "addSubview:", g_dbEmojiPanel257);
        v0(g_dbEmojiPanel257, "retain");
    }
    if (g_dbKbH > 200.0) g_emojiKbH258 = g_dbKbH; /* build258 记键盘高面板同高 */
    if (g_dbInput) v0(g_dbInput, "resignFirstResponder"); /* 面板替键盘,不叠 */
    g_dbEmojiOpen257 = 1; g_dbEmojiTrans260 = 1;
    /* build260 视频:面板开胶囊内表情换键盘图标,原地换形不缩放 */
    if (g_dbEmojiBtn253) btnSetSymbol(g_dbEmojiBtn253, "keyboard", 24.0, ceAccent());
    if (g_dbEmojiPanel257) { vBool(g_dbEmojiPanel257, "setHidden:", 0);
        mD(g_dbEmojiPanel257, "setAlpha:", 1.0); }
    dbEmojiRebuild257();
    crumbLog("build301 表情禁键盘 开面板已清焦点意图不唤输入框");
    dbBtnRun260(); /* 面板升+整栏按钮同拍,不再双动画 */
}
static void dbEmojiInsert257(const char *emo) {
    if (!g_dbInput || !emo) return;
    const char *cur = utf8(m0(g_dbInput, "text"));
    char buf[8192]; snprintf(buf, sizeof(buf), "%s%s", cur ? cur : "", emo);
    v1(g_dbInput, "setText:", ns(buf));
    int at = -1;
    for (int i = 0; i < g_emojiRecentN257; i++)
        if (!strcmp(g_emojiRecent257[i], emo)) at = i;
    if (at < 0) { if (g_emojiRecentN257 < 8) g_emojiRecentN257++;
                  at = g_emojiRecentN257 - 1; }
    for (int i = at; i > 0; i--)
        memcpy(g_emojiRecent257[i], g_emojiRecent257[i - 1], 16);
    snprintf(g_emojiRecent257[0], 16, "%s", emo);
    dbInputRefresh(); dbEmojiSendRefresh257(); dbChatLayout();
}
static void dbEmojiTap257(long tag) {
    if (tag >= 25700 && tag < 25700 + (long)(sizeof(kEmoji257) / sizeof(kEmoji257[0]))) {
        dbEmojiInsert257(kEmoji257[tag - 25700]); return; }
    if (tag >= 25800 && tag < 25800 + g_emojiRecentN257) {
        dbEmojiInsert257(g_emojiRecent257[tag - 25800]); return; }
    if (tag >= 25910 && tag < 25916) { /* 页签 */
        int tab = (int)(tag - 25910);
        if (tab == 5) { /* 添加:输入框文字存自定义 */
            dbEmojiLists258();
            const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : NULL;
            if (t && t[0] && g_emojiCustomN258 < 32) {
                snprintf(g_emojiCustom258[g_emojiCustomN258++], 64, "%s", t);
                dbEmojiListSave258(&g_emojiCustom258[0][0], 64, g_emojiCustomN258, "emojiCustom258");
                crumbLog("build258 自定义表情添加 n=%d", g_emojiCustomN258);
            }
            g_emojiTab258 = 3;
        } else g_emojiTab258 = tab;
        dbEmojiRebuild257(); return; }
    if (tag >= 25930 && tag < 25935) { /* 搜索分类 */
        int c = (int)(tag - 25930);
        g_emojiSearchCat258 = (g_emojiSearchCat258 == c) ? -1 : c;
        dbEmojiRebuild257(); return; }
    if (tag >= 25820 && tag < 25820 + g_emojiFavN258) {
        dbEmojiInsert257(g_emojiFav258[tag - 25820]); return; }
    if (tag >= 25860 && tag < 25860 + g_emojiCustomN258) {
        dbEmojiInsert257(g_emojiCustom258[tag - 25860]); return; }
    if (tag >= 25940 && tag < 25940 + (long)(sizeof(kEmojiAnimal258) / sizeof(kEmojiAnimal258[0]))) {
        dbEmojiInsert257(kEmojiAnimal258[tag - 25940]); return; }
}
static const char *dbEmojiStrForTag258(long tag) {
    if (tag >= 25700 && tag < 25700 + (long)(sizeof(kEmoji257) / sizeof(kEmoji257[0]))) return kEmoji257[tag - 25700];
    if (tag >= 25800 && tag < 25800 + g_emojiRecentN257) return g_emojiRecent257[tag - 25800];
    if (tag >= 25820 && tag < 25820 + g_emojiFavN258) return g_emojiFav258[tag - 25820];
    if (tag >= 25860 && tag < 25860 + g_emojiCustomN258) return g_emojiCustom258[tag - 25860];
    if (tag >= 25940 && tag < 25940 + (long)(sizeof(kEmojiAnimal258) / sizeof(kEmojiAnimal258[0]))) return kEmojiAnimal258[tag - 25940];
    return NULL;
}
static void onEmojiLong258(id_t self, SEL_T cmd, id_t sender) { /* 长按收藏/取消,自定义长按删除 */
    (void)self; (void)cmd;
    if (!sender || (long)mLL(sender, "state") != 1) return; /* began */
    id_t view = m0(sender, "view"); if (!view) return;
    long tag = (long)mLL(view, "tag");
    dbEmojiLists258();
    if (tag >= 25860 && tag < 25860 + g_emojiCustomN258) {
        int at = (int)(tag - 25860);
        for (int i = at; i + 1 < g_emojiCustomN258; i++) memcpy(g_emojiCustom258[i], g_emojiCustom258[i+1], 64);
        g_emojiCustomN258--;
        dbEmojiListSave258(&g_emojiCustom258[0][0], 64, g_emojiCustomN258, "emojiCustom258");
        dbEmojiRebuild257(); return;
    }
    const char *emo = dbEmojiStrForTag258(tag); if (!emo) return;
    int at = -1;
    for (int i = 0; i < g_emojiFavN258; i++) if (!strcmp(g_emojiFav258[i], emo)) at = i;
    if (at >= 0) { for (int i = at; i + 1 < g_emojiFavN258; i++) memcpy(g_emojiFav258[i], g_emojiFav258[i+1], 32);
        g_emojiFavN258--; }
    else if (g_emojiFavN258 < 32) snprintf(g_emojiFav258[g_emojiFavN258++], 32, "%s", emo);
    dbEmojiListSave258(&g_emojiFav258[0][0], 32, g_emojiFavN258, "emojiFav258");
    crumbLog("build258 表情收藏切换 n=%d", g_emojiFavN258);
    if (g_emojiTab258 == 2) dbEmojiRebuild257();
}

static void dbChatLayout(void) {
    if (!g_musePage || g_dbChatLayoutDepth387) return; /* build387 重入守卫 */
    g_dbChatLayoutDepth387++;
    /* build303 跟随展开守卫:动画期普通布局(状态刷新等)不许把输入栏/
       快捷栏/托盘/面板/栏内件帧与消息inset瞬写终位打断跟随;
       dbBtnRun取终帧与键盘接管走finalPass放行,收尾布局定格 */
    /* build338 键盘双影根因:anim303只认按钮动画,键盘动画期
       状态刷新走dbChatLayout把快捷栏/输入栏帧瞬写终位,UIView
       动画呈现层还在中途,玻璃件新旧两份同显=双影残影。键盘
       动画期同守卫,普通布局不写栏帧/inset,终帧路放行。 */
    int anim303 = !g_dbBtnFinalPass303 &&
                  (CACurrentMediaTime() < g_dbBtnAnimUntil260 ||
                   CACurrentMediaTime() < g_dbKbAnimUntil338);
    double W = g_dbPageW, H = g_dbPageH;
    double titleY = ceHeaderTitleY(H);   /* 灵动岛机型头部下移,头像不被岛遮 */
    double contentTop = titleY + 134.0; /* build272 顶部胶囊瘦62->54 */  /* ai.db61 顶栏胶囊下移不叠头像,滚动区不盖标题 */
    { /* 头部每次布局按安全区重排:构建时安全区未就绪/旋转后也不压岛 */
      double capW = dbTopCapFitW(W);   /* 跟随名字/状态内容自适应 cap.fit */
      double capX = (W - capW) / 2.0, capY = titleY + 70.0; /* ai.db61 胶囊在头像下方不重叠 */
      /* 变形进行中同目标宽的重复布局(键盘/同步触发)不碰胶囊组,
         免中途把遮罩/终宽写回造成闪;真变宽才接续新变形 cap.morph */
      int capMorphing = g_dbCapFitToW > 0 &&
          fabs(capW - g_dbCapFitToW) < 0.5 &&
          fabs(capY - g_dbCapFitCapY) < 0.5 &&
          fabs(W - g_dbCapFitPageW) < 0.5;
      if (!capMorphing && g_dbTopCap) {
          CGRect_t oldCap = frameOf(g_dbTopCap);
          double visualW = oldCap.size.w > 0
              ? dbCapVisualW(g_dbTopCap, oldCap.size.w) : capW;
          int inWin = respondsTo(g_dbTopCap, "window") &&
                      m0(g_dbTopCap, "window") != NULL;
          int canMorph = g_dbStatus && inWin && !g_dbWebVisible &&
              oldCap.size.w > 0 && fabs(oldCap.origin.y - capY) < 1.0 &&
              fabs(capW - visualW) > 1.0;
          g_dbCapFitGen++;   /* 旧变形收尾作废,新变形/定格接管 */
          if (canMorph) {
              double sx = visualW / capW;
              if (sx < 0.30) sx = 0.30; if (sx > 3.0) sx = 3.0;
              /* 终宽一次定格:玻璃 bounds 不变不重采样,变形走合成缩放 */
              vR(g_dbTopCap, "setFrame:", RECT(capX, capY, capW, 54.0 * ceSlimScale272(W)));
              addShadow(g_dbTopCap, 0.10, 14.0, 4.0);   /* 阴影路径同步终宽 */
              dbCapScaleX(g_dbTopCap, sx, 1);
              if (g_dbTopSubTap) {
                  vR(g_dbTopSubTap, "setFrame:", RECT(capX, capY, capW, 54.0 * ceSlimScale272(W)));
                  dbCapScaleX(g_dbTopSubTap, sx, 0);
              }
              /* 文字框取新旧宽大者居中不截断,遮罩同曲线揭示/收拢 */
              double labelW = (visualW > capW ? visualW : capW) - 16.0;
              if (g_dbTitleLabel) {
                  vR(g_dbTitleLabel, "setFrame:",
                     RECT((W - labelW) / 2.0, capY + 13.0 * ceSlimScale272(W), labelW, 20));
                  dbCapLabelMask(g_dbTitleLabel, labelW,
                                 visualW - 16.0, capW - 16.0, 20);
              }
              if (g_dbStatus) {
                  vR(g_dbStatus, "setFrame:",
                     RECT((W - labelW) / 2.0, capY + 34.0 * ceSlimScale272(W), labelW, 15));
                  dbCapLabelMask(g_dbStatus, labelW,
                                 visualW - 16.0, capW - 16.0, 15);
              }
              g_dbCapFitToW = capW; g_dbCapFitCapY = capY; g_dbCapFitPageW = W;
              dbLater("doCapFitDone:",
                      mLong(K("NSNumber"), "numberWithInt:", g_dbCapFitGen),
                      CE_TOOL_CLOSE + 0.02);
              crumbLog("状态胶囊变形 %.0f->%.0f sx=%.2f cap.morph",
                       visualW, capW, sx);
          } else {
              g_dbCapFitToW = -1.0;
              dbCapFitClear();
              vR(g_dbTopCap, "setFrame:", RECT(capX, capY, capW, 54.0 * ceSlimScale272(W)));
              if (fabs(capW - oldCap.size.w) > 0.5)
                  addShadow(g_dbTopCap, 0.10, 14.0, 4.0);
              if (g_dbTitleLabel) vR(g_dbTitleLabel, "setFrame:",
                                     RECT(capX + 8.0, capY + 13.0 * ceSlimScale272(W), capW - 16.0, 20));
              if (g_dbStatus) vR(g_dbStatus, "setFrame:",
                                     RECT(capX + 8.0, capY + 34.0 * ceSlimScale272(W), capW - 16.0, 15));
              if (g_dbTopSubTap) vR(g_dbTopSubTap, "setFrame:",
                                     RECT(capX, capY, capW, 54.0 * ceSlimScale272(W)));
          }
      }
      /* 状态顶头像 avatar.state:状态文字一变就dbChatLayout,旧版每次
         无条件setFrame头像圆+整页WKWebView(同框也设),WebKit重排
         页面把头像顶偏,越切状态越歪。同框不设,只真变(旋转/安全区)
         才动,头像浏览器内容固定。 */
      if (g_dbAvatarRing) { CGRect_t rf = RECT((W - 76.0) / 2.0, titleY - 4.0, 76, 76);
          CGRect_t cf = frameOf(g_dbAvatarRing);
          if (fabs(cf.origin.x-rf.origin.x)>0.5||fabs(cf.origin.y-rf.origin.y)>0.5||
              fabs(cf.size.w-rf.size.w)>0.5||fabs(cf.size.h-rf.size.h)>0.5)
              vR(g_dbAvatarRing, "setFrame:", rf); }
      if (g_dbAvatarBackdrop) { CGRect_t rf = RECT((W - 68.0) / 2.0, titleY, 68, 68);
          CGRect_t cf = frameOf(g_dbAvatarBackdrop);
          if (fabs(cf.origin.x-rf.origin.x)>0.5||fabs(cf.origin.y-rf.origin.y)>0.5||
              fabs(cf.size.w-rf.size.w)>0.5||fabs(cf.size.h-rf.size.h)>0.5)
              vR(g_dbAvatarBackdrop, "setFrame:", rf); }
      if (g_dbTitleAvatar && m0(g_dbTitleAvatar, "superview") == g_musePage) { CGAffine_t idt422={1,0,0,1,0,0}; ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(g_dbTitleAvatar,S("setTransform:"),idt422); /* build422 清webui overlay缩放,防回原生页头像尺寸错 */ CGRect_t rf = RECT((W - 68.0) / 2.0, titleY, 68, 68);
          CGRect_t cf = frameOf(g_dbTitleAvatar);
          if (fabs(cf.origin.x-rf.origin.x)>0.5||fabs(cf.origin.y-rf.origin.y)>0.5||
              fabs(cf.size.w-rf.size.w)>0.5||fabs(cf.size.h-rf.size.h)>0.5)
              vR(g_dbTitleAvatar, "setFrame:", rf); }
      if (g_dbAvatarWeb) { CGRect_t rf = RECT(-(W - 68.0) / 2.0, -6.0, W, 800.0);
          CGRect_t cf = frameOf(g_dbAvatarWeb);
          if (fabs(cf.origin.x-rf.origin.x)>0.5||fabs(cf.origin.y-rf.origin.y)>0.5||
              fabs(cf.size.w-rf.size.w)>0.5||fabs(cf.size.h-rf.size.h)>0.5)
              vR(g_dbAvatarWeb, "setFrame:", rf); }   /* 整页浏览器对准圆心 avatar.fullpage */
      /* 键盘顶头像 avatar.kbfixed:布局(键盘通知必走)时把头像页
         滚动偏移钉回0,WebKit键盘避让滚走的偏移当场纠回,固定显示 */
      if (g_dbAvatarWeb && respondsTo(g_dbAvatarWeb, "scrollView")) {
          id_t asc = m0(g_dbAvatarWeb, "scrollView");
          if (asc) { CGPoint_t ao = contentOffsetOf(asc);
              if (fabs(ao.x) > 0.5 || fabs(ao.y) > 0.5)
                  vPoint(asc, "setContentOffset:", (CGPoint_t){0, 0}); }
      }
      if (g_dbAvatarDot) vR(g_dbAvatarDot, "setFrame:",
                            RECT((W + 54.0) / 2.0 - 13.0, titleY + 41.0, 14, 14));
      if (g_dbAvatarConnBadge) {   /* ai.p10 状态气泡宽随文字,居中贴头像下沿 */
          double bw2 = g_dbBadgeW > 0 ? g_dbBadgeW : 68.0;
          vR(g_dbAvatarConnBadge, "setFrame:",
             RECT((W - bw2) / 2.0, titleY + 49.0, bw2, 20));
          if (g_dbAvatarConnBadgeLabel)
              vR(g_dbAvatarConnBadgeLabel, "setFrame:", RECT(0, 0, bw2, 20));
      }
      if (g_dbAvatarTap) vR(g_dbAvatarTap, "setFrame:",
                            RECT((W - 68.0) / 2.0, titleY, 68, 68)); /* 头像点按层跟圆 avatar.tapname */
      if (g_dbTopLeft) vR(g_dbTopLeft, "setFrame:",
                           RECT(14.0, titleY + 2, 44, 44));
      if (g_dbTopRight) vR(g_dbTopRight, "setFrame:",
                           RECT(W - 14.0 - 76.0, titleY + 2, 76, 44));
      if (g_dbVoiceBtn) vR(g_dbVoiceBtn, "setFrame:",
                           RECT(W - 14 - 76.0 - 48.0, titleY + 4, 40, 40));   /* 小圆喇叭同高对齐 */
      if (g_dbWebCloseBtn) vR(g_dbWebCloseBtn, "setFrame:",
                              RECT(0, 0, 76, 44));  /* 胶囊内与网页版同位 web.closeSwap */
    }
    /* ai.db60 顶栏头像状态重叠根治:胶囊头像左右钮实底裁剪,气泡左卡不透顶栏;
       云钮帧每轮布局跟随不留旧帧压胶囊 */
    if (g_dbTopCap) { /* ai.db75 状态胶囊恢复液态玻璃:去实底ceCard不透明盖玻璃,
         透明底+applyGlassUnified常规白玻璃同聊天气泡配方,圆角31胶囊形 */
        /* build387 签名缓存:帧+主题代次未变不重漆(原每轮新建shape/path耗CPU) */
        static id_t s_topCap387; static long s_topCapSig387 = -1;
        CGRect_t tc387 = frameOf(g_dbTopCap);
        long sig387 = g_ceThemeGen297 * 100000L + (long)(tc387.size.w * 2) * 1000L + (long)(tc387.size.h * 2);
        if (s_topCap387 != g_dbTopCap || sig387 != s_topCapSig387) {
            s_topCap387 = g_dbTopCap; s_topCapSig387 = sig387;
            v1(g_dbTopCap, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            vBool(g_dbTopCap, "setOpaque:", 0);
            applyGlassUnified(g_dbTopCap, 27.0); /* build272 瘦胶囊圆角 */
            roundView(g_dbTopCap, 27.0); } }
    if (g_dbAvatarBackdrop) {
        static id_t s_back387; static int s_backGen387 = -1;
        int backChanged387 = (s_back387 != g_dbAvatarBackdrop || s_backGen387 != g_ceThemeGen297);
        if (backChanged387) { s_back387 = g_dbAvatarBackdrop; s_backGen387 = g_ceThemeGen297; }
        if (!backChanged387) { /* build387 未变不扫子视图清漆 */ }
        else { v1(g_dbAvatarBackdrop, "setBackgroundColor:", ceCard());
            vBool(g_dbAvatarBackdrop, "setOpaque:", 1); } }
    { id_t tops380[2] = { g_dbTopLeft, g_dbTopRight };
      for (int i380 = 0; i380 < 2; i380++) { id_t b380 = tops380[i380]; if (!b380) continue;
        v1(b380, "setBackgroundColor:", ceCard());
        vBool(b380, "setOpaque:", 1); } }
    if (g_dbCloudTopBtn) { vR(g_dbCloudTopBtn, "setFrame:",
            RECT(W - 14 - 76.0 - 48.0, titleY + 4, 40, 40));
        v1(g_dbCloudTopBtn, "setBackgroundColor:", ceCard());
        vBool(g_dbCloudTopBtn, "setOpaque:", 1); }
    double dockTop = H - 108.0;
    /* 命名/搜索弹窗唤起的键盘只服务弹窗,聊天输入栏和快捷胶囊留在 dock 上方不被抬高 */
    if (g_dbKbH > 200.0) g_emojiKbH258 = g_dbKbH;
    double effKbH = g_dbEmojiOpen257 ? dbEmojiPanelH258() + 108.0 : (g_dbKbForModal ? 0 : g_dbKbH); /* build258 面板抬dock上且总高=键盘高,输入不跳 */
    double kbTop = effKbH > 0 ? H - effKbH : dockTop;
    /* 附件显示换地方(2026-12-25 22:57用户定):不在输入框内,
       移到快捷栏上方左侧独立一行(首卡左对齐发送ID库胶囊 x=14),
       输入框高度只随文字,附件出现/消失不撑框;录音时整框变录音条、
       附件行隐藏。tray.aboveQuick */
    int voicing = 0; /* build268 用户令删录音条:旧录音条UI已删,录音/转写全程走按住浮层+输入栏,不再整框变录音条(松手转写期旧版会闪录音条) */
    { static int s_voicingPrev = -1;
      if (s_voicingPrev >= 0 && s_voicingPrev != voicing && g_dbInputBar)
          ceCrossfade(g_dbInputBar);   /* 录音条/输入框切换同弹窗特效 */
      s_voicingPrev = voicing; }
    int hold254 = g_dbHoldVoice254 && !voicing; /* build254 按住说话:左键盘/中按住胶囊/右表情圆++圆 */
    int trayShow = (g_dbTrayN > 0 && !voicing && !hold254);
    /* build272 整体瘦+等比适配:基准402宽,栏高58->52圆54->48,窄屏同比例收 */
    double slim272 = ceSlimScale272(W);
    double barX383 = 10.0;
    double barW383 = W - barX383 * 2.0;
    double circ272 = 48.0 * slim272;
    double gap272 = 8.0 * slim272;
    double capX272 = circ272 + gap272;
    double barH = (voicing || hold254)
        ? 52.0 * slim272
        : 52.0 * slim272 + g_dbInputExtra;
    double barY = kbTop - barH - 8.0;
    if (effKbH <= 0 && barY + barH > dockTop - 4.0) barY = dockTop - barH - 4.0;
    if (g_dbInputBar && !anim303) vR(g_dbInputBar, "setFrame:", RECT(barX383, barY, barW383, barH)); /* build303 动画期不瞬移 */
    { double fs383 = 15.5;
      id_t inF383 = g_dbInput && respondsTo(g_dbInput,"font") ? m0(g_dbInput,"font") : NULL;
      if (inF383 && fabs(mDouble(inF383,"pointSize") - fs383) > 0.05) {
          v1(g_dbInput,"setFont:",mDD(K("UIFont"),"systemFontOfSize:weight:",fs383,0.06));
          if (g_dbInputPh) v1(g_dbInputPh,"setFont:",mDD(K("UIFont"),"systemFontOfSize:weight:",fs383,0.0));
      } }
    if (g_dbEmojiPanel257) { /* build258 面板挂root贴底盖dock,输入/快捷栏在其上 */
        if (!g_dbEmojiTrans260)
            vBool(g_dbEmojiPanel257, "setHidden:", g_dbEmojiOpen257 ? 0 : 1); /* build260 升/降中不瞬隐 */
        { id_t host258 = g_rootView ? g_rootView : g_musePage;
          /* build259 空白根因:聊天页在五页strip里frame.x=2W,strip平移-2W才
             对齐屏幕;build258把页frame原点当root坐标,面板被放到x=2W屏外,
             输入栏抬高留空档啥也没有。改convertRect换算页bounds到host坐标 */
          double ox259 = 0, oy259 = 0;
          if (host258 != g_musePage && g_musePage &&
              respondsTo(g_musePage, "convertRect:toView:")) {
              CGRect_t cv259 = ((CGRect_t(*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                  g_musePage, S("convertRect:toView:"), RECT(0, 0, W, H), host258);
              if (cv259.size.w > 0) { ox259 = cv259.origin.x; oy259 = cv259.origin.y; } }
          if (host258 && m0(g_dbEmojiPanel257, "superview") != host258)
              v1(host258, "addSubview:", g_dbEmojiPanel257);
          if (!anim303 && (!g_dbEmojiTrans260 || g_dbEmojiTrans260 == 1))
              vR(g_dbEmojiPanel257, "setFrame:", RECT(ox259 + 12.0, oy259 + H - 108.0 - dbEmojiPanelH258(), W - 24.0, dbEmojiPanelH258() - 8.0)); /* build262 菜单不贴dock(底留8)宽不超dock(W-24同左右边);build260降中不拉回终位 */
          if (g_dbEmojiOpen257 && host258)
              v1(host258, "bringSubviewToFront:", g_dbEmojiPanel257); /* 同父置顶防被盖 */
        }
        if (g_dbEmojiOpen257 && g_musePage) {
            if (g_dbInputBar) v1(g_musePage, "bringSubviewToFront:", g_dbInputBar);
            if (g_dbQuickBar) v1(g_musePage, "bringSubviewToFront:", g_dbQuickBar);
        } }
    double reserve = 42.0 * slim272;
    daToggleCapsulesRefresh(); /* 开关胶囊在快捷栏行首(消息功能接线) */
    if (g_dbInputCapsule253) {
        dbBtnHidden260(g_dbInputCapsule253, voicing ? 1 : 0);
        if (!anim303) vR(g_dbInputCapsule253, "setFrame:", RECT(capX272, 0, barW383 - (hold254 ? capX272 * 3.0 : capX272 * 2.0), barH)); /* build272 等比 */
    }
    if (g_dbPlusBtn) {
        dbBtnHidden260(g_dbPlusBtn, voicing ? 1 : 0);
        if (!anim303) vR(g_dbPlusBtn, "setFrame:", RECT(barW383 - circ272, barH - circ272 - 2.0 * slim272, circ272, circ272));
    }
    if (g_dbEmojiBtn253) {
        dbBtnHidden260(g_dbEmojiBtn253, voicing || hold254 ? 1 : 0); /* build257 有字表情钮仍在(视频) */
        if (!anim303) vR(g_dbEmojiBtn253, "setFrame:",
            RECT(barW383 - capX272 - 42.0 * slim272, barH - 44.0 * slim272, 36.0 * slim272, 36.0 * slim272));
        if (g_dbInputBar) v1(g_dbInputBar, "bringSubviewToFront:", g_dbEmojiBtn253); /* build301 表情钮恒在输入框上层,点按不落输入框唤键盘 */
    }
    if (g_dbInput) {
        dbBtnHidden260(g_dbInput, voicing || hold254 ? 1 : 0);
        if (!anim303) vR(g_dbInput, "setFrame:",
           RECT(capX272 + 12.0 * slim272, 7.0 * slim272, barW383 - capX272 - 12.0 * slim272 - capX272 - reserve, barH - 14.0 * slim272));
        /* 输入框全显兜底:全文装得下时偏移钉0,键盘/托盘重排后首行不残裁 */
        if (respondsTo(g_dbInput, "contentSize")) {
            CGSize_t cs = ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(
                g_dbInput, S("contentSize"));
            if (cs.h <= barH - 14.0 * slim272 + 1.0)
                vPoint(g_dbInput, "setContentOffset:", (CGPoint_t){0, 0});
        }
    }
    if (g_dbInputPh) {
        dbBtnHidden260(g_dbInputPh,
              voicing || hold254 || (g_dbInput && utf8(m0(g_dbInput, "text"))[0]) ? 1 : 0);
        if (!anim303) vR(g_dbInputPh, "setFrame:",
            RECT(capX272 + 12.0 * slim272, 15.0 * slim272, barW383 - capX272 * 2.0 - 12.0 * slim272 - reserve, 22));
        v1Long(g_dbInputPh, "setTextAlignment:", 1);
    }
    if (g_dbMicBtn) {
        /* build271 左圆不闪:麦克风钮玻璃常驻不隐藏,有字/生成中只藏
           其声波图标叠层,透明发送钮叠上显↑/■;按住模式显键盘图标 */
        dbBtnHidden260(g_dbMicBtn, voicing ? 1 : 0);
        dbLeftOverlayHidden271(g_dbMicBtn,
            (!hold254 && g_dbRightState != 0) ? 1 : 0);
        CGRect_t micOld = frameOf(g_dbMicBtn);
        CGRect_t micNew = RECT(0, barH - circ272 - 2.0 * slim272, circ272, circ272);
        /* 发送键出现时麦克风左滑让位同曲线,不瞬移闪一下 */
        if (anim303) { /* build303 左圆随输入栏本体跟随,本地帧动画期不重写 */ }
        else if (micOld.size.w > 0 && fabs(micNew.origin.x - micOld.origin.x) > 1.0 &&
            fabs(micNew.origin.y - micOld.origin.y) < 1.0)
            animFrameEase(g_dbMicBtn, micNew, CE_TOOL_CLOSE, 1);
        else vR(g_dbMicBtn, "setFrame:", micNew);
    }
    if (g_dbSendBtn) {
        dbBtnHidden260(g_dbSendBtn, voicing || hold254 || g_dbRightState == 0 ? 1 : 0);
        /* build267 发送换位置合并到左边圆:与语音钮同位同尺寸(54圆),
           不再占胶囊内表情左;置顶防被语音钮/胶囊盖 */
        if (!anim303) vR(g_dbSendBtn, "setFrame:", RECT(0, barH - circ272 - 2.0 * slim272, circ272, circ272));
        if (g_dbInputBar) v1(g_dbInputBar, "bringSubviewToFront:", g_dbSendBtn);
    }
    if (g_dbVoiceBar) {
        vBool(g_dbVoiceBar, "setHidden:", voicing ? 0 : 1);
        vR(g_dbVoiceBar, "setFrame:", RECT(0, 0, barW383, barH));
        if (voicing) dbVoiceLayout(barH, W);
    }
    /* 两行下沉:快捷栏底边固定输入框上方6,高度随行数长向上顶 */
    double quickY = barY - 4.0 - dbQuickBarHeight();
    if (g_dbHoldBtn254) { dbBtnHidden260(g_dbHoldBtn254, hold254 ? 0 : 1);
        if (!anim303) vR(g_dbHoldBtn254, "setFrame:", RECT(capX272, 0, barW383 - capX272 * 3.0, barH));
        if (hold254) v1(g_dbInputBar, "bringSubviewToFront:", g_dbHoldBtn254); }
    if (g_dbEmojiCircle254) { dbBtnHidden260(g_dbEmojiCircle254, hold254 ? 0 : 1);
        if (!anim303) vR(g_dbEmojiCircle254, "setFrame:", RECT(barW383 - capX272 - circ272, barH - circ272 - 2.0 * slim272, circ272, circ272));
        if (g_dbInputBar) v1(g_dbInputBar, "bringSubviewToFront:", g_dbEmojiCircle254); } /* build301 按住模式表情圆同置顶禁误触输入 */
    if (g_dbQuickBar) dbBtnHidden260(g_dbQuickBar, voicing || hold254 ? 1 : 0);
    /* 面板展开快捷栏顶到面板上方(01:51):布局认抬升态不拉回原位;
       托盘/底部inset仍按原位quickY算,关面板落回后自动一致 */
    double quickShowY = g_dbSheetQuickLifted ? g_dbSheetQuickLiftY : quickY;
    if (g_dbQuickBar) { if (!anim303) vR(g_dbQuickBar, "setFrame:",
                         RECT(0, quickShowY, W, dbQuickBarHeight())); /* build303 快捷栏同拍跟随 */
        /* ai.db75 快捷工具栏全透明浮最上层不切割对话:容器透明不实底不裁剪,
           对话整页高从玻璃胶囊下自然滑过,底部inset只保末条完整可见;
           浮在对话/输入栏之上,抽屉压暗层仍盖住它不穿禁用 */
        v1(g_dbQuickBar, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(g_dbQuickBar, "setOpaque:", 0);
        vBool(g_dbQuickBar, "setClipsToBounds:", 0);
        { id_t ql2 = m0(g_dbQuickBar, "layer"); if (ql2) vBool(ql2, "setMasksToBounds:", 0); }
        if (!g_dbSheetQuickLifted && g_musePage &&
            m0(g_dbQuickBar, "superview") == g_musePage) {
            v1(g_musePage, "bringSubviewToFront:", g_dbQuickBar);
            /* ai.db93 中间最底层黑遮罩去掉:快捷栏上不再提黑遮罩盖住 */
        } }
    if (g_dbInputBar) { /* ai.db105 输入栏底色没变修:布局重跑不再刷
           ceCard实底(旧版每帧刷实底盖死玻璃),本体恒透明液态玻璃,
           键盘起落输入/不输入同色 */
        v1(g_dbInputBar, "setBackgroundColor:",
           m0(K("UIColor"), "clearColor"));
        vBool(g_dbInputBar, "setOpaque:", 0);
        if (g_dbInput) { v1(g_dbInput, "setBackgroundColor:",
                            m0(K("UIColor"), "clearColor"));
            vBool(g_dbInput, "setOpaque:", 0); } }
    /* 附件行:快捷栏上方左侧,底边距快捷栏顶 6pt,卡片内 x=14 起
       与发送ID库胶囊左对齐;横向滚动看全部,× 移除不变 tray.aboveQuick */
    double trayY = quickY - 76.0; /* ai.db12 附件行与快捷栏只留4 */
    if (g_dbTray) {
        if (!anim303) { vBool(g_dbTray, "setHidden:", trayShow ? 0 : 1);
                        vR(g_dbTray, "setFrame:", RECT(0, trayY, W, 72)); } /* build303 托盘同拍跟随 */
        v1(g_dbTray, "setBackgroundColor:", ceSoft());
        vBool(g_dbTray, "setOpaque:", 1);
    }
    double bannerH = (g_dbLoggedIn == 0) ? 38.0 : 0.0;
    if (g_dbBanner)
        vR(g_dbBanner, "setFrame:", RECT(14, contentTop + 2, W - 28, 34));
    /* 历史记录可见 hist.natural:用户否决头像处遮罩/硬裁切(14:52),
       滚动区恢复整页高,气泡从悬浮头像卡下自然滑过不被横切半行;
       只靠 contentInset 上下让位,首条在头像卡下方、末条在附件/
       快捷栏上方完整可见。只动 Muse 页历史,
       不修全局,头像卡/网页层/dock 本体不动。 */
    double histTopReserve = contentTop + bannerH + 26.0; /* ai.db11 顶部胶囊下留白不压首条 ai.db12 再让8首条完整露在胶囊下 */
    double histBottomEdge = (voicing || hold254) ? barY - 4.0 : (trayShow ? trayY : quickY) - 4.0; /* build253 语音模式快捷栏隐藏气泡贴语音栏;其余贴快捷栏 */
    /* build184 控制面板弹出快捷栏抬升:消息界线同步抬到抬升栏上方,
       bottomInset 变大驱动新核心消息自动上抬不被面板压;收起恢复。 */
    if (g_dbSheetQuickLifted && g_dbSheetQuickLiftY - 4.0 < histBottomEdge)
        histBottomEdge = g_dbSheetQuickLiftY - 4.0;
    if (!anim303) { g_dbTopInset = histTopReserve;
                    g_dbBottomInset = H - histBottomEdge;
                    if (g_dbBottomInset < 6.0) g_dbBottomInset = 6.0; }
    /* build303 动画期inset由动画块推终值,普通布局不抢写防气泡瞬跳 */
    if (g_dbChatScroll && !anim303) {
        /* 锁住:状态刷新每轮都走布局,frame/inset 没变就不重写——
           反复写 contentInset 会让系统重算偏移,顶部位置被顶走 */
        static double lastW = -1, lastH = -1, lastTopIn = -1, lastBotIn = -1;
        static id_t lastSv = NULL;   /* 页面重建换新滚动区必须重套,不能只认尺寸 */
        CGRect_t curF = frameOf(g_dbChatScroll);
        UIEdgeInsets_t curIns = {0,0,0,0};
        if (respondsTo(g_dbChatScroll, "contentInset"))
            curIns = ((UIEdgeInsets_t (*)(id_t, SEL_T))objc_msgSend)(
                g_dbChatScroll, S("contentInset"));
        /* 身份校验不只认指针:旧滚动区释放后新对象复用同地址+同尺寸时,
           靠实际 frame/inset 与期望比对兜底,没套上就重套 */
        if (g_dbChatScroll != lastSv || W != lastW || H != lastH ||
            g_dbTopInset != lastTopIn || g_dbBottomInset != lastBotIn ||
            fabs(curF.size.w - W) > 0.5 || fabs(curF.size.h - H) > 0.5 ||
            fabs(curIns.top - g_dbTopInset) > 0.5 ||
            fabs(curIns.bottom - g_dbBottomInset) > 0.5) {
            CGRect_t oldF = frameOf(g_dbChatScroll);
            double oldOff = contentOffsetOf(g_dbChatScroll).y;
            lastSv = g_dbChatScroll;
            lastW = W; lastH = H;
            lastTopIn = g_dbTopInset; lastBotIn = g_dbBottomInset;
            vR(g_dbChatScroll, "setFrame:", RECT(0, 0, W, H));
            vBool(g_dbChatScroll, "setClipsToBounds:", 1); /* ai.db60 对话裁剪不穿顶栏快捷栏 */
            v1(g_dbChatScroll, "setBackgroundColor:",
               m0(K("UIColor"), "clearColor"));
            if (respondsTo(g_dbChatScroll, "setContentInset:")) {
                UIEdgeInsets_t ins = { g_dbTopInset, 0, g_dbBottomInset, 0 };
                ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
                    g_dbChatScroll, S("setContentInset:"), ins);
            }
            if (respondsTo(g_dbChatScroll, "setContentInsetAdjustmentBehavior:"))
                v1Long(g_dbChatScroll, "setContentInsetAdjustmentBehavior:", 2);
            styleScrollIndicator(g_dbChatScroll, g_dbTopInset, g_dbBottomInset, 2);
            /* 偏移补偿 hist.natural:frameY 变多少 offset 补多少,
               内容屏幕位置不变,贴底/上滑看历史都不跳;再钳进新可滚范围 */
            if (oldF.size.h > 0) {
                double wantOff = oldOff - oldF.origin.y;
                double contentH = g_dbChatContent
                    ? frameOf(g_dbChatContent).size.h : 0;
                double maxOff = dbChatMaxOff(contentH);
                if (wantOff > maxOff) wantOff = maxOff;
                if (wantOff < -g_dbTopInset) wantOff = -g_dbTopInset;
                if (fabs(wantOff - contentOffsetOf(g_dbChatScroll).y) > 0.5)
                    vPoint(g_dbChatScroll, "setContentOffset:",
                           (CGPoint_t){0, wantOff});
                /* ai.quickinset 快捷栏行数变高底部inset变大时贴底跟随,
                   末条回复不被快捷栏压住(03:08真机三行栏压回复) */
                if (g_dbStickBottom && contentH > 0)
                    vPoint(g_dbChatScroll, "setContentOffset:",
                           (CGPoint_t){0, maxOff});
            }
        }
    }
    dbBringHeaderFront();
    dbToolAdaptiveLayout();   /* build335 键盘/快捷栏/尺寸变时展开卡重算避让 */
    if (!anim303 && !g_dbSuppressCore305) daCoreLayoutChat(); /* build303 动画期不重推inset打断跟随;build305 取终帧不推 */    /* 3.0:六家隔离消息区/网页层跟随宿主布局(键盘/托盘/快捷栏),网页帧由 36b 按 sixai 口径 */
    aiChromeRefresh();     /* 当前 AI 头像/云电脑胶囊/开关胶囊跟随布局(36b) */
    if (g_dbChatContent) {
        CGRect_t cf = frameOf(g_dbChatContent);
        vR(g_dbChatContent, "setFrame:", RECT(0, 0, W, cf.size.h));
    }
    g_dbChatLayoutDepth387--;
}
/* Chat 历史显示同步:进页重排;forceBottom 显式滚到最新,
   贴底跟随才滚,不抢用户上滑看历史的位置。 */
static void dbHistLayoutSync(int forceBottom) {
    if (!g_musePage) return;
    dbChatLayout();
    if (!g_museActive || !g_dbChatScroll || !g_dbChatContent) return;
    if (forceBottom) {
        g_dbForceScrollOnce = 1;
        g_dbStickBottom = 1;
        dbChatRender(1);
    } else if (g_dbStickBottom) {
        dbChatRender(1);
    }
}
/* 键盘托起/恢复(2026-12-25 22:10真机):旧版键盘通知一到就瞬移输入栏+
   整表 dbChatRender 重渲染,WillShow/WillChange/DidChange 三连触发=
   输入栏先窜到终位等键盘慢慢升、对话底部被盖、重渲染卡屏。改:
   同高度通知去重只处理一次;用通知自带 duration/curve 走 UIView
   动画,输入栏+快捷胶囊+滚动区 bottomInset/contentOffset 同步跟随
   键盘升起托起对话底部、收起跟随恢复原位;贴底才滚底,用户滑离
   底部只托栏不抢滚动;不整表重渲染防卡屏;中途反向从呈现位置接续。 */
static CGRect_t dbPresFrame(id_t v) {
    CGRect_t f = frameOf(v);
    id_t layer = v ? m0(v, "layer") : NULL;
    id_t pres = (layer && respondsTo(layer, "presentationLayer"))
        ? m0(layer, "presentationLayer") : NULL;
    if (pres && respondsTo(pres, "position") && respondsTo(pres, "bounds")) {
        CGPoint_t pp = ((CGPoint_t (*)(id_t, SEL_T))objc_msgSend)(pres, S("position"));
        CGRect_t pb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(pres, S("bounds"));
        if (pb.size.w > 0 && pb.size.h > 0)
            f = RECT(pp.x - pb.size.w / 2.0, pp.y - pb.size.h / 2.0,
                     pb.size.w, pb.size.h);
    }
    return f;
}
static void dbKbLayoutAnimated(double dur, long curve) {
    /* build338 同目标重复通知(WillShow/WillChange/DidChange)
       动画中不重启动画:重启动画从呈现位再叠一层=双影 */
    if (CACurrentMediaTime() < g_dbKbAnimUntil338 &&
        fabs(g_dbKbH - g_dbKbTarget338) < 0.5) return;
    g_dbKbTarget338 = g_dbKbH;
    id_t views[4] = { g_dbInputBar, g_dbQuickBar, g_dbTray, g_dbChatScroll }; /* 历史整页滚动区 inset 与栏同动画 hist.natural */
    CGRect_t oldF[4]; int had[4];
    for (int i = 0; i < 4; i++) {
        had[i] = views[i] && m0(views[i], "superview") != NULL;
        oldF[i] = had[i] ? dbPresFrame(views[i]) : (CGRect_t){{0,0},{0,0}};
    }
    double oldBot = g_dbBottomInset, oldTop = g_dbTopInset;
    double oldOff = g_dbChatScroll ? contentOffsetOf(g_dbChatScroll).y : 0;
    int stick = g_dbChatScroll && g_dbChatContent &&
        (g_dbStickBottom || dbChatNearBottom(120.0)) &&
        !(respondsTo(g_dbChatScroll, "isDragging") &&
          mBool0(g_dbChatScroll, "isDragging"));
    /* build325 键盘路:取终帧抑制消息表先跳终位,下方按键盘
       duration同拍推终inset,气泡随键盘收起/展开过渡。 */
    g_dbSuppressCore305=1;
    g_dbBtnFinalPass303=1; dbChatLayout(); g_dbBtnFinalPass303=0; /* build303 键盘接管取终帧放行 */
    g_dbSuppressCore305=0;
    CGRect_t newF[4];
    for (int i = 0; i < 4; i++) newF[i] = had[i] ? frameOf(views[i]) : oldF[i];
    double newBot = g_dbBottomInset, newTop = g_dbTopInset;
    double contentH = g_dbChatContent ? frameOf(g_dbChatContent).size.h : 0;
    double maxOff = dbChatMaxOff(contentH);
    double wantOff = stick ? maxOff : oldOff;
    if (wantOff > maxOff) wantOff = maxOff;
    if (wantOff < -newTop) wantOff = -newTop;
    double dy = had[0] ? fabs(newF[0].origin.y - oldF[0].origin.y) : 0;
    if (dur <= 0.01 || dy < 0.5) {   /* 无动画信息/没动:直接落终态 */
        g_dbKbAnimUntil338 = 0;
        daCoreLayoutChatAnim305(0); /* build325 抑制过必补推终inset */
        if (g_dbChatScroll && fabs(wantOff - oldOff) > 0.5)
            vPoint(g_dbChatScroll, "setContentOffset:", (CGPoint_t){0, wantOff});
        return;
    }
    if (dur > 0.6) dur = 0.6;
    /* 先回旧位/旧 inset 再动画到终态,中途反向从呈现位置接续不跳 */
    for (int i = 0; i < 4; i++) if (had[i]) {
        id_t layer = m0(views[i], "layer");
        if (layer && respondsTo(layer, "removeAnimationForKey:")) {
            v1(layer, "removeAnimationForKey:", ns("af.pos"));
            v1(layer, "removeAnimationForKey:", ns("af.bnd"));
            /* build338 UIView帧动画的position/bounds动画一并清,
               旧动画不与新动画叠呈现=双影 */
            v1(layer, "removeAnimationForKey:", ns("position"));
            v1(layer, "removeAnimationForKey:", ns("bounds"));
        }
        vR(views[i], "setFrame:", oldF[i]);
    }
    if (g_dbChatScroll && respondsTo(g_dbChatScroll, "setContentInset:")) {
        UIEdgeInsets_t ins = { oldTop, 0, oldBot, 0 };
        ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
            g_dbChatScroll, S("setContentInset:"), ins);
        vPoint(g_dbChatScroll, "setContentOffset:", (CGPoint_t){0, oldOff});
    }
    g_dbKbAnimUntil338 = CACurrentMediaTime() + dur + 0.05; /* build338 */
    daCoreLayoutChatAnim305(dur); /* build325 气泡与键盘同duration跟随 */
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls, "animateWithDuration:delay:options:animations:completion:")) {
        for (int i = 0; i < 4; i++) if (had[i]) vR(views[i], "setFrame:", newF[i]);
        if (g_dbChatScroll) {
            UIEdgeInsets_t ins = { newTop, 0, newBot, 0 };
            ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
                g_dbChatScroll, S("setContentInset:"), ins);
            vPoint(g_dbChatScroll, "setContentOffset:", (CGPoint_t){0, wantOff});
        }
        return;
    }
    /* options: curve<<16 跟键盘同曲线 + BeginFromCurrentState + AllowUserInteraction */
    id_t view0 = views[0], view1 = views[1], view2 = views[2], view3 = views[3];
    int had0 = had[0], had1 = had[1], had2 = had[2], had3 = had[3];
    CGRect_t newF0 = newF[0], newF1 = newF[1], newF2 = newF[2], newF3 = newF[3];
    unsigned long opts = ((unsigned long)(curve & 0xFF) << 16) | (1UL << 2) | (1UL << 1);
    /* id_t 捕获不 retain:animations block 同步执行,调用前 retain
       四个 view、调用返回后 release 配平,执行期间必活 */
    if (view0) v0(view0, "retain");
    if (view1) v0(view1, "retain");
    if (view2) v0(view2, "retain");
    if (view3) v0(view3, "retain");
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        dur, 0.0, opts,
        (void *)^{
            if (had0 && view0) vR(view0, "setFrame:", newF0);
            if (had1 && view1) vR(view1, "setFrame:", newF1);
            if (had2 && view2) vR(view2, "setFrame:", newF2);
            if (had3 && view3) vR(view3, "setFrame:", newF3);
            if (g_dbChatScroll) {
                UIEdgeInsets_t ins = { newTop, 0, newBot, 0 };
                ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
                    g_dbChatScroll, S("setContentInset:"), ins);
                vPoint(g_dbChatScroll, "setContentOffset:",
                       (CGPoint_t){0, wantOff});
            }
        }, NULL);
    if (view0) v0(view0, "release");
    if (view1) v0(view1, "release");
    if (view2) v0(view2, "release");
    if (view3) v0(view3, "release");
}
static void onMuseKb(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    /* 键盘高度含工具条全程跟踪:发送后工具条出现/消失高度变,不跟踪就重叠 */
    id_t info = note && respondsTo(note, "userInfo") ? m0(note, "userInfo") : NULL;
    id_t frameVal = info ? m1(info, "objectForKey:",
                              ns("UIKeyboardFrameEndUserInfoKey")) : NULL;
    double kbH = 0;
    if (frameVal && respondsTo(frameVal, "CGRectValue")) {
        CGRect_t kf = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(
            frameVal, S("CGRectValue"));
        kbH = g_dbPageH - kf.origin.y;
        if (kbH < 0) kbH = 0;
        if (kf.origin.y >= g_dbPageH - 1.0) kbH = 0;
    }
    { const char *nm = note && respondsTo(note, "name")
                       ? utf8(m0(note, "name")) : "";
      if (nm && strstr(nm, "WillHide")) {
          kbH = 0;   /* 收起通知帧只剩工具条高,不当键盘 */
          /* build272 手动收键盘作废发送保留:收起时原生框仍是第一
             响应=用户/模式切换主动收,清意图+作废代次不强弹;
             网页 blur 收键盘时原生框非第一响应,保留意图等还焦点 */
          if (g_dbInput && respondsTo(g_dbInput, "isFirstResponder") &&
              mBool0(g_dbInput, "isFirstResponder")) {
              g_dbInputWantFocus = 0; g_dbKeepInputGen272++;
          }
      }
      if (kbH > 0 && kbH < 80.0) kbH = 0; }        /* 键盘工具条残留:只剩工具条不抬输入栏 */
    double kbDur = 0; long kbCurve = 7;
    { id_t dv = info ? m1(info, "objectForKey:",
                          ns("UIKeyboardAnimationDurationUserInfoKey")) : NULL;
      if (dv && respondsTo(dv, "doubleValue")) kbDur = mDouble(dv, "doubleValue");
      id_t cv = info ? m1(info, "objectForKey:",
                          ns("UIKeyboardAnimationCurveUserInfoKey")) : NULL;
      if (cv && respondsTo(cv, "longValue"))
          kbCurve = (long)mLL(cv, "longValue"); }
    /* ai.p17 左页键盘锁:左页开着时键盘真弹起来(网页JS抢焦点等)立刻收掉,
       不顶聊天栏、不盖左页 */
    if (kbH > 0 && g_dbLeftKbLock && !g_ceKbPanelInput) {
        dismissKeyboard();
        crumbLog("左页键盘锁 拦下已升键盘 kb=%d kb.leftlock", (int)kbH);
        return;
    }
    static int lastKbModal = -1;
    int kbSame = fabs(kbH - g_dbKbH) < 0.5 &&
                 g_dbKbForModal == lastKbModal;   /* 去重键含 kbForModal,同高换归属也要重排 */
    lastKbModal = g_dbKbForModal;
    { int kbWas = g_dbKbH > 0;
      g_dbKbH = kbH;
      if (kbWas != (kbH > 0)) {   /* 头像固定显示 avatar.kbfixed:升/收跃迁同步头像页冻结/解冻 */
          dbAvatarKbSync();
          crumbLog("头像键盘固定: kb=%d 键盘期间禁止重锁 avatar.kbfixed avatar.noadapt",
                   kbH > 0 ? 1 : 0);
          /* build230 第三方输入法:只记升/收跃迁面包屑,升起期不碰
             accessory/assistantItem、不reloadInputViews,防扩展空白 */
          crumbLog("键盘%s build230 kb.thirdparty h=%d",
                   kbH > 0 ? "升起" : "收起", (int)kbH);
      } }
    if (kbH > 0 && !g_dbKbForModal && g_dbSheetMask) dbAttachSheetClose(-1); /* panel.kb 键盘升起先关工具面板不重叠裁切 */
    /* build230 删:旧版此处每个键盘通知都 ceKillInputAccessory(g_dbInput),
       反复改 inputAssistantItem 致第三方键盘空白;清条已在创建期完成 */
    /* 弹窗键盘收完才解除,关闭瞬间栏不跳起;弹窗接弹窗时新弹窗还在,不误清 */
    if (kbH <= 0) g_ceKbPanelInput = 0;
    if (kbH <= 0 && !g_dbPromptField && !g_dbConvPanel) g_dbKbForModal = 0;
    lastKbModal = g_dbKbForModal;
    if (!g_museActive) return;
    if (kbSame && kbH > 0) return;   /* bugfix.layoutsplit 收键盘重复通知也要重排对齐输入/托盘/快捷栏 */
    if (g_dbKbForModal) { dbChatLayout(); return; }   /* 弹窗键盘不抬聊天栏 */
    g_dbToolAdaptDur = kbDur;   /* build335 展开卡与键盘同拍避让 */
    dbKbLayoutAnimated(kbDur, kbCurve);   /* 跟随键盘托起/恢复,不整表重渲染 */
}
static void dbInputRefresh(void) {
    if (!g_dbInput) return;
    const char *t = utf8(m0(g_dbInput, "text"));
    if (g_dbInputPh) dbBtnHidden260(g_dbInputPh, (t && t[0]) ? 1 : 0);
    /* 输入框文字全显(04:11截图):测高按发送键出现后的最终宽度算——
       有字时右侧麦克风+↑占96,旧逻辑拿切换前宽44的框测高,少算一行;
       高度上限84又把默认发送词全文的第6行裁掉一半(contentOffset被
       光标滚到文末顶掉首行)。上限提到154:默认发送词全文在窄屏
       8行也全显,更长才内部滚动(不折叠、不省略中间)。 */
    /* 测高宽度与布局一致:布局 reserve 恒 52(麦克风/发送同槽互斥显隐),
       旧测高有字按 96 算窄 44pt,行数多算一行撑高输入框 */
    /* build272 测高与瘦布局同宽:左圆+胶囊内边距+右圆+表情位 */
    double slim272 = ceSlimScale272(g_dbPageW);
    double capX272 = 56.0 * slim272;
    double w = g_dbPageW > 0 ? g_dbPageW - 20.0 - capX272 * 2.0 - 12.0 * slim272 - 42.0 * slim272
                             : frameOf(g_dbInput).size.w;
    if (w < 60) w = 200;
    CGSize_t fit = ((CGSize_t (*)(id_t, SEL_T, CGSize_t))objc_msgSend)(
        g_dbInput, S("sizeThatFits:"), (CGSize_t){w, 10000.0});
    double extra = fit.h - 38.0 * slim272;
    if (extra < 0) extra = 0;
    if (extra > 154.0) extra = 154.0;   /* 输入框全显上限:默认发送词不裁首行 */
    if (extra != g_dbInputExtra) {
        g_dbInputExtra = extra;
        if (g_dbInputAnimNext) dbChatLayoutAnimated(); else dbChatLayout();
    }
    dbSendBtnRefresh();   /* 空=麦克风 有字=↑发送(仿真 Muse) */
    /* 全文装得下就钉回顶部:防光标滚文末把首行顶出半行;装不下才滚动 */
    if (fit.h <= frameOf(g_dbInput).size.h + 1.0)
        vPoint(g_dbInput, "setContentOffset:", (CGPoint_t){0, 0});
}
/* kb.manualgate 聊天输入框只手动点才开始编辑:快捷栏/面板/每日推荐/
   清除/切换等控件点按后任何程序化聚焦一律拒绝,不弹键盘 */
static signed char onMuseInputShouldBegin(id_t self, SEL_T cmd, id_t tv) {
    (void)self; (void)cmd; (void)tv;
    if (CACurrentMediaTime() - g_dbInputManualTapAt < 1.5) return 1;
    crumbLog("kb.manualgate 拒绝非手动聚焦聊天输入框");
    return 0;
}
static void onMuseInputBegin(id_t self, SEL_T cmd, id_t tv) {
    (void)self; (void)cmd;
    if (tv && g_dbInput && tv != g_dbInput) return;
    g_dbInputWantFocus = 1;   /* 光标不丢失:用户点了输入框,记键盘意图 */
    g_dbCursorSendLatch273 = 1; /* build273 光标一出现左圆固定发送↑,空框也不显声波 */
    int emojiWas273 = g_dbEmojiOpen257;
    if (emojiWas273) { dbBtnSnap260(); dbEmojiClose257(); }
    g_dbKbForModal = 0;
    /* ai.db79 开始输入不换底色:系统聚焦若给textView垫白,同帧清回透明,
       ai.db105 底色恒走输入栏液态玻璃,输入/不输入一致 */
    if (tv) { v1(tv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
              vBool(tv, "setOpaque:", 0); }
    dbSendBtnRefresh(); /* build273 先锁发送再跑整栏动画,箭头不被旧态压没 */
    if (emojiWas273) dbBtnRun260(); /* build260 面板下滑+左圆双向过渡同拍 */
    crumbLog("build273 光标固定发送 latch=1");
}
static void onMuseInputEnd273(id_t self, SEL_T cmd, id_t tv) {
    (void)self; (void)cmd;
    if (!tv || !g_dbInput || tv != g_dbInput) return;
    /* 光标消失才解除锁存;发送后build272还焦点会再走Begin重新锁↑。
       表情面板/按住模式/手动收键盘均经此回声波,不靠删空自动切换。 */
    if (g_dbCursorSendLatch273) {
        g_dbCursorSendLatch273 = 0;
        dbSendBtnRefresh();
        crumbLog("build273 光标消失解除发送锁 latch=0");
    }
}
void dlPanTextChanged(id_t tv);
/* build268 用户令只留一发送:删输入法发送钮,只留左圆↑发送;
   回车恢复换行,不再拦截发送。 */
typedef struct { unsigned long location, length; } CeRange253;
static signed char onMuseInputShouldChange253(id_t self, SEL_T cmd, id_t tv, CeRange253 range, id_t text) {
    (void)self; (void)cmd; (void)range;
    if (!tv || tv != g_dbInput) return 1;
    (void)text;
    return 1; /* build268 回车只换行,发送只认左圆↑ */
}
static void onMuseInputChanged(id_t self, SEL_T cmd, id_t tv) {
    (void)self; (void)cmd;
    if (tv && tv != g_dbInput) { dlPanTextChanged(tv); return; }
    g_dbInputWantFocus = 1;   /* 光标不丢失:打字中意图保持 */
    g_dbCursorSendLatch273 = 1; /* build273 打字/删空全程锁↑,删到空不切声波 */
    g_dbKbForModal = 0;   /* 在聊天输入框打字:键盘归聊天栏,标记必清防残留 */
    dbInputRefresh();
}
/* 待发长指令：全文持久化且输入框全文显示(05:16用户:要完全显示,
   不要中途隐藏)——不再生成【待发指令】摘要折叠中间内容;长文只在
   框内滚动,发送读框内全文,用户改哪发哪。 */
static void dbDraftPath(char *out, size_t cap) {
    snprintf(out, cap, "%s/Documents/exports/muse-draft.txt", g_root);
}
static void dbDraftPersist(void) {
    if (aiCurIdx() > 0) return;   /* 非 Muse 草稿进各自 SQLite,不动 Muse 草稿文件 */
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/exports", g_root); mkdir(dir, 0755);
    char path[MAX_PATH]; dbDraftPath(path, sizeof(path));
    if (g_dbDraftText && g_dbDraftText[0]) {
        id_t body = m1(K("NSMutableString"), "stringWithString:",
                       ns(g_dbDraftSummary));
        v1(body, "appendString:", ns("\n"));
        v1(body, "appendString:", ns(g_dbDraftText));
        id_t data = m1(body, "dataUsingEncoding:", (id_t)4);
        if (data) m2(data, "writeToFile:atomically:", ns(path), (id_t)1);
    } else unlink(path);
}
static void dbDraftClear(void) {
    if (aiCurIdx() > 0) return;   /* 非 Muse 不碰 Muse 全局草稿 */
    free(g_dbDraftText); g_dbDraftText = NULL;
    g_dbDraftSummary[0] = 0;
    dbDraftPersist();
}
static void dbDraftLoad(void) {
    if (aiCurIdx() > 0) return;
    if (g_dbDraftText) return;
    char path[MAX_PATH]; dbDraftPath(path, sizeof(path));
    id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(path));
    if (!data || lengthOf(data) == 0) return;
    id_t str = ((id_t (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
        m0(K("NSString"), "alloc"), S("initWithData:encoding:"), data, 4);
    const char *t = utf8(str);
    if (!t || !t[0]) return;
    const char *nl = strchr(t, '\n');
    if (!nl || !nl[1]) return;
    size_t sl = (size_t)(nl - t);
    if (sl >= sizeof(g_dbDraftSummary)) sl = sizeof(g_dbDraftSummary) - 1;
    memcpy(g_dbDraftSummary, t, sl); g_dbDraftSummary[sl] = 0;
    g_dbDraftText = dbDup(nl + 1);
}
static void dbInputSetText(const char *t, int focus) {
    if (!g_dbInput) return;
    /* 输入框全文显示不折叠:多长都整段进框,不加摘要前缀、不省略中间;
       超过框高只在框内滚动。长文仍持久化草稿供重启恢复(恢复也显全文)。 */
    if (aiCurIdx() == 0 && t && strlen(t) > 300) {
        free(g_dbDraftText);
        g_dbDraftText = dbDup(t);
        g_dbDraftSummary[0] = 0;   /* 不再生成摘要,持久化首行留空 */
        dbDraftPersist();
    } else if (t) dbDraftClear();   /* db115 空串也清草稿,长草稿重启不复活;内已按助手隔离 */
    v1(g_dbInput, "setText:", ns(t ? t : ""));
    vPoint(g_dbInput, "setContentOffset:", (CGPoint_t){0, 0});
    g_dbInputAnimNext = 1;
    dbInputRefresh();
    g_dbInputAnimNext = 0;
    if (t && t[0]) dbPopAnim(g_dbInput, 0.05);
    (void)focus;   /* beta1死规矩:填字不自动弹键盘,手动点输入框才弹 */
}
static char *dbInputFullText(void) {
    const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : NULL;
    if (aiCurIdx() > 0) return dbDup(t ? t : "");   /* 非 Muse 只认框内文 */
    if (!g_dbDraftText) return dbDup(t ? t : "");
    /* 全文已在框里:框内文字就是全文(用户改哪发哪);框被清空=真清空,
       不拿草稿复活。只有旧版残留摘要在框里才回读草稿全文。 */
    if (t && strstr(t, "待发指令")) {
        size_t sl = strlen(g_dbDraftSummary);
        const char *extra = NULL;
        if (t && sl && !strncmp(t, g_dbDraftSummary, sl) && t[sl])
            extra = t + sl;
        size_t cap = strlen(g_dbDraftText) + (extra ? strlen(extra) + 2 : 1);
        char *r = (char *)malloc(cap);
        if (r) {
            if (extra) snprintf(r, cap, "%s\n%s", g_dbDraftText, extra);
            else memcpy(r, g_dbDraftText, cap);
        }
        return r;
    }
    return dbDup(t);
}
/* ID 清单回读计数:一行 name<TAB>bid 计一条。bid 不要求有点号
   (中国电信 CtClient 无点,旧口径 tab&&dot 把它漏数,200 条回读 199
   误报写失败 2026-12-26 真机)。只认 tab 后有非空白 bid;空行、
   纯标题行不计,末行无换行照计,CRLF 兼容。 */
static int dbCountIdLines(const char *t) {
    if (!t) return 0;
    /* BOM 兼容 id.countbom:清单统一 UTF-8 BOM,计数先跳 BOM 三字节,
       不把首行当乱码行;名称<TAB>BundleID 新格式 tab 后 bid 照计 */
    if ((unsigned char)t[0] == 0xEF && (unsigned char)t[1] == 0xBB &&
        (unsigned char)t[2] == 0xBF) t += 3;
    int n = 0; const char *p = t;
    while (*p) {
        const char *eol = strchr(p, '\n');
        long len = eol ? (long)(eol - p) : (long)strlen(p);
        long tabAt = -1;
        for (long i = 0; i < len; i++) if (p[i] == '\t') { tabAt = i; break; }
        if (tabAt >= 0) {
            for (long i = tabAt + 1; i < len; i++)
                if (p[i] != ' ' && p[i] != '\r' && p[i] != '\t') { n++; break; }
        }
        if (!eol) break;
        p = eol + 1;
    }
    return n;
}
/* 原始字节计数 id.countbom:写入回读走 fopen 原始字节数到1215,
   容器校验旧走 NSString initWithData UTF-8 读 BOM 文件数到0误拦
   (2026-12-26 14:38日志 txt条数0 期望1215)。统一原始字节读+
   dbCountIdLines 跳 BOM;托盘多份清单取最大条数,首份读不到不直接判0。 */
static int dbCountIdFile(const char *path) {
    FILE *fp = path ? fopen(path, "rb") : NULL;
    if (!fp) return -1;
    fseek(fp, 0, SEEK_END); long sz = ftell(fp); fseek(fp, 0, SEEK_SET);
    if (sz <= 0 || sz > 32L * 1024 * 1024) { fclose(fp); return -1; }   /* 托盘误放超大文件不整读 OOM */
    char *rb = (char *)malloc((size_t)sz + 1);
    if (!rb) { fclose(fp); return -1; }
    size_t rd = fread(rb, 1, (size_t)sz, fp); fclose(fp);
    rb[rd] = 0;
    int n = dbCountIdLines(rb);
    free(rb);
    return n;
}
/* build273 架构优化:左圆状态单一判定入口(0声波 1发送↑ 2停止■)。
   光标锁存优先于空内容;生成中无内容保留停止入口;按住模式不锁发送。 */
static int dbLeftState273(int hasText, int curGen) {
    /* build308 箭头固定:发送粒子吸到箭头尖再射出全程(约0.96s)左圆
       界面恒↑,不因输入清空/生成态切停止■/声波,也不走双向过渡;
       飞行结束解锁回调再按当时状态切换。飞行中点按仍可停止(2225)。 */
    if (CACurrentMediaTime() < g_dbArrowFix308Until) return 1;
    if (hasText || g_dbTrayN > 0) return 1;
    if (curGen) return 2;
    if (g_dbCursorSendLatch273 && !g_dbHoldVoice254) return 1;
    return 0;
}
/* 输入框左圆:空且无光标=声波;有字/附件/光标锁存=发送↑;生成中无内容=停止■ */
static void dbSendBtnRefresh(void) {
    if (!g_dbSendBtn || !m0(g_dbSendBtn, "superview")) return;
    const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
    int hasText = 0;
    if (t) for (const char *q = t; *q; q++)
        if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t') { hasText = 1; break; }
    int curGen = aiCurIdx() > 0 ? (g_dbGen != 0) : g_dbGen; /* 新核心生成态回写 g_dbGen */
    /* build273 光标锁存优先于空内容:光标在就固定发送↑,输入/删空不自动
       切声波;唯一例外生成中无内容仍显停止■(否则失去停止入口),生成结束
       锁存未解除自动回↑。有字/附件照常↑。 */
    int state = dbLeftState273(hasText, curGen);
    if (state == g_dbRightState && g_dbMicBtn) { dbChatLayout(); return; }
    int oldState273 = g_dbRightState;
    g_dbRightState = state;
    if (g_dbMicBtn) { /* build284 左圆主题色统一:按住模式显键盘不被声波冲掉,色恒ceAccent */
        id_t micIm280 = sfSymbol(g_dbHoldVoice254 ? "keyboard"
                                 : "dot.radiowaves.left.and.right",
                                 g_dbHoldVoice254 ? 24.0 : 22.0);
        if (!micIm280 && !g_dbHoldVoice254) micIm280 = sfSymbol("mic", 20.0);
        if (micIm280) dbBottomIconOverlay(g_dbMicBtn, micIm280, ceAccent()); }
    const char *names[3] = {"麦克风", "麦克风+发送", "停止"};
    appLog("发送键标题切换: %s", names[state]);
    crumbLog("build284 主题色统一左圆恒ceAccent state=%d theme=%d", state, ceThemeColorIdx());
    mCN(g_dbSendBtn, "setTitle:forState:", ns(""), 0);
    if (state == 0) dbLeftIcon271(g_dbSendBtn, NULL, 18.0);
    if (state == 1) {
        dbLeftIcon271(g_dbSendBtn, "arrow.up", 22.0);
        if (!sfSymbol("arrow.up", 22.0)) {
            mCN(g_dbSendBtn, "setTitle:forState:", ns("↑"), 0);
            mCN(g_dbSendBtn, "setTitleColor:forState:", ceAccent(), 0); /* build284 主题色 */
        }
        v1(g_dbSendBtn, "setAccessibilityLabel:", ns("发送"));
    } else if (state == 2) {
        dbLeftIcon271(g_dbSendBtn, "square.fill", 18.0); /* build280 停止方块与声波/箭头视觉等大 */
        if (!sfSymbol("square.fill", 18.0)) {
            mCN(g_dbSendBtn, "setTitle:forState:", ns("■"), 0);
            mCN(g_dbSendBtn, "setTitleColor:forState:", ceAccent(), 0); /* build284 主题色 */
        }
        v1(g_dbSendBtn, "setAccessibilityLabel:", ns("停止生成"));
    }
    /* build271 发送钮恒透明无自身玻璃(玻璃是底下常驻左圆),不重套
       configuration、不ceSwapIn/ceCrossfade淡入缩放,输入不闪 */
    dbStripBtnGlass(g_dbSendBtn);
    vBool(g_dbSendBtn, "setClipsToBounds:", 0);
    dbChatLayout();
    dbLeftBidirectional273(oldState273, state); /* build273 双向过渡同拍 */
}

/* ---------- 真语音:AVAudioEngine 采集 + SFSpeechRecognizer 中文转写 ----------
   点麦克风开始录音:输入框变录音条(垃圾桶/计时/波形/■完成/↑发送,仿真 Muse);
   ■ 停录转文字进输入框可改,↑ 停录转文字直接发送,垃圾桶取消丢弃。
   权限/不可用/没听清都明示,不假装;日志只记时长与字数,不记转写内容。
   闪退防御(21:36点麦克风崩):语音全链@try兜底(音频格式/识别任务抛
   NSException不再闪退),权限与识别回调一律回主线程再碰UI,音频格式
   先验sampleRate/声道再装tap,每步面包屑落盘可定案。 */
static void dbVoiceOnMain(void (^work)(void)) {
    if (!work) return;
    id_t th = K("NSThread");
    if (th && mBool0(th, "isMainThread")) { work(); return; }
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (mq) {
        void *cp = _Block_copy(work);
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            mq, S("addOperationWithBlock:"), cp);
        _Block_release(cp);   /* 队列已 copy,释放自己这份配平不漏 */
    }
    else work();
}

/* build256 微信按住说话浮层:压暗+波形气泡+底部左取消/右转文字弧区。
   松手(中区)=转写直发(发语音);滑左取消;滑右转文字填框。浮层不吃触摸,
   手指滑动仍由按住按钮的 UIControl tracking 回报。 */
static CGRect_t g_holdBubBase258, g_holdCpBase258, g_holdTpBase258; static int g_holdBaseSet258;
/* build264 两边弧区按微信截图一比一(形状动画抄,颜色除外走主题玻璃):
   胶囊宽0.54W高64,外侧出屏16%,左倾-6.9°右倾+6.9°,整颗抬到输入栏
   上方不压dock/输入栏(旧ph86 py=H-144正压dock)。带transform不走
   animFrameEase(setFrame未定义),选中放大走transform.scale同曲线。 */
static void dbHoldArc264(id_t v, double ang, double scale, double fromScale) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:") && fabs(fromScale - scale) > 0.001) {
        id_t sa = basicAnim("transform.scale", numd(fromScale), numd(scale), CE_ANIM_OPEN, 0, 0, 0);
        { id_t tf = ceEaseCurve(1); if (sa && tf) v1(sa, "setTimingFunction:", tf); }
        keepAnim(sa); if (sa) m2(layer, "addAnimation:forKey:", sa, ns("hold264.scale"));
    }
    double c = cos(ang) * scale, s = sin(ang) * scale;
    CGAffine_t t = {c, s, -s, c, 0, 0};
    ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(v, S("setTransform:"), t);
}
/* build265 录音底色协调去描边:旧版applyGlassUnified白雾玻璃下再垫
   setBackgroundColor实色(ceAccent/ceRed)+dbRound裁剪,玻璃折射边缘
   露出饱和实色一圈描边(真机截图红圈),底色发飘不协调。改颜色只走
   玻璃自身tintColor(applyGlassEx饱和tint路),宿主恒透明、无裁剪、
   borderWidth恒0,气泡/弧区与全App彩色玻璃同配方。tint=NULL=白雾。 */
static void dbHoldTint265(id_t v, double radius, id_t tint) {
    if (!v) return;
    applyGlassEx(v, radius, tint, CE_TOOL_GLASS_OVERLAY, 0, ceCard(),
                 CE_GLASS_STYLE_REGULAR);
    v1(v, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(v, "setOpaque:", 0); vBool(v, "setClipsToBounds:", 0);
    id_t layer = m0(v, "layer");
    if (layer) { vBool(layer, "setMasksToBounds:", 0);
                 mD(layer, "setBorderWidth:", 0.0); }
    /* build299 选中颜色不对根因:弧区初建白雾玻璃,选中时只原地改已有
       UIGlassEffect 的 tintColor,真机不重绘(截图:选中转文字弧仍白底、
       白字看不见;气泡初建即带 tint 所以紫色正常)。选中态在玻璃上、
       标签下垫一层主题实色保底,弧区宿主有扇区形状遮罩,垫层只露弧内
       不出描边(build265 描边是无遮罩时垫层溢出玻璃圆角);未选中隐藏,
       回白雾玻璃。气泡同走此路,颜色与选中弧一致。 */
    id_t fill299 = mLong(v, "viewWithTag:", 987299L);
    if (tint) {
        CGRect_t hf299 = frameOf(v);
        if (!fill299) {
            fill299 = initFrame(C("UIView"), RECT(0, 0, hf299.size.w, hf299.size.h));
            v1Long(fill299, "setTag:", 987299L);
            v1Long(fill299, "setAutoresizingMask:", 18);
            vBool(fill299, "setUserInteractionEnabled:", 0);
            if (respondsTo(v, "insertSubview:atIndex:"))
                { long long sc349 = mLL(m0(v, "subviews"), "count"); mCN(v, "insertSubview:atIndex:", fill299, sc349 > 1 ? 1 : sc349); } /* 玻璃上、标签下 build349 钳index防越界 */
            else v1(v, "addSubview:", fill299);
            crumbLog("build299 选中颜色垫实色层 tag=987299");
        }
        vR(fill299, "setFrame:", RECT(0, 0, hf299.size.w, hf299.size.h));
        v1(fill299, "setBackgroundColor:", tinted(tint, 0.88));
        dbRound(fill299, radius);
        vBool(fill299, "setHidden:", 0);
    } else if (fill299) vBool(fill299, "setHidden:", 1);
}
/* build265 弧区标签查找:旧版取subviews[0]实为玻璃层,setTextColor
   打空,选中弧区字一直墨色压彩底。遍历找真UILabel。 */
static id_t dbHoldLabel265(id_t v) {
    id_t subs = v ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sv = atIndex(subs, i);
        if (sv && isKindOf(sv, "UILabel")) return sv;
    }
    return NULL;
}
/* build276 DeepSeek重新设计弧区弯曲(参照微信图):同心环形扇区
   半径R=1.28W(旧3.2W过平,真机红圈),带厚68,外侧落差约58-60pt,
   内端圆头、外侧出屏,标签沿切线倾斜;颜色除外仍主题液态玻璃。
   返回标签中心y(扇区中心线在labelX处),供标签贴带居中。 */
static double dbHoldArcMask266(id_t v, int side, double W, double labelX) {
    if (!v || W <= 0) return 0;
    CGRect_t f = frameOf(v);
    double pw = f.size.w, ph2 = f.size.h, thick = 68.0;
    double R = W * 1.28; /* build276 DeepSeek强弯曲扇区 */
    /* 顶边y:距屏中心越远越低;以最内点为0基准 */
    #define ARC_TOP266(lx) ({ double d_ = (f.origin.x + (lx)) - W / 2.0; \
        double in_ = side == 0 ? (f.origin.x + pw - thick / 2.0) - W / 2.0 \
                               : (f.origin.x + thick / 2.0) - W / 2.0; \
        sqrt(R * R - in_ * in_) - sqrt(R * R - d_ * d_); })
    double capCx = side == 0 ? pw - thick / 2.0 : thick / 2.0;
    double capCy = ARC_TOP266(capCx) + thick / 2.0;
    id_t path = m0(K("UIBezierPath"), "bezierPath");
    if (!path) return capCy;
    #define ARC_PT266(x, y, first) do { \
        ((void (*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(path, \
            S(first ? "moveToPoint:" : "addLineToPoint:"), (CGPoint_t){x, y}); } while (0)
    int N = 48; /* build268 扇区采样加密贴真圆弧 */
    if (side == 0) { /* 左:顶边外->内,内端圆头,底边内->外 */
        for (int i = 0; i <= N; i++) { double x = capCx * i / N;
            ARC_PT266(x, ARC_TOP266(x), i == 0); }
        for (int i = 1; i <= 12; i++) { double a = -1.5707963 + 3.1415927 * i / 12;
            ARC_PT266(capCx + cos(a) * thick / 2.0, capCy + sin(a) * thick / 2.0, 0); }
        for (int i = N; i >= 0; i--) { double x = capCx * i / N;
            ARC_PT266(x, ARC_TOP266(x) + thick, 0); }
    } else { /* 右:顶边内->外,外端直切(出屏),底边外->内,内端圆头 */
        for (int i = 0; i <= N; i++) { double x = capCx + (pw - capCx) * i / N;
            ARC_PT266(x, ARC_TOP266(x), i == 0); }
        for (int i = N; i >= 0; i--) { double x = capCx + (pw - capCx) * i / N;
            ARC_PT266(x, ARC_TOP266(x) + thick, 0); }
        for (int i = 1; i <= 12; i++) { double a = 1.5707963 + 3.1415927 * i / 12;
            ARC_PT266(capCx + cos(a) * thick / 2.0, capCy + sin(a) * thick / 2.0, 0); }
    }
    v0(path, "closePath");
    id_t mask = m0(m0(K("CAShapeLayer"), "alloc"), "init");
    if (mask) {
        vR(mask, "setFrame:", RECT(0, 0, pw, ph2));
        v1(mask, "setPath:", m0(path, "CGPath"));
        id_t layer = m0(v, "layer");
        if (layer) v1(layer, "setMask:", mask); /* setMask retain,平衡alloc */
        v0(mask, "release");
    }
    return ARC_TOP266(labelX) + thick / 2.0;
    #undef ARC_TOP266
    #undef ARC_PT266
}
static void dbHoldOvHide256(void) { g_holdBaseSet258 = 0; /* build258 morph基准随浮层重建 */
    id_t ov = g_dbHoldOv256;
    g_dbHoldOv256 = NULL; g_dbHoldBubble256 = NULL; g_dbHoldHint256 = NULL;
    g_dbHoldCancel256 = NULL; g_dbHoldText256 = NULL;
    for (int i = 0; i < 15; i++) g_dbHoldWave256[i] = NULL;
    if (!ov) return;
    /* DawnUI 语音浮层关闭:dawn-exit 淡出+气泡轻缩,完成才移除;
       浮层恒不吃触摸(手指 tracking 在按住钮),退场不挡不穿透误触。
       RM 只淡。全局先清,新一轮按压可立即重建不串。 */
    v0(ov, "retain");
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls,
        "animateWithDuration:delay:options:animations:completion:")) {
        v0(ov, "removeFromSuperview"); v0(ov, "release"); v0(ov, "release");
        return;
    }
    int rm = UIAccessibilityIsReduceMotionEnabled();
    void (^anim)(void) = ^{
        mD(ov, "setAlpha:", 0.0);
        if (!rm) {
            CGAffine_t tr = {0.98, 0, 0, 0.98, 0, 18.0};
            ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
                ov, S("setTransform:"), tr);
        }
    };
    void (^comp)(signed char) = ^(signed char fin) {
        (void)fin;
        v0(ov, "removeFromSuperview"); v0(ov, "release"); v0(ov, "release");
    };
    void *ca = _Block_copy(anim), *cc = _Block_copy(comp);
    ((void(*)(id_t,SEL_T,double,double,unsigned long,void*,void*))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        rm ? 0.18 : 0.30, 0.0, (1UL<<16)|(1UL<<2), ca, cc);
    _Block_release(ca); _Block_release(cc);
}
static void dbHoldOvZone256(int zone) {
    g_dbHoldZone256 = zone;
    if (!g_dbHoldOv256) return;
    id_t white = rgbd(1, 1, 1, 1);
    /* build258 三态morph同曲线:气泡/两弧区同CE_ANIM_OPEN同animFrameEase */
    { CGRect_t bubBase = g_holdBubBase258, cpBase = g_holdCpBase258, tpBase = g_holdTpBase258;
      if (!g_holdBaseSet258 && g_dbHoldBubble256 && g_dbHoldCancel256 && g_dbHoldText256) {
          bubBase = g_holdBubBase258 = frameOf(g_dbHoldBubble256);
          cpBase = g_holdCpBase258 = frameOf(g_dbHoldCancel256);
          tpBase = g_holdTpBase258 = frameOf(g_dbHoldText256); g_holdBaseSet258 = 1; }
      if (g_holdBaseSet258 && g_dbHoldBubble256) {
          /* build264 视频逐帧:滑取消气泡缩成小方,滑转文字气泡拉宽,回中190 */
          double bw264 = zone == 1 ? 104.0 : zone == 2 ? (g_dbPageW > 0 ? g_dbPageW * 0.80 : 344.0) : bubBase.size.w;
          double cx264 = bubBase.origin.x + bubBase.size.w / 2.0;
          animFrameEase(g_dbHoldBubble256, RECT(cx264 - bw264 / 2.0, bubBase.origin.y,
                          bw264, bubBase.size.h), CE_ANIM_OPEN, zone != 0);
          (void)cpBase; (void)tpBase;
          /* build266 弧区弯曲自带斜势不再旋转,选中放大1.12回中1.0同曲线 */
          dbHoldArc264(g_dbHoldCancel256, 0, zone == 1 ? 1.12 : 1.0, zone == 1 ? 1.0 : 1.12);
          dbHoldArc264(g_dbHoldText256, 0, zone == 2 ? 1.12 : 1.0, zone == 2 ? 1.0 : 1.12);
      } }
    if (g_dbHoldBubble256)
        dbHoldTint265(g_dbHoldBubble256, 18.0, zone == 1 ? ceRed() : ceAccent());
    if (g_dbHoldHint256)
        v1(g_dbHoldHint256, "setText:", ns(zone == 1 ? "松手 取消" : zone == 2 ? "松手 转文字" : "松手 发语音"));
    if (g_dbHoldCancel256) {
        dbHoldTint265(g_dbHoldCancel256, 34.0,
                      zone == 1 ? ceRed() : NULL);
        id_t l = dbHoldLabel265(g_dbHoldCancel256);
        if (l) v1(l, "setTextColor:", zone == 1 ? white : ceInk());
    }
    if (g_dbHoldText256) {
        dbHoldTint265(g_dbHoldText256, 34.0,
                      zone == 2 ? ceAccent() : NULL);
        id_t l = dbHoldLabel265(g_dbHoldText256);
        if (l) v1(l, "setTextColor:", zone == 2 ? white : ceInk());
    }
}
static void dbHoldOvShow256(void) {
    dbHoldOvHide256();
    id_t host = g_rootView ? g_rootView : g_mainWindow;
    if (!host) return;
    CGRect_t hf = frameOf(host);
    double W = hf.size.w > 0 ? hf.size.w : g_dbPageW, H = hf.size.h > 0 ? hf.size.h : g_dbPageH;
    if (W <= 0 || H <= 0) return;
    id_t ov = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(ov, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* build258 不压暗 */
    vBool(ov, "setOpaque:", 0);
    vBool(ov, "setUserInteractionEnabled:", 0);
    v1(host, "addSubview:", ov); v0(ov, "retain"); g_dbHoldOv256 = ov;
    /* build275 背景统一:录音界面背景统一页底色ceSoft(深浅/主题同口径),
       盖住聊天内容/头像/顶部按钮的杂色透出,只到输入栏顶上方,
       输入栏与dock不遮;不压暗,0.18s淡入 */
    { int bgOn280 = bgIsCustom() && (bgPagesMask() & 4);
      id_t bg275 = initFrame(C(bgOn280 ? "UIImageView" : "UIView"), RECT(0, 0, W, H - 160.0));
      if (bgOn280) { v1(bg275, "setImage:", bgCurrentImage());
                     v1Long(bg275, "setContentMode:", 2); vBool(bg275, "setClipsToBounds:", 1); }
      else v1(bg275, "setBackgroundColor:", ceSoft()); /* build280 录音背景与Chat统一 */
      vBool(bg275, "setUserInteractionEnabled:", 0);
      mD(bg275, "setAlpha:", 0.0);
      v1(ov, "addSubview:", bg275);
      id_t cls275 = K("UIView");
      if (cls275 && respondsTo(cls275, "animateWithDuration:delay:options:animations:completion:"))
          ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
              cls275, S("animateWithDuration:delay:options:animations:completion:"),
              0.18, 0.0, (2UL << 16) | (1UL << 2) | (1UL << 1),
              (void *)^{ mD(bg275, "setAlpha:", 1.0); }, NULL);
      else mD(bg275, "setAlpha:", 1.0); }
    double bw = 190.0, bh = 92.0, bx = (W - bw) / 2.0, by = H * 0.42;
    id_t bub = initFrame(C("UIView"), RECT(bx, by, bw, bh));
    dbHoldTint265(bub, 18.0, ceAccent()); /* build265 彩色玻璃tint,无实色垫底描边 */
    vBool(bub, "setUserInteractionEnabled:", 0);
    v1(ov, "addSubview:", bub); g_dbHoldBubble256 = bub;
    for (int i = 0; i < 15; i++) {
        id_t bar = initFrame(C("UIView"), RECT(bx + 28 + i * 9.2, by + bh / 2 - 8, 4, 16));
        v1(bar, "setBackgroundColor:", rgbd(1, 1, 1, 0.95)); dbRound(bar, 2.0);
        vBool(bar, "setUserInteractionEnabled:", 0);
        v1(ov, "addSubview:", bar); g_dbHoldWave256[i] = bar;
    }
    g_dbHoldHint256 = newLabel(ov, bx - 40, by + bh + 10, bw + 80, 24, "松手 发语音", 16, 0.30, ceInk());
    v1Long(g_dbHoldHint256, "setTextAlignment:", 1);
    /* build276 DeepSeek强弯曲:宽0.56W带厚68+落差约60=框高132,
       外侧出屏18%,底边仍在输入栏顶上方(H-194)不压输入栏/dock */
    double pw = W * 0.56, ph = 132.0, py = H - 194.0 - ph;
    id_t cp = initFrame(C("UIView"), RECT(-pw * 0.18, py, pw, ph));
    dbHoldTint265(cp, 34.0, NULL); /* build265 白雾玻璃,选中才上tint */
    vBool(cp, "setUserInteractionEnabled:", 0); v1(ov, "addSubview:", cp); g_dbHoldCancel256 = cp;
    double cly = dbHoldArcMask266(cp, 0, W, pw * 0.59);
    id_t cl = newLabel(cp, pw * 0.18, cly - 12, pw * 0.82, 24, "取消", 16, 0.30, ceInk());
    v1Long(cl, "setTextAlignment:", 1);
    dbHoldArc264(cl, -0.14, 1.0, 1.0); /* build276 标签沿弧切线倾斜 */
    id_t tp = initFrame(C("UIView"), RECT(W - pw * 0.82, py, pw, ph));
    dbHoldTint265(tp, 34.0, NULL);
    vBool(tp, "setUserInteractionEnabled:", 0); v1(ov, "addSubview:", tp); g_dbHoldText256 = tp;
    double tly = dbHoldArcMask266(tp, 1, W, pw * 0.41);
    id_t tl = newLabel(tp, 0, tly - 12, pw * 0.82, 24, "滑到这里 转文字", 16, 0.30, ceInk());
    v1Long(tl, "setTextAlignment:", 1);
    dbHoldArc264(tl, 0.14, 1.0, 1.0); /* build276 标签沿弧切线倾斜 */
    dbHoldArc264(cp, 0, 1.0, 0.92);
    dbHoldArc264(tp, 0, 1.0, 0.92);
    dbHoldOvZone256(0);
    /* DawnUI 语音浮层展开:气泡弹簧放大淡入、提示上浮、波形错峰;
       弧区已有 0.92->1 同曲线。RM 只淡。气泡/弧区圆角玻璃恒定,
       全程无矩形;浮层不吃触摸。 */
    { int rm = UIAccessibilityIsReduceMotionEnabled();
      id_t tf = ceEaseCurve(1);
      id_t bl = bub ? m0(bub, "layer") : NULL;
      if (bl && respondsTo(bl, "addAnimation:forKey:")) {
          id_t op = basicAnim("opacity", numd(0.0), numd(1.0), 0.42, 0.0, 0, 0);
          if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                    m2(bl, "addAnimation:forKey:", op, ns("dawn.voice.bub.op")); }
          if (!rm) {
              id_t sa = basicAnim("transform.scale", numd(0.86), numd(1.0),
                                  0.42, 0.0, 0, 0);
              if (sa) { if (tf) v1(sa, "setTimingFunction:", tf);
                        m2(bl, "addAnimation:forKey:", sa, ns("dawn.voice.bub.sc")); }
              id_t ty = basicAnim("transform.translation.y", numd(18.0),
                                  numd(0.0), 0.42, 0.0, 0, 0);
              if (ty) { if (tf) v1(ty, "setTimingFunction:", tf);
                        m2(bl, "addAnimation:forKey:", ty, ns("dawn.voice.bub.y")); }
          }
      }
      id_t hl = g_dbHoldHint256 ? m0(g_dbHoldHint256, "layer") : NULL;
      if (hl && respondsTo(hl, "addAnimation:forKey:")) {
          id_t op = basicAnim("opacity", numd(0.0), numd(1.0), 0.42, 0.05, 0, 0);
          if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                    m2(hl, "addAnimation:forKey:", op, ns("dawn.voice.hint.op")); }
          if (!rm) {
              id_t ty = basicAnim("transform.translation.y", numd(10.0),
                                  numd(0.0), 0.42, 0.05, 0, 0);
              if (ty) { if (tf) v1(ty, "setTimingFunction:", tf);
                        m2(hl, "addAnimation:forKey:", ty, ns("dawn.voice.hint.y")); }
          }
      }
      for (int i = 0; i < 15; i++) {
          id_t wl = g_dbHoldWave256[i] ? m0(g_dbHoldWave256[i], "layer") : NULL;
          if (!wl || !respondsTo(wl, "addAnimation:forKey:")) continue;
          id_t op = basicAnim("opacity", numd(0.0), numd(1.0), 0.36,
                              rm ? 0.0 : i * 0.012, 0, 0);
          if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                    m2(wl, "addAnimation:forKey:", op, ns("dawn.voice.wave.op")); }
      }
    }
    crumbLog("build276 DeepSeek优化弧区强弯曲 R=1.28W thick=68 pw=%.0f ph=%.0f py=%.0f W=%.0f H=%.0f", pw, ph, py, W, H);
}
/* build275 按住触发:touchDown 只登记待触发,不弹浮层不开录;按满
   0.30s 才真正触发(浮层+录音),门槛内松手=点按,直接忽略。
   世代号防旧定时器串到下一次按压。 */
static int g_holdPending275, g_holdActive275, g_holdGen275;
static double g_holdDownAt275;
static void onHoldVoiceArm275(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = (obj && respondsTo(obj, "intValue")) ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_holdGen275 || !g_dbHoldPress254 || !g_holdPending275 || g_holdActive275) return;
    g_holdPending275 = 0; g_holdActive275 = 1;
    if (g_dbHoldBtn254) mCN(g_dbHoldBtn254, "setTitle:forState:", ns("松开 结束"), 0);
    dbHoldOvShow256();
    if (g_dbHoldZone256) dbHoldOvZone256(g_dbHoldZone256); /* 门槛内已滑到判区,触发即对位 */
    crumbLog("build275 按住满0.30s触发录音 zone=%d", g_dbHoldZone256);
    dbVoiceStart();
    dbChatLayout();
}
static void onHoldVoice256(id_t self, SEL_T cmd, id_t sender, id_t event) {
    (void)self; (void)cmd; (void)sender;
    id_t all = event && respondsTo(event, "allTouches") ? m0(event, "allTouches") : NULL;
    id_t arr = all && respondsTo(all, "allObjects") ? m0(all, "allObjects") : NULL;
    id_t t = arr && countOf(arr) > 0 ? atIndex(arr, 0) : NULL;
    if (!t && !g_dbHoldPress254) return;
    /* build275 无touch对象兜底按松手处理,防浮层/录音卡死不收 */
    long phase = t && respondsTo(t, "phase") ? (long)mLL(t, "phase") : 3;
    CGPoint_t pt = t && respondsTo(t, "locationInView:")
        ? ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(t, S("locationInView:"), NULL)
        : (CGPoint_t){0, 0};
    double W = g_dbPageW > 0 ? g_dbPageW : 430.0, H = g_dbPageH > 0 ? g_dbPageH : 932.0;
    if (phase == 0) { /* began:build275 只登记待触发,按满0.30s才弹浮层开录 */
        if (g_dbHoldPress254) return;
        g_dbHoldPress254 = 1; g_dbHoldZone256 = 0;
        g_holdPending275 = 1; g_holdActive275 = 0; g_holdDownAt275 = dbNow();
        int gen = ++g_holdGen275;
        dbLater("doHoldVoiceArm275:", mLong(K("NSNumber"), "numberWithInt:", gen), 0.30);
        crumbLog("build275 按下待触发 gen=%d", gen);
        return;
    }
    if (!g_dbHoldPress254) return;
    if (phase == 1 || phase == 2) { /* moved/stationary 判区 */
        int zone = 0;
        if (pt.y > H - 360.0) { /* build264 判区跟弧区上移(py=H-258) */
            if (pt.x < W * 0.42) zone = 1;
            else if (pt.x > W * 0.58) zone = 2;
        }
        if (zone != g_dbHoldZone256) {
            crumbLog("build256 滑动判区 zone=%d x=%.0f y=%.0f", zone, pt.x, pt.y);
            if (g_holdActive275) dbHoldOvZone256(zone); /* build275 未触发只记判区 */
            else g_dbHoldZone256 = zone;
        }
        return;
    }
    /* ended/cancelled */
    if (g_holdPending275 && !g_holdActive275) { /* build275 门槛内松手=点按,不触发 */
        g_dbHoldPress254 = 0; g_holdPending275 = 0; g_holdGen275++;
        crumbLog("build275 点按未按满忽略 dur=%.2f", dbNow() - g_holdDownAt275);
        return;
    }
    int zone = phase == 4 ? 1 : g_dbHoldZone256;
    g_dbHoldPress254 = 0; g_holdPending275 = 0; g_holdActive275 = 0; g_holdGen275++;
    dbHoldOvHide256();
    if (g_dbHoldBtn254) mCN(g_dbHoldBtn254, "setTitle:forState:", ns("按住 说话"), 0);
    double dur = g_dbVoiceStartAt > 0 ? dbNow() - g_dbVoiceStartAt : 0;
    crumbLog("build256 松手 zone=%d dur=%.1f state=%d", zone, dur, g_dbVoiceState);
    if (zone == 1) {
        if (g_dbVoiceState == 1 || g_dbVoiceState == 2 || g_dbVoiceState == 3) dbVoiceCancel(0);
        dbNote("已取消");
    } else if (g_dbVoiceState == 3) {
        dbVoiceCancel(0); dbNote("说话时间太短");
    } else if (g_dbVoiceState == 1 || g_dbVoiceState == 2) {
        if (zone == 2) { /* 转文字:填框并切回文字模式看得见可改,不自动弹键盘 */
            dbVoiceFinish(0);
            if (g_dbHoldVoice254) { g_dbHoldVoice254 = 0;
                if (g_dbMicBtn) { dbLeftIcon271(g_dbMicBtn, "dot.radiowaves.left.and.right", 24.0); /* build271 */ } }
            crumbLog("build256 滑转文字填框");
        } else {
            dbVoiceFinish(1); /* 发语音:转写直发 */
            crumbLog("build256 松手发语音直发");
        }
    }
    dbChatLayout();
}
static void dbVoiceLayout(double barH, double W) {
    if (!g_dbVoiceBar) return;
    double bw = W - 20.0, cy = barH / 2.0;
    id_t subs = m0(g_dbVoiceBar, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        long tag = v && respondsTo(v, "tag")
            ? ((long(*)(id_t, SEL_T))objc_msgSend)(v, S("tag")) : 0;
        if (tag == 2491) vR(v, "setFrame:", RECT(10, cy - 20, 40, 40));
        else if (tag == 2492) vR(v, "setFrame:", RECT(bw - 96, cy - 20, 40, 40));
        else if (tag == 2493) vR(v, "setFrame:", RECT(bw - 48, cy - 20, 40, 40));
    }
    if (g_dbVoiceTime) vR(g_dbVoiceTime, "setFrame:", RECT(54, cy - 11, 52, 22));
    double waveX = bw - 196.0;
    if (waveX < 112.0) waveX = 112.0;
    for (int i = 0; i < 9; i++) {
        if (!g_dbVoiceWave[i]) continue;
        double h = 6.0 + g_dbVoiceLevel * (10.0 + (i % 3) * 7.0);
        if (h > 30.0) h = 30.0;
        vR(g_dbVoiceWave[i], "setFrame:",
           RECT(waveX + i * 10.0, cy - h / 2.0, 5, h));
        dbRound(g_dbVoiceWave[i], 2.5);
    }
}
static void dbVoiceUiSync(void) {
    if (g_dbVoiceTime) {
        int sec = g_dbVoiceStartAt > 0 ? (int)(dbNow() - g_dbVoiceStartAt) : 0;
        if (sec < 0) sec = 0;
        char tb[24]; snprintf(tb, sizeof(tb), "%d:%02d", sec / 60, sec % 60);
        v1(g_dbVoiceTime, "setText:", ns(tb));
    }
    if (g_dbHoldOv256 && g_dbHoldBubble256) { /* build256 浮层波形随电平 */
        CGRect_t bf = frameOf(g_dbHoldBubble256);
        for (int i = 0; i < 15; i++) if (g_dbHoldWave256[i]) {
            double h = 8.0 + g_dbVoiceLevel * (14.0 + (i % 4) * 9.0);
            if (h > 52.0) h = 52.0;
            vR(g_dbHoldWave256[i], "setFrame:",
               RECT(bf.origin.x + (bf.size.w - 140.0) / 2.0 + i * 9.2, bf.origin.y + bf.size.h / 2 - h / 2, 4, h));
        }
    }
    dbChatLayout();
}
static void dbVoicePauseRelease(void);
static id_t g_dbVoiceTapReq;   /* tap block 持有的 req 额外引用,teardown 摘 tap 后释放防每录一次漏一份 */
/* tap 回调 UAF 防线:id_t 捕获不 retain,音频线程 tap 与主线程 teardown
   并发时 req 可能在 append 中途被 release。tap 入口在锁内验 gen/state
   并登记在途,teardown 释放 tapReq 前查在途:有在途就进退休表,由最后
   一个 tap 退出时统一 release;无在途才当场 release。配平:tapReq 的
   一份 retain 只被 release 一次(当场或退休表),退休表满则宁漏不野。 */
static volatile int g_dbVoiceTapLock;
static int g_dbVoiceTapInFlight;
static id_t g_dbVoiceTapRetired[16]; /* build349 整包退休 */
static void dbVoiceTapLock(void) {
    while (!__sync_bool_compare_and_swap(&g_dbVoiceTapLock, 0, 1)) usleep(100);
}
static void dbVoiceTapUnlock(void) { __sync_lock_release(&g_dbVoiceTapLock); }
static int dbVoiceTapEnter(int gen) {
    dbVoiceTapLock();
    int ok = gen == g_dbVoiceGen && g_dbVoiceState == 1;
    if (ok) g_dbVoiceTapInFlight++;
    dbVoiceTapUnlock();
    return ok;
}
static void dbVoiceTapExit(void) {
    id_t rel[16]; int n = 0;
    dbVoiceTapLock();
    if (g_dbVoiceTapInFlight > 0) g_dbVoiceTapInFlight--;
    if (g_dbVoiceTapInFlight == 0) {
        for (int i = 0; i < 16; i++)
            if (g_dbVoiceTapRetired[i]) {
                rel[n++] = g_dbVoiceTapRetired[i];
                g_dbVoiceTapRetired[i] = NULL;
            }
    }
    dbVoiceTapUnlock();
    for (int i = 0; i < n; i++) v0(rel[i], "release");
}
static void dbVoiceTapReqRelease(id_t req) {
    if (!req) return;
    dbVoiceTapLock();
    if (g_dbVoiceTapInFlight > 0) {
        for (int i = 0; i < 16; i++)
            if (!g_dbVoiceTapRetired[i]) {
                g_dbVoiceTapRetired[i] = req;
                dbVoiceTapUnlock();
                return;   /* 等最后一个 tap 退出时 release */
            }
        dbVoiceTapUnlock();
        crumbLog("dbVoiceTap 退休表满,tapReq 宁漏不野指针");
        return;
    }
    dbVoiceTapUnlock();
    v0(req, "release");
}
/* 0字重试底座:录音 tap 同步缓存一份 PCM16 单声道。流式识别
   0字/中途报错时,松手后拿这份音频走文件识别反向重试
   (首轮强制端侧→重试服务器,首轮非端侧→重试端侧),不再
   只能提示重说。缓冲在 Begin 主线程预分配(125s 上限与
   120s 录音上限对齐),tap 只在锁内写入不 realloc;
   主线程清理同锁,音频线程不会碰到已释放缓冲。peak/errCode
   只进日志判静音/识别报错,不记转写内容。 */
static short *g_dbVoicePcm;
static size_t g_dbVoicePcmN, g_dbVoicePcmCap;
static int g_dbVoicePcmRate, g_dbVoiceOnDevice, g_dbVoiceRetried;
static int g_dbVoiceStreamDead;
static double g_dbVoicePeak;
static long long g_dbVoiceErrCode;
static char g_dbVoiceRetryPath[512];
static void dbVoicePcmClear(void) {
    dbVoiceTapLock();
    free(g_dbVoicePcm); g_dbVoicePcm = NULL;
    g_dbVoicePcmN = 0; g_dbVoicePcmCap = 0; g_dbVoicePcmRate = 0;
    g_dbVoicePeak = 0;
    dbVoiceTapUnlock();
    if (g_dbVoiceRetryPath[0]) { unlink(g_dbVoiceRetryPath);
        g_dbVoiceRetryPath[0] = 0; }
}
static void dbVoicePcmReset(int rate) {
    dbVoicePcmClear();
    if (rate < 8000 || rate > 96000) return;
    size_t cap = (size_t)rate * 125;
    short *buf = (short *)malloc(cap * sizeof(short));
    if (!buf) { crumbLog("dbVoicePcm 预分配失败,本轮无0字重试音频"); return; }
    dbVoiceTapLock();
    g_dbVoicePcm = buf; g_dbVoicePcmN = 0;
    g_dbVoicePcmCap = cap; g_dbVoicePcmRate = rate;
    dbVoiceTapUnlock();
}
static void dbVoicePcmAppend(int gen, float *ch0, unsigned int frames) {
    if (!ch0 || !frames) return;
    dbVoiceTapLock();
    if (gen == g_dbVoiceGen && g_dbVoiceState == 1 && g_dbVoicePcm) {
        size_t room = g_dbVoicePcmCap - g_dbVoicePcmN;
        size_t n = frames < room ? frames : room;
        for (size_t i = 0; i < n; i++) {
            double v = ch0[i];
            double av = v < 0 ? -v : v;
            if (av > g_dbVoicePeak) g_dbVoicePeak = av;
            if (v > 1.0) v = 1.0; else if (v < -1.0) v = -1.0;
            g_dbVoicePcm[g_dbVoicePcmN + i] = (short)(v * 32767.0);
        }
        g_dbVoicePcmN += n;
    }
    dbVoiceTapUnlock();
}
static double dbVoicePcmSeconds(void) {
    return g_dbVoicePcmRate > 0
        ? (double)g_dbVoicePcmN / (double)g_dbVoicePcmRate : 0;
}
/* 录音与音乐协调:开始先通知播放器渐弱暂停,再切 PlayAndRecord;
   teardown 切回 Playback 后通知渐强恢复。Swift 播放器与本地/
   在线流同口径,重复 began/ended 由各自状态守卫幂等。 */
static void wuiMusicVoiceBegan(void);
static void wuiMusicVoiceEnded(void);
static void dbVoiceMusicTransition(int began) {
    @try {
        id_t bridge = K("IDMusicBridge");
        const char *sel = began ? "voiceRecordingBegan"
                                : "voiceRecordingEnded";
        if (bridge && respondsTo(bridge, sel)) v0(bridge, sel);
    } @catch (...) {
        crumbLog("dbVoiceMusicTransition 桥异常已隔离 began=%d", began);
    }
    @try {
        if (began) wuiMusicVoiceBegan();
        else wuiMusicVoiceEnded();
    } @catch (...) {
        crumbLog("dbVoiceMusicTransition 本地音乐异常已隔离 began=%d",
                 began);
    }
    crumbLog("dbVoiceMusicTransition began=%d", began);
}
/* teardown 逐项隔离:每步独立 @try,一项抛异常不跳过后续清理;
   全局先摘空再清理,异常/重入都不二次 release 同一对象。 */
static void dbVoiceTeardown(int cancelTask) {
    id_t engine = g_dbVoiceEngine; g_dbVoiceEngine = NULL;
    id_t task = g_dbVoiceTask; g_dbVoiceTask = NULL;
    id_t tapReq = g_dbVoiceTapReq; g_dbVoiceTapReq = NULL;
    id_t req = g_dbVoiceReq; g_dbVoiceReq = NULL;
    id_t recog = g_dbVoiceRecog; g_dbVoiceRecog = NULL;
    if (engine) {
        @try {
            id_t input = m0(engine, "inputNode");
            if (input && respondsTo(input, "removeTapOnBus:"))
                ((void(*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                    input, S("removeTapOnBus:"), 0UL);
        } @catch (...) { crumbLog("dbVoiceTeardown removeTap 异常已隔离"); }
        @try { v0(engine, "stop"); }
        @catch (...) { crumbLog("dbVoiceTeardown engine stop 异常已隔离"); }
        dbVoiceTapReqRelease(engine); /* build349 在途tap未退延迟release整包 */
    }
    if (task) {
        if (cancelTask) {
            @try { v0(task, "cancel"); }
            @catch (...) { crumbLog("dbVoiceTeardown task cancel 异常已隔离"); }
        }
        dbVoiceTapReqRelease(task); /* build349 */
    }
    @try { dbVoiceTapReqRelease(tapReq); }   /* 在途 tap 未退则延迟 release */
    @catch (...) { crumbLog("dbVoiceTeardown tapReq release 异常已隔离"); }
    if (req) dbVoiceTapReqRelease(req); /* build349 */
    if (recog) dbVoiceTapReqRelease(recog); /* build349 */
    @try {
        /* ai.db118 录完切回 Playback+扬声器:旧版只停用会话,类别/mode
           留在 PlayAndRecord/voiceChat,紧接着的豆包回复走听筒 */
        ceAudioPlaybackSpeaker("voice-teardown");
    } @catch (...) { crumbLog("dbVoiceTeardown 会话恢复异常已隔离 cancel=%d", cancelTask); }
    dbVoiceMusicTransition(0);   /* Playback 已恢复,音乐渐强续播 */
}
/* 0字文件重试:缓存 PCM 写 WAV,SFSpeechURLRecognitionRequest
   重新识别,端侧设置与首轮反向(首轮端侧无果→服务器;
   首轮非端侧无果→端侧,设备不支持则仍服务器)。成功返回1,
   结果经同一 g_dbVoiceText/g_dbVoiceFinal 回主线程,tick
   state=4 等 final/超时后走 dbVoiceApply 落框或提示;
   失败返回0由 Apply 按0字提示,不直发空。对象入全局与
   首轮同口径,teardown/cancel 统一释放。 */
static int dbVoiceRetryStart(int gen) {
    @try {
    if (!g_dbVoicePcm || g_dbVoicePcmRate <= 0 || g_dbVoicePcmN == 0)
        return 0;
    void *hSp = dlopen("/System/Library/Frameworks/Speech.framework/Speech", 2);
    id_t recogCls = K("SFSpeechRecognizer");
    id_t reqCls = K("SFSpeechURLRecognitionRequest");
    if (!hSp || !recogCls || !reqCls) {
        crumbLog("dbVoiceRetry 识别类不可用 speech=%d recog=%d urlReq=%d",
                 hSp != NULL, recogCls != NULL, reqCls != NULL);
        return 0;
    }
    const char *tmp = getenv("TMPDIR");
    if (!tmp || !tmp[0]) tmp = "/tmp";
    snprintf(g_dbVoiceRetryPath, sizeof(g_dbVoiceRetryPath),
             "%s/idvoice-retry-%d.wav", tmp, gen);
    FILE *fp = fopen(g_dbVoiceRetryPath, "wb");
    if (!fp) { g_dbVoiceRetryPath[0] = 0; return 0; }
    unsigned int rate = (unsigned int)g_dbVoicePcmRate;
    unsigned int dataBytes = (unsigned int)(g_dbVoicePcmN * sizeof(short));
    unsigned char hdr[44];
    memset(hdr, 0, sizeof(hdr));
    memcpy(hdr, "RIFF", 4);
    unsigned int riff = 36 + dataBytes;
    memcpy(hdr + 4, &riff, 4); memcpy(hdr + 8, "WAVEfmt ", 8);
    unsigned int fmtLen = 16; memcpy(hdr + 16, &fmtLen, 4);
    unsigned short audioFmt = 1, chans = 1, bits = 16;
    memcpy(hdr + 20, &audioFmt, 2); memcpy(hdr + 22, &chans, 2);
    memcpy(hdr + 24, &rate, 4);
    unsigned int byteRate = rate * 2; memcpy(hdr + 28, &byteRate, 4);
    unsigned short blockAlign = 2; memcpy(hdr + 32, &blockAlign, 2);
    memcpy(hdr + 34, &bits, 2); memcpy(hdr + 36, "data", 4);
    memcpy(hdr + 40, &dataBytes, 4);
    int wok = fwrite(hdr, 1, sizeof(hdr), fp) == sizeof(hdr) &&
              fwrite(g_dbVoicePcm, sizeof(short), g_dbVoicePcmN, fp)
                  == g_dbVoicePcmN;
    fclose(fp);
    if (!wok) { unlink(g_dbVoiceRetryPath); g_dbVoiceRetryPath[0] = 0;
        return 0; }
    id_t locale = m1(K("NSLocale"), "localeWithLocaleIdentifier:", ns("zh_CN"));
    id_t recog = ((id_t(*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(recogCls, "alloc"), S("initWithLocale:"), locale);
    if (!recog || !mBool0(recog, "isAvailable")) {
        if (recog) v0(recog, "release");
        recog = m0(m0(recogCls, "alloc"), "init");
    }
    if (!recog || !mBool0(recog, "isAvailable")) {
        if (recog) v0(recog, "release");
        crumbLog("dbVoiceRetry 识别服务不可用");
        return 0;
    }
    id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(g_dbVoiceRetryPath));
    id_t req = url ? ((id_t(*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(reqCls, "alloc"), S("initWithURL:"), url) : NULL;
    if (!req) { v0(recog, "release"); return 0; }
    if (respondsTo(req, "setShouldReportPartialResults:"))
        vBool(req, "setShouldReportPartialResults:", 1);
    int wantOnDevice = g_dbVoiceOnDevice ? 0 : 1;
    if (wantOnDevice &&
        !(respondsTo(recog, "supportsOnDeviceRecognition") &&
          mBool0(recog, "supportsOnDeviceRecognition")))
        wantOnDevice = 0;
    if (respondsTo(req, "setRequiresOnDeviceRecognition:"))
        vBool(req, "setRequiresOnDeviceRecognition:", wantOnDevice);
    crumbLog("dbVoiceRetry 文件识别 gen=%d 时长=%.1fs 首轮端侧=%d 重试端侧=%d",
             gen, dbVoicePcmSeconds(), g_dbVoiceOnDevice, wantOnDevice);
    g_dbVoiceRecog = recog; g_dbVoiceReq = req;
    void *resultHandler = _Block_copy(^(id_t result, id_t error) {
            char *txDup = NULL; int isFinal = 0, hasErr = error != NULL;
            long long errCode = hasErr && respondsTo(error, "code")
                ? mLL(error, "code") : 0;
            @try {
                if (result) {
                    id_t best = m0(result, "bestTranscription");
                    const char *tx = best ? utf8(m0(best, "formattedString")) : "";
                    if (tx && tx[0]) txDup = dbDup(tx);
                    if (mBool0(result, "isFinal")) isFinal = 1;
                }
            } @catch (...) { }
            dbVoiceOnMain(^{
                char *tx2 = txDup;
                if (gen == g_dbVoiceGen && g_dbVoiceState == 4) {
                    if (tx2) { free(g_dbVoiceText); g_dbVoiceText = tx2;
                        tx2 = NULL; }
                    if (hasErr) g_dbVoiceErrCode = errCode;
                    if (isFinal || hasErr) g_dbVoiceFinal = 1;
                }
                free(tx2);
            });
        });
    id_t task = ((id_t(*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        recog, S("recognitionTaskWithRequest:resultHandler:"), req,
        resultHandler);
    _Block_release(resultHandler);
    g_dbVoiceTask = task ? m0(task, "retain") : NULL;
    if (!task) { dbVoiceTeardown(1); return 0; }
    return 1;
    } @catch (...) {
        crumbLog("dbVoiceRetry 异常已隔离 gen=%d", gen);
        dbVoiceTeardown(1);
        return 0;
    }
}
/* 全路径统一失败回滚:状态/代次/文字/暂停/UI 一次收干净,不卡录音条。
   调用前本地未入全局的对象由调用方先 release;已入全局的 teardown 释放。 */
static void dbVoiceFail(const char *title, const char *body) {
    g_dbVoiceGen++;
    g_dbVoiceState = 0;
    g_dbVoiceSendAfter = 0; g_dbVoiceFinal = 0;
    g_dbVoiceLevel = 0; g_dbVoiceStartAt = 0; g_dbVoiceFinishAt = 0;
    free(g_dbVoiceText); g_dbVoiceText = NULL;
    dbVoiceTeardown(1);
    dbVoicePcmClear();
    dbVoicePauseRelease();   /* 清理完才恢复容器计时,不提前放行整合 */
    if (g_wuiVoiceOn) { g_wuiVoiceOn = 0;
        wuiVoiceResult("", 0, title ? title : "录音失败"); }
    else if (title) showNotice(title, body ? body : "", 2);
    dbSendBtnRefresh(); dbChatLayoutAnimated();
}
static void dbVoiceApply(void) {
    int sendAfter = g_dbVoiceSendAfter;
    char *text = g_dbVoiceText; g_dbVoiceText = NULL;
    const char *t0 = text ? text : "";
    while (*t0 == ' ' || *t0 == '\n' || *t0 == '\t') t0++;
    double pcmSec = dbVoicePcmSeconds();
    double peak = g_dbVoicePeak;
    /* 0字自动重试一次:有足够音频(>=0.4s)就拿缓存 PCM 走
       文件识别反向重试,sendAfter/网页回结果/容器暂停全保留,
       重试有字照常落框或直发,仍0字才提示且绝不直发空。
       太短(<0.4s,日志两轮同秒松手)不重试,直接提示按住说完。 */
    if (!t0[0] && !g_dbVoiceRetried && pcmSec >= 0.4 && peak >= 0.01) {
        g_dbVoiceRetried = 1;
        g_dbVoiceGen++; /* 首轮迟到回调作废 */
        int gen = g_dbVoiceGen;
        g_dbVoiceFinal = 0; g_dbVoiceStreamDead = 0;
        dbVoiceTeardown(1);
        if (dbVoiceRetryStart(gen)) {
            g_dbVoiceState = 4;   /* 文件重试识别中 */
            g_dbVoiceFinishAt = dbNow(); g_dbVoiceLevel = 0;
            appLog("语音转写0字自动重试: 时长=%.1fs peak=%.3f err=%lld 直接发送=%d",
                   pcmSec, peak, g_dbVoiceErrCode, sendAfter);
            g_dbVoiceErrCode = 0;
            dbNote("没听清，正在重试转写…");
            free(text);
            dbLater("doMuseVoiceTick:",
                    mLong(K("NSNumber"), "numberWithInt:", gen), 0.12);
            return;
        }
        crumbLog("dbVoiceRetry 没启动,按0字提示 时长=%.1fs peak=%.3f",
                 pcmSec, peak);
    }
    g_dbVoiceGen++; /* build349 迟到回调作废不写脏 */
    g_dbVoiceState = 0; g_dbVoiceSendAfter = 0; g_dbVoiceFinal = 0;
    /* 容器暂停不在此提前释放:等转写落进输入框后(发送前)再放,
       容器 2 秒计时从文字齐了才重计,不丢尾/不抢先整合 */
    g_dbVoiceLevel = 0; g_dbVoiceStartAt = 0;
    dbVoiceTeardown(1); /* build349 超时也cancel防迟到UAF */
    const char *t = t0;
    int has = t[0] != 0;
    appLog("语音转写完成: 字数=%d 直接发送=%d 时长=%.1fs peak=%.3f 重试=%d err=%lld",
           dbUtf8Count(t), has ? sendAfter : 0, pcmSec, peak,
           g_dbVoiceRetried, g_dbVoiceErrCode);
    const char *emptyNote = pcmSec > 0 && pcmSec < 0.4
        ? "说话时间太短，按住说完再松手"
        : (pcmSec >= 0.4 && peak < 0.01
            ? "没收到声音，检查麦克风后重试"
            : "没听清，再按住说一次");
    dbVoicePcmClear();
    if (has) {
        const char *cur = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
        char *joined;
        if (aiCurIdx() == 0 && g_dbDraftText &&
            (!cur || !cur[0] || strstr(cur, "待发指令"))) {
            /* 框里是旧摘要/空:语音追加到草稿全文;框里已是全文则走下面
               按框内现文追加,不回退用户已改的内容 */
            size_t cap = strlen(g_dbDraftText) + strlen(t) + 4;
            joined = (char *)malloc(cap);
            if (joined) snprintf(joined, cap, "%s\n%s", g_dbDraftText, t);
        } else if (cur && cur[0]) {
            size_t cap = strlen(cur) + strlen(t) + 4;
            joined = (char *)malloc(cap);
            if (joined) snprintf(joined, cap, "%s%s%s", cur,
                     cur[strlen(cur) - 1] == '\n' ? "" : " ", t);
        } else joined = dbDup(t);
        if (joined) { @try { dbInputSetText(joined, sendAfter ? 0 : 1); } @catch (...) { sendAfter = 0; crumbLog("build349 语音落框异常已隔离"); } }
        else { sendAfter = 0; dbNote("语音文字没拼上，内存不足，再说一次"); }
        free(joined);
    } else {
        dbNote(emptyNote); /* db115 空转写不误发旧内容,也不直发空 */
        /* beta1死规矩:没听清不自动弹键盘 */
    }
    if (g_wuiVoiceOn) { g_wuiVoiceOn = 0;
        dbVoicePauseRelease();
        /* 0字回网页 send 恒0:网页侧只提示重试,不触发发送 */
        wuiVoiceResult(has ? t : "", has ? sendAfter : 0,
                       has ? NULL : emptyNote);
        free(text); return; }
    free(text);
    dbSendBtnRefresh(); dbChatLayoutAnimated();
    dbVoicePauseRelease();   /* 文字已落框,此刻才恢复容器计时/发送整合 */
    if (sendAfter && has) { /* db115 本轮无新增转写不发送 */
        const char *cur = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
        if ((cur && cur[0]) || g_dbTrayN > 0 ||
            (aiCurIdx() == 0 && g_dbDraftText))
            { @try { dbSendCurrentInput(); } @catch (...) { crumbLog("build349 语音发送异常已隔离"); } }
        else dbNote("没听清，这条没有发出去");
    }
}
static void onMuseVoiceTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_dbVoiceGen) return;
    if (g_dbVoiceState == 3) {
        if (dbNow() - g_dbVoiceStartAt > 30.0) {   /* 权限回调不回不卡死 */
            dbVoiceFail("语音权限没回应", "等太久了，再点一次麦克风试试。");
            return;
        }
        dbLater("doMuseVoiceTick:", mLong(K("NSNumber"), "numberWithInt:", gen), 1.0);
    } else if (g_dbVoiceState == 1) {
        if (dbNow() - g_dbVoiceStartAt > 120.0) { dbVoiceFinish(0); return; }
        dbVoiceUiSync();
        dbLater("doMuseVoiceTick:", mLong(K("NSNumber"), "numberWithInt:", gen), 0.12);
    } else if (g_dbVoiceState == 2) {
        /* 有字1.4s收尾;0字等 final 放宽到4s(服务器识别尾巴
           慢,旧版1.4s就 cancel 任务,final 迟到被作废=0字);
           流已报错且0字不等,立刻 Apply 走文件重试 */
        int hasText = g_dbVoiceText && g_dbVoiceText[0];
        double wait = hasText ? 1.4 : 4.0;
        if (g_dbVoiceFinal || (g_dbVoiceStreamDead && !hasText) ||
            dbNow() - g_dbVoiceFinishAt > wait) dbVoiceApply();
        else dbLater("doMuseVoiceTick:", mLong(K("NSNumber"), "numberWithInt:", gen), 0.12);
    } else if (g_dbVoiceState == 4) {
        /* 文件重试:等 final/报错,最长8s,超时按已有文字/0字收尾 */
        if (g_dbVoiceFinal || dbNow() - g_dbVoiceFinishAt > 8.0)
            dbVoiceApply();
        else dbLater("doMuseVoiceTick:", mLong(K("NSNumber"), "numberWithInt:", gen), 0.12);
    }
}
static int g_dbVoicePaused;   /* 暂停计数owner:只释放自己加的那一份 */
static void dbVoicePauseRelease(void) {
    if (g_dbVoicePaused) { g_dbVoicePaused = 0; dbContainerPause(0); }
}
static void dbVoiceFinish(int sendAfter) {
    /* 松手不提前释放容器暂停:state=2 还在等 final 转写(最长1.4s),
       提前放行会让容器计时抢先整合/发送,语音尾巴丢在外面。
       暂停由 dbVoiceApply 落框后释放;state=0 的残留暂停在此清掉。 */
    if (g_dbVoiceState == 2 || g_dbVoiceState == 4) {
        g_dbVoiceSendAfter = sendAfter; return; } /* 收尾/重试中只更新直发意图 */
    if (g_dbVoiceState != 1) {
        if (g_dbVoiceState == 0) dbVoicePauseRelease();
        return;
    }
    g_dbVoiceState = 2; g_dbVoiceSendAfter = sendAfter;
    g_dbVoiceFinishAt = dbNow(); g_dbVoiceLevel = 0;
    @try {
        if (g_dbVoiceReq && respondsTo(g_dbVoiceReq, "endAudio"))
            v0(g_dbVoiceReq, "endAudio");
    } @catch (...) { crumbLog("dbVoiceFinish endAudio 异常已隔离,仍停引擎"); }
    if (g_dbVoiceEngine) {
        @try {
            id_t input = m0(g_dbVoiceEngine, "inputNode");
            if (input && respondsTo(input, "removeTapOnBus:"))
                ((void(*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                    input, S("removeTapOnBus:"), 0UL);
        } @catch (...) { crumbLog("dbVoiceFinish removeTap 异常已隔离,仍停引擎"); }
        @try { v0(g_dbVoiceEngine, "stop"); }
        @catch (...) { crumbLog("dbVoiceFinish engine stop 异常已隔离,仍走收尾计时"); }
    }
    appLog("语音停录收尾: 直接发送=%d 时长=%.1fs peak=%.3f 流报错=%d err=%lld",
           sendAfter, dbVoicePcmSeconds(), g_dbVoicePeak,
           g_dbVoiceStreamDead, g_dbVoiceErrCode);
    dbVoiceUiSync();
    dbLater("doMuseVoiceTick:",
            mLong(K("NSNumber"), "numberWithInt:", g_dbVoiceGen), 0.12);
}
static void dbVoiceCancel(int note) {
    if (g_dbVoiceState == 0) { dbVoicePauseRelease(); return; }
    g_dbVoiceGen++;
    g_dbVoiceState = 0; g_dbVoiceSendAfter = 0; g_dbVoiceFinal = 0;
    g_dbVoiceLevel = 0; g_dbVoiceStartAt = 0;
    free(g_dbVoiceText); g_dbVoiceText = NULL;
    dbVoiceTeardown(1);
    dbVoicePcmClear();   /* 取消含重试态:缓存音频/重试文件一并清 */
    dbVoicePauseRelease();   /* 取消清理完才恢复容器计时,不提前放行 */
    if (g_wuiVoiceOn) g_wuiVoiceOn = 0; /* 网页取消不回结果 */
    appLog("语音录音已取消");
    if (note) dbNote("已取消录音");
    dbSendBtnRefresh(); dbChatLayoutAnimated();
}
static void dbVoiceBegin(int gen) {
    if (gen != g_dbVoiceGen || g_dbVoiceState != 3) return;
    crumbLog("dbVoiceBegin 入口 gen=%d", gen);
    @try {
    void *hAv = dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
    void *hSp = dlopen("/System/Library/Frameworks/Speech.framework/Speech", 2);
    id_t recogCls = K("SFSpeechRecognizer");
    id_t engineCls = K("AVAudioEngine");
    id_t reqCls = K("SFSpeechAudioBufferRecognitionRequest");
    crumbLog("dbVoiceBegin dlopen av=%d speech=%d recogCls=%d engineCls=%d reqCls=%d",
             hAv != NULL, hSp != NULL, recogCls != NULL,
             engineCls != NULL, reqCls != NULL);
    if (!recogCls || !engineCls || !reqCls) {
        dbVoiceFail("语音识别不可用", "这台设备没有可用的语音识别，打字发送吧。");
        return;
    }
    id_t locale = m1(K("NSLocale"), "localeWithLocaleIdentifier:", ns("zh_CN"));
    id_t recog = ((id_t(*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(recogCls, "alloc"), S("initWithLocale:"), locale);
    if (!recog || !mBool0(recog, "isAvailable")) {
        if (recog) v0(recog, "release");
        recog = m0(m0(recogCls, "alloc"), "init");
    }
    crumbLog("dbVoiceBegin recog=%d available=%d", recog != NULL,
             recog ? (int)mBool0(recog, "isAvailable") : 0);
    if (!recog || !mBool0(recog, "isAvailable")) {
        if (recog) v0(recog, "release");
        dbVoiceFail("语音识别不可用", "识别服务当前不可用，稍后再试或打字发送。");
        return;
    }
    dbVoiceMusicTransition(1);   /* 先渐弱暂停音乐,再切录音会话 */
    id_t sess = m0(K("AVAudioSession"), "sharedInstance");
    id_t err = NULL;
    signed char catOk = 0, actOk = 0;
    if (sess && respondsTo(sess, "setCategory:withOptions:error:"))
        catOk = ((signed char(*)(id_t, SEL_T, id_t, unsigned long, id_t *))objc_msgSend)(
            sess, S("setCategory:withOptions:error:"),
            ns("AVAudioSessionCategoryPlayAndRecord"),
            8UL | 4UL | 32UL | 1UL | 2UL, &err); /* 扬声器+蓝牙+A2DP+混音+压低其他音频:同应用音乐可渐弱不硬断 */
    if (!catOk && sess && respondsTo(sess, "setCategory:withOptions:error:")) {   /* 组合被拒退回混音最小组合,不带病激活 */
            err = NULL;
            catOk = ((signed char(*)(id_t, SEL_T, id_t, unsigned long, id_t *))objc_msgSend)(
                sess, S("setCategory:withOptions:error:"),
                ns("AVAudioSessionCategoryPlayAndRecord"),
                8UL | 1UL | 2UL, &err);
        }
    crumbLog("dbVoiceBegin setCategory ok=%d err=%lld", (int)catOk,
             err ? mLL(err, "code") : 0LL);
    err = NULL;
    if (sess && respondsTo(sess, "setActive:withOptions:error:"))
        actOk = ((signed char(*)(id_t, SEL_T, signed char, unsigned long, id_t *))objc_msgSend)(
            sess, S("setActive:withOptions:error:"), 1, 0UL, &err);
    crumbLog("dbVoiceBegin setActive ok=%d err=%lld", (int)actOk,
             err ? mLL(err, "code") : 0LL);
    /* ai.db118 录音类别不变(PlayAndRecord+DefaultToSpeaker),但清
       voiceChat mode 并 override 扬声器,防录音/回复都走听筒;
       蓝牙耳机外接时清 override 尊重耳机收音/出声 */
    if (sess && catOk && actOk) {
        id_t merr = NULL;
        if (respondsTo(sess, "setMode:error:"))
            ((signed char (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
                sess, S("setMode:error:"),
                ns("AVAudioSessionModeDefault"), &merr);
        char rbuf[160];
        int ext = ceAudioRouteExternal(sess, rbuf, sizeof(rbuf));
        signed char ov = ceAudioOverrideSpeaker(sess, ext);
        crumbLog("ai.db118 录音路由 ext=%d override=%d route=%s",
                 ext, (int)ov, rbuf[0] ? rbuf : "-");
    }
    if (!sess || !catOk || !actOk) {
        v0(recog, "release");
        dbVoiceFail("麦克风打不开", "音频会话没激活，检查麦克风权限或关掉正在录音的应用后再试。");
        return;
    }
    id_t req = m0(m0(reqCls, "alloc"), "init");
    if (req) vBool(req, "setShouldReportPartialResults:", 1);
    g_dbVoiceOnDevice = 0;
    if (req && respondsTo(recog, "supportsOnDeviceRecognition") &&
        mBool0(recog, "supportsOnDeviceRecognition") &&
        respondsTo(req, "setRequiresOnDeviceRecognition:")) {
        vBool(req, "setRequiresOnDeviceRecognition:", 1);
        g_dbVoiceOnDevice = 1;   /* 0字重试反向走服务器 */
    }
    id_t engine = m0(m0(engineCls, "alloc"), "init");
    id_t input = engine ? m0(engine, "inputNode") : NULL;
    id_t format = input ? ((id_t(*)(id_t, SEL_T, unsigned long))objc_msgSend)(
        input, S("outputFormatForBus:"), 0UL) : NULL;
    double sampleRate = format && respondsTo(format, "sampleRate")
        ? mDouble(format, "sampleRate") : 0;
    unsigned int channels = format && respondsTo(format, "channelCount")
        ? ((unsigned int(*)(id_t, SEL_T))objc_msgSend)(format, S("channelCount")) : 0;
    crumbLog("dbVoiceBegin format sr=%.0f ch=%u req=%d engine=%d input=%d",
             sampleRate, channels, req != NULL, engine != NULL, input != NULL);
    if ((!format || sampleRate <= 0 || channels == 0) && input &&
        respondsTo(input, "inputFormatForBus:")) {
        format = ((id_t(*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            input, S("inputFormatForBus:"), 0UL);
        sampleRate = format && respondsTo(format, "sampleRate")
            ? mDouble(format, "sampleRate") : 0;
        channels = format && respondsTo(format, "channelCount")
            ? ((unsigned int(*)(id_t, SEL_T))objc_msgSend)(format, S("channelCount")) : 0;
        crumbLog("dbVoiceBegin inputFormat兜底 sr=%.0f ch=%u", sampleRate, channels);
    }
    if (!req || !engine || !input || !format || sampleRate <= 0 || channels == 0) {
        if (req) v0(req, "release");
        if (engine) v0(engine, "release");
        v0(recog, "release");
        dbVoiceFail("麦克风打不开", "音频格式不对，检查麦克风权限后再试。"); /* teardown 顺带停用已激活会话 */
        return;
    }
    g_dbVoiceRecog = recog; g_dbVoiceReq = req; g_dbVoiceEngine = engine;
    free(g_dbVoiceText); g_dbVoiceText = NULL;
    g_dbVoiceFinal = 0; g_dbVoiceLevel = 0;
    g_dbVoiceRetried = 0; g_dbVoiceStreamDead = 0; g_dbVoiceErrCode = 0;
    dbVoicePcmReset((int)(sampleRate + 0.5)); /* 0字重试音频缓存 */
    void *resultHandler = _Block_copy(^(id_t result, id_t error) {
            /* 回调线程不定:先同步摘出文字/标志,再回主线程碰UI与全局 */
            char *txDup = NULL; int isFinal = 0, hasErr = error != NULL;
            long long errCode = hasErr && respondsTo(error, "code")
                ? mLL(error, "code") : 0;
            @try {
                if (result) {
                    id_t best = m0(result, "bestTranscription");
                    const char *tx = best ? utf8(m0(best, "formattedString")) : "";
                    if (tx && tx[0]) txDup = dbDup(tx);
                    if (mBool0(result, "isFinal")) isFinal = 1;
                }
            } @catch (...) { }
            dbVoiceOnMain(^{
                char *tx2 = txDup;
                if (gen == g_dbVoiceGen) {
                    if (tx2) { free(g_dbVoiceText); g_dbVoiceText = tx2; tx2 = NULL; }
                    if (isFinal) g_dbVoiceFinal = 1;
                    if (hasErr) {
                        g_dbVoiceErrCode = errCode;
                        g_dbVoiceStreamDead = 1;
                    }
                    if (hasErr && g_dbVoiceState == 2) g_dbVoiceFinal = 1;
                    if (hasErr && g_dbVoiceState == 1) {
                        /* 流式识别中途报错不再截断录音(旧版立刻
                           finish(0) 丢直发意图且后续话全丢=0字):
                           只标记,PCM 继续缓存,松手后0字走文件重试 */
                        appLog("语音识别中断: err=%lld 已有字数=%d 继续录音待重试",
                               errCode,
                               dbUtf8Count(g_dbVoiceText ? g_dbVoiceText : ""));
                    }
                }
                free(tx2);
            });
        });
    id_t task = ((id_t(*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        recog, S("recognitionTaskWithRequest:resultHandler:"), req,
        resultHandler);
    _Block_release(resultHandler);   /* 框架已 copy/retain,释放自己这份配平 */
    g_dbVoiceTask = task ? m0(task, "retain") : NULL;
    crumbLog("dbVoiceBegin task=%d", task != NULL);
    if (!task) {   /* 任务建不出来回滚,不进录音态干等 */
        dbVoiceFail("麦克风打不开", "语音识别任务没建起来，稍后再试或打字发送。");
        return;
    }
    id_t reqTap = req;
    v0(reqTap, "retain");   /* tap在音频线程跑,多留一份防teardown释放后野指针 */
    g_dbVoiceTapReq = reqTap;   /* teardown 摘 tap 后释放(在途则延迟),不漏 */
    void *tapBlock = _Block_copy(^(id_t buffer, id_t when) {
            (void)when;
            /* 锁内验 gen/state 并登记在途:teardown 见在途延迟 release
               tapReq,append 期间 req 必活;验不过直接退不碰 reqTap */
            if (!dbVoiceTapEnter(gen)) return;
            @try { v1(reqTap, "appendAudioPCMBuffer:", buffer);
            float **ch = respondsTo(buffer, "floatChannelData")
                ? ((float **(*)(id_t, SEL_T))objc_msgSend)(
                      buffer, S("floatChannelData")) : NULL;
            unsigned int frames = respondsTo(buffer, "frameLength")
                ? ((unsigned int(*)(id_t, SEL_T))objc_msgSend)(
                      buffer, S("frameLength")) : 0;
            if (ch && ch[0] && frames)
                dbVoicePcmAppend(gen, ch[0], frames); /* 0字重试缓存 */
            if (ch && ch[0] && frames) {
                double sum = 0; unsigned int cnt = 0;
                for (unsigned int i = 0; i < frames; i += 16) {
                    double v = ch[0][i]; sum += v * v; cnt++;
                }
                double rms = cnt ? sqrt(sum / cnt) : 0;
                double lv = rms * 6.0;
                if (lv > 1.0) lv = 1.0;
                g_dbVoiceLevel = g_dbVoiceLevel * 0.55 + lv * 0.45;
            }
            } @catch (...) { } @finally { dbVoiceTapExit(); } /* build349 tap全身兜底 */
        });
    ((void(*)(id_t, SEL_T, unsigned long, unsigned int, id_t, void *))objc_msgSend)(
        input, S("installTapOnBus:bufferSize:format:block:"), 0UL, 1024U, format,
        tapBlock);
    _Block_release(tapBlock);   /* 框架已 copy/retain,释放自己这份配平 */
    crumbLog("dbVoiceBegin tap已装");
    v0(engine, "prepare");
    err = NULL;
    signed char ok = respondsTo(engine, "startAndReturnError:")
        ? ((signed char(*)(id_t, SEL_T, id_t *))objc_msgSend)(
              engine, S("startAndReturnError:"), &err) : 0;
    crumbLog("dbVoiceBegin engineStart ok=%d err=%lld", (int)ok,
             err ? mLL(err, "code") : 0LL);
    if (!ok) {
        dbVoiceFail("麦克风打不开", "录音没启动，检查麦克风权限后再试。");
        return;
    }
    g_dbVoiceState = 1; g_dbVoiceStartAt = dbNow();
    g_dbInputWantFocus = 0;   /* 录音主动收键盘,结束后不强弹光标 */
    if (g_dbInput) v0(g_dbInput, "resignFirstResponder");
    appLog("语音录音开始");
    dbNote("正在录音…■ 完成转文字，↑ 直接发送");
    dbChatLayoutAnimated(); dbVoiceUiSync();
    dbLater("doMuseVoiceTick:",
            mLong(K("NSNumber"), "numberWithInt:", gen), 0.12);
    } @catch (...) {
        crumbLog("dbVoiceBegin 异常已兜底 gen=%d state=%d", gen, g_dbVoiceState);
        dbVoiceOnMain(^{
            dbVoiceFail("麦克风打不开", "语音启动失败，已拦住没闪退。导出日志发我看面包屑定位。");
        });
    }
}
static void dbVoiceStart(void) {
    if (g_dbVoiceState == 1 || g_dbVoiceState == 2 ||
        g_dbVoiceState == 4) return; /* 4=0字文件重试中,不叠新录音 */
    if (g_dbVoiceState == 3) { dbNote("正在请求语音权限…"); return; }
    /* 生成中挡录音认当前助手(同 dbSendBtnRefresh 口径):旧版只挡 Muse
       g_dbGen,其他 AI 生成中录音会与发送/整合打架。非 Muse 用
       新核心 g_dbGen 判,文案不写死 Muse。 */
    if (aiCurIdx() > 0) {
        if ((g_dbGen != 0)) {
            dbNote("正在回复，等回复完再录音"); return;
        }
    } else {
        if (g_dbGen) { dbNote("Muse 正在回复，等回复完再录音"); return; }
        if (g_dbSendPhase) { dbNote("正在发送，等这一条发完再录音"); return; }
    }
    crumbLog("dbVoiceStart 入口 state=%d gen=%d", g_dbVoiceState, g_dbVoiceGen);
    @try {
    void *hAv = dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
    void *hSp = dlopen("/System/Library/Frameworks/Speech.framework/Speech", 2);
    id_t recogCls = K("SFSpeechRecognizer");
    crumbLog("dbVoiceStart dlopen av=%d speech=%d recogCls=%d authStatus=%lld",
             hAv != NULL, hSp != NULL, recogCls != NULL,
             recogCls && respondsTo(recogCls, "authorizationStatus")
                 ? mLL(recogCls, "authorizationStatus") : -1LL);
    if (!recogCls || !respondsTo(recogCls, "requestAuthorization:")) {
        showNotice("语音识别不可用", "这台设备没有可用的语音识别，打字发送吧。", 2);
        return;
    }
    if (!g_dbVoicePaused) { g_dbVoicePaused = 1; dbContainerPause(1); }   /* 真进权限/录音流程才暂停容器计时 */
    g_dbVoiceState = 3;
    g_dbVoiceStartAt = dbNow();
    int gen = ++g_dbVoiceGen;
    dbLater("doMuseVoiceTick:", mLong(K("NSNumber"), "numberWithInt:", gen), 1.0);
    void *authBlock = _Block_copy(^(long status) {
            /* 权限回调线程不定:回主线程再碰UI/开录音 */
            dbVoiceOnMain(^{
                crumbLog("dbVoiceStart 识别权限回调 status=%ld gen=%d", status, gen);
                if (gen != g_dbVoiceGen) return;
                if (status != 3) {
                    dbVoiceFail("没给语音识别权限",
                        "去设置里允许 IDIconStudio 使用语音识别，再点麦克风。");
                    return;
                }
                id_t sessCls = K("AVAudioSession");
                id_t sess = sessCls ? m0(sessCls, "sharedInstance") : NULL;
                if (sess && respondsTo(sess, "requestRecordPermission:")) {
                    @try {
                    void *recBlock = _Block_copy(^(signed char granted) {
                            dbVoiceOnMain(^{
                                crumbLog("dbVoiceStart 麦克风权限回调 granted=%d gen=%d",
                                         (int)granted, gen);
                                if (gen != g_dbVoiceGen) return;
                                if (!granted) {
                                    dbVoiceFail("没给麦克风权限",
                                        "去设置里允许 IDIconStudio 使用麦克风，再点麦克风。");
                                    return;
                                }
                                dbVoiceBegin(gen);
                            });
                        });
                    ((void(*)(id_t, SEL_T, void *))objc_msgSend)(
                        sess, S("requestRecordPermission:"), recBlock);
                    _Block_release(recBlock);   /* 框架已 copy,释放本份配平 */
                    } @catch (...) {
                        crumbLog("dbVoiceStart requestRecordPermission异常已兜底");
                        dbVoiceFail("麦克风打不开", "请求麦克风权限失败，已拦住没闪退。");
                    }
                } else dbVoiceBegin(gen);
            });
        });
    ((void(*)(id_t, SEL_T, void *))objc_msgSend)(
        recogCls, S("requestAuthorization:"), authBlock);
    _Block_release(authBlock);   /* 框架已 copy,释放本份配平 */
    } @catch (...) {
        crumbLog("dbVoiceStart 异常已兜底 state=%d", g_dbVoiceState);
        dbVoiceFail("麦克风打不开", "语音启动失败，已拦住没闪退。导出日志发我看面包屑定位。");
    }
}
