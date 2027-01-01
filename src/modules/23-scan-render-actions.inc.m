static char g_libFilterText[128];
/* 我的库底部常驻按钮(衔接动画不是冻结):未确认/已入库切换时全选/反选/删除选中/
   保存当前所选/筛选框都是同一批控件,不销毁重建,frame 平滑变形衔接到新位置;
   只在未确认出现的「添加到 ID 库」淡入淡出+轻缩放进出,不生硬跳变。 */
static id_t g_footAdd, g_footBatch[3], g_footSave;
static long g_footKey386 = -1; /* build386 软重启复位用 */
/* beta1四钮按压/确认反馈(真机:点全选看不出点没点到):按下染色加深+
   轻缩放弹簧跟手,松手恢复;点完短暂确认态(勾标+主题色高亮约0.8s恢复),
   不弹弹窗。Reduce Motion 只保留染色不缩放。逻辑/tag不变。 */
static char kFootFlashOrig;
static void footBtnScale(id_t b, double s, double dur) {
    if (!b || UIAccessibilityIsReduceMotionEnabled()) s = 1.0;
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls, "animateWithDuration:delay:options:animations:completion:")) {
        CGAffine_t tr = {s, 0, 0, s, 0, 0};
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(b, S("setTransform:"), tr);
        return;
    }
    v0(b, "retain");
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        dur, 0.0, (1UL << 2) | (2UL << 16) | (1UL << 5),
        (void *)(void (^)(void))^{ CGAffine_t tr = {s, 0, 0, s, 0, 0};
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(b, S("setTransform:"), tr); },
        (void *)(void (^)(int))^(int fin) { (void)fin; v0(b, "release"); });
}
static long footBtnKind(id_t b) {
    id_t k = b ? objc_getAssociatedObject(b, &kFootBtnKind) : NULL;
    if (k && respondsTo(k, "doubleValue")) return (long)mDouble(k, "doubleValue");
    long t = (b && respondsTo(b, "tag")) ? (long)m0(b, "tag") : -1;
    return (t == 272 || b == g_footJoin) ? 1 : 2;   /* 旧钮兜底 */
}
static int footBtnIsPrimary(id_t b) { return footBtnKind(b) == 1; }
static void onFootPressDown(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    footBtnScale(sender, 0.96, 0.14);   /* beta1按压缩放弹簧 */
    long kind = footBtnKind(sender);
    if (kind == 1) mD(sender, "setAlpha:", 0.86);
    else {
        id_t col = kind == 3 ? ceRed() : ceAccent(); /* 按下只字色+缩放,玻璃折射交系统 */
        mCN(sender, "setTitleColor:forState:", col, 0);
        mCN(sender, "setTitleColor:forState:", col, 1);
    }
}
static void onFootPressUp(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    footBtnScale(sender, 1.0, 0.22);
    long kind = footBtnKind(sender);
    if (kind == 1) mD(sender, "setAlpha:", 1.0);
    else if (!objc_getAssociatedObject(sender, &kFootFlashOrig)) {
        v1(sender, "setBackgroundColor:", ceCard());
        id_t fg = kind == 3 ? ceRed() : ceInk();   /* 危险钮恢复红字,不靠tag猜 */
        mCN(sender, "setTitleColor:forState:", fg, 0);
        mCN(sender, "setTitleColor:forState:", fg, 1);
    }
}
static void footAttachPress(id_t b) {
    if (!b || !g_actionTarget) return;
    vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doFootPressDown:"), 1UL);
    vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doFootPressUp:"), 64UL | 128UL | 256UL);
}
static void onFootFlashRestore(id_t self, SEL_T cmd, id_t b) {
    (void)self; (void)cmd;
    if (!b) return;
    /* 闪退根因(2026-12-26真机点全选):orig只靠associated retain保活
       (换确认标题后按钮已释放原标题),旧版先清associated再setTitle:
       orig——清的那一刻引用归零释放,随后用野指针必崩(约0.8s后)。
       先retain保活,用完再release。 */
    id_t orig = objc_getAssociatedObject(b, &kFootFlashOrig);
    if (orig) v0(orig, "retain");
    objc_setAssociatedObject(b, &kFootFlashOrig, NULL, 1);
    if (!m0(b, "superview")) {   /* 底栏已重建:钮已摘下,只清状态不碰界面 */
        if (orig) v0(orig, "release");
        return;
    }
    if (b == g_footJoin) scanFootJoinRefresh();
    else if (orig) btnRetitle(b, utf8(orig));   /* 玻璃配置通道换字 */
    if (orig) v0(orig, "release");
    long kind = footBtnKind(b);
    if (kind == 1) mD(b, "setAlpha:", 1.0);
    else {
        v1(b, "setBackgroundColor:", ceCard());
        id_t fg = kind == 3 ? ceRed() : ceInk();
        mCN(b, "setTitleColor:forState:", fg, 0);
        mCN(b, "setTitleColor:forState:", fg, 1);
    }
    footBtnScale(b, 1.0, 0.22);
}
static void footFlash(id_t b, const char *flashTitle) {
    if (!b || !flashTitle || !m0(b, "superview")) return;   /* 已摘下的钮不排恢复 */
    if (!objc_getAssociatedObject(b, &kFootFlashOrig)) {
        id_t cur = m0(b, "currentTitle");
        objc_setAssociatedObject(b, &kFootFlashOrig, cur ? cur : ns(""), 1);
    }
    if (g_actionTarget && K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doFootFlashRestore:"), b);
    { id_t btn = b; ceCrossfade(btn); }   /* 确认态换字交叉淡化 */
    btnRetitle(b, flashTitle);   /* 玻璃配置通道,不被attributedTitle盖 */
    if (!footBtnIsPrimary(b)) {
        id_t col = footBtnKind(b) == 3 ? ceRed() : ceAccent(); /* 确认态字色高亮,不垫底色 */
        mCN(b, "setTitleColor:forState:", col, 0);
        mCN(b, "setTitleColor:forState:", col, 1);
    }
    footBtnScale(b, 1.0, 0.22);
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doFootFlashRestore:"), b, 0.8);   /* 约0.8秒恢复 */
}
/* 酷安紧凑底栏次钮:白卡+0.5描边+圆角14,col仅危险等语义字色。
   tag/回调/按压确认反馈不变。 */
static id_t ref5TextBtn(id_t parent, const char *title, CGRect_t r, double fs,
                        const char *sel, long tag, id_t col) {
    id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(b, "setFrame:", r);
    id_t fg = col ? col : ceInk();
    if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
    v1(b, "setBackgroundColor:", ceCard());
    roundView(b, 14); vBool(b, "setClipsToBounds:", 1);
    qhStroke(b, tinted(ceInk(), 0.14), 0.5);
    mCN(b, "setTitle:forState:", ns(title), 0);
    mCN(b, "setTitle:forState:", ns(title), 1);
    mCN(b, "setTitleColor:forState:", fg, 0);
    mCN(b, "setTitleColor:forState:", fg, 1);
    objc_setAssociatedObject(b, &kBtnCfgFs, numd(fs), 1);   /* btnRetitle换字保字号字色 */
    objc_setAssociatedObject(b, &kBtnCfgFg, fg, 1);
    footMarkBtn(b, col ? 3 : 2);   /* 带语义色=危险钮,恢复红字 */
    footAttachPress(b);
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) { v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.30));
               vBool(lbl, "setAdjustsFontSizeToFitWidth:", 1);
               if (respondsTo(lbl, "setMinimumScaleFactor:"))
                   mD(lbl, "setMinimumScaleFactor:", 0.8); }
    ceA11y(b, title, 0);
    newTap(b, sel, tag);
    v1(parent, "addSubview:", b);
    return b;
}
/* 酷安紧凑底栏主钮:主题色实心+白字+圆角14(替代染色玻璃btnRefPrimary,
   仅底栏用;btnRetitle无configuration走ceSetButtonTitle换计数)。
   footMark kind1:按压只动alpha+缩放。 */
static id_t footPrimaryBtn(const char *title, CGRect_t r, double fs) {
    id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(b, "setFrame:", r);
    if (respondsTo(b, "setConfiguration:")) v1(b, "setConfiguration:", NULL);
    v1(b, "setBackgroundColor:", ceAccent());
    roundView(b, 14); vBool(b, "setClipsToBounds:", 1);
    mCN(b, "setTitle:forState:", ns(title), 0);
    mCN(b, "setTitle:forState:", ns(title), 1);
    mCN(b, "setTitleColor:forState:", ceWhite(), 0);
    mCN(b, "setTitleColor:forState:", ceWhite(), 1);
    objc_setAssociatedObject(b, &kBtnCfgFs, numd(fs), 1);
    objc_setAssociatedObject(b, &kBtnCfgFg, ceWhite(), 1);
    footMarkBtn(b, 1);
    footAttachPress(b);
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) { v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.36));
               vBool(lbl, "setAdjustsFontSizeToFitWidth:", 1);
               if (respondsTo(lbl, "setMinimumScaleFactor:"))
                   mD(lbl, "setMinimumScaleFactor:", 0.8); }
    ceA11y(b, title, 0);
    return b;
}
static double g_footLibW;
static int g_footLibTab = -1;
static int footLibMorphable(double w) {
    if (g_scanTab != 3 || !g_footAdd || !g_footSave || !g_libFilterF) return 0;
    if (g_footLibW != w) return 0;
    if (m0(g_footAdd, "superview") != g_scanFooter) return 0;
    if (m0(g_footSave, "superview") != g_scanFooter) return 0;
    if (m0(g_libFilterF, "superview") != g_scanFooter) return 0;
    for (int i = 0; i < 3; i++)
        if (!g_footBatch[i] || m0(g_footBatch[i], "superview") != g_scanFooter) return 0;
    return 1;
}
/* 我的库底栏重排(2026-12-27用户定:底部一坨好好整):两行呼吸排版
   筛选框y8高40/按钮行y56高44/底衬8,左右内缩12钮间距8,五钮字号12.5 */
static void footLibFrames(double w, int showAdd, CGRect_t out[5]) {
    static const double wt5[5] = {1.45, 0.72, 0.72, 1.65, 1.20}; /* build386 保存/删除加宽,全选反选两字够用 */   /* build385 保存加宽防截断;添加/全选反选紧凑/删除置末防误触 */
    static const double wt4[4] = {0.85, 0.85, 1.60, 1.20};
    double by = 58;
    if (showAdd) {
        double unit = (w - 24 - 32) / 5.74, x = 12; /* build386 除数=权重和,左右内缩对称 */
        for (int i = 0; i < 5; i++) { out[i] = RECT(x, by, unit * wt5[i], 40); x += unit * wt5[i] + 8; }
    } else {
        double unit = (w - 24 - 24) / 4.50, x = 12;
        out[0] = RECT(12, by, unit * wt5[0], 40);
        for (int i = 0; i < 4; i++) { out[i + 1] = RECT(x, by, unit * wt4[i], 40); x += unit * wt4[i] + 8; }
    }
}
static void footLibMorph(double w) {
    int showAdd = (g_homeTab == 0);
    if (g_footLibTab != g_homeTab) {
        /* 筛选框常驻:只换占位字并交叉淡化,输入内容/焦点不丢 */
        v1(g_libFilterF, "setPlaceholder:",
           ns(showAdd ? "筛选名称 / Bundle ID / 区服" : "输入首字定位分组（不筛选）"));
        ceCrossfade(g_libFilterF);
        g_footLibTab = g_homeTab;
    }
    /* 04:28重设计:保存当前所选并入批量行,底栏152->92 */
    CGRect_t ff[5]; footLibFrames(w, showAdd, ff);
    id_t al = m0(g_footAdd, "layer");
    if (showAdd) {
        vBool(g_footAdd, "setHidden:", 0);
        mD(g_footAdd, "setAlpha:", 1.0);
        vBool(g_footAdd, "setUserInteractionEnabled:", 1);
        animFrameEase(g_footAdd, ff[0], 0.35, 1); /* build386 位置/尺寸同弹簧曲线,back过冲8pt压邻钮 */
        if (al && respondsTo(al, "addAnimation:forKey:")) {
            id_t op = ceAnimeAnim("opacity", 0.0, 1.0, 0.22, 0, CE_ANIME_EXPO);
            if (op) m2(al, "addAnimation:forKey:", op, ns("anime.foot.op"));
            id_t sc = ceAnimeAnim("transform.scale", 0.96, 1.0, 0.18, 0, CE_ANIME_EXPO);
            if (sc) m2(al, "addAnimation:forKey:", sc, ns("anime.foot.sc"));
        }
    } else {
        vBool(g_footAdd, "setUserInteractionEnabled:", 0);
        if (al && respondsTo(al, "addAnimation:forKey:")) {
            id_t op = ceAnimeAnim("opacity", 1.0, 0.0, 0.22, 0, CE_ANIME_QUAD);
            if (op) m2(al, "addAnimation:forKey:", op, ns("anime.foot.op"));
            id_t sc = ceAnimeAnim("transform.scale", 1.0, 0.96, 0.18, 0, CE_ANIME_QUAD);
            if (sc) m2(al, "addAnimation:forKey:", sc, ns("anime.foot.sc"));
        }
        mD(g_footAdd, "setAlpha:", 0.0);   /* 模型定格 0,动画结束不回弹闪现 */
    }
    for (int i = 0; i < 3; i++) animFrameEase(g_footBatch[i], ff[i == 2 ? 4 : i + 1], 0.35, 1);   /* 顺序:添加/全选/反选/保存/删除 */
    if (g_footSave) animFrameEase(g_footSave, ff[3], 0.35, 1);
    crumbLog("底部按钮衔接动画 homeTab=%d showAdd=%d", g_homeTab, showAdd);
}
/* untemplated-ui重设计:主按钮带已选计数,后果可见不靠猜 */
static void scanFootJoinRefresh(void) {
    if (!g_footJoin || m0(g_footJoin, "superview") != g_scanFooter) return;
    int n = 0;
    if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) n = coSelCount();
    else if (g_scanTab == 2 && g_searchView == 2) {
        for (int i = 0; i < g_companyTotal; i++)
            if ((g_scanState[i] == 1 || g_scanState[i] == 3) && g_scanFound[i].sel) n++;
    } else if (g_scanTab == 2) {
        int sn = 0; ScanItem *items = scanCurItems(&sn);
        for (int i = 0; i < sn; i++) if (items[i].sel) n++;
    } else return;
    char t[64]; snprintf(t, sizeof(t), "加入未确认（%d）", n);
    { id_t cur = m0(g_footJoin, "currentTitle");
      const char *cs = cur ? (const char *)m0(cur, "UTF8String") : NULL;
      if (!cs || strcmp(cs, t) != 0) ceCrossfade(g_footJoin); }
    btnRetitle(g_footJoin, t);
    ceA11y(g_footJoin, t, 0);
}
void scanRenderFooter(void) {
    if (!g_scanFooter) return;
    if (g_libFilterF && m0(g_libFilterF, "superview") && mBool0(g_libFilterF, "isFirstResponder")) return; /* 输入中不重建，免丢焦点 */
    {   /* 同变体不重建（合 2.1）：玻璃按钮反复销毁重建=闪 */
        /* build386 s_footKey全局化供软重启复位(原static无法复位=闪退链) */
        long fk = ((long)g_scanTab * 100000L + (long)g_searchView * 10000L +
                  (long)g_searchMode * 1000L + (long)g_homeTab * 100L + (long)g_scanCardW) * 100L
                  + ceThemeColorIdx(); /* build387 形态键含主题,切主题五钮必重套 */
        id_t subs = m0(g_scanFooter, "subviews");
        if (fk == g_footKey386 && subs && countOf(subs) > 0 &&
            /* build386 早退校验常驻钮真在当前footer,防软重启后悬空早退 */
            (g_scanTab != 3 || (g_footAdd && m0(g_footAdd,"superview") == g_scanFooter &&
                                g_footSave && m0(g_footSave,"superview") == g_scanFooter))) {
            if (g_libFilterF && m0(g_libFilterF, "superview") &&
                !mBool0(g_libFilterF, "isFirstResponder")) {
                const char *cur = utf8(m0(g_libFilterF, "text"));
                if (strcmp(cur, g_libFilterText))
                    ceNoAnim(^{ v1(g_libFilterF, "setText:", ns(g_libFilterText)); });
            }
            return;
        }
        /* 我的库内未确认/已入库切换:常驻按钮衔接动画,不整行销毁重建 */
        if (footLibMorphable(g_scanCardW)) {
            g_footKey386 = fk;
            footLibMorph(g_scanCardW);
            return;
        }
        g_footKey386 = fk;
    }
    clearSubviews(g_scanFooter);
    g_libFilterF = NULL;
    g_footAdd = NULL; g_footSave = NULL; g_footJoin = NULL; g_footLibW = 0; g_footLibTab = -1;
    g_footBatch[0] = g_footBatch[1] = g_footBatch[2] = NULL;
    double cw = g_scanCardW, w = cw;   /* beta1工具条与dock同宽 */
    if (g_scanTab == 2 && g_searchView == 2) {
        /* 04:28重设计:全选/反选/加入未确认/保存当前所选并一行,底栏102->52 */
        /* beta1评审玻璃工具条:主钮主题染色,其余无色玻璃,等高48 */
        /* beta1三段统一:四钮等高44(与我的库五钮同高)同间距8,宽度按文案比例撑满托盘 */
        double unit = (w - 16.0 - 24.0) / 4.46;
        double bwA = unit * 1.50, bwB = unit * 0.75, bwC = unit * 0.75, bwD = unit * 1.46;   /* build385 保存钮加宽容图标+字,两分支同步 */
        id_t b3 = footPrimaryBtn("加入未确认（0）", RECT(8, 12, bwA, 40), 13.5);
        newTap(b3, "doScanAction:", 272); v1(g_scanFooter, "addSubview:", b3); g_footJoin = b3; scanFootJoinRefresh();
        id_t b1 = ref5TextBtn(g_scanFooter, "全选", RECT(8 + bwA + 8, 12, bwB, 40), 13.0, "doScanAction:", 270, NULL);
        id_t b2 = ref5TextBtn(g_scanFooter, "反选", RECT(8 + bwA + bwB + 16, 12, bwC, 40), 13.0, "doScanAction:", 271, NULL);
        id_t sv = ref5TextBtn(g_scanFooter, "保存当前所选", RECT(8 + bwA + bwB + bwC + 24, 12, bwD, 40), 12.5, "doScanAction:", 273, NULL);
        { static int s_footFaded = 0;
          if (!s_footFaded) { s_footFaded = 1;
              animeFadeIn(b3, 0.0, 8.0); animeFadeIn(b1, 0.04, 8.0);
              animeFadeIn(b2, 0.08, 8.0); animeFadeIn(sv, 0.12, 8.0); } }
        return;
    }
    if (g_scanTab == 1 || g_scanTab == 2) {
        if (g_scanTab == 2 && g_searchView == 1 && g_searchMode == 1) {
            { id_t lb = newLabel(g_scanFooter, 16, 12, w - 176, 40, "五区服合并结果直接进「我的库 · 未确认」，在那里勾选保存", 11.5, 0.05, ceMuted());
              v1Long(lb, "setNumberOfLines:", 2); }
            ref5TextBtn(g_scanFooter, "保存当前所选", RECT(w - 148, 12, 140, 40), 12.5, "doScanAction:", 273, NULL);
            return;
        }
        /* 04:28重设计:全选/反选/加入未确认/保存当前所选并一行,底栏102->52 */
        /* beta1评审玻璃工具条:主钮主题染色,其余无色玻璃,等高48 */
        /* beta1三段统一:四钮等高44(与我的库五钮同高)同间距8,宽度按文案比例撑满托盘 */
        double unit = (w - 16.0 - 24.0) / 4.46;
        double bwA = unit * 1.50, bwB = unit * 0.75, bwC = unit * 0.75, bwD = unit * 1.46;   /* build385 保存钮加宽容图标+字,两分支同步 */
        id_t b3 = footPrimaryBtn("加入未确认（0）", RECT(8, 12, bwA, 40), 13.5);
        newTap(b3, "doScanAction:", 272); v1(g_scanFooter, "addSubview:", b3); g_footJoin = b3; scanFootJoinRefresh();
        id_t b1 = ref5TextBtn(g_scanFooter, "全选", RECT(8 + bwA + 8, 12, bwB, 40), 13.0, "doScanAction:", 270, NULL);
        id_t b2 = ref5TextBtn(g_scanFooter, "反选", RECT(8 + bwA + bwB + 16, 12, bwC, 40), 13.0, "doScanAction:", 271, NULL);
        id_t sv = ref5TextBtn(g_scanFooter, "保存当前所选", RECT(8 + bwA + bwB + bwC + 24, 12, bwD, 40), 12.5, "doScanAction:", 273, NULL);
        { static int s_footFaded = 0;
          if (!s_footFaded) { s_footFaded = 1;
              animeFadeIn(b3, 0.0, 8.0); animeFadeIn(b1, 0.04, 8.0);
              animeFadeIn(b2, 0.08, 8.0); animeFadeIn(sv, 0.12, 8.0); } }
        return;
    }
    /* 我的库工具栏：筛选 + 添加到 ID 库（仅未确认）+ 全选/反选/删除选中 */
    g_libFilterF = acctField(g_scanFooter, 12, 8, w - 24,
        g_homeTab == 0 ? "筛选名称 / Bundle ID / 区服" : "输入首字定位分组（不筛选）", 0);
    if (g_libFilterText[0]) v1(g_libFilterF, "setText:", ns(g_libFilterText));
    vTarget(g_libFilterF, "addTarget:action:forControlEvents:", g_actionTarget, S("doLibFilterEdit"), 131072UL);
    vTarget(g_libFilterF, "addTarget:action:forControlEvents:", g_actionTarget, S("doLibFilterGo"), 524288UL);
    if (g_libFilterF) { vR(g_libFilterF, "setFrame:", RECT(12, 8, w - 24, 40));
        /* beta1三段统一:筛选框与次按钮同浅玻璃底+细边,在同一托盘体系内 */
        /* 筛选框独立玻璃胶囊(控件形态),不靠外托盘底色 */
        v1(g_libFilterF, "setBackgroundColor:", ceCard());
        { id_t gl = glassLayerOf(g_libFilterF); if (gl) v0(gl, "removeFromSuperview"); }
        roundView(g_libFilterF, 14); vBool(g_libFilterF, "setClipsToBounds:", 1);
        qhStroke(g_libFilterF, tinted(ceInk(), 0.14), 0.5); }
    ceA11y(g_libFilterF, g_homeTab == 0 ? "筛选名称、Bundle ID 或区服" : "输入首字定位分组（不筛选）", 0);
    /* 常驻按钮一次建齐(添加到 ID 库在已入库时隐身占位),切换走衔接动画变形,
       不再整行销毁重建导致全选等按钮瞬移变宽。 */
    { CGRect_t ff[5]; footLibFrames(w, g_homeTab == 0, ff);
      g_footAdd = footPrimaryBtn("添加到 ID 库", ff[0], 12.5);
      newTap(g_footAdd, "doCommit", 0); v1(g_scanFooter, "addSubview:", g_footAdd);
      if (g_homeTab != 0) {
          mD(g_footAdd, "setAlpha:", 0.0);
          vBool(g_footAdd, "setUserInteractionEnabled:", 0);
      }
      const char *bt[3] = { "全选", "反选", "删除选中" };
      for (int i = 0; i < 3; i++)
          g_footBatch[i] = ref5TextBtn(g_scanFooter, bt[i], ff[i == 2 ? 4 : i + 1], 12.5,
                                       "doBatch:", i, i == 2 ? ceRed() : NULL);
      g_footLibW = w; g_footLibTab = g_homeTab;
      /* build386 五钮清残留图标(保存星/删除桶挤字) */
      { id_t fb386[4] = { g_footAdd, g_footBatch[0], g_footBatch[1], g_footBatch[2] };
        for (int i = 0; i < 4; i++) if (fb386[i]) {
            mCN(fb386[i],"setImage:forState:",NULL,0);
            mCN(fb386[i],"setImage:forState:",NULL,1);
            UIEdgeInsets_t zi386 = {0,0,0,0};
            vEdge(fb386[i], "setImageEdgeInsets:", zi386);
            vEdge(fb386[i], "setTitleEdgeInsets:", zi386); } } }
    { CGRect_t ff[5]; footLibFrames(w, g_homeTab == 0, ff);
      g_footSave = ref5TextBtn(g_scanFooter, "保存当前所选", ff[3], 12.5,
                               "doScanAction:", 273, NULL);
      if (g_footSave) {
          mCN(g_footSave,"setImage:forState:",NULL,0);
          mCN(g_footSave,"setImage:forState:",NULL,1);
          UIEdgeInsets_t zi386 = {0,0,0,0};
          vEdge(g_footSave, "setImageEdgeInsets:", zi386);
          vEdge(g_footSave, "setTitleEdgeInsets:", zi386); } }
}
/* 2.6旧快照清干净(2026-12-27视频:切换重影叠字):旧淡出fill forwards
   不移除会把半透明旧层留给新内容叠字。切换开始/settle重建前/新过渡
   前三处清scan.x/y/o并复位opacity,两视图都清(切走的视图不带残影回来)。 */
static void scanClearOldSnapshot(void) {
    id_t views[2] = { g_scanBody, g_homeList };
    for (int i = 0; i < 2; i++) {
        if (!views[i]) continue;
        id_t layer = m0(views[i], "layer");
        if (!layer) continue;
        if (respondsTo(layer, "removeAnimationForKey:")) {
            v1(layer, "removeAnimationForKey:", ns("scan.x"));
            v1(layer, "removeAnimationForKey:", ns("scan.y"));
            v1(layer, "removeAnimationForKey:", ns("scan.o"));
        }
        vFloat(layer, "setOpacity:", 1.0f); /* ai.db80 opacity float通道,mD写恒0毒化body/homeList */
    }
}
static void scanBodyTransition(int fwd) {
    /* beta1三段切换:内容轻位移+交叉淡化与指示弹簧同拍(真机:直接卡闪);
       从当前 presentation 位移接续,连点不跳变;Reduce Motion 由
       basicAnim 降档(时长封顶0.12)。幅度轻,不新增玻璃采样。 */
    id_t view = (g_scanTab == 3 && g_homeList) ? g_homeList : g_scanBody;
    if (!view) return;
    id_t layer = m0(view, "layer");
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    double cur = 0;
    id_t pres = respondsTo(layer, "presentationLayer") ? m0(layer, "presentationLayer") : NULL;
    id_t cv = pres ? m1(pres, "valueForKeyPath:", ns("transform.translation.x")) : NULL;
    if (cv && respondsTo(cv, "doubleValue")) cur = mDouble(cv, "doubleValue");
    scanClearOldSnapshot();   /* 新过渡前旧快照清干净,不叠字 */
    /* 2.6切换过渡(2026-12-27用户定:公司系/推荐类目切换无过渡):
       新内容按切换方向滑入+缓升+淡入,0.42秒慢起慢收,不闪不突现;
       旧内容在scanSwitchRender点按同帧先淡到0.55,settle重建后接续。 */
    /* 2.6切换保位后动画在原地可见:轻位移缓升18+方向14,淡入0.70起
       (旧0.82太浅+跳顶盖住=用户看不到动画);不从0淡防闪屏。 */
    double dx = (fwd ? 14.0 : -14.0) + cur * 0.4; /* 顶部推荐/搜索轻位移,不大横移闪屏 */
    id_t tf = ceEaseCurve(1);
    id_t ax = basicAnim("transform.translation.x", numd(dx), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);   /* ai.db102 入场照工具栏开参数 */
    if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ax, ns("scan.x")); }
    id_t ay = basicAnim("transform.translation.y", numd(fwd ? 18.0 : -18.0), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0); /* ai.db102 缓升/缓降轻位移照工具栏开参数 */
    if (ay) { if (tf) v1(ay, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ay, ns("scan.y")); }
    id_t ao = basicAnim("opacity", numd(0.70), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0); /* ai.db102 浅淡防闪屏照工具栏开参数 */
    if (ao) { if (tf) v1(ao, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ao, ns("scan.o")); }
}
static void scanRender(void);
static void rebuildHomeList(void);
/* 切换延后一拍重建：先让指示滑动+按压反馈出帧，重列表/图标解码/网络不在点按同帧堵主线程；
   连点只认最后一次（代次+取消旧 perform）。load: 0无 2我的库列表 */
/* 点击同帧先刷所有按钮底色(区服/页签/类目/公司系/二选一),网格与校验延后;
   旧版类目/公司系底色要等settle整页重建,图标加载时底色跟不上点击显卡。 */
static void scanPaintSelectionNow(void) {
    scanRenderHead();
    if (g_recStrip) for (int i = 0; i < CAT_N; i++)
        chipSetSel(g_recChipTrack[i], g_recChipBtn[i], g_recChipSpin[i], &g_recChipSel[i],
                   i == g_recCat ? 1 : 0, 13.5);
    if (g_coChipBox) for (int i = 0; i < 13; i++) {
        int idx = i == 0 ? -2 : i - 1;
        chipSetSel(g_coChipTrack[i], g_coChipBtn[i], g_coChipSpin[i], &g_coChipSel[i],
                   (g_searchView == 0 && g_coIdx == idx) ? 1 : 0, 12.5);
    }
    if (g_pairModeBox.box && g_pairModeBox.sel != g_searchMode) {
        double bw = frameOf(g_pairModeBox.ind).size.w;
        if (bw > 0) animeFrameEase(g_pairModeBox.ind,
                                  RECT(3.0 + bw * g_searchMode, 3, bw, 24), 0.50); /* beta1 ref5指示 */
        scanPairBtnStyle(g_pairModeBox.btn[0], g_searchMode == 0);
        scanPairBtnStyle(g_pairModeBox.btn[1], g_searchMode == 1);
        g_pairModeBox.sel = g_searchMode;
        g_pairModeX = 3.0 + bw * g_searchMode;
    }
    crumbLog("按钮底色跟随点击 tab=%d region=%d cat=%d coIdx=%d mode=%d",
             g_scanTab, g_scanRegion, g_recCat, g_coIdx, g_searchMode);
}

/* snapshot 状态快照系统(iOS,2026-12-27用户定:缓存下来记住上次退出状态,
   进去别上下跳):页面/查ID子页/公司系类目区服/滚动位/选中/已建格数
   存SQLite KV(ns=ui_snapshot),切页/切子页/进后台落盘;启动首帧前读回
   定页定子页,首建后无动画落滚动位。图标本体已落盘缓存(iconUnified),
   恢复shown保证深滚处格子已建、图标直贴缓存不空白不跳。 */
static double g_snapOffScan = -1, g_snapOffHome = -1, g_snapOffIcon = -1;
static int g_snapLoaded, g_snapTab = 2;
static int g_snapPendScan, g_snapPendHome, g_snapPendIcon;   /* 按页pending,某页未建不丢其余页 */
static int uiStateRestoredTab(void);
static void uiStateSave(void) {
    if (!g_snapLoaded) uiStateRestoredTab();   /* 存储未就绪重试恢复 */
    if (!g_snapLoaded) return;   /* 仍未恢复完不覆盖旧快照 */
    storeEnsureOpen(); if (!storeReady()) return;
    char sel[8192]; int sp = 0; sel[0] = 0;
    if (g_coRender) for (int i = 0; i < g_coRenderN && sp < 7800; i++)
        if (g_coRender[i].sel && g_coRender[i].bid[0])
            sp += snprintf(sel + sp, sizeof(sel) - (size_t)sp, ",%s", g_coRender[i].bid);
    if (sp && sp < 8100) snprintf(sel + sp, sizeof(sel) - (size_t)sp, ",");
    int selCo = g_coIdx, selRg = g_coRegion;
    if (g_snapSelPending && g_snapSel[0]) {
        snprintf(sel, sizeof(sel), "%s", g_snapSel);   /* snapshot 待恢复选中未应用前不被空选中覆盖 */
        selCo = g_snapSelCoIdx; selRg = g_snapSelRegion;
    }
    char buf[9000];
    int n = snprintf(buf, sizeof(buf),
        "v=1;tab=%d;scanTab=%d;coIdx=%d;region=%d;recCat=%d;searchView=%d;"
        "searchMode=%d;homeTab=%d;shown=%d;offScan=%.1f;offHome=%.1f;offIcon=%.1f;selCo=%d;selRg=%d;sel=%s",
        g_newTab >= 0 ? g_newTab : g_curDockTab, g_scanTab, g_coIdx, g_scanRegion,
        g_recCat, g_searchView, g_searchMode, g_homeTab, g_coShown,
        g_snapPendScan ? g_snapOffScan : (g_scanBody ? contentOffsetOf(g_scanBody).y : -1.0),
        g_snapPendHome ? g_snapOffHome : (g_homeList ? contentOffsetOf(g_homeList).y : -1.0),
        g_snapPendIcon ? g_snapOffIcon : (g_iconScroll ? contentOffsetOf(g_iconScroll).y : -1.0),
        selCo, selRg, sel);   /* snapshot 待落滚动位未应用前不被0覆盖 */
    if (n > 0) ids_kv_set(g_store, "ui_snapshot", "state", buf,
                          (unsigned long)(n < (int)sizeof(buf) ? n : (int)sizeof(buf) - 1));
}
static int snapInt(const char *buf, const char *key, int dflt) {
    char pat[40]; snprintf(pat, sizeof(pat), "%s=", key);
    const char *p = strstr(buf, pat); if (!p) return dflt;
    return atoi(p + strlen(pat));
}
static double snapDbl(const char *buf, const char *key, double dflt) {
    char pat[40]; snprintf(pat, sizeof(pat), "%s=", key);
    const char *p = strstr(buf, pat); if (!p) return dflt;
    return atof(p + strlen(pat));
}
static int g_snapRestoreTried;
static int uiStateRestoredTab(void) {
    if (g_snapLoaded) return g_snapTab;
    int late = g_snapRestoreTried > 0;   /* 迟到恢复不抢用户已导航的页面 */
    g_snapRestoreTried++;
    for (int i = 0; i < 5; i++) {        /* 存储未就绪短重试,不永久放弃 */
        storeEnsureOpen();
        if (storeReady()) break;
        usleep(20000);
    }
    if (!storeReady()) return 2;         /* 不置loaded,下次save/调用再重试 */
    g_snapLoaded = 1;
    long len = 0; char *buf = storeKvGet("ui_snapshot", "state", &len);
    if (!buf || len <= 0) { free(buf); return 2; }   /* 首次无快照默认Chat */
    if (!late) {
        g_snapTab = snapInt(buf, "tab", 2);
        if (g_snapTab < 0 || g_snapTab > 4) g_snapTab = 2;
        g_scanTab = snapInt(buf, "scanTab", g_scanTab);
    }
    if (g_scanTab < 1 || g_scanTab > 3) g_scanTab = 2;
    g_coIdx = snapInt(buf, "coIdx", g_coIdx);
    if (g_coIdx < -2 || g_coIdx >= CO_TOTAL) g_coIdx = 0;   /* 快照coIdx钳制防越界组 */
    g_scanRegion = snapInt(buf, "region", 0);
    if (g_scanRegion < 0 || g_scanRegion > 4) g_scanRegion = 0;
    g_coRegion = g_scanRegion;
    g_recCat = snapInt(buf, "recCat", 0);
    if (g_recCat < 0 || g_recCat >= CAT_N) g_recCat = 0;
    g_searchView = snapInt(buf, "searchView", 0);
    if (g_searchView < 0 || g_searchView > 2) g_searchView = 0;
    g_searchMode = snapInt(buf, "searchMode", 0) ? 1 : 0;
    g_homeTab = snapInt(buf, "homeTab", 0) ? 1 : 0;
    int shown = snapInt(buf, "shown", 0);
    if (shown > 120) shown = 120;
    if (shown >= 18) { g_coShown = shown; g_snapRestoreShown = shown; }
    g_snapOffScan = snapDbl(buf, "offScan", -1);
    g_snapOffHome = snapDbl(buf, "offHome", -1);
    g_snapOffIcon = snapDbl(buf, "offIcon", -1);
    g_snapPendScan = g_snapOffScan >= 0;
    g_snapPendHome = g_snapOffHome >= 0;
    g_snapPendIcon = g_snapOffIcon >= 0;
    const char *sp = strstr(buf, ";sel=");
    if (sp && sp[5]) {
        snprintf(g_snapSel, sizeof(g_snapSel), "%s", sp + 5);
        g_snapSelPending = 1;
        g_snapSelCoIdx = snapInt(buf, "selCo", g_coIdx);   /* 旧快照无此字段用coIdx兼容 */
        g_snapSelRegion = snapInt(buf, "selRg", g_scanRegion);
        if (g_snapSelRegion < 0 || g_snapSelRegion > 4) g_snapSelRegion = 0;
    }
    crumbLog("snapshot 恢复 tab=%d scanTab=%d coIdx=%d shown=%d off=%.0f",
             g_snapTab, g_scanTab, g_coIdx, shown, g_snapOffScan);
    free(buf);
    return g_snapTab;
}
static void snapApplyOne(id_t sv, double off) {
    if (!sv || off < 0) return;
    CGSize_t cs = ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(sv, S("contentSize"));
    CGRect_t bb = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(sv, S("bounds"));
    double maxOff = cs.h - bb.size.h; if (maxOff < 0) maxOff = 0;
    if (off > maxOff) off = maxOff;   /* 内容变短钳制到底不露空白不跳 */
    ceNoAnim(^{ vPoint(sv, "setContentOffset:", (CGPoint_t){0, off}); });
}
static void uiStateApplyScroll(void) {
    /* 按页落一次:视图已建才消费该页pending,未建保留等进页再恢复 */
    if (g_snapPendScan && g_scanBody) {
        g_snapPendScan = 0; snapApplyOne(g_scanBody, g_snapOffScan);
        g_snapRestoreShown = 0;
    }
    if (g_snapPendHome && g_homeList) {
        g_snapPendHome = 0; snapApplyOne(g_homeList, g_snapOffHome);
    }
    if (g_snapPendIcon && g_iconScroll) {
        g_snapPendIcon = 0; snapApplyOne(g_iconScroll, g_snapOffIcon);
    }
}
static double g_scanSettleUntil;
static void scanSwitchRender(int fwd, int load) {
    g_scanSettleUntil = scanNow() + 0.12;   /* beta1 settle窗旧界面动作拦截,防选错组 */
    g_scanAnimUntil = CACurrentMediaTime() + 0.55;   /* 切换动画窗:追加/回填/读库降预算保帧 */
    scanPaintSelectionNow();   /* 底色同帧跟随,重活settle再做 */
    scanClearOldSnapshot();   /* 连点先清上轮旧快照,不叠字 */
    { /* 2.6切换过渡:旧内容点按同帧缓淡到0.70,不突然消失 */
      id_t view = (g_scanTab == 3 && g_homeList) ? g_homeList : g_scanBody;
      id_t layer = view ? m0(view, "layer") : NULL;
      if (layer && respondsTo(layer, "addAnimation:forKey:")) {
          id_t ao = basicAnim("opacity", numd(1.0), numd(0.70), CE_TOOL_PRESS, 0.0, 0, 0);   /* ai.db102 淡出照工具栏按压参数 */
          if (ao) { id_t tf = ceEaseCurve(1); if (tf) v1(ao, "setTimingFunction:", tf);
                    v1(ao, "setFillMode:", ns("forwards")); vBool(ao, "setRemovedOnCompletion:", 0);
                    m2(layer, "addAnimation:forKey:", ao, ns("scan.o")); }
      } }
    g_scanSwitchFwd = fwd; g_scanSwitchLoad = load;
    uiStateSave();   /* snapshot 切子页落盘 */
    int gen = ++g_scanSwitchGen;
    if (g_actionTarget) {
        /* ai.db80 settle走common modes:旧perform默认mode滚动tracking期被推迟,
           forwards淡化定格拖长;旧取消object=NULL与排程gnum不匹配是空操作已删,
           代次守卫丢弃旧settle为真取消。 */
        id_t gnum = mLong(K("NSNumber"), "numberWithInt:", gen);
        dbLater("doScanSwitchSettle:", gnum, 0.10); /* ai.db80 common modes settle不被滚动饿死 */
    } else {
        scanClearOldSnapshot();
        scanRender();
        if (load == 2) rebuildHomeList();
        scanBodyTransition(fwd);
    }
}
static void onScanSwitchSettle(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    if (obj && respondsTo(obj, "intValue") &&
        (int)mLL(obj, "intValue") != g_scanSwitchGen) return;   /* 旧切换丢弃 */
    { static int offDefer = 0;   /* 离开查ID页延后重建,回页再落;封顶后照常落防状态悬空 */
      if (g_curDockTab != 0 && offDefer < 75 && g_actionTarget &&
          respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
          offDefer++;
          ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
              g_actionTarget, S("performSelector:withObject:afterDelay:"),
              S("doScanSwitchSettle:"), obj, 0.4);
          return;
      }
      offDefer = 0; }
    scanClearOldSnapshot();   /* 重建前旧快照清干净,新内容不叠旧字 */
    scanRender();
    if (g_scanSwitchLoad == 2) rebuildHomeList();   /* 我的库先建列表再播轻位移,不闪屏无动画 */
    scanBodyTransition(g_scanSwitchFwd);
}
static void scanRender(void) {
    scanLayout(); scanRenderHead(); g_scanShown = 0; scanRenderBody(); scanRenderFooter();
}
void scanShowLibrary(void) {
    g_scanTab = 3; g_homeTab = 0;
    g_scanAnimUntil = CACurrentMediaTime() + 0.45;
    scanRender();
    rebuildHomeList();
    scanBodyTransition(1);
}
static void onScanIcons(id_t self, SEL_T cmd, id_t obj) {
    g_iconTickPendingScan = 0;   /* 热回调不写面包屑,防图标风暴堵主线程 */
    (void)self; (void)cmd; (void)obj;
    if (g_scanBody && g_scanTab != 3) scanFillIcons();
}
static void onScanRefresh(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_scanBody && (g_scanTab == 1 || g_scanTab == 2)) scanRender();
}
static void onScanTick(id_t self, SEL_T cmd, id_t obj) {   /* 扫描流式回填 */
    (void)self; (void)cmd; (void)obj;
    {   /* 本tick完成的一批512路一次落批,不逐条重读库 pend512 */
        ScanItem *done[PEND_BATCH_MAX]; int dn = 0;
        for (int i = 0; i < g_companyTotal && dn < PEND_BATCH_MAX; i++) {
            if (g_scanState[i] == 1) {
                __sync_synchronize();
                done[dn++] = &g_scanFound[i];
                g_scanState[i] = 3;
            }
        }
        if (dn > 0) { int full = 0;
            pendAddBatch512(done, dn, kScanRegion[g_companyRegion],
                            &g_addedN, &g_dupLibN, &g_dupPendN, &full); }
    }
    if (g_companyRunning && (g_companyDone >= g_companyTotal || g_companyAlive == 0)) {
        int wasCancel = g_companyCancel;
        g_companyRunning = 0;
        if (!wasCancel) {
            g_notFoundN = 0; int netFailN = 0;
            for (int i = 0; i < g_companyTotal; i++) {
                if (g_scanState[i] == 2) g_notFoundN++;
                if (g_scanState[i] == 4) netFailN++;   /* 网络失败不计未找到,可重试 */
            }
            snprintf(g_companySummary, sizeof(g_companySummary),
                     "%s %s区扫完：找到 %d · 新增未确认 %d · 已在库 %d · 未找到 %d · 网络失败 %d(可重试)",
                     g_scanTitle, kScanRegionName[g_companyRegion],
                     g_companyTotal - g_notFoundN - netFailN, g_addedN,
                     g_dupLibN + g_dupPendN, g_notFoundN, netFailN);
        }
        if (g_scanTab == 3) rebuildHomeList();   /* 扫完不在我的库不整表建行 pend512 */
    }
    if (g_scanBody && g_scanTab == 2 && g_searchView == 2) {
        static double lastRender = 0;
        double now = scanNow();
        if (!g_companyRunning || now - lastRender > 0.30) {   /* 流式回填节流渲染 */
            lastRender = now;
            double off = 0;
            CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentOffset")); off = o.y;
            scanRenderBody();
            vPoint(g_scanBody, "setContentOffset:", (CGPoint_t){0.0, off});
        }
    }
}
static void scanClose(void) { dismissKeyboard(); }
static void scanEmbedInit(id_t card) {
    if (!card || g_scanBody) return;
    CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(card, S("frame"));
    g_scanCardW = cf.size.w;
    g_scanHead = initFrame(C("UIView"), RECT(0, 0, cf.size.w, CE_MAKE_HEAD_H));
    v1(card, "addSubview:", g_scanHead);
    g_scanFixed = initFrame(C("UIView"), RECT(0, CE_MAKE_HEAD_H, cf.size.w, 122));
    v1(g_scanFixed, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_scanFixed, "setOpaque:", 0);
    vBool(g_scanFixed, "setClipsToBounds:", 0); /* 两侧玻璃不裁切 */
    v1(card, "addSubview:", g_scanFixed); v0(g_scanFixed, "retain"); g_scanFixedFwd = g_scanFixed;
    g_scanBody = initFrame(C("UIScrollView"), RECT(8, 358, cf.size.w - 16, 300));
    v1(g_scanBody, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_scanBody, "setOpaque:", 0); /* 网格滚动层去灰底 */
    vBool(g_scanBody, "setShowsVerticalScrollIndicator:", 0);
    kbScroll(g_scanBody);
    v1(card, "addSubview:", g_scanBody);
    g_scanFooter = initFrame(C("UIView"), RECT(0, cf.size.h - 88, cf.size.w, 88));
    v1(card, "addSubview:", g_scanFooter);
    g_scanStatus = newLabel(g_scanFooter, 16, 0, cf.size.w - 32, 14, "", 11, 0.05, ceMuted());
    vBool(g_scanStatus, "setHidden:", 1);
    scanRender();   /* 框架+内置数据本地立刻显示 */
}
/* 导入名单：方式选择 + 粘贴文本弹窗 */
static id_t g_impMask, g_pasteView;
static void impClose(void) {
    dismissKeyboard();
    if (g_impMask) { fadeMaskOut(g_impMask); g_impMask = NULL; g_pasteView = NULL; }
}
static id_t impModalCard(double h, const char *title) {
    impClose();
    id_t host = topMostView();
    if (!host) return NULL;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_impMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);
    id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bg, "setFrame:", RECT(0, 0, W, H));
    newTap(bg, "doScanAction:", 825);
    v1(mask, "addSubview:", bg);
    double cw = W - 36;
    id_t card = initFrame(C("UIView"), RECT(18, (H - h) / 2 - 40, cw, h));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.5, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    v1(mask, "addSubview:", card);
    newLabel(card, 20, 16, cw - 100, 28, title, 18, 0.4, ceInk());
    id_t xb = btnGhost("关闭", RECT(cw - 78, 16, 62, 32), 13.5);
    newTap(xb, "doScanAction:", 825); v1(card, "addSubview:", xb);
    /* build335 只建壳:调用方内容建完 presentModal,先播后建=跳帧 */
    return card;
}
static void impShowChoice(void) {
    id_t card = impModalCard(330, "导入名单扫描");
    if (!card) return;
    CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(card, S("frame"));
    double cw = cf.size.w;
    id_t guide = newLabel(card, 20, 52, cw - 40, 62,
        "历史已购两条路：①官方 App Store 头像→已购项目，查看后把应用名粘贴进来；"
        "②苹果官网数据与隐私（privacy.apple.com）申请数据副本，导入其中的 csv/json 文件。"
        "导出文件格式不固定，解析不到就改粘贴名单。",
        12.5, 0.05, ceMuted());
    v1Long(guide, "setNumberOfLines:", 4);
    id_t b1 = btnPrimary("选名单文件（txt/csv/json）", RECT(20, 126, cw - 40, 46), 15);
    newTap(b1, "doScanAction:", 821); v1(card, "addSubview:", b1);
    id_t b2 = btnGhost("粘贴文本名单", RECT(20, 184, cw - 40, 46), 15);
    newTap(b2, "doScanAction:", 822); v1(card, "addSubview:", b2);
    char tip[160];
    snprintf(tip, sizeof(tip), "粘贴名单按当前%s批量扫描进未确认；文件名单五区服合并查询。", kScanRegionName[g_scanRegion]);
    newLabel(card, 20, 244, cw - 40, 40, tip, 12, 0.05, ceMuted());
    presentModal(m0(card, "superview"), card, NULL);   /* build335 内容建完才展开 */
}
static void impShowPaste(void) {
    id_t card = impModalCard(430, "粘贴文本名单");
    if (!card) return;
    CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(card, S("frame"));
    double cw = cf.size.w;
    id_t guide = newLabel(card, 20, 52, cw - 40, 44,
        "一行一个应用名，也支持逗号/分号/斜杠分隔。官方 App Store 头像→已购项目可查看历史 App，抄/粘名字到这里即可。",
        12.5, 0.05, ceMuted());
    v1Long(guide, "setNumberOfLines:", 3);
    g_pasteView = initFrame(C("UITextView"), RECT(20, 104, cw - 40, 190));
    glassField(g_pasteView, 20);   /* 抄消息框液态(02:44定) */
    v1(g_pasteView, "setFont:", mD(K("UIFont"), "systemFontOfSize:", 15));
    v1(g_pasteView, "setTextColor:", ceInk());
    vBool(g_pasteView, "setEditable:", 1);
    v1(card, "addSubview:", g_pasteView);
    double bw = (cw - 48) / 2.0;
    id_t b1 = btnGhost("从剪贴板填入", RECT(20, 308, bw, 44), 14.5);
    newTap(b1, "doScanAction:", 824); v1(card, "addSubview:", b1);
    id_t b2 = btnPrimary("开始扫描", RECT(28 + bw, 308, bw, 44), 14.5);
    newTap(b2, "doScanAction:", 823); v1(card, "addSubview:", b2);
    char tip[140];
    snprintf(tip, sizeof(tip), "按当前%s扫描，去重后进「我的库 · 未确认」，最多 %d 个。", kScanRegionName[g_scanRegion], SCAN_NAME_MAX);
    newLabel(card, 20, 364, cw - 40, 36, tip, 12, 0.05, ceMuted());
    presentModal(m0(card, "superview"), card, NULL);
}
static void impPasteStart(void) {
    const char *tx = g_pasteView ? utf8(m0(g_pasteView, "text")) : "";
    static char buf[65536];
    snprintf(buf, sizeof(buf), "%s", tx ? tx : "");
    for (char *q = buf; q[0] && q[1] && q[2]; q++)
        if ((unsigned char)q[0] == 0xEF && (unsigned char)q[1] == 0xBC && (unsigned char)q[2] == 0x8C) { q[0] = ','; q[1] = ' '; q[2] = ' '; }
        else if ((unsigned char)q[0] == 0xE3 && (unsigned char)q[1] == 0x80 && (unsigned char)q[2] == 0x81) { q[0] = ','; q[1] = ' '; q[2] = ' '; }
    /* 无换行无逗号时才按空格切，避免拆坏带空格的英文 App 名 */
    int hasSep = strchr(buf, '\n') || strchr(buf, ',') || strchr(buf, ';') ||
                 strchr(buf, '/') || strstr(buf, "，") || strstr(buf, "、");
    static char names[SCAN_NAME_MAX][120];
    int n = 0;
    char *p = buf;
    while (*p && n < SCAN_NAME_MAX) {
        while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r' || *p == ',' ||
               *p == ';' || *p == '/' || *p == '|' || (!hasSep && *p == ' ')) p++;
        if (!*p) break;
        char *st = p;
        while (*p && *p != '\n' && *p != '\r' && *p != ',' && *p != ';' && *p != '/' &&
               *p != '|' && *p != '\t' && (hasSep || *p != ' ')) p++;
        int len = (int)(p - st);
        while (len > 0 && (st[len - 1] == ' ' || st[len - 1] == '\t')) len--;
        if (len >= 1 && len < 110) {
            char nm[120]; memcpy(nm, st, (size_t)len); nm[len] = 0;
            int dup = 0;
            for (int i = 0; i < n; i++) if (!strcmp(names[i], nm)) dup = 1;
            if (!dup) snprintf(names[n++], 120, "%s", nm);
        }
        if (*p) p++;
    }
    if (n == 0) { showNotice("名单是空的", "粘贴应用名（一行一个）后再点开始扫描。", 2); return; }
    if (g_companyRunning || g_companyAlive > 0) { showNotice("正在扫描中", "这一轮扫完或取消排空后再扫粘贴名单。", 3); return; }
    impClose();
    g_scanTab = 2; g_searchView = 2;
    scanStartNames(names, n, "粘贴名单", "");
    scanRender();
}
/* 详情弹窗 */
static void qhDetailSheet(void);
static void scanShowDetail(void) {
    /* beta1 详情改彩底底部抽屉(22b qhDetailSheet,只借排版划分),
       tag500/501/502与长按复制不变;入场只上浮淡入不飞 */
    qhDetailSheet();
}
static DetailJob *g_detailJobDone;
static void *detailWorker(void *arg) {
    DetailJob *j = (DetailJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    char url[400];
    snprintf(url, sizeof(url), "https://itunes.apple.com/lookup?id=%s&country=%s&entity=software",
             j->tid, kScanRegion[j->region]);
    id_t data = httpGetFast(url, 5, j->gen);
    id_t root = data ? jsonFromData(data) : NULL;
    id_t arr = root ? m1(root, "objectForKey:", ns("results")) : NULL;
    if (arr && isKindOf(arr, "NSArray") && countOf(arr) > 0) {
        fillFromSearchItem(atIndex(arr, 0), &j->item);
        j->ok = j->item.bid[0] != 0;
    }
    if (data) v0(data, "release");
    if (j->ok && j->gen == g_detailGen) {
        g_detailJobDone = j;   /* 主线程发布；旧槽不 free，防主线程正读时 UAF（至多漏一格） */
        scanMainTick("doScanDetailReady");
    } else free(j);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void onScanDetailReady(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    DetailJob *j = g_detailJobDone; g_detailJobDone = NULL;
    if (!j) return;
    if (j->ok && j->gen == g_detailGen && g_detailMask) {
        g_detailItem = j->item;
        g_detailRegion = j->region;
        scanShowDetail();
    }
    free(j);
}
static void onScanCopyBid(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_detailItem.bid[0]) return;
    id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
    if (pb) v1(pb, "setString:", ns(g_detailItem.bid));
    showNotice("已复制 Bundle ID", g_detailItem.bid, 1);
}
/* 加入未确认 pend512:三条路径共用512路批引擎,不逐条重读库/重解析 */
static void scanAddSelected(void) {
    int n = 0; ScanItem *items = scanCurItems(&n);
    ScanItem *sel[SCAN_MAX]; int selN = 0;
    for (int i = 0; i < n && selN < SCAN_MAX; i++) if (items[i].sel) sel[selN++] = &items[i];
    if (selN == 0) { showNotice("还没勾选", "先勾选要加入未确认的 App，或点全选。", 2); return; }
    int added = 0, dupLib = 0, dupPend = 0, full = 0;
    pendAddBatch512(sel, selN, kScanRegion[g_scanRegion], &added, &dupLib, &dupPend, &full);
    char msg[240];
    snprintf(msg, sizeof(msg), "新增未确认 %d 条 · 已在库 %d · 已在未确认 %d%s",
             added, dupLib, dupPend, full ? " · 未确认已满，部分未添加" : "");
    showNotice("加入未确认", msg, 1);
    if (added > 0) footFlash(g_footJoin, "已加入 ✓");
    if (g_scanTab == 3) rebuildHomeList();   /* 不在我的库不整表建行,切过去再建 */
}
static void scanAddFoundSelected(void) {
    ScanItem *sel[PEND_BATCH_MAX]; int selN = 0;
    for (int i = 0; i < g_companyTotal && selN < PEND_BATCH_MAX; i++)
        if ((g_scanState[i] == 1 || g_scanState[i] == 3) && g_scanFound[i].sel) sel[selN++] = &g_scanFound[i];
    if (selN == 0) { showNotice("还没勾选", "点行勾选要加入未确认的 App，或点全选。", 2); return; }
    int added = 0, dupLib = 0, dupPend = 0, full = 0;
    pendAddBatch512(sel, selN, kScanRegion[g_companyRegion], &added, &dupLib, &dupPend, &full);
    for (int i = 0; i < selN; i++) sel[i]->sel = 0;
    char msg[240];
    snprintf(msg, sizeof(msg), "新增未确认 %d 条 · 已在库 %d · 已在未确认 %d%s",
             added, dupLib, dupPend, full ? " · 未确认已满，部分未添加" : "");
    showNotice("加入未确认", msg, 1);
    if (added > 0) footFlash(g_footJoin, "已加入 ✓");
    if (g_scanTab == 3) rebuildHomeList();
    scanRenderBody();
}
static void onScanLongPress(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !respondsTo(sender, "state")) return;
    if (mLL(sender, "state") != 1) return;
    id_t view = m0(sender, "view");
    long t = (view && respondsTo(view, "tag")) ? (long)m0(view, "tag") : -1;
    ScanItem *it = NULL; int region = g_scanRegion;
    if (t >= 900 && t < 900 + FOUND_SHOW_MAX) {
        int shown = (int)(t - 900);
        if (shown >= g_foundViewN) return;
        it = &g_scanFound[g_foundView[shown]]; region = g_companyRegion;
    } else if (t >= 400 && t < 400 + SCAN_MAX) {
        int n = 0; ScanItem *items = scanCurItems(&n);
        if (t - 400 >= n) return;
        it = &items[t - 400];
    } else return;
    g_detailItem = *it;
    g_detailRegion = region;
    g_detailGen++;
    scanShowDetail();
    if (!g_detailItem.hasDetail || !g_detailItem.bid[0]) {
        DetailJob *j = (DetailJob *)calloc(1, sizeof(DetailJob));
        if (j) {
            snprintf(j->tid, sizeof(j->tid), "%s", g_detailItem.tid);
            j->region = region; j->gen = g_detailGen;
            unsigned long th = 0;
            if (pthread_create(&th, NULL, detailWorker, j) == 0) pthread_detach(th);
            else free(j);
        }
    }
}
static void scanMergedQuery(const char *word);
static void onScanSearchEdit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_actionTarget) return;
    if (K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doScanSearchFire"), NULL);
    ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"), S("doScanSearchFire"), NULL, 0.45);
}
static void onScanSearchFire(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_curDockTab != 0) return;   /* 离页丢弃防抖搜索,回页文字还在可重触发 */
    if (!g_scanBody || g_scanTab != 2 || g_searchMode != 0) return;
    if (g_searchView == 0) {   /* 网格视图：输入停顿筛选当前系，不发网络搜索 */
        const char *tx = g_scanSearchF ? utf8(m0(g_scanSearchF, "text")) : "";
        char word[128]; snprintf(word, sizeof(word), "%s", tx ? tx : "");
        if (!strcmp(word, g_coFilter)) return;
        snprintf(g_coFilter, sizeof(g_coFilter), "%s", word);
        snprintf(g_searchWord, sizeof(g_searchWord), "%s", word);
        g_coShown = 0;
        int scanWasFR = g_scanSearchF && respondsTo(g_scanSearchF, "isFirstResponder") && mBool0(g_scanSearchF, "isFirstResponder");   /* beta1:手动打字中才续焦点 */
        double off = 0;
        CGPoint_t o = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentOffset")); off = o.y;
        scanRenderBody();
        vPoint(g_scanBody, "setContentOffset:", (CGPoint_t){0.0, off});
        if (scanWasFR && g_scanSearchF) v0(g_scanSearchF, "becomeFirstResponder");   /* 手动打字中重建续焦点,键盘本来就升着;关着不自动弹 */
        return;
    }
    if (g_searchView == 1) { searchFire(); scanRender(); }
}
static void onScanSearchGo(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_scanBody || g_scanTab != 2) return;
    if (K("NSObject"))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doScanSearchFire"), NULL);
    if (g_searchMode == 1) {   /* 回车在五区服模式同样明确搜索 */
        const char *tx = g_scanSearchF ? utf8(m0(g_scanSearchF, "text")) : "";
        char word[400]; snprintf(word, sizeof(word), "%s", tx ? tx : "");
        snprintf(g_searchWord, sizeof(g_searchWord), "%s", word);
        g_searchView = 1; scanMergedQuery(word);
        return;
    }
    g_searchView = 1; g_coFilter[0] = 0; searchFire(); scanRender();
}
static void scanMergedQuery(const char *word) {
    if (!word || !word[0]) { showNotice("还没输入", "输入 App 名字再搜索。", 2); return; }
    if (g_queryState == 1) { showNotice("正在查询中", "这一批查完再搜。", 3); return; }
    dismissKeyboard();
    if (g_inputField) v1(g_inputField, "setText:", ns(word));
    scanShowLibrary();          /* 结果进未确认，先切到我的库看得见 */
    onQuery(NULL, NULL, NULL);  /* 原五区服合并查询（含系统应用名录通路） */
}
static void onLibFilterEdit(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    const char *tx = g_libFilterF ? utf8(m0(g_libFilterF, "text")) : "";
    snprintf(g_libFilterText, sizeof(g_libFilterText), "%s", tx ? tx : "");
    if (g_homeTab == 1) { locateNearestGroup(g_libFilterText); return; }
    snprintf(g_pendFilter, sizeof(g_pendFilter), "%s", g_libFilterText);
    size_t fl = strlen(g_pendFilter);
    while (fl > 0 && (g_pendFilter[fl-1] == ' ' || g_pendFilter[fl-1] == '\t')) g_pendFilter[--fl] = 0;
    /* 筛选逐字整表重建=打字卡:防抖0.25s停顿再建,只认最后一次 */
    if (g_actionTarget && respondsTo(g_actionTarget, "doLibRebuild")) {
        if (K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doLibRebuild"), NULL);
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doLibRebuild"), NULL, 0.25);
    } else rebuildHomeList();
}
static void onLibFilterGo(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
}
static void qhMenuShow(void);
static void onScanAction(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long t = (sender && respondsTo(sender, "tag")) ? (long)m0(sender, "tag") : -1;
    if (t == 883) { qhMenuShow(); return; }   /* beta1 区服菜单 */
    if (t == 884) { qhMenuClose(); return; }
    if ((t >= 200 && t <= 204) || t == 261 || t == 262 || t == 820) qhMenuClose();
    if (scanNow() < g_scanSettleUntil) {
        /* settle窗白名单:只放行头部切换(区服/子页/搜索模式/菜单/关闭),
           旧格/旧体按钮(220/221/610+/820+等)一律拦截不串组 */
        int headOk = (t >= 200 && t <= 204) || (t >= 211 && t <= 213) ||
                     (t >= 260 && t <= 262) || t == 100;
        if (!headOk) return;
    }
    if (t >= 300 && sender && respondsTo(sender, "window") &&
        !m0(sender, "window")) return;   /* 已摘除的旧格点击不处理 */
    if (g_queryState == 1 && t != 500 && t != 825 && t != 884) {
        /* 五区查询 spin 期间拦截商店按钮，防双写批次;关闭钮(500详情/825导入/884区服菜单)放行,不困在弹窗里 */
        showNotice("正在查询中", "这一批查完再操作商店。", 3);
        return;
    }
    {   /* 开弹窗/提交类按钮防连点：同 tag 300ms 内重复点击忽略 */
        static long lastTag = -1; static double lastAt = 0;
        int modalTag = t == 820 || t == 501 ||
                       t == 603 || t == 272 || t == 821 || (t >= 300 && t < 300 + SCAN_MAX);
        double now = scanNow();
        if (modalTag && t == lastTag && now - lastAt < 0.30) return;
        if (modalTag) { lastTag = t; lastAt = now; }
    }
    if (t == 100) { scanClose(); return; }
    if (t >= 200 && t < 205) {   /* 切区服：取消在途，旧区结果不进新区 */
        int r = (int)(t - 200);
        if (r == g_scanRegion) return;
        dismissKeyboard();
        g_scanRegion = r; g_scanGen++; g_searchGen++;
        if (g_companyRunning) { g_companyCancel = 1; fastCancel(3);
            snprintf(g_companySummary, sizeof(g_companySummary), "切区服已取消扫描 · 已新增未确认 %d 条（保留）", g_addedN); }
        fastCancel(2);
        searchLock(); g_searchN = 0; g_searchVer++; g_searchLoading = 0; searchUnlock();
        g_searchErr[0] = 0;
        if (g_coIdx >= 0) { g_coRegion = r; g_coShown = 0; }
        scanSwitchRender(1, 0);   /* 校验延后settle body,不堵底色 */
        return;
    }
    if (t >= 211 && t < 214) {
        dismissKeyboard();
        int oldTab = g_scanTab;
        int newTab = (int)(t - 210);   /* 211推荐 212搜索 213我的库 */
        if (newTab == oldTab) return;
        coSyncSelBack();
        if (oldTab == 2 && g_searchView == 0) g_searchCoIdx = g_coIdx;
        g_scanTab = newTab;
        if (newTab == 1) { g_coIdx = COMPANY_N + g_recCat; g_coShown = 0; g_coFilter[0] = 0; }
        else if (newTab == 2 && g_searchView == 0) { g_coIdx = g_searchCoIdx; g_coShown = 0; }
        scanSwitchRender(newTab > oldTab, newTab == 3 ? 2 : 0);
        return;
    }
    if (t >= 870 && t < 870 + CAT_N) {   /* 推荐类目胶囊 */
        dismissKeyboard();
        int c = (int)(t - 870);
        if (c == g_recCat && g_scanTab == 1 &&
            coStateOf(COMPANY_N + c, g_scanRegion) != 3) return;   /* 失败态点同胶囊=重试 */
        coSyncSelBack();
        int fwdCat = c >= g_recCat;
        g_recCat = c; g_coIdx = COMPANY_N + c; g_coRegion = g_scanRegion;
        g_coShown = 0; g_coFilter[0] = 0;
        if (coStateOf(g_coIdx, g_coRegion) == 3) g_coForceOnceIdx = g_coIdx;
        if (!qhSwitchInPlace()) scanSwitchRender(fwdCat, 0); /* ai.db81 只更新选中态列表原地重载 */
        return;
    }
    if (t == 220) {   /* 取消扫描：已找到的保留；running 等工人排空后由 tick 清，防新扫描重写全局 */
        if (!g_companyRunning) return;
        g_companyCancel = 1; fastCancel(3);
        snprintf(g_companySummary, sizeof(g_companySummary),
                 "已取消 · 已新增未确认 %d 条（保留），可继续扫其他公司系", g_addedN);
        rebuildHomeList();
        scanRender();
        return;
    }
    if (t == 221) { scanShowLibrary(); return; }
    if (t == 820) { dismissKeyboard(); impShowChoice(); return; }
    if (t == 821) { impClose(); onImportPicker(self, cmd, sender); return; }
    if (t == 822) { impShowPaste(); return; }
    if (t == 823) { impPasteStart(); return; }
    if (t == 824) {
        id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
        const char *tx = pb ? utf8(m0(pb, "string")) : "";
        if (g_pasteView && tx && tx[0]) v1(g_pasteView, "setText:", ns(tx));
        else showNotice("剪贴板是空的", "先复制应用名单再填入。", 2);
        return;
    }
    if (t == 825) { impClose(); return; }
    if (t >= 850 && t < 863) {   /* 系统应用(850)+12公司系(851..862) 内嵌网格 */
        dismissKeyboard();
        coSyncSelBack();
        int i = (int)(t - 850);
        int prevCo = g_coIdx;
        g_coIdx = (i == 0) ? -2 : i - 1;
        g_coRegion = g_scanRegion; g_coShown = 0; g_coFilter[0] = 0; g_searchWord[0] = 0;
        g_searchView = 0;
        if (g_coIdx >= 0 && coStateOf(g_coIdx, g_coRegion) == 3) g_coForceOnceIdx = g_coIdx;
        if (!qhSwitchInPlace()) scanSwitchRender(g_coIdx >= prevCo, 0); /* ai.db81 原地重载不重建整页 */
        return;
    }
    if (t == 600) { coClose(); return; }
    if (t == 601 || t == 602) {   /* 弹窗全选/反选（只作用当前筛选视图，已入库不选） */
        if (g_dbN == 0) loadDbEntries();
        for (int vi = 0; vi < g_coViewN; vi++) {
            ScanItem *it = &g_coRender[g_coView[vi]];
            if (dbHasBidRegion(it->bid, g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion])) { it->sel = 0; continue; }
            it->sel = (t == 601) ? 1 : !it->sel;
        }
        coSyncSelBack();
        coPaintAll(); coRenderFoot();   /* 原地刷,不整网格重建闪图标 */
        return;
    }
    if (t == 603) { coAddSelected(); return; }
    if (t == 604) { coClose(); scanShowLibrary(); return; }
    if (t == 605) {   /* 在线更新：按当前区服 lookup 刷新该系 */
        if (g_coRegion == 0) showNotice("国区为内置数据", "数量为内置实际数，无需在线校验。", 3);
        else { showNotice("在线更新中", "按当前区服批量校验，马上好。", 3);
               coLoadRegion(g_coIdx, g_coRegion, 1); }
        if (g_coMask) coRenderGrid(); else scanRenderBody();   /* 内嵌网格走body重建,旧版只刷弹窗网格无反应 */
        return;
    }
    if (t >= 610 && t < 610 + CO_MAX_APPS) {   /* 网格点图标勾选 */
        int idx = (int)(t - 610);
        if (idx < 0 || idx >= g_coRenderN) return;
        if (g_dbN == 0) loadDbEntries();
        if (dbHasBidRegion(g_coRender[idx].bid, g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion])) {
            /* inlibrary.silent 已入库图标不能点:静默不弹已入库框,只清残留勾选同步计数,长按详情保留 */
            if (g_coRender[idx].sel) { g_coRender[idx].sel = 0; coSyncSelBack(); }
            for (int vi = 0; vi < g_coViewN; vi++)   /* 无条件原地重绘:详情入库后旧格点按即刷已入库片 */
                if (g_coView[vi] == idx) { coPaintCell(vi); break; }
            coRenderFoot();
            return; }
        g_coRender[idx].sel = !g_coRender[idx].sel;
        coSyncSelBack();
        for (int vi = 0; vi < g_coViewN; vi++)
            if (g_coView[vi] == idx) { coPaintCell(vi); break; }
        coRenderFoot();
        return;
    }
    if (t == 261 || t == 262) {
        dismissKeyboard();
        int oldMode = g_searchMode;
        g_searchMode = (int)(t - 261);
        if (g_searchMode != oldMode) scanSwitchRender(g_searchMode > oldMode, 0);
        return;
    }
    if (t == 260) {
        if (K("NSObject"))
            ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
                K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
                g_actionTarget, S("doScanSearchFire"), NULL);
        if (g_searchMode == 1) {
            const char *tx = g_scanSearchF ? utf8(m0(g_scanSearchF, "text")) : "";
            char word[400]; snprintf(word, sizeof(word), "%s", tx ? tx : "");
            snprintf(g_searchWord, sizeof(g_searchWord), "%s", word);
            g_searchView = 1; scanMergedQuery(word);
        } else { crumbLog("搜索按钮260 跨分类搜索 coIdx=%d", g_coIdx);
                 g_searchView = 1; g_coFilter[0] = 0; searchFire(); scanRender();
                 crumbLog("搜索按钮260 渲染完成"); }
        return;
    }
    if (t == 270 || t == 271) {
        if (g_scanTab == 2 && g_searchView == 2) {
            if (g_dbN == 0) loadDbEntries();
            int any = 0;
            for (int i = 0; i < g_companyTotal; i++) {
                if (g_scanState[i] != 1 && g_scanState[i] != 3) continue;
                any = 1;
                if (dbHasBidRegion(g_scanFound[i].bid, kScanRegion[g_companyRegion])) { g_scanFound[i].sel = 0; continue; }
                g_scanFound[i].sel = (t == 270) ? 1 : !g_scanFound[i].sel;
            }
            if (!any) { showNotice("还没有结果", "等扫描结果出来再全选。", 2); return; }
            scanPaintAllRows(); scanFootJoinRefresh();
            footFlash(sender, t == 270 ? "全选 ✓" : "反选 ✓");
            return;
        }
        if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) {
            if (g_coViewN == 0) { showNotice("还没有结果", "等结果出来再全选。", 2); return; }
            if (g_dbN == 0) loadDbEntries();
            for (int vi = 0; vi < g_coViewN; vi++) {
                ScanItem *it = &g_coRender[g_coView[vi]];
                if (dbHasBidRegion(it->bid, g_coIdx == -2 ? "sys" : kScanRegion[g_coRegion])) { it->sel = 0; continue; }
                it->sel = (t == 270) ? 1 : !it->sel;
            }
            coSyncSelBack(); coPaintAll(); coRenderFoot();
            footFlash(sender, t == 270 ? "全选 ✓" : "反选 ✓");
            return;
        }
        int n = 0; ScanItem *items = scanCurItems(&n);
        if (n == 0) { showNotice("还没有结果", "等搜索结果出来再全选。", 2); return; }
        if (g_dbN == 0) loadDbEntries();
        for (int i = 0; i < n; i++) {
            if (dbHasBidRegion(items[i].bid, kScanRegion[g_scanRegion])) { items[i].sel = 0; continue; }
            items[i].sel = (t == 270) ? 1 : !items[i].sel;
        }
        scanPaintAllRows(); scanFootJoinRefresh();
        footFlash(sender, t == 270 ? "全选 ✓" : "反选 ✓");
        return;
    }
    if (t == 273) { savedSelFlow(); return; }
    if (t == 272) {
        if (g_scanTab == 2 && g_searchView == 2) { scanAddFoundSelected(); return; }
        if (g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0)) { coAddSelected(); return; }
        scanAddSelected();
        return;
    }
    if (t >= 300 && t < 300 + SCAN_MAX) {   /* 点行看详情 */
        int idx = (int)(t - 300), n = 0;
        ScanItem *items = scanCurItems(&n);
        if (idx < 0 || idx >= n) return;
        g_detailItem = items[idx];
        g_detailRegion = g_scanRegion;
        g_detailGen++;
        scanShowDetail();   /* 先出框架，详情异步补 */
        if (!g_detailItem.hasDetail || !g_detailItem.bid[0]) {
            DetailJob *j = (DetailJob *)calloc(1, sizeof(DetailJob));
            if (j) {
                snprintf(j->tid, sizeof(j->tid), "%s", g_detailItem.tid);
                j->region = g_scanRegion; j->gen = g_detailGen;
                unsigned long th = 0;
                if (pthread_create(&th, NULL, detailWorker, j) == 0) pthread_detach(th);
                else free(j);
            }
        }
        return;
    }
    if (t >= 900 && t < 900 + FOUND_SHOW_MAX) {   /* 名单结果点行/勾选圈 */
        int shown = (int)(t - 900);
        if (shown < 0 || shown >= g_foundViewN) return;
        ScanItem *it = &g_scanFound[g_foundView[shown]];
        if (g_dbN == 0) loadDbEntries();
        if (dbHasBidRegion(it->bid, kScanRegion[g_companyRegion])) { /* inlibrary.silent 名单行已入库静默不弹框 */
            it->sel = 0; scanPaintRow(m0(sender, "superview"), 0, 1, t); scanFootJoinRefresh(); return; }
        it->sel = !it->sel;
        scanPaintRow(m0(sender, "superview"), it->sel, 0, t);
        scanFootJoinRefresh();
        return;
    }
    if (t >= 400 && t < 400 + SCAN_MAX) {   /* 搜索结果点行/勾选圈 */
        int idx = (int)(t - 400), n = 0;
        ScanItem *items = scanCurItems(&n);
        if (idx < 0 || idx >= n) return;
        if (g_dbN == 0) loadDbEntries();
        if (dbHasBidRegion(items[idx].bid, kScanRegion[g_scanRegion])) { /* inlibrary.silent 搜索行已入库静默不弹框 */
            items[idx].sel = 0; scanPaintRow(m0(sender, "superview"), 0, 1, t); scanFootJoinRefresh(); return; }
        items[idx].sel = !items[idx].sel;
        scanPaintRow(m0(sender, "superview"), items[idx].sel, 0, t);
        scanFootJoinRefresh();
        return;
    }
    if (t == 500) {
        g_detailGen++;   /* 关闭作废在途详情 */
        if (g_detailMask) { fadeMaskOut(g_detailMask); g_detailMask = NULL; }
        return;
    }
    if (t == 501) {   /* 详情直接入库（带区服） */
        if (!g_detailItem.bid[0]) { showNotice("还没拿到 Bundle ID", "等详情加载完再入库。", 2); return; }
        loadDbEntries();
        if (dbHasBidRegion(g_detailItem.bid, kScanRegion[g_detailRegion < 0 || g_detailRegion > 4 ? g_scanRegion : g_detailRegion])) { showNotice("已在 ID 库", g_detailItem.name, 3); return; }
        storeEnsureOpen();
        if (!storeReady()) { showNotice("入库失败", g_storeErr, 0); return; }
        /* P2:详情入库直接 upsert(bind 参数,名字含 tab/换行也不串列) */
        IDSIdEntry e;
        e.bundle_id = g_detailItem.bid;
        e.region = kScanRegion[g_detailRegion < 0 || g_detailRegion > 4
                               ? g_scanRegion : g_detailRegion];
        e.input_name = g_detailItem.name;
        e.store_name = g_detailItem.name;
        e.developer = g_detailItem.artist[0] ? g_detailItem.artist : "-";
        e.version = g_detailItem.ver[0] ? g_detailItem.ver : "-";
        e.score = 1.0;
        e.source = "详情";
        if (ids_id_upsert(g_store, &e) != 0) {
            showNotice("入库失败", "数据库写入未成功。", 0);
            return;
        }
        storeExportIdSnapshot();
        loadDbEntries();
        if (g_scanTab == 3) rebuildHomeList();   /* 不在我的库不整表建行 */
        showNotice("已添加到 ID 库", g_detailItem.name, 1);
        return;
    }
    if (t == 502) {
        if (!g_detailItem.url[0]) { showNotice("还没有链接", "等详情加载完再打开 App Store。", 2); return; }
        if (strncmp(g_detailItem.url, "https://", 8) != 0 &&
            strncmp(g_detailItem.url, "http://", 7) != 0) {
            showNotice("链接异常", "这个 App 的商店链接格式不对。", 0); return;
        }
        id_t url = m1(K("NSURL"), "URLWithString:", ns(g_detailItem.url));
        id_t app = m0(K("UIApplication"), "sharedApplication");
        if (url && app)
            ((void(*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
                app, S("openURL:options:completionHandler:"), url,
                m0(K("NSDictionary"), "dictionary"), NULL);
        return;
    }
}

