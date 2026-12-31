/* 2.5:发现页整页删除(桌面预览/方案详情/清单合并/图片拼接/精选展示/
   三步上手+Dock壁纸/深色版/裁切孤儿工具)。onDiscAction 只保留线路管理
   VPN 分发(19模块按钮绑 doDiscAction: tag180-195/>=1000),其余分支随发现页删。 */
static void stShowPanelAnchor(id_t anchor);   /* 35b 失效扫描单页 */
static void dlShow(void);
static void dbOpenPhotoPickerEx(int mode, int limit, int dest); /* 36相册选图 */                     /* 35e 下载管理(通用功能) */
/* ---------- 2.5 数据概览(维护页健康卡/我的页概览卡共用同一数据源) ----------
   计数口径:ID条数=dbEntryCount(SQLite id_entries,同查ID页已入库);
   未确认=g_pendN;图标包=g_packN(packsScan后);绑定=g_mapN(bindings表载入)。
   只读现成 API,不新算一套,避免三处数字对不上。 */
static id_t g_maintStatLab[4];   /* ID条数/未确认/图标包/绑定 */
static id_t g_mineStatLab[4];
static void fmtStat(char *b, size_t cap, int n) {
    if (n >= 10000) snprintf(b, cap, "%.1f万", n / 10000.0);
    else snprintf(b, cap, "%d", n);
}
/* stats去副作用:statsFill纯读只写label;扫描/载入/写文件只在
   statsLoadExplicit(显式刷新,切页settle后延时调度,不卡动画)里发生 */
static int g_statsIds = -1;
static double g_statsAt = 0, g_packsAt = 0;
static int g_statsLoadScheduled;
static id_t g_statsRetained[8];   /* labs保活登记:指针变化时配平release */
static void statsLabsRetain(id_t labs[4], int base) {
    for (int i = 0; i < 4; i++) {
        if (g_statsRetained[base + i] == labs[i]) continue;
        if (labs[i]) v0(labs[i], "retain");
        if (g_statsRetained[base + i]) v0(g_statsRetained[base + i], "release");
        g_statsRetained[base + i] = labs[i];
    }
}
static void statsFill(id_t labs[4]) {
    if (!labs[0]) return;
    statsLabsRetain(labs, labs == g_mineStatLab ? 4 : 0);
    char b[64];
    if (g_statsIds < 0) v1(labs[0], "setText:", ns("–"));   /* 未载入不假0 */
    else { fmtStat(b, sizeof(b), g_statsIds); v1(labs[0], "setText:", ns(b)); }
    if (labs[1]) {
        fmtStat(b, sizeof(b), g_pendN);  v1(labs[1], "setText:", ns(b));
        v1(labs[1], "setTextColor:", ceAccent());
    }
    if (labs[2]) { fmtStat(b, sizeof(b), g_packN);  v1(labs[2], "setText:", ns(b)); }
    if (labs[3]) { fmtStat(b, sizeof(b), g_mapN);   v1(labs[3], "setText:", ns(b)); }
}
static id_t g_maintStaleLab;
static void stLastScanInfo(long long *when, int *gone, int *total);
static void statsLoadExplicit(void) {
    double nowT = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (g_statsIds < 0 || nowT - g_statsAt >= 60.0) {
        g_statsAt = nowT;
        pendLoad(); mapLoad();
        char path[MAX_PATH]; dbPath(path, sizeof(path));
        int c = dbEntryCount(path);
        if (c >= 0) g_statsIds = c;   /* 失败保留旧值,不显-1不恒重试 */
    }
    if (g_packsAt == 0 || nowT - g_packsAt >= 120.0) {
        g_packsAt = nowT;   /* 0包也缓存,不每次切页全扫 */
        packsScan();
    }
}
static void maintRefreshStats(void);
static void statsExplicitAction(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_statsLoadScheduled = 0;
    statsLoadExplicit();
    maintRefreshStats();
    statsFill(g_mineStatLab);
}
static void statsScheduleExplicit(void) {
    if (g_statsLoadScheduled || !g_actionTarget) return;
    double nowT = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    int need = g_statsAt == 0 || nowT - g_statsAt >= 60.0 ||
               g_packsAt == 0 || nowT - g_packsAt >= 120.0;
    if (!need) return;
    void *cls = object_getClass(g_actionTarget);
    if (!cls) return;
    if (!class_getInstanceMethod(cls, S("doStatsExplicitLoad:")))
        class_addMethod(cls, S("doStatsExplicitLoad:"),
                        (void *)statsExplicitAction, "v24@0:8@16");
    if (!respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        return;
    g_statsLoadScheduled = 1;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("doStatsExplicitLoad:"), NULL, 0.45);
}
static void maintRefreshStats(void) {
    statsFill(g_maintStatLab);          /* 纯读展示 */
    statsScheduleExplicit();            /* 显式刷新延时触发 */
    long long when = 0; int gone = 0, total = 0;
    stLastScanInfo(&when, &gone, &total);
    if (g_maintStatLab[2]) {   /* 维护hero第三格=失效待处理,不依赖staleLab存在 */
        statsLabsRetain(g_maintStatLab, 0);
        if (!when) v1(g_maintStatLab[2], "setText:", ns("–"));
        else { char gb[64]; fmtStat(gb, sizeof(gb), gone);
               v1(g_maintStatLab[2], "setText:", ns(gb)); }
        v1(g_maintStatLab[2], "setTextColor:", ceAccent());
    }
    if (!g_maintStaleLab) return;
    char b[200];
    if (!when) snprintf(b, sizeof(b), "还没扫过，点开扫一次看看 ID 库有没有失效");
    else {
        long long days = ((long long)time(NULL) - when) / 86400;
        if (days < 0) days = 0;
        if (gone > 0) snprintf(b, sizeof(b), "上次扫描 %lld 天前 · 失效 %d 条待处理，点开清理或换 ID", days, gone);
        else if (days >= 7) snprintf(b, sizeof(b), "上次扫描 %lld 天前 · 建议复查，ID 可能已变更", days);
        else snprintf(b, sizeof(b), "上次扫描 %lld 天前 · 无失效，ID 库健康", days);
    }
    v1(g_maintStaleLab, "setText:", ns(b));
    v1(g_maintStaleLab, "setTextColor:", gone > 0 ? ceRed() : ceMuted());
}
static void mineRefreshStats(void) { /* 纯读填充,载入走显式调度,不写日志 */
    statsFill(g_mineStatLab);
    statsScheduleExplicit();
}

static id_t g_acctCard;   /* 我的页顶部联系卡 */
static id_t acctField(id_t parent, double x, double y, double w, const char *ph, int secure) {
    id_t f = initFrame(C("UITextField"), RECT(x, y, w, 40));
    v1(f, "setPlaceholder:", ns(ph));
    v1(f, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.08));
    v1(f, "setTextColor:", ceInk());
    v1Long(f, "setBorderStyle:", 0);
    v1Long(f, "setAutocorrectionType:", 1);
    v1Long(f, "setAutocapitalizationType:", 0);
    if (secure) vBool(f, "setSecureTextEntry:", 1);
    v1Long(f, "setReturnKeyType:", 9);   /* 默认完成，具体表单 wireReturn 再改 */
    glassField(f, 12);
    id_t lpad = initFrame(C("UIView"), RECT(0, 0, 12, 40));
    v1(f, "setLeftView:", lpad); v1Long(f, "setLeftViewMode:", 3);
    v1(parent, "addSubview:", f);
    return f;
}
/* 我的页顶部:联系作者内容直接展示(原弹窗整块移植,删入口行/关闭钮) */
static id_t g_contactCard;
static void buildAccountCard(void) {
    id_t card = g_acctCard; if (!card) return;
    if (g_contactCard != card) {   /* 裸指针保活:换卡配平release */
        v0(card, "retain");
        if (g_contactCard) v0(g_contactCard, "release");
        g_contactCard = card;
    }
    CGRect_t fr = frameOf(card); double cw = fr.size.w;
    newLabel(card, 4, 16, cw - 8, 26, "联系作者 / 使用反馈", 17, 0.38, ceInk());
    newLabel(card, 4, 50, cw - 8, 38,
             "使用问题、投稿都可以从这里联系作者。点按打开，长按复制。",
             13, 0.06, ceMuted());
    struct { const char *title; const char *sub; const char *icon; long tag; } rows[3] = {
        {"QQ 好友",  "530968131",   "ic_qq",        101},
        {"QQ 群",    "928618498",   "ic_qq_group",  103},
        {"酷安主页", "不是你怪蜀黍", "ic_coolapk",   102},
    };
    /* 三行合并为一个玻璃控件:单容器+行间发丝线,不再三张独立卡 */
    double rowW = cw, y = 96;
    id_t group = newCard(card, 0, y, rowW, 216, ceCard());
    roundView(group, CE_CARD_RADIUS);   /* 与玻璃形状同圆角,无双边白框 */
    for (int i = 0; i < 3; i++) {
        id_t row = initFrame(C("UIView"), RECT(0, i * 72, rowW, 72));
        v1(row, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        v1(group, "addSubview:", row);
        if (i > 0) {
            id_t sep = initFrame(C("UIView"), RECT(78, 0, rowW - 78 - 16, 0.5));
            v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.22));
            v1(row, "addSubview:", sep);
        }
        id_t iv = initFrame(C("UIImageView"), RECT(14, 12, 48, 48));
        id_t img = bundleImage(rows[i].icon, "png");
        if (img) v1(iv, "setImage:", img);
        else {
            v1(iv, "setBackgroundColor:", tinted(ceMineAccent(), 0.14) /* controlbg 图标底跟随我的页绿统一alpha */);
            id_t fl = newLabel(iv, 0, 13, 48, 22, i == 2 ? "酷" : "QQ", 15, 0.40, ceMineAccent());
            v1Long(fl, "setTextAlignment:", 1);
        }
        /* 头像完整显示:AspectFit 整图进框不裁切(旧 AspectFill 方图虽不裁,
           图标自带边距时仍显不全);底透明,圆角按图标比例 48*0.24 连续圆角 */
        if (img) v1(iv, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* controlbg 无图兜底保留图标底 */
        vBool(iv, "setOpaque:", 0);
        v1Long(iv, "setContentMode:", 1);   /* ScaleAspectFit */
        vBool(iv, "setClipsToBounds:", 1);
        id_t il = m0(iv, "layer");
        if (il) { mD(il, "setCornerRadius:", 11.5);
                  if (respondsTo(il, "setCornerCurve:")) v1(il, "setCornerCurve:", ns("continuous"));
                  vBool(il, "setMasksToBounds:", 1); }
        v1(row, "addSubview:", iv);
        newLabel(row, 78, 14, rowW - 78 - 36, 22, rows[i].title, 16, 0.38, ceInk());
        newLabel(row, 78, 39, rowW - 78 - 36, 20, rows[i].sub, 13, 0.06, ceMuted());
        newLabel(row, rowW - 34, 22, 20, 28, "›", 22, 0.2, ceMuted());
        id_t b = initFrame(C("UIButton"), RECT(0, 0, rowW, 72));
        v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        roundView(b, CE_CARD_RADIUS);
        /* 覆盖按钮无默认配置背景:清 configuration 防系统垫内嵌白矩形 */
        if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
        vBool(b, "setOpaque:", 0);
        mLong(b, "setTag:", rows[i].tag);
        { char ab[128]; snprintf(ab, sizeof(ab), "%s，%s，点按打开，长按复制", rows[i].title, rows[i].sub);
          v1(b, "setAccessibilityLabel:", ns(ab)); }
        if (g_actionTarget && respondsTo(g_actionTarget, "doContact:"))
            vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doContact:"), BTN_EVENT_TOUCH_UP);
        if (g_actionTarget && respondsTo(g_actionTarget, "doContactLongPress:")) {
            id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
            lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
                lp, S("initWithTarget:action:"), g_actionTarget, S("doContactLongPress:")) : NULL;
            if (lp) {
                mD(lp, "setMinimumPressDuration:", 0.45);
                vBool(lp, "setCancelsTouchesInView:", 1);
                v1(b, "addGestureRecognizer:", lp);
            }
        }
        v1(row, "addSubview:", b);
    }
    y += 216;
    newLabel(card, 4, y + 2, cw - 8, 20,
             "没装 QQ 时点按可能没反应，可长按复制号码手动搜索。",
             12.5, 0.06, ceMuted());
}

/* ---------- 我的页弹窗：收藏/下载、备份与还原、投稿、联系、危险确认 ----------
   全部在我的页内弹窗处理，不跳页；文件选择走 g_pickMode=6 与其他入口隔离。 */
static id_t g_mineMask, g_mineCard, g_mineNameF, g_mineAuthorF, g_mineFileLabel;
static id_t g_bgPreviewIV, g_bgScaleLab, g_bgScaleSlider, g_bgPreviewLab;
static id_t g_glassToneSlider, g_glassToneLab, g_glassSamples[32];
static id_t g_bgPageBtns[5];
/* 预览界面切换(2026-12-26 13:41用户:没看到切换到哪个界面预览):
   两预览共用当前预览页/分段胶囊/标注,默认 Muse 页(tab2) */
static int g_previewPage = 2, g_previewMode;   /* mode:0液态玻璃 1更换背景 */
static id_t g_previewMini, g_previewLab, g_previewSegBtns[5];
static id_t g_bgPreviewWrap, g_bgDefaultBg;
static double g_previewPW, g_previewPH;
static const char *g_previewNames[5] = {"查ID", "图标包", "Chat", "维护", "我的"}; /* dock.chat 预览页名同步 */
static double g_mineCardW, g_mineCardH;
static char g_submitPath[MAX_PATH], g_submitFile[200];
static int g_minePresented = 0;   /* build335 内容建完才展开 */
static void mineCloseModal(void) {
    g_minePresented = 0;
    dismissKeyboard();   /* 我的页弹窗关闭先收键盘 */
    if (g_mineMask) { dismissModal(g_mineMask, g_mineCard, NULL); g_mineMask = NULL; g_mineCard = NULL; }
    g_mineNameF = g_mineAuthorF = g_mineFileLabel = NULL;
    g_bgPreviewIV = g_bgScaleLab = g_bgScaleSlider = g_bgPreviewLab = NULL;
    g_glassToneSlider = g_glassToneLab = NULL;
    for (int i = 0; i < 32; i++) g_glassSamples[i] = NULL;
    for (int i = 0; i < 5; i++) { g_bgPageBtns[i] = NULL; g_previewSegBtns[i] = NULL; }
    g_previewMini = g_previewLab = g_bgPreviewWrap = g_bgDefaultBg = NULL;
}
static id_t mineOpenModal(const char *title, double cardH) {
    mineCloseModal();
    id_t host = topMostView();
    if (!host) return NULL;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    if (cardH > H - 120) cardH = H - 120;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_mineMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);
    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    newTap(bgBtn, "doMineAction:", 100);
    v1(mask, "addSubview:", bgBtn);
    double cw = W - 32; if (cw > 430.0) cw = 430.0; /* build272 等比适配:弹窗宽封顶居中 */ double cy = (H - cardH) / 2.0 - 16;
    if (cy < 44) cy = 44;
    double cardX = (W - cw) / 2.0;
    if (g_dbGenHostOn) {
        /* build335 通用内(Chat换背景)同 ctlConnectedCard 同心 frame:
           列表卡圆角24/展开卡32差8,四边外扩8(x4/w=W-8/顶listTop-8/
           底H-122),圆角数值不动;内容按 g_mineCardW/H 自适应 */
        double listTop = ceGenListTop(H);
        cardX = 4.0; cw = W - 8.0; cy = listTop - 8.0;
        cardH = (H - 114.0) - listTop;
    }
    id_t card = initFrame(C("UIView"), RECT(cardX, cy, cw, cardH)); /* build272 等比居中 */
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    v1(mask, "addSubview:", card);
    g_mineCard = card; g_mineCardW = cw; g_mineCardH = cardH;
    newLabel(card, 22, 18, cw - 90, 30, title, 20, 0.40, ceInk());
    /* build335 同心:关闭钮圆角18/卡32差14,右 inset14,声明高34
       实际36上移1,y15 时实际顶 inset14 */
    id_t xb = btnGhost("关闭", RECT(cw - 76, 15, 62, 34), 13.5);
    newTap(xb, "doMineAction:", 100);
    v1(card, "addSubview:", xb);
    /* build335 只建壳不展开:调用方内容建完调 minePresentModal,
       旧版先 present 后建内容,建内容耗时吃动画时钟=展开跳帧 */
    g_minePresented = 0;
    return card;
}
static void minePresentModal(void) {
    if (g_minePresented || !g_mineMask || !g_mineCard) return;
    g_minePresented = 1;
    presentModal(g_mineMask, g_mineCard, NULL);
}
static void mineShowFavorites(void) {
    packsScan();   /* 本地包以实际扫描为准，与发现页精选同口径 */
    id_t card = mineOpenModal("我的收藏 / 我的下载", 560);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 52, cw - 44, 36,
             "本地已有的图标包都在这里；服务器下载上线后，下载的包也会进这个列表。",
             13, 0.06, ceMuted());
    id_t sv = initFrame(C("UIScrollView"), RECT(0, 94, cw, ch - 170));
    kbScroll(sv);
    v1(sv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    styleScrollIndicator(sv, 4, 4, 2);
    v1(card, "addSubview:", sv);
    double y = 4;
    int localN = 0;
    for (int i = 0; i < g_packN; i++) {
        if (g_packDisabled[i]) continue;
        localN++;
        id_t rc = newCard(sv, 22, y, cw - 44, 58, ceCard());
        roundView(rc, CE_CARD_RADIUS);   /* 与 newCard 玻璃同圆角,无双边白框 */
        { id_t nl = newLabel(rc, 16, 8, cw - 76, 22, g_packName[i], 15, 0.34, ceInk());
          if (nl) { v1Long(nl, "setNumberOfLines:", 1); v1Long(nl, "setLineBreakMode:", 4); } }
        char sub[120];
        snprintf(sub, sizeof(sub), "%d 张 · 已在本地，去「图标包」页匹配使用", g_packIconN[i]);
        { id_t sl = newLabel(rc, 16, 32, cw - 76, 18, sub, 12, 0.06, ceMuted());
          if (sl) { v1Long(sl, "setNumberOfLines:", 1); v1Long(sl, "setLineBreakMode:", 4); } }
        y += 68;
    }
    if (localN == 0) {
        newLabel(sv, 22, y, cw - 44, 44,
                 "还没有本地图标包。去「图标包」页导入图标包 zip。",
                 13.5, 0.06, ceMuted());
        y += 52;
    }
    /* 商店目录里还没下载的：只展示状态，不放假下载按钮 */
    for (int i = 0; i < STORE_PACK_N; i++) {
        const StorePack *sp = &g_storePacks[i];
        if (storeLocalPackIdx(sp->name) >= 0 || sp->count <= 0) continue;
        id_t rc = newCard(sv, 22, y, cw - 44, 58, ceCard());
        roundView(rc, CE_CARD_RADIUS);   /* 与 newCard 玻璃同圆角,无双边白框 */
        { id_t nl = newLabel(rc, 16, 8, cw - 76, 22, sp->name, 15, 0.34, ceInk());
          if (nl) { v1Long(nl, "setNumberOfLines:", 1); v1Long(nl, "setLineBreakMode:", 4); } }
        char sub[200];
        snprintf(sub, sizeof(sub), "%d 张 · 未下载（服务器下载筹备中）", sp->count);
        { id_t sl = newLabel(rc, 16, 32, cw - 76, 18, sub, 12, 0.06, ceMuted());
          if (sl) { v1Long(sl, "setNumberOfLines:", 1); v1Long(sl, "setLineBreakMode:", 4); } }
        y += 68;
    }
    vSize(sv, "setContentSize:", (CGSize_t){cw, y + 8});
    id_t ok = btnPrimary("知道了", RECT(14, ch - 54, cw - 28, 44), 15);
    newTap(ok, "doMineAction:", 100);
    v1(card, "addSubview:", ok);
    minePresentModal();   /* build335 内容建完才展开 */
}
static void mineShowBackup(void) {
    id_t card = mineOpenModal("备份与还原", 400);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 56, cw - 44, 72,
             "备份：导出 ID 清单文件，换机或误删后能找回。\n"
             "还原：导入 App 名单文件，自动联网查询补回 ID。\n"
             "图标包本身请在「图标包」页导出 zip 另行保存。",
             13.5, 0.06, ceMuted());
    id_t b1 = btnPrimary("备份导出 ID 清单", RECT(22, 142, cw - 44, 46), 15);
    newTap(b1, "doMineAction:", 110);
    v1(card, "addSubview:", b1);
    id_t b2 = btnGhost("还原导入 App 名单", RECT(22, 200, cw - 44, 46), 15);
    newTap(b2, "doMineAction:", 111);
    v1(card, "addSubview:", b2);
    id_t ok = btnGhost("关闭", RECT(14, ch - 54, cw - 28, 44), 15);
    newTap(ok, "doMineAction:", 100);
    v1(card, "addSubview:", ok);
    minePresentModal();
}
static void mineShowSubmit(void) {
    id_t card = mineOpenModal("投稿上架", 540);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 54, cw - 44, 52,
             "把你的图标包 zip 投稿给作者，审核后上架精选。\n"
             "填好包名和作者，选文件后生成投稿包分享发送。",
             13, 0.06, ceMuted());
    g_mineNameF = acctField(card, 22, 116, cw - 44, "图标包名称（必填）", 0);
    wireReturn(g_mineNameF, "doMineReturn:", 4);     /* 下一项 */
    g_mineAuthorF = acctField(card, 22, 168, cw - 44, "作者昵称（必填）", 0);
    wireReturn(g_mineAuthorF, "doMineReturn:", 9);   /* 完成只收键盘，还要选文件 */
    id_t pick = btnGhost(g_submitFile[0] ? "重新选图标包文件" : "选图标包文件（zip）",
                         RECT(22, 224, cw - 44, 46), 15);
    newTap(pick, "doMineAction:", 120);
    v1(card, "addSubview:", pick);
    g_mineFileLabel = newLabel(card, 22, 280, cw - 44, 22,
        g_submitFile[0] ? g_submitFile : "还没选文件", 12.5, 0.06, ceMuted());
    newLabel(card, 22, 312, cw - 44, 64,
             "投稿包会生成到应用内并打开分享面板，\n"
             "通过 QQ / 微信发给作者即可（联系方式在「我的」页顶部）。",
             12.5, 0.06, ceMuted());
    id_t go = btnPrimary("生成投稿包并分享", RECT(14, ch - 54, cw - 28, 44), 15);
    newTap(go, "doMineAction:", 121);
    v1(card, "addSubview:", go);
    minePresentModal();
}
static void mineSubmitPickedURL(id_t url) {
    if (!url) return;
    if (respondsTo(url, "startAccessingSecurityScopedResource"))
        mBool0(url, "startAccessingSecurityScopedResource");
    id_t ps = respondsTo(url, "path") ? m0(url, "path") : NULL;
    const char *p = ps ? utf8(ps) : NULL;
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s", p ? p : "");
    /* Import 模式文件已复制进沙盒，路径在回调后仍可用；先抄路径再放行 */
    if (respondsTo(url, "stopAccessingSecurityScopedResource"))
        v0(url, "stopAccessingSecurityScopedResource");
    const char *ext = strrchr(path, '.');
    if (!path[0] || !ext || !strEqNoCase(ext + 1, "zip")) {
        g_submitPath[0] = 0; g_submitFile[0] = 0;
        if (g_mineFileLabel) v1(g_mineFileLabel, "setText:", ns("还没选文件（要 zip）"));
        showNotice("要选 zip 图标包", "投稿文件请选图标包 zip，图片请先打包再投稿。", 2);
        return;
    }
    snprintf(g_submitPath, sizeof(g_submitPath), "%s", path);
    const char *base = strrchr(path, '/');
    snprintf(g_submitFile, sizeof(g_submitFile), "已选：%s", base ? base + 1 : path);
    if (g_mineFileLabel) v1(g_mineFileLabel, "setText:", ns(g_submitFile));
}
static void onMineReturn(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    /* beta1死规矩:回车不自动跳下一框弹键盘,手动点作者框才弹 */
    dismissKeyboard();
}
static void mineDoSubmitShare(void) {
    dismissKeyboard();   /* 生成投稿包前收键盘，提示/分享不被盖 */
    const char *name = g_mineNameF ? utf8(m0(g_mineNameF, "text")) : NULL;
    const char *author = g_mineAuthorF ? utf8(m0(g_mineAuthorF, "text")) : NULL;
    char nameT[200] = {0}, authorT[120] = {0};
    if (name) snprintf(nameT, sizeof(nameT), "%s", name);
    if (author) snprintf(authorT, sizeof(authorT), "%s", author);
    for (char *q = nameT; *q; q++) if (*q == ' ' || *q == '\t') *q = 0; else break;
    for (char *q = authorT; *q; q++) if (*q == ' ' || *q == '\t') *q = 0; else break;
    if (!nameT[0]) { showNotice("还没填包名", "填上图标包名称再生成投稿包。", 2); return; }
    if (!authorT[0]) { showNotice("还没填作者", "填上作者昵称，上架时会署名。", 2); return; }
    if (!g_submitPath[0] || !fileOk(g_submitPath)) {
        showNotice("还没选文件", "先点「选图标包文件」选好 zip。", 2); return;
    }
    char safeName[120], safeAuthor[80];
    sanitizePackName(name, safeName, sizeof(safeName));
    sanitizePackName(author, safeAuthor, sizeof(safeAuthor));
    if (!g_exportsDir[0]) snprintf(g_exportsDir, sizeof(g_exportsDir), "%s/Documents/exports", g_root);
    mkdir(g_exportsDir, 0755);
    char dst[MAX_PATH], note[MAX_PATH];
    snprintf(dst, sizeof(dst), "%s/投稿_%s_%s.zip", g_exportsDir, safeName, safeAuthor);
    if (strcmp(dst, g_submitPath) == 0 || copySameInode(dst, g_submitPath)   /* 08:inode比对 */) {   /* 源就是同名旧投稿包，截断会毁源文件 */
        showNotice("换个包名", "选的文件和要生成的投稿包同名同位置，改包名或换文件再试。", 2);
        return;
    }
    snprintf(note, sizeof(note), "%s/投稿说明_%s.txt", g_exportsDir, safeName);
    /* 复制投稿 zip（流式，包再大也不整包进内存） */
    int in = open(g_submitPath, 0);
    int out = in >= 0 ? open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644) : -1;
    if (in < 0 || out < 0) {
        if (in >= 0) close(in);
        if (out >= 0) close(out);
        showNotice("生成失败", "投稿包没能写出来，换个文件再试。", 0);
        return;
    }
    long got; int wok = 1;
    unsigned char *cbuf = (unsigned char *)malloc(262144);   /* 私有缓冲,不与全局g_ioBuf并发互踩 */
    if (!cbuf) wok = 0;
    while (wok && (got = read(in, cbuf, 262144)) != 0) {
        if (got < 0) { if (errno == 4) continue; wok = 0; break; }   /* read失败不冒充复制完成 */
        long off = 0;
        while (off < got) {
            long w = write(out, cbuf + off, (size_t)(got - off));
            if (w < 0 && errno == 4) continue;
            if (w <= 0) { wok = 0; break; }
            off += w;
        }
    }
    free(cbuf);
    close(in); close(out);
    if (!wok) { showNotice("生成失败", "写入中途失败，检查存储空间后再试。", 0); return; }
    char txt[512];
    int tl = snprintf(txt, sizeof(txt),
        "IDIconStudio 图标包投稿\n包名：%s\n作者：%s\n文件：投稿_%s_%s.zip\n"
        "请把投稿 zip 和本说明一起发给作者，审核后上架精选。\n",
        name, author, safeName, safeAuthor);
    if (tl < 0) tl = 0;
    if (tl > (int)sizeof(txt) - 1) tl = (int)sizeof(txt) - 1;   /* snprintf 返回拟写长度，超长钳制防越界读 */
    int nf = open(note, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    int noteOk = 0;
    if (nf >= 0) { noteOk = write(nf, txt, (size_t)tl) == tl; close(nf); }
    if (!noteOk) { showNotice("生成失败", "投稿说明没写出来，检查存储空间后再试。", 0); return; }
    id_t arr[2] = {ns(dst), ns(note)};
    discSharePaths(arr, 2);
}
/* 联系弹窗内轻提示（不关弹窗）：长按复制后在弹窗底部浮一颗小胶囊，1.4 秒自动消失。
   长按闪退根因 contact.longcrash：pill 是 autorelease 视图，只靠父视图 retain；
   scheduleRemove 到时 removeFromSuperview 后 pill 即释放，但 g_contactToast 仍是
   非空悬空指针，下一次长按对已释放对象 cancel/remove = use-after-free 闪退
   （真机:长按这几个一会儿就闪退）。全局指针必须自己 retain 保活，
   替换时才 release，自动移除后指针仍有效、remove 只是空操作。 */
id_t g_contactToast = NULL;
static void contactToast(const char *text) {
    id_t hostCard = g_contactCard ? g_contactCard : g_mineCard;
    if (!hostCard) return;
    if (g_contactToast) {
        if (K("NSObject")) ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_contactToast, S("removeFromSuperview"), NULL);
        v0(g_contactToast, "removeFromSuperview");
        v0(g_contactToast, "release");   /* 平衡全局 retain,防悬空 contact.longcrash */
        g_contactToast = NULL;
    }
    CGRect_t hfr = frameOf(hostCard); double cw = hfr.size.w, ch = hfr.size.h;
    double tw = cw - 110; if (tw < 200) tw = cw - 44;
    id_t pill = initFrame(C("UIView"), RECT((cw - tw) / 2.0, ch - 54, tw, 36));
    /* 提示控件同其他控件 UI contact.toastglass:跟随「问问 Muse」常规白液态玻璃
       (ceWhite+白雾0.10+悬浮软影),不再深蓝饱和 tint 实心盘看着没液态、颜色不对 */
    applyGlass(pill, 18.0, ceCard(), 0.10, 0, ceCard());
    roundView(pill, 18);
    addShadow(pill, 0.10, 14.0, 4.0);   /* 同问问悬浮软影 */
    id_t l = initFrame(C("UILabel"), RECT(10, 0, tw - 20, 36));
    v1(l, "setText:", ns(text));
    v1(l, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.5, 0.26));
    v1(l, "setTextColor:", ceInk());   /* 白玻璃上墨字,同其他控件 contact.toastglass */
    v1Long(l, "setTextAlignment:", 1);
    vBool(l, "setAdjustsFontSizeToFitWidth:", 1);
    mD(l, "setMinimumScaleFactor:", 0.8);
    v1(pill, "addSubview:", l);
    v1(hostCard, "addSubview:", pill);
    g_contactToast = pill;
    v0(pill, "retain");   /* 全局保活:自动移除后不悬空 contact.longcrash */
    appLog("联系提示: 已复制提示白玻璃显示 contact.toastglass contact.longcrash");
    id_t layer = m0(pill, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t a = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_OPEN, 0, 0, 0);
        { id_t tf = ceEaseCurve(1);
          if (a && tf) v1(a, "setTimingFunction:", tf); }
        if (a) m2(layer, "addAnimation:forKey:", a, ns("toast.in"));
        /* 退场慢慢淡出不硬消失:模型定格0,backwards填充保持到1.1s再淡 */
        vFloat(layer, "setOpacity:", 0.0f);
        id_t o = basicAnim("opacity", numd(1.0), numd(0.0), CE_TOOL_CLOSE, 1.1, 0, 0);
        if (o) m2(layer, "addAnimation:forKey:", o, ns("toast.out"));
    }
    scheduleRemove(pill, 1.1 + CE_TOOL_CLOSE);
}
/* 联系行长按复制：QQ好友/群复制号码，酷安复制主页链接；不触发点按跳转 */
static void onContactLongPress(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || mLL(sender, "state") != 1) return;   /* 只在长按开始时触发一次 */
    id_t v = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    long tg = longTag(v);
    const char *copy = NULL, *msg = NULL;
    if (tg == 101)      { copy = "530968131";                        msg = "已复制 QQ 号 530968131"; }
    else if (tg == 103) { copy = "928618498";                        msg = "已复制 QQ 群号 928618498"; }
    else if (tg == 102) { copy = "https://www.coolapk.com/u/1783899"; msg = "已复制酷安主页链接"; }
    if (!copy) return;
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    if (pb && respondsTo(pb, "setString:")) v1(pb, "setString:", ns(copy));
    g_contactSuppressUntil =
        mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970") + 1.0;
    /* 触感反馈 */
    id_t gen = mLong(m0(K("UIImpactFeedbackGenerator"), "alloc"), "initWithStyle:", 1);
    if (gen) { v0(gen, "prepare"); v0(gen, "impactOccurred"); }
    /* 行闪一下作视觉反馈 */
    id_t row = (v && respondsTo(v, "superview")) ? m0(v, "superview") : NULL;
    id_t layer = row ? m0(row, "layer") : NULL;
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t a = basicAnim("opacity", numd(1.0), numd(0.5), 0.16, 0, 1, 0);
        if (a) m2(layer, "addAnimation:forKey:", a, ns("contact.flash"));
    }
    contactToast(msg);
}
/* 更换背景(2026-12-26 03:41用户定):放我的页。选图换背景、
   恢复默认、重启保留(自定义图存 Documents/custom-bg.jpg)。
   03:42:可选择应用到哪个界面(五页分别勾选,2.5扩五页),
   背景可缩放和预览(预览图双指捏合+滑块,缩放重启保留)。 */
/* 整页缩略复刻五页(液态玻璃/更换背景共用,防漂移):逐页静态复刻骨架
   标题->主卡/网格/气泡->dock,选中段随预览页同步;不建WKWebView。
   asSamples=1时玻璃件注册样本供滑杆实时重刷,否则定格当前效果。 */
static int g_miniAsSamples, g_miniSampleN;
static id_t miniBox(id_t wrap, double x, double y, double w, double h) {
    id_t v = initFrame(C("UIView"), RECT(x, y, w, h));
    v1(wrap, "addSubview:", v);
    if (g_miniAsSamples && g_miniSampleN < 32)
        g_glassSamples[g_miniSampleN++] = v;
    applyGlass(v, h / 2.0 > 18.0 ? 18.0 : h / 2.0, ceCard(), 0.10, 0, ceCard());
    return v;
}
static void miniText(id_t parent, double x, double y, double w, double h,
                     const char *t, double fs, double wt, id_t col, int center) {
    id_t l = newLabel(parent, x, y, w, h, t, fs, wt, col);
    if (l && center) v1Long(l, "setTextAlignment:", 1);
    if (l) vBool(l, "setAdjustsFontSizeToFitWidth:", 1);
}
static void miniDock(id_t wrap, double pw, double ph, int page) {
    double k = pw / 176.0;
    id_t dock = miniBox(wrap, 6*k, ph - 34*k, pw - 12*k, 28*k);
    const char *ds[5] = {"\u2315", "\u25a6", "\u25cf", "\u2713", "\u25cb"};
    double segW = (pw - 12*k) / 5.0;
    /* dock.wechat 预览同步:未选无底色全墨色,只选中一颗胶囊 */
    { id_t cap = initFrame(C("UIView"), RECT(page*segW + 1*k, 1*k, segW - 2*k, 26*k));
      if (cap) { v1(cap, "setBackgroundColor:",
                    ceDynA(0.845,0.845,0.845,0.82, 0.440,0.440,0.440,0.82)); /* dock.sel 预览同步 */
                 roundView(cap, 13*k); v1(dock, "addSubview:", cap); } }
    for (int i = 0; i < 5; i++) {
        miniText(dock, i*segW, 1*k, segW, 14*k, ds[i], 8*k+2, 0.30,
                 ceDynA(0.070,0.070,0.080,1.0, 0.960,0.960,0.970,1.0), 1);
        miniText(dock, i*segW, 15*k, segW, 11*k, g_previewNames[i], 6*k+1.5,
                 i == page ? 0.40 : 0.10,
                 ceDynA(0.070,0.070,0.080,1.0, 0.960,0.960,0.970,1.0), 1);
    }
}
static void miniTitle(id_t wrap, double pw, const char *t, const char *sub) {
    double k = pw / 176.0;
    miniText(wrap, 10*k, 10*k, pw - 20*k, 24*k, t, 15*k+3, 0.40, ceInk(), 0);
    miniText(wrap, 10*k, 36*k, pw - 20*k, 14*k, sub, 7.5*k+2, 0.06, ceMuted(), 0);
}
static void miniRow(id_t wrap, double pw, double y, const char *t, const char *sub) {
    double k = pw / 176.0;
    id_t r = miniBox(wrap, 8*k, y, pw - 16*k, 34*k);
    miniText(r, 10*k, 4*k, pw - 56*k, 15*k, t, 8.5*k+2, 0.30, ceInk(), 0);
    miniText(r, 10*k, 19*k, pw - 56*k, 12*k, sub, 7*k+2, 0.06, ceMuted(), 0);
    miniText(r, pw - 34*k, 9*k, 14*k, 16*k, "\u203a", 11*k+2, 0.30, ceMuted(), 1);
}
static void buildMiniPage(id_t wrap, double pw, double ph, int asSamples, int page) {
    double k = pw / 176.0;
    g_miniAsSamples = asSamples; g_miniSampleN = 0;
    if (asSamples) for (int i = 0; i < 32; i++) g_glassSamples[i] = NULL;
    if (page == 2) {   /* Muse:顶栏->气泡->输入栏,文字居中宽度合身 glass.preview.center */
        id_t b0 = miniBox(wrap, 8*k, 12*k, 26*k, 26*k);
        miniText(b0, 0, 4*k, 26*k, 18*k, "\u2630", 11*k+2, 0.30, ceAccent(), 1);
        id_t b1 = miniBox(wrap, pw/2 - 30*k, 12*k, 60*k, 26*k);
        miniText(b1, 0, 5*k, 60*k, 16*k, "Muse", 10*k+2, 0.34, ceInk(), 1);
        id_t b2 = miniBox(wrap, pw - 52*k, 12*k, 44*k, 26*k);
        miniText(b2, 0, 5*k, 44*k, 16*k, "网页版", 9*k+2, 0.30, ceAccent(), 1);
        const char *bub[4] = {"做 IconPack 图标包", "收到，正在生成预览",
                              "打包成 zip 发我", "已生成略缩图预览"};
        for (int i = 0; i < 4; i++) {
            int right = (i % 2 == 0);
            double bw = right ? 110*k : 126*k;
            id_t bb = miniBox(wrap, right ? pw - bw - 8*k : 8*k,
                              (64 + i * 48) * k, bw, 34*k);
            miniText(bb, 10*k, 9*k, bw - 16*k, 16*k, bub[i], 8.5*k+2, 0.10, ceInk(), 0);
        }
        id_t q1 = miniBox(wrap, 8*k, ph - 96*k, 58*k, 22*k);
        miniText(q1, 0, 4*k, 58*k, 14*k, "发送 ID 库", 8*k+2, 0.30, ceAccent(), 1);
        id_t q2 = miniBox(wrap, 72*k, ph - 96*k, 38*k, 22*k);
        miniText(q2, 0, 4*k, 38*k, 14*k, "图片", 8*k+2, 0.30, ceAccent(), 1);
        id_t in = miniBox(wrap, 8*k, ph - 68*k, pw - 52*k, 28*k);
        miniText(in, 10*k, 6*k, pw - 72*k, 16*k, "问问 Muse", 8.5*k+2, 0.06, ceMuted(), 0);
        id_t sd = miniBox(wrap, pw - 38*k, ph - 68*k, 28*k, 28*k);
        miniText(sd, 0, 4*k, 28*k, 20*k, "\u2191", 11*k+2, 0.34, ceAccent(), 1);
    } else if (page == 0) {   /* 查ID:区服胶囊+模式+搜索框+图标网格 */
        miniTitle(wrap, pw, "查 ID", "本地数据库 · 确认后才入库");
        const char *rg[5] = {"国区", "美区", "港区", "台区", "日区"};
        double rw = (pw - 16*k - 16*k) / 5.0;
        for (int i = 0; i < 5; i++) {
            id_t p = miniBox(wrap, 8*k + i * (rw + 4*k), 56*k, rw, 22*k);
            miniText(p, 0, 4*k, rw, 14*k, rg[i], 7.5*k+2, 0.30,
                     i == 0 ? ceAccent() : ceMuted(), 1);
        }
        const char *md[3] = {"推荐", "搜索", "我的库"};
        double mw = (pw - 16*k - 8*k) / 3.0;
        for (int i = 0; i < 3; i++) {
            id_t p = miniBox(wrap, 8*k + i * (mw + 4*k), 84*k, mw, 22*k);
            miniText(p, 0, 4*k, mw, 14*k, md[i], 8*k+2, 0.30,
                     i == 1 ? ceAccent() : ceMuted(), 1);
        }
        id_t sb = miniBox(wrap, 8*k, 114*k, pw - 62*k, 26*k);
        miniText(sb, 10*k, 5*k, pw - 82*k, 16*k, "输入应用名搜索", 8*k+2, 0.06, ceMuted(), 0);
        id_t go = miniBox(wrap, pw - 48*k, 114*k, 40*k, 26*k);
        miniText(go, 0, 5*k, 40*k, 16*k, "搜索", 8.5*k+2, 0.34, ceAccent(), 1);
        const char *apps[12] = {"微信", "QQ", "支付宝", "淘宝", "抖音", "微博",
                                "知乎", "B站", "高德", "美团", "京东", "网易云"};
        double cw2 = (pw - 16*k) / 4.0;
        for (int i = 0; i < 12; i++) {
            double gx = 8*k + (i % 4) * cw2, gy = (152 + (i / 4) * 56) * k;
            if (gy + 50*k > ph - 40*k) break;
            id_t ic = initFrame(C("UIView"), RECT(gx + cw2/2 - 15*k, gy, 30*k, 30*k));
            static const double cols[6][3] = {{0.20,0.78,0.35},{0.15,0.55,0.95},
                {0.10,0.45,0.95},{1.0,0.45,0.10},{0.10,0.10,0.12},{0.90,0.25,0.25}};
            v1(ic, "setBackgroundColor:",
               rgbd(cols[i % 6][0], cols[i % 6][1], cols[i % 6][2], 1.0));
            roundView(ic, 8*k);
            v1(wrap, "addSubview:", ic);
            miniText(wrap, gx, gy + 32*k, cw2, 13*k, apps[i], 7*k+2, 0.10, ceInk(), 1);
        }
    } else if (page == 1) {   /* 图标包:状态卡+包列表+导入导出 */
        miniTitle(wrap, pw, "图标包", "绑定 · 导入 · 导出");
        id_t hero = miniBox(wrap, 8*k, 56*k, pw - 16*k, 54*k);
        miniText(hero, 12*k, 6*k, pw - 40*k, 26*k, "128", 18*k+3, 0.40, ceInk(), 0);
        miniText(hero, 12*k, 34*k, pw - 40*k, 14*k, "已绑定图标 · 3 个图标包",
                 7.5*k+2, 0.06, ceMuted(), 0);
        miniRow(wrap, pw, 120*k, "百变自嘲熊", "365 张 · 已绑定");
        miniRow(wrap, pw, 160*k, "小八涂鸦风", "500 张 · 已绑定");
        miniRow(wrap, pw, 200*k, "奶油 3D", "200 张 · 未绑定");
        id_t ex = miniBox(wrap, 8*k, ph - 96*k, pw - 16*k, 26*k);
        miniText(ex, 0, 5*k, pw - 16*k, 16*k, "导出图标包", 9*k+2, 0.34, ceAccent(), 1);
        id_t im = miniBox(wrap, 8*k, ph - 64*k, pw - 16*k, 22*k);
        miniText(im, 0, 4*k, pw - 16*k, 14*k, "导入 zip", 8.5*k+2, 0.30, ceMuted(), 1);
    } else if (page == 3) {   /* 维护:健康大数字+失效扫描+工具行 */
        miniTitle(wrap, pw, "维护", "失效扫描 · 数据健康");
        id_t hero = miniBox(wrap, 8*k, 56*k, pw - 16*k, 54*k);
        miniText(hero, 12*k, 6*k, pw - 40*k, 26*k, "985", 18*k+3, 0.40, ceInk(), 0);
        miniText(hero, 12*k, 34*k, pw - 40*k, 14*k, "ID 库条数 · 失效 0 条",
                 7.5*k+2, 0.06, ceMuted(), 0);
        id_t sc = miniBox(wrap, 8*k, 120*k, pw - 16*k, 44*k);
        miniText(sc, 12*k, 5*k, pw - 90*k, 16*k, "失效扫描", 9.5*k+2, 0.34, ceInk(), 0);
        miniText(sc, 12*k, 23*k, pw - 90*k, 13*k, "上次扫描：今天",
                 7*k+2, 0.06, ceMuted(), 0);
        id_t go = miniBox(sc, pw - 76*k, 10*k, 52*k, 24*k);
        miniText(go, 0, 4*k, 52*k, 15*k, "开始扫描", 7.5*k+2, 0.34, ceAccent(), 1);
        miniRow(wrap, pw, 174*k, "备份与还原", "ID 库与绑定记录");
        miniRow(wrap, pw, 214*k, "图标包体检", "空图 · 尺寸 · 命名");
        miniRow(wrap, pw, 254*k, "清理缓存", "官网图标缓存");
    } else {   /* 我的:数据概览+分组行 */
        miniTitle(wrap, pw, "我的", "收藏下载 · 外观 · 关于");
        id_t hero = miniBox(wrap, 8*k, 56*k, pw - 16*k, 54*k);
        miniText(hero, 12*k, 6*k, pw - 40*k, 26*k, "985", 18*k+3, 0.40, ceInk(), 0);
        miniText(hero, 12*k, 34*k, pw - 40*k, 14*k, "数据概览 · ID 条数 · 3 个包",
                 7.5*k+2, 0.06, ceMuted(), 0);
        miniRow(wrap, pw, 120*k, "收藏与投稿", "本地图标包与投稿上架"); /* ai.db77 我的预览不显下载管理 */
        miniRow(wrap, pw, 160*k, "液态玻璃", "玻璃透明度");
        miniRow(wrap, pw, 200*k, "更换背景", "选图 · 应用界面");
        miniRow(wrap, pw, 240*k, "联系作者", "使用反馈");
    }
    miniDock(wrap, pw, ph, page);   /* dock 选中段随预览页同步 */
    g_miniAsSamples = 0;
}
/* 预览标注+分段同步:标注/选中段/缩略 dock 三者一致 */
static void previewSegSync(void) {
    for (int i = 0; i < 5; i++) if (g_previewSegBtns[i]) {
        int sel = (i == g_previewPage);
        if (!glassBtnConfig(g_previewSegBtns[i], g_previewNames[i], 13, sel ? 0.40 : 0.30,
                            0, sel ? ceAccent() : ceInk(),
                            sel ? ceAccent() : ceInk()))
            { applyGlass(g_previewSegBtns[i], 17.0, NULL, 0.0, 1, ceWhite());
              mCN(g_previewSegBtns[i], "setTitle:forState:", ns(g_previewNames[i]), 0); } /* legacy.previewseg 旧系统补字 */
        mCN(g_previewSegBtns[i], "setTitleColor:forState:",
            sel ? ceAccent() : ceInk(), 0);
        roundView(g_previewSegBtns[i], 17.0);
    }
    if (g_previewLab) {
        char b[160];
        if (g_previewMode == 1) {
            int applied = (bgPagesMask() & (1 << g_previewPage)) != 0;
            snprintf(b, sizeof(b), "预览 · %s 页 · %s", g_previewNames[g_previewPage],
                     !applied ? "未应用（默认背景）"
                     : (bgCurrentImage() ? "已应用自定义背景" : "已勾选 · 未选图"));
        } else {
            snprintf(b, sizeof(b), "预览 · %s 页", g_previewNames[g_previewPage]);
        }
        v1(g_previewLab, "setText:", ns(b));
    }
}
/* 切换预览页:重建缩略(样本先清防悬空)+CE_TOOL_PAGE 淡入轻位移 */
static void previewRebuild(int animate) {
    if (!g_previewMini) return;
    if (g_previewMode == 0)
        for (int i = 0; i < 32; i++) g_glassSamples[i] = NULL;
    id_t subs = m0(g_previewMini, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (long i = (long)n - 1; i >= 0; i--)
        v0(atIndex(subs, (unsigned long)i), "removeFromSuperview");
    if (g_previewMode == 1 && g_bgPreviewIV) {   /* 未勾选页显默认背景 */
        int applied = ((bgPagesMask() & (1 << g_previewPage)) != 0)
                      && bgCurrentImage() != NULL;
        vBool(g_bgPreviewIV, "setHidden:", applied ? 0 : 1);
        if (g_bgDefaultBg) vBool(g_bgDefaultBg, "setHidden:", applied ? 1 : 0);
    }
    buildMiniPage(g_previewMini, g_previewPW, g_previewPH,
                  g_previewMode == 0, g_previewPage);
    previewSegSync();
    if (animate) {
        id_t layer = m0(g_previewMini, "layer");
        if (layer && respondsTo(layer, "addAnimation:forKey:")) {
            id_t a = basicAnim("opacity", numd(0.25), numd(1.0), CE_TOOL_PAGE, 0, 0, 0);
            if (a) { id_t tf = ceEaseCurve(1); if (tf) v1(a, "setTimingFunction:", tf);
                     m2(layer, "addAnimation:forKey:", a, ns("preview.switch")); }
        }
    }
}
/* 分段胶囊一行(少按钮):五页名点选切换预览,不改任何设置 */
static void previewSegBuild(id_t card, double x, double y, double w) {
    double bw = (w - 16.0) / 5.0;
    for (int i = 0; i < 5; i++) {
        g_previewSegBtns[i] = btnGhost(g_previewNames[i],
                                      RECT(x + i * (bw + 4.0), y, bw, 34), 13);
        newTap(g_previewSegBtns[i], "doMineAction:", 190 + i);
        v1(card, "addSubview:", g_previewSegBtns[i]);
    }
    previewSegSync();
}
static void bgPreviewSync(void) {
    double sc = bgScaleVal();
    if (g_bgPreviewIV) {
        CGAffine_t t = {sc, 0, 0, sc, 0, 0};
        ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(g_bgPreviewIV, S("setTransform:"), t);
    }
    if (g_bgScaleLab) { char b[40]; snprintf(b, sizeof(b), "缩放 %.0f%%", sc * 100.0); v1(g_bgScaleLab, "setText:", ns(b)); }
    if (g_bgScaleSlider) vFloat(g_bgScaleSlider, "setValue:", (float)sc);
    static const char *names[5] = {"查ID", "图标包", "Chat", "维护", "我的"}; /* dock.chat 背景勾选钮同步 */
    int mask = bgPagesMask();
    for (int i = 0; i < 5; i++) if (g_bgPageBtns[i]) {
        char b[40]; snprintf(b, sizeof(b), "%s %s", (mask & (1 << i)) ? "☑" : "☐", names[i]);
        btnRetitle(g_bgPageBtns[i], b);
    }
    /* 仅勾选变化才重建缩略,缩放滑杆逐帧不重建 */
    static int lastMask = -1;
    if (g_previewMode == 1 && g_previewMini && mask != lastMask) {
        lastMask = mask; previewRebuild(0);
    } else if (g_previewMode == 1) previewSegSync();
    /* 标注「预览 · X 页 · 已应用/未应用」由 previewSegSync 统一写 */
}
static void onBgSlider(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; if (!sender) return;
    float v = ((float (*)(id_t, SEL_T))objc_msgSend)(sender, S("value"));
    bgSetScale(v); bgPreviewSync();
}
static void onBgPinch(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; if (!sender) return;
    static double base = 1.0;
    long state = mLL(sender, "state");
    double scale = mDouble(sender, "scale");
    if (state == 1) base = bgScaleVal();
    if (state == 1 || state == 2) { bgSetScale(base * scale); bgPreviewSync(); }
}
static void mineShowBackground(void) {
    id_t card = mineOpenModal("更换背景", 700);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 52, cw - 44, 40,
             bgIsCustom() ? "当前自定义背景 · 重启保留" : "当前默认背景 · 选图后重启保留",
             13.5, 0.06, ceMuted());
    /* 整页预览(2026-12-26用户纠正:不是空矩形/截部分):背景铺满整页,
       上盖Claude整页缩略(顶栏到dock),缩放滑杆/捏合实时联动肉眼明显 */
    double ph = ch - 438.0; if (ph < 100.0) ph = 100.0; /* build332 小屏预览缩高,不压下方滑杆/按钮 */
    double pw = ph * 0.46, px = (cw - pw) / 2.0, py = 92;
    id_t wrap = initFrame(C("UIView"), RECT(px, py, pw, ph));
    vBool(wrap, "setClipsToBounds:", 1); roundView(wrap, 22);
    v1(wrap, "setBackgroundColor:", ceSoft());
    v1(card, "addSubview:", wrap);
    /* 默认背景层常驻:未勾选页预览显默认渐变并标注未应用 */
    g_bgDefaultBg = initFrame(C("UIView"), RECT(0, 0, pw, ph));
    vBool(g_bgDefaultBg, "setUserInteractionEnabled:", 0);
    v1(wrap, "addSubview:", g_bgDefaultBg);
    installBreathBackground(g_bgDefaultBg, pw, ph);
    g_bgPreviewIV = initFrame(C("UIImageView"), RECT(0, 0, pw, ph));
    id_t img = bgCurrentImage();
    if (img) v1(g_bgPreviewIV, "setImage:", img);
    v1Long(g_bgPreviewIV, "setContentMode:", 2);
    vBool(g_bgPreviewIV, "setUserInteractionEnabled:", 1);
    v1(wrap, "addSubview:", g_bgPreviewIV);
    g_previewMode = 1; g_previewPage = 2;
    g_previewPW = pw; g_previewPH = ph; g_bgPreviewWrap = wrap;
    g_previewMini = initFrame(C("UIView"), RECT(0, 0, pw, ph));
    v1(g_previewMini, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_previewMini, "setOpaque:", 0);
    vBool(g_previewMini, "setUserInteractionEnabled:", 0);   /* 捏合手势穿透到wrap */
    v1(wrap, "addSubview:", g_previewMini);
    g_previewLab = newLabel(card, 22, py + ph + 6, cw - 44, 20, "", 12.5, 0.30, ceAccent());
    if (g_previewLab) v1Long(g_previewLab, "setTextAlignment:", 1);
    g_bgPreviewLab = g_previewLab;
    previewSegBuild(card, 22, py + ph + 30, cw - 44);   /* 点页名切换预览,不改勾选 */
    previewRebuild(0);
    if (g_actionTarget && K("UIPinchGestureRecognizer")) {
        id_t pinch = m0(K("UIPinchGestureRecognizer"), "alloc");
        pinch = pinch ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            pinch, S("initWithTarget:action:"), g_actionTarget, S("doBgPinch:")) : NULL;
        if (pinch) v1(wrap, "addGestureRecognizer:", pinch);
    }
    double y = py + ph + 74;
    g_bgScaleLab = newLabel(card, 22, y, 90, 22, "", 13.5, 0.30, ceInk());
    g_bgScaleSlider = initFrame(C("UISlider"), RECT(112, y - 4, cw - 134, 30));
    vFloat(g_bgScaleSlider, "setMinimumValue:", 1.0f);
    vFloat(g_bgScaleSlider, "setMaximumValue:", 2.0f);
    vBool(g_bgScaleSlider, "setContinuous:", 1);
    v1(g_bgScaleSlider, "setMinimumTrackTintColor:", ceAccent());
    if (g_actionTarget)
        vTarget(g_bgScaleSlider, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doBgSlider:"), 4096UL);
    v1(card, "addSubview:", g_bgScaleSlider);
    y += 36;
    newLabel(card, 22, y, cw - 44, 22, "应用到界面（分别勾选）", 13.5, 0.30, ceInk());
    y += 28;
    double bw4 = (cw - 44 - 32) / 5.0;
    for (int i = 0; i < 5; i++) {
        g_bgPageBtns[i] = btnGhost("", RECT(22 + i * (bw4 + 8), y, bw4, CE_BTN_H), CE_BTN_FS);
        newTap(g_bgPageBtns[i], "doMineAction:", 160 + i);
        v1(card, "addSubview:", g_bgPageBtns[i]);
    }
    y += CE_BTN_H + 14;
    double bw = (cw - 44 - 12) / 2.0;
    id_t b1 = btnPrimary("选图换背景", RECT(22, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(b1, "doMineAction:", 150);
    v1(card, "addSubview:", b1);
    id_t b2 = btnGhost("恢复默认", RECT(22 + bw + 12, y, bw, CE_BTN_H), CE_BTN_FS);
    newTap(b2, "doMineAction:", 151);
    v1(card, "addSubview:", b2);
    id_t ok = btnGhost("关闭", RECT(14, ch - 54, cw - 28, 44), 15);
    newTap(ok, "doMineAction:", 100);
    v1(card, "addSubview:", ok);
    bgPreviewSync();
    minePresentModal();
}
/* 液态玻璃效果调整(2026-12-26 04:00用户定):我的页滑杆透明<->色调,
   实时预览(样本+全局玻璃同步),全局调整,重启保留,恢复默认。 */
static void glassTonePreviewSync(void) {
    double t = glassToneVal();
    if (g_glassToneSlider) vFloat(g_glassToneSlider, "setValue:", (float)t);
    if (g_glassToneLab) {
        char b[64];
        snprintf(b, sizeof(b), "%s %.0f%%", t < 0.5 ? "透明" : (t > 0.5 ? "色调" : "默认"),
                 t * 100.0);
        v1(g_glassToneLab, "setText:", ns(b));
    }
    for (int i = 0; i < 32; i++) if (g_glassSamples[i])
        applyGlass(g_glassSamples[i], 20.0, ceCard(), 0.10, 0, ceCard());
}
static void glassToneGlobalRefresh(void) {
    if (g_rootView) refreshGlassTree(g_rootView);
    if (g_iconPageVC && respondsTo(g_iconPageVC, "view"))
        refreshGlassTree(m0(g_iconPageVC, "view"));
}
static void onGlassToneSlider(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; if (!sender) return;
    float v = ((float (*)(id_t, SEL_T))objc_msgSend)(sender, S("value"));
    static double lastRef = -1.0; static double lastVal = -1.0;
    glassToneSet(v); glassTonePreviewSync();   /* 样本实时预览 */
    if (fabs(v - lastVal) < 0.0005) glassToneFlush();  /* 松手同值回调:立即落盘 */
    lastVal = v;
    if (lastRef < 0 || fabs(v - lastRef) >= 0.02) {   /* 全局量化刷新防拖动卡 */
        lastRef = v; glassToneGlobalRefresh();
    }
}
static void mineShowGlassTone(void) {
    id_t card = mineOpenModal("液态玻璃", 700);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 50, cw - 44, 36,
             "\u201c透明\u201d更通透，\u201c色调\u201d可增加不透明度，提升内容和控制项的对比度。",
             13, 0.06, ceMuted());
    /* 整页预览(2026-12-26用户纠正:整个Claude页做预览,不是截部分/散按钮拼贴):
       顶栏->气泡->输入栏->dock五页完整等比缩略(宽高比0.46)居中,静态复刻
       不建WKWebView;全部玻璃件注册样本,滑杆拖动实时全量跟随。 */
    double ph = ch - 406.0; if (ph < 100.0) ph = 100.0; /* build332 同上 */
    double pw = ph * 0.46, px = (cw - pw) / 2.0, py = 92.0;
    double k = pw / 176.0;   /* 缩略缩放系数,内部按176宽逻辑页排版 */
    id_t wrap = initFrame(C("UIView"), RECT(px, py, pw, ph));
    vBool(wrap, "setClipsToBounds:", 1); roundView(wrap, 24.0 * k + 6.0);
    v1(wrap, "setBackgroundColor:", rgbd(0.45, 0.68, 0.92, 1.0));
    v1(card, "addSubview:", wrap);
    installBreathBackground(wrap, pw, ph);
    g_previewMode = 0; g_previewPage = 2;
    g_previewPW = pw; g_previewPH = ph;
    g_previewMini = initFrame(C("UIView"), RECT(0, 0, pw, ph));
    v1(g_previewMini, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_previewMini, "setOpaque:", 0);
    vBool(g_previewMini, "setUserInteractionEnabled:", 0);
    v1(wrap, "addSubview:", g_previewMini);
    g_previewLab = newLabel(card, 22, py + ph + 6, cw - 44, 20, "", 12.5, 0.30, ceAccent());
    if (g_previewLab) v1Long(g_previewLab, "setTextAlignment:", 1);
    previewSegBuild(card, 22, py + ph + 30, cw - 44);
    previewRebuild(0);   /* 默认预览 Muse 页,滑杆任一页实时联动样本 */
    double y = py + ph + 78;
    newLabel(card, 22, y, 60, 22, "透明", 13.5, 0.30, ceInk());
    g_glassToneLab = newLabel(card, cw / 2 - 50, y, 100, 22, "", 13.5, 0.30, ceAccent());
    if (g_glassToneLab) v1Long(g_glassToneLab, "setTextAlignment:", 1);
    { id_t rl = newLabel(card, cw - 82, y, 60, 22, "色调", 13.5, 0.30, ceInk());
      if (rl) v1Long(rl, "setTextAlignment:", 2); }
    y += 30;
    g_glassToneSlider = initFrame(C("UISlider"), RECT(22, y, cw - 44, 36));
    vFloat(g_glassToneSlider, "setMinimumValue:", 0.0f);
    vFloat(g_glassToneSlider, "setMaximumValue:", 1.0f);
    vBool(g_glassToneSlider, "setContinuous:", 1);
    v1(g_glassToneSlider, "setMinimumTrackTintColor:", ceAccent());
    if (g_actionTarget)
        /* valueChanged实时+松手(touchUpInside/Outside)立即落盘 */
        vTarget(g_glassToneSlider, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doGlassToneSlider:"), 4096UL | 64UL | 128UL);
    v1(card, "addSubview:", g_glassToneSlider);
    y += 52;
    newLabel(card, 22, y, cw - 44, 22, "全局生效 · 重启保留 · 与系统液态玻璃设置叠加", 12.5, 0.06, ceMuted());
    id_t b2 = btnGhost("恢复默认", RECT(22, ch - 118, cw - 44, CE_BTN_H), CE_BTN_FS);
    newTap(b2, "doMineAction:", 170);
    v1(card, "addSubview:", b2);
    id_t ok = btnPrimary("完成", RECT(14, ch - 54, cw - 28, 44), 15);
    newTap(ok, "doMineAction:", 100);
    v1(card, "addSubview:", ok);
    glassTonePreviewSync();
    minePresentModal();
}
static void mineShowDangerConfirm(int kind) {   /* 0清空ID库 1清除缓存 2重启App */
    id_t card = mineOpenModal(kind == 0 ? "清空 ID 库？" :
                              kind == 2 ? "重启 App？" : "清除缓存？", 330);
    if (!card) return;
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 60, cw - 44, 84,
             kind == 0
               ? "将清空全部已入库 ID、未确认结果和保存清单。\n清空前会自动备份到应用内，\n需要时可找回。图标包不受影响。"
               : kind == 2
               ? "将保存设置后自动重新加载：\n重建全部界面与聊天页资源，\n恢复当前页面和当前 AI，不退出 App。\n（iOS 不允许 App 自行杀进程重开，\n这是进程内软重启，登录态保留。）"
               : "将删除缓存的官网图标，下次显示时重新下载。\nID 库、图标包和绑定记录都不受影响。",
             13.5, 0.06, ceMuted());
    double bw = (cw - 28 - 12) / 2.0;   /* build335 同心 inset14 */
    id_t del = kind == 2
        ? btnPrimary("确认重启", RECT(14, ch - 54, bw, 44), 15)
        : btnDanger(kind == 0 ? "确认清空" : "确认清除", RECT(14, ch - 54, bw, 44), 15);
    newTap(del, "doMineAction:", kind == 0 ? 140 : kind == 2 ? 180 : 141);
    v1(card, "addSubview:", del);
    id_t cancel = btnSecondary("取消", RECT(14 + bw + 12, ch - 54, bw, 44), 15);
    newTap(cancel, "doMineAction:", 100);
    v1(card, "addSubview:", cancel);
    minePresentModal();
}
static void mineClearCache(void) {
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/appicons", g_exportsDir);
    int n = 0; long long bytes = 0;
    id_t fm = filesDefaultManager();
    id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:", ns(dir), NULL) : NULL;
    unsigned long cnt = list ? countOf(list) : 0;
    for (unsigned long i = 0; i < cnt; i++) {
        const char *nm = utf8(atIndex(list, i));
        if (!nm || !nm[0]) continue;
        char fp[MAX_PATH];
        snprintf(fp, sizeof(fp), "%s/%s", dir, nm);
        id_t attrs = fm ? m2(fm, "attributesOfItemAtPath:error:", ns(fp), NULL) : NULL;
        id_t fsz = attrs ? m1(attrs, "objectForKey:", ns("NSFileSize")) : NULL;
        if (unlink(fp) == 0) { n++; if (fsz) bytes += (long long)mLL(fsz, "longLongValue"); }
    }
    id_t tc = thumbCache();
    if (tc && respondsTo(tc, "removeAllObjects")) v0(tc, "removeAllObjects");
    g_fetchFailN = 0; memset(g_fetchFailAt, 0, sizeof(g_fetchFailAt));   /* 失败记录一并清，下次能重新拉图标 */
    rebuildHomeList();
    char buf[200];
    if (n == 0) snprintf(buf, sizeof(buf), "缓存本来就是空的，没有可清的官网图标。");
    else snprintf(buf, sizeof(buf), "已清除 %d 张官网图标缓存（约 %.1f MB），下次显示自动重新下载。",
                  n, (double)bytes / 1048576.0);
    showNotice("缓存已清除", buf, 1);
}

/* ---------- 图标包体检(2.5新增,维护页) ----------
   解决:导出后才发现 manifest 混入/空图/尺寸不一/非法命名(如无点号ID
   在 IconPack 加载不了)返工。失效扫描查 ID 在架状态,体检查包内文件
   质量,两回事不重复。点开显式扫包后只读检查文件。 */
static void packHealthCheck(void) {
    /* 用户点开=显式刷新:扫包(含散图迁移)在此发生,注释与实现一致 */
    packsScan();
    g_packsAt = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    static char report[8192]; int w = 0;
    int packs = 0, files = 0, bad = 0, warn = 0, shown = 0;
    id_t fm = filesDefaultManager();
    for (int i = 0; i < g_packN; i++) {
        if (g_packDisabled[i] || !g_packPath[i][0]) continue;
        packs++;
        /* 命名检查只对raw(带ID原名)目录:clean副本已剥ID段,扫它必误报 */
        int hasRaw = g_packRawPath[i][0] != 0;
        const char *scanDir = hasRaw ? g_packRawPath[i] : g_packPath[i];
        id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:", ns(scanDir), NULL) : NULL;
        unsigned long n = list ? countOf(list) : 0;
        for (unsigned long k = 0; k < n; k++) {
            const char *name = utf8(atIndex(list, k));
            if (!name || name[0] == '.') continue;
            if (strEqNoCase(name, "manifest.csv") ||
                strEqNoCase(name, "manifest.json")) continue;
            char full[MAX_PATH];
            snprintf(full, sizeof(full), "%s/%s", scanDir, name);
            char isDir = 0;
            if (fm) ((char (*)(id_t, SEL_T, id_t, char *))objc_msgSend)(
                fm, S("fileExistsAtPath:isDirectory:"), ns(full), &isDir);
            if (isDir) continue;   /* 子目录不计文件(未分组根目录同理) */
            FILE *fp = fopen(full, "rb");
            if (!fp) continue;
            fseek(fp, 0, SEEK_END); long sz = ftell(fp); fseek(fp, 0, SEEK_SET);
            unsigned char hdr[24]; size_t hn = fread(hdr, 1, 24, fp); fclose(fp);
            files++;
            const char *issue = NULL; char detail[160] = "";
            int isWarn = 0;
            const char *dot = strrchr(name, '.');
            int isPng = dot && strEqNoCase(dot + 1, "png");
            int isImg = dot && (isPng || strEqNoCase(dot + 1, "jpg") ||
                                strEqNoCase(dot + 1, "jpeg") ||
                                strEqNoCase(dot + 1, "webp"));
            if (sz == 0) issue = "空文件";
            else if (!isImg) issue = "非图片文件（导出 icons-only 不带它，确认是否误混入）";
            else if (isPng && (hn < 24 || memcmp(hdr, "\x89PNG\r\n\x1a\n", 8) != 0 ||
                                memcmp(hdr + 12, "IHDR", 4) != 0))
                issue = "PNG 头损坏";
            else if (isPng) {
                unsigned pw = (hdr[16]<<24)|(hdr[17]<<16)|(hdr[18]<<8)|hdr[19];
                unsigned ph = (hdr[20]<<24)|(hdr[21]<<16)|(hdr[22]<<8)|hdr[23];
                if (pw != ph) { snprintf(detail, sizeof(detail), "尺寸 %ux%u 非正方形", pw, ph); issue = detail; }
                else if (pw != 256) {
                    snprintf(detail, sizeof(detail), "尺寸 %u 非 256（可缩放，仅提示）", pw);
                    issue = detail; isWarn = 1;
                } else if (hasRaw) {
                    char stem[160]; snprintf(stem, sizeof(stem), "%s", name);
                    char *d = strrchr(stem, '.'); if (d) *d = 0;
                    if (!strchr(stem, '.') && !strEqNoCase(stem, "CtClient"))
                        issue = "文件名无点号（非 Bundle ID 命名，IconPack 可能加载不了）";
                }
            }
            if (issue) {
                if (isWarn) warn++; else bad++;
                if (shown < 40 && w < (int)sizeof(report) - 260) {
                    w += snprintf(report + w, sizeof(report) - w,
                                  "· [%s] %s — %s%s\n", g_packName[i], name, issue,
                                  isWarn ? "（提示）" : "");
                    shown++;
                }
            }
        }
    }
    static char head[8448]; /* report8192+表头:旧256把体检明细截没 */
    if (packs == 0) snprintf(head, sizeof(head), "还没有图标包。去「图标包」页导入后再体检。");
    else if (files == 0) snprintf(head, sizeof(head),
        "查了 %d 个包，包内无图标文件，先导入图标再体检。", packs);
    else if (bad == 0 && warn == 0) snprintf(head, sizeof(head),
        "体检通过：%d 个包、%d 个文件，尺寸/命名/完整性都没问题。", packs, files);
    else if (bad == 0) snprintf(head, sizeof(head),
        "体检通过：%d 个包、%d 个文件，无损坏；%d 处尺寸提示（非256可缩放）：\n%s",
        packs, files, warn, report);
    else snprintf(head, sizeof(head),
        "查了 %d 个包、%d 个文件，发现 %d 处问题%s%s：\n%s",
        packs, files, bad, warn ? "（另有尺寸提示）" : "",
        bad + warn > shown ? "（只列前 40 处）" : "", report);
    id_t card = mineOpenModal("图标包体检", 560);
    if (!card) { showNotice("图标包体检", head, bad ? 2 : 1); return; }
    id_t scroll = initFrame(C("UIScrollView"), RECT(18, 56, g_mineCardW - 36, g_mineCardH - 140));
    v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(card, "addSubview:", scroll);
    id_t lab = newLabel(scroll, 4, 4, g_mineCardW - 44, 4000, head, 13.5, 0.06, ceInk());
    if (lab) { vBool(lab, "setAdjustsFontSizeToFitWidth:", 0);
               if (respondsTo(lab, "sizeToFit")) v0(lab, "sizeToFit"); }
    double lh = lab ? frameOf(lab).size.h + 16 : 200;
    vSize(scroll, "setContentSize:", (CGSize_t){g_mineCardW - 36, lh});
    id_t ok = btnGhost("关闭", RECT(14, g_mineCardH - 54, g_mineCardW - 28, 44), 15);
    newTap(ok, "doMineAction:", 100);
    v1(card, "addSubview:", ok);
    minePresentModal();
}


/* theme.settings 外观主题行副标题同步(2.7 面板已删,设置走 webui,
   原生我的页行只显当前模式+主题色) */
static void themeRowSync(void) {
    char buf[96]; ceThemeSubtitle(buf, sizeof(buf));
    if (g_ceThemeRowSub && respondsTo(g_ceThemeRowSub, "setText:"))
        v1(g_ceThemeRowSub, "setText:", ns(buf));
    if (g_ceThemeRowBtn) {
        char ab[160]; snprintf(ab, sizeof(ab), "外观主题，%s", buf);
        v1(g_ceThemeRowBtn, "setAccessibilityLabel:", ns(ab));
    }
}
static void appLogExport(void);   /* 日志导出（定义在 Muse块末尾） */
static void loginExportAsk(void); /* 登录态导出确认(26) */
static void loginExportDo(void);  /* 登录态导出执行(26) */
static void loginImportAsk(void); /* 登录态导入选文件(26) */
static void onMineRow(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    dismissKeyboard();
    long t = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    noteAnchor(sender);
    if (t == 0) mineShowFavorites();
    else if (t == 2) mineShowSubmit();
    else if (t == 8) mineShowBackground();   /* 更换背景放我的页 */
    else if (t == 9) mineShowGlassTone();    /* 液态玻璃放我的页 */
    else if (t == 10) mineShowDangerConfirm(2);   /* 重启App放我的页 */
    /* ai.db77 下载管理已移通用功能,我的页分发不保留 */
    else if (t == 14) loginExportAsk();  /* 登录态导出(先提醒含凭证) */
    else if (t == 15) loginImportAsk();  /* 登录态导入 */
    else if (t == 12) {   /* dock.hidetext 开关/整行点按都切换,带过渡动画 */
        int on = (sender && sender == g_dockTextSwitch &&
                  respondsTo(sender, "isOn"))
                     ? (mBool0(sender, "isOn") ? 1 : 0)
                     : !dockTextHidden();
        dockTextSet(on, 1);
    }
}
/* 维护页行分发(tag:0失效扫描 1备份还原 2清空ID库 3清除缓存 4日志导出) */
static void onMaintRow(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    dismissKeyboard();
    long t = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    noteAnchor(sender);
    if (t == 0) stShowPanelAnchor(sender);
    else if (t == 1) mineShowBackup();
    else if (t == 2) mineShowDangerConfirm(0);
    else if (t == 3) mineShowDangerConfirm(1);
    else if (t == 4) appLogExport();
    else if (t == 5) packHealthCheck();
    else if (t == 6) {   /* 整理旧导出(PLAN维护页):与导出面板同一 tidyOldExports,只移动不删除 */
        static double tidyArmAt2 = 0;
        double nowT = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
        int oldN = tidyOldExports(0);
        if (oldN <= 0) { showNotice("根目录很干净", "没有多余的旧导出文件夹，不用整理。", 1); return; }
        if (nowT - tidyArmAt2 > 5.0) { tidyArmAt2 = nowT;
            char m[160]; snprintf(m, sizeof(m), "根目录有 %d 个多余文件夹。再点一次确认整理（只移动到归档，不删除）。", oldN);
            showNotice("整理旧导出", m, 2); return; }
        tidyArmAt2 = 0;
        int n = tidyOldExports(1);
        char m[200]; snprintf(m, sizeof(m), "已整理 %d 个 → IDIconStudio/导出图标包/_旧版本归档/（只移动没删除，可从「文件」里拖回）", n);
        showNotice("已整理完成", m, 1);
    }
}
static void onMineAction(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    dismissKeyboard();   /* 关闭/选包/生成/确认等一切动作先收键盘 */
    long t = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (t == 100) { mineCloseModal(); return; }
    if (t == 110) { mineCloseModal(); onExportIdList(self, cmd, sender); return; }
    if (t == 111) { mineCloseModal(); onImportPicker(self, cmd, sender); return; }
    if (t == 120) { g_pickMode = 6; presentIconPicker(1); return; }
    if (t == 121) { mineDoSubmitShare(); return; }
    if (t == 140) {
        mineCloseModal();
        char path[MAX_PATH]; dbPath(path, sizeof(path));
        int before = dbEntryCount(path);
        onClearDb(self, cmd, sender);   /* 内部已同步全部数字;备份失败不误清选中 */
        if (g_clearDbBackedUp == 0)
            showNotice("没有清空", "备份没写成功，为防数据丢失已取消清空，ID 库和保存清单原样保留。", 2);
        else if (before > 0 || g_clearDbSavedN > 0) {
            char msg[200];
            snprintf(msg, sizeof(msg),
                     "已清空 %d 条 ID 和 %d 份保存清单，清空前已自动备份，图标包不受影响。",
                     before, g_clearDbSavedN);
            showNotice("已清空 ID 库", msg, 1);
        } else
            showNotice("已清空 ID 库",
                       "ID 库本来就是空的，未确认区和保存清单也已清空。", 1);
        return;
    }
    if (t == 141) { mineCloseModal(); mineClearCache(); return; }
    if (t == 150) { mineCloseModal(); dbOpenPhotoPickerEx(1, 1, 8); return; }   /* 选图换背景 dest=8 */
    if (t == 151) { mineCloseModal(); bgResetDefault(); return; }
    if (t >= 160 && t <= 164) { bgTogglePage((int)(t - 160)); bgPreviewSync(); return; }
    if (t >= 190 && t <= 194) {   /* 预览界面切换:只换预览页,不改设置 */
        g_previewPage = (int)(t - 190); previewRebuild(1); return; }
    if (t == 180) {   /* build333 重启App:进程内软重启自动重新加载,不退出不靠点图标 */
        mineCloseModal();
        crumbLog("mine.restart 用户确认重启App");
        ceHardRestart();   /* 弹窗已收,直接拆界面重建 */
        return;
    }
    if (t == 230) { mineCloseModal(); loginExportDo(); return; }   /* 登录态确认导出 */
    if (t == 170) {   /* 液态玻璃恢复默认 */
        glassToneSet(0.5); glassToneFlush(); glassTonePreviewSync(); glassToneGlobalRefresh();
        contactToast("已恢复默认液态玻璃"); return;
    }
}

