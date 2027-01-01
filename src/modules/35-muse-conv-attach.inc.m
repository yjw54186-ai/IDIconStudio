/* ===== 移植C:35 预览容器/几何/动画保留 sixai 段,数据改新核心组模型
   (daHostPreviewGroup/dbPlayVideoUrl/dbDownloadUrl);旧会话/附件动作段删 ===== */
static id_t dbZoomView(id_t self, SEL_T cmd, id_t scroll) {
    (void)self; (void)cmd;
    return scroll ? m1(scroll, "viewWithTag:", (id_t)2310) : NULL;
}
/* preview.geo 预览控件几何(2026-12-27 00:19用户定):顶边在状态气泡
   下边留10空隙不紧贴不被压,底边停快捷工具栏顶上方12不重叠,
   卡高按可用区与内容比例缩放,标题/按钮完整不裁。 */
static void dbPreviewBounds(double H, double *topOut, double *botOut) {
    double top = ceHeaderTitleY(H) + 54.0 + 62.0 + 10.0;
    if (g_dbTopCap && m0(g_dbTopCap, "superview") == g_musePage) {
        CGRect_t cf = frameOf(g_dbTopCap);
        if (cf.size.h > 0) top = cf.origin.y + cf.size.h + 10.0;
    }
    double bot = H - 190.0;
    if (g_dbQuickBar && m0(g_dbQuickBar, "superview") == g_musePage) {
        CGRect_t qf = frameOf(g_dbQuickBar);
        if (qf.size.h > 0 && qf.origin.y > top + 200.0) bot = qf.origin.y - 12.0;
    }
    if (bot < top + 240.0) bot = top + 240.0;
    *topOut = top; *botOut = bot;
}
static void dbPreviewAvatarShield(int on); /* avatar.shield 前置声明 */

/* attpreview.unify 照片/视频同一空间同一控件(2026-12-27用户定):
   同一持久panel/card/host,翻页只在host内交叉滑入换内容,不销毁
   整卡不重播presentModal=不闪;相邻照片预解码缓存,连点只换
   host子视图跟手不乱跳;翻页范围照片+视频同组。 */
static id_t g_dbVideoSlider, g_dbVideoTimeLab;
static id_t g_pvCard, g_pvTitle, g_pvHost, g_pvAct, g_pvPrevB, g_pvNextB, g_pvCount, g_pvCloseB;
static double g_pvMediaW, g_pvMediaH;
static id_t g_pvVideoContent, g_pvVideoLayer; static int g_pvVideoFitted;
static int g_pvLayoutInstant;   /* ai.db101 新建卡首排不动画,防与入场叠闪 */
static id_t g_pvVideoPoster;   /* ai.db101 预览封面垫底,播起来摘 */
static int g_pvDir, g_pvGen;
static double g_pvCardW, g_pvCardH;
static id_t g_pvCacheImg[3];
static int g_pvCacheAtt[3] = {-1,-1,-1};
static int g_pvCacheMsg[3] = {-1,-1,-1};
static unsigned long g_pvCacheHash[3];   /* 附件身份指纹:同下标换内容不命中旧图 */
static void dbPreviewPage(int dir);
static int dbPreviewEnsure(const char *title) {
    /* build444 豆包视频预览打不开定案:聊天界面已是 webui 盖在
       g_rootView 最上层,g_musePage 在 pageStrip(x=2W)且被 webui
       整屏盖住;预览旧版挂 g_musePage=建在网页下面,流在播但
       看不见、点按穿透回网页卡(日志连点 chatPlayVideo)。
       预览恒挂 topMostView(root),与 dbModalMaskClear 同口径。 */
    id_t pvHost444 = topMostView();
    if (!pvHost444) pvHost444 = g_musePage;
    if (g_dbPreview && g_pvCard && g_pvHost && pvHost444 &&
        m0(g_dbPreview, "superview") == pvHost444 &&
        m0(g_pvCard, "superview") == g_dbPreview) {
        if (g_pvTitle) v1(g_pvTitle, "setText:", ns(title ? title : ""));
        vBool(g_dbPreview, "setHidden:", 0);
        mD(g_dbPreview, "setAlpha:", 1.0);
        v1(pvHost444, "bringSubviewToFront:", g_dbPreview);
        dbPreviewAvatarShield(1);
        return 1;
    }
    if (g_dbPreview) { fadeMaskOut(g_dbPreview); g_dbPreview = NULL; }
    g_pvCloseB = NULL; g_dbVideoBtn = NULL;   /* 旧卡已摘,防 layout 给悬空钮发消息 */
    CGRect_t pvSb444 = screenBounds();
    double W = pvSb444.size.w > 0 ? pvSb444.size.w : g_dbPageW;
    double H = pvSb444.size.h > 0 ? pvSb444.size.h : g_dbPageH;
    id_t panel = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(panel, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (pvHost444) v1(pvHost444, "addSubview:", panel);
    g_dbPreview = panel;
    newOverlayBtn(panel, 0, 0, W, H, "doMuse:", 2311);
    double pvTop, pvBot; dbPreviewBounds(H, &pvTop, &pvBot);
    double cardW = W - 40.0; if (cardW > 380.0) cardW = 380.0;
    double cardH = pvBot - pvTop;   /* 照片视频同高同宽同一空间 */
    g_pvCardW = cardW; g_pvCardH = cardH;
    id_t card = initFrame(C("UIView"),
        RECT((W - cardW) / 2.0, pvTop, cardW, cardH));
    applyGlass(card, 24.0, ceCard(), 0.10, 0, ceCard());
    dbRound(card, 24.0);
    v1(panel, "addSubview:", card);
    g_pvCard = card;
    g_pvTitle = newLabel(card, 20, 14, cardW - 96, 30,
                         title ? title : "", 15, 0.30, ceInk());
    /* build335 同心:预览卡圆角24/钮18差6,右上 inset6 */
    id_t close = btnGhost("❌", RECT(cardW - 42, 6, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    newTap(close, "doMuse:", 2311);
    v1(card, "addSubview:", close);
    g_pvCloseB = close;
    g_pvHost = initFrame(C("UIView"), RECT(14, 56, cardW - 28, cardH - 160));
    /* ai.db96 容器backgroundColor清透明:预览容器不垫实底,透出玻璃卡 */
    v1(g_pvHost, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_pvHost, "setOpaque:", 0);
    dbRound(g_pvHost, 14.0);
    mLong(g_pvHost, "setTag:", 2322);   /* video tick路由 */
    vBool(g_pvHost, "setClipsToBounds:", 1);
    v1(card, "addSubview:", g_pvHost);
    double navW = (cardW - 28 - 72) / 2.0;
    g_pvPrevB = btnGhost("‹ 上一张", RECT(14, cardH - 96, navW, CE_BTN_H), CE_BTN_FS);
    newTap(g_pvPrevB, "doMuse:", 2312);
    v1(card, "addSubview:", g_pvPrevB);
    g_pvCount = newLabel(card, 14 + navW, cardH - 90, 72, 24, "", 13, 0.10, ceMuted());
    if (g_pvCount) mLong(g_pvCount, "setTextAlignment:", 1);
    g_pvNextB = btnGhost("下一张 ›", RECT(14 + navW + 72, cardH - 96, navW, CE_BTN_H), CE_BTN_FS);
    newTap(g_pvNextB, "doMuse:", 2313);
    v1(card, "addSubview:", g_pvNextB);
    g_pvAct = initFrame(C("UIView"), RECT(14, cardH - 52, cardW - 28, CE_BTN_H));
    v1(card, "addSubview:", g_pvAct);
    presentModal(panel, card, NULL);
    dbPreviewAvatarShield(1);
    return 0;
}

/* ai.videoprev 合并2.5容器框(只合并修改内容,不整页覆盖):盒子迁就
   媒体真实比例,媒体盒贴合无黑边不裁不拉;保留2.6统一控件翻页/
   blob流式/preview.geo上下界。卡随媒体收缩,host=媒体容器框
   ceSoft动态底+14同心圆角裁切,底不黑。 */
static void dbMediaFit(double natW, double natH, double maxW, double maxH,
                       double *outW, double *outH) {
    if (!(natW > 0) || !(natH > 0)) { natW = 16; natH = 9; }   /* NaN 比较恒假,旧写法漏过 NaN 进 frame */
    if (!(maxW > 0)) maxW = 320;
    if (!(maxH > 0)) maxH = 240;
    double sc = maxW / natW;
    if (maxH / natH < sc) sc = maxH / natH;
    *outW = natW * sc; *outH = natH * sc;
}
static void dbPreviewLayoutForMedia(double natW, double natH, double extraH) {
    if (!g_pvCard || !g_pvHost) return;
    double W = g_dbPageW, H = g_dbPageH;
    double pvTop, pvBot; dbPreviewBounds(H, &pvTop, &pvBot);
    double maxCardW = W - 24.0; if (maxCardW > 420.0) maxCardW = 420.0;   /* ai.p27 卡放大一档,按钮整排放得下 */
    double maxMediaW = maxCardW - 28.0;
    double maxMediaH = (pvBot - pvTop) - 160.0 - extraH;
    if (maxMediaH < 80.0) maxMediaH = 80.0;
    double mediaW, mediaH;
    int longImg = (extraH == 0 && natW > 0 && natH / natW > 2.5);
    if (longImg) {   /* ai.videoprev 超长图满宽限高盒内纵滚,零裁切零留边 */
        mediaW = maxMediaW; mediaH = maxMediaH;
    } else dbMediaFit(natW, natH, maxMediaW, maxMediaH, &mediaW, &mediaH);
    double cardW = mediaW + 28.0;
    if (cardW < 312.0) cardW = 312.0;   /* ai.p27 卡最小宽度抬到 312,三个按钮不挤 */
    if (cardW > maxCardW) cardW = maxCardW;
    double hostH = mediaH + extraH;
    double cardH = 56.0 + hostH + 104.0;
    double cardX = (W - cardW) / 2.0;
    if (cardX < 12.0) cardX = 12.0;                 /* ai.p20 卡片不许顶出屏幕 */
    if (cardX + cardW > W - 12.0) cardX = W - 12.0 - cardW;
    if (cardH > pvBot - pvTop) {   /* ai.p21 卡比可视区还高就压回来,别被底栏挡 */
        double over = cardH - (pvBot - pvTop); (void)over;
        cardH = pvBot - pvTop;
        hostH = cardH - 160.0;
        if (hostH < 60.0) hostH = 60.0;
    }
    double cardY = pvTop + ((pvBot - pvTop) - cardH) / 2.0;
    if (cardY < pvTop) cardY = pvTop;
    if (cardY + cardH > pvBot) cardY = pvBot - cardH;
    g_pvCardW = cardW; g_pvCardH = cardH;
    g_pvMediaW = mediaW; g_pvMediaH = mediaH;
    void (^apply)(void) = ^{
        vR(g_pvCard, "setFrame:", RECT(cardX, cardY, cardW, cardH));
        if (g_pvTitle) vR(g_pvTitle, "setFrame:", RECT(20, 14, cardW - 96, 30));
        if (g_pvCloseB) vR(g_pvCloseB, "setFrame:",
                           RECT(cardW - 50, 12, CE_CLOSE_BTN, CE_CLOSE_BTN));
        vR(g_pvHost, "setFrame:",
           RECT((cardW - mediaW) / 2.0, 56, mediaW, hostH));
        double navW = (cardW - 28 - 72) / 2.0;
        if (g_pvPrevB) vR(g_pvPrevB, "setFrame:", RECT(14, cardH - 96, navW, CE_BTN_H));
        if (g_pvCount) vR(g_pvCount, "setFrame:", RECT(14 + navW, cardH - 90, 72, 24));
        if (g_pvNextB) vR(g_pvNextB, "setFrame:",
                          RECT(14 + navW + 72, cardH - 96, navW, CE_BTN_H));
        if (g_pvAct) {
            vR(g_pvAct, "setFrame:", RECT(14, cardH - 52, cardW - 28, CE_BTN_H));
            /* ai.p26 卡宽变了按钮要重排:按钮是按建卡时的宽度分格的,
               卡后来变窄(竖屏视频)第三个按钮就会顶出卡外 */
            id_t asubs = m0(g_pvAct, "subviews");
            unsigned long an = asubs ? countOf(asubs) : 0;
            if (an) {
                double aw2 = cardW - 28.0;
                double bw2 = (aw2 - (an - 1) * 8.0) / an;
                if (bw2 < 60.0) bw2 = 60.0;
                for (unsigned long k2 = 0; k2 < an; k2++)
                    vR(atIndex(asubs, k2), "setFrame:",
                       RECT(k2 * (bw2 + 8), 0, bw2, CE_BTN_H));
            }
        }
    };
    id_t cls = K("UIView");
    if (g_pvLayoutInstant) { g_pvLayoutInstant = 0; apply(); }
    else if (cls && respondsTo(cls, "animateWithDuration:delay:options:animations:completion:"))
        /* ai.db101 开/关曲线照工具栏:CE_ANIM_OPEN+easeOut(2<<16)+
           beginFromCurrentState(1<<2)+allowUserInteraction(1<<1),
           旧0.26自创时长与面板开合不同步=闪 */
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            CE_ANIM_OPEN, 0.0, (2UL << 16) | (1UL << 2) | (1UL << 1),
            (void *)apply, NULL);
    else apply();
    v1(g_pvHost, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_pvHost, "setOpaque:", 0); /* ai.db96 容器清透明透玻璃 */
    dbRound(g_pvHost, 14.0);   /* 媒体容器框:同心圆角裁切 */
    crumbLog("ai.videoprev 预览容器 nat=%.0fx%.0f media=%.0fx%.0f card=%.0fx%.0f",
             natW, natH, mediaW, mediaH, cardW, cardH);
}
/* host内换内容:新内容同向滑入淡入,旧内容反向滑出淡出后摘除;
   整卡/标题/导航不动=翻页不闪。连点时旧层叠加交叉淡化跟手。 */
static void dbPreviewSwap(id_t content) {
    if (!g_pvHost || !content) return;
    id_t subs = m0(g_pvHost, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    id_t olds[8]; unsigned long on = 0;
    for (unsigned long i = 0; i < n && on < 8; i++) olds[on++] = atIndex(subs, i);
    v1(g_pvHost, "addSubview:", content);
    int dir = g_pvDir; g_pvDir = 0;
    /* ai.db101 视频重影根因:旧视频层交叉淡化0.26s仍渲染末帧+
       performSelector延迟摘除,新视频叠印;涉视频(tag2323)同帧
       摘旧不交叉,新视频不从0.3透明度闪入 */
    int videoSwap = (long)mLL(content, "tag") == 2323;
    for (unsigned long i = 0; i < on; i++)
        if (olds[i] && (long)mLL(olds[i], "tag") == 2323) videoSwap = 1;
    if (videoSwap) dir = 0;
    if (!dir || !on) {
        for (unsigned long i = 0; i < on; i++)
            if (olds[i] != content) v0(olds[i], "removeFromSuperview");
        return;
    }
    double dx = dir > 0 ? 34.0 : -34.0;
    id_t layer = m0(content, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t tf = ceEaseCurve(1);   /* DawnUI 切页展开弹簧 */
        id_t ax = basicAnim("transform.translation.x", numd(UIAccessibilityIsReduceMotionEnabled() ? 0.0 : dx), numd(0.0), CE_ANIM_OPEN, 0.0, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ax, ns("pv.in.x")); }
        id_t op = basicAnim("opacity", numd(0.30), numd(1.0), CE_ANIM_OPEN, 0.0, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("pv.in.op")); }
    }
    for (unsigned long i = 0; i < on; i++) {
        id_t old = olds[i];
        if (!old || old == content) continue;
        id_t ol = m0(old, "layer");
        if (ol && respondsTo(ol, "addAnimation:forKey:")) {
            id_t ax = basicAnim("transform.translation.x", numd(0.0), numd(-dx), CE_ANIM_CLOSE, 0.0, 0, 0);
            if (ax) m2(ol, "addAnimation:forKey:", ax, ns("pv.out.x"));
            id_t op = basicAnim("opacity", numd(1.0), numd(0.0), CE_ANIM_CLOSE, 0.0, 0, 0);
            if (op) m2(ol, "addAnimation:forKey:", op, ns("pv.out.op"));
        }
        mD(old, "setAlpha:", 0.0);
        vBool(old, "setUserInteractionEnabled:", 0);
        /* ai.db101 common modes摘除:tracking期默认mode延迟=旧层久留叠印 */
        { id_t modes[1]; modes[0] = ns("kCFRunLoopCommonModes");
          ((void (*)(id_t, SEL_T, SEL_T, id_t, double, id_t))objc_msgSend)(
              old, S("performSelector:withObject:afterDelay:inModes:"),
              S("removeFromSuperview"), NULL, CE_ANIM_CLOSE + 0.02,
              arrOf(modes, 1)); }
    }
}
static void dbPreviewSetActions(const char **labels, const int *tags, int n,
                                int primaryIdx) {
    if (!g_pvAct) return;
    g_dbVideoBtn = NULL;   /* 旧按钮随 subviews 摘除,先清悬空全局,新组有2317再回填 */
    id_t subs = m0(g_pvAct, "subviews");
    unsigned long sn = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < sn; i++)
        v0(atIndex(subs, i), "removeFromSuperview");
    double aw = g_pvCardW - 28;
    double bw = n > 0 ? (aw - (n - 1) * 8.0) / n : aw;
    double fs = CE_BTN_FS;
    if (bw < 118.0) fs = 13.5;
    if (bw < 104.0) fs = 12.5;          /* ai.p26 窄卡缩字,标签不顶出卡 */
    if (bw < 92.0) fs = 11.5;
    for (int i = 0; i < n; i++) {
        id_t b = i == primaryIdx
            ? btnPrimary(labels[i], RECT(i * (bw + 8), 0, bw, CE_BTN_H), fs)
            : btnGhost(labels[i], RECT(i * (bw + 8), 0, bw, CE_BTN_H), fs);
        newTap(b, "doMuse:", tags[i]);
        if (tags[i] == 2317) g_dbVideoBtn = b;
        v1(g_pvAct, "addSubview:", b);
    }
}
/* ===== 3.0 新预览组/视频/下载（附件逐个可点，组内翻页） =====
   组模型:同条消息的图/视频附件清单（url 或本地 path + kind + name），
   由新核心经 C API daHostPreviewGroup 传入；单文件预览走同一容器。 */
#define DB_PV_GROUP_MAX 24
static char g_pvGroupUrl[DB_PV_GROUP_MAX][1024];
static char g_pvGroupName[DB_PV_GROUP_MAX][160];
static int g_pvGroupKind[DB_PV_GROUP_MAX];   /* 1图片 3视频 2文件 */
static int g_pvGroupN, g_pvGroupIdx;
static id_t g_dbPreview;
static char g_dbPreviewPath[MAX_PATH];
static id_t g_dbVideoBtn, g_dbVideoPlayer;
static int g_dbVideoPlaying;
static void dbPreviewAvatarShield(int on) {
    if (g_dbAvatarTap) vBool(g_dbAvatarTap, "setUserInteractionEnabled:", !on);
    if (on && g_dbPreview && m0(g_dbPreview, "superview"))
        v1(m0(g_dbPreview, "superview"), "bringSubviewToFront:", g_dbPreview);
}
static void dbPreviewNavRefresh(void) {
    if (g_pvPrevB) vBool(g_pvPrevB, "setEnabled:", g_pvGroupIdx > 0);
    if (g_pvNextB) vBool(g_pvNextB, "setEnabled:", g_pvGroupIdx + 1 < g_pvGroupN);
    if (g_pvCount) {
        char tx[32] = "";
        if (g_pvGroupN > 1) snprintf(tx, sizeof(tx), "%d / %d", g_pvGroupIdx + 1, g_pvGroupN);
        v1(g_pvCount, "setText:", ns(tx));
    }
}
static void dbVideoStop(void) {
    if (g_dbVideoPlayer) {
        v0(g_dbVideoPlayer, "pause"); v0(g_dbVideoPlayer, "release");
        g_dbVideoPlayer = NULL; g_dbVideoPlaying = 0;
    }
    g_dbVideoSlider = NULL; g_dbVideoTimeLab = NULL;
}
/* 图片预览:本地文件缩放预览（保存相册/导入图标/设为参考图/分享） */
static void dbShowImageFileGroup(const char *path, int msgIdx, int attIdx) {
    (void)msgIdx; (void)attIdx;
    if (!path || !fileOk(path)) {
        showNotice("图片还没下载好", "等加载完成再点，或点按重试下载。", 2);
        return;
    }
    dbVideoStop();
    g_dbVideoPreviewLock = 0; /* build221 翻到图片解除视频边缘门 */
    snprintf(g_dbPreviewPath, sizeof(g_dbPreviewPath), "%s", path);
    g_pvGen++;
    const char *pvName = g_pvGroupN > 0 && g_pvGroupName[g_pvGroupIdx][0]
                       ? g_pvGroupName[g_pvGroupIdx] : "图片";
    dbPreviewEnsure(pvName);
    id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(path));
    CGSize_t preSz = img
        ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(img, S("size"))
        : (CGSize_t){1, 1};
    dbPreviewLayoutForMedia(preSz.w, preSz.h, 0);
    double hostW = g_pvMediaW, hostH = g_pvMediaH;
    double imgW = hostW, imgH = hostH;
    int longImg = (preSz.w > 0 && preSz.h / preSz.w > 2.5);
    if (longImg) imgH = hostW * preSz.h / preSz.w;
    id_t scroll = initFrame(C("UIScrollView"), RECT(0, 0, hostW, hostH));
    mD(scroll, "setMinimumZoomScale:", 1.0);
    mD(scroll, "setMaximumZoomScale:", 4.0);
    if (g_actionTarget && respondsTo(scroll, "setDelegate:"))
        v1(scroll, "setDelegate:", g_actionTarget);
    vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
    vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
    v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    id_t iv = initFrame(C("UIImageView"), RECT(0, 0, imgW, imgH));
    mLong(iv, "setTag:", 2310);
    v1Long(iv, "setContentMode:", 1);
    v1(iv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (img) v1(iv, "setImage:", img);
    v1(scroll, "addSubview:", iv);
    vSize(scroll, "setContentSize:", (CGSize_t){imgW, imgH});
    dbPreviewSwap(scroll);
    const char *bl[4] = { "保存相册", "分享", "导入图标", "设为参考图" };
    const int bt[4] = { 2314, 2318, 2315, 2316 };
    dbPreviewSetActions(bl, bt, 4, 3);
    dbPreviewNavRefresh();
}
/* build213 旧控件整段移植(beta1 db119 35段1341-1878:进度条/时间/
   暂停/全屏/下载/上一张下一张/红X标题,截图定版);sixai无页面重解析,
   封面图重解析改明示,不假装。 */
typedef struct { long long value; int timescale; unsigned flags; long long epoch; } CeCMTime;
/* build213 28段未编译,旧控件依赖的目录/封面路径在此补定义 */
static void dbConvDir(char *out, size_t cap) {
    char base[MAX_PATH];
    snprintf(base, sizeof(base), "%s/Documents/exports", g_root); mkdir(base, 0755);
    snprintf(base, sizeof(base), "%s/Documents/exports/muse-conv", g_root); mkdir(base, 0755);
    snprintf(out, cap, "%s/current", base); mkdir(out, 0755);
}
static void dbVideoFramePath(const char *url, char *out, size_t cap) {
    unsigned long h = 5381;
    if (url) for (const unsigned char *q = (const unsigned char *)url; *q; q++) h = h * 33 + *q;
    char dir[MAX_PATH]; dbConvDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/vf-%016lx.png", dir, h);
}
static void dbPlayVideoStreamEx(int msgIdx, int attIdx, int attempt, int forcePage) {
    (void)msgIdx; (void)attIdx; (void)attempt; (void)forcePage;
    showNotice("视频播放失败", "这条存的是封面图，真源没取到，可点预览内「下载」。", 2);
}
static double dbVideoDurSec(void) {
    if (!g_dbVideoPlayer) return 0;
    id_t item = m0(g_dbVideoPlayer, "currentItem");
    if (!item) return 0;
    CeCMTime d = ((CeCMTime (*)(id_t, SEL_T))objc_msgSend)(item, S("duration"));
    return d.timescale > 0 ? (double)d.value / d.timescale : 0;
}
static double dbVideoCurSec(void) {
    if (!g_dbVideoPlayer) return 0;
    CeCMTime t = ((CeCMTime (*)(id_t, SEL_T))objc_msgSend)(
        g_dbVideoPlayer, S("currentTime"));
    return t.timescale > 0 ? (double)t.value / t.timescale : 0;
}
static void dbVideoSeekFrac(float frac) {
    double dur = dbVideoDurSec();
    if (!g_dbVideoPlayer || dur <= 0) return;
    if (frac < 0) frac = 0; if (frac > 1) frac = 1;
    CeCMTime t = { (long long)(dur * frac * 600.0), 600, 1, 0 };
    ((void (*)(id_t, SEL_T, CeCMTime))objc_msgSend)(
        g_dbVideoPlayer, S("seekToTime:"), t);
}
/* ai.db94 视频看不了修(2026-12-27日志15:55:video.stream local=0后
   无任何状态回报,预览0:00/0:00空白):直链此前只带Cookie无Referer/UA,
   豆包CDN防盗链回403或卡住;失败只dbNote改状态栏被预览盖住=静默。
   修:流式带Referer(当前AI站)+桌面UA;tick状态变化全进面包屑;
   失败或8秒没播起来自动原生取流(同头)落预览缓存本地播;再失败
   预览内可见报错,不再空白干等。 */
static char *g_pvFbUrl, *g_pvFbName, *g_pvFbCookie;
static char *g_pvCurSrc444;   /* build444 当前预览视频源,同源重复点不重开 */
static int g_pvFbMsg = -1, g_pvFbAtt = -1, g_pvFbTried, g_pvFbGen;
static int g_pvFbReparse; /* ai.db97 封面重解析上限,防死循环 */
static double g_pvFbStartAt;
static long g_pvFbLastSt = -9;
static id_t g_pvFbSess, g_pvFbTask;
static const char *dbVideoReferer(void) {
    switch (aiCurIdx()) {
    case 1: return "https://www.doubao.com/";
    case 2: return "https://chat.deepseek.com/";
    case 3: return "https://www.kimi.com/";
    case 4: return "https://gemini.google.com/";
    case 5: return "https://chatgpt.com/";
    case 6: return "https://www.qianwen.com/";
    default: return "https://muse.ai/";
    }
}
#define DB_VIDEO_UA "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) " \
    "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
static void dbPlayVideoSource(const char *src, const char *name,
                              int msgIdx, int attIdx, int isLocal,
                              const char *cookieHdr);
static void dbPlayVideoStreamEx(int msgIdx, int attIdx, int attempt,
                                int forcePage); /* ai.db96 视频jpeg封面重解析 */
static void dbVideoFallbackFetch(const char *why) {
    if (g_pvFbTried || !g_pvFbUrl || !g_pvFbUrl[0]) return;
    g_pvFbTried = 1;
    crumbLog("video.stream 流式不行原生取流 why=%s msg=%d att=%d ai.db94",
             why ? why : "", g_pvFbMsg, g_pvFbAtt);
    if (g_dbVideoPlayer) v0(g_dbVideoPlayer, "pause");
    if (g_dbVideoTimeLab)
        v1(g_dbVideoTimeLab, "setText:", ns("取视频中…"));
    dbNote("流式打不开，正在取视频预览…");
    char *urlCopy = dbDup(g_pvFbUrl);
    char *nameCopy = dbDup(g_pvFbName ? g_pvFbName : "视频");
    char *ckCopy = g_pvFbCookie ? dbDup(g_pvFbCookie) : NULL;
    int msg = g_pvFbMsg, att = g_pvFbAtt, gen = g_pvFbGen;
    id_t nsurl = m1(K("NSURL"), "URLWithString:", ns(urlCopy));
    id_t cfgCls = K("NSURLSessionConfiguration");
    id_t cfg = cfgCls && respondsTo(cfgCls, "ephemeralSessionConfiguration")
             ? m0(cfgCls, "ephemeralSessionConfiguration") : NULL;
    id_t sess = cfg ? ((id_t (*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(
        K("NSURLSession"),
        S("sessionWithConfiguration:delegate:delegateQueue:"),
        cfg, NULL, NULL) : NULL;
    if (!sess) sess = m0(K("NSURLSession"), "sharedSession");
    id_t req = nsurl ? ((id_t (*)(id_t, SEL_T, id_t, unsigned long, double))objc_msgSend)(
        K("NSMutableURLRequest"),
        S("requestWithURL:cachePolicy:timeoutInterval:"), nsurl, 1UL, 120.0)
        : NULL;
    if (!sess || !req ||
        !respondsTo(sess, "downloadTaskWithRequest:completionHandler:")) {
        crumbLog("video.stream 原生取流组件不可用 ai.db94");
        showNotice("视频播放失败", "流式和取流都不可用，可点预览内「下载」。", 2);
        free(urlCopy); free(nameCopy); free(ckCopy);
        return;
    }
    m2(req, "setValue:forHTTPHeaderField:", ns(dbVideoReferer()),
       ns("Referer"));
    m2(req, "setValue:forHTTPHeaderField:", ns(DB_VIDEO_UA),
       ns("User-Agent"));
    m2(req, "setValue:forHTTPHeaderField:", ns("*/*"), ns("Accept"));
    if (ckCopy && ckCopy[0])
        m2(req, "setValue:forHTTPHeaderField:", ns(ckCopy), ns("Cookie"));
    __block id_t ownTask = NULL;
    __block id_t ownSess = sess; v0(ownSess, "retain");
    int ownSessShared = (sess == m0(K("NSURLSession"), "sharedSession"));
    void (^done)(id_t, id_t, id_t) = ^(id_t loc, id_t resp, id_t err) {
        /* 同原生下载定案:回调内同步提取C串+搬临时文件,fin只带C拷贝 */
        long status = resp && respondsTo(resp, "statusCode")
                    ? (long)mLL(resp, "statusCode") : 0;
        long errCode = err && respondsTo(err, "code")
                     ? (long)mLL(err, "code") : 0;
        const char *err0 = err && respondsTo(err, "localizedDescription")
                        ? utf8(m0(err, "localizedDescription")) : "";
        char *errCopy = dbDup(err0 ? err0 : "");
        const char *mime0 = resp && respondsTo(resp, "MIMEType")
                         ? utf8(m0(resp, "MIMEType")) : "";
        char *mimeCopy = dbDup(mime0 ? mime0 : "");
        const char *loc0 = loc && respondsTo(loc, "path")
                        ? utf8(m0(loc, "path")) : "";
        char *stageCopy = NULL;
        if (!err && loc0 && loc0[0]) {
            char dir0[MAX_PATH];
            dbConvDir(dir0, sizeof(dir0)); dbMkdirs(dir0);
            char stage[MAX_PATH];
            snprintf(stage, sizeof(stage),
                     "%s/preview-video-%d-%d-%d.part", dir0, msg, att, gen);
            unlink(stage);
            if (rename(loc0, stage) == 0 ||
                (copyFileBytes(loc0, stage) > 0 &&
                 dbFileSize(stage) == dbFileSize(loc0)))
                stageCopy = dbDup(stage);
            else unlink(stage);
            unlink(loc0);
        }
        crumbLog("video.stream 原生取流回调 status=%ld err=%ld mime=%s ai.db94",
                 status, errCode, mimeCopy ? mimeCopy : "");
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        void (^fin)(void) = ^(void) {
            /* 只释放自己捕获的 task/session;全局相等才清,新取流不被旧回调杀 */
            if (ownTask) {
                if (g_pvFbTask == ownTask) g_pvFbTask = NULL;
                v0(ownTask, "release"); ownTask = NULL;
            }
            if (ownSess) {
                if (g_pvFbSess == ownSess) g_pvFbSess = NULL;
                if (!ownSessShared &&
                    respondsTo(ownSess, "finishTasksAndInvalidate"))
                    v0(ownSess, "finishTasksAndInvalidate");
                v0(ownSess, "release"); ownSess = NULL;
            }
            int cur = gen == g_pvGen && g_dbPreview &&
                      g_dbPreviewMsg == msg && g_dbPreviewAtt == att;
            long long sz = stageCopy ? dbFileSize(stageCopy) : 0;
            unsigned char head[12] = {0};
            if (stageCopy && sz > 0) {
                FILE *hf = fopen(stageCopy, "rb");
                if (hf) { (void)fread(head, 1, sizeof(head), hf); fclose(hf); }
            }
            int isVideo = !memcmp(head + 4, "ftyp", 4) ||
                          (mimeCopy && strstr(mimeCopy, "video"));
            if (cur && stageCopy && sz > 0 && sz <= 167772160LL &&
                isVideo && (!status || (status >= 200 && status < 300))) {
                char dir0[MAX_PATH], path[MAX_PATH];
                dbConvDir(dir0, sizeof(dir0)); dbMkdirs(dir0);
                snprintf(path, sizeof(path),
                         "%s/preview-video-%d-%d.mp4", dir0, msg, att);
                unlink(path);
                if (rename(stageCopy, path) == 0 ||
                    (copyFileBytes(stageCopy, path) > 0 &&
                     dbFileSize(path) == sz)) {
                    crumbLog("video.stream 原生取流落缓存本地播 bytes=%lld ai.db94", sz);
                    dbPlayVideoSource(path, nameCopy, msg, att, 1, NULL);
                    goto fbFree;
                }
                unlink(path);
            }
            if (cur && stageCopy && sz > 0 && !isVideo && mimeCopy &&
                strstr(mimeCopy, "image") && g_pvFbReparse < 2) {
                /* ai.db96 视频jpeg根治:取到image/jpeg说明附件URL是封面图
                   不是视频直链,回页面按封面身份匹配video元素重找真源,
                   不再弹窗死等让用户点下载
                   ai.db97 重解析最多两次,避免封面<->真源来回打转 */
                g_pvFbReparse++;
                crumbLog("video.stream 取到封面图重解析真源 mime=%s try=%d ai.db97",
                         mimeCopy, g_pvFbReparse);
                dbPlayVideoStreamEx(msg, att, 0, 1);
                goto fbFree;
            }
            if (cur) {
                char t[360];
                if (status && (status < 200 || status >= 300))
                    snprintf(t, sizeof(t),
                             "视频源回 HTTP %ld，流式和取流都没打开，可点预览内「下载」。", status);
                else if (stageCopy && sz > 0 && !isVideo &&
                         mimeCopy && strstr(mimeCopy, "image"))
                    snprintf(t, sizeof(t),
                             "这条附件存的是封面图，视频真源还在加载："
                             "把视频卡滚进屏幕等几秒再点一次，"
                             "或点「下载」先保存（%s）。",
                             mimeCopy ? mimeCopy : "");
                else if (stageCopy && sz > 0 && !isVideo)
                    snprintf(t, sizeof(t),
                             "取到的不是视频内容（%s），可点预览内「下载」。", mimeCopy ? mimeCopy : "");
                else
                    snprintf(t, sizeof(t), "取视频失败%s%s，可点预览内「下载」。",
                             errCopy && errCopy[0] ? "：" : "",
                             errCopy ? errCopy : "");
                if (g_dbVideoTimeLab)
                    v1(g_dbVideoTimeLab, "setText:", ns("播放失败"));
                showNotice("视频播放失败", t, 2);
                crumbLog("video.stream 原生取流失败 status=%ld bytes=%lld video=%d ai.db94",
                         status, sz, isVideo);
            }
        fbFree:
            if (stageCopy) unlink(stageCopy);
            free(stageCopy); free(errCopy); free(mimeCopy);
            free(urlCopy); free(nameCopy); free(ckCopy);
        };
        if (mq) ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                    mq, S("addOperationWithBlock:"), _Block_copy(fin));
        else fin();
    };
    id_t task = ((id_t (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        sess, S("downloadTaskWithRequest:completionHandler:"), req,
        _Block_copy(done));
    if (!task) {
        showNotice("视频播放失败", "取流任务建不出来，可点预览内「下载」。", 2);
        v0(ownSess, "release");
        free(urlCopy); free(nameCopy); free(ckCopy);
        return;
    }
    ownTask = task; v0(ownTask, "retain");   /* 回调自己那份 */
    if (g_pvFbTask) v0(g_pvFbTask, "release");
    if (g_pvFbSess) v0(g_pvFbSess, "release");
    g_pvFbTask = task; v0(task, "retain");
    g_pvFbSess = sess; v0(sess, "retain");
    v0(task, "resume");
}
static void dbVideoTick(id_t slider) {
    slider = g_dbVideoSlider;   /* attpreview.unify tick不占slider tag,拖动seek不被覆盖 */
    if (!g_dbVideoPlayer || !g_dbPreview) return;
    id_t item = m0(g_dbVideoPlayer, "currentItem");
    long st = item && respondsTo(item, "status")
        ? (long)((long (*)(id_t, SEL_T))objc_msgSend)(item, S("status")) : 0;
    double dur0 = dbVideoDurSec(), cur0 = dbVideoCurSec();
    if (st != g_pvFbLastSt) {   /* ai.db94 状态变化全进面包屑,下次日志定案 */
        g_pvFbLastSt = st;
        crumbLog("video.stream 状态 st=%ld dur=%.1f cur=%.1f ai.db94",
                 st, dur0, cur0);
    }
    if (st == 2) {   /* AVPlayerItemStatusFailed */
        id_t perr = item && respondsTo(item, "error") ? m0(item, "error") : NULL;
        long pec = perr && respondsTo(perr, "code") ? (long)mLL(perr, "code") : 0;
        const char *ped = perr && respondsTo(perr, "domain")
                        ? utf8(m0(perr, "domain")) : "";
        crumbLog("video.stream 播放失败 code=%ld domain=%s ai.db94",
                 pec, ped ? ped : "");
        if (g_pvFbUrl && !g_pvFbTried) {
            dbVideoFallbackFetch("item-failed");   /* ai.db94 自动原生取流 */
            return;
        }
        if (g_dbVideoTimeLab)
            v1(g_dbVideoTimeLab, "setText:", ns("播放失败"));
        showNotice("视频播放失败",
                   "链接可能需登录或已过期，可点预览内「下载」。", 2);
        return;
    }
    /* ai.db94 卡住兜底:8秒还没播起来(时长0/一直waiting)自动原生取流,
       不再空白0:00干等;取流完成本地播,tick由新播放重启 */
    if (g_pvFbUrl && !g_pvFbTried && g_dbVideoPlaying &&
        g_pvFbStartAt > 0 && dbNow() - g_pvFbStartAt > 8.0 && cur0 < 0.1) {
        /* ai.db94 用户主动暂停不触发兜底,不抢播放 */
        long tcs = respondsTo(g_dbVideoPlayer, "timeControlStatus")
            ? (long)((long (*)(id_t, SEL_T))objc_msgSend)(
                  g_dbVideoPlayer, S("timeControlStatus")) : -1;
        if (tcs != 2) {
            crumbLog("video.stream 卡住8秒 tcs=%ld dur=%.1f ai.db94", tcs, dur0);
            dbVideoFallbackFetch("stall-8s");
            return;
        }
    }
    /* ai.videoprev 流式/本地/blob统一:真实尺寸一到,容器框贴合比例重排 */
    if (!g_pvVideoFitted && item && respondsTo(item, "presentationSize")) {
        CGSize_t ps = ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(item, S("presentationSize"));
        if (ps.w > 0 && ps.h > 0 && g_pvVideoContent) {
            g_pvVideoFitted = 1;
            dbPreviewLayoutForMedia(ps.w, ps.h, 40.0);
            double mw = g_pvMediaW, mh = g_pvMediaH;
            /* ai.db101 视频层/控件与卡同事务同曲线缩放:旧版卡动画
               0.26而视频层瞬跳,边缘重影闪屏 */
            id_t txn = K("CATransaction");
            if (txn) { v0(txn, "begin");
                       mD(txn, "setAnimationDuration:", CE_ANIM_OPEN);
                       id_t tf = ceEaseCurve(1);
                       if (tf && respondsTo(txn, "setAnimationTimingFunction:"))
                           v1(txn, "setAnimationTimingFunction:", tf); }
            vR(g_pvVideoContent, "setFrame:", RECT(0, 0, mw, mh + 40.0));
            if (g_pvVideoLayer)
                ((void (*)(id_t, SEL_T, CGRect_t))objc_msgSend)(
                    g_pvVideoLayer, S("setFrame:"), RECT(0, 0, mw, mh));
            if (g_dbVideoSlider) vR(g_dbVideoSlider, "setFrame:",
                                    RECT(4, mh + 6.0, mw - 8, 28));
            if (g_dbVideoTimeLab) vR(g_dbVideoTimeLab, "setFrame:",
                                     RECT(mw - 150, mh - 20.0, 142, 20));
            if (txn) v0(txn, "commit");
        }
    }
    double dur = dbVideoDurSec(), cur = dbVideoCurSec();
    if (dur > 0 && cur >= dur - 0.05 && g_dbVideoPlaying) {
        g_dbVideoPlaying = 0;
        if (g_dbVideoBtn)
            mCN(g_dbVideoBtn, "setTitle:forState:", ns("播放"), 0);
    }
    if (g_pvVideoPoster && cur > 0.05) {   /* ai.db101 播起来摘封面 */
        v0(g_pvVideoPoster, "removeFromSuperview");
        g_pvVideoPoster = NULL;
    }
    if (slider && dur > 0 && respondsTo(slider, "isTracking") &&
        !((signed char (*)(id_t, SEL_T))objc_msgSend)(slider, S("isTracking")))
        vFloat(slider, "setValue:", (float)(cur / dur));
    if (g_dbVideoTimeLab) {
        char tx[64];
        snprintf(tx, sizeof(tx), "%d:%02d / %d:%02d",
                 (int)cur / 60, (int)cur % 60, (int)dur / 60, (int)dur % 60);
        v1(g_dbVideoTimeLab, "setText:", ns(tx));
    }
    dbLater("doMuse:", g_pvHost, 0.5);
}
static void dbVideoFullscreen(void) {
    if (!g_dbVideoPlayer) return;
    dlopen("/System/Library/Frameworks/AVKit.framework/AVKit", RTLD_NOW_LAZY);
    id_t vcCls = K("AVPlayerViewController");
    id_t root = dbRootVC();
    if (!vcCls || !root) { dbNote("全屏播放器不可用"); return; }
    id_t vc = m0(m0(vcCls, "alloc"), "init");
    if (!vc) return;
    v1(vc, "setPlayer:", g_dbVideoPlayer);
    if (respondsTo(vc, "setShowsPlaybackControls:"))
        vBool(vc, "setShowsPlaybackControls:", 1);
    ((void (*)(id_t, SEL_T, id_t, signed char, void *))objc_msgSend)(
        root, S("presentViewController:animated:completion:"), vc, 1, NULL);
    ceAudioPlaybackSpeaker("video-fullscreen"); /* ai.db118 全屏视频走扬声器 */
    v0(g_dbVideoPlayer, "play");
    g_dbVideoPlaying = 1;
    if (g_dbVideoBtn) mCN(g_dbVideoBtn, "setTitle:forState:", ns("暂停"), 0);
}
/* ai.db96 视频jpeg根因:豆包视频卡附件URL常是封面图(poster作身份),
   CDN封面路径不带.jpg后缀(~tplv-...-image/cover/thumb),旧版只拦
   图片后缀,封面被当视频直链喂播放器,取流回image/jpeg弹窗失败。
   修:明确视频后缀才直连;封面特征一律回页面匹配video真源。 */
static void dbPlayVideoSource(const char *src, const char *name,
                              int msgIdx, int attIdx, int isLocal,
                              const char *cookieHdr) {
    /* build444 同源重复点:预览已开且同源只提层续播,不拆播放器
       重开(旧版连点 st=0/1 反复重启闪烁)。关预览后 g_dbPreview
       置空,下次点正常重开。 */
    if (src && src[0] && g_pvCurSrc444 && !strcmp(g_pvCurSrc444, src) &&
        g_dbPreview && g_dbVideoPlayer &&
        m0(g_dbPreview, "superview") && m0(g_dbPreview, "window")) {
        vBool(g_dbPreview, "setHidden:", 0);
        mD(g_dbPreview, "setAlpha:", 1.0);
        v1(m0(g_dbPreview, "superview"), "bringSubviewToFront:", g_dbPreview);
        if (!g_dbVideoPlaying) { v0(g_dbVideoPlayer, "play"); g_dbVideoPlaying = 1; }
        crumbLog("video.prev444 同源重复点只提层不重开");
        return;
    }
    free(g_pvCurSrc444);
    g_pvCurSrc444 = src && src[0] ? dbDup(src) : NULL;
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",
           RTLD_NOW_LAZY);   /* ai.db94 播放器类先确保加载,不靠别处碰运气 */
    id_t avCls = K("AVPlayer");
    id_t layerCls = K("AVPlayerLayer");
    if (!avCls || !layerCls) {
        showNotice("播放不了", "系统播放器组件不可用。", 2);
        return;
    }
    g_dbPreviewMsg = msgIdx; g_dbPreviewAtt = attIdx;
    g_pvGen++;
    g_dbVideoPreviewLock = 1; /* build221 视频预览打开/加载中即边缘门 */
    /* attpreview.unify 视频进同一容器同一host,流式口径不变 */
    g_pvLayoutInstant = !dbPreviewEnsure(name && name[0] ? name : "视频");
    g_pvVideoFitted = 0;
    dbPreviewLayoutForMedia(16, 9, 40.0);   /* ai.videoprev 先16:9容器,真实尺寸到后贴合 */
    double hostW = g_pvMediaW, hostH = g_pvMediaH + 40.0;
    id_t url = isLocal ? m1(K("NSURL"), "fileURLWithPath:", ns(src))
                       : m1(K("NSURL"), "URLWithString:", ns(src));
    /* ai.db94 兜底状态:本地播清掉防循环,http记下供失败/卡住原生取流 */
    free(g_pvFbUrl); g_pvFbUrl = NULL;
    free(g_pvFbName); g_pvFbName = NULL;
    free(g_pvFbCookie); g_pvFbCookie = NULL;
    g_pvFbMsg = msgIdx; g_pvFbAtt = attIdx; g_pvFbGen = g_pvGen;
    g_pvFbStartAt = dbNow(); g_pvFbLastSt = -9;
    g_pvFbReparse = 0; /* ai.db97 每次开播重置重解析计数 */
    g_pvFbTried = isLocal ? 1 : 0;
    if (!isLocal && src && src[0]) {
        g_pvFbUrl = dbDup(src);
        g_pvFbName = dbDup(name ? name : "视频");
        if (cookieHdr && cookieHdr[0]) g_pvFbCookie = dbDup(cookieHdr);
    }
    id_t player = NULL;
    if (url && !isLocal && K("AVURLAsset") && K("AVPlayerItem")) {
        /* ai.db94 流式头补齐:Referer(当前AI站)+桌面UA防CDN防盗链403,
           Cookie同站才有;此前只带Cookie豆包视频恒空白 */
        id_t hdrs = m0(m0(K("NSMutableDictionary"), "alloc"), "init");
        if (hdrs) {
            m2(hdrs, "setObject:forKey:", ns(dbVideoReferer()), ns("Referer"));
            m2(hdrs, "setObject:forKey:", ns(DB_VIDEO_UA), ns("User-Agent"));
            m2(hdrs, "setObject:forKey:", ns("*/*"), ns("Accept"));
            if (cookieHdr && cookieHdr[0])
                m2(hdrs, "setObject:forKey:", ns(cookieHdr), ns("Cookie"));
        }
        id_t opts = hdrs ? m2(K("NSDictionary"),
            "dictionaryWithObject:forKey:", hdrs,
            ns("AVURLAssetHTTPHeaderFieldsKey")) : NULL;
        id_t asset = opts ? m2(K("AVURLAsset"), "URLAssetWithURL:options:",
                               url, opts) : NULL;
        id_t item = asset ? m1(K("AVPlayerItem"),
                               "playerItemWithAsset:", asset) : NULL;
        if (item && respondsTo(avCls, "playerWithPlayerItem:"))
            player = m1(avCls, "playerWithPlayerItem:", item);
        if (hdrs) v0(hdrs, "release");
    }
    if (!player && url) player = m1(avCls, "playerWithURL:", url);
    if (!player) {
        showNotice("播放不了", isLocal ? "视频文件打不开。"
                                       : "视频链接打不开，可点下载保存。", 2);
        return;
    }
    if (g_dbVideoPlayer) { v0(g_dbVideoPlayer, "pause"); v0(g_dbVideoPlayer, "release"); }
    g_dbVideoPlayer = player; v0(player, "retain");
    id_t content = initFrame(C("UIView"), RECT(0, 0, hostW, hostH));
    /* ai.db101 视频区不透明底:旧版全透明,缓冲/切源时透出聊天底=
       叠印重影;底只在视频框内,圆角上下对齐host14 */
    v1(content, "setBackgroundColor:", tinted(m0(K("UIColor"), "blackColor"), 0.92));
    vBool(content, "setOpaque:", 1);
    dbRound(content, 14.0);
    mLong(content, "setTag:", 2323);
    g_pvVideoContent = content;
    /* ai.db101 视频封面预览:本地真帧封面垫在播放层下,缓冲期显封面
       不黑屏不透底;tick播起来后摘掉 */
    g_pvVideoPoster = NULL;
    if (!isLocal && src && src[0]) {
        char vfc[MAX_PATH];
        dbVideoFramePath(src, vfc, sizeof(vfc));
        if (access(vfc, F_OK) == 0) {
            id_t cov = m1(K("UIImage"), "imageWithContentsOfFile:", ns(vfc));
            if (cov) {
                id_t piv = initFrame(C("UIImageView"),
                                     RECT(0, 0, hostW, hostH - 40));
                v1Long(piv, "setContentMode:", 2);
                vBool(piv, "setClipsToBounds:", 1);
                dbRound(piv, 14.0);
                v1(piv, "setImage:", cov);
                vBool(piv, "setUserInteractionEnabled:", 0);
                v1(content, "addSubview:", piv);
                g_pvVideoPoster = piv;
            }
        }
    }
    id_t layer = m1(layerCls, "playerLayerWithPlayer:", player);
    g_pvVideoLayer = layer;
    if (layer) {
        ((void (*)(id_t, SEL_T, CGRect_t))objc_msgSend)(
            layer, S("setFrame:"), RECT(0, 0, hostW, hostH - 40));
        if (respondsTo(layer, "setVideoGravity:"))
            v1(layer, "setVideoGravity:", ns("AVLayerVideoGravityResizeAspect"));
        if (respondsTo(layer, "setBackgroundColor:"))
            v1(layer, "setBackgroundColor:",
               m0(m0(K("UIColor"), "blackColor"), "CGColor")); /* ai.db101 不透底防叠印 */
        mD(layer, "setCornerRadius:", 14.0);
        if (respondsTo(layer, "setCornerCurve:"))
            v1(layer, "setCornerCurve:", ns("continuous"));
        vBool(layer, "setMasksToBounds:", 1);
        id_t hostLayer = m0(content, "layer");
        if (hostLayer) v1(hostLayer, "addSublayer:", layer);
    }
    g_dbVideoSlider = initFrame(C("UISlider"),
                                RECT(4, hostH - 34, hostW - 8, 28));   /* ai.p26 进度条占满,不再挤在一小块 */
    vFloat(g_dbVideoSlider, "setValue:", 0.0f);   /* ai.db94 进度从0起,不显假进度 */
    vFloat(g_dbVideoSlider, "setMinimumValue:", 0.0f);
    vFloat(g_dbVideoSlider, "setMaximumValue:", 1.0f);
    vBool(g_dbVideoSlider, "setContinuous:", 1);   /* ai.p26 拖到哪跳到哪 */
    v1(g_dbVideoSlider, "setMinimumTrackTintColor:", ceAccent());
    if (g_actionTarget)
        vTarget(g_dbVideoSlider, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doMuse:"), 4096UL | 64UL | 128UL);
    v1(content, "addSubview:", g_dbVideoSlider);
    g_dbVideoTimeLab = newLabel(content, hostW - 150, hostH - 60, 142, 20,
                                "0:00 / 0:00", 12, 0.10, ceMuted());   /* ai.p26 时间放进度条上方 */
    v1Long(g_dbVideoTimeLab, "setTextAlignment:", 2);
    dbPreviewSwap(content);
    if (g_pvCardW >= 352.0) {
        const char *bl[3] = { "暂停", "全屏", "下载" };
        const int bt[3] = { 2317, 2321, 2320 };
        dbPreviewSetActions(bl, bt, 3, 0);
    } else {   /* ai.p27 窄卡两钮,下载走长按菜单,不再被卡边切掉 */
        const char *bl[2] = { "暂停", "全屏" };
        const int bt[2] = { 2317, 2321 };
        dbPreviewSetActions(bl, bt, 2, 0);
    }
    dbPreviewNavRefresh();
    /* build213 sixai无组预解码,旧控件其余整段移植 */
    ceAudioPlaybackSpeaker("native-video"); /* ai.db118 视频预览走扬声器 */
    v0(player, "play");
    g_dbVideoPlaying = 1;
    mLong(g_dbVideoSlider, "setTag:", 2319);
    dbLater("doMuse:", g_pvHost, 0.5);
    { const char *hp = src ? strstr(src, "://") : NULL;
      char hb[160] = "";
      if (hp) { hp += 3; size_t hi2 = 0;
          while (hp[hi2] && hp[hi2] != '/' && hp[hi2] != ':' &&
                 hi2 < sizeof(hb) - 1) { hb[hi2] = hp[hi2]; hi2++; }
          hb[hi2] = 0; }
      /* ai.db94 日志只记host不记签名URL/query */
      crumbLog("video.stream 预览流式播放 local=%d msg=%d att=%d host=%s cookie=%d ai.db94",
               isLocal, msgIdx, attIdx, hb,
               cookieHdr && cookieHdr[0] ? 1 : 0); }
}
/* 视频预览:AVPlayer 原生播放（http 带 cookie 头/本地文件），封面垫底。
   blob: 无法原生取流，明示并交新核心在网页层播放（bridge playMsg）。 */
static void dbPlayVideoUrl(const char *url, const char *name, const char *posterPath) {
    (void)posterPath;
    /* build213 用户令:旧控件整段移植,视频一律走 dbPlayVideoSource
       (标题/红X/视频区/进度条时间/上一张下一张/暂停全屏下载) */
    if (url && !strncmp(url, "blob:", 5)) {
        dbVideoStop(); g_pvGen++;
        g_dbVideoPreviewLock = 1; /* build221 blob视频预览同边缘门 */
        dbPreviewEnsure(name && name[0] ? name : "视频");
        dbPreviewLayoutForMedia(16, 9, 40.0);
        id_t box = initFrame(C("UIView"), RECT(0, 0, g_pvMediaW, g_pvMediaH + 40.0));
        mLong(box, "setTag:", 2323);
        v1(box, "setBackgroundColor:", m0(K("UIColor"), "blackColor"));
        id_t hint = newLabel(box, 16, g_pvMediaH / 2.0 - 30, g_pvMediaW - 32, 60,
            "blob 视频无法原生取流\n已交网页层播放，可点「网页版」查看",
            13.5, 0.10, ceWhite());
        v1Long(hint, "setTextAlignment:", 1);
        dbPreviewSwap(box);
        const char *bl[2] = { "播放", "下载" };
        const int bt[2] = { 2317, 2320 };
        dbPreviewSetActions(bl, bt, 2, 0);
        dbPreviewNavRefresh();
        daCorePlayBlobCurrent();
        return;
    }
    if (!url || !url[0]) { showNotice("播放不了", "视频链接为空。", 2); return; }
    if (url[0] == '/') { dbPlayVideoSource(url, name, -1, g_pvGroupIdx, 1, NULL); return; }
    char hostBuf[256] = "";
    { const char *hp = strstr(url, "://"); hp = hp ? hp + 3 : url;
      size_t hi = 0;
      while (hp[hi] && hp[hi] != '/' && hp[hi] != ':' && hi < sizeof(hostBuf) - 1) {
          hostBuf[hi] = hp[hi]; hi++;
      }
      hostBuf[hi] = 0; }
    char *cookie = dbCookieHeaderCopyForHost(hostBuf, !strncmp(url, "https", 5));
    dbPlayVideoSource(url, name, -1, g_pvGroupIdx, 0, cookie);
    free(cookie);
}
static void dbPreviewPage(int dir) {
    int ni = g_pvGroupIdx + dir;
    if (ni < 0 || ni >= g_pvGroupN) return;
    g_pvGroupIdx = ni; g_pvDir = dir;
    const char *u = g_pvGroupUrl[ni];
    const char *nm = g_pvGroupName[ni];
    if (g_pvGroupKind[ni] == 3) dbPlayVideoUrl(u, nm, NULL);
    else if (u[0] == '/') dbShowImageFileGroup(u, -1, ni);
    else daCorePreviewRemoteImage(u, nm);
}
/* URL 下载通道:带 cookie、进度小字、落 Documents/muse-downloads
   （文件 App 可见）、完成走 dbDlFinishAsk（跳转/导入/相册/分享）。 */
static void dbDownloadUrl(const char *url, const char *name, int kind, int thenAction);

static void dbShowTextFile(const char *path, const char *name) {
    if (!path || access(path, F_OK) != 0) { /* 小文件/空文件不用fileOk的>100门 */
        showNotice("TXT 还没下载好", "先确认下载，下载完自动预览。", 2);
        return;
    }
    /* build296 预览根因:远程图片预览 daCorePreviewRemoteImage 走
       dbDownloadUrl(thenAction=3),下载完成两处 thenPreview 无条件
       dbShowTextFile,豆包生成图(名 image 无扩展)被当 TXT 打开显
       「文本编码无法识别」。预览按文件头分流,不按下载动作一刀切:
       图片魔数走图片预览(保留预览组翻页,不清 g_pvGroupN),
       视频魔数走视频预览,其余才 TXT。ftyp 只认 heic/avif 品牌为图,
       mp4/mov 品牌为视频,不误判。 */
    { FILE *fp296 = fopen(path, "rb");
      unsigned char b296[16] = {0};
      size_t n296 = fp296 ? fread(b296, 1, sizeof(b296), fp296) : 0;
      if (fp296) fclose(fp296);
      int isImg296 = 0, isVid296 = 0;
      if (n296 >= 4) {
          if ((b296[0] == 0x89 && b296[1] == 'P' && b296[2] == 'N' && b296[3] == 'G') ||
              (b296[0] == 0xFF && b296[1] == 0xD8) ||
              !memcmp(b296, "GIF8", 4) ||
              (n296 >= 12 && !memcmp(b296, "RIFF", 4) && !memcmp(b296 + 8, "WEBP", 4)) ||
              (b296[0] == 'B' && b296[1] == 'M') ||
              (b296[0] == 'I' && b296[1] == 'I' && b296[2] == 42 && b296[3] == 0) ||
              (b296[0] == 'M' && b296[1] == 'M' && b296[2] == 0 && b296[3] == 42))
              isImg296 = 1;
          else if (n296 >= 12 && !memcmp(b296 + 4, "ftyp", 4)) {
              const char *br296 = (const char *)b296 + 8;
              if (!memcmp(br296, "heic", 4) || !memcmp(br296, "heix", 4) ||
                  !memcmp(br296, "hevc", 4) || !memcmp(br296, "mif1", 4) ||
                  !memcmp(br296, "mif2", 4) || !memcmp(br296, "avif", 4) ||
                  !memcmp(br296, "avis", 4))
                  isImg296 = 1;
              else isVid296 = 1;
          } else if (b296[0] == 0x1A && b296[1] == 0x45 &&
                     b296[2] == 0xDF && b296[3] == 0xA3)
              isVid296 = 1; /* webm/mkv EBML */
      }
      if (isImg296) {
          crumbLog("build296 预览按文件头分流图片 name=%s group=%d/%d",
                   name ? name : "", g_pvGroupIdx, g_pvGroupN);
          dbShowImageFileGroup(path, -1, g_pvGroupIdx);
          return;
      }
      if (isVid296) {
          crumbLog("build296 预览按文件头分流视频 name=%s", name ? name : "");
          dbPlayVideoUrl(path, name, NULL);
          return;
      } }
    dismissKeyboard();
    g_dbVideoPreviewLock = 0; /* build221 TXT预览非视频解除边缘门 */
    snprintf(g_dbPreviewPath, sizeof(g_dbPreviewPath), "%s", path);
    g_pvGroupN = 0; g_pvGroupIdx = 0;
    if (g_dbPreview) { fadeMaskOut(g_dbPreview); g_dbPreview = NULL; }
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    double cardW = ctlCardW(), cardX = CTL_CARD_X;
    double cardH = ctlBodyH();
    double quickTop = H - 108.0 - 42.0;
    if (g_dbQuickBar && m0(g_dbQuickBar, "window")) {
        CGRect_t qf = frameOf(g_dbQuickBar);
        CGRect_t qr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_dbQuickBar, S("convertRect:toView:"),
            RECT(0, 0, qf.size.w, qf.size.h), m0(g_dbQuickBar, "window"));
        if (qr.size.h > 0) quickTop = qr.origin.y;
        if (g_dbKbH > 0) quickTop += g_dbKbH - 108.0;
    }
    double cardY = quickTop - CTL_GAP_H - cardH;
    { double pvTop, pvBot; dbPreviewBounds(H, &pvTop, &pvBot); /* preview.geo */
      if (cardY < pvTop) { cardH = quickTop - CTL_GAP_H - pvTop; cardY = pvTop; } }
    (void)W;
    id_t panel = dbModalMaskClear(2311);
    if (!panel) return;
    g_dbPreview = panel;
    id_t card = ctlGlassCard(panel, cardX, cardY, cardW, cardH);
    if (!card) { fadeMaskOut(panel); g_dbPreview = NULL; return; }
    const char *bn = name && name[0] ? name : strrchr(path, '/');
    if (bn != name) bn = bn ? bn + 1 : "文本";
    id_t title = newLabel(card, 20, 14, cardW - 76, 28, bn, 16, 0.30, ceInk());
    if (title) v1Long(title, "setLineBreakMode:", 5);
    id_t close = btnGhost("❌", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    v1(close, "setAccessibilityLabel:", ns("关闭 TXT 预览"));
    newTap(close, "doMuse:", 2311);
    v1(card, "addSubview:", close);
    long long fsz = dbFileSize(path);
    char sub[96];
    snprintf(sub, sizeof(sub), "TXT 预览 · %lld 字节%s", fsz,
             fsz > 512 * 1024 ? " · 仅显示前 512KB" : "");
    newLabel(card, 20, 44, cardW - 40, 18, sub, 12, 0.10, ceMuted());
    char *buf = (char *)malloc(512 * 1024 + 1);
    int nb = buf ? readFileBytes(path, buf, 512 * 1024) : -1;
    if (nb > 8 && fsz > 512 * 1024) nb -= 8; /* 截断边界回退防多字节切坏 */
    char *decoded = (buf && nb > 0) ? impDecodeNames(buf, nb) : NULL;
    const char *body = fsz == 0 ? "（空文件）"
                       : decoded ? decoded : "（文本编码无法识别或内容像二进制）";
    if (decoded && !strncmp(decoded, "\xEF\xBB\xBF", 3)) body = decoded + 3;
    id_t tv = initFrame(C("UITextView"), RECT(12, 68, cardW - 24, cardH - 130));
    v1(tv, "setText:", ns(body));
    free(decoded); free(buf);
    v1(tv, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.5, 0.06));
    v1(tv, "setTextColor:", ceInk());
    v1(tv, "setTintColor:", ceAccent());
    v1(tv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(tv, "setEditable:", 0);
    vBool(tv, "setSelectable:", 1);
    vBool(tv, "setShowsHorizontalScrollIndicator:", 0);
    v1(card, "addSubview:", tv);
    /* 移植禁区:文本预览按钮保留 sixai 单颗全宽下载钮几何;
       tag 改走 36 新下载分发 2320(2318 在新核心为分享) */
    id_t dl = btnPrimary("下载", RECT(14, cardH - 50, cardW - 28, CE_BTN_H), CE_BTN_FS);
    v1(dl, "setAccessibilityLabel:", ns("下载这个 TXT 文件"));
    newTap(dl, "doMuse:", 2320);
    v1(card, "addSubview:", dl);
    presentModal(panel, card, NULL);
    dbPreviewAvatarShield(1);   /* avatar.shield TXT预览同屏蔽 */
    crumbLog("ai.txtpreview TXT预览展开 同快捷栏面板背景大小 card=%.0fx%.0f y=%.0f bytes=%lld",
             cardW, cardH, cardY, fsz);
}
static void dbClosePreview(void) {
    g_dbVideoPreviewLock = 0; /* build221 关闭视频恢复全屏横滑 */
    g_pvGen++; g_pvDir = 0;
    dbVideoStop();
    if (g_pvVideoLayer) {
        vBool(g_pvVideoLayer, "setHidden:", 1);
        v0(g_pvVideoLayer, "removeFromSuperlayer");
        g_pvVideoLayer = NULL;
    }
    g_pvVideoContent = NULL; g_pvVideoPoster = NULL;
    g_pvCard = NULL; g_pvTitle = NULL; g_pvHost = NULL; g_pvAct = NULL;
    g_pvPrevB = NULL; g_pvNextB = NULL; g_pvCount = NULL;
    g_pvCloseB = NULL; g_dbVideoBtn = NULL;
    dbPreviewAvatarShield(0);
    if (g_dbPreview) {
        id_t subs = m0(g_dbPreview, "subviews");
        id_t card = (subs && countOf(subs) > 1) ? atIndex(subs, countOf(subs) - 1) : NULL;
        dismissModal(g_dbPreview, card, NULL);
        g_dbPreview = NULL;
    }
}

static int dbImageFormatForFile(const char *path, const char **extOut, int *wOut) {
    (void)wOut;
    FILE *fp = path ? fopen(path, "rb") : NULL;
    if (!fp) return 0;
    unsigned char b[16] = {0};
    size_t n = fread(b, 1, sizeof(b), fp);
    fclose(fp);
    if (n < 4) return 0;
    const char *ext = NULL;
    if (b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') ext = "png";
    else if (b[0] == 0xFF && b[1] == 0xD8) ext = "jpg";
    else if (!memcmp(b, "GIF8", 4)) ext = "gif";
    else if (!memcmp(b, "RIFF", 4) && n >= 12 && !memcmp(b + 8, "WEBP", 4)) ext = "webp";
    else if (b[0] == 'B' && b[1] == 'M') ext = "bmp";
    else if (n >= 12 && !memcmp(b + 4, "ftyp", 4)) ext = "heic";
    if (!ext) return 0;
    if (extOut) *extOut = ext;
    return 1;
}
static void dbZipImportFlow(const char *path, const char *name);
/* ---------- 附件动作/下载/导入分类 ---------- */
/* 保存相册失败并入(2026-12-25):旧版没先请求添加权限就performChanges、
   图片经UIImage重编码入册易被拒、失败原因被吞只剩一句检查权限。
   改:先requestAuthorizationForAccessLevel:addOnly,原文件URL入册保原格式,
   图片失败自动走 PhotoKit 兜底,错误码原文显示+记日志。 */
extern id_t UIImageJPEGRepresentation(id_t img, double quality);
static void onDbSavedToAlbum(id_t self, SEL_T cmd, id_t image, id_t error, void *ctx) {
    (void)self; (void)cmd; (void)image; (void)ctx;
    if (error) {
        const char *d = respondsTo(error, "localizedDescription")
                      ? utf8(m0(error, "localizedDescription")) : "";
        long code = respondsTo(error, "code") ? (long)mLL(error, "code") : 0;
        char msg[420];
        snprintf(msg, sizeof(msg), "没能存进相册（%ld %s）。请在系统设置里允许本应用添加照片后再试。",
                 code, d && d[0] ? d : "未知错误");
        appLog("保存相册兜底失败 code=%ld", code);
        showNotice("保存失败", msg, 0);
    } else dbNote("已保存到相册");
}
static void dbAlbumMainNote(const char *text) {
    char *tc = dbDup(text ? text : "");
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    void (^note)(void) = ^(void) { dbNote(tc); free(tc); };
    if (mq) ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                mq, S("addOperationWithBlock:"), _Block_copy(note));
    else { dbNote(tc); free(tc); }
}
static void dbAlbumAuthThen(void (^go)(void)) {
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t phCls = K("PHPhotoLibrary");
    if (!phCls) { showNotice("保存失败", "相册组件不可用。", 0); return; }
    void (^goCopy)(void) = (void (^)(void))_Block_copy(go);
    void (^handler)(long) = ^(long status) {
        /* PHAuthorizationStatus: 3已授权 4有限(可添加) 其余拒绝/受限 */
        if (status == 3 || status == 4) { goCopy(); return; }
        appLog("保存相册权限未授予 status=%ld", status);
        dbAlbumMainNote("保存到相册失败：相册添加权限未授予，请到系统设置允许后重试");
    };
    if (respondsTo(phCls, "requestAuthorizationForAccessLevel:handler:"))
        ((void (*)(id_t, SEL_T, long, void *))objc_msgSend)(
            phCls, S("requestAuthorizationForAccessLevel:handler:"),
            1L /* PHAccessLevelAddOnly=1,ReadWrite=2 */, _Block_copy(handler));
    else if (respondsTo(phCls, "requestAuthorization:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            phCls, S("requestAuthorization:"), _Block_copy(handler));
    else goCopy();
}
static void dbSaveImageToAlbum(const char *path) {
    if (!path || !fileOk(path)) { showNotice("保存失败", "图片读不出来。", 0); return; }
    /* 真机定案:预览缓存名 hash.img,原文件URL以 .img 交 PhotoKit 必被拒
       invalidResource(3302),兜底 UIImageWrite 同样 -1。先按文件头纠正
       扩展名拷临时文件入册;未知格式解码转 JPEG 再入册。 */
    const char *ext = NULL;
    int known = dbImageFormatForFile(path, &ext, NULL);
    char tmpPath[MAX_PATH] = {0};
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/muse-downloads", g_root);
    dbMkdirs(dir);
    if (known && ext && strcmp(ext, "bmp") && strcmp(ext, "webp")) { /* webp/avif/bmp转JPEG,PhotoKit不保证收 */
        static int albumSeq;
        snprintf(tmpPath, sizeof(tmpPath), "%s/.album-%d-%d.%s", dir,
                 (int)dbNow(), ++albumSeq, ext);
        if (copyFileBytes(path, tmpPath) <= 0) tmpPath[0] = 0;
    }
    if (!tmpPath[0]) {
        id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(path));
        id_t data = img ? UIImageJPEGRepresentation(img, 0.95) : NULL;
        if (!data || lengthOf(data) == 0) {
            showNotice("保存失败", "图片格式相册不认，也转不了 JPEG。", 0);
            appLog("保存相册失败 格式未知且转码失败 size=%lld",
                   dbFileSize(path));
            return;
        }
        static int albumSeq2;
        snprintf(tmpPath, sizeof(tmpPath), "%s/.album-%d-%d.jpg", dir,
                 (int)dbNow(), ++albumSeq2);
        m2(data, "writeToFile:atomically:", ns(tmpPath), (id_t)1);
        if (!fileOk(tmpPath)) {
            showNotice("保存失败", "转码后的图片写不出来。", 0);
            return;
        }
    }
    appLog("保存相册准备 ext=%s size=%lld", ext ? ext : "jpeg转码",
           dbFileSize(tmpPath));
    char *pc = dbDup(tmpPath);
    dbAlbumAuthThen(^(void) {
        id_t reqCls = K("PHAssetChangeRequest");
        id_t lib = m0(K("PHPhotoLibrary"), "sharedPhotoLibrary");
        if (!reqCls || !lib || !respondsTo(lib, "performChanges:completionHandler:")) {
            unlink(pc); free(pc);
            dbAlbumMainNote("保存到相册失败：相册组件不可用");
            return;
        }
        void (^change)(void) = ^(void) {
            id_t u = m1(K("NSURL"), "fileURLWithPath:", ns(pc));
            if (u && respondsTo(reqCls, "creationRequestForAssetFromImageAtFileURL:"))
                m1(reqCls, "creationRequestForAssetFromImageAtFileURL:", u);
        };
        void (^done)(int, id_t) = ^(int ok, id_t err) {
            if (ok) {
                unlink(pc); free(pc);
                dbAlbumMainNote("已保存到相册");
                return;
            }
            long code = err && respondsTo(err, "code") ? (long)mLL(err, "code") : 0;
            const char *dom = err && respondsTo(err, "domain")
                            ? utf8(m0(err, "domain")) : "";
            const char *d = err && respondsTo(err, "localizedDescription")
                          ? utf8(m0(err, "localizedDescription")) : "";
            appLog("保存相册纠正扩展名后仍失败 domain=%s code=%ld desc=%s,转JPEG兜底",
                   dom ? dom : "", code, d ? d : "");
            id_t mq = m0(K("NSOperationQueue"), "mainQueue");
            void (^fb)(void) = ^(void) {
                id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(pc));
                id_t data = img ? UIImageJPEGRepresentation(img, 0.95) : NULL;
                unlink(pc); free(pc);
                if (!data || lengthOf(data) == 0) {
                    dbNote("保存到相册失败：图片转不了 JPEG");
                    return;
                }
                char jp[MAX_PATH];
                static int albumSeq3;
                snprintf(jp, sizeof(jp),
                         "%s/Documents/muse-downloads/.album-%d-%d.jpg",
                         g_root, (int)dbNow(), ++albumSeq3);
                m2(data, "writeToFile:atomically:", ns(jp), (id_t)1);
                char *jc = dbDup(jp);
                void (^ch2)(void) = ^(void) {
                    id_t u = m1(K("NSURL"), "fileURLWithPath:", ns(jc));
                    if (u) m1(reqCls,
                        "creationRequestForAssetFromImageAtFileURL:", u);
                };
                void (^done2)(int, id_t) = ^(int ok2, id_t err2) {
                    unlink(jc); free(jc);
                    if (ok2) { dbAlbumMainNote("已保存到相册"); return; }
                    long c2 = err2 && respondsTo(err2, "code")
                            ? (long)mLL(err2, "code") : 0;
                    const char *d2 = err2 && respondsTo(err2,
                        "localizedDescription")
                        ? utf8(m0(err2, "localizedDescription")) : "";
                    char msg[460];
                    snprintf(msg, sizeof(msg),
                             "保存到相册失败（%ld %s），请在系统设置允许添加照片后重试",
                             c2, d2 && d2[0] ? d2 : "未知错误");
                    appLog("保存相册JPEG兜底失败 code=%ld desc=%s",
                           c2, d2 ? d2 : "");
                    dbAlbumMainNote(msg);
                };
                ((void (*)(id_t, SEL_T, void *, void *))objc_msgSend)(
                    lib, S("performChanges:completionHandler:"),
                    _Block_copy(ch2), _Block_copy(done2));
            };
            if (mq) ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                        mq, S("addOperationWithBlock:"), _Block_copy(fb));
            else fb();
        };
        ((void (*)(id_t, SEL_T, void *, void *))objc_msgSend)(
            lib, S("performChanges:completionHandler:"),
            _Block_copy(change), _Block_copy(done));
    });
}
static void dbSaveVideoToAlbum(const char *path) {
    if (!path || !fileOk(path)) {
        showNotice("保存失败", "视频读不出来。", 0);
        return;
    }
    /* 内容嗅探:封面图冒充视频(名 .mp4 实为 jpeg/png)转图片入册;
       webm/mkv 相册不收明示;ftyp 品牌纠扩展名拷临时件入册,
       扩展名不对 PhotoKit 必拒(同图片纠 .img 口径)。 */
    {
        FILE *vfp = fopen(path, "rb");
        unsigned char vb[16] = {0};
        size_t vn = vfp ? fread(vb, 1, sizeof(vb), vfp) : 0;
        if (vfp) fclose(vfp);
        int isImgV = vn >= 4 &&
            ((vb[0] == 0x89 && vb[1] == 'P' && vb[2] == 'N' && vb[3] == 'G') ||
             (vb[0] == 0xFF && vb[1] == 0xD8) || !memcmp(vb, "GIF8", 4) ||
             (vn >= 12 && !memcmp(vb, "RIFF", 4) &&
              !memcmp(vb + 8, "WEBP", 4)));
        if (isImgV) {
            dbNote("下到的是封面图不是视频，已按图片保存到相册");
            dbSaveImageToAlbum(path);
            return;
        }
        if (vn >= 4 && vb[0] == 0x1A && vb[1] == 0x45 &&
            vb[2] == 0xDF && vb[3] == 0xA3) {
            showNotice("保存失败",
                       "这个视频是 webm/mkv 格式，相册不收；"
                       "文件已保存在下载目录，可在下载管理里查看。", 0);
            return;
        }
        if (vn >= 12 && !memcmp(vb + 4, "ftyp", 4)) {
            const char *brand = (const char *)vb + 8;
            const char *vext = !memcmp(brand, "qt  ", 4) ? "mov"
                : (!memcmp(brand, "M4V", 3) || !memcmp(brand, "m4v", 3))
                    ? "m4v" : "mp4";
            if (!extIs(path, vext)) {
                char vdir[MAX_PATH], vtmp[MAX_PATH];
                snprintf(vdir, sizeof(vdir),
                         "%s/Documents/muse-downloads", g_root);
                dbMkdirs(vdir);
                static int valbumSeq;
                snprintf(vtmp, sizeof(vtmp), "%s/.album-v-%d-%d.%s",
                         vdir, (int)dbNow(), ++valbumSeq, vext);
                if (copyFileBytes(path, vtmp) > 0 &&
                    dbFileSize(vtmp) == dbFileSize(path)) {
                    char *pc0 = dbDup(vtmp);
                    dbAlbumAuthThen(^(void) {
                        id_t reqCls = K("PHAssetChangeRequest");
                        id_t lib = m0(K("PHPhotoLibrary"),
                                      "sharedPhotoLibrary");
                        if (!reqCls || !lib ||
                            !respondsTo(lib,
                                "performChanges:completionHandler:")) {
                            unlink(pc0); free(pc0);
                            dbAlbumMainNote("保存到相册失败：相册组件不可用");
                            return;
                        }
                        void (^change)(void) = ^(void) {
                            id_t u = m1(K("NSURL"), "fileURLWithPath:",
                                        ns(pc0));
                            if (u) m1(reqCls,
                                "creationRequestForAssetFromVideoAtFileURL:",
                                u);
                        };
                        void (^done)(int, id_t) = ^(int ok, id_t err) {
                            unlink(pc0); free(pc0);
                            if (ok) {
                                dbAlbumMainNote("已保存到相册");
                                return;
                            }
                            const char *d = err &&
                                respondsTo(err, "localizedDescription")
                                ? utf8(m0(err, "localizedDescription"))
                                : "";
                            long code = err && respondsTo(err, "code")
                                ? (long)mLL(err, "code") : 0;
                            char msg[420];
                            snprintf(msg, sizeof(msg),
                                     "保存到相册失败（%ld %s）", code,
                                     d && d[0] ? d
                                               : "视频格式可能不被相册支持");
                            dbAlbumMainNote(msg);
                        };
                        ((void (*)(id_t, SEL_T, void *, void *))objc_msgSend)(
                            lib, S("performChanges:completionHandler:"),
                            _Block_copy(change), _Block_copy(done));
                    });
                    return;
                }
                unlink(vtmp);
            }
        }
    }
    char *pc = dbDup(path);
    dbAlbumAuthThen(^(void) {
        id_t reqCls = K("PHAssetChangeRequest");
        id_t lib = m0(K("PHPhotoLibrary"), "sharedPhotoLibrary");
        if (!reqCls || !lib || !respondsTo(lib, "performChanges:completionHandler:")) {
            free(pc);
            dbAlbumMainNote("保存到相册失败：相册组件不可用");
            return;
        }
        void (^change)(void) = ^(void) {
            id_t u = m1(K("NSURL"), "fileURLWithPath:", ns(pc));
            if (u && respondsTo(reqCls, "creationRequestForAssetFromVideoAtFileURL:"))
                m1(reqCls, "creationRequestForAssetFromVideoAtFileURL:", u);
        };
        void (^done)(int, id_t) = ^(int ok, id_t err) {
            if (ok) { free(pc); dbAlbumMainNote("已保存到相册"); return; }
            const char *d = err && respondsTo(err, "localizedDescription")
                          ? utf8(m0(err, "localizedDescription")) : "";
            long code = err && respondsTo(err, "code") ? (long)mLL(err, "code") : 0;
            char msg[420];
            snprintf(msg, sizeof(msg), "保存到相册失败（%ld %s）",
                     code, d && d[0] ? d : "视频格式可能不被相册支持");
            appLog("保存视频到相册失败 code=%ld", code);
            free(pc);
            dbAlbumMainNote(msg);
        };
        ((void (*)(id_t, SEL_T, void *, void *))objc_msgSend)(
            lib, S("performChanges:completionHandler:"),
            _Block_copy(change), _Block_copy(done));
    });
}
static void dbImportSingleIcon(const char *path) {
    /* 单图导入图标包：拷进图标目录，按文件名（Bundle ID 命名则直接绑定） */
    iconsDirPath();
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s", g_iconDir);
    dbMkdirs(dir);
    const char *bn = strrchr(path, '/');
    bn = bn ? bn + 1 : "icon.png";
    char dst[MAX_PATH];
    snprintf(dst, sizeof(dst), "%s/%s", dir, bn);
    if (!strcmp(dst, path) || copyFileBytes(path, dst) > 0) {
        if (g_iconDir[0] && strcmp(g_iconDir, dir)) {
            char dst2[MAX_PATH];
            snprintf(dst2, sizeof(dst2), "%s/%s", g_iconDir, bn);
            copyFileBytes(path, dst2);
        }
        rebuildIconList();
        char t[320];
        snprintf(t, sizeof(t),
                 "已导入图标包：%s\n到「图标包」页查看/绑定（文件名是 Bundle ID 时自动对应应用）。", bn);
        showNotice("已导入单张图标", t, 1);
    } else showNotice("导入失败", "文件拷不进图标目录。", 0);
}
static void dbAttachToTray(const char *path, const char *name, int kind) {
    if (g_dbSendPhase) {
        showNotice("正在发送", "等这一条发完再加参考图。", 3);
        return;
    }
    if (g_dbTrayN >= DB_TRAY_MAX) {
        showNotice("附件太多了", "托盘已满，先发送或删掉几个。", 2);
        return;
    }
    for (int i = 0; i < g_dbTrayN; i++)
        if (!strcmp(g_dbTrayItems[i].path, path) ||
            (dbFileSize(g_dbTrayItems[i].path) == dbFileSize(path) &&
             dbFileHash(g_dbTrayItems[i].path) == dbFileHash(path))) {
            dbNote("这张已在托盘里，不重复添加");
            return;
        }
    /* build426 托盘自有副本:旧版只存原路径,相机确认使用后
       camConfirmUse unlink pending 原文件,托盘指向已删文件,
       发送报「附件文件读不到」(真机 mov 日志实证);文件选择器
       安全作用域/PH临时件同类。现统一同步拷进 muse-ref/tray
       自有目录并校验大小,托盘只认副本,原文件删/作用域失效
       都不影响。六家共用同一托盘,一处修全覆盖(图/视频/文件)。 */
    long long srcSz426 = dbFileSize(path);
    if (srcSz426 <= 0) {
        crumbLog("build426 附件入托盘源文件读不到 name=%s",
                 name && name[0] ? name : "?");
        dbNote("这个附件读不到，没加入，重新选一次试试");
        return;
    }
    char dir426[MAX_PATH], dst426[MAX_PATH];
    snprintf(dir426, sizeof(dir426),
             "%s/Documents/exports/muse-ref/tray", g_root);
    dbMkdirs(dir426);
    const char *bn426 = strrchr(path, '/');
    bn426 = bn426 ? bn426 + 1 : path;
    static volatile int g_traySeq426;
    int seq426 = __sync_add_and_fetch(&g_traySeq426, 1);
    snprintf(dst426, sizeof(dst426), "%s/tray-%ld-%d-%s", dir426,
             (long)(dbNow() * 1000.0) % 100000000L, seq426, bn426);
    if (copyFileBytes(path, dst426) <= 0 ||
        dbFileSize(dst426) != srcSz426) {
        unlink(dst426);
        crumbLog("build426 附件入托盘复制失败 name=%s size=%lld",
                 bn426, srcSz426);
        dbNote("这个附件没能加入，重新选一次试试");
        return;
    }
    DbTrayItem *it = &g_dbTrayItems[g_dbTrayN++];
    snprintf(it->path, sizeof(it->path), "%s", dst426);
    snprintf(it->name, sizeof(it->name), "%s",
             name && name[0] ? name : bn426);
    dbFmtSize((unsigned long long)srcSz426, it->size, sizeof(it->size));
    it->kind = kind;
    it->isIdList431 = 0; /* build431 默认非清单,真清单由 trayAddText 标记 */
    g_dbTrayFailed = 0;
    dbTrayRefresh();
    dbNote("已设为参考图，进托盘待发送");
}
/* 推倒重来(2026-12-25用户定):下载只走识别附件位置→点附件卡→右侧预览
   出现→点预览里带文字「下载」按钮(不是左下角图标)。不再解析身份/直链/
   接口,不再RESOLVE。落盘仍由WKDownload/blob接住+完整性门。后台网页不推前台。
   nocard根因:旧otherFile正则[\w\-.]+\.zip对中文名只匹配到"1.zip",
   与目标名不等,每张中文卡都被当含其它文件过滤,occCards=6却cards=0。 */
/*CLICKDL_BEGIN*/
static int dbZipClassify(const char *name, const char *ext) {
    /* 0 图标 1 壁纸 2 其他图片 3 清单/说明 4 其他 */
    const char *bn = strrchr(name, '/');
    bn = bn ? bn + 1 : name;
    char stem[220];
    snprintf(stem, sizeof(stem), "%s", bn);
    char *dot = strrchr(stem, '.');
    if (dot) *dot = 0;
    if (extIs(bn, "png") || extIs(bn, "jpg") || extIs(bn, "jpeg") ||
        extIs(bn, "webp")) {
        if (isBidLike(stem) || dbHasBid(stem)) return 0;
        if (strstr(name, "icons/") || strstr(name, "图标")) return 0;
        if (strstr(name, "wallpaper") || strstr(name, "壁纸") ||
            strstr(name, "锁屏") || strstr(name, "桌面")) return 1;
        return 2;
    }
    if (extIs(bn, "txt") || extIs(bn, "md") || extIs(bn, "json") ||
        extIs(bn, "csv")) return 3;
    (void)ext;
    return 4;
}
/* 跳转 IconPack:其 Info.plist 未注册 URL scheme,走 LSApplicationWorkspace
   按 Bundle ID 打开(原版 com.sociart.iconpack / 用户签名版 app.green3395.yew3302)。
   打开失败如实提示,不假装跳了。 */
static int dbJumpIconPack(void) {
    static const char *ids[2] = {"com.sociart.iconpack", "app.green3395.yew3302"};
    crumbLog("跳转IconPack 入口");
    id_t cls = K("LSApplicationWorkspace");
    id_t ws = NULL;
    if (cls && respondsTo(cls, "defaultWorkspace")) ws = m0(cls, "defaultWorkspace");
    if (!ws && cls && respondsTo(cls, "workspace")) ws = m0(cls, "workspace");
    if (ws && respondsTo(ws, "openApplicationWithBundleID:")) {
        for (int i = 0; i < 2; i++) {
            int ok = ((signed char (*)(id_t, SEL_T, id_t))objc_msgSend)(
                ws, S("openApplicationWithBundleID:"), ns(ids[i])) ? 1 : 0;
            crumbLog("跳转IconPack id=%s ok=%d", ids[i], ok);
            if (ok) { g_dbJustJumped = 1; return 1; }
        }
    } else crumbLog("跳转IconPack 无workspace/openApplication");
    return 0;
}
/* 下载后流程:先问跳转 IconPack 使用,是跳转;否再问导入本应用,是导入;否仅下载不导入。
   pc/nc 所有权归本函数,终局释放。 */
static void dbAskJumpThenImport(char *pc, char *nc, int isZip) {
    char msg[460];
    snprintf(msg, sizeof(msg),
             "「%s」已下载，保存在下载目录（下载管理里可改存储路径）。\n是否跳转到 IconPack 使用？跳过去后在 IconPack 里导入这个文件，跳转不会删文件。",
             nc);
    dbDialogShow("下载完成", msg, "跳转 IconPack", "不跳转", 0, ^(int r) {
        if (r) {
            if (!dbJumpIconPack())
                showNotice("没打开 IconPack",
                           "可能没装 IconPack，或签名后的 Bundle ID 不是原版。文件已下载保存，可手动打开 IconPack 导入；也可以回本应用导入。", 0);
            else dbNote("已跳转 IconPack，文件已下载保存");
            free(pc); free(nc);
            return;
        }
        char msg2[460];
        snprintf(msg2, sizeof(msg2),
                 "是否导入本应用？%s",
                 isZip ? "导入会先解析分类（图标/壁纸/清单），再确认导入。"
                       : "导入为单张图标到图标包。");
        dbDialogShow("导入本应用？", msg2, "导入", "仅下载", 0, ^(int r2) {
            if (r2) {
                if (isZip) dbZipImportFlow(pc, nc);
                else dbImportSingleIcon(pc);
            } else dbNote("仅下载，未导入");
            free(pc); free(nc);
        });
    });
}
/* 下载完成去向:保存相册并入——thenAlbum 直接存相册;否则原跳转/导入流程 */
static void dbDlFinishAsk(const char *path, const char *name) {
    dlRecOnDone(path, name);   /* 下载管理记录(35e) */
    /* 封面不存成 mp4:目标名是视频但内容魔数是图片,改名按图片走,
       不把 jpeg 封面当视频存相册/报下载完成 */
    if (path && name && (extIs(name, "mp4") || extIs(name, "mov") ||
                         extIs(name, "webm"))) {
        FILE *fp = fopen(path, "rb");
        unsigned char mg[12] = {0};
        size_t mgN = fp ? fread(mg, 1, sizeof(mg), fp) : 0;
        if (fp) fclose(fp);
        const char *imgExt = NULL;
        if (mgN >= 3 && mg[0] == 0xFF && mg[1] == 0xD8 && mg[2] == 0xFF)
            imgExt = "jpg";
        else if (mgN >= 8 && !memcmp(mg, "\x89PNG\r\n\x1a\n", 8))
            imgExt = "png";
        else if (mgN >= 12 && !memcmp(mg, "RIFF", 4) &&
                 !memcmp(mg + 8, "WEBP", 4))
            imgExt = "webp";
        else if (mgN >= 6 && (!memcmp(mg, "GIF87a", 6) ||
                              !memcmp(mg, "GIF89a", 6)))
            imgExt = "gif";
        if (imgExt) {
            char fixed[MAX_PATH], fixedName[220];
            snprintf(fixed, sizeof(fixed), "%s", path);
            char *dot = strrchr(fixed, '.');
            if (dot && !strchr(dot, '/')) *dot = 0;
            size_t fl = strlen(fixed);
            snprintf(fixed + fl, sizeof(fixed) - fl, ".%s", imgExt);
            snprintf(fixedName, sizeof(fixedName), "%s", name);
            char *nd = strrchr(fixedName, '.');
            if (nd) *nd = 0;
            size_t nl = strlen(fixedName);
            snprintf(fixedName + nl, sizeof(fixedName) - nl, ".%s", imgExt);
            if (rename(path, fixed) == 0) {
                crumbLog("下载内容是封面图不是视频,改名 %s", fixedName);
                dbNote("下到的是封面图不是视频，已按图片保存");
                if (g_dbDlThenAlbum) {
                    g_dbDlThenAlbum = 0;
                    dbSaveImageToAlbum(fixed);
                    return;
                }
                g_dbDlThenPreview = 0;
                dbDownloadedAsk(fixed, fixedName);
                return;
            }
        }
    }
    if (g_dbDlThenPreview) {
        g_dbDlThenPreview = 0;
        dbShowTextFile(path, name);
        return;
    }
    if (g_dbDlThenAlbum) {
        g_dbDlThenAlbum = 0;
        const char *bn = name && name[0] ? name : path;
        if (extIs(bn, "mp4") || extIs(bn, "mov") || extIs(bn, "m4v") ||
            extIs(bn, "webm") || extIs(bn, "mkv"))
            dbSaveVideoToAlbum(path);
        else dbSaveImageToAlbum(path);
        return;
    }
    dbDownloadedAsk(path, name);
}
static void dbDownloadedAsk(const char *path, const char *name) {
    if (!path || !fileOk(path)) return;
    const char *bn = name && name[0] ? name : strrchr(path, '/');
    if (bn == name) { /* use name */ }
    else bn = bn ? bn + 1 : "download";
    char *pc = dbDup(path), *nc = dbDup(bn);
    if (extIs(bn, "zip")) { dbAskJumpThenImport(pc, nc, 1); return; }
    if (extIs(bn, "png") || extIs(bn, "jpg") || extIs(bn, "jpeg") ||
        extIs(bn, "webp") || extIs(bn, "gif") || extIs(bn, "heic") ||
        extIs(bn, "heif")) {
        /* 保存相册并入下载完成流程:先问存相册,再走跳转/导入 */
        char msg[420];
        snprintf(msg, sizeof(msg), "「%s」已下载，保存在下载目录。\n是否保存到相册？", nc);
        dbDialogShow("下载完成", msg, "保存到相册", "不保存", 0, ^(int r) {
            if (r) dbSaveImageToAlbum(pc);
            dbAskJumpThenImport(pc, nc, 0);
        });
        return;
    }
    if (extIs(bn, "mp4") || extIs(bn, "mov") || extIs(bn, "m4v")) {
        char msg[420];
        snprintf(msg, sizeof(msg), "「%s」已下载，保存在下载目录。\n是否保存到相册？", nc);
        dbDialogShow("下载完成", msg, "保存到相册", "不保存", 0, ^(int r) {
            if (r) dbSaveVideoToAlbum(pc);
            else dbNote("仅下载，未保存到相册");
            free(pc); free(nc);
        });
        return;
    }
    char msg[420];
    snprintf(msg, sizeof(msg), "「%s」已下载，保存在下载目录（下载管理里可改存储路径）。", bn);
    dbDialogShow("下载完成", msg, "知道了", NULL, 0, ^(int r) {
        (void)r; free(pc); free(nc);
    });
}
static unsigned dbCrc32Update(unsigned crc, const unsigned char *buf,
                              size_t n) {
    static unsigned table[256];
    static int ready;
    if (!ready) {
        for (unsigned i = 0; i < 256; i++) {
            unsigned c = i;
            for (int k = 0; k < 8; k++)
                c = (c & 1) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
            table[i] = c;
        }
        ready = 1;
    }
    for (size_t i = 0; i < n; i++)
        crc = table[(crc ^ buf[i]) & 0xFF] ^ (crc >> 8);
    return crc;
}
static void dbZipImportFlow(const char *path, const char *name) {
    (void)name;
    {   /* 截断包不进导入:尾/目录不全直接明示,不解出一半冒充齐全 */
        char vw[340] = "";
        if (!dbDlVerifyComplete(path, name && name[0] ? name : path, 0,
                                vw, sizeof(vw))) {
            char t[460];
            snprintf(t, sizeof(t), "%s。重新下载这个文件再导入。", vw);
            showNotice("zip 不完整", t, 2);
            return;
        }
    }
    /* 中央目录为准解析:本地头顺序扫认不了 data descriptor(csize=0)
       与 ZIP64;整包不进内存,按条目流式读/写,每步查错+CRC 校验。 */
    char stage[MAX_PATH];
    snprintf(stage, sizeof(stage), "%s/Documents/exports/muse-zip-stage",
             g_root);
    dbMkdirs(stage);
    int counts[6] = {0, 0, 0, 0, 0, 0};  /* 图标/壁纸/图/清单/其他/拒绝 */
    char innerDirBuf[120] = ""; char *innerDir = innerDirBuf;
    char (*staged)[MAX_PATH] = NULL;
    int *stagedKind = NULL;
    int stagedCap = 0, stagedN = 0;
    long long fileSize = dbFileSize(path);
    FILE *fp = fileSize >= 22 ? fopen(path, "rb") : NULL;
    unsigned char *tail = NULL, *cd = NULL;
    unsigned long long totalEntries = 0, cdSize = 0, cdOff = 0;
    long long cdEnd = -1;
    int zipBad = 0;
    if (!fp) zipBad = 1;
    long long tailN = fileSize < 65558 ? fileSize : 65558;
    if (!zipBad) {
        tail = (unsigned char *)malloc((size_t)tailN);
        if (!tail || !dbReadExactAt(fp, fileSize - tailN, tail, (size_t)tailN))
            zipBad = 1;
    }
    long long eocdOff = -1;
    if (!zipBad) {
        for (long long i = tailN - 22; i >= 0; i--) {
            if (memcmp(tail + i, "PK\x05\x06", 4)) continue;
            if (fileSize - tailN + i + 22 + zrd16(tail + i + 20) == fileSize) {
                eocdOff = fileSize - tailN + i;
                break;
            }
        }
        if (eocdOff < 0) zipBad = 1;
    }
    if (!zipBad) {
        const unsigned char *e = tail + (eocdOff - (fileSize - tailN));
        totalEntries = zrd16(e + 10);
        cdSize = zrd32(e + 12);
        cdOff = zrd32(e + 16);
        cdEnd = eocdOff;
        if (zrd16(e + 4) || zrd16(e + 6)) zipBad = 1;   /* 分卷不支持 */
        else if (totalEntries == 0xFFFF || cdSize == 0xFFFFFFFFULL ||
                 cdOff == 0xFFFFFFFFULL) {   /* ZIP64 定位器+记录 */
            unsigned char loc[20], rec[56];
            if (eocdOff < 20 ||
                !dbReadExactAt(fp, eocdOff - 20, loc, sizeof(loc)) ||
                memcmp(loc, "PK\x06\x07", 4)) zipBad = 1;
            else {
                unsigned long long recOff = zrd64(loc + 8);
                if (recOff + 56 > (unsigned long long)eocdOff - 20 ||
                    !dbReadExactAt(fp, (long long)recOff, rec, sizeof(rec)) ||
                    memcmp(rec, "PK\x06\x06", 4)) zipBad = 1;
                else {
                    totalEntries = zrd64(rec + 32);
                    cdSize = zrd64(rec + 40);
                    cdOff = zrd64(rec + 48);
                    cdEnd = (long long)recOff;
                }
            }
        }
        if (!zipBad && (cdOff + cdSize != (unsigned long long)cdEnd ||
                        totalEntries > 10000 || cdSize > (64ULL << 20)))
            zipBad = 1;
    }
    if (!zipBad) {
        cd = (unsigned char *)malloc(cdSize ? (size_t)cdSize : 1);
        if (!cd || !dbReadExactAt(fp, (long long)cdOff, cd, (size_t)cdSize))
            zipBad = 1;
    }
    unsigned long long seen = 0, stagedBytes = 0;
    unsigned long long cp = 0;
    while (!zipBad && cp < cdSize) {
        if (cp + 46 > cdSize || memcmp(cd + cp, "PK\x01\x02", 4)) {
            zipBad = 1; break;
        }
        unsigned flags = zrd16(cd + cp + 8);
        unsigned method = zrd16(cd + cp + 10);
        unsigned wantCrc = zrd32(cd + cp + 16);
        unsigned long long csize = zrd32(cd + cp + 20);
        unsigned long long usize = zrd32(cd + cp + 24);
        unsigned nlen = zrd16(cd + cp + 28);
        unsigned elen = zrd16(cd + cp + 30);
        unsigned clen = zrd16(cd + cp + 32);
        unsigned long long loff = zrd32(cd + cp + 42);
        if (cp + 46 + nlen + elen + clen > cdSize) { zipBad = 1; break; }
        const unsigned char *cname = cd + cp + 46;
        if (csize == 0xFFFFFFFFULL || usize == 0xFFFFFFFFULL ||
            loff == 0xFFFFFFFFULL) {   /* ZIP64 扩展按序补真值 */
            const unsigned char *x = cname + nlen, *xEnd = x + elen;
            int got64 = 0;
            while (x + 4 <= xEnd) {
                unsigned tag = zrd16(x), xlen = zrd16(x + 2);
                if (x + 4 + xlen > xEnd) break;
                if (tag == 0x0001) {
                    const unsigned char *v = x + 4, *vEnd = v + xlen;
                    if (usize == 0xFFFFFFFFULL && v + 8 <= vEnd) { usize = zrd64(v); v += 8; }
                    if (csize == 0xFFFFFFFFULL && v + 8 <= vEnd) { csize = zrd64(v); v += 8; }
                    if (loff == 0xFFFFFFFFULL && v + 8 <= vEnd) { loff = zrd64(v); v += 8; }
                    got64 = 1;
                }
                x += 4 + xlen;
            }
            if (!got64) { zipBad = 1; break; }
        }
        cp += 46 + nlen + elen + clen;
        seen++;
        char ename[512];
        if (nlen == 0 || nlen > 500) { counts[5]++; continue; }
        memcpy(ename, cname, nlen); ename[nlen] = 0;
        if (ename[nlen - 1] == '/') continue;
        if (strstr(ename, "..") || ename[0] == '/' ||
            strstr(ename, "__MACOSX")) { counts[5]++; continue; }
        if (extIs(ename, "zip")) { counts[4]++; continue; }
        if ((flags & 1) || (method != 0 && method != 8) ||
            usize > 32ULL * 1024 * 1024 ||
            stagedBytes + usize > 256ULL * 1024 * 1024) {
            counts[5]++; continue;   /* 加密/未知方法/超配额明示拒绝计数 */
        }
        unsigned char lh[30];
        if (loff + 30 > cdOff ||
            !dbReadExactAt(fp, (long long)loff, lh, sizeof(lh)) ||
            memcmp(lh, "PK\x03\x04", 4) ||
            zrd16(lh + 8) != method ||
            zrd16(lh + 26) != nlen) { counts[5]++; continue; }
        unsigned lnlen = zrd16(lh + 26), lelen = zrd16(lh + 28);
        unsigned long long dataOff = loff + 30 + lnlen + lelen;
        if (dataOff > cdOff || csize > cdOff - dataOff) {
            counts[5]++; continue;
        }
        char lname[512];
        if (!dbReadExactAt(fp, (long long)loff + 30, lname, lnlen) ||
            memcmp(lname, ename, nlen)) { counts[5]++; continue; }
        if (!innerDir[0]) {
            const char *sl = strchr(ename, '/');
            if (sl && sl > ename) {
                size_t ln = (size_t)(sl - ename);
                if (ln < sizeof(innerDirBuf)) {
                    memcpy(innerDir, ename, ln); innerDir[ln] = 0;
                    if (!strcmp(innerDir, "icons") ||
                        !strcmp(innerDir, "__MACOSX")) innerDir[0] = 0;
                }
            }
        }
        int kind = dbZipClassify(ename, NULL);
        const char *bn = strrchr(ename, '/');
        bn = bn ? bn + 1 : ename;
        char dst[MAX_PATH];
        snprintf(dst, sizeof(dst), "%s/%llu-%s", stage, seen, bn);
        int ok = 0;
        unsigned crc = 0xFFFFFFFFu;
        if (method == 0) {
            if (csize != usize) { counts[5]++; continue; }
            FILE *out = fopen(dst, "wb");
            unsigned char buf2[65536];
            unsigned long long left = usize;
            ok = out != NULL &&
                 fseek(fp, (long)dataOff, SEEK_SET) == 0;
            while (ok && left > 0) {
                size_t want = left > sizeof(buf2) ? sizeof(buf2)
                                                  : (size_t)left;
                size_t got = fread(buf2, 1, want, fp);
                if (got != want) { ok = 0; break; }
                crc = dbCrc32Update(crc, buf2, got);
                if (fwrite(buf2, 1, got, out) != got) { ok = 0; break; }
                left -= got;
            }
            if (out && fclose(out) != 0) ok = 0;
        } else {
            if (csize > 64ULL * 1024 * 1024) { counts[5]++; continue; }
            unsigned char *in = (unsigned char *)malloc(csize ? (size_t)csize : 1);
            unsigned char *outb = (unsigned char *)malloc(usize ? (size_t)usize : 1);
            size_t got = 0;
            ok = in && outb &&
                 dbReadExactAt(fp, (long long)dataOff, in, (size_t)csize) &&
                 ceInflate(in, (size_t)csize, outb, (size_t)usize, &got) == 0 &&
                 got == usize;
            if (ok) {
                crc = dbCrc32Update(crc, outb, got);
                FILE *out = fopen(dst, "wb");
                ok = out && fwrite(outb, 1, got, out) == got;
                if (out && fclose(out) != 0) ok = 0;
            }
            free(in); free(outb);
        }
        if (ok && (crc ^ 0xFFFFFFFFu) != wantCrc) ok = 0;   /* CRC 不符不收 */
        if (!ok) { unlink(dst); counts[5]++; continue; }
        if (stagedN >= stagedCap) {
            int newCap = stagedCap ? stagedCap * 2 : 128;
            char (*ns2)[MAX_PATH] = (char (*)[MAX_PATH])realloc(
                staged, sizeof(*staged) * (size_t)newCap);
            int *nk = (int *)realloc(stagedKind, sizeof(int) * (size_t)newCap);
            if (!ns2 || !nk) {
                if (ns2) staged = ns2;
                if (nk) stagedKind = nk;
                unlink(dst); counts[5]++;
                zipBad = 2;   /* 内存不足:停解析,已暂存的不冒充齐全 */
                break;
            }
            staged = ns2; stagedKind = nk; stagedCap = newCap;
        }
        snprintf(staged[stagedN], MAX_PATH, "%s", dst);
        stagedKind[stagedN] = kind;
        stagedN++;
        counts[kind]++;
        stagedBytes += usize;
    }
    if (!zipBad && (seen != totalEntries || cp != cdSize)) zipBad = 1;
    free(cd); free(tail);
    if (fp) fclose(fp);
    if (zipBad) {
        for (int i = 0; i < stagedN; i++) unlink(staged[i]);
        free(staged); free(stagedKind);
        showNotice("zip 不完整",
                   zipBad == 2 ? "内存不足，解析中断，没有导入残缺版。关掉几个应用再试。"
                               : "中央目录校验没过（截断/损坏/分卷），没有导入。重新下载这个文件再导入。",
                   2);
        return;
    }
    char msg[640];
    snprintf(msg, sizeof(msg),
             "解析完成：图标 %d · 壁纸 %d · 其他图片 %d · 清单/说明 %d · 其他 %d · 已拒绝 %d（路径穿越/过大/损坏）。\n导入图标到图标包、壁纸到壁纸目录？",
             counts[0], counts[1], counts[2], counts[3], counts[4],
             counts[5]);
    char *zipNameDup = dbDup(name && name[0] ? name : path);
    char *innerDirDup = dbDup(innerDirBuf);   /* 回调异步,栈缓冲先拷堆防 use-after-stack */
    dbDialogShow("zip 分类结果", msg, "导入", "不导入", 0, ^(int r) {
        if (r) {
            int imp = 0, impIcon = 0;
            /* 一个 zip = 一个独立图标包目录(同图标包页导入管线),不平铺根目录落未分组 */
            iconsDirPath();
            char pk[120]; sanitizePackName(zipNameDup, pk, sizeof(pk));
            if ((!strcmp(pk, "图标包") || !strcmp(pk, "download")) &&
                innerDirDup && innerDirDup[0])
                sanitizePackName(innerDirDup, pk, sizeof(pk));
            char pkDir[MAX_PATH];
            snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, pk);
            int kk = 1;
            while (dirExists(pkDir) && kk < 200) {
                char alt[150];
                snprintf(alt, sizeof(alt), "%s_%d", pk, ++kk);
                snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, alt);
            }
            dbMkdirs(pkDir);
            for (int i = 0; i < stagedN; i++) {
                const char *bn = strrchr(staged[i], '/');
                bn = bn ? bn + 1 : staged[i];
                const char *dash = strchr(bn, '-');
                if (dash) bn = dash + 1;
                if (stagedKind[i] == 0 || stagedKind[i] == 3) {
                    char dst[MAX_PATH];
                    snprintf(dst, sizeof(dst), "%s/%s", pkDir, bn);
                    if (copyFileBytes(staged[i], dst) > 0) {
                        imp++; if (stagedKind[i] == 0) impIcon++;
                    }
                } else if (stagedKind[i] == 1) {
                    char dir[MAX_PATH], dst[MAX_PATH];
                    snprintf(dir, sizeof(dir),
                             "%s/Documents/exports/wallpapers", g_root);
                    dbMkdirs(dir);
                    snprintf(dst, sizeof(dst), "%s/%s", dir, bn);
                    if (copyFileBytes(staged[i], dst) > 0) imp++;
                }
            }
            if (impIcon > 0) {
                const char *nn = strrchr(pkDir, '/');
                nn = nn ? nn + 1 : pkDir;
                cleanDirPath();
                char bDir[MAX_PATH];
                snprintf(bDir, sizeof(bDir), "%s/%s", g_cleanDir, nn);
                makeCleanCopy(pkDir, bDir);
                writeLastPack(nn);
                packsScan();
                for (int q = 0; q < g_packN; q++)
                    if (strEqNoCase(g_packName[q], nn)) { g_curPack = q; break; }
                g_scopeAll = 0;
            }
            rebuildIconList();
            char t[260];
            snprintf(t, sizeof(t), "已导入 %d 个文件（图标 %d 张）到图标包「%s」，到「图标包」页查看。",
                     imp, impIcon, impIcon > 0 ? (strrchr(pkDir, '/') ? strrchr(pkDir, '/') + 1 : pk) : pk);
            showNotice("导入完成", t, imp > 0 ? 1 : 2);
        } else dbNote("未导入，zip 已保存");
        free(innerDirDup);
        free(zipNameDup);
        free(staged); free(stagedKind);
    });
}
/* ===== 附件真后台下载引擎（切后台继续下，不是回前台才恢复）=====
   与 35e 后台引擎对齐复用其机制（backgroundSessionConfiguration +
   handleEvents 衔接 + job 落盘 + taskDescription=key + resumeData
   兜底 + 回前台对账），但 identifier 独立
   （com.bsngss.idiconstudio.bgdl.attach）：与 35e 共用同一
   identifier 会建出第二个同名 session、任务回调归属冲突且附件
   key 不在 35e job 表会被其 delegate 当未知任务丢弃，故不共用、
   不重复造冲突 identifier。
   handleEvents 全 App 只有一个 selector：先调 35e 的
   bgDlEnsure() 让它装好自己的 handler，再 class_replaceMethod
   链式接管——attach identifier 走本引擎，其余 identifier 原样
   转交 35e 原 IMP，两条线互不吞事件。
   进度：didWrite 落 job got/total 并切主线程 dbDlTouch，胶囊显
   百分比（24 dbDlStatusText）；24 的 tick 有停滞30秒/总300秒
   前台超时，后台长下载靠 didWrite/回前台刷新活动时刻并前移
   起点防误杀（只在本文件内维护，不改 24）。
   已下载状态：didFinish 同步搬文件到预定 dest 并校验，job
   state=1 落盘；回前台 attProcessMain 落下载管理记录
   （dlRecOnDone status=0）再走相册/预览/完成去向。进程被杀后
   系统后台重拉：constructor 观察者重建同 identifier session
   收积压回调，未下完任务对账续传（resumeData 优先），下完的
   回前台补收尾并恢复百分比胶囊。限制同 35e：用户上滑强杀时
   iOS 取消后台任务且不重拉，下次手动打开靠落盘 job 恢复。 */
#define ATTBG_ID "com.bsngss.idiconstudio.bgdl.attach"
#define ATTBG_MAX 8
typedef struct {
    char key[64]; int gen, kind, thenAction;
    int state;          /* 0下载中 1已下载待收尾 2失败待重试/明示 */
    int retries, status, adopted;   /* adopted 仅内存：本进程已挂 UI */
    char url[4096]; char name[200]; char dest[MAX_PATH];
    long long got, total; char err[200];
} AttBgJob;
static AttBgJob g_attJobs[ATTBG_MAX];
static int g_attJobN, g_attLoaded, g_attSeq;
static id_t g_attSession, g_attDelegate;
static void *g_attSysDone, *g_attOrigHandle;
static int g_attWrapped;
static volatile int g_attLock, g_attEnsureLock;
static long long g_attTickAt;
extern void bgDlEnsure(void);   /* 35e 定义：装其 handleEvents+session */
static void attLock(void) { while (__sync_lock_test_and_set(&g_attLock, 1)) usleep(200); }
static void attUnlock(void) { __sync_lock_release(&g_attLock); }
static void attJobsDir(char *out, size_t cap) {
    if (!g_root[0]) preparePaths();
    snprintf(out, cap, "%s/Library/Application Support/IDIconStudio",
             g_root);
}
static void attJobsPath(char *out, size_t cap) {
    char dir[MAX_PATH]; attJobsDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/attach-bg-jobs.tsv", dir);
}
static void attResumePath(const char *key, char *out, size_t cap) {
    char dir[MAX_PATH]; attJobsDir(dir, sizeof(dir));
    snprintf(out, cap, "%s/attach-bg-resume-%s.bin", dir, key);
}
static void attFieldClean(char *s) {
    for (; *s; s++) if (*s == '\t' || *s == '\n' || *s == '\r') *s = ' ';
}
static void attSaveLocked(void) {
    char dir[MAX_PATH], path[MAX_PATH], tmp[MAX_PATH];
    attJobsDir(dir, sizeof(dir)); dbMkdirs(dir);
    attJobsPath(path, sizeof(path));
    snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    FILE *fp = fopen(tmp, "wb");
    if (!fp) return;
    for (int i = 0; i < g_attJobN; i++) {
        AttBgJob *j = &g_attJobs[i];
        attFieldClean(j->url); attFieldClean(j->name);
        attFieldClean(j->dest); attFieldClean(j->err);
        fprintf(fp, "%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\t%s\t%lld\t%lld\t%s\n",
                j->key, j->gen, j->kind, j->thenAction, j->state,
                j->retries, j->status, j->url, j->name, j->dest,
                j->got, j->total, j->err);
    }
    fclose(fp);
    rename(tmp, path);
}
static void attLoadLocked(void) {
    if (g_attLoaded) return;
    g_attLoaded = 1;
    char path[MAX_PATH]; attJobsPath(path, sizeof(path));
    FILE *fp = fopen(path, "rb");
    if (!fp) return;
    char line[8192];
    while (g_attJobN < ATTBG_MAX && fgets(line, sizeof(line), fp)) {
        AttBgJob *j = &g_attJobs[g_attJobN];
        memset(j, 0, sizeof(*j));
        char *f[13]; int nf = 0; char *save = NULL;
        for (char *t = strtok_r(line, "\t\n", &save);
             t && nf < 13; t = strtok_r(NULL, "\t\n", &save)) f[nf++] = t;
        if (nf < 13 || !f[0][0]) continue;
        snprintf(j->key, sizeof(j->key), "%s", f[0]);
        j->gen = atoi(f[1]); j->kind = atoi(f[2]);
        j->thenAction = atoi(f[3]); j->state = atoi(f[4]);
        j->retries = atoi(f[5]); j->status = atoi(f[6]);
        snprintf(j->url, sizeof(j->url), "%s", f[7]);
        snprintf(j->name, sizeof(j->name), "%s", f[8]);
        snprintf(j->dest, sizeof(j->dest), "%s", f[9]);
        j->got = atoll(f[10]); j->total = atoll(f[11]);
        snprintf(j->err, sizeof(j->err), "%s", f[12]);
        g_attJobN++;
    }
    fclose(fp);
}
static AttBgJob *attFindLocked(const char *key) {
    for (int i = 0; i < g_attJobN; i++)
        if (!strcmp(g_attJobs[i].key, key)) return &g_attJobs[i];
    return NULL;
}
static void attRemoveLocked(const char *key) {
    for (int i = 0; i < g_attJobN; i++)
        if (!strcmp(g_attJobs[i].key, key)) {
            memmove(&g_attJobs[i], &g_attJobs[i + 1],
                    sizeof(AttBgJob) * (size_t)(g_attJobN - i - 1));
            g_attJobN--; break;
        }
    char rp[MAX_PATH]; attResumePath(key, rp, sizeof(rp)); unlink(rp);
    attSaveLocked();
}
static int attAppActive(void) {
    id_t app = m0(K("UIApplication"), "sharedApplication");
    if (!app || !respondsTo(app, "applicationState")) return 1;
    return (int)mLL(app, "applicationState") == 0;
}
static void attOnMain(void (^blk)(void)) {
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (mq && respondsTo(mq, "addOperationWithBlock:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            mq, S("addOperationWithBlock:"), _Block_copy(blk));
    else blk();
}
/* 主线程：把 job 进度喂现有胶囊（百分比），并刷新 24 tick 的
   活动/起点时刻，后台下载超过前台 300 秒上限不被误杀。 */
static void attTouchUi(const AttBgJob *snap) {
    if (!g_dbDlActive || snap->gen != g_dbDlGen) return;
    double now = dbNow();
    g_dbDlActivityAt = now; g_dbDlLastAt = now;
    if (g_dbDlStartAt > 0 && now - g_dbDlStartAt > 240.0)
        g_dbDlStartAt = now - 240.0;
    dbDlTouch(snap->got, snap->total > 0 ? snap->total : 0);
}
static void attProcessMain(void);
static void attReconcile(void);
static int attStartTask(AttBgJob *snap);
static void attEnsure(void);

static void attDidWrite(id_t self, SEL_T cmd, id_t sess, id_t task,
                        long long wrote, long long totalWrote,
                        long long totalExp) {
    (void)self; (void)cmd; (void)sess; (void)wrote;
    const char *key = utf8(m0(task, "taskDescription"));
    if (!key[0]) return;
    AttBgJob snap; int found = 0;
    attLock(); attLoadLocked();
    AttBgJob *j = attFindLocked(key);
    if (j) {
        if (totalWrote > j->got) j->got = totalWrote;
        if (totalExp > 0) j->total = totalExp;
        snap = *j; found = 1;
        long long nowMs = (long long)(CACurrentMediaTime() * 1000.0);
        if (nowMs - g_attTickAt >= 1000) attSaveLocked(); /* 进度落盘节流 */
    }
    attUnlock();
    if (!found) return;
    long long nowMs = (long long)(CACurrentMediaTime() * 1000.0);
    if (nowMs - g_attTickAt < 250) return;
    g_attTickAt = nowMs;
    attOnMain(^{ attTouchUi(&snap); });
}
static void attDidFinish(id_t self, SEL_T cmd, id_t sess, id_t task,
                         id_t loc) {
    (void)self; (void)cmd; (void)sess;
    const char *key = utf8(m0(task, "taskDescription"));
    const char *lp = loc ? utf8(m0(loc, "path")) : NULL;
    if (!key[0] || !lp) return;
    id_t resp = m0(task, "response");
    int code = (resp && respondsTo(resp, "statusCode"))
                   ? (int)mLL(resp, "statusCode") : 0;
    long long expect = (resp && respondsTo(resp, "expectedContentLength"))
                           ? mLL(resp, "expectedContentLength") : -1;
    attLock(); attLoadLocked();
    AttBgJob *j = attFindLocked(key);
    if (!j) { attUnlock(); return; }
    if (code >= 400) {   /* HTTP 错误页不落盘冒充已下载 */
        j->state = 2; j->status = code; j->retries = 99;
        snprintf(j->err, sizeof(j->err), "下载失败（HTTP %d）。", code);
        attSaveLocked(); attUnlock();
        attOnMain(^{ attProcessMain(); });
        return;
    }
    char dest[MAX_PATH], name[200];
    snprintf(dest, sizeof(dest), "%s", j->dest);
    snprintf(name, sizeof(name), "%s", j->name);
    attUnlock();
    /* loc 回调返回后即被系统删，必须同步搬走（同 35e/build224） */
    char dir[MAX_PATH]; snprintf(dir, sizeof(dir), "%s", dest);
    char *sl = strrchr(dir, '/'); if (sl) *sl = 0;
    dbMkdirs(dir);
    (void)name;
    char tmp[MAX_PATH]; snprintf(tmp, sizeof(tmp), "%s.bgtmp", dest);
    unlink(tmp);
    int ok = rename(lp, tmp) == 0 || copyFileBytes(lp, tmp) > 0;
    long long sz = ok ? dbFileSize(tmp) : -1;
    if (ok && (sz <= 0 || (expect > 0 && sz != expect))) ok = 0;
    /* 完整性校验（含图片/zip 门）延到主线程 attProcessMain 按 job
       自己的 kind/name 做：dbDlVerifyComplete 读 g_dbDlKind/Name
       全局，后台 delegate 线程直接验会串到当前 UI 下载的口径。
       校验前文件只在 dest.bgtmp，不冒充已下载。 */
    if (!ok) unlink(tmp);
    attLock();
    j = attFindLocked(key);
    if (j) {
        j->status = code;
        if (ok) {
            j->state = 1;   /* 已下完待校验收尾（文件在 dest.bgtmp） */
            j->got = sz;
            if (j->got > 0) j->total = j->got;
            j->err[0] = 0;
        } else {
            j->state = 2;
            snprintf(j->err, sizeof(j->err), "下载内容不完整，已丢弃。");
        }
        attSaveLocked();
    }
    attUnlock();
    crumbLog("附件后台下载下完 key=%s code=%d ok=%d dest=%s",
             key, code, ok, dest);
    attOnMain(^{ attProcessMain(); });
}
static void attDidComplete(id_t self, SEL_T cmd, id_t sess, id_t task,
                           id_t err) {
    (void)self; (void)cmd; (void)sess;
    const char *key = utf8(m0(task, "taskDescription"));
    if (!key[0] || !err) return;
    long code = respondsTo(err, "code") ? (long)mLL(err, "code") : 0;
    attLock(); attLoadLocked();
    AttBgJob *j = attFindLocked(key);
    if (!j) { attUnlock(); return; }
    if (code == -999) {   /* 用户取消（24 dbDlCancel）：删 job 防对账复活 */
        if (j->gen == g_dbDlGen && g_dbDlActive) {
            /* 取消后又点同一附件续挂了本 job：任务已取消，改走
               失败重试重发起，不删活 job 让 UI 干等停滞超时 */
            j->state = 2; j->status = 0;
            snprintf(j->err, sizeof(j->err), "下载被取消，自动重发起。");
            attSaveLocked(); attUnlock();
            attOnMain(^{ attProcessMain(); });
            return;
        }
        attRemoveLocked(key); attUnlock();
        crumbLog("附件后台下载已取消 key=%s", key);
        return;
    }
    if (j->state != 1) {
        j->state = 2;
        snprintf(j->err, sizeof(j->err), "下载失败（网络错误 %ld）。", code);
        id_t ui = respondsTo(err, "userInfo") ? m0(err, "userInfo") : NULL;
        id_t rd = ui ? m1(ui, "objectForKey:",
                          ns("NSURLSessionDownloadTaskResumeData")) : NULL;
        if (rd && lengthOf(rd) > 0) {
            char rp[MAX_PATH]; attResumePath(key, rp, sizeof(rp));
            char dir[MAX_PATH]; attJobsDir(dir, sizeof(dir)); dbMkdirs(dir);
            saveBytes(rp, (const char *)m0(rd, "bytes"),
                      (size_t)lengthOf(rd));
        }
        attSaveLocked();
    }
    attUnlock();
    attOnMain(^{ attProcessMain(); });
}
static void attDidFinishEvents(id_t self, SEL_T cmd, id_t sess) {
    (void)self; (void)cmd; (void)sess;
    if (g_attSysDone) {
        void (^done)(void) = (void (^)(void))g_attSysDone;
        g_attSysDone = NULL;
        done();
        _Block_release(done);
    }
    attOnMain(^{ attProcessMain(); });
}
static void attHandleEvents(id_t self, SEL_T cmd, id_t app, id_t ident,
                            void (^done)(void)) {
    const char *idStr = utf8(ident);
    crumbLog("handleEventsForBackgroundURLSession %s", idStr);
    if (strcmp(idStr, ATTBG_ID)) {
        /* 非附件 identifier：原样转交 35e 原 handler，不吞其事件 */
        if (g_attOrigHandle)
            ((void (*)(id_t, SEL_T, id_t, id_t, void (^)(void)))
                g_attOrigHandle)(self, cmd, app, ident, done);
        else if (done) done();
        return;
    }
    if (g_attSysDone) _Block_release(g_attSysDone);
    g_attSysDone = done ? _Block_copy(done) : NULL;
    attEnsure();   /* 重建同 identifier session，系统派发积压回调 */
}
static void attLifeNote(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    const char *nm = utf8(m0(note, "name"));
    attEnsure();
    attReconcile();   /* 启动/回前台对账：活任务继续，消失任务续传 */
    if (strstr(nm, "DidBecomeActive"))
        attOnMain(^{ attProcessMain(); });
}
static id_t attDelegateEnsure(void) {
    if (g_attDelegate) return g_attDelegate;
    id_t cls = K("CEAttachBgDlDelegate");
    if (!cls) {
        void *nc = objc_allocateClassPair(C("NSObject"),
                                          "CEAttachBgDlDelegate", 0);
        if (!nc) return NULL;
        /* 全部 delegate 方法在建类时一次加齐（不学 35e ctor 先建类
           置 delegate、ensure 再跳过加方法的顺序坑） */
        class_addMethod(nc,
            S("URLSession:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:"),
            (void *)attDidWrite, "v56@0:8@16@24q32q40q48");
        class_addMethod(nc,
            S("URLSession:downloadTask:didFinishDownloadingToURL:"),
            (void *)attDidFinish, "v40@0:8@16@24@32");
        class_addMethod(nc,
            S("URLSession:task:didCompleteWithError:"),
            (void *)attDidComplete, "v40@0:8@16@24@32");
        class_addMethod(nc,
            S("URLSessionDidFinishEventsForBackgroundURLSession:"),
            (void *)attDidFinishEvents, "v32@0:8@16");
        class_addMethod(nc, S("attLifeNote:"),
                        (void *)attLifeNote, "v32@0:8@16");
        objc_registerClassPair(nc);
        cls = (id_t)nc;
    }
    g_attDelegate = m0(m0(cls, "alloc"), "init");
    if (g_attDelegate) v0(g_attDelegate, "retain");
    return g_attDelegate;
}
static void attEnsure(void) {
    while (__sync_lock_test_and_set(&g_attEnsureLock, 1)) usleep(200);
    bgDlEnsure();   /* 先让 35e 装好其 handleEvents，再链式接管 */
    if (!g_attWrapped) {
        id_t cls = K("CEAppDelegate");
        if (cls) {
            void *orig = class_replaceMethod((void *)cls,
                S("application:handleEventsForBackgroundURLSession:completionHandler:"),
                (void *)attHandleEvents, "v40@0:8@16@24@?32");
            if (orig != (void *)attHandleEvents) {
                g_attOrigHandle = orig;   /* 35e 原 IMP（或 NULL） */
                g_attWrapped = 1;
            }
        }
    }
    if (!g_attSession && attDelegateEnsure()) {
        id_t cfgCls = K("NSURLSessionConfiguration");
        id_t cfg = (cfgCls && respondsTo(cfgCls,
                        "backgroundSessionConfigurationWithIdentifier:"))
            ? m1(cfgCls, "backgroundSessionConfigurationWithIdentifier:",
                 ns(ATTBG_ID)) : NULL;
        if (cfg) {
            if (respondsTo(cfg, "setSessionSendsLaunchEvents:"))
                vBool(cfg, "setSessionSendsLaunchEvents:", 1);
            if (respondsTo(cfg, "setDiscretionary:"))
                vBool(cfg, "setDiscretionary:", 0);   /* 立即下，切后台继续 */
            if (respondsTo(cfg, "setTimeoutIntervalForResource:"))
                mD(cfg, "setTimeoutIntervalForResource:", 7.0 * 24 * 3600);
            id_t sessCls = K("NSURLSession");
            id_t sess = (sessCls && respondsTo(sessCls,
                             "sessionWithConfiguration:delegate:delegateQueue:"))
                ? m3(sessCls, "sessionWithConfiguration:delegate:delegateQueue:",
                     cfg, g_attDelegate, NULL) : NULL;
            if (sess) { g_attSession = sess; v0(sess, "retain"); }
        }
        crumbLog("附件后台下载session %s id=%s",
                 g_attSession ? "已建" : "建失败", ATTBG_ID);
    }
    __sync_lock_release(&g_attEnsureLock);
}
__attribute__((constructor)) static void attBgCtor(void) {
    /* 只注册观察者不做文件 IO；启动后 attEnsure 补 handleEvents 链 */
    if (!attDelegateEnsure()) return;
    id_t nc2 = m0(K("NSNotificationCenter"), "defaultCenter");
    if (!nc2) return;
    const char *names[2] = { "UIApplicationDidFinishLaunchingNotification",
                             "UIApplicationDidBecomeActiveNotification" };
    for (int i = 0; i < 2; i++)
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            nc2, S("addObserver:selector:name:object:"), g_attDelegate,
            S("attLifeNote:"), ns(names[i]), NULL);
}
static int attStartTask(AttBgJob *snap) {
    attEnsure();
    if (!g_attSession) return 0;
    id_t task = NULL;
    char rp[MAX_PATH]; attResumePath(snap->key, rp, sizeof(rp));
    if (fileOk(rp) && respondsTo(g_attSession, "downloadTaskWithResumeData:")) {
        id_t rd = m1(K("NSData"), "dataWithContentsOfFile:", ns(rp));
        if (rd && lengthOf(rd) > 0)
            task = m1(g_attSession, "downloadTaskWithResumeData:", rd);
        if (task) crumbLog("附件后台下载resumeData续传 key=%s", snap->key);
    }
    if (!task) {
        id_t u = m1(K("NSURL"), "URLWithString:", ns(snap->url));
        id_t req = u ? m1(K("NSMutableURLRequest"), "requestWithURL:", u)
                     : NULL;
        if (!req) return 0;
        char hostBuf[256] = "";
        { const char *hp = strstr(snap->url, "://");
          hp = hp ? hp + 3 : snap->url;
          size_t hi = 0;
          while (hp[hi] && hp[hi] != '/' && hp[hi] != ':' &&
                 hi < sizeof(hostBuf) - 1) { hostBuf[hi] = hp[hi]; hi++; }
          hostBuf[hi] = 0; }
        char *cookie = dbCookieHeaderCopyForHost(
            hostBuf, !strncmp(snap->url, "https", 5));
        if (cookie && cookie[0])
            m2(req, "setValue:forHTTPHeaderField:", ns(cookie), ns("Cookie"));
        free(cookie);
        m2(req, "setValue:forHTTPHeaderField:",
           ns("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15"),
           ns("User-Agent"));
        if (!respondsTo(g_attSession, "downloadTaskWithRequest:"))
            return 0;
        task = m1(g_attSession, "downloadTaskWithRequest:", req);
    }
    if (!task) return 0;
    v1(task, "setTaskDescription:", ns(snap->key));
    attLock(); attLoadLocked();
    AttBgJob *j = attFindLocked(snap->key);
    if (j) { j->state = 0; attSaveLocked(); }
    attUnlock();
    /* 挂现有原生任务槽：24 tick 轮询其 progress 显百分比，
       24 dbDlCancel 取消它（didComplete -999 删 job）。
       槽是 UI 全局，只在主线程赋值（对账/重试可能在 delegate 队列） */
    if (snap->gen == g_dbDlGen && g_dbDlActive) {
        int snapGen = snap->gen;
        v0(task, "retain");
        attOnMain(^{
            if (g_dbDlActive && snapGen == g_dbDlGen) {
                if (g_dbDlNativeTask) v0(g_dbDlNativeTask, "release");
                g_dbDlNativeTask = task; g_dbDlNativeGen = snapGen;
            } else {
                if (g_dbDlUiState == 3 && snapGen + 1 == g_dbDlGen &&
                    respondsTo(task, "cancel"))
                    v0(task, "cancel");   /* 赋值前已被用户取消 */
                v0(task, "release");
            }
        });
    }
    v0(task, "resume");
    crumbLog("附件后台下载开始 key=%s name=%s gen=%d",
             snap->key, snap->name, snap->gen);
    return 1;
}
static void attReconcile(void) {
    attEnsure();
    if (!g_attSession) return;
    attLock(); attLoadLocked(); attUnlock();
    if (!respondsTo(g_attSession, "getAllTasksWithCompletionHandler:"))
        return;
    void (^done)(id_t) = ^(id_t tasks) {
        char alive[ATTBG_MAX][64]; int na = 0;
        for (unsigned long i = 0; tasks && i < countOf(tasks); i++) {
            id_t t = atIndex(tasks, i);
            const char *k = utf8(m0(t, "taskDescription"));
            if (!k[0] || strncmp(k, "att-", 4)) continue;
            attLock();
            int known = attFindLocked(k) != NULL;
            attUnlock();
            if (!known) {   /* job 已删（取消/超时明示）的残任务收掉 */
                if (respondsTo(t, "cancel")) v0(t, "cancel");
                continue;
            }
            if (na < ATTBG_MAX) snprintf(alive[na++], 64, "%s", k);
        }
        AttBgJob restart[ATTBG_MAX]; int nr = 0;
        attLock();
        for (int i = 0; i < g_attJobN; i++) {
            AttBgJob *j = &g_attJobs[i];
            if (j->state != 0) continue;
            int found = 0;
            for (int a = 0; a < na; a++)
                if (!strcmp(alive[a], j->key)) found = 1;
            if (!found && nr < ATTBG_MAX) restart[nr++] = *j;
        }
        attUnlock();
        for (int i = 0; i < nr; i++) {
            crumbLog("附件后台下载对账重发起 key=%s", restart[i].key);
            attStartTask(&restart[i]);
        }
        attOnMain(^{ attProcessMain(); });
    };
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
        g_attSession, S("getAllTasksWithCompletionHandler:"),
        _Block_copy(done));
}
/* 主线程收尾：仅前台执行 UI 去向；后台下完的先落盘 state=1，
   回前台（DidBecomeActive/对账）补记录+去向，不丢已下载状态。 */
static void attProcessMain(void) {
    if (!attAppActive()) return;
    attLock(); attLoadLocked();
    /* 进程被杀后恢复：未挂 UI 的 job 重新挂胶囊显百分比/状态 */
    if (!g_dbDlActive) {
        for (int i = 0; i < g_attJobN; i++) {
            AttBgJob *j = &g_attJobs[i];
            if (j->adopted) continue;
            j->adopted = 1;
            char adoptKey[64], adoptName[200];
            snprintf(adoptKey, sizeof(adoptKey), "%s", j->key);
            snprintf(adoptName, sizeof(adoptName), "%s", j->name);
            attUnlock();
            int gen = dbDlBegin(adoptName, "", -1, -1);
            attLock();
            j = attFindLocked(adoptKey);
            if (!j) { attUnlock(); return; }
            j->gen = gen; attSaveLocked();
            AttBgJob snap = *j;
            attUnlock();
            g_dbDlKind = snap.kind;
            snprintf(g_dbDlUrl, sizeof(g_dbDlUrl), "%s", snap.url);
            g_dbDlThenAlbum = (snap.thenAction == 2);
            g_dbDlThenPreview = (snap.thenAction == 3);
            if (snap.state == 0) attTouchUi(&snap);
            attLock();
            break;
        }
    }
    AttBgJob todo[ATTBG_MAX]; int nt = 0;
    for (int i = 0; i < g_attJobN && nt < ATTBG_MAX; i++)
        if (g_attJobs[i].state != 0) todo[nt++] = g_attJobs[i];
    attUnlock();
    for (int i = 0; i < nt; i++) {
        AttBgJob *j = &todo[i];
        int isCur = g_dbDlActive && j->gen == g_dbDlGen;
        if (j->state == 2 && j->retries < 2 && j->status < 400) {
            attLock();
            AttBgJob *live = attFindLocked(j->key);
            if (live && live->state == 2) {
                live->retries++; live->state = 0; attSaveLocked();
                *j = *live;
            }
            attUnlock();
            crumbLog("附件后台下载自动重试 key=%s 第%d次",
                     j->key, j->retries);
            if (attStartTask(j)) continue;
            j->retries = 99;   /* 重发起失败落明示，不循环 */
        }
        if (j->state == 1) {
            char tmp[MAX_PATH];
            snprintf(tmp, sizeof(tmp), "%s.bgtmp", j->dest);
            /* 存在性+完整性校验门把关（空文件由校验门拒绝） */
            const char *chk = access(tmp, F_OK) == 0 ? tmp : j->dest;
            char why[160] = "";
            int saveKind = g_dbDlKind, saveActive = g_dbDlActive;
            char saveName[200];
            snprintf(saveName, sizeof(saveName), "%s", g_dbDlName);
            g_dbDlKind = j->kind; g_dbDlActive = 1;
            snprintf(g_dbDlName, sizeof(g_dbDlName), "%s", j->name);
            int vok = access(chk, F_OK) == 0 &&
                dbDlVerifyComplete(chk, j->name,
                                   j->total > 0 ? j->total : dbFileSize(chk),
                                   why, sizeof(why));
            g_dbDlKind = saveKind; g_dbDlActive = saveActive;
            snprintf(g_dbDlName, sizeof(g_dbDlName), "%s", saveName);
            if (vok && chk == tmp) {
                unlink(j->dest);
                vok = rename(tmp, j->dest) == 0;
            }
            if (!vok) {
                unlink(tmp); unlink(j->dest);
                j->state = 2;
                snprintf(j->err, sizeof(j->err), "%s",
                         why[0] ? why : "下载内容不完整，已丢弃。");
            }
        }
        attLock(); attRemoveLocked(j->key); attUnlock();
        if (j->state == 1 && access(j->dest, F_OK) == 0) {
            /* 已下载状态落下载管理记录（url/种类随 job，不串话） */
            g_dbDlKind = j->kind;
            snprintf(g_dbDlUrl, sizeof(g_dbDlUrl), "%s", j->url);
            dlRecOnDone(j->dest, j->name);
            if (isCur) {
                int thenAlbum = j->thenAction == 2;
                int thenPreview = j->thenAction == 3;
                dbDlEnd(1);
                if (thenAlbum) {
                    if (j->kind == 3) dbSaveVideoToAlbum(j->dest);
                    else dbSaveImageToAlbum(j->dest);
                } else if (thenPreview) dbShowTextFile(j->dest, j->name);
                else dbDlFinishAsk(j->dest, j->name);
            } else if (j->thenAction == 2) {
                if (j->kind == 3) dbSaveVideoToAlbum(j->dest);
                else dbSaveImageToAlbum(j->dest);
            } else if (j->thenAction == 3) {
                dbShowTextFile(j->dest, j->name);
            } else {
                char t[260];
                snprintf(t, sizeof(t), "附件已下载：%s", j->name);
                dbNote(t);
            }
        } else if (isCur) {
            dbDlFail(j->err[0] ? j->err : "下载失败。");
        } else {
            dlRecOnFail(j->name, j->err[0] ? j->err : "下载失败。");
        }
    }
    /* 当前 job 仍在下：回前台刷新百分比与活动时刻防 tick 误杀 */
    if (g_dbDlActive) {
        attLock();
        for (int i = 0; i < g_attJobN; i++)
            if (g_attJobs[i].state == 0 &&
                g_attJobs[i].gen == g_dbDlGen) {
                AttBgJob snap = g_attJobs[i];
                attUnlock();
                attTouchUi(&snap);
                return;
            }
        attUnlock();
    }
}

/* ===== 3.0 URL 下载通道实现 =====
   真后台 downloadTask（上方引擎）带 cookie 头；进度走 dbDlTouch
   小字胶囊百分比；落 dlDir()（Documents/muse-downloads 或用户
   指定目录，文件 App 可见）；完成校验完整性后 dbDlFinishAsk
   （相册/跳转 IconPack/导入/分享）。data:/blob:/本地文件不走
   后台 session，口径不变。 */
static void dbDownloadUrl(const char *url, const char *name, int kind, int thenAction) {
    if (!url || !url[0]) { dbNote("这个附件没有可下载的链接"); return; }
    if (!strncmp(url, "data:", 5)) {
        /* build331 data:小图宿主链:旧版直交NSURLSession下载多半失败或
           落87字节占位还报成功进缓存。现宿主解码落盘过完整性门:
           占位小图删文件明示失败、不落缓存不算成功;真图才走完成去向 */
        const char *comma331 = strchr(url, ',');
        if (!comma331) { dbNote("data 附件格式不对，没下载"); return; }
        int isB64_331 = strstr(url, ";base64") &&
                        strstr(url, ";base64") < comma331;
        id_t data331 = NULL;
        if (isB64_331) {
            id_t b64s = ns(comma331 + 1);
            id_t alloc331 = m0(K("NSData"), "alloc");
            if (alloc331 && respondsTo(alloc331,
                    "initWithBase64EncodedString:options:"))
                data331 = ((id_t (*)(id_t, SEL_T, id_t, unsigned long))
                    objc_msgSend)(alloc331,
                    S("initWithBase64EncodedString:options:"), b64s, 1UL);
            if (data331) data331 = m0(data331, "autorelease");
        } else {
            id_t raw331 = ns(comma331 + 1);
            id_t dec331 = raw331 && respondsTo(raw331,
                "stringByRemovingPercentEncoding")
                ? m0(raw331, "stringByRemovingPercentEncoding") : raw331;
            if (dec331 && respondsTo(dec331, "dataUsingEncoding:"))
                data331 = ((id_t (*)(id_t, SEL_T, unsigned long))
                    objc_msgSend)(dec331, S("dataUsingEncoding:"), 4UL);
        }
        if (!data331 || lengthOf(data331) == 0) {
            dbNote("data 附件解不出来，没下载");
            return;
        }
        int gen331 = dbDlBegin(name, "", -1, -1);
        (void)gen331;
        g_dbDlKind = kind;
        char dir331[MAX_PATH], dst331[MAX_PATH];
        dlDir(dir331, sizeof(dir331)); dbMkdirs(dir331);
        char safe331[180]; size_t si331 = 0;
        const char *nm331 = name && name[0] ? name : "附件";
        for (const char *q = nm331; *q && si331 < sizeof(safe331) - 1; q++)
            safe331[si331++] = (*q == '/' || *q == '\\' ||
                                (unsigned char)*q < 32) ? '_' : *q;
        safe331[si331] = 0;
        if (!safe331[0]) snprintf(safe331, sizeof(safe331), "附件");
        snprintf(dst331, sizeof(dst331), "%s/%s", dir331, safe331);
        if (access(dst331, F_OK) == 0) {
            char ts331[32]; dbTimeStamp(ts331, sizeof(ts331));
            const char *dot331 = strrchr(safe331, '.');
            if (dot331 && dot331 != safe331)
                snprintf(dst331, sizeof(dst331), "%s/%.*s-%s%s", dir331,
                         (int)(dot331 - safe331), safe331, ts331, dot331);
            else
                snprintf(dst331, sizeof(dst331), "%s/%s-%s", dir331,
                         safe331, ts331);
        }
        int wrote331 = respondsTo(data331, "writeToFile:atomically:") &&
            ((signed char (*)(id_t, SEL_T, id_t, signed char))objc_msgSend)(
                data331, S("writeToFile:atomically:"), ns(dst331), 1);
        char why331[160] = "";
        if (!wrote331 ||
            !dbDlVerifyComplete(dst331, nm331, (long long)lengthOf(data331),
                                why331, sizeof(why331))) {
            unlink(dst331);   /* 占位小图不留缓存文件 */
            crumbLog("build331 data附件拒绝落缓存 bytes=%lu why=%s",
                     lengthOf(data331), why331);
            dbDlFail(why331[0] ? why331 : "data 附件写入失败。");
            return;
        }
        dlRecOnDone(dst331, nm331);
        dbDlEnd(1);
        if (thenAction == 2) {
            if (kind == 3) dbSaveVideoToAlbum(dst331);
            else dbSaveImageToAlbum(dst331);
        } else if (thenAction == 3) dbShowTextFile(dst331, nm331);
        else dbDlFinishAsk(dst331, nm331);
        return;
    }
    if (!strncmp(url, "blob:", 5)) {
        dbNote("blob 附件无法直链下载，已交网页层处理");
        daCorePlayBlobCurrent();
        return;
    }
    if (url[0] == '/') {   /* 本地文件:直接走完成去向 */
        dbDlFinishAsk(url, name && name[0] ? name : "附件");
        return;
    }
    int gen = dbDlBegin(name, "", -1, -1);
    g_dbDlKind = kind;
    snprintf(g_dbDlUrl, sizeof(g_dbDlUrl), "%s", url);
    g_dbDlThenAlbum = (thenAction == 2);
    g_dbDlThenPreview = (thenAction == 3);
    /* 真后台：job 落盘后交 background session，切后台/进程被杀
       系统继续下；同 URL 已在下则续挂现有 job 显百分比不重复下 */
    attLock(); attLoadLocked();
    for (int i = 0; i < g_attJobN; i++) {
        AttBgJob *j = &g_attJobs[i];
        if (j->state == 0 && !strcmp(j->url, url)) {
            j->gen = gen; j->kind = kind; j->thenAction = thenAction;
            j->adopted = 1;
            AttBgJob snap = *j;
            attSaveLocked(); attUnlock();
            attTouchUi(&snap);
            crumbLog("附件后台下载续挂已有job key=%s gen=%d %lld/%lld",
                     snap.key, gen, snap.got, snap.total);
            return;
        }
    }
    if (g_attJobN >= ATTBG_MAX) {
        attUnlock();
        dbDlFail("后台下载队列已满，等现有附件下完再试。");
        return;
    }
    AttBgJob *j = &g_attJobs[g_attJobN++];
    memset(j, 0, sizeof(*j));
    snprintf(j->key, sizeof(j->key), "att-%lld-%d",
             (long long)time(NULL), ++g_attSeq);
    j->gen = gen; j->kind = kind; j->thenAction = thenAction;
    j->state = 0; j->adopted = 1;
    snprintf(j->url, sizeof(j->url), "%s", url);
    snprintf(j->name, sizeof(j->name), "%s",
             name && name[0] ? name : "附件");
    attUnlock();
    /* 预定 dest：文件名清洗、同名加时间戳不覆盖（原完成时口径前移，
       下完 didFinish 直接搬入、已下载状态有确切落点） */
    char dir[MAX_PATH], safe[180]; size_t si = 0;
    dlDir(dir, sizeof(dir)); dbMkdirs(dir);
    for (const char *q = j->name; *q && si < sizeof(safe) - 1; q++)
        safe[si++] = (*q == '/' || *q == '\\' ||
                      (unsigned char)*q < 32) ? '_' : *q;
    safe[si] = 0;
    if (!safe[0] || !strcmp(safe, ".") || !strcmp(safe, ".."))
        snprintf(safe, sizeof(safe), "附件");
    attLock();
    snprintf(j->dest, sizeof(j->dest), "%s/%s", dir, safe);
    if (access(j->dest, F_OK) == 0) {
        char ts[32]; dbTimeStamp(ts, sizeof(ts));
        const char *dot = strrchr(safe, '.');
        if (dot && dot != safe)
            snprintf(j->dest, sizeof(j->dest), "%s/%.*s-%s%s", dir,
                     (int)(dot - safe), safe, ts, dot);
        else
            snprintf(j->dest, sizeof(j->dest), "%s/%s-%s", dir, safe, ts);
    }
    AttBgJob snap = *j;
    attSaveLocked(); attUnlock();
    if (!attStartTask(&snap)) {
        attLock(); attRemoveLocked(snap.key); attUnlock();
        dbDlFail("下载通道不可用（后台 session 建失败）。");
        return;
    }
    crumbLog("附件真后台下载开始 gen=%d key=%s name=%s id=%s",
             gen, snap.key, snap.name, ATTBG_ID);
}
