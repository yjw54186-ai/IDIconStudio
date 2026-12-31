/* 2.5.beta1 合并:本模块自 reference-2.4 原样拷入(2026-12-26用户定
   「把2.4框架拿过来合并查询页」),仅卡底色改 ceCard 适配2.5深色主题;
   底层数据/搜索/计数仍走2.5原链路,本模块只做查询页UI容器排版。
   查询页排版重构(2026-12-26用户定:拆分查询这页功能,只学参考图
   UI划分排版,不做健康App,内容仍是ID查询):本模块自22拆出查询页专属界面——
   酷安紧凑版(2026-12-31定版):①一行小标题+三等分统计条 ②文字chip
   横滑(公司系/推荐类目) ③区服/模式/导入菜单 ④详情抽屉。
   功能/tag/计数口径全不变:区服200+i/模式261,262/导入820/公司系850+i/
   类目870+i/详情500,501,502;只换排版与入口位置,不改查询/勾选/入库链路。 */

/* 旧固定区胶囊盒停到屏外:入口已迁入圆环卡/菜单,盒子保留不销毁
   (玻璃常驻防闪口径不变),只是不再占固定区高度。 */
static void qhParkFixedChips(void) {
    id_t boxes[4] = { g_coChipBox, g_recStrip, g_pairModeBox.box, g_importBtn };
    for (int k = 0; k < 4; k++) {
        if (!boxes[k]) continue;
        CGRect_t f = frameOf(boxes[k]);
        if (f.origin.y > -800.0)
            vR(boxes[k], "setFrame:", RECT(f.origin.x, -900.0, f.size.w, f.size.h));
    }
}

/* 子功能单独容器(06:15用户定,学参考图:每个子功能一个控件容器):
   白大圆角卡+柔影,整卡可交互(内含按钮/网格),与相邻容器留14pt间隙。 */
static id_t qhSectionCard(id_t parent, double y, double w, double h) {
    id_t card = qhWhiteCard(parent, 0, y, w, h, 18);
    vBool(card, "setUserInteractionEnabled:", 1);
    return card;
}
/* 图标整体装容器:标题+图标网格同在一个白卡内,格子是卡内浅灰子容器;
   返回容器总高。增量追加时onCoMore按g_qhGridCard/Inner同步长高。 */
static double qhGridSection(id_t parent, double y, double w, const char *ttl) {
    id_t card = qhSectionCard(parent, y, w, 140);
    g_qhGridCard = card; g_qhGridCardY = y;
    id_t tl = newLabel(card, 14, 9, w - 28, 20, ttl, 13, 0.34, ceInk());
    g_qhGridTitle = tl;   /* ai.db81 原地切换只换标题字 */
    vBool(tl, "setAdjustsFontSizeToFitWidth:", 1);
    vBool(tl, "setUserInteractionEnabled:", 0);
    id_t inner = initFrame(C("UIView"), RECT(QH_GRID_PADX, QH_GRID_TOP, w - 2 * QH_GRID_PADX, 80));
    v1(inner, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(inner, "setOpaque:", 0);
    v1(card, "addSubview:", inner);
    g_qhGridInner = inner;
    double gh = coRenderGridInto(inner, 0, w - 2 * QH_GRID_PADX);
    double extra = 0;
    if (g_coFilter[0]) {
        char ft[120];
        snprintf(ft, sizeof(ft), "筛选结果 %d 个（共 %d 个）", g_coViewN, g_coRenderN);
        newLabel(card, 14, QH_GRID_TOP + gh + 2, w - 28, 18, ft, 11.5, 0.05, ref5Muted());
        extra = 22;
    }
    double cardH = QH_GRID_TOP + gh + extra + QH_GRID_BOT;
    vR(inner, "setFrame:", RECT(QH_GRID_PADX, QH_GRID_TOP, w - 2 * QH_GRID_PADX, gh));
    vR(card, "setFrame:", RECT(0, y, w, cardH));
    return cardH;
}


/* ai.db81 DeepSeek结论落地:子按钮切换只更新选中态、列表原地重载,
   不重建整页(大卡/圆环卡/指标卡固定尺寸不动,背景统一玻璃、圆角28
   一致、阴影已清浅)。仅网格 inner 清格重建+标题/计数/指标原地换字,
   滚动位与横滑位保位。返回0=当前无网格容器,调用方走整页渲染。 */
static int qhSwitchInPlace(void) {
    if (!g_scanBody || !g_qhGridCard || !g_qhGridInner) return 0;
    if (!(g_scanTab == 1 || (g_scanTab == 2 && g_searchView == 0))) return 0;
    if (m0(g_qhGridCard, "superview") != g_scanBody) return 0;
    if (m0(g_qhGridInner, "superview") != g_qhGridCard) return 0;
    g_scanSoftUntil = CACurrentMediaTime() + 0.60;
    double keepOff = contentOffsetOf(g_scanBody).y;
    if (g_scanTab == 1) {
        if (g_recCat < 0) g_recCat = 0; if (g_recCat >= CAT_N) g_recCat = CAT_N - 1;
        g_coIdx = COMPANY_N + g_recCat; g_coRegion = g_scanRegion;
        coLoadBuiltin();
        coLoadRegion(g_coIdx, g_coRegion, g_coForceOnceIdx == g_coIdx ? 1 : 0);
        g_coForceOnceIdx = -99;
    } else if (g_coIdx >= 0) {
        g_coRegion = g_scanRegion;
        coLoadRegion(g_coIdx, g_coRegion, g_coForceOnceIdx == g_coIdx ? 1 : 0);
        g_coForceOnceIdx = -99;
    }
    int ac = coActualCount(g_coIdx, g_scanRegion);
    /* 选中态原地刷:chip底/名/数,不重建chip条(tag契约同qhHabitCard) */
    int rec = (g_scanTab == 1);
    int n = rec ? CAT_N : 13;
    int selIdx = rec ? g_recCat : (g_coIdx == -2 ? 0 : g_coIdx + 1);
    if (g_qhRingStrip && m0(g_qhRingStrip, "superview")) {
        g_qhStripOff[rec ? 0 : 1] = contentOffsetOf(g_qhRingStrip).x;
        for (int i = 0; i < n; i++) {
            int sel = (i == selIdx);
            id_t bgc = mLong(g_qhRingStrip, "viewWithTag:", 732000L + i);
            if (bgc) ceNoAnim(^{ v1(bgc, "setBackgroundColor:",
                sel ? ceAccent() : ref5Inner());
                qhStroke(bgc, tinted(ceInk(), 0.08), sel ? 0.0 : 0.5); });
            id_t nl = mLong(g_qhRingStrip, "viewWithTag:", 734000L + i);
            if (nl) ceNoAnim(^{ v1(nl, "setTextColor:", sel ? ceWhite() : ceInk());
                v1(nl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:",
                                       13.0, sel ? 0.40 : 0.24)); });
            id_t ctl = mLong(g_qhRingStrip, "viewWithTag:", 735000L + i);
            if (ctl) ceNoAnim(^{ v1(ctl, "setTextColor:",
                sel ? rgbd(1, 1, 1, 0.85) : ref5Muted()); });
        }
    }
    if (g_qhRingCount && m0(g_qhRingCount, "superview") && ac >= 0) {
        char rt[64]; snprintf(rt, sizeof(rt), "当前 %d 个", ac);
        ceSetLabelText(g_qhRingCount, rt);
    }
    /* 双指标卡已删,g_qhMetricVal/Fill恒NULL(hero置空),此处不再刷 */
    /* 网格标题原地换字 */
    if (g_qhGridTitle && m0(g_qhGridTitle, "superview")) {
        char ttl[200];
        const char *nm = rec ? kCategories[g_recCat] : coNameOf(g_coIdx);
        if (g_coIdx == -2)
            snprintf(ttl, sizeof(ttl), "系统应用 · %d 个 · 与区服无关，点选，长按复制 ID", ac);
        else if (ac >= 0)
            snprintf(ttl, sizeof(ttl), "%s · %s %d 个 · 点选，长按详情",
                     nm, kScanRegionName[g_scanRegion], ac);
        else if (coStateOf(g_coIdx, g_scanRegion) == 3)
            snprintf(ttl, sizeof(ttl), "%s · %s校验失败，点上方胶囊重试",
                     nm, kScanRegionName[g_scanRegion]);
        else
            snprintf(ttl, sizeof(ttl), "%s · %s校验中…（按该区上架情况显示）",
                     nm, kScanRegionName[g_scanRegion]);
        ceSetLabelText(g_qhGridTitle, ttl);
    }
    /* 列表原地重载:只清 inner 格子,卡与整页不动 */
    double w = g_scanCardW;
    clearSubviews(g_qhGridInner);
    double gh = coRenderGridInto(g_qhGridInner, 0, w - 2 * QH_GRID_PADX);
    double cardH = QH_GRID_TOP + gh + QH_GRID_BOT;
    CGRect_t cf = frameOf(g_qhGridCard);
    ceNoAnim(^{
        vR(g_qhGridInner, "setFrame:", RECT(QH_GRID_PADX, QH_GRID_TOP, w - 2 * QH_GRID_PADX, gh));
        if (cf.size.h != cardH)
            vR(g_qhGridCard, "setFrame:", RECT(0, g_qhGridCardY, w, cardH));
        vSize(g_scanBody, "setContentSize:", (CGSize_t){w, g_qhGridCardY + cardH + 14});
    });
    /* 滚动位保位钳制,不跳顶不抽搐 */
    { CGSize_t cs = ((CGSize_t(*)(id_t, SEL_T))objc_msgSend)(g_scanBody, S("contentSize"));
      CGRect_t bb = frameOf(g_scanBody);
      double maxY = cs.h - bb.size.h; if (maxY < 0) maxY = 0;
      double ty = keepOff; if (ty > maxY) ty = maxY; if (ty < 0) ty = 0;
      double dy = contentOffsetOf(g_scanBody).y - ty; if (dy < 0) dy = -dy;
      if (dy > 0.5) ceNoAnim(^{ vPoint(g_scanBody, "setContentOffset:", (CGPoint_t){0, ty}); }); }
    coRenderFoot();
    return 1;
}

/* 类目/公司系紧凑文字chip横滑(酷安版,替代圆环卡):类目名+计数,
   选中主题色实心白字、未选浅灰底,chip高32圆角16;左分类栏因滚动
   几何耦合太深本阶段用顶部chip条替代。tag契约不变:底732000+i/
   名734000+i/数735000+i/覆盖钮870+i(推荐)或850+i(公司系),
   原地重绘(qhSwitchInPlace)按同tag刷底色字色。 */
static double qhHabitCard(id_t parent, double y, double w) {
    int rec = (g_scanTab == 1);
    int n = rec ? CAT_N : 13;
    id_t card = qhWhiteCard(parent, 0, y, w, 82, 18);
    vBool(card, "setUserInteractionEnabled:", 1);   /* chip可点,整卡放行 */
    newLabel(card, 14, 10, 160, 20, rec ? "推荐类目" : "公司系", 14, 0.40, ceInk());
    int selIdx = rec ? g_recCat : (g_searchView == 0 ? (g_coIdx == -2 ? 0 : g_coIdx + 1) : -1);
    int selCount = -1;
    if (selIdx >= 0) {
        int idx = rec ? COMPANY_N + selIdx : (selIdx == 0 ? -2 : selIdx - 1);
        selCount = coActualCount(idx, g_scanRegion);
    }
    char rt[64];
    if (selCount >= 0) snprintf(rt, sizeof(rt), "当前 %d 个", selCount);
    else snprintf(rt, sizeof(rt), "%s", kScanRegionName[g_scanRegion]);
    id_t rl = newLabel(card, w - 118, 11, 104, 18, rt, 12, 0.30, ceAccent());
    g_qhRingCount = rl;
    v1Long(rl, "setTextAlignment:", 2);
    id_t strip = initFrame(C("UIScrollView"), RECT(0, 36, w, 40));
    v1(strip, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(strip, "setShowsHorizontalScrollIndicator:", 0);
    vBool(strip, "setShowsVerticalScrollIndicator:", 0);
    v1(card, "addSubview:", strip);
    g_qhRingStrip = strip;   /* 选中态原地刷认领 */
    double ix = 14.0, selX = 14.0, selW = 0;
    for (int i = 0; i < n; i++) {
        int idx = rec ? COMPANY_N + i : (i == 0 ? -2 : i - 1);
        const char *name = coNameOf(idx);
        int ac = coActualCount(idx, g_scanRegion);
        int sel = (i == selIdx);
        char ct[32];
        if (ac >= 0) snprintf(ct, sizeof(ct), "%d", ac);
        else if (idx >= 0 && coStateOf(idx, g_scanRegion) == 3) snprintf(ct, sizeof(ct), "重试");
        else snprintf(ct, sizeof(ct), "校验中");
        double nameW = xb385TextW(name, 13.0, 0.34);
        double ctW = xb385TextW(ct, 11.0, 0.30);
        double chipW = nameW + ctW + 30.0; if (chipW < 58.0) chipW = 58.0;
        if (sel) { selX = ix; selW = chipW; }
        id_t bgc = initFrame(C("UIView"), RECT(ix, 4, chipW, 32));
        v1Long(bgc, "setTag:", 732000L + i);
        v1(bgc, "setBackgroundColor:", sel ? ceAccent() : ref5Inner());
        roundView(bgc, 16); vBool(bgc, "setClipsToBounds:", 1);
        qhStroke(bgc, tinted(ceInk(), 0.08), sel ? 0.0 : 0.5);
        vBool(bgc, "setUserInteractionEnabled:", 0);
        v1(strip, "addSubview:", bgc);
        id_t nl = newLabel(strip, ix + 12, 4, nameW + 2, 32, name, 13.0,
                           sel ? 0.40 : 0.24, sel ? ceWhite() : ceInk());
        v1Long(nl, "setTag:", 734000L + i);
        vBool(nl, "setUserInteractionEnabled:", 0);
        id_t ctl = newLabel(strip, ix + 12 + nameW + 6, 5, ctW + 2, 30, ct, 11.0, 0.30,
                            sel ? rgbd(1, 1, 1, 0.85) : ref5Muted());
        v1Long(ctl, "setTag:", 735000L + i);
        vBool(ctl, "setUserInteractionEnabled:", 0);
        long tag = rec ? 870 + i : 850 + i;
        id_t ob = newOverlayBtn(strip, ix, 0, chipW, 40, "doScanAction:", tag);
        if (g_actionTarget && respondsTo(g_actionTarget, "doRingPress:"))
            vTarget(ob, "addTarget:action:forControlEvents:", g_actionTarget,
                    S("doRingPress:"), 1UL | 64UL | 128UL | 256UL);
        char al[120];
        snprintf(al, sizeof(al), "%s%s", name, sel ? "，已选中" : "");
        ceA11y(ob, al, sel);
        ix += chipW + 8.0;
    }
    double totalW = ix - 8.0 + 14.0;
    vSize(strip, "setContentSize:", (CGSize_t){totalW, 40});
    { /* 横滑位保位:重建不跳位;仅选中chip在可见区外才最小滚入 */
        double maxOff = totalW - w; if (maxOff < 0) maxOff = 0;
        double off = g_qhStripOff[rec ? 0 : 1];
        if (off < 0) off = selX > w * 0.6 ? selX - 14.0 : 0;
        if (off > maxOff) off = maxOff; if (off < 0) off = 0;
        if (selIdx >= 0) {
            if (selX < off + 14.0) off = selX - 14.0;
            else if (selX + selW > off + w - 14.0) off = selX + selW - w + 14.0;
            if (off > maxOff) off = maxOff; if (off < 0) off = 0;
        }
        g_qhStripOff[rec ? 0 : 1] = off;
        ceNoAnim(^{ vPoint(strip, "setContentOffset:", (CGPoint_t){off, 0}); });
    }
    return 82.0 + 10.0;
}

/* 查询页紧凑头(酷安版):一行小标题+一条白卡三等分统计
   (ID库条数/未确认/本页已选,数字20pt高64)+chip类目条。
   旧巨型统计卡196/圆环/双指标卡全删;当前类目数并入chip条标题行
   与网格标题,待确认占比删。showHabit=0(搜索结果/名单)省chip条。 */
static double qhHeroAndCards(id_t parent, double y, double w,
                             const char *eyebrow, const char *title,
                             int selN, int showHabit) {
    double y0 = y;
    (void)eyebrow;
    newLabel(parent, 2, y, 180, 24, title, 17, 0.42, ceInk());
    { char rt[80];
      snprintf(rt, sizeof(rt), "%s%s", kScanRegionName[g_scanRegion],
               g_searchMode ? " · 五区服合并" : "");
      id_t rl = newLabel(parent, w - 182, y + 4, 180, 18, rt, 11.5, 0.10, ref5Muted());
      v1Long(rl, "setTextAlignment:", 2); }
    y += 30.0;
    /* 双指标卡已删:登记置NULL,原地刷守卫跳过,不留野指针 */
    g_qhMetricVal = NULL; g_qhMetricFill = NULL;
    id_t card = qhWhiteCard(parent, 0, y, w, 64, 16);
    const char *labs[3] = { "ID 库条数", "未确认", "本页已选" };
    int vals[3] = { g_dbN, g_pendN, selN };
    double colW = w / 3.0;
    for (int i = 0; i < 3; i++) {
        char vb[48]; snprintf(vb, sizeof(vb), "%d", vals[i]);
        id_t vl = newLabel(card, i * colW, 8, colW, 26, vb, 20, 0.44,
                           i == 1 && g_pendN > 0 ? ref5Orange() : ceInk());
        v1Long(vl, "setTextAlignment:", 1);
        vBool(vl, "setAdjustsFontSizeToFitWidth:", 1);
        id_t ll = newLabel(card, i * colW, 38, colW, 16, labs[i], 11, 0.10, ref5Muted());
        v1Long(ll, "setTextAlignment:", 1);
        if (i > 0) {
            id_t dv = initFrame(C("UIView"), RECT(i * colW, 14, 0.5, 36));
            v1(dv, "setBackgroundColor:", tinted(ceInk(), 0.10));
            vBool(dv, "setUserInteractionEnabled:", 0);
            v1(card, "addSubview:", dv);
        }
    }
    y += 64.0 + 10.0;
    if (showHabit) y += qhHabitCard(parent, y, w);
    return y - y0;
}

/* 区服/模式/导入菜单(图②下拉菜单):右上胶囊点开,勾选当前项。
   行tag复用原入口(200+i/261/262/820),选中后由onScanAction先关菜单。 */
static id_t g_qhMenuMask, g_qhMenuCard;
static void qhMenuRemoveNow(void) {
    if (!g_qhMenuMask) return;
    id_t m = g_qhMenuMask; g_qhMenuMask = NULL; g_qhMenuCard = NULL;
    v0(m, "removeFromSuperview");
    v0(m, "release");
}
/* beta1真机修:菜单退场逆向收回国区胶囊(缩放+淡出+上收),选中关闭与
   点外部同一动画,不直接消失;内容刷新在菜单下方同步进行不卡闪。
   Reduce Motion 只淡出不缩放。连点重开走 RemoveNow 不叠两层。 */
static void qhMenuClose(void) {
    if (!g_qhMenuMask) return;
    id_t m = g_qhMenuMask, card = g_qhMenuCard;
    g_qhMenuMask = NULL; g_qhMenuCard = NULL;
    id_t cls = K("UIView");
    if (!card || !cls ||
        !respondsTo(cls, "animateWithDuration:delay:options:animations:completion:")) {
        v0(m, "removeFromSuperview"); v0(m, "release"); return;
    }
    int rm = UIAccessibilityIsReduceMotionEnabled();
    double dur = rm ? 0.12 : CE_TOOL_CLOSE;
    vBool(m, "setUserInteractionEnabled:", 0);   /* 退场中不挡内容点按 */
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        dur, 0.0, (1UL << 16) | (1UL << 5),   /* DawnUI 关闭 dawn-exit easeIn */
        (void *)(void (^)(void))^{ 
            double sc = rm ? 1.0 : 0.82;
            CGAffine_t tr = {sc, 0, 0, sc, 0, rm ? 0.0 : -18.0};
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(card, S("setTransform:"), tr);
            mD(card, "setAlpha:", 0.0);
        },
        (void *)(void (^)(int))^(int fin) { (void)fin;
            v0(m, "removeFromSuperview"); v0(m, "release"); });
}
static void qhMenuRow(id_t card, double y, double w, const char *txt,
                      int checked, long tag, id_t col) {
    if (checked) newLabel(card, 16, y + 11, 22, 22, "✓", 15, 0.44, ceAccent());
    id_t ic = initFrame(C("UIView"), RECT(44, y + 14, 9, 9));
    v1(ic, "setBackgroundColor:", col);
    roundView(ic, 4.5); vBool(ic, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", ic);
    id_t lb = newLabel(card, 64, y + 9, w - 80, 26, txt, 15.5,
                       checked ? 0.40 : 0.20, ceInk());
    vBool(lb, "setUserInteractionEnabled:", 0);
    id_t ob = newOverlayBtn(card, 0, y, w, 44, "doScanAction:", tag);
    ceA11y(ob, txt, checked);
}
static void qhMenuShow(void) {
    qhMenuRemoveNow();   /* 连点重开:旧菜单立即清,不与新入场叠层跳变 */
    dismissKeyboard();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v0(mask, "retain");
    g_qhMenuMask = mask;
    v1(host, "addSubview:", mask);
    id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bg, "setFrame:", RECT(0, 0, W, H));
    if (respondsTo(bg, "setConfiguration:")) v1(bg, "setConfiguration:", NULL);
    newTap(bg, "doScanAction:", 884);
    v1(mask, "addSubview:", bg);
    double cw = 264.0, ch = 44.0 * 8 + 76.0;
    /* beta1真机修:终位不盖国区胶囊——锚点取胶囊在host坐标,菜单顶落在
       胶囊底+8(盖搜索区可以),右缘与dock/全页右线对齐(W-12)。 */
    double cx = W - 12.0 - cw, cy = 146.0;
    if (g_qhMenuBtn && respondsTo(g_qhMenuBtn, "convertRect:toView:")) {
        CGRect_t af = frameOf(g_qhMenuBtn);
        CGRect_t ar = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_qhMenuBtn, S("convertRect:toView:"), RECT(0, 0, af.size.w, af.size.h), host);
        if (ar.size.h > 0) cy = ar.origin.y + ar.size.h + 8.0;
    }
    if (cy + ch > H - 110.0) cy = H - 110.0 - ch;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw, ch));
    g_qhMenuCard = card;
    applyGlassUnified(card, 28.0);   /* ai.db102 区服菜单卡照工具栏容器玻璃,不再实底+高垫色 */
    roundView(card, 28.0); vBool(card, "setClipsToBounds:", 1);
    /* beta1菜单去阴影灰带,玻璃边缘足够 */
    v1(mask, "addSubview:", card);
    /* 2.6底色露边修:菜单0.55底衬整删,同查询卡——continuous圆角
       衬底比玻璃圆弧外凸露楔形边;只剩玻璃本体无多余底色。 */
    double y = 8;
    newLabel(card, 20, y + 4, cw - 40, 18, "区服", 11.5, 0.36, ref5Muted());
    y += 26;
    id_t cols[5] = { ceAccent(), ceAccent(), ceAccent(), ceAccent(), ceAccent() };
    for (int i = 0; i < 5; i++) {
        qhMenuRow(card, y, cw, kScanRegionName[i], i == g_scanRegion, 200 + i, cols[i]);
        y += 44;
    }
    id_t sep = initFrame(C("UIView"), RECT(20, y + 4, cw - 40, 1));
    v1(sep, "setBackgroundColor:", ref5Track());
    vBool(sep, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", sep);
    y += 12;
    newLabel(card, 20, y + 4, cw - 40, 18, "查询方式", 11.5, 0.36, ref5Muted());
    y += 26;
    qhMenuRow(card, y, cw, "当前区服", g_searchMode == 0, 261, ceAccent()); y += 44;
    qhMenuRow(card, y, cw, "五区服合并", g_searchMode == 1, 262, ceAccent()); y += 44;
    id_t sep2 = initFrame(C("UIView"), RECT(20, y + 4, cw - 40, 1));
    v1(sep2, "setBackgroundColor:", ref5Track());
    vBool(sep2, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", sep2);
    y += 12;
    qhMenuRow(card, y, cw, "导入名单", 0, 820, ceMuted());
    /* beta1真机修:入场从国区胶囊锚点液态展开(缩放0.82+淡入+上移弹簧
       落终位),与分段切换时长缓动看齐;退场逆向收回。Reduce Motion
       只淡入。 */
    { id_t cls = K("UIView");
      int rm = UIAccessibilityIsReduceMotionEnabled();
      if (cls && respondsTo(cls, "animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:")) {
          double sc = rm ? 1.0 : 0.82;
          CGAffine_t tr = {sc, 0, 0, sc, 0, rm ? 0.0 : -18.0};
          ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(card, S("setTransform:"), tr);
          mD(card, "setAlpha:", 0.0);
          ((void (*)(id_t, SEL_T, double, double, double, double, unsigned long, void *, void *))objc_msgSend)(
              cls, S("animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion:"),
              rm ? 0.12 : 0.42, 0.0, rm ? 1.0 : CE_DAWN_DAMPING, 0.35, (1UL << 1) | (1UL << 5),   /* DawnUI 展开弹簧 */
              (void *)(void (^)(void))^{ 
                  CGAffine_t idt = {1, 0, 0, 1, 0, 0};
                  ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(card, S("setTransform:"), idt);
                  mD(card, "setAlpha:", 1.0);
              }, NULL);
      } }
}

/* 详情彩底抽屉(图⑥):紫彩底大标题+半透数据卡+白趋势卡+底栏动作。
   tag500关闭/501入库/502商店不变;长按Bundle ID复制不变。 */
static void qhDetailSheet(void) {
    if (g_detailMask) { fadeMaskOut(g_detailMask); g_detailMask = NULL; }
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_detailMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);
    id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bg, "setFrame:", RECT(0, 0, W, H));
    if (respondsTo(bg, "setConfiguration:")) v1(bg, "setConfiguration:", NULL);
    newTap(bg, "doScanAction:", 500);
    v1(mask, "addSubview:", bg);
    ScanItem *it = &g_detailItem;
    double ch = H - 64.0; if (ch > 760.0) ch = 760.0;
    double cw = W;
    id_t sheet = initFrame(C("UIView"), RECT(0, H - ch, cw, ch));
    v1(sheet, "setBackgroundColor:", ceSoft()); /* beta1详情同其他页面:浅底墨字 */
    roundView(sheet, 32.0);
    vBool(sheet, "setClipsToBounds:", 1);
    v1(mask, "addSubview:", sheet);
    /* 拖拽把手+完成胶囊 */
    id_t grab = initFrame(C("UIView"), RECT(cw / 2.0 - 26, 10, 52, 5));
    v1(grab, "setBackgroundColor:", tinted(ceMuted(), 0.45));
    roundView(grab, 2.5); vBool(grab, "setUserInteractionEnabled:", 0);
    v1(sheet, "addSubview:", grab);
    id_t done = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(done, "setFrame:", RECT(cw - 96, 24, 76, 40));
    if (respondsTo(done, "setConfiguration:")) v1(done, "setConfiguration:", NULL);
    v1(done, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    applyGlassUnified(done, 20.0); /* beta1完成钮液态玻璃 */
    mCN(done, "setTitle:forState:", ns("完成"), 0);
    mCN(done, "setTitleColor:forState:", ceInk(), 0);
    { id_t dl0 = m0(done, "titleLabel");
      if (dl0) v1(dl0, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 15.0, 0.36)); }
    ceA11y(done, "完成", 0);
    newTap(done, "doScanAction:", 500);
    v1(sheet, "addSubview:", done);
    /* 图标+大标题+开发者(白字) */
    id_t iv = initFrame(C("UIImageView"), RECT(20, 76, 64, 64));
    v1(iv, "setBackgroundColor:", ref5Inner());
    v1Long(iv, "setContentMode:", 2);
    roundView(iv, 64.0 * CE_ICON_RADIUS_RATIO); vBool(iv, "setClipsToBounds:", 1);
    v1(sheet, "addSubview:", iv);
    char p[MAX_PATH]; scanIconPath(it->tid, p, sizeof(p));
    if (!fileOk(p) && sysIconIndex(it->bid) >= 0) { sysIconPathForBid(it->bid, p, sizeof(p)); kickSysIcons(); }
    id_t dimg = fileOk(p) ? rowThumb(p, 64.0) : NULL;
    if (dimg) { iconSetImage(iv, dimg); v0(dimg, "release"); }
    else addIconLoading(iv, 64);
    id_t tl = newLabel(sheet, 98, 78, cw - 118, 34, it->name, 25, 0.44, ceInk());
    vBool(tl, "setAdjustsFontSizeToFitWidth:", 1);
    if (respondsTo(tl, "setMinimumScaleFactor:")) mD(tl, "setMinimumScaleFactor:", 0.6);
    newLabel(sheet, 98, 114, cw - 118, 20, it->artist, 13, 0.10, ceMuted());
    /* 半透数据卡:评分大数字+版本/大小/价格 */
    double dcY = 156.0, dcH = 118.0;
    id_t dc = initFrame(C("UIView"), RECT(16, dcY, cw - 32, dcH));
    applyGlassUnified(dc, 24);   /* ai.db102 详情数据卡照工具栏容器玻璃,不再实底 */
    roundView(dc, 24); vBool(dc, "setUserInteractionEnabled:", 0);
    v1(sheet, "addSubview:", dc);
    newLabel(dc, 18, 12, 120, 18, it->hasDetail ? "商店评分" : "详情加载中",
             12, 0.30, ceMuted());
    char big[32];
    if (it->hasDetail && it->rating > 0) snprintf(big, sizeof(big), "%.1f", it->rating);
    else snprintf(big, sizeof(big), "—");
    newLabel(dc, 18, 32, 120, 48, big, 40, 0.46, ceInk());
    char meta[220];
    if (it->hasDetail) {
        double mb = it->fsize > 0 ? it->fsize / 1048576.0 : 0;
        snprintf(meta, sizeof(meta), "%s\n版本 %s · %.0f MB",
                 it->price[0] ? it->price : "-", it->ver[0] ? it->ver : "-", mb);
    } else snprintf(meta, sizeof(meta), "正在向商店查询…");
    id_t ml = newLabel(dc, 150, 34, cw - 32 - 168, 52, meta, 14, 0.20, ceInk());
    v1Long(ml, "setNumberOfLines:", 2);
    char reg[80];
    snprintf(reg, sizeof(reg), "%s · %s", kScanRegionName[g_detailRegion < 0 || g_detailRegion > 4 ? g_scanRegion : g_detailRegion],
             it->bid[0] ? "已拿到 Bundle ID" : "Bundle ID 加载中");
    id_t pill = initFrame(C("UILabel"), RECT(20, dcY + dcH + 12, 210, 28));
    v1(pill, "setText:", ns(reg));
    v1(pill, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.32));
    v1(pill, "setTextColor:", ceAccent());
    v1Long(pill, "setTextAlignment:", 1);
    v1(pill, "setBackgroundColor:", tinted(ceAccent(), 0.12));
    roundView(pill, 14); vBool(pill, "setClipsToBounds:", 1);
    vBool(pill, "setUserInteractionEnabled:", 0);
    v1(sheet, "addSubview:", pill);
    /* 白趋势卡:Bundle ID(长按复制)+简介滚动+底栏动作 */
    double wcY = dcY + dcH + 54.0;
    id_t wc = initFrame(C("UIView"), RECT(0, wcY, cw, ch - wcY));
    v1(wc, "setBackgroundColor:", ceSoft());
    roundView(wc, 28.0); vBool(wc, "setClipsToBounds:", 1);
    v1(sheet, "addSubview:", wc);
    id_t inner = ref5WhiteCard(wc, 16, 14, cw - 32, ch - wcY - 14 - 76, 24);
    vBool(inner, "setUserInteractionEnabled:", 1);
    double ih = ch - wcY - 14 - 76;
    newLabel(inner, 18, 14, cw - 68, 18, "Bundle ID（长按复制）", 11.5, 0.30, ref5Muted());
    id_t bidL = newLabel(inner, 18, 34, cw - 68, 24,
                         it->bid[0] ? it->bid : "加载中…", 14.5, 0.20, ceInk());
    vBool(bidL, "setUserInteractionEnabled:", 1);
    if (K("UILongPressGestureRecognizer") && g_actionTarget) {
        id_t gr = ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            m0(K("UILongPressGestureRecognizer"), "alloc"), S("initWithTarget:action:"),
            g_actionTarget, S("doScanCopyBid:"));
        if (gr) { v1(bidL, "addGestureRecognizer:", gr); v0(gr, "release"); }
    }
    id_t sep = initFrame(C("UIView"), RECT(18, 66, cw - 68, 1));
    v1(sep, "setBackgroundColor:", ref5Track());
    vBool(sep, "setUserInteractionEnabled:", 0);
    v1(inner, "addSubview:", sep);
    newLabel(inner, 18, 76, cw - 68, 18, "简介", 11.5, 0.30, ref5Muted());
    double descY = 98.0, descH = ih - descY - 12.0;
    if (descH < 60.0) descH = 60.0;
    id_t desc = initFrame(C("UIScrollView"), RECT(18, descY, cw - 68, descH));
    v1(desc, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    kbScroll(desc);
    v1(inner, "addSubview:", desc);
    double dh = descH;
    double need = (double)(strlen(it->desc) / 46 + 2) * 20.0;
    if (need > dh) dh = need;
    id_t dl = newLabel(desc, 0, 0, cw - 68, dh,
                       it->desc[0] ? it->desc : (it->hasDetail ? "暂无简介" : "加载中…"),
                       13.5, 0.03, ceInk());
    v1Long(dl, "setNumberOfLines:", 0);
    vSize(desc, "setContentSize:", (CGSize_t){cw - 68, dh});
    double by = ch - 62.0, bw2 = (cw - 32 - 12) / 2.0;
    id_t b1 = btnRefPrimary("添加到 ID 库", RECT(16, by, bw2, 46), 14.5);
    newTap(b1, "doScanAction:", 501); v1(sheet, "addSubview:", b1);
    id_t b2 = btnGhost("打开 App Store", RECT(16 + bw2 + 12, by, bw2, 46), 14.5);
    newTap(b2, "doScanAction:", 502); v1(sheet, "addSubview:", b2);
    /* 入场:遮罩淡入+抽屉上浮,不缩放不飞 */
    fadeMaskIn(mask);
    id_t layer = m0(sheet, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t tf = ceEaseCurve(1);
        id_t ay = basicAnim("transform.translation.y", numd(44.0), numd(0.0),
                            CE_TOOL_OPEN, 0, 0, 0);
        if (ay) { if (tf) v1(ay, "setTimingFunction:", tf);
                  keepAnim(ay); m2(layer, "addAnimation:forKey:", ay, ns("qh.detail.y")); }
    }
}
