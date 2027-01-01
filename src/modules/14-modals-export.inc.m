
/* ---------- 导出图标包：先起文件夹名，再在 exports/<名字>/ 里生成 ---------- */
id_t g_exField;   /* 非 static:13 closeAllModalsNow extern 置空 */
static id_t g_tidyBtn;
static char g_exName[120];

static void closeExportPanel(void) {
    dismissKeyboard();   /* 导出弹窗关闭先收键盘 */
    if (g_exMask) { fadeMaskOut(g_exMask); g_exMask = NULL; }
    g_exField = NULL;
}

static void defaultExportName(char *out, size_t cap) {
    snprintf(out, cap, "图标包导出");
}

/* ---------- 导出成功 / 失败弹窗：自绘，不依赖系统 UIAlertController ---------- */
/* 当前最上层视图：图标页是 present 出来的，必须挂到它的 view 上才看得见 */
static id_t topMostView(void) {
    /* ai.db78 通用功能子菜单展开都在通用内不跨界面:通用宿主开时弹窗恒挂通用卡内,
       随通用卡平移裁剪,关子菜单仍停通用页;回中间后宿主关恢复挂root */
    if (g_dbGenHostOn && g_dbGenHostView && m0(g_dbGenHostView, "window"))
        return g_dbGenHostView;
    /* 2.5内嵌页全屏坐标与root一致:弹窗恒挂root,dock压不住弹窗、切页不藏弹窗 */
    id_t win = ceKeyWindow();
    if (win) {
        id_t rvc = m0(win, "rootViewController");
        id_t v2 = rvc ? m0(rvc, "view") : NULL;
        if (v2) return v2;
    }
    return g_rootView;
}

static void closeOkPanel(void) {
    if (g_okMask) {
        fadeMaskOut(g_okMask);
        g_okMask = NULL;
    }
}

static void onOkClose(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeOkPanel();
}

/* ok=1 成功（绿勾），ok=0 失败（红叹号） */
/* ---------- 功能介绍 / 版本更新 面板 ---------- */
static void showAboutPanel(void);
static void closeAboutPanel(void) {
    /* 动画与 Muse 那些一致(2026-12-26 03:51用户定):开合统一
       presentModal/dismissModal 同一套,不再只淡遮罩直接消失 */
    if (g_aboutMask) { dismissModal(g_aboutMask, NULL, NULL); g_aboutMask = NULL; }
}
static void onAboutClose(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeAboutPanel();
}
static void onAbout(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    showAboutPanel();
}

/* 按字宽粗估一段文字折行后的高度，用来给多行 UILabel 留位置 */
/* 按显示宽度把一段文字折成多行（中文逐字断、英文尽量在空格处断），
   返回行数；每行写入 out[i]。自己折行的目的是精确控行距，避免 UILabel 默认行距太挤。 */
static int foldLines(const char *txt, double width, double fs,
                     char out[][512], int maxLines) {
    int n = 0;
    const char *p = txt;
    while (p && *p && n < maxLines) {
        double per = 0.0;
        const char *q = p, *lastBreak = NULL, *lineEnd = NULL;
        while (*q) {
            const unsigned char *u = (const unsigned char *)q;
            int len; double w;
            if (*u < 0x80) { len = 1; w = fs * 0.55; }
            else if ((*u & 0xE0) == 0xC0) { len = 2; w = fs; }
            else if ((*u & 0xF0) == 0xE0) { len = 3; w = fs; }
            else if ((*u & 0xF8) == 0xF0) { len = 4; w = fs; }
            else { len = 1; w = fs; }
            if (*u == ' ') lastBreak = q + 1;
            else if (*u >= 0x80) lastBreak = q + len;
            if (per + w > width) { lineEnd = q; break; }
            per += w;
            q += len;
        }
        if (!lineEnd) lineEnd = q;
        if (*lineEnd && lastBreak && lastBreak > p && lastBreak < lineEnd) lineEnd = lastBreak;
        size_t ll = (size_t)(lineEnd - p);
        if (ll > 511) ll = 511;
        memcpy(out[n], p, ll);
        out[n][ll] = 0;
        while (ll > 0 && out[n][ll - 1] == ' ') { out[n][ll - 1] = 0; ll--; }
        if (!out[n][0]) break;
        n++;
        p = lineEnd;
        while (*p == ' ') p++;
    }

    /* 末行只剩一两个字很难看：从上一行末尾挪字符下来 */
    for (int guard = 0; guard < 8 && n >= 2; guard++) {
        double lw = 0.0;
        for (const unsigned char *u = (const unsigned char *)out[n - 1]; *u; ) {
            if (*u < 0x80) { lw += fs * 0.55; u++; }
            else if ((*u & 0xE0) == 0xC0) { lw += fs; u += 2; }
            else if ((*u & 0xF0) == 0xE0) { lw += fs; u += 3; }
            else { lw += fs; u += 4; }
        }
        if (lw >= fs * 6.0) break;

        char *prev = out[n - 2];
        size_t pl = strlen(prev);
        if (pl == 0) break;
        size_t cut = pl;
        while (cut > 0 && ((unsigned char)prev[cut - 1] & 0xC0) == 0x80) cut--;
        if (cut > 0) cut--;                 /* 连同这个字的首字节一起挪下去 */
        if (cut == 0) break;
        char moved[16];
        size_t ml = pl - cut;
        if (ml == 0 || ml >= sizeof(moved)) break;
        memcpy(moved, prev + cut, ml);
        moved[ml] = 0;
        prev[cut] = 0;
        while (cut > 0 && prev[cut - 1] == ' ') { prev[cut - 1] = 0; cut--; }
        static char tmpL[512];
        if (strlen(moved) + strlen(out[n - 1]) >= sizeof(tmpL)) break;
        snprintf(tmpL, sizeof(tmpL), "%s%s", moved, out[n - 1]);
        snprintf(out[n - 1], 512, "%s", tmpL);
    }
    return n;
}

/* 版本介绍卡顿/闪现修复(2026-12-26 03:50用户定):正文逐行一个
   UILabel 上百个视图同步建,动画先起被主线程堵住后整页闪现。
   改一段一个多行标签(行高定格15.6同旧版),字体缓存复用;
   内容建完再播过渡动画,不砍动画、不闪现。 */
static id_t aboutFont(double size, double weight) {
    static id_t cache[8]; static double sizes[8], weights[8]; static int n;
    for (int i = 0; i < n; i++)
        if (sizes[i] == size && weights[i] == weight) return cache[i];
    id_t f = mDD(K("UIFont"), "systemFontOfSize:weight:", size, weight);
    if (f && n < 8) { v0(f, "retain"); cache[n] = f; sizes[n] = size; weights[n] = weight; n++; }
    return f;
}
static void aboutBodyLabel(id_t parent, double x, double y, double w,
                           char lines[][512], int ln, double fs, double weight, id_t color) {
    static char joined[8192]; joined[0] = 0;
    size_t used = 0;
    for (int i = 0; i < ln; i++) {
        if (i && used + 1 < sizeof(joined)) joined[used++] = '\n';
        size_t ll = strlen(lines[i]);
        if (used + ll >= sizeof(joined)) ll = sizeof(joined) - used - 1;
        memcpy(joined + used, lines[i], ll); used += ll; joined[used] = 0;
    }
    id_t bl = initFrame(C("UILabel"), RECT(x, y, w, ln * 15.6));
    v1Long(bl, "setNumberOfLines:", ln);
    id_t font = aboutFont(fs, weight);
    id_t ps = m0(m0(K("NSMutableParagraphStyle"), "alloc"), "init");
    if (ps) { mD(ps, "setMinimumLineHeight:", 15.6); mD(ps, "setMaximumLineHeight:", 15.6); }
    id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
    if (attrs && font) m2(attrs, "setObject:forKey:", font, ns("NSFont"));
    if (attrs && color) m2(attrs, "setObject:forKey:", color, ns("NSColor"));
    if (attrs && ps) m2(attrs, "setObject:forKey:", ps, ns("NSParagraphStyle"));
    id_t at = m0((id_t)C("NSAttributedString"), "alloc");
    at = (at && attrs) ? m2(at, "initWithString:attributes:", ns(joined), attrs) : NULL;
    if (at) v1(bl, "setAttributedText:", m0(at, "autorelease"));
    else { v1(bl, "setText:", ns(joined)); if (font) v1(bl, "setFont:", font); v1(bl, "setTextColor:", color); }
    if (ps) v0(ps, "release");   /* attrs/attributedString 已持有 */
    v1(parent, "addSubview:", bl);
}

static void showAboutPanel(void) {
    if (g_aboutMask) return;
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_aboutMask = mask;
    applyDimGradient(mask, W, H);
    v1(host, "addSubview:", mask);

    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doAboutClose"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doAboutClose"), BTN_EVENT_TOUCH_UP);
    v1(mask, "addSubview:", bgBtn);

    double cw2 = W - 48.0;   /* 2.2 左右各 24 边距，不贴边 */
    double cardH = H - 132.0;
    if (cardH > 700.0) cardH = 700.0;
    if (cardH < 420.0) cardH = 420.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0;

    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    /* 液态玻璃本体，不垫实底（presentModal 只垫透光雾） */
    vBool(card, "setClipsToBounds:", 1);                               /* 圆角裁切干净，四角不露下层 */
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);
    /* 版本介绍闪现修复(03:50):先建完整内容,末尾再播过渡;
       旧版动画先起、正文重活堵主线程,动画被吞整页闪现。 */

    /* 头部圆角板(2026-12-27用户截图:上沿是矩形割裂、正文压在标题上):
       卡内垫一块同色圆角头板,标题/胶囊/副标题都在板上,滚动正文从板下起 */
    id_t headPlate = initFrame(C("UIView"), RECT(0, 0, cw2, 82));
    applyGlassUnified(headPlate, CE_MODAL_RADIUS);   /* ai.db102 版本头板照工具栏容器玻璃,不再实底 */
    roundView(headPlate, CE_MODAL_RADIUS);
    vBool(headPlate, "setClipsToBounds:", 1);
    /* build331 正文糊根因:headPlate insert atIndex0/scroll atIndex1都插到
       applyGlass(card)玻璃层之下,模糊层盖正文。改append到玻璃层之上 */
    v1(card, "addSubview:", headPlate);

    /* ---- 顶部：标题 + 版本胶囊 + 一句副标题 ---- */
    id_t title = initFrame(C("UILabel"), RECT(20, 16, cw2 - 132, 32));
    v1(title, "setText:", ns("IDIconStudio"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 24.0, 0.42));
    v1(title, "setTextColor:", ceInk());
    v1(card, "addSubview:", title);

    id_t vpill = initFrame(C("UIView"), RECT(cw2 - 112, 21, 92, 23));
    applyGlass(vpill, 10.5, ceCard(), 0.10, 0, ceCard());
    roundView(vpill, 10.5);
    v1(card, "addSubview:", vpill);

    id_t vt = initFrame(C("UILabel"), RECT(0, 4, 92, 15));
    { char vb[40]; const char *vs = NULL;
      id_t bun = m0(K("NSBundle"), "mainBundle");
      id_t info = bun ? m0(bun, "infoDictionary") : NULL;
      if (info) vs = utf8(m1(info, "objectForKey:", ns("CFBundleShortVersionString")));
      snprintf(vb, sizeof(vb), "v%s", (vs && vs[0]) ? vs : "1.0");
      v1(vt, "setText:", ns(vb)); }
    v1(vt, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.4));
    v1(vt, "setTextColor:", ceAccent());
    v1Long(vt, "setTextAlignment:", 1);
    v1(vpill, "addSubview:", vt);

    id_t sub = initFrame(C("UILabel"), RECT(20, 50, cw2 - 40, 18));
    v1(sub, "setText:", ns("1.0 · 工作台 · ID库 · 图标包 · AI 聊天"));
    v1(sub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.06));
    v1(sub, "setTextColor:", ceMuted());
    v1(card, "addSubview:", sub);

    /* 三区固定：标题区 / 中间滚动区 / 底部按钮区互不重叠，正文只在滚动区内 */
    double bodyTop = 84.0;
    id_t scroll = initFrame(C("UIScrollView"), RECT(0, bodyTop, cw2, cardH - bodyTop - 68.0));
    kbScroll(scroll);
    v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(scroll, "setClipsToBounds:", 1);
    styleScrollIndicator(scroll, 6, 6, 2);
    v1(card, "addSubview:", scroll);   /* build331 玻璃层之上,正文清晰 */

    static const char *blocks[] = {
        "#这个 App 能做什么",
        "查 Bundle ID、整理 ID 清单，交给 AI 按 ID 生成图标，再导入匹配绑定，导出能直接重签的图标包。中间页直接聊 Muse 等七个 AI，Network Hub 线路里管理隧道。数据只存在本机。",
        "- 查询走 Apple 公开接口，只查得到仍在架的应用；已下架的会列进「未查到」。",
        "#1.0 更新",
        "- 查询页新排版：推荐/搜索/我的库三段、区服菜单、公司系与推荐类目圆环、图标整卡，全页与底部 dock 同宽对齐。",
        "- 按钮无底色液态玻璃：跟随系统玻璃，按住拖动有折射形变，松手吸附选中；点按有确认反馈。",
        "- 深色适配：界面跟随深色模式，系统图标有深色变体时优先显示，没有则用原图不反色。",
        "- 登录态导入导出：「我的」里导出/导入七个 AI 的登录态，换版本免重新输密码；导出文件含登录凭证，不要外传。",
        "- 键盘只手动点输入框/搜索框才弹出，切换助手、弹窗、发送后都不自动弹键盘。",
        "#五页分工",
        "- 查ID：五区服商店、推荐分类、批量搜索，勾选入库，按 Bundle ID 去重计数；底部全选/反选/加入未确认/保存当前所选。",
        "- 图标包：多包共存、独立分组，导入 zip 按包名成组，自动匹配、手动绑定、导出 zip。",
        "- Chat：中间页，七个 AI 原生气泡聊天，未读角标、附件下载导入、发送 ID 库整库一条不落。",
        "- 维护：失效扫描查在架/改名/换 ID，备份还原、数据清理、图标包体检。",
        "- 我的：数据概览、登录态导入导出、收藏投稿、更换背景、液态玻璃、联系作者。下载管理在 Chat 左滑通用功能。", /* ai.db77 */
        "#AI 聊天与分流",
        "- 聊天：Muse 优先、豆包第二，DeepSeek/Kimi/Gemini/ChatGPT/千问同页切换；生成中可继续发，进容器整合不串话。",
        "- 线路：Network Hub 线路Muse/ChatGPT/Gemini 走线路，豆包/DeepSeek/Kimi/千问直连；企业/p12 证书签名。",
        "- 隧道上游支持 VMess/VLESS/Trojan/SS/SOCKS5/HTTP 节点（TCP/TLS/WS）；REALITY/Vision/gRPC/Hysteria2 等明确提示不支持，不假装已连。",
        "#怎么用",
        "1  查ID 页查到应用，勾选点「添加到 ID 库」",
        "2  Chat 页点「发送 ID 库」，整库清单发给 AI 出图",
        "3  图标包页导入 AI 生成的 zip，自动按 Bundle ID 匹配",
        "4  没匹配上的手动挑图绑定，点导出生成图标包 zip",
        "#数据在哪",
        "文件 App → 我的 iPhone → IDIconStudio：下载在 muse-downloads／，图标包在 图标包／，导出成品在 导出图标包／，登录态导出文件也在此目录。ID 库存在本机 SQLite，清单 txt 只是导出快照。",
        NULL
    };

    const double fs = 12.2; /* about.25 正文提字号 */
    const double padX = 14.0;
    const double cardW = cw2 - 28.0;   /* 内部板块卡左右各内缩 14 */
    double scrollY = 12.0;
    int secNo = 0;
    id_t curCard = NULL;
    double cardInnerY = 0.0;
    double cardTop = 0.0;

    for (int i = 0; blocks[i]; i++) {
        const char *txt = blocks[i];

        if (txt[0] == '#') {
            /* 收尾上一张卡片：按内容高度回填 frame（top 用卡片起始 y，避免上移错位） */
            if (curCard) {
                double ch = cardInnerY + 16.0;
                vR(curCard, "setFrame:", RECT(14, cardTop, cardW, ch));
                scrollY = cardTop + ch + 16.0;
            }
            secNo++;
            cardTop = scrollY;
            /* 与「+」快捷面板同款玻璃卡(2026-12-27用户定) */
            curCard = ctlGlassCard(scroll, 14, cardTop, cardW, 120);
            addShadow(curCard, 0.07, 14, 4);
            v1(scroll, "addSubview:", curCard);
            cardInnerY = 16.0;

            /* 序号圆 */
            id_t badge = initFrame(C("UIView"), RECT(padX, cardInnerY, 28, 28));
            v1(badge, "setBackgroundColor:", cePrimaryBlue()); /* about.25 徽章实心一层 */
            roundView(badge, CE_ROW_RADIUS);
            v1(curCard, "addSubview:", badge);
            char no[8]; snprintf(no, sizeof(no), "%d", secNo);
            id_t noL = initFrame(C("UILabel"), RECT(0, 5, 28, 18));
            v1(noL, "setText:", ns(no));
            v1(noL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.4));
            v1(noL, "setTextColor:", rgbd(1,1,1,1));
            v1Long(noL, "setTextAlignment:", 1);
            v1(badge, "addSubview:", noL);

            /* 标题：加粗加重，作为板块提示 */
            id_t hl = initFrame(C("UILabel"), RECT(padX + 38, cardInnerY - 1, cardW - 2 * padX - 38, 28));
            v1(hl, "setText:", ns(txt + 1));
            v1(hl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.5, 0.42));
            v1(hl, "setTextColor:", ceInk());
            v1Long(hl, "setNumberOfLines:", 2);
            v1(curCard, "addSubview:", hl);
            cardInnerY += 28.0 + 12.0;

            id_t sl = initFrame(C("UIView"), RECT(padX, cardInnerY - 6, cardW - 2 * padX, 1));
            v1(sl, "setBackgroundColor:", tinted(ceMuted(), 0.18));
            v1(curCard, "addSubview:", sl);
            continue;
        }

        if (!curCard) continue;

        /* 正文：按行拆开，一行一个 label，行距自己控 */
        const char *p2 = txt;
        while (*p2) {
            const char *eol = strchr(p2, '\n');
            size_t ll = eol ? (size_t)(eol - p2) : strlen(p2);
            if (ll > 0) {
                static char bline[1400];
                if (ll >= sizeof(bline)) ll = sizeof(bline) - 1;
                memcpy(bline, p2, ll);
                bline[ll] = 0;

                /* 条目前缀：·（C2 B7）/ •（E2 80 A2）/ "- "；步骤前缀："1  " 数字+两空格 */
                int bullet = 0, step = 0;
                const char *btxt = bline;
                char stepNo[4] = {0};
                if ((unsigned char)bline[0] == 0xC2 && (unsigned char)bline[1] == 0xB7) { bullet = 1; btxt = bline + 2; }
                else if ((unsigned char)bline[0] == 0xE2 && (unsigned char)bline[1] == 0x80 &&
                         (unsigned char)bline[2] == 0xA2) { bullet = 1; btxt = bline + 3; }
                else if (bline[0] == '-' && bline[1] == ' ') { bullet = 1; btxt = bline + 2; }
                else if (bline[0] >= '0' && bline[0] <= '9' && bline[1] == ' ' && bline[2] == ' ') {
                    step = 1; btxt = bline + 3; stepNo[0] = bline[0]; stepNo[1] = 0;
                }
                while ((bullet || step) && *btxt == ' ') btxt++;

                static char lys[64][512];
                double tw = (bullet || step) ? (cardW - 2 * padX - 38.0) : (cardW - 2 * padX);

                /* 拆「小标题：正文」：冒号前的词加粗作为提示 */
                static char eTitle[120], eBody[900];
                int hasTitle = 0;
                eTitle[0] = 0; eBody[0] = 0;
                const char *colon = NULL;
                for (const char *q = btxt; *q; q++) {
                    if ((unsigned char)*q == ':') { colon = q; break; }
                    if ((unsigned char)*q == 0xEF && (unsigned char)*(q+1) == 0xBC && (unsigned char)*(q+2) == 0x9A) { colon = q; break; }
                }
                if (colon) {
                    size_t tl = (size_t)(colon - btxt);
                    if (tl > 0) {
                        size_t tlen = tl + ((unsigned char)*colon == ':' ? 1 : 3);
                        if (tlen < sizeof(eTitle)) {
                            memcpy(eTitle, btxt, tlen); eTitle[tlen] = 0;
                            const char *bp = colon + ((unsigned char)*colon == ':' ? 1 : 3);
                            while (*bp == ' ') bp++;
                            snprintf(eBody, sizeof(eBody), "%s", bp);
                            hasTitle = 1;
                        }
                    }
                }
                /* build332 非条目段落不拆小标题:旧版拆了却不显示 eTitle,
                   「数据在哪」冒号前整句被吞。非条目整段折行。 */
                if (!hasTitle || !(bullet || step))
                    snprintf(eBody, sizeof(eBody), "%s", btxt);

                int ln = foldLines(eBody, tw, fs, lys, 64);
                if (ln <= 0) { if (!eol) break; p2 = eol + 1; continue; }

                if (bullet || step) {
                    double th = hasTitle ? 18.0 : 0.0;
                    double blockH = th + ln * 15.6 + 14.0;
                    double bw = cardW - 2 * padX;
                    id_t blk = initFrame(C("UIView"), RECT(padX, cardInnerY, bw, blockH));
                    /* 卡顿修复(03:50):条目块不再逐块真玻璃(二十余层玻璃
                       滚动合成卡),改同色轻透底,视觉一致动画不砍 */
                    v1(blk, "setBackgroundColor:", ceGlassFill()); /* 面板同款轻透玻璃片 */
                    roundView(blk, 16);
                    v1(curCard, "addSubview:", blk);

                    if (1) {
                        id_t dot = initFrame(C("UILabel"), RECT(12, 9, 6, 15));
                        v1(dot, "setText:", ns("•"));
                        v1(dot, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.4));
                        v1(dot, "setTextColor:", ceAccent());
                        v1(blk, "addSubview:", dot);
                    }

                    if (hasTitle) {
                        id_t tlbl = initFrame(C("UILabel"), RECT(26, 8.0, bw - 38, 18));
                        v1(tlbl, "setText:", ns(eTitle));
                        v1(tlbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs + 1.0, 0.38));
                        v1(tlbl, "setTextColor:", ceInk());
                        v1Long(tlbl, "setNumberOfLines:", 1);
                        vBool(tlbl, "setAdjustsFontSizeToFitWidth:", 1);
                        mD(tlbl, "setMinimumScaleFactor:", 0.85);
                        v1Long(tlbl, "setLineBreakMode:", 4);
                        v1(blk, "addSubview:", tlbl);
                    }
                    aboutBodyLabel(blk, 26, 8.0 + th, bw - 38, lys, ln, fs, 0.18, ceInk());
                    cardInnerY += blockH + 10.0;
                } else {
                    aboutBodyLabel(curCard, padX, cardInnerY, tw, lys, ln, fs, 0.14, ceInk());
                    cardInnerY += ln * 15.6;
                    cardInnerY += 10.0;
                }
            }
            if (!eol) break;
            p2 = eol + 1;
        }
    }
    /* 收尾最后一张卡片 */
    if (curCard) {
        double ch = cardInnerY + 16.0;
        vR(curCard, "setFrame:", RECT(14, cardTop, cardW, ch));
        scrollY = cardTop + ch + 16.0;
    }
    vSize(scroll, "setContentSize:", (CGSize_t){cw2, scrollY});

    /* 白底 about.nowhitefade:13:24真机版本介绍底部一整条白底,
       顶部也一条白边——旧上下渐隐层用近白实色渐变(alpha0.97)
       画在玻璃卡上,看着就是两条白条,不是液态玻璃。渐隐层整删,
       滚动区靠clips硬切,不再垫白;标题/按钮照常在玻璃上。 */
    if (respondsTo(card, "bringSubviewToFront:")) {
        v1(card, "bringSubviewToFront:", headPlate);  /* build331 头板/正文恒在玻璃上 */
        v1(card, "bringSubviewToFront:", scroll);
        v1(card, "bringSubviewToFront:", title);
        v1(card, "bringSubviewToFront:", vpill);
        v1(card, "bringSubviewToFront:", sub);
    }

    /* ---- 底部按钮 ---- */
    id_t okB = btnPrimary("知道了", RECT(14, cardH - 53.0, cw2 - 28, 42), 14.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doAboutClose"))
        vTarget(okB, "addTarget:action:forControlEvents:", g_actionTarget, S("doAboutClose"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", okB);

    /* 内容全建完才播过渡:遮罩淡入+卡片流体展开,不闪现不砍动画;
       动画与 Muse 那些一致(03:51):统一 presentModal 同一套 */
    fadeMaskIn(mask);
    presentModal(mask, card, NULL);
}

/* 通用单按钮提示图标语义(2026-12-25用户定):成功才绿色对勾;
   未上架/锁定/不可用/警告黄色感叹号;失败/错误红色感叹号;信息蓝色 i。
   kind:0失败 1成功 2警告 3信息 */
static void showNotice(const char *title, const char *sub, int kind) {
    dismissKeyboard();   /* 提示弹窗不被键盘盖住 */
    closeOkPanel();   /* 只关旧提示,不连带关掉底下正在用的弹窗 */
    /* modal.relay 确认框退场层未移除就同位入场=叠字:新卡前摘掉退场层 */
    if (g_modalExitingMask) {
        if (ceIsView(g_modalExitingMask)) v0(g_modalExitingMask, "removeFromSuperview");
        modalExitingSet(NULL);   /* crash.writeid2 类型校验后release,UITouch复用不崩 */
    }
    g_anchorValid = 0; g_anchorRectValid = 0; /* modal.relay 陈旧锚点不飞入 */
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();
    id_t cGreen = m0(K("UIColor"), "systemGreenColor");
    id_t cRed = ceRed(); id_t cWhite = m0(K("UIColor"), "whiteColor");
    id_t cYellow = rgbd(0.95, 0.65, 0.05, 1.0);   /* 警告黄:白叹号可读 */
    id_t cBlue = ceAccent();
    id_t cIcon = kind == 1 ? cGreen : (kind == 2 ? cYellow :
                 (kind == 3 ? cBlue : cRed));
    id_t cHalo = kind == 1 ? rgbd(0.35, 0.85, 0.55, 1.0) :
                 (kind == 2 ? rgbd(1.00, 0.80, 0.25, 1.0) :
                 (kind == 3 ? rgbd(0.45, 0.68, 0.98, 1.0) :
                              rgbd(1.00, 0.55, 0.55, 1.0)));

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_okMask = mask;
    { id_t ml = m0(mask, "layer");
      if (ml && respondsTo(ml, "setZPosition:"))
          mD(ml, "setZPosition:", 10000.0); } /* modal.relay 完成卡恒在退场层上 */
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doOkClose"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doOkClose"), BTN_EVENT_TOUCH_UP);
    v1(mask, "addSubview:", bgBtn);

    double cw2 = W - 76.0;
    /* 高度按正文自适应：短提示不留大片空白，长提示不截断（旧版固定 216+限 2 行） */
    id_t probe = initFrame(C("UILabel"), RECT(0, 0, cw2 - 40, 10));
    v1(probe, "setText:", ns(sub && sub[0] ? sub : " "));
    v1(probe, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.06));
    v1Long(probe, "setNumberOfLines:", 0);
    CGSize_t psz = ((CGSize_t(*)(id_t, SEL_T, CGSize_t))objc_msgSend)(
        probe, S("sizeThatFits:"), (CGSize_t){cw2 - 40, 600.0});
    double subH = psz.h < 18 ? 18 : (psz.h > 220 ? 220 : psz.h);
    double cardH = 118.0 + subH + 14.0 + 42.0 + 16.0;
    if (cardH > H - 140.0) cardH = H - 140.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t ic = initFrame(C("UIView"), RECT(cw2 / 2.0 - 27.0, 22, 54, 54));
    applyGlass(ic, 27.0, cHalo, 0.06, 0, tinted(cIcon, 0.20));
    roundView(ic, 27); v1(card, "addSubview:", ic);
    id_t icOn = initFrame(C("UIView"), RECT(15, 15, 24, 24));
    applyGlass(icOn, 12.0, cIcon, 0.0, 0, cIcon);
    roundView(icOn, 12); v1(ic, "addSubview:", icOn);
    id_t mark = initFrame(C("UILabel"), RECT(0, -1, 24, 26));
    v1(mark, "setText:", ns(kind == 1 ? "✓" : (kind == 3 ? "i" : "!")));
    v1(mark, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", kind == 1 ? 15.0 : 17.0, 0.4));
    v1(mark, "setTextColor:", cWhite);
    v1Long(mark, "setTextAlignment:", 1);
    v1(icOn, "addSubview:", mark);

    id_t t = initFrame(C("UILabel"), RECT(16, 90, cw2 - 32, 25));
    v1(t, "setText:", ns(title));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    id_t s = initFrame(C("UILabel"), RECT(20, 118, cw2 - 40, subH));
    v1(s, "setText:", ns(sub && sub[0] ? sub : " "));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 0);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    id_t okBtn = btnPrimary("知道了", RECT(14, cardH - 53, cw2 - 28, 42), 15.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doOkClose"))
        vTarget(okBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doOkClose"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", okBtn);

    presentModal(m0(card, "superview"), card, NULL); popIn(ic, 0.06, 10);
}

/* ---------- 跨 ID 改绑：解除原绑定确认 ---------- */
static void closeUnbindConfirm(void) {
    if (g_unbindMask) { fadeMaskOut(g_unbindMask); g_unbindMask = NULL; }
}
static void onUnbindConfirm(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeUnbindConfirm();
    if (g_pendBindFrom == 1) applyChooserBind();
    else if (g_pendBindFrom == 2) applyRebindBind();
}
static void onUnbindCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeUnbindConfirm();
}
static void showUnbindConfirm(void) {
    closeUnbindConfirm();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_unbindMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    double cw2 = W - 76.0, cardH = 240.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("改绑图标？"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    char sub[260];
    snprintf(sub, sizeof(sub),
             "这张图标当前绑定给「%s」。\n改绑到新 ID 后，原 ID 将解除绑定，是否继续？",
             g_pendBindOld[0] ? g_pendBindOld : "该 ID");
    id_t s = initFrame(C("UILabel"), RECT(20, 66, cw2 - 40, 60));
    v1(s, "setText:", ns(sub));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 3);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    double btnW = (cw2 - 40.0) / 2.0;   /* build335 同心 inset14+间距12 */
    id_t keepBtn = btnPrimary("继续绑定", RECT(14, 186, btnW, 44), 15.0);
    id_t cancelBtn = btnSecondary("取消", RECT(26 + btnW, 186, btnW, 44), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doUnbindConfirm"))
        vTarget(keepBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doUnbindConfirm"), BTN_EVENT_TOUCH_UP);
    if (g_actionTarget && respondsTo(g_actionTarget, "doUnbindCancel"))
        vTarget(cancelBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doUnbindCancel"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", keepBtn);
    v1(card, "addSubview:", cancelBtn);

    presentModal(m0(card, "superview"), card, NULL);
}

/* ---------- 已入库条目删除确认弹窗 ---------- */
static void closeDelConfirm(void) {
    if (g_delMask) { fadeMaskOut(g_delMask); g_delMask = NULL; }
}
static void showDelConfirm(void) {
    closeDelConfirm();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_delMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    double cw2 = W - 76.0, cardH = 240.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("删除该条目？"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    char sub[300];
    snprintf(sub, sizeof(sub),
             "将从 ID 库删除 %s，其图标绑定一并解除。\n删除后需要时可重新查询入库。", g_pendDelBid);
    id_t s = initFrame(C("UILabel"), RECT(20, 66, cw2 - 40, 60));
    v1(s, "setText:", ns(sub));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 3);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    double btnW = (cw2 - 40.0) / 2.0;   /* build335 同心 inset14+间距12 */
    id_t delBtn = btnDanger("删除", RECT(14, 186, btnW, 44), 15.0);
    id_t cancelBtn = btnSecondary("取消", RECT(26 + btnW, 186, btnW, 44), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doDelConfirm"))
        vTarget(delBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDelConfirm"), BTN_EVENT_TOUCH_UP);
    if (g_actionTarget && respondsTo(g_actionTarget, "doDelCancel"))
        vTarget(cancelBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDelCancel"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", delBtn);
    v1(card, "addSubview:", cancelBtn);

    presentModal(m0(card, "superview"), card, NULL);
}

/* ---------- 包写入修复失败:接入失效扫描按区服修复(35b) ----------
   旧版只查国区,失败弹「尝试重写」让用户盲重试;现直接接入失效扫描
   接口五区服逐区查+继任自动更换,结果弹窗报修复/仍失败条数与原因。 */
static void stRepairPackMissing(int miss);
/* ---------- 图标缓存下载进度弹窗 ---------- */
static void closeFetchProgress(void) {
    if (g_fetchMask) { fadeMaskOut(g_fetchMask); g_fetchMask = NULL; }
    g_fetchCard = NULL; g_fetchBarFill = NULL; g_fetchPctLabel = NULL;
}
static void updateFetchProgress(void) {
    if (!g_fetchMask) return;
    int progDone = g_progTotal > 0 ? g_progTotal - fetchQueueRemaining() : g_fetchDone;
    if (progDone < 0) progDone = 0;
    double pct = g_progTotal > 0 ? (double)progDone / (double)g_progTotal
               : (g_fetchTotal > 0 ? (double)g_fetchDone / (double)g_fetchTotal : 0.0);
    if (pct > 1.0) pct = 1.0;
    double barX = 28.0, barY = 116.0, barH = 14.0;
    if (g_fetchBarFill) {
        double bw = g_fetchBarW * pct;
        if (bw < barH) bw = barH;
        vR(g_fetchBarFill, "setFrame:", RECT(barX, barY, bw, barH));
    }
    if (g_fetchPctLabel) {
        char txt[60];
        snprintf(txt, sizeof(txt), "%d%%（%d/%d）", (int)(pct * 100.0), progDone, g_progTotal > 0 ? g_progTotal : g_fetchTotal);
        v1(g_fetchPctLabel, "setText:", ns(txt));
    }
}
static void showFetchProgress(void) {
    closeFetchProgress();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_fetchMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    double cw2 = W - 76.0, cardH = 214.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    g_fetchCard = card;
    v1(mask, "addSubview:", card);

    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("正在修复原生应用图标缓存和应用 ID"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    id_t s = initFrame(C("UILabel"), RECT(20, 62, cw2 - 40, 40));
    v1(s, "setText:", ns("正在补写缺失的应用 ID 并拉取官网图标，请等待加载完成"));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 2);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    double barX = 28.0, barW = cw2 - 56.0, barY = 116.0, barH = 14.0;
    g_fetchBarW = barW;
    id_t bar = initFrame(C("UIView"), RECT(barX, barY, barW, barH));
    applyGlass(bar, 7, ceSoft(), 0.10, 0, ceSoft());
    roundView(bar, 7);
    v1(card, "addSubview:", bar);
    g_fetchBarFill = initFrame(C("UIView"), RECT(barX, barY, barH, barH));
    applyGlass(g_fetchBarFill, 7, NULL, 0.08, 0, ceTint());
    v1(g_fetchBarFill, "setBackgroundColor:", cePrimaryBlue());   /* 进度填充同主蓝实心 */
    roundView(g_fetchBarFill, 7);
    v1(card, "addSubview:", g_fetchBarFill);

    g_fetchPctLabel = initFrame(C("UILabel"), RECT(barX, barY + 24, barW, 20));
    v1(g_fetchPctLabel, "setText:", ns("0%（0/0）"));
    v1(g_fetchPctLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.18));
    v1(g_fetchPctLabel, "setTextColor:", cSub);
    v1Long(g_fetchPctLabel, "setTextAlignment:", 1);
    v1(card, "addSubview:", g_fetchPctLabel);

    presentModal(m0(card, "superview"), card, NULL);
    updateFetchProgress();
}
static void onFetchProgressOpen(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    showFetchProgress();
}
static void onFetchProgressTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    updateFetchProgress();
}
static void onFetchProgressDone(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (g_packRepairActive && fetchQueueRemaining() > 0) {
        kickIconFetch();                    /* 每批 24 条，续批直到下完或全部失败被跳过 */
        if (g_fetchRunning) { updateFetchProgress(); return; }
    }
    g_fetchDone = g_fetchTotal;
    g_progTotal = 0;
    updateFetchProgress();
    closeFetchProgress();
    g_fetchShowProgress = 0;
    /* 包写入/重写场景：下载结束后做包级缺失比对，弹成功 / 失败重试反馈 */
    if (g_packRepairActive) {
        g_packRepairActive = 0;
        int miss = packMissingCount();
        traceNum("STEP pack.repair.missing=", miss);
        if (miss <= 0) {
            g_repairRetryN = 0;
            showNotice("修复完成", "该应用包的应用 ID 与原生图标缓存已全部补齐。", 1);
        } else {
            /* 修复失败接入失效扫描按区服修,不再弹盲目重写 */
            g_repairRetryN = 0;
            g_repairPrevMiss = miss;
            stRepairPackMissing(miss);
        }
    }
}

/* ---------- 导入图标包后：是否把 manifest 的 ID 写入 ID 库 ---------- */
static void closeMfAsk(void) {
    if (g_mfAskMask) { fadeMaskOut(g_mfAskMask); g_mfAskMask = NULL; }
}
static void startFetchWithProgress(void) {
    g_fetchShowProgress = 1;
    g_fetchFailN = 0; memset(g_fetchFailAt, 0, sizeof(g_fetchFailAt));                       /* 再次写入要真重试，不能被上轮失败记录跳过到队列为空 */
    if (!g_fetchMask) g_progTotal = fetchQueueRemaining();
    showFetchProgress();                    /* 先弹进度窗，不等后台线程 */
    updateFetchProgress();
    kickIconFetch();
    if (!g_fetchRunning)                    /* 没有可下载条目：直接走完成流程（成功/失败弹窗） */
        onFetchProgressDone(NULL, NULL, NULL);
}
static void onMfAskYes(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_mfSuppressed = 0;
    closeMfAsk();
    int n = commitManifestToDb();
    if (n > 0) { rebuildHomeList(); rebuildIconList(); }
    g_repairRetryN = 0;
    g_packRepairActive = 1;   /* 续批+完成比对与包卡片写入同一流程 */
    startFetchWithProgress();
}
static void onMfAskNo(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    /* 暂不写入 ID 库：不入库、不下载原生缓存、不在清单页兜底展示 manifest ID；之后需要再手动写入 */
    g_mfSuppressed = 1;
    g_mfN = 0;
    for (int i = 0; i < MAX_MF; i++) g_mfBid[i][0] = 0;
    closeMfAsk();
    rebuildHomeList();
    rebuildIconList();
}
static void showMfAskConfirm(void) {
    closeMfAsk();
    if (g_mfN <= 0) return;   /* 包里没解析出可入库的 ID，不弹窗、也不下载缓存 */
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_mfAskMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    double cw2 = W - 76.0, cardH = 268.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("写入 ID 库？"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    char sub[300];
    snprintf(sub, sizeof(sub),
             "图标包内解析出 %d 个应用 ID，是否一并写入 ID 库？\n写入后将自动下载对应原生应用图标缓存；\n暂不写入则不下载，之后可逐条手动绑定。", g_mfN);
    id_t s = initFrame(C("UILabel"), RECT(20, 64, cw2 - 40, 86));
    v1(s, "setText:", ns(sub));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 4);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    double btnW = (cw2 - 40.0) / 2.0;   /* build335 同心 inset14+间距12 */
    id_t yesBtn = btnPrimary("写入 ID 库", RECT(14, 214, btnW, 44), 15.0);
    id_t noBtn = btnSecondary("暂不写入", RECT(26 + btnW, 214, btnW, 44), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doMfAskYes"))
        vTarget(yesBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doMfAskYes"), BTN_EVENT_TOUCH_UP);
    if (g_actionTarget && respondsTo(g_actionTarget, "doMfAskNo"))
        vTarget(noBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doMfAskNo"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", yesBtn);
    v1(card, "addSubview:", noBtn);

    presentModal(m0(card, "superview"), card, NULL);
}

/* ---------- 包卡片「写入ID」首次写入确认弹窗 ---------- */
static void onPackWriteYes(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    closeMfAsk();
    int idx = g_writePackIdx;
    g_writePackIdx = -1;
    if (idx < 0 || idx >= g_packN) return;
    doPackWriteCommit(idx);
}
static void onPackWriteNo(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    closeMfAsk();
    g_writePackIdx = -1;
}
static void showPackWriteAsk(void) {
    closeMfAsk();
    if (g_writePackIdx < 0 || g_writePackIdx >= g_packN || g_mfN <= 0) return;
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk(); id_t cSub = ceMuted();

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_mfAskMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    double cw2 = W - 76.0, cardH = 268.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS); addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t t = initFrame(C("UILabel"), RECT(16, 26, cw2 - 32, 28));
    v1(t, "setText:", ns("写入 ID 库？"));
    v1(t, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(t, "setTextColor:", cLabel);
    v1Long(t, "setTextAlignment:", 1);
    v1(card, "addSubview:", t);

    char sub[300];
    snprintf(sub, sizeof(sub),
             "图标包内解析出 %d 个应用 ID，是否一并写入 ID 库？\n写入后将自动下载对应原生应用图标缓存；\n暂不写入则不下载，之后可随时点「重新写入ID」补全。", g_mfN);
    id_t s = initFrame(C("UILabel"), RECT(20, 64, cw2 - 40, 86));
    v1(s, "setText:", ns(sub));
    v1(s, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(s, "setTextColor:", cSub);
    v1Long(s, "setNumberOfLines:", 4);
    v1Long(s, "setTextAlignment:", 1);
    v1(card, "addSubview:", s);

    double btnW = (cw2 - 40.0) / 2.0;   /* build335 同心 inset14+间距12 */
    id_t yesBtn = btnPrimary("写入 ID 库", RECT(14, 214, btnW, 44), 15.0);
    id_t noBtn = btnSecondary("暂不写入", RECT(26 + btnW, 214, btnW, 44), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doPackWriteYes"))
        vTarget(yesBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPackWriteYes"), BTN_EVENT_TOUCH_UP);
    if (g_actionTarget && respondsTo(g_actionTarget, "doPackWriteNo"))
        vTarget(noBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doPackWriteNo"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", yesBtn);
    v1(card, "addSubview:", noBtn);

    presentModal(m0(card, "superview"), card, NULL);
}

static void showExportDone(const char *folder, int zcnt, int total, int matched,
                           int ok, const char *failMsg) {
    closeOkPanel();
    id_t host = topMostView();
    if (!host) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk();
    id_t cSub = ceMuted();
    id_t cGreen = m0(K("UIColor"), "systemGreenColor");
    id_t cRed = ceRed();
    id_t cBlue = ceAccent();
    id_t cWhite = m0(K("UIColor"), "whiteColor");

    id_t mask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    g_okMask = mask;
    v1(host, "addSubview:", mask);
    applyDimGradient(mask, W, H);

    /* 点空白处关闭 */
    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doOkClose"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doOkClose"), BTN_EVENT_TOUCH_UP);
    v1(mask, "addSubview:", bgBtn);

    double cw2 = W - 76.0, cardH = 296.0;
    double cx = (W - cw2) / 2.0, cy = (H - cardH) / 2.0 - 20.0;
    id_t card = initFrame(C("UIView"), RECT(cx, cy, cw2, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(mask, "addSubview:", card);

    id_t ic = initFrame(C("UIView"), RECT(cw2 / 2.0 - 29.0, 24, 58, 58));
    applyGlass(ic, 27.0, ok ? rgbd(0.35, 0.85, 0.55, 1.0) : rgbd(1.00, 0.55, 0.55, 1.0), 0.06, 0, tinted(ok ? cGreen : cRed, 0.20));
    roundView(ic, 29);
    v1(card, "addSubview:", ic);

    id_t icOn = initFrame(C("UIView"), RECT(17, 17, 24, 24));
    applyGlass(icOn, 12.0, ok ? cGreen : cRed, 0.0, 0, ok ? cGreen : cRed);
    roundView(icOn, 12);
    v1(ic, "addSubview:", icOn);

    id_t mark = initFrame(C("UILabel"), RECT(0, -1, 24, 26));
    v1(mark, "setText:", ns(ok ? "✓" : "!"));
    v1(mark, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", ok ? 15.0 : 17.0, 0.4));
    v1(mark, "setTextColor:", cWhite);
    v1Long(mark, "setTextAlignment:", 1);
    v1(icOn, "addSubview:", mark);

    id_t title = initFrame(C("UILabel"), RECT(16, 94, cw2 - 32, 25));
    v1(title, "setText:", ns(ok ? "导出成功" : "导出失败"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 18.5, 0.32));
    v1(title, "setTextColor:", cLabel);
    v1Long(title, "setTextAlignment:", 1);
    v1(card, "addSubview:", title);

    char sub[160];
    if (ok) snprintf(sub, sizeof(sub), "%d 个图标 · 按 Bundle ID 命名", zcnt);
    else snprintf(sub, sizeof(sub), "%s", (failMsg && failMsg[0]) ? failMsg : "写入没成功，检查目录权限");
    id_t subL = initFrame(C("UILabel"), RECT(20, 120, cw2 - 40, 33));
    v1(subL, "setText:", ns(sub));
    v1(subL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.0, 0.06));
    v1(subL, "setTextColor:", cSub);
    v1Long(subL, "setNumberOfLines:", 2);
    v1Long(subL, "setTextAlignment:", 1);
    v1(card, "addSubview:", subL);

    id_t box = initFrame(C("UIView"), RECT(16, 160, cw2 - 32, 72));
    applyGlass(box, 12.0, ceCard(), 0.10, 0, ceCard());
    roundView(box, 12);
    v1(card, "addSubview:", box);

    double bw = cw2 - 32 - 24;
    id_t p1 = initFrame(C("UILabel"), RECT(12, 10, bw, 17));
    char path1[200];
    snprintf(path1, sizeof(path1), "IDIconStudio/%s/", (folder && folder[0]) ? folder : "图标包导出");
    v1(p1, "setText:", ns(path1));
    v1(p1, "setFont:", mDD(K("UIFont"), "monospacedSystemFontOfSize:weight:", 11.5, 0.06));
    v1(p1, "setTextColor:", cLabel);
    v1(box, "addSubview:", p1);

    id_t p2 = initFrame(C("UILabel"), RECT(12, 28, bw, 17));
    v1(p2, "setText:", ns(ok ? "图标包_按ID.zip" : "图标映射.txt"));
    v1(p2, "setFont:", mDD(K("UIFont"), "monospacedSystemFontOfSize:weight:", 11.5, 0.08));
    v1(p2, "setTextColor:", cBlue);
    v1(box, "addSubview:", p2);

    char p3t[200];
    if (ok) snprintf(p3t, sizeof(p3t), "图标映射.txt · %d 条记录，匹配 %d", total, matched);
    else snprintf(p3t, sizeof(p3t), "只写了映射文件，zip 没打成");
    id_t p3 = initFrame(C("UILabel"), RECT(12, 46, bw, 17));
    v1(p3, "setText:", ns(p3t));
    v1(p3, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.04));
    v1(p3, "setTextColor:", cSub);
    v1(box, "addSubview:", p3);

    id_t okBtn = ok ? btnPrimary("知道了", RECT(14, 242, cw2 - 28, 44), 15.5)
                    : btnDanger("知道了", RECT(14, 242, cw2 - 28, 44), 15.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doOkClose"))
        vTarget(okBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doOkClose"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", okBtn);

    presentModal(m0(card, "superview"), card, NULL);
    popIn(ic, 0.06, 10);
    trace(ok ? "STEP ok.popup.success" : "STEP ok.popup.fail");
}

/* 所有导出成品统一收在这一个目录下，根目录不再散落多个文件夹 */
static void exportBase(char *out, size_t cap) {
    snprintf(out, cap, "%s/Documents/导出图标包", g_root);
}

/* 根目录只保留这四样：图标包（素材）/ 导出图标包（成品）/ exports（数据）/ muse-downloads（下载） */
/* 图标包 1 / 图标包 2 这类素材副本：搬进 图标包/ 下，仍会被当成一个包扫到 */
static int isPackCopyName(const char *n) {
    if (!n || strncmp(n, "图标包 ", 10) != 0) return 0;
    const char *q = n + 10;                       /* "图标包 " 是 3 个汉字 + 空格 = 10 字节 */
    if (!*q) return 0;
    for (const char *t = q; *t; t++) if (*t < '0' || *t > '9') return 0;
    return 1;
}

static int keepAtRoot(const char *n) {
    if (!n || !n[0]) return 1;
    if (!strcmp(n, "图标包") || !strcmp(n, "导出图标包") || !strcmp(n, "exports") || !strcmp(n, "muse-downloads") ||
        !strcmp(n, "图标包_无ID") || !strcmp(n, "ipa-icons") || !strcmp(n, "saved-id-selections")) return 1;
    return 0;
}

/* doMove=0 只数一下，1 就搬到 IDIconStudio/图标包导出/_旧版本归档/（不删除任何东西） */
static int tidyOldExports(int doMove) {
    char docDir[MAX_PATH];
    snprintf(docDir, sizeof(docDir), "%s/Documents", g_root);
    id_t fm = filesDefaultManager();
    if (!fm) return 0;
    id_t arr = m2(fm, "contentsOfDirectoryAtPath:error:", ns(docDir), NULL);
    if (!arr) return 0;
    if (doMove) {
        char base[MAX_PATH], arch[MAX_PATH];
        exportBase(base, sizeof(base));
        mkdir(base, 0755);
        snprintf(arch, sizeof(arch), "%s/_旧版本归档", base);
        mkdir(arch, 0755);
    }
    int n = 0;
    unsigned long cnt = countOf(arr);
    for (unsigned long i = 0; i < cnt; i++) {
        const char *nmv = utf8(atIndex(arr, i));
        if (!nmv[0] || keepAtRoot(nmv)) continue;
        char src[MAX_PATH];
        snprintf(src, sizeof(src), "%s/%s", docDir, nmv);
        if (!dirExists(src)) continue;       /* 只动目录，文件（names.txt 等）不碰 */
        if (!doMove) { n++; continue; }
        char dstDir[MAX_PATH];
        if (isPackCopyName(nmv)) {
            iconsDirPath();
            snprintf(dstDir, sizeof(dstDir), "%s", g_iconDir);
            mkdir(dstDir, 0755);
        } else {
            snprintf(dstDir, sizeof(dstDir), "%s/Documents/导出图标包/_旧版本归档", g_root);
        }
        char dst[MAX_PATH];
        snprintf(dst, sizeof(dst), "%s/%s", dstDir, nmv);
        if (dirExists(dst)) {
            for (int k = 2; k < 200; k++) {
                snprintf(dst, sizeof(dst), "%s/%s_%d", dstDir, nmv, k);
                if (!dirExists(dst)) break;
            }
        }
        if (((unsigned char (*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
                fm, S("moveItemAtPath:toPath:error:"), ns(src), ns(dst), NULL)) {
            n++;   /* 只按移动成功计数 */
            trace("STEP tidy.moved");
        }
    }
    return n;
}

static void openExportPanel(void) {
    closeExportPanel();
    id_t host = g_iconPageVC ? m0(g_iconPageVC, "view") : NULL;
    if (!host) return;

    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;

    g_exMask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(g_exMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", g_exMask);
    applyDimGradient(g_exMask, W, H);

    double cw = W - 52;
    id_t card = initFrame(C("UIView"), RECT(26, H / 2.0 - 152, cw, 292));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(g_exMask, "addSubview:", card);
    /* build335 内容建完才 slideIn */

    id_t title = initFrame(C("UILabel"), RECT(16, 16, cw - 32, 24));
    v1(title, "setText:", ns("导出图标包"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 16.5, 0.33));
    v1(title, "setTextColor:", ceInk());
    v1(card, "addSubview:", title);

    id_t sub = initFrame(C("UILabel"), RECT(16, 44, cw - 32, 46));
    v1(sub, "setText:", ns("成品都收在一个目录里，根目录不再散落文件夹：\nIDIconStudio/导出图标包/名字/（名字可改）"));
    v1Long(sub, "setNumberOfLines:", 0);
    v1(sub, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.06));
    v1(sub, "setTextColor:", ceMuted());
    v1(card, "addSubview:", sub);

    id_t tf = initFrame(C("UITextField"), RECT(16, 100, cw - 32, 42));
    v1(tf, "setPlaceholder:", ns("文件夹名，可以改"));
    {
        char dn[120];
        defaultExportName(dn, sizeof(dn));
        v1(tf, "setText:", ns(dn));
    }
    v1Long(tf, "setBorderStyle:", 0);
    v1(tf, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.5, 0.06));
    v1Long(tf, "setAutocapitalizationType:", 0);
    v1Long(tf, "setAutocorrectionType:", 1);
    v1Long(tf, "setClearButtonMode:", 1);
    glassField(tf, 11);
    id_t epad = initFrame(C("UIView"), RECT(0, 0, 11, 42));
    v1(tf, "setLeftView:", epad);
    v1Long(tf, "setLeftViewMode:", 3);
    v1(card, "addSubview:", tf);
    g_exField = tf;
    wireReturn(tf, "doExportReturn:", 9);   /* 完成=导出 */

    id_t note = initFrame(C("UILabel"), RECT(16, 148, cw - 32, 30));
    v1(note, "setText:", ns("名字里不能有 / \\ : * ? \" < > |，会自动换成 _"));
    v1Long(note, "setNumberOfLines:", 0);
    v1(note, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.04));
    v1(note, "setTextColor:", m0(K("UIColor"), "tertiaryLabelColor"));
    v1(card, "addSubview:", note);

    /* 旧版本散落在根目录的导出文件夹：这里一键收进 图标包导出/_旧版本归档 */
    int oldN = tidyOldExports(0);
    {
        char tt[120];
        if (oldN > 0) snprintf(tt, sizeof(tt), "整理根目录多余文件夹（%d 个）", oldN);
        else snprintf(tt, sizeof(tt), "根目录很干净，没有多余的");
        g_tidyBtn = btnGhost(tt, RECT(16, 180, cw - 32, 34), 12.5);
        vBool(g_tidyBtn, "setEnabled:", oldN > 0 ? 1 : 0);
        if (g_actionTarget && respondsTo(g_actionTarget, "doTidyOld"))
            vTarget(g_tidyBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doTidyOld"), BTN_EVENT_TOUCH_UP);
        v1(card, "addSubview:", g_tidyBtn);
    }

    double bw = (cw - 28 - 10) / 2.0;   /* build335 同心 inset14 */
    id_t cancel = btnOutline("取消", RECT(14, 237, bw, 46), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doExportCancel"))
        vTarget(cancel, "addTarget:action:forControlEvents:", g_actionTarget, S("doExportCancel"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", cancel);

    id_t ok = btnPrimary("导出", RECT(14 + bw + 10, 237, bw, 46), 15.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doExportOK"))
        vTarget(ok, "addTarget:action:forControlEvents:", g_actionTarget, S("doExportOK"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", ok);
    slideIn(card, 26);
}

static void onTidyOld(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    static double tidyArmAt = 0;
    double nowT = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (nowT - tidyArmAt > 5.0 || !btnConfirmArmedFor(g_tidyBtn)) {
        tidyArmAt = nowT;
        if (g_tidyBtn) {   /* confirm.arm 同口径:红实心白字倒计时,超时恢复 */
            id_t cur = respondsTo(g_tidyBtn, "currentTitle") ? m0(g_tidyBtn, "currentTitle") : NULL;
            btnConfirmArm(g_tidyBtn, "再点一次确认整理（只移动不删除）",
                          cur ? utf8(cur) : "整理根目录多余文件夹", 1, 12.5);
        }
        return;
    }
    tidyArmAt = 0; btnConfirmDisarm(0);
    int n = tidyOldExports(1);
    if (n > 0) { packsScan(); rebuildIconList(); }   /* 整理后重扫,包列表与磁盘一致 */
    char t[200];
    if (n > 0)
        snprintf(t, sizeof(t), "已整理 %d 个 → IDIconStudio/导出图标包/_旧版本归档/（只移动没删除，可从「文件」里拖回）", n);
    else
        snprintf(t, sizeof(t), "根目录没有多余文件夹");
    if (g_tidyBtn) {
        ((void (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
            g_tidyBtn, S("setTitle:forState:"), ns(n > 0 ? "已整理完成" : "根目录很干净，没有多余的"), 0UL);
        btnRetitle(g_tidyBtn, n > 0 ? "已整理完成" : "根目录很干净，没有多余的");
        vBool(g_tidyBtn, "setEnabled:", 0);
        tapFeedback(g_tidyBtn);
    }
    if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
    traceNum("STEP tidy.count=", n);
}

static void onExportCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeExportPanel();
}

/* 名字安全化：去掉路径分隔符与非法字符 */
static void safeFolderName(const char *raw, char *out, size_t cap) {
    size_t k = 0;
    if (!out || cap == 0) return;
    for (const char *q = raw; q && *q; ) {
        unsigned char c = (unsigned char)*q;
        int clen = c < 0x80 ? 1 : (c & 0xE0) == 0xC0 ? 2 : (c & 0xF0) == 0xE0 ? 3 : (c & 0xF8) == 0xF0 ? 4 : 0;
        if (clen == 0 || (int)strlen(q) < clen) {   /* 非法 UTF-8 字节换 _ */
            if (k + 1 < cap) out[k++] = '_';
            q++; continue;
        }
        if (k + (size_t)clen >= cap) break;   /* 按 UTF-8 边界截断,不留半个字 */
        if (c < 0x20 || c == 0x7F) { q += clen; continue; }   /* 控制字符滤掉 */
        if (c < 0x80 && (c == '/' || c == '\\' || c == ':' || c == '*' || c == '?' ||
                         c == '"' || c == '<' || c == '>' || c == '|')) { out[k++] = '_'; q++; continue; }
        memcpy(out + k, q, (size_t)clen); k += (size_t)clen; q += clen;
    }
    out[k] = 0;
    while (k > 0 && (out[k - 1] == ' ' || out[k - 1] == '.' || out[k - 1] == '\t')) out[--k] = 0;
    while (out[0] == ' ' || out[0] == '.') memmove(out, out + 1, strlen(out));   /* 首点/首空格滤掉 */
    if (!out[0]) snprintf(out, cap, "图标包导出");
}

/* mode: 0=新建/换名 1=覆盖 2=追加(保留旧文件)
   原子语义:0/1 先写同级临时目录,产物齐了才 rename 就位;
   1 覆盖要求 zip+映射都成功才替换旧目录(旧目录先 rename 到备份名,
   替换成功删备份,失败恢复),部分成功保留旧成品;
   0 目标已存在且有内容时自动加序号,绝不直接合并(换名撞名同理);
   2 追加直写目标目录,单文件靠 writeIconsZip/exportIconMap/
   copyFileBytes 各自的临时件+rename,不毁旧单文件。 */
/* 导入/导出互斥:g_importBusy 定义在 09(unity 同 TU,本模块可见)。
   导入中不启动导出(提示);导出期间占位 g_importBusy=1,
   09 的 importIconsFromURLs 入口查该标志,导出中导入不启动。
   两处启动都在主线程,占位无竞态;导出结束各出口成对清零。 */
static int g_exportBusy;
static char g_expFolder[200], g_expMsg[220], g_expSummary[560];
static int g_expZcnt, g_expTotal, g_expMatched, g_expOk;
static void onExportFinished(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    g_exportBusy = 0; g_importBusy = 0;   /* 释放导入互斥占位 */
    if (g_iconSummary && g_expSummary[0]) v1(g_iconSummary, "setText:", ns(g_expSummary));
    showExportDone(g_expFolder, g_expZcnt, g_expTotal, g_expMatched, g_expOk, g_expMsg);
}
static int dirHasContent(const char *dir);
static void expRemoveTree(const char *path) {
    id_t fm = filesDefaultManager();
    if (fm && respondsTo(fm, "removeItemAtPath:error:"))
        m2(fm, "removeItemAtPath:error:", ns(path), NULL);
}
static volatile int g_expTmpSeq;
/* 同级唯一临时/备份目录名:.tmp-export-<秒>-<序号>(mkdir 独占防撞) */
static int expMakeTmpDir(const char *base, char *out, size_t cap) {
    for (int k = 0; k < 100; k++) {
        int seq = __sync_add_and_fetch(&g_expTmpSeq, 1);
        if (snprintf(out, cap, "%s/.tmp-export-%ld-%d", base,
                     (long)time(NULL), seq) >= (int)cap) return 0;
        if (mkdir(out, 0755) == 0) return 1;
    }
    return 0;
}
static int expFreeBackupName(const char *base, char *out, size_t cap) {
    for (int k = 0; k < 100; k++) {
        int seq = __sync_add_and_fetch(&g_expTmpSeq, 1);
        if (snprintf(out, cap, "%s/.bak-export-%ld-%d", base,
                     (long)time(NULL), seq) >= (int)cap) return 0;
        if (access(out, F_OK) != 0) return 1;
    }
    return 0;
}
/* worker 只读快照写文件:不装载、不读 g_db/g_map/g_icon/g_root 等可变全局。
   base/nm/mode/sn 全部由主线程 doExportTo 快照进 job。 */
static void doExportWrite(ExportSnap *sn, const char *base, const char *nm, int mode) {
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/%s", base, nm);
    char leafBuf[200];
    snprintf(leafBuf, sizeof(leafBuf), "%s", nm);
    mkdir(base, 0755);
    if (!dirExists(base)) {
        snprintf(g_expSummary, sizeof(g_expSummary), "导出失败：Documents 目录写不进去");
        snprintf(g_expFolder, sizeof(g_expFolder), "%s", nm);
        g_expZcnt = g_expTotal = g_expMatched = g_expOk = 0;
        snprintf(g_expMsg, sizeof(g_expMsg), "Documents 目录写不进去");
        exportSnapFree(sn);
        return;
    }
    if (sn->dbN == 0 && sn->mapN == 0) {   /* 空导出不碰任何旧目录 */
        exportSnapFree(sn);
        snprintf(g_expSummary, sizeof(g_expSummary),
                 "没有可导出的图标：ID 库和绑定都是空的，先添加再导出。");
        snprintf(g_expFolder, sizeof(g_expFolder), "%s", nm);
        g_expZcnt = g_expTotal = g_expMatched = g_expOk = 0;
        snprintf(g_expMsg, sizeof(g_expMsg), "ID 库和绑定都是空的");
        return;
    }
    /* 写入目标:mode2 直写 dir;mode0/1 写临时目录,成功才就位 */
    char workDir[MAX_PATH];
    int useTmp = (mode != 2);
    if (useTmp) {
        if (!expMakeTmpDir(base, workDir, sizeof(workDir))) {
            exportSnapFree(sn);
            snprintf(g_expSummary, sizeof(g_expSummary), "导出失败：临时目录建不出来，旧成品未动");
            snprintf(g_expFolder, sizeof(g_expFolder), "%s", nm);
            g_expZcnt = g_expTotal = g_expMatched = g_expOk = 0;
            snprintf(g_expMsg, sizeof(g_expMsg), "临时目录建不出来");
            return;
        }
    } else {
        mkdir(dir, 0755);
        snprintf(workDir, sizeof(workDir), "%s", dir);
        if (!dirExists(dir)) {
            exportSnapFree(sn);
            snprintf(g_expSummary, sizeof(g_expSummary), "导出失败：目标目录写不进去");
            snprintf(g_expFolder, sizeof(g_expFolder), "%s", nm);
            g_expZcnt = g_expTotal = g_expMatched = g_expOk = 0;
            snprintf(g_expMsg, sizeof(g_expMsg), "目标目录写不进去");
            return;
        }
    }
    char zpath[MAX_PATH];
    snprintf(zpath, sizeof(zpath), "%s/图标包_按ID.zip", workDir);
    char zmsg[200];
    int zcnt = 0;
    int zrc = writeIconsZip(sn, zpath, zmsg, sizeof(zmsg), &zcnt);
    char mpath[MAX_PATH];
    int total = 0, matched = 0;
    int mrc = exportIconMap(sn, workDir, mpath, sizeof(mpath), &total, &matched);
    exportSnapFree(sn);

    int hadOld = (access(dir, F_OK) == 0);
    int placed = !useTmp;   /* mode2 已直写就位 */
    int keptOld = 0;        /* mode1 部分成功/替换失败:旧成品保留 */
    char bakNote[160]; bakNote[0] = 0;
    if (useTmp) {
        int bothOk = (zrc == 0 && mrc == 0);
        int anyOk = (zrc == 0 || mrc == 0);
        if (mode == 1 && !bothOk) {
            expRemoveTree(workDir);   /* 覆盖要求全成功,部分成功不替换 */
            keptOld = 1;
        } else if (!anyOk) {
            expRemoveTree(workDir);
        } else {
            /* mode0 撞已存在有内容目录(或同名文件):自动加序号,不合并 */
            if (mode == 0 && access(dir, F_OK) == 0 &&
                (!dirExists(dir) || dirHasContent(dir))) {
                for (int k = 2; k < 200; k++) {
                    snprintf(leafBuf, sizeof(leafBuf), "%s-%d", nm, k);
                    snprintf(dir, sizeof(dir), "%s/%s", base, leafBuf);
                    if (access(dir, F_OK) != 0) break;
                    if (dirExists(dir) && !dirHasContent(dir)) break;
                }
            }
            if (mode == 1 && access(dir, F_OK) == 0) {
                char bak[MAX_PATH];
                if (!expFreeBackupName(base, bak, sizeof(bak)) ||
                    rename(dir, bak) != 0) {
                    expRemoveTree(workDir);
                    keptOld = 1;
                    snprintf(bakNote, sizeof(bakNote), "旧目录移不开，未替换，旧成品保留。");
                } else if (rename(workDir, dir) != 0) {
                    rename(bak, dir);   /* 恢复旧成品 */
                    expRemoveTree(workDir);
                    keptOld = 1;
                    snprintf(bakNote, sizeof(bakNote), "替换失败，已恢复旧成品。");
                } else {
                    placed = 1;
                    expRemoveTree(bak);
                    if (access(bak, F_OK) == 0)
                        snprintf(bakNote, sizeof(bakNote),
                                 "旧成品备份未能删除，留在导出目录的 .bak-export 开头文件夹里，可手动删。");
                }
            } else if (rename(workDir, dir) == 0) {
                placed = 1;
            } else {
                expRemoveTree(workDir);
                if (mode == 1) keptOld = 1;
                snprintf(bakNote, sizeof(bakNote), "成品就位失败%s。",
                         mode == 1 ? "，旧成品保留" : "");
            }
        }
    }

    char t[520];
    if (keptOld)
        snprintf(t, sizeof(t),
                 hadOld ? "覆盖未完成：旧成品已保留，未被改动。\n%s%s%s"
                        : "覆盖未完成：未生成新成品。\n%s%s%s",
                 bakNote[0] ? bakNote : (zrc != 0 ? zmsg : "图标映射.txt 没写成"),
                 bakNote[0] ? "\n" : "",
                 bakNote[0] ? (zrc != 0 ? zmsg : "图标映射.txt 没写成") : "");
    else if (!placed && bakNote[0])
        snprintf(t, sizeof(t), "导出失败：%s", bakNote);
    else if (!placed)
        snprintf(t, sizeof(t), "导出失败：zip 没打成（%s），图标映射.txt 也没写成。", zmsg);
    else if (zrc == 0 && mrc == 0)
        snprintf(t, sizeof(t),
                 "已写入：IDIconStudio/%s/\n"
                 "  图标包_按ID.zip（%d 张，文件名=Bundle ID）\n"
                 "  图标映射.txt（%d 条，匹配 %d）\n"
                 "  图标包_已匹配/\n\n"
                 "图标包里的原图一张都没动。%s%s",
                 leafBuf, zcnt, total, matched,
                 bakNote[0] ? "\n" : "", bakNote);
    else if (zrc == 0)
        snprintf(t, sizeof(t),
                 "部分成功：IDIconStudio/%s/\n"
                 "  图标包_按ID.zip 已写入（%d 张）\n"
                 "但图标映射.txt 没写成，映射未写入。",
                 leafBuf, zcnt);
    else
        snprintf(t, sizeof(t),
                 "已写入：IDIconStudio/%s/\n"
                 "  图标映射.txt 已写入（%d 条，匹配 %d）\n"
                 "但 zip 没打成：%s",
                 leafBuf, total, matched, zmsg);
    snprintf(g_expSummary, sizeof(g_expSummary), "%s", t);
    snprintf(g_expFolder, sizeof(g_expFolder), "导出图标包/%s", leafBuf);
    g_expZcnt = placed ? zcnt : 0;
    g_expTotal = placed ? total : 0;
    g_expMatched = placed ? matched : 0;
    g_expOk = (placed && zrc == 0 && mrc == 0);
    snprintf(g_expMsg, sizeof(g_expMsg), "%s",
             keptOld ? (hadOld ? "旧成品已保留" : "未生成新成品")
                     : (mrc != 0 ? "图标映射.txt 没写成" : zmsg));
    traceNum("STEP icons.exportZ=", g_expZcnt);
    trace("STEP icons.exportDir=ok");
}

/* 导出后台化:装载+快照在主线程同步做(见 doExportTo),zip 打包/映射
   写文件在后台线程只读快照;完成回主线程弹窗 */
typedef struct { char nm[160]; int mode; char base[MAX_PATH]; ExportSnap *sn; } ExportJob;
static void *exportWorker(void *arg) {
    ExportJob *j = (ExportJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    doExportWrite(j->sn, j->base, j->nm, j->mode);   /* sn 由 write 释放 */
    free(j);
    if (g_actionTarget)
        ((void (*)(id_t, SEL_T, SEL_T, id_t, int))objc_msgSend)(
            g_actionTarget, S("performSelectorOnMainThread:withObject:waitUntilDone:"),
            S("doExportFinished:"), NULL, 0);
    else { g_exportBusy = 0; g_importBusy = 0; }
    v0(pool, "release");
    return NULL;
}
static void doExportTo(const char *nm, int mode) {   /* 仅主线程 UI 入口调用 */
    if (g_exportBusy) {
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("正在导出中，等这次完成再导…"));
        return;
    }
    if (g_importBusy) {   /* 导入中导出不启动,提示等导入完成 */
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("正在导入图标包，等导入完成再导出…"));
        return;
    }
    g_exportBusy = 1; g_importBusy = 1;   /* 先占位:快照期间不启动导入 */
    /* 竞态真修:装载函数都会改 g_db/g_map/g_icon/g_mf 全局,主线程其它
       入口(绑定/删除/入库/重建/定时器)不持 dataLock,后台持锁装载
       挡不住它们。改在主线程同步装载+深拷贝快照:同步执行期间主线程
       入口无法插入,快照必然一致;worker 只读快照写文件。
       代价:装载+逐条选图在主线程,大库导出时界面短暂无响应。 */
    loadDbEntries();
    mapLoad();
    scanIcons();
    loadManifest(-1);
    ExportSnap *sn = exportSnapTake();
    if (!sn) {
        snprintf(g_expSummary, sizeof(g_expSummary), "导出失败：内存不足");
        snprintf(g_expFolder, sizeof(g_expFolder), "%s", nm ? nm : "");
        g_expZcnt = g_expTotal = g_expMatched = g_expOk = 0;
        snprintf(g_expMsg, sizeof(g_expMsg), "内存不足");
        onExportFinished(NULL, NULL, NULL);
        return;
    }
    char base[MAX_PATH];
    exportBase(base, sizeof(base));   /* g_root 也在主线程快照进 job */
    ExportJob *j = (ExportJob *)calloc(1, sizeof(ExportJob));
    if (!j) {   /* 分配失败:主线程同步写完,不丢导出 */
        doExportWrite(sn, base, nm ? nm : "", mode);
        onExportFinished(NULL, NULL, NULL);
        return;
    }
    snprintf(j->nm, sizeof(j->nm), "%s", nm ? nm : "");
    snprintf(j->base, sizeof(j->base), "%s", base);
    j->mode = mode;
    j->sn = sn;
    if (g_iconSummary) v1(g_iconSummary, "setText:", ns("正在后台导出图标包…"));
    unsigned long th = 0;
    if (pthread_create(&th, NULL, exportWorker, j) == 0) pthread_detach(th);
    else {   /* 线程起不来:主线程同步写完 */
        doExportWrite(j->sn, j->base, j->nm, j->mode);
        free(j);
        onExportFinished(NULL, NULL, NULL);
    }
}

/* ---------- 目录重名：覆盖 / 追加 / 换名 ---------- */
id_t g_dupField;   /* 非 static:同上 */
static char g_dupName[120];

static void closeDupPanel(void) {
    dismissKeyboard();   /* 重名弹窗关闭先收键盘 */
    if (g_dupMask) { fadeMaskOut(g_dupMask); g_dupMask = NULL; }
    g_dupField = NULL;
}

static int dirHasContent(const char *dir) {
    id_t fm = filesDefaultManager();
    if (!fm) return 0;
    id_t arr = m2(fm, "contentsOfDirectoryAtPath:error:", ns(dir), NULL);
    return arr ? (countOf(arr) > 0 ? 1 : 0) : 0;
}

static void openDupPanel(const char *nm) {
    closeDupPanel();
    id_t host = topMostView();
    if (!host) return;
    snprintf(g_dupName, sizeof(g_dupName), "%s", nm);

    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t cLabel = ceInk();
    id_t cSub = ceMuted();

    g_dupMask = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(g_dupMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", g_dupMask);
    applyDimGradient(g_dupMask, W, H);

    id_t bgBtn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(bgBtn, "setFrame:", RECT(0, 0, W, H));
    v1(bgBtn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    if (g_actionTarget && respondsTo(g_actionTarget, "doDupCancel"))
        vTarget(bgBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDupCancel"), BTN_EVENT_TOUCH_UP);
    v1(g_dupMask, "addSubview:", bgBtn);

    double cw = W - 64.0, cardH = 336.0;
    id_t card = initFrame(C("UIView"), RECT((W - cw) / 2.0, (H - cardH) / 2.0 - 16.0, cw, cardH));
    applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
    roundView(card, CE_MODAL_RADIUS);
    addShadow(card, CE_MODAL_SHADOW, 28, 10);
    v1(g_dupMask, "addSubview:", card);

    id_t title = initFrame(C("UILabel"), RECT(18, 16, cw - 36, 24));
    v1(title, "setText:", ns("目录已存在"));
    v1(title, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 17.0, 0.33));
    v1(title, "setTextColor:", cLabel);
    v1Long(title, "setTextAlignment:", 1);
    v1(card, "addSubview:", title);

    char sub[220];
    snprintf(sub, sizeof(sub), "IDIconStudio/导出图标包/%s/ 里已经有内容。\n覆盖会清空旧文件，追加只写本次产物。", nm);
    id_t subL = initFrame(C("UILabel"), RECT(18, 44, cw - 36, 40));
    v1(subL, "setText:", ns(sub));
    v1Long(subL, "setNumberOfLines:", 2);
    v1(subL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 12.5, 0.06));
    v1(subL, "setTextColor:", cSub);
    v1Long(subL, "setTextAlignment:", 1);
    v1(card, "addSubview:", subL);

    id_t ovBtn = btnDanger("覆盖导出（清空旧内容）", RECT(18, 94, cw - 36, 46), 14.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doDupOverwrite"))
        vTarget(ovBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDupOverwrite"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", ovBtn);

    id_t apBtn = btnPrimary("追加写入（保留旧文件）", RECT(18, 148, cw - 36, 46), 14.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doDupAppend"))
        vTarget(apBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDupAppend"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", apBtn);

    id_t lab = initFrame(C("UILabel"), RECT(18, 204, cw - 36, 17));
    v1(lab, "setText:", ns("或者换个名字导出"));
    v1(lab, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.5, 0.1));
    v1(lab, "setTextColor:", cSub);
    v1(card, "addSubview:", lab);

    g_dupField = initFrame(C("UITextField"), RECT(18, 224, cw - 36, 40));
    v1(g_dupField, "setPlaceholder:", ns("新文件夹名"));
    {
        char nn[132];
        snprintf(nn, sizeof(nn), "%s-2", nm);
        v1(g_dupField, "setText:", ns(nn));
    }
    v1Long(g_dupField, "setBorderStyle:", 0);
    v1(g_dupField, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.5, 0.06));
    v1Long(g_dupField, "setAutocapitalizationType:", 0);
    v1Long(g_dupField, "setAutocorrectionType:", 1);
    v1Long(g_dupField, "setClearButtonMode:", 1);
    glassField(g_dupField, 11);
    id_t gpad = initFrame(C("UIView"), RECT(0, 0, 11, 40));
    v1(g_dupField, "setLeftView:", gpad);
    v1Long(g_dupField, "setLeftViewMode:", 3);
    v1(card, "addSubview:", g_dupField);
    wireReturn(g_dupField, "doDupReturn:", 9);   /* 完成=用新名字导出 */

    id_t newBtn = btnSecondary("用新名字导出", RECT(14, 282, cw - 28, 44), 14.5);
    if (g_actionTarget && respondsTo(g_actionTarget, "doDupRenameNew"))
        vTarget(newBtn, "addTarget:action:forControlEvents:", g_actionTarget, S("doDupRenameNew"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", newBtn);

    slideIn(card, 24);
}

static void onDupCancel(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    closeDupPanel();
}

static void onDupOverwrite(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    char nm[120];
    snprintf(nm, sizeof(nm), "%s", g_dupName);
    closeDupPanel();
    if (!nm[0]) return;
    trace("STEP export.mode=overwrite");
    doExportTo(nm, 1);
}

static void onDupAppend(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    char nm[120];
    snprintf(nm, sizeof(nm), "%s", g_dupName);
    closeDupPanel();
    if (!nm[0]) return;
    trace("STEP export.mode=append");
    doExportTo(nm, 2);
}

static void onDupRenameNew(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点用新名字导出先收键盘 */
    const char *raw = NULL;
    if (g_dupField) {
        id_t ts = m0(g_dupField, "text");
        raw = ts ? utf8(ts) : NULL;
    }
    char nm[120];
    safeFolderName(raw, nm, sizeof(nm));
    closeDupPanel();
    trace("STEP export.mode=rename");
    doExportTo(nm, 0);
}

static void onExportReturn(id_t self, SEL_T cmd, id_t sender);
static void onExportOK(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点导出先收键盘 */
    if (!g_exField) return;
    id_t ts = m0(g_exField, "text");
    const char *raw = ts ? utf8(ts) : NULL;
    char nm[120];
    safeFolderName(raw, nm, sizeof(nm));
    snprintf(g_exName, sizeof(g_exName), "%s", nm);
    closeExportPanel();

    char base[MAX_PATH];
    exportBase(base, sizeof(base));
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/%s", base, nm);
    if (dirExists(dir) && dirHasContent(dir)) {   /* 重名：先问覆盖 / 追加 / 换名 */
        trace("STEP export.dup.found");
        openDupPanel(nm);
        return;
    }
    doExportTo(nm, 0);
}

static void onDupReturn(id_t self, SEL_T cmd, id_t sender) {
    dismissKeyboard();
    onDupRenameNew(self, cmd, sender);
}
static void onExportReturn(id_t self, SEL_T cmd, id_t sender) {
    dismissKeyboard();
    onExportOK(self, cmd, sender);
}
static void onIconMap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();
    openExportPanel();
    return;
}


