
static void onIconPick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    trace("STEP icons.pick.enter");
    g_pickMode = 1;
    presentIconPicker(0);
}

/* ---------- 手动绑定/改名：点图标包里的一行，输入 Bundle ID ---------- */
static id_t g_rnMask;
static id_t g_rnField;
static char g_rnSrc[MAX_PATH];
static char g_rnOld[160];

static void closeRenamePanel(void) {
    dismissKeyboard();   /* 绑定弹窗关闭先收键盘 */
    if (g_rnMask) {
        fadeMaskOut(g_rnMask);
        g_rnMask = NULL;
        g_rnField = NULL;
    }
}

static void onRenameCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeRenamePanel();
}

static void onRenameOK(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点绑定先收键盘 */
    if (!g_rnField) return;
    id_t ts = m0(g_rnField, "text");
    const char *raw = ts ? utf8(ts) : NULL;
    const char *rs = raw ? raw : "";
    while (*rs == ' ' || *rs == '\t') rs++;
    const char *re = rs + strlen(rs);
    while (re > rs && (re[-1] == ' ' || re[-1] == '\t')) re--;
    if (re - rs >= 160) {   /* 超长拒绝,不静默截断成另一个 ID */
        showNotice("Bundle ID 太长", "Bundle ID 超过 159 个字符，改短再绑定。", 2);
        return;
    }
    char bid[160];
    snprintf(bid, sizeof(bid), "%s", raw ? raw : "");
    /* 去空白 */
    while (bid[0] == ' ' || bid[0] == '\t') memmove(bid, bid + 1, strlen(bid));
    size_t bl = strlen(bid);
    while (bl > 0 && (bid[bl - 1] == ' ' || bid[bl - 1] == '\t')) bid[--bl] = 0;

    if (!isBidLike(bid)) {
        showNotice("Bundle ID 不合法", "至少一个点，只含字母数字 . - _，改好再绑定。", 2);
        return;
    }
    if (!fileOk(g_rnSrc)) {
        closeRenamePanel();
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("这张图读不到了，重新选一张"));
        return;
    }
    closeRenamePanel();
    if (mapSet(bid, g_rnSrc)) {
        char t[320];
        snprintf(t, sizeof(t), "已绑定 %s（原图不动，记录在 exports/绑定映射.txt）", bid);
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
        trace("STEP icons.bindmap");
        rebuildIconList();
    } else if (g_iconSummary) {
        v1(g_iconSummary, "setText:", ns("绑定失败：映射表写不进去"));
    }
}

static void onRenameReturn(id_t self, SEL_T cmd, id_t sender) {
    dismissKeyboard();
    onRenameOK(self, cmd, sender);
}
static void openRenamePanel(int idx) {
    if (idx < 0 || idx >= g_iconN) return;
    closeRenamePanel();
    snprintf(g_rnSrc, sizeof(g_rnSrc), "%s", g_iconPath[idx]);
    snprintf(g_rnOld, sizeof(g_rnOld), "%s", g_iconName[idx]);

    id_t host = g_iconPageVC ? m0(g_iconPageVC, "view") : NULL;
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    g_rnMask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(g_rnMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", g_rnMask);
    applyDimGradient(g_rnMask, W, H);

    double cw = W - 52;
    id_t card = initFrame(C("UIView"), RECT(26, H / 2.0 - 116, cw, 232));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(g_rnMask, "addSubview:", card);
    /* build335 内容建完才 slideIn,先播后建吃动画时钟=跳帧 */

    id_t title = initFrame(C("UILabel"), RECT(16, 16, cw - 32, 24));
    v1(title, "setText:", ns("绑定 Bundle ID"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 16.5, 0.33));
    v1(title, "setTextColor:", ceInk());
    v1(card, "addSubview:", title);

    id_t sub = initFrame(C("UILabel"), RECT(16, 42, cw - 32, 32));
    v1(sub, "setText:", ns("只记一条绑定关系，图标包里的原图不改名、不删除"));
    v1Long(sub, "setNumberOfLines:", 2);
    v1(sub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.06));
    v1(sub, "setTextColor:", ceMuted());
    v1(card, "addSubview:", sub);

    id_t tf = initFrame(C("UITextField"), RECT(16, 86, cw - 32, 42));
    v1(tf, "setPlaceholder:", ns("com.example.app"));
    if (isBidLike(g_rnOld)) v1(tf, "setText:", ns(g_rnOld));
    v1Long(tf, "setBorderStyle:", 0);
    v1(tf, "setFont:", mDD(K("UIFont"), "monospacedSystemFontOfSize:weight:", 13.0, 0.06));
    v1Long(tf, "setAutocapitalizationType:", 0);
    v1Long(tf, "setAutocorrectionType:", 1);
    v1Long(tf, "setClearButtonMode:", 3);
    glassField(tf, 11);
    id_t rpad = initFrame(C("UIView"), RECT(0, 0, 11, 42));
    v1(tf, "setLeftView:", rpad);
    v1Long(tf, "setLeftViewMode:", 3);
    v1(card, "addSubview:", tf);
    g_rnField = tf;
    wireReturn(tf, "doRenameReturn:", 9);   /* 完成=绑定 */

    double bw = (cw - 32 - 10) / 2.0;
    id_t cancel = btnOutline("取消", RECT(16, 148, bw, 46), 14.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doRenameCancel"))
        vTarget(cancel, "addTarget:action:forControlEvents:", g_actionTarget, S("doRenameCancel"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", cancel);

    id_t ok = btnPrimary("绑定", RECT(16 + bw + 10, 148, bw, 46), 14.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doRenameOK"))
        vTarget(ok, "addTarget:action:forControlEvents:", g_actionTarget, S("doRenameOK"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", ok);
    slideIn(card, 26);
    trace("STEP icons.rename.panel");
}

/* ---------- 应用内图标选择器：给某个 Bundle ID 从图标包里挑一张 ---------- */
static void rebuildIconChooser(void);

static id_t g_chMask;
static id_t g_chCard;
static id_t g_chAnchor;   /* 4.2 触发行（retain 持有，关闭缩回该行后 release） */
static double g_chCardW;
static id_t g_chGrid;
static id_t g_chPageLabel;
static id_t g_chPrevBtn, g_chNextBtn;
#define CH_COLS 6
#define CH_ROWS 8
#define CH_PAGE (CH_COLS * CH_ROWS)
static int g_chPage;
static int g_chPageSize = CH_PAGE;  /* 4.0 按网格实际高度动态算行数，撑满弹窗 */

/* 选择器缩略图后台解码:复用 11 的 decodeThumbBG(ImageIO 降采样+圆角烘焙,
   后台线程安全,返回 retain 图),不再主线程 imageWithContentsOfFile 整页同步解。
   自有 NSOperationQueue 跑解码,完成回主队列贴图;代次+父视图+tag 三重校验,
   翻页/关弹窗/重建后迟到结果直接丢弃,不贴错格。动画不动,格子先空后出图。 */
static id_t g_chDecodeQ;
static int g_chGen;   /* 图标选择器代次:rebuild/close 自增 */
static int g_idGen;   /* ID 选择器代次:open/close 自增 */
static void chDecodeAsync(id_t iv, const char *path, double size, double rad,
                          int kind, int gen, int idx, id_t expectSuper) {
    if (!iv || !path || !path[0]) return;
    decodeEnsureWorkers();   /* 主线程先做 cgResolve/取 scale,worker 不并发 dlopen */
    if (!g_chDecodeQ) {
        id_t q = m0(m0(K("NSOperationQueue"), "alloc"), "init");
        if (q) {
            v0(q, "retain");
            v1Long(q, "setMaxConcurrentOperationCount:", 4);
            g_chDecodeQ = q;
        }
    }
    char *pathCopy = strdup(path);
    if (!pathCopy) return;
    if (!g_chDecodeQ || !respondsTo(g_chDecodeQ, "addOperationWithBlock:")) {
        /* 队列不可用兜底:同步解一张也不留空白格(正常系统不会走到) */
        id_t img = decodeThumbBG(pathCopy, size, rad);
        if (img) { v1(iv, "setImage:", img); v0(img, "release"); }
        free(pathCopy);
        return;
    }
    v0(iv, "retain");
    if (expectSuper) v0(expectSuper, "retain");
    ((void (*)(id_t, SEL_T, void (^)(void)))objc_msgSend)(
        g_chDecodeQ, S("addOperationWithBlock:"), ^{
            id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
            id_t img = decodeThumbBG(pathCopy, size, rad);   /* retained */
            id_t mq = m0(K("NSOperationQueue"), "mainQueue");
            if (mq && respondsTo(mq, "addOperationWithBlock:")) {
                ((void (*)(id_t, SEL_T, void (^)(void)))objc_msgSend)(
                    mq, S("addOperationWithBlock:"), ^{
                        int genOk = (kind == 1) ? (gen == g_idGen) : (gen == g_chGen);
                        int superOk = expectSuper && m0(iv, "superview") == expectSuper;
                        int tagOk = (kind == 1) ||
                            (respondsTo(iv, "tag") && (long)m0(iv, "tag") == (long)idx);
                        if (img && genOk && superOk && tagOk)
                            v1(iv, "setImage:", img);
                        if (img) v0(img, "release");
                        free(pathCopy);
                        if (expectSuper) v0(expectSuper, "release");
                        v0(iv, "release");
                    });
            } else {
                if (img) v0(img, "release");
                free(pathCopy);
                if (expectSuper) v0(expectSuper, "release");
                v0(iv, "release");
            }
            if (pool) v0(pool, "drain");
        });
}

/* 反向绑定：选一张图标 → 再选一个 ID 绑上去 */
static id_t g_idMask;
static id_t g_idCard;
static id_t g_idAnchor;
static id_t g_idScroll;
static id_t g_idSearchField;
static char g_idFilter[160];
static char g_rebindPath[MAX_PATH];
static char g_rebindName[160];
/* 跨 ID 改绑：确认弹窗前暂存待执行的绑定 */
static char g_pendBindBid[160];
static char g_pendBindPath[MAX_PATH];
static char g_pendBindName[160];
static char g_pendBindOld[160];
static int  g_pendBindFrom;            /* 1=图标选择器 2=ID选择器 3=文件选择 */
static char (*g_idPickBid)[160];
static char (*g_idPickName)[72];
static int g_idPickCap;
static int g_idPickN;
static int g_idPickTrunc;   /* 候选装不下时明示,不静默丢 */

static void closeIconChooser(void) {
    g_chGen++;   /* 在途解码全部作废,迟到不贴 */
    if (g_chMask) {
        /* 4.2 退出缩回点开它的那行：dismissModal 锚点=触发行 frame 中心 */
        dismissModal(g_chMask, g_chCard, g_chAnchor);
        g_chMask = NULL;
    }
    g_chCard = NULL;
    if (g_chAnchor) { v0(g_chAnchor, "release"); g_chAnchor = NULL; }
    g_chGrid = NULL;
    g_chPageLabel = NULL;
}

/* 打开新弹窗前旧弹窗慢慢缩小淡出(统一CE_TOOL_CLOSE),不整窗直接消失;
   新弹窗在其上入场,旧层定格0定时移除不闪。 */
static void onChooserClose(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeIconChooser();
}

static void onChooserPrev(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_chPage > 0) { g_chPage--; rebuildIconChooser(); pageTransition(g_chGrid, 0); }
}

static void onChooserNext(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    int before = g_chPage; g_chPage++;
    rebuildIconChooser(); if (g_chPage != before) pageTransition(g_chGrid, 1);
}

static void onChooserFile(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeIconChooser();
    g_pickMode = 2;
    presentIconPicker(1);
}

static void applyChooserBind(void) {
    int rc = bindIconTo(g_pendBindBid, g_pendBindPath);
    closeIconChooser();
    char t[300];
    if (rc > 0) {
        snprintf(t, sizeof(t), "%s ← %s", g_pendBindBid, g_pendBindName);
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
        rebuildIconList();
        char sub[300];
        snprintf(sub, sizeof(sub), "已把 %s 的图标替换为「%s」", g_pendBindBid, g_pendBindName);
        showNotice("替换成功", sub, 1);
    } else {
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("绑定失败：这张图读不出来"));
        showNotice("替换失败", "这张图读不出来，换一张试试", 0);
    }
}

static void onChooseIcon(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    long idx = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (idx < 0 || idx >= g_iconN || !g_bindBid[0]) return;
    const char *path = g_iconPath[idx];
    const char *nm = g_iconName[idx];
    const char *old = mapGetSrc(path);
    if (old && !strEqNoCase(old, g_bindBid)) {
        snprintf(g_pendBindBid, sizeof(g_pendBindBid), "%s", g_bindBid);
        snprintf(g_pendBindPath, sizeof(g_pendBindPath), "%s", path);
        snprintf(g_pendBindName, sizeof(g_pendBindName), "%s", nm);
        snprintf(g_pendBindOld, sizeof(g_pendBindOld), "%s", old);
        g_pendBindFrom = 1;
        showUnbindConfirm();
        return;
    }
    snprintf(g_pendBindBid, sizeof(g_pendBindBid), "%s", g_bindBid);
    snprintf(g_pendBindPath, sizeof(g_pendBindPath), "%s", path);
    snprintf(g_pendBindName, sizeof(g_pendBindName), "%s", nm);
    g_pendBindFrom = 1;
    applyChooserBind();
}

static void rebuildIdPicker(void) {
    if (!g_idScroll) return;
    for (;;) {
        id_t subs = m0(g_idScroll, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        if (n == 0) break;
        v0(atIndex(subs, n - 1), "removeFromSuperview");
    }
    CGRect_t sb = screenBounds();
    double listW = sb.size.w - 64;
    double y = 0;
    int *mIdx = (int *)malloc((size_t)(g_idPickN > 0 ? g_idPickN : 1) * sizeof(int));
    int *mScore = (int *)malloc((size_t)(g_idPickN > 0 ? g_idPickN : 1) * sizeof(int));
    if (!mIdx || !mScore) { free(mIdx); free(mScore); return; }
    int m = 0;
    for (int k = 0; k < g_idPickN; k++) {
        int sc = 0;
        if (g_idFilter[0]) {
            int nm = containsNoCase(g_idPickName[k], g_idFilter);
            int bd = containsNoCase(g_idPickBid[k], g_idFilter);
            if (!nm && !bd) continue;
            sc = nm ? (startsNoCase(g_idPickName[k], g_idFilter) ? 3 : 2) : 1;
        }
        mIdx[m] = k; mScore[m] = sc; m++;
    }
    /* 得分只有0-3:计数分桶稳定排序 O(n),万条不卡 */
    { int *oIdx = (int *)malloc((size_t)(m > 0 ? m : 1) * sizeof(int));
      if (oIdx) { int pos = 0;
        for (int sc = 3; sc >= 0; sc--)
            for (int a = 0; a < m; a++) if (mScore[a] == sc) oIdx[pos++] = mIdx[a];
        memcpy(mIdx, oIdx, (size_t)m * sizeof(int)); free(oIdx); } }
    int hit = m;
    for (int h = 0; h < m; h++) {
        int k = mIdx[h];
        id_t row = initFrame(C("UIView"), RECT(0, y, listW, 56));
        applyGlassRow(row, CE_ROW_RADIUS, ceCard(), 0.10, ceCard(), g_idPickN);
        roundView(row, CE_ROW_RADIUS);
        id_t rowL = m0(row, "layer");
        if (rowL) { vBool(rowL, "setMasksToBounds:", 1); mD(rowL, "setBorderWidth:", 0.0); }

        id_t name = initFrame(C("UILabel"), RECT(14, 9, listW - 28, 20));
        v1(name, "setText:", ns(g_idPickName[k][0] ? g_idPickName[k] : g_idPickBid[k]));
        v1(name, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.28));
        v1(name, "setTextColor:", ceInk());
        vBool(name, "setAdjustsFontSizeToFitWidth:", 1);
        v1(row, "addSubview:", name);

        id_t bid = initFrame(C("UILabel"), RECT(14, 30, listW - 28, 18));
        v1(bid, "setText:", ns(g_idPickBid[k]));
        v1(bid, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.06));
        v1(bid, "setTextColor:", ceMuted());
        v1(row, "addSubview:", bid);

        id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
        vR(b, "setFrame:", RECT(0, 0, listW, 56));
        v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        v1Long(b, "setTag:", (long)k);
        if (g_actionTarget && respondsTo(g_actionTarget, "doPickId:"))
            vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doPickId:"), BTN_EVENT_TOUCH_UP);
        v1(row, "addSubview:", b);

        v1(g_idScroll, "addSubview:", row);
        y += 56 + 10;
    }
    vSize(g_idScroll, "setContentSize:", (CGSize_t){listW, y});

    /* 无匹配：空态提示 */
    if (hit == 0) {
        id_t empty = initFrame(C("UILabel"), RECT(0, 16, listW, 30));
        v1(empty, "setText:", ns(g_idFilter[0] ? "没有匹配的应用" : "还没有可绑定的 ID"));
        v1(empty, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.12));
        v1(empty, "setTextColor:", ceMuted());
        v1(empty, "setTextAlignment:", numd(1));
        v1(g_idScroll, "addSubview:", empty);
    }
}

static void collectIdPickList(void) {
    g_idPickN = 0; g_idPickTrunc = 0;
    for (int i = 0; i < g_dbN; i++) {
        if (!g_dbBid[i][0]) continue;
        int dup = 0;
        for (int j = 0; j < g_idPickN; j++) if (strEqNoCase(g_idPickBid[j], g_dbBid[i])) { dup = 1; break; }
        if (dup) continue;
        if (g_idPickN >= g_idPickCap) {
            int cap = g_idPickCap ? g_idPickCap * 2 : 4096;
            void *a = realloc(g_idPickBid, (size_t)cap * sizeof(*g_idPickBid));
            if (!a) { g_idPickTrunc = 1; break; } g_idPickBid = a;
            a = realloc(g_idPickName, (size_t)cap * sizeof(*g_idPickName));
            if (!a) { g_idPickTrunc = 1; break; } g_idPickName = a;
            g_idPickCap = cap;
        }
        snprintf(g_idPickBid[g_idPickN], sizeof(g_idPickBid[0]), "%s", g_dbBid[i]);
        snprintf(g_idPickName[g_idPickN], sizeof(g_idPickName[0]), "%s", g_dbName[i]);
        g_idPickN++;
    }
    for (int i = 0; i < g_mfN; i++) {
        if (!g_mfBid[i][0]) continue;
        int dup = 0;
        for (int j = 0; j < g_idPickN; j++) if (strEqNoCase(g_idPickBid[j], g_mfBid[i])) { dup = 1; break; }
        if (dup) continue;
        if (g_idPickN >= g_idPickCap) {
            int cap = g_idPickCap ? g_idPickCap * 2 : 4096;
            void *a = realloc(g_idPickBid, (size_t)cap * sizeof(*g_idPickBid));
            if (!a) { g_idPickTrunc = 1; break; } g_idPickBid = a;
            a = realloc(g_idPickName, (size_t)cap * sizeof(*g_idPickName));
            if (!a) { g_idPickTrunc = 1; break; } g_idPickName = a;
            g_idPickCap = cap;
        }
        snprintf(g_idPickBid[g_idPickN], sizeof(g_idPickBid[0]), "%s", g_mfBid[i]);
        snprintf(g_idPickName[g_idPickN], sizeof(g_idPickName[0]), "%s", mfRowName(g_mfName[i], g_mfBid[i]));
        g_idPickN++;
    }
}

static void closeIdPicker(void) {
    g_idGen++;   /* 在途解码作废 */
    dismissKeyboard();   /* ID 选择弹窗关闭先收键盘 */
    if (g_idMask) { dismissModal(g_idMask, g_idCard, g_idAnchor); g_idMask = NULL; g_idCard = NULL; }
    if (g_idAnchor) { v0(g_idAnchor, "release"); g_idAnchor = NULL; }
    g_idScroll = NULL;
    g_idSearchField = NULL;
    g_idFilter[0] = 0;
}

static void openIdPicker(void) {
    id_t trigRow = g_idAnchor; g_idAnchor = NULL;   /* 先摘新锚点,防 close 误 release 未 retain 的触发行 */
    closeIdPicker();
    g_idAnchor = trigRow;
    collectIdPickList();
    id_t host = g_iconPageVC ? m0(g_iconPageVC, "view") : NULL;
    if (!host) { g_idAnchor = NULL; return; }
    if (g_idAnchor) v0(g_idAnchor, "retain");   /* 关闭时 release 配对 */
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    g_idMask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(g_idMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", g_idMask);
    applyDimGradient(g_idMask, W, H);

    /* 点遮罩空白处关闭 */
    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doIdPickerClose"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doIdPickerClose"), BTN_EVENT_TOUCH_UP);
    v1(g_idMask, "addSubview:", bgBtn);

    double cardW = W - 32;
    double headH = 162.0;
    /* 候选再多也只占固定高度，内部滚动；有搜索定位，弹窗不随列表拉长 */
    double listH = (g_idPickN == 0) ? 110.0 : 230.0;
    double cardH = headH + listH;
    double cx = (W - cardW) / 2.0, cy = (H - cardH) / 2.0 - 10.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cardW, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    g_idCard = card;
    v1(g_idMask, "addSubview:", card);

    id_t title = initFrame(C("UILabel"), RECT(20, 18, cardW - 100, 30));
    v1(title, "setText:", ns("绑定到哪个 ID"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 16.0, 0.33));
    v1(title, "setTextColor:", ceInk());
    v1(card, "addSubview:", title);

    /* 当前图标缩略图，便于与候选 ID 对比:后台解码回主线程贴,不堵弹窗入场 */
    {
        id_t curIv = m0(m0(m0(K("UIImageView"), "alloc"), "init"), "autorelease");
        vR(curIv, "setFrame:", RECT(18, 46, 52, 52));
        v1Long(curIv, "setContentMode:", 1);
        ivRoundMask(curIv, 12.0);
        v1(card, "addSubview:", curIv);
        chDecodeAsync(curIv, g_rebindPath, 52.0, 12.0, 1, ++g_idGen, -1, card);
    }
    id_t sub = initFrame(C("UILabel"), RECT(84, 52, cardW - 104, 40));
    char st[220];
    snprintf(st, sizeof(st), "当前图标：%s%s", g_rebindName,
             g_idPickTrunc ? "（候选过多，列表已截断）" : "");
    v1(sub, "setText:", ns(st));
    v1(sub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(sub, "setTextColor:", ceMuted());
    v1Long(sub, "setNumberOfLines:", 2);
    v1(card, "addSubview:", sub);

    id_t closeB = btnGhost("关闭", RECT(cardW - 16 - 64, 16, 64, 32), 13.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doIdPickerClose"))
        vTarget(closeB, "addTarget:action:forControlEvents:", g_actionTarget, S("doIdPickerClose"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", closeB);

    /* 关键词过滤：按应用名 / Bundle ID 实时筛选 */
    g_idSearchField = initFrame(C("UITextField"), RECT(18, 108, cardW - 36, 40));
    v1(g_idSearchField, "setPlaceholder:", ns("搜索应用名 / Bundle ID"));
    v1Long(g_idSearchField, "setBorderStyle:", 0);
    v1(g_idSearchField, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.0, 0.05));
    v1Long(g_idSearchField, "setAutocapitalizationType:", 0);
    v1Long(g_idSearchField, "setAutocorrectionType:", 1);
    v1Long(g_idSearchField, "setReturnKeyType:", 6);
    v1Long(g_idSearchField, "setClearButtonMode:", 1);
    glassField(g_idSearchField, 11);
    id_t spad = initFrame(C("UIView"), RECT(0, 0, 11, 40));
    v1(g_idSearchField, "setLeftView:", spad);
    v1Long(g_idSearchField, "setLeftViewMode:", 3);
    if (g_actionTarget && respondsTo(g_actionTarget, "doIdFilter")) {
        /* EditingChanged = 1<<17 = 131072；EndOnExit = 1<<19 = 524288（回车兜底）。
           注意 16 是 TouchUpInside，对文本框不会随输入触发，之前搜索失效即因事件码写错。 */
        vTarget(g_idSearchField, "addTarget:action:forControlEvents:", g_actionTarget, S("doIdFilter"), 131072UL);
        /* 回车走 doIdFilterReturn 收键盘；若与输入变化共用处理，收键盘会打断打字 */
        wireReturn(g_idSearchField, "doIdFilterReturn:", 6);   /* 搜索 */
    }
    v1(card, "addSubview:", g_idSearchField);

    g_idScroll = initFrame(C("UIScrollView"), RECT(16, headH, cardW - 20, listH)); /* 右扩12进边距，指示线不压行卡 */
    styleScrollIndicator(g_idScroll, 4, 4, 1);
    kbScroll(g_idScroll);
    v1(card, "addSubview:", g_idScroll);

    presentModal(g_idMask, card, g_idAnchor);
    /* 列表延迟到下一帧再渲染：先让卡片完成入场动画，避免一次建过多行把动画卡顿吞掉 */
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"), S("doIdReloadList"), NULL, 0.02);
    } else {
        rebuildIdPicker();
    }
}

static void applyRebindBind(void) {
    int rc = bindIconTo(g_pendBindBid, g_pendBindPath);
    closeIdPicker();
    if (rc > 0) {
        char t[300];
        snprintf(t, sizeof(t), "%s ← %s", g_pendBindBid, g_pendBindName);
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
        loadManifest(-1);
        rebuildIconList();                 /* 留在缩略图网格，不退出 */
        char sub[300];
        snprintf(sub, sizeof(sub), "已把「%s」绑定到 %s", g_pendBindName, g_pendBindBid);
        showNotice("绑定成功", sub, 1);
    } else {
        showNotice("绑定失败", "这张图读不出来，换一张试试", 0);
    }
}

static void onPickId(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点选 ID 前收键盘 */
    long k = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (k < 0 || k >= g_idPickN) return;
    const char *bid = g_idPickBid[k];
    const char *old = mapGetSrc(g_rebindPath);
    if (old && !strEqNoCase(old, bid)) {
        snprintf(g_pendBindBid, sizeof(g_pendBindBid), "%s", bid);
        snprintf(g_pendBindPath, sizeof(g_pendBindPath), "%s", g_rebindPath);
        snprintf(g_pendBindName, sizeof(g_pendBindName), "%s", g_rebindName);
        snprintf(g_pendBindOld, sizeof(g_pendBindOld), "%s", old);
        g_pendBindFrom = 2;
        showUnbindConfirm();
        return;
    }
    snprintf(g_pendBindBid, sizeof(g_pendBindBid), "%s", bid);
    snprintf(g_pendBindPath, sizeof(g_pendBindPath), "%s", g_rebindPath);
    snprintf(g_pendBindName, sizeof(g_pendBindName), "%s", g_rebindName);
    g_pendBindFrom = 2;
    applyRebindBind();
}

static void onIdPickerClose(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeIdPicker();
}

static void onIdFilterChange(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_idSearchField) return;
    id_t ts = m0(g_idSearchField, "text");
    const char *raw = ts ? utf8(ts) : NULL;
    snprintf(g_idFilter, sizeof(g_idFilter), "%s", raw ? raw : "");
    while (g_idFilter[0] == ' ') memmove(g_idFilter, g_idFilter + 1, strlen(g_idFilter));
    size_t fl = strlen(g_idFilter);
    while (fl > 0 && g_idFilter[fl - 1] == ' ') g_idFilter[--fl] = 0;
    rebuildIdPicker();
}

static void onIdFilterReturn(id_t self, SEL_T cmd, id_t sender) {
    dismissKeyboard();   /* 回车确认筛选并收键盘，列表可点选 */
    onIdFilterChange(self, cmd, sender);
}
static void onIdReloadList(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    rebuildIdPicker();
}

static void rebuildIconChooser(void) {
    if (!g_chGrid) return;
    int gen = ++g_chGen;   /* 本页代次:翻页后旧页在途解码不贴新格 */
    for (;;) {
        id_t subs = m0(g_chGrid, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        if (n == 0) break;
        v0(atIndex(subs, n - 1), "removeFromSuperview");
    }
    CGRect_t sb = screenBounds();
    double gridW = (g_chCardW > 0 ? g_chCardW : sb.size.w - 48) - 32;
    int total = g_iconN;
    int pageSize = g_chPageSize > 0 ? g_chPageSize : CH_PAGE;
    int pages = total > 0 ? (total + pageSize - 1) / pageSize : 1;
    if (g_chPage >= pages) g_chPage = pages - 1;
    if (g_chPage < 0) g_chPage = 0;

    double cell = (gridW - (CH_COLS - 1) * 8) / CH_COLS;
    int start = g_chPage * pageSize;
    for (int k = 0; k < pageSize; k++) {
        int gi = start + k;
        if (gi >= total) break;
        double cx = (k % CH_COLS) * (cell + 8);
        double cy = (k / CH_COLS) * (cell + 8) + 6;
        id_t box = initFrame(C("UIView"), RECT(cx, cy, cell, cell));
        /* p1风格:透明格无玻璃底,图标直显(2026-12-26统一) */
        v1(box, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(box, "setOpaque:", 0);
        double rad = cell * 0.22;
        id_t boxL = m0(box, "layer");
        if (boxL) { vBool(boxL, "setMasksToBounds:", 1); mD(boxL, "setCornerRadius:", rad); }
        /* 后台降采样解码+圆角烘焙(decodeThumbBG),主线程只建空格贴图;
           tag=全局下标做身份校验,代次/父视图校验防翻页错位 */
        id_t iv = m0(m0(m0(K("UIImageView"), "alloc"), "init"), "autorelease");
        vR(iv, "setFrame:", RECT(0, 0, cell, cell));
        v1Long(iv, "setContentMode:", 1);          /* aspectFit，不裁切 */
        v1Long(iv, "setTag:", (long)gi);
        id_t ivL = m0(iv, "layer");
        if (ivL) { vBool(ivL, "setMasksToBounds:", 1); mD(ivL, "setCornerRadius:", rad); }
        v1(box, "addSubview:", iv);
        chDecodeAsync(iv, g_iconPath[gi], cell, rad, 0, gen, gi, box);
        id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
        vR(b, "setFrame:", RECT(0, 0, cell, cell));
        v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        v1Long(b, "setTag:", (long)gi);
        if (g_actionTarget && respondsTo(g_actionTarget, "doChooseIcon:"))
            vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooseIcon:"), BTN_EVENT_TOUCH_UP);
        v1(box, "addSubview:", b);
        v1(g_chGrid, "addSubview:", box);
    }
    double rows = (double)((total - start) < pageSize ? (total - start) : pageSize);
    if (rows < 1) rows = 1;
    double cH = (double)((int)((rows + CH_COLS - 1) / CH_COLS)) * (cell + 8) + 12;
    vSize(g_chGrid, "setContentSize:", (CGSize_t){gridW, cH});

    if (g_chPageLabel) {
        char pt[80];
        snprintf(pt, sizeof(pt), "%d / %d 页 · 共 %d 张", g_chPage + 1, pages, total);
        v1(g_chPageLabel, "setText:", ns(pt));
    }
    if (g_chPrevBtn) { vBool(g_chPrevBtn, "setEnabled:", g_chPage > 0);
        mD(g_chPrevBtn, "setAlpha:", g_chPage > 0 ? 1.0 : 0.45); }
    if (g_chNextBtn) { vBool(g_chNextBtn, "setEnabled:", g_chPage + 1 < pages);
        mD(g_chNextBtn, "setAlpha:", g_chPage + 1 < pages ? 1.0 : 0.45); }
}

static void openIconChooser(void) {
    id_t trigRow = g_chAnchor; g_chAnchor = NULL;  /* 先摘下新锚点，防 close 误 release 未 retain 的触发行 */
    closeIconChooser();
    g_chAnchor = trigRow;
    iconsDirPath();
    scanIcons();
    id_t host = g_iconPageVC ? m0(g_iconPageVC, "view") : NULL;
    if (!host) { g_chAnchor = NULL; return; }   /* 未 retain 的锚点不留,防下次 close 误 release */

    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    g_chPage = 0;

    g_chMask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(g_chMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", g_chMask);

    applyDimGradient(g_chMask, W, H);

    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doChooserClose"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooserClose"), BTN_EVENT_TOUCH_UP);
    v1(g_chMask, "addSubview:", bgBtn);

    /* 4.2 弹窗调小：左右边距各24、高度约屏幕78%，不再近全屏 */
    double cw = W - 48, ch = H * 0.78;
    double cx = (W - cw) / 2.0, cy = (H - ch) / 2.0;
    g_chCardW = cw;
    if (g_chAnchor) v0(g_chAnchor, "retain");
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw, ch));
    g_chCard = card;
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(g_chMask, "addSubview:", card);

    id_t title = initFrame(C("UILabel"), RECT(20, 14, cw - 104, 30));
    char tt[220];
    snprintf(tt, sizeof(tt), "给 %s 选图标", g_bindBid);
    v1(title, "setText:", ns(tt));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 16.0, 0.33));
    v1(title, "setTextColor:", ceInk());
    vBool(title, "setAdjustsFontSizeToFitWidth:", 1);
    v1(card, "addSubview:", title);

    id_t closeB = btnGhost("关闭", RECT(cw - 16 - 64, 16, 64, 32), 13.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doChooserClose"))
        vTarget(closeB, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooserClose"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", closeB);

    id_t sub = initFrame(C("UILabel"), RECT(20, 48, cw - 40, 20));
    char st[120];
    snprintf(st, sizeof(st), "点下方一张替换（原图不动）· 共 %d 张", g_iconN);
    v1(sub, "setText:", ns(st));
    v1(sub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(sub, "setTextColor:", ceMuted());
    v1(card, "addSubview:", sub);

    /* 4.0 底部排版：文件按钮贴底（底边距16），分页在其上方12pt，网格撑满到分页上方 */
    double fileY = ch - 16 - 46;
    double by = fileY - 12 - 40;
    double gridH = by - 12 - 76;
    g_chGrid = initFrame(C("UIScrollView"), RECT(16, 76, cw - 20, gridH)); /* 右扩12进边距，指示线不压图标格 */
    kbScroll(g_chGrid);
    styleScrollIndicator(g_chGrid, 4, 4, 1);
    v1(card, "addSubview:", g_chGrid);
    {   /* 按网格高度算每页行数，填满不留大空白 */
        double cellW = ((cw - 32) - (CH_COLS - 1) * 8) / CH_COLS;
        int rowsFit = (int)((gridH - 6) / (cellW + 8));
        if (rowsFit < CH_ROWS) rowsFit = CH_ROWS;
        g_chPageSize = CH_COLS * rowsFit;
    }

    id_t prev = btnOutline("上一页", RECT(16, by, 76, 40), 13.0);
    g_chPrevBtn = prev;
    if (g_actionTarget && respondsTo(g_actionTarget, "doChooserPrev"))
        vTarget(prev, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooserPrev"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", prev);

    id_t next = btnOutline("下一页", RECT(cw - 16 - 76, by, 76, 40), 13.0);
    g_chNextBtn = next;
    if (g_actionTarget && respondsTo(g_actionTarget, "doChooserNext"))
        vTarget(next, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooserNext"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", next);

    g_chPageLabel = initFrame(C("UILabel"), RECT(96, by + 10, cw - 192, 20));
    v1(g_chPageLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.2));
    v1(g_chPageLabel, "setTextColor:", ceMuted());
    v1Long(g_chPageLabel, "setTextAlignment:", 1);
    v1(card, "addSubview:", g_chPageLabel);

    id_t fileB = btnPrimary("这个图标包里没有，从文件里选…", RECT(16, fileY, cw - 32, 46), 14.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doChooserFile"))
        vTarget(fileB, "addTarget:action:forControlEvents:", g_actionTarget, S("doChooserFile"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", fileB);

    rebuildIconChooser();
    /* 4.2 从点开它的那行出现：锚点传触发行，不再屏幕中心弹入 */
    presentModal(g_chMask, card, g_chAnchor);
    traceNum("STEP icons.chooser.icons=", g_iconN);
}

static void onTapDown(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    noteAnchor(sender);
    if (!objc_getAssociatedObject(sender, &kXB383Press)) tapFeedback(sender); /* build387 已挂foot按压不叠tap缩放 */
}
static void onAnchorDown(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    noteAnchor(sender);   /* 只记锚点,不做缩放反馈(行/网格不发虚) */
}

static void onFieldEdit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    restoreFieldStyle();
}

static void onBindRow(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    long raw = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (raw < 0) return;
    int mode = (int)(raw / 100000);
    int idx = (int)(raw % 100000);
    g_bindPath[0] = 0;
    /* 网格缩略图（mode 6）不做缩放反馈：缩放会让小图标位图重采样短暂发虚；其余行保留点按反馈 */
    if (mode != 6 && respondsTo(sender, "superview")) topFeedback(m0(sender, "superview"));

    if (mode == 4) {                      /* 删除单个图标包：二次确认防误删 */
        if (idx < 0 || idx >= g_packN) return;
        {
            static char pendName[140]; static double pendAt = 0;
            double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
            if (strcmp(pendName, g_packName[idx]) != 0 || now - pendAt > 5.0 || !btnConfirmArmedFor(sender)) {
                snprintf(pendName, sizeof(pendName), "%s", g_packName[idx]);
                pendAt = now;
                char msg[260];
                snprintf(msg, sizeof(msg), "⚠ 待确认：再点红色「确认删除」删掉《%s》（原始包和去 ID 副本都删）。", g_packName[idx]);
                btnConfirmArm(sender, "确认删除", "删除", 0, 13.0);   /* confirm.arm 同口径 */
                if (g_iconSummary) { v1(g_iconSummary, "setText:", ns(msg)); v1(g_iconSummary, "setTextColor:", ceRed()); }
                return;
            }
            pendName[0] = 0; pendAt = 0; btnConfirmDisarm(0);
        }
        int wasBuiltin = strEqNoCase(g_packName[idx], BUILTIN_PACK_NAME);
        /* 删前记当前包/内层包名:删的不是当前包时,重扫后按名找回选中,不错位 */
        char delName[140], keepCur[140], keepInner[140];
        snprintf(delName, sizeof(delName), "%s", g_packName[idx]);
        keepCur[0] = 0; keepInner[0] = 0;
        if (g_curPack >= 0 && g_curPack < g_packN && g_curPack != idx)
            snprintf(keepCur, sizeof(keepCur), "%s", g_packName[g_curPack]);
        if (g_innerPack >= 0 && g_innerPack < g_packN && g_innerPack != idx)
            snprintf(keepInner, sizeof(keepInner), "%s", g_packName[g_innerPack]);
        hidePackDrop();   /* 下拉开着删包先收起,防旧下标点错 */
        id_t fm = filesDefaultManager();
        if (strEqNoCase(g_packPath[idx], g_iconDir)) {
            /* 「未分组」= 根目录散图，只删图片，别动包目录 */
            id_t list = m2(fm, "contentsOfDirectoryAtPath:error:", ns(g_iconDir), NULL);
            if (list) {
                unsigned long n = countOf(list);
                for (unsigned long k = 0; k < n; k++) {
                    const char *nm = utf8(atIndex(list, k));
                    if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
                    char full[MAX_PATH];
                    snprintf(full, sizeof(full), "%s/%s", g_iconDir, nm);
                    m2(fm, "removeItemAtPath:error:", ns(full), NULL);
                }
            }
        } else {
            if (g_packRawPath[idx][0])
                m2(fm, "removeItemAtPath:error:", ns(g_packRawPath[idx]), NULL);
            if (g_packCleanPath[idx][0])
                m2(fm, "removeItemAtPath:error:", ns(g_packCleanPath[idx]), NULL);
            m2(fm, "removeItemAtPath:error:", ns(g_packPath[idx]), NULL);
        }
        if (wasBuiltin) builtinSetDisabled(1);   /* 内置包手动停用：写标记，保持移除，不自动恢复 */
        trace("STEP icons.pack.deleted");
        g_curPack = -1;
        g_innerPack = -1;
        g_packView = 1;
        packsScan();
        /* 按包名找回选中/内层;删的正是当前包则保持未选由 packsScan 默认规则外
           明确落到剩余第一个非停用包,并同步 .last,不指向已删包名 */
        if (keepCur[0]) {
            for (int q = 0; q < g_packN; q++)
                if (strEqNoCase(g_packName[q], keepCur)) { g_curPack = q; break; }
        }
        if (keepInner[0]) {
            for (int q = 0; q < g_packN; q++)
                if (strEqNoCase(g_packName[q], keepInner)) { g_innerPack = q; break; }
        }
        if (g_curPack < 0 || g_curPack >= g_packN ||
            strEqNoCase(g_packName[g_curPack], delName)) {
            g_curPack = -1;
            for (int q = 0; q < g_packN; q++)
                if (!g_packDisabled[q]) { g_curPack = q; break; }
        }
        if (g_curPack >= 0) writeLastPack(g_packName[g_curPack]);
        scanIcons(); loadManifest(-1);
        refreshPackButtons(0);
        rebuildIconList();
        if (g_iconSummary) v1(g_iconSummary, "setTextColor:", ceMuted());
        showNotice("已删除图标包", "该图标包已删除。", 1);
        return;
    }
    if (mode == 8) {                      /* 恢复被停用的内置素材包：从 bundle 重新释放，再走写入 ID 流程 */
        if (idx < 0 || idx >= g_packN) return;
        builtinSetDisabled(0);
        ensureBuiltinPack();
        trace("STEP icons.builtin.restored");
        packsScan(); scanIcons(); loadManifest(-1);
        refreshPackButtons(0);
        rebuildIconList();
        /* 恢复后按当前包清单走「是否写入 ID」确认；内置素材无 ID 时 g_mfN=0 弹窗自动跳过 */
        int ri = -1;
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], BUILTIN_PACK_NAME)) { ri = q; break; }
        if (ri >= 0) {
            g_curPack = ri; g_scopeAll = 0;
            loadManifest(ri);
            if (g_mfN > 0) {
                g_writePackIdx = ri;
                showPackWriteAsk();
            } else {
                showNotice("已恢复", "内置素材已重新加载。", 1);
            }
        }
        return;
    }
    if (mode == 7) {                      /* 写入/重写 ID：补写缺失 ID 库条目与缺失原生图标缓存 */
        if (idx < 0 || idx >= g_packN) return;
        char wantName[140];
        snprintf(wantName, sizeof(wantName), "%s", g_packName[idx]);
        int wasUseRaw = g_packUseRaw[idx];
        if (!g_packRawPath[idx][0]) { showNotice("无法写入 ID", "该包没有带 ID 的原始包副本。", 2); return; }

        g_curPack = idx; g_scopeAll = 0; g_mfSuppressed = 0;
        scanIcons();
        /* 重扫后按包名找回下标，避免目录顺序变化导致下标错位 */
        int realIdx = -1;
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], wantName)) { realIdx = q; break; }
        if (realIdx < 0) {   /* 重扫后包已不在:不拿旧下标硬执行 */
            showNotice("图标包已不在", "这个图标包已被删除或清空，列表已刷新。", 2);
            refreshPackButtons(0);
            rebuildIconList();
            return;
        }
        g_curPack = realIdx; g_scopeAll = 0;
        loadManifest(realIdx);
        if (g_mfN == 0) { showNotice("未解析出应用 ID", "该原始包的清单里没有可用的 Bundle ID。", 2); rebuildIconList(); return; }

        if (wasUseRaw) {
            int miss = packMissingCount();
            traceNum("STEP pack.rewrite.missing=", miss);
            if (miss == 0) {
                showNotice("资源完整", "该应用包的应用 ID 与原生图标缓存均已齐全，无需重写。", 1);
                rebuildIconList();
                return;
            }
            doPackWriteCommit(realIdx);
            return;
        }
        g_writePackIdx = realIdx;
        showPackWriteAsk();
        return;
    }
    if (mode == 6) {                      /* 网格里点某张缩略图 → 选 ID 绑定 */
        if (idx < 0 || idx >= g_iconN) return;
        snprintf(g_rebindPath, sizeof(g_rebindPath), "%s", g_iconPath[idx]);
        snprintf(g_rebindName, sizeof(g_rebindName), "%s", g_iconName[idx]);
        g_idAnchor = sender;
        if (respondsTo(sender, "superview")) g_idAnchor = m0(sender, "superview");
        openIdPicker();
        return;
    }

    if (mode == 5) {                      /* 点包条目：先选中；已选中再点才进网格；网格下点则返回包列表 */
        if (g_iconRebuildBusy) return;          /* P3:只看图标页自己的锁 */
        if (g_packView == 2) {
            g_innerPack = -1;
            g_packView = 1; g_page = 0;
            refreshPackButtons(1);
            rebuildIconList();
            return;
        }
        if (idx < 0 || idx >= g_packN) return;
        if (g_curPack == idx) {
            /* 已选中：第二次点击 → 进入该包缩略图网格 */
            g_innerPack = idx;
            writeLastPack(g_packName[idx]);
            trace("STEP icons.pack.expand");
        } else {
            /* 首次点击：仅切换选中到该包，不进网格 */
            g_curPack = idx;
            g_scopeAll = 0;
            g_innerPack = -1;
            writeLastPack(g_packName[idx]);
            trace("STEP icons.pack.select");
        }
        g_packView = (g_curPack == idx && g_innerPack == idx) ? 2 : 1;
        if (g_packView == 2) g_gridEnterAnim = 1;
        g_page = 0;
        if (g_packView == 1) {
            /* 仅切换当前包：原地更新选中态，不整页重建、不闪屏、不扫描 */
            refreshPackButtons(0);
            updatePackSelectionInPlace();
        } else {
            /* 进详情: 先立刻切骨架+加载态, 再快扫当前包增量贴图 */
            if (g_iconSummary) v1(g_iconSummary, "setText:", ns("加载中…"));
            refreshPackButtons(1);
            rebuildIconList();
        }
        return;
    }

    if (mode == 2) {                      /* 图标包里的文件：改名成 Bundle ID */
        openRenamePanel(idx);
        return;
    }
    if (mode == 3) {                      /* manifest 条目：给它选一张图 */
        if (idx >= g_mfN || !g_mfBid[idx][0]) return;
        snprintf(g_bindBid, sizeof(g_bindBid), "%s", g_mfBid[idx]);
        trace("STEP icons.chooser.manifest");
        g_chAnchor = (sender && respondsTo(sender, "superview")) ? m0(sender, "superview") : sender;
        openIconChooser();
        return;
    }
    if (mode != 1) return;   /* 未知mode不落到mode1的ID库行逻辑误绑 */
    if (idx < 0 || idx >= g_dbN || !g_dbBid[idx][0]) return;
    snprintf(g_bindBid, sizeof(g_bindBid), "%s", g_dbBid[idx]);
    trace("STEP icons.chooser.open");
    g_chAnchor = (sender && respondsTo(sender, "superview")) ? m0(sender, "superview") : sender;
    openIconChooser();
}

/* ---------- 取消绑定 / 清空全部绑定(2026-12-25 用户补功能) ---------- */
/* 长按图标卡:已匹配(手动绑定或自动匹配)出「取消绑定」,未匹配明示无可取消。
   自动匹配不经 bindings 表,只认手动会取消不掉(真机清空后还是有同根因)。 */
static void onIconRowLong(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !respondsTo(sender, "state")) return;
    if (mLL(sender, "state") != 1) return;   /* Began 只弹一次 */
    id_t view = m0(sender, "view");
    long tag = view ? mLL(view, "tag") : 0;
    int mode = (int)(tag / 100000), idx = (int)(tag % 100000);
    char bid[160] = {0}, nm[72] = {0}, src[MAX_PATH] = {0}, ttl[400];
    const char *matched = NULL;
    if (mode == 1 && idx >= 0 && idx < g_dbN) {
        snprintf(bid, sizeof(bid), "%s", g_dbBid[idx]);
        snprintf(nm, sizeof(nm), "%s", g_dbName[idx]);
        matched = iconForBid(bid, nm);
    } else if (mode == 3 && idx >= 0 && idx < g_mfN) {
        snprintf(bid, sizeof(bid), "%s", g_mfBid[idx]);
        snprintf(nm, sizeof(nm), "%s", g_mfName[idx]);
        matched = manifestIconFor(bid, nm);
    } else if (mode == 2 && idx >= 0 && idx < g_iconN) {
        snprintf(src, sizeof(src), "%s", g_iconPath[idx]);
        const char *b = mapGetSrc(src);
        if (b) snprintf(bid, sizeof(bid), "%s", b);
        else if (isBidLike(g_iconName[idx])) snprintf(bid, sizeof(bid), "%s", g_iconName[idx]);
        if (bid[0]) matched = iconForBid(bid, NULL);
    }
    if (!bid[0]) { showNotice("未绑定", "这一张还没有匹配图标,没有可取消的绑定。点按卡可挑图标绑定。", 2); return; }
    if (!matched && mapCountBid(bid) <= 0) { showNotice("未绑定", "这一张还没有匹配图标,没有可取消的绑定。点按卡可挑图标绑定。", 2); return; }
    snprintf(ttl, sizeof(ttl), "%s\n取消后绑定与自动匹配一并解除,不再显示已替换,导出不再带这张图;图标包文件和 ID 库不动。可用「恢复图标 ID」找回。", bid);
    char *bidCopy = strdup(bid), *nmCopy = strdup(nm);
    char *iconCopy = strdup(matched ? matched : "");
    const char *items[1] = { "取消绑定" };
    dbMenuShow(ttl, items, 1, ^(int pick) {
        if (pick == 0) {
            if (mapCancelBid(bidCopy, nmCopy, iconCopy[0] ? iconCopy : NULL)) {
                showNotice("已取消绑定", "该 ID 已回到未匹配状态,不再显示已替换;需要时点按卡重新绑定,或用「恢复图标 ID」找回。", 1);
                rebuildIconList();
            } else showNotice("取消绑定失败", "备份或仓储写入失败,绑定原样保留,重启 App 后再试。", 0);
        }
        free(bidCopy); free(nmCopy); free(iconCopy);
    });
}
/* 清空所有图标包 ID 绑定+自动匹配:二次确认明说只清关联。无已匹配时入口不显示(管理页)。 */
static void onClearAllBindings(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    loadDbEntries(); scanIcons(); loadManifest(-1); mapLoad();
    int clearable = mapClearableCount();
    if (clearable <= 0) { showNotice("没有绑定", "当前没有任何已匹配图标,不用清空。", 2); return; }
    char body[360];
    snprintf(body, sizeof(body),
             "将清空全部 %d 条图标绑定与自动匹配关联。\n只清关联:不删图标包文件,不删 ID 库。\n清空前会自动备份;清空后重新进入不会自动恢复,要用「恢复图标 ID」找回。\n清空后不再显示已替换,导出不再带这些图。",
             clearable);
    dbDialogShow("清空所有图标包 ID 绑定?", body, "清空绑定", "取消", 1, ^(int pick) {
        if (!pick) return;   /* clearbind.pick dbDialog 约定确认=1取消=0,旧版写反点确认不执行 */
        int n = mapClearAll();
        if (n >= 0) {
            /* clearbind.verify 清后重扫复查,计数/按钮按复查结果刷新不假报 */
            loadDbEntries(); scanIcons(); loadManifest(-1); mapLoad();
            int left = mapClearableCount();
            char sub[200];
            if (left > 0) {
                snprintf(sub, sizeof(sub), "已清 %d 条,但复查仍有 %d 条已匹配,计数已按复查刷新;再点一次清空或重启 App 后重试。", n, left);
                showNotice("清空未完全", sub, 2);
            } else {
                snprintf(sub, sizeof(sub), "已清空 %d 条绑定与自动匹配,已匹配计数归零;图标包文件和 ID 库原样保留。", n);
                showNotice("已清空绑定", sub, 1);
            }
            rebuildIconList();
        } else showNotice("清空失败", "仓储不可用或删除失败,绑定原样保留,重启 App 后再试。", 0);
    });
}

/* 恢复图标 ID:一键把备份绑定全部恢复;备份保留到下次清空覆盖。 */
static void onRestoreBindings(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    int bn = mapBackupCount();
    if (bn <= 0) { showNotice("没有备份", "还没有绑定备份。清空或取消绑定时会自动备份,之后这里才能恢复。", 2); return; }
    char body[260];
    snprintf(body, sizeof(body),
             "将恢复备份里的 %d 条图标绑定与自动匹配。\n恢复后已匹配计数和导出同步;备份会保留,到下次清空才覆盖,恢复错了可再来一次。",
             bn);
    dbDialogShow("恢复图标 ID?", body, "恢复绑定", "取消", 0, ^(int pick) {
        if (!pick) return;   /* clearbind.pick 同上,恢复确认=1 */
        int n = mapRestoreBackup();
        if (n >= 0) {
            /* restore.nofalse:恢复后按恢复结果刷新当前包 ID 判定——清清单抑制,
               当前包仍无 ID 而恢复绑定存在时切全部包,打开 ID 显示不再误报没有 ID。 */
            g_mfSuppressed = 0;
            scanIcons(); loadManifest(-1);
            int switchedAll = 0;
            if (g_mfN == 0 && g_mapN > 0 && !g_scopeAll) {
                g_scopeAll = 1; switchedAll = 1;
                scanIcons(); loadManifest(-1);
            }
            refreshPackButtons(0);
            char sub[220];
            snprintf(sub, sizeof(sub), "已恢复 %d 条绑定,当前共 %d 条%s;备份保留,下次清空才覆盖。",
                     n, g_mapN, switchedAll ? ",已切到全部包显示恢复的 ID" : "");
            showNotice("已恢复图标 ID", sub, 1);
            rebuildIconList();
            refreshPackButtons(0);
        } else showNotice("恢复失败", "备份读不出来或写入失败,当前绑定原样保留,重启 App 后再试。", 0);
    });
}
