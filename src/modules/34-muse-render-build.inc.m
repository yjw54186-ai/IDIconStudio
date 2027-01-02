/* ===== 移植C:34 保留 sixai museBuildPage 构建(左右上角/头像/输入几何原样),
   旧气泡渲染段删除由 36b 新核心接管;建页末 daCoreMountChat 挂载 ===== */
static void museBuildPage(id_t page, double W, double H) {
    g_musePage = page;
    g_dbPageW = W; g_dbPageH = H;
    double margin = 14.0;
    double titleY = ceHeaderTitleY(H);   /* 头像下移避灵动岛,不再写死48压岛底 */
    /* 顶部像真 Muse:居中头像压液态玻璃胶囊(名+实时状态),左右玻璃按钮 */
    double contentTop = titleY + 126.0;
    double capW = 196.0; if (capW > W - 176.0) capW = W - 176.0;
    if (capW < 150.0) capW = 150.0;
    double capX = (W - capW) / 2.0, capY = titleY + 54.0;
    id_t cap = initFrame(C("UIView"), RECT(capX, capY, capW, 62));
    /* 跟随问问Muse(11:14截图):问问是glassButtonConfiguration常规白玻璃,
       圈选胶囊旧版interactive=1走clear透玻璃,透出蓝底与问问不一样。
       改interactive=0常规白玻璃+白雾0.10,同问问质感。ask.glass */
    applyGlassUnified(cap, 31.0);   /* glass.unify 头像胶囊同面板/输入栏,半径=高/2胶囊形 */
    roundView(cap, 31.0);   /* glass.unify 不裁边无阴影,三处同形 */
    v1(page, "addSubview:", cap);
    g_dbTopCap = cap;
    g_dbAvatarRing = initFrame(C("UIView"),
        RECT((W - 76.0) / 2.0, titleY - 4.0, 76, 76));
    v1(g_dbAvatarRing, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_dbAvatarRing, "setOpaque:", 0);
    vBool(g_dbAvatarRing, "setUserInteractionEnabled:", 0);
    vBool(g_dbAvatarRing, "setHidden:", 1);   /* 去蓝环恒隐藏 avatar.noring */
    mD(g_dbAvatarRing, "setAlpha:", 0.0);
    v1(page, "addSubview:", g_dbAvatarRing);
    /* 双浏览器头像:原 UIImageView 静态头像控件已去除。底圈只是
       头像浏览器未定位前的白玻璃占位,头像本体是 WKWebView 实时裁切。
       (移植禁区:头像状态保留 sixai 原样,不换静态图标) */
    g_dbAvatarBackdrop = initFrame(C("UIView"),
        RECT((W - 68.0) / 2.0, titleY, 68, 68));
    applyGlass(g_dbAvatarBackdrop, 34.0, ceCard(), 0.10, 0, ceCard());
    dbRound(g_dbAvatarBackdrop, 34.0);
    vBool(g_dbAvatarBackdrop, "setUserInteractionEnabled:", 0);
    v1(page, "addSubview:", g_dbAvatarBackdrop);
    g_dbTitleAvatar = dbAvatarWebEnsure(page, (W - 68.0) / 2.0, titleY, 68);
    if (g_dbTitleAvatar)
        vBool(g_dbTitleAvatar, "setUserInteractionEnabled:", 0);
    g_dbAvatarDot = initFrame(C("UIView"),
        RECT((W + 54.0) / 2.0 - 13.0, titleY + 41.0, 14, 14));
    v1(g_dbAvatarDot, "setBackgroundColor:", rgbd(0.16, 0.72, 0.38, 1.0));
    vBool(g_dbAvatarDot, "setUserInteractionEnabled:", 0);
    { id_t dl = m0(g_dbAvatarDot, "layer");
      if (dl) { mD(dl, "setCornerRadius:", 7.0);
                mD(dl, "setBorderWidth:", 2.0);
                if (respondsTo(dl, "setBorderColor:"))
                    v1(dl, "setBorderColor:", m0(ceWhite(), "CGColor")); } }
    v1(page, "addSubview:", g_dbAvatarDot);
    /* 头像连接成功胶囊:压在头像下沿,连接成功时弹出,平时隐藏。
       与发送ID库弹窗一模一样:白液态玻璃ceWhite/overlay0.10,
       68x20全圆角胶囊(半径=高/2走capsuleConfiguration),
       内嵌10pt蓝字同弹窗清单行;降低透明度回退白底。 */
    g_dbAvatarConnBadge = initFrame(C("UIView"),
        RECT((W - 68.0) / 2.0, titleY + 49.0, 68, 20));
    applyGlass(g_dbAvatarConnBadge, 10.0, ceCard(), 0.10, 0, ceCard());
    roundView(g_dbAvatarConnBadge, 10.0);
    { id_t bl = initFrame(C("UILabel"), RECT(0, 0, 68, 20));
      g_dbAvatarConnBadgeLabel = bl;   /* 其他状态同样:只换小字,不重建徽标 */
      v1(bl, "setText:", ns("✓ 已连接"));
      v1(bl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.0, 0.34));
      v1(bl, "setTextColor:", ceAccent());
      v1Long(bl, "setTextAlignment:", 1);
      vBool(bl, "setAdjustsFontSizeToFitWidth:", 0);
      vBool(bl, "setUserInteractionEnabled:", 0);
      v1(g_dbAvatarConnBadge, "addSubview:", bl); }
    vBool(g_dbAvatarConnBadge, "setUserInteractionEnabled:", 0);
    vBool(g_dbAvatarConnBadge, "setHidden:", 1);
    v1(g_dbAvatarConnBadge, "setAccessibilityLabel:", ns("连接成功"));
    v1(page, "addSubview:", g_dbAvatarConnBadge);
    /* 头像点按层 avatar.tapname:头像WKWebView不吃触摸,透明覆盖钮
       盖68圆,点按自动刷新应用内名字(tag2227);网页展开随组退让
       隐藏不挡网页顶部,收起落回恢复点按。 */
    g_dbAvatarTap = newOverlayBtn(page, (W - 68.0) / 2.0, titleY, 68, 68,
                                  "doMuse:", 2227);
    v1(g_dbAvatarTap, "setAccessibilityLabel:",
       ns("头像，点按刷新名字"));
    dbAvatarAnimRefresh();
    double titleW = capW - 16.0, titleX = capX + 8.0;
    g_dbTitleLabel = newLabel(page, titleX, capY + 13, titleW, 20,
                              dbAgentName(), 15.5, 0.30, ceInk()); /* build272 整体瘦标题 */
    v1Long(g_dbTitleLabel, "setTextAlignment:", 1);
    vBool(g_dbTitleLabel, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_dbTitleLabel, "setNumberOfLines:", 1);
    v1Long(g_dbTitleLabel, "setLineBreakMode:", 4);
    g_dbStatus = newLabel(page, titleX, capY + 39, titleW, 17,
                          "未加载 · 点进来自动连接", 11.0, 0.06, ceMuted());
    v1Long(g_dbStatus, "setTextAlignment:", 1);
    vBool(g_dbStatus, "setAdjustsFontSizeToFitWidth:", 0);
    v1Long(g_dbStatus, "setNumberOfLines:", 1);
    v1Long(g_dbStatus, "setLineBreakMode:", 4);
    id_t subTap = newOverlayBtn(page, capX, capY, capW, 62,
                                "doMuse:", 2226);
    g_dbTopSubTap = subTap;
    v1(subTap, "setAccessibilityLabel:", ns("对话名称，点按命名，长按复制发送诊断"));
    if (g_actionTarget && K("UILongPressGestureRecognizer")) {
        id_t lp = ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            m0(K("UILongPressGestureRecognizer"), "alloc"),
            S("initWithTarget:action:"), g_actionTarget,
            S("doMuseStatusLong:"));
        if (lp) { v1(subTap, "addGestureRecognizer:", lp); v0(lp, "release"); }
    }
    { /* 左:只保留 AI 切换(2026-12-25 23:30用户定),其他功能全部在+面板;右:网页版胶囊 */
      id_t lb = btnGhost("☰", RECT(margin, titleY + 2, 44, 44), 17);
      newTap(lb, "doMuse:", 2220);
      v1(lb, "setAccessibilityLabel:", ns("切换 AI 助手"));
      v1(page, "addSubview:", lb);
      g_dbTopLeft = lb;
      /* 右上只留网页版胶囊+喇叭小圆钮(失效扫描已挪发现页):
         胶囊只装网页版,喇叭单独圆形在其左侧同高对齐 */
      double rW = 76.0, rX = W - margin - rW;
      id_t rcap = initFrame(C("UIView"), RECT(rX, titleY + 2, rW, 44));
      applyGlassUnified(rcap, 22.0);  /* glass.unify 网页版胶囊同配方 */
      roundView(rcap, 22.0);
      v1(page, "addSubview:", rcap);
      g_dbTopRight = rcap;
      id_t wb = btnGhost("网页版", RECT(rX, titleY + 2, 76, 44), 13);
      dbStripBtnGlass(wb);
      newTap(wb, "doMuse:", 2222);
      v1(wb, "setAccessibilityLabel:", ns("打开网页版"));
      v1(rcap, "addSubview:", wb);
      vR(wb, "setFrame:", RECT(0, 0, 76, 44));
      g_dbWebBtn = wb;
      /* build222 用户令去掉右上角喇叭按钮:不建钮,右上只网页版胶囊 */
      g_dbCloudTopBtn = NULL; g_dbVoiceBtn = NULL; }
    v1(page, "bringSubviewToFront:", cap);
    v1(page, "bringSubviewToFront:", g_dbTitleLabel);
    v1(page, "bringSubviewToFront:", g_dbStatus);
    v1(page, "bringSubviewToFront:", subTap);
    if (g_dbAvatarBackdrop) v1(page, "bringSubviewToFront:", g_dbAvatarBackdrop);
    if (g_dbAvatarRing) v1(page, "bringSubviewToFront:", g_dbAvatarRing);
    if (g_dbTitleAvatar) v1(page, "bringSubviewToFront:", g_dbTitleAvatar);
    if (g_dbAvatarDot) v1(page, "bringSubviewToFront:", g_dbAvatarDot);
    if (g_dbAvatarConnBadge) v1(page, "bringSubviewToFront:", g_dbAvatarConnBadge);
    if (g_dbAvatarTap) v1(page, "bringSubviewToFront:", g_dbAvatarTap);
    if (g_dbTopLeft) v1(page, "bringSubviewToFront:", g_dbTopLeft);
    if (g_dbTopRight) v1(page, "bringSubviewToFront:", g_dbTopRight);
    if (g_dbCloudTopBtn) v1(page, "bringSubviewToFront:", g_dbCloudTopBtn); /* cloud.topfront 建页即提层 */
    dbHeaderRefresh();
    g_dbBanner = initFrame(C("UIView"), RECT(14, contentTop + 2, W - 28, 34));
    applyGlass(g_dbBanner, 16.0, ceDynA(1.00,0.55,0.55,0.35, 1.00,0.45,0.45,0.35), 0.10, 0,
               ceDynA(0.98,0.92,0.92,1, 0.24,0.13,0.15,1));   /* theme.dark 掉线横幅深红底 */
    dbRound(g_dbBanner, 16.0);
    vBool(g_dbBanner, "setHidden:", 1);
    v1(page, "addSubview:", g_dbBanner);
    id_t bl = newLabel(g_dbBanner, 12, 7, W - 52, 20,
                       "Muse 掉线了 · 已显示网页层，请重新登录",
                       13, 0.30, ceRed());
    vBool(bl, "setAdjustsFontSizeToFitWidth:", 0);
    g_dbChatScroll = initFrame(C("UIScrollView"), RECT(0, 0, W, 300)); /* 全屏到顶,悬浮头靠inset让位 */
    vBool(g_dbChatScroll, "setShowsHorizontalScrollIndicator:", 0);
    styleScrollIndicator(g_dbChatScroll, 6, 6, 2);
    kbScroll(g_dbChatScroll);
    if (g_actionTarget && respondsTo(g_dbChatScroll, "setDelegate:"))
        v1(g_dbChatScroll, "setDelegate:", g_actionTarget);   /* 锁住:听用户滑动定贴底态 */
    v1(page, "addSubview:", g_dbChatScroll);
    g_dbChatContent = initFrame(C("UIView"), RECT(0, 0, W, 10));
    v1(g_dbChatScroll, "addSubview:", g_dbChatContent);
    g_dbQuickBar = initFrame(C("UIScrollView"),
                             RECT(0, H - 214, W, dbQuickBarHeight()));
    vBool(g_dbQuickBar, "setClipsToBounds:", 0);   /* 快捷胶囊长按透镜不被scrollview切割 bottom.longpress */
    { id_t ql = m0(g_dbQuickBar, "layer"); if (ql) vBool(ql, "setMasksToBounds:", 0); }
    vBool(g_dbQuickBar, "setShowsHorizontalScrollIndicator:", 0);
    vBool(g_dbQuickBar, "setShowsVerticalScrollIndicator:", 0);
    v1(page, "addSubview:", g_dbQuickBar);
    dbQuickBarRebuild();   /* 快捷栏工具可添加(面板长按),默认四件 */
    dbQuickRefresh();
    g_dbTray = initFrame(C("UIScrollView"), RECT(0, H - 292, W, 72)); /* 快捷栏上方左侧附件行 tray.aboveQuick */
    vBool(g_dbTray, "setShowsHorizontalScrollIndicator:", 0);
    vBool(g_dbTray, "setShowsVerticalScrollIndicator:", 0);
    vBool(g_dbTray, "setHidden:", 1);
    v1(page, "addSubview:", g_dbTray);
    /* 输入胶囊:全圆角玻璃胶囊,左液态玻璃蓝+,右麦克风/↑/停止液态玻璃圆钮(同右上角) */
    g_dbInputBar = initFrame(C("UIView"), RECT(10, H - 166, W - 20, 52)); /* build272 瘦 */
    /* build253 输入框按图:容器透明,左语音独立圆钮/中胶囊/右+独立圆钮,
       三件各自液态玻璃,中间胶囊内右表情钮,有字表情位变发送 */
    g_dbInputCapsule253 = initFrame(C("UIView"), RECT(56, 0, W - 20 - 56 - 56, 52)); /* build272 瘦 */
    applyGlassUnified(g_dbInputCapsule253, 26.0);
    roundView(g_dbInputCapsule253, 26.0);
    v1(g_dbInputCapsule253, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_dbInputCapsule253, "setOpaque:", 0);
    vBool(g_dbInputCapsule253, "setClipsToBounds:", 0);
    vBool(g_dbInputCapsule253, "setUserInteractionEnabled:", 0);
    /* ai.db105 输入框液态玻璃透明:撤db79 ceCard实底垫层(实底把玻璃
       透明盖死=底色没变),输入栏本体恒透明只留工具栏参数玻璃
       (applyGlassUnified=CE_TOOL_GLASS_OVERLAY),输入/不输入同色 */
    v1(g_dbInputBar, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_dbInputBar, "setOpaque:", 0);
    vBool(g_dbInputBar, "setClipsToBounds:", 0);
    if (g_dbTray) vBool(g_dbTray, "setClipsToBounds:", 1);   /* 托盘自己裁滚动内容;附件在快捷栏上方左侧,不在输入框内 tray.aboveQuick */
    v1(page, "addSubview:", g_dbInputBar);
    v1(g_dbInputBar, "addSubview:", g_dbInputCapsule253);
    id_t plus = initFrame(C("UIButton"), RECT(W - 20 - 48, 2, 48, 48)); /* build272 瘦圆 */
    v1(plus, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    /* +按钮颜色没了(2026-12-26 02:37真机截图白圆无图标):旧版＋字符
       标题进玻璃配置,开面板只换legacy image/title,配置图为空+
       imageView被玻璃钮隐藏,xmark被盖没。改同麦克风:系统plus图标
       先定图再套玻璃,图标走锁色叠层恒主蓝;取不到符号才回退字符。 */
    btnSetSymbol(plus, "plus", 22.0, ceAccent()); /* build255 +跟主题 */
    if (!sfSymbol("plus", 20.0)) { mCN(plus, "setTitle:forState:", ns("＋"), 0);
        mCN(plus, "setTitleColor:forState:", ceAccent(), 0); }
    dbBottomGlassBtn(plus);
    v1(plus, "setAccessibilityLabel:", ns("添加附件"));
    newTap(plus, "doMuse:", 2224);
    v1(g_dbInputBar, "addSubview:", plus);
    g_dbPlusBtn = plus;
    g_dbInput = initFrame(C("UITextView"), RECT(68, 7, W - 20 - 68 - 56 - 42, 38)); /* build272 瘦 */
    v1Long(g_dbInput, "setTag:", 24597);   /* 左页键盘锁只锁主输入 */
    v1(g_dbInput, "setFont:",
       mDD(K("UIFont"), "systemFontOfSize:weight:", 15.5, 0.06));
    v1(g_dbInput, "setTextColor:", ceAccent()); /* build255 输入字跟主题 */
    v1(g_dbInput, "setTintColor:", ceAccent());   /* 光标主蓝常驻可见 */
    v1Long(g_dbInput, "setReturnKeyType:", 0); /* build268 只留一发送:删输入法发送钮,回车换行,只留左圆↑ */
    vBool(g_dbInput, "setEnablesReturnKeyAutomatically:", 0); /* build268 */
    v1(g_dbInput, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_dbInput, "setOpaque:", 0); /* ai.db105 输入本体恒透明,底色只走液态玻璃 */
    vBool(g_dbInput, "setShowsHorizontalScrollIndicator:", 0);
    if (respondsTo(g_dbInput, "setTextContainerInset:")) {
        UIEdgeInsets_t ins = { 9.0, 8.0, 9.0, 8.0 };
        ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
            g_dbInput, S("setTextContainerInset:"), ins);
    }
    if (g_actionTarget && respondsTo(g_dbInput, "setDelegate:"))
        v1(g_dbInput, "setDelegate:", g_actionTarget);
    dbRound(g_dbInput, 16.0);
    v1(g_dbInputBar, "addSubview:", g_dbInput);
    { g_dbInputPh = newLabel(g_dbInputBar, 68, 15, W - 20 - 68 - 56 - 42, 22,
                             "可按住 转文字", 15.5, 0.0, tinted(ceAccent(), 0.55)); /* build272 瘦占位 */ /* build255 占位跟主题 */
      v1Long(g_dbInputPh, "setTextAlignment:", 1); /* build253 按图居中 */ }
    vBool(g_dbInputPh, "setAdjustsFontSizeToFitWidth:", 0);
    vBool(g_dbInputPh, "setUserInteractionEnabled:", 0);
    id_t send = initFrame(C("UIButton"), RECT(0, 2, 48, 48)); /* build272 瘦圆 */
    dbStripBtnGlass(send); /* build271 透明叠常驻左圆玻璃上,只显图标不闪 */
    newTap(send, "doMuse:", 2225);
    v1(send, "setAccessibilityLabel:", ns("语音输入"));
    v1(g_dbInputBar, "addSubview:", send);
    g_dbSendBtn = send;
    v0(send, "retain");
    id_t mic = initFrame(C("UIButton"), RECT(0, 2, 48, 48)); /* build272 瘦圆 */
    v1(mic, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    btnSetSymbol(mic, "dot.radiowaves.left.and.right", 22.0, ceAccent()); /* build284 左圆声波主题色统一 */
    if (!sfSymbol("dot.radiowaves.left.and.right", 22.0)) btnSetSymbol(mic, "mic", 20.0, ceAccent());
    if (!sfSymbol("mic", 22.0)) { mCN(mic, "setTitle:forState:", ns("🎙"), 0);
        mCN(mic, "setTitleColor:forState:", ceAccent(), 0); }
    dbBottomGlassBtnColor(mic, ceAccent()); /* build284 初始玻璃同左圆主题色源 */
    newTap(mic, "doMuse:", 2490);
    v1(mic, "setAccessibilityLabel:", ns("语音输入"));
    v1(g_dbInputBar, "addSubview:", mic);
    g_dbMicBtn = mic; v0(mic, "retain");
    { id_t emo = initFrame(C("UIButton"), RECT(W - 20 - 56 - 42, 8, 36, 36)); /* build272 玻璃符号控件:表情玻璃圆 */
      v1(emo, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
      btnSetSymbol(emo, "face.smiling", 24.0, ceAccent()); /* build385 表情图标24 */
      if (!sfSymbol("face.smiling", 24.0)) { mCN(emo, "setTitle:forState:", ns("☺"), 0);
          mCN(emo, "setTitleColor:forState:", ceAccent(), 0); }
      dbBottomGlassBtn(emo); /* build272 玻璃符号控件:表情钮同左圆玻璃 */
      newTap(emo, "doMuse:", 2495);
      v1(emo, "setAccessibilityLabel:", ns("表情"));
      v1(g_dbInputBar, "addSubview:", emo);
      g_dbEmojiBtn253 = emo; v0(emo, "retain"); }
    { id_t ec = initFrame(C("UIButton"), RECT(W - 20 - 56 - 48, 2, 48, 48)); /* build272 瘦圆 */
      btnSetSymbol(ec, "face.smiling", 24.0, ceAccent());
      dbBottomGlassBtnColor(ec, ceAccent()); newTap(ec, "doMuse:", 2495);
      v1(ec, "setAccessibilityLabel:", ns("表情")); vBool(ec, "setHidden:", 1);
      v1(g_dbInputBar, "addSubview:", ec); g_dbEmojiCircle254 = ec; v0(ec, "retain"); }
    { id_t hold = initFrame(C("UIButton"), RECT(56, 0, W - 20 - 168, 52)); /* build272 瘦 */
      mCN(hold, "setTitle:forState:", ns("按住 说话"), 0);
      mCN(hold, "setTitleColor:forState:", ceAccent(), 0);
      btnSetSymbol(hold, "speaker.wave.2", 15.0, ceAccent()); /* build263 按住说话图标随字体调小 */
      { id_t lbl = m0(hold, "titleLabel");
        if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 15.5, 0.06)); /* build263 按住说话字体调小(原16.5半粗,同输入字15.5) */ }
      v1Long(hold, "setTag:", 2496);
      vTarget(hold, "addTarget:action:forControlEvents:", g_actionTarget, S("doHoldVoice:event:"), 461UL); /* build256 down/drag/up/cancel带event判滑动区 */
      v1(hold, "setAccessibilityLabel:", ns("按住说话")); vBool(hold, "setHidden:", 1);
      v1(g_dbInputBar, "addSubview:", hold); g_dbHoldBtn254 = hold; v0(hold, "retain"); }
    /* build268 用户令删录音条:旧录音条(垃圾桶/计时/波形/■/↑)整块删除,录音只走按住浮层 */
    dbSendBtnRefresh();   /* 初始空输入=只有麦克风 */
    double webY = contentTop, webH = H - 108.0 - webY - 8.0;
    if (webH < 200.0) webH = 200.0;
    id_t box = initFrame(C("UIView"), RECT(12, webY, W - 24, webH));
    applyGlass(box, 24.0, ceCard(), 0.10, 0, ceCard());
    dbRound(box, 24.0);
    vBool(box, "setHidden:", 1);
    v1(page, "addSubview:", box);
    g_dbLoadBox = box;
    id_t spinCls = K("UIActivityIndicatorView");
    if (spinCls) {
        id_t spin = m0(spinCls, "alloc");
        spin = ((id_t (*)(id_t, SEL_T, long))objc_msgSend)(
            spin, S("initWithActivityIndicatorStyle:"), 101L);
        if (spin) {
            vR(spin, "setFrame:",
               RECT((W - 24) / 2.0 - 20, webH / 2.0 - 90, 40, 40));
            if (respondsTo(spin, "setColor:")) v1(spin, "setColor:", ceAccent());
            ceSpinStart(spin);   /* RM 停转静态 */
            v1(box, "addSubview:", spin);
        }
    }
    g_dbLoadLabel = newLabel(box, 24, webH / 2.0 - 34, W - 24 - 48, 128,
        "正在打开 Muse 网页版…\n首次请在页面里登录，登录后自动收起。",
        14, 0.08, ceMuted());
    v1Long(g_dbLoadLabel, "setTextAlignment:", 1);
    vBool(g_dbLoadLabel, "setAdjustsFontSizeToFitWidth:", 0);
    id_t retry = btnPrimary("重试",
                            RECT((W - 24) / 2.0 - 60, webH / 2.0 + 104, 120, 42),
                            15);
    newTap(retry, "doMuse:", 2204);
    vBool(retry, "setHidden:", 1);
    v1(box, "addSubview:", retry);
    g_dbRetryBtn = retry;
    /* 收起与网页版同位互换(12:10真机:收起自带玻璃叠在网页版上,把网页版
       三字折射出来):收起进同一颗右上胶囊占网页版那一段,剥自身玻璃只留蓝字,
       打开网页显收起同时隐藏网页版,关网页反之,永不双层叠字。web.closeSwap */
    g_dbWebCloseBtn = btnGhost("收起", RECT(0, 0, 76, 44), 13);
    dbStripBtnGlass(g_dbWebCloseBtn);
    newTap(g_dbWebCloseBtn, "doMuse:", 2223);
    v1(g_dbWebCloseBtn, "setAccessibilityLabel:", ns("收起网页版"));
    vBool(g_dbWebCloseBtn, "setHidden:", 1);
    if (g_dbTopRight) v1(g_dbTopRight, "addSubview:", g_dbWebCloseBtn);
    else v1(page, "addSubview:", g_dbWebCloseBtn);
    id_t nc = m0(K("NSNotificationCenter"), "defaultCenter");
    static int g_museKbLifeObserved;   /* 软重启重建页只注册一轮,防键盘/生命周期回调重复 N 次 */
    if (nc && g_actionTarget && !g_museKbLifeObserved) {
        g_museKbLifeObserved = 1;
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc, S("addObserver:selector:name:object:"), g_actionTarget,
            S("doMuseKb:"), ns("UIKeyboardWillChangeFrameNotification"), NULL);
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc, S("addObserver:selector:name:object:"), g_actionTarget,
            S("doMuseKb:"), ns("UIKeyboardWillHideNotification"), NULL);
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc, S("addObserver:selector:name:object:"), g_actionTarget,
            S("doMuseKb:"), ns("UIKeyboardWillShowNotification"), NULL);
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc, S("addObserver:selector:name:object:"), g_actionTarget,
            S("doMuseKb:"), ns("UIKeyboardDidChangeFrameNotification"), NULL);
        const char *life[3] = { "UIApplicationDidEnterBackgroundNotification",
            "UIApplicationWillResignActiveNotification",
            "UIApplicationDidBecomeActiveNotification" };
        for (int li = 0; li < 3; li++)
            ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
                nc, S("addObserver:selector:name:object:"), g_actionTarget,
                S("doMuseLife:"), ns(life[li]), NULL);
    }
    dbDraftLoad();
    if (g_dbDraftText) {
        /* 重启恢复也全文显示,不显旧版摘要(旧草稿首行摘要直接丢弃) */
        v1(g_dbInput, "setText:", ns(g_dbDraftText));
        dbInputRefresh();
    }
    dbChatLayout();
    daCoreMountChat();   /* 3.0:新核心挂载到 Chat 容器（六 AI 各自保活） */
    if (g_museActive) dbRestoreOnEnter();
}
/* bg.trim:进后台被杀(2026-12-26 15:45)——旧版进后台只 LRU 封顶,
   96MB 缩略图缓存全留+多 WKWebView 常驻,jetsam 风险高。两档都全放
   图片/目录缓存(磁盘层可回读,回前台增量重建),降后台驻留。
   调用点全在本模块 onAppLife,无其他模块调用。 */
static void refThumbCacheClear(void);   /* 36:参考图缩略图缓存全放 */
static double cePhysFootprintMB(double *residentMB);   /* 定义在下,降载日志用 */
static void ceTrimMemory(int all) {
    /* perf470 缓存反复释放根治:短暂进后台(切App看一眼)就全放
       图片/目录/markdown缓存,回前台全量重建必卡。进后台档(all=0)
       phys<=220MB只清死玻璃行保缓存;超阈值或内存警告(all=1)才全放
       防jetsam口径不变。 */
    if (!all) { double r470 = 0; double p470 = cePhysFootprintMB(&r470);
        if (p470 <= 220.0) { glassRowsPrune();
            crumbLog("后台内存轻降载: phys=%.1fMB resident=%.1fMB 保缓存 perf470",
                     p470, r470);
            return; } }
    if (g_thumbCache && respondsTo(g_thumbCache, "removeAllObjects"))
        v0(g_thumbCache, "removeAllObjects");
    refThumbCacheClear();
    coCacheTrim(1);
    glassRowsPrune();   /* 只注销已无 superview 的死行,两档都做 */
    /* build277 后台静默被杀硬化(17:40日志:进后台20秒后冷启动无CRASH):
       新核心 markdown 渲染/分段缓存+消息缩略图缓存此前不放,后台驻留
       白占。运行时类查找调用,不硬链接头文件;缓存可重建不丢数据。 */
    { id_t md = K("DAMarkdown");
      if (md && respondsTo(md, "daTrimCaches277")) v0(md, "daTrimCaches277");
      id_t mc = K("DAMessageCell");
      if (mc && respondsTo(mc, "daTrimThumb277")) v0(mc, "daTrimThumb277"); }
    { double resMB = 0; double physMB = cePhysFootprintMB(&resMB);
      crumbLog("后台内存降载: 图片/目录缓存全放 bg.trim build277新核心缓存同放 "
               "降载后 phys=%.1fMB resident=%.1fMB mem.diag", physMB, resMB); }
}
/* build277 后台被杀标记:进后台落 defaults+同步,回前台同进程清;
   冷启动回前台时标记在而本进程没设过=上次后台静默被杀(jetsam/
   强杀),日志明示不再冒充闪退无栈。WillTerminate 干净退出清标记。 */
static int g_ceBgMark277;
static void ceBgMark277(int on) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (!ud) return;
    if (on) {
        g_ceBgMark277 = 1;
        ((void(*)(id_t, SEL_T, int, id_t))objc_msgSend)(
            ud, S("setBool:forKey:"), 1, ns("ceBgMark277"));
    } else {
        ((void(*)(id_t, SEL_T, id_t))objc_msgSend)(
            ud, S("removeObjectForKey:"), ns("ceBgMark277"));
    }
    if (respondsTo(ud, "synchronize")) v0(ud, "synchronize");
}
/* 后台不要被杀(2026-12-26 04:05用户定):生成/发送/下载/删除进行中
   进后台申请系统后台任务续命收尾,网页常驻不销毁;空闲不申请省电。
   到期先落缓存再结束任务,回前台立即结束。内存封顶同防jetsam。 */
static int aiAnyBusy(void);   /* 35e:任一助手生成/发送/删除/下载忙 */
static unsigned long g_ceBgTask;
static void ceBgTaskEnd(void) {
    if (!g_ceBgTask) return;
    id_t app = m0(K("UIApplication"), "sharedApplication");
    unsigned long t = g_ceBgTask; g_ceBgTask = 0;
    if (app && respondsTo(app, "endBackgroundTask:"))
        ((void(*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            app, S("endBackgroundTask:"), t);
}
static void ceBgTaskBeginIfBusy(void) {
    if (g_ceBgTask) return;
    if (!(g_dbGen || g_dbSendPhase || g_dbDlActive || aiAnyBusy() ||
          g_dbVoiceState)) return;   /* 未终态事务全覆盖续命 */
    id_t app = m0(K("UIApplication"), "sharedApplication");
    if (!app || !respondsTo(app, "beginBackgroundTaskWithName:expirationHandler:"))
        return;
    g_ceBgTask = ((unsigned long(*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
        app, S("beginBackgroundTaskWithName:expirationHandler:"),
        ns("IDIconStudio后台收尾"), (id_t)^{
            daCoreSaveState();   /* 到期先落盘,被杀也能恢复 */
            ceBgTaskEnd();
        });
    crumbLog("后台续命任务 id=%lu gen=%d send=%d dl=%d voice=%d anyBusy=%d 后台不要被杀 build253",
             g_ceBgTask, g_dbGen, g_dbSendPhase, g_dbDlActive, g_dbVoiceState, aiAnyBusy());
}
/* build204 phys_footprint:task_info(TASK_VM_INFO=22)读task_vm_info,
   phys_footprint偏移144/resident_size偏移16(xnu布局),缓冲512B超实际
   结构体,内核只写count内;失败返回-1不崩。jetsam判读用phys水位。 */
extern unsigned int mach_task_self_;
extern int task_info(unsigned int, int, int *, unsigned int *);
static double cePhysFootprintMB(double *residentMB) {
    unsigned char buf[512];
    for (int i = 0; i < 512; i++) buf[i] = 0;
    unsigned int cnt = 128;
    int kr = task_info(mach_task_self_, 22, (int *)buf, &cnt);
    if (kr != 0) { if (residentMB) *residentMB = -1; return -1; }
    unsigned long long resident = *(unsigned long long *)(buf + 16);
    unsigned long long phys = *(unsigned long long *)(buf + 144);
    if (residentMB) *residentMB = (double)resident / 1048576.0;
    return (double)phys / 1048576.0;
}
/* 真后台标记:只认通知名本身判定,不采样 applicationState(通知
   到达时系统状态未必已翻,采样会记出 DidBecomeActive bg=1 /
   DidEnterBackground bg=0 的假值)。DidEnterBackground=1,
   WillEnterForeground/DidBecomeActive=0;WillResignActive 只是
   失活(来电/下拉)不改真后台。g_appBackground 仍是旧「停表
   停车」口径(失活也=1),两者分开,38 后台跳过无谓重配认此标记。 */
static int g_ceInBackground;
/* 大内存路径轻量诊断:resident 长期 550MB+ 无来源。只在
   resident>=450MB(60s 一条)/较上次诊断变化>=40MB/本次大块
   >=1MB 时记,平时零日志,不进环刷屏。where=路径名,bigMB=
   本次注入/缓存大块大小(无则 0)。主线程调用(静态节流态)。 */
static void ceMemDiag(const char *where, double bigMB) {
    static double lastRes = -1, lastAt = 0;
    double resMB = 0; double physMB = cePhysFootprintMB(&resMB);
    if (resMB < 0) return;
    double now = caNow();
    double delta = lastRes < 0 ? 0 : resMB - lastRes;
    if (delta < 0) delta = -delta;
    int hot = resMB >= 450.0 && now - lastAt >= 60.0;
    if (!hot && delta < 40.0 && bigMB < 1.0) return;
    if (now - lastAt < 10.0 && delta < 40.0) return;   /* 大块连发合并 */
    lastRes = resMB; lastAt = now;
    crumbLog("内存诊断 %s phys=%.1fMB resident=%.1fMB big=%.2fMB bg=%d mem.diag",
             where ? where : "?", physMB, resMB, bigMB, g_ceInBackground);
}
static void onAppLife(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    const char *name = note && respondsTo(note, "name") ? utf8(m0(note, "name")) : "";
    /* 先按通知名落标记再打日志:旧版先记后改,bg 恒是上一状态
       (DidBecomeActive bg=1/DidEnterBackground bg=0)。真后台
       g_ceInBackground 与停表停车 g_appBackground 分开:失活
       (WillResignActive)只停车不停真后台,回活跃两者同清。
       同一后台期重复 DidEnterBackground(日志多次出现)只记一行,
       整轮落盘/降载/收键盘不重跑,免同秒两轮 UI 重配。 */
    int isBg = name && strstr(name, "DidEnterBackground") != NULL;
    int isResign = name && strstr(name, "WillResignActive") != NULL;
    int isActive = name && strstr(name, "DidBecomeActive") != NULL;
    int isFg = name && strstr(name, "WillEnterForeground") != NULL;
    int wasBg = g_ceInBackground, wasPark = g_appBackground;
    if (isBg) { g_ceInBackground = 1; g_appBackground = 1; }
    else if (isResign) g_appBackground = 1;
    else if (isActive || isFg) { g_ceInBackground = 0; g_appBackground = 0; }
    { double resMB = 0; double physMB = cePhysFootprintMB(&resMB);
      crumbLog("生命周期 build204 %s phys=%.1fMB resident=%.1fMB bg=%d park=%d%s",
               name && name[0] ? name : "?", physMB, resMB,
               g_ceInBackground, g_appBackground,
               (isBg && wasBg) ? " dup=1跳过重跑" : ""); }
    if (name && strstr(name, "MemoryWarning")) {
        ceTrimMemory(1);   /* 内存警告才全放 */
        { double resMB = 0; double physMB = cePhysFootprintMB(&resMB);
          crumbLog("内存警告降载后 build204 phys=%.1fMB resident=%.1fMB", physMB, resMB); }
        return;
    }
    if (isBg || isResign) {
        if (isBg && wasBg) return;   /* 重复进后台:标记已在,不重跑整轮 */
        if (!wasPark) dbQuickDragAbort("来电中断/进后台");   /* ai.quicknobubble 中断拖动顺序恢复 */
        dbAvatarPauseSync();   /* 头像rAF/tick/video退后台暂停 heat.avatar(内含去重) */
        if (isBg) {
            /* build249 第三方键盘空白(15:44截图+日志):键盘升着进后台,
               回前台系统半恢复第一响应,扩展只剩灰底+地球/麦克风无按键。
               真进后台先干净交还第一响应拆掉扩展,回前台不自动恢复
               (键盘只手动点口径),用户手点输入框新鲜升起。清手动时刻
               防系统恢复尝试绕过 kb.manualgate 半升空白键盘。 */
            if (g_dbInput && respondsTo(g_dbInput, "isFirstResponder") &&
                mBool0(g_dbInput, "isFirstResponder")) {
                g_dbInputManualTapAt = 0;
                v0(g_dbInput, "resignFirstResponder");
                crumbLog("build249 进后台收键盘防第三方空白 kb.blank249");
            }
            glassToneFlush(); bgCfgFlush();   /* perf.tone/perf.bgscale:防抖积压退后台落盘 */
            daCoreSaveState();   /* 进后台落新核心状态 */
            uiStateSave();   /* snapshot 进后台落盘退出状态 */
            if (g_dbVoiceState) dbVoiceCancel(0);   /* build277 进后台先停录音:音频会话/识别任务不带进后台被系统杀 */
            ceBgMark277(1);   /* build277 后台被杀标记 */
            ceBgTaskBeginIfBusy();   /* 后台不要被杀:忙时续命,空闲省电不申请 */
            storeCheckpoint(); /* P2:WAL 落盘只在真进后台做,
                                  WillResignActive(来电/下拉)不跑 */
            /* 头像/徽标动画后台由系统暂停,回前台刷新补挂 */
            ceTrimMemory(0);   /* bg.trim:进后台图片/目录缓存全放降驻留 */
        }
        return;
    }
    if (name && strstr(name, "WillTerminate")) { ceBgMark277(0); return; }
    if (isActive || isFg) {
        /* WillEnterForeground 后紧跟 DidBecomeActive 是正常一对:
           前者已清标记,后者 wasPark=0 只走轻恢复不重复错峰重活 */
        if (!g_ceBgMark277) {
            id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
            int marked = ud && ((signed char(*)(id_t, SEL_T, id_t))objc_msgSend)(
                ud, S("boolForKey:"), ns("ceBgMark277"));
            if (marked)
                crumbLog("build277 上次后台静默被杀(无CRASH,疑jetsam/强杀) 本次冷启动");
        }
        g_ceBgMark277 = 0; ceBgMark277(0);
        if (g_curDockTab == 2) dockUnreadClear();   /* ai.unreadfix 回前台正看当前助手清未读 */
        ceBgTaskEnd();   /* 回前台结束后台任务省电 */
        dbAvatarPauseSync();
        if (g_curDockTab == 1) rowChunkResumeIfNeeded();
        if (g_curDockTab <= 1) decodeTimerResume();
        if (g_curDockTab <= 2) glassTimerResume();
        /* 错峰重活只在 DidBecomeActive 跑(旧口径):WillEnterForeground
           先记待恢复,免回前台动画期就齐发;失活回活跃同路 */
        static int pendingResume;
        if (wasPark || wasBg) pendingResume = 1;
        if (!isActive || !pendingResume) return;
        pendingResume = 0;
        /* 错峰恢复:先出帧,头像/图标回填延后,不与 scrape 同帧齐发 */
        if (g_museActive) dbChatStatusRefresh();
        if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doHomeIcons"), NULL, 0.25);
    }
}
static void onMuseLife(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    const char *name = note && respondsTo(note, "name")
                     ? utf8(m0(note, "name")) : "";
    /* 同一后台期只处理一轮:重复 DidEnterBackground 不再重复
       取消语音/记恢复/落盘(与 onAppLife 去重同口径);回活跃清闩 */
    static int museBgHandled;
    if (name && strstr(name, "DidBecomeActive")) {
        museBgHandled = 0;
        dbRestoreOnEnter();   /* 中途退出回前台:恢复上次会话 */
        dbScrapeSoon(0.9);    /* 新核心刷新当前 AI */
    } else if (name && strstr(name, "DidEnterBackground")) {
        if (museBgHandled) return;
        museBgHandled = 1;
        /* 真进后台才取消语音/记恢复/落盘;WillResignActive(来电/下拉控制中心)
           短暂失活不取消事务、不记恢复 */
        if (g_dbVoiceState) dbVoiceCancel(0);
        dbRestoreOnLeave();   /* 回复没完进后台:记 pendingReply 落盘 */
        daCoreSaveState();
    }
}
