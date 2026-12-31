
/* ============================ 5. 界面 ============================ */

static char g_log[20000];
static char g_title[220];

static void logf(const char *fmt, ...) {
    size_t len = strlen(g_log);
    if (len > sizeof(g_log) - 600) return;
    va_list_t ap;
    __builtin_va_start(ap, fmt);
    vsnprintf(g_log + len, sizeof(g_log) - len, fmt, ap);
    __builtin_va_end(ap);
}

static void refreshUI(void) {
    logSet(g_log);
    if (g_titleLabel) v1(g_titleLabel, "setText:", ns(g_title));
    if (g_statusLabel) {
        char t[100];
        snprintf(t, sizeof(t), "本地数据库 · 查询结果确认后才入库");
        v1(g_statusLabel, "setText:", ns(t));
    }
}

static void rebuildLog(void) {
    g_log[0] = 0;
    snprintf(g_title, sizeof(g_title), "查ID");   /* 2.5页头=页名,应用名在眉题 */

    char path[MAX_PATH];
    dbPath(path, sizeof(path));
    int dbn = dbEntryCount(path);

    logf("ID 库共 %d 条 · 未确认 %d 条\n", dbn, g_pendingCount);
    if (g_prevCrash[0]) logf("⚠️ 上次异常退出：%s", g_prevCrash);
    refreshUI();
}



/* 分享单独成点：任何一步不满足就直接提示，不冒险 present。 */

static void onQuery(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dismissKeyboard();   /* 点查询/键盘前往先收键盘 */
    const char *typed = g_inputField ? utf8(m0(g_inputField, "text")) : "";
    /* 去空格/制表/换行/逗号后判空：没输入名字一律禁止检索，也不再读本地名单兜底 */
    int hasAny = 0;
    for (const char *p = typed; p && *p; p++) {
        if (!strchr(" \t\n\r,/;|", *p)) { hasAny = 1; break; }
    }
    if (!hasAny) {
        logSet(
            "请输入应用名字或者 Bundle ID。\n\n"
            "· 填一个或多个 App 名字（多个用空格或 / 分隔），可批量模糊匹配；\n"
            "· 填 Bundle ID 或标识片段（如 com.tencent、tencent），可列出含该段的全部匹配 App；\n"
            "· 填「腾讯系／阿里系／百度系／字节系」，可列出该公司旗下一批 App；\n"
            "· 也可以在搜索页签点「导入名单扫描」，选文件或粘贴名单。\n");
        /* 红色醒目提示：状态条红字加粗、输入框红描边、卡片左右抖动 */
        if (g_statusLabel) {
            v1(g_statusLabel, "setText:", ns("请先输入应用名字或 Bundle ID"));
            v1(g_statusLabel, "setTextColor:", ceRed());
            v1(g_statusLabel, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.32));
        }
        if (g_inputField) {
            id_t l = respondsTo(g_inputField, "layer") ? m0(g_inputField, "layer") : NULL;
            if (l) {
                mD(l, "setBorderWidth:", 1.6);
                if (respondsTo(l, "setBorderColor:")) v1(l, "setBorderColor:", m0(ceRed(), "CGColor"));
            }
        }
        if (g_inputCard) shakeView(g_inputCard);
        return;
    }
    restoreFieldStyle();
    snprintf(g_lastQuery, sizeof(g_lastQuery), "%s", typed);
    startQuery(typed);
}


/* 常用 App 一键添加：点胶囊填名并直接查询（与手动查询同一路径） */
static const char *g_commonApps[] = {
    "微信", "QQ", "抖音", "支付宝", "淘宝", "京东",
    "美团", "小红书", "哔哩哔哩", "快手", "拼多多", "高德地图"
};
#define COMMON_APP_N (int)(sizeof(g_commonApps) / sizeof(g_commonApps[0]))
/* ---------- 视觉：圆角 / 阴影 / 实心按钮 ---------- */

/* 用 CAShapeLayer 路径给图片视图裁圆角，不依赖 masksToBounds（方形 PNG 也能裁到四角） */
static void ivRoundMask(id_t iv, double radius) {
    if (!iv) return;
    CGRect_t fr = frameOf(iv);
    CGRect_t bnds = RECT(0, 0, fr.size.w, fr.size.h);
    id_t path = mRectD(K("UIBezierPath"), "bezierPathWithRoundedRect:cornerRadius:", bnds, radius);
    id_t mask = m0(m0(K("CAShapeLayer"), "alloc"), "init");
    if (path && mask) {
        vR(mask, "setFrame:", bnds);
        v1(mask, "setPath:", m0(path, "CGPath"));
        v1(m0(iv, "layer"), "setMask:", mask);   /* setMask retain,平衡alloc */
    }
    if (mask) v0(mask, "release");
}

/* 把原图按等比居中重绘到透明圆角底图：外层图层 mask 裁不到图片内部方角块，
   这里直接在位图上下文里把四角绘透明，内置/导入图标统一得到相同圆角。 */
static id_t g_thumbCache = NULL;
static id_t thumbCache(void) {
    static volatile int tcLock;
    while (!__sync_bool_compare_and_swap(&tcLock, 0, 1)) usleep(200);
    if (!g_thumbCache) {
        /* 2.6 NSCache 限量：500 张 222px 全驻留约 100MB 会引发内存压力卡顿，自动淘汰 */
        g_thumbCache = m0(m0(K("NSCache"), "alloc"), "init");
        if (respondsTo(g_thumbCache, "setCountLimit:")) v1Long(g_thumbCache, "setCountLimit:", 1000);
        if (respondsTo(g_thumbCache, "setTotalCostLimit:")) v1Long(g_thumbCache, "setTotalCostLimit:", 96L*1024*1024);   /* perf.thumbcap:160MB驻留挤内存压力致全机慢;cost改按真实像素记,96MB仍容约900张54pt图,磁盘层兜底秒回 */
        if (g_thumbCache) v0(g_thumbCache, "retain");
    }
    __sync_lock_release(&tcLock);
    return g_thumbCache;
}

static id_t roundedThumb(const char *path, id_t img, double size, double radius) {
    if (!img || size <= 0.0) return img;
    char key[MAX_PATH + 80];
    double mt = 0; long long fsz = 0;
    if (path && path[0]) { id_t at = m2(filesDefaultManager(), "attributesOfItemAtPath:error:", ns(path), NULL);
        id_t dO = at ? m1(at, "objectForKey:", ns("NSFileModificationDate")) : NULL;
        id_t sO = at ? m1(at, "objectForKey:", ns("NSFileSize")) : NULL;
        mt = dO ? mDouble(dO, "timeIntervalSince1970") : 0;
        fsz = sO ? mLL(sO, "longLongValue") : 0; }
    snprintf(key, sizeof(key), "%s|%.0f|%.1f|%.3f|%lld", path ? path : "", size, radius, mt, fsz);
    id_t cache = thumbCache();
    id_t hit = m1(cache, "objectForKey:", ns(key));
    if (hit) return hit;
    void *bctx = ceBitmapBegin((CGSize_t){size, size}, 0, 0.0); if (!bctx) return img;
    CGRect_t b = RECT(0.0, 0.0, size, size);
    id_t pathP = mRectD(K("UIBezierPath"), "bezierPathWithRoundedRect:cornerRadius:", b, radius);
    if (pathP) v0(pathP, "addClip");
    CGSize_t is = sizeOf(img);
    double sw = is.w, sh = is.h;
    if (sw <= 0.0 || sh <= 0.0) { sw = size; sh = size; }
    double k = size / (sw > sh ? sw : sh);
    double dw = sw * k, dh = sh * k;
    CGRect_t fit = RECT((size - dw) / 2.0, (size - dh) / 2.0, dw, dh);
    mRect(img, "drawInRect:", fit);
    id_t out = ceBitmapEnd(bctx, 0.0);
    if (out) {   /* perf.thumbcap:带真实cost入缓存,上限才真生效 */
        double px = size * ceScreenScale();
        if (respondsTo(cache, "setObject:forKey:cost:"))
            ((void(*)(id_t, SEL_T, id_t, id_t, unsigned long))objc_msgSend)(
                cache, S("setObject:forKey:cost:"), out, ns(key),
                (unsigned long)(px * px * 4.0));
        else m2(cache, "setObject:forKey:", out, ns(key));
    }
    return out ? out : img;
}

/* 控件都不能压暗背景(2026-12-25 23:28用户定):遮罩恒透明,
   只接点外关闭,背景原样透出;旧竖直压暗渐变整段停用 */
static void applyDimGradient(id_t mask, double W, double H) {
    /* 2026-12-27用户定:弹窗/面板底一律照「+」功能面板——背后整片磨砂,
       再压一层很轻的暗,不再透明浮在内容上。tag 复用,重开不叠层。 */
    if (!mask) return;
    id_t old = mLong(mask, "viewWithTag:", 987010L);
    if (old) { vR(old, "setFrame:", RECT(0, 0, W, H)); return; }
    id_t effCls = K("UIBlurEffect");
    id_t vcCls = K("UIVisualEffectView");
    if (!effCls || !vcCls) return;
    id_t (^mkEff)(long) = ^id_t(long st) {
        return ((id_t(*)(id_t, SEL_T, long))objc_msgSend)(effCls, S("effectWithStyle:"), st);
    };
    id_t eff = mkEff(6);     /* SystemMaterial */
    if (!eff) eff = mkEff(1); /* Light */
    if (!eff) return;
    id_t bv = m0(vcCls, "alloc");
    bv = bv ? m1(bv, "initWithEffect:", eff) : NULL;
    if (!bv) return;
    v1Long(bv, "setTag:", 987010L);
    vR(bv, "setFrame:", RECT(0, 0, W, H));
    v1Long(bv, "setAutoresizingMask:", 18);
    vBool(bv, "setUserInteractionEnabled:", 0);
    v1(mask, "addSubview:", bv);
    id_t dim = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1Long(dim, "setTag:", 987013L); /* fadeMaskOut认卡时排除dim本体(987010是模糊层) */
    v1(dim, "setBackgroundColor:", rgbd(0.05, 0.07, 0.11, 0.10));
    v1Long(dim, "setAutoresizingMask:", 18);
    vBool(dim, "setUserInteractionEnabled:", 0);
    v1(mask, "addSubview:", dim);
}

static void roundView(id_t v, double radius) {
    id_t layer = v ? m0(v, "layer") : NULL;
    if (!layer) return;
    /* 2.7定版圆角封顶:非胶囊(radius<min(w,h)/2-0.5)一律封顶20,
       调用方散写大圆角(28/32)不再顶出巨型圆角卡;真胶囊保持高/2。
       frame未定(w/h=0)按非胶囊封顶,胶囊宿主须先定frame再roundView。 */
    if (radius > 20.0) {
        CGRect_t rf = frameOf(v);
        double mn = rf.size.w < rf.size.h ? rf.size.w : rf.size.h;
        if (!(mn > 0 && radius >= mn / 2.0 - 0.5)) radius = 20.0;
    }
    mD(layer, "setCornerRadius:", radius);
    if (respondsTo(layer, "setCornerCurve:")) v1(layer, "setCornerCurve:", ns("continuous"));
    vBool(layer, "setMasksToBounds:", 0);   /* 不裁子视图，否则阴影没了 */
}

static void addShadow(id_t v, double opacity, double radius, double dy) {
    id_t layer = v ? m0(v, "layer") : NULL;
    if (!layer) return;
    vFloat(layer, "setShadowOpacity:", (float)(opacity * 0.15)); /* beta1阴影收干净:全站柔化,不压灰带 */
    mD(layer, "setShadowRadius:", radius);
    vSize(layer, "setShadowOffset:", (CGSize_t){0, dy});
    /* 悬浮无黑底:阴影用柔蓝灰托起卡片,不再纯黑影子压出黑边 */
    v1(layer, "setShadowColor:", m0(rgbd(0.20, 0.32, 0.55, 1.0), "CGColor"));
    vBool(layer, "setMasksToBounds:", 0);
    /* 阴影走胶囊/圆角路径,不再是矩形影子盖住玻璃折射边缘 */
    { CGRect_t f = frameOf(v);
      if (f.size.w > 0 && f.size.h > 0 && respondsTo(layer, "setShadowPath:")) {
          double cr = mDouble(layer, "cornerRadius");
          if (cr <= 0 || cr > f.size.h / 2.0) cr = f.size.h / 2.0;
          id_t bp = mRectD(K("UIBezierPath"), "bezierPathWithRoundedRect:cornerRadius:",
                           RECT(0, 0, f.size.w, f.size.h), cr);
          if (bp && respondsTo(bp, "CGPath")) v1(layer, "setShadowPath:", m0(bp, "CGPath"));
      } }
}

/* 实心/浅色圆角按钮 */
static id_t makeFilledButton(const char *title, CGRect_t r, id_t bg, id_t fg, double fontSize) {
    /* 按钮统一(2026-12-26 03:07用户定):全部界面动作按钮(高34-48)
       统一高CE_BTN_H居中、字号CE_BTN_FS、圆角高/2胶囊、液态玻璃
       同配置同色系;行卡(>48)/小胶囊(<34)/❌✅字号保留原样不挤布局 */
    if (r.size.h >= 34.0 && r.size.h <= 48.0) {
        r.origin.y += (r.size.h - CE_BTN_H) / 2.0;
        r.size.h = CE_BTN_H;
        if (fontSize >= 12.0 && fontSize <= 16.0 &&
            !(title && (strcmp(title, "❌") == 0 || strcmp(title, "✅") == 0)))
            fontSize = CE_BTN_FS;
    }
    id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
    mCN(b, "setTitle:forState:", ns(title), 0);
    vR(b, "setFrame:", r);
    /* 2.5视频皮按钮:主按钮彩色胶囊白字,次按钮浅灰底墨字,危险浅红底红字;
       废弃2.3蓝胶囊/蓝字次按钮旧皮。 */
    const double *bc = NULL, *fc = NULL;
    if (bg) bg = ceResolved(bg);   /* theme.dark 动态色解析后判角色 */
    if (fg) fg = ceResolved(fg);
    if (bg && respondsTo(bg, "CGColor")) bc = CGColorGetComponents(m0(bg, "CGColor"));
    if (fg && respondsTo(fg, "CGColor")) fc = CGColorGetComponents(m0(fg, "CGColor"));
    int fgWhite = (fc && fc[0] > 0.9 && fc[1] > 0.9 && fc[2] > 0.9);
    /* theme.settings 危险红只认ceRed两值,玫瑰/珊瑚主题字不误判危险 */
    int fgRed = (fc && ((fabs(fc[0]-0.902)<0.03 && fabs(fc[1]-0.400)<0.03 && fabs(fc[2]-0.400)<0.03) ||
                        (fabs(fc[0]-0.980)<0.03 && fabs(fc[1]-0.460)<0.03 && fabs(fc[2]-0.460)<0.03)));
    int bgSolid = 0;
    if (bc) {
        double mx = bc[0], mn = bc[0];
        if (bc[1] > mx) mx = bc[1]; if (bc[2] > mx) mx = bc[2];
        if (bc[1] < mn) mn = bc[1]; if (bc[2] < mn) mn = bc[2];
        bgSolid = (mx - mn > 0.25 && CGColorGetAlpha(m0(bg, "CGColor")) > 0.9);
        /* theme.settings 石墨灰低饱和也算实心:底色命中当前主题色族即prominent */
        if (!bgSolid && CGColorGetAlpha(m0(bg, "CGColor")) > 0.9) {
            int ti = ceThemeColorIdx();
            const double *fam[3] = {g_cePaletteSolid[ti], g_cePaletteLight[ti], g_cePaletteDark[ti]};
            for (int i = 0; i < 3; i++)
                if (fabs(bc[0]-fam[i][0])<0.02 && fabs(bc[1]-fam[i][1])<0.02 &&
                    fabs(bc[2]-fam[i][2])<0.02) bgSolid = 1;
        }
    }
    id_t titleCol;
    int prominent = (fgWhite && bgSolid);
    if (prominent) titleCol = ceWhite();
    else if (fgRed) titleCol = ceRed();
    else if (fc && (fc[2]-fc[0] > 0.08 || fc[0]-fc[1] > 0.08 || fc[1]-fc[0] > 0.08))
        titleCol = ceAccent();   /* theme.pack 调用方给了彩色字=跟随主题色,不再吞成墨字 */
    else titleCol = ceInk();   /* 中性次按钮墨字 */
    /* 全局统一(2026-12-25 用户定):主按钮深蓝实心+白字,以图标包主按钮
       为准,色值只走 CE_PRIMARY_* 令牌(cePrimaryBlue);prominentGlass
       系统玻璃染深蓝保留折射/按压形变,不可用回退自组玻璃同色。 */
    /* beta1按钮标准(用户22:15):以聊天页顶部状态按钮为准,不加任何底色,
       跟随系统液态玻璃;主钮靠主题色粗字区分,不再prominent染色底。 */
    if (prominent) titleCol = ceAccent();
    if (!glassBtnConfig(b, title, fontSize, prominent ? 0.38 : 0.30, 0, titleCol, titleCol)) {
        applyGlass(b, r.size.h / 2.0, NULL, 0.10, 1, ceCard());
    }
    mCN(b, "setTitleColor:forState:", titleCol, 0);
    if (prominent) mCN(b, "setTitleColor:forState:", titleCol, 1); /* 按压不压暗,同区服 */
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) { v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fontSize, 0.26));
        /* 文字截断兜底(2026-12-26评审):布局加权为主,装不下微缩不省略 */
        vBool(lbl, "setAdjustsFontSizeToFitWidth:", 1);
        mD(lbl, "setMinimumScaleFactor:", 0.85);   /* ai.db101 CGFloat走double通道,旧版传NSNumber指针 */ }
    roundView(b, frameOf(b).size.h / 2.0);
    if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
        vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doTapDown:"), 1UL);
    return b;
}

static id_t tinted(id_t color, double alpha) {
    if (!color) return NULL;
    /* theme.dark:动态色改 alpha 必须保 provider,否则切主题冻结在建时色 */
    id_t cls = K("UIColor");
    if (cls && respondsTo(cls, "colorWithDynamicProvider:") &&
        respondsTo(color, "resolvedColorWithTraitCollection:")) {
        id_t base = color; v0(base, "retain");
        id_t (^prov)(id_t) = ^id_t(id_t tc) {
            id_t r = m1(base, "resolvedColorWithTraitCollection:", tc);
            return mD(r ? r : base, "colorWithAlphaComponent:", alpha);
        };
        id_t c = ((id_t (*)(id_t, SEL_T, void *))objc_msgSend)(
            cls, S("colorWithDynamicProvider:"), (void *)prov);
        if (c) {
            /* 真机闪退修:block捕获id_t(struct指针typedef)不自动retain,
               base靠关联对象持有到动态色c上(c释放时才放base),
               再release平衡手动retain;旧写法release后base被释放复用,
               provider绘制时resolvedColorWithTraitCollection:必崩 */
            static char kTintedBase;
            objc_setAssociatedObject(c, &kTintedBase, base, 1);
            v0(base, "release");
            return c;
        }
        v0(base, "release");   /* c为NULL走fallback,手动retain照旧平衡 */
    }
    return mD(color, "colorWithAlphaComponent:", alpha);
}

/* ---------- 2.5视频皮按钮角色 ----------
   Primary   主操作：彩色胶囊 + 白字（CE_PRIMARY_*）
   Secondary 次操作：浅蓝灰底 + 墨字
   Outline   信息/取消：白底 + 墨字
   Ghost     关闭/轻入口：浅灰底 + 墨字
   Danger    危险：浅红底 + 红字
*/
/* beta1按钮种类标记:1主钮2次钮3危险。按压反馈按种类恢复,
   不再靠tag猜(全App主钮tag各异,猜错会把主钮刷成次钮底色)。 */
static char kFootBtnKind;
static void footMarkBtn(id_t b, long kind) {
    if (b) objc_setAssociatedObject(b, &kFootBtnKind, numd((double)kind), 1);
}
static id_t btnRefPrimary(const char *title, CGRect_t r, double fs);
static id_t btnPrimary(const char *title, CGRect_t r, double fs) {
    /* beta1全液态:主按钮统一主题染色玻璃(跟随主题色),不再实心蓝块 */
    return btnRefPrimary(title, r, fs);
}
/* 查询页主按钮(beta1评审定版):只此一钮主题色染色玻璃(prominentGlass),
   与其他页面主按钮同口径,跟随主题色/系统玻璃强度;不缩高,触控44/48原样。
   beta1真机修:染色走 ceAccent 半透(默认经典蓝,石墨主题为蓝灰),不再
   实心深灰黑块;边缘高光描边让玻璃在浅底上立得住。回退同半透不实心。 */
static id_t btnRefPrimary(const char *title, CGRect_t r, double fs) {
    id_t b = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(b, "setFrame:", r);
    /* beta1按钮标准:无底色系统液态玻璃,主钮主题色粗字 */
    if (!glassBtnConfig(b, title, fs, 0.38, 0, ceAccent(), ceAccent())) {
        applyGlass(b, r.size.h / 2.0, NULL, 0.0, 1, ceCard());
        v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        mCN(b, "setTitle:forState:", ns(title), 0);
        mCN(b, "setTitle:forState:", ns(title), 1);
        mCN(b, "setTitleColor:forState:", ceAccent(), 0);
        mCN(b, "setTitleColor:forState:", ceAccent(), 1);
    }
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) { v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.34));
               vBool(lbl, "setAdjustsFontSizeToFitWidth:", 1);
               if (respondsTo(lbl, "setMinimumScaleFactor:"))
                   mD(lbl, "setMinimumScaleFactor:", 0.8); }
    if (title && respondsTo(b, "setAccessibilityLabel:"))
        v1(b, "setAccessibilityLabel:", ns(title));
    footMarkBtn(b, 1);   /* beta1主钮标记:按压只动alpha,不刷底色 */
    /* beta1:主钮与次钮同走工具条按压反馈(染色加深+缩放,松手恢复) */
    if (g_actionTarget && respondsTo(g_actionTarget, "doFootPressDown:")) {
        vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doFootPressDown:"), 1UL);
        vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doFootPressUp:"), 64UL | 128UL | 256UL);
    } else if (g_actionTarget && respondsTo(g_actionTarget, "doTapDown:"))
        vTarget(b, "addTarget:action:forControlEvents:", g_actionTarget, S("doTapDown:"), 1UL);
    return b;
}
/* 图标包主按钮:全局统一后与 btnPrimary 同款深蓝实心,保留入口名。 */
static id_t btnSecondary(const char *title, CGRect_t r, double fs) {
    id_t b = makeFilledButton(title, r, ceControlBg(), ceAccent(), fs) /* theme.pack 次按钮字跟随主题色,无底色玻璃 */;
    roundView(b, frameOf(b).size.h / 2.0);
    return b;
}
static id_t btnOutline(const char *title, CGRect_t r, double fs) {
    id_t b = makeFilledButton(title, r, ceCard(), ceAccent(), fs); /* theme.pack 轮廓钮字跟随主题色 */
    roundView(b, frameOf(b).size.h / 2.0);   /* 5.1 不要描边 */
    return b;
}
static id_t btnGhost(const char *title, CGRect_t r, double fs) {
    /* build401 关闭钮统一灰色小×/确认主题✓,全界面不再红❌绿✅emoji */
    id_t fg401 = ceAccent();
    if (title && !strcmp(title, "❌")) { title = "✕"; fg401 = ceMuted(); fs = 14; }
    else if (title && !strcmp(title, "✅")) { title = "✓"; fs = 16; }
    id_t b = makeFilledButton(title, r, ceControlBg(), fg401, fs) /* theme.pack ghost字跟随主题色,无底色玻璃 */;
    double rr = frameOf(b).size.h / 2.0;  /* 按钮统一:圆角恒高/2同其他角色 */
    roundView(b, rr);
    return b;
}
static id_t btnDanger(const char *title, CGRect_t r, double fs) {
    id_t b = makeFilledButton(title, r, tinted(ceRed(), 0.10), ceRed(), fs);
    roundView(b, frameOf(b).size.h / 2.0);
    return b;
}
/* SF Symbol 图标(仿真 Muse 底部图标 dock/输入栏/附件抽屉):带字重配置,取不到回退纯图标 */
static id_t sfSymbol(const char *name, double pt) {
    if (!name || !name[0]) return NULL;
    id_t imgCls = K("UIImage");
    if (!imgCls) return NULL;
    id_t cfgCls = K("UIImageSymbolConfiguration");
    if (cfgCls && respondsTo(cfgCls, "configurationWithPointSize:weight:") &&
        respondsTo(imgCls, "systemImageNamed:withConfiguration:")) {
        id_t cfg = ((id_t (*)(id_t, SEL_T, double, long))objc_msgSend)(
            cfgCls, S("configurationWithPointSize:weight:"), pt, 4L); /* build272 玻璃符号控件:符号regular细一档配整体瘦 */
        if (cfg) {
            id_t im = ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                imgCls, S("systemImageNamed:withConfiguration:"), ns(name), cfg);
            if (im) return im;
        }
    }
    return respondsTo(imgCls, "systemImageNamed:")
        ? m1(imgCls, "systemImageNamed:", ns(name)) : NULL;
}
static void btnSetSymbol(id_t b, const char *sym, double pt, id_t tint) {
    if (!b || !respondsTo(b, "setImage:forState:")) return;
    id_t im = sym ? sfSymbol(sym, pt) : NULL;
    /* stx.iconcolor:玻璃按钮走 UIButtonConfiguration,只 setImage 旧通道
       图标不吃 baseForegroundColor/tint,真机黑粗图标+蓝字廉价割裂。
       图标写进 configuration 并同设前景色,图标文字恒同色;旧通道兜底。 */
    id_t cfg = respondsTo(b, "configuration") ? m0(b, "configuration") : NULL;
    if (cfg && respondsTo(cfg, "copy") && respondsTo(cfg, "setImage:")) {
        id_t nc = m0(cfg, "copy");
        if (nc) {
            v1(nc, "setImage:", im);
            if (respondsTo(nc, "setImagePadding:"))
                mD(nc, "setImagePadding:", im ? 6.0 : 0.0);
            if (tint && respondsTo(nc, "setBaseForegroundColor:"))
                v1(nc, "setBaseForegroundColor:", tint);
            v1(b, "setConfiguration:", nc);
            v0(nc, "release");
        }
    }
    mCN(b, "setImage:forState:", im, 0);
    if (tint) {
        v1(b, "setTintColor:", tint);
        id_t iv = respondsTo(b, "imageView") ? m0(b, "imageView") : NULL;
        if (iv) v1(iv, "setTintColor:", tint);
    }
}
static id_t btnTeal(const char *title, CGRect_t r, double fs) {
    /* 颜色整合：青按钮改淡蓝玻璃+蓝字，与主按钮同色系分主次 */
    id_t b = makeFilledButton(title, r, ceTint(), ceAccent(), fs);
    roundView(b, frameOf(b).size.h / 2.0);
    /* 悬浮按钮无黑边阴影 */
    id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
    if (lbl) v1(lbl, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.34));
    return b;
}

/* ==================== 动效：渐变呼吸背景 + 入场过渡 ==================== */

static id_t rgbd(double r, double g, double b, double a) {
    return ((id_t(*)(id_t, SEL_T, double, double, double, double))objc_msgSend)(
        K("UIColor"), S("colorWithRed:green:blue:alpha:"), r, g, b, a);
}

/* ---------- 语义色板已迁 01b-theme(theme.dark 动态色,浅值=2.5视频皮) ---------- */
   /* 2.3 浅灰蓝描边 */

   /* 绿 #3FAE7C */
   /* 2.3 青蓝 */
  /* 玻璃半透明白 */
 /* 玻璃亮边 */


/* 查询中遮罩：盖住结果列表区，结果回来后自动关闭 */
static void showLoading(void) {
    if (!g_homeCard) return;
    double mw = g_homeCardW > 0 ? g_homeCardW : 300.0;
    double mh = g_homeListH > 0 ? g_homeListH : 200.0;
    if (!g_loadingMask) {
        g_loadingMask = initFrame(C("UIView"), RECT(0, g_homeListTop, mw, mh));
        if (g_loadingMask) v0(g_loadingMask, "retain");   /* 跨remove复用,全局自持防野指针 */
        v1(g_loadingMask, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* 2.4 不整块白洗, 只留玻璃胶囊 */

        double cw = 216.0, ch = 52.0;
        double cx = (mw - cw) / 2.0, cy = (mh - ch) / 2.0;
        id_t cap = initFrame(C("UIView"), RECT(cx, cy, cw, ch));
        applyGlass(cap, 26.0, ceCard(), 0.10, 0, ceCard());   /* 常规白玻璃,不跟clear透玻璃 */
        roundView(cap, 26.0);
        id_t l = cap ? m0(cap, "layer") : NULL;
        if (l) mD(l, "setBorderWidth:", 0.0);
        id_t lab = initFrame(C("UILabel"), RECT(0, 0, cw, ch));
        v1(lab, "setText:", ns("查询中，请等待…"));
        v1(lab, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 15.0, 0.26));
        v1(lab, "setTextColor:", ceInk());
        v1Long(lab, "setTextAlignment:", 1);
        v1(cap, "addSubview:", lab);
        v1(g_loadingMask, "addSubview:", cap);
    } else {
        vR(g_loadingMask, "setFrame:", RECT(0, g_homeListTop, mw, mh));
    }
    if (K("NSObject")) ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
        K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
        g_loadingMask, S("removeFromSuperview"), NULL);
    { id_t l = m0(g_loadingMask, "layer");
      if (l) { if (respondsTo(l, "removeAllAnimations")) v0(l, "removeAllAnimations");
               vFloat(l, "setOpacity:", 1.0f); } }
    v1(g_homeCard, "addSubview:", g_loadingMask);
    fadeMaskIn(g_loadingMask);
    /* 立刻让遮罩画出来，再进查询等待 */
    id_t until = mD(K("NSDate"), "dateWithTimeIntervalSinceNow:", 0.0);
    v1(m0(K("NSRunLoop"), "currentRunLoop"), "runUntilDate:", until);
}

static void hideLoading(void) {
    /* 3.4 查询胶囊淡出退场，不再硬移除闪一下；模型层定格 0 防回弹，
       showLoading 复用时先取消待移除并恢复 opacity */
    if (!g_loadingMask) return;
    id_t l = m0(g_loadingMask, "layer");
    if (l) {
        vFloat(l, "setOpacity:", 0.0f);
        if (respondsTo(l, "addAnimation:forKey:")) {
            id_t op = basicAnim("opacity", numd(1.0), numd(0.0), CE_TOOL_CLOSE, 0.0, 0, 0);
            if (op) m2(l, "addAnimation:forKey:", op, ns("load.out"));
        }
    }
    if (respondsTo(g_loadingMask, "performSelector:withObject:afterDelay:inModes:")) {
        id_t modes[1]; modes[0] = ns("kCFRunLoopCommonModes");
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double, id_t))objc_msgSend)(
            g_loadingMask, S("performSelector:withObject:afterDelay:inModes:"),
            S("removeFromSuperview"), NULL, CE_TOOL_CLOSE + 0.02, arrOf(modes, 1));
    } else v0(g_loadingMask, "removeFromSuperview");
}

/* App 包内的图片资源（背景波点 / 联系图标） */
static id_t bundleImage(const char *name, const char *ext) {
    id_t b = K("NSBundle") ? m0(K("NSBundle"), "mainBundle") : NULL;
    if (!b || !respondsTo(b, "pathForResource:ofType:")) return NULL;
    id_t p = mOO(b, "pathForResource:ofType:", ns(name), ns(ext));
    if (!p) return NULL;
    return m1(K("UIImage"), "imageWithContentsOfFile:", p);
}

static long longTag(id_t o) {
    if (!o) return 0;
    return ((long(*)(id_t, SEL_T))objc_msgSend)(o, S("tag"));
}

/* 打开外部链接（QQ scheme / 网页） */
static void openURLString(const char *urlStr) {
    if (!urlStr || !urlStr[0]) return;
    id_t app = K("UIApplication") ? m0(K("UIApplication"), "sharedApplication") : NULL;
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlStr));
    if (!app || !url) return;
    /* P4:iOS26 只走 openURL:options:completionHandler:,删旧式 openURL: 回退 */
    id_t opts = m0(K("NSDictionary"), "dictionary");
    ((void(*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
        app, S("openURL:options:completionHandler:"), url, opts, NULL);
}

/* 联系弹窗长按复制后抑制紧随其后的点按跳转（防长按松手误触发打开） */
static double g_contactSuppressUntil = 0;
/* 页脚三个联系入口：101 = QQ 好友，102 = 酷安主页，103 = QQ 群 */
static void onContact(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (now < g_contactSuppressUntil) return;
    long tg = longTag(sender);
    traceNum("STEP contact.tap=", (int)tg);
    if (tg == 101) {
        openURLString("mqq://im/chat?chat_type=wpa&uin=530968131&version=1&src_type=web");
        logSet("正在打开 QQ 加好友…没反应说明没装 QQ");
    } else if (tg == 102) {
        openURLString("https://www.coolapk.com/u/1783899");
        logSet("正在打开酷安主页 coolapk.com/u/1783899");
    } else if (tg == 103) {
        openURLString("mqqapi://card/show_pslcard?src_type=internal&version=1&uin=928618498&card_type=group&source=qrcode");
        logSet("正在打开 QQ 群 928618498…没反应说明没装 QQ");
    }
}


static CGRect_t frameOf(id_t o) {
    if (!o) { CGRect_t z = {{0,0},{0,0}}; return z; }
    return ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(o, S("frame"));
}

/* 灵动岛遮挡修复(截图90D51854):旧版 Muse 头部 titleY 写死 48,头像环顶
   44 正压在灵动岛底边(岛底约48)被遮一截。改按真实安全区定位:
   灵动岛机型 safeTop 约59,标题下移到 safeTop+8,环顶距岛底约15pt;
   刘海/无刘海机型不低于旧值,布局不回退。 */
static double ceSafeTop(void) {
    id_t views[2] = { g_mainWindow, g_rootView };
    for (int i = 0; i < 2; i++) {
        id_t v = views[i];
        if (v && respondsTo(v, "safeAreaInsets")) {
            UIEdgeInsets_t ins = ((UIEdgeInsets_t(*)(id_t, SEL_T))objc_msgSend)(
                v, S("safeAreaInsets"));
            if (ins.top > 0) return ins.top;
        }
    }
    return 0;
}
static double ceHeaderTitleY(double H) {
    double base = H < 740.0 ? 38.0 : 48.0;
    double safe = ceSafeTop();
    double y = safe > 0 ? safe + 8.0 : base;
    return y < base ? base : y;
}
/* build335 通用列表卡顶:机型/安全区自适应,列表卡与展开卡共用
   同一公式保同心外扩8;常规166/紧凑150,安全区大时下移不压页头 */
static double ceGenListTop(double H) {
    double base = H < 740.0 ? 150.0 : 166.0;
    double safe = ceSafeTop();
    double y = safe > 0 ? safe + 88.0 : base;
    return y < base ? base : y;
}
/* 截图标记:系统截图通知在截图完成后才发,事后加标记进不了那张图;
   唯一能进系统截图的办法是岛位常驻标记。按 iPhone 17 Pro Max 适配:
   屏幕 440x956pt,灵动岛 126x37pt,顶部 y=11,居中 x=157,岛底 y=48,
   安全区顶 62pt。标记透明背景无黑底,比岛略小(118x32)同心放置,
   刚好被真机灵动岛硬件遮挡不露边,截图里完整显示图标+IDIconStudio;
   不认触摸,无岛机型不显示。 */
static id_t g_islandBadge;
static void ceIslandBadgeSync(void) {
    if (!g_rootView) return;
    double safe = ceSafeTop();
    if (safe < 50.0) {
        if (g_islandBadge) vBool(g_islandBadge, "setHidden:", 1);
        return;
    }
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    int is17PM = (W >= 439.0 && W <= 441.0 && H >= 955.0 && H <= 957.0);
    double bw = 118.0, bh = 32.0;   /* 比17PM灵动岛126x37略小,刚好被遮挡不露边 */
    double bx = (W - bw) / 2.0, by = 13.5;   /* 与岛同心:17PM岛x=157,y=11,标记x=161,y=13.5 */
    if (!g_islandBadge) {
        id_t badge = initFrame(C("UIView"), RECT(bx, by, bw, bh));
        if (!badge) return;
        v1(badge, "setBackgroundColor:", rgbd(0.0, 0.0, 0.0, 0.0));   /* 透明背景,不要黑色底 */
        vBool(badge, "setOpaque:", 0);
        vBool(badge, "setClipsToBounds:", 1);
        vBool(badge, "setUserInteractionEnabled:", 0);
        v1(badge, "setAccessibilityLabel:", ns("IDIconStudio"));
        id_t iv = initFrame(C("UIImageView"), RECT(12, 7, 18, 18));   /* 118宽内:图标18+间隙4+名字约74,整体居中 */
        id_t icon = bundleImage("AppIcon60x60@3x", "png");
        if (!icon) icon = bundleImage("AppIcon60x60@2x", "png");
        if (icon) v1(iv, "setImage:", icon);
        v1Long(iv, "setContentMode:", 2);   /* aspectFill */
        roundView(iv, 5.0);
        vBool(iv, "setClipsToBounds:", 1);
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(badge, "addSubview:", iv);
        id_t lab = initFrame(C("UILabel"), RECT(34, 0, 74, bh));
        v1(lab, "setText:", ns("IDIconStudio"));
        v1(lab, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 11.0, 0.34));
        v1(lab, "setTextColor:", ceInk());   /* 透明底上深字,截图里看得清 */
        v1(lab, "setShadowColor:", ceDynA(1,1,1,0.85, 0,0,0,0.85));   /* theme.dark */
        vSize(lab, "setShadowOffset:", (CGSize_t){0, 0.5});
        vBool(lab, "setAdjustsFontSizeToFitWidth:", 1);
        mD(lab, "setMinimumScaleFactor:", 0.85);
        v1Long(lab, "setNumberOfLines:", 1);
        vBool(lab, "setUserInteractionEnabled:", 0);
        v1(badge, "addSubview:", lab);
        v1(g_rootView, "addSubview:", badge);
        v0(badge, "retain");
        g_islandBadge = badge;
        appLog("灵动岛截图标记: 已挂载 透明刚好遮挡 17PM=%d screen=%.0fx%.0f badge=%.0f,%.0f %.0fx%.0f safeTop=%.0f",
               is17PM, W, H, bx, by, bw, bh, safe);
    }
    if (m0(g_islandBadge,"superview") != g_rootView)
        v1(g_rootView, "addSubview:", g_islandBadge); /* build387 软重启重挂新root */
    vR(g_islandBadge, "setFrame:", RECT(bx, by, bw, bh));
    vBool(g_islandBadge, "setHidden:", 0);
    v1(g_rootView, "bringSubviewToFront:", g_islandBadge);
}

static id_t valPoint(CGPoint_t p) { return ((id_t(*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(K("NSValue"), S("valueWithCGPoint:"), p); }
static id_t valSize(CGSize_t s) { return ((id_t(*)(id_t, SEL_T, CGSize_t))objc_msgSend)(K("NSValue"), S("valueWithCGSize:"), s); }

/* DawnUI 弹簧:CASpringAnimation 合成器驱动不占主线程,连点改向
   速度连续不跳变;阻尼比 0.68 与网页 --dawn-spring 过冲同档,
   k=180,m=1,c=2*0.68*sqrt(180)=18.25,沉降约0.44s 同网页
   sheet/drawer 0.42~0.45。建不出回退 basicAnim。 */
static void ceAnim120(id_t a);
static double ceAnimBeginTime(double delay);
static id_t ceSpringAnim(const char *keyPath, id_t from, id_t to) {
    if (UIAccessibilityIsReduceMotionEnabled()) return NULL; /* 减弱动态:回退 basicAnim 短淡,空间弹簧降档 */
    id_t cls = K("CASpringAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:")) return NULL;
    id_t a = m1(cls, "animationWithKeyPath:", ns(keyPath));
    if (!a) return NULL;
    ceAnim120(a);
    v1(a, "setFromValue:", from);
    v1(a, "setToValue:", to);
    if (respondsTo(a, "setMass:")) mD(a, "setMass:", 1.0);
    if (respondsTo(a, "setStiffness:")) mD(a, "setStiffness:", 180.0);
    if (respondsTo(a, "setDamping:")) mD(a, "setDamping:", 18.25);   /* DawnUI 阻尼比0.68 */
    if (respondsTo(a, "setInitialVelocity:")) mD(a, "setInitialVelocity:", 0.0);
    double settle = respondsTo(a, "settlingDuration") ? mDouble(a, "settlingDuration") : 0.0;
    mD(a, "setDuration:", settle > 0.05 ? settle : CE_TOOL_CLOSE);
    mD(a, "setBeginTime:", ceAnimBeginTime(0.0));
    v1(a, "setFillMode:", ns("backwards"));
    return a;
}

/* 视图 frame 补间：position + bounds.size 一起过渡，模型层落到终态防回弹 */
static void animFrameEase(id_t v, CGRect_t to, double dur, int opening) {
    if (!v) return;
    CGRect_t from = frameOf(v);
    id_t layer = m0(v, "layer");
    /* 连点跟随:从当前呈现位置起滑,不从模型终态跳起(底色块跟不上点击根因之一) */
    { id_t pres = layer && respondsTo(layer, "presentationLayer") ? m0(layer, "presentationLayer") : NULL;
      if (pres && respondsTo(pres, "position") && respondsTo(pres, "bounds")) {
          CGPoint_t pp = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(pres, S("position"));
          CGRect_t pb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(pres, S("bounds"));
          if (pb.size.w > 0 && pb.size.h > 0)
              from = RECT(pp.x - pb.size.w / 2.0, pp.y - pb.size.h / 2.0, pb.size.w, pb.size.h);
      } }
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) { vR(v, "setFrame:", to); return; }
    CGPoint_t fp = {from.origin.x + from.size.w / 2.0, from.origin.y + from.size.h / 2.0};
    CGPoint_t tp = {to.origin.x + to.size.w / 2.0, to.origin.y + to.size.h / 2.0};
    (void)dur; (void)opening;   /* 弹簧自带沉降时长,opening 曲线口径由临界阻尼保证 */
    id_t pa = ceSpringAnim("position", valPoint(fp), valPoint(tp));
    if (!pa) pa = basicAnim("position", valPoint(fp), valPoint(tp), CE_TOOL_CLOSE, 0, 0, 0);
    keepAnim(pa); if (pa) m2(layer, "addAnimation:forKey:", pa, ns("af.pos"));
    /* ai.quickdraglag 尺寸不变不建bounds弹簧:补位恒同尺寸,少一条
       120帧动画且玻璃不走尺寸动画路径(2.5聊天底层搬入) */
    if (fabs(from.size.w - to.size.w) <= 0.5 && fabs(from.size.h - to.size.h) <= 0.5) {
        /* ai.quickdraglag 跳过bounds弹簧须摘旧af.bnd:presentation路过
           新目标时旧动画续飞旧目标,结束snap几十pt */
        if (respondsTo(layer, "removeAnimationForKey:"))
            v1(layer, "removeAnimationForKey:", ns("af.bnd"));
    } else {
        CGSize_t fsz = {from.size.w, from.size.h}, tsz = {to.size.w, to.size.h};
        id_t sa = ceSpringAnim("bounds.size", valSize(fsz), valSize(tsz));
        if (!sa) sa = basicAnim("bounds.size", valSize(fsz), valSize(tsz), CE_TOOL_CLOSE, 0, 0, 0);
        keepAnim(sa); if (sa) m2(layer, "addAnimation:forKey:", sa, ns("af.bnd"));
    }
    vR(v, "setFrame:", to);
}
/* 1pt 淡蓝描边：白卡片在白底上也能立起来 */
/* 搜索/输入框抄消息框液态(2026-12-26 02:44用户定:图标搜索框架
   和消息发送框一样,直接抄消息框液态效果;所有搜索/输入框统一):
   同 g_dbInputBar 参数 applyGlass(白玻璃 ceWhite,overlay 0.10,
   非交互),单行框全圆角胶囊(半径=高/2,同消息框28/58),多行
   框半径20。旧版 overlay 0.38 发白发平、无液态感,删投影描边。 */
static void glassField(id_t f, double radius) {
    if (!f) return;
    double h = frameOf(f).size.h;
    double r = (h > 0 && h <= 50.0) ? h / 2.0 : 20.0;
    (void)radius;
    applyGlass(f, r, ceCard(), 0.10, 0, ceCard());
    roundView(f, r);
    id_t l = respondsTo(f, "layer") ? m0(f, "layer") : NULL;
    if (l) {
        mD(l, "setBorderWidth:", 0.0);   /* 无手动白边,只留系统玻璃高光 */
        vFloat(l, "setShadowOpacity:", 0.0f);   /* 同消息框无投影 */
    }
}

/* 白卡片：大圆角 + 淡蓝描边 + 柔和投影 */

static void vFloat(id_t o, const char *s, float a) {
    ((void(*)(id_t, SEL_T, float))objc_msgSend)(o, S(s), a);
}
static void vPoint(id_t o, const char *s, CGPoint_t pt) {
    if (!o || !respondsTo(o, s)) return;   /* 同vSize:滚动专有选择器误发不崩 */
    ((void(*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(o, S(s), pt);
}
static id_t numd(double v) { return mD(K("NSNumber"), "numberWithDouble:", v); }
static id_t arrOf(id_t *objs, unsigned long n) {
    id_t tmp[64]; unsigned long m=0; /* build387 过滤nil防arrayWithObjects抛异常 */
    if (!objs) return m0(K("NSArray"),"array");
    for (unsigned long i=0;i<n && m<64;i++) if (objs[i]) tmp[m++]=objs[i];
    return mCN(K("NSArray"), "arrayWithObjects:count:", (id_t)(void *)tmp, m);
}
static double caNow(void) {
    double t = CACurrentMediaTime();
    if (!(t > 0.0) || t != t) return 0.0;
    return t;
}

/* 全程120帧稳:Info.plist 已 CADisableMinimumFrameDurationOnPhone 解锁
   ProMotion,这里给每条 CA 动画钉 preferredFrameRateRange=120/120/120,
   系统不再把动画降到 60/80 档;60Hz 机型自动钳制。动画品质提升。 */
typedef struct { float minimum, maximum, preferred; } CeFrameRateRange;
static void ceAnim120(id_t a) {
    if (a && respondsTo(a, "setPreferredFrameRateRange:")) {
        CeFrameRateRange r = { 60.0f, 120.0f, 120.0f }; /* beta1批量stagger:60下限/120上限首选,跟手转场另钉 */
        ((void (*)(id_t, SEL_T, CeFrameRateRange))objc_msgSend)(
            a, S("setPreferredFrameRateRange:"), r);
    }
}
/* heat.bg:无限慢漂移动画(6~9s周期/18px)不钉120帧——ProMotion
   按30~60帧合成视觉无差,交互/转场动画120帧口径不变 */
static void ceAnimSlow(id_t a) {
    if (a && respondsTo(a, "setPreferredFrameRateRange:")) {
        CeFrameRateRange r = { 30.0f, 60.0f, 30.0f };
        ((void (*)(id_t, SEL_T, CeFrameRateRange))objc_msgSend)(
            a, S("setPreferredFrameRateRange:"), r);
    }
}
/* 同步起点:所有动画对齐到下一个 120Hz 帧边界再起步,同批动画
   (弹窗平移/缩放/圆角/遮罩)同帧开始,不因逐个创建的微秒差错相,
   也不因创建耗时让首帧已经跳过一截。delay 在对齐后叠加。 */
/* build335 展开抽搐:同批动画单起点。旧版每条 basicAnim 各自算
   下一个120Hz帧边界,创建跨边界时后建的晚一帧起步,x/y/scale/
   corner/opacity/影板/视差错相=抖。present/dismiss/fadeMaskOut
   全程 pin 一个起点(多留一帧给建动画本身),批内全部同 begin。
   展开窗 g_ceExpandUntil 供异步 reload 避让展开动画(35e tick)。 */
static double g_ceAnimBeginPin = 0.0;
static int g_ceAnimPinDepth = 0;
static double g_ceExpandUntil = 0.0;
static void ceAnimPinBegin(void) {
    if (g_ceAnimPinDepth == 0) {
        double step = 1.0 / 120.0;
        g_ceAnimBeginPin = ((double)((long long)(caNow() / step) + 2) * step);
    }
    g_ceAnimPinDepth++;
}
static void ceAnimPinEnd(void) {
    if (g_ceAnimPinDepth > 0) g_ceAnimPinDepth--;
}
static int ceExpandBusy(void) { return caNow() < g_ceExpandUntil; }
static double ceExpandRemain(void) {
    double r = g_ceExpandUntil - caNow();
    return r > 0.0 ? r : 0.0;
}
static double ceAnimBeginTime(double delay) {
    if (g_ceAnimPinDepth > 0) return g_ceAnimBeginPin + delay;
    double now = caNow();
    double step = 1.0 / 120.0;
    double base = ((double)((long long)(now / step) + 1) * step);
    return base + delay;
}
static id_t basicAnim(const char *keyPath, id_t from, id_t to, double dur, double begin,
                      int autorev, double repeat) {
    /* P0 Reduce Motion:无限呼吸/转圈/抖动/粒子流(autoreverses 或
       repeat>2)直接不建动画,留模型层静态终态;旧版把 6s 呼吸/
       0.9s 转圈一并封顶 0.12s 一周期=加速狂闪,绝不再犯。
       调用方均已判空;已在跑的旧动画由各宿主同步时摘除。 */
    if (UIAccessibilityIsReduceMotionEnabled() && (autorev || repeat > 2.0))
        return NULL;
    id_t cls = K("CABasicAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:")) return NULL;
    id_t a = m1(cls, "animationWithKeyPath:", ns(keyPath));
    if (!a) return NULL;
    ceAnim120(a);
    v1(a, "setFromValue:", from);
    v1(a, "setToValue:", to);
    if (UIAccessibilityIsReduceMotionEnabled() && dur > 0.12) dur = 0.12;   /* 减弱动态:有限动画短淡降档 */
    mD(a, "setDuration:", dur);
    mD(a, "setBeginTime:", ceAnimBeginTime(begin));
    v1(a, "setFillMode:", ns("backwards"));
    if (autorev) vBool(a, "setAutoreverses:", 1);
    if (repeat > 0) vFloat(a, "setRepeatCount:", (float)repeat);
    id_t tf = ceEaseCurve(0);
    if (tf) v1(a, "setTimingFunction:", tf);
    return a;
}


/* beta1同体形变(2026-12-26 22:46用户定):菜单/云字与×必须是同一组件
   连续变形,不换文字/换视图交叉淡化。实现:同一UIButton本体随容器
   迁移,内部三条CAShapeLayer笔画做path插值(端点同构逐点变形=
   旋转/收拢同体过渡),容器bounds/position临界阻尼弹簧圆→矩形。
   ceMorphAnim统一弹簧(ceAnim120钉120帧),Reduce Motion回退短淡降档。 */
/* 笔画端点表(44盒):kind0菜单三线,kind1云字三笔画;open=×两对角+收拢。
   每条恒3点同构,path插值不跳变。 */
/* beta1单容器展开(2026-12-26 23:00用户定):按钮与展开面是同一个
   容器,删掉第二个重叠容器。容器终态框全程固定不动,只用一层
   CAShapeLayer遮罩把可见区从按钮圆(44x44)逐渐放大到整框/收回
   成圆,内容在容器内随遮罩摊开;按钮本体钉在容器角上屏幕坐标
   恒定,只在圆内做笔画旋转形变,不做空间位置变化=不抖。遮罩
   矩形单调插值无弹簧过冲:云侧右/上边恒定不超按钮最右/最上,
   左侧左/上边恒定不超按钮最左/最上,不从屏幕外进来。 */
/* 动画结束保持终态：forwards 填充 + 不自动移除，避免动画一停视图回弹到模型层（闪一下） */
static void keepAnim(id_t a) {
    /* 闪屏修复：不再 forwards+不移除。动画终值=模型层值（入场 opacity 模型层恒为1、
       位移/缩放终值为0/1），动画完成自动移除不会回弹；残留 forwards 动画在视图
       重建/复用时会与新动画叠加造成闪现。delay 期间靠 basicAnim 的 backwards 填充。 */
    (void)a;
}


/* ===== anime.js 风格原生引擎(2026-12-26 04:36用户定:这一页用
   animate.js 来写,再出一版) =====
   不引网页库/不嵌 WebView:把 anime.js 的缓动函数与 stagger
   错峰在原生侧复刻——缓动曲线逐点采样成 CAKeyframeAnimation
   交合成器驱动(120帧钉帧同 basicAnim),主线程零逐帧计算。
   缓动口径同 anime.js 官方定义:
   easeOutExpo 快出慢收;easeOutBack 轻过冲回落(s=1.70158);
   easeOutElastic 弹性振荡衰减;easeInOutQuad;easeOutCirc。
   制作页专用:网格 stagger 网格波纹(自左上对角扩散,同
   anime.stagger(grid) 的距离错峰)、胶囊/指示 easeOutBack、
   底栏变形 easeOutExpo、入场 opacity expo + 位移 back +
   缩放 elastic 组合。anime.native */
#define CE_ANIME_EXPO 0
#define CE_ANIME_BACK 1
#define CE_ANIME_ELASTIC 2
#define CE_ANIME_QUAD 3
#define CE_ANIME_CIRC 4
/* DawnUI 采样缓动:旧 anime.js expo/back/elastic/circ 全迁
   --dawn-spring (.34,1.56,.64,1) 弹簧过冲;QUAD(退场用)迁
   --dawn-exit (.5,0,.8,.4)。二分求贝塞尔 x(u)=t 再取 y(u)。 */
static double ceDawnBezier(double t, double x1, double y1,
                           double x2, double y2) {
    double lo = 0.0, hi = 1.0, u = t;
    for (int i = 0; i < 24; i++) {
        double w = 1.0 - u;
        double x = 3.0 * w * w * u * x1 + 3.0 * w * u * u * x2 + u * u * u;
        if (x < t) lo = u; else hi = u;
        u = (lo + hi) * 0.5;
    }
    double w = 1.0 - u;
    return 3.0 * w * w * u * y1 + 3.0 * w * u * u * y2 + u * u * u;
}
static double ceAnimeEase(int kind, double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    if (kind == CE_ANIME_QUAD)      /* 退场:dawn-exit */
        return ceDawnBezier(t, 0.50, 0.0, 0.80, 0.40);
    return ceDawnBezier(t, 0.34, 1.56, 0.64, 1.0);   /* 展开:dawn-spring */
}
/* 数值补间:25 点采样缓动 -> CAKeyframeAnimation,终值=模型层值
   动画移除不回弹;delay 期间 backwards 填充同 basicAnim。 */
static id_t ceAnimeAnim(const char *keyPath, double from, double to,
                        double dur, double delay, int ease) {
    id_t cls = K("CAKeyframeAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:"))
        return basicAnim(keyPath, numd(from), numd(to), dur, delay, 0, 0);
    id_t a = m1(cls, "animationWithKeyPath:", ns(keyPath));
    if (!a) return NULL;
    ceAnim120(a);
    if (UIAccessibilityIsReduceMotionEnabled()) { if (dur > 0.12) dur = 0.12; delay = 0; }
    enum { AN_N = 25 };
    id_t vals[AN_N], times[AN_N];
    int isOpacity = !strcmp(keyPath, "opacity");
    for (int i = 0; i < AN_N; i++) {
        double t = (double)i / (double)(AN_N - 1);
        double v = from + (to - from) * ceAnimeEase(ease, t);
        if (isOpacity) { if (v < 0.0) v = 0.0; if (v > 1.0) v = 1.0; }
        if (i == AN_N - 1) v = to;
        vals[i] = numd(v); times[i] = numd(t);
    }
    v1(a, "setValues:", arrOf(vals, AN_N));
    v1(a, "setKeyTimes:", arrOf(times, AN_N));
    v1(a, "setCalculationMode:", ns("linear"));
    mD(a, "setDuration:", dur);
    mD(a, "setBeginTime:", ceAnimBeginTime(delay));
    v1(a, "setFillMode:", ns("backwards"));
    return a;
}
/* 点/尺寸补间(指示器/底栏 frame):同采样,NSValue 逐点插值 */
static id_t ceAnimeAnimPoint(const char *keyPath, CGPoint_t from, CGPoint_t to,
                             double dur, double delay, int ease) {
    id_t cls = K("CAKeyframeAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:"))
        return basicAnim(keyPath, valPoint(from), valPoint(to), dur, delay, 0, 0);
    id_t a = m1(cls, "animationWithKeyPath:", ns(keyPath));
    if (!a) return NULL;
    ceAnim120(a);
    if (UIAccessibilityIsReduceMotionEnabled()) { if (dur > 0.12) dur = 0.12; delay = 0; }
    enum { AN_N = 25 };
    id_t vals[AN_N], times[AN_N];
    for (int i = 0; i < AN_N; i++) {
        double t = (double)i / (double)(AN_N - 1);
        double e = ceAnimeEase(ease, t);
        CGPoint_t v = { from.x + (to.x - from.x) * e,
                        from.y + (to.y - from.y) * e };
        if (i == AN_N - 1) v = to;
        vals[i] = valPoint(v); times[i] = numd(t);
    }
    v1(a, "setValues:", arrOf(vals, AN_N));
    v1(a, "setKeyTimes:", arrOf(times, AN_N));
    v1(a, "setCalculationMode:", ns("linear"));
    mD(a, "setDuration:", dur);
    mD(a, "setBeginTime:", ceAnimBeginTime(delay));
    v1(a, "setFillMode:", ns("backwards"));
    return a;
}
static id_t ceAnimeAnimSize(const char *keyPath, CGSize_t from, CGSize_t to,
                            double dur, double delay, int ease) {
    id_t cls = K("CAKeyframeAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:"))
        return basicAnim(keyPath, valSize(from), valSize(to), dur, delay, 0, 0);
    id_t a = m1(cls, "animationWithKeyPath:", ns(keyPath));
    if (!a) return NULL;
    ceAnim120(a);
    if (UIAccessibilityIsReduceMotionEnabled()) { if (dur > 0.12) dur = 0.12; delay = 0; }
    enum { AN_N = 25 };
    id_t vals[AN_N], times[AN_N];
    for (int i = 0; i < AN_N; i++) {
        double t = (double)i / (double)(AN_N - 1);
        double e = ceAnimeEase(ease, t);
        CGSize_t v = { from.w + (to.w - from.w) * e,
                       from.h + (to.h - from.h) * e };
        if (i == AN_N - 1) v = to;
        vals[i] = valSize(v); times[i] = numd(t);
    }
    v1(a, "setValues:", arrOf(vals, AN_N));
    v1(a, "setKeyTimes:", arrOf(times, AN_N));
    v1(a, "setCalculationMode:", ns("linear"));
    mD(a, "setDuration:", dur);
    mD(a, "setBeginTime:", ceAnimBeginTime(delay));
    v1(a, "setFillMode:", ns("backwards"));
    return a;
}
/* anime stagger 网格错峰:delay 按格子到左上原点的对角距离
   扩散(同 anime.stagger(v,{grid:[cols,rows],from:'first'})),
   每格 22ms 封顶 0.30s,尾格不拖太久。anime.stagger */
static double animeGridDelay(int idx, int cols) {
    if (idx < 0 || cols <= 0) return 0.0;
    int r = idx / cols, c = idx % cols;
    double d = sqrt((double)(r * r + c * c)) * 0.016;
    return d > 0.18 ? 0.18 : d; /* beta1尾巴封顶0.18 */
}
/* 制作页入场(anime 组合):opacity easeOutExpo 快显,
   位移 easeOutBack 轻过冲落位,缩放 easeOutElastic 弹性收尾;
   时长 0.55s 同 anime 默认档,delay 由 stagger 给。anime.pop */
/* beta1轻量入场(过渡评审):只opacity+位移0.32去elastic,2条CA/视图;
   网格首屏/胶囊/底栏用,原版pop只留弹窗级。 */
static void animeFadeIn(id_t view, double delay, double rise) {
    id_t layer = view ? m0(view, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t op = ceAnimeAnim("opacity", 0.85, 1.0, 0.36, delay, CE_ANIME_EXPO);
    if (op) m2(layer, "addAnimation:forKey:", op, ns("anime.op"));
    id_t mv = ceAnimeAnim("transform.translation.y", rise, 0.0, 0.32, delay, CE_ANIME_EXPO);
    if (mv) m2(layer, "addAnimation:forKey:", mv, ns("anime.y"));
}
/* 制作页 frame 补间:指示器/底栏变形走 easeOutBack 过冲落位,
   从 presentation 当前位起滑连点不跳变,模型层落终态。anime.frame */
static void animeFrameEase(id_t v, CGRect_t to, double dur) {
    if (!v) return;
    CGRect_t from = frameOf(v);
    id_t layer = m0(v, "layer");
    { id_t pres = layer && respondsTo(layer, "presentationLayer") ? m0(layer, "presentationLayer") : NULL;
      if (pres && respondsTo(pres, "position") && respondsTo(pres, "bounds")) {
          CGPoint_t pp = ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(pres, S("position"));
          CGRect_t pb = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(pres, S("bounds"));
          if (pb.size.w > 0 && pb.size.h > 0)
              from = RECT(pp.x - pb.size.w / 2.0, pp.y - pb.size.h / 2.0, pb.size.w, pb.size.h);
      } }
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) { vR(v, "setFrame:", to); return; }
    CGPoint_t fp = {from.origin.x + from.size.w / 2.0, from.origin.y + from.size.h / 2.0};
    CGPoint_t tp = {to.origin.x + to.size.w / 2.0, to.origin.y + to.size.h / 2.0};
    id_t pa = ceAnimeAnimPoint("position", fp, tp, dur, 0.0, CE_ANIME_BACK);
    if (pa) m2(layer, "addAnimation:forKey:", pa, ns("anime.pos"));
    CGSize_t fsz = {from.size.w, from.size.h}, tsz = {to.size.w, to.size.h};
    id_t sa = ceAnimeAnimSize("bounds.size", fsz, tsz, dur, 0.0, CE_ANIME_EXPO);
    if (sa) m2(layer, "addAnimation:forKey:", sa, ns("anime.bnd"));
    vR(v, "setFrame:", to);
}
/* 制作页分页过渡(anime 版 pageTransition):整页 easeOutExpo
   方向滑入,子视图 stagger 错峰 back 落位。anime.page */
static void animePageTransition(id_t view, int forward) {
    if (!view) return;
    double dx = forward ? 12.0 : -12.0; /* 2.6我的库图标预览切换轻位移,不闪屏 */
    if (UIAccessibilityIsReduceMotionEnabled()) dx = 0.0;   /* RM 只淡 */
    id_t layer = m0(view, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t ax = ceAnimeAnim("transform.translation.x", dx, 0.0, 0.42, 0.0, CE_ANIME_EXPO);
        if (ax) m2(layer, "addAnimation:forKey:", ax, ns("anime.page.x"));
        id_t ay = ceAnimeAnim("transform.translation.y", UIAccessibilityIsReduceMotionEnabled() ? 0.0 : (forward ? 12.0 : -12.0), 0.0, 0.42, 0.0, CE_ANIME_EXPO);
        if (ay) m2(layer, "addAnimation:forKey:", ay, ns("anime.page.y"));
        id_t op = ceAnimeAnim("opacity", 0.82, 1.0, 0.42, 0.0, CE_ANIME_EXPO); /* 浅淡不从0闪 */
        if (op) m2(layer, "addAnimation:forKey:", op, ns("anime.page.op"));
    }
    id_t subs = respondsTo(view, "subviews") ? m0(view, "subviews") : NULL;
    if (!subs) return;
    unsigned long n = countOf(subs); if (n > 18) n = 18;   /* 错峰只首屏18格,旧版40格x2动画抢帧 */
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        if (v && respondsTo(v, "alpha") && mDouble(v, "alpha") < 0.05)
            continue;   /* dock.flashpark 近透明停放网页层不加opacity错峰,防过渡期被拉亮闪 */
        id_t vl = v ? m0(v, "layer") : NULL;
        if (!vl || !respondsTo(vl, "addAnimation:forKey:")) continue;
        double delay = animeGridDelay((int)i, 5);
        id_t ax = ceAnimeAnim("transform.translation.x", dx * 0.45, 0.0, 0.32, delay, CE_ANIME_EXPO);
        if (ax) m2(vl, "addAnimation:forKey:", ax, ns("anime.page.row.x"));
        id_t op = ceAnimeAnim("opacity", 0.82, 1.0, 0.28, delay, CE_ANIME_EXPO); /* 浅淡不从0闪 */
        if (op) m2(vl, "addAnimation:forKey:", op, ns("anime.page.row.op"));
    }
}

/* 单按钮切换同弹窗特效:交叉淡化+轻缩放,同 CE_TOOL_CLOSE/优雅曲线,
   不再换字/换图标/显隐瞬间闪一下 */
static void ceCrossfade(id_t v) {
    id_t layer = v ? m0(v, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t cls = K("CATransition");
    if (!cls || !respondsTo(cls, "animation")) return;
    id_t tr = m0(cls, "animation");
    if (!tr) return;
    ceAnim120(tr);
    v1(tr, "setType:", ns("fade"));
    mD(tr, "setDuration:", CE_TOOL_CLOSE);
    mD(tr, "setBeginTime:", ceAnimBeginTime(0.0));
    id_t tf = ceEaseCurve(0);
    if (tf) v1(tr, "setTimingFunction:", tf);
    m2(layer, "addAnimation:forKey:", tr, ns("ce.crossfade"));
}
/* 背景：上浅蓝下纯白的竖直渐变 + 两团极淡的漂移光斑（干净、不花） */
static void installBreathBackground(id_t view, double W, double H) {
    id_t vl = view ? m0(view, "layer") : NULL;
    id_t gcls = K("CAGradientLayer");
    if (!vl || !gcls) return;
    if (!respondsTo(vl, "insertSublayer:atIndex:")) return;
    if (!respondsTo(gcls, "layer")) return;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        /* 中途开启 RM:摘掉旧渐变/光斑层上已在跑的无限呼吸,
           新层 basicAnim 已不建,背景全静态。 */
        id_t subs = respondsTo(vl, "sublayers") ? m0(vl, "sublayers") : NULL;
        unsigned long sn = subs ? countOf(subs) : 0;
        const char *bks[4] = {"bg.grad.breath","bg.blob.x","bg.blob.y","bg.blob.s"};
        for (unsigned long i = 0; i < sn; i++) {
            id_t sl = atIndex(subs, i);
            if (sl && respondsTo(sl, "removeAnimationForKey:"))
                for (int j = 0; j < 4; j++)
                    v1(sl, "removeAnimationForKey:", ns(bks[j]));
        }
    }

    id_t grad = m0(gcls, "layer");          /* CALayer 系没有 initWithFrame: */
    if (!grad) return;
    vR(grad, "setFrame:", RECT(0, 0, W, H));
    if (!respondsTo(grad, "setColors:") || !respondsTo(grad, "setLocations:")) return;
    if (respondsTo(grad, "setName:")) v1(grad, "setName:", ns("ce.bg.grad"));
    v1(grad, "setColors:", ceThemeGradColors("ce.bg.grad", ceThemeIsDark()));   /* theme.dark */
    id_t l0[3]; l0[0] = numd(0.0); l0[1] = numd(0.46); l0[2] = numd(1.0);
    v1(grad, "setLocations:", arrOf(l0, 3));
    vPoint(grad, "setStartPoint:", (CGPoint_t){0.0, 0.0});
    vPoint(grad, "setEndPoint:", (CGPoint_t){0.0, 1.0});
    /* 优化不砍动画:渐变呼吸保留,栅格化后只动transform/opacity走合成器,不每帧重绘 */
    vBool(grad, "setShouldRasterize:", 1);
    /* heat.bg:柔光渐变/光斑无细节,栅格倍率1.0足够(原3.0=全屏
       9倍像素纹理逐帧缩放重采样+玻璃backdrop跟随重采样);
       上采样柔化与原呼吸视觉一致,动画时长/幅度不变 */
    double rs = 1.0;
    mD(grad, "setRasterizationScale:", rs);
    mCN(vl, "insertSublayer:atIndex:", grad, 0);
    if (respondsTo(grad, "addAnimation:forKey:")) {   /* 渐变呼吸:只缩放预栅格层 */
        id_t gs = basicAnim("transform.scale", numd(1.0), numd(1.04), 6.0, 0, 1, 1.0e30); ceAnimSlow(gs);   /* heat.bg */
        if (gs) m2(grad, "addAnimation:forKey:", gs, ns("bg.grad.breath"));
    }

    id_t bcls = K("CALayer");
    if (!bcls) return;
    for (int i = 0; i < 2; i++) {
        double size = (i == 0 ? 330.0 : 280.0);
        double x = (i == 0 ? -110.0 : W - 120.0);
        double y = (i == 0 ? -70.0 : H * 0.36);
        id_t blob = respondsTo(bcls, "layer") ? m0(bcls, "layer") : NULL;
        if (!blob) continue;
        vR(blob, "setFrame:", RECT(x, y, size, size));
        if (respondsTo(blob, "setName:"))
            v1(blob, "setName:", ns(i == 0 ? "ce.bg.blob0" : "ce.bg.blob1"));
        v1(blob, "setBackgroundColor:",
           m0(ceThemeIsDark()
              ? (i == 0 ? rgbd(0.16,0.18,0.38,0.20) : rgbd(0.10,0.28,0.22,0.16))
              : (i == 0 ? rgbd(0.659, 0.706, 0.910, 0.16) : rgbd(0.565, 0.847, 0.722, 0.12)),
              "CGColor"));   /* theme.dark 光斑深色压暗 */
        mD(blob, "setCornerRadius:", size / 2.0);
        /* 光斑漂移保留:预栅格化+transform无限往返,合成器驱动零重绘 */
        vBool(blob, "setShouldRasterize:", 1);
        mD(blob, "setRasterizationScale:", rs > 0 ? rs : 3.0);
        mCN(vl, "insertSublayer:atIndex:", blob, 1 + (unsigned long)i);
        if (respondsTo(blob, "addAnimation:forKey:")) {
            double dur = i == 0 ? 7.0 : 9.0;
            id_t dx = basicAnim("transform.translation.x", numd(0.0), numd(i == 0 ? 18.0 : -14.0), dur, 0, 1, 1.0e30);
            id_t dy = basicAnim("transform.translation.y", numd(0.0), numd(i == 0 ? 12.0 : -10.0), dur + 1.0, 0, 1, 1.0e30);
            id_t sc = basicAnim("transform.scale", numd(1.0), numd(1.06), dur + 2.0, 0, 1, 1.0e30);
            ceAnimSlow(dx); ceAnimSlow(dy); ceAnimSlow(sc);   /* heat.bg */
            if (dx) m2(blob, "addAnimation:forKey:", dx, ns("bg.blob.x"));
            if (dy) m2(blob, "addAnimation:forKey:", dy, ns("bg.blob.y"));
            if (sc) m2(blob, "addAnimation:forKey:", sc, ns("bg.blob.s"));
        }
    }
}

/* 更换背景(2026-12-26 03:41用户定):我的页选图换背景、恢复默认、
   重启保留。自定义图存 Documents/custom-bg.jpg(文件本身持久,
   重启 installDotsBackground 优先读它)。
   还原默认背景(2026-12-26 03:49用户定):默认回原浅蓝渐变,
   用户图不再作默认;恢复默认删自定义图回浅蓝渐变。
   自定义图全屏 AspectFill 铺图,不挡触摸,控件在上层可读。 */
extern id_t UIImageJPEGRepresentation(id_t img, double quality);
static id_t g_bgViews[16]; static int g_bgViewN;
static id_t g_bgChatViews[3]; /* build280 Chat左/中/右三卡同图层,背景统一 */
static id_t g_bgCovers[5];
static int g_bgPages = 31;   /* 2.5五页 mask:查ID/图标包/Muse/维护/我的 */ static double g_bgScale = 1.0; static int g_bgCfgLoaded;
static void bgCfgPath(char *out, size_t cap) {
    if (!g_root[0]) preparePaths();
    snprintf(out, cap, "%s/Documents/custom-bg.cfg", g_root);
}
/* ai.p57 用户说"底图里画的喇叭去掉":把之前选的背景图整张作废,回到默认浅色底。
   只执行一次,之后用户再选图照样生效。 */
static void bgKillCustomOnce(void) {
    if (!g_root[0]) preparePaths();
    char mk[MAX_PATH], img2[MAX_PATH], cfg2[MAX_PATH];
    snprintf(mk, sizeof(mk), "%s/Documents/bg-reset-p57.flag", g_root);
    if (access(mk, F_OK) == 0) return;
    snprintf(img2, sizeof(img2), "%s/Documents/custom-bg.jpg", g_root);
    snprintf(cfg2, sizeof(cfg2), "%s/Documents/custom-bg.cfg", g_root);
    unlink(img2); unlink(cfg2);
    FILE *fp0 = fopen(mk, "w");
    if (fp0) { fputs("1", fp0); fclose(fp0); }
    g_bgPages = 0; g_bgScale = 1.0; g_bgCfgLoaded = 1;
    crumbLog("ai.p57 背景图已清除,回默认底");
}
static void bgCfgLoad(void) {
    if (g_bgCfgLoaded) return; g_bgCfgLoaded = 1;
    bgKillCustomOnce();
    char p[MAX_PATH]; bgCfgPath(p, sizeof(p));
    FILE *fp = fopen(p, "r"); if (!fp) return;
    int mask = 31; double sc = 1.0; int ver = 0;
    char buf[64] = {0};
    extern int sscanf(const char *, const char *, ...);
    if (fread(buf, 1, sizeof(buf) - 1, fp) > 0 && sscanf(buf, "%d %lf %d", &mask, &sc, &ver) >= 1) {
        if (ver == 25) g_bgPages = mask & 31;
        else { /* 旧四页mask迁移:制作(bit1)->查ID+图标包,Muse(bit2)->bit2,
                  我的(bit3)->bit4,维护默认开,发现(bit0)随页删除丢弃 */
            int make = (mask >> 1) & 1;
            g_bgPages = make | (make << 1) | (mask & 4) | 8 | (((mask >> 3) & 1) << 4);
        }
        if (sc >= 1.0 && sc <= 2.0) g_bgScale = sc;
    }
    fclose(fp);
}
static void bgCfgSave(void) {
    char p[MAX_PATH], dir[MAX_PATH]; bgCfgPath(p, sizeof(p));
    snprintf(dir, sizeof(dir), "%s/Documents", g_root); mkdir(dir, 0755);
    FILE *fp = fopen(p, "w"); if (!fp) return;
    fprintf(fp, "%d %.3f 25\n", g_bgPages, g_bgScale); fclose(fp);
}
static int bgPagesMask(void) { bgCfgLoad(); return g_bgPages; }
static double bgScaleVal(void) { bgCfgLoad(); return g_bgScale; }
static void bgApplyScale(void) {
    bgCfgLoad();
    CGAffine_t t = {g_bgScale, 0, 0, g_bgScale, 0, 0};
    for (int i = 0; i < g_bgViewN; i++)
        if (g_bgViews[i]) ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(g_bgViews[i], S("setTransform:"), t);
    for (int i = 0; i < 3; i++) /* build280 三卡与root同缩放,背景统一 */
        if (g_bgChatViews[i]) ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(g_bgChatViews[i], S("setTransform:"), t);
}

static void bgSyncChatViews(void) {
    bgCfgLoad();
    int on = (g_bgPages & 4) != 0; /* Chat=bit2,三卡同勾选口径 */
    for (int i = 0; i < 3; i++) if (g_bgChatViews[i]) {
        id_t img = respondsTo(g_bgChatViews[i], "image") ? m0(g_bgChatViews[i], "image") : NULL;
        int vis = (on && img) ? 1 : 0;
        vBool(g_bgChatViews[i], "setHidden:", vis ? 0 : 1);
        vBool(g_bgChatViews[i], "setOpaque:", 1);
        mD(g_bgChatViews[i], "setAlpha:", 1.0);
        /* build280 评审降载:图生效时藏图下全屏玻璃板/主卡背板,免backdrop重采样 */
        id_t card = m0(g_bgChatViews[i], "superview");
        if (card && respondsTo(card, "viewWithTag:")) {
            id_t plate = m1(card, "viewWithTag:", (id_t)(long)987710);
            if (plate && plate != g_bgChatViews[i]) vBool(plate, "setHidden:", vis);
            id_t backing = m1(card, "viewWithTag:", (id_t)(long)987283);
            if (backing && backing != g_bgChatViews[i]) vBool(backing, "setHidden:", vis);
        }
    }
}
static void bgSyncCovers(void) {
    bgCfgLoad();
    for (int i = 0; i < 5; i++)
        if (g_bgCovers[i]) {
            int on = (g_bgPages & (1 << i)) != 0;
            vBool(g_bgCovers[i], "setHidden:", on ? 1 : 0);
            if (!on) v1(g_bgCovers[i], "setBackgroundColor:", ceSoft());
        }
    bgSyncChatViews(); /* build280 勾选/取消Chat三卡同步显隐 */
}
static int g_bgCfgDirty; static double g_bgCfgSaveAt;
static void bgCfgFlush(void) { if (g_bgCfgDirty) { g_bgCfgDirty = 0; bgCfgSave(); } }
static void bgSetScale(double v) {
    bgCfgLoad();
    if (v < 1.0) v = 1.0; if (v > 2.0) v = 2.0;
    g_bgScale = v; bgApplyScale(); g_bgCfgDirty = 1;
    /* perf.bgscale:捏合/滑杆连续回调0.8s至多写盘一次,不逐帧日志;
       预览缩放实时照常,退后台bgCfgFlush落盘。 */
    double now = mDouble(m0(K("NSDate"), "date"), "timeIntervalSince1970");
    if (now - g_bgCfgSaveAt >= 0.8) { g_bgCfgSaveAt = now; bgCfgFlush(); }
}
static void bgTogglePage(int idx) {
    if (idx < 0 || idx > 4) return;
    bgCfgLoad(); g_bgPages ^= (1 << idx); bgCfgSave(); bgSyncCovers();
    crumbLog("背景应用界面 mask=%d", g_bgPages);
}
/* 未勾选界面:页内纯色盖住 root 背景;勾选隐藏盖层透出背景 */
static void bgInstallPageCover(id_t page, int idx, double W, double H) {
    if (!page || idx < 0 || idx > 4) return;
    if (g_bgCovers[idx] && m0(g_bgCovers[idx],"superview")==page) { bgSyncCovers(); return; } /* build387 宿主身份:软重启新页补cover */
    id_t cover = initFrame(C("UIView"), RECT(0, 0, W, H));
    v1(cover, "setBackgroundColor:", ceSoft());
    vBool(cover, "setUserInteractionEnabled:", 0);
    v1Long(cover, "setAutoresizingMask:", 18);
    if (respondsTo(page, "insertSubview:atIndex:"))
        mCN(page, "insertSubview:atIndex:", cover, 0);
    else v1(page, "addSubview:", cover);
    v0(cover, "retain"); g_bgCovers[idx] = cover;
    bgSyncCovers();
}
static void bgCustomPath(char *out, size_t cap) {
    if (!g_root[0]) preparePaths();
    snprintf(out, cap, "%s/Documents/custom-bg.jpg", g_root);
}
static int bgIsCustom(void) {
    char p[MAX_PATH]; bgCustomPath(p, sizeof(p));
    return access(p, F_OK) == 0;
}
static id_t g_bgImageCache280; static int g_bgImageLoaded280;
static void bgImageCacheInvalidate280(void) {
    if (g_bgImageCache280) v0(g_bgImageCache280, "release");
    g_bgImageCache280 = NULL; g_bgImageLoaded280 = 0;
}
static id_t bgCurrentImage(void) {
    /* build280 评审:root+三卡+预览共用单例UIImage,不四份解码/纹理 */
    if (g_bgImageLoaded280) return g_bgImageCache280;
    g_bgImageLoaded280 = 1;
    char p[MAX_PATH]; bgCustomPath(p, sizeof(p));
    if (access(p, F_OK) == 0) {
        id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(p));
        if (img) { v0(img, "retain"); g_bgImageCache280 = img; return img; }
    }
    return NULL;
}
static void bgRefreshAll(void) {
    id_t img = bgCurrentImage();
    for (int i = 0; i < g_bgViewN; i++) if (g_bgViews[i]) {
        v1(g_bgViews[i], "setImage:", img);
        vBool(g_bgViews[i], "setHidden:", img ? 0 : 1); mD(g_bgViews[i], "setAlpha:", 1.0);   /* theme.darkwallpaper 换壁纸即时生效 */
    }
    for (int i = 0; i < 3; i++) if (g_bgChatViews[i])
        v1(g_bgChatViews[i], "setImage:", img); /* build280 同一UIImage共享,不重复解码 */
    bgApplyScale(); bgSyncCovers();
    crumbLog("build280 Chat背景统一三卡 custom=%d views=%d chat=%d/%d/%d pages=%d scale=%.2f",
             bgIsCustom(), g_bgViewN, g_bgChatViews[0] != NULL,
             g_bgChatViews[1] != NULL, g_bgChatViews[2] != NULL,
             bgPagesMask(), bgScaleVal());
}
/* build280 根因:图只挂root,Chat三卡各自实底盖住故不生效。
   三卡各挂同图于实底/玻璃板之上、内容之下;卡片滑动时图随卡,
   仍不透邻卡。idx:0左 1中 2右。幂等,懒建后补挂。 */
static void bgInstallChatCard(id_t card, int idx, double W, double H) {
    if (!card || idx < 0 || idx > 2) return;
    if (W <= 0 || H <= 0) { CGRect_t b = frameOf(card); W = b.size.w; H = b.size.h; }
    if (W <= 0 || H <= 0) { CGRect_t sb = screenBounds(); W = sb.size.w; H = sb.size.h; }
    if (idx == 0) { /* build382 左抽屉不是全屏:实际宽=dbDrawerWidth同公式clamp(0.78W,260,320),背景只铺抽屉宽不整页,右熊/白卡右缘都在可见区内 */
        double dw382 = W * 0.78; if (dw382 > 320.0) dw382 = 320.0; if (dw382 < 260.0) dw382 = 260.0;
        W = dw382; }
    id_t iv = g_bgChatViews[idx];
    if (iv && m0(iv, "superview") != card) iv = NULL; /* 卡重建则重挂 */
    if (!iv) {
        iv = initFrame(C("UIImageView"), RECT(0, 0, W, H));
        if (!iv) return;
        v0(iv, "retain"); g_bgChatViews[idx] = iv;
        v1Long(iv, "setTag:", 987280 + idx);
        v1Long(iv, "setContentMode:", 2); /* AspectFill同root */
        vBool(iv, "setClipsToBounds:", 1);
        vBool(iv, "setUserInteractionEnabled:", 0);
        vBool(iv, "setOpaque:", 1);
        v1Long(iv, "setAutoresizingMask:", idx == 0 ? 16 : 18); /* build382 左背景只随高不随宽,防被父卡拉成整页 */
        id_t img = bgCurrentImage();
        if (img) v1(iv, "setImage:", img);
        id_t subs = respondsTo(card, "subviews") ? m0(card, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        /* 首层是主卡实底背板/左右玻璃板时插其上,其余内容仍在图上 */
        unsigned long at = n > 0 ? 1 : 0;
        if (respondsTo(card, "insertSubview:atIndex:"))
            mCN(card, "insertSubview:atIndex:", iv, at);
        else v1(card, "addSubview:", iv);
        crumbLog("build280 Chat背景图层已挂 idx=%d custom=%d pages=%d",
                 idx, bgIsCustom(), bgPagesMask());
    }
    v1Long(iv, "setAutoresizingMask:", idx == 0 ? 16 : 18); /* build382 已建左背景同样锁宽 */
    { CGRect_t f = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(iv, S("bounds"));
      if (f.size.w != W || f.size.h != H) { /* 缩放transform下只比bounds,防frame漂移 */
          CGAffine_t idt = {1, 0, 0, 1, 0, 0};
          ((void(*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(iv, S("setTransform:"), idt);
          vR(iv, "setFrame:", RECT(0, 0, W, H)); } }
    bgApplyScale(); bgSyncChatViews();
}
static void bgPickedURL(id_t url) {
    const char *p = url ? utf8(m0(url, "path")) : NULL;
    id_t img = p ? m1(K("UIImage"), "imageWithContentsOfFile:", ns(p)) : NULL;
    if (!img) { showNotice("换背景失败", "这张图读不出来，换一张再试。", 0); return; }
    CGSize_t is = sizeOf(img);
    double sw = is.w, sh = is.h;
    if (sw <= 0 || sh <= 0) { showNotice("换背景失败", "图片尺寸不对，换一张再试。", 0); return; }
    double k = 1600.0 / (sw > sh ? sw : sh);
    if (k > 1.0) k = 1.0;
    double dw = sw * k, dh = sh * k;
    void *bctx = ceBitmapBegin((CGSize_t){dw, dh}, 1, 1.0);
    if (!bctx) { showNotice("换背景失败", "图片处理失败，换一张再试。", 0); return; }
    mRect(img, "drawInRect:", RECT(0, 0, dw, dh));
    id_t out = ceBitmapEnd(bctx, 1.0);
    id_t data = out ? UIImageJPEGRepresentation(out, 0.88) : NULL;
    if (!data || lengthOf(data) == 0) { showNotice("换背景失败", "图片保存失败，换一张再试。", 0); return; }
    char dst[MAX_PATH], tmp[MAX_PATH], dir[MAX_PATH];
    bgCustomPath(dst, sizeof(dst));
    snprintf(dir, sizeof(dir), "%s/Documents", g_root); mkdir(dir, 0755);
    snprintf(tmp, sizeof(tmp), "%s.tmp", dst);
    FILE *fp = fopen(tmp, "wb");
    int ok = fp && fwrite(m0(data, "bytes"), 1, lengthOf(data), fp) == lengthOf(data);
    if (fp) fclose(fp);
    if (!ok || rename(tmp, dst) != 0) {
        unlink(tmp);
        showNotice("换背景失败", "背景没能保存，稍后再试。", 0);
        return;
    }
    bgImageCacheInvalidate280();
    bgCfgLoad(); g_bgPages = 31; bgCfgSave();   /* theme.darkwallpaper 选图全页生效 */
    bgRefreshAll();
    showNotice("背景已更换", "新背景已保存，重启后仍是这张。", 1);
}
static void bgResetDefault(void) {
    char p[MAX_PATH]; bgCustomPath(p, sizeof(p));
    unlink(p); bgImageCacheInvalidate280();
    bgCfgLoad(); g_bgScale = 1.0; bgCfgSave();
    bgRefreshAll();
    showNotice("已恢复默认背景", "背景已恢复默认。", 1);
}
/* 背景：原浅蓝渐变恒作默认底(03:49还原上一版背景);
   自定义图盖在其上,恢复默认隐藏图层即回渐变。
   图层插在超铺底色之上、内容之下;无自定义图也建隐藏图层,
   选图后 bgRefreshAll 能即时显示,不用重启。 */
static void installDotsBackground(id_t view, double W, double H) {
    installBreathBackground(view, W, H);
    id_t img = bgCurrentImage();
    id_t iv = initFrame(C("UIImageView"), RECT(0, 0, W, H));
    if (!iv) return;
    v1Long(iv, "setTag:", 987279); vBool(iv, "setOpaque:", 1); /* build280 root图同豁免 */
    if (img) v1(iv, "setImage:", img);
    vBool(iv, "setHidden:", img ? 0 : 1);
    v1Long(iv, "setContentMode:", 2);            /* scaleAspectFill */
    vBool(iv, "setClipsToBounds:", 1);
    vBool(iv, "setUserInteractionEnabled:", 0);
    v1Long(iv, "setAutoresizingMask:", 18);
    { int w387=0; for(int r387=0;r387<g_bgViewN;r387++){ id_t o387=g_bgViews[r387];
        if(o387 && m0(o387,"superview")==view) g_bgViews[w387++]=o387; } g_bgViewN=w387;
      if (g_bgViewN < 16) { v0(iv, "retain"); g_bgViews[g_bgViewN++] = iv; } } /* build387 注册表剔旧root */
    bgApplyScale();
    id_t subs = respondsTo(view, "subviews") ? m0(view, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    if (respondsTo(view, "insertSubview:atIndex:"))
        mCN(view, "insertSubview:atIndex:", iv, n > 0 ? 1 : 0);
    else
        v1(view, "addSubview:", iv);
}

/* 卡片/行入场：淡入 + 轻微上移，delay 错峰 */
static void popIn(id_t view, double delay, double rise) {
    id_t layer = view ? m0(view, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    /* 恢复全部过渡(2026-12-26用户定:优化后少了好多过渡动画):
       入场淡入+上移+轻缩放全保留,合成器动画不占主线程,优化不砍动画 */
    id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_OPEN, delay, 0, 0);
    { id_t tf = ceEaseCurve(1); if (op && tf) v1(op, "setTimingFunction:", tf); }
    if (op) m2(layer, "addAnimation:forKey:", op, ns("in.op"));
    id_t mv = basicAnim("transform.translation.y", numd(rise), numd(0.0), CE_TOOL_OPEN, delay, 0, 0);
    { id_t tf = ceEaseCurve(1);
      if (mv && tf) v1(mv, "setTimingFunction:", tf); }
    keepAnim(mv);
    if (mv) m2(layer, "addAnimation:forKey:", mv, ns("in.y"));
    /* 入场纵深:0.985->1 轻缩放与上移同曲线,卡片像浮起来而非平移 */
    id_t sc = basicAnim("transform.scale", numd(0.985), numd(1.0), CE_TOOL_OPEN, delay, 0, 0);
    { id_t tf = ceEaseCurve(1);
      if (sc && tf) v1(sc, "setTimingFunction:", tf); }
    if (sc) m2(layer, "addAnimation:forKey:", sc, ns("in.sc"));
}


/* 3.3 打开 ID 显示(前进)/返回缩略图(后退)方向性转场：
   整页不再从按钮锚点缩放（别扭）。改为柔和交叉淡入 + 方向性轻移：
   前进内容从右/下轻入（+x/+y -> 0），后退从左/上轻入（-x/-y -> 0），
   与系统导航左右滑方向感一致；列表行按顺序错峰淡入，约 0.3s。
   只动 presentation 层 CAAnimation，模型层 opacity/transform 不动，不挡触摸、不闪。 */

/* 4.4 全 App 分页方向性过渡（中央 helper，所有上一页/下一页入口共用）：
   下一页内容从右滑入淡入（+x -> 0），上一页从左滑入（-x -> 0），约 0.28s；
   子视图（行/格）按顺序轻错峰，同方向小位移，封顶避免整页挂动画卡顿。
   只动 presentation 层 CAAnimation，模型层 opacity/transform 不动，
   不挡触摸、不闪屏；重建后调用，新内容直接带动画入场。 */
/* 返回视差过渡(2026-12-26 04:22用户定试试):前景卡片走全程,
   卡内内容反向小位移净走约90%形成纵深;位移封顶不晃,
   只动presentation层不改模型层,无重叠无闪。parallax.modal */
static void modalParallax(id_t card, double dx, double dy, double dur, int opening) {
    if (!card) return;
    if (UIAccessibilityIsReduceMotionEnabled()) return;   /* RM 无视差 */
    if (fabs(dx) < 1.0 && fabs(dy) < 1.0) return; /* modal.relay 居中卡不视差,文字不与卡身错位发虚 */
    double px = -dx * 0.10; if (px > 12.0) px = 12.0; if (px < -12.0) px = -12.0;
    double py = -dy * 0.10; if (py > 12.0) py = 12.0; if (py < -12.0) py = -12.0;
    id_t subs = respondsTo(card, "subviews") ? m0(card, "subviews") : NULL;
    if (!subs) return;
    unsigned long n = countOf(subs); if (n > 16) n = 16;
    id_t tf = ceEaseCurve(opening ? 1 : 0);
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        id_t vl = v ? m0(v, "layer") : NULL;
        if (!vl || !respondsTo(vl, "addAnimation:forKey:")) continue;
        double f = 0.55 + 0.45 * (double)(i % 4) / 3.0; /* 不同层不同速=视差 */
        id_t ax = basicAnim("transform.translation.x",
            numd(opening ? px * f : 0.0), numd(opening ? 0.0 : px * f), dur, 0.0, 0, 0);
        id_t ay = basicAnim("transform.translation.y",
            numd(opening ? py * f : 0.0), numd(opening ? 0.0 : py * f), dur, 0.0, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", ax, ns("parallax.x")); }
        if (ay) { if (tf) v1(ay, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", ay, ns("parallax.y")); }
    }
}

static void pageTransition(id_t view, int forward) {
    if (!view) return;
    /* 空状态抖固定:空提示在表内时整表+行滑入全跳过,不带着它横移36pt像抽搐;
       有内容时提示不在表内,原衔接动画照常(不砍动画) */
    /* 空状态也保留过渡:整页淡入+方向轻移,不再整段跳过动画 */
    double dx = forward ? 30.0 : -30.0;   /* 返回视差:前景整页走全程,行只走约1/3纵深分层 */
    if (UIAccessibilityIsReduceMotionEnabled()) dx = 0.0;   /* RM 切页只淡不位移 */
    id_t layer = m0(view, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t tf = ceEaseCurve(1);   /* DawnUI 切页展开弹簧 */
        id_t ax = basicAnim("transform.translation.x", numd(dx), numd(0.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ax, ns("page.x")); }
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("page.op")); }
    }
    id_t subs = respondsTo(view, "subviews") ? m0(view, "subviews") : NULL;
    if (!subs) return;
    unsigned long n = countOf(subs);
    if (n > 32) n = 32;   /* 错峰封顶32,大列表不建数百层动画(视觉无差) */
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        id_t vl = v ? m0(v, "layer") : NULL;
        if (!vl || !respondsTo(vl, "addAnimation:forKey:")) continue;
        /* 错峰前密后疏:delay 渐近封顶约0.16s,尾行不拖到0.6s后才到 */
        double delay = UIAccessibilityIsReduceMotionEnabled() ? 0.0
            : 0.02 + 0.14 * (1.0 - 1.0 / (1.0 + (double)i * 0.35));
        id_t tf = ceEaseCurve(1);
        id_t ax = basicAnim("transform.translation.x", numd(dx * 0.32), numd(0.0), CE_TOOL_PAGE, delay, 0, 0); /* parallax.page 行慢于前景 */
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", ax, ns("page.row.x")); }
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_PAGE, delay, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", op, ns("page.row.op")); }
    }
}

/* dock切页专用过渡(2026-12-26 04:18视频:整页+子视图双重opacity 0->1,
   旧页已隐藏、新页近乎全透明露白底=切换屏闪)。动画保留不砍:
   方向滑入18pt+轻淡入0.88->1,子视图错峰小位移0.92->1;
   不再整页从0淡入,无白闪、无两页重叠。dock.noflash */
static void dockPageTransition(id_t view, int forward) {
    if (!view) return;
    double dx = forward ? 20.0 : -20.0;   /* dock.pageanim 整页方向滑入可感知,旧页已隐藏不重叠不闪 parallax.dock */
    id_t layer = m0(view, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        if (respondsTo(layer, "removeAnimationForKey:")) {
            v1(layer, "removeAnimationForKey:", ns("page.x"));
            v1(layer, "removeAnimationForKey:", ns("page.op"));
        }
        vFloat(layer, "setOpacity:", 1.0f);   /* 模型层定格1,动画移除不回弹闪 */
        /* dock.switchlag2 开启曲线快出慢收消前70ms死区,动画保留;连切事务清动画后每页全程重播不闪 */
        double fromX = dx, fromO = 0.86;   /* dock.pageanim 起点滑入+轻淡入 */
        id_t pres = respondsTo(layer, "presentationLayer") ? m0(layer, "presentationLayer") : NULL;
        if (pres && respondsTo(pres, "valueForKeyPath:")) {
            id_t pv = m1(pres, "valueForKeyPath:", ns("transform.translation.x"));
            if (pv && respondsTo(pv, "doubleValue")) fromX = mDouble(pv, "doubleValue");
            id_t po = m1(pres, "valueForKeyPath:", ns("opacity"));
            if (po && respondsTo(po, "doubleValue")) fromO = mDouble(po, "doubleValue");
            /* dock.pageanim 切页事务已removeAllAnimations+setOpacity:1,静止页presentation恒x=0/opacity=1,
               无条件采信=0->0/1->1空动画整页动画消失(20:07)。近终态/反向一律回全程起点,
               真在飞(非终态同向)才续播不跳回。 */
            if (fromO < 0.5 || fromO > 0.97) fromO = 0.86;
            if (fromX < -40.0 || fromX > 40.0 || fabs(fromX) < 2.0 || (fromX > 0) != (dx > 0)) fromX = dx;
        }
        if (UIAccessibilityIsReduceMotionEnabled()) { fromX = 0.0; fromO = 0.94; } /* dock.pageanim 减弱动态只淡入不位移 */
        id_t tf = ceEaseCurve(1);
        id_t ax = basicAnim("transform.translation.x", numd(fromX), numd(0.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ax, ns("dock.page.x")); }
        id_t op = basicAnim("opacity", numd(fromO), numd(1.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("dock.page.op")); }
    }
    id_t subs = respondsTo(view, "subviews") ? m0(view, "subviews") : NULL;
    if (!subs) return;
    double pageH = frameOf(view).size.h;
    unsigned long n = countOf(subs);
    if (n > 10) n = 10;   /* dock.switchperf 错峰封顶10,玻璃逐帧采样减负动画保留 */
    if (n > 6 && countOf(subs) > 12) n = 6; /* dock.mineperf 我的页玻璃卡多错峰封顶6 */
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        id_t vl = v ? m0(v, "layer") : NULL;
        if (!vl || !respondsTo(vl, "addAnimation:forKey:")) continue;
        /* switch.freeze 停放层不吃错峰:上轮跳过只写进animePageTransition,
           dock专用过渡漏写,opacity 0.92->1把alpha=0.002停放网页层/
           0.01头像浏览器整窗拉亮与原生重叠(15:52录像)。hidden同跳过,
           并清残留dock.row动画防迟到回放。 */
        if ((respondsTo(v, "isHidden") && mBool0(v, "isHidden")) ||
            (respondsTo(v, "alpha") && mDouble(v, "alpha") < 0.05)) {
            if (respondsTo(vl, "removeAnimationForKey:")) {
                v1(vl, "removeAnimationForKey:", ns("dock.row.x"));
                v1(vl, "removeAnimationForKey:", ns("dock.row.op"));
            }
            continue;
        }
        /* switch.freeze 全高滚动/网页层不吃错峰:整屏玻璃transform+
           opacity逐帧重采样与dock液态指示抢合成=指示拉长卡帧;
           只随整页轻淡入,动画保留不砍。 */
        if (pageH > 0 && frameOf(v).size.h > pageH * 0.55) continue;
        if (respondsTo(vl, "removeAnimationForKey:")) {
            v1(vl, "removeAnimationForKey:", ns("page.row.x"));
            v1(vl, "removeAnimationForKey:", ns("page.row.op"));
        }
        double delay = UIAccessibilityIsReduceMotionEnabled() ? 0.0
            : 0.01 + 0.04 * (1.0 - 1.0 / (1.0 + (double)i * 0.4)); /* dock.switchlag2 错峰封顶约0.05尾巴与settle对齐 */
        id_t tf2 = ceEaseCurve(1);
        id_t ax = basicAnim("transform.translation.x", numd(UIAccessibilityIsReduceMotionEnabled() ? 0.0 : -dx * 0.18), numd(0.0), CE_TOOL_PAGE, delay, 0, 0); /* 行反向微移=轻视差;减弱动态行也不位移 */
        if (ax) { if (tf2) v1(ax, "setTimingFunction:", tf2); m2(vl, "addAnimation:forKey:", ax, ns("dock.row.x")); }
        id_t op = basicAnim("opacity", numd(0.92), numd(1.0), CE_TOOL_PAGE, delay, 0, 0);
        if (op) { if (tf2) v1(op, "setTimingFunction:", tf2); m2(vl, "addAnimation:forKey:", op, ns("dock.row.op")); }
    }
}

static void softListTransition(int forward) {
    if (!g_iconScroll) return;
    double dx = forward ? 20.0 : -20.0;
    double dy = forward ? 8.0 : -6.0;
    if (UIAccessibilityIsReduceMotionEnabled()) { dx = 0.0; dy = 0.0; }
    id_t layer = m0(g_iconScroll, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        id_t tf = ceEaseCurve(1);   /* DawnUI 切页展开弹簧 */
        id_t ax = basicAnim("transform.translation.x", numd(dx), numd(0.0), CE_TOOL_PAGE, 0.0, 0, 0);
        id_t ay = basicAnim("transform.translation.y", numd(dy), numd(0.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ax, ns("list.x")); }
        if (ay) { if (tf) v1(ay, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", ay, ns("list.y")); }
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_PAGE, 0.0, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", op, ns("list.op")); }
    }
    /* 行错峰:全部行都动画(delay封顶),transform走合成器不重绘,优化不砍动画 */
    id_t subs = respondsTo(g_iconScroll, "subviews") ? m0(g_iconScroll, "subviews") : NULL;
    if (!subs) return;
    unsigned long n = countOf(subs);
    if (n > 24) n = 24;   /* 错峰只给前24行,长列表不逐行建动画 */
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        id_t vl = v ? m0(v, "layer") : NULL;
        if (!vl || !respondsTo(vl, "addAnimation:forKey:")) continue;
        double delay = UIAccessibilityIsReduceMotionEnabled() ? 0.0
            : 0.02 + 0.13 * (1.0 - 1.0 / (1.0 + (double)i * 0.35));
        id_t tf = ceEaseCurve(1);
        id_t ax = basicAnim("transform.translation.x", numd(dx * 0.55), numd(0.0), CE_TOOL_PAGE, delay, 0, 0);
        id_t ay = basicAnim("transform.translation.y", numd(dy * 0.8), numd(0.0), CE_TOOL_PAGE, delay, 0, 0);
        if (ax) { if (tf) v1(ax, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", ax, ns("row.x")); }
        if (ay) { if (tf) v1(ay, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", ay, ns("row.y")); }
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_PAGE, delay, 0, 0);
        if (op) { if (tf) v1(op, "setTimingFunction:", tf); m2(vl, "addAnimation:forKey:", op, ns("row.op")); }
    }
}

/* 遮罩淡入：半透明背景由隐到显 */
static void fadeMaskIn(id_t mask) {
    if (!mask) return;
    /* 同showLoading:复用mask先取消fadeMaskOut排的待移除,防淡入后被旧定时摘掉 */
    if (K("NSObject")) ((void(*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
        K("NSObject"), S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
        mask, S("removeFromSuperview"), NULL);
    id_t layer = m0(mask, "layer");
    if (!layer) return;
    vFloat(layer, "setOpacity:", 1.0f);   /* 终态定格:复用旧mask不回弹消失 */
    if (!respondsTo(layer, "addAnimation:forKey:")) return;
    id_t op = basicAnim("opacity", numd(0.0), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0);
    { id_t tf = ceEaseCurve(1);
      if (op && tf) v1(op, "setTimingFunction:", tf); }
    keepAnim(op);
    if (op) m2(layer, "addAnimation:forKey:", op, ns("mask.op"));
}

/* 遮罩淡出：关闭时由显到隐，短暂延迟后再从父视图移除，避免生硬消失 */
/* 遮罩退场：当前先直接从父视图移除。延迟移除走 performSelector afterDelay
   在手写 msgSend 下真机不稳定（历史记录弹窗关闭即闪退），故暂不做淡出延迟。 */

/* 3.4 闪屏审计：退场移除统一走 common modes 定时（手指按住/滚动 tracking 时
   默认 mode 的 performSelector 会被推迟，动画已结束、视图还没移除 = 一帧原样闪现）。
   调用前必须已把模型层 opacity 定格为 0，定时迟到也看不见。 */
static void scheduleRemove(id_t v, double dur) {
    if (!v) return;
    if (respondsTo(v, "performSelector:withObject:afterDelay:inModes:")) {
        id_t modes[1]; modes[0] = ns("kCFRunLoopCommonModes");
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double, id_t))objc_msgSend)(
            v, S("performSelector:withObject:afterDelay:inModes:"),
            S("removeFromSuperview"), NULL, dur + 0.02, arrOf(modes, 1));
    } else if (respondsTo(v, "performSelector:withObject:afterDelay:")) {
        ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            v, S("performSelector:withObject:afterDelay:"),
            S("removeFromSuperview"), NULL, dur + 0.02);
    } else v0(v, "removeFromSuperview");
}
/* 退场定格：模型层 opacity 直接落 0（终态），presentation 层动画 1->0 同步播；
   动画被移除/定时迟到都不会回弹到原样。只定格 mask 一层，卡片不再叠加
   第二层 opacity 动画（双重 (1-t)^2 会让卡片先消失、遮罩后闪）。 */
static void freezeFadeOut(id_t mask, double dur) {
    id_t ml = mask ? m0(mask, "layer") : NULL;
    if (!ml) return;
    vFloat(ml, "setOpacity:", 0.0f);
    if (respondsTo(ml, "addAnimation:forKey:")) {
        id_t mop = basicAnim("opacity", numd(1.0), numd(0.0), dur, 0.0, 0, 0);
        if (mop) m2(ml, "addAnimation:forKey:", mop, ns("mask.out"));
    }
}
/* ai.db101 展示组件过渡不闪:读呈现层当前值,开/关中途反向从
   当前位置接续,不从模型终态跳起;新旧动画键互斥不叠加 */
static double cePresVal(id_t layer, const char *kp, double fb) {
    if (!layer || !respondsTo(layer, "presentationLayer")) return fb;
    id_t pres = m0(layer, "presentationLayer");
    if (!pres || !respondsTo(pres, "valueForKeyPath:")) return fb;
    id_t v = m1(pres, "valueForKeyPath:", ns(kp));
    return v && respondsTo(v, "doubleValue") ? mDouble(v, "doubleValue") : fb;
}
static void ceModalClearAnims(id_t layer, int opening) {
    if (!layer || !respondsTo(layer, "removeAnimationForKey:")) return;
    const char *inK[6] = {"modal.x","modal.y","modal.scalex","modal.scaley","modal.corner","modal.opacity"};
    const char *outK[6] = {"modal.out.x","modal.out.y","modal.out.scalex","modal.out.scaley","modal.out.corner","modal.out.opacity"};
    for (int i = 0; i < 6; i++)   /* ai.db104 开/关中途反向透明度同轨接续不叠加 */
        v1(layer, "removeAnimationForKey:", ns(opening ? outK[i] : inK[i]));
}
static void fadeMaskOut(id_t mask) {
    if (!ceIsView(mask)) return; /* crash.writeid2 陈旧全局指针非视图直接弃 */
    modalExitingSet(mask); /* modal.relay crash.writeid retain持有 */
    { id_t ml0 = m0(mask, "layer");
      if (ml0 && respondsTo(ml0, "setZPosition:"))
          mD(ml0, "setZPosition:", 0.0); } /* modal.relay 退场不压新卡 */
    if (respondsTo(mask, "endEditing:")) vBool(mask, "endEditing:", 1);   /* beta1只收弹窗内键盘,不动聊天输入栏 */
    double dur = CE_TOOL_CLOSE;   /* 慢慢缩小缩回锚点,不整窗直接消失 */
    /* 找卡片：mask 子视图里面积最大、且不是全屏背景按钮的那个 */
    id_t card = NULL; double best = 0;
    id_t subs = respondsTo(mask, "subviews") ? m0(mask, "subviews") : NULL;
    if (subs) {
        unsigned long n = countOf(subs);
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            if (!v || isKindOf(v, "UIButton")) continue;
            long vtag = respondsTo(v, "tag") ? (long)m0(v, "tag") : 0;
            if (vtag == 987010L || vtag == 987013L) continue; /* 全屏模糊/dim不是卡,面积最大会误认 */
            CGRect_t f = frameOf(v);
            double a = f.size.w * f.size.h;
            if (a > best) { best = a; card = v; }
        }
    }
    ceAnimPinBegin();   /* build335 退场同批单起点 */
    if (card) vBool(card, "setUserInteractionEnabled:", 0);   /* beta1退场连点拦截 */
    id_t layer = card ? m0(card, "layer") : NULL;
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        CGRect_t cr = frameOf(card);
        CGPoint_t cc = { cr.origin.x + cr.size.w / 2.0, cr.origin.y + cr.size.h / 2.0 };
        CGPoint_t ac = cc;
        if (g_modalAnchorValid) { ac.x = g_modalAnchorX; ac.y = g_modalAnchorY; }
        else if (g_anchorValid) { ac.x = g_anchorX; ac.y = g_anchorY; }
        double dx = ac.x - cc.x, dy = ac.y - cc.y;
        /* 方案卡方向跟随:退场缩回来源卡整框(非等比),不是缩到中心一点 */
        int rectFollow = g_modalRectValid && g_modalRW > 0 && g_modalRH > 0
                      && cr.size.w > 0 && cr.size.h > 0;
        if (rectFollow) { ac.x = g_modalRX + g_modalRW / 2.0;
                          ac.y = g_modalRY + g_modalRH / 2.0;
                          dx = ac.x - cc.x; dy = ac.y - cc.y; }
        /* 居中弹窗退场同 dismissModal:0.92轻收缩+下沉10,遮罩同步淡出 */
        int pointFollow = !rectFollow && (fabs(dx) > 1.0 || fabs(dy) > 1.0);
        if (!rectFollow && !pointFollow) dy = 10.0;
        double endSX = rectFollow ? g_modalRW / cr.size.w : (pointFollow ? 0.10 : 0.92);
        double endSY = rectFollow ? g_modalRH / cr.size.h : (pointFollow ? 0.10 : 0.92);
        if (endSX < 0.04) endSX = 0.04; if (endSX > 1.0) endSX = 1.0;
        if (endSY < 0.04) endSY = 0.04; if (endSY > 1.0) endSY = 1.0;
        if (UIAccessibilityIsReduceMotionEnabled()) {
            dx = 0.0; dy = 0.0; endSX = 1.0; endSY = 1.0;   /* RM 只淡出 */
        }
        /* ai.db104 关闭参考网页版缩回:卡片本体透明度同轨淡出定格 */
        ceModalClearAnims(layer, 0);
        { double curOp = cePresVal(layer, "opacity", 1.0);
          if (curOp < 0.0 || curOp > 1.0) curOp = 1.0;
          vFloat(layer, "setOpacity:", 0.002f);
          id_t opa = basicAnim("opacity", numd(curOp), numd(0.002), dur, 0.0, 0, 0);
          if (opa) { id_t tf0 = ceEaseCurve(0);
                     if (tf0) v1(opa, "setTimingFunction:", tf0);
                     m2(layer, "addAnimation:forKey:", opa, ns("modal.out.opacity")); } }
        double curTx = cePresVal(layer, "transform.translation.x", 0.0);
        double curTy = cePresVal(layer, "transform.translation.y", 0.0);
        double curSX = cePresVal(layer, "transform.scale.x", 1.0);
        double curSY = cePresVal(layer, "transform.scale.y", 1.0);
        if (curSX < 0.01 || curSX > 1.5) curSX = 1.0;
        if (curSY < 0.01 || curSY > 1.5) curSY = 1.0;
        id_t sx = basicAnim("transform.translation.x", numd(curTx), numd(dx), dur, 0.0, 0, 0);
        id_t sy = basicAnim("transform.translation.y", numd(curTy), numd(dy), dur, 0.0, 0, 0);
        id_t scx = basicAnim("transform.scale.x", numd(curSX), numd(endSX), dur, 0.0, 0, 0);
        id_t scy = basicAnim("transform.scale.y", numd(curSY), numd(endSY), dur, 0.0, 0, 0);
        keepAnim(sx); keepAnim(sy); keepAnim(scx); keepAnim(scy);
        id_t tf = ceEaseCurve(0);
        if (sx) { if (tf) v1(sx, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sx, ns("modal.out.x")); }
        if (sy) { if (tf) v1(sy, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sy, ns("modal.out.y")); }
        if (scx) { if (tf) v1(scx, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", scx, ns("modal.out.scalex")); }
        if (scy) { if (tf) v1(scy, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", scy, ns("modal.out.scaley")); }
        { double gs = endSX * endSY; if (gs < 0.0016) gs = 0.0016;
          double rEnd = CE_MODAL_RADIUS / __builtin_sqrt(gs);
          double rMax = (cr.size.w < cr.size.h ? cr.size.w : cr.size.h) / 2.0;
          if (rEnd > rMax) rEnd = rMax;
          mD(layer, "setCornerRadius:", rEnd);
          id_t ra = basicAnim("cornerRadius", numd(CE_MODAL_RADIUS), numd(rEnd), dur, 0.0, 0, 0);
          if (ra) { if (tf) v1(ra, "setTimingFunction:", tf);
                    m2(layer, "addAnimation:forKey:", ra, ns("modal.out.corner")); } }
        modalParallax(card, dx, dy, dur, 0);   /* 返回视差同dismissModal */
    }
    freezeFadeOut(mask, dur);
    /* 退场期间 mask 保持交互拦截，连点不穿透下层 */
    scheduleRemove(mask, dur);
    ceAnimPinEnd();
}

/* 把视图中心换算到目标 view 坐标系；convertPoint 取不到则退回自身 frame 中心 */
static CGPoint_t centerInView(id_t v, id_t toView) {
    CGPoint_t z = { 0.0, 0.0 };
    if (!v) return z;
    CGRect_t f0 = frameOf(v);
    if (respondsTo(v, "convertPoint:toView:")) {
        CGPoint_t c0 = { f0.size.w / 2.0, f0.size.h / 2.0 };
        return ((CGPoint_t(*)(id_t, SEL_T, CGPoint_t, id_t))objc_msgSend)(v, S("convertPoint:toView:"), c0, toView);
    }
    CGRect_t f = frameOf(v);
    z.x = f.origin.x + f.size.w / 2.0;
    z.y = f.origin.y + f.size.h / 2.0;
    return z;
}

/* 记录触发控件中心（窗口坐标）。只存坐标：列表重建后旧视图已释放，存指针会野。 */
static void noteAnchor(id_t sender) {
    if (!sender || !respondsTo(sender, "window")) return;
    id_t win = m0(sender, "window");
    if (!win) return;
    CGRect_t f = respondsTo(sender,"bounds")?((CGRect_t(*)(id_t,SEL_T))objc_msgSend)(sender,S("bounds")):frameOf(sender); /* build387 按压缩放后frame小4%,锚点读bounds */
    CGPoint_t c = { f.size.w / 2.0, f.size.h / 2.0 };
    if (respondsTo(sender, "convertPoint:toView:"))
        c = ((CGPoint_t(*)(id_t, SEL_T, CGPoint_t, id_t))objc_msgSend)(sender, S("convertPoint:toView:"), c, win);
    g_anchorX = c.x; g_anchorY = c.y; g_anchorValid = 1; g_anchorAt = CACurrentMediaTime();
    /* 方向跟随:记触发控件整框(方案卡 overlay=整卡),展开/收回按此框缩放 */
    g_anchorRectValid = 0;
    if (respondsTo(sender, "convertRect:toView:")) {
        CGRect_t wr = ((CGRect_t(*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            sender, S("convertRect:toView:"), RECT(0, 0, f.size.w, f.size.h), win);
        if (wr.size.w > 0 && wr.size.h > 0) {
            g_anchorRX = wr.origin.x; g_anchorRY = wr.origin.y;
            g_anchorRW = wr.size.w; g_anchorRH = wr.size.h;
            g_anchorRectValid = 1;
        }
    }
}

/* 入场：遮罩淡入；卡片从锚点中心弹性放大展开到目标位置。anchor 为空时回退居中流体弹入 */
/* ai.p15 弹窗也要有阴影:卡片自身 masksToBounds=1 会把影裁掉,
   所以同层插一块只带圆角 shadowPath 的透明影板垫在卡下面,
   并跟着卡做同一套平移/缩放动画,展开收场全程影随卡走 */
extern void *CGPathCreateWithRoundedRect(CGRect_t, double, double, const void *);
extern void CGPathRelease(void *);
static id_t dbModalShadowAttach(id_t card) {
    if (!card) return NULL;
    id_t sup = m0(card, "superview");
    if (!sup) return NULL;
    CGRect_t cf = frameOf(card);
    if (cf.size.w < 20 || cf.size.h < 20) return NULL;
    id_t sh = m1(sup, "viewWithTag:", (id_t)(long)987004);
    if (!sh) {
        sh = initFrame(C("UIView"), cf);
        if (!sh) return NULL;
        v1Long(sh, "setTag:", 987004);
        v1(sh, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(sh, "setOpaque:", 0);
        vBool(sh, "setUserInteractionEnabled:", 0);
        if (respondsTo(sup, "insertSubview:belowSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                sup, S("insertSubview:belowSubview:"), sh, card);
        else v1(sup, "addSubview:", sh);
    } else {
        vR(sh, "setFrame:", cf);
        if (m0(sh, "superview") != sup &&
            respondsTo(sup, "insertSubview:belowSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                sup, S("insertSubview:belowSubview:"), sh, card);
    }
    id_t sl = m0(sh, "layer");
    if (!sl) return NULL;
    v1(sl, "setShadowColor:", m0(rgbd(0, 0, 0, 0.20), "CGColor"));
    vFloat(sl, "setShadowOpacity:", 1.0f);
    mD(sl, "setShadowRadius:", 16.0);
    vSize(sl, "setShadowOffset:", (CGSize_t){0, 6});
    { void *sp = CGPathCreateWithRoundedRect(
          RECT(0, 0, cf.size.w, cf.size.h), CE_MODAL_RADIUS, CE_MODAL_RADIUS, NULL);
      if (sp) { v1(sl, "setShadowPath:", (id_t)sp); CGPathRelease(sp); } }
    return sl;
}
static void presentModal(id_t mask, id_t card, id_t anchor) {
    /* 弹窗液态玻璃：旧版垫 0.97 不透明底衬把玻璃盖死=巨型白框（真机截图根因）。
       现只垫 0.18 透光雾保文字可读，折射透出；卡本身没玻璃的先补真玻璃。 */
    if (card) {
        if (!glassLayerOf(card))
            applyGlass(card, CE_MODAL_RADIUS, ceCard(), 0.10, 0, ceCard());
        CGRect_t cf0 = frameOf(card);
        /* 自测修复:同一卡反复打开只复用一层雾,禁止叠加变白/泄漏。
           只查直接子视图+独立tag987005(987002是主钮填充/图标叠层,递归查会误认内容层) */
        id_t backing = NULL;
        { id_t subs = m0(card, "subviews");
          unsigned long sn = subs ? countOf(subs) : 0;
          for (unsigned long si = 0; si < sn; si++) {
              id_t sv = atIndex(subs, si);
              if (sv && ((long(*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987005L) { backing = sv; break; }
          } }
        if (backing) { vR(backing, "setFrame:", RECT(0, 0, cf0.size.w, cf0.size.h)); }
        else {
        backing = initFrame(C("UIView"), RECT(0, 0, cf0.size.w, cf0.size.h));
        v1Long(backing, "setTag:", 987005L); /* CE_MODAL_BACKING_TAG 独立不撞987002 */
        v1(backing, "setBackgroundColor:", ceDynA(0.960,0.960,0.965,0.06, 0.200,0.230,0.300,0.18));   /* theme.dark 弹窗雾随主题 */ /* 中性灰雾0.06:旧蓝白0.18叠玻璃0.10=弹窗偏白偏蓝根因 */
        vBool(backing, "setUserInteractionEnabled:", 0);
        v1Long(backing, "setAutoresizingMask:", 18);
        id_t bl = m0(backing, "layer");
        if (bl) { mD(bl, "setCornerRadius:", CE_MODAL_RADIUS);
                  if (respondsTo(bl, "setCornerCurve:")) v1(bl, "setCornerCurve:", ns("continuous"));
                  vBool(bl, "setMasksToBounds:", 1); mD(bl, "setBorderWidth:", 0.0); }
        /* 垫在玻璃层之上、内容之下：玻璃在 index0，雾层 index1(下标钳到子视图数) */
        if (respondsTo(card, "insertSubview:atIndex:")) {
            unsigned long sc = countOf(m0(card, "subviews"));
            mCN(card, "insertSubview:atIndex:", backing, sc < 1 ? (long)sc : 1L);
        }
        }
        /* beta1弹窗四角统一圆角裁切(复用雾层路径也执行,不露矩形角) */
        vBool(card, "setClipsToBounds:", 1);
        id_t cl2 = m0(card, "layer");
        if (cl2) { mD(cl2, "setCornerRadius:", CE_MODAL_RADIUS);
                   if (respondsTo(cl2, "setCornerCurve:")) v1(cl2, "setCornerCurve:", ns("continuous"));
                   vBool(cl2, "setMasksToBounds:", 1);
                   mD(cl2, "setBorderWidth:", 0.0); }
    }
    /* build335:终值 frame 先定+预布局,影板先建,之后才 pin 起点
       起动画;建内容/布局耗时不再吃动画时钟,首帧不跳中段 */
    if (card && respondsTo(card, "layoutIfNeeded")) v0(card, "layoutIfNeeded");
    id_t shLayer = dbModalShadowAttach(card);   /* ai.p15 影板跟卡同动画 */
    ceAnimPinBegin();
    g_ceExpandUntil = g_ceAnimBeginPin + CE_TOOL_OPEN;
    fadeMaskIn(mask);
    ceIslandBadgeSync();   /* 弹窗截图也带岛位标记:标记压遮罩上层 */
    id_t layer = card ? m0(card, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) { ceAnimPinEnd(); return; }
    CGRect_t cr = frameOf(card);
    CGPoint_t cc = { cr.origin.x + cr.size.w / 2.0, cr.origin.y + cr.size.h / 2.0 };
    id_t sup = m0(card, "superview");
    /* 全部弹窗同网页版按钮动画:从触发按钮整框展开(任意大小,不再大卡
       才跟随/小按钮 0.35 中心弹),收起缩回同框;锚点过期不用,用后消费
       防陈旧锚点让无关弹窗飞错位 */
    int anchorFresh = g_anchorValid && (CACurrentMediaTime() - g_anchorAt) < 6.0;
    CGPoint_t ac = cc;
    if (anchor) ac = centerInView(anchor, sup);
    else if (anchorFresh) {
        ac.x = g_anchorX; ac.y = g_anchorY;
        if (sup) { CGRect_t sf = frameOf(sup); ac.x -= sf.origin.x; ac.y -= sf.origin.y; }
    }
    g_modalAnchorX = ac.x; g_modalAnchorY = ac.y; g_modalAnchorValid = 1;
    g_modalRectValid = 0;
    if (anchor && respondsTo(anchor, "convertRect:toView:")) {
        CGRect_t af = frameOf(anchor);
        CGRect_t ar = ((CGRect_t(*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            anchor, S("convertRect:toView:"), RECT(0, 0, af.size.w, af.size.h), sup);
        if (ar.size.w > 0 && ar.size.h > 0 &&
            ar.size.w < cr.size.w * 1.6 && ar.size.h < cr.size.h * 1.6) {
            g_modalRX = ar.origin.x; g_modalRY = ar.origin.y;
            g_modalRW = ar.size.w; g_modalRH = ar.size.h; g_modalRectValid = 1;
            ac.x = ar.origin.x + ar.size.w / 2.0; ac.y = ar.origin.y + ar.size.h / 2.0;
            g_modalAnchorX = ac.x; g_modalAnchorY = ac.y;
        }
    } else if (!anchor && anchorFresh && g_anchorRectValid &&
               g_anchorRW > 0 && g_anchorRH > 0 &&
               g_anchorRW < cr.size.w * 1.6 && g_anchorRH < cr.size.h * 1.6) {
        g_modalRX = g_anchorRX; g_modalRY = g_anchorRY;
        g_modalRW = g_anchorRW; g_modalRH = g_anchorRH;
        if (sup) { CGRect_t sf = frameOf(sup); g_modalRX -= sf.origin.x; g_modalRY -= sf.origin.y; }
        g_modalRectValid = 1;
        ac.x = g_modalRX + g_modalRW / 2.0; ac.y = g_modalRY + g_modalRH / 2.0;
        g_modalAnchorX = ac.x; g_modalAnchorY = ac.y;
    }
    g_anchorValid = 0; g_anchorRectValid = 0;   /* 锚点消费一次 */
    double dx = ac.x - cc.x, dy = ac.y - cc.y;
    int rectFollow = g_modalRectValid && cr.size.w > 0 && cr.size.h > 0;
    /* 无锚点居中弹窗(修复结果等):0.92 轻缩放+上浮14淡入,不再从0.10小点猛弹;
       有锚点整框/点跟随口径不变 */
    int pointFollow = !rectFollow && (fabs(dx) > 1.0 || fabs(dy) > 1.0);
    if (!rectFollow && !pointFollow) dy = 14.0;
    double startSX = rectFollow ? g_modalRW / cr.size.w : (pointFollow ? 0.10 : 0.92);
    double startSY = rectFollow ? g_modalRH / cr.size.h : (pointFollow ? 0.10 : 0.92);
    if (startSX < 0.04) startSX = 0.04; if (startSX > 1.0) startSX = 1.0;
    if (startSY < 0.04) startSY = 0.04; if (startSY > 1.0) startSY = 1.0;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        dx = 0.0; dy = 0.0; startSX = 1.0; startSY = 1.0;   /* RM 弹窗只淡入不缩放位移,圆角恒定 */
    }
    crumbLog("弹窗同网页按钮展开 anchor=%.0f,%.0f %.0fx%.0f -> %.0fx%.0f sx=%.3f sy=%.3f",
             g_modalRX, g_modalRY, g_modalRW, g_modalRH,
             cr.size.w, cr.size.h, startSX, startSY);
    /* ai.db104 打开动画参考网页版展开:卡片本体同网页窗整框展开+
       opacity 0->1 同时长同曲线,模型层定格1动画移除不回弹;
       遮罩淡入同轨,展开像网页版从锚点长出来不硬显 */
    ceModalClearAnims(layer, 1);
    { double curOp = cePresVal(layer, "opacity", 0.0);
      if (curOp < 0.0 || curOp > 1.0) curOp = 0.0;
      vFloat(layer, "setOpacity:", 1.0f);
      id_t opa = basicAnim("opacity", numd(curOp), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0);
      if (opa) { id_t tf0 = ceEaseCurve(1);
                 if (tf0) v1(opa, "setTimingFunction:", tf0);
                 m2(layer, "addAnimation:forKey:", opa, ns("modal.opacity")); } }
    double curTx = cePresVal(layer, "transform.translation.x", dx);
    double curTy = cePresVal(layer, "transform.translation.y", dy);
    int midOut = fabs(curTx) > 0.5 || fabs(curTy) > 0.5;
    if (midOut && !UIAccessibilityIsReduceMotionEnabled()) { dx = curTx; dy = curTy; }
    id_t sx = basicAnim("transform.translation.x", numd(dx), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);
    id_t sy = basicAnim("transform.translation.y", numd(dy), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);
    keepAnim(sx); keepAnim(sy);
    id_t tf = ceEaseCurve(1);
    if (sx) { if (tf) v1(sx, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sx, ns("modal.x")); }
    if (sy) { if (tf) v1(sy, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sy, ns("modal.y")); }
    if (shLayer) {   /* ai.p15 影板同步平移 */
        id_t sx2 = basicAnim("transform.translation.x", numd(dx), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);
        id_t sy2 = basicAnim("transform.translation.y", numd(dy), numd(0.0), CE_TOOL_OPEN, 0.0, 0, 0);
        if (sx2) { if (tf) v1(sx2, "setTimingFunction:", tf); m2(shLayer, "addAnimation:forKey:", sx2, ns("modal.x")); }
        if (sy2) { if (tf) v1(sy2, "setTimingFunction:", tf); m2(shLayer, "addAnimation:forKey:", sy2, ns("modal.y")); }
    }
    /* 优雅展开:从来源卡整框非等比单调展开到1.0,无过冲回弹 */
    for (int axis = 0; axis < 2; axis++) {
        double curS = cePresVal(layer, axis ? "transform.scale.y" : "transform.scale.x",
                                axis ? startSY : startSX);
        if (curS > 0.01 && curS < 0.999 &&
            !UIAccessibilityIsReduceMotionEnabled()) { if (axis) startSY = curS; else startSX = curS; }
        id_t sc = basicAnim(axis ? "transform.scale.y" : "transform.scale.x",
                            numd(axis ? startSY : startSX), numd(1.0), CE_TOOL_OPEN, 0.0, 0, 0);
        if (sc) {
            if (tf) v1(sc, "setTimingFunction:", tf);
            keepAnim(sc);
            m2(layer, "addAnimation:forKey:", sc, ns(axis ? "modal.scaley" : "modal.scalex"));
        }
        if (shLayer) {   /* ai.p15 影板同步缩放,影跟卡齐长 */
            id_t sc2 = basicAnim(axis ? "transform.scale.y" : "transform.scale.x",
                                 numd(axis ? startSY : startSX), numd(1.0),
                                 CE_TOOL_OPEN, 0.0, 0, 0);
            if (sc2) { if (tf) v1(sc2, "setTimingFunction:", tf);
                       m2(shLayer, "addAnimation:forKey:", sc2,
                          ns(axis ? "modal.scaley" : "modal.scalex")); }
        }
    }
    /* 圆角跟随(同网页版):缩放把固定圆角等比缩没,cornerRadius 反向补偿
       同曲线动画,全程视觉圆角恒约 CE_MODAL_RADIUS,不先直角后变圆 */
    { double gs = startSX * startSY; if (gs < 0.0016) gs = 0.0016;
      double rFrom = CE_MODAL_RADIUS / (gs > 0 ? __builtin_sqrt(gs) : 1.0);
      double rMax = (cr.size.w < cr.size.h ? cr.size.w : cr.size.h) / 2.0;
      if (rFrom > rMax) rFrom = rMax;
      mD(layer, "setCornerRadius:", CE_MODAL_RADIUS);
      if (respondsTo(layer, "setCornerCurve:")) v1(layer, "setCornerCurve:", ns("continuous"));
      if (respondsTo(layer, "setMaskedCorners:")) v1Long(layer, "setMaskedCorners:", 15);
      vBool(layer, "setMasksToBounds:", 1);
      id_t ra = basicAnim("cornerRadius", numd(rFrom), numd(CE_MODAL_RADIUS),
                          CE_TOOL_OPEN, 0.0, 0, 0);
      if (ra) { if (tf) v1(ra, "setTimingFunction:", tf);
                m2(layer, "addAnimation:forKey:", ra, ns("modal.corner")); } }
    modalParallax(card, dx, dy, CE_TOOL_OPEN, 1);   /* 弹窗/子页打开视差 */
    ceAnimPinEnd();
}

/* 退场：卡片缩回锚点、遮罩淡出；结束后延迟对齐动画时长再移除 mask，避免回弹/硬切 */
static void dismissModal(id_t mask, id_t card, id_t anchor) {
    if (!ceIsView(mask)) return; /* crash.writeid2 同fadeMaskOut */
    if (!ceIsView(card)) card=NULL;
    if (!ceIsView(anchor)) anchor=NULL;
    modalExitingSet(mask); /* modal.relay crash.writeid retain持有 */
    { id_t ml0 = m0(mask, "layer");
      if (ml0 && respondsTo(ml0, "setZPosition:"))
          mD(ml0, "setZPosition:", 0.0); }
    if (respondsTo(mask, "endEditing:")) vBool(mask, "endEditing:", 1);   /* beta1同fadeMaskOut */
    if (card) vBool(card, "setUserInteractionEnabled:", 0);   /* beta1退场隐形钮不可连点,mask仍拦截下层 */
    double dur = CE_TOOL_CLOSE;   /* 慢慢缩小缩回锚点,不整窗直接消失 */
    ceAnimPinBegin();   /* build335 退场同批单起点 */
    id_t layer = card ? m0(card, "layer") : NULL;
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        CGRect_t cr = frameOf(card);
        CGPoint_t cc = { cr.origin.x + cr.size.w / 2.0, cr.origin.y + cr.size.h / 2.0 };
        id_t sup = m0(card, "superview");
        CGPoint_t ac = anchor ? centerInView(anchor, sup) : cc;
        if (!anchor && g_modalAnchorValid) {
            ac.x = g_modalAnchorX; ac.y = g_modalAnchorY;
        } else if (!anchor && g_anchorValid) {
            ac.x = g_anchorX; ac.y = g_anchorY;
            if (sup) { CGRect_t sf = frameOf(sup);
                       ac.x -= sf.origin.x; ac.y -= sf.origin.y; }
        }
        double dx = ac.x - cc.x, dy = ac.y - cc.y;
        /* 收回方向跟随:缩回来源卡整框,中心+宽高同时对齐卡片 */
        if (anchor && respondsTo(anchor, "convertRect:toView:")) {
            CGRect_t af = frameOf(anchor);
            CGRect_t ar = ((CGRect_t(*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                anchor, S("convertRect:toView:"), RECT(0, 0, af.size.w, af.size.h), sup);
            if (ar.size.w > 0 && ar.size.h > 0) {
                g_modalRX = ar.origin.x; g_modalRY = ar.origin.y;
                g_modalRW = ar.size.w; g_modalRH = ar.size.h; g_modalRectValid = 1;
            }
        }
        int rectFollow = g_modalRectValid && g_modalRW > 0 && g_modalRH > 0
                      && cr.size.w > 0 && cr.size.h > 0;
        if (rectFollow) {
            ac.x = g_modalRX + g_modalRW / 2.0; ac.y = g_modalRY + g_modalRH / 2.0;
            dx = ac.x - cc.x; dy = ac.y - cc.y;
        }
        /* 居中弹窗退场:0.92轻收缩+下沉10+遮罩淡出,与入场对称不缩成小点 */
        int pointFollow = !rectFollow && (fabs(dx) > 1.0 || fabs(dy) > 1.0);
        if (!rectFollow && !pointFollow) dy = 10.0;
        double endSX = rectFollow ? g_modalRW / cr.size.w : (pointFollow ? 0.10 : 0.92);
        double endSY = rectFollow ? g_modalRH / cr.size.h : (pointFollow ? 0.10 : 0.92);
        if (endSX < 0.04) endSX = 0.04; if (endSX > 1.0) endSX = 1.0;
        if (endSY < 0.04) endSY = 0.04; if (endSY > 1.0) endSY = 1.0;
        if (UIAccessibilityIsReduceMotionEnabled()) {
            dx = 0.0; dy = 0.0; endSX = 1.0; endSY = 1.0;   /* RM 只淡出 */
        }
        /* 3.4 绑定弹窗关闭闪屏根因：旧版只定格卡片、没定格 mask 模型层，
           mask 淡出动画结束被移除后 opacity 回弹 1，定时移除迟到一帧
           整块压暗遮罩原样闪现。现卡片只动 transform，mask 统一 freezeFadeOut。 */
        ceModalClearAnims(layer, 0);
        double curTx = cePresVal(layer, "transform.translation.x", 0.0);
        double curTy = cePresVal(layer, "transform.translation.y", 0.0);
        double curSX = cePresVal(layer, "transform.scale.x", 1.0);
        double curSY = cePresVal(layer, "transform.scale.y", 1.0);
        if (curSX < 0.01 || curSX > 1.5) curSX = 1.0;
        if (curSY < 0.01 || curSY > 1.5) curSY = 1.0;
        id_t sx = basicAnim("transform.translation.x", numd(curTx), numd(dx), dur, 0.0, 0, 0);
        id_t sy = basicAnim("transform.translation.y", numd(curTy), numd(dy), dur, 0.0, 0, 0);
        id_t scx = basicAnim("transform.scale.x", numd(curSX), numd(endSX), dur, 0.0, 0, 0);
        id_t scy = basicAnim("transform.scale.y", numd(curSY), numd(endSY), dur, 0.0, 0, 0);
        keepAnim(sx); keepAnim(sy); keepAnim(scx); keepAnim(scy);
        id_t tf = ceEaseCurve(0);
        if (sx) { if (tf) v1(sx, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sx, ns("modal.out.x")); }
        if (sy) { if (tf) v1(sy, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", sy, ns("modal.out.y")); }
        if (scx) { if (tf) v1(scx, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", scx, ns("modal.out.scalex")); }
        if (scy) { if (tf) v1(scy, "setTimingFunction:", tf); m2(layer, "addAnimation:forKey:", scy, ns("modal.out.scaley")); }
        /* ai.db104 关闭动画参考网页版缩回:卡片本体 opacity->0.002
           同缩回时长曲线,模型层定格0.002定时迟到不回弹闪现 */
        { double curOp = cePresVal(layer, "opacity", 1.0);
          if (curOp < 0.0 || curOp > 1.0) curOp = 1.0;
          vFloat(layer, "setOpacity:", 0.002f);
          id_t opa = basicAnim("opacity", numd(curOp), numd(0.002), dur, 0.0, 0, 0);
          if (opa) { if (tf) v1(opa, "setTimingFunction:", tf);
                     m2(layer, "addAnimation:forKey:", opa, ns("modal.out.opacity")); } }
        { double gs = endSX * endSY; if (gs < 0.0016) gs = 0.0016;
          double rEnd = CE_MODAL_RADIUS / __builtin_sqrt(gs);
          double rMax = (cr.size.w < cr.size.h ? cr.size.w : cr.size.h) / 2.0;
          if (rEnd > rMax) rEnd = rMax;
          mD(layer, "setCornerRadius:", rEnd);
          id_t ra = basicAnim("cornerRadius", numd(CE_MODAL_RADIUS), numd(rEnd), dur, 0.0, 0, 0);
          if (ra) { if (tf) v1(ra, "setTimingFunction:", tf);
                    m2(layer, "addAnimation:forKey:", ra, ns("modal.out.corner")); } }
    }
    if (card) { /* 返回视差:卡内内容慢于卡片退场 */
        CGRect_t cr2 = frameOf(card);
        modalParallax(card, g_modalAnchorValid ? g_modalAnchorX - (cr2.origin.x + cr2.size.w/2.0) : 0.0,
                      g_modalAnchorValid ? g_modalAnchorY - (cr2.origin.y + cr2.size.h/2.0) : 10.0, dur, 0);
    }
    freezeFadeOut(mask, dur);
    /* 退场期间 mask 保持交互拦截，连点不穿透到下层按钮误触发 */
    scheduleRemove(mask, dur);
    ceAnimPinEnd();
}

/* 面板入场：统一走锚点转场（旧入口保留，内部收口） */
static void slideIn(id_t view, double rise) {
    (void)rise;
    if (!view) return;
    presentModal(m0(view, "superview"), view, NULL);
}

static void topFeedback(id_t v) { tapFeedback(v); }

/* 点按反馈：缩一下再弹回 */
static void tapFeedback(id_t view) {
    id_t layer = view ? m0(view, "layer") : NULL;
    if (!layer) return;
    id_t cls = K("CAKeyframeAnimation");
    if (!cls || !respondsTo(cls, "animationWithKeyPath:")) return;
    if (!respondsTo(layer, "addAnimation:forKey:")) return;
    id_t a = m1(cls, "animationWithKeyPath:", ns("transform.scale"));
    if (!a) return;
    ceAnim120(a);
    id_t vals[3]; vals[0] = numd(1.0); vals[1] = numd(0.97); vals[2] = numd(1.0);
    v1(a, "setValues:", arrOf(vals, 3));
    /* keyTimes 非等分:快压慢回,谷底速度连续不顿挫 */
    { id_t kt[3]; kt[0] = numd(0.0); kt[1] = numd(0.35); kt[2] = numd(1.0);
      v1(a, "setKeyTimes:", arrOf(kt, 3)); }
    mD(a, "setDuration:", CE_TOOL_PRESS);   /* 按压档0.16 */
    mD(a, "setBeginTime:", ceAnimBeginTime(0.0));
    { id_t tf = ceEaseCurve(0); if (tf) v1(a, "setTimingFunction:", tf); }
    m2(layer, "addAnimation:forKey:", a, ns("tap"));
}

/* 选中特效:完全照抄「+」快捷功能面板的勾选反馈——
   果冻 CAKeyframe transform.scale 1→1.07→0.97→1.02→1(选中0.36/取消0.24)
   + 点按处粒子短簇(与面板格 touchDown 同一套 dbBarParticleAt) */
static id_t g_musePage;   /* 定义在 24,此处前向声明用于粒子坐标宿主 */
static void pickFxSel(id_t view, int on) {
    if (!view) return;
    id_t layer = m0(view, "layer");
    if (layer && respondsTo(layer, "addAnimation:forKey:") &&
        !UIAccessibilityIsReduceMotionEnabled()) {
        /* ai.db101 同工具栏选中口径:animationWithKeyPath+keyTimes+
           曲线+120帧+同步起点,旧版无keyTimes等分硬拐+forwards残留 */
        id_t kf = m1(K("CAKeyframeAnimation"), "animationWithKeyPath:",
                     ns("transform.scale"));
        if (kf) {
            id_t vals[5], kts[5];
            double tv[5] = {1.0, 1.07, 0.97, 1.02, 1.0};
            double kv[5] = {0.0, 0.32, 0.58, 0.80, 1.0};
            for (int k = 0; k < 5; k++) { vals[k] = numd(tv[k]); kts[k] = numd(kv[k]); }
            v1(kf, "setValues:", arrOf(vals, 5));
            v1(kf, "setKeyTimes:", arrOf(kts, 5));
            ceAnim120(kf);
            mD(kf, "setDuration:", on ? CE_TOOL_SELECT_ON : CE_TOOL_SELECT_OFF);   /* ai.db102 选中果冻同工具栏格 */
            mD(kf, "setBeginTime:", ceAnimBeginTime(0.0));
            { id_t tf = ceEaseCurve(on ? 1 : 0);
              if (tf) v1(kf, "setTimingFunction:", tf); }
            vBool(kf, "setRemovedOnCompletion:", 1);
            m2(layer, "addAnimation:forKey:", kf, ns("quick.pick.jelly"));
        }
        /* ai.db101 图标选中抖动照快捷工具编辑抖动参数:选中幅0.055/
           未选0.035,半幅对称,0.13s往返easeInOut慢帧;图标非编辑态
           只抖2个往返落稳,不无限抖 */
        double amp = on ? 0.055 : 0.035;
        id_t rot = basicAnim("transform.rotation.z", numd(-amp / 2.0),
                             numd(amp / 2.0), 0.13, 0.0, 1, 2.0);
        if (rot) {
            keepAnim(rot);
            ceAnimSlow(rot);
            id_t tf = m1(K("CAMediaTimingFunction"), "functionWithName:",
                         ns("easeInEaseOut"));
            if (tf) v1(rot, "setTimingFunction:", tf);
            vBool(rot, "setRemovedOnCompletion:", 1);
            m2(layer, "addAnimation:forKey:", rot, ns("quick.jiggle"));
        }
    }
    /* ai.db101 粒子照快捷工具:只选中爆发(取消不发),减弱动态不发;
       参数同点按短簇 angle-1.5708 spin3.2 停0.22 */
    if (on && !UIAccessibilityIsReduceMotionEnabled() &&
        g_musePage && respondsTo(view, "convertPoint:toView:")) {
        CGPoint_t p = ((CGPoint_t (*)(id_t, SEL_T, CGPoint_t, id_t))objc_msgSend)(
            view, S("convertPoint:toView:"),
            (CGPoint_t){frameOf(view).size.w / 2.0, frameOf(view).size.h / 2.0}, g_musePage);
        dbBarParticleAt(p.x, p.y, -1.5708, 3.2);
        dbBarParticleStopLater(0.22);
    }
}

/* 错误提示：水平左右抖动两下 */
static void shakeView(id_t view) {
    id_t layer = view ? m0(view, "layer") : NULL;
    if (!layer || !respondsTo(layer, "addAnimation:forKey:")) return;
    id_t cls = K("CAKeyframeAnimation");
    if (!cls) return;
    id_t a = m1(cls, "animationWithKeyPath:", ns("transform.translation.x"));
    if (!a) return;
    id_t vals[6];
    vals[0] = numd(0.0); vals[1] = numd(-7.0); vals[2] = numd(7.0);
    vals[3] = numd(-5.0); vals[4] = numd(5.0); vals[5] = numd(0.0);
    ceAnim120(a);
    v1(a, "setValues:", arrOf(vals, 6));
    { id_t kt[6]; double tv[6] = {0.0, 0.18, 0.38, 0.58, 0.78, 1.0};
      for (int i = 0; i < 6; i++) kt[i] = numd(tv[i]);
      v1(a, "setKeyTimes:", arrOf(kt, 6)); }
    mD(a, "setDuration:", 0.42);   /* 一遍衰减抖完,不重复两遍拖沓 */
    mD(a, "setBeginTime:", ceAnimBeginTime(0.0));
    id_t tf = ceEaseCurve(0);
    if (tf) v1(a, "setTimingFunction:", tf);
    m2(layer, "addAnimation:forKey:", a, ns("shake"));
}
