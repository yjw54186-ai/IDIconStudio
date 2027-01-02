/* ==================== 3.0 新核心接线（36b） ====================
   DualAIChat 新实现（src/dualchat 独立编译单元）经 C API 挂载到
   Chat 容器；宿主只保留 UI 与控件。三卡堆叠框架原样保留，只换内容：
   中卡=新聊天消息表、左卡=六 AI 通用左侧页（sideItems+历史对话）、
   右卡=原通用工具页。玻璃/动画套现有体系，不换风格不砍动画。
   C 组桩说明：dbProxyProbe/dbProxyMaskSync/dbProxyEvent（代理蒙版已删，
   登录态由网页桥判定）、dbEvalFwdIdle（24 内空实现）、dbHistLayoutSync
   （消息表自理贴底）、dbContainerPause（托盘暂停语义）、loginExport/
   Import（26 改走 WKWebsiteDataStore cookie）。 */
static id_t g_daVC[14];           /* 七家保活+槽位7茶话会第二账号+槽位8..13 Muse多角色窗口(隐藏,不进切换/左卡) */
static int g_daCur = -1;          /* 当前 AI 下标，-1 未载入 */
static int g_daCurLoaded;
static char *g_daDraft[7];        /* 每 AI 输入草稿（切换保留） */
static int g_daWebAuto;           /* 网页层自动展开（登录/云电脑） */
static char g_daNote[7][220];     /* build240 每AI状态note隔离,切换不串台 */
static int g_daOutcome[7];        /* build240 每AI发送结果隔离 */
static void dbLeftCardRefresh(void);
static void daToggleCapsulesRefresh(void);
static id_t daVCEnsure(int idx);
static void daStateSyncToHost(int idx);

static const char *daKeyOf(int idx) {
    static const char *keys[14] = { "muse", "doubao", "deepseek",
                                   "kimi", "gemini", "chatgpt", "qianwen",
                                   "muse-group", "muse-role-deepseek",
                                   "muse-role-kimi", "muse-role-gemini",
                                   "muse-role-chatgpt", "muse-role-qianwen",
                                   "muse-role-muse" };
    return (idx >= 0 && idx < 14) ? keys[idx] : "muse";
}
static void daLoadCur(void) {
    if (g_daCurLoaded) return;
    g_daCurLoaded = 1;
    g_daCur = 0;
    storeEnsureOpen();
    if (storeReady()) {
        long len = 0;
        char *txt = storeKvGet("chat3", "cur_ai", &len);
        if (txt) {
            int v = atoi(txt);
            if (v >= 0 && v < 7) g_daCur = v;
            free(txt);
        }
        for (int i = 0; i < 7; i++) {
            char key[40];
            snprintf(key, sizeof(key), "draft_%s", daKeyOf(i));
            long dl = 0;
            char *d = storeKvGet("chat3", key, &dl);
            if (d && d[0]) g_daDraft[i] = d; else free(d);
        }
    }
}
static void daSaveCur(void) {
    storeEnsureOpen();
    if (!storeReady()) return;
    char buf[16];
    snprintf(buf, sizeof(buf), "%d", g_daCur);
    ids_kv_set(g_store, "chat3", "cur_ai", buf, strlen(buf));
}
static void daSaveDraft(int idx) {
    if (idx < 0 || idx >= 7) return;
    storeEnsureOpen();
    if (!storeReady()) return;
    char key[40];
    snprintf(key, sizeof(key), "draft_%s", daKeyOf(idx));
    const char *d = g_daDraft[idx] ? g_daDraft[idx] : "";
    ids_kv_set(g_store, "chat3", key, d, strlen(d));
}
static int aiCurIdx(void) { daLoadCur(); return g_daCur; }
static const char *aiCurName(void) {
    return kMxAssistants[aiCurIdx()].name;
}
static int aiAnyBusy(void) {
    double now = caNow();
    for (int i = 0; i < 7; i++) if (g_aiStateGen[i]) {
        double genAge = g_aiStateGenAt253[i] > 0
                      ? now - g_aiStateGenAt253[i] : 0;
        /* 按进展判不按总时长硬杀:VC 转发桥 lastProgressAt443/
           bridgeGenerating443,还在出字/心跳的长回复不自清;
           无进展 60s 自清(生成心跳在但正文静默放宽 120s 同附件
           期待口径),绝对上限 30 分钟防卡死。无进展证据时以
           生成起点为最近进展代理。 */
        double progAge = genAge;
        int bridgeGen = 0;
        id_t vc = g_daVC[i];
        if (vc && ceSafeSel(vc, "hostProgressAge443")) {
            double a = mDouble(vc, "hostProgressAge443");
            if (a >= 0) progAge = a;
            bridgeGen = ceSafeSel(vc, "hostBridgeGenerating443") &&
                        mBool0(vc, "hostBridgeGenerating443");
        }
        double limit = bridgeGen ? 120.0 : 60.0;
        if (genAge > 1800.0 || progAge > limit) {
            g_aiStateGen[i] = 0;
            g_aiStateGenAt253[i] = 0;
            crumbLog("生成忙无进展自清 ai=%d progAge=%.0f genAge=%.0f",
                     i, progAge, genAge);
            continue;
        }
        return 1;
    }
    return g_dbSendPhase != 0;
}
/* DAChatViewController 实例（类在 dualchat 编译单元，运行时查找） */
static id_t daVCEnsure(int idx) {
    if (idx < 0 || idx >= 14) idx = 0; /* 7=第二账号,8..13=Muse多角色窗口 */
    if (g_daVC[idx]) return g_daVC[idx];
    id_t regCls = K("DAProviderRegistry");
    id_t vcCls = K("DAChatViewController");
    if (!regCls || !vcCls) {
        crumbLog("新核心类缺失 reg=%p vc=%p", (void *)regCls, (void *)vcCls);
        return NULL;
    }
    id_t provider = NULL;
    if (idx == 7) {
        /* 第二账号 provider:独立持久化 dataStore 隔离 cookie */
        if (respondsTo(regCls, "groupMuseProvider"))
            provider = m0(regCls, "groupMuseProvider");
    } else if (idx >= 8) {
        /* Muse 多角色窗口:固定第二账号 store(老大独立旁聊+五职位
           旁聊),与主私聊 cookie/会话天然隔离;网页在线判定认
           groupMuse(第二账号),同口径。build481:480 走主账号
           且旁聊没切成,群派活串进主聊天。 */
        static const char *roleKeys[6] = { "deepseek", "kimi", "gemini",
                                           "chatgpt", "qianwen", "muse" };
        int useGroup = 1; /* 第二账号 store 隔离 */
        if (respondsTo(regCls, "roleMuseProviderForKey:useGroupStore:"))
            provider = ((id_t (*)(id_t, SEL_T, id_t, int))objc_msgSend)(
                regCls, S("roleMuseProviderForKey:useGroupStore:"),
                ns(roleKeys[idx - 8]), useGroup);
    } else {
        id_t providers = m0(regCls, "allProviders");
        provider = providers && countOf(providers) > (unsigned long)idx
                  ? atIndex(providers, (unsigned long)idx) : NULL;
    }
    if (!provider) return NULL;
    id_t vc = m0(vcCls, "alloc");
    vc = ((id_t (*)(id_t, SEL_T, id_t, long))objc_msgSend)(
        vc, S("initWithProvider:aiIdx:"), provider, (long)idx);
    if (!vc) return NULL;
    v0(vc, "retain");
    g_daVC[idx] = vc;
    return vc;
}
static id_t daVCView(int idx) {
    id_t vc = daVCEnsure(idx);
    return vc ? m0(vc, "view") : NULL;
}
static void daVCActivate(int idx) {
    id_t vc = daVCEnsure(idx);
    if (vc) v0(vc, "activate");
}
static void daVCDeactivate(int idx) {
    if (idx >= 0 && idx < 14 && g_daVC[idx]) v0(g_daVC[idx], "deactivate");
}
/* 中卡挂载：消息表整页铺满（inset 让位悬浮头/快捷栏/输入框），
   宿主旧滚动区隐藏（保留作布局参照，不再显示旧气泡）。 */
void daCoreMountChat(void) {
    daLoadCur();
    if (!g_musePage) return;
    if (g_dbChatScroll) vBool(g_dbChatScroll, "setHidden:", 1);
    for (int i = 0; i < 7; i++) {
        if (!g_daVC[i]) continue;
        id_t v = m0(g_daVC[i], "view");
        if (v && m0(v, "superview") == g_musePage && i != g_daCur)
            vBool(v, "setHidden:", 1);
    }
    /* perf470 核心重挂载去重:同AI同尺寸同主题且视图已挂载时只激活,
       不重跑背景卡/布局/左右卡刷新+挂载日志(日志57次);主题/尺寸/
       AI任一变化走全量挂载,切回自愈口径不变 */
    { static id_t lastMountView470; static int lastMountAi470 = -1;
      static long lastMountSig470;
      id_t curView470 = daVCView(g_daCur);
      long sig470 = g_ceThemeGen297 * 1000000L +
          (long)(g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w) * 1000L +
          (long)(g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h);
      if (curView470 && curView470 == lastMountView470 &&
          g_daCur == lastMountAi470 && sig470 == lastMountSig470 &&
          m0(curView470, "superview") == g_musePage) {
          vBool(curView470, "setHidden:", 0);
          daVCActivate(g_daCur);
          aiChromeRefresh(); dbLeftCardRefresh(); /* 头部/左卡仍同步,不 stale */
          return;
      }
      lastMountView470 = curView470; lastMountAi470 = g_daCur;
      lastMountSig470 = sig470; }
    bgInstallChatCard(g_musePage, 1, g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w,
                      g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h); /* build280 评审:中卡挂载即补图,不等左右滑 */
    id_t view = daVCView(g_daCur);
    if (!view) return;
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    double H = g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h;
    vR(view, "setFrame:", RECT(0, 0, W, H));
    vBool(view, "setHidden:", 0);
    /* build182 DeepSeek1 挂载一次:重复add/insert触发全树布局=不跟手;
       同view已挂只切hidden/alpha,不再insert/重接手势 */
    static id_t mountedView = NULL;
    int freshMount = (mountedView != view || m0(view, "superview") != g_musePage);
    if (freshMount) {
        if (m0(view, "superview") != g_musePage)
            v1(g_musePage, "addSubview:", view);
        if (g_dbChatScroll && respondsTo(g_musePage, "insertSubview:aboveSubview:"))
            ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                g_musePage, S("insertSubview:aboveSubview:"), view, g_dbChatScroll);
        mountedView = view;
    }
    if (respondsTo(view, "setNeedsLayout")) v0(view, "setNeedsLayout"); /* build253 切主题后回Chat整页白:强制layout读主题代次 */
    daVCActivate(g_daCur);
    /* 3.0 三卡手势接通:新消息表整页铺满,其滚动pan若不等三卡pan判定,
       横滑会被表滚动独占吞掉(kbSimultaneous对drawer pan返回0),
       左右滑永不began。旧主滚动有dbDrawerScrollRequireFail接线,
       新表必须同口径:表pan等drawer pan/vpan失败才滚(纵向drawer
       shouldBegin失败→表正常竖滚;横向drawer赢→三卡滑)。 */
    { id_t vc = g_daVC[g_daCur];
      id_t table = vc ? m0(vc, "hostScrollView") : NULL;
      if (table && freshMount) { /* 手势只接一次 */
          g_daTableScroll = table;
          if (respondsTo(table, "setDirectionalLockEnabled:"))
              vBool(table, "setDirectionalLockEnabled:", 1);
          id_t panMid = dbDrawerPanAttach(g_musePage);
          id_t vpanMid = dbStackVPanAttach(g_musePage);
          dbDrawerScrollRequireFail(table, panMid);
          dbDrawerScrollRequireFail(table, vpanMid);
      } }
    daCoreLayoutChat();
    aiChromeRefresh();
    dbLeftCardRefresh();
    crumbLog("3.0新核心挂载 ai=%s", aiCurName());
}
void daCoreLayoutChatAnim305(double dur305);
void daCoreLayoutChat(void) { daCoreLayoutChatAnim305(0); }
void daCoreLayoutChatAnim305(double dur305) { /* build305 气泡过渡同拍 */
    if (!g_musePage) return;
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    double H = g_dbPageH > 0 ? g_dbPageH : screenBounds().size.h;
    id_t vc = (g_daCur >= 0 && g_daCur < 7) ? g_daVC[g_daCur] : NULL;
    if (!vc) return;
    id_t view = m0(vc, "view");
    if (view) vR(view, "setFrame:", RECT(0, 0, W, H));
    ((void (*)(id_t, SEL_T, double, double, double))objc_msgSend)(
        vc, S("setHostTopInset:bottomInset:animDuration:"),
        g_dbTopInset, g_dbBottomInset, dur305);
    if (g_dbWebVisible) {
        /* 网页层在悬浮头下展开（同旧 dbWebFrameShown 顶边口径） */
        double webY = ceHeaderTitleY(H) + 60.0;
        /* 2.6 dbWebFrameShown原口径:x12宽W-24,底边停快捷栏上方8 */
        double webBottom = H - g_dbBottomInset - 4.0;
        /* build348 塌陷钳制:bottomInset被面板抬升/键盘陈旧态污染时
           webBottom被算到快捷栏抬升位只剩160截。无键盘合法底边
           不得高于H-232(同24工具卡回退口径);有键盘也保240高。 */
        if (webBottom < H - 232.0) webBottom = H - 232.0;
        double webH = webBottom - webY; if (webH < 240.0) webH = 240.0;
        CGRect_t wf = RECT(12, webY, W - 24, webH);
        ((void (*)(id_t, SEL_T, CGRect_t))objc_msgSend)(
            vc, S("hostLayoutWebLayer:"), wf);
    }
}
static void museEnsure(void) {
    daLoadCur();
    if (!g_museBuilt) { museBuildLazy(); }
    else daCoreMountChat();
    dbAvatarWebLoad(0);   /* build226 抄 beta1 db119 museEnsure 原行:双浏览器头像与主窗并行加载,共用登录态(sixai 新核心 museEnsure 漏抄,头像浏览器建了从没加载) */
}
static void dbChatRender(int scrollBottom) {
    (void)scrollBottom;
    daCoreLayoutChat();
}
static void dbScrapeSoon(double delay) {
    (void)delay;
    id_t vc = g_daVC[aiCurIdx()];
    if (vc) v0(vc, "hostRefresh");
}

/* 网页层（登录/云电脑/blob）显隐：宿主右上「网页版/收起」同位互换 */
/* build186 恢复 2.6 原版 dbTopCapWebSync(27-muse-web-messages 原代码
   原参数,不改):网页展开头像+名状态胶囊整组绕胶囊中心缩小0.86+
   上移34+淡出,收起沿竖轴落回;时长/曲线与网页版同一套
   (CE_ANIM_OPEN/CLOSE + ceEaseCurve,basicAnim钉120帧)。
   3.0 适配仅组员:静态官方头像替代头像WebView,底圈终态alpha0.35。 */
static int g_dbTopCapGen;
static void dbTopCapWebSync(int webOn, int animate) {
    int gen = ++g_dbTopCapGen; (void)gen;
    id_t grp[10] = { g_dbTopCap, g_dbTitleLabel, g_dbStatus,
                    g_dbTopSubTap, g_dbAvatarConnBadge,
                    g_dbTitleAvatar, g_dbAvatarBackdrop,
                    g_dbAvatarRing, g_dbAvatarDot, g_dbAvatarTap };
    if (!g_dbTopCap) return;
    CGRect_t capF = frameOf(g_dbTopCap);
    double gx = capF.origin.x + capF.size.w / 2.0;
    double gy = capF.origin.y + capF.size.h / 2.0;
    const double hideScale = 0.86;
    const double hideDy = -34.0;
    double dur = webOn ? CE_ANIM_OPEN : CE_ANIM_CLOSE;
    id_t tf = ceEaseCurve(webOn ? 1 : 0);
    for (int i = 0; i < 10; i++) {
        id_t v = grp[i];
        if (!v) continue;
        /* build422 头像容器已被webui overlay托管(不在原生聊天页)时,
           原生头部退让动画不得写它alpha/变换,否则实时头像恒0.01
           且网页rect去重不再重报,永远恢复不了 */
        if (v == g_dbTitleAvatar && g_wuiAvatarOn &&
            m0(v, "superview") != g_musePage) continue;
        int isBadge = (v == g_dbAvatarConnBadge);
        if (isBadge && !webOn && g_dbBadgeKind < 0) {
            vBool(v, "setHidden:", 1);
            continue;
        }
        CGRect_t fr = frameOf(v);
        double cx = fr.origin.x + fr.size.w / 2.0;
        double cy = fr.origin.y + fr.size.h / 2.0;
        double dx = (gx - cx) * (1.0 - hideScale);
        double dy = (gy - cy) * (1.0 - hideScale) + hideDy;
        vBool(v, "setHidden:", 0);
        mD(v, "setAlpha:", v == g_dbAvatarRing ? 0.0
             : v == g_dbTitleAvatar ? (webOn ? 0.01 : 1.0) /* build240 容器显poster兜底,实时层alpha在26管 */
             : v == g_dbAvatarBackdrop ? 0.0 /* build240 不垫白圆 */
             : webOn ? 0.0 : 1.0);
        int noTouch = isBadge || v == g_dbTitleAvatar ||
                      v == g_dbAvatarBackdrop ||
                      v == g_dbAvatarRing || v == g_dbAvatarDot;
        vBool(v, "setUserInteractionEnabled:", (webOn || noTouch) ? 0 : 1);
        id_t layer = m0(v, "layer");
        if (layer && respondsTo(layer, "removeAnimationForKey:")) {
            const char *ks[4] = {"caphide.x","caphide.y","caphide.scale","caphide.opacity"};
            for (int j = 0; j < 4; j++)
                v1(layer, "removeAnimationForKey:", ns(ks[j]));
        }
        if (!animate) continue;
        if (!layer || !respondsTo(layer, "addAnimation:forKey:")) continue;
        struct { const char *kp; double from, to; const char *key; } an[4] = {
            { "transform.translation.x", webOn ? 0.0 : dx,
              webOn ? dx : 0.0, "caphide.x" },
            { "transform.translation.y", webOn ? 0.0 : dy,
              webOn ? dy : 0.0, "caphide.y" },
            { "transform.scale", webOn ? 1.0 : hideScale,
              webOn ? hideScale : 1.0, "caphide.scale" },
            { "opacity", webOn ? 1.0 : 0.0,
              webOn ? 0.0 : 1.0, "caphide.opacity" },
        };
        for (int j = 0; j < 4; j++) {
            id_t anim = basicAnim(an[j].kp, numd(an[j].from),
                               numd(an[j].to), dur, 0.0, 0, 0);
            if (!anim) continue;
            keepAnim(anim);
            if (tf) v1(anim, "setTimingFunction:", tf);
            m2(layer, "addAnimation:forKey:", anim, ns(an[j].key));
        }
    }
    crumbLog("build186 头像状态组2.6原动画 webOn=%d animate=%d dur=%.2f", webOn, animate, dur);
}
/* 网页层显隐：宿主右上「网页版/收起」同位互换;网页浮最上层 */
static void dbShowWeb(int on, int automatic) {
    daLoadCur();
    id_t vc = daVCEnsure(g_daCur);
    if (!vc) return;
    int wasVisible = g_dbWebVisible;
    if (on) {
        g_dbWebVisible = 1;
        g_daWebAuto = automatic;
        ceLeftKbLockSet(0); /* build173 网页层输入框要能弹键盘,左页键盘锁残留先解 */
        dbTopCapWebSync(1, !wasVisible);   /* 头像+气泡同网页节奏退让 */
        v0(vc, "hostShowWebLayer");
    } else {
        g_dbWebVisible = 0;
        g_daWebAuto = 0;
        v0(vc, "hostHideWebLayer");
        dbTopCapWebSync(0, wasVisible);    /* 沿竖轴落回原位 */
    }
    if (g_dbWebBtn) vBool(g_dbWebBtn, "setHidden:", on ? 1 : 0);
    if (g_dbWebCloseBtn) vBool(g_dbWebCloseBtn, "setHidden:", on ? 0 : 1);
    dbChatLayout();
    if (on && g_musePage) {
        /* build186 网页版最上层:新核心view(含网页层)提至头像胶囊组
           之上,只把快捷/输入/左右钮(收起)再提回,不被状态气泡压 */
        id_t view = m0(vc, "view");
        if (view && m0(view, "superview") == g_musePage)
            v1(g_musePage, "bringSubviewToFront:", view);
        id_t ctl[6] = { g_dbQuickBar, g_dbTray, g_dbInputBar,
                        g_dbTopLeft, g_dbTopRight, g_dbCloudTopBtn };
        for (int i = 0; i < 6; i++)
            if (ctl[i] && m0(ctl[i], "superview") == g_musePage)
                v1(g_musePage, "bringSubviewToFront:", ctl[i]);
    }
    dbChatStatusRefresh();
}
static void aiWebClosePanel(void) { if (g_dbWebVisible) dbShowWeb(0, 0); }
static void aiWebForceRemove(void) { aiWebClosePanel(); }
static void aiWebRestoreChatPage(void) { daCoreMountChat(); }
static void dbProxyProbe(const char *reason, int force) {
    (void)reason; (void)force;   /* 桩:代理蒙版已删 */
}
static void dbProxyMaskSync(void) { /* 桩:同上 */ }
static void dbContainerPause(int on) { g_dbContPause = on; }
/* 移植禁区:dbAvatarPauseSync/dbCaptureCookies 保留 sixai 26 原实现,36b 桩删除防重复定义 */
void daCoreSaveState(void) {
    daSaveCur();
    for (int i = 0; i < 7; i++) daSaveDraft(i);
    id_t vc = (g_daCur >= 0 && g_daCur < 7) ? g_daVC[g_daCur] : NULL;
    if (vc) v0(vc, "hostSaveState");
}
void daCoreEvalCurrent(const char *js, void (^cb)(id_t, id_t)) {
    id_t vc = daVCEnsure(aiCurIdx());
    if (!vc || !js) { if (cb) cb(NULL, NULL); return; }
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        vc, S("hostEvalJS:completion:"), ns(js), _Block_copy(cb));
}
int daCoreCurrentIdx(void) { return aiCurIdx(); }
void daCoreRenameCurrent(const char *name) {
    id_t vc = daVCEnsure(aiCurIdx());
    if (vc && name) v1(vc, "hostRenameCurrent:", ns(name));
}
void daCorePlayBlobCurrent(void) {
    id_t vc = daVCEnsure(aiCurIdx());
    if (vc) v0(vc, "hostPlayBlob");
}
void daCorePreviewRemoteImage(const char *url, const char *name) {
    /* 远程图:下载到缓存后走统一预览（保存相册/导入/参考图/分享）。
       build296 thenAction=3 是「下载后预览」,完成处按文件头分流
       图/视频/TXT,不再无条件 TXT 预览把生成图打开成二进制文本。
       大图超内嵌上限时桥只给占位无 URL:明示不静默空白。 */
    if (!url || !url[0]) {
        dbNote("图片太大或地址没就绪，没法预览，可稍后重试下载");
        crumbLog("大图预览无URL明示 name=%s", name ? name : "");
        return;
    }
    dbDownloadUrl(url, name && name[0] ? name : "图片.png", 1, 3);
}
void daCoreRefreshCurrent(void) {
    id_t vc = daVCEnsure(aiCurIdx());
    if (vc) v0(vc, "hostRefresh");
    dbNote("正在刷新…");
}
void daCoreClearCurrent(void) {
    id_t vc = daVCEnsure(aiCurIdx());
    if (vc) v0(vc, "hostClearLocal");
}
const char *daCoreLatestAssistantText(int idx) {
    static char buf[8192];
    buf[0] = 0;
    id_t vc = (idx >= 0 && idx < 7) ? g_daVC[idx] : NULL;
    if (vc) {
        id_t t = m0(vc, "latestAssistantText");
        const char *s = t ? utf8(t) : NULL;
        if (s) snprintf(buf, sizeof(buf), "%s", s);
    }
    return buf;
}
/* 切换 AI：草稿保留、消息表换挂、左卡/开关/头像全跟随 */
void daCoreSwitchTo(int idx) {
    daLoadCur();
    if (idx < 0 || idx >= 7 || idx == g_daCur) return;
    int was = g_daCur;
    /* 保存当前草稿 */
    if (g_dbInput) {
        const char *t = utf8(m0(g_dbInput, "text"));
        free(g_daDraft[was]);
        g_daDraft[was] = (t && t[0]) ? dbDup(t) : NULL;
        daSaveDraft(was);
    }
    /* build240 切走先存本家状态,目标恢复本家,全局残留清零 */
    snprintf(g_daNote[was], sizeof(g_daNote[was]), "%s", g_dbSyncNote);
    g_daOutcome[was] = g_dbAvatarOutcome;
    aiWebClosePanel();
    daVCDeactivate(was);
    if (g_daVC[was]) {
        id_t v = m0(g_daVC[was], "view");
        if (v) vBool(v, "setHidden:", 1);
    }
    g_daCur = idx;
    daSaveCur();
    /* 恢复目标草稿（不自动弹键盘） */
    if (g_dbInput) {
        v1(g_dbInput, "setText:", ns(g_daDraft[idx] ? g_daDraft[idx] : ""));
        dbInputRefresh();
    }
    snprintf(g_dbSyncNote, sizeof(g_dbSyncNote), "%s",
             g_daNote[idx][0] ? g_daNote[idx] : "正在连接…");
    g_dbAvatarOutcome = g_daOutcome[idx];
    g_dbThinkText[0] = 0; g_dbGenChars = 0; g_dbGenStartAt = 0;
    g_dbRestorePending = 0; g_dbRestoreAway = 0; g_dbNetBad = 0;
    if (idx != 1) g_dbCtlMode[0] = 0; /* 工作模式只豆包,不串别家副行 */
    daCoreMountChat();
    daStateSyncToHost(idx);
    if (g_dbLoggedIn == 1 &&
        (strstr(g_dbSyncNote, "已登录") || strstr(g_dbSyncNote, "正在连接")))
        snprintf(g_dbSyncNote, sizeof(g_dbSyncNote), "已同步");
    crumbLog("build240 切AI状态隔离 was=%d idx=%d loggedIn=%d note=%s", was, idx, g_dbLoggedIn, g_dbSyncNote);
    dbHeaderRefresh();
    dbChatStatusRefresh();
    aiUnreadTopSync();
    /* build182 DeepSeek1 切AI同步重建拆到动画后:左卡/开关延后0.35s */
    { static id_t deferBtn = NULL;
      if (!deferBtn) { deferBtn = btnGhost("", RECT(0,0,1,1), 10);
                       v1Long(deferBtn, "setTag:", 2432); v0(deferBtn, "retain"); }
      if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
          ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
              g_actionTarget, S("performSelector:withObject:afterDelay:"),
              S("doMuse:"), deferBtn, 0.35);
      else { dbLeftCardRefresh(); daToggleCapsulesRefresh(); } }
}
/* 状态回写宿主全局（当前 AI 才写显示态，后台只记生成/未读） */
static void daStateSyncToHost(int idx) {
    if (idx != g_daCur) return;
    id_t vc = g_daVC[idx];
    if (!vc) return;
    g_dbGen = mBool0(vc, "generating") ? 1 : 0;
    /* build316 思考计时卡0秒根因:dualchat生成态只写g_dbGen,
       g_dbGenStartAt只有旧Muse发送路dbGenBegin写,切AI还清零,
       状态行sec恒0。切回生成中按本家生成起点回填真实秒数。 */
    if (g_dbGen && g_dbGenStartAt <= 0) {
        double at316 = (idx >= 0 && idx < 7) ? g_aiStateGenAt253[idx] : 0;
        g_dbGenStartAt = at316 > 0 ? dbNow() - (caNow() - at316) : dbNow();
        crumbLog("build316 思考计时起点回填 idx=%d", idx);
    }
    if (!g_dbGen) g_dbGenStartAt = 0;
    g_dbLoggedIn = mBool0(vc, "loggedInKnown")
                 ? (mBool0(vc, "loggedIn") ? 1 : 0) : -1;
    /* Muse登录态统一:VC未知(-1)不冲掉已确认态(同daHostState
       build286口径),免显示态与面板/桥三处互相矛盾 */
    if (idx == 0 && g_dbLoggedIn == -1 &&
        g_aiStateLoggedIn[0] != -1)
        g_dbLoggedIn = g_aiStateLoggedIn[0];
    id_t t = m0(vc, "currentTitle");
    const char *ts = t ? utf8(t) : NULL;
    snprintf(g_dbCurTitle, sizeof(g_dbCurTitle), "%s", ts ? ts : "");
}

/* ---- DAHost.h 实现（dualchat 回调宿主） ---- */
void daHostApplyGlass(void *view, double radius) {
    if (view) applyGlassUnified((id_t)view, radius);
}
int daHostDark(void) {
    return ceThemeIsDark(); /* build250 强制深色/跟随系统统一口径 */
}
void *daHostRootVC(void) { return (void *)dbRootVC(); }
int daHostTheme241(double *r, double *g, double *b) {
    /* build241 粒子/气泡文字跟系统主题色(含黑色),代次供换主题重渲 */
    double a = 1;
    if (!ceColorRGBA(ceResolved(ceAccent()), r, g, b, &a)) {
        if (r) *r = 0.11; if (g) *g = 0.14; if (b) *b = 0.20;
    }
    /* build250 深色字体没变色:代次不含深/浅,切深色不重渲气泡字。
       代次含dark位,viewDidLayout检出变化整表重渲,字/粒子变白。 */
    return g_ceThemeColorGen * 32 + ceThemeColorIdx() * 2 + (ceThemeIsDark() ? 1 : 0) + ceThemeMode() * 64; /* build333 同明暗切模式也重染 */
}
int daHostInputRect(double *x, double *y, double *w, double *h) {
    /* build235 发送动画起点=真输入框窗口位,不是气泡原地缩放 */
    id_t v = g_dbInputBar ? g_dbInputBar : g_dbInput; /* build238 整条输入胶囊,不是内层文本框 */
    if (!v || !m0(v, "window")) return 0;
    CGRect_t f = frameOf(v);
    CGRect_t wr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        v, S("convertRect:toView:"), RECT(0, 0, f.size.w, f.size.h),
        m0(v, "window"));
    if (wr.size.w < 40 || wr.size.h < 20) return 0;
    if (x) *x = wr.origin.x; if (y) *y = wr.origin.y;
    if (w) *w = wr.size.w; if (h) *h = wr.size.h;
    return 1;
}
void daHostInputBarSetHidden238(int hidden) {
    /* build238 克隆与真输入栏同frame同半径,同帧隐藏真栏零跳变;展开恢复 */
    if (g_dbInputBar) vBool(g_dbInputBar, "setHidden:", hidden ? 1 : 0);
}
void *daHostInputSnapshot241(void) {
    /* build241 DeepSeek口径:发送圆用整条输入胶囊玻璃快照morph,
       不是裸UIView+label;快照在隐藏真栏前取,+1交调用方release配平 */
    id_t v = g_dbInputBar ? g_dbInputBar : g_dbInput;
    if (!v || !m0(v, "window") || !respondsTo(v, "snapshotViewAfterScreenUpdates:"))
        return NULL;
    id_t snap = ((id_t (*)(id_t, SEL_T, signed char))objc_msgSend)(
        v, S("snapshotViewAfterScreenUpdates:"), 0);
    if (snap) v0(snap, "retain");
    return (void *)snap;
}
void daHostOpenURL(const char *url) {
    if (url && url[0]) openURLString(url);
}
void daHostStatus(int aiIdx, const char *text, int kind) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    /* build240 后台AI状态只存本家,不写当前显示态 */
    if (text && text[0])
        snprintf(g_daNote[aiIdx], sizeof(g_daNote[aiIdx]), "%s", text);
    if (kind >= 1 && kind <= 3) g_daOutcome[aiIdx] = kind;
    if (aiIdx != g_daCur) return;
    if (text && text[0])
        snprintf(g_dbSyncNote, sizeof(g_dbSyncNote), "%s", text);
    if (kind >= 1 && kind <= 3) g_dbAvatarOutcome = kind;
    if (text && text[0]) dbSetStatus(text);
    dbChatStatusRefresh();
}
/* build331 发送成功音效 + build435 接收音效:iOS 系统消息音,
   发送 1004(SentMessage)/接收 1003(ReceivedMessage),经
   AudioServicesPlaySystemSound 播放:尊重静音开关,不打断音乐
   (系统音混音),不占包体积;后台不响。接收:只在回复真定稿
   done 时响一次(38 轮询 done 分支),流式中/停止/报错不响。
   开关:我的页「消息音效」行,NSUserDefaults ceChatSound435,
   无记录默认开。发送音只挂桥真接受事件 daHostSendAccepted443
   (VC 转发 bridgeSendAccepted443,每轮至多一次):没登录/发送
   失败/排队丢弃不响,不再下桥武装等生成态 0->1 猜。 */
extern void *dlsym(void *handle, const char *symbol);
static int dbChatSoundEnabled435(void) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    id_t v = ud ? m1(ud, "objectForKey:", ns("ceChatSound435")) : NULL;
    if (!v) return 1;   /* 从没关过:默认开 */
    return mBool0(v, "boolValue") ? 1 : 0;
}
void dbChatSoundSetEnabled435(int on) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (ud && respondsTo(ud, "setBool:forKey:"))
        ((void (*)(id_t, SEL_T, int, id_t))objc_msgSend)(
            ud, S("setBool:forKey:"), on ? 1 : 0, ns("ceChatSound435"));
    crumbLog("build435 消息音效开关 on=%d", on ? 1 : 0);
}
static void dbChatSoundPlay435(int aiIdx, unsigned int soundId,
                               const char *what) {
    if (g_appBackground) return;
    if (!dbChatSoundEnabled435()) return;
    static void (*playFn331)(unsigned int);
    static int tried331;
    if (!tried331) {
        tried331 = 1;
        void *h331 = dlopen(
            "/System/Library/Frameworks/AudioToolbox.framework/AudioToolbox",
            1 /* RTLD_LAZY */);
        if (h331) playFn331 = (void (*)(unsigned int))
            dlsym(h331, "AudioServicesPlaySystemSound");
    }
    if (playFn331) {
        playFn331(soundId);
        crumbLog("build435 %s音效 ai=%d id=%u", what, aiIdx, soundId);
    }
}
static void dbSendSoundPlay331(int aiIdx) {
    dbChatSoundPlay435(aiIdx, 1004, "发送");
}
void dbRecvSoundPlay435(int aiIdx) {
    dbChatSoundPlay435(aiIdx, 1003, "接收");
}
/* 发送真被网页接受(桥证据确认,每轮至多一次)才响发送音 */
void daHostSendAccepted443(int aiIdx) {
    if (aiIdx < 0 || aiIdx >= 14) return; /* 含第二账号/角色窗口发送音 */
    dbSendSoundPlay331(aiIdx);
}
void wuiAccountPush474(void); /* 38:账号态推网页(茶话会第二账号登录变化) */
void daHostState(int aiIdx, int generating, int loggedIn, const char *title) {
    if (generating == 2) {
        /* online474 在线实证哨兵:只刷新账号态推网页,不动生成态
           (旧版 ai<7 把 generating=2 写进生成态,假忙) */
        if (aiIdx >= 0 && aiIdx < 7 && (loggedIn == 0 || loggedIn == 1))
            g_aiStateLoggedIn[aiIdx] = loggedIn;
        wuiAccountPush474();
        return;
    }
    if (aiIdx == 7) {
        /* 茶话会第二账号:不写主账号/当前页状态;登录态真变化才推
           网页刷新在线判定(notifyState 密发,同态不重复推)。 */
        static int lastGroupLogged474 = -2;
        if (generating == 2 || ((loggedIn == 0 || loggedIn == 1) &&
            loggedIn != lastGroupLogged474)) {
            lastGroupLogged474 = loggedIn;
            crumbLog("茶话会Muse第二账号登录态=%d", loggedIn);
            wuiAccountPush474();
        }
        return;
    }
    if (aiIdx < 0 || aiIdx >= 7) return;
    g_aiStateGen[aiIdx] = generating; if (generating && !g_aiStateGenAt253[aiIdx]) g_aiStateGenAt253[aiIdx] = caNow(); if (!generating) g_aiStateGenAt253[aiIdx] = 0;
    /* build286 登录态:未知(-1)不覆盖已确认态。旧版每次notifyState
       (发送/生成/切换)都带-1把已登录冲回确认中,面板永远确认不完 */
    if (loggedIn == -1 && g_aiStateLoggedIn[aiIdx] != -1) {
        /* Muse未知不覆盖日志降频:notifyState密发时同条30s一条 */
        static double lastUnknownLogAt;
        if (aiIdx != 0 || dbNow() - lastUnknownLogAt >= 30.0) {
            if (aiIdx == 0) lastUnknownLogAt = dbNow();
            crumbLog("build286 登录态未知不覆盖 ai=%d keep=%d cur=%d",
                     aiIdx, g_aiStateLoggedIn[aiIdx], g_daCur);
        }
        loggedIn = g_aiStateLoggedIn[aiIdx];
    }
    int prevLogged474 = g_aiStateLoggedIn[aiIdx];
    if (prevLogged474 != loggedIn)
        crumbLog("build286 登录态 ai=%d %d->%d cur=%d", aiIdx,
                 prevLogged474, loggedIn, g_daCur);
    g_aiStateLoggedIn[aiIdx] = loggedIn;
    if (loggedIn == 0 || loggedIn == 1) {
        /* build282 登录态落盘:重启/未建VC的AI面板不再默认未登录 */
        id_t ud282 = m0(K("NSUserDefaults"), "standardUserDefaults");
        if (ud282 && respondsTo(ud282, "setInteger:forKey:")) {
            char k282[48];
            snprintf(k282, sizeof(k282), "ceAiLoggedIn282_%d", aiIdx);
            ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                ud282, S("setInteger:forKey:"),
                loggedIn ? 2L : 1L, ns(k282));
            /* 上次已知带确认时刻:当前态未知时展示「上次已知(时间)」,
               不拿落盘态假报当前已登录 */
            char ka282[56];
            snprintf(ka282, sizeof(ka282), "ceAiLoggedIn282_%d_at", aiIdx);
            id_t now282 = m0(K("NSDate"), "date");
            double ep282 = now282 ? mDouble(now282, "timeIntervalSince1970") : 0;
            if (ep282 > 0 && respondsTo(ud282, "setDouble:forKey:"))
                ((void (*)(id_t, SEL_T, double, id_t))objc_msgSend)(
                    ud282, S("setDouble:forKey:"), ep282, ns(ka282));
        }
    }
    /* 登录态真变化推网页刷新在线判定:后台预热探到的登录态
       不等用户手动切 AI/下次 accountInfo 才显示 */
    if ((loggedIn == 0 || loggedIn == 1) && prevLogged474 != loggedIn)
        wuiAccountPush474();
    if (aiIdx != g_daCur) return;
    /* build316 生成开始即记起点/结束清零,思考秒数真实走;
       旧版dualchat路从不写g_dbGenStartAt恒显0秒 */
    if (generating && !g_dbGen && g_dbGenStartAt <= 0)
        g_dbGenStartAt = dbNow();
    if (generating && g_dbGenStartAt <= 0)
        g_dbGenStartAt = dbNow() - (caNow() - g_aiStateGenAt253[aiIdx]);
    if (!generating) g_dbGenStartAt = 0;
    g_dbGen = generating;
    g_dbLoggedIn = loggedIn;
    if (title) snprintf(g_dbCurTitle, sizeof(g_dbCurTitle), "%s", title);
    if (!generating && g_dbAvatarOutcome == 1) {
        g_dbAvatarOutcome = 2; g_daOutcome[aiIdx] = 2;
    }
    dbHeaderRefresh();
    dbChatStatusRefresh();
    dbSendBtnRefresh();
}
void daHostUnread(int aiIdx) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    /* 走壳原未读口径:正看不计、落盘、dock角标;再同步左上角合计 */
    aiUnreadMark(aiIdx);
    aiUnreadTopSync();
}
static int g_daLeftRefreshGen;
static int g_daLeftRefreshDrawerGen; /* build205 排延后刷新时的抽屉世代 */
static id_t g_daLeftDeferredBtn; /* build200 切对话命令专用延后钮 */
static id_t g_daLeftRefreshBtn; /* build200 左卡刷新专用延后钮,与命令钮分开:旧版共用一钮,先建者tag定死,点历史只刷新不切换,且刷新/关抽屉取消会把切对话命令一起取消=历史空白不加载 */
static double g_daLeftRefreshPendingAt346; /* build346 防抖首排时刻 */
static void daLeftRefreshCancel(void) { /* build199 关抽屉取消延后拆建,只取消刷新不取消切对话命令 */
    g_daLeftRefreshPendingAt346 = 0; /* build346 */
    ++g_daLeftRefreshGen;
    id_t oc = K("NSObject");
    if (oc && g_actionTarget && g_daLeftRefreshBtn && respondsTo(oc, "cancelPreviousPerformRequestsWithTarget:selector:object:"))
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(oc, S("cancelPreviousPerformRequestsWithTarget:selector:object:"), g_actionTarget, S("doMuse:"), g_daLeftRefreshBtn);
}
static void daLeftRefreshDeferred(void) {
    /* build204 延后刷新关态直接return:左卡未全开(open!=1,含关闭动画/
       关态/右卡)不再排0.5s延后拆建,落位后延迟回调链在此截断;
       g_daLeftForce保留,下次打开dbDrawerBuild直刷绕签名必重建。 */
    if (g_dbDrawerOpen != 1 || g_dbLeftBridgePause) return;
    /* build346 防抖加最大等待:旧版每回调取消重排0.2s,刮取回调
       密于0.2s时刷新被无限推迟像卡死;已排且未超0.3s直接合并
       不重排,保证首排后0.2s必刷,整表重建仍有1s节流兜底。 */
    if (g_daLeftRefreshPendingAt346 > 0 &&
        caNow() - g_daLeftRefreshPendingAt346 < 0.30) return;
    g_daLeftRefreshPendingAt346 = caNow();
    ++g_daLeftRefreshGen;
    id_t btn = g_daLeftRefreshBtn;
    if (!btn) { btn = btnGhost("", RECT(0,0,1,1), 10); g_daLeftRefreshBtn = btn;
                if (!btn) { dbLeftCardRefresh(); return; }
                v0(btn, "retain"); }
    v1Long(btn, "setTag:", 25059); /* build200 每次重申tag防串 */
    g_daLeftRefreshDrawerGen = g_dbDrawerGen; /* build205 */
    /* build189 闪退高嫌疑修:build188 把整数 gen 当对象指针传给
       setAccessibilityValue:(要 NSString*),小整数地址被 retain 必崩。
       改取消上一个延后请求真合并,不再传假对象。 */
    { id_t oc = K("NSObject");
      if (oc && g_actionTarget && respondsTo(oc, "cancelPreviousPerformRequestsWithTarget:selector:object:"))
          ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
              oc, S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
              g_actionTarget, S("doMuse:"), btn); }
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doMuse:"), btn, 0.2); /* build225 左卡刷新合并0.5->0.2 */
    else dbLeftCardRefresh();
}
static int g_daLeftForce; /* build192 前置声明,定义在左卡段 */
/* build346 删除批量状态(每AI隔离):kind 1一键删全部(JS串行队列)
   2收纳一键删(单删串行队列) 3多选删除;state 0闲 1进行中
   2失败/部分/已取消可重试(一键删)。进度只进左卡横幅可取消,
   不再dbNote串主聊天;失败左卡重试,主聊天永不入队。 */
static int g_daDelKind346[7], g_daDelState346[7];
static int g_daPendDeleteAll347[7]; /* build347 pendingDeleteAll标志:一键删进行中左列表非主行全过滤秒清 */
static double g_daPendDeleteAllAt347[7]; /* build347 一键删总超时起算 */
static void daLeftTickSchedule(double delay); /* build347 回读晋升复查 */
static int g_daDelDone346[7], g_daDelTotal346[7];
static int g_daDelFail346[7], g_daDelUnknown346[7];
static double g_daDelUiAt346[7];
static id_t g_daBridge346[7]; /* 每provider桥注册,左卡取消删除用 */
void daHostBridge346(int aiIdx, void *bridge) {
    if (aiIdx < 0 || aiIdx >= 7 || !bridge) return;
    if (g_daBridge346[aiIdx] == (id_t)bridge) return; /* build347 重复监听/注册去重 */
    g_daBridge346[aiIdx] = (id_t)bridge;
}
void daHostBridgeGone346(int aiIdx, void *bridge) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    if (g_daBridge346[aiIdx] == (id_t)bridge)
        g_daBridge346[aiIdx] = NULL; /* 只摘自己,不误摘新桥 */
}
static void daLeftNoticeSet(int aiIdx, int kind, const char *msg);
static void daDelPendFinishAll346(int aiIdx, int ok);
static void daDelBatchStep346(int aiIdx, int okDelta, int failDelta);
/* 38 网页层删除终态钩子(定义在 38,此处只声明):单删成功/失败、
   清除全部终态都经此回 __onNativeChatDelete/__onNativeChatDeleteAll,
   网页不再靠下发即报成功。cid 可空(失败信号无 cid,38 按 FIFO 对账)。 */
void wuiChatDeleteTerminal(int aiIdx, const char *cid, int ok,
                           const char *err);
void wuiChatDeleteAllTerminal(int aiIdx, int ok, int done, int total,
                              int remaining, int failed,
                              const char *err);
void daHostClearAllProgress(int aiIdx, int done, int total, int remaining, int failed, int state, const char *message) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    g_daDelKind346[aiIdx] = 1;
    if (done >= 0) g_daDelDone346[aiIdx] = done;
    if (total > 0) g_daDelTotal346[aiIdx] = total;
    if (failed >= 0) g_daDelFail346[aiIdx] = failed;
    char note[360];
    if (state == 0) { /* 进行中:左卡横幅进度+取消钮,刷新节流防卡 */
        g_daDelState346[aiIdx] = 1;
        if (g_daDelTotal346[aiIdx] > 0)
            snprintf(note, sizeof(note),
                     "正在删除全部对话 %d/%d（失败 %d）· 主聊天除外，可取消",
                     g_daDelDone346[aiIdx], g_daDelTotal346[aiIdx],
                     g_daDelFail346[aiIdx]);
        else
            snprintf(note, sizeof(note),
                     "正在删除全部对话…已删 %d 条 · 主聊天除外，可取消",
                     g_daDelDone346[aiIdx]);
        daLeftNoticeSet(aiIdx, 2, note); /* kind2进行中不自消 */
        if (aiIdx == g_daCur &&
            caNow() - g_daDelUiAt346[aiIdx] >= 0.8) {
            g_daDelUiAt346[aiIdx] = caNow();
            g_daLeftForce = 1; daLeftRefreshDeferred();
        }
        return;
    }
    /* build347 deleteAll误判已删修:done且remaining==0且failed==0
       才算待回读确认(state3),其余partial/verify不假成功 */
    int ok = (state == 1 && remaining == 0 && failed == 0);
    wuiChatDeleteAllTerminal(aiIdx, ok, done, total, remaining, failed,
                             message ? message : "");
    g_daPendDeleteAll347[aiIdx] = 0;
    g_daDelState346[aiIdx] = ok ? 0 : 2; /* 部分/不支持可重试 */
    daDelPendFinishAll346(aiIdx, ok); /* build347 ok转verifyAll待回读,非ok转verify */
    if (ok) daLeftTickSchedule(2.0); /* build347 回读后复查晋升清收纳 */
    if (ok)
        snprintf(note, sizeof(note),
                 "全部对话已删除（主聊天除外）%d/%d",
                 g_daDelDone346[aiIdx], g_daDelTotal346[aiIdx]);
    else if (message && (strstr(message, "不支持") ||
                         strstr(message, "无删除入口")))
        snprintf(note, sizeof(note), "%s，可多选逐条删除", message);
    else if (state == 1)
        snprintf(note, sizeof(note),
                 "删除结果待回读确认：已删 %d，仍剩 %d，失败 %d，可重试删除全部",
                 g_daDelDone346[aiIdx], remaining, g_daDelFail346[aiIdx]);
    else if (remaining >= 0)
        snprintf(note, sizeof(note),
                 "删除未完成：已删 %d，仍剩 %d，失败 %d，可重试删除全部",
                 g_daDelDone346[aiIdx], remaining, g_daDelFail346[aiIdx]);
    else
        snprintf(note, sizeof(note),
                 "删除未完成：已删 %d，失败 %d，可重试删除全部",
                 g_daDelDone346[aiIdx], g_daDelFail346[aiIdx]);
    daLeftNoticeSet(aiIdx, ok ? 0 : 1, note);
    if (aiIdx != g_daCur) return; /* 非当前AI只存横幅,切回可见 */
    g_daLeftForce = 1;
    if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
    { id_t vc = daVCEnsure(aiIdx); /* 回读:重刮列表对账,不靠本地猜 */
      if (vc && respondsTo(vc, "hostRefreshLeft")) v0(vc, "hostRefreshLeft"); }
}
void daHostLeftRefresh(int aiIdx) {
    if (aiIdx != g_daCur) return;
    /* build204 关抽屉后暂停桥刮取回调入左刷新:didUpdateConversations/
       SideItems回调只截断入左卡这一路,refreshSoon刮消息本身不停
       (主聊天回复靠它);数据已在桥内,下次打开签名比对补刷不丢。 */
    if (g_dbLeftBridgePause || g_dbDrawerOpen != 1) {
        static long dropN; ++dropN;
        if (dropN == 1 || dropN % 20 == 0)
            crumbLog("桥回调左刷新已暂停 build204 drop=%ld open=%d pause=%d progress=%.2f",
                     dropN, g_dbDrawerOpen, g_dbLeftBridgePause, g_dbDrawerProgress);
        return;
    }
    daLeftRefreshDeferred();
}
/* 左卡重构(收纳重做):左页专属提示+宿主侧删除墓碑。
   提示只进左卡顶部横幅,不再 dbNote 写聊天状态栏(删失败串主界面);
   删除确认后先本地墓碑当场摘行,后台失败经 daHostLeftNote334 撤最旧
   墓碑(后台删除串行队列,最旧=失败那条)恢复行并在左页横幅明示;
   成功无回调,墓碑满45s(桥看门狗25s必回失败)按成功清理收纳条目。 */
#define DA_LEFT_PEND_MAX 192 /* build346 一键删全量墓碑上限 */
static char g_daLeftPendIds[DA_LEFT_PEND_MAX][160];
static char g_daLeftPendTitles[DA_LEFT_PEND_MAX][200];
static int g_daLeftPendAi[DA_LEFT_PEND_MAX];
static double g_daLeftPendAt[DA_LEFT_PEND_MAX];
static int g_daLeftPendState346[DA_LEFT_PEND_MAX]; /* build347 0删除中 1已删待清收纳 2verify回读窗 3verifyAll待回读晋升 4虚拟键本地已清 */
static int g_daLeftPendAll346[DA_LEFT_PEND_MAX];   /* 一键删批次 */
static int g_daLeftPendN;
/* DeepSeek左侧方案:独立状态机,六AI各一份模型互不串台。
   mode:0浏览 1搜索 2功能面板(停左卡);收纳展开为正交子状态。
   转移:搜关键词->搜索,搜空/新对话/切对话->浏览,点左侧功能->功能
   (不关抽屉),收纳区头只翻展开子状态。空态/区头文案按mode分。 */
enum { DA_LEFT_BROWSE = 0, DA_LEFT_SEARCH = 1, DA_LEFT_FUNC = 2 };
typedef struct {
    int mode;
    int stashExpanded;      /* 默认展开,收纳了什么一眼可见 */
    char searchKw[96];
    double searchAt;
    char funcLabel[64];
    double funcAt;
    double initAt;          /* 本AI左卡首次刷新时刻(加载空态判定) */
    int seenConv, seenSide; /* 本会话见过数据后空态才报暂无 */
} DaLeftState;
static DaLeftState g_daLeftState[7];
static int g_daLeftStateInit;
static DaLeftState *daLeftStateOf(int aiIdx) {
    if (!g_daLeftStateInit) {
        g_daLeftStateInit = 1;
        for (int i = 0; i < 7; i++) g_daLeftState[i].stashExpanded = 1;
    }
    if (aiIdx < 0 || aiIdx >= 7) aiIdx = 0;
    return &g_daLeftState[aiIdx];
}
static DaLeftState *daLeftStateCur(void) {
    return daLeftStateOf(aiCurIdx());
}
static void daLeftModeSet(int aiIdx, int mode, const char *why) {
    DaLeftState *st = daLeftStateOf(aiIdx);
    if (st->mode == mode) return;
    crumbLog("左卡状态机 ai=%d %d->%d %s expanded=%d",
             aiIdx, st->mode, mode, why ? why : "", st->stashExpanded);
    st->mode = mode;
    if (mode == DA_LEFT_BROWSE) st->searchKw[0] = 0;
}
/* 左页提示每AI一份:切AI不串台,失败横幅带重试删除 */
static char g_daLeftNotice[7][320];
static int g_daLeftNoticeKind[7]; /* 0信息(主题色,6s自消) 1失败(红,点x消) */
static double g_daLeftNoticeAt[7];
static int g_daLeftNoticeTop; /* 失败横幅出现时左卡滚回顶部确保看得见 */
static int g_daLeftNoticeBtnAi = -1; /* 信息自消钮对应AI */
static char g_daLeftFailIds[7][160];   /* 删除失败待重试(每AI一条) */
static char g_daLeftFailTitles[7][200];
static int g_daLeftFailHas[7];
static void daLeftNoticeSet(int aiIdx, int kind, const char *msg);
static int daLeftPendHasTitle347(const char *cid, const char *title); /* build347 标题兜底墓碑读 */
static int daLeftIsVirtual347(const char *cid); /* build347 local:menu-no-item:hash */
static void daLeftPendAdd(const char *cid, const char *title);
static void daLeftPendDropOldest(int aiIdx);
static void daLeftPendDropOldestNoRetry335(int aiIdx);
static int daLeftMainNoDelete335(const char *cid, const char *title);
void daHostLeftNote334(int aiIdx, const char *message) {
    if (!message || !message[0]) return;
    /* 网页层单删终态:失败/不支持都算该条未删(38 FIFO 对账最旧一条);
       批量(kind>=2)是原生左卡批次,不冒充网页单删终态。 */
    if (!(aiIdx >= 0 && aiIdx < 7 && g_daDelState346[aiIdx] == 1 &&
          g_daDelKind346[aiIdx] >= 2))
        wuiChatDeleteTerminal(aiIdx, NULL, 0, message);
    /* build335 unsupported(主聊天/无删除入口)不是删除失败:撤墓碑
       恢复行,不进失败横幅/重试队列,只给信息明示可清空本地/
       开新对话。DAWebBridge 以 stage=unsupported 直达本口,
       VC 旧路文案「删除失败:主聊天不支持删除」同样在此截住。 */
    if (strstr(message, "unsupported335") ||
        strstr(message, "不支持删除") ||
        strstr(message, "无删除入口")) {
        daLeftPendDropOldestNoRetry335(aiIdx);
        if (aiIdx >= 0 && aiIdx < 7) g_daLeftFailHas[aiIdx] = 0;
        /* build346 批量单删中一条不支持计失败继续串行,不停整批 */
        if (aiIdx >= 0 && aiIdx < 7 && g_daDelState346[aiIdx] == 1 &&
            g_daDelKind346[aiIdx] >= 2)
            daDelBatchStep346(aiIdx, 0, 1);
        else
            daLeftNoticeSet(aiIdx, 0,
                "主聊天不可删，账号历史未动；可点行内按钮清空本地并开新对话");
        if (aiIdx != g_daCur) return;
        g_daLeftForce = 1;
        if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
        return;
    }
    daLeftPendDropOldest(aiIdx); /* 后台删失败:撤墓碑,行恢复原区 */
    /* build346 批量删除失败计入进度,终态横幅带单删重试;非批量
       原口径失败横幅+重试。只左页横幅,不动主聊天。 */
    if (aiIdx >= 0 && aiIdx < 7 && g_daDelState346[aiIdx] == 1 &&
        g_daDelKind346[aiIdx] >= 2)
        daDelBatchStep346(aiIdx, 0, 1);
    else
        daLeftNoticeSet(aiIdx, 1, message);
    if (aiIdx != g_daCur) return; /* 非当前AI只存横幅,切回该AI左卡可见 */
    g_daLeftForce = 1;
    if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
}
int daHostDrawerCloseWindow(void) { /* build205 */
    if (g_dbDrawerOpen == 1) return 0;
    if (g_dbDrawerClosedAt <= 0) return 0;
    return (CACurrentMediaTime() - g_dbDrawerClosedAt) < 1.2 ? 1 : 0; /* build225 提速:闪退根因(build218未定义符号)已除,关窗门6s->1.2s只盖落位动画 */
}
double daHostDrawerCloseWindowRemaining(void) { /* build206 */
    if (g_dbDrawerOpen == 1 || g_dbDrawerClosedAt <= 0) return 0;
    double r = 1.2 - (CACurrentMediaTime() - g_dbDrawerClosedAt); /* build225 */
    return r > 0 ? r : 0;
}
int daHostDrawerOpen338(void) { /* build338 左滑只开左卡 */
    return g_dbDrawerOpen != 0 || fabs(g_dbDrawerProgress) > 0.05 ||
           g_dbDrawerPanActive;
}
void daHostCrumb(const char *msg) { if (msg) crumbLog("%s", msg); }
void daHostKillWKAccessory314(void *web) {
    /* build314:六桥网页内容视图系统表单条恒不出现。只换类方法+
       遍历现有子视图类,不reload已升起键盘(下次升起生效),不碰
       inputAssistantItem,第三方输入法不重建。
       build431:同入口装六 AI 焦点门,桥一建门就在,不等头像页。 */
    ceInstallFocusGate431();
    if (!web) { ceKillWKFormAccessoryByName314(); return; }
    ceKillInputAccessoryTree((id_t)web, 0);
    static int logged314;
    if (!logged314) { logged314 = 1; crumbLog("build314 六家网页表单条压制已装 WKContentView accessory=nil"); }
}
void daHostFocusGateSetVisible431(void *web, int on) {
    ceInstallFocusGate431();
    ceFocusGateSetVisible431((id_t)web, on);
    if (!on) ceFocusGateResignIfBackground431((id_t)web);
}
void daHostFocusGateArmSend431(void *web, double seconds) {
    ceInstallFocusGate431();
    ceFocusGateArmSend431((id_t)web, seconds);
}
void daHostFocusGateResign431(void *web) {
    ceFocusGateResignIfBackground431((id_t)web);
}
static void daCoreCancelDeferred(void) { /* build205 关抽屉取消当前VC延迟任务 */
    id_t vc = (g_daCur >= 0 && g_daCur < 7) ? g_daVC[g_daCur] : NULL;
    if (vc && respondsTo(vc, "hostCancelDeferred")) v0(vc, "hostCancelDeferred");
}
void daHostWebLayer(int aiIdx, int on, int automatic) {
    if (aiIdx != g_daCur) return;
    if (on && automatic) return; /* 网页层不自动展开盖原生,只手动点网页版 */
    if (on && !g_dbWebVisible) dbShowWeb(1, automatic);
    else if (!on && g_dbWebVisible) dbShowWeb(0, 0); /* 弹出页收起同步宿主 */
}
void daHostCloud(int aiIdx, int on) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    if (aiIdx == 1) {   /* 云电脑只有豆包 */
        g_dbCloudPageState = on;
        g_dbCloudLastKnown = on;
    }
    aiChromeRefresh();
}
void daHostToggleSync(int aiIdx) {
    if (aiIdx == g_daCur) daToggleCapsulesRefresh();
}
void daHostDownload(const char *url, const char *name, int kind) {
    dbDownloadUrl(url, name, kind, 0);
}
int daHostDownloadDestination(const char *suggested, char *outPath,
                              int pathCap, char *outName, int nameCap) {
    if (!outPath || pathCap < 32 || !outName || nameCap < 16) return 0;
    char dir[MAX_PATH];
    dlDir(dir, sizeof(dir));
    if (!dir[0]) { dbNote("下载目录不可用，文件没下载"); return 0; }
    dbMkdirs(dir);
    char safe[200]; size_t si = 0;
    const char *nm = suggested && suggested[0] ? suggested : "附件";
    for (const char *q = nm; *q && si < sizeof(safe) - 1; q++)
        safe[si++] = (*q == '/' || *q == '\\' || *q == ':' ||
                      (unsigned char)*q < 32) ? '_' : *q;
    safe[si] = 0;
    while (si > 0 && (safe[si - 1] == '.' || safe[si - 1] == ' '))
        safe[--si] = 0;
    if (!safe[0] || !strcmp(safe, ".") || !strcmp(safe, ".."))
        snprintf(safe, sizeof(safe), "附件");
    if (!strchr(safe, '.')) {
        /* 无扩展名生成文件也给可识别落盘名,不落无名二进制 */
        size_t l = strlen(safe);
        if (l + 5 < sizeof(safe)) memcpy(safe + l, ".bin", 5);
    }
    snprintf(outName, (size_t)nameCap, "%s", safe);
    if (snprintf(outPath, (size_t)pathCap, "%s/%s", dir, safe) >= pathCap)
        return 0;
    if (fileOk(outPath)) {
        char ts[32]; dbTimeStamp(ts, sizeof(ts));
        const char *dot = strrchr(safe, '.');
        if (dot && dot != safe)
            snprintf(outName, (size_t)nameCap, "%.*s-%s%s",
                     (int)(dot - safe), safe, ts, dot);
        else
            snprintf(outName, (size_t)nameCap, "%s-%s", safe, ts);
        if (snprintf(outPath, (size_t)pathCap, "%s/%s", dir, outName) >=
            pathCap) return 0;
    }
    crumbLog("WKDownload落点 name=%s", outName);
    return 1;
}
void daHostDownloadFinished(const char *path, const char *name,
                            int ok, const char *message) {
    const char *nm = name && name[0] ? name : "附件";
    if (ok && path && path[0] && fileOk(path)) {
        crumbLog("WKDownload完成 name=%s", nm);
        dbNote("文件已下载");
        dbDlFinishAsk(path, nm);
        return;
    }
    char msg[320];
    snprintf(msg, sizeof(msg), "文件「%s」下载失败：%s", nm,
             message && message[0] ? message : "网页没给出完整文件");
    crumbLog("WKDownload失败 name=%s msg=%s", nm, msg);
    dlRecOnFail(nm, msg);
    dbNote(msg);
}
void daHostSaveTextFile(const char *name, const char *content) {
    if (!name || !name[0] || !content) return;
    char dir[MAX_PATH];
    dlDir(dir, sizeof(dir));
    if (!dir[0]) { dbNote("下载目录不可用"); return; }
    dbMkdirs(dir);
    char safe[200];
    snprintf(safe, sizeof(safe), "%s", name);
    for (char *p = safe; *p; p++)
        if (*p == '/' || *p == '\\' || *p == ':') *p = '_';
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/%s", dir, safe);
    if (fileOk(path)) {
        char ts[32]; dbTimeStamp(ts, sizeof(ts));
        const char *dot = strrchr(safe, '.');
        if (dot && dot != safe)
            snprintf(path, sizeof(path), "%s/%.*s-%s%s", dir,
                     (int)(dot - safe), safe, ts, dot);
        else
            snprintf(path, sizeof(path), "%s/%s-%s", dir, safe, ts);
    }
    FILE *fp = fopen(path, "wb");
    if (!fp) { dbNote("代码保存失败"); return; }
    fwrite(content, 1, strlen(content), fp);
    fclose(fp);
    dbNote("代码已保存到下载");
    dbDlFinishAsk(path, safe);
}
void daHostVideoPopupPresent(void *mask, void *card) {
    /* build211 跟随控制面板:presentModal 同长0.38/锚点展开/真玻璃+透光雾 */
    if (mask && card) {
        g_daVideoPopupLock++; /* build221 DA视频弹窗三卡横滑只留边缘 */
        presentModal((id_t)mask, (id_t)card, NULL);
    }
}
void daHostVideoPopupDismiss(void *mask, void *card) {
    if (mask) {
        if (g_daVideoPopupLock > 0) g_daVideoPopupLock--;
        dismissModal((id_t)mask, (id_t)card, NULL);
    }
}
void daHostPreviewGroup(const char *const *urls, const char *const *names,
                        const int *kinds, int n, int idx,
                        int aiIdx, int msgIdx) {
    (void)aiIdx; (void)msgIdx;
    if (!urls || n <= 0) return;
    if (n > 24) n = 24;
    if (idx < 0 || idx >= n) idx = 0;
    g_pvGroupN = n; g_pvGroupIdx = idx;
    for (int i = 0; i < n; i++) {
        snprintf(g_pvGroupUrl[i], sizeof(g_pvGroupUrl[i]), "%s",
                 urls[i] ? urls[i] : "");
        snprintf(g_pvGroupName[i], sizeof(g_pvGroupName[i]), "%s",
                 names && names[i] ? names[i] : "附件");
        g_pvGroupKind[i] = kinds ? kinds[i] : 2;
    }
    dbPreviewPage(0);
}

/* ---- 运行预览 build179:快捷栏功能按钮弹出那种样式和位置 ----
   同 ctlConnectedCard 容器(x12/宽W-24/底边停快捷栏上方/presentModal
   同动画),但没有快捷功能下面那个衔接处(衔接尖已全局去掉)。
   旧版 present 全屏 sheet+导航栏,fit 按 sheet 初帧 bounds 算 zoom
   把棋盘缩没只剩绿底;现卡框建窗即定,WebView 尺寸真实,fit 只用
   CSS 限宽限高不 zoom,棋盘完整可见。 */
static CtlCard g_daRunCtl;
static id_t g_daRunMask, g_daRunCard, g_daRunWeb;
static void daRunPreviewClose(void) {
    if (!g_daRunMask) return;
    id_t mask = g_daRunMask, card = g_daRunCard, web = g_daRunWeb;
    g_daRunMask = NULL; g_daRunCard = NULL; g_daRunWeb = NULL;
    dismissModal(mask, card, NULL);
    if (web) v0(web, "release");
}
void daHostRunPreview(const char *html) {
    if (!html || !html[0]) return;
    if (g_daRunMask) daRunPreviewClose();
    dismissKeyboard();
    if (!ctlConnectedCard(&g_daRunCtl, NULL, "运行预览", 2427, 2427,
                          ctlBodyH())) { dbNote("运行预览打不开，稍后再试"); crumbLog("build339 run preview card fail"); return; }
    id_t mask = g_daRunCtl.mask, card = g_daRunCtl.card;
    double cw = g_daRunCtl.cardW, cardH = g_daRunCtl.bodyH;
    g_daRunMask = mask; g_daRunCard = card;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cw - 96, 28,
             "运行预览", CE_TOOL_TITLE_FS, 0.36, ceInk());
    newLabel(card, 20, 42, cw - 40, 20, "代码在 App 内运行 · 点棋盘/按钮直接操作",
             12.5, 0.06, ceMuted());
    { id_t xb = btnGhost("❌", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
      newTap(xb, "doMuse:", 2427); v1(card, "addSubview:", xb); }
    double wx = 12, wy = 70, ww = cw - 24, wh = cardH - wy - 12;
    id_t wrap = ctlEmbedWrap(card, wx, wy, ww, wh);
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 1);
    id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
    if (!wkCls || !cfgCls) { dbNote("运行预览打不开，稍后再试"); return; }
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    if (cfg && respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    { id_t pref339 = cfg ? m0(cfg, "preferences") : NULL;
      if (pref339 && respondsTo(pref339, "setJavaScriptEnabled:"))
          vBool(pref339, "setJavaScriptEnabled:", 1); } /* build339 DeepSeek运行JS开 */
    id_t web = m0(wkCls, "alloc");
    web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        web, S("initWithFrame:configuration:"), RECT(0, 0, ww, wh), cfg);
    if (cfg) v0(cfg, "release");
    if (!web) { dbNote("运行预览打不开，稍后再试"); return; }
    g_daRunWeb = web;   /* alloc持有,关闭release */
    v1(web, "setBackgroundColor:", rgbd(1, 1, 1, 1));
    vBool(web, "setOpaque:", 1);
    ctlEmbedClip(web);
    { id_t sv = m0(web, "scrollView");
      if (sv) {
          vBool(sv, "setShowsHorizontalScrollIndicator:", 0);
          if (respondsTo(sv, "setContentInsetAdjustmentBehavior:"))
              v1Long(sv, "setContentInsetAdjustmentBehavior:", 2);
      } }
    v1(wrap, "addSubview:", web);
    { /* build346 运行真加载:baseURL给沙箱tmp目录file URL(非nil),
         localStorage/相对资源有源;目录不存在先建,失败退nil垫片兜底 */
      id_t fm = m0(K("NSFileManager"), "defaultManager");
      const char *td = getenv("TMPDIR");
      char dir346[512]; snprintf(dir346, sizeof(dir346), "%s/idicon-run346",
                                 (td && td[0]) ? td : "/tmp");
      if (fm) ((int (*)(id_t, SEL_T, id_t, int, id_t, id_t*))objc_msgSend)(
          fm, S("createDirectoryAtPath:withIntermediateDirectories:attributes:error:"),
          ns(dir346), 1, NULL, NULL);
      id_t base346 = ((id_t (*)(id_t, SEL_T, id_t, int))objc_msgSend)(
          K("NSURL"), S("fileURLWithPath:isDirectory:"), ns(dir346), 1);
      ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
          web, S("loadHTMLString:baseURL:"), ns(html), base346); }
    presentModal(mask, card, NULL);
    crumbLog("运行预览快捷栏弹窗 无衔接 card=%.0fx%.0f web=%.0fx%.0f", cw, cardH, ww, wh);
}

/* ---- 链接弹窗 build181:快捷按钮同款容器内浏览器,关闭/返回 ---- */
static CtlCard g_daLinkCtl;
static id_t g_daLinkMask, g_daLinkCard, g_daLinkWeb;
static void daLinkClose(void) {
    if (!g_daLinkMask) return;
    id_t mask = g_daLinkMask, card = g_daLinkCard, web = g_daLinkWeb;
    g_daLinkMask = NULL; g_daLinkCard = NULL; g_daLinkWeb = NULL;
    dismissModal(mask, card, NULL);
    if (web) v0(web, "release");
}
static void daLinkBack(void) {
    if (g_daLinkWeb && mBool0(g_daLinkWeb, "canGoBack"))
        v0(g_daLinkWeb, "goBack");
    else daLinkClose();
}
static void daLinkReload327(void) { if (g_daLinkWeb) v0(g_daLinkWeb, "reload"); }
static void daLinkForward(void) {
    if (g_daLinkWeb && mBool0(g_daLinkWeb, "canGoForward"))
        v0(g_daLinkWeb, "goForward");
}
void daHostOpenLink(const char *url) {
    if (!url || !url[0]) return;
    if (g_daLinkMask) daLinkClose();
    dismissKeyboard();
    if (!ctlConnectedCard(&g_daLinkCtl, NULL, "链接", 2428, 2428,
                          ctlBodyH())) return;
    id_t mask = g_daLinkCtl.mask, card = g_daLinkCtl.card;
    double cw = g_daLinkCtl.cardW, cardH = g_daLinkCtl.bodyH;
    g_daLinkMask = mask; g_daLinkCard = card;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cw - 96, 28,
             "链接", CE_TOOL_TITLE_FS, 0.36, ceInk());
    { id_t ul = newLabel(card, 20, 42, cw - 40, 20, url, 12.5, 0.06, ceMuted());
      if (ul) { v1Long(ul, "setNumberOfLines:", 1);
                v1Long(ul, "setLineBreakMode:", 5); } }
    { id_t xb = btnGhost("✕", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
      newTap(xb, "doMuse:", 2428); v1(card, "addSubview:", xb); } /* build327 关闭符号 */
    { id_t bb = btnGhost("‹", RECT(14, cardH - 46, 44, 34), 17);
      newTap(bb, "doMuse:", 2429); v1(card, "addSubview:", bb); }
    { id_t fb = btnGhost("›", RECT(66, cardH - 46, 44, 34), 17);
      newTap(fb, "doMuse:", 2431); v1(card, "addSubview:", fb); }
    { id_t rb = btnGhost("↻", RECT(118, cardH - 46, 44, 34), 15);
      newTap(rb, "doMuse:", 2433); v1(card, "addSubview:", rb); } /* build327 返回/上一页/下一页/刷新/关闭全符号小比例,玻璃控件同款 */
    double wx = 12, wy = 70, ww = cw - 24, wh = cardH - wy - 54;
    id_t wrap = ctlEmbedWrap(card, wx, wy, ww, wh);
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 1);
    id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
    if (!wkCls || !cfgCls) { dbNote("链接打不开，稍后再试"); return; }
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    if (cfg && respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    { /* build182 内部点击当前浏览器内跳转不跳出:去 target=_blank */
      id_t ucc = cfg ? m0(cfg, "userContentController") : NULL;
      id_t usCls = K("WKUserScript");
      if (ucc && usCls) {
          id_t script = m0(usCls, "alloc");
          script = ((id_t (*)(id_t, SEL_T, id_t, long, int))objc_msgSend)(
              script, S("initWithSource:injectionTime:forMainFrameOnly:"),
              ns("document.addEventListener('click',function(e){var a=e.target.closest&&e.target.closest('a[target]');if(a)a.removeAttribute('target');},true);window.open=function(u){if(u)location.href=u;return window;};"),
              0L, 0);
          if (script) { v1(ucc, "addUserScript:", script); v0(script, "release"); }
      }
    }
    id_t web = m0(wkCls, "alloc");
    web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        web, S("initWithFrame:configuration:"), RECT(0, 0, ww, wh), cfg);
    if (cfg) v0(cfg, "release");
    if (!web) { dbNote("链接打不开，稍后再试"); return; }
    g_daLinkWeb = web;
    v1(web, "setBackgroundColor:", rgbd(1, 1, 1, 1));
    vBool(web, "setOpaque:", 1);
    ctlEmbedClip(web);
    v1(wrap, "addSubview:", web);
    { id_t u = m1(K("NSURL"), "URLWithString:", ns(url));
      if (u) { id_t req = m1(K("NSURLRequest"), "requestWithURL:", u);
               if (req) v1(web, "loadRequest:", req); } }
    presentModal(mask, card, NULL);
    crumbLog("链接弹窗浏览器 无衔接 card=%.0fx%.0f", cw, cardH);
}

/* ---- build182 搜索结果弹窗:快捷弹窗同款,站点|日期/标题/摘要/序号 ---- */
static CtlCard g_daSrcCtl;
static id_t g_daSrcMask, g_daSrcCard;
static char g_daSrcUrl[40][1024];
static int g_daSrcN;
static void daSourcesClose(void) {
    if (!g_daSrcMask) return;
    id_t mask = g_daSrcMask, card = g_daSrcCard;
    g_daSrcMask = NULL; g_daSrcCard = NULL;
    dismissModal(mask, card, NULL);
}
static void daSourcesTap(int idx) {
    if (idx < 0 || idx >= g_daSrcN || !g_daSrcUrl[idx][0]) return;
    char url[1024]; snprintf(url, sizeof(url), "%s", g_daSrcUrl[idx]);
    daSourcesClose();
    daHostOpenLink(url); /* 点条目浏览器弹窗,内部跳转不跳出 */
}
void daHostSourcesPopup(const char **titles, const char **sites,
                        const char **dates, const char **snippets,
                        const char **urls, int n) {
    if (!titles || n <= 0) return;
    if (n > 40) n = 40;
    if (g_daSrcMask) daSourcesClose();
    dismissKeyboard();
    if (!ctlConnectedCard(&g_daSrcCtl, NULL, "搜索结果", 2430, 2430,
                          ctlBodyH())) return;
    id_t mask = g_daSrcCtl.mask, card = g_daSrcCtl.card;
    double cw = g_daSrcCtl.cardW, cardH = g_daSrcCtl.bodyH;
    g_daSrcMask = mask; g_daSrcCard = card; g_daSrcN = n;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cw - 96, 28,
             "搜索结果", CE_TOOL_TITLE_FS, 0.36, ceInk());
    { char sub[64]; snprintf(sub, sizeof(sub), "%d 个网页 · 点条目在弹窗内打开", n);
      newLabel(card, 20, 42, cw - 40, 20, sub, 12.5, 0.06, ceMuted()); }
    { id_t xb = btnGhost("❌", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
      newTap(xb, "doMuse:", 2430); v1(card, "addSubview:", xb); }
    id_t scroll = initFrame(C("UIScrollView"), RECT(8, 64, cw - 16, cardH - 72));
    v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
    v1(card, "addSubview:", scroll);
    double y = 0;
    for (int i = 0; i < n; i++) {
        snprintf(g_daSrcUrl[i], sizeof(g_daSrcUrl[i]), "%s", urls && urls[i] ? urls[i] : "");
        char head[256], title[512], snip[768];
        snprintf(head, sizeof(head), "%s%s%s",
                 sites && sites[i] && sites[i][0] ? sites[i] : "网页",
                 dates && dates[i] && dates[i][0] ? " | " : "",
                 dates && dates[i] ? dates[i] : "");
        snprintf(title, sizeof(title), "%s", titles[i] && titles[i][0] ? titles[i] : head);
        snprintf(snip, sizeof(snip), "%s", snippets && snippets[i] ? snippets[i] : "");
        id_t row = initFrame(C("UIView"), RECT(4, y, cw - 24, 104));
        if (row) {
            v1(row, "setBackgroundColor:", tinted(ceMuted(), 0.07));
            dbRound(row, 16.0);
            v1(scroll, "addSubview:", row);
            id_t hl = newLabel(row, 14, 8, cw - 110, 18, head, 12.0, 0.05, ceMuted());
            if (hl) v1Long(hl, "setNumberOfLines:", 1);
            char num[16]; snprintf(num, sizeof(num), "%d", i + 1);
            id_t nl = newLabel(row, cw - 64, 8, 36, 18, num, 12.0, 0.05, ceMuted());
            if (nl) v1Long(nl, "setTextAlignment:", 2);
            id_t tl = newLabel(row, 14, 28, cw - 52, 22, title, 15.0, 0.3, ceInk());
            if (tl) { v1Long(tl, "setNumberOfLines:", 1); v1Long(tl, "setLineBreakMode:", 5); }
            id_t sl = newLabel(row, 14, 52, cw - 52, 44, snip, 12.5, 0.05, ceMuted());
            if (sl) v1Long(sl, "setNumberOfLines:", 2);
            /* build194 整行透明覆盖钮:旧 btnGhost 不透明胶囊(h/2圆角)
               盖住站点/标题/摘要=空白大椭圆 */ 
            newOverlayBtn(row, 0, 0, cw - 24, 104, "doMuse:", 24340 + i);
        }
        y += 112;
    }
    vSize(scroll, "setContentSize:", (CGSize_t){cw - 16, y + 4.0});
    presentModal(mask, card, NULL);
    crumbLog("搜索结果弹窗 n=%d", n);
}

/* ---- 左卡：六 AI 通用左侧页（sideItems + 历史对话） ---- */
#define DA_LEFT_TAG0 24840
static char g_daSideKeys[40][64];
static int g_daLeftMainOff339, g_daLeftStashOff339; /* build339 左侧重做分页窗 */
static char g_daSideLabels[40][64]; /* build333 功能行文案,点后提示用 */
static int g_daSideN;
static char g_daConvIds[80][160];
static char g_daConvTitles[80][200];
static int g_daConvN;
static unsigned long g_daLeftSigCache = 0;
/* build333 收纳对话(本地):此前无收纳实现,按钮/状态/被收纳列表
   全看不见。按 AI 存 chat3 KV(key=stash_<ai>),行格式 id\t标题;
   主列表不显已收纳,下方「已收纳对话」区单独列,点开二次确认。
   build335 收纳重复根因(真机豆包已收纳63条,滕王阁/测试同名重复,
   上限64):无href行桥给合成id idx_<序号>_<标题>,序号随刮取元素序
   漂移;旧判定只认精确/后缀,序号一变认不出已收纳,历史区复活该行,
   再点收纳又追加一条,循环攒满;href绝对/query/尾斜杠变体同理。
   载入去重又不回写,脏数据常驻。修:真实id归一化(去源站/query/
   hash/尾斜杠,取末段或cid类参数)同id只一条,真实同名不同id
   保留;无真实id按 provider+标题归一+归一化链接指纹去重(合成id
   序号不入指纹);一真一合成同名合并并升级为真实id(合成行点击
   本就按标题首匹配,同名不可区分)。载入自愈去重并回写持久化;
   计数口径:历史=未收纳,已收纳单独计,两区不重叠,副标题/徽标/
   区标题同走 daStashVisibleN()=去重后扣墓碑的可见数。 */
#define DA_STASH_MAX 64
static char g_daStashIds[DA_STASH_MAX][160];
static char g_daStashTitles[DA_STASH_MAX][200];
static int g_daStashN;
static int g_daStashAi = -1;
/* 收纳展开态在六AI状态机 DaLeftState.stashExpanded(每AI独立) */
static int g_daConvStashedRow[80]; /* 显示行是否已收纳(与 g_daConvIds 对位) */
static void daStashSave(void); /* 载入自愈回写前置声明 */
/* 合成id:桥无href时 idx_<序号>_<标题>,模型兜底 conv_<序号>;
   序号不稳定,绝不能当真实会话id比对/去重 */
static int daStashIsSynthetic(const char *cid) {
    if (!cid || !cid[0]) return 1;
    if (!strncmp(cid, "idx_", 4)) {
        const char *p = cid + 4;
        if (*p >= '0' && *p <= '9') {
            while (*p >= '0' && *p <= '9') p++;
            if (*p == '_') return 1;
        }
    }
    if (!strncmp(cid, "conv_", 5)) {
        const char *p = cid + 5;
        if (!*p) return 1;
        while (*p >= '0' && *p <= '9') p++;
        if (!*p) return 1;
    }
    return 0;
}
static const char *daStashSynthTitle(const char *cid) {
    if (!cid || strncmp(cid, "idx_", 4)) return NULL;
    const char *p = cid + 4;
    if (!(*p >= '0' && *p <= '9')) return NULL;
    while (*p >= '0' && *p <= '9') p++;
    return (*p == '_' && p[1]) ? p + 1 : NULL;
}
/* 标题归一:去全部空白(含全角空格/NBSP),与桥 titleKey 同口径 */
static void daStashTitleNorm(const char *title, char *out, int cap) {
    int o = 0;
    if (cap <= 0) return;
    out[0] = 0;
    if (!title) return;
    const unsigned char *p = (const unsigned char *)title;
    while (*p && o < cap - 1) {
        if (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') {
            p++; continue;
        }
        if (p[0] == 0xE3 && p[1] == 0x80 && p[2] == 0x80) { p += 3; continue; }
        if (p[0] == 0xC2 && p[1] == 0xA0) { p += 2; continue; }
        out[o++] = (char)*p++;
    }
    out[o] = 0;
}
static int daStashHexVal(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}
static void daStashPctDecode(const char *s, int len, char *out, int cap) {
    int o = 0;
    if (cap <= 0) return;
    for (int i = 0; i < len && o < cap - 1; i++) {
        if (s[i] == '%' && i + 2 < len &&
            daStashHexVal(s[i + 1]) >= 0 && daStashHexVal(s[i + 2]) >= 0) {
            out[o++] = (char)(daStashHexVal(s[i + 1]) * 16 +
                              daStashHexVal(s[i + 2]));
            i += 2;
        } else out[o++] = s[i];
    }
    out[o] = 0;
}
/* 真实id段判定:长度够+id字符集+非通用路径词;中文标题段不算真实id */
static int daStashSegRealMin(const char *seg, int minLen) {
    static const char *generic[] = {
        "chat", "c", "app", "thread", "threads", "conversation",
        "conversations", "session", "sessions", "new", "home", "index",
        "detail", "details", "share", "message", "messages", "side-chat",
        "sidechat", "main", "history", NULL };
    if ((int)strlen(seg) < minLen) return 0;
    for (int i = 0; generic[i]; i++)
        if (!strcmp(seg, generic[i])) return 0;
    for (const char *p = seg; *p; p++) {
        char c = *p;
        if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
              (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '~' ||
              c == '-' || c == ':' || c == '@' || c == '+' || c == '='))
            return 0;
    }
    return 1;
}
/* 真实会话id归一化键:去源站/query/hash/尾斜杠,优先 cid 类参数,
   其次路径末个真实段(/chat/<id>、/c/<id>、裸id同键);无真实id返0 */
static int daStashRealKey(const char *cid, char *out, int cap) {
    if (cap <= 0) return 0;
    out[0] = 0;
    if (!cid || !cid[0] || daStashIsSynthetic(cid)) return 0;
    char buf[320];
    snprintf(buf, sizeof(buf), "%s", cid);
    char *s = buf;
    while (*s == ' ' || *s == '\t') s++;
    char *e = s + strlen(s);
    while (e > s && (e[-1] == ' ' || e[-1] == '\t' ||
                     e[-1] == '\r' || e[-1] == '\n')) *--e = 0;
    char *hash = strchr(s, '#');
    if (hash) *hash = 0;
    char strong[192] = "", plain[192] = "";
    char *q = strchr(s, '?');
    if (q) {
        *q = 0;
        char *p = q + 1;
        while (*p) {
            char *amp = strchr(p, '&');
            if (amp) *amp = 0;
            char *eq = strchr(p, '=');
            if (eq && eq[1]) {
                *eq = 0;
                char val[192];
                daStashPctDecode(eq + 1, (int)strlen(eq + 1),
                                 val, sizeof(val));
                if (!strcmp(p, "cid") || !strcmp(p, "conversation_id") ||
                    !strcmp(p, "conversationId") ||
                    !strcmp(p, "thread_id") || !strcmp(p, "threadId") ||
                    !strcmp(p, "chat_id") || !strcmp(p, "chatId") ||
                    !strcmp(p, "session_id") || !strcmp(p, "sessionId"))
                    snprintf(strong, sizeof(strong), "%s", val);
                else if (!strcmp(p, "id"))
                    snprintf(plain, sizeof(plain), "%s", val);
            }
            if (!amp) break;
            p = amp + 1;
        }
    }
    char *path = s;
    char *scheme = strstr(s, "://");
    if (scheme) {
        char *slash = strchr(scheme + 3, '/');
        path = slash ? slash : (char *)"";
    }
    char work[320];
    snprintf(work, sizeof(work), "%s", path);
    unsigned long pl = strlen(work);
    while (pl > 1 && work[pl - 1] == '/') work[--pl] = 0;
    char segKey[192] = "";
    for (;;) {
        char *slash = strrchr(work, '/');
        const char *seg = slash ? slash + 1 : work;
        char dec[192];
        daStashPctDecode(seg, (int)strlen(seg), dec, sizeof(dec));
        if (daStashSegRealMin(dec, 4)) {
            snprintf(segKey, sizeof(segKey), "%s", dec);
            break;
        }
        if (!slash) break;
        *slash = 0;
        if (!work[0]) break;
    }
    const char *pick = NULL;
    if (daStashSegRealMin(strong, 3)) pick = strong;
    else if (segKey[0]) pick = segKey;
    else if (daStashSegRealMin(plain, 4)) pick = plain;
    if (!pick) return 0;
    snprintf(out, cap, "id:%s", pick);
    return 1;
}
/* build335 主聊天/无真实cid合成主行判定(六家共用):这类行账号侧
   无可删对话,行内不给删除钮,改清空本地/开新对话入口。
   认:空cid、muse-main/*-main、根/主页路径、标题「主聊天」且无
   真实cid(含 idx_<n>_主聊天、muse-row: 合成行)。
   不认:idx_/conv_/muse-row: 的普通标题行(无href的真实对话,删
   除走标题菜单,如豆包 build335 菜单修)、标题「主聊天」但带真
   实cid(用户改名的真实对话)——普通真实对话删除入口不变。 */
static int daLeftMainNoDelete335(const char *cid, const char *title) {
    if (!cid || !cid[0]) return 1;
    if (!strcmp(cid, "muse-main") || !strcmp(cid, "/") ||
        !strcmp(cid, "main")) return 1;
    unsigned long cl = strlen(cid);
    if (cl > 5 && !strcmp(cid + cl - 5, "-main") &&
        !strchr(cid, '/')) return 1; /* 合成主行 *-main,真实id带路径不误伤 */
    /* 根/主页路径:去源站/query/hash/尾斜杠后只剩通用段 */
    {
        char buf[320];
        snprintf(buf, sizeof(buf), "%s", cid);
        char *s = buf;
        char *hash = strchr(s, '#'); if (hash) *hash = 0;
        char *q = strchr(s, '?'); if (q) *q = 0;
        char *scheme = strstr(s, "://");
        if (scheme) {
            char *slash = strchr(scheme + 3, '/');
            s = slash ? slash : (char *)"";
        }
        unsigned long pl = strlen(s);
        while (pl > 1 && s[pl - 1] == '/') s[--pl] = 0;
        static const char *roots[] = { "", "/", "/home", "/index",
            "/new", "/chat", "/c", "/app", "/main", "home", "index",
            "new", "chat", "app", NULL };
        for (int i = 0; roots[i]; i++)
            if (!strcmp(s, roots[i])) return 1;
    }
    char tn[224];
    const char *t = (title && title[0]) ? title : daStashSynthTitle(cid);
    daStashTitleNorm(t ? t : "", tn, sizeof(tn));
    if (!strcmp(tn, "主聊天")) {
        if (daStashIsSynthetic(cid)) return 1;
        if (!strncmp(cid, "muse-row:", 9)) return 1;
        char key[192];
        if (!daStashRealKey(cid, key, sizeof(key))) return 1;
    }
    return 0;
}
/* 无真实id指纹:provider(收纳集本身按AI隔离,显式入键)+标题归一+
   归一化链接(合成id链接为空,序号漂移不产生新指纹) */
static void daStashFingerKey(const char *cid, const char *title,
                             char *out, int cap) {
    char tn[224];
    const char *t = (title && title[0]) ? title : daStashSynthTitle(cid);
    daStashTitleNorm(t ? t : "", tn, sizeof(tn));
    char link[256];
    link[0] = 0;
    if (cid && cid[0] && !daStashIsSynthetic(cid)) {
        char buf[256];
        snprintf(buf, sizeof(buf), "%s", cid);
        char *s = buf;
        while (*s == ' ' || *s == '\t') s++;
        char *hash = strchr(s, '#');
        if (hash) *hash = 0;
        char *q = strchr(s, '?');
        if (q) *q = 0;
        char *scheme = strstr(s, "://");
        if (scheme) {
            char *slash = strchr(scheme + 3, '/');
            s = slash ? slash : (char *)"";
        }
        snprintf(link, sizeof(link), "%s", s);
        unsigned long ll = strlen(link);
        while (ll > 1 && link[ll - 1] == '/') link[--ll] = 0;
    }
    snprintf(out, cap, "fp:%s|%s|%s",
             daKeyOf(g_daStashAi >= 0 ? g_daStashAi : aiCurIdx()), tn, link);
}
/* 同一对话判定(收纳/历史共用):双真实id比归一化键(同名不同id
   保留);双无真实id比指纹;一真一合成同名合并(合成行不可区分) */
static int daStashEntrySame(const char *cidA, const char *titleA,
                            const char *cidB, const char *titleB) {
    if (!cidA || !cidA[0] || !cidB || !cidB[0]) return 0;
    if (!strcmp(cidA, cidB)) return 1;
    char ka[512], kb[512];
    int ra = daStashRealKey(cidA, ka, sizeof(ka));
    int rb = daStashRealKey(cidB, kb, sizeof(kb));
    if (ra && rb) return !strcmp(ka, kb);
    if (!ra && !rb) {
        daStashFingerKey(cidA, titleA, ka, sizeof(ka));
        daStashFingerKey(cidB, titleB, kb, sizeof(kb));
        return !strcmp(ka, kb);
    }
    char ta[224], tb[224];
    const char *tA = (titleA && titleA[0]) ? titleA
                                           : daStashSynthTitle(cidA);
    const char *tB = (titleB && titleB[0]) ? titleB
                                           : daStashSynthTitle(cidB);
    daStashTitleNorm(tA ? tA : "", ta, sizeof(ta));
    daStashTitleNorm(tB ? tB : "", tb, sizeof(tb));
    return ta[0] && !strcmp(ta, tb) && strcmp(ta, "未命名对话") != 0;
}
/* 同对话判定(墓碑/当前行等无标题场景):真实id比归一化键(路径/裸id/
   query变体同认,旧后缀比对会误并尾段相同异id已弃);合成id比内嵌
   标题指纹;一真一合成无标题不可判,返0由带标题入口处理 */
static int daIdSame(const char *a, const char *b) {
    if (!a || !b || !a[0] || !b[0]) return 0;
    if (!strcmp(a, b)) return 1;
    char ka[512], kb[512];
    int ra = daStashRealKey(a, ka, sizeof(ka));
    int rb = daStashRealKey(b, kb, sizeof(kb));
    if (ra && rb) return !strcmp(ka, kb);
    if (!ra && !rb && daStashSynthTitle(a) && daStashSynthTitle(b)) {
        daStashFingerKey(a, NULL, ka, sizeof(ka));
        daStashFingerKey(b, NULL, kb, sizeof(kb));
        return !strcmp(ka, kb);
    }
    return 0;
}
/* 去重保留位升级:合成id被真实id顶替(点开可直达),脏href换干净
   path,空标题补真实标题;位置不变 */
static void daStashUpgradeKept(int kept, const char *cid,
                               const char *title) {
    if (daStashIsSynthetic(g_daStashIds[kept]) &&
        !daStashIsSynthetic(cid)) {
        snprintf(g_daStashIds[kept], 160, "%s", cid);
        if (title && title[0])
            snprintf(g_daStashTitles[kept], 200, "%s", title);
    } else if ((strstr(g_daStashIds[kept], "://") ||
                strchr(g_daStashIds[kept], '?')) &&
               !strstr(cid, "://") && !strchr(cid, '?')) {
        snprintf(g_daStashIds[kept], 160, "%s", cid);
    } else if ((!g_daStashTitles[kept][0] ||
                !strcmp(g_daStashTitles[kept], "未命名对话")) &&
               title && title[0]) {
        snprintf(g_daStashTitles[kept], 200, "%s", title);
    }
}
/* 内存集去重压实(保存前最后防线):同对话只留首条,返清掉条数 */
static int daStashCompact(void) {
    int removed = 0;
    for (int i = 0; i < g_daStashN; i++) {
        for (int j = g_daStashN - 1; j > i; j--) {
            if (!daStashEntrySame(g_daStashIds[i], g_daStashTitles[i],
                                  g_daStashIds[j], g_daStashTitles[j]))
                continue;
            daStashUpgradeKept(i, g_daStashIds[j], g_daStashTitles[j]);
            for (int k = j + 1; k < g_daStashN; k++) {
                memcpy(g_daStashIds[k - 1], g_daStashIds[k], 160);
                memcpy(g_daStashTitles[k - 1], g_daStashTitles[k], 200);
            }
            g_daStashN--;
            removed++;
        }
    }
    return removed;
}
static void daStashLoad(void) {
    int ai = aiCurIdx();
    if (g_daStashAi == ai) return;
    g_daStashN = 0;
    storeEnsureOpen();
    if (!storeReady()) { g_daStashAi = -1; return; } /* 未就绪不标已载,下次重试自愈 */
    g_daStashAi = ai;
    char key[40];
    snprintf(key, sizeof(key), "stash_%s", daKeyOf(ai));
    long len = 0;
    char *txt = storeKvGet("chat3", key, &len);
    if (!txt) return;
    /* 自愈:逐行按真实id/指纹去重(超上限的唯一条目也先去重再截断,
       旧版截断在前会把后面的真实条目挡在门外);有清掉/升级/坏行
       即回写持久化,63条假计数一次清净不再复活 */
    int rawN = 0, dirty = 0;
    for (char *p = txt; *p; ) {
        char *nl = strchr(p, '\n');
        if (nl) *nl = 0;
        if (p[0]) {
            rawN++;
            char *tab = strchr(p, '\t');
            if (!tab || tab == p) {
                dirty = 1; /* 坏行清掉 */
            } else {
                *tab = 0;
                const char *title = tab[1] ? tab + 1 : "未命名对话";
                if (!tab[1]) dirty = 1;
                int dupAt = -1;
                for (int k = 0; k < g_daStashN && dupAt < 0; k++)
                    if (daStashEntrySame(g_daStashIds[k],
                                         g_daStashTitles[k], p, title))
                        dupAt = k;
                if (dupAt >= 0) {
                    dirty = 1;
                    daStashUpgradeKept(dupAt, p, title);
                } else if (g_daStashN >= DA_STASH_MAX) {
                    dirty = 1; /* 超上限唯一条目旧版亦不可见,回写截断 */
                } else {
                    snprintf(g_daStashIds[g_daStashN], 160, "%s", p);
                    snprintf(g_daStashTitles[g_daStashN], 200, "%s", title);
                    g_daStashN++;
                }
            }
        }
        if (!nl) break;
        p = nl + 1;
    }
    free(txt);
    if (dirty) {
        crumbLog("build335 收纳自愈 ai=%s raw=%d kept=%d",
                 daKeyOf(ai), rawN, g_daStashN);
        daStashSave(); /* 回写去重后持久化 */
    }
}
static void daStashSave(void) {
    /* 只写已载入AI的集,防切AI竞态把别家收纳写进当前key */
    if (g_daStashAi >= 0 && g_daStashAi != aiCurIdx()) return;
    daStashCompact(); /* 写入前防重复入队最后防线 */
    storeEnsureOpen();
    if (!storeReady()) return;
    static char buf[DA_STASH_MAX * 368];
    int off = 0;
    for (int i = 0; i < g_daStashN; i++) {
        char id[160], ti[200];
        snprintf(id, sizeof(id), "%s", g_daStashIds[i]);
        snprintf(ti, sizeof(ti), "%s", g_daStashTitles[i]);
        for (char *q = id; *q; q++) if (*q == '\t' || *q == '\n') *q = ' ';
        for (char *q = ti; *q; q++) if (*q == '\t' || *q == '\n') *q = ' ';
        int w = snprintf(buf + off, sizeof(buf) - off, "%s\t%s\n", id, ti);
        if (w < 0 || off + w >= (int)sizeof(buf)) break;
        off += w;
    }
    char key[40];
    snprintf(key, sizeof(key), "stash_%s", daKeyOf(aiCurIdx()));
    ids_kv_set(g_store, "chat3", key, buf, off);
}
static int daStashHasTitle(const char *cid, const char *title) {
    if (!cid || !cid[0]) return 0;
    daStashLoad();
    /* build346 精确id快路:收集每行扫收纳集,先strcmp命中免
       EntrySame双路realkey解析,大历史左卡重建不卡 */
    for (int i = 0; i < g_daStashN; i++)
        if (!strcmp(g_daStashIds[i], cid)) return 1;
    for (int i = 0; i < g_daStashN; i++)
        if (daStashEntrySame(g_daStashIds[i], g_daStashTitles[i],
                             cid, title)) return 1;
    return 0;
}
/* 返回:1 已收纳 0 已取消 -1 已满未入队(不冒充取消) */
static int daStashToggle(const char *cid, const char *title) {
    if (!cid || !cid[0]) return 0;
    daStashLoad();
    int found = 0;
    /* 取消时清全部同对话条目(防历史重复残留一条计数不清);
       收纳时同判定先查,已在集内绝不重复入队 */
    for (int i = g_daStashN - 1; i >= 0; i--) {
        if (!daStashEntrySame(g_daStashIds[i], g_daStashTitles[i],
                              cid, title)) continue;
        for (int j = i + 1; j < g_daStashN; j++) {
            memcpy(g_daStashIds[j - 1], g_daStashIds[j], 160);
            memcpy(g_daStashTitles[j - 1], g_daStashTitles[j], 200);
        }
        g_daStashN--;
        found = 1;
    }
    if (found) { daStashSave(); return 0; }
    if (g_daStashN >= DA_STASH_MAX) return -1;
    snprintf(g_daStashIds[g_daStashN], 160, "%s", cid);
    snprintf(g_daStashTitles[g_daStashN], 200, "%s",
             title && title[0] ? title : "未命名对话");
    g_daStashN++;
    daStashSave();
    return 1;
}
static void daStashRemoveTitle(const char *cid, const char *title) {
    if (daStashHasTitle(cid, title)) daStashToggle(cid, title);
}
/* 删除墓碑(宿主侧):确认删即入墓碑,主列表/已收纳区当场不显该行。
   build346 状态机:0删除中(失败撤最旧恢复+重试档) 1已删待清
   收纳(桥成功回读daHostDeleteOk346/一键删done) 2verify回读窗
   (一键删部分/取消,20s内挡陈旧刮取,过期恢复行供重试)。
   一键删批次allFlag进行中不走45s猜测清理(JS队列可跑数分钟)。 */
static void daLeftPendRemoveAt346(int i) {
    for (int j = i + 1; j < g_daLeftPendN; j++) {
        memcpy(g_daLeftPendIds[j - 1], g_daLeftPendIds[j], 160);
        memcpy(g_daLeftPendTitles[j - 1], g_daLeftPendTitles[j], 200);
        g_daLeftPendAi[j - 1] = g_daLeftPendAi[j];
        g_daLeftPendAt[j - 1] = g_daLeftPendAt[j];
        g_daLeftPendState346[j - 1] = g_daLeftPendState346[j];
        g_daLeftPendAll346[j - 1] = g_daLeftPendAll346[j];
    }
    g_daLeftPendN--;
}
static int daLeftIsVirtual347(const char *cid) {
    return cid && !strncmp(cid, "local:menu-no-item:", 19);
}
static int daLeftPendExpired347(int i, double now) {
    int st = g_daLeftPendState346[i];
    double age = now - g_daLeftPendAt[i];
    if (st == 2 && age > 20.0) return 1;   /* verify过期恢复 */
    if (st == 3 && age > 120.0) return 1;  /* build347 待回读过期不假成功 */
    if (st == 4 && age > 600.0) return 1;  /* build347 虚拟键本地清窗 */
    return 0;
}
static int daLeftPendHasTitle347(const char *cid, const char *title) {
    /* build347 左列表渲染读墓碑:pendingDeleteAll标志(非主行)+精确/
       归一id+标题兜底(任一侧虚拟/合成无真实id时同名拦截,双真实
       同名不同id不误藏)。墓碑不再只写不读。 */
    if (g_daPendDeleteAll347[aiCurIdx()] && cid && cid[0] &&
        !daLeftMainNoDelete335(cid, title)) return 1;
    if (!cid || !cid[0]) return 0;
    double now = caNow();
    char tn[224];
    daStashTitleNorm(title ? title : "", tn, sizeof(tn));
    char rk[192];
    int cidReal = daStashRealKey(cid, rk, sizeof(rk));
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiCurIdx()) continue;
        if (daLeftPendExpired347(i, now)) continue;
        if (!strcmp(g_daLeftPendIds[i], cid) ||
            daIdSame(g_daLeftPendIds[i], cid)) return 1;
        if (!tn[0] || !strcmp(tn, "未命名对话")) continue;
        char pk[192];
        int pendReal = daStashRealKey(g_daLeftPendIds[i], pk, sizeof(pk));
        if (cidReal && pendReal) continue; /* 双真实只认id */
        char pn[224];
        daStashTitleNorm(g_daLeftPendTitles[i], pn, sizeof(pn));
        if (pn[0] && !strcmp(pn, tn)) return 1; /* 标题兜底拦截复活 */
    }
    return 0;
}
static void daLeftPendAddInternal346(const char *cid, const char *title,
                                     int allFlag) {
    if (!cid || !cid[0]) return;
    int ai = aiCurIdx();
    for (int i = 0; i < g_daLeftPendN; i++) { /* 已有条目升级回删除中 */
        if (g_daLeftPendAi[i] != ai) continue;
        if (!strcmp(g_daLeftPendIds[i], cid) ||
            daIdSame(g_daLeftPendIds[i], cid) ||
            daStashEntrySame(g_daLeftPendIds[i], g_daLeftPendTitles[i],
                             cid, title)) { /* build347 标题兜底去重 */
            g_daLeftPendState346[i] = 0;
            g_daLeftPendAt[i] = caNow();
            if (allFlag) g_daLeftPendAll346[i] = 1;
            return;
        }
    }
    if (g_daLeftPendN >= DA_LEFT_PEND_MAX) {
        int evict = 0; /* 先挤已终态,删除中最后挤 */
        for (int i = 0; i < g_daLeftPendN; i++)
            if (g_daLeftPendState346[i] != 0) { evict = i; break; }
        daLeftPendRemoveAt346(evict);
    }
    snprintf(g_daLeftPendIds[g_daLeftPendN], 160, "%s", cid);
    snprintf(g_daLeftPendTitles[g_daLeftPendN], 200, "%s",
             title && title[0] ? title : "未命名对话");
    g_daLeftPendAi[g_daLeftPendN] = ai;
    g_daLeftPendAt[g_daLeftPendN] = caNow();
    g_daLeftPendState346[g_daLeftPendN] = 0;
    g_daLeftPendAll346[g_daLeftPendN] = allFlag;
    g_daLeftPendN++;
}
static void daLeftPendAdd(const char *cid, const char *title) {
    daLeftPendAddInternal346(cid, title, 0);
}
static void daLeftPendAddAll346(const char *cid, const char *title) {
    daLeftPendAddInternal346(cid, title, 1);
}
static void daLeftPendLocalClear347(const char *cid, const char *title) {
    /* build347 虚拟键本地直接清:墓碑state4过滤复活+清收纳,不下发bridge */
    daLeftPendAddInternal346(cid, title, 0);
    for (int i = 0; i < g_daLeftPendN; i++)
        if (g_daLeftPendAi[i] == aiCurIdx() &&
            (!strcmp(g_daLeftPendIds[i], cid) ||
             daStashEntrySame(g_daLeftPendIds[i],
                              g_daLeftPendTitles[i], cid, title))) {
            g_daLeftPendState346[i] = 4;
            g_daLeftPendAt[i] = caNow();
        }
    daStashRemoveTitle(cid, title);
}
/* build335 unsupported 撤墓碑:行恢复,但不留档、不给重试删除 */
static void daLeftPendDropOldestNoRetry335(int aiIdx) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiIdx ||
            g_daLeftPendState346[i] != 0) continue;
        daLeftPendRemoveAt346(i);
        return;
    }
}
static void daLeftPendDropOldest(int aiIdx) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiIdx ||
            g_daLeftPendState346[i] != 0) continue;
        /* build335 主行即使误入墓碑,失败也不留档重试 */
        if (daLeftMainNoDelete335(g_daLeftPendIds[i],
                                  g_daLeftPendTitles[i])) {
            daLeftPendDropOldestNoRetry335(aiIdx);
            return;
        }
        /* 失败条目留档待重试:横幅「重试删除」再走墓碑+后台串行删 */
        snprintf(g_daLeftFailIds[aiIdx], 160, "%s", g_daLeftPendIds[i]);
        snprintf(g_daLeftFailTitles[aiIdx], 200, "%s",
                 g_daLeftPendTitles[i]);
        g_daLeftFailHas[aiIdx] = 1;
        daLeftPendRemoveAt346(i);
        return;
    }
}
static int daLeftPendCurN(void) {
    int n = 0;
    for (int i = 0; i < g_daLeftPendN; i++)
        if (g_daLeftPendAi[i] == aiCurIdx() &&
            g_daLeftPendState346[i] == 0) n++;
    return n;
}
static void daLeftPendPrune(void) {
    double now = caNow();
    for (int i = g_daLeftPendN - 1; i >= 0; i--) {
        if (g_daLeftPendAi[i] != aiCurIdx()) continue;
        if (g_daLeftPendState346[i] == 1) {
            /* 已删回读确认:清收纳条目+墓碑(只当前AI收纳集已载入) */
            daStashRemoveTitle(g_daLeftPendIds[i], g_daLeftPendTitles[i]);
            daLeftPendRemoveAt346(i);
        } else if (g_daLeftPendState346[i] == 2) {
            if (now - g_daLeftPendAt[i] > 20.0)
                daLeftPendRemoveAt346(i); /* verify过期行恢复 */
        } else if (g_daLeftPendState346[i] == 3) {
            if (now - g_daLeftPendAt[i] > 120.0)
                daLeftPendRemoveAt346(i); /* build347 待回读超时恢复,不清收纳不假成功 */
        } else if (g_daLeftPendState346[i] == 4) {
            if (now - g_daLeftPendAt[i] > 600.0)
                daLeftPendRemoveAt346(i); /* build347 虚拟键本地清窗过期 */
        } else if (g_daLeftPendAll346[i] &&
                   g_daDelKind346[aiCurIdx()] == 1 &&
                   g_daDelState346[aiCurIdx()] == 1 &&
                   now - g_daPendDeleteAllAt347[aiCurIdx()] < 660.0) {
            continue; /* 一键删进行中不猜测清理(总超时660s内) */
        } else if (g_daLeftPendAll346[i] &&
                   g_daDelKind346[aiCurIdx()] == 1 &&
                   g_daDelState346[aiCurIdx()] == 1) {
            /* build347 一键删总超时:批次转verify+清标志+可重试,不假成功 */
            g_daLeftPendState346[i] = 2;
            g_daLeftPendAt[i] = now;
            g_daPendDeleteAll347[aiCurIdx()] = 0;
            g_daDelState346[aiCurIdx()] = 2;
            daLeftNoticeSet(aiCurIdx(), 1,
                "删除全部总超时未确认，未删行将恢复，可重试删除全部");
        } else if (now - g_daLeftPendAt[i] >= 45.0) {
            /* build347 单删超时无回读转verify恢复,不再猜测成功清收纳 */
            g_daLeftPendState346[i] = 2;
            g_daLeftPendAt[i] = now;
        }
    }
}
/* build347 一键删终态:ok(remaining0/failed0)批次转state3待回读,
   回读列表确无该行才晋升state1清收纳;非ok转verify恢复。 */
static void daDelPendFinishAll346(int aiIdx, int ok) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    g_daPendDeleteAll347[aiIdx] = 0;
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiIdx || !g_daLeftPendAll346[i] ||
            g_daLeftPendState346[i] != 0) continue;
        g_daLeftPendState346[i] = ok ? 3 : 2;
        g_daLeftPendAt[i] = caNow();
    }
    if (aiIdx == aiCurIdx()) daLeftPendPrune();
}
static void daLeftPendMarkDone346(int aiIdx, const char *cid) {
    if (!cid || !cid[0]) return;
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiIdx ||
            g_daLeftPendState346[i] != 0) continue;
        if (!strcmp(g_daLeftPendIds[i], cid) ||
            daIdSame(g_daLeftPendIds[i], cid)) {
            g_daLeftPendState346[i] = 1;
            g_daLeftPendAt[i] = caNow();
            break;
        }
    }
    if (aiIdx == aiCurIdx()) daLeftPendPrune();
}
static void daLeftPendRemoveId346(int aiIdx, const char *cid) {
    if (!cid || !cid[0]) return;
    for (int i = g_daLeftPendN - 1; i >= 0; i--) {
        if (g_daLeftPendAi[i] != aiIdx) continue;
        if (!strcmp(g_daLeftPendIds[i], cid) ||
            daIdSame(g_daLeftPendIds[i], cid))
            daLeftPendRemoveAt346(i);
    }
}
static void daLeftPendVerifyId346(int aiIdx, const char *cid) {
    if (!cid || !cid[0]) return;
    for (int i = 0; i < g_daLeftPendN; i++) {
        if (g_daLeftPendAi[i] != aiIdx ||
            g_daLeftPendState346[i] != 0) continue;
        if (!strcmp(g_daLeftPendIds[i], cid) ||
            daIdSame(g_daLeftPendIds[i], cid)) {
            g_daLeftPendState346[i] = 2;
            g_daLeftPendAt[i] = caNow();
        }
    }
}
/* 已收纳可见数:总数扣删除墓碑遮住的,标题/副行计数与列表一致 */
static int daStashVisibleN(void) {
    daStashLoad();
    int n = 0;
    for (int i = 0; i < g_daStashN; i++)
        if (!daLeftPendHasTitle347(g_daStashIds[i],
                                   g_daStashTitles[i])) n++; /* build347 */
    return n;
}
/* 左页横幅提示:信息6s自消(延后钮tag+7),失败常驻点x消(tag+6);
   只存当前一条,新提示顶旧。绝不走 dbNote 聊天状态栏。 */
static id_t g_daLeftNoticeBtn;
static void daLeftNoticeSet(int aiIdx, int kind, const char *msg) {
    if (aiIdx < 0 || aiIdx >= 7) aiIdx = 0;
    snprintf(g_daLeftNotice[aiIdx], 320, "%s", msg ? msg : "");
    g_daLeftNoticeKind[aiIdx] = kind;
    g_daLeftNoticeAt[aiIdx] = caNow();
    if (kind == 1 && aiIdx == aiCurIdx()) g_daLeftNoticeTop = 1;
    id_t oc = K("NSObject");
    if (oc && g_actionTarget && g_daLeftNoticeBtn &&
        respondsTo(oc, "cancelPreviousPerformRequestsWithTarget:selector:object:"))
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            oc, S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doMuse:"), g_daLeftNoticeBtn);
    if (kind != 0 || !g_daLeftNotice[aiIdx][0]) return;
    g_daLeftNoticeBtnAi = aiIdx;
    id_t btn = g_daLeftNoticeBtn;
    if (!btn) { btn = btnGhost("", RECT(0,0,1,1), 10);
                g_daLeftNoticeBtn = btn;
                if (!btn) return;
                v0(btn, "retain"); }
    v1Long(btn, "setTag:", DA_LEFT_TAG0 + 7);
    if (g_actionTarget &&
        respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doMuse:"), btn, 6.0);
}
static void daLeftNoticeClearAi(int aiIdx) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    g_daLeftNotice[aiIdx][0] = 0;
    g_daLeftNoticeKind[aiIdx] = 0;
    if (aiIdx == aiCurIdx()) g_daLeftNoticeTop = 0;
}
/* build187 左页照原豆包界面分组移植:模式胶囊+功能分组框+对话分组框,
   ctlGlassCard液态玻璃组卡(原dbModeRowsBuild同款),行=图标小方块+
   文字+右侧小灰箭头,点按粒子动画恢复原版(doDbBarParticleDown),
   组标题点开/收起走原morph揭开动画(ceRevealMask+CE_ANIM)。 */
static int g_daFuncCollapsed, g_daConvCollapsed;
static int g_daLeftToggleGrp = -1; /* 0功能 1对话 本轮刚切换 */
static double g_daPrevFuncH, g_daPrevConvH;
static int g_daLeftAnimAi = -1;
static void daLeftParticle(id_t b) {
    daCardPressAttach(b); /* 左卡抄查ID胶囊按压0.96/CE_TOOL_PRESS/EXPO,旧粒子砍 */
}
/* 左卡重构图标chip五态:0主题色浅底/1主题色深浅底(当前)/
   2主题色实底白图标(已收纳/新对话,一眼分清)/3灰底(次要)/4红浅底红图标(失败) */
static void daLeftIconChip(id_t parent, double x, double y, double size,
                           const char *sym, int style) {
    id_t chip = initFrame(C("UIView"), RECT(x, y, size, size));
    if (!chip) return;
    v1(chip, "setBackgroundColor:",
       style == 2 ? ceAccent()
       : style == 4 ? tinted(ceRed(), 0.16)
       : style == 3 ? tinted(ceMuted(), 0.14)
       : tinted(ceAccent(), style == 1 ? 0.24 : 0.14));
    dbRound(chip, size * 0.34);
    vBool(chip, "setUserInteractionEnabled:", 0);
    double isz = size * 0.56;
    id_t iv = initFrame(C("UIImageView"),
                        RECT((size - isz) / 2.0, (size - isz) / 2.0, isz, isz));
    if (iv && sym && sym[0]) { static char cN[8][48]; static id_t cI[8]; static int cK;
              id_t im = NULL;
              for (int i=0;i<8;i++) if (cI[i] && cN[i][0] && !strcmp(cN[i],sym)) im=cI[i];
              if (!im) { im = sfSymbol(sym, 16.0);
                if (im) { if (cI[cK]) v0(cI[cK],"release"); /* build189 环覆盖先放旧图 */
                          snprintf(cN[cK],48,"%s",sym); cI[cK]=im; v0(im,"retain"); cK=(cK+1)%8; } }
              if (im) v1(iv, "setImage:", im);
              v1(iv, "setTintColor:",
                 style == 2 ? m0(K("UIColor"), "whiteColor")
                 : style == 4 ? ceRed()
                 : style == 3 ? ceMuted() : ceAccent());
              v1Long(iv, "setContentMode:", 1);
              vBool(iv, "setUserInteractionEnabled:", 0);
              v1(chip, "addSubview:", iv); }
    v1(parent, "addSubview:", chip);
}
static void daLeftChevron(id_t parent, double w, double y) {
    /* build187 右侧小灰箭头:13pt半粗、右距14、垂直居中、muted 0.38 */
    id_t ch = newLabel(parent, w - 26, y + 16, 12, 20, "›",
                       13.0, 0.30, tinted(ceMuted(), 0.38));
    if (ch) { v1Long(ch, "setTextAlignment:", 2);
              vBool(ch, "setUserInteractionEnabled:", 0); }
}
static void daGroupMorphIn(id_t card, int idx) {
    /* 左卡组入场抄查ID胶囊animeFadeIn:opacity0.85->1/0.36 EXPO+
       位移rise8/0.32 EXPO,错峰idx*0.02封顶0.18(同coChip/recChip) */
    double dl = idx * 0.02; if (dl > 0.18) dl = 0.18;
    animeFadeIn(card, dl, 8.0);
}
/* 左卡重构层级:标题区(35e固定)>新对话/搜索胶囊(固定)>
   [左页提示横幅]>历史对话区>已收纳区>左侧功能区。
   每区=区头(图标+标题+右侧计数/动作)+一块真液态玻璃卡
   (applyGlassUnified同胶囊配方,主题色只走ceAccent/ceInk/ceMuted),
   行在卡内透明平铺+内缩分隔线,末行无线。三卡框架/圆角40/手势不动。 */
static void daLeftCardStyle(id_t card, double h); /* 定义在胶囊段 */
#define DA_LEFT_ROW_H 58.0
#define DA_LEFT_FUNC_H 48.0 /* build339 左侧功能紧凑行 */
static double daLeftSectionHeader(double y, double cardW, const char *sym,
                                  const char *title, const char *right,
                                  int rightAccent, long tag, int badgeN) {
    id_t head = initFrame(C("UIView"), RECT(16, y, cardW, 34));
    if (!head) return y + 34;
    daLeftIconChip(head, 2, 4, 26, sym, badgeN > 0 ? 2 : 0);
    newLabel(head, 36, 6, cardW - 36 - 104, 22, title, 14.0, 0.40, ceInk());
    if (badgeN >= 0) { /* 数量徽标:>0主题实底白数,=0灰浅底,常显 */
        char bn[16]; snprintf(bn, sizeof(bn), "%d", badgeN);
        double bw = badgeN >= 100 ? 36 : badgeN >= 10 ? 30 : 24;
        double bx = 36 + (double)(strlen(title) / 3) * 14.5 + 6;
        id_t badge = initFrame(C("UIView"), RECT(bx, 7, bw, 20));
        if (badge) {
            v1(badge, "setBackgroundColor:",
               badgeN > 0 ? ceAccent() : tinted(ceMuted(), 0.16));
            dbRound(badge, 10.0);
            vBool(badge, "setUserInteractionEnabled:", 0);
            id_t bl2 = newLabel(badge, 0, 1, bw, 18, bn, 11.5, 0.42,
                badgeN > 0 ? m0(K("UIColor"), "whiteColor") : ceMuted());
            if (bl2) { v1Long(bl2, "setTextAlignment:", 1);
                       v1Long(bl2, "setNumberOfLines:", 1);
                       vBool(bl2, "setUserInteractionEnabled:", 0); }
            v1(head, "addSubview:", badge);
        }
    }
    if (right && right[0]) {
        double rx = cardW - 170;
        if (badgeN >= 0) { /* 右侧文案不压数量徽标 */
            double badgeEnd = 36 + (double)(strlen(title) / 3) * 14.5 + 6
                            + (badgeN >= 100 ? 36 : badgeN >= 10 ? 30 : 24) + 8;
            if (rx < badgeEnd) rx = badgeEnd;
        }
        id_t rl = newLabel(head, rx, 7, cardW - 8 - rx, 20, right,
                           12.0, rightAccent ? 0.38 : 0.10,
                           rightAccent ? ceAccent() : ceMuted());
        if (rl) { v1Long(rl, "setTextAlignment:", 2);
                  v1Long(rl, "setNumberOfLines:", 1);
                  vBool(rl, "setUserInteractionEnabled:", 0); }
    }
    if (tag > 0) { /* 区头整行可点(已收纳展开/收起) */
        id_t b = newOverlayBtn(head, 0, 0, cardW, 34, "doMuse:", tag);
        if (b) { v1(b, "setAccessibilityLabel:", ns(title));
                 daLeftParticle(b); }
    }
    v1(g_dbDrawerScroll, "addSubview:", head);
    return y + 38; /* 区头34+与卡间距4 */
}
static id_t daLeftSectionCard(double y, double h, double cardW) {
    id_t card = initFrame(C("UIView"), RECT(16, y, cardW, h));
    if (!card) return NULL;
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(card, "setOpaque:", 0);
    applyGlassUnified(card, 24.0); /* 真液态玻璃,同新对话胶囊配方 */
    daLeftCardStyle(card, 48.0);   /* 圆角24真裁剪+去暗影 */
    /* build340 大卡片分组(参考图):玻璃卡下垫同框透明影板,柔影随卡
       上下滚完整跟随;卡本体保持裁剪行不探圆角,影不被裁。影板圆角
       抄卡层现值,数值零改;影板不接触摸不挡行点按/纵滚。 */
    { id_t sh = initFrame(C("UIView"), RECT(16, y, cardW, h));
      if (sh) {
          v1(sh, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
          vBool(sh, "setOpaque:", 0);
          vBool(sh, "setUserInteractionEnabled:", 0);
          id_t sl = m0(sh, "layer"), cl = m0(card, "layer");
          if (sl && cl) mD(sl, "setCornerRadius:",
                           mDouble(cl, "cornerRadius"));
          addShadow(sh, 0.30, 16, 5);
          v1(g_dbDrawerScroll, "addSubview:", sh);
      } }
    v1(g_dbDrawerScroll, "addSubview:", card);
    return card;
}
static void daLeftEmptyRow(id_t card, double y, double w, const char *sym,
                           const char *text) {
    daLeftIconChip(card, 12, y + 11, 32, sym, 3);
    id_t l = newLabel(card, 56, y + 8, w - 56 - 14, 38, text,
                      12.5, 0.08, ceMuted());
    if (l) v1Long(l, "setNumberOfLines:", 2);
}
/* 左页提示横幅:失败红/信息主题色,玻璃卡+图标+文案+x;
   删除失败另带「重试删除」钮(tag+8)。只出现在左卡,不进聊天
   状态栏。返回占高(含下间距)。 */
static double daLeftNoticeBanner(double y, double cardW) {
    int ai = aiCurIdx();
    if (!g_daLeftNotice[ai][0]) return 0;
    int err = g_daLeftNoticeKind[ai] == 1;
    /* build346 删除进行中横幅带取消钮;一键删失败带重试删除全部,
       与单删重试二选一(批量终态优先),都在左卡内 */
    int cancelBtn = g_daDelState346[ai] == 1;
    int retryAll = err && !cancelBtn && g_daDelKind346[ai] == 1 &&
                   g_daDelState346[ai] == 2;
    /* build335 主行失败档(旧残留)不显重试删除 */
    int retry = !retryAll && err && g_daLeftFailHas[ai] &&
        !daLeftMainNoDelete335(g_daLeftFailIds[ai],
                               g_daLeftFailTitles[ai]);
    int actBtn = cancelBtn || retry || retryAll;
    unsigned long bl = strlen(g_daLeftNotice[ai]);
    int lines = (int)(bl / 36) + 1; if (lines > 3) lines = 3;
    double h = 22.0 + lines * 17.0; if (h < 54.0) h = 54.0;
    if (actBtn) h += 42.0; /* 动作钮占底部一行,文案不被挤窄 */
    id_t card = daLeftSectionCard(y, h, cardW);
    if (!card) return 0;
    { id_t tint = initFrame(C("UIView"), RECT(0, 0, cardW, h));
      if (tint) { v1(tint, "setBackgroundColor:",
                     tinted(err ? ceRed() : ceAccent(), 0.13));
                  vBool(tint, "setUserInteractionEnabled:", 0);
                  v1(card, "addSubview:", tint); } }
    daLeftIconChip(card, 12, (h - 34) / 2.0, 34,
                   err ? "exclamationmark.triangle.fill"
                       : "info.circle.fill", err ? 4 : 0);
    id_t tl = newLabel(card, 56, 9,
                       cardW - 56 - 42, h - 16 - (actBtn ? 42 : 0),
                       g_daLeftNotice[ai], 12.5, err ? 0.30 : 0.12,
                       err ? ceRed() : ceInk());
    if (tl) { v1Long(tl, "setNumberOfLines:", 3);
              v1Long(tl, "setLineBreakMode:", 4); }
    if (actBtn) { /* 取消/重试:红实底白字胶囊同位,tag分流 */
        const char *actTxt = cancelBtn ? "取消删除"
                             : retryAll ? "重试删除全部" : "重试删除";
        double actW = retryAll ? 104.0 : 76.0;
        long actTag = cancelBtn ? DA_LEFT_TAG0 + 53
                      : retryAll ? DA_LEFT_TAG0 + 55 : DA_LEFT_TAG0 + 8;
        id_t rp = initFrame(C("UIView"), RECT(56, h - 40, actW, 32));
        if (rp) {
            v1(rp, "setBackgroundColor:", ceRed());
            dbRound(rp, 16.0);
            vBool(rp, "setUserInteractionEnabled:", 0);
            id_t rl2 = newLabel(rp, 0, 6, actW, 20, actTxt, 12.5, 0.40,
                                m0(K("UIColor"), "whiteColor"));
            if (rl2) { v1Long(rl2, "setTextAlignment:", 1);
                       v1Long(rl2, "setNumberOfLines:", 1);
                       vBool(rl2, "setUserInteractionEnabled:", 0); }
            v1(card, "addSubview:", rp);
        }
        id_t rb = newOverlayBtn(card, 54, h - 46, actW + 4, 44,
                                "doMuse:", actTag);
        if (rb) { v1(rb, "setAccessibilityLabel:", ns(actTxt));
                  daLeftParticle(rb); }
    }
    id_t xl = newLabel(card, cardW - 38, (h - 22) / 2.0, 26, 22, "✕",
                       13.0, 0.30, ceMuted());
    if (xl) { v1Long(xl, "setTextAlignment:", 1);
              vBool(xl, "setUserInteractionEnabled:", 0); }
    id_t xb = newOverlayBtn(card, cardW - 46, 0, 46, h, "doMuse:",
                            DA_LEFT_TAG0 + 6);
    if (xb) { v1(xb, "setAccessibilityLabel:", ns("关闭提示"));
              daLeftParticle(xb); }
    return h + 14;
}
/* 左侧功能行:卡内平铺,点按停留在左卡(处理函数不关抽屉) */
static id_t daLeftRow(id_t parent, double y, double w, const char *title,
                      long tag, int isLast) {
    id_t row = initFrame(C("UIView"), RECT(0, y, w, DA_LEFT_FUNC_H));
    if (!row) return NULL;
    v1(row, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    daLeftIconChip(row, 12, 7, 34, "person.crop.circle", 0); /* build346 只剩账号设置行 */
    id_t tl = newLabel(row, 58, 13, w - 58 - 34, 22,
                       title, 15.0, 0.20, ceInk());
    if (tl) { v1Long(tl, "setNumberOfLines:", 1);
              v1Long(tl, "setLineBreakMode:", 4); }
    daLeftChevron(row, w, 2);
    if (!isLast) {
        id_t sep = initFrame(C("UIView"),
                             RECT(58, DA_LEFT_FUNC_H - 0.5, w - 58 - 16, 0.5));
        if (sep) { v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.18));
                   vBool(sep, "setUserInteractionEnabled:", 0);
                   v1(row, "addSubview:", sep); }
    }
    id_t b = newOverlayBtn(row, 0, 0, w, DA_LEFT_FUNC_H, "doMuse:", tag);
    if (b) { v1(b, "setAccessibilityLabel:", ns(title));
             daLeftParticle(b);
             if (respondsTo(b, "setShowsTouchWhenHighlighted:"))
                 vBool(b, "setShowsTouchWhenHighlighted:", 0); }
    v1(parent, "addSubview:", row);
    return row;
}

/* 对话行(左卡重构):点行打开(已收纳先二次确认,当前行弹菜单);
   行内常驻两钮一眼可见——「收纳/已收纳」主题色胶囊(已收纳=实底白字
   对勾,未收纳=浅底收纳盒)+红色删除圆钮,不藏菜单不靠长按。
   tag段受派发门24840-25060限:行24900+idx/收纳24980+idx/
   删除25020+idx,idx<38。行高58,标题+状态副行。 */
static id_t g_daConvRowBox[80];
static id_t g_daConvSeps[80]; /* 各区末行分隔线隐藏 */
static void daConvRow(id_t parent, double y, double w,
                      const char *title, int active, int idx, int stashed) {
    id_t box = initFrame(C("UIView"), RECT(0, y, w, DA_LEFT_ROW_H));
    if (!box) return;
    vBool(box, "setClipsToBounds:", 0);
    /* 当前行主题色浅晕/已收纳行更浅晕,状态不只靠文字 */
    v1(box, "setBackgroundColor:",
       active ? tinted(ceAccent(), 0.11)
       : stashed ? tinted(ceAccent(), 0.06)
       : m0(K("UIColor"), "clearColor"));
    daLeftIconChip(box, 12, 11, 36,
                   stashed ? "archivebox.fill"
                           : (active ? "bubble.left.fill" : "bubble.left"),
                   stashed ? 2 : (active ? 1 : 0));
    { id_t sep = initFrame(C("UIView"),
                           RECT(58, DA_LEFT_ROW_H - 0.5, w - 58 - 16, 0.5));
      if (g_daConvSeps[idx]) v0(g_daConvSeps[idx], "release");
      g_daConvSeps[idx] = sep; if (sep) v0(sep, "retain"); /* build202 全局强持有防行被摘后野指针 */
      if (sep) { v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.18));
                 vBool(sep, "setUserInteractionEnabled:", 0);
                 v1(box, "addSubview:", sep); } }
    /* build335 主行:副行恒明示不可删,行内钮换清空本地/开新对话 */
    int main335 = (idx >= 0 && idx < g_daConvN) &&
        daLeftMainNoDelete335(g_daConvIds[idx], title);
    int hasSub = active || stashed || main335;
    id_t tl = newLabel(box, 58, hasSub ? 9 : 17,
                       w - 58 - 134, 22,
                       title, 15.0, active ? 0.42 : 0.22, ceInk());
    if (tl) { v1Long(tl, "setNumberOfLines:", 1);
              v1Long(tl, "setLineBreakMode:", 4); }
    if (hasSub) {
        const char *sub = main335
            ? (active ? "当前对话 · 主聊天不可删"
               : stashed ? "已收纳 · 主聊天不可删"
                         : "主聊天不可删 · 可清空本地")
            : (active && stashed) ? "当前对话 · 已收纳"
            : stashed ? "已收纳 · 点开需确认" : "当前对话";
        id_t sl = newLabel(box, 58, 33, w - 58 - 134, 16,
                           sub, 11.5, 0.30, ceAccent());
        if (sl) { v1Long(sl, "setNumberOfLines:", 1);
                  v1Long(sl, "setLineBreakMode:", 4); }
    }
    id_t b = newOverlayBtn(box, 0, 0, w, DA_LEFT_ROW_H, "doMuse:",
                           DA_LEFT_TAG0 + 60 + idx);
    if (b) { v1(b, "setAccessibilityLabel:", ns(title));
             daLeftParticle(b);
             if (respondsTo(b, "setShowsTouchWhenHighlighted:"))
                 vBool(b, "setShowsTouchWhenHighlighted:", 0); }
    if (idx < 38) {
        /* 收纳胶囊76x34:图标+文字;已收纳实底白字,未收纳浅底主题字 */
        double px = w - 126;
        id_t pill = initFrame(C("UIView"), RECT(px, 12, 76, 34));
        if (pill) {
            v1(pill, "setBackgroundColor:",
               stashed ? ceAccent() : tinted(ceAccent(), 0.16));
            dbRound(pill, 17.0);
            vBool(pill, "setUserInteractionEnabled:", 0);
            id_t iv = initFrame(C("UIImageView"), RECT(10, 8, 18, 18));
            if (iv) { id_t im = sfSymbol(stashed ? "checkmark.circle.fill"
                                                 : "archivebox", 14.0);
                      if (im) v1(iv, "setImage:", im);
                      v1(iv, "setTintColor:",
                         stashed ? m0(K("UIColor"), "whiteColor") : ceAccent());
                      v1Long(iv, "setContentMode:", 1);
                      vBool(iv, "setUserInteractionEnabled:", 0);
                      v1(pill, "addSubview:", iv); }
            id_t pl = newLabel(pill, 30, 7, 44, 20,
                               stashed ? "已收纳" : "收纳", 12.5, 0.40,
                               stashed ? m0(K("UIColor"), "whiteColor")
                                       : ceAccent());
            if (pl) { v1Long(pl, "setNumberOfLines:", 1);
                      vBool(pl, "setUserInteractionEnabled:", 0); }
            v1(box, "addSubview:", pill);
        }
        id_t pb = newOverlayBtn(box, px - 2, 7, 80, 44, "doMuse:",
                                24980 + idx);
        if (pb) { v1(pb, "setAccessibilityLabel:",
                     ns(stashed ? "取消收纳" : "收纳对话"));
                  daLeftParticle(pb); }
        /* 删除圆钮32:红浅底+红垃圾桶常驻行内,入口明显。
           build335 主行不显删除钮:同位同尺寸换主题色清空/新对话
           钮(几何/圆角数值不动),点按走清空本地确认不删账号。 */
        id_t del = initFrame(C("UIView"), RECT(w - 42, 13, 32, 32));
        if (del) {
            v1(del, "setBackgroundColor:",
               main335 ? tinted(ceAccent(), 0.16)
                       : tinted(ceRed(), 0.14));
            dbRound(del, 16.0);
            vBool(del, "setUserInteractionEnabled:", 0);
            id_t iv = initFrame(C("UIImageView"), RECT(8, 8, 16, 16));
            if (iv) { id_t im = sfSymbol(main335 ? "square.and.pencil"
                                                 : "trash", 14.0);
                      if (im) v1(iv, "setImage:", im);
                      v1(iv, "setTintColor:",
                         main335 ? ceAccent() : ceRed());
                      v1Long(iv, "setContentMode:", 1);
                      vBool(iv, "setUserInteractionEnabled:", 0);
                      v1(del, "addSubview:", iv); }
            v1(box, "addSubview:", del);
        }
        id_t db = newOverlayBtn(box, w - 46, 7, 42, 44, "doMuse:",
                                25020 + idx);
        if (db) { v1(db, "setAccessibilityLabel:",
                     ns(main335 ? "主聊天不可删，清空本地并开新对话"
                                : "删除对话"));
                  daLeftParticle(db); }
    }
    if (g_daConvRowBox[idx]) v0(g_daConvRowBox[idx], "release");
    g_daConvRowBox[idx] = box; v0(box, "retain"); /* build202 同上 */
    v1(parent, "addSubview:", box);
}
/* leftfix:旧豆包侧栏行黑名单(FNV哈希,文案不进构建路径),网页镜像刮到也过滤 */
static int daLeftLabelBlocked(const char *label) {
    if (!label || !label[0]) return 1;
    unsigned h = 2166136261u;
    for (const unsigned char *q = (const unsigned char *)label; *q; q++) {
        if (*q == ' ' || *q == '\t') continue;
        h ^= *q; h *= 16777619u;
    }
    static const unsigned kBlocked[] = {
        0x5348b20cu,0x949087d6u,0x4080e3e6u,0x39c74290u,0xfb3b9bd1u,
        0x0988def4u,0x2a5ab87au,0x1902e077u,0xa34c9030u,0x4d7b7ea7u,
        0xac36121bu,0x8ee74bbeu,0x30f7272cu,0x64daf214u,0x4eb2fd03u,
        0xd7c2fc29u,0x93b0e25du,0xf0d9d968u,0xc2c2881bu,0x5f38fc83u,
        0xcd78b2cfu,0x78724fc1u,0xa555aad7u,0x5355ffe2u,0x77c193ebu,
        0x6c69e4e6u,0xff179fc8u,0x649f8b36u,0x8dbbf075u,0x8c130e98u,
        0x12f1d8ebu,0xe018e1a9u,0xccf69d6bu,0xc42e09ddu };
    for (unsigned i = 0; i < sizeof(kBlocked)/sizeof(kBlocked[0]); i++)
        if (h == kBlocked[i]) return 1;
    return 0;
}
/* build346 左卡展示层过滤:六家只留新建/搜索/历史/账号设置。
   新建/搜索是原生胶囊,历史是原生区,sideItems只放行账号设置类;
   智能体/云盘/会员推广/下载帮助/文件工作区等刮取功能全不进左卡
   (sideItems内部仍供云电脑胶囊定位,展示过滤不删数据)。
   豆包同口径:固定新对话/搜索/历史/收纳箱/删除行 + 账号设置。 */
static int daLeftSideAccount346(const char *key, const char *label) {
    if (!label || !label[0]) return 0;
    static const char *deny[] = { "会员", "充值", "升级", "推广",
        "下载", "帮助", "活动", "广场", "发现", "云电脑", "文件",
        "工作区", "导出", "智能体", "云盘", "订阅", "购买", NULL };
    for (int i = 0; deny[i]; i++)
        if (strstr(label, deny[i])) return 0;
    static const char *allow[] = { "账号设置", "账户设置", "账号与安全",
        "账号管理", "账号中心", "个人设置", "个人中心", "隐私设置",
        "我的账号", "设置", NULL };
    for (int i = 0; allow[i]; i++)
        if (strstr(label, allow[i])) return 1;
    if (strcasestr(label, "settings") || strcasestr(label, "account") ||
        strcasestr(label, "profile")) return 1;
    if (key && (strcasestr(key, "settings") ||
                strcasestr(key, "account"))) return 1;
    return 0;
}
/* build186 胶囊固定层:新对话/搜索对话胶囊挂抽屉本体不进滚动区,
   列表裁剪边界在胶囊下方,上滚不再盖住胶囊只露一截 */
static id_t g_daLeftCap;
static void daLeftCardStyle(id_t card, double h) {
    /* build186 去暗色阴影+圆角跟随自身空间:半径=min(32,高/2),
       胶囊高54半径27不溢出;真裁剪masksToBounds,行不探出圆角外 */
    if (!card) return;
    double r = h / 2.0; if (r > 32.0) r = 32.0;
    id_t layer = m0(card, "layer");
    if (layer) {
        mD(layer, "setCornerRadius:", r);
        if (respondsTo(layer, "setCornerCurve:"))
            v1(layer, "setCornerCurve:", ns("continuous"));
        vBool(layer, "setMasksToBounds:", 1);
        vFloat(layer, "setShadowOpacity:", 0.0f);
        if (respondsTo(layer, "setShadowPath:"))
            v1(layer, "setShadowPath:", NULL);
    }
    vBool(card, "setClipsToBounds:", 1);
}
/* 左卡模型收集(增量diff前置):历史/已收纳/功能三组去重后模型,
   收集在拆建之前,模型没变整卡不拆(防刮取回调频繁整表重建卡抽)。
   纵滚只归外层一层,横滑回中间走外层 requireFail(手势禁区不动)。 */
static int g_daConvActive[80];
static int g_daLeftMainN, g_daLeftMainTotal, g_daLeftStashShown;
static int g_daLeftStashTotal;
static unsigned long g_daLeftCn;
static unsigned long g_daLeftModelSig;
static int g_daLeftModelAi = -1;
static int g_daSelMode345; static int g_daSelN345;
static int g_daSelAi346 = -1; /* build346 多选绑provider,切AI不串选 */
static int daSelHas345(const char *cid);
/* build347 daLeftRowKeys签名:cid优先(真实id归一键/虚拟键原样),
   无真实cid标题兜底local:menu-no-item:<标题哈希>稳定键(合成序号
   漂移不改签名);增量diff只认过滤后行键+标题,签名不变不重建 */
static char g_daLeftRowKeys347[80][224];
static void daLeftRowKey347(const char *cid, const char *title,
                            char *out, int cap) {
    if (daLeftIsVirtual347(cid)) {
        snprintf(out, cap, "%s", cid); return;
    }
    char rk[192];
    if (cid && daStashRealKey(cid, rk, sizeof(rk))) {
        snprintf(out, cap, "%s", rk); return; /* cid优先 */
    }
    char tn[224];
    const char *t = (title && title[0]) ? title : daStashSynthTitle(cid);
    daStashTitleNorm(t ? t : "", tn, sizeof(tn));
    unsigned long h = 1469598103934665603UL;
    for (const char *q = tn; *q; q++)
        h = (h ^ (unsigned char)*q) * 1099511628211UL;
    snprintf(out, cap, "local:menu-no-item:%016lx", h); /* 标题兜底 */
}
static void daLeftCollect(id_t vc) {
    g_daConvN = 0;
    memset(g_daConvStashedRow, 0, sizeof(g_daConvStashedRow));
    memset(g_daConvActive, 0, sizeof(g_daConvActive));
    id_t convs = vc ? m0(vc, "conversations") : NULL;
    g_daLeftCn = convs ? countOf(convs) : 0;
    unsigned long cn = g_daLeftCn;
    g_daLeftMainN = 0; g_daLeftMainTotal = 0; g_daLeftStashShown = 0;
    g_daLeftStashTotal = daStashVisibleN();
    int mainN = 0, mainTotal = 0, stashShown = 0;
    /* build347 回读晋升:state3待回读条目在本轮原始列表确无id/标题
       (且终态后>=1s,防本地秒清模型冒充回读)才转state1清收纳;
       仍在原始列表只过滤不确认。左侧只渲染过滤后列表。 */
    if (cn > 0 || !g_daPendDeleteAll347[aiCurIdx()]) {
        for (int pi = 0; pi < g_daLeftPendN; pi++) {
            if (g_daLeftPendAi[pi] != aiCurIdx() ||
                g_daLeftPendState346[pi] != 3 ||
                caNow() - g_daLeftPendAt[pi] < 1.0) continue;
            int present347 = 0;
            for (unsigned long i = 0; i < cn && i < 400 && !present347; i++) {
                id_t c = atIndex(convs, i);
                const char *cid = c ? utf8(m0(c, "convId")) : NULL;
                const char *ttl = c ? utf8(m0(c, "title")) : NULL;
                if (cid && (!strcmp(cid, g_daLeftPendIds[pi]) ||
                            daStashEntrySame(cid, ttl,
                                g_daLeftPendIds[pi],
                                g_daLeftPendTitles[pi])))
                    present347 = 1;
            }
            if (!present347) g_daLeftPendState346[pi] = 1;
        }
        daLeftPendPrune(); /* 晋升条目清收纳+墓碑 */
        g_daLeftStashTotal = daStashVisibleN();
    }
    /* 历史去重 seen 集独立于显示行:显示封顶30后重复行旧版只比
       显示行,区头总数会虚高;seen 封顶160,超出按新条计 */
    static char seenIds[160][160];
    static char seenTitles[160][200];
    int seenN = 0;
    /* build346 收集扫描上限400(桥模型已封顶300):大历史不线性卡 */
    for (unsigned long i = 0; i < cn && i < 400; i++) {
        id_t c = atIndex(convs, i);
        if (!c) continue;
        const char *cid = utf8(m0(c, "convId"));
        const char *title = utf8(m0(c, "title"));
        if (!cid || !cid[0]) continue;
        const char *ttl = title && title[0] ? title : "未命名对话";
        { DaLeftState *st339 = daLeftStateCur(); /* build339 搜索本地过滤保底 */
          if (st339->mode == DA_LEFT_SEARCH && st339->searchKw[0] &&
              !strcasestr(ttl, st339->searchKw)) continue; }
        if (daLeftPendHasTitle347(cid, ttl)) continue; /* build347 墓碑/标志/标题过滤后才渲染 */
        /* 计数口径:已收纳只进已收纳区,历史只计未收纳,两区不重叠;
           带标题判定认合成id序号漂移/一真一合成,防收纳行在历史复活 */
        if (daStashHasTitle(cid, ttl)) continue;
        /* 历史去重同收纳判定:真实id归一化同id只留首条,真实同名
           不同id保留,无真实id同名指纹合并只留首条 */
        int dup = 0;
        for (int k = 0; k < seenN && !dup; k++)
            if (daStashEntrySame(seenIds[k], seenTitles[k], cid, ttl))
                dup = 1;
        if (dup) continue;
        if (seenN < 160) {
            snprintf(seenIds[seenN], 160, "%s", cid);
            snprintf(seenTitles[seenN], 200, "%s", ttl);
            seenN++;
        }
        mainTotal++;
        if (mainTotal <= g_daLeftMainOff339) continue; /* build339 分页窗 */
        if (mainN >= 12) continue; /* build340 窗12行:同界面只显一页,余下分页/弹窗展开防整表卡死 */
        snprintf(g_daConvIds[g_daConvN], 160, "%s", cid);
        snprintf(g_daConvTitles[g_daConvN], 200, "%s", ttl);
        g_daConvStashedRow[g_daConvN] = 0;
        g_daConvActive[g_daConvN] = mBool0(c, "active");
        g_daConvN++; mainN++;
    }
    if (daLeftStateCur()->stashExpanded) {
        int stashSkip339 = 0;
        for (int si = 0; si < g_daStashN && stashShown < 8; si++) { /* build340 收纳窗8行同上 */
            if (stashSkip339 < g_daLeftStashOff339) { stashSkip339++; continue; }
            const char *cid = g_daStashIds[si];
            if (daLeftPendHasTitle347(cid, g_daStashTitles[si]))
                continue; /* build347 删除中不显,失败恢复 */
            int dup = 0;
            for (int k = 0; k < g_daConvN && !dup; k++)
                if (daStashEntrySame(g_daConvIds[k], g_daConvTitles[k],
                                     cid, g_daStashTitles[si])) dup = 1;
            if (dup) continue; /* 与历史区不重叠显示 */
            int active = 0;
            const char *freshTitle = NULL;
            for (unsigned long i = 0; i < cn; i++) {
                id_t c = atIndex(convs, i);
                const char *cc = c ? utf8(m0(c, "convId")) : NULL;
                const char *ct = c ? utf8(m0(c, "title")) : NULL;
                if (cc && daStashEntrySame(cc, ct, cid,
                                           g_daStashTitles[si])) {
                    active = mBool0(c, "active");
                    if (ct && ct[0]) freshTitle = ct; /* 刮到新标题跟随 */
                    break;
                }
            }
            snprintf(g_daConvIds[g_daConvN], 160, "%s", cid);
            snprintf(g_daConvTitles[g_daConvN], 200, "%s",
                     freshTitle ? freshTitle : g_daStashTitles[si]);
            g_daConvStashedRow[g_daConvN] = 1;
            g_daConvActive[g_daConvN] = active;
            g_daConvN++; stashShown++;
        }
    }
    /* build346 六家统一豆包五项口径:新对话/搜索/历史/收纳箱(本机)/
       多选删除全部为原生固定区,sideItems展示层只过滤出账号设置
       (daLeftSideAccount346),其余刮取功能不进左卡;上限6行。 */
    g_daSideN = 0;
    id_t items = vc ? m0(vc, "sideItems") : NULL;
    unsigned long inAll = items ? countOf(items) : 0;
    for (unsigned long i = 0; i < inAll && i < 60 && g_daSideN < 6; i++) {
        id_t d = atIndex(items, i);
        if (!d) continue;
        const char *key = utf8(m1(d, "objectForKey:", ns("key")));
        const char *label = utf8(m1(d, "objectForKey:", ns("label")));
        if (!key || !key[0] || !label || !label[0]) continue;
        if (daLeftLabelBlocked(label)) continue; /* leftfix旧行清零 */
        if (!daLeftSideAccount346(key, label)) continue;
        int dup = 0;
        for (int k = 0; k < g_daSideN && !dup; k++)
            if (!strcmp(g_daSideKeys[k], key) ||
                !strcmp(g_daSideLabels[k], label)) dup = 1;
        if (dup) continue;
        snprintf(g_daSideKeys[g_daSideN], 64, "%s", key);
        snprintf(g_daSideLabels[g_daSideN], 64, "%s", label);
        g_daSideN++;
    }
    g_daLeftMainN = mainN; g_daLeftMainTotal = mainTotal;
    g_daLeftStashShown = stashShown;
    for (int i = 0; i < g_daConvN && i < 80; i++) /* build347 行键签名 */
        daLeftRowKey347(g_daConvIds[i], g_daConvTitles[i],
                        g_daLeftRowKeys347[i],
                        sizeof(g_daLeftRowKeys347[i]));
    DaLeftState *st = daLeftStateCur();
    if (!st->initAt) st->initAt = caNow();
    if (cn > 0) st->seenConv = 1;
    if (inAll > 0) st->seenSide = 1; /* build346 原始sideItems到过即见过 */
}
/* 加载中空态判定:登录未知,或已登录但本会话还没见过数据且在
   首次刷新12s内 -> 加载中,不报暂无;见过数据/超时才报暂无 */
static int daLeftLoadingEmpty(int seen) {
    if (g_dbLoggedIn == -1) return 1;
    if (g_dbLoggedIn == 0 || seen) return 0;
    DaLeftState *st = daLeftStateCur();
    if (!st->initAt) return 1;
    return caNow() - st->initAt < 12.0;
}
/* 显示模型签名:只含真正上屏的内容(行/区头/横幅/模式/空态桶/
   主题/宽度),刮取顺序抖动与重复行在收集去重后不触发重建 */
static unsigned long daLeftModelSigCalc(double cardW) {
    DaLeftState *st = daLeftStateCur();
    int ai = aiCurIdx();
    unsigned long sig = 1469598103934665603UL;
    sig = sig * 1099511628211UL + (unsigned long)(ai + 1);
    sig = sig * 33 + (unsigned long)st->mode;
    sig = sig * 33 + (st->stashExpanded ? 1UL : 0UL);
    for (const char *q = st->searchKw; *q; q++)
        sig = sig * 37 + (unsigned char)*q;
    for (const char *q = st->funcLabel; *q; q++)
        sig = sig * 41 + (unsigned char)*q;
    sig = sig * 43 + (unsigned long)(g_dbLoggedIn + 1);
    sig = sig * 43 + (daLeftLoadingEmpty(st->seenConv) ? 1UL : 0UL);
    sig = sig * 43 + (daLeftLoadingEmpty(st->seenSide) ? 2UL : 0UL);
    sig = sig * 47 + (unsigned long)g_daLeftMainTotal;
    sig = sig * 47 + (unsigned long)g_daLeftStashTotal;
    sig = sig * 47 + (unsigned long)daLeftPendCurN();
    for (int i = 0; i < g_daConvN; i++) {
        /* build347 增量diff签名认daLeftRowKeys(cid优先标题兜底),
           合成序号漂移/刮取顺序抖动不触发重建 */
        for (const char *q = g_daLeftRowKeys347[i]; *q; q++)
            sig = sig * 53 + (unsigned char)*q;
        for (const char *q = g_daConvTitles[i]; *q; q++)
            sig = sig * 59 + (unsigned char)*q;
        sig = sig * 61 + (g_daConvActive[i] ? 1UL : 0UL)
                        + (g_daConvStashedRow[i] ? 2UL : 0UL);
    }
    for (int i = 0; i < g_daSideN; i++) {
        for (const char *q = g_daSideKeys[i]; *q; q++)
            sig = sig * 67 + (unsigned char)*q;
        for (const char *q = g_daSideLabels[i]; *q; q++)
            sig = sig * 71 + (unsigned char)*q;
    }
    sig = sig * 73 + (unsigned long)g_daLeftNoticeKind[ai];
    sig = sig * 73 + (g_daLeftFailHas[ai] ? 1UL : 0UL);
    /* build346 删除批量/多选态入签名,进度与勾选必上屏 */
    sig = sig * 73 + (unsigned long)(g_daDelKind346[ai] * 4 +
                                     g_daDelState346[ai]);
    sig = sig * 73 + (unsigned long)(g_daDelDone346[ai] * 131 +
                                     g_daDelTotal346[ai] * 17 +
                                     g_daDelFail346[ai]);
    sig = sig * 73 + (unsigned long)((g_daSelMode345 &&
                                      g_daSelAi346 == ai)
                                     ? g_daSelN345 + 1 : 0);
    for (const char *q = g_daLeftNotice[ai]; *q; q++)
        sig = sig * 79 + (unsigned char)*q;
    { double tr, tg, tb;
      sig = sig * 83 + (unsigned long)daHostTheme241(&tr, &tg, &tb); }
    sig = sig * 89 + (unsigned long)(cardW * 2.0);
    return sig;
}
/* 空态到时翻面(加载中->暂无/搜索中->未找到):延后钮tag+9 */
static id_t g_daLeftTickBtn;
static void daLeftTickSchedule(double delay) {
    if (delay < 0.5) delay = 0.5;
    id_t btn = g_daLeftTickBtn;
    if (!btn) { btn = btnGhost("", RECT(0,0,1,1), 10);
                g_daLeftTickBtn = btn;
                if (!btn) return;
                v0(btn, "retain"); }
    v1Long(btn, "setTag:", DA_LEFT_TAG0 + 9);
    id_t oc = K("NSObject");
    if (oc && g_actionTarget &&
        respondsTo(oc, "cancelPreviousPerformRequestsWithTarget:selector:object:"))
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
            oc, S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
            g_actionTarget, S("doMuse:"), btn);
    if (g_actionTarget &&
        respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doMuse:"), btn, delay);
}
/* build337 左卡历史不能滑动(DeepSeek未收纳43显示30/已收纳57真机):
   点按收纳正常=交互没死,只有纵滚不动。两条可达路径都在本文件:
   ①contentSize只认缓存标量g_dbLeftRowsH(35e结构段/签名门/模型门
   三处同口径),缓存与屏上真实行高脱节时contentSize<=视口,30行
   摆在屏上也滚不动;②刮取回调0.2s一轮整表拆建,忙碌门只看滚动
   pan的began/changed,手指刚落下pan还在possible等抽屉pan判定、
   或斜滑抽屉pan已began走ignore放行时,拆建摘掉指下行取消触摸,
   每试一次被取消一次。修:自愈按屏上子视图真实底边算内容高
   (并回写缓存供35e结构段同口径),忙碌门补抽屉pan的began/
   changed,非force(刮取驱动)整表重建在左卡全开时节流>=1s,
   用户动作force不节流。六家共用本文件,同修;三卡手势框架/
   圆角/dock/快捷栏不动。 */
static double g_daLeftLastRebuildAt337;
static void daLeftScrollHeal337(void) {
    if (!g_dbDrawerScroll) return;
    double dw = dbDrawerWidth();
    /* build340 整页上下滑:视口铺满整卡高,标题/胶囊/各组卡都在内容里
       一起滚;不再在胶囊下沿/底边横切一刀把卡圆角割裂,卡上下圆角
       完整跟随滚过浮动 dock 下方(底 inset 让末卡完整滚出)。 */
    double fh = screenBounds().size.h; /* build344 左视口底=卡底圆角跟随 */
    vR(g_dbDrawerScroll, "setFrame:", RECT(0, 0, dw, fh));
    { UIEdgeInsets_t ins340 = {0, 0, fh - dbSideBottom343(fh) + 14.0, 0}; /* build344 末卡底=dock底上方14 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          g_dbDrawerScroll, S("setContentInset:"), ins340); }
    double bottom = 0;
    id_t subs = m0(g_dbDrawerScroll, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        if (!v) continue;
        CGRect_t f = frameOf(v);
        if (f.size.w < 8.0 || f.size.h < 8.0) continue; /* 滚动指示条不计 */
        double b = f.origin.y + f.size.h;
        if (b > bottom) bottom = b;
    }
    double ch = g_dbLeftRowsH;
    if (bottom > 0 && bottom + 48.0 > ch) ch = bottom + 48.0;
    if (ch < fh + 56.0) ch = fh + 56.0; /* 内容不满屏也给滚动空间 */
    if (bottom > 0 && bottom + 48.0 > g_dbLeftRowsH)
        g_dbLeftRowsH = bottom + 48.0; /* 回写缓存,35e结构段不再写回小值 */
    vSize(g_dbDrawerScroll, "setContentSize:", (CGSize_t){dw, ch});
    vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
    vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1);
    vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
    vBool(g_dbDrawerScroll, "setShowsVerticalScrollIndicator:", 1); /* build339 左侧可滑指示 */
    if (respondsTo(g_dbDrawerScroll, "setDirectionalLockEnabled:"))
        vBool(g_dbDrawerScroll, "setDirectionalLockEnabled:", 0);
    vBool(g_dbDrawerScroll, "setDelaysContentTouches:", 0);
    vBool(g_dbDrawerScroll, "setCanCancelContentTouches:", 1);
}
static int daLeftTouchBusy337(void) {
    if (!g_dbDrawerScroll) return 0;
    if (respondsTo(g_dbDrawerScroll, "isTracking") &&
        mBool0(g_dbDrawerScroll, "isTracking")) return 1;
    if (respondsTo(g_dbDrawerScroll, "isDragging") &&
        mBool0(g_dbDrawerScroll, "isDragging")) return 1;
    if (respondsTo(g_dbDrawerScroll, "isDecelerating") &&
        mBool0(g_dbDrawerScroll, "isDecelerating")) return 1;
    if (respondsTo(g_dbDrawerScroll, "panGestureRecognizer")) {
        id_t sp = m0(g_dbDrawerScroll, "panGestureRecognizer");
        long ps = sp ? (long)mLL(sp, "state") : 0;
        if (ps == 1 || ps == 2) return 1;
    }
    /* 斜滑抽屉pan已began后走ignore放行纵滚:pan仍changed,此时拆建
       同样取消本指触摸;抽屉pan在手一律算忙,等松手再重建 */
    if (g_dbDrawer && respondsTo(g_dbDrawer, "gestureRecognizers")) {
        id_t gs = m0(g_dbDrawer, "gestureRecognizers");
        unsigned long gn = gs ? countOf(gs) : 0;
        for (unsigned long i = 0; i < gn; i++) {
            id_t g = atIndex(gs, i);
            const char *nm = (g && respondsTo(g, "name"))
                ? utf8(m0(g, "name")) : NULL;
            if (!nm || !strstr(nm, "db.drawer.pan")) continue;
            long gs2 = (long)mLL(g, "state");
            if (gs2 == 1 || gs2 == 2) return 1;
        }
    }
    return 0;
}
/* build340 页头入滚动:标题/副行/身份点从抽屉本体搬进滚动内容,
   整页一起上下滑(位置数值不变);重建拆行时保留三者与胶囊。 */
static void daLeftHeaderIntoScroll340(void) {
    if (!g_dbDrawerScroll || !g_dbDrawer) return;
    id_t dot = mLong(g_dbDrawer, "viewWithTag:", 987340L);
    if (dot && m0(dot, "superview") != g_dbDrawerScroll)
        v1(g_dbDrawerScroll, "addSubview:", dot);
    if (g_dbDrawerTitle &&
        m0(g_dbDrawerTitle, "superview") != g_dbDrawerScroll)
        v1(g_dbDrawerScroll, "addSubview:", g_dbDrawerTitle);
    if (g_dbDrawerSub &&
        m0(g_dbDrawerSub, "superview") != g_dbDrawerScroll)
        v1(g_dbDrawerScroll, "addSubview:", g_dbDrawerSub);
}
static void dbLeftCardRefresh(void) {
    daLeftHeaderIntoScroll340();
    if (!g_dbDrawerScroll) return;
    /* build199 关抽屉/吸附动画中不拆建左卡:延后刷新曾落在关闭落位后,
       整表 removeFromSuperview 与冻结恢复/隐藏同帧竞态疑似野指针闪退;
       已有行时直接跳过(签名不更新,下次打开 dbDrawerBuild 必再刷新),
       无行首建照常。动画中延后0.5s等落位。 */
    { id_t subsG = m0(g_dbDrawerScroll, "subviews");
      int hasRowsG = subsG && countOf(subsG) > 2;
      if (hasRowsG && g_dbStackAnimating) { daLeftRefreshDeferred(); return; }
      /* build202 关态/关闭中恒不拆建(force也不例外,标志保留下次打开
         必重建):build201左开->关后数秒静默重启反复,关闭落位后桥刮取
         回调仍可触发整表removeFromSuperview+胶囊摘除,与animator完成/
         冻结恢复/隐藏叠帧是最高嫌疑;首建无行照常。 */
      if (hasRowsG && g_dbDrawerProgress <= 0.5) return; }
    /* build173 功能展开后划不动修:刮取回调在用户上下滑左卡时整表拆建,
       拆掉正在跟手的行/按钮会取消scroll pan,展开后内容变长必须滑
       才暴露,表现为展开即卡死划不动。拖动中不拆建,延后合并重试;
       点组标题展开(force)不在拖动中,照常立即重建。
       build184 历史列表划不动:滚动pan等抽屉pan判定期间isDragging仍为
       NO,手指已按下(isTracking/pan state1-2)或惯性中(isDecelerating)
       拆建同样取消触摸;三态任一都延后,force标志保留到重试不丢展开。 */
    /* build337 忙碌门补抽屉pan在手(斜滑ignore放行期),见daLeftTouchBusy337 */
    if (daLeftTouchBusy337()) { daLeftRefreshDeferred(); return; }
    /* build184 冻结残留自愈前置到签名门之前:旧自愈在重建末尾,签名
       没变直接return永不执行,横滑冻结锁残留时左卡滚动/交互被关死
       且每次刷新都被签名门挡回=历史列表恒划不动。左卡全开、无吸附
       动画、无横滑/纵滑手势进行中却还挂锁,判定残留强制恢复;
       无锁时也重申滚动恒开(不碰横滑进行中的冻结态)。 */
    if (g_dbDrawerProgress > 0.5 && !g_dbStackAnimating &&
        !g_dbDrawerPanActive && !g_dbStackGestureOn) {
        if (g_dbDrawerAxisLocked) dbDrawerLockRestore();
        if (!g_dbDrawerAxisLocked) {
            if (g_dbDrawer)
                vBool(g_dbDrawer, "setUserInteractionEnabled:", 1);
            vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1);
            vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
            vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
            daLeftScrollHeal337(); /* build337 按真实行底自愈contentSize/视口 */
        }
    }
    /* 标题区:标题=当前AI,副行按左卡层级顺序报状态(历史·已收纳N·
       左侧功能,删除中另报),每次刷新强制写不被签名门挡 */
    daStashLoad();
    daLeftPendPrune(); /* 删除墓碑满45s按成功清理收纳条目 */
    { int aiN = aiCurIdx(); /* 过期信息横幅清(切AI回来不显旧提示) */
      if (g_daLeftNoticeKind[aiN] == 0 && g_daLeftNotice[aiN][0] &&
          caNow() - g_daLeftNoticeAt[aiN] > 6.0)
          daLeftNoticeClearAi(aiN); }
    if (g_dbDrawerTitle) v1(g_dbDrawerTitle, "setText:", ns(aiCurName()));
    if (g_dbDrawerSub) {
        char subL[192];
        int pendN = daLeftPendCurN();
        DaLeftState *stSub = daLeftStateCur();
        /* build346 六家副行统一:历史·收纳箱(本机)·删除中,不再报左侧功能 */
        if (stSub->mode == DA_LEFT_SEARCH)
            snprintf(subL, sizeof(subL), "搜索「%.36s」· 收纳箱（本机）%d",
                     stSub->searchKw, daStashVisibleN());
        else if (pendN > 0)
            snprintf(subL, sizeof(subL),
                     "历史对话 · 收纳箱（本机）%d · 删除中 %d",
                     daStashVisibleN(), pendN);
        else
            snprintf(subL, sizeof(subL), "历史对话 · 收纳箱（本机）%d",
                     daStashVisibleN());
        v1(g_dbDrawerSub, "setText:", ns(subL));
    }
    /* build182 DeepSeek4 整卡一块玻璃行透明(行已透明build175),只申一次 */
    /* build188 去整卡底玻璃:组卡已液态玻璃,整卡再叠一层逼全屏重采样 */
    /* build337 刮取驱动的非force刷新在左卡全开时节流:距上次整表
       重建<1s先延后(签名/模型缓存未动,延后轮次不丢模型变化),
       防0.2s一轮拆建反复取消刚落下的滑动触摸;force用户动作不节流,
       关态/半开重建不节流(切AI预建照常)。 */
    if (!g_daLeftForce && g_dbDrawerProgress > 0.5 &&
        g_daLeftLastRebuildAt337 > 0 &&
        caNow() - g_daLeftLastRebuildAt337 < 1.0) {
        daLeftRefreshDeferred(); return;
    }
    /* build175:会话/左侧功能没变不整表拆建(刮取回调频繁触发,
       拆建120行期间点按/滚动全卡);签名=AI+行数+首尾标题哈希。 */
    { static int sigAi = -1;
      id_t vc0 = daVCEnsure(aiCurIdx());
      id_t it0 = vc0 ? m0(vc0, "sideItems") : NULL;
      id_t cv0 = vc0 ? m0(vc0, "conversations") : NULL;
      unsigned long sig = 911UL * 1099511628211UL; /* build347 raw总数不入签,只认过滤后行 */
      /* build347 签名前先过滤:墓碑/pendingDeleteAll/标题兜底行与
         精确id重复行不入签,只渲染过滤后列表;行键cid优先标题兜底。
         陈旧刮取复活行不改签名不触发重建。扫描上限240。 */
      if (cv0) { static char seen347[240][160]; int seenN347 = 0;
        for (unsigned long ci = 0;
                    ci < countOf(cv0) && ci < 240; ci++) {
          id_t c0 = atIndex(cv0, ci);
          const char *t0 = utf8(m0(c0, "title"));
          const char *i0 = utf8(m0(c0, "convId"));
          if (!i0 || !i0[0]) continue;
          if (daLeftPendHasTitle347(i0, t0)) continue;
          int dup347 = 0;
          for (int k = 0; k < seenN347 && !dup347; k++)
              if (!strcmp(seen347[k], i0)) dup347 = 1;
          if (dup347) continue;
          if (seenN347 < 240)
              snprintf(seen347[seenN347++], 160, "%s", i0);
          char rk347[224];
          daLeftRowKey347(i0, t0, rk347, sizeof(rk347));
          for (const char *q = rk347; *q; q++) sig = sig * 37 + (unsigned char)*q;
          if (t0) for (const char *q = t0; *q; q++) sig = sig * 33 + (unsigned char)*q;
          if (mBool0(c0, "active")) sig = sig * 41 + 1;
        }
        sig = sig * 43 + (unsigned long)seenN347 * 2654435761UL; }
      /* build173 功能行签名顺序无关:网页侧栏刮取顺序抖动(快捷键重复行
         来回换位)旧顺序哈希每轮都变,0.5s整表拆建一次取消滚动手势。
         改每行独立哈希求和,同集合不同顺序不重建。 */
      if (it0) for (unsigned long ii = 0;
                    ii < countOf(it0) && ii < 60; ii++) {
          const char *l0 = utf8(m1(atIndex(it0, ii), "objectForKey:", ns("label")));
          /* build346 只账号设置行上屏,非账号side抖动不触发整表重建 */
          if (!l0 || (!strstr(l0, "设置") && !strcasestr(l0, "settings") &&
                      !strcasestr(l0, "account") &&
                      !strcasestr(l0, "profile"))) continue;
          unsigned long lh = 2166136261UL;
          if (l0) for (const char *q = l0; *q; q++) lh = (lh ^ (unsigned char)*q) * 16777619UL;
          sig += lh * 31UL;
      }
      /* 收纳集/展开态/删除墓碑/左页提示/主题代次入签名:
         任一变化必重建,不被签名门挡(主题变玻璃与主题色重染) */
      sig = sig * 43 + (unsigned long)g_daStashN * 97UL
          + (daLeftStateCur()->stashExpanded ? 13UL : 0UL)
          + (unsigned long)g_daLeftPendN * 61UL
          + (g_daPendDeleteAll347[aiCurIdx()] ? 6151UL : 0UL) /* build347 */
          + (unsigned long)g_daLeftNoticeKind[aiCurIdx()] * 7UL
          + (unsigned long)daLeftStateCur()->mode * 17UL
          + (g_daLeftFailHas[aiCurIdx()] ? 19UL : 0UL)
          + (unsigned long)(g_dbLoggedIn + 1) * 23UL;
      for (const char *q = daLeftStateCur()->searchKw; *q; q++)
          sig = sig * 29 + (unsigned char)*q;
      for (const char *q = daLeftStateCur()->funcLabel; *q; q++)
          sig = sig * 31 + (unsigned char)*q;
      for (int si = 0; si < g_daStashN; si++)
          for (const char *q = g_daStashIds[si]; *q; q++)
              sig = sig * 47 + (unsigned char)*q;
      for (int pi = 0; pi < g_daLeftPendN; pi++)
          for (const char *q = g_daLeftPendIds[pi]; *q; q++)
              sig = sig * 59 + (unsigned char)*q;
      for (const char *q = g_daLeftNotice[aiCurIdx()]; *q; q++)
          sig = sig * 67 + (unsigned char)*q;
      { double tr, tg, tb;
        sig = sig * 71 + (unsigned long)daHostTheme241(&tr, &tg, &tb); }
      int hasRows = 0;
      { id_t subs0 = m0(g_dbDrawerScroll, "subviews");
        hasRows = subs0 && countOf(subs0) > 2; }
      if (hasRows && !g_daLeftForce && sigAi == aiCurIdx() && sig == g_daLeftSigCache) {
          /* build194 左卡空间自愈:签名没变也重申视口/contentSize/滚动,
             apply结构段或冻结残留改过空间后不靠重建恢复=更划不动;
             build337 内容高按屏上真实行底算,不只认缓存标量 */
          daLeftScrollHeal337();
          return;
      }
      /* force不清:留给下面模型diff门判定后清 */
      g_daLeftSigCache = sig; sigAi = aiCurIdx(); }
    if (g_dbDrawerTitle) v1(g_dbDrawerTitle, "setText:", ns(aiCurName()));
    /* 副行已在签名门前按模式写过,此处不覆盖 */
    double dw = dbDrawerWidth();
    double cardW = dw - 32.0;
    double y = 0;
    id_t vc = daVCEnsure(aiCurIdx());
    int animIn = (g_daLeftAnimAi != aiCurIdx());
    /* 增量diff:先收集显示模型,模型与上屏一致则整卡不拆建
       (刮取顺序抖动/重复行/已收纳行标题变化等不上屏变化全挡);
       force(用户动作/提示/空态翻面)才必重建。 */
    daLeftCollect(vc);
    { unsigned long modelSig = daLeftModelSigCalc(cardW);
      id_t subsM = m0(g_dbDrawerScroll, "subviews");
      int hasRowsM = subsM && countOf(subsM) > 2;
      if (hasRowsM && !g_daLeftForce && !animIn &&
          g_daLeftModelAi == aiCurIdx() && modelSig == g_daLeftModelSig) {
          /* 模型无变化:不拆建,只重申视口/滚动空间防冻结残留;
             build337 内容高按屏上真实行底算,不只认缓存标量 */
          daLeftScrollHeal337();
          return;
      }
      g_daLeftModelSig = modelSig;
      g_daLeftModelAi = aiCurIdx(); }
    g_daLeftForce = 0;
    g_daLeftLastRebuildAt337 = caNow(); /* build337 整表重建节流计时 */
    for (int i = 0; i < 80; i++) { /* build202 清全局先release配平retain */
        if (g_daConvRowBox[i]) v0(g_daConvRowBox[i], "release");
        if (g_daConvSeps[i]) v0(g_daConvSeps[i], "release");
        g_daConvRowBox[i] = NULL; g_daConvSeps[i] = NULL; }
    crumbLog("左卡重建 build204 progress=%.2f open=%d pause=%d", g_dbDrawerProgress, g_dbDrawerOpen, g_dbLeftBridgePause);
    CGPoint_t keepOff = contentOffsetOf(g_dbDrawerScroll); /* build173 重建保滚动位不跳顶 */
    id_t subs = m0(g_dbDrawerScroll, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    if (subs) v0(subs, "retain"); /* build199 快照强持有防拆建中途释放 */
    for (unsigned long i = 0; i < n; i++) {
        id_t v = atIndex(subs, i);
        if (!v) continue;
        /* build340 页头/胶囊常驻滚动内容,重建只拆组卡行不拆页头 */
        if (v == g_dbDrawerTitle || v == g_dbDrawerSub ||
            v == g_daLeftCap) continue;
        if (respondsTo(v, "tag") &&
            (long)mLL(v, "tag") == 987340L) continue;
        v0(v, "retain"); v0(v, "removeFromSuperview"); v0(v, "release");
    }
    if (subs) v0(subs, "release");
    g_daLeftAnimAi = aiCurIdx();
    /* build186 模式胶囊固定在抽屉层(标题下方safe+106),不随列表滚动,
       滚动区顶边在胶囊下方safe+174,列表上滚到胶囊下缘即裁剪。
       增量diff:胶囊内容只随AI无关的静态文案+主题+宽度,键没变复用
       不拆玻璃重采样。 */
    { UIEdgeInsets_t safeC = dbSafeInsets();
      id_t capHost = g_dbDrawerScroll; /* build340 胶囊随整页滚,不再固定横条割卡 */
      static long capKeyCache;
      double trC, tgC, tbC;
      long capKey = (long)daHostTheme241(&trC, &tgC, &tbC) * 100000L
                  + (long)(cardW * 2.0) * 100L + (long)safeC.top;
      if (g_daLeftCap && capKey == capKeyCache &&
          m0(g_daLeftCap, "superview") == capHost) {
          if (capHost && respondsTo(capHost, "bringSubviewToFront:"))
              v1(capHost, "bringSubviewToFront:", g_daLeftCap);
      } else {
      if (g_daLeftCap) { id_t oldCap = g_daLeftCap; g_daLeftCap = NULL; v0(oldCap, "removeFromSuperview"); v0(oldCap, "release"); }
      capKeyCache = capKey;
      id_t cap = ctlGlassCard(capHost, 16, safeC.top + 106.0, cardW, 54);
      g_daLeftCap = cap; if (cap) v0(cap, "retain"); /* build199 全局胶囊强持有,摘除后手动release */
      if (cap) {
        daLeftCardStyle(cap, 54); /* 去暗影,圆角27跟随自身高 */
        /* build340 胶囊玻璃+柔影:内容全内缩,宿主放开裁剪影才出得来;
           addShadow 读层现圆角做 shadowPath,数值零改 */
        addShadow(cap, 0.30, 16, 5);
        double hw = cardW / 2.0;
        /* 新对话=主操作:主题实底chip+粗标题+说明;搜索=次操作 */
        daLeftIconChip(cap, 12, 10, 34, "square.and.pencil", 2);
        newLabel(cap, 54, 8, hw - 58, 22, "新对话", 15.0, 0.42, ceInk());
        newLabel(cap, 54, 31, hw - 58, 15, "开始新聊天", 10.5, 0.08, ceMuted());
        { id_t dv = initFrame(C("UIView"), RECT(hw, 12, 0.5, 30));
          if (dv) { v1(dv, "setBackgroundColor:", tinted(ceMuted(), 0.25));
                    vBool(dv, "setUserInteractionEnabled:", 0);
                    v1(cap, "addSubview:", dv); } }
        daLeftIconChip(cap, hw + 12, 10, 34, "magnifyingglass", 0);
        newLabel(cap, hw + 54, 8, hw - 58, 22, "搜索对话", 15.0, 0.30, ceInk());
        newLabel(cap, hw + 54, 31, hw - 58, 15, "按标题查找", 10.5, 0.08, ceMuted());
        id_t b0 = newOverlayBtn(cap, 0, 0, hw, 54, "doMuse:", DA_LEFT_TAG0 + 0);
        id_t b1 = newOverlayBtn(cap, hw, 0, hw, 54, "doMuse:", DA_LEFT_TAG0 + 1);
        if (b0) v1(b0, "setAccessibilityLabel:", ns("新对话"));
        if (b1) v1(b1, "setAccessibilityLabel:", ns("搜索对话"));
        daLeftParticle(b0); daLeftParticle(b1);
        if (animIn) daGroupMorphIn(cap, 0);
        /* 胶囊层级置顶:恒在滚动区上方不被列表盖 */
        if (capHost && respondsTo(capHost, "bringSubviewToFront:"))
            v1(capHost, "bringSubviewToFront:", cap);
      } } }
    int mainN = g_daLeftMainN, mainTotal = g_daLeftMainTotal;
    int stashShown = g_daLeftStashShown, stashTotal = g_daLeftStashTotal;
    unsigned long cn = g_daLeftCn;
    int *convActive = g_daConvActive;
    /* ---- 布局 ---- */
    { UIEdgeInsets_t safeY = dbSafeInsets();
      y = safeY.top + 174.0; } /* build340 组卡排在页头+胶囊下方内容区 */
    y += daLeftNoticeBanner(y, cardW); /* 左页提示(删失败只在此) */
    double convH = 0, funcH = 0;
    /* build346 账号设置区:sideItems过滤后有账号设置行才显,无匹配
       不占位(只留新建/搜索/历史/收纳/删除+账号设置);点按停左卡。
       六家同口径含豆包,行数上限6不再弹窗展开。 */
    if (g_daSideN > 0) {
        DaLeftState *stF = daLeftStateCur();
        char rightF[128];
        if (stF->mode == DA_LEFT_FUNC && stF->funcLabel[0])
            snprintf(rightF, sizeof(rightF), "已打开「%.36s」· 停留在左卡",
                     stF->funcLabel);
        else
            snprintf(rightF, sizeof(rightF), "点按停留在左卡");
        double secY = y;
        y = daLeftSectionHeader(y, cardW, "person.crop.circle", "账号设置",
                                rightF, stF->mode == DA_LEFT_FUNC, -1, -1);
        double cardH = g_daSideN * DA_LEFT_FUNC_H;
        id_t card = daLeftSectionCard(y, cardH, cardW);
        if (card && animIn) daGroupMorphIn(card, 3);
        if (card)
            for (int i = 0; i < g_daSideN; i++)
                daLeftRow(card, i * DA_LEFT_FUNC_H, cardW,
                          g_daSideLabels[i], DA_LEFT_TAG0 + 10 + i,
                          i == g_daSideN - 1);
        y += cardH + 16;
        funcH = y - secY;
    }
    { /* 历史对话区(搜索模式区头切搜索结果) */
        DaLeftState *stH = daLeftStateCur();
        char right[128];
        if (stH->mode == DA_LEFT_SEARCH)
            snprintf(right, sizeof(right), "「%.30s」· 共 %d 条",
                     stH->searchKw, mainTotal);
        else if (mainTotal > mainN)
            snprintf(right, sizeof(right),
                     stashTotal > 0 ? "未收纳 %d · 显示 %d"
                                    : "共 %d 条 · 显示 %d",
                     mainTotal, mainN);
        else
            snprintf(right, sizeof(right),
                     stashTotal > 0 ? "未收纳 %d 条" : "共 %d 条",
                     mainTotal);
        double secY = y;
        y = daLeftSectionHeader(y, cardW,
                stH->mode == DA_LEFT_SEARCH ? "magnifyingglass"
                                            : "bubble.left.and.bubble.right",
                stH->mode == DA_LEFT_SEARCH ? "搜索结果" : "历史对话",
                right, stH->mode == DA_LEFT_SEARCH, -1, -1);
        /* build346 六家多选/一键删全部页脚常驻(含历史空态,收纳仍可删) */
        double cardH = (mainN > 0
            ? mainN * DA_LEFT_ROW_H + ((mainTotal > g_daLeftMainOff339 + mainN || g_daLeftMainOff339 > 0) ? 36.0 : 0.0)
            : 54.0) + 36.0;
        id_t card = daLeftSectionCard(y, cardH, cardW);
        if (card && animIn) daGroupMorphIn(card, 1);
        if (card && mainN > 0) {
            for (int i = 0; i < mainN; i++) {
                int sel345 = g_daSelMode345 && g_daSelAi346 == aiCurIdx() &&
                             daSelHas345(g_daConvIds[i]);
                char ttl345[220];
                if (sel345) snprintf(ttl345, sizeof(ttl345), "✓ %s",
                                     g_daConvTitles[i]);
                daConvRow(card, i * DA_LEFT_ROW_H, cardW,
                          sel345 ? ttl345 : g_daConvTitles[i],
                          convActive[i] || sel345, i, 0);
            }
            if (mainTotal > g_daLeftMainOff339 + mainN || g_daLeftMainOff339 > 0) {
                char ft[96];
                snprintf(ft, sizeof(ft), "还有 %d 条 · 点此加载下一页（第 %d 页）",
                         mainTotal - g_daLeftMainOff339 - mainN,
                         g_daLeftMainOff339 / 12 + 1);
                id_t fl = newLabel(card, 16, mainN * DA_LEFT_ROW_H + 9,
                                   cardW - 32, 18, ft, 11.5, 0.08, ceMuted());
                if (fl) v1Long(fl, "setTextAlignment:", 1);
                newOverlayBtn(card, 0, mainN * DA_LEFT_ROW_H, cardW, 36,
                              "doMuse:", DA_LEFT_TAG0 + 3); /* build339 加载下一页 */
            }
        }
        if (card) { /* build346 六家多选/一键删全部入口常驻页脚 */
            double fy = cardH - 36.0;
            char ft345[128];
            if (g_daDelState346[aiCurIdx()] == 1)
                snprintf(ft345, sizeof(ft345),
                         "删除进行中 %d/%d · 点横幅可取消",
                         g_daDelDone346[aiCurIdx()],
                         g_daDelTotal346[aiCurIdx()]);
            else if (g_daSelMode345 && g_daSelAi346 == aiCurIdx())
                snprintf(ft345, sizeof(ft345),
                         "多选中 · 已选 %d 条 · 点此删除所选/退出", g_daSelN345);
            else
                snprintf(ft345, sizeof(ft345),
                         "多选删除 · 一键删除全部对话（主聊天除外）");
            id_t fl345 = newLabel(card, 16, fy + 9, cardW - 32, 18,
                                  ft345, 12.0, 0.30, ceRed());
            if (fl345) v1Long(fl345, "setTextAlignment:", 1);
            id_t fb345 = newOverlayBtn(card, 0, fy, cardW, 36,
                                       "doMuse:", DA_LEFT_TAG0 + 52);
            if (fb345) { v1(fb345, "setAccessibilityLabel:",
                            ns("多选删除或一键删除全部对话"));
                         daLeftParticle(fb345); }
        }
        if (card && mainN == 0) {
            /* 空态分模式:搜索中/加载中不显暂无,到时tick翻面 */
            char emptyH[192];
            const char *emptySym = "bubble.left";
            if (stH->mode == DA_LEFT_SEARCH) {
                emptySym = "magnifyingglass";
                if (caNow() - stH->searchAt < 10.0) {
                    snprintf(emptyH, sizeof(emptyH),
                             "搜索中…正在查找「%.60s」", stH->searchKw);
                    daLeftTickSchedule(10.0 - (caNow() - stH->searchAt));
                } else
                    snprintf(emptyH, sizeof(emptyH),
                             "未找到「%.60s」相关对话 · 搜索空关键词恢复全部",
                             stH->searchKw);
            } else if (daLeftPendCurN() > 0 && !cn)
                snprintf(emptyH, sizeof(emptyH), "对话删除中…");
            else if (stashTotal > 0 && cn > 0)
                snprintf(emptyH, sizeof(emptyH),
                         "历史对话已全部收纳，在下方已收纳区");
            else if (g_dbLoggedIn == 0)
                snprintf(emptyH, sizeof(emptyH),
                         "未登录，登录后显示历史对话");
            else if (daLeftLoadingEmpty(stH->seenConv)) {
                snprintf(emptyH, sizeof(emptyH),
                         "加载中…正在同步历史对话");
                if (stH->initAt && g_dbLoggedIn != -1)
                    daLeftTickSchedule(12.0 - (caNow() - stH->initAt));
            } else
                snprintf(emptyH, sizeof(emptyH), "暂无历史对话");
            daLeftEmptyRow(card, 0, cardW, emptySym, emptyH);
        }
        y += cardH + 16;
        convH = y - secY;
    }
    { /* 已收纳区:恒显(0条也显空状态,收纳状态一眼可见) */
        char right[80];
        if (stashTotal > 0)
            snprintf(right, sizeof(right), "共 %d 条 · %s",
                     stashTotal, daLeftStateCur()->stashExpanded ? "收起" : "展开");
        else
            snprintf(right, sizeof(right), "共 0 条");
        double secY = y;
        /* 收纳箱常显:图标+文字+数量徽标+右侧计数多重表达 */
        y = daLeftSectionHeader(y, cardW, "archivebox.fill",
                                "收纳箱（本机）", /* build346 六家统一本机口径 */
                                right, stashTotal > 0,
                                stashTotal > 0 ? DA_LEFT_TAG0 + 5 : -1,
                                stashTotal);
        double cardH;
        if (stashTotal == 0 || !daLeftStateCur()->stashExpanded) cardH = 54.0;
        else cardH = stashShown * DA_LEFT_ROW_H
                   + ((stashTotal > g_daLeftStashOff339 + stashShown || g_daLeftStashOff339 > 0) ? 36.0 : 0.0);
        if (cardH < 54.0) cardH = 54.0;
        if (stashTotal > 0) cardH += 36.0; /* build346 收纳一键删页脚 */
        id_t card = daLeftSectionCard(y, cardH, cardW);
        if (card && animIn) daGroupMorphIn(card, 2);
        if (card && stashTotal == 0) {
            daLeftEmptyRow(card, 0, cardW, "archivebox",
                           "暂无本机收纳 · 点历史行右侧「收纳」，只存本机不删账号");
        } else if (card && !daLeftStateCur()->stashExpanded) {
            char ct[96];
            snprintf(ct, sizeof(ct),
                     "已收起 %d 条 · 点区头展开，点开需二次确认", stashTotal);
            daLeftEmptyRow(card, 0, cardW, "archivebox.fill", ct);
        } else if (card) {
            for (int i = 0; i < stashShown; i++) {
                int idx = mainN + i;
                daConvRow(card, i * DA_LEFT_ROW_H, cardW,
                          g_daConvTitles[idx], convActive[idx], idx, 1);
            }
            if (stashTotal > g_daLeftStashOff339 + stashShown || g_daLeftStashOff339 > 0) {
                char ft[96];
                snprintf(ft, sizeof(ft), "还有 %d 条 · 点此加载下一页",
                         stashTotal - g_daLeftStashOff339 - stashShown);
                id_t fl = newLabel(card, 16, stashShown * DA_LEFT_ROW_H + 9,
                                   cardW - 32, 18, ft, 11.5, 0.08, ceMuted());
                if (fl) v1Long(fl, "setTextAlignment:", 1);
                newOverlayBtn(card, 0, stashShown * DA_LEFT_ROW_H, cardW, 36,
                              "doMuse:", DA_LEFT_TAG0 + 4);
            }
        }
        if (card && stashTotal > 0) { /* build346 收纳一键删入口 */
            double fy = cardH - 36.0;
            char ft346[128];
            snprintf(ft346, sizeof(ft346),
                     "一键删除已收纳对话（%d 条 · 主聊天除外）", stashTotal);
            id_t fl346 = newLabel(card, 16, fy + 9, cardW - 32, 18,
                                  ft346, 12.0, 0.30, ceRed());
            if (fl346) v1Long(fl346, "setTextAlignment:", 1);
            id_t fb346 = newOverlayBtn(card, 0, fy, cardW, 36,
                                       "doMuse:", DA_LEFT_TAG0 + 54);
            if (fb346) { v1(fb346, "setAccessibilityLabel:",
                            ns("一键删除已收纳对话"));
                         daLeftParticle(fb346); }
        }
        y += cardH + 16;
        convH += y - secY;
    }
    if (g_daLeftToggleGrp == 0) g_daLeftToggleGrp = -1;
    g_daPrevFuncH = funcH;
    if (g_daLeftToggleGrp == 1) g_daLeftToggleGrp = -1;
    g_daPrevConvH = convH;
    g_dbLeftRowsH = y + 48; /* 底部呼吸48,末区玻璃卡底圆角完整滚出 */
    /* build192 每次刷新校正视口:heavy段同尺寸只跑一次,旧frame/内容高
       残留会把组框底裁成直角且滚不到;此处与建卡口径一致强制对齐 */
    { double HH = screenBounds().size.h;
      vR(g_dbDrawerScroll, "setFrame:", RECT(0, 0, dw, HH)); /* build344 左视口底=卡底圆角跟随 */
      if (respondsTo(g_dbDrawerScroll, "setContentInsetAdjustmentBehavior:"))
          v1Long(g_dbDrawerScroll, "setContentInsetAdjustmentBehavior:", 2); }
    { CGRect_t sf0 = frameOf(g_dbDrawerScroll);
      double ch0 = g_dbLeftRowsH;
      if (ch0 < sf0.size.h + 56.0) ch0 = sf0.size.h + 56.0;
      vSize(g_dbDrawerScroll, "setContentSize:", (CGSize_t){dw, ch0}); } /* build194 空间本身:内容高恒>视口可滚 */
    { UIEdgeInsets_t insB = {0, 0, screenBounds().size.h - dbSideBottom343(screenBounds().size.h) + 14.0, 0}; /* build344 末卡底=dock底上方14 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          g_dbDrawerScroll, S("setContentInset:"), insB); }
    if (respondsTo(g_dbDrawerScroll, "setDecelerationRate:"))
        mD(g_dbDrawerScroll, "setDecelerationRate:", 0.998); /* build190 正常惯性不发涩 */
    vBool(g_dbDrawerScroll, "setAlwaysBounceVertical:", 1);
    /* build194 左页原版手感:刷新后滚动恒开,不被冻结残留关死 */
    vBool(g_dbDrawerScroll, "setScrollEnabled:", 1);
    vBool(g_dbDrawerScroll, "setUserInteractionEnabled:", 1);
    vBool(g_dbDrawerScroll, "setDelaysContentTouches:", 0); /* build197 点按不延迟,滚动靠方向判定 */ /* build194 行按钮不抢滚动 */
    vBool(g_dbDrawerScroll, "setCanCancelContentTouches:", 1);
    if (respondsTo(g_dbDrawerScroll, "setDirectionalLockEnabled:"))
        vBool(g_dbDrawerScroll, "setDirectionalLockEnabled:", 0); /* build194 方向锁关,斜滑不锁死纵滚 */
    daLeftScrollHeal337(); /* build337 重建后按真实行底定contentSize并回写缓存 */
    /* build342 左侧像右侧弹窗那样直接上下滑:滚动pan不再
       requireGestureRecognizerToFail抽屉pan。旧串行等待下抽屉pan
       先began(斜滑/横向分量)走ignore时scroll pan已被判失败,
       本指纵滑全程不动;右弹窗滚动无此依赖所以能滑。改方向门
       竞争:纵向scroll began、横向抽屉pan shouldBegin才began,
       kbSimultaneous独占防同抢,横滑回中间照常。 */
    if (g_dbDrawer) dbDrawerPanAttach(g_dbDrawer);
    { CGRect_t lf342 = frameOf(g_dbDrawerScroll);
      CGSize_t cs342 = respondsTo(g_dbDrawerScroll, "contentSize")
          ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(g_dbDrawerScroll, S("contentSize"))
          : (CGSize_t){0, 0};
      crumbLog("build342 左滚动 frame=%.0fx%.0f content=%.0fx%.0f scroll=%d interact=%d drawerInteract=%d",
               lf342.size.w, lf342.size.h, cs342.w, cs342.h,
               respondsTo(g_dbDrawerScroll, "isScrollEnabled") ? mBool0(g_dbDrawerScroll, "isScrollEnabled") : -1,
               respondsTo(g_dbDrawerScroll, "isUserInteractionEnabled") ? mBool0(g_dbDrawerScroll, "isUserInteractionEnabled") : -1,
               (g_dbDrawer && respondsTo(g_dbDrawer, "isUserInteractionEnabled")) ? mBool0(g_dbDrawer, "isUserInteractionEnabled") : -1); }
    { /* 重建后恢复滚动位(钳到新内容范围,展开不跳回收起不越界) */
      CGRect_t sf = frameOf(g_dbDrawerScroll);
      double maxOff = g_dbLeftRowsH + (sf.size.h - dbSideBottom343(sf.size.h) + 14.0) - sf.size.h; /* build344 同底inset */
      if (maxOff < 0) maxOff = 0;
      double oy = keepOff.y;
      if (g_daLeftNoticeTop) { oy = 0; g_daLeftNoticeTop = 0; }
      if (oy > maxOff) oy = maxOff;
      if (oy < 0) oy = 0;
      vPoint(g_dbDrawerScroll, "setContentOffset:", (CGPoint_t){0, oy}); }
    if (g_dbDrawerProgress > 0.5 && g_dbDrawer)
        vBool(g_dbDrawer, "setUserInteractionEnabled:", 1);
    /* build173 冻结残留自愈:左卡已全开且不在吸附动画中却还挂着
       横滑冻结锁(点组标题时pan误began/settle回调丢失),展开后
       滚动与按钮全被关死=划不动。此时强制恢复,不等下次手势。 */
    if (g_dbDrawerAxisLocked && !g_dbStackAnimating &&
        !g_dbDrawerPanActive && !g_dbStackGestureOn &&
        g_dbDrawerProgress > 0.5)
        dbDrawerLockRestore();
}
static void daLeftStashToggleRow(int idx) {
    if (idx < 0 || idx >= g_daConvN) return;
    char cid[160], title[200];
    snprintf(cid, sizeof(cid), "%s", g_daConvIds[idx]);
    snprintf(title, sizeof(title), "%s", g_daConvTitles[idx]);
    int now = daStashToggle(cid, title);
    if (now == 1) daLeftStateCur()->stashExpanded = 1; /* 刚收纳的当场在已收纳区看得见 */
    char note[320];
    if (now == 1)
        snprintf(note, sizeof(note),
                 "已收纳「%s」，在下方已收纳区，点「已收纳」可取消", title);
    else if (now < 0)
        snprintf(note, sizeof(note),
                 "收纳已满（%d 条），先取消一些已收纳对话", DA_STASH_MAX);
    else
        snprintf(note, sizeof(note), "已取消收纳「%s」，回到历史对话区", title);
    daLeftNoticeSet(aiCurIdx(), 0, note); /* 只左页横幅 */
    g_daLeftForce = 1;
    dbLeftCardRefresh(); /* 停在左卡当场重建,状态立刻可见 */
}
static void daLeftDeferCmd(int kind, const char *arg);
/* build335 主行替代入口:清空本地并开新对话(hostClearLocal 只清
   本地模型+网页开新对话+闩锁,账号历史不删,左卡仍可点开)。
   先二次确认明示不清账号,确认后关抽屉延后执行(kind=4)。 */
static void daLeftMainClearConfirm335(char *title) {
    static const char *clrItems[1] = { "清空本地并开新对话（不删账号历史）" };
    dbMenuShow(title, clrItems, 1, ^(int pick) {
        if (pick != 0) return; /* 取消停在左卡,什么都不清 */
        daLeftNoticeSet(aiCurIdx(), 0,
            "正在清空本地并开新对话…账号历史未删"); /* build339 不先报成功 */
        daLeftModeSet(aiCurIdx(), DA_LEFT_BROWSE, "主行清空本地");
        daLeftDeferCmd(4, "");
    });
}
/* 删除统一入口(行内删除钮/当前行菜单共用):先二次确认(菜单自带
   取消),确认后本地墓碑当场摘行(主区/已收纳区都不显)+后台任务
   浏览器删真实对话与当前聊天并行;失败由 daHostLeftNote334 撤墓碑
   恢复行并只在左页横幅提示,成功墓碑满45s清理收纳条目。
   收纳条目删除时不清:失败恢复回已收纳区,不丢收纳状态。
   build335 主行在此最后一道分流到清空本地,永不进墓碑/后台删。 */
static void daLeftDeleteConfirm(char *cid, char *title) {
    if (daLeftMainNoDelete335(cid, title)) {
        daLeftMainClearConfirm335(title);
        return;
    }
    static const char *delItems[1] = { "删除对话" };
    dbMenuShow(title, delItems, 1, ^(int pick) {
        if (pick != 0) return; /* 取消停在左卡,行不动 */
        if (daLeftIsVirtual347(cid)) {
            /* build347 虚拟键本地直接清不下发bridge,乐观回显秒清 */
            daLeftPendLocalClear347(cid, title);
            daLeftNoticeSet(aiCurIdx(), 0, "已从本地列表清除该对话");
            g_daLeftForce = 1;
            dbLeftCardRefresh();
            return;
        }
        id_t vc = daVCEnsure(aiCurIdx());
        if (!vc) return;
        daLeftPendAdd(cid, title); /* 墓碑先行 */
        char note[360];
        snprintf(note, sizeof(note),
                 "已删除「%s」，后台删除中；失败会在左页提示并恢复",
                 title);
        daLeftNoticeSet(aiCurIdx(), 0, note);
        g_daLeftForce = 1;
        dbLeftCardRefresh(); /* build347 先本地秒清UI乐观回显 */
        ((void (*)(id_t, SEL_T, id_t))objc_msgSend)(
            vc, S("hostDeleteConversation:"), ns(cid)); /* 异步删真实 */
    });
}
/* build346 批量删除引擎(六家):一键删全部走hostDeleteAll(JS串行
   队列+clearAllProgress),收纳一键删/多选逐条走墓碑+桥串行队列;
   进度/取消/失败重试全在左卡横幅,主聊天永不入队,每AI隔离。 */
static void daDelBatchStep346(int aiIdx, int okDelta, int failDelta) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    if (g_daDelState346[aiIdx] != 1 || g_daDelKind346[aiIdx] < 2) return;
    g_daDelDone346[aiIdx] += okDelta;
    g_daDelFail346[aiIdx] += failDelta;
    int remain = g_daDelTotal346[aiIdx] - g_daDelDone346[aiIdx]
               - g_daDelFail346[aiIdx] - g_daDelUnknown346[aiIdx];
    const char *what = g_daDelKind346[aiIdx] == 2 ? "已收纳对话"
                                                   : "所选对话";
    char note[360];
    if (remain > 0) {
        snprintf(note, sizeof(note),
                 "正在删除%s %d/%d（失败 %d）· 串行删除中，可取消",
                 what, g_daDelDone346[aiIdx], g_daDelTotal346[aiIdx],
                 g_daDelFail346[aiIdx]);
        daLeftNoticeSet(aiIdx, 2, note);
        if (aiIdx == aiCurIdx() &&
            caNow() - g_daDelUiAt346[aiIdx] >= 0.8) {
            g_daDelUiAt346[aiIdx] = caNow();
            g_daLeftForce = 1; daLeftRefreshDeferred();
        }
        return;
    }
    int failed = g_daDelFail346[aiIdx], unknown = g_daDelUnknown346[aiIdx];
    g_daDelState346[aiIdx] = 0;
    g_daDelKind346[aiIdx] = 0;
    if (failed > 0)
        snprintf(note, sizeof(note),
                 "%s删除完成：成功 %d，失败 %d%s，失败行已恢复可重试删除",
                 what, g_daDelDone346[aiIdx], failed,
                 unknown ? "，1条结果未知以列表为准" : "");
    else if (unknown > 0)
        snprintf(note, sizeof(note),
                 "%s删除已取消排队：成功 %d，1条结果未知以刷新后列表为准",
                 what, g_daDelDone346[aiIdx]);
    else
        snprintf(note, sizeof(note), "%s已全部删除（%d 条）",
                 what, g_daDelDone346[aiIdx]);
    daLeftNoticeSet(aiIdx, failed > 0 ? 1 : 0, note);
    if (aiIdx != aiCurIdx()) return;
    g_daLeftForce = 1;
    if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
    { id_t vc = daVCEnsure(aiIdx); /* 回读对账 */
      if (vc && respondsTo(vc, "hostRefreshLeft")) v0(vc, "hostRefreshLeft"); }
}
/* build346 桥单删成功回读:清墓碑/收纳+批量进度,不等45s猜测 */
void daHostDeleteOk346(int aiIdx, const char *cid) {
    if (aiIdx < 0 || aiIdx >= 7 || !cid || !cid[0]) return;
    wuiChatDeleteTerminal(aiIdx, cid, 1, "");
    daLeftPendMarkDone346(aiIdx, cid);
    if (g_daDelState346[aiIdx] == 1 && g_daDelKind346[aiIdx] >= 2) {
        daDelBatchStep346(aiIdx, 1, 0);
        return;
    }
    if (aiIdx == aiCurIdx() && g_dbDrawerOpen == 1) {
        g_daLeftForce = 1; daLeftRefreshDeferred();
    }
}
static void daDelAllStart346(void) {
    int ai = aiCurIdx();
    if (g_daDelState346[ai] == 1) {
        daLeftNoticeSet(ai, 2, "删除进行中，可在横幅取消后再重试");
        g_daLeftForce = 1; dbLeftCardRefresh(); return;
    }
    id_t vc = daVCEnsure(ai);
    if (!vc) return;
    daStashLoad();
    int known = 0, skippedMain = 0;
    /* build347 deleteAll去重精确id:历史+收纳同id只计/只墓碑一次;
       虚拟键本地清不计真实下发;pendingDeleteAll标志置位后左列表
       非主行全过滤,先本地秒清UI再异步下发真实删除 */
    static char seenAll347[464][160];
    int seenAllN347 = 0;
    id_t convs = m0(vc, "conversations");
    unsigned long cn = convs ? countOf(convs) : 0;
    for (unsigned long i = 0; i < cn && i < 400; i++) {
        id_t c = atIndex(convs, i);
        const char *cid = c ? utf8(m0(c, "convId")) : NULL;
        const char *ttl = c ? utf8(m0(c, "title")) : NULL;
        if (!cid || !cid[0]) continue;
        if (daLeftMainNoDelete335(cid, ttl)) { skippedMain++; continue; }
        int dup347 = 0;
        for (int k = 0; k < seenAllN347 && !dup347; k++)
            if (!strcmp(seenAll347[k], cid)) dup347 = 1;
        if (dup347) continue;
        if (seenAllN347 < 464)
            snprintf(seenAll347[seenAllN347++], 160, "%s", cid);
        if (daLeftIsVirtual347(cid)) {
            daLeftPendLocalClear347(cid, ttl); continue;
        }
        known++;
        daLeftPendAddAll346(cid, ttl); /* 墓碑先行当场摘行 */
    }
    for (int i = 0; i < g_daStashN; i++) {
        if (daLeftMainNoDelete335(g_daStashIds[i], g_daStashTitles[i])) {
            skippedMain++; continue;
        }
        int dup347 = 0;
        for (int k = 0; k < seenAllN347 && !dup347; k++)
            if (!strcmp(seenAll347[k], g_daStashIds[i])) dup347 = 1;
        if (dup347) continue;
        if (seenAllN347 < 464)
            snprintf(seenAll347[seenAllN347++], 160, "%s",
                     g_daStashIds[i]);
        if (daLeftIsVirtual347(g_daStashIds[i])) {
            daLeftPendLocalClear347(g_daStashIds[i],
                                    g_daStashTitles[i]);
            i--; continue; /* 收纳已摘,下标回退防漏行 */
        }
        known++;
        daLeftPendAddAll346(g_daStashIds[i], g_daStashTitles[i]);
    }
    g_daDelKind346[ai] = 1; g_daDelState346[ai] = 1;
    g_daDelDone346[ai] = 0; g_daDelFail346[ai] = 0;
    g_daDelUnknown346[ai] = 0; g_daDelTotal346[ai] = known;
    g_daDelUiAt346[ai] = caNow();
    g_daPendDeleteAll347[ai] = 1; /* build347 pendingDeleteAll标志 */
    g_daPendDeleteAllAt347[ai] = caNow();
    char note[360];
    snprintf(note, sizeof(note),
             "正在删除全部对话…已知 %d 条%s，串行删除中，可取消",
             known, skippedMain ? "，主聊天除外" : "");
    daLeftNoticeSet(ai, 2, note);
    g_daLeftForce = 1; dbLeftCardRefresh(); /* 先本地秒清UI */
    if (respondsTo(vc, "hostDeleteAllConversations"))
        v0(vc, "hostDeleteAllConversations"); /* 异步删真实 */
}
static void daDelSinglesStart346(int kind, char ids[][160],
                                 char titles[][200], int n) {
    int ai = aiCurIdx();
    if (g_daDelState346[ai] == 1) {
        daLeftNoticeSet(ai, 2, "删除进行中，可在横幅取消后再重试");
        g_daLeftForce = 1; dbLeftCardRefresh(); return;
    }
    id_t vc = daVCEnsure(ai);
    if (!vc || n <= 0) return;
    /* build347 批量去重精确id+虚拟键本地清:只真实cid下发bridge,
       虚拟键当场计完成;先墓碑全量+本地秒清UI,再异步逐条删真实 */
    static char realIds347[64][160];
    int realN347 = 0, localN347 = 0, uniqN347 = 0;
    for (int i = 0; i < n; i++) {
        int dup347 = 0;
        for (int k = 0; k < i && !dup347; k++)
            if (!strcmp(ids[k], ids[i])) dup347 = 1;
        if (dup347) continue;
        uniqN347++;
        if (daLeftIsVirtual347(ids[i])) {
            daLeftPendLocalClear347(ids[i], titles[i]);
            localN347++;
        } else {
            daLeftPendAdd(ids[i], titles[i]); /* 墓碑先行 */
            if (realN347 < 64)
                snprintf(realIds347[realN347++], 160, "%s", ids[i]);
        }
    }
    g_daDelKind346[ai] = kind; g_daDelState346[ai] = 1;
    g_daDelDone346[ai] = localN347; g_daDelFail346[ai] = 0;
    g_daDelUnknown346[ai] = 0; g_daDelTotal346[ai] = uniqN347;
    g_daDelUiAt346[ai] = caNow();
    char note[360];
    snprintf(note, sizeof(note), "正在删除%s %d 条 · 串行删除中，可取消",
             kind == 2 ? "已收纳对话" : "所选对话", uniqN347);
    daLeftNoticeSet(ai, 2, note);
    g_daLeftForce = 1; dbLeftCardRefresh(); /* 先本地秒清UI乐观回显 */
    if (realN347 <= 0) { daDelBatchStep346(ai, 0, 0); return; }
    for (int i = 0; i < realN347; i++)
        ((void (*)(id_t, SEL_T, id_t))objc_msgSend)(
            vc, S("hostDeleteConversation:"), ns(realIds347[i]));
}
static void daStashDelAllStart346(void) {
    daStashLoad();
    static char ids[DA_STASH_MAX][160], titles[DA_STASH_MAX][200];
    int n = 0, skippedMain = 0;
    for (int i = 0; i < g_daStashN; i++) {
        if (daLeftMainNoDelete335(g_daStashIds[i], g_daStashTitles[i])) {
            skippedMain++; continue; /* 主聊天不可删留在收纳箱 */
        }
        snprintf(ids[n], 160, "%s", g_daStashIds[i]);
        snprintf(titles[n], 200, "%s", g_daStashTitles[i]);
        n++;
    }
    if (n <= 0) {
        daLeftNoticeSet(aiCurIdx(), 0, skippedMain
            ? "收纳箱只有主聊天，主聊天不可删" : "收纳箱为空");
        g_daLeftForce = 1; dbLeftCardRefresh(); return;
    }
    daDelSinglesStart346(2, ids, titles, n);
}
static void daDelCancel346(void) {
    int ai = aiCurIdx();
    g_daPendDeleteAll347[ai] = 0; /* build347 取消清标志,批次转verify */
    id_t bridge = g_daBridge346[ai];
    if (!bridge || !respondsTo(bridge, "cancelDeleteTasks346")) {
        daLeftNoticeSet(ai, 1, "取消通道未就绪，删除仍在后台串行执行");
        g_daLeftForce = 1; dbLeftCardRefresh(); return;
    }
    id_t info = m0(bridge, "cancelDeleteTasks346");
    id_t cancelled = info ? m1(info, "objectForKey:", ns("cancelledIds"))
                          : NULL;
    const char *currentId = info
        ? utf8(m1(info, "objectForKey:", ns("currentId"))) : NULL;
    int wasAll = info && mBool0(m1(info, "objectForKey:", ns("wasAll")),
                               "boolValue");
    unsigned long cn = cancelled ? countOf(cancelled) : 0;
    for (unsigned long i = 0; i < cn; i++) {
        const char *cid = utf8(atIndex(cancelled, i));
        if (cid) daLeftPendRemoveId346(ai, cid); /* 排队未删行恢复 */
    }
    if (currentId && currentId[0])
        daLeftPendVerifyId346(ai, currentId); /* 在飞一条结果未知回读 */
    char note[360];
    if (g_daDelKind346[ai] == 1 || wasAll) {
        daDelPendFinishAll346(ai, 0); /* 批次墓碑转verify恢复未删行 */
        g_daDelKind346[ai] = 1; g_daDelState346[ai] = 2;
        snprintf(note, sizeof(note),
                 "已取消删除全部：已删 %d/%d，未删行将恢复，可重试删除全部",
                 g_daDelDone346[ai], g_daDelTotal346[ai]);
        daLeftNoticeSet(ai, 1, note);
    } else if (g_daDelState346[ai] == 1 && g_daDelKind346[ai] >= 2) {
        g_daDelTotal346[ai] -= (int)cn;
        if (g_daDelTotal346[ai] < g_daDelDone346[ai] +
                                   g_daDelFail346[ai])
            g_daDelTotal346[ai] = g_daDelDone346[ai] + g_daDelFail346[ai];
        if (currentId && currentId[0]) g_daDelUnknown346[ai]++;
        int remain = g_daDelTotal346[ai] - g_daDelDone346[ai]
                   - g_daDelFail346[ai] - g_daDelUnknown346[ai];
        if (remain > 0) {
            snprintf(note, sizeof(note),
                     "已取消排队 %lu 条，剩余 %d 条继续串行删除，可再取消",
                     cn, remain);
            daLeftNoticeSet(ai, 2, note);
            g_daDelUiAt346[ai] = caNow();
        } else {
            daDelBatchStep346(ai, 0, 0); /* 终态横幅 */
        }
    } else {
        snprintf(note, sizeof(note),
                 "已取消排队删除 %lu 条，未删行已恢复", cn);
        daLeftNoticeSet(ai, 0, note);
    }
    g_daLeftForce = 1; dbLeftCardRefresh();
    { id_t vc = daVCEnsure(ai); /* 回读对账 */
      if (vc && respondsTo(vc, "hostRefreshLeft")) v0(vc, "hostRefreshLeft"); }
}
/* build346 六家多选删除:点行勾选不打开,所选逐条墓碑+串行删;
   一键删全部走daDelAllStart346二次确认。 */

static char g_daSelIds345[40][160];
static char g_daSelTitles345[40][200];
static int daSelHas345(const char *cid) {
    for (int i = 0; i < g_daSelN345; i++)
        if (!strcmp(g_daSelIds345[i], cid)) return 1;
    return 0;
}
static void daSelToggle345(int idx) {
    if (idx < 0 || idx >= g_daConvN) return;
    if (daLeftMainNoDelete335(g_daConvIds[idx], g_daConvTitles[idx])) {
        daLeftNoticeSet(aiCurIdx(), 0, "主聊天不可删，未加入多选"); return;
    }
    for (int i = 0; i < g_daSelN345; i++)
        if (!strcmp(g_daSelIds345[i], g_daConvIds[idx])) {
            memmove(g_daSelIds345[i], g_daSelIds345[i + 1],
                    (g_daSelN345 - i - 1) * sizeof(g_daSelIds345[0]));
            memmove(g_daSelTitles345[i], g_daSelTitles345[i + 1],
                    (g_daSelN345 - i - 1) * sizeof(g_daSelTitles345[0]));
            g_daSelN345--; return;
        }
    if (g_daSelN345 < 40) {
        snprintf(g_daSelIds345[g_daSelN345], 160, "%s", g_daConvIds[idx]);
        snprintf(g_daSelTitles345[g_daSelN345], 200, "%s", g_daConvTitles[idx]);
        g_daSelN345++;
    }
}
static void daLeftDeleteRow(int idx) {
    if (idx < 0 || idx >= g_daConvN) return;
    daLeftDeleteConfirm(dbDup(g_daConvIds[idx]),
                        dbDup(g_daConvTitles[idx]));
}
static void daLeftConvMenu(int idx) {
    if (idx < 0 || idx >= g_daConvN) return;
    char *cid = dbDup(g_daConvIds[idx]);
    char *title = dbDup(g_daConvTitles[idx]);
    int stashed = daStashHasTitle(cid, title); /* 带标题认一真一合成,菜单文案与切换一致 */
    int main335 = daLeftMainNoDelete335(cid, title);
    const char *menuItems[3] = { "重命名",
                                 stashed ? "取消收纳" : "收纳对话",
                                 /* build335 主行菜单无删除,换清空本地 */
                                 main335 ? "清空本地并开新对话"
                                         : "删除对话" };
    dbMenuShow(title, menuItems, 3, ^(int pick) {
        id_t vc = daVCEnsure(aiCurIdx());
        if (!vc) return;
        if (pick == 0) {
            dbPromptShow("重命名对话", title, ^(id_t val) {
                const char *nv = val ? utf8(val) : NULL;
                if (nv && nv[0]) {
                    ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                        vc, S("hostRenameConversation:title:"),
                        ns(cid), ns(nv));
                    daLeftNoticeSet(aiCurIdx(), 0, "正在重命名对话…");
                    g_daLeftForce = 1;
                    daLeftRefreshDeferred();
                }
            });
        } else if (pick == 1) {
            int now = daStashToggle(cid, title);
            if (now == 1) daLeftStateCur()->stashExpanded = 1;
            daLeftNoticeSet(aiCurIdx(), 0,
                now == 1 ? "已收纳，在下方已收纳区，点「已收纳」可取消"
                : now < 0 ? "收纳已满，先取消一些已收纳对话"
                    : "已取消收纳，回到历史对话区");
            g_daLeftForce = 1;
            dbLeftCardRefresh();
        } else if (pick == 2) {
            daLeftDeleteConfirm(cid, title); /* 二次确认+墓碑+后台删 */
        }
    });
}
static char g_daPendingCmd[200]; static int g_daPendingKind; static int g_daPendingAi339 = -1; /* 1新对话2侧功能3切对话4清空本地(build335主行) */
static void daLeftDeferCmd(int kind, const char *arg) {
    g_daPendingKind = kind; g_daPendingAi339 = aiCurIdx(); /* build339 绑发起AI */
    if (kind == 3) g_daSwitchPending = 1; /* build189 切对话跳过offset冻结 */
    snprintf(g_daPendingCmd, sizeof(g_daPendingCmd), "%s", arg ? arg : "");
    dbDrawerSet(0, 1); /* 先跑抽屉动画,桥命令延后不抢点按帧 */
    id_t btn = g_daLeftDeferredBtn;
    if (!btn) { btn = btnGhost("", RECT(0,0,1,1), 10); g_daLeftDeferredBtn = btn;
                if (!btn) return;
                v0(btn, "retain"); }
    v1Long(btn, "setTag:", 25058); /* build200 命令钮独立+每次重申tag */
    { id_t oc = K("NSObject"); /* build189 连点只执行最后一条,不叠延后命令 */
      if (oc && g_actionTarget && respondsTo(oc, "cancelPreviousPerformRequestsWithTarget:selector:object:"))
          ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t))objc_msgSend)(
              oc, S("cancelPreviousPerformRequestsWithTarget:selector:object:"),
              g_actionTarget, S("doMuse:"), btn); }
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doMuse:"), btn, 0.15); /* build225 点历史命令延后0.42->0.15 */
}

/* build340 左侧子功能弹窗:功能项太多不在左界面全展开(建行+玻璃
   同步重活卡死),同界面只显前8行,全量在弹窗内独立纵滚展开。
   弹窗同右卡子功能口径:真液态玻璃(ctlGlassCard 现圆角数值不动)
   +presentModal 影板柔影,四边留边圆角完整不被横条割,内部
   UIScrollView 只滚行不重建左表;行复用 daLeftRow/原 tag,点行
   先关弹窗再走原左侧功能执行,不新加功能。 */
static id_t g_daFuncPopMask, g_daFuncPopCard;
static void daLeftFuncPopupClose340(void) {
    if (!g_daFuncPopMask) return;
    id_t mask = g_daFuncPopMask, card = g_daFuncPopCard;
    g_daFuncPopMask = NULL; g_daFuncPopCard = NULL;
    dismissModal(mask, card, NULL);
}
static void daLeftFuncPopupShow340(void) {
    if (g_daFuncPopMask) return; /* 已开不叠弹窗 */
    if (g_daSideN <= 0) return;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    UIEdgeInsets_t safe = dbSafeInsets();
    double cardW = W - 24.0; if (cardW > 560.0) cardW = 560.0;
    double cardX = (W - cardW) / 2.0;
    double cardY = safe.top + 64.0;
    double cardH = dbSideBottom343(H) - cardY; /* build343 左展开底=dock底自适应 */
    if (cardH < 120.0) cardH = 120.0; if (cardY + cardH > dbSideBottom343(H)) cardH = dbSideBottom343(H) - cardY;
    id_t mask = dbModalMaskClear(DA_LEFT_TAG0 + 51); /* 点外关闭 */
    if (!mask) return;
    id_t card = ctlGlassCard(mask, cardX, cardY, cardW, cardH);
    if (!card) { v0(mask, "removeFromSuperview"); return; }
    g_daFuncPopMask = mask; g_daFuncPopCard = card;
    char ttl[96];
    snprintf(ttl, sizeof(ttl), "账号设置（共 %d 项）", g_daSideN);
    newLabel(card, 20, 14, cardW - 110, 28, ttl, 17.5, 0.36, ceInk());
    id_t close = btnGhost("❌", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    if (close) { v1(close, "setAccessibilityLabel:", ns("关闭账号设置"));
                 newTap(close, "doMuse:", DA_LEFT_TAG0 + 51);
                 v1(card, "addSubview:", close); }
    id_t scroll = initFrame(C("UIScrollView"),
                            RECT(8, 56, cardW - 16, cardH - 56 - 14));
    if (scroll) {
        vBool(scroll, "setShowsVerticalScrollIndicator:", 1);
        vBool(scroll, "setAlwaysBounceVertical:", 1);
        vBool(scroll, "setDelaysContentTouches:", 0);
        vBool(scroll, "setCanCancelContentTouches:", 1);
        if (respondsTo(scroll, "setDecelerationRate:"))
            mD(scroll, "setDecelerationRate:", 0.998);
        v1(card, "addSubview:", scroll);
        id_t content = initFrame(C("UIView"),
                                 RECT(0, 0, cardW - 16,
                                      g_daSideN * DA_LEFT_FUNC_H + 8));
        if (content) {
            v1(scroll, "addSubview:", content);
            for (int i = 0; i < g_daSideN; i++)
                daLeftRow(content, i * DA_LEFT_FUNC_H, cardW - 16,
                          g_daSideLabels[i], DA_LEFT_TAG0 + 10 + i,
                          i == g_daSideN - 1);
            vSize(scroll, "setContentSize:",
                  (CGSize_t){cardW - 16,
                             g_daSideN * DA_LEFT_FUNC_H + 8});
        }
    }
    presentModal(mask, card, NULL); /* 玻璃+影板+圆角跟随同弹窗体系 */
    crumbLog("build340 左侧功能弹窗展开 n=%d card=%.0fx%.0f", g_daSideN, cardW, cardH);
}
static int daLeftHandleTag(long tag) {
    if (tag == 25059) { /* build204 延后刷新到期关态直接return,不拆建 */
        g_daLeftRefreshPendingAt346 = 0; /* build346 防抖到期清首排 */
        if (g_daLeftRefreshDrawerGen != g_dbDrawerGen) return 1; /* build205 旧世代回调失效 */
        if (g_dbDrawerOpen != 1 || g_dbLeftBridgePause) return 1;
        dbLeftCardRefresh(); return 1; }
    if (tag == 25058) { id_t vc = daVCEnsure(g_daPendingAi339 >= 0 ? g_daPendingAi339 : aiCurIdx());
        if (vc) { if (g_daPendingKind == 1) v0(vc, "hostNewConversation");
                  else if (g_daPendingKind == 2) v1(vc, "hostClickSideItem:", ns(g_daPendingCmd));
                  else if (g_daPendingKind == 3) v1(vc, "hostSwitchConversation:", ns(g_daPendingCmd));
                  else if (g_daPendingKind == 4) v0(vc, "hostClearLocal"); }
        g_daPendingKind = 0; g_daSwitchPending = 0; return 1; }
    if (tag == DA_LEFT_TAG0 + 3 || tag == DA_LEFT_TAG0 + 4) {
        /* build339 左侧重做分页:下一页/末页回第一页,停左卡整页纵滚 */
        if (tag == DA_LEFT_TAG0 + 3) {
            g_daLeftMainOff339 += 12; /* build340 窗12 */
            if (g_daLeftMainOff339 >= g_daLeftMainTotal) g_daLeftMainOff339 = 0;
        } else {
            g_daLeftStashOff339 += 8; /* build340 窗8 */
            if (g_daLeftStashOff339 >= g_daLeftStashTotal) g_daLeftStashOff339 = 0;
        }
        g_daLeftForce = 1; dbLeftCardRefresh(); return 1;
    }
    if (tag == DA_LEFT_TAG0 + 53) { daDelCancel346(); return 1; }
    if (tag == DA_LEFT_TAG0 + 55) { /* build346 重试一键删全部 */
        static const char *retryAll346[1] =
            { "重试一键删除全部（主聊天除外，不可恢复）" };
        int ai55 = aiCurIdx();
        dbMenuShow("重试删除全部对话？", retryAll346, 1, ^(int pick) {
            if (pick != 0 || aiCurIdx() != ai55) return;
            daDelAllStart346();
        });
        return 1;
    }
    if (tag == DA_LEFT_TAG0 + 54) { /* build346 收纳一键删二次确认 */
        static const char *stashAll346[1] =
            { "一键删除已收纳对话（主聊天除外，不可恢复）" };
        int ai54 = aiCurIdx();
        dbMenuShow("删除已收纳对话？", stashAll346, 1, ^(int pick) {
            if (pick != 0 || aiCurIdx() != ai54) return;
            daStashDelAllStart346();
        });
        return 1;
    }
    if (tag == DA_LEFT_TAG0 + 52) {
        /* build346 六家多选/一键删全部菜单,停左卡,绑发起provider */
        int ai52 = aiCurIdx();
        if (g_daDelState346[ai52] == 1) {
            daLeftNoticeSet(ai52, 2, "删除进行中，可在横幅取消后再操作");
            g_daLeftForce = 1; dbLeftCardRefresh(); return 1;
        }
        if (!g_daSelMode345 || g_daSelAi346 != ai52) {
            static const char *m345[2] =
                { "多选删除", "一键删除全部对话（主聊天除外）" };
            dbMenuShow("删除对话", m345, 2, ^(int pick) {
                if (aiCurIdx() != ai52) return;
                if (pick == 0) {
                    g_daSelMode345 = 1; g_daSelN345 = 0;
                    g_daSelAi346 = ai52;
                    daLeftNoticeSet(ai52, 0,
                        "多选中：点历史行勾选，再点底部删除所选");
                } else if (pick == 1) {
                    static const char *all345[1] =
                        { "一键删除全部对话（主聊天除外，不可恢复）" };
                    dbMenuShow("删除全部对话？", all345, 1, ^(int p2) {
                        if (p2 != 0 || aiCurIdx() != ai52) return;
                        daDelAllStart346(); /* 墓碑+串行队列+进度可取消 */
                    });
                    return;
                } else return;
                g_daLeftForce = 1; dbLeftCardRefresh();
            });
        } else {
            static const char *m345b[3] = { "删除所选对话", "全选本页", "退出多选" };
            char ttl345b[64];
            snprintf(ttl345b, sizeof(ttl345b), "已选 %d 条", g_daSelN345);
            dbMenuShow(ttl345b, m345b, 3, ^(int pick) {
                if (aiCurIdx() != ai52) return;
                if (pick == 0 && g_daSelN345 > 0) {
                    static char ids346[40][160], titles346[40][200];
                    int n346 = g_daSelN345;
                    for (int i = 0; i < n346; i++) {
                        snprintf(ids346[i], 160, "%s", g_daSelIds345[i]);
                        snprintf(titles346[i], 200, "%s",
                                 g_daSelTitles345[i]);
                    }
                    g_daSelMode345 = 0; g_daSelN345 = 0; g_daSelAi346 = -1;
                    daDelSinglesStart346(3, ids346, titles346, n346);
                    return; /* 批量引擎已刷新+横幅进度 */
                } else if (pick == 1) {
                    for (int i = 0; i < g_daConvN && i < 12; i++)
                        if (!g_daConvStashedRow[i] &&
                            !daSelHas345(g_daConvIds[i])) daSelToggle345(i);
                } else if (pick == 2) {
                    g_daSelMode345 = 0; g_daSelN345 = 0; g_daSelAi346 = -1;
                } else return;
                g_daLeftForce = 1; dbLeftCardRefresh();
            });
        }
        return 1;
    }
    if (tag == DA_LEFT_TAG0 + 50) { daLeftFuncPopupShow340(); return 1; }
    if (tag == DA_LEFT_TAG0 + 51) { daLeftFuncPopupClose340(); return 1; }
    id_t vc = daVCEnsure(aiCurIdx());
    if (!vc) return 1;
    if (tag == DA_LEFT_TAG0 + 0) {
        daLeftModeSet(aiCurIdx(), DA_LEFT_BROWSE, "新对话");
        daLeftDeferCmd(1, "");
    } else if (tag == DA_LEFT_TAG0 + 1) {
        dbPromptShow("搜索对话", "", ^(id_t val) {
            const char *kw = val ? utf8(val) : NULL;
            DaLeftState *st = daLeftStateCur();
            if (kw && kw[0]) {
                snprintf(st->searchKw, sizeof(st->searchKw), "%s", kw);
                st->searchAt = caNow();
                daLeftModeSet(aiCurIdx(), DA_LEFT_SEARCH, "搜索");
                char note[200];
                snprintf(note, sizeof(note), "正在搜索「%s」…", kw);
                daLeftNoticeSet(aiCurIdx(), 0, note);
                v1(vc, "hostSearchConversations:", ns(kw));
                g_daLeftForce = 1;
                daLeftRefreshDeferred(); /* 结果回左卡搜索区,不跳聊天 */
            } else {
                daLeftModeSet(aiCurIdx(), DA_LEFT_BROWSE, "搜空恢复");
                v1(vc, "hostSearchConversations:", ns(""));
                v0(vc, "hostRefreshLeft");
                g_daLeftForce = 1;
                daLeftRefreshDeferred();
            }
        });
    } else if (tag == DA_LEFT_TAG0 + 2) {
        v0(vc, "hostRefreshLeft");
        daLeftNoticeSet(aiCurIdx(), 0, "正在刷新历史与账号设置…");
        g_daLeftForce = 1;
        daLeftRefreshDeferred();
    } else if (tag == DA_LEFT_TAG0 + 5) {
        /* 收纳展开子状态翻转(模式不变),停在左卡 */
        DaLeftState *st = daLeftStateCur();
        st->stashExpanded = !st->stashExpanded;
        crumbLog("左卡状态机 ai=%d mode=%d expanded=%d 区头",
                 aiCurIdx(), st->mode, st->stashExpanded);
        g_daLeftForce = 1;
        dbLeftCardRefresh();
    } else if (tag == DA_LEFT_TAG0 + 6) {
        daLeftNoticeClearAi(aiCurIdx()); /* 点x关左页提示横幅 */
        g_daLeftFailHas[aiCurIdx()] = 0; /* 一并放弃重试 */
        g_daLeftForce = 1;
        dbLeftCardRefresh();
    } else if (tag == DA_LEFT_TAG0 + 7) {
        int ai7 = g_daLeftNoticeBtnAi;
        if (ai7 >= 0 && ai7 < 7 && g_daLeftNoticeKind[ai7] == 0) {
            daLeftNoticeClearAi(ai7); /* 信息横幅6s自消,失败常驻 */
            if (ai7 == aiCurIdx()) {
                g_daLeftForce = 1;
                if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
            }
        }
    } else if (tag == DA_LEFT_TAG0 + 8) {
        /* 删除失败重试:再走乐观墓碑+后台串行删,失败仍左页提示 */
        int ai8 = aiCurIdx();
        if (g_daLeftFailHas[ai8] &&
            daLeftMainNoDelete335(g_daLeftFailIds[ai8],
                                  g_daLeftFailTitles[ai8])) {
            /* build335 主行旧失败档:清档明示,永不重试删除 */
            g_daLeftFailHas[ai8] = 0;
            daLeftNoticeSet(ai8, 0,
                "主聊天不可删，账号历史未动；可点行内按钮清空本地并开新对话");
            g_daLeftForce = 1;
            dbLeftCardRefresh();
        } else if (g_daLeftFailHas[ai8]) {
            char *cid = dbDup(g_daLeftFailIds[ai8]);
            char *title = dbDup(g_daLeftFailTitles[ai8]);
            g_daLeftFailHas[ai8] = 0;
            if (daLeftIsVirtual347(cid)) { /* build347 虚拟键只本地清 */
                daLeftPendLocalClear347(cid, title);
                daLeftNoticeSet(ai8, 0, "已从本地列表清除该对话");
                g_daLeftForce = 1;
                dbLeftCardRefresh();
                return 1;
            }
            daLeftPendAdd(cid, title);
            char note[360];
            snprintf(note, sizeof(note),
                     "已重新删除「%s」，后台删除中；失败会在左页提示并恢复",
                     title);
            daLeftNoticeSet(ai8, 0, note);
            g_daLeftForce = 1;
            dbLeftCardRefresh(); /* build347 先本地秒清再下发 */
            ((void (*)(id_t, SEL_T, id_t))objc_msgSend)(
                vc, S("hostDeleteConversation:"), ns(cid));
        }
    } else if (tag == DA_LEFT_TAG0 + 9) {
        g_daLeftForce = 1; /* 空态到时翻面 */
        if (g_dbDrawerOpen == 1) daLeftRefreshDeferred();
    } else if (tag >= 24980 && tag < 25018) {
        daLeftStashToggleRow((int)(tag - 24980)); /* 行内收纳/取消 */
    } else if (tag >= 25020 && tag < 25058) {
        daLeftDeleteRow((int)(tag - 25020)); /* 行内删除(二次确认) */
    } else if (tag >= DA_LEFT_TAG0 + 10 && tag < DA_LEFT_TAG0 + 50) {
        int i = (int)(tag - DA_LEFT_TAG0 - 10);
        if (i >= 0 && i < g_daSideN) {
            daLeftFuncPopupClose340(); /* build340 弹窗内点行先关弹窗 */
            /* 左侧功能按钮停在左卡,不关抽屉不跳聊天界面;网页侧
               点击照常执行,刮取回调(抽屉开着)刷新左卡,结果左卡可见 */
            DaLeftState *st = daLeftStateCur();
            snprintf(st->funcLabel, sizeof(st->funcLabel), "%s",
                     g_daSideLabels[i]);
            st->funcAt = caNow();
            daLeftModeSet(aiCurIdx(), DA_LEFT_FUNC, "账号设置停左卡");
            char note[200];
            snprintf(note, sizeof(note), "正在打开「%s」，停留在左卡…",
                     g_daSideLabels[i]);
            daLeftNoticeSet(aiCurIdx(), 0, note);
            v1(vc, "hostClickSideItem:", ns(g_daSideKeys[i]));
            g_daLeftForce = 1;
            daLeftRefreshDeferred();
        }
    } else if (tag >= DA_LEFT_TAG0 + 60 && tag < DA_LEFT_TAG0 + 140) {
        int i = (int)(tag - DA_LEFT_TAG0 - 60);
        if (g_daSelMode345 && g_daSelAi346 == aiCurIdx() &&
            i >= 0 && i < g_daConvN &&
            !g_daConvStashedRow[i]) { /* build346 六家多选点行只勾选不打开 */
            daSelToggle345(i);
            g_daLeftForce = 1; dbLeftCardRefresh(); return 1;
        }
        if (i >= 0 && i < g_daConvN) {
            id_t convs = m0(vc, "conversations");
            int isActive = 0;
            unsigned long cn = convs ? countOf(convs) : 0;
            for (unsigned long j = 0; j < cn; j++) {
                id_t c = atIndex(convs, j);
                const char *cid = c ? utf8(m0(c, "convId")) : NULL;
                if (cid && daIdSame(cid, g_daConvIds[i]) &&
                    mBool0(c, "active"))
                    isActive = 1;
            }
            if (g_daConvStashedRow[i] && !isActive) {
                /* 被收纳对话点开先二次确认,取消停在左卡不打开 */
                char *cid = dbDup(g_daConvIds[i]);
                char *title = dbDup(g_daConvTitles[i]);
                static const char *openItems[1] = { "打开已收纳对话" };
                dbMenuShow(title, openItems, 1, ^(int pick) {
                    if (pick == 0) {
                        daLeftModeSet(aiCurIdx(), DA_LEFT_BROWSE,
                                      "打开已收纳");
                        daLeftDeferCmd(3, cid);
                    }
                });
                return 1;
            }
            /* 点行切换;当前行(含已收纳的当前对话)弹菜单:
               重命名/收纳或取消收纳/删除 */
            if (isActive) daLeftConvMenu(i);
            else {
                daLeftModeSet(aiCurIdx(), DA_LEFT_BROWSE, "切对话");
                daLeftDeferCmd(3, g_daConvIds[i]);
            }
        }
    }
    return 1;
}
static void dbShowConvList(void) {
    museEnsure();
    dbDrawerBuild();
    dbLeftCardRefresh();
    dbDrawerSet(1, 1);   /* 左卡即历史对话页 */
}

/* ---- 头像 / chrome / 开关胶囊 ---- */
static void dbAvatarStaticRefresh(void) {
    /* 头像空白白圆修:WKWebView圆裁容器非Muse时无内容,叠当前AI官方
       图标UIImageView全幅圆裁,切AI换图;容器位置动画不动 */
    if (!g_dbTitleAvatar) return;
    static id_t g_daAvatarIv;
    if (!g_daAvatarIv) {
        g_daAvatarIv = initFrame(C("UIImageView"), RECT(0, 0, 68, 68));
        if (!g_daAvatarIv) return;
        v0(g_daAvatarIv, "retain");
        v1Long(g_daAvatarIv, "setContentMode:", 2); /* aspectFill */
        vBool(g_daAvatarIv, "setClipsToBounds:", 1);
        dbRound(g_daAvatarIv, 34.0);
        vBool(g_daAvatarIv, "setUserInteractionEnabled:", 0);
    }
    if (m0(g_daAvatarIv, "superview") != g_dbTitleAvatar)
        v1(g_dbTitleAvatar, "addSubview:", g_daAvatarIv);
    CGRect_t ab = frameOf(g_dbTitleAvatar);
    /* build422 overlay时容器带缩放transform,frameOf是缩放后外框,
       poster再按它设帧会被二次缩小;容器名义尺寸恒68。 */
    if (g_wuiAvatarOn) ab = RECT(0, 0, 68, 68);
    vR(g_daAvatarIv, "setFrame:", RECT(0, 0, ab.size.w, ab.size.h));
    /* build173 头像串图根因:本函数从未被调用,容器里Muse实时头像
       (红围巾女孩)恒显,切豆包也串。非Muse:藏实时WebView层+
       官方图标全幅不透明盖满;Muse:藏图标显实时层。位置动画不动。 */
    int idx = (g_wuiAvatarOn && g_wuiAvatarVisible) ? 0 : aiCurIdx(); /* build422 overlay可见即Muse位,原生当前AI未同步也不串图/藏实时层 */
    if (idx == 0) {
        /* Muse poster 与实时层同几何:68容器内62径居中留3pt边,
           未定位时不比网页圆圈大一圈,定位后完整显示不裁 */
        vR(g_daAvatarIv, "setFrame:", RECT(3, 3, 62, 62));
        dbRound(g_daAvatarIv, 31.0);
        /* build240 未定位显随包/缓存poster,定位后藏poster显实时层;
           旧版恒藏poster+容器0.01+白底圈=白圆 */
        id_t pimg = aiAvatarImage(0);
        if (pimg) v1(g_daAvatarIv, "setImage:", pimg);
        v1(g_daAvatarIv, "setBackgroundColor:", ceCard());
        vBool(g_daAvatarIv, "setOpaque:", 1);
        vBool(g_daAvatarIv, "setHidden:", (g_dbAvatarWebReady || !pimg) ? 1 : 0);
        if (g_dbAvatarWeb) {
            vBool(g_dbAvatarWeb, "setHidden:", 0);
            mD(g_dbAvatarWeb, "setAlpha:", g_dbAvatarWebReady ? 1.0 : 0.01);
        }
        if (g_wuiAvatarOn) mD(g_dbTitleAvatar, "setAlpha:", g_wuiAvatarVisible ? 1.0 : 0.01); /* build422 */
        else if (!g_dbWebVisible) mD(g_dbTitleAvatar, "setAlpha:", 1.0);
        v1(g_dbTitleAvatar, "bringSubviewToFront:", g_daAvatarIv);
        if (g_dbAvatarWeb && !g_dbAvatarWebReady && !g_splash) {
            /* perf470 头像重载死循环根治:旧条件 !loaded 绕过20s节流,
               开屏延后加载期 loaded恒0,每次状态刷新都调重载+打日志
               (启动2秒156次)抢主线程。开屏期只显poster不试载;
               其后无论loaded与否25s最多一试。 */
            static double lastTry240;
            double now240 = dbNow();
            if (now240 - lastTry240 > 25.0) {
                lastTry240 = now240;
                dbAvatarWebLoad(g_dbAvatarWebLoaded ? 1 : 0); /* 空白/未定位节流重载 */
                crumbLog("build240 Muse头像未定位 poster兜底+重载 ready=%d loaded=%d",
                         g_dbAvatarWebReady, g_dbAvatarWebLoaded);
            }
        }
        return;
    }
    if (g_dbAvatarWeb) vBool(g_dbAvatarWeb, "setHidden:", 1);
    /* 非 Muse 官方图标恢复全幅,不受 Muse 62径留边影响 */
    vR(g_daAvatarIv, "setFrame:", RECT(0, 0, ab.size.w, ab.size.h));
    dbRound(g_daAvatarIv, ab.size.w / 2.0);
    id_t img = aiAvatarImage(idx);
    if (img) v1(g_daAvatarIv, "setImage:", img);
    v1(g_daAvatarIv, "setBackgroundColor:", ceCard());
    vBool(g_daAvatarIv, "setOpaque:", 1);
    vBool(g_daAvatarIv, "setHidden:", img ? 0 : 1);
    v1(g_dbTitleAvatar, "bringSubviewToFront:", g_daAvatarIv);
    if (g_wuiAvatarOn) mD(g_dbTitleAvatar, "setAlpha:", g_wuiAvatarVisible ? 1.0 : 0.01); /* build422 非Muse也不把overlay隐藏态写回 */
    else if (!g_dbWebVisible) mD(g_dbTitleAvatar, "setAlpha:", 1.0);
}
/* build229 深度思考/联网搜索逐AI全面检查(用户令能用保留不能用去掉):
   豆包(1)深度思考+联网搜索保留;DeepSeek(2)深度思考+智能搜索保留
   (真机截图蓝点实证);Kimi(3)只留进阶模式——网页无联网搜索pill,
   旧逻辑找不到会误点上传钮,联网搜索去掉;Muse(0)/Gemini(4)本无;
   ChatGPT(5)桥已专属适配 daGptToggle443(菜单精确词+药丸回读
   验证),深度思考+联网搜索两开关与网页口径一致保留;
   千问(6)深度思考+联网搜索 */
static int daToggleCount(int idx) {
    return (idx == 1 || idx == 2 || idx == 5 || idx == 6) ? 2
           : idx == 3 ? 1 : 0;
}
double daToggleRowH(void) {
    return 0.0;   /* build176 开关进快捷栏行,不再占单独一行高 */
}
double daToggleReserveW(void) {
    /* build228 开关与功能胶囊整体同比例缩放适配,位置仍固定底行最前 */
    return (dbQuickToggleWForScale(g_dbQuickScale) + 8.0)
        * daToggleCount(aiCurIdx());   /* build229 按实际开关数占宽 */
}
static id_t g_daToggleBtn[2];
static double g_daToggleLastReserve = -1.0;
static int g_daToggleInLayout;
static const char *daToggleLabel(int idx, int which) {
    if (which == 0) return idx == 3 ? "进阶模式" : "深度思考";
    return idx == 2 ? "智能搜索" : "联网搜索";
}
/* build176 开关进快捷栏同一行固定最前面(用户纠正口径):进阶模式/
   联网搜索排在发送ID库/图片/快捷短语之前同行横排,快捷胶囊起始
   x 后移 daToggleReserveW;控制面板弹出整行(快捷栏)一起顶上去,
   开关随栏走不再单独抬升;输入框第二行只剩 + 和麦克风/发送。 */
static void daToggleCapsulesRefresh(void) {
    if (!g_dbQuickBar || !g_musePage || !g_musePageFwd || g_musePage!=g_musePageFwd) return; /* build387 旧quickbar不碰 */
    int idx = aiCurIdx();
    int showN = daToggleCount(idx);   /* Kimi只显进阶,Claude/Gemini不显 */
    id_t vc = g_daVC[idx];
    /* build228 前两个开关固定底行最前,宽随整体缩放;其余整排铺满才上移 */
    double slim272 = ceSlimScale272(g_dbPageW);
    double ty = (3.0 + (g_dbQuickRows > 1 ? g_dbQuickRows - 1 : 0) * 34.0) * slim272;
    double tw228 = dbQuickToggleWForScale(g_dbQuickScale);
    double tx380 = 14.0;
    double th380 = 30.0 * slim272;
    double tg380 = 9.0; /* build390 回383间距 */
    for (int i = 0; i < 2; i++) {
        if (!g_daToggleBtn[i]) {
            id_t b = btnGhost("", RECT(tx380 + i * (tw228 + tg380), ty, tw228, th380), 12.5);
            if (!b) continue;
            v0(b, "retain");
            newTap(b, "doMuse:", 24830 + i);
            g_daToggleBtn[i] = b;
        }
        id_t b = g_daToggleBtn[i];
        if (m0(b, "superview") != g_dbQuickBar)
            v1(g_dbQuickBar, "addSubview:", b);   /* 重建删子视图后补回 */
        vBool(b, "setHidden:", i < showN ? 0 : 1);
        if (i >= showN) continue;
        int on = vc && mBool0(vc, i == 0 ? "hostThinkingOn" : "hostWebOn");
        char title[80];
        snprintf(title, sizeof(title), "%s %s", on ? "●" : "○",
                 daToggleLabel(idx, i));
        /* build196 快捷栏停时闪一下:刷新频繁调用,旧版每次重申标题/
           frame/玻璃/提层,玻璃摘旧建新首帧淡入=闪+蹬。状态没变
           一律不碰按钮,快捷栏原动画不被刷新打断(只改填入的36b) */
        static char lastTitle[2][80];
        static int lastThemeGen284[2];
        int themeGen284 = g_ceThemeColorGen * 2 + ceThemeIsDark();
        if (strcmp(lastTitle[i], title) || lastThemeGen284[i] != themeGen284 + 1 ||
            m0(b, "superview") != g_dbQuickBar) {
            snprintf(lastTitle[i], sizeof(lastTitle[i]), "%s", title);
            lastThemeGen284[i] = themeGen284 + 1;
            mCN(b, "setTitle:forState:", ns(title), 0);
            /* build284 主题色统一(用户改令,取代build272开关不跟主题):
               深度思考/智能搜索/联网搜索/进阶模式开=ceAccent主题色,
               关=主题色混次级(ceDockLab272(0))带主题色相,不再墨黑/纯灰 */
            mCN(b, "setTitleColor:forState:", on ? ceAccent() : ceDockLab272(0), 0);
            vR(b, "setBounds:", RECT(0,0,tw228,th380)); vPoint(b,"setCenter:",(CGPoint_t){tx380+i*(tw228+tg380)+tw228/2.0,ty+th380/2.0}); /* build387 transform下bounds+center */
            /* build298 空白胶囊重叠根因:btnGhost已是系统玻璃按钮,
               再叠applyGlassUnified的UIVisualEffectView=双层玻璃,
               内层在UIButton配置布局下错位探头成空白胶囊压在开关后。
               与其他快捷胶囊同口径只留一层,并摘存量内层。 */
            { id_t gv298 = mLong(b, "viewWithTag:", CE_GLASS_TAG);
              if (gv298) v0(gv298, "removeFromSuperview"); }
            v1(b, "setAccessibilityLabel:", ns(title));
            v1(g_dbQuickBar, "bringSubviewToFront:", b);
        } else if (fabs(frameOf(b).origin.y - ty) > 0.5 ||
                   fabs(frameOf(b).origin.x - (tx380 + i * (tw228 + tg380))) > 0.5 ||
                   fabs(frameOf(b).size.w - tw228) > 0.5 ||
                   fabs(frameOf(b).size.h - th380) > 0.5) {
            /* build228 行数/缩放变开关回底行定宽:只挪 frame 不重申标题/玻璃防闪 */
            vR(b, "setFrame:", RECT(tx380 + i * (tw228 + tg380), ty, tw228, th380)); /* build272 瘦 */
        }
    }
    double reserve = daToggleReserveW();
    if (reserve != g_daToggleLastReserve) {
        g_daToggleLastReserve = reserve;
        if (!g_daToggleInLayout) {   /* 切 AI 开关有无变:快捷胶囊整体后移/收回 */
            g_daToggleInLayout = 1;
            dbQuickBarLayout(g_dbQuickCloudVis);
            g_daToggleInLayout = 0;
        }
    }
}
/* build176 开关在快捷栏行内,面板开合整行一起顶/落,单独跟随作废 */
void daToggleLiftFollow(id_t host, double quickLiftY) {
    (void)host; (void)quickLiftY;
}
void daToggleFollowQuickY(double quickY, int animated, double dur,
                          int opening) {
    (void)quickY; (void)animated; (void)dur; (void)opening;
}
void daToggleRestoreFollow(void) {}
void daToggleHomeReparent(void) { daToggleCapsulesRefresh(); }
/* 38 登记 pending 开关请求:桥终态经 daHostToggleResult 回来时
   对匹配请求 emit ok/失败回滚给网页,不再乐观假成功 */
void daHostTogglePending443(int aiIdx, const char *name, int requested);
static void daToggleTap(int which) {
    int idx = aiCurIdx();
    if (which >= daToggleCount(idx)) return;   /* build229 去掉的开关不响应 */
    id_t vc = daVCEnsure(idx);
    if (!vc) return;
    int on = mBool0(vc, which == 0 ? "hostThinkingOn" : "hostWebOn");
    const char *tname = which == 0 ? "thinking" : "webSearch";
    daHostTogglePending443(idx, tname, !on);
    ((void (*)(id_t, SEL_T, id_t, signed char))objc_msgSend)(
        vc, S("hostSetToggle:on:"),
        ns(tname), (signed char)!on);
    daToggleCapsulesRefresh();
}
static void aiChromeRefresh(void) {
    dbAvatarStaticRefresh();
    dbHeaderRefresh();
    /* 云电脑胶囊只豆包显（快捷栏 idx11） */
    if (g_dbCloudBtn) {
        int show = aiCurIdx() == 1;
        vBool(g_dbCloudBtn, "setHidden:", show ? 0 : 1);
        if (show) {
            const char *t = g_dbCloudPageState == 1 ? "云电脑开"
                          : g_dbCloudPageState == 0 ? "本地" : "云电脑";
            mCN(g_dbCloudBtn, "setTitle:forState:", ns(t), 0);
        }
    }
    if (g_dbCloudTopBtn)
        vBool(g_dbCloudTopBtn, "setHidden:", aiCurIdx() == 1 ? 0 : 1);
    daToggleCapsulesRefresh();
}
static void aiCloudToggle(void) {
    if (aiCurIdx() != 1) { dbNote("云电脑只有豆包有"); return; }
    id_t vc = daVCEnsure(1);
    id_t items = vc ? m0(vc, "sideItems") : NULL;
    unsigned long n = items ? countOf(items) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t d = atIndex(items, i);
        const char *label = d ? utf8(m1(d, "objectForKey:", ns("label"))) : NULL;
        const char *key = d ? utf8(m1(d, "objectForKey:", ns("key"))) : NULL;
        if (label && key && strstr(label, "云电脑")) {
            v1(vc, "hostClickSideItem:", ns(key));
            dbNote("已点网页左侧「云电脑」，状态以网页为准");
            return;
        }
    }
    /* 刮不到云电脑入口:展开网页层让用户自己点,不伪造已切换 */
    museEnsure();
    dbShowWeb(1, 0);
    dbNote("左侧功能未刮到云电脑入口，已展开网页版请手动点");
}

/* ---- 附件托盘（附件预览条） ---- */
static void dbTrayRefresh(void) {
    if (!g_dbTray) return;
    id_t subs = m0(g_dbTray, "subviews");
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++)
        v0(atIndex(subs, i), "removeFromSuperview");
    double x = 14.0;
    for (int i = 0; i < g_dbTrayN; i++) {
        DbTrayItem *it = &g_dbTrayItems[i];
        id_t card = initFrame(C("UIView"), RECT(x, 6, 150, 60));
        if (!card) continue;
        v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        applyGlassUnified(card, 14.0);
        /* build331 发出附件显示:旧缩略图只认png/jpg/webp,gif/heic/bmp
           与无扩展图片卡左侧空白。扩图片扩展+解码成功即贴图;
           非图/解不出给文件字形占位,不留空白卡 */
        int thumb331 = 0;
        if (it->kind == 1 || extIs(it->name, "png") || extIs(it->name, "jpg") ||
            extIs(it->name, "jpeg") || extIs(it->name, "webp") ||
            extIs(it->name, "gif") || extIs(it->name, "heic") ||
            extIs(it->name, "heif") || extIs(it->name, "bmp")) {
            id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(it->path));
            if (img) {
                id_t iv = initFrame(C("UIImageView"), RECT(8, 8, 44, 44));
                v1(iv, "setImage:", img);
                v1Long(iv, "setContentMode:", 2);
                vBool(iv, "setClipsToBounds:", 1);
                dbRound(iv, 10.0);
                vBool(iv, "setUserInteractionEnabled:", 0);
                v1(card, "addSubview:", iv);
                thumb331 = 1;
            }
        }
        if (!thumb331) {
            const char *ext331 = strrchr(it->name, '.');
            char glyph331[16];
            snprintf(glyph331, sizeof(glyph331), "%s",
                     ext331 && ext331[1] ? ext331 + 1 : "文件");
            for (char *q = glyph331; *q; q++)
                if (*q >= 'a' && *q <= 'z') *q = (char)(*q - 32);
            id_t gl331 = newLabel(card, 8, 18, 44, 24, glyph331, 12, 0.34,
                                  ceAccent());
            if (gl331) {
                v1Long(gl331, "setTextAlignment:", 1);
                vBool(gl331, "setUserInteractionEnabled:", 0);
            }
        }
        id_t nl = newLabel(card, 58, 8, 62, 30, it->name, 11.5, 0.20, ceInk());
        if (nl) v1Long(nl, "setNumberOfLines:", 2);
        newLabel(card, 58, 40, 62, 14, it->size, 10.5, 0.06, ceMuted());
        id_t del = btnGhost("×", RECT(118, 4, 28, 28), 15);
        if (del) {
            newTap(del, "doMuse:", DB_TRAY_TAG0 + i);
            v1(del, "setAccessibilityLabel:", ns("移除附件"));
            v1(card, "addSubview:", del);
        }
        v1(g_dbTray, "addSubview:", card);
        x += 158;
    }
    vSize(g_dbTray, "setContentSize:", (CGSize_t){x + 14, 72});
    dbChatLayout();
    dbSendBtnRefresh();
}
static void dbQuickRefresh(void) {
    dbQuickBarRebuild();
    aiChromeRefresh();
}
static void dbTrayDropIdLists(void) {
    int w = 0;
    for (int i = 0; i < g_dbTrayN; i++)
        if (strncmp(g_dbTrayItems[i].name, "iconpack-id-list-", 17))
            g_dbTrayItems[w++] = g_dbTrayItems[i];
    g_dbTrayN = w;
    dbTrayRefresh();
}
static void musePickedURL(id_t url) {
    const char *path = url ? utf8(m0(url, "path")) : NULL;
    if (!path || !path[0]) return;
    const char *bn = strrchr(path, '/');
    bn = bn ? bn + 1 : path;
    int kind = (extIs(bn, "png") || extIs(bn, "jpg") || extIs(bn, "jpeg") ||
                extIs(bn, "webp") || extIs(bn, "gif") || extIs(bn, "heic") ||
                extIs(bn, "heif") || extIs(bn, "bmp")) ? 1 : 2;
    dbAttachToTray(path, bn, kind);
}

/* ---- 发送 ID 库（清单 txt 进托盘 + 默认词，发送时清单全文随消息） ---- */
/* build331 ID库面板独立tag段26010/26011/26100+i:旧2428/2429与链接弹窗
   同tag且分发在前,关闭/当前库行永远走daLinkClose/daLinkBack不可达;
   保存行旧24210+i又撞下载管理24210-24213/快捷短语24220段被mxHandleTag
   先吞。新段避开emoji25700-25999/mx24000-25059/stx20000-23999全部门。 */
#define DB_IDMENU_TAG_CLOSE   26010
#define DB_IDMENU_TAG_CURRENT 26011
#define DB_IDMENU_TAG_ROW0    26100
static SavedSel g_dbIdMenuArr[SAVED_SEL_MAX];
static int g_dbIdMenuN;
static id_t g_dbIdMenuMask, g_dbIdMenuCard;
static CtlCard g_dbIdCtl;
static void dbIdMenuClose(void) {
    if (!g_dbIdMenuMask) return;
    id_t mask = g_dbIdMenuMask, card = g_dbIdMenuCard;
    g_dbIdMenuMask = NULL; g_dbIdMenuCard = NULL;
    dismissModal(mask, card, dbQuickToolAnchor(5));
}
static void dbDefaultIdPrompt(char *buf, size_t cap, int count) {
    if (count > 0)
        snprintf(buf, cap,
            "按附件的 ID 清单做 IconPack 图标包，参考上传图片的风格。"
            "清单是只读绑定表：禁止修改、改名、增删、重排清单，也禁止改写任何 Bundle ID，只能逐条读取。清单每行含 App 名与 Bundle ID，App 名用于识别应用与设计图标；"
            "本次清单共 %d 条，必须全部做完，不许只做前 200 条或抽样。"
            "每条生成一张互不相同、贴合该 App 功能场景的图标，文件名严格等于该条 Bundle ID 加 .png"
            "（例如 com.example.app.png），大小写和点号原样保留，图标文件名只用 Bundle ID，不把 App 名写进文件名，也不得加序号或任何后缀。"
            "先给我一张略缩图预览，再把全部图标打包成 zip 发我；交付前自检图标数量与清单条数一致、"
            "每个文件名与对应 Bundle ID 一一对应，不一致先修正再交付。zip 命名为：", count);
    else
        snprintf(buf, cap,
            "按附件的 ID 清单做 IconPack 图标包，参考上传图片的风格。"
            "清单是只读绑定表：禁止修改、改名、增删、重排清单，也禁止改写任何 Bundle ID，只能逐条读取。清单每行含 App 名与 Bundle ID，App 名用于识别应用与设计图标；"
            "清单全部条数必须做完，不许只做前 200 条或抽样。"
            "每条生成一张互不相同、贴合该 App 功能场景的图标，文件名严格等于该条 Bundle ID 加 .png"
            "（例如 com.example.app.png），大小写和点号原样保留，图标文件名只用 Bundle ID，不把 App 名写进文件名，也不得加序号或任何后缀。"
            "先给我一张略缩图预览，再把全部图标打包成 zip 发我；交付前自检图标数量与清单条数一致、"
            "每个文件名与对应 Bundle ID 一一对应，不一致先修正再交付。zip 命名为：");
}
static int daWriteIdListFile(const char *name, const char *body, long len,
                             int expectLines, char *pathOut, size_t pathCap) {
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
    dbMkdirs(dir);
    char path[MAX_PATH], tmp[MAX_PATH];
    snprintf(path, sizeof(path), "%s/%s", dir, name);
    snprintf(tmp, sizeof(tmp), "%s/.%s.tmp", dir, name);
    FILE *fp = fopen(tmp, "wb");
    if (!fp) return 0;
    int ok = fwrite(body, 1, (size_t)len, fp) == (size_t)len;
    if (fclose(fp) != 0) ok = 0;
    if (ok && rename(tmp, path) != 0) ok = 0;
    if (!ok) return 0;
    if (dbCountIdFile(path) != expectLines) return 0;
    snprintf(pathOut, pathCap, "%s", path);
    return 1;
}
static void daTrayReplaceIdList(const char *path, const char *name, int lines) {
    for (int i = g_dbTrayN - 1; i >= 0; i--)
        if (!strncmp(g_dbTrayItems[i].name, "iconpack-id-list-", 17)) {
            memmove(&g_dbTrayItems[i], &g_dbTrayItems[i + 1],
                    sizeof(DbTrayItem) * (g_dbTrayN - i - 1));
            g_dbTrayN--;
        }
    if (g_dbTrayN >= DB_TRAY_MAX) return;
    DbTrayItem *it = &g_dbTrayItems[g_dbTrayN++];
    snprintf(it->path, sizeof(it->path), "%s", path);
    snprintf(it->name, sizeof(it->name), "%s", name);
    char sb[40];
    dbFmtSize((unsigned long long)dbFileSize(path), sb, sizeof(sb));
    snprintf(it->size, sizeof(it->size), "%s · %d 条", sb, lines);
    it->kind = 2;
    it->isIdList431 = 1; /* build431 原生发送ID库真清单 */
    g_dbTrayFailed = 0;
}
static void dbSendIdFlow(void) {
    crumbLog("build325 发送ID库 生成段 开始");
    dbIdMenuClose();
    loadDbEntries();
    int uniqN = g_dbN < 0 ? 0 : g_dbN; /* 447 与已入库计数同口径:库内行数 */
    /* build331 表空不导出快照:空表导出会把尚有条目的txt快照覆盖成空,
       回退恢复源就此丢失(0条根因之一);有条目才同步快照 */
    if (uniqN > 0 && storeReady()) storeExportIdSnapshot();
    if (uniqN <= 0) {
        showNotice("ID 库还是空的",
                   "可操作路径：①到「查ID」页查 ID，勾选后添加到 ID 库；"
                   "②下面有保存清单时直接选一份发送；"
                   "③以前保存过清单 txt 的，用「导入名单扫描」选回 txt 重新入库。"
                   "库里有条目后这里会显示条数。", 0);
        return;
    }
    size_t cap = 1024 + (size_t)uniqN * 420;
    char *buf = (char *)malloc(cap);
    if (!buf) return;
    size_t len = 0;
    int sn = snprintf(buf, cap, "%s", CE_UTF8_BOM);
    len = sn > 0 ? (size_t)sn : 0;
    int wrote = 0, bad = 0;
    for (int idx = 0; idx < g_dbN && !bad; idx++) {
        char nm[220], bd[180];
        ceCleanField(nm, sizeof(nm), g_dbName[idx][0] ? g_dbName[idx] : g_dbBid[idx]);
        ceCleanField(bd, sizeof(bd), g_dbBid[idx]);
        sn = snprintf(buf + len, cap - len, "%s\t%s\n", nm, bd);
        if (sn < 0 || (size_t)sn >= cap - len) { bad = 1; break; }
        len += (size_t)sn; wrote++;
    }
    if (bad || wrote != uniqN) {
        free(buf);
        showNotice("ID 清单没生成全", "清单条数对不上。再点一次发送 ID 库重试。", 0);
        return;
    }
    char stamp[24]; dbTimeStamp(stamp, sizeof(stamp));
    char name[160], path[MAX_PATH];
    snprintf(name, sizeof(name), "iconpack-id-list-all-%d-%s.txt", wrote, stamp);
    int ok = daWriteIdListFile(name, buf, (long)len, wrote, path, sizeof(path));
    free(buf);
    if (!ok) {
        showNotice("ID 清单文件没写成", "写入或回读校验失败。再点一次重试。", 0);
        return;
    }
    daTrayReplaceIdList(path, name, wrote);
    crumbLog("build325 发送ID库 生成段 完成 条数=%d 文件=%s", wrote, name);
    char prompt[1400];
    dbDefaultIdPrompt(prompt, sizeof(prompt), wrote);
    dbInputSetText(prompt, 1);
    dbTrayRefresh(); dbQuickRefresh();
    char note[200];
    snprintf(note, sizeof(note),
             "ID 库 %d 条已进托盘（整份一个 txt），加参考图后点发送", wrote);
    dbNote(note);
}
static void dbSendSavedFlow(int idx) {
    dbIdMenuClose();
    if (idx < 0 || idx >= g_dbIdMenuN) return;
    SavedItem *items = (SavedItem *)calloc(SAVED_ITEM_MAX, sizeof(SavedItem));
    if (!items) return;
    int n = savedItemsRead(g_dbIdMenuArr[idx].name, items, SAVED_ITEM_MAX);
    if (n <= 0) {
        free(items);
        showNotice("这份清单是空的", "文件可能已损坏，重新保存一份再发送。", 2);
        return;
    }
    int w = 0;
    for (int i = 0; i < n; i++) {
        int dup = 0;
        for (int j = 0; j < w; j++)
            if (strEqNoCase(items[j].bid, items[i].bid)) { dup = 1; break; }
        if (!dup) items[w++] = items[i];
    }
    n = w;
    size_t cap = 1024 + (size_t)n * 420;
    char *buf = (char *)malloc(cap);
    if (!buf) { free(items); return; }
    size_t len = 0;
    int sn = snprintf(buf, cap, "%s", CE_UTF8_BOM);
    len = sn > 0 ? (size_t)sn : 0;
    int bad = 0;
    for (int i = 0; i < n && !bad; i++) {
        char nm[220], bd[180];
        ceCleanField(nm, sizeof(nm), items[i].name[0] ? items[i].name : items[i].bid);
        ceCleanField(bd, sizeof(bd), items[i].bid);
        sn = snprintf(buf + len, cap - len, "%s\t%s\n", nm, bd);
        if (sn < 0 || (size_t)sn >= cap - len) { bad = 1; break; }
        len += (size_t)sn;
    }
    char stamp[24]; dbTimeStamp(stamp, sizeof(stamp));
    char name[160], path[MAX_PATH];
    snprintf(name, sizeof(name), "iconpack-id-list-saved-%d-%s.txt", n, stamp);
    int ok = !bad && daWriteIdListFile(name, buf, (long)len, n, path, sizeof(path));
    free(buf);
    if (!ok) {
        free(items);
        showNotice("ID 清单文件没写成", "写入或回读校验失败。再点一次重试。", 0);
        return;
    }
    daTrayReplaceIdList(path, name, n);
    char prompt[1400];
    dbDefaultIdPrompt(prompt, sizeof(prompt), n);
    dbInputSetText(prompt, 1);
    dbTrayRefresh(); dbQuickRefresh();
    char note[260];
    snprintf(note, sizeof(note), "已选保存清单「%s」· %d 条，加参考图后点发送",
             g_dbIdMenuArr[idx].name, n);
    dbNote(note);
    free(items);
}
static void dbIdMenuShow(void) {
    if (g_dbIdMenuMask) { dbIdMenuClose(); return; }
    dismissKeyboard();
    g_dbIdMenuN = savedSelLoad(g_dbIdMenuArr, SAVED_SEL_MAX);
    if (g_dbIdMenuN > 64) g_dbIdMenuN = 64;
    loadDbEntries();
    id_t anchor = dbQuickToolAnchor(5);
    /* build401 高度按内容收紧:头64+当前行50+(空提示48|清单行*50)+底16,
       清单多时封顶 ctlBodyH 内滚动,不再固定大高大片空白 */
    double wantH401 = 64.0 + 50.0 +
        (g_dbIdMenuN == 0 ? 48.0 : g_dbIdMenuN * 50.0) + 16.0;
    if (wantH401 > ctlBodyH()) wantH401 = ctlBodyH();
    if (!ctlConnectedCard(&g_dbIdCtl, anchor, "发送 ID 库",
                          DB_IDMENU_TAG_CLOSE, DB_IDMENU_TAG_CLOSE,
                          wantH401)) return;
    id_t mask = g_dbIdCtl.mask, card = g_dbIdCtl.card;
    double cw = g_dbIdCtl.cardW, cardH = g_dbIdCtl.bodyH;
    g_dbIdMenuMask = mask; g_dbIdMenuCard = card;
    double rowH = 50.0, headH = 64.0;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cw - 96, 28,
             "发送 ID 库", CE_TOOL_TITLE_FS, 0.36, ceInk());
    newLabel(card, 20, 42, cw - 40, 20, "选一份清单（最新在最下）",
             12.5, 0.06, ceMuted());
    { id_t xb = btnGhost("❌", RECT(cw - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
      newTap(xb, "doMuse:", DB_IDMENU_TAG_CLOSE); v1(card, "addSubview:", xb); }
    id_t scroll = initFrame(C("UIScrollView"),
                            RECT(8, headH, cw - 16, cardH - headH - 8.0));
    v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
    v1(card, "addSubview:", scroll);
    double y = 0;
    { char t[160]; int uniq331 = dbUniqueBidCount();
      /* build331 计数对齐:面板行/发送流程/日志同读dbUniqueBidCount去重口径;
         0条不明示成死行,写清可操作路径且仍可点(点开恢复办法)不卡面板 */
      if (uniq331 > 0)
          snprintf(t, sizeof(t), "当前已入库 ID %d 条", uniq331);
      else
          snprintf(t, sizeof(t), "当前已入库 ID 0 条（点此看入库/恢复办法）");
      crumbLog("build331 发送ID库面板 uniq=%d rows=%d saved=%d",
               uniq331, g_dbN, g_dbIdMenuN);
      id_t b = btnGhost(t, RECT(4, y, cw - 24, rowH - 6), 14.5);
      newTap(b, "doMuse:", DB_IDMENU_TAG_CURRENT);
      v1(scroll, "addSubview:", b); y += rowH; }
    if (g_dbIdMenuN == 0) {
        id_t l = newLabel(scroll, 12, y + 4, cw - 40, 40,
                 "还没有保存的清单：去「查ID」页勾选后点「保存当前所选」，保存的清单会出现在这里。",
                 12.5, 0.05, ceMuted());
        if (l) v1Long(l, "setNumberOfLines:", 2);
        y += 48.0;
    }
    for (int i = 0; i < g_dbIdMenuN; i++) {
        char when[40] = "";
        if (g_dbIdMenuArr[i].updated > 0) {
            time_t tt = (time_t)g_dbIdMenuArr[i].updated;
            struct tm *lt = localtime(&tt);
            if (lt) strftime(when, sizeof(when), "%m-%d %H:%M", lt);
        }
        char t[320];
        snprintf(t, sizeof(t), "%s · %d 条 · %s", g_dbIdMenuArr[i].name,
                 g_dbIdMenuArr[i].count, when);
        id_t b = btnGhost(t, RECT(4, y, cw - 24, rowH - 6), 14.0);
        newTap(b, "doMuse:", DB_IDMENU_TAG_ROW0 + i);
        v1(scroll, "addSubview:", b); y += rowH;
    }
    vSize(scroll, "setContentSize:", (CGSize_t){cw - 16, y + 4.0});
    double maxOff = y + 4.0 - (cardH - headH - 8.0);
    if (maxOff > 0 && g_dbIdMenuN > 0)
        vPoint(scroll, "setContentOffset:", (CGPoint_t){0, maxOff});
    presentModal(mask, card, anchor);
}

/* ---- 发送 / 停止 / 光标 ---- */
/* build272 发送完文字保留输入状态:发送前键盘升着/输入框有焦点=
   还要继续打字。网页填字 focus() 会抢第一响应、发完 blur 收键盘,
   原生框只剩占位无光标。现发送后立即+0.30/0.85/1.70s 三拍把
   第一响应还回原生框(网页异步填字/点键/重试抢几次还几次),
   光标落文末。手动收键盘(WillHide且原生框是第一响应,32作废代次)、
   点空白/切页/录音清意图、表情面板/按住模式/网页层/左页锁在时
   一律不还,不自动弹键盘违手动口径——只延续发送前已有输入态。
   表情面板态发送不抢焦点,面板原样保留。 */
typedef struct { unsigned long location, length; } CeRange272;
static void dbKeepInput272(int gen) {
    if (gen != g_dbKeepInputGen272) return;
    if (!g_dbInputWantFocus || !g_museActive || g_dbWebVisible) return;
    if (g_dbEmojiOpen257 || g_dbHoldVoice254 || g_dbLeftKbLock) return;
    if (g_appBackground || !g_dbInput) return;
    if (!m0(g_dbInput, "superview") || !m0(g_dbInput, "window")) return;
    int was = respondsTo(g_dbInput, "isFirstResponder") &&
              mBool0(g_dbInput, "isFirstResponder");
    if (!was) {
        g_dbInputManualTapAt = CACurrentMediaTime(); /* 延续手动输入会话,过 kb.manualgate */
        v0(g_dbInput, "becomeFirstResponder");
    }
    id_t txt = m0(g_dbInput, "text");
    unsigned long tl = txt ? lengthOf(txt) : 0;
    if (respondsTo(g_dbInput, "setSelectedRange:"))
        ((void (*)(id_t, SEL_T, CeRange272))objc_msgSend)(
            g_dbInput, S("setSelectedRange:"), (CeRange272){tl, 0});
    crumbLog("build272 发送保留输入 was=%d now=%d",
             was, (respondsTo(g_dbInput, "isFirstResponder") &&
                   mBool0(g_dbInput, "isFirstResponder")) ? 1 : 0);
}
static void onMuseKeepInput272(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    dbKeepInput272(gen);
}
/* build308 箭头固定:点发送即锁左圆↑,粒子从输入框吸到箭头尖、
   再从尖射出落气泡全程箭头界面不变(旧版输入清空+生成态立刻把
   ↑切停止■,且飞行前260ms整条输入栏被隐藏,看着像切换界面)。
   锁1.02s覆盖吸入260+停80+放出440+交叉180,到期解锁按当时
   状态(生成中■/有字↑/光标↑/空声波)正常切换;连发代次防旧解锁。 */
static void dbArrowFix308Start(void) {
    int gen308 = ++g_dbArrowFix308Gen;
    g_dbArrowFix308Until = CACurrentMediaTime() + 1.02;
    dbSendBtnRefresh(); /* 先钉↑再发,生成态回调也冲不掉 */
    dbLater("doMuseArrowFix308:",
            mLong(K("NSNumber"), "numberWithInt:", gen308), 1.04);
    crumbLog("build308 箭头固定发送飞行期恒↑ gen=%d", gen308);
}
static void onMuseArrowFix308(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen308 = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    if (gen308 != g_dbArrowFix308Gen) return; /* 连发新一轮还在飞 */
    g_dbArrowFix308Until = 0;
    dbSendBtnRefresh();
    crumbLog("build308 箭头固定解锁按当时状态切换 gen=%d", gen308);
}
/* build300 发送逻辑根因(真机录屏:豆包选图进托盘,点左圆箭头发送
   弹系统文件选择器「图标包下载路径」):旧路无文字+托盘有附件直接
   hostOpenAttachment点网页file input,系统必弹选择器;有文字+附件
   也发完文字再弹。改:托盘文件读成base64随发送下桥,桥注入网页
   file input触发上传后发送。发送路径永不弹文件选择器。 */
static const char *dbMime300(const char *name) {
    if (extIs(name, "png")) return "image/png";
    if (extIs(name, "jpg") || extIs(name, "jpeg")) return "image/jpeg";
    if (extIs(name, "gif")) return "image/gif";
    if (extIs(name, "webp")) return "image/webp";
    if (extIs(name, "heic")) return "image/heic";
    if (extIs(name, "heif")) return "image/heif";
    if (extIs(name, "bmp")) return "image/bmp";
    if (extIs(name, "svg")) return "image/svg+xml";
    if (extIs(name, "tif") || extIs(name, "tiff")) return "image/tiff";
    if (extIs(name, "avif")) return "image/avif";
    if (extIs(name, "ico")) return "image/x-icon";
    if (extIs(name, "mp4") || extIs(name, "m4v")) return "video/mp4";
    if (extIs(name, "mov")) return "video/quicktime";
    if (extIs(name, "webm")) return "video/webm";
    if (extIs(name, "mkv")) return "video/x-matroska";
    if (extIs(name, "avi")) return "video/x-msvideo";
    if (extIs(name, "mp3")) return "audio/mpeg";
    if (extIs(name, "m4a")) return "audio/mp4";
    if (extIs(name, "wav")) return "audio/wav";
    if (extIs(name, "aac")) return "audio/aac";
    if (extIs(name, "ogg") || extIs(name, "opus")) return "audio/ogg";
    if (extIs(name, "flac")) return "audio/flac";
    if (extIs(name, "md") || extIs(name, "markdown")) return "text/markdown";
    if (extIs(name, "csv")) return "text/csv";
    if (extIs(name, "tsv")) return "text/tab-separated-values";
    if (extIs(name, "json")) return "application/json";
    if (extIs(name, "txt") || extIs(name, "log")) return "text/plain";
    if (extIs(name, "html") || extIs(name, "htm")) return "text/html";
    if (extIs(name, "xml")) return "application/xml";
    if (extIs(name, "yaml") || extIs(name, "yml")) return "application/yaml";
    if (extIs(name, "toml")) return "application/toml";
    if (extIs(name, "ini") || extIs(name, "cfg")) return "text/plain";
    if (extIs(name, "js") || extIs(name, "mjs")) return "text/javascript";
    if (extIs(name, "ts") || extIs(name, "tsx")) return "text/typescript";
    if (extIs(name, "py")) return "text/x-python";
    if (extIs(name, "swift")) return "text/x-swift";
    if (extIs(name, "m") || extIs(name, "mm") || extIs(name, "h") ||
        extIs(name, "c") || extIs(name, "cpp") || extIs(name, "java") ||
        extIs(name, "kt") || extIs(name, "go") || extIs(name, "rs") ||
        extIs(name, "sh") || extIs(name, "css")) return "text/plain";
    if (extIs(name, "pdf")) return "application/pdf";
    if (extIs(name, "doc")) return "application/msword";
    if (extIs(name, "docx"))
        return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
    if (extIs(name, "xls")) return "application/vnd.ms-excel";
    if (extIs(name, "xlsx"))
        return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    if (extIs(name, "ppt")) return "application/vnd.ms-powerpoint";
    if (extIs(name, "pptx"))
        return "application/vnd.openxmlformats-officedocument.presentationml.presentation";
    if (extIs(name, "rtf")) return "application/rtf";
    if (extIs(name, "odt")) return "application/vnd.oasis.opendocument.text";
    if (extIs(name, "ods"))
        return "application/vnd.oasis.opendocument.spreadsheet";
    if (extIs(name, "odp"))
        return "application/vnd.oasis.opendocument.presentation";
    if (extIs(name, "epub")) return "application/epub+zip";
    if (extIs(name, "zip")) return "application/zip";
    if (extIs(name, "rar")) return "application/vnd.rar";
    if (extIs(name, "7z")) return "application/x-7z-compressed";
    if (extIs(name, "tar")) return "application/x-tar";
    if (extIs(name, "gz") || extIs(name, "tgz")) return "application/gzip";
    if (extIs(name, "apk")) return "application/vnd.android.package-archive";
    if (extIs(name, "ipa")) return "application/octet-stream";
    if (extIs(name, "dmg")) return "application/x-apple-diskimage";
    if (extIs(name, "exe")) return "application/x-msdownload";
    return "application/octet-stream";
}
/* 附件逐家能力预检表:图/txt/文档/压缩/视频/音频/个数/单件/总大小。
   只硬拦明确不支持类(视频/音频/可执行)与个数大小;文档/压缩等
   不确定类放行到桥侧 accept 逐文件验证,拒了明示不静默丢件。
   千问真机未核,按通用文件能力预检,桥侧 accept 为准。 */
typedef struct {
    const char *ai; int image, txt, doc, archive, video, audio;
    int maxCount; int maxFileMB; int maxTotalMB;
} DaAttachCap460;
static const DaAttachCap460 kDaAttachCap460[7] = {
    { "Muse",    1,1,1,1,0,0, 10,20,24 },
    { "豆包",    1,1,1,1,1,1, 10,20,24 },
    { "DeepSeek",1,1,1,1,0,0, 10,20,24 },
    { "Kimi",    1,1,1,1,1,1, 10,20,24 },
    { "谷歌 AI", 1,1,1,1,1,1, 10,20,24 },
    { "ChatGPT", 1,1,1,1,0,0, 10,20,24 },
    { "千问",    1,1,1,1,1,1, 10,20,24 },
};
static const char *daAttachKind460(const char *name) {
    if (extIs(name,"png")||extIs(name,"jpg")||extIs(name,"jpeg")||
        extIs(name,"gif")||extIs(name,"webp")||extIs(name,"heic")||
        extIs(name,"heif")||extIs(name,"bmp")||extIs(name,"svg")||
        extIs(name,"tif")||extIs(name,"tiff")||extIs(name,"avif"))
        return "image";
    if (extIs(name,"txt")||extIs(name,"md")||extIs(name,"csv")||
        extIs(name,"json")||extIs(name,"log")||extIs(name,"xml")||
        extIs(name,"yaml")||extIs(name,"yml")||extIs(name,"html")||
        extIs(name,"htm")||extIs(name,"tsv")) return "txt";
    if (extIs(name,"pdf")||extIs(name,"doc")||extIs(name,"docx")||
        extIs(name,"xls")||extIs(name,"xlsx")||extIs(name,"ppt")||
        extIs(name,"pptx")||extIs(name,"rtf")||extIs(name,"odt")||
        extIs(name,"ods")||extIs(name,"odp")||extIs(name,"epub"))
        return "doc";
    if (extIs(name,"zip")||extIs(name,"rar")||extIs(name,"7z")||
        extIs(name,"tar")||extIs(name,"gz")||extIs(name,"tgz"))
        return "archive";
    if (extIs(name,"mp4")||extIs(name,"mov")||extIs(name,"m4v")||
        extIs(name,"webm")||extIs(name,"mkv")||extIs(name,"avi"))
        return "video";
    if (extIs(name,"mp3")||extIs(name,"m4a")||extIs(name,"wav")||
        extIs(name,"aac")||extIs(name,"ogg")||extIs(name,"opus")||
        extIs(name,"flac")) return "audio";
    if (extIs(name,"exe")||extIs(name,"msi")||extIs(name,"dmg")||
        extIs(name,"apk")||extIs(name,"ipa")) return "exec";
    return "other";
}
static int daAttachPreflight460(int aiIdx, const char **err) {
    static char msg460[512];
    if (aiIdx < 0 || aiIdx >= 7) aiIdx = aiCurIdx();
    const DaAttachCap460 *cap = &kDaAttachCap460[aiIdx];
    if (g_dbTrayN > cap->maxCount) {
        snprintf(msg460, sizeof(msg460),
            "%s一次最多发%d个附件，你选了%d个，没发送",
            cap->ai, cap->maxCount, g_dbTrayN);
        *err = msg460; return 0;
    }
    unsigned long long total = 0;
    for (int i = 0; i < g_dbTrayN; i++) {
        DbTrayItem *it = &g_dbTrayItems[i];
        long long fsz = dbFileSize(it->path);
        if (fsz <= 0) { *err = "附件文件读不到，没发送"; return 0; }
        total += (unsigned long long)fsz;
        if (fsz > (long long)cap->maxFileMB * 1024 * 1024) {
            snprintf(msg460, sizeof(msg460),
                "「%s」有%.1fMB，超过%s单件%dMB上限，没发送",
                it->name, fsz / 1048576.0, cap->ai, cap->maxFileMB);
            *err = msg460; return 0;
        }
        const char *kind = daAttachKind460(it->name);
        int ok = 1; const char *kindCn = "这类文件";
        if (!strcmp(kind,"image")) { ok = cap->image; kindCn = "图片"; }
        else if (!strcmp(kind,"txt")) { ok = cap->txt; kindCn = "txt/文本"; }
        else if (!strcmp(kind,"doc")) { ok = cap->doc; kindCn = "文档"; }
        else if (!strcmp(kind,"archive")) { ok = cap->archive; kindCn = "压缩包"; }
        else if (!strcmp(kind,"video")) { ok = cap->video; kindCn = "视频"; }
        else if (!strcmp(kind,"audio")) { ok = cap->audio; kindCn = "音频"; }
        else if (!strcmp(kind,"exec")) { ok = 0; kindCn = "安装包/可执行文件"; }
        if (!ok) {
            snprintf(msg460, sizeof(msg460),
                "%s不支持发%s附件「%s」，没发送（托盘还留着）",
                cap->ai, kindCn, it->name);
            *err = msg460; return 0;
        }
    }
    if (total > (unsigned long long)cap->maxTotalMB * 1024 * 1024) {
        snprintf(msg460, sizeof(msg460),
            "附件总共%.1fMB，超过%s总上限%dMB，没发送",
            total / 1048576.0, cap->ai, cap->maxTotalMB);
        *err = msg460; return 0;
    }
    return 1;
}
/* build325 托盘附件(含ID清单txt)->NSArray<NSDictionary name/mime/b64/path>;
   旧版ID清单排除附件路、1215条全文拼进消息塞网页输入框,网页编辑器
   大文本填入卡死且无面包屑。改整库一个txt附件注入一次发完,
   正文只发提示词(提示词本就写按附件清单)。
   读不到/总大小超24MB返回NULL并置*err,调用方明示不发送不弹选择器 */
static id_t dbTrayFilesForAI460(int aiIdx, const char **err);
static id_t dbTrayFiles300(const char **err) {
    return dbTrayFilesForAI460(aiCurIdx(), err);
}
static id_t dbTrayFilesForAI460(int aiIdx, const char **err) {
    if (!daAttachPreflight460(aiIdx, err)) return NULL;
    /* 先全量预扫大小:总超 24MB 明示失败不下桥,一件都不先整读;
       桥侧另有 34MB b64 封顶兜底,不回退。 */
    unsigned long long total = 0;
    for (int i = 0; i < g_dbTrayN; i++) {
        long long fsz = dbFileSize(g_dbTrayItems[i].path);
        if (fsz <= 0) { *err = "附件文件读不到，没发送"; return NULL; }
        total += (unsigned long long)fsz;
        if (total > 24ULL * 1024 * 1024) {
            *err = "附件太大了（超24MB），没发送"; return NULL;
        }
    }
    id_t arr = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < g_dbTrayN; i++) {
        DbTrayItem *it = &g_dbTrayItems[i];
        crumbLog("build426 发送附件 编码段 %s size=%lld",
                 it->name, dbFileSize(it->path));
        /* 逐件池:映射读少一份拷贝,编码后原始 data/中间串即释放,
           只留字典持有的 b64 本体,不等外层池排空叠峰值 */
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        id_t data = NULL;
        char sendName460[220];
        snprintf(sendName460, sizeof(sendName460), "%s", it->name);
        const char *sendMime460 = dbMime300(it->name);
        if (extIs(it->name, "heic") || extIs(it->name, "heif")) {
            /* HEIC/HEIF 多家网页拒收:发送前转 JPEG,改名 .jpg。
               转失败明示不发,不把 HEIC 原样塞给网页假装已发。 */
            id_t img460 = m1(K("UIImage"), "imageWithContentsOfFile:",
                             ns(it->path));
            data = img460 ? UIImageJPEGRepresentation(img460, 0.92) : NULL;
            if (!data || lengthOf(data) == 0) {
                if (pool) v0(pool, "release");
                *err = "HEIC 图片转 JPEG 失败，没发送";
                return NULL;
            }
            char *dot460 = strrchr(sendName460, '.');
            if (dot460) snprintf(dot460, sizeof(sendName460) -
                (size_t)(dot460 - sendName460), ".jpg");
            else strncat(sendName460, ".jpg",
                         sizeof(sendName460) - strlen(sendName460) - 1);
            sendMime460 = "image/jpeg";
            crumbLog("HEIC转JPEG %s -> %s bytes=%lu",
                     it->name, sendName460, lengthOf(data));
        } else {
            data = ((id_t (*)(id_t, SEL_T, id_t, unsigned long, id_t *))
                objc_msgSend)(K("NSData"),
                S("dataWithContentsOfFile:options:error:"),
                ns(it->path), 1UL /* NSDataReadingMappedIfSafe */, NULL);
        }
        if (!data || lengthOf(data) == 0) {
            if (pool) v0(pool, "release");
            *err = "附件文件读不到，没发送"; return NULL;
        }
        id_t b64 = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            data, S("base64EncodedStringWithOptions:"), 0UL);
        if (!b64 || !lengthOf(b64)) {
            if (pool) v0(pool, "release");
            *err = "附件编码失败，没发送"; return NULL;
        }
        id_t d = m0(K("NSMutableDictionary"), "dictionary");
        m2(d, "setObject:forKey:", ns(sendName460), ns("name"));
        m2(d, "setObject:forKey:", ns(sendMime460), ns("mime"));
        m2(d, "setObject:forKey:", b64, ns("b64"));
        m2(d, "setObject:forKey:", ns(it->path), ns("path"));
        v1(arr, "addObject:", d); /* arr/d 保留 b64,池释放不悬空 */
        if (pool) v0(pool, "release");
    }
    return arr;
}
static void dbSendCurrentInput(void) {
    museEnsure();
    id_t vc = daVCEnsure(aiCurIdx());
    if (!vc) { dbNote("新核心未就绪"); return; }
    /* 匿名口径分开:Muse/豆包/DeepSeek 须登录;Kimi/Gemini/
       ChatGPT/千问游客可聊,未登录不挡发送(网页拒了桥明示)。 */
    if (g_dbLoggedIn == 0 && aiCurIdx() <= 2) {
        dbShowWeb(1, 0);
        dbNote("先登录，登录后自动回来");
        return;
    }
    char *text = dbInputFullText();
    /* build325 ID清单整份txt走附件注入,不再全文拼正文塞输入框 */
    int otherAttach = 0, hasIdList325 = 0;
    for (int i = 0; i < g_dbTrayN; i++) {
        if (!strncmp(g_dbTrayItems[i].name, "iconpack-id-list-", 17))
            hasIdList325 = 1;
        else otherAttach++;
    }
    crumbLog("build325 发送ID库 发送段 idList=%d other=%d textLen=%lu",
             hasIdList325, otherAttach,
             (unsigned long)(text ? strlen(text) : 0));
    int hasText = 0;
    if (text) for (const char *q = text; *q; q++) {
        /* 空白+零宽/BOM 不算有字,空发送统一拦截 */
        if ((unsigned char)q[0] == 0xE2 && (unsigned char)q[1] == 0x80 &&
            ((unsigned char)q[2] == 0x8B || (unsigned char)q[2] == 0x8C ||
             (unsigned char)q[2] == 0x8D)) { q += 2; continue; }
        if ((unsigned char)q[0] == 0xEF && (unsigned char)q[1] == 0xBB &&
            (unsigned char)q[2] == 0xBF) { q += 2; continue; }
        if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t' &&
            *q != '\v' && *q != '\f') { hasText = 1; break; }
    }
    if (!hasText && !hasIdList325 && !otherAttach) {
        free(text);
        dbNote("消息是空的，没有发送");
        return;
    }
    id_t files300 = NULL;
    if (hasIdList325 || otherAttach) {
        const char *err300 = NULL;
        files300 = dbTrayFiles300(&err300);
        if (!files300) {
            free(text);
            crumbLog("build325 发送ID库 附件准备失败 %s", err300 ? err300 : "?");
            dbNote(err300 ? err300 : "附件没准备好，没发送");
            return;
        }
        crumbLog("build325 发送附件随发 n=%d idList=%d hasText=%d",
                 otherAttach + hasIdList325, hasIdList325, hasText);
    }
    /* build272 发送前输入态快照:键盘升着/框有焦点才保留;
       表情面板/按住模式不抢焦点(面板/模式原样保留) */
    int keepInput272 = !g_dbEmojiOpen257 && !g_dbHoldVoice254 &&
        (g_dbKbH > 0 || (g_dbInput &&
         respondsTo(g_dbInput, "isFirstResponder") &&
         mBool0(g_dbInput, "isFirstResponder")));
    if (keepInput272) g_dbInputWantFocus = 1;
    dbArrowFix308Start(); /* build308 先锁箭头再发,飞行全程不切界面 */
    crumbLog("build325 发送ID库 下桥段 files=%d", files300 ? 1 : 0);
    if (files300) m2(vc, "hostSendText:files:", ns(text ? text : ""), files300);
    else v1(vc, "hostSendText:", ns(text ? text : ""));
    free(text);
    /* 发送音等桥真接受事件 daHostSendAccepted443,不下桥武装 */
    /* 清草稿与托盘（ID 清单全文随发；图片/文件已注入网页随发） */
    free(g_daDraft[aiCurIdx()]); g_daDraft[aiCurIdx()] = NULL;
    daSaveDraft(aiCurIdx());
    if (g_dbInput) { v1(g_dbInput, "setText:", ns("")); dbInputRefresh(); }
    g_dbTrayN = 0;
    dbTrayRefresh();
    dbSendBtnRefresh();
    if (keepInput272) {
        int gen272 = ++g_dbKeepInputGen272;
        dbKeepInput272(gen272);   /* 立即还,键盘不落 */
        id_t gnum272 = mLong(K("NSNumber"), "numberWithInt:", gen272);
        dbLater("doMuseKeepInput272:", gnum272, 0.30);
        dbLater("doMuseKeepInput272:", gnum272, 0.85);
        dbLater("doMuseKeepInput272:", gnum272, 1.70);
    }
}
static void dbStopGenerate(void) {
    id_t vc = g_daVC[aiCurIdx()];
    if (vc) v0(vc, "hostStop");
    /* 不无条件清生成态假成功:桥没点中停止钮后台还在生成,
       g_dbGen 以 VC 生成态真值为准(daHostState 回写),
       确认停后才变 0;未确认由 VC 状态行明示 */
    if (vc) g_dbGen = mBool0(vc, "generating") ? 1 : 0;
    dbChatStatusRefresh();
    dbSendBtnRefresh();
}
static void dbInputRestoreCursorMode(const char *why, int allowRaise) {
    (void)why;
    /* 光标不丢失:用户手动点过输入框且键盘意图在,弹窗关闭后恢复聚焦;
       不自动弹键盘(allowRaise=0 时只恢复光标位置不抢焦点) */
    if (!g_dbInput || !g_museActive) return;
    /* build301 表情禁键盘:表情面板/按住模式/左页锁在时恢复路一律
       不become,免点表情后延迟恢复凭旧意图把键盘顶回来 */
    if (g_dbEmojiOpen257 || g_dbHoldVoice254 || g_dbLeftKbLock) return;
    if (allowRaise && g_dbInputWantFocus &&
        CACurrentMediaTime() - g_dbInputManualTapAt < 30.0)
        v0(g_dbInput, "becomeFirstResponder");
}
static void dbInputRestoreCursor(const char *why) {
    dbInputRestoreCursorMode(why, 1);
}
static void dbDrawerToast(const char *msg) { dbNote(msg); }
