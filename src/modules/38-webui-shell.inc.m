/* ===== 38 WebUI 浏览器界面 + 原生后台服务 (2.7 build399) =====
   打开就是网页界面且恒可见:全屏 WKWebView 恒盖原生五页+dock,
   无「新版界面」悬浮钮、无切回原生页路径(build396 双界面来回跳
   已删)。原生五页保留在网页之下作后台服务:Chat 六家 VC 在原生
   Chat 页内保活抓取、图标包/ID 库/主题/隧道面板经桥供网页调用。
   本模块只新增,不改 01~37 任何模块:靠 constructor 派发主队列
   轮询等 g_rootView+g_dockBar 就绪后安装(buildUI 同步执行完
   才轮到 tick,故开屏已挂好),软重启换新 root 后 tick 自动把
   同一 WKWebView 重挂新 root,页面状态不丢。系统文件选择器与
   Network Hub 面板呈现/挂载在网页之上,属无感调用,不跳旧页。

   数据/SQLite 迁移说明(无迁移):
   - 原生 SQLite 仓储(ids_store,Documents 下)与旧文件口径完全
     不变,本壳不另建库、不复制数据(saveImage 落 exports 一份
     是用户显式保存动作,同原生导出)。
   - 网页只是视图层:读经桥注入(__SEED__/__STATS__/__PACKS__/
     searchStore/chatHistory),写经桥落回原生既有路径
     (addPending->pendAddBatch512 未确认批次;theme 只落盘
     g_ceTheme*+NSUserDefaults 不重染不重启;chatSend->
     DAChatViewController hostSendText:;importPack->onIconPick
     系统选择器;tool/mine/exportPack 等 build399 真分发)。
   - category-apps.json 仍是随包种子:只读 bundle/webui/
     category-apps.json(回退 bundle 根目录),读不到注入
     __SEED__=null 并留日志,不假装有数据。

   JS 桥协议:window.webkit.messageHandlers.native.postMessage(body)
   body 为对象 {action:"...", ...} 或纯字符串 action。动作:
     ready/getData    注入 __SEED__/__PACKS__/__STATS__ 后调
                      __onNativePacks/__onNativeData
     getStats         刷新 __PACKS__/__STATS__,回 __onNativeStats
                      (无此回调则 __onNativeData)+__onNativePacks
     getPacks         packsScan 后注入 __PACKS__+__STATS__,调
                      __onNativePacks(__PACKS__)+__onNativeData
                      __PACKS__=[{name,count,cur,disabled,
                      covers:[dataURI...]}](前4张图,单张>200KB跳过)
     addPending{ids,region} 真写入未确认,回 toast+
                      __onNativeAddPending+刷新 __STATS__
     theme{color,mode} 真切换主题,回 __onNativeTheme+__STATS__
     searchStore{q,region} 真查 iTunes 商店(选中区+四区兜底),
                      回 __onNativeSearch({list,message,query})
     chatSend{ai,text} ai=0..6 或 muse/doubao/deepseek/kimi/
                      gemini/chatgpt;后台切该 AI(daCoreSwitchTo/
                      daCoreMountChat+daVCActivate)后 hostSendText:,
                      tick 轮询 generating/latestAssistantText,
                      变化回 __onNativeChat({ai,state,text}),
                      state=thinking/streaming/done/error(180s超时)
     chatStop{ai}     hostStop,回 __onNativeChat done(现有文本)
     chatRetry{ai,text} 幂等重试:先查后台证据/重刮,已发送只续等
                      不重发;确认没发出去才回 state=retryResend
                      让网页层真重发。__onNativeChat 另带
                      think/search/reason/level,state 含 stalled
                      (20s 无增量)/retryResend
     chatHistory{ai}  回 __onNativeChatHistory({ai,list:[{cid,
                      title,active}]})并后台刷新后补发一次
     chatSwitch{ai,cid} hostSwitchConversation:
     chatNew{ai}      hostNewConversation
     importPack       直接弹系统文件选择器(onIconPick,g_pickMode=1
                      批量导入图标包),盖在网页上;选完自动刷新包
     tunnel           直接弹 Network Hub 面板(vpnShowPanelAnchor)
                      盖在网页上,不切维护页
     tool{name,...}   按 name 分发真实原生功能(失效扫描/体检/清
                      缓存/备份/还原/清未确认/重置ID库/补图标/抠图/
                      每日推荐/设当前包/包预览/手动绑定/chat附件);
                      未知 name toast「该功能暂不可用」+日志
     mine{name}       收藏/投稿/登录态导出导入/关于/联系外链
     exportPack{name?}当前包导出(重名走 openDupPanel 覆盖/追加/换名)
     pendingList/pendingCommit{items}/pendingDelete{items}/
     clearPending     未确认列表注入/勾选入库/确认删除/真清空
     packPreview{pack,offset} 包内图标分页注入(60/页)
     bindIcon{bid,pack,file} 校验后 bindIconTo 真绑定
     packSetCurrent{pack} 设当前包+scanIcons/loadManifest+刷新
     chatAttach{kind,ai}/trayClear 附件托盘(发送ID库/照片/文件)
     chatSend{ai,text,useTray} useTray=1 托盘附件随发(text 可空)
     chatToggle{ai,name,on}/chatToggleState{ai} 思考/联网开关
     accountInfo      六 AI 登录态+未读注入 __onNativeAccount
     chatLogin{ai}    该 AI 登录网页盖到网页界面之上(收起钮回落)
     theme{color,mode} 只落盘 g_ceTheme*+NSUserDefaults+回调,
                      不重染全树/不软重启(网页恒盖原生,防卡屏白屏)
     saveImage{dataUrl,name} 解码存相册;scanQR 原生扫码覆盖层
     saveMedia{url,kind,name,mode} 长按下载:kind=image/video/
                      file/link/audio,mode=album 存相册(仅图/视频)/
                      download 下载文件;复用 dbDownloadUrl(35)真后台
                      下载链,落下载目录+下载管理记录,完成/失败由
                      原生链如实提示,不假成功
     subInfo/subAdd{url}/subUpdate 订阅链接本地保存+拉取校验
                      (本地无真隧道核心,nodes 如实为 0)
     appLog           appLogExport() 导出诊断日志并分享
     iconArt{bids}    官方图标批量:缓存(appicons/sysicons随包)
                      命中即回,缺图8路并发后台下载(fetchIconForBid
                      +多区lookup兜底),逐批渐进回
                      __onNativeIcons({map:{bid:dataURI},missing:[..]});
                      同bid去重,主线程零网络/零读图。searchStore
                      结果带 artworkUrl(DB无art字段,如实空串)+自动
                      iconArt 入队补图,不用占位图
     openNative/chat/library/home 等旧切页动作:不跳页不藏网页,
                      toast「该功能暂不可用」+日志(入口功能已由
                      上面 tool/mine 等真分发承接)
     reloadWeb        加载失败错误页的重试按钮(重置重试计数重载)
     log{msg}         页面日志进 crumbLog
     sourceFetch{url,reqId} 原生抓软件源(无CORS),回 __onNativeSource
     certImport{kind}/certInfo/certDelete{kind} 证书导入/状态/删除,
                      回 __onNativeCert(密码只存Keychain)
     signInstall{url,name,bundleId,version} 下载+签名+安装,
                      阶段回 __onNativeSign
     avatarPick/avatarGet/avatarClear 自定义头像,回 __onNativeAvatar
     theme 扩展:color=9 白色 / color=-1+custom:"#rrggbb" 自定义色
   页面加载完成(didFinishNavigation)自动注入种子/包/统计并调
   回调,1s 后再补注入一次防框架挂载滞后。加载失败留在网页层
   限次重试(3 次退避),仍失败显网页层错误页带重试按钮,绝不
   退原生露旧界面;bundle 无 webui/index.html 时整壳不安装,
   原生界面原样可用(唯一保底),只留一条日志。
   toast 回调:(window.__onNativeToast||window.__toast)(msg)。

   层级:webview 恒在原生 dock 之上(网页自带底栏,dock 永不露),
   在开屏 g_splash 之下(开屏动画/圆洞退场照常,洞内露出网页);
   tick 每 0.4s 只纠正 dock 压 webview(把 web 插回 dock 正上方,
   不越过已打开的原生弹窗/面板)/开屏不在最前,并轮询 Chat
   后台生成态、监视导入选择器关闭后刷新图标包。 */

extern void dispatch_after(unsigned long long when, void *queue,
                           void (^block)(void));
extern char _dispatch_main_q;   /* dispatch_get_main_queue() 本体 */

static id_t g_wuiWeb;           /* 全屏 WKWebView(全局 retain,软重启复用,恒可见) */
static id_t g_wuiBridge;        /* CEWebUIBridge 实例(桥/导航/tick) */
static int  g_wuiDead;          /* bundle 无 webui:整壳停用走原生,不再 tick */
static int  g_wuiTickOn;        /* tick 链单链守卫 */
static int  g_wuiRetryN;        /* 页面加载失败已重试次数(上限3,留网页层) */
static int  g_wuiLoaded;        /* index.html 至少成功加载过一次 */
static int  g_wuiErrPage;       /* 当前显的是加载失败错误页(非 index) */
static int  g_wuiPrevPickMode;
static double g_wuiPacksAt;      /* 上次真扫包时刻,1.5s 内合并重复注入 */
static int  g_wuiPacksDone;      /* 至少真注入过一次 __PACKS__ */  /* 监视导入选择器关闭(1->0)后刷新图标包 */
/* Chat 后台轮询态(每 AI 一槽,生成期 tick 0.15s 驱动,见 wuiChatPollTick。
   build422 标准:思考/正文/附件/搜索任一增量下个 tick 即推(≤150ms
   合并,首字不等 done);8s 无增量自动重刮,20s 发 stalled 给网页层
   出停止/重试/登录层入口,60s 无增量定稿保留已生成(生图生成中
   放宽到 180s 总 cap);error 后 park 基线供 chatRetry 幂等续等。) */
static int    g_wuiChatOn[7];        /* 1=正在等该 AI 回复 */
static int    g_wuiChatSawGen[7];    /* 见过 generating=YES */
static int    g_wuiChatStopped[7];   /* chatStop 已发,下一 tick 收尾 done */
static double g_wuiChatStart[7];     /* 发送时刻 caNow,180s 超时 */
static double g_wuiChatGenOffAt[7];  /* generating 转 NO 时刻(同文宽限) */
static char  *g_wuiChatBase[7];      /* 发送前最新助手文本(防旧回复冒充) */
static char  *g_wuiChatBaseAtts[7];  /* 发送前最新助手附件JSON(防旧图串话) */
static char  *g_wuiChatSent[7];      /* 本轮发出文本(防刮取把用户原话当回复) */
static char  *g_wuiChatLast[7];      /* 上次已推送的 streaming 文本 */
static char  *g_wuiChatLastAtts[7];  /* 上次已推送的 streaming 附件JSON */
static double g_wuiChatStableAt[7]; /* 新文本首次出现时刻(done 稳定门) */
static char  *g_wuiChatBaseThink[7]; /* 发送前最新思考(防旧思考冒充本轮) */
static char  *g_wuiChatBaseSearch[7];
static char  *g_wuiChatLastThink[7]; /* 上次已推送思考 */
static char  *g_wuiChatLastSearch[7];
static double g_wuiChatLastInc[7];   /* 最近增量时刻(看门狗) */
static double g_wuiChatRescrapeAt[7];
static double g_wuiChatGenOnAt[7];
static double g_wuiChatProbeUntil[7]; /* chatRetry 证据探针截止 */
static int    g_wuiChatStalled[7];   /* 已发 stalled,增量恢复清零 */
static int    g_wuiChatAutoRetry431[7]; /* build431 本轮卡住自动恢复已试 */
static int    g_wuiChatGraceRetry431[7]; /* build431 宽限首次到期已强制重刮续等 */
static int    g_wuiChatAttExpect[7]; /* 疑似生图/视频:附件宽限才等满 */
static int    g_wuiChatParked[7];    /* error 后保留基线待重试 */
static long   g_wuiChatBaseTurn[7] = {-1,-1,-1,-1,-1,-1,-1}; /* build425 发送前助手条数基线,-1未知 */
static char  *g_wuiChatBaseSrc[7];   /* build425 发送前搜索来源JSON基线 */
static char  *g_wuiChatLastSrc[7];   /* build425 上次已推送来源JSON */
/* build433 DeepSeek条数抖动/看门狗误报:TurnSeen锁存本轮新条
   证据(条数1<->2交替时turnNew不翻转);LastProg记真增量时刻
   (重刮判据与看门狗idle分离,DS生成证据重置idle不饿死重刮);
   ThinkAt记思考末次变化(同文判定防思考期旧正文冒充);
   Atts/SrcsCache附件/来源JSON 300ms节流缓存(旧版每150ms
   tick在DA侧重序列化JSON,正文/思考仍每tick查不拖流式) */
static int    g_wuiChatTurnSeen433[7];
static double g_wuiChatLastProg433[7];
static double g_wuiChatThinkAt433[7];
static char  *g_wuiChatAttsCache433[7];
static double g_wuiChatAttsAt433[7];
static char  *g_wuiChatSrcsCache433[7];
static double g_wuiChatSrcsAt433[7];
/* build431 网页轮次/附件保留:turnId 随每条回调回带,网页只认
   当前轮;发送清托盘前按 AI+turnId 留一份托盘副本,重试
   retryResend/useTray 时原样恢复重挂,不降级纯文字。 */
static char  *g_wuiChatTurnId[7];
static DbTrayItem g_wuiTrayRetain[7][DB_TRAY_MAX];
static int    g_wuiTrayRetainN[7];
static char  *g_wuiTrayRetainTurn[7];
static char g_wuiBundlePath[MAX_PATH];
static char *g_wuiSeedJS;       /* 缓存的 window.__SEED__=...; 注入串 */
static char *g_wuiCompanyJS;    /* build407 window.__COMPANY__ 公司分组注入串 */
static int  g_wuiSeedLoaded;    /* 种子文件真读到才 1 */
/* build399 原生桥状态 */
static char g_wuiTraySig[1200]; /* 托盘签名(n+names),tick 变化才注入 */
static int  g_wuiTraySigInit;
static int  g_wuiPendWatch;     /* pendingDelete 已弹确认,tick 监视关闭 */
static int  g_wuiPendMaskSeen;  /* 确认弹窗出现过(关掉才刷新,不误触发) */
static id_t g_wuiLoginBox;
static id_t g_wuiMusicWebBox, g_wuiMusicWeb; /* build407 官方音乐网页版内嵌 */
static id_t g_wuiMusicWebTitle;
static char g_wuiMusicWebKey[32];
static int g_wuiMusicWebPlaying, g_wuiMusicWebMinimized, g_wuiMusicWebPollN;      /* chatLogin 容器(root 最上层,盖 webui) */
static int  g_wuiLoginAI = -1;  /* 容器里当前 AI,-1=未展开 */
static id_t wuiBridgeEnsure(void);
static id_t g_wuiDyBox, g_wuiDyWeb; /* build433 网页抖音层(纯视频+手势子界面) */
static int g_wuiDyVisible; /* 抖音层在场:压原生 Dock/Muse 头像,防透出 */
static int g_wuiDyGen;     /* 收起/重开代次,防迟到动画藏掉新层 */
static id_t g_wuiScanBox;       /* scanQR 覆盖层 */
static id_t g_wuiScanSession;   /* AVCaptureSession(retain,关层释放) */
static int  g_wuiScanDone;      /* 本轮已扫到/已关,防重复回调 */
static char g_wuiSubLog[6][220];/* 订阅本地日志环(最近 6 条,新在前) */
static int  g_wuiSubBusy;       /* 订阅拉取校验进行中 */

/* ---------- 小工具 ---------- */
static void wuiEval(const char *js) {
    if (!g_wuiWeb || !js) return;
    if (!respondsTo(g_wuiWeb, "evaluateJavaScript:completionHandler:")) return;
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        g_wuiWeb, S("evaluateJavaScript:completionHandler:"), ns(js), NULL);
}
/* JSON 字符串转义写入 dst(不含外层引号),返回写入长度;UTF-8 原样保留 */
static size_t wuiJsonEscape(char *dst, size_t cap, const char *src) {
    size_t o = 0;
    if (!cap) return 0;
    for (const unsigned char *p = (const unsigned char *)(src ? src : "");
         *p && o + 7 < cap; p++) {
        unsigned char c = *p;
        if (c == '"' || c == '\\') { dst[o++] = '\\'; dst[o++] = (char)c; }
        else if (c < 0x20) o += (size_t)snprintf(dst + o, cap - o,
                                                  "\\u%04x", c);
        else dst[o++] = (char)c;
    }
    dst[o] = 0;
    return o;
}
static void wuiToast(const char *msg) {
    char esc[512], js[640];
    wuiJsonEscape(esc, sizeof(esc), msg ? msg : "");
    snprintf(js, sizeof(js),
             "(window.__onNativeToast||window.__toast||function(){})(\"%s\");",
             esc);
    wuiEval(js);
}
static char *wuiDup(const char *src) {
    size_t n = strlen(src ? src : "") + 1;
    char *d = (char *)malloc(n);
    if (d) memcpy(d, src ? src : "", n);
    return d;
}
/* 动态 JS 缓冲追加(包封面/长回复用);失败返回 0,调用方放弃整段注入 */
static int wuiBufAdd(char **buf, size_t *len, size_t *cap, const char *add) {
    size_t an = strlen(add ? add : "");
    if (*len + an + 1 > *cap) {
        size_t nc = *cap ? *cap : 4096;
        while (*len + an + 1 > nc) nc *= 2;
        char *nb = (char *)realloc(*buf, nc);
        if (!nb) return 0;
        *buf = nb; *cap = nc;
    }
    memcpy(*buf + *len, add ? add : "", an + 1);
    *len += an;
    return 1;
}
static const char *wuiBundle(void) {
    if (!g_wuiBundlePath[0]) {
        id_t b = m0(K("NSBundle"), "mainBundle");
        const char *p = b ? utf8(m0(b, "bundlePath")) : "";
        if (p && p[0]) snprintf(g_wuiBundlePath, sizeof(g_wuiBundlePath),
                                "%s", p);
    }
    return g_wuiBundlePath;
}
/* ---------- 数据注入 ---------- */
static void wuiBuildSeedJS(void) {
    if (g_wuiSeedJS) return;
    const char *bp = wuiBundle();
    const char *rel[2] = { "webui/category-apps.json", "category-apps.json" };
    char *raw = NULL; long rawLen = 0;
    for (int i = 0; i < 2 && !raw && bp[0]; i++) {
        char path[MAX_PATH + 64];
        snprintf(path, sizeof(path), "%s/%s", bp, rel[i]);
        FILE *fp = fopen(path, "rb");
        if (!fp) continue;
        fseek(fp, 0, SEEK_END);
        long n = ftell(fp);
        fseek(fp, 0, SEEK_SET);
        if (n > 16 && n < 8 * 1024 * 1024) {
            raw = (char *)malloc((size_t)n + 1);
            if (raw && fread(raw, 1, (size_t)n, fp) == (size_t)n) {
                raw[n] = 0; rawLen = n;
            } else { free(raw); raw = NULL; }
        }
        fclose(fp);
    }
    /* 校验:去 BOM,首尾须为 {/[ 与 }/],无内嵌 NUL;不合规按无种子处理,
       绝不把半截/坏 JSON 拼进 JS 让整段注入脚本语法崩。 */
    const char *s = raw;
    if (s && rawLen >= 3 && !strncmp(s, "\xEF\xBB\xBF", 3)) { s += 3; rawLen -= 3; }
    while (s && rawLen > 0 && (*s == ' ' || *s == '\n' || *s == '\r' || *s == '\t')) { s++; rawLen--; }
    while (s && rawLen > 0 && (s[rawLen-1] == ' ' || s[rawLen-1] == '\n' ||
                               s[rawLen-1] == '\r' || s[rawLen-1] == '\t')) rawLen--;
    int ok = s && rawLen > 2 && (s[0] == '{' || s[0] == '[') &&
             (s[rawLen-1] == '}' || s[rawLen-1] == ']') &&
             !memchr(s, 0, (size_t)rawLen);
    if (!ok) {
        free(raw);
        g_wuiSeedJS = (char *)malloc(32);
        if (g_wuiSeedJS) snprintf(g_wuiSeedJS, 32, "window.__SEED__=null;\n");
        g_wuiSeedLoaded = 0;
        crumbLog("webui 种子 category-apps.json 未读到/不合规,__SEED__=null webui.seed");
        return;
    }
    /* 原样 JSON 即合法 JS 表达式;仅 U+2028/U+2029 在字符串里须转义 */
    size_t cap = (size_t)rawLen * 2 + 64;
    g_wuiSeedJS = (char *)malloc(cap);
    if (!g_wuiSeedJS) { free(raw); return; }
    size_t o = (size_t)snprintf(g_wuiSeedJS, cap, "window.__SEED__=");
    for (long i = 0; i < rawLen && o + 8 < cap; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c == 0xE2 && i + 2 < rawLen &&
            (unsigned char)s[i+1] == 0x80 &&
            ((unsigned char)s[i+2] == 0xA8 || (unsigned char)s[i+2] == 0xA9)) {
            o += (size_t)snprintf(g_wuiSeedJS + o, cap - o, "\\u202%c",
                                  s[i+2] == (char)0xA8 ? '8' : '9');
            i += 2;
        } else g_wuiSeedJS[o++] = (char)c;
    }
    o += (size_t)snprintf(g_wuiSeedJS + o, cap - o, ";\n");
    g_wuiSeedLoaded = 1;
    crumbLog("webui 种子已注入 __SEED__ bytes=%ld webui.seed", rawLen);
    free(raw);
}
static void wuiBuildCompanyJS(void) {
    if (g_wuiCompanyJS) return;
    const char *bp = wuiBundle();
    const char *rel[2] = { "webui/company-apps.json", "company-apps.json" };
    char *raw = NULL; long rawLen = 0;
    for (int i = 0; i < 2 && !raw && bp[0]; i++) {
        char path[MAX_PATH + 64];
        snprintf(path, sizeof(path), "%s/%s", bp, rel[i]);
        FILE *fp = fopen(path, "rb");
        if (!fp) continue;
        fseek(fp, 0, SEEK_END);
        long n = ftell(fp);
        fseek(fp, 0, SEEK_SET);
        if (n > 16 && n < 8 * 1024 * 1024) {
            raw = (char *)malloc((size_t)n + 1);
            if (raw && fread(raw, 1, (size_t)n, fp) == (size_t)n) {
                raw[n] = 0; rawLen = n;
            } else { free(raw); raw = NULL; }
        }
        fclose(fp);
    }
    /* 校验:去 BOM,首尾须为 {/[ 与 }/],无内嵌 NUL;不合规按无种子处理,
       绝不把半截/坏 JSON 拼进 JS 让整段注入脚本语法崩。 */
    const char *s = raw;
    if (s && rawLen >= 3 && !strncmp(s, "\xEF\xBB\xBF", 3)) { s += 3; rawLen -= 3; }
    while (s && rawLen > 0 && (*s == ' ' || *s == '\n' || *s == '\r' || *s == '\t')) { s++; rawLen--; }
    while (s && rawLen > 0 && (s[rawLen-1] == ' ' || s[rawLen-1] == '\n' ||
                               s[rawLen-1] == '\r' || s[rawLen-1] == '\t')) rawLen--;
    int ok = s && rawLen > 2 && (s[0] == '{' || s[0] == '[') &&
             (s[rawLen-1] == '}' || s[rawLen-1] == ']') &&
             !memchr(s, 0, (size_t)rawLen);
    if (!ok) {
        free(raw);
        g_wuiCompanyJS = (char *)malloc(32);
        if (g_wuiCompanyJS) snprintf(g_wuiCompanyJS, 32, "window.__COMPANY__=null;\n");
        
        crumbLog("webui 种子 company-apps.json 未读到/不合规,__COMPANY__=null webui.company");
        return;
    }
    /* 原样 JSON 即合法 JS 表达式;仅 U+2028/U+2029 在字符串里须转义 */
    size_t cap = (size_t)rawLen * 2 + 64;
    g_wuiCompanyJS = (char *)malloc(cap);
    if (!g_wuiCompanyJS) { free(raw); return; }
    size_t o = (size_t)snprintf(g_wuiCompanyJS, cap, "window.__COMPANY__=");
    for (long i = 0; i < rawLen && o + 8 < cap; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c == 0xE2 && i + 2 < rawLen &&
            (unsigned char)s[i+1] == 0x80 &&
            ((unsigned char)s[i+2] == 0xA8 || (unsigned char)s[i+2] == 0xA9)) {
            o += (size_t)snprintf(g_wuiCompanyJS + o, cap - o, "\\u202%c",
                                  s[i+2] == (char)0xA8 ? '8' : '9');
            i += 2;
        } else g_wuiCompanyJS[o++] = (char)c;
    }
    o += (size_t)snprintf(g_wuiCompanyJS + o, cap - o, ";\n");
    
    crumbLog("webui 公司分组已注入 __COMPANY__ bytes=%ld webui.company", rawLen);
    free(raw);
}
/* 真实图标包注入:packsScan(07)后按 g_pack* 全局组 __PACKS__。
   covers=包目录(g_packPath[i])前 4 张图片 base64 data URI,
   单张 >200KB 跳过(继续找后面的图凑满 4 张);无包注入 []。
   注入后调 __onNativePacks(__PACKS__);__onNativeData 由调用方调。 */
static void wuiInjectPacks(int force) {
    /* didFinish/ready/1s补注入常在 1.5s 内连发:合并成一次真扫,
       后到者只重发回调(__PACKS__ 已在页面里);getPacks/导入后强制真扫 */
    if (!force && g_wuiPacksDone && caNow() - g_wuiPacksAt < 1.5) {
        wuiEval("window.__onNativePacks&&window.__onNativePacks(window.__PACKS__);");
        return;
    }
    g_wuiPacksAt = caNow();
    g_wuiPacksDone = 1;
    packsScan();
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap, "window.__PACKS__=[");
    int packN = g_packN;
    if (packN < 0) packN = 0;
    if (packN > MAX_PACK) packN = MAX_PACK;
    for (int i = 0; ok && i < packN; i++) {
        char en[512], head[768];
        wuiJsonEscape(en, sizeof(en), g_packName[i]);
        snprintf(head, sizeof(head),
                 "%s{\"name\":\"%s\",\"count\":%d,\"cur\":%s,"
                 "\"disabled\":%s,\"covers\":[",
                 i ? "," : "", en,
                 g_packIconN[i] < 0 ? 0 : g_packIconN[i],
                 i == g_curPack ? "true" : "false",
                 g_packDisabled[i] ? "true" : "false");
        ok = wuiBufAdd(&js, &len, &cap, head);
        int covers = 0;
        if (ok && !g_packDisabled[i] && g_packPath[i][0]) {
            id_t fm = filesDefaultManager();
            id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                                ns(g_packPath[i]), NULL) : NULL;
            unsigned long sn = list ? countOf(list) : 0;
            for (unsigned long k = 0; ok && k < sn && covers < 4; k++) {
                const char *nm = utf8(atIndex(list, k));
                if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
                char fp[MAX_PATH + 160];
                snprintf(fp, sizeof(fp), "%s/%s", g_packPath[i], nm);
                FILE *fpv = fopen(fp, "rb");
                if (!fpv) continue;
                fseek(fpv, 0, SEEK_END);
                long fsz = ftell(fpv);
                fclose(fpv);
                if (fsz <= 0 || fsz > 200 * 1024) continue;   /* >200KB 跳过 */
                id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(fp));
                if (!data || !lengthOf(data) ||
                    lengthOf(data) > 200UL * 1024UL) continue;
                if (!respondsTo(data, "base64EncodedStringWithOptions:")) continue;
                id_t b64 = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                    data, S("base64EncodedStringWithOptions:"), 0UL);
                const char *b64s = b64 ? utf8(b64) : "";
                if (!b64s[0]) continue;
                const char *mime = extIs(nm, "png") ? "image/png" :
                                   extIs(nm, "webp") ? "image/webp" : "image/jpeg";
                char pre[96];
                snprintf(pre, sizeof(pre), "%s\"data:%s;base64,",
                         covers ? "," : "", mime);
                ok = wuiBufAdd(&js, &len, &cap, pre) &&
                     wuiBufAdd(&js, &len, &cap, b64s) &&
                     wuiBufAdd(&js, &len, &cap, "\"");
                if (ok) covers++;
            }
        }
        if (ok) ok = wuiBufAdd(&js, &len, &cap, "]}");
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap,
                           "];window.__onNativePacks&&"
                           "window.__onNativePacks(window.__PACKS__);");
    if (ok && js) {
        wuiEval(js);
        crumbLog("webui 图标包注入 packs=%d cur=%d bytes=%lu webui.packs",
                 packN, g_curPack, (unsigned long)len);
    } else {
        crumbLog("webui 图标包注入失败(内存) packs=%d webui.packs", packN);
        wuiEval("window.__PACKS__=[];window.__onNativePacks&&"
                "window.__onNativePacks(window.__PACKS__);");
    }
    free(js);
}
/* 网页主题色 hex 落盘键:网页 9 色与原生色板不完全同序,
   hex 原样存回网页,原生面板用最近色索引(见 wuiTheme) */
#define WUI_THEME_HEX_KEY "ce.theme.webColor"
/* build433 白色主题(color=9)/自定义色(color=-1+custom hex)原生落盘:
   webColorIdx:0-8九色 9白色 -1自定义;customColor 存自定义 hex。
   原生色板仍只有九色,白色/自定义时 g_ceThemeColor 只取最近色供原生
   面板/图标用,网页真色以 webColor hex 为准,不把 9/-1 写进九色索引。 */
#define WUI_THEME_CUSTOM_KEY "ce.theme.customColor"
#define WUI_THEME_WEBIDX_KEY "ce.theme.webColorIdx"
static void wuiThemeHex(char *out, size_t cap) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    const char *saved = ud ? utf8(m1(ud, "objectForKey:",
                                     ns(WUI_THEME_HEX_KEY))) : "";
    if (saved && saved[0] == '#' && strlen(saved) == 7) {
        snprintf(out, cap, "%s", saved);
        return;
    }
    /* 默认白色:从未选过主题(无 hex/索引/自定义任一落盘)报白色,
       已选用户走下方已存索引,不冲掉。 */
    if (ud && !m1(ud, "objectForKey:", ns(CE_THEME_COLOR_KEY)) &&
        !m1(ud, "objectForKey:", ns(WUI_THEME_WEBIDX_KEY)) &&
        !m1(ud, "objectForKey:", ns(WUI_THEME_CUSTOM_KEY))) {
        snprintf(out, cap, "#ffffff");
        return;
    }
    int idx = ceThemeColorIdx();
    if (idx < 0 || idx >= CE_THEME_COLOR_N) idx = 0;
    const double *c = g_cePaletteSolid[idx];
    snprintf(out, cap, "#%02x%02x%02x",
             (int)(c[0] * 255.0 + 0.5), (int)(c[1] * 255.0 + 0.5),
             (int)(c[2] * 255.0 + 0.5));
}
static const char *wuiThemeModeStr(void) {
    int m = ceThemeMode();
    return m == 2 ? "dark" : (m == 1 ? "light" : "system");
}
static void wuiInjectStats(void) {
    if (!g_splash) {   /* 开屏期不抢主线程读库,报现值;退场后补注入刷新 */
        loadDbEntriesThrottled();
        pendLoadThrottled();
    }
    /* 协议对齐网页:themeColor=hex 串、themeMode=模式串、
       curPack=当前包名串(无包 null),不再发数字下标冒充包名 */
    char hex[16], ecur[512], curJson[560];
    wuiThemeHex(hex, sizeof(hex));
    char customHex[16] = "";
    int webIdx = ceThemeColorIdx();
    { id_t ud0 = m0(K("NSUserDefaults"), "standardUserDefaults");
      const char *cu = ud0 ? utf8(m1(ud0, "objectForKey:",
                                     ns(WUI_THEME_CUSTOM_KEY))) : "";
      if (cu && cu[0] == '#' && strlen(cu) == 7)
          snprintf(customHex, sizeof(customHex), "%s", cu);
      id_t wi = ud0 ? m1(ud0, "objectForKey:", ns(WUI_THEME_WEBIDX_KEY)) : NULL;
      if (wi && isKindOf(wi, "NSNumber")) webIdx = (int)mLL(wi, "intValue");
      else if (ud0 && !customHex[0] &&
               !m1(ud0, "objectForKey:", ns(CE_THEME_COLOR_KEY)))
          webIdx = 9; /* 从未选过:默认白色 */ }
    if (g_curPack >= 0 && g_curPack < g_packN &&
        g_curPack < MAX_PACK && g_packName[g_curPack][0]) {
        wuiJsonEscape(ecur, sizeof(ecur), g_packName[g_curPack]);
        snprintf(curJson, sizeof(curJson), "\"%s\"", ecur);
    } else snprintf(curJson, sizeof(curJson), "null");
    /* 当前版本只认已安装包的 Bundle 信息,网页禁止再写死 build:
       旧版 UPD_BUILD 随源码提前涨到 439,装机 435 也误报当前 439
       且把 439 当已最新版不提示更新。 */
    char eVer[128], eBuild[128];
    const char *appVer = "", *appBuild = "";
    { id_t bun = m0(K("NSBundle"), "mainBundle");
      id_t info = bun ? m0(bun, "infoDictionary") : NULL;
      if (info) {
          id_t v = m1(info, "objectForKey:",
                      ns("CFBundleShortVersionString"));
          id_t b = m1(info, "objectForKey:", ns("CFBundleVersion"));
          appVer = utf8(v);
          if (!appVer[0] && v && respondsTo(v, "description"))
              appVer = utf8(m0(v, "description"));
          appBuild = utf8(b);
          if (!appBuild[0] && b && respondsTo(b, "description"))
              appBuild = utf8(m0(b, "description"));
      } }
    wuiJsonEscape(eVer, sizeof(eVer), appVer);
    wuiJsonEscape(eBuild, sizeof(eBuild), appBuild);
    char js[1792];
    snprintf(js, sizeof(js),
             "window.__STATS__={dbN:%d,pendN:%d,iconN:%d,missN:%d,vpnN:%d,"
             "themeColor:\"%s\",themeMode:\"%s\",tab:%d,seedLoaded:%d,"
             "packCount:%d,curPack:%s,themeCustom:\"%s\","
             "themeColorIdx:%d,appVersion:\"%s\",appBuild:\"%s\"};\n",
             g_dbN < 0 ? 0 : g_dbN, g_pendN < 0 ? 0 : g_pendN,
             g_iconN < 0 ? 0 : g_iconN, g_missN < 0 ? 0 : g_missN,
             vpnNodeCount(),
             hex, wuiThemeModeStr(), g_newTab, g_wuiSeedLoaded,
             g_packN < 0 ? 0 : g_packN, curJson, customHex, webIdx,
             eVer, eBuild);
    wuiEval(js);
}
/* 包+统计一起刷新(packsScan 先行,__STATS__.packCount/curPack 才准);
   __onNativePacks 在 wuiInjectPacks 内调,这里再调 __onNativeData。 */
static void wuiRefreshPacksStats(int force) {
    wuiInjectPacks(force);
    wuiInjectStats();
    wuiEval("window.__onNativeData&&window.__onNativeData();");
}
static void wuiInjectData(int withSeed) {
    if (withSeed) { wuiBuildSeedJS(); if (g_wuiSeedJS) wuiEval(g_wuiSeedJS);
        wuiBuildCompanyJS(); if (g_wuiCompanyJS) wuiEval(g_wuiCompanyJS); }
    wuiRefreshPacksStats(0);
}
/* ---------- 层级(网页恒可见,无切页) ---------- */
static void wuiZOrder(void) {
    if (!g_rootView || !g_wuiWeb) return;
    if (m0(g_wuiWeb, "superview") == g_rootView) {
        vBool(g_wuiWeb, "setHidden:", 0);   /* 网页恒可见,谁藏了都显回 */
        /* build398:原生 dock 彻底隐藏。网页自带底栏,原生 dock 帧
           (x21,顶 h-127)比网页 Dock 高一截,曾透过网页底部露出一层
           白胶囊残影;tick 每 0.4s 重申,原生代码显回也压得住。 */
        if (g_dockBar) vBool(g_dockBar, "setHidden:", 1);
        /* dock 永不压网页(网页自带底栏):只把 web 插回 dock 正上方,
           不 bringSubviewToFront 越过已打开的原生弹窗/面板/选择器层 */
        id_t subs = m0(g_rootView, "subviews");
        unsigned long n = subs ? countOf(subs) : 0;
        long wi = -1, di = -1;
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            if (v == g_wuiWeb) wi = (long)i;
            if (v == g_dockBar) di = (long)i;
        }
        if (wi >= 0 && di > wi) {
            if (respondsTo(g_rootView, "insertSubview:aboveSubview:"))
                ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                    g_rootView, S("insertSubview:aboveSubview:"),
                    g_wuiWeb, g_dockBar);
            else
                v1(g_rootView, "bringSubviewToFront:", g_wuiWeb);
        }
    }
    /* build399 登录容器/扫码层恒盖 webui(原生面板 addSubview 本就
       在其上,这里只兜底防 tick 把 web 插回 dock 上方时越过它们) */
    if (g_wuiLoginBox && m0(g_wuiLoginBox, "superview") == g_rootView)
        v1(g_rootView, "bringSubviewToFront:", g_wuiLoginBox);
    if (g_wuiScanBox && m0(g_wuiScanBox, "superview") == g_rootView)
        v1(g_rootView, "bringSubviewToFront:", g_wuiScanBox);
    if (g_wuiMusicWebBox && m0(g_wuiMusicWebBox, "superview") == g_rootView)
        v1(g_rootView, "bringSubviewToFront:", g_wuiMusicWebBox);
    /* 抖音纯视频恒盖网页 Dock 与原生 Muse 头像:头像上报/自愈
       提层后 tick 再把抖音层提回,底部中间头像不透出 */
    if (g_wuiDyVisible && g_wuiDyBox &&
        m0(g_wuiDyBox, "superview") == g_rootView) {
        if (g_dockBar) vBool(g_dockBar, "setHidden:", 1);
        if (g_dbTitleAvatar) mD(g_dbTitleAvatar, "setAlpha:", 0.01);
        v1(g_rootView, "bringSubviewToFront:", g_wuiDyBox);
    }
    /* 开屏恒在最前:webview 不盖开屏动画与圆洞退场 */
    if (g_splash && m0(g_splash, "superview") == g_rootView)
        v1(g_rootView, "bringSubviewToFront:", g_splash);
}
/* ---------- 桥动作 ---------- */
static id_t wuiGet(id_t dict, const char *key) {
    if (!dict || !isKindOf(dict, "NSDictionary")) return NULL;
    return m1(dict, "objectForKey:", ns(key));
}
static const char *wuiGetStr(id_t dict, const char *const *keys, int n) {
    for (int i = 0; i < n; i++) {
        id_t v = wuiGet(dict, keys[i]);
        if (v && isKindOf(v, "NSString") && utf8(v)[0]) return utf8(v);
    }
    return NULL;
}
static int wuiGetInt(id_t dict, const char *const *keys, int n,
                     int def, int *found) {
    if (found) *found = 0;
    for (int i = 0; i < n; i++) {
        id_t v = wuiGet(dict, keys[i]);
        if (!v) continue;
        if (isKindOf(v, "NSNumber")) {
            if (found) *found = 1;
            return (int)mLL(v, "intValue");
        }
        if (isKindOf(v, "NSString") && utf8(v)[0] &&
            ((utf8(v)[0] >= '0' && utf8(v)[0] <= '9') || utf8(v)[0] == '-')) {
            if (found) *found = 1;   /* 纯数字串才算数,"chat" 等留给名字映射 */
            return (int)strtol(utf8(v), NULL, 10);
        }
    }
    return def;
}
/* bool 参数:NSNumber(boolValue)/字符串 true/1/on/yes;缺省 def */
static int wuiGetBool(id_t dict, const char *const *keys, int n, int def) {
    for (int i = 0; i < n; i++) {
        id_t v = wuiGet(dict, keys[i]);
        if (!v) continue;
        if (isKindOf(v, "NSNumber"))
            return mBool0(v, "boolValue") ? 1 : 0;
        if (isKindOf(v, "NSString")) {
            const char *s = utf8(v);
            if (!strcmp(s, "true") || !strcmp(s, "1") ||
                !strcmp(s, "on") || !strcmp(s, "yes")) return 1;
            if (!strcmp(s, "false") || !strcmp(s, "0") ||
                !strcmp(s, "off") || !strcmp(s, "no")) return 0;
        }
    }
    return def;
}
/* ---------- Chat 后台服务(VC 在原生 Chat 页内、网页之下保活) ---------- */
static void wuiLoadPage(void);   /* 定义在安装段,reloadWeb/重试共用 */
/* ai 参数:0..5 下标(数字/数字串)或 key 字符串(daKeyOf 顺序
   muse,doubao,deepseek,kimi,gemini,chatgpt,qianwen);缺省=当前 AI;
   给了但认不出 *valid=0,调用方如实报错不乱发。 */
static int wuiAiValue(id_t body, int *valid) {
    const char *keys[3] = { "ai", "idx", "index" };
    int found = 0;
    int v = wuiGetInt(body, keys, 3, -1, &found);
    if (found) {
        if (valid) *valid = (v >= 0 && v < 7);
        return (v >= 0 && v < 7) ? v : aiCurIdx();
    }
    const char *str = wuiGetStr(body, keys, 3);
    if (!str) { if (valid) *valid = 1; return aiCurIdx(); }
    for (int i = 0; i < 7; i++)
        if (!strcmp(str, daKeyOf(i))) { if (valid) *valid = 1; return i; }
    if (!strcmp(str, "claude")) { if (valid) *valid = 1; return 0; }
    if (!strcmp(str, "google")) { if (valid) *valid = 1; return 4; }
    if (!strcmp(str, "gpt"))    { if (valid) *valid = 1; return 5; }
    if (!strcmp(str, "tongyi") || !strcmp(str, "qwen"))
        { if (valid) *valid = 1; return 6; } /* build435 千问别名 */
    if (valid) *valid = 0;
    return aiCurIdx();
}
/* 后台切到该 AI:现成切换函数 daCoreSwitchTo(36b)同步 g_daCur+
   daSaveCur+草稿/状态隔离+daCoreMountChat 把 VC view 挂进原生
   Chat 页(网页之下);已是当前 AI 则补挂载。最后 daVCActivate
   保活抓取。museBuildLazy 先行:Chat 页懒建未建时先建好再挂。 */
static id_t wuiChatEnsureAI(int idx) {
    museBuildLazy();
    if (idx != aiCurIdx()) daCoreSwitchTo(idx);
    else daCoreMountChat();
    id_t vc = daVCEnsure(idx);
    if (vc) daVCActivate(idx);
    return vc;
}
/* build422 增量事件:正文/思考/搜索/附件/原因一次带齐,网页层
   分别增量渲染;atts 为 NULL 不带附件字段(旧附件不重推)。 */
static void wuiEmitChatEx2(int idx, const char *state, const char *text,
                          const char *think, const char *search,
                          const char *atts, const char *srcs,
                          const char *reason, int level) {
    char *js = NULL; size_t len = 0, cap = 0;
    char head[160];
    snprintf(head, sizeof(head),
             "window.__onNativeChat&&window.__onNativeChat("
             "{ai:%d,state:\"%s\",level:%d,text:\"", idx, state, level);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    const char *fields[4] = { text, think, search, reason };
    const char *names[4] = { NULL, "\",think:\"", "\",search:\"",
                             "\",reason:\"" };
    for (int i = 0; ok && i < 4; i++) {
        const char *v = fields[i] ? fields[i] : "";
        char *esc = (char *)malloc(strlen(v) * 6 + 16);
        if (!esc) { ok = 0; break; }
        wuiJsonEscape(esc, strlen(v) * 6 + 16, v);
        if (names[i]) ok = wuiBufAdd(&js, &len, &cap, names[i]);
        ok = ok && wuiBufAdd(&js, &len, &cap, esc);
        free(esc);
    }
    if (ok && atts) {
        ok = wuiBufAdd(&js, &len, &cap, "\",atts:") &&
             wuiBufAdd(&js, &len, &cap, atts);
    } else if (ok) ok = wuiBufAdd(&js, &len, &cap, "\"");
    /* build425 搜索来源随增量/定稿带齐,旧来源不重推(srcs=NULL) */
    if (ok && srcs)
        ok = wuiBufAdd(&js, &len, &cap, ",srcs:") &&
             wuiBufAdd(&js, &len, &cap, srcs);
    /* build431 回带 turnId:网页验轮次,迟到回调不落新轮气泡 */
    if (ok && idx >= 0 && idx < 7 && g_wuiChatTurnId[idx] &&
        g_wuiChatTurnId[idx][0]) {
        char et[512];
        wuiJsonEscape(et, sizeof(et), g_wuiChatTurnId[idx]);
        ok = wuiBufAdd(&js, &len, &cap, ",turnId:\"") &&
             wuiBufAdd(&js, &len, &cap, et) &&
             wuiBufAdd(&js, &len, &cap, "\"");
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "});");
    if (ok && js) wuiEval(js);
    free(js);
}
static void wuiEmitChatEx(int idx, const char *state, const char *text,
                          const char *think, const char *search,
                          const char *atts, const char *reason, int level) {
    wuiEmitChatEx2(idx, state, text, think, search, atts, NULL, reason, level);
}
static void wuiChatPollTick(void); /* build422 前置声明:发送/重试后立即推一轮 */
static void wuiEmitChat(int idx, const char *state, const char *text) {
    wuiEmitChatEx(idx, state, text, "", "", NULL, "", 0);
}
static const char *wuiChatThinkOf(id_t vc) {
    if (vc && ceSafeSel(vc, "latestAssistantThinking")) {
        const char *a = utf8(m0(vc, "latestAssistantThinking"));
        if (a) return a;
    }
    return "";
}
static const char *wuiChatSearchOf(id_t vc) {
    if (vc && ceSafeSel(vc, "latestAssistantSearchInfo")) {
        const char *a = utf8(m0(vc, "latestAssistantSearchInfo"));
        if (a) return a;
    }
    return "";
}
/* 卡住原因分类:验证码/登录失效/网络断/真卡住,网页层文案与入口
   按 reason 分(登录层入口只在前两类主推)。 */
static const char *wuiChatReason(id_t vc) {
    const char *hint = "";
    if (vc && ceSafeSel(vc, "latestBlockHint"))
        hint = utf8(m0(vc, "latestBlockHint"));
    if (hint && (strstr(hint, "验证码") || strstr(hint, "captcha") ||
                 strstr(hint, "人机")))
        return "captcha";
    if (vc && mBool0(vc, "loggedInKnown") && !mBool0(vc, "loggedIn"))
        return "login";
    if (hint && (strstr(hint, "加载失败") || strstr(hint, "空白") ||
                 strstr(hint, "进程") || strstr(hint, "网络") ||
                 strstr(hint, "恢复")))
        return "network";
    return "stuck";
}
static const char *wuiChatReasonMsg(const char *reason, const char *fallback) {
    if (!strcmp(reason, "captcha"))
        return "网页版出现验证码，点「查看登录层」手动完成后再重试";
    if (!strcmp(reason, "login"))
        return "登录已失效，点「查看登录层」重新登录后再重试";
    if (!strcmp(reason, "network"))
        return "网络异常，回复没回来，检查网络后重试";
    return fallback;
}
/* build433 长度预检等值:流式增长期长度先变,长文strcmp逐字
   比到尾才判不等;先比长度不等直接判,等长才memcmp全比 */
static int wuiStrEq433(const char *a, const char *b) {
    if (a == b) return 1;
    if (!a || !b) return 0;
    size_t la = strlen(a);
    if (la != strlen(b)) return 0;
    return !memcmp(a, b, la);
}
/* 附件JSON等价比较:忽略 URL 的 ?签名段,同一张旧图换签名
   不算新附件,防旧图因签名轮换又串到下一条。 */
static int wuiAttsEqual(const char *a, const char *b) {
    if (!a || !b) return a == b;
    while (*a && *b) {
        if (*a == '?' && *b == '?') {
            while (*a && *a != '"') a++;
            while (*b && *b != '"') b++;
            continue;
        }
        if (*a != *b) return 0;
        a++; b++;
    }
    return *a == *b;
}
/* 最新助手附件JSON(无则 "[]");返回的指针归原生对象所有,勿 free。 */
static const char *wuiChatAttsJSON(id_t vc) {
    if (vc && ceSafeSel(vc, "latestAssistantAttachmentsJSON")) {
        const char *a = utf8(m0(vc, "latestAssistantAttachmentsJSON"));
        if (a && a[0] == '[') return a;
    }
    return "[]";
}
/* build425 轮次/来源出口:VC 无此法回 -1/"[]",旧包不误判 */
static long wuiChatTurnOf(id_t vc) {
    if (vc && ceSafeSel(vc, "assistantTurnCount425"))
        return (long)mLL(vc, "assistantTurnCount425");
    return -1;
}
static const char *wuiChatSrcsJSON(id_t vc) {
    if (vc && ceSafeSel(vc, "latestAssistantSourcesJSON425")) {
        const char *a = utf8(m0(vc, "latestAssistantSourcesJSON425"));
        if (a && a[0] == '[') return a;
    }
    return "[]";
}
/* build415:回复附件(豆包图片/视频等)随 streaming/done 一并回填,
   此前只推文本,网页层看不到附件。atts 为原生 JSON 数组字符串。
   与发送前基线相同的附件是上一轮旧图,不许串到本轮回复里
   (2026-12-31 日志:生图后「你好」和下一条都挂同一张树图)。 */
static void wuiEmitChatAtts(int idx, const char *state, const char *text, id_t vc) {
    const char *atts = wuiChatAttsJSON(vc);
    int attNew = strcmp(atts, "[]") &&
        !(g_wuiChatBaseAtts[idx] && wuiAttsEqual(atts, g_wuiChatBaseAtts[idx]));
    const char *think = wuiChatThinkOf(vc);
    if (g_wuiChatBaseThink[idx] && !strcmp(think, g_wuiChatBaseThink[idx]))
        think = ""; /* 上一轮旧思考不串本轮 */
    const char *search = wuiChatSearchOf(vc);
    if (g_wuiChatBaseSearch[idx] && !strcmp(search, g_wuiChatBaseSearch[idx]))
        search = "";
    const char *srcs = wuiChatSrcsJSON(vc);
    int srcNew = strlen(srcs) > 2 &&
        !(g_wuiChatBaseSrc[idx] && !strcmp(srcs, g_wuiChatBaseSrc[idx]));
    wuiEmitChatEx2(idx, state, text, think, search, attNew ? atts : NULL,
                   srcNew ? srcs : NULL, "", 0);
}
static void wuiChatClearPoll(int idx) {
    g_wuiChatOn[idx] = 0;
    g_wuiChatStopped[idx] = 0;
    g_wuiChatSawGen[idx] = 0;
    g_wuiChatGenOffAt[idx] = 0;
    g_wuiChatStableAt[idx] = 0;
    g_wuiChatLastInc[idx] = 0;
    g_wuiChatRescrapeAt[idx] = 0;
    g_wuiChatGenOnAt[idx] = 0;
    g_wuiChatProbeUntil[idx] = 0;
    g_wuiChatStalled[idx] = 0;
    g_wuiChatAutoRetry431[idx] = 0;
    g_wuiChatGraceRetry431[idx] = 0;
    g_wuiChatAttExpect[idx] = 0;
    g_wuiChatParked[idx] = 0;
    free(g_wuiChatBase[idx]); g_wuiChatBase[idx] = NULL;
    free(g_wuiChatBaseAtts[idx]); g_wuiChatBaseAtts[idx] = NULL;
    free(g_wuiChatSent[idx]); g_wuiChatSent[idx] = NULL;
    free(g_wuiChatLast[idx]); g_wuiChatLast[idx] = NULL;
    free(g_wuiChatLastAtts[idx]); g_wuiChatLastAtts[idx] = NULL;
    free(g_wuiChatBaseThink[idx]); g_wuiChatBaseThink[idx] = NULL;
    free(g_wuiChatBaseSearch[idx]); g_wuiChatBaseSearch[idx] = NULL;
    free(g_wuiChatLastThink[idx]); g_wuiChatLastThink[idx] = NULL;
    free(g_wuiChatLastSearch[idx]); g_wuiChatLastSearch[idx] = NULL;
    free(g_wuiChatTurnId[idx]); g_wuiChatTurnId[idx] = NULL;
    g_wuiChatBaseTurn[idx] = -1;
    free(g_wuiChatBaseSrc[idx]); g_wuiChatBaseSrc[idx] = NULL;
    free(g_wuiChatLastSrc[idx]); g_wuiChatLastSrc[idx] = NULL;
    g_wuiChatTurnSeen433[idx] = 0;
    g_wuiChatLastProg433[idx] = 0;
    g_wuiChatThinkAt433[idx] = 0;
    free(g_wuiChatAttsCache433[idx]); g_wuiChatAttsCache433[idx] = NULL;
    g_wuiChatAttsAt433[idx] = 0;
    free(g_wuiChatSrcsCache433[idx]); g_wuiChatSrcsCache433[idx] = NULL;
    g_wuiChatSrcsAt433[idx] = 0;
}
/* build422 error/timeout 后保留基线与已推内容:chatRetry 先查证据
   续等,不拿旧回复冒充也不重复发送。新发送/切换/新建才 Clear。 */
static void wuiChatParkPoll(int idx) {
    g_wuiChatOn[idx] = 0;
    g_wuiChatStopped[idx] = 0;
    g_wuiChatProbeUntil[idx] = 0;
    g_wuiChatParked[idx] = 1;
}
static int wuiChatAnyOn(void) {
    for (int i = 0; i < 7; i++) if (g_wuiChatOn[i]) return 1;
    return 0;
}
/* 本轮是否疑似生图/视频:附件宽限与 60s 看门狗只对它放宽,
   纯文本回复无附件迹象快速收尾,不再干等满宽限。 */
static int wuiChatMediaExpect(const char *text) {
    if (!text || !text[0]) return 0;
    static const char *words[] = { "海报", "生图", "生成图", "画一",
        "画个", "画张", "图片", "壁纸", "头像", "表情包", "视频",
        "动画", "poster", "image", "video", "draw", NULL };
    for (int i = 0; words[i]; i++)
        if (strstr(text, words[i])) return 1;
    return 0;
}
/* ---------- 附件托盘(build399) ---------- */
/* 托盘签名:n + 逐个 name;tick 比对变化才注入,同数换件也检出 */
static void wuiTraySig(char *out, size_t cap) {
    int n = g_dbTrayN;
    if (n < 0) n = 0;
    if (n > DB_TRAY_MAX) n = DB_TRAY_MAX;
    size_t o = (size_t)snprintf(out, cap, "%d", n);
    for (int i = 0; i < n && o + 2 < cap; i++)
        o += (size_t)snprintf(out + o, cap - o, "|%s", g_dbTrayItems[i].name);
}
/* build427 已发附件显示:托盘副本在 Documents/exports/muse-ref/tray,
   网页层 loadFileURL 只给 bundle 读权限,file:// 直引被沙箱挡,
   用户气泡只剩文件名 chip、历史回填附件被 attSafe 滤掉。
   现走 idmedia://local/<编码绝对路径> 自定义 scheme:只放行
   exports 子树(realpath 防穿越),支持 Range(视频 seek/首帧),
   点开走网页统一媒体控件预览,不跳系统浏览器;六家共用。 */
extern char *realpath(const char *, char *);
static void wuiIdMediaURL(const char *path, char *out, size_t cap) {
    size_t o = (size_t)snprintf(out, cap, "idmedia://local");
    for (const unsigned char *q = (const unsigned char *)(path ? path : "");
         *q && o + 4 < cap; q++) {
        unsigned char c = *q;
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') || c == '/' || c == '.' || c == '-' ||
            c == '_' || c == '~')
            out[o++] = (char)c;
        else o += (size_t)snprintf(out + o, cap - o, "%%%02X", c);
    }
    out[o < cap ? o : cap - 1] = 0;
}
static int wuiIdMediaPath(const char *url, char *out, size_t cap) {
    const char *pre = "idmedia://local";
    if (!url || strncmp(url, pre, strlen(pre))) return 0;
    const char *enc = url + strlen(pre);
    char dec[MAX_PATH]; size_t o = 0;
    for (size_t i = 0; enc[i] && o + 1 < sizeof(dec); i++) {
        if (enc[i] == '%' && enc[i + 1] && enc[i + 2]) {
            unsigned v = 0;
            if (sscanf(enc + i + 1, "%2x", &v) == 1) {
                dec[o++] = (char)v; i += 2; continue;
            }
        }
        dec[o++] = enc[i];
    }
    dec[o] = 0;
    char real[MAX_PATH];
    if (!realpath(dec, real)) return 0;
    if (!strstr(real, "/Documents/exports/")) return 0;
    snprintf(out, cap, "%s", real);
    return 1;
}
static void wuiOnIdMediaStart(id_t self, SEL_T cmd, id_t web, id_t task) {
    (void)self; (void)cmd; (void)web;
    id_t req = task ? m0(task, "request") : NULL;
    id_t urlObj = req ? m0(req, "URL") : NULL;
    const char *url = urlObj ? utf8(m0(urlObj, "absoluteString")) : NULL;
    char path[MAX_PATH];
    long long fsz = 0;
    int ok = url && wuiIdMediaPath(url, path, sizeof(path)) &&
             (fsz = dbFileSize(path)) > 0;
    if (!ok) {
        id_t err = ((id_t (*)(id_t, SEL_T, id_t, long, id_t))objc_msgSend)(
            K("NSError"), S("errorWithDomain:code:userInfo:"),
            ns("idmedia"), 404L, NULL);
        if (err) v1(task, "didFailWithError:", err);
        return;
    }
    long long start = 0, end = fsz - 1;
    int ranged = 0;
    id_t headers = req && respondsTo(req, "allHTTPHeaderFields")
        ? m0(req, "allHTTPHeaderFields") : NULL;
    const char *range = headers
        ? utf8(m1(headers, "objectForKey:", ns("Range"))) : NULL;
    if (range && !strncmp(range, "bytes=", 6)) {
        long long a = -1, b = -1;
        if (sscanf(range + 6, "%lld-%lld", &a, &b) >= 1 && a >= 0) {
            start = a; ranged = 1;
            if (b >= a && b < fsz) end = b;
        } else if (sscanf(range + 6, "-%lld", &b) == 1 && b > 0) {
            start = fsz > b ? fsz - b : 0; ranged = 1;
        }
    }
    if (start >= fsz) { start = 0; end = fsz - 1; ranged = 0; }
    long long want = end - start + 1;
    id_t fh = m1(K("NSFileHandle"), "fileHandleForReadingAtPath:", ns(path));
    id_t data = NULL;
    if (fh) {
        ((void (*)(id_t, SEL_T, unsigned long long))objc_msgSend)(
            fh, S("seekToFileOffset:"), (unsigned long long)start);
        data = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            fh, S("readDataOfLength:"), (unsigned long)want);
        v0(fh, "closeFile");
    }
    if (!data) {
        id_t err = ((id_t (*)(id_t, SEL_T, id_t, long, id_t))objc_msgSend)(
            K("NSError"), S("errorWithDomain:code:userInfo:"),
            ns("idmedia"), 500L, NULL);
        if (err) v1(task, "didFailWithError:", err);
        return;
    }
    id_t hd = m0(K("NSMutableDictionary"), "dictionary");
    m2(hd, "setObject:forKey:", ns(dbMime300(path)), ns("Content-Type"));
    char cl[64]; snprintf(cl, sizeof(cl), "%lld", (long long)lengthOf(data));
    m2(hd, "setObject:forKey:", ns(cl), ns("Content-Length"));
    m2(hd, "setObject:forKey:", ns("bytes"), ns("Accept-Ranges"));
    if (ranged) {
        char cr[96];
        snprintf(cr, sizeof(cr), "bytes %lld-%lld/%lld", start, end, fsz);
        m2(hd, "setObject:forKey:", ns(cr), ns("Content-Range"));
    }
    id_t resp = m0(K("NSHTTPURLResponse"), "alloc");
    resp = resp ? ((id_t (*)(id_t, SEL_T, id_t, long, id_t, id_t))objc_msgSend)(
        resp, S("initWithURL:statusCode:HTTPVersion:headerFields:"),
        urlObj, ranged ? 206L : 200L, ns("HTTP/1.1"), hd) : NULL;
    if (resp) {
        v1(task, "didReceiveResponse:", resp);
        v0(resp, "release");
    }
    v1(task, "didReceiveData:", data);
    v0(task, "didFinish");
}
static void wuiOnIdMediaStop(id_t self, SEL_T cmd, id_t web, id_t task) {
    (void)self; (void)cmd; (void)web; (void)task; /* 同步回完,无在途 */
}
static void wuiEmitTray(void) {
    int n = g_dbTrayN;
    if (n < 0) n = 0;
    if (n > DB_TRAY_MAX) n = DB_TRAY_MAX;
    char *js = NULL; size_t len = 0, cap = 0;
    char head[96];
    snprintf(head, sizeof(head),
             "window.__onNativeTray&&window.__onNativeTray({n:%d,names:[", n);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < n; i++) {
        char en[1024];
        wuiJsonEscape(en, sizeof(en), g_dbTrayItems[i].name);
        ok = wuiBufAdd(&js, &len, &cap, i ? ",\"" : "\"") &&
             wuiBufAdd(&js, &len, &cap, en) &&
             wuiBufAdd(&js, &len, &cap, "\"");
    }
    /* build427 items 带 kind+idmedia 地址,发送气泡直接渲染缩略图 */
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "],items:[");
    for (int i = 0; ok && i < n; i++) {
        char en[1024], mu[MAX_PATH * 3 + 32], item[MAX_PATH * 3 + 1280];
        wuiJsonEscape(en, sizeof(en), g_dbTrayItems[i].name);
        wuiIdMediaURL(g_dbTrayItems[i].path, mu, sizeof(mu));
        const char *mime = dbMime300(g_dbTrayItems[i].name);
        const char *kind = !strncmp(mime, "image/", 6) ? "image" :
                           !strncmp(mime, "video/", 6) ? "video" :
                           !strncmp(mime, "audio/", 6) ? "audio" : "file";
        snprintf(item, sizeof(item),
                 "%s{kind:\"%s\",name:\"%s\",url:\"%s\"}",
                 i ? "," : "", kind, en, mu);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
    wuiTraySig(g_wuiTraySig, sizeof(g_wuiTraySig));
    g_wuiTraySigInit = 1;
}
static void wuiTrayClearInternal(void) {
    g_dbTrayN = 0;
    g_dbTrayFailed = 0;
    dbTrayRefresh();       /* 原生托盘条同步(网页之下,防回原生残留) */
    dbSendBtnRefresh();
}
/* build431 托盘保留/恢复:发送清托盘前留副本(文件是托盘自有
   副本 muse-ref/tray,清托盘不删文件);重试时托盘为空且
   turnId 对得上(或网页没带 turnId)才恢复,防串轮附件。 */
static void wuiTrayRetain431(int idx, const char *turnId) {
    if (idx < 0 || idx >= 7) return;
    int n = g_dbTrayN;
    if (n < 0) n = 0;
    if (n > DB_TRAY_MAX) n = DB_TRAY_MAX;
    for (int i = 0; i < n; i++) g_wuiTrayRetain[idx][i] = g_dbTrayItems[i];
    g_wuiTrayRetainN[idx] = n;
    free(g_wuiTrayRetainTurn[idx]);
    g_wuiTrayRetainTurn[idx] = wuiDup(turnId ? turnId : "");
}
static int wuiTrayRestore431(int idx, const char *turnId) {
    if (idx < 0 || idx >= 7 || g_dbTrayN > 0) return 0;
    int n = g_wuiTrayRetainN[idx];
    if (n <= 0) return 0;
    if (turnId && turnId[0] && g_wuiTrayRetainTurn[idx] &&
        g_wuiTrayRetainTurn[idx][0] &&
        strcmp(turnId, g_wuiTrayRetainTurn[idx])) return 0;
    if (n > DB_TRAY_MAX) n = DB_TRAY_MAX;
    for (int i = 0; i < n; i++) g_dbTrayItems[i] = g_wuiTrayRetain[idx][i];
    g_dbTrayN = n;
    g_dbTrayFailed = 0;
    dbTrayRefresh();
    crumbLog("webui build431 重试恢复托盘 ai=%s n=%d turn=%s webui.chat",
             daKeyOf(idx), n, turnId ? turnId : "-");
    return n;
}
/* build431 preserveText/isIdList 标记转发 VC:聊天文本 preserve,
   真清单 allow;托盘 txt 附件按 isIdList431 逐件标记其全文。 */
static void wuiMarkText431(id_t vc, const char *text, int isIdList) {
    if (!vc || !text || !text[0]) return;
    const char *sel = isIdList ? "hostAllowIdListText431:"
                               : "hostPreserveText431:";
    if (ceSafeSel(vc, sel)) v1(vc, sel, ns(text));
}
static void wuiMarkTray431(id_t vc) {
    for (int i = 0; i < g_dbTrayN && i < DB_TRAY_MAX; i++) {
        DbTrayItem *it = &g_dbTrayItems[i];
        const char *dot = strrchr(it->name, '.');
        if (!dot || (strcmp(dot, ".txt") && strcmp(dot, ".md"))) continue;
        FILE *fp = fopen(it->path, "rb");
        if (!fp) continue;
        char *buf = (char *)malloc(2UL * 1024 * 1024 + 1);
        if (!buf) { fclose(fp); continue; }
        size_t rd = fread(buf, 1, 2UL * 1024 * 1024, fp);
        fclose(fp);
        buf[rd] = 0;
        if (rd) wuiMarkText431(vc, buf, it->isIdList431);
        free(buf);
    }
}
static void wuiChatSend(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *tk[4] = { "text", "msg", "message", "content" };
    const char *text = wuiGetStr(body, tk, 4);
    if (!valid) {
        crumbLog("webui chatSend ai 参数认不出 webui.chat");
        wuiToast("AI 参数不对,没有发送");
        return;
    }
    /* build399 useTray:1 托盘附件随发,text 可空(附件-only);
       编码失败 emit error 且不清托盘,成功才清+回 __onNativeTray */
    const char *uk[2] = { "useTray", "withTray" };
    int useTray = wuiGetBool(body, uk, 2, 0);
    /* build431 turnId/preserveText/isIdList */
    const char *turnKeys[3] = { "turnId", "turn", "requestId" };
    const char *turnId = wuiGetStr(body, turnKeys, 3);
    const char *pk[1] = { "preserveText" };
    const char *ik[1] = { "isIdList" };
    int preserveText = wuiGetBool(body, pk, 1, 0);
    int isIdList = wuiGetBool(body, ik, 1, 0);
    /* 重试重发 useTray 但托盘已清:恢复保留副本重挂附件 */
    if (useTray && g_dbTrayN <= 0 && wuiTrayRestore431(idx, turnId))
        wuiEmitTray();
    int trayN = useTray ? g_dbTrayN : 0;
    if ((!text || !text[0]) && trayN <= 0) {
        wuiToast(useTray ? "托盘是空的,也没有文字,没有发送"
                         : "消息是空的,没有发送");
        return;
    }
    char *copy = wuiDup(text ? text : "");   /* 切 AI 过程不依赖 body 存活 */
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc || !copy) {
        free(copy);
        crumbLog("webui chatSend AI 核心没起来 ai=%d webui.chat", idx);
        wuiEmitChat(idx, "error", "AI 核心没起来,没有发送");
        return;
    }
    id_t files = NULL;
    if (trayN > 0) {
        const char *err = NULL;
        files = dbTrayFiles300(&err);   /* 36b:name/mime/b64/path 数组 */
        if (!files) {
            crumbLog("webui chatSend 托盘编码失败 %s webui.chat",
                     err ? err : "?");
            wuiEmitChat(idx, "error",
                        err ? err : "附件没准备好,没有发送");
            free(copy);
            return;   /* 不清托盘,用户可删件/重试 */
        }
    }
    wuiChatClearPoll(idx);
    g_wuiChatTurnId[idx] = wuiDup(turnId ? turnId : "");
    /* build431 标记:preserveText 或非清单聊天文本永不折叠;
       isIdList=1 且未 preserve 才按真清单。托盘逐件同理。 */
    wuiMarkText431(vc, copy, isIdList && !preserveText);
    if (trayN > 0) wuiMarkTray431(vc);
    /* 基线=发送前最新助手文本+附件:旧回复/旧图不许冒充本轮;
       发出文本留底:刮取偶把用户原话分块成助手消息(日志实锤),
       与原话相同的「回复」不认,等真回复。 */
    g_wuiChatBase[idx] = wuiDup(utf8(m0(vc, "latestAssistantText")));
    g_wuiChatBaseAtts[idx] = wuiDup(wuiChatAttsJSON(vc));
    g_wuiChatSent[idx] = wuiDup(copy);
    g_wuiChatLast[idx] = wuiDup("");
    g_wuiChatLastAtts[idx] = wuiDup("[]");
    g_wuiChatBaseThink[idx] = wuiDup(wuiChatThinkOf(vc));
    g_wuiChatBaseSearch[idx] = wuiDup(wuiChatSearchOf(vc));
    g_wuiChatLastThink[idx] = wuiDup("");
    g_wuiChatLastSearch[idx] = wuiDup("");
    g_wuiChatBaseTurn[idx] = wuiChatTurnOf(vc);
    g_wuiChatBaseSrc[idx] = wuiDup(wuiChatSrcsJSON(vc));
    g_wuiChatLastSrc[idx] = wuiDup("[]");
    g_wuiChatAttExpect[idx] = wuiChatMediaExpect(copy) || trayN > 0;
    g_wuiChatStart[idx] = caNow();
    g_wuiChatLastInc[idx] = g_wuiChatStart[idx];
    g_wuiChatLastProg433[idx] = g_wuiChatStart[idx]; /* build433 */
    g_wuiChatOn[idx] = 1;
    wuiEmitChat(idx, "thinking", "");
    if (files) m2(vc, "hostSendText:files:", ns(copy), files);
    else v1(vc, "hostSendText:", ns(copy));
    dbSendSoundArm435(idx);   /* build435 发送音:生成态确认成功才响 */
    crumbLog("webui chatSend ai=%s len=%lu tray=%d attExpect=%d webui.chat",
             daKeyOf(idx), (unsigned long)strlen(copy), trayN,
             g_wuiChatAttExpect[idx]);
    free(copy);
    wuiChatPollTick(); /* build422 首轮立即查,首字不等下个 tick */
    if (trayN > 0) {
        wuiTrayRetain431(idx, turnId); /* build431 清前留副本供重试 */
        wuiTrayClearInternal();
        wuiEmitTray();   /* {n:0,names:[]} */
    }
}
static void wuiChatStop(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    id_t vc = valid ? g_daVC[idx] : NULL;   /* 没建过的 AI 无可停,不为停而切 */
    if (vc) v0(vc, "hostStop");
    crumbLog("webui chatStop ai=%d vc=%d webui.chat", idx, vc ? 1 : 0);
    /* 网页 stopChat 已本地定稿;原生不再补发 done——迟到空 done
       曾杀掉紧接着的新一轮,造成没点停止却像已停止。直接清轮询。 */
    if (valid) wuiChatClearPoll(idx);
}
/* build422 幂等重试:进行中只重刮续等;已 park 先查 DA 待发证据
   (已发送/在途/失败重发由 hostRetryPending 定),证据不明先探针
   重刮 2.5s,确无生成/回复才回 retryResend 让网页层真重发,
   原消息不重复发送。 */
static void wuiChatRetry(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    /* build431 重试带 turnId/useTray/preserveText:回带同轮,
       附件保留副本在 retryResend 时恢复(见 poll),不在此
       提前恢复防 hostRetryPending 已重发又重复挂托盘。 */
    const char *turnKeys[3] = { "turnId", "turn", "requestId" };
    const char *turnId = wuiGetStr(body, turnKeys, 3);
    if (turnId && turnId[0]) {
        free(g_wuiChatTurnId[idx]);
        g_wuiChatTurnId[idx] = wuiDup(turnId);
    }
    id_t vc = g_daVC[idx] ? g_daVC[idx] : wuiChatEnsureAI(idx);
    if (!vc) {
        wuiEmitChat(idx, "error", "AI 核心没起来,没有发送");
        return;
    }
    double now = caNow();
    if (g_wuiChatOn[idx]) {
        if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
        g_wuiChatRescrapeAt[idx] = now;
        g_wuiChatStalled[idx] = 0;
        /* 给重刮 8s 出结果再重新报卡住,不点完立刻又弹 */
        if (now - g_wuiChatLastInc[idx] > 12.0)
            g_wuiChatLastInc[idx] = now - 12.0;
        crumbLog("webui chatRetry 进行中重刮 ai=%s webui.chat", daKeyOf(idx));
        wuiChatPollTick();
        return;
    }
    long code = 0;
    if (ceSafeSel(vc, "hostRetryPending"))
        code = (long)mLL(vc, "hostRetryPending");
    if (!g_wuiChatParked[idx]) {
        /* 无 park 基线(页面重载后点旧重试):以当前快照为基线探针,
           后台真在生成就续等,否则才允许重发 */
        wuiChatClearPoll(idx);
        g_wuiChatBase[idx] = wuiDup(utf8(m0(vc, "latestAssistantText")));
        g_wuiChatBaseAtts[idx] = wuiDup(wuiChatAttsJSON(vc));
        g_wuiChatBaseThink[idx] = wuiDup(wuiChatThinkOf(vc));
        g_wuiChatBaseSearch[idx] = wuiDup(wuiChatSearchOf(vc));
        g_wuiChatLast[idx] = wuiDup("");
        g_wuiChatLastAtts[idx] = wuiDup("[]");
        g_wuiChatLastThink[idx] = wuiDup("");
        g_wuiChatLastSearch[idx] = wuiDup("");
        g_wuiChatBaseTurn[idx] = wuiChatTurnOf(vc);
        g_wuiChatBaseSrc[idx] = wuiDup(wuiChatSrcsJSON(vc));
        g_wuiChatLastSrc[idx] = wuiDup("[]");
        const char *tk[2] = { "text", "msg" };
        const char *t = wuiGetStr(body, tk, 2);
        g_wuiChatSent[idx] = wuiDup(t ? t : "");
        g_wuiChatAttExpect[idx] = wuiChatMediaExpect(t);
        g_wuiChatParked[idx] = 1;
    }
    g_wuiChatOn[idx] = 1;
    g_wuiChatParked[idx] = 0;
    g_wuiChatStart[idx] = now;
    g_wuiChatLastInc[idx] = now;
    g_wuiChatLastProg433[idx] = now; /* build433 */
    g_wuiChatGenOffAt[idx] = 0;
    g_wuiChatStalled[idx] = 0;
    g_wuiChatProbeUntil[idx] = code > 0 ? 0 : now + 2.5;
    if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
    wuiEmitChat(idx, "thinking", "");
    crumbLog("webui chatRetry ai=%s code=%ld probe=%d webui.chat",
             daKeyOf(idx), code, code > 0 ? 0 : 1);
    wuiChatPollTick();
}
/* 历史列表注入:DAConversation 字段 convId/title/active(DAModels.h),
   对外口径 cid;字典形态也认。空/未建注入 []。 */
static void wuiChatHistoryInject(int idx) {
    if (idx < 0 || idx >= 7) return; /* build422 */
    id_t vc = g_daVC[idx];
    id_t list = vc ? m0(vc, "conversations") : NULL;
    unsigned long n = (list && isKindOf(list, "NSArray")) ? countOf(list) : 0;
    if (n > 200) n = 200;
    char *js = NULL; size_t len = 0, cap = 0;
    char head[128];
    snprintf(head, sizeof(head),
             "window.__onNativeChatHistory&&window.__onNativeChatHistory("
             "{ai:%d,list:[", idx);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    int emitted = 0;
    for (unsigned long i = 0; ok && i < n; i++) {
        id_t e = atIndex(list, i);
        if (!e) continue;
        const char *cid = "", *title = "", *group = "";
        int active = 0;
        if (isKindOf(e, "NSDictionary")) {
            const char *ck[3] = { "cid", "convId", "id" };
            const char *tk[2] = { "title", "name" };
            const char *gk[1] = { "group" };
            const char *c = wuiGetStr(e, ck, 3);
            const char *t = wuiGetStr(e, tk, 2);
            const char *g = wuiGetStr(e, gk, 1);
            if (c) cid = c;
            if (t) title = t;
            if (g) group = g;
        } else {
            if (respondsTo(e, "convId")) cid = utf8(m0(e, "convId"));
            else if (respondsTo(e, "cid")) cid = utf8(m0(e, "cid"));
            if (respondsTo(e, "title")) title = utf8(m0(e, "title"));
            if (respondsTo(e, "group")) group = utf8(m0(e, "group"));
            if (respondsTo(e, "active")) active = mBool0(e, "active") ? 1 : 0;
        }
        char *ec = (char *)malloc(strlen(cid) * 6 + 16);
        char *et = (char *)malloc(strlen(title) * 6 + 16);
        char *eg = (char *)malloc(strlen(group) * 6 + 16);
        if (!ec || !et || !eg) { free(ec); free(et); free(eg); ok = 0; break; }
        wuiJsonEscape(ec, strlen(cid) * 6 + 16, cid);
        wuiJsonEscape(et, strlen(title) * 6 + 16, title);
        wuiJsonEscape(eg, strlen(group) * 6 + 16, group);
        ok = wuiBufAdd(&js, &len, &cap, emitted ? ",{\"cid\":\"" : "{\"cid\":\"") &&
             wuiBufAdd(&js, &len, &cap, ec) &&
             wuiBufAdd(&js, &len, &cap, "\",\"title\":\"") &&
             wuiBufAdd(&js, &len, &cap, et) &&
             wuiBufAdd(&js, &len, &cap, "\",\"group\":\"") &&
             wuiBufAdd(&js, &len, &cap, eg) &&
             wuiBufAdd(&js, &len, &cap, active ? "\",\"active\":true}"
                                               : "\",\"active\":false}");
        free(ec); free(et); free(eg);
        if (ok) emitted++;
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    else {
        char fb[160];
        snprintf(fb, sizeof(fb),
                 "window.__onNativeChatHistory&&"
                 "window.__onNativeChatHistory({ai:%d,list:[]});", idx);
        wuiEval(fb);
    }
    free(js);
    crumbLog("webui chatHistory ai=%s n=%d webui.chat", daKeyOf(idx), emitted);
}
/* 刷新是异步刮取:先发当前列表,1.6s 后补发一次拿刷新结果 */
static void wuiChatHistoryLater(int idx, double delay) {
    if (!g_wuiBridge || !respondsTo(g_wuiBridge, "wuiChatHistoryLater:"))
        return;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_wuiBridge, S("performSelector:withObject:afterDelay:"),
        S("wuiChatHistoryLater:"),
        mLong(K("NSNumber"), "numberWithInt:", idx), delay);
}
static void wuiChatHistory(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);
    wuiChatHistoryInject(idx);
    if (vc) v0(vc, "hostRefreshLeft");   /* activate+refreshConversations */
    wuiChatHistoryLater(idx, 1.6);
}
/* 历史消息回填:切对话后刮取是异步的,0.8/2.2/4.5s 各推一次,
   网页层按内容去重,只认当前 AI 且无进行中会话时替换 */
static void wuiChatMessagesInject(int idx) {
    if (idx < 0 || idx >= 7) return; /* build422 */
    id_t vc = g_daVC[idx];
    const char *list = "[]";
    if (vc && ceSafeSel(vc, "messagesJSON")) {
        const char *a = utf8(m0(vc, "messagesJSON"));
        if (a && a[0] == '[') list = a;
    }
    size_t cap = strlen(list) + 160;
    char *js = (char *)malloc(cap);
    if (!js) return;
    snprintf(js, cap,
             "window.__onNativeChatMessages&&"
             "window.__onNativeChatMessages({ai:%d,list:%s});", idx, list);
    wuiEval(js);
    free(js);
}
static void wuiChatMessagesLater(int idx, double delay) {
    if (!g_wuiBridge || !respondsTo(g_wuiBridge, "wuiChatMessagesLater:"))
        return;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_wuiBridge, S("performSelector:withObject:afterDelay:"),
        S("wuiChatMessagesLater:"),
        mLong(K("NSNumber"), "numberWithInt:", idx), delay);
}
static void wuiChatSwitch(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *ck[4] = { "cid", "convId", "id", "conversationId" };
    const char *cid = wuiGetStr(body, ck, 4);
    if (!valid || !cid || !cid[0]) { wuiToast("对话参数不对,没有切换"); return; }
    char *copy = wuiDup(cid);
    id_t vc = wuiChatEnsureAI(idx);
    if (vc && copy) {
        wuiChatClearPoll(idx);   /* 旧会话的等待作废,不假发 done */
        v1(vc, "hostSwitchConversation:", ns(copy));
        crumbLog("webui chatSwitch ai=%s cid=%s webui.chat", daKeyOf(idx), copy);
        wuiChatHistoryLater(idx, 1.2);
        wuiChatMessagesLater(idx, 0.8);
        wuiChatMessagesLater(idx, 2.2);
        wuiChatMessagesLater(idx, 4.5);
    }
    free(copy);
}
/* 清除/新建确认:回推空列表+gen,网页层只认当前代次清屏,
   守卫期内迟推旧表被丢弃防复活 */
static void wuiChatClearedInject(int idx, int gen) {
    char js[192];
    snprintf(js, sizeof(js),
             "window.__onNativeChatMessages&&"
             "window.__onNativeChatMessages({ai:%d,list:[],"
             "cleared:1,gen:%d});", idx, gen);
    wuiEval(js);
}
/* build415 历史对话删除/清除:单删 hostDeleteConversation,全清逐个删 */
static void wuiChatDelete(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) return;
    const char *ck[4] = { "cid", "convId", "id", "conversationId" };
    const char *cid = wuiGetStr(body, ck, 4);
    id_t cids = wuiGet(body, "cids");
    int n = 0;
    if (cid && cid[0]) {
        char *copy = wuiDup(cid);
        if (copy) { v1(vc, "hostDeleteConversation:", ns(copy)); free(copy); n++; }
    }
    if (cids && isKindOf(cids, "NSArray")) {
        unsigned long total = countOf(cids);
        if (total > 200) total = 200;
        for (unsigned long i = 0; i < total; i++) {
            const char *c = utf8(atIndex(cids, i));
            if (c && c[0]) { v1(vc, "hostDeleteConversation:", ns(c)); n++; }
        }
    }
    crumbLog("webui chatDelete ai=%s n=%d webui.chat", daKeyOf(idx), n);
    const char *gk[1] = { "gen" };
    int gen = wuiGetInt(body, gk, 1, 0, NULL);
    const char *cck[1] = { "clearCurrent" };
    int clearCur = wuiGetBool(body, cck, 1, 0);
    if (clearCur) {
        /* 清当前/全清:网页层已同步清屏并在真空后 toast,
           原生只回推空列表确认,不重复弹假成功 */
        wuiChatClearPoll(idx);
        wuiChatClearedInject(idx, gen);
        wuiChatMessagesLater(idx, 1.4); /* 删当前自动新建后补推空表 */
    } else if (n) wuiToast(n > 1 ? "历史对话已清除" : "对话已删除");
    wuiChatHistoryLater(idx, 1.2);
}
static void wuiChatNew(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);
    if (vc) {
        wuiChatClearPoll(idx);
        v0(vc, "hostNewConversation"); /* 模型已同步清 */
        const char *gk[1] = { "gen" };
        int gen = wuiGetInt(body, gk, 1, 0, NULL);
        wuiChatClearedInject(idx, gen); /* 回推空列表确认 */
        crumbLog("webui chatNew ai=%s gen=%d webui.chat",
                 daKeyOf(idx), gen);
        wuiChatHistoryLater(idx, 1.2);
        wuiChatMessagesLater(idx, 1.4);
    }
}
/* build422 回复轮询(生成期 tick 150ms):思考/正文/附件/搜索任一
   增量立即推,不等 done/稳定性门整段推出;done 只收尾定稿。
   收尾标准:gen 转 NO 且有新正文/附件立即 done;没见过 gen 的新
   回复稳定门 0.6s(流式已上屏,只防半截定稿);同文宽限 1.2s;
   空正文附件宽限仅生图迹象等 12s,无迹象 2.5s 快速报;思考完
   正文没刮到等 6s。看门狗:8s 无增量重刮,20s stalled 出入口,
   60s 无增量定稿保留已生成(生图生成中放宽至 180s 总 cap)。
   登录失效 6s 明示,验证码/网络按 DA 阻断原因分类。 */
static void wuiChatPollTick(void) {
    double now = caNow();
    for (int idx = 0; idx < 7; idx++) {
        if (!g_wuiChatOn[idx]) continue;
        id_t vc = g_daVC[idx];
        if (!vc) {
            wuiEmitChat(idx, "error", "AI 核心不见了");
            wuiChatParkPoll(idx);
            continue;
        }
        double elapsed = now - g_wuiChatStart[idx];
        int gen = mBool0(vc, "generating") ? 1 : 0;
        int isDS433 = (idx == 2); /* build433 deepseek槽位 */
        const char *text = utf8(m0(vc, "latestAssistantText"));
        /* 刮取偶把用户原话分块成助手消息:与本轮发出文本相同
           (或提示词前缀后的用户段相同)的是回声,不算回复,
           按空正文处理等真回复(2026-12-31 日志第三条实锤)。 */
        int echo = 0;
        if (text[0] && g_wuiChatSent[idx] && g_wuiChatSent[idx][0]) {
            if (wuiStrEq433(text, g_wuiChatSent[idx])) echo = 1;
            else {
                const char *sep = strstr(g_wuiChatSent[idx], "\n\n");
                if (sep && wuiStrEq433(text, sep + 2)) echo = 1;
            }
        }
        if (echo) text = "";
        int textNew = text[0] &&
                    (!g_wuiChatBase[idx] ||
                     !wuiStrEq433(text, g_wuiChatBase[idx]));
        /* 附件-only 回复(豆包生图/视频无正文)也算新回复,但必须
           与发送前附件基线不同,上一轮旧图不许冒充本轮。
           build433 性能:附件JSON在DA侧每查重序列化,300ms节流
           缓存,gen转NO强制刷新定稿不迟到;正文/思考仍每tick */
        if (!g_wuiChatAttsCache433[idx] || !gen ||
            now - g_wuiChatAttsAt433[idx] >= 0.3) {
            free(g_wuiChatAttsCache433[idx]);
            g_wuiChatAttsCache433[idx] = wuiDup(wuiChatAttsJSON(vc));
            g_wuiChatAttsAt433[idx] = now;
        }
        const char *attsNow = g_wuiChatAttsCache433[idx]
            ? g_wuiChatAttsCache433[idx] : "[]";
        int attNew = strlen(attsNow) > 2 &&
                     (!g_wuiChatBaseAtts[idx] ||
                      !wuiAttsEqual(attsNow, g_wuiChatBaseAtts[idx]));
        /* build422 思考/搜索增量:与发送前基线不同才算本轮进度,
           深度思考期不再只剩三点(海报截图根因:思考被整段吞掉) */
        const char *think = wuiChatThinkOf(vc);
        int thinkNew = think[0] &&
            (!g_wuiChatBaseThink[idx] ||
             !wuiStrEq433(think, g_wuiChatBaseThink[idx]));
        const char *search = wuiChatSearchOf(vc);
        int searchNew = search[0] &&
            (!g_wuiChatBaseSearch[idx] ||
             !wuiStrEq433(search, g_wuiChatBaseSearch[idx]));
        /* build433 思考末次变化时刻(同文/宽限判定用) */
        if (thinkNew && (!g_wuiChatLastThink[idx] ||
                         !wuiStrEq433(think, g_wuiChatLastThink[idx])))
            g_wuiChatThinkAt433[idx] = now;
        /* build425 轮次证据:助手条数涨=新一轮条真到。正文与基线
           相同但条数涨,是真同文回复;条数没涨时最新正文恒是上
           一轮旧回复,无论 generating 怎么抖都不许当本轮定稿
           (2026-12-31 豆包第二问串话:发送即 generating=YES,
           首刮 gen=0 后旧「同文宽限1.2s」把画小鸟定稿成本轮,
           真回复随后刮到却已 ClearPoll,后续每轮同理全断)。
           来源与基线不同算搜索进度,随增量带出。 */
        long turnNow = wuiChatTurnOf(vc);
        /* build433 条数迟滞:DS思考-only条虚拟列表时有时无,
           条数1<->2交替使turnNew逐tick翻转,replyNew/宽限/定稿
           全跟着抖。本轮见过条数涨即锁存,条数回落不撤销;
           反之发送瞬间正逢条数低谷,基线偏低,旧条回来冒充
           新条——无gen/正文/思考/附件新证据时条数涨只校正
           基线不锁存(真新条必带思考或正文或gen证据) */
        if (isDS433 && g_wuiChatBaseTurn[idx] >= 0 &&
            turnNow > g_wuiChatBaseTurn[idx] &&
            !g_wuiChatTurnSeen433[idx] && !g_wuiChatSawGen[idx] &&
            !gen && !textNew && !thinkNew && !attNew && elapsed < 8.0) {
            crumbLog("webui chat 条数基线校正 ai=%s %ld->%ld build433 webui.chat",
                     daKeyOf(idx), g_wuiChatBaseTurn[idx], turnNow);
            g_wuiChatBaseTurn[idx] = turnNow;
        }
        if (g_wuiChatBaseTurn[idx] >= 0 &&
            turnNow > g_wuiChatBaseTurn[idx])
            g_wuiChatTurnSeen433[idx] = 1;
        int turnNew = g_wuiChatTurnSeen433[idx];
        /* build433 来源JSON同附件300ms节流,gen转NO强制刷新 */
        if (!g_wuiChatSrcsCache433[idx] || !gen ||
            now - g_wuiChatSrcsAt433[idx] >= 0.3) {
            free(g_wuiChatSrcsCache433[idx]);
            g_wuiChatSrcsCache433[idx] = wuiDup(wuiChatSrcsJSON(vc));
            g_wuiChatSrcsAt433[idx] = now;
        }
        const char *srcsNow = g_wuiChatSrcsCache433[idx]
            ? g_wuiChatSrcsCache433[idx] : "[]";
        int srcNew = strlen(srcsNow) > 2 &&
            (!g_wuiChatBaseSrc[idx] ||
             !wuiStrEq433(srcsNow, g_wuiChatBaseSrc[idx]));
        /* build433 DS思考期正文与基线相同多半是思考-only新条
           被latest口径跳过后回退的旧正文,不是同文回复:思考
           在变或gen在时不认同文,思考静止>=2s且gen停才认 */
        int sameTextNew = turnNew && text[0] && !textNew && !echo &&
            !(isDS433 && thinkNew &&
              (gen || now - g_wuiChatThinkAt433[idx] < 2.0));
        int replyNew = textNew || attNew || sameTextNew;
        int progNew = thinkNew || searchNew || srcNew;
        int changed =
            (textNew && (!g_wuiChatLast[idx] ||
                         !wuiStrEq433(text, g_wuiChatLast[idx]))) ||
            (sameTextNew && (!g_wuiChatLast[idx] ||
                             !wuiStrEq433(text, g_wuiChatLast[idx]))) ||
            (attNew && (!g_wuiChatLastAtts[idx] ||
                        !wuiStrEq433(attsNow, g_wuiChatLastAtts[idx]))) ||
            (thinkNew && (!g_wuiChatLastThink[idx] ||
                          !wuiStrEq433(think, g_wuiChatLastThink[idx]))) ||
            (searchNew && (!g_wuiChatLastSearch[idx] ||
                           !wuiStrEq433(search, g_wuiChatLastSearch[idx]))) ||
            (srcNew && (!g_wuiChatLastSrc[idx] ||
                        !wuiStrEq433(srcsNow, g_wuiChatLastSrc[idx])));
        if (changed) {
            g_wuiChatLastInc[idx] = now;
            g_wuiChatLastProg433[idx] = now; /* build433 真增量 */
            g_wuiChatStalled[idx] = 0;
            g_wuiChatAutoRetry431[idx] = 0; /* build431 有增量可再恢复 */
            /* build433 思考/搜索还在流式变化=生成未停,gen标志
               抖动熄灭时起的宽限计时作废,不误报正文没刮到 */
            if (progNew) g_wuiChatGenOffAt[idx] = 0;
        }
        if (gen && !g_wuiChatSawGen[idx]) {
            g_wuiChatGenOnAt[idx] = now;
            if (now - g_wuiChatLastInc[idx] > 1.0)
                g_wuiChatLastInc[idx] = now; /* 生成刚起算进度 */
            g_wuiChatLastProg433[idx] = now; /* build433 重刮计时同步 */
        }
        /* build433 DS看门狗证据重置:DS的gen靠停止钮/增长窗推断,
           思考占位静止/思考折叠刮不到增长时changed恒假,旧版
           idle照涨,生成中20s误报卡住、60s误定稿。gen在或本轮
           思考/搜索/来源进度在(条回来与已推送相同changed也假)
           即算活动重置idle;真卡死由180s总cap兜底,重刮仍按
           LastProg真增量判,不被证据重置饿死。其它AI不变
           (build431 gen卡死须20/35/60s介入) */
        if (isDS433 && (gen || progNew))
            g_wuiChatLastInc[idx] = now;
        if (gen) {
            g_wuiChatSawGen[idx] = 1;
            g_wuiChatGenOffAt[idx] = 0;
            /* build431 长生成无正文不再无条件当生图:旧版 gen>8s
               无正文即 attExpect=1,60s 看门狗被 attExpect&&gen
               永久压住,Muse 纯文本卡住干等 121s 才定稿(22:00
               日志实锤)。只有思考/搜索/附件真有进度才放宽。 */
            if (g_wuiChatGenOnAt[idx] &&
                now - g_wuiChatGenOnAt[idx] > 8.0 && !textNew &&
                (progNew || attNew))
                g_wuiChatAttExpect[idx] = 1;
        }
        /* chatRetry 探针:证据未明先重刮等 2.5s,确无生成/进度
           才允许网页层真重发,防原消息重复发送 */
        if (g_wuiChatProbeUntil[idx]) {
            if (gen || replyNew || progNew || turnNew) {
                g_wuiChatProbeUntil[idx] = 0;
            } else if (now < g_wuiChatProbeUntil[idx]) {
                continue;
            } else {
                g_wuiChatProbeUntil[idx] = 0;
                /* build431 重发前恢复保留托盘:网页 chatSend
                   useTray 原样带回原附件,不降级纯文字 */
                if (wuiTrayRestore431(idx, g_wuiChatTurnId[idx]))
                    wuiEmitTray();
                wuiEmitChat(idx, "retryResend", "");
                crumbLog("webui chatRetry 探针无证据允许重发 ai=%s webui.chat",
                         daKeyOf(idx));
                wuiChatClearPoll(idx);
                continue;
            }
        }
        if (g_wuiChatStopped[idx]) {
            wuiEmitChatAtts(idx, "done", replyNew ? text : "", vc);
            crumbLog("webui chat 已停止 ai=%s webui.chat", daKeyOf(idx));
            wuiChatClearPoll(idx);
            continue;
        }
        /* 增量上屏:生成中(或只有思考/搜索进度)有变化就推,
           累计全文+思考+搜索+附件,网页层分别增量渲染 */
        if (changed && (gen || !replyNew)) {
            if (replyNew) {
                wuiEmitChatEx2(idx, "streaming",
                              (textNew || sameTextNew) ? text : "",
                              thinkNew ? think : "",
                              searchNew ? search : "",
                              attNew ? attsNow : NULL,
                              srcNew ? srcsNow : NULL, "", 0);
            } else {
                wuiEmitChatEx(idx, "thinking",
                              thinkNew ? think : "",
                              thinkNew ? think : "",
                              searchNew ? search : "", NULL, "", 0);
            }
            free(g_wuiChatLast[idx]);
            g_wuiChatLast[idx] = wuiDup((textNew || sameTextNew) ? text : "");
            free(g_wuiChatLastAtts[idx]);
            g_wuiChatLastAtts[idx] = wuiDup(attsNow);
            free(g_wuiChatLastThink[idx]);
            g_wuiChatLastThink[idx] = wuiDup(thinkNew ? think : "");
            free(g_wuiChatLastSearch[idx]);
            g_wuiChatLastSearch[idx] = wuiDup(searchNew ? search : "");
            free(g_wuiChatLastSrc[idx]);
            g_wuiChatLastSrc[idx] = wuiDup(srcsNow);
            if (replyNew) g_wuiChatStableAt[idx] = now;
        }
        if (gen) {
            /* 看门狗在下方统一判 */
        } else if (replyNew) {
            /* generating 标志可能迟到/抖动:没见过 generating 时,
               新回复须稳定 0.6s 才定稿防半截截断;期间先 streaming */
            if (!g_wuiChatSawGen[idx] && elapsed <= 180.0) {
                if (changed) {
                    wuiEmitChatEx2(idx, "streaming",
                                  (textNew || sameTextNew) ? text : "",
                                  thinkNew ? think : "",
                                  searchNew ? search : "",
                                  attNew ? attsNow : NULL,
                                  srcNew ? srcsNow : NULL, "", 0);
                    free(g_wuiChatLast[idx]);
                    g_wuiChatLast[idx] = wuiDup((textNew || sameTextNew) ? text : "");
                    free(g_wuiChatLastAtts[idx]);
                    g_wuiChatLastAtts[idx] = wuiDup(attsNow);
                    free(g_wuiChatLastThink[idx]);
                    g_wuiChatLastThink[idx] =
                        wuiDup(thinkNew ? think : "");
                    free(g_wuiChatLastSearch[idx]);
                    g_wuiChatLastSearch[idx] =
                        wuiDup(searchNew ? search : "");
                    free(g_wuiChatLastSrc[idx]);
                    g_wuiChatLastSrc[idx] = wuiDup(srcsNow);
                    g_wuiChatStableAt[idx] = now;
                    continue;
                }
                if (now - g_wuiChatStableAt[idx] < 0.6) continue;
            }
            wuiEmitChatAtts(idx, "done", text, vc);
            dbRecvSoundPlay435(idx);   /* build435 接收音:真定稿只响一次 */
            crumbLog("webui chat done ai=%s len=%lu t=%.1fs webui.chat",
                     daKeyOf(idx), (unsigned long)strlen(text), elapsed);
            wuiChatClearPoll(idx);
            continue;
        } else if (g_wuiChatSawGen[idx] || progNew) {
            /* build425 生成标志已停但本轮新条未到:最新正文若与
               基线相同,那是上一轮旧回复,绝不 done 定稿(旧同文
               宽限根因,六家同链全断)。只重刮续等真回复;思考/
               搜索有进度等正文 10s,空正文生图等附件 12s,无迹
               象 8s(发送后后台未起 gen 的抖动不误杀),到点
               error park 保留基线,重试续等不重发。看门狗 20s
               stalled/60s 定稿在下方兜底。 */
            double grace = progNew ? 10.0
                         : g_wuiChatAttExpect[idx] ? 12.0 : 8.0;
            if (!g_wuiChatGenOffAt[idx]) {
                g_wuiChatGenOffAt[idx] = now;
                if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
            } else if (now - g_wuiChatGenOffAt[idx] >= grace &&
                       !g_wuiChatGraceRetry431[idx]) {
                /* build431 代码块回复:宽限首次到期不直接报错,强制
                   重刮+续等一轮(代码流式刮取慢,增量可能在路上) */
                g_wuiChatGraceRetry431[idx] = 1;
                g_wuiChatGenOffAt[idx] = now;
                if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
                if (ceSafeSel(vc, "hostRetryPending")) v0(vc, "hostRetryPending");
                crumbLog("webui chat 宽限首次到期强制重刮续等 ai=%s build431 webui.chat",
                         daKeyOf(idx));
                continue;
            } else if (now - g_wuiChatGenOffAt[idx] >= grace) {
                const char *reason = wuiChatReason(vc);
                const char *msg = progNew
                    ? "思考完了但正文没刮到，请重试"
                    : wuiChatReasonMsg(reason, "没有收到回复，请重试");
                wuiEmitChatEx(idx, "error", msg,
                              thinkNew ? think : "",
                              searchNew ? search : "", NULL,
                              reason, 0);
                wuiChatParkPoll(idx);
                crumbLog("webui chat 宽限收尾 ai=%s hasText=%d prog=%d turn=%ld/%ld grace=%.1f webui.chat",
                         daKeyOf(idx), text[0] ? 1 : 0, progNew,
                         g_wuiChatBaseTurn[idx], turnNow, grace);
                continue;
            }
        }
        /* 登录失效快速明示:6s 无任何进度且确认未登录
           build433 gen在不报登录失效(登录态缓存可能陈旧) */
        if (elapsed > 6.0 && !gen && !replyNew && !progNew &&
            mBool0(vc, "loggedInKnown") && !mBool0(vc, "loggedIn")) {
            const char *reason = wuiChatReason(vc);
            v0(vc, "hostStop");
            wuiEmitChatEx(idx, "error",
                          wuiChatReasonMsg(reason,
                              "登录已失效，点「查看登录层」重新登录后再重试"),
                          "", "", NULL, reason, 0);
            crumbLog("webui chat 未登录 ai=%s reason=%s webui.chat",
                     daKeyOf(idx), reason);
            wuiChatParkPoll(idx);
            continue;
        }
        /* build433 DS卡住提示已出后生成/思考证据回来但内容与
           已推送相同(changed假,无streaming/thinking发出):补发
           一帧当前思考/正文清掉网页层卡住提示,不然提示挂在
           正在生成界面上。idle已由证据重置,不会立刻重报 */
        if (isDS433 && g_wuiChatStalled[idx] && (gen || progNew)) {
            g_wuiChatStalled[idx] = 0;
            if (replyNew)
                wuiEmitChatEx2(idx, "streaming",
                              (textNew || sameTextNew) ? text : "",
                              thinkNew ? think : "",
                              searchNew ? search : "",
                              attNew ? attsNow : NULL,
                              srcNew ? srcsNow : NULL, "", 0);
            else
                wuiEmitChatEx(idx, "thinking",
                              thinkNew ? think :
                                  (g_wuiChatLastThink[idx] ?
                                      g_wuiChatLastThink[idx] : ""),
                              thinkNew ? think :
                                  (g_wuiChatLastThink[idx] ?
                                      g_wuiChatLastThink[idx] : ""),
                              searchNew ? search : "", NULL, "", 0);
            crumbLog("webui chat 卡住提示清除 ai=%s gen=%d prog=%d build433 webui.chat",
                     daKeyOf(idx), gen, progNew);
        }
        /* 分级看门狗:8s 无增量重刮/重挂 observer(桥刮取),
           20s stalled 出停止/重试/登录层入口,60s 定稿保留。
           build433 重刮按真增量LastProg判(DS证据重置idle后
           仍能8s一重刮拉思考增长),其余判据仍按idle */
        double idle = now - g_wuiChatLastInc[idx];
        double idleProg433 = g_wuiChatLastProg433[idx]
            ? now - g_wuiChatLastProg433[idx] : idle;
        if (idleProg433 >= 8.0 && now - g_wuiChatRescrapeAt[idx] >= 8.0) {
            g_wuiChatRescrapeAt[idx] = now;
            if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
            crumbLog("webui chat 看门狗重刮 ai=%s idle=%.0fs webui.chat",
                     daKeyOf(idx), idleProg433);
        }
        /* build431 卡住自动恢复一次:idle 35s 仍无任何增量,
           走幂等 hostRetryPending(已发送只续等,确认失败才
           重发,不重复发送),不等用户点重试。 */
        if (idle >= 35.0 && !replyNew && !progNew &&
            !g_wuiChatAutoRetry431[idx]) {
            g_wuiChatAutoRetry431[idx] = 1;
            long code431 = ceSafeSel(vc, "hostRetryPending")
                ? (long)mLL(vc, "hostRetryPending") : 0;
            if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
            crumbLog("webui chat 卡住自动恢复 ai=%s idle=%.0fs code=%ld webui.chat",
                     daKeyOf(idx), idle, code431);
        }
        /* build433 DS发送后首刮未到(无gen/进度/回复任一证据)
           30s内不报卡住:页面加载/首刮慢不是卡住,35s自动
           恢复与60s定稿仍兜底 */
        int preScrape433 = isDS433 && !g_wuiChatSawGen[idx] &&
            !progNew && !replyNew && elapsed < 30.0;
        /* build435 Muse生成中(gen证据在)长思考/工具调用20s无
           正文增量是常态,不误报卡住,放宽到45s;无gen仍20s */
        double stallAt435 = (idx == 0 && (gen || g_wuiChatSawGen[idx]))
            ? 45.0 : 20.0;
        if (idle >= stallAt435 && !g_wuiChatStalled[idx] && !preScrape433) {
            g_wuiChatStalled[idx] = 1;
            const char *reason = wuiChatReason(vc);
            wuiEmitChatEx(idx, "stalled",
                          g_wuiChatLast[idx] ? g_wuiChatLast[idx] : "",
                          g_wuiChatLastThink[idx] ?
                              g_wuiChatLastThink[idx] : "",
                          "", NULL, reason, 1);
            crumbLog("webui chat 卡住提示 ai=%s idle=%.0fs reason=%s webui.chat",
                     daKeyOf(idx), idle, reason);
        }
        /* build431 生图放宽也封顶:attExpect 只延到 idle 120s,
           gen 标志卡死不回时不再无限等到 180s 总 cap */
        if (idle >= 60.0 &&
            !(g_wuiChatAttExpect[idx] && gen && idle < 120.0)) {
            const char *reason = wuiChatReason(vc);
            int hasPart = (g_wuiChatLast[idx] && g_wuiChatLast[idx][0]) ||
                          progNew || attNew;
            v0(vc, "hostStop");
            wuiEmitChatEx(idx, "error",
                          hasPart ? "等待超时，已保留生成内容，请重试"
                                  : wuiChatReasonMsg(reason,
                                        "等待超时，没有收到回复，请重试"),
                          thinkNew ? think : "", searchNew ? search : "",
                          attNew ? attsNow : NULL, reason, 2);
            crumbLog("webui chat 60s无增量定稿 ai=%s hasPart=%d reason=%s webui.chat",
                     daKeyOf(idx), hasPart, reason);
            wuiChatParkPoll(idx);
            continue;
        }
        if (elapsed > 180.0) {
            v0(vc, "hostStop");
            wuiEmitChatEx(idx, "error",
                          replyNew ? "等待超时，已保留生成内容，请重试"
                                   : "等待回复超时，请重试",
                          thinkNew ? think : "", searchNew ? search : "",
                          attNew ? attsNow : NULL, wuiChatReason(vc), 2);
            crumbLog("webui chat 超时180s ai=%s webui.chat", daKeyOf(idx));
            wuiChatParkPoll(idx);
            continue;
        }
    }
}
static void wuiAddPending(id_t body) {
    id_t ids = wuiGet(body, "ids");
    if (!ids) ids = wuiGet(body, "items");
    if (!ids) ids = wuiGet(body, "list");
    unsigned long total = (ids && isKindOf(ids, "NSArray")) ? countOf(ids) : 0;
    /* 单条形态 {bid/name} 也认 */
    const char *singleKeys[3] = { "bundleId", "bid", "id" };
    const char *single = total ? NULL : wuiGetStr(body, singleKeys, 3);
    if (!total && !single) { wuiToast("没有要加入的 ID"); return; }
    int n = (int)(total ? total : 1);
    int truncated = 0;
    if (n > 512) { truncated = n - 512; n = 512; }
    char region[8] = "cn";
    const char *rk[1] = { "region" };
    const char *rs = wuiGetStr(body, rk, 1);
    if (rs) for (int i = 0; i < 5; i++)
        if (!strcmp(rs, kScanRegion[i]))
            snprintf(region, sizeof(region), "%s", rs);
    ScanItem *items = (ScanItem *)calloc((size_t)n, sizeof(ScanItem));
    ScanItem **ptrs = (ScanItem **)malloc(sizeof(ScanItem *) * (size_t)n);
    if (!items || !ptrs) {
        free(items); free(ptrs);
        wuiToast("加入未确认失败:内存不足");
        return;
    }
    int m = 0;
    for (int i = 0; i < n; i++) {
        ScanItem *it = &items[m];
        if (single) {
            copyUtf8Safe(it->bid, sizeof(it->bid), single);
            const char *nk[2] = { "name", "trackName" };
            const char *nm = wuiGetStr(body, nk, 2);
            copyUtf8Safe(it->name, sizeof(it->name), nm ? nm : single);
        } else {
            id_t e = atIndex(ids, (unsigned long)i);
            if (e && isKindOf(e, "NSString")) {
                copyUtf8Safe(it->bid, sizeof(it->bid), utf8(e));
                copyUtf8Safe(it->name, sizeof(it->name), utf8(e));
            } else if (e && isKindOf(e, "NSDictionary")) {
                const char *bk[3] = { "bundleId", "bid", "id" };
                const char *nk[3] = { "name", "trackName", "title" };
                const char *ak[3] = { "artist", "artistName", "sellerName" };
                const char *vk[2] = { "version", "ver" };
                const char *ik[3] = { "art", "artworkUrl100", "icon" };
                const char *bid = wuiGetStr(e, bk, 3);
                const char *nm = wuiGetStr(e, nk, 3);
                const char *ar = wuiGetStr(e, ak, 3);
                const char *ver = wuiGetStr(e, vk, 2);
                const char *art = wuiGetStr(e, ik, 3);
                if (bid) copyUtf8Safe(it->bid, sizeof(it->bid), bid);
                copyUtf8Safe(it->name, sizeof(it->name),
                             nm ? nm : (bid ? bid : ""));
                if (ar) copyUtf8Safe(it->artist, sizeof(it->artist), ar);
                if (ver) copyUtf8Safe(it->ver, sizeof(it->ver), ver);
                if (art) copyUtf8Safe(it->art, sizeof(it->art), art);
            }
        }
        if (it->bid[0]) ptrs[m++] = it;
    }
    int added = 0, dupLib = 0, dupPend = 0, full = truncated;
    if (m > 0)
        pendAddBatch512(ptrs, m, region, &added, &dupLib, &dupPend, &full);
    free(items); free(ptrs);
    crumbLog("webui addPending n=%d region=%s added=%d dupLib=%d dupPend=%d full=%d webui.pend",
             m, region, added, dupLib, dupPend, full);
    char msg[256];
    if (added > 0)
        snprintf(msg, sizeof(msg), "已加入未确认 %d 条%s%s",
                 added, dupLib + dupPend > 0 ? "(重复已跳过)" : "",
                 full > 0 ? "(部分超出容量)" : "");
    else if (dupLib > 0) snprintf(msg, sizeof(msg), "已在 ID 库,未重复加入");
    else if (dupPend > 0) snprintf(msg, sizeof(msg), "已在未确认,未重复加入");
    else snprintf(msg, sizeof(msg), "没有可加入的 ID");
    wuiToast(msg);
    char js[256];
    snprintf(js, sizeof(js),
             "window.__onNativeAddPending&&window.__onNativeAddPending("
             "{added:%d,dupLib:%d,dupPend:%d,full:%d,pendN:%d});",
             added, dupLib, dupPend, full, g_pendN < 0 ? 0 : g_pendN);
    wuiEval(js);
    wuiInjectStats();
    wuiEval("window.__onNativeData&&window.__onNativeData();");
}
/* ===== 官方图标 iconArt:真实图,绝不占位 =====
   查证:ID 库内存/SQLite 只有 bid/name/region,无 art/artworkUrl
   字段(g_dbArt 不存在);官方图真源=exports/appicons/<bid>.png
   缓存(09 saveIconFromArt 存 iTunes artwork 200px)+系统应用随包
   sysicons 真图(sysIconPathForBid)。现有 kickIconFetch 虽有 48
   路 worker 池,但队列源固定 db/pend/mf、运行中新 kick 被守卫
   丢弃、且无完成回调,种子/任意 bid 进不去也回不了网页;故 38
   自建 8 路并发队列,下载复用 fetchIconForBid/saveIconFromArt/
   sysFetchFromSystem/alreadyFailed+fetchFailRecord(60s退避)。
   缓存命中优先出队(worker 扫队列挑已缓存者),读图/base64 全在
   后台,完成逐批(满6张或队列空)渐进回 __onNativeIcons,不等
   全部下完;同 bid 队列内+处理中去重;主线程只做入队与 eval。 */
#define WUI_ICON_QN 600
#define WUI_ICON_WORKERS 8
static char g_wuiIconQ[WUI_ICON_QN][160];
static int g_wuiIconQN;
static char g_wuiIconActive[WUI_ICON_WORKERS][160];
static int g_wuiIconWorkers;
static volatile int g_wuiIconLock;
static void wuiIconLock(void) {
    while (!__sync_bool_compare_and_swap(&g_wuiIconLock, 0, 1)) usleep(200);
}
static void wuiIconUnlock(void) { __sync_lock_release(&g_wuiIconLock); }
/* 已有真图文件?(只 stat,不读内容;worker 挑命中优先用) */
static int wuiIconCached(const char *bid) {
    /* 锁内扫描用:只 stat 缓存+查系统表,不做 NSBundle 查找堵入队;
       系统应用随包图 61/61 覆盖,按命中优先出队无误 */
    if (sysIconIndex(bid) >= 0) return 1;
    char p[MAX_PATH];
    iconCacheInit(); iconCachePath(bid, p, sizeof(p));
    return fileOk(p);
}
static void *wuiIconWorker(void *arg);
/* 入队(主线程可调:只校验+去重+拷贝,不读图不联网)。返回是否新入队 */
static int wuiIconEnqueue(const char *bid) {
    if (!bidValidLoose(bid)) return 0;
    wuiIconLock();
    for (int i = 0; i < g_wuiIconQN; i++)
        if (strEqNoCase(g_wuiIconQ[i], bid)) { wuiIconUnlock(); return 0; }
    for (int i = 0; i < WUI_ICON_WORKERS; i++)
        if (g_wuiIconActive[i][0] && strEqNoCase(g_wuiIconActive[i], bid)) {
            wuiIconUnlock(); return 0;
        }
    if (g_wuiIconQN >= WUI_ICON_QN) { wuiIconUnlock(); return 0; }
    snprintf(g_wuiIconQ[g_wuiIconQN++], 160, "%s", bid);
    int spawn = 0;
    while (g_wuiIconWorkers < WUI_ICON_WORKERS &&
           g_wuiIconWorkers < g_wuiIconQN) { g_wuiIconWorkers++; spawn++; }
    wuiIconUnlock();
    for (int i = 0; i < spawn; i++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, wuiIconWorker, NULL) == 0)
            pthread_detach(th);
        else { wuiIconLock(); g_wuiIconWorkers--; wuiIconUnlock(); }
    }
    return 1;
}
/* 多区兜底:fetchIconForBid 只查 cn 区,种子/外区 App 查不到;
   依次 us/hk/tw/jp lookup 拿 artworkUrl100/60 存同一缓存。后台调 */
static int wuiIconFetchMulti(const char *bid) {
    if (fetchIconForBid(bid)) return 1;            /* cn 区(09 原生路径) */
    static const char *regions[4] = { "us", "hk", "tw", "jp" };
    for (int r = 0; r < 4; r++) {
        char url[600];
        snprintf(url, sizeof(url),
                 "https://itunes.apple.com/lookup?bundleId=%s&country=%s",
                 bid, regions[r]);
        id_t data = httpGetSync(url);
        id_t root = jsonFromData(data);
        int ok = 0;
        if (root) {
            id_t arr = m1(root, "objectForKey:", ns("results"));
            if (arr && isKindOf(arr, "NSArray") && countOf(arr) > 0) {
                id_t it = atIndex(arr, 0);
                if (it && isKindOf(it, "NSDictionary")) {
                    char art[700];
                    snprintf(art, sizeof(art), "%s",
                             utf8(m1(it, "objectForKey:", ns("artworkUrl100"))));
                    if (!art[0])
                        snprintf(art, sizeof(art), "%s",
                                 utf8(m1(it, "objectForKey:", ns("artworkUrl60"))));
                    if (art[0]) ok = saveIconFromArt(bid, art);
                }
            }
        }
        if (data) v0(data, "release");
        if (ok) return 1;
    }
    return 0;
}
/* 单 bid 取真图 dataURI(后台调):缓存->系统随包/系统服务->下载。
   成功返回 malloc 的 "\"bid\":\"data:...\"" 片段,失败 NULL */
static char *wuiIconEntry(const char *bid) {
    char path[MAX_PATH] = "";
    if (!sysIconPathForBid(bid, path, sizeof(path))) {
        iconCacheInit(); iconCachePath(bid, path, sizeof(path));
        if (!fileOk(path)) {
            if (sysIconIndex(bid) >= 0) {
                char dst[MAX_PATH]; sysIconCachePath(bid, dst, sizeof(dst));
                if (sysFetchFromSystem(bid, dst))
                    snprintf(path, sizeof(path), "%s", dst);
            } else if (!alreadyFailed(bid)) {
                if (!wuiIconFetchMulti(bid)) fetchFailRecord(bid);
            }
        }
    }
    if (!path[0] || !fileOk(path)) return NULL;
    id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(path));
    unsigned long n = data ? lengthOf(data) : 0;
    if (!data || n < 100 || n > 600UL * 1024UL) return NULL;
    const unsigned char *b =
        (const unsigned char *)((const void *(*)(id_t, SEL_T))objc_msgSend)(
            data, S("bytes"));
    if (!b) return NULL;
    const char *mime = (b[0] == 0x89 && b[1] == 'P') ? "image/png" :
                       (b[0] == 0xFF && b[1] == 0xD8) ? "image/jpeg" : NULL;
    if (!mime) return NULL;                        /* 坏缓存不冒充真图 */
    if (!respondsTo(data, "base64EncodedStringWithOptions:")) return NULL;
    id_t b64 = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
        data, S("base64EncodedStringWithOptions:"), 0UL);
    const char *b64s = b64 ? utf8(b64) : "";
    if (!b64s[0]) return NULL;
    char eb[384]; wuiJsonEscape(eb, sizeof(eb), bid);
    size_t cap = strlen(b64s) + 512;
    char *entry = (char *)malloc(cap);
    if (entry)
        snprintf(entry, cap, "\"%s\":\"data:%s;base64,%s\"", eb, mime, b64s);
    return entry;
}
static void wuiIconFlush(char **entries, int nEnt, char *missing, int nMiss) {
    if (!nEnt && !nMiss) return;
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap,
                       "window.__onNativeIcons&&window.__onNativeIcons({map:{");
    for (int i = 0; ok && i < nEnt; i++)
        ok = wuiBufAdd(&js, &len, &cap, i ? "," : "") &&
             wuiBufAdd(&js, &len, &cap, entries[i]);
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "},missing:[");
    if (ok && missing) ok = wuiBufAdd(&js, &len, &cap, missing);
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    for (int i = 0; i < nEnt; i++) free(entries[i]);
    if (!ok || !js) { free(js); return; }
    char *jsCopy = js;
    dispatch_after(dispatch_time(0, 0), (void *)&_dispatch_main_q, ^{
        wuiEval(jsCopy);
        free(jsCopy);
    });
}
static void *wuiIconWorker(void *arg) {
    (void)arg;
    char *entries[6]; int nEnt = 0;
    char missing[2048] = ""; int nMiss = 0;
    for (;;) {
        char bid[160] = "";
        wuiIconLock();
        if (g_wuiIconQN <= 0) {
            g_wuiIconWorkers--;
            wuiIconUnlock();
            break;
        }
        /* 缓存命中优先:扫队列挑第一个已有真图文件的先回,
           下载慢任务不堵命中图;全未缓存取队首 */
        int pick = 0;
        for (int i = 0; i < g_wuiIconQN; i++)
            if (wuiIconCached(g_wuiIconQ[i])) { pick = i; break; }
        snprintf(bid, sizeof(bid), "%s", g_wuiIconQ[pick]);
        memmove(&g_wuiIconQ[pick], &g_wuiIconQ[pick + 1],
                (size_t)(g_wuiIconQN - pick - 1) * sizeof(g_wuiIconQ[0]));
        g_wuiIconQN--;
        int slot = -1;
        for (int i = 0; i < WUI_ICON_WORKERS; i++)
            if (!g_wuiIconActive[i][0]) { slot = i; break; }
        if (slot >= 0) snprintf(g_wuiIconActive[slot], 160, "%s", bid);
        wuiIconUnlock();
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        char *entry = wuiIconEntry(bid);
        if (pool) v0(pool, "drain");
        if (slot >= 0) {
            wuiIconLock(); g_wuiIconActive[slot][0] = 0; wuiIconUnlock();
        }
        if (entry) entries[nEnt++] = entry;
        else {
            char eb[384]; wuiJsonEscape(eb, sizeof(eb), bid);
            size_t used = strlen(missing);
            snprintf(missing + used, sizeof(missing) - used, "%s\"%s\"",
                     nMiss ? "," : "", eb);
            nMiss++;
        }
        wuiIconLock();
        int queueEmpty = g_wuiIconQN <= 0;
        wuiIconUnlock();
        if (nEnt >= 6 || nMiss >= 12 || queueEmpty) {
            wuiIconFlush(entries, nEnt, missing, nMiss);
            nEnt = 0; nMiss = 0; missing[0] = 0;
        }
    }
    wuiIconFlush(entries, nEnt, missing, nMiss);
    return NULL;
}
static void wuiIconArt(id_t body) {
    id_t bids = wuiGet(body, "bids");
    if (!bids) bids = wuiGet(body, "list");
    if (!bids) bids = wuiGet(body, "items");
    unsigned long total = (bids && isKindOf(bids, "NSArray"))
                          ? countOf(bids) : 0;
    const char *single = NULL;
    if (!total) {
        const char *sk[2] = { "bid", "bundleId" };
        single = wuiGetStr(body, sk, 2);
    }
    if (!total && !single) {
        wuiEval("window.__onNativeIcons&&window.__onNativeIcons({map:{},missing:[]});");
        return;
    }
    if (total > 300) total = 300;                  /* 单请求上限,网页分批 */
    int queued = 0, seen = 0;
    /* 请求内去重(与队列去重叠加,重复 bid 只下一次) */
    static char reqSeen[300][160];
    for (unsigned long i = 0; i < (single ? 1UL : total); i++) {
        const char *bid = single;
        if (!single) {
            id_t e = atIndex(bids, i);
            if (e && isKindOf(e, "NSString")) bid = utf8(e);
            else if (e && isKindOf(e, "NSDictionary")) {
                const char *bk[3] = { "bid", "bundleId", "id" };
                bid = wuiGetStr(e, bk, 3);
            } else continue;
        }
        if (!bid || !bidValidLoose(bid)) continue;
        int dup = 0;
        for (int k = 0; k < seen; k++)
            if (strEqNoCase(reqSeen[k], bid)) { dup = 1; break; }
        if (dup) continue;
        if (seen < 300) snprintf(reqSeen[seen++], 160, "%s", bid);
        queued += wuiIconEnqueue(bid);
    }
    crumbLog("webui iconArt req=%lu uniq=%d queued=%d webui.icon",
             single ? 1UL : total, seen, queued);
}
/* build404 商店搜真链路:旧实现只在本地 g_db 里 contains 匹配,
   从未发 iTunes 请求——本地库没有的词永远「无结果」,地区参数
   也被完全忽略。现后台线程真查 itunes.apple.com/search
   (term 百分号编码/country 小写/entity=software/limit=50),
   选中区无结果或请求失败时其余四区并行兜底,按 bid 去重;
   Bundle ID 形态先 lookup 精确查。结果带 artworkUrl100 真图
   回 __onNativeSearch({list,message,query}),同时入 iconArt
   队列落官方图标缓存。序号防旧搜索覆盖新搜索。 */
typedef struct {
    char name[256], bid[160], seller[256], art[700], region[8];
    long long trackId;
} WuiStoreHit;
typedef struct {
    char q[256], region[8];
    int seq;
} WuiStoreJob;
static volatile int g_wuiStoreSeq;
static int wuiStoreFetch(const char *q, const char *region, int lookup,
                         WuiStoreHit *hits, int maxHits, int *statusOut) {
    char enc[900], url[1300];
    urlEncode(q, enc, sizeof(enc));
    if (lookup)
        snprintf(url, sizeof(url),
                 "https://itunes.apple.com/lookup?bundleId=%s&country=%s&entity=software",
                 enc, region);
    else
        snprintf(url, sizeof(url),
                 "https://itunes.apple.com/search?term=%s&country=%s&entity=software&limit=50",
                 enc, region);
    int status = 0;
    id_t data = httpGetSyncStatus(url, &status);
    if (statusOut) *statusOut = status;
    if (!data) return -1;
    id_t root = jsonFromData(data);
    int n = 0;
    if (root) {
        id_t arr = m1(root, "objectForKey:", ns("results"));
        if (arr && isKindOf(arr, "NSArray")) {
            unsigned long total = countOf(arr);
            for (unsigned long i = 0; i < total && n < maxHits; i++) {
                id_t it = atIndex(arr, i);
                if (!it || !isKindOf(it, "NSDictionary")) continue;
                const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
                const char *name = utf8(m1(it, "objectForKey:", ns("trackName")));
                if (!bid[0] || !name[0] || !bidValidLoose(bid)) continue;
                WuiStoreHit *h = &hits[n];
                memset(h, 0, sizeof(*h));
                snprintf(h->name, sizeof(h->name), "%s", name);
                snprintf(h->bid, sizeof(h->bid), "%s", bid);
                snprintf(h->seller, sizeof(h->seller), "%s",
                         utf8(m1(it, "objectForKey:", ns("sellerName"))));
                snprintf(h->art, sizeof(h->art), "%s",
                         utf8(m1(it, "objectForKey:", ns("artworkUrl100"))));
                if (!h->art[0])
                    snprintf(h->art, sizeof(h->art), "%s",
                             utf8(m1(it, "objectForKey:", ns("artworkUrl512"))));
                snprintf(h->region, sizeof(h->region), "%s", region);
                id_t tid = m1(it, "objectForKey:", ns("trackId"));
                if (tid && respondsTo(tid, "longLongValue"))
                    h->trackId = mLL(tid, "longLongValue");
                n++;
            }
        }
    }
    v0(data, "release");
    return (status == 200 || status == 0) ? n : -1;
}
typedef struct {
    char q[256], region[8];
    int lookup, status, n;
    WuiStoreHit hits[50];
} WuiStoreRegionJob;
static void *wuiStoreRegionWorker(void *arg) {
    WuiStoreRegionJob *j = (WuiStoreRegionJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    j->n = wuiStoreFetch(j->q, j->region, j->lookup, j->hits, 50, &j->status);
    if (pool) v0(pool, "drain");
    return NULL;
}
static void *wuiStoreWorker(void *arg) {
    WuiStoreJob *job = (WuiStoreJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    static const char *kRegions[5] = { "cn", "us", "hk", "tw", "jp" };
    WuiStoreHit hits[50];
    int found = 0, anyOk = 0, lastStatus = 0;
    /* Bundle ID 形态(ASCII+点+无空格)先 lookup 精确查选中区 */
    int bidLike = strchr(job->q, '.') != NULL;
    if (bidLike) {
        for (const unsigned char *p = (const unsigned char *)job->q; *p; p++)
            if (*p >= 0x80 || *p == ' ') { bidLike = 0; break; }
    }
    if (bidLike) {
        int st = 0;
        int n = wuiStoreFetch(job->q, job->region, 1, hits, 50, &st);
        lastStatus = st;
        if (n > 0) { found = n; anyOk = 1; }
        else if (n == 0) anyOk = 1;
    }
    if (!found) {
        int st = 0;
        int n = wuiStoreFetch(job->q, job->region, 0, hits, 50, &st);
        lastStatus = st;
        if (n > 0) { found = n; anyOk = 1; }
        else if (n == 0) anyOk = 1;
    }
    if (!found) {
        /* 选中区无结果/失败:其余四区并行兜底(原搜索五区口径) */
        WuiStoreRegionJob jobs[4];
        unsigned long ths[4] = {0, 0, 0, 0};
        int nj = 0;
        for (int i = 0; i < 5; i++) {
            if (!strcmp(kRegions[i], job->region)) continue;
            memset(&jobs[nj], 0, sizeof(jobs[nj]));
            snprintf(jobs[nj].q, sizeof(jobs[nj].q), "%s", job->q);
            snprintf(jobs[nj].region, sizeof(jobs[nj].region), "%s", kRegions[i]);
            nj++;
        }
        for (int i = 0; i < nj; i++)
            if (pthread_create(&ths[i], NULL, wuiStoreRegionWorker, &jobs[i]) != 0)
                ths[i] = 0;
        for (int i = 0; i < nj; i++) {
            if (ths[i]) pthread_join(ths[i], NULL);
            else wuiStoreRegionWorker(&jobs[i]);
        }
        for (int i = 0; i < nj && found < 50; i++) {
            if (jobs[i].n >= 0) anyOk = 1;
            if (jobs[i].status) lastStatus = jobs[i].status;
            for (int k = 0; k < jobs[i].n && found < 50; k++) {
                int dup = 0;
                for (int d = 0; d < found; d++)
                    if (strEqNoCase(hits[d].bid, jobs[i].hits[k].bid)) { dup = 1; break; }
                if (!dup) hits[found++] = jobs[i].hits[k];
            }
        }
    }
    if (job->seq != g_wuiStoreSeq) {   /* 已有更新的搜索,旧结果不覆盖 */
        if (pool) v0(pool, "drain");
        free(job);
        return NULL;
    }
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap, "window.__SEARCH_RESULTS__=[");
    for (int i = 0; ok && i < found; i++) {
        char en[900], eb[500], es[900], ea[2200], er[32], item[4600];
        wuiJsonEscape(en, sizeof(en), hits[i].name);
        wuiJsonEscape(eb, sizeof(eb), hits[i].bid);
        wuiJsonEscape(es, sizeof(es), hits[i].seller);
        wuiJsonEscape(ea, sizeof(ea), hits[i].art);
        wuiJsonEscape(er, sizeof(er), hits[i].region);
        snprintf(item, sizeof(item),
                 "%s{\"name\":\"%s\",\"bid\":\"%s\",\"bundleId\":\"%s\","
                 "\"sellerName\":\"%s\",\"region\":\"%s\","
                 "\"artworkUrl100\":\"%s\",\"artworkUrl\":\"%s\","
                 "\"trackId\":%lld}",
                 i ? "," : "", en, eb, eb, es, er, ea, ea, hits[i].trackId);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    char eq[900], tail[1500];
    wuiJsonEscape(eq, sizeof(eq), job->q);
    const char *msg = found ? "" :
        (anyOk ? "商店搜索无结果，换个关键词或地区试试"
               : "商店搜索失败：网络或商店接口无响应，请重试");
    char em[512];
    wuiJsonEscape(em, sizeof(em), msg);
    snprintf(tail, sizeof(tail),
             "];window.__onNativeSearch&&window.__onNativeSearch("
             "{list:window.__SEARCH_RESULTS__,message:\"%s\",query:\"%s\"},\"%s\");",
             em, eq, eq);
    if (ok) ok = wuiBufAdd(&js, &len, &cap, tail);
    crumbLog("webui searchStore q=%s region=%s found=%d anyOk=%d status=%d webui.search",
             job->q, job->region, found, anyOk, lastStatus);
    if (ok && js) {
        char *jsCopy = js;
        dispatch_after(dispatch_time(0, 0), (void *)&_dispatch_main_q, ^{
            wuiEval(jsCopy);
            free(jsCopy);
        });
    } else free(js);
    for (int i = 0; i < found; i++) wuiIconEnqueue(hits[i].bid);
    if (pool) v0(pool, "drain");
    free(job);
    return NULL;
}
static void wuiSearchStore(id_t body) {
    const char *qk[3] = { "query", "q", "keyword" };
    const char *rk[2] = { "region", "country" };
    const char *qs = wuiGetStr(body, qk, 3);
    const char *rs = wuiGetStr(body, rk, 2);
    WuiStoreJob *job = (WuiStoreJob *)calloc(1, sizeof(WuiStoreJob));
    if (!job) return;
    if (qs) snprintf(job->q, sizeof(job->q), "%s", qs);
    /* 网页地区是大写 CN/US/HK/JP,iTunes country 必须小写 */
    char region[8] = "cn";
    if (rs && rs[0]) {
        snprintf(region, sizeof(region), "%s", rs);
        for (char *p = region; *p; p++)
            if (*p >= 'A' && *p <= 'Z') *p = (char)(*p + 32);
    }
    if (strcmp(region, "cn") && strcmp(region, "us") &&
        strcmp(region, "hk") && strcmp(region, "tw") &&
        strcmp(region, "jp"))
        snprintf(region, sizeof(region), "cn");
    snprintf(job->region, sizeof(job->region), "%s", region);
    job->seq = __sync_add_and_fetch(&g_wuiStoreSeq, 1);
    unsigned long th = 0;
    if (pthread_create(&th, NULL, wuiStoreWorker, job) == 0)
        pthread_detach(th);
    else
        wuiStoreWorker(job);   /* 线程起不来也真查,不回假空结果 */
}
static int wuiHexValid(const char *hex) {
    if (!hex || hex[0] != '#' || strlen(hex) != 7) return 0;
    for (int i = 1; i < 7; i++) {
        char c = hex[i];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') ||
              (c >= 'A' && c <= 'F'))) return 0;
    }
    return 1;
}
static int wuiNearestPalette(const char *hex) {
    long rgb = strtol(hex + 1, NULL, 16);
    double r = ((rgb >> 16) & 255) / 255.0;
    double g = ((rgb >> 8) & 255) / 255.0;
    double b = (rgb & 255) / 255.0;
    double best = 1e9;
    int color = 0;
    for (int i = 0; i < CE_THEME_COLOR_N; i++) {
        const double *c = g_cePaletteSolid[i];
        double d = (c[0] - r) * (c[0] - r) +
                   (c[1] - g) * (c[1] - g) +
                   (c[2] - b) * (c[2] - b);
        if (d < best) { best = d; color = i; }
    }
    return color;
}
static void wuiTheme(id_t body) {
    const char *ck[4] = { "color", "colorIdx", "themeColor", "idx" };
    const char *mk[2] = { "mode", "themeMode" };
    const char *xk[2] = { "custom", "customColor" };
    int hasColor = 0, hasMode = 0;
    int color = wuiGetInt(body, ck, 4, -1, &hasColor);
    /* build433 三种选色:0-8 九色 / 9 白色 / -1+custom:"#rrggbb" 自定义;
       旧网页发 hex 串(color:"#0da35c")仍认,原样落盘+原生取最近色。
       webIdx 记网页口径(9白/-1自定义),原生九色索引永不写 9/-1。 */
    char hexCopy[16] = "";
    char customCopy[16] = "";
    int webIdx = -2;   /* -2=本轮没选色 */
    const char *custom = wuiGetStr(body, xk, 2);
    if (custom && wuiHexValid(custom) &&
        (!hasColor || color == -1)) {
        snprintf(customCopy, sizeof(customCopy), "%s", custom);
        snprintf(hexCopy, sizeof(hexCopy), "%s", custom);
        color = wuiNearestPalette(custom);
        hasColor = 1;
        webIdx = -1;
    } else if (hasColor && color == 9) {
        snprintf(hexCopy, sizeof(hexCopy), "#ffffff");
        color = 5;   /* 白色原生近石墨灰,图标切白色版(见下) */
        webIdx = 9;
    } else if (hasColor && color >= 0 && color < CE_THEME_COLOR_N) {
        const double *c = g_cePaletteSolid[color];
        snprintf(hexCopy, sizeof(hexCopy), "#%02x%02x%02x",
                 (int)(c[0] * 255.0 + 0.5), (int)(c[1] * 255.0 + 0.5),
                 (int)(c[2] * 255.0 + 0.5));
        webIdx = color;
    } else if (!hasColor || color == -1) {
        const char *hex = wuiGetStr(body, ck, 4);
        if (hex && wuiHexValid(hex)) {
            snprintf(hexCopy, sizeof(hexCopy), "%s", hex);
            if (!strcasecmp(hex, "#ffffff")) {
                color = 5;
                webIdx = 9;
            } else {
                color = wuiNearestPalette(hex);
                webIdx = color;
            }
            hasColor = 1;
        } else hasColor = 0;
    } else {
        hasColor = 0;   /* 越界索引不乱落盘 */
    }
    int mode = wuiGetInt(body, mk, 2, -1, &hasMode);
    if (!hasMode) {
        const char *ms = wuiGetStr(body, mk, 2);
        if (ms) {
            hasMode = 1;
            mode = !strcmp(ms, "dark") ? 2 : (!strcmp(ms, "light") ? 1 : 0);
        }
    }
    /* build399 主题卡屏/白屏必修:网页恒盖原生,切色/切模式只需
       落盘+回回调让网页自己换肤。绝不调 ceThemeSetColor/
       ceThemeSetMode——那条路全树重染+跨族软重启,主线程被堵。 */
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (hasColor) {
        if (color < 0 || color >= CE_THEME_COLOR_N) color = 0;
        (void)ceThemeColorIdx();          /* 先读档,防 -1 态被覆盖判定 */
        g_ceThemeColor = color;
        g_ceThemeColorGen++;
        if (ud && respondsTo(ud, "setInteger:forKey:")) {
            ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                ud, S("setInteger:forKey:"), (long)color,
                ns(CE_THEME_COLOR_KEY));
            ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                ud, S("setInteger:forKey:"), (long)webIdx,
                ns(WUI_THEME_WEBIDX_KEY));
        }
        if (ud && hexCopy[0])
            m2(ud, "setObject:forKey:", ns(hexCopy),
               ns(WUI_THEME_HEX_KEY));
        if (ud) {
            if (customCopy[0])
                m2(ud, "setObject:forKey:", ns(customCopy),
                   ns(WUI_THEME_CUSTOM_KEY));
            else if (respondsTo(ud, "removeObjectForKey:"))
                v1(ud, "removeObjectForKey:", ns(WUI_THEME_CUSTOM_KEY));
        }
        /* build422 App 图标跟随主题色:自定义取最近九色图标;白色
           (含恢复默认)切白色图标集,连点防抖在实现内。 */
        ceApplyAlternateIconForTheme(webIdx == 9 ? 9 : color);
    }
    if (hasMode) {
        if (mode < 0 || mode > 2) mode = 0;
        (void)ceThemeMode();
        g_ceThemeMode = mode;
        g_ceThemeDarkCache = -1;          /* 明暗缓存作废,下次现算 */
        if (ud && respondsTo(ud, "setInteger:forKey:"))
            ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
                ud, S("setInteger:forKey:"), (long)mode,
                ns(CE_THEME_KEY));
        /* 不改窗口 overrideUserInterfaceStyle:改 trait 会触发全树
           重染分帧,正是卡屏源。模式只落盘,网页自己换肤。 */
    }
    crumbLog("webui theme 落盘 color=%d(%d) webIdx=%d mode=%d(%d) 不重染不重启 webui.theme",
             color, hasColor, webIdx, mode, hasMode);
    { id_t nc = m0(K("NSNotificationCenter"), "defaultCenter");
      if (nc && respondsTo(nc, "postNotificationName:object:"))
          m2(nc, "postNotificationName:object:",
             ns("IDThemeDidChange"), NULL); }
    /* 回调:hex+模式串(旧协议)+custom/colorIdx(build433 增量字段) */
    char hex[16], js[384];
    wuiThemeHex(hex, sizeof(hex));
    char customHex[16] = "";
    int outIdx = webIdx;
    if (ud) {
        const char *cu = utf8(m1(ud, "objectForKey:",
                                 ns(WUI_THEME_CUSTOM_KEY)));
        if (cu && wuiHexValid(cu))
            snprintf(customHex, sizeof(customHex), "%s", cu);
        if (outIdx == -2) {
            id_t wi = m1(ud, "objectForKey:", ns(WUI_THEME_WEBIDX_KEY));
            outIdx = (wi && isKindOf(wi, "NSNumber"))
                   ? (int)mLL(wi, "intValue") : ceThemeColorIdx();
        }
    }
    if (outIdx == -2) outIdx = ceThemeColorIdx();
    snprintf(js, sizeof(js),
             "window.__onNativeTheme&&window.__onNativeTheme("
             "{color:\"%s\",mode:\"%s\",custom:\"%s\",colorIdx:%d});",
             hex, wuiThemeModeStr(), customHex, outIdx);
    wuiEval(js);
    wuiInjectStats();
}
/* ================= build433 软件源/证书/签名/头像原生桥 =================
   真逻辑在 cloud/IDSignBridge.swift(云编译版);本地包无此类时回
   诚实错误回调,不再 toast「该功能暂不可用」装死。回调 JSON 由
   Swift JSONSerialization 生成,此处只拼 window.__onNativeX(<json>)。 */
static void wuiNativeJsonEval(const char *cb, id_t json) {
    const char *j = json ? utf8(json) : "";
    if (!j[0] || j[0] != '{') j = "{\"ok\":false,\"error\":\"原生桥无响应\"}";
    size_t cap = strlen(j) + strlen(cb) + 48;
    char *js = (char *)malloc(cap);
    if (!js) return;
    snprintf(js, cap, "window.%s&&window.%s(%s);", cb, cb, j);
    wuiEval(js);
    free(js);
}
static id_t wuiSignBridgeCls(const char *sel) {
    id_t cls = K("IDSignBridge");
    return (cls && ceSafeSel(cls, sel)) ? cls : NULL;
}
static void wuiSourceFetch(id_t body) {
    const char *uk[2] = { "url", "link" };
    const char *url = wuiGetStr(body, uk, 2);
    id_t reqId = wuiGet(body, "reqId");
    if (!reqId || (!isKindOf(reqId, "NSNumber") &&
                   !isKindOf(reqId, "NSString")))
        reqId = ns("");
    id_t cls = wuiSignBridgeCls("sourceFetchWithUrl:reqId:completion:");
    if (!cls) {
        char esc[512], js[768];
        const char *rid = isKindOf(reqId, "NSString") ? utf8(reqId) : "";
        wuiJsonEscape(esc, sizeof(esc), rid);
        if (isKindOf(reqId, "NSNumber"))
            snprintf(js, sizeof(js),
                     "window.__onNativeSource&&window.__onNativeSource("
                     "{reqId:%lld,ok:false,status:0,body:\"\","
                     "error:\"此安装包不含原生抓取模块\",finalUrl:\"\"});",
                     mLL(reqId, "longLongValue"));
        else
            snprintf(js, sizeof(js),
                     "window.__onNativeSource&&window.__onNativeSource("
                     "{reqId:\"%s\",ok:false,status:0,body:\"\","
                     "error:\"此安装包不含原生抓取模块\",finalUrl:\"\"});", esc);
        wuiEval(js);
        return;
    }
    void (^done)(id_t) = ^(id_t json) {
        wuiNativeJsonEval("__onNativeSource", json);
    };
    ((void (*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
        cls, S("sourceFetchWithUrl:reqId:completion:"),
        ns(url ? url : ""), reqId, (void *)done);
    crumbLog("webui sourceFetch webui.source");
}
static void wuiCertAction(const char *action, id_t body) {
    const char *kk[1] = { "kind" };
    const char *kind = wuiGetStr(body, kk, 1);
    if (!kind) kind = "";
    const char *sel = !strcmp(action, "certImport")
        ? "certImportWithKind:completion:"
        : !strcmp(action, "certDelete")
        ? "certDeleteWithKind:completion:"
        : "certInfoWithCompletion:";
    id_t cls = wuiSignBridgeCls(sel);
    if (!cls) {
        wuiEval("window.__onNativeCert&&window.__onNativeCert("
                "{ok:false,kind:\"\",name:\"\",expiry:\"\",teamId:\"\","
                "bundleId:\"\",error:\"此安装包不含证书模块\","
                "hasP12:false,hasProvision:false});");
        return;
    }
    void (^done)(id_t) = ^(id_t json) {
        wuiNativeJsonEval("__onNativeCert", json);
    };
    if (!strcmp(action, "certInfo"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            cls, S(sel), (void *)done);
    else
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            cls, S(sel), ns(kind), (void *)done);
    crumbLog("webui %s kind=%s webui.cert", action, kind);
}
static void wuiSignInstall(id_t body) {
    const char *uk[2] = { "url", "link" };
    const char *nk[2] = { "name", "title" };
    const char *bk[2] = { "bundleId", "bundleID" };
    const char *vk[2] = { "version", "bundleVersion" };
    const char *url = wuiGetStr(body, uk, 2);
    const char *name = wuiGetStr(body, nk, 2);
    const char *bid = wuiGetStr(body, bk, 2);
    const char *ver = wuiGetStr(body, vk, 2);
    id_t cls = wuiSignBridgeCls(
        "signInstallWithUrl:name:bundleId:version:completion:");
    if (!cls) {
        wuiEval("window.__onNativeSign&&window.__onNativeSign("
                "{stage:\"error\",ok:false,"
                "error:\"此安装包不含签名模块\"});");
        return;
    }
    void (^done)(id_t) = ^(id_t json) {
        wuiNativeJsonEval("__onNativeSign", json);
    };
    ((void (*)(id_t, SEL_T, id_t, id_t, id_t, id_t, void *))objc_msgSend)(
        cls, S("signInstallWithUrl:name:bundleId:version:completion:"),
        ns(url ? url : ""), ns(name ? name : ""),
        ns(bid ? bid : ""), ns(ver ? ver : ""), (void *)done);
    crumbLog("webui signInstall webui.sign");
}
static void wuiAvatarAction(const char *action) {
    const char *sel = !strcmp(action, "avatarPick")
        ? "avatarPickWithCompletion:"
        : !strcmp(action, "avatarClear")
        ? "avatarClearWithCompletion:"
        : "avatarGetWithCompletion:";
    id_t cls = wuiSignBridgeCls(sel);
    if (!cls) {
        wuiEval("window.__onNativeAvatar&&window.__onNativeAvatar("
                "{ok:false,dataUrl:\"\"});");
        return;
    }
    void (^done)(id_t) = ^(id_t json) {
        wuiNativeJsonEval("__onNativeAvatar", json);
    };
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
        cls, S(sel), (void *)done);
    crumbLog("webui %s webui.avatar", action);
}
/* ================= build399 原生桥真分发 =================
   面板宿主查证:topMostView()(14)/dbModalMask(24)/mineOpenModal
   (20) 在 g_dbGenHostOn 时把弹窗挂进通用卡(g_dbGenHostView,
   在 pageStrip 内、webui 之下)=弹窗落网页下看不见;清掉该状态
   后宿主回 rootViewController.view(=g_rootView),addSubview
   恒在 webui 之上。g_dbGenPopup340(右卡子功能弹窗几何)与
   g_dbSheetToolBottom(+面板底边几何)残留会改 ctlConnectedCard
   的卡几何,一并清。清状态不清抽屉本体:通用抽屉在网页之下,
   网页恒可见时无感;回原生路径已不存在。 */
static void wuiPrepNativePanel(const char *why) {
    if (g_dbGenHostOn || g_dbGenPopup340 || g_dbSheetToolBottom > 0)
        crumbLog("webui 面板准备 %s 清通用宿主态 genOn=%d popup340=%d sheetBottom=%.0f webui.panel",
                 why ? why : "-", g_dbGenHostOn, g_dbGenPopup340,
                 g_dbSheetToolBottom);
    g_dbGenHostOn = 0;
    g_dbGenHostAnchor = NULL;
    g_dbGenHostMask = NULL;
    g_dbGenPopup340 = 0;
    g_dbGenPopupAnchor340 = NULL;
    g_dbSheetToolBottom = 0;
}
static void wuiUnavailable(const char *what) {
    crumbLog("webui 功能暂不可用 %s webui.unavailable", what ? what : "-");
    wuiToast("该功能暂不可用");
}
/* ---------- 未确认(pending) ---------- */
static void wuiEmitPendingList(void) {
    pendLoad();   /* g_batch -> g_pend* 现解析,不吃节流旧值 */
    int n = g_pendN;
    if (n < 0) n = 0;
    if (n > PEND_MAX) n = PEND_MAX;
    int emitN = n > 500 ? 500 : n;   /* 上限 500,total 报真数 */
    char *js = NULL; size_t len = 0, cap = 0;
    char head[128];
    snprintf(head, sizeof(head),
             "window.__onNativePending&&window.__onNativePending("
             "{list:[");
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < emitN; i++) {
        char en[1280], eb[1024], er[64], item[2600];
        wuiJsonEscape(en, sizeof(en), pendDisplayName(i));
        wuiJsonEscape(eb, sizeof(eb), g_pendBid[i]);
        wuiJsonEscape(er, sizeof(er), g_pendRegion[i]);
        snprintf(item, sizeof(item),
                 "%s{\"name\":\"%s\",\"bid\":\"%s\",\"region\":\"%s\"}",
                 i ? "," : "", en, eb, er);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) {
        char tail[96];
        snprintf(tail, sizeof(tail), "],total:%d});", n);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    else wuiEval("window.__onNativePending&&window.__onNativePending({list:[],total:0});");
    free(js);
    crumbLog("webui pendingList n=%d emit=%d webui.pend", n, emitN);
}
static void wuiEmitPendingAndStats(void) {
    wuiEmitPendingList();
    wuiInjectStats();
    wuiEval("if(window.__onNativeStats)window.__onNativeStats(window.__STATS__);"
            "else if(window.__onNativeData)window.__onNativeData();");
}
/* items:[{bid,region}] 按 bid(不分大小写)+region(dbRegionEq,
   空区服互认)匹配填 g_pendSel,返回勾中条数;先全清旧勾选,
   网页这批选择就是全部选择,不与原生旧勾选叠加。 */
static int wuiPendSelectItems(id_t body) {
    pendLoad();
    for (int i = 0; i < PEND_MAX; i++) g_pendSel[i] = 0;
    id_t items = wuiGet(body, "items");
    if (!items) items = wuiGet(body, "list");
    unsigned long total = (items && isKindOf(items, "NSArray"))
                        ? countOf(items) : 0;
    int matched = 0;
    int pn = g_pendN;
    if (pn < 0) pn = 0;
    if (pn > PEND_MAX) pn = PEND_MAX;
    for (unsigned long k = 0; k < total; k++) {
        id_t e = atIndex(items, k);
        const char *bid = NULL, *region = "";
        if (e && isKindOf(e, "NSString")) bid = utf8(e);
        else if (e && isKindOf(e, "NSDictionary")) {
            const char *bk[3] = { "bid", "bundleId", "id" };
            const char *rk[1] = { "region" };
            bid = wuiGetStr(e, bk, 3);
            const char *r = wuiGetStr(e, rk, 1);
            if (r) region = r;
        }
        if (!bid || !bid[0]) continue;
        for (int i = 0; i < pn; i++) {
            if (g_pendSel[i]) continue;
            if (strEqNoCase(g_pendBid[i], bid) &&
                dbRegionEq(g_pendRegion[i], region)) {
                g_pendSel[i] = 1;
                matched++;
                break;   /* 一条 item 只勾一条,同 bid 异区各勾各的 */
            }
        }
    }
    return matched;
}
static void wuiPendingCommit(id_t body) {
    int matched = wuiPendSelectItems(body);
    if (matched <= 0) {
        crumbLog("webui pendingCommit 无匹配 webui.pend");
        wuiToast("选中的条目已不在未确认里,没有入库");
        wuiEmitPendingAndStats();
        return;
    }
    /* onCommitDb(06)只写勾选条目,未选留未确认;它内部 showNotice
       弹结果(宿主 root,盖网页)+rebuildHomeList。先清通用宿主态
       防结果弹窗落网页下。g_pendingCount/Len 须与 g_batch 一致:
       pendAddBatch512 已同步,查询路径亦然;这里按现值校准防
       入口守卫误挡(pendingCount<=0 直接报无待追加)。 */
    wuiPrepNativePanel("pendingCommit");
    if (g_pendingCount <= 0 && g_pendN > 0) {
        g_pendingCount = g_pendN;
        g_pendingLen = strlen(g_batch);
    }
    crumbLog("webui pendingCommit matched=%d webui.pend", matched);
    onCommitDb(NULL, NULL, NULL);
    wuiEmitPendingAndStats();
}
static void wuiPendRefreshLater(double delay) {
    if (!g_wuiBridge || !respondsTo(g_wuiBridge, "wuiPendRefreshLater:"))
        return;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_wuiBridge, S("performSelector:withObject:afterDelay:"),
        S("wuiPendRefreshLater:"), NULL, delay);
}
static void wuiPendingDelete(id_t body) {
    int matched = wuiPendSelectItems(body);
    if (matched <= 0) {
        crumbLog("webui pendingDelete 无匹配 webui.pend");
        wuiToast("选中的条目已不在未确认里,没有删除");
        wuiEmitPendingAndStats();
        return;
    }
    /* batchShowDeleteConfirm(0,n)(11):确认弹窗挂 topMostView,
       先清通用宿主态保它盖网页;真删在 onBatchDelConfirm 用未勾
       选行重建 g_batch。完成无回调:tick 监视 g_batchMask 关掉
       即刷新,另延迟 1.5s/4s 补发兜底(幂等)。 */
    wuiPrepNativePanel("pendingDelete");
    crumbLog("webui pendingDelete matched=%d 弹确认 webui.pend", matched);
    batchShowDeleteConfirm(0, matched);
    g_wuiPendWatch = 1;
    g_wuiPendMaskSeen = g_batchMask ? 1 : 0;
    wuiPendRefreshLater(1.5);
    wuiPendRefreshLater(4.0);
}
static void wuiClearPending(void) {
    /* 真清未确认:pending 无独立落盘文件,状态全在内存
       g_batch/g_pendingCount/g_pendingLen/g_pend*(onClearDb 06
       与 batch 删除 11 同口径);清这组即真清,重启不复活。
       不动 ID 库/保存清单(那是 resetDb 的事)。 */
    pendLoad();
    int before = g_pendN > 0 ? g_pendN : g_pendingCount;
    g_pendingCount = 0;
    g_pendingLen = 0;
    g_batch[0] = 0;
    g_pendingIsNew = 0;
    g_pendingHuman[0] = 0;
    g_remainLen = 0; g_remainN = 0; g_remainBuf[0] = 0;
    memset(g_pendRow, 0, sizeof(g_pendRow));
    memset(g_pendSel, 0, sizeof(g_pendSel));
    memset(g_pendBid, 0, sizeof(g_pendBid));
    memset(g_pendDup, 0, sizeof(g_pendDup));
    g_pendN = 0;
    pendSelReset();
    rebuildHomeList();   /* 原生列表/计数同步,防回原生残留 */
    crumbLog("webui clearPending before=%d webui.pend", before);
    char msg[128];
    if (before > 0)
        snprintf(msg, sizeof(msg), "已清空未确认 %d 条", before);
    else
        snprintf(msg, sizeof(msg), "未确认本来就是空的");
    wuiToast(msg);
    wuiEmitPendingAndStats();
}
/* ---------- 图标包:预览/绑定/设当前/导出 ---------- */
/* packsScan 后按名找包(不分大小写,同原生各处口径);-1 不存在 */
static int wuiPackIndexByName(const char *name) {
    if (!name || !name[0]) return -1;
    packsScan();
    int n = g_packN;
    if (n < 0) n = 0;
    if (n > MAX_PACK) n = MAX_PACK;
    for (int i = 0; i < n; i++)
        if (strEqNoCase(g_packName[i], name)) return i;
    return -1;
}
/* 包目录图片文件清单(排序后分页稳定);返回 malloc 数组,调用方
   逐个 free+free 数组;*outN 总数。只收 isImgName 且非隐藏。 */
static char **wuiPackImageFiles(int idx, int *outN) {
    *outN = 0;
    if (idx < 0 || idx >= MAX_PACK || !g_packPath[idx][0]) return NULL;
    id_t fm = filesDefaultManager();
    id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                        ns(g_packPath[idx]), NULL) : NULL;
    unsigned long sn = list ? countOf(list) : 0;
    char **files = (char **)calloc(sn ? sn : 1, sizeof(char *));
    if (!files) return NULL;
    int n = 0;
    for (unsigned long k = 0; k < sn; k++) {
        const char *nm = utf8(atIndex(list, k));
        if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
        files[n] = wuiDup(nm);
        if (files[n]) n++;
    }
    /* 简单插入排序(包内至多约 2000 张,主线程可接受) */
    for (int i = 1; i < n; i++) {
        char *key = files[i];
        int j = i - 1;
        while (j >= 0 && strcmp(files[j], key) > 0) {
            files[j + 1] = files[j]; j--;
        }
        files[j + 1] = key;
    }
    *outN = n;
    return files;
}
static void wuiPackPreview(id_t body) {
    const char *pk[3] = { "pack", "name", "packName" };
    const char *pack = wuiGetStr(body, pk, 3);
    const char *ok2[2] = { "offset", "start" };
    int offset = wuiGetInt(body, ok2, 2, 0, NULL);
    if (offset < 0) offset = 0;
    char packCopy[160] = "";
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    int idx = wuiPackIndexByName(packCopy);
    if (idx < 0 || g_packDisabled[idx]) {
        crumbLog("webui packPreview 包不存在 pack=%s webui.pack",
                 packCopy[0] ? packCopy : "-");
        wuiToast("这个图标包已不在,列表已刷新");
        wuiRefreshPacksStats(1);
        return;
    }
    int total = 0;
    char **files = wuiPackImageFiles(idx, &total);
    if (offset > total) offset = total;
    int pageN = total - offset;
    if (pageN > 60) pageN = 60;
    char ep[512], head[900];
    wuiJsonEscape(ep, sizeof(ep), g_packName[idx]);
    snprintf(head, sizeof(head),
             "window.__onNativePackIcons&&window.__onNativePackIcons("
             "{pack:\"%s\",total:%d,offset:%d,icons:[",
             ep, total, offset);
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < pageN; i++) {
        const char *file = files[offset + i];
        char ef[1024], pre[1200];
        wuiJsonEscape(ef, sizeof(ef), file);
        snprintf(pre, sizeof(pre), "%s{\"file\":\"%s\",\"img\":\"",
                 i ? "," : "", ef);
        ok = wuiBufAdd(&js, &len, &cap, pre);
        if (!ok) break;
        /* 单张 >200KB 跳过 img 置空但保留 file(同 covers 口径) */
        char fp[MAX_PATH + 200];
        snprintf(fp, sizeof(fp), "%s/%s", g_packPath[idx], file);
        FILE *fpv = fopen(fp, "rb");
        long fsz = -1;
        if (fpv) { fseek(fpv, 0, SEEK_END); fsz = ftell(fpv); fclose(fpv); }
        if (fsz > 0 && fsz <= 200 * 1024) {
            id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(fp));
            if (data && lengthOf(data) > 0 &&
                lengthOf(data) <= 200UL * 1024UL &&
                respondsTo(data, "base64EncodedStringWithOptions:")) {
                id_t b64 = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                    data, S("base64EncodedStringWithOptions:"), 0UL);
                const char *b64s = b64 ? utf8(b64) : "";
                if (b64s[0]) {
                    const char *mime = extIs(file, "png") ? "image/png" :
                                       extIs(file, "webp") ? "image/webp" :
                                       extIs(file, "gif") ? "image/gif" :
                                       "image/jpeg";
                    char mp[64];
                    snprintf(mp, sizeof(mp), "data:%s;base64,", mime);
                    ok = wuiBufAdd(&js, &len, &cap, mp) &&
                         wuiBufAdd(&js, &len, &cap, b64s);
                }
            }
        }
        if (ok) ok = wuiBufAdd(&js, &len, &cap, "\"}");
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    else wuiToast("图标预览没能生成,稍后再试");
    free(js);
    for (int i = 0; i < total; i++) free(files[i]);
    free(files);
    crumbLog("webui packPreview pack=%s total=%d offset=%d page=%d webui.pack",
             g_packName[idx], total, offset, pageN);
}
static void wuiBindIcon(id_t body) {
    const char *bk[3] = { "bid", "bundleId", "id" };
    const char *pk[3] = { "pack", "packName", "name" };
    const char *fk[3] = { "file", "icon", "fileName" };
    const char *bid = wuiGetStr(body, bk, 3);
    const char *pack = wuiGetStr(body, pk, 3);
    const char *file = wuiGetStr(body, fk, 3);
    if (!bid || !bid[0] || !file || !file[0]) {
        wuiToast("绑定参数不全,没有绑定");
        return;
    }
    if (strchr(file, '/') || strstr(file, "..")) {
        crumbLog("webui bindIcon file 路径非法 %s webui.pack", file);
        wuiToast("图标文件名不对,没有绑定");
        return;
    }
    char bidCopy[180], packCopy[160] = "", fileCopy[220];
    snprintf(bidCopy, sizeof(bidCopy), "%s", bid);
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    snprintf(fileCopy, sizeof(fileCopy), "%s", file);
    int idx = packCopy[0] ? wuiPackIndexByName(packCopy) : -1;
    if (idx < 0) {   /* 没给包名/包已不在:退当前包 */
        packsScan();
        idx = g_curPack;
    }
    if (idx < 0 || idx >= MAX_PACK || g_packDisabled[idx] ||
        !g_packPath[idx][0]) {
        wuiToast("没有可用的图标包,没有绑定");
        wuiRefreshPacksStats(1);
        return;
    }
    char full[MAX_PATH + 240];
    snprintf(full, sizeof(full), "%s/%s", g_packPath[idx], fileCopy);
    if (access(full, F_OK) != 0 || !isImgName(fileCopy)) {
        crumbLog("webui bindIcon 文件不在包内 pack=%s file=%s webui.pack",
                 g_packName[idx], fileCopy);
        wuiToast("这张图标已不在包里,没有绑定");
        return;
    }
    int rc = bindIconTo(bidCopy, full);   /* 08:复制进自有目录+mapSet */
    crumbLog("webui bindIcon bid=%s pack=%s file=%s rc=%d webui.pack",
             bidCopy, g_packName[idx], fileCopy, rc);
    if (rc > 0) {
        char msg[320];
        snprintf(msg, sizeof(msg), "已绑定 %s", bidCopy);
        wuiToast(msg);
        loadManifest(-1);   /* 绑定后清单/匹配口径同步(同原生绑定后) */
    } else {
        wuiToast("绑定失败,这张图读不出来,换一张试试");
    }
    wuiRefreshPacksStats(1);   /* getPacks 刷新 */
}
static void wuiPackSetCurrent(id_t body, const char *packName) {
    char nameCopy[160] = "";
    if (packName) snprintf(nameCopy, sizeof(nameCopy), "%s", packName);
    else if (body) {
        const char *pk[3] = { "pack", "name", "packName" };
        const char *p = wuiGetStr(body, pk, 3);
        if (p) snprintf(nameCopy, sizeof(nameCopy), "%s", p);
    }
    int idx = wuiPackIndexByName(nameCopy);
    if (idx < 0 || g_packDisabled[idx]) {
        crumbLog("webui packSetCurrent 包不存在 pack=%s webui.pack",
                 nameCopy[0] ? nameCopy : "-");
        wuiToast("这个图标包已不在,列表已刷新");
        wuiRefreshPacksStats(1);
        return;
    }
    /* 同原生选包(13 mode5/15):设当前+只当前包范围+落盘 .last,
       再 scanIcons/loadManifest 让匹配/导出同口径。scanIcons 内
       packsScan 会按 .last 重置 g_curPack,故先 writeLastPack。 */
    g_curPack = idx;
    g_scopeAll = 0;
    g_mfSuppressed = 0;
    writeLastPack(g_packName[idx]);
    scanIcons();
    idx = wuiPackIndexByName(nameCopy);   /* 重扫后按名找回下标 */
    if (idx >= 0) {
        g_curPack = idx;
        loadManifest(idx);
    }
    char msg[260];
    snprintf(msg, sizeof(msg), "已切换到图标包「%s」",
             idx >= 0 ? g_packName[idx] : nameCopy);
    wuiToast(msg);
    crumbLog("webui packSetCurrent pack=%s idx=%d webui.pack",
             nameCopy, idx);
    wuiRefreshPacksStats(1);
}
static void wuiExportPack(id_t body) {
    const char *nk[3] = { "name", "pack", "packName" };
    const char *nm = body ? wuiGetStr(body, nk, 3) : NULL;
    char raw[180] = "";
    if (nm) snprintf(raw, sizeof(raw), "%s", nm);
    packsScan();
    int cur = g_curPack;
    int hasCur = cur >= 0 && cur < MAX_PACK && cur < g_packN &&
                 !g_packDisabled[cur];
    if (!raw[0] && !hasCur) {
        crumbLog("webui exportPack 无当前包 webui.pack");
        wuiToast("还没有当前图标包,先导入或选中一个包再导出");
        wuiRefreshPacksStats(1);
        return;
    }
    if (!raw[0])
        snprintf(raw, sizeof(raw), "%s",
                 g_packName[cur][0] ? g_packName[cur] : "图标包");
    char safe[140];
    safeFolderName(raw, safe, sizeof(safe));   /* 14:同原生导出命名 */
    if (!safe[0]) snprintf(safe, sizeof(safe), "图标包");
    if (g_exportBusy) { wuiToast("正在导出中,等这次完成再导"); return; }
    if (g_importBusy) { wuiToast("正在导入图标包,等导入完成再导出"); return; }
    /* 重名处理同 onExportOK(14):目标目录已有内容先弹
       openDupPanel(覆盖/追加/换名),否则 doExportTo(名,0)。
       完成弹窗 showExportDone 挂 topMostView,先清通用宿主态。 */
    wuiPrepNativePanel("exportPack");
    char base[MAX_PATH], dir[MAX_PATH];
    exportBase(base, sizeof(base));
    snprintf(dir, sizeof(dir), "%s/%s", base, safe);
    crumbLog("webui exportPack name=%s dup=%d webui.pack", safe,
             (dirExists(dir) && dirHasContent(dir)) ? 1 : 0);
    if (dirExists(dir) && dirHasContent(dir)) openDupPanel(safe);
    else doExportTo(safe, 0);
}
/* 手动绑定入口(tool bind):带 bid 开原生选图标器(openIconChooser,
   mask 原挂图标页 VC 在网页下,建完重挂 root 盖网页);带
   pack+file 开选 ID 器(openIdPicker 同法重挂);都没带如实引导
   去包预览里点图绑定(bindIcon 真路径),不假装已开。 */
static void wuiReparentMaskToRoot(id_t mask) {
    if (!mask || !g_rootView) return;
    if (m0(mask, "superview") == g_rootView) {
        v1(g_rootView, "bringSubviewToFront:", mask);
        return;
    }
    v0(mask, "retain");
    v0(mask, "removeFromSuperview");
    CGRect_t sb = screenBounds();
    vR(mask, "setFrame:", RECT(0, 0, sb.size.w, sb.size.h));
    v1(g_rootView, "addSubview:", mask);
    v0(mask, "release");
}
static void wuiToolBind(id_t body) {
    const char *bk[3] = { "bid", "bundleId", "id" };
    const char *pk[2] = { "pack", "packName" };
    const char *fk[2] = { "file", "icon" };
    const char *bid = body ? wuiGetStr(body, bk, 3) : NULL;
    const char *pack = body ? wuiGetStr(body, pk, 2) : NULL;
    const char *file = body ? wuiGetStr(body, fk, 2) : NULL;
    wuiPrepNativePanel("tool.bind");
    if (bid && bid[0] && file && file[0]) { wuiBindIcon(body); return; }
    if (bid && bid[0]) {
        snprintf(g_bindBid, sizeof(g_bindBid), "%s", bid);
        g_chAnchor = NULL;
        openIconChooser();
        if (g_chMask) {
            wuiReparentMaskToRoot(g_chMask);
            crumbLog("webui tool bind 选图标器 bid=%s webui.pack", bid);
        } else wuiToast("选图标器没能打开,稍后再试");
        return;
    }
    if (file && file[0]) {
        char packCopy[160] = "", fileCopy[220];
        if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
        snprintf(fileCopy, sizeof(fileCopy), "%s", file);
        int idx = packCopy[0] ? wuiPackIndexByName(packCopy) : -1;
        if (idx < 0) { packsScan(); idx = g_curPack; }
        if (idx < 0 || idx >= MAX_PACK || !g_packPath[idx][0] ||
            strchr(fileCopy, '/')) {
            wuiToast("这张图标已不在包里");
            return;
        }
        snprintf(g_rebindPath, sizeof(g_rebindPath), "%s/%s",
                 g_packPath[idx], fileCopy);
        snprintf(g_rebindName, sizeof(g_rebindName), "%s", fileCopy);
        g_idAnchor = NULL;
        openIdPicker();
        if (g_idMask) {
            wuiReparentMaskToRoot(g_idMask);
            crumbLog("webui tool bind 选ID器 file=%s webui.pack", fileCopy);
        } else wuiToast("选 ID 器没能打开,稍后再试");
        return;
    }
    wuiToast("在图标包预览里点一张图标,再选要绑定的应用");
}
/* build408 快捷面板内展开:图片/视频/附件不弹系统界面。
   原生只供数据:PhotoKit 直读最近照片/视频缩略图、Documents 文件列表,
   网页面板内网格多选,确认后原生读原文件进托盘。拍照/录像走既有
   自建取景 dbCamShow(AVCapture 预览展开,非系统相机界面)。 */
static void wuiTrayAddText(id_t body) {
    const char *nk[1] = { "name" };
    const char *tk[1] = { "text" };
    const char *name = wuiGetStr(body, nk, 1);
    const char *text = wuiGetStr(body, tk, 1);
    if (!text || !text[0]) { wuiToast("没有可发送的 ID"); return; }
    if (strlen(text) > 2UL*1024*1024) { wuiToast("ID 清单太大了,没有加入"); return; } /* build422 */
    char safe[160];
    snprintf(safe, sizeof(safe), "%s",
             name && name[0] ? name : "iconpack-id-list.txt");
    for (char *p = safe; *p; p++)
        if (*p == '/' || *p == '\\' || *p == ':') *p = '-';
    char dir[MAX_PATH], dst[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
    dbMkdirs(dir);
    snprintf(dst, sizeof(dst), "%s/%s", dir, safe);
    FILE *fp = fopen(dst, "wb");
    if (!fp) { wuiToast("ID 清单写入失败"); return; }
    fwrite(text, 1, strlen(text), fp);
    fclose(fp);
    int before = g_dbTrayN;
    musePickedURL(m1(K("NSURL"), "fileURLWithPath:", ns(dst)));
    /* build431 kind=idlib/isIdList=1 才标真清单;kind=text
       普通文本附件发送后长文原文保留不折叠。 */
    const char *kk[1] = { "kind" };
    const char *kind431 = wuiGetStr(body, kk, 1);
    const char *ik[1] = { "isIdList" };
    int genuine431 = wuiGetBool(body, ik, 1, 0) ||
        (kind431 && !strcmp(kind431, "idlib"));
    if (g_dbTrayN > before)
        g_dbTrayItems[g_dbTrayN - 1].isIdList431 = genuine431 ? 1 : 0;
    wuiEmitTray();
    if (g_dbTrayN > before) wuiToast("ID 清单已加入附件，点发送即可");
    crumbLog("webui trayAddText name=%s len=%lu tray=%d idlib=%d webui.chat",
             safe, (unsigned long)strlen(text), g_dbTrayN, genuine431);
}
typedef struct { char path[MAX_PATH]; char name[180];
                 long long size; double mtime; } WuiFileItem;
static WuiFileItem g_wuiFiles[240];
static int g_wuiFileN;
static void wuiScanFiles(const char *dir, int depth) {
    if (depth < 0 || g_wuiFileN >= 240) return;
    id_t fm = m0(K("NSFileManager"), "defaultManager");
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                         ns(dir), NULL) : NULL;
    unsigned long n = names ? countOf(names) : 0;
    for (unsigned long i = 0; i < n && g_wuiFileN < 240; i++) {
        const char *nm = utf8(atIndex(names, i));
        if (!nm || nm[0] == '.') continue;
        char path[MAX_PATH];
        snprintf(path, sizeof(path), "%s/%s", dir, nm);
        id_t attrs = m2(fm, "attributesOfItemAtPath:error:",
                        ns(path), NULL);
        const char *ft = attrs ? utf8(m1(attrs, "objectForKey:",
                                          ns("NSFileType"))) : "";
        if (ft && !strcmp(ft, "NSFileTypeDirectory")) {
            if (strcmp(nm, "exports") || depth == 3)
                wuiScanFiles(path, depth - 1);
            continue;
        }
        static const char *exts[] = { "zip","txt","md","json","csv","pdf",
            "png","jpg","jpeg","webp","gif","heic","mp3","m4a","aac",
            "mp4","mov","m4v","plist","ipa", NULL };
        int ok = 0;
        for (int e = 0; exts[e]; e++) if (extIs(nm, exts[e])) ok = 1;
        if (!ok) continue;
        long long sz = dbFileSize(path);
        if (sz <= 0 || sz > 64LL * 1024 * 1024) continue;
        WuiFileItem *it = &g_wuiFiles[g_wuiFileN++];
        snprintf(it->path, sizeof(it->path), "%s", path);
        snprintf(it->name, sizeof(it->name), "%s", nm);
        it->size = sz;
        id_t md = attrs ? m1(attrs, "objectForKey:",
                             ns("NSFileModificationDate")) : NULL;
        it->mtime = md ? ((double (*)(id_t, SEL_T))objc_msgSend)(
                             md, S("timeIntervalSince1970")) : 0;
    }
}
static void wuiEmitMediaList(const char *kind, long auth,
                             const char *itemsJS) {
    char head[220];
    snprintf(head, sizeof(head),
             "window.__onNativeMediaList&&window.__onNativeMediaList("
             "{kind:\"%s\",auth:%ld,items:[", kind, auth);
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap, head)
          && wuiBufAdd(&js, &len, &cap, itemsJS)
          && wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
}
static void wuiMediaListFiles(void) {
    g_wuiFileN = 0;
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents", g_root);
    wuiScanFiles(dir, 3);
    for (int i = 0; i < g_wuiFileN; i++)
        for (int j = i + 1; j < g_wuiFileN; j++)
            if (g_wuiFiles[j].mtime > g_wuiFiles[i].mtime) {
                WuiFileItem t = g_wuiFiles[i];
                g_wuiFiles[i] = g_wuiFiles[j]; g_wuiFiles[j] = t;
            }
    char *items = NULL; size_t len = 0, cap = 0; int ok = 1;
    int lim = g_wuiFileN < 60 ? g_wuiFileN : 60;
    for (int i = 0; i < lim && ok; i++) {
        char ep[MAX_PATH * 2], en[400], item[MAX_PATH * 2 + 520];
        wuiJsonEscape(ep, sizeof(ep), g_wuiFiles[i].path);
        wuiJsonEscape(en, sizeof(en), g_wuiFiles[i].name);
        snprintf(item, sizeof(item),
                 "%s{\"id\":\"%s\",\"name\":\"%s\",\"size\":%lld}",
                 i ? "," : "", ep, en, g_wuiFiles[i].size);
        ok = wuiBufAdd(&items, &len, &cap, item);
    }
    wuiEmitMediaList("file", 3, items ? items : "");
    free(items);
    crumbLog("webui chatMediaList file n=%d webui.chat", lim);
}
static void wuiMediaListPhotos(const char *kind) {
    dlopen("/System/Library/Frameworks/Photos.framework/Photos",
           RTLD_NOW_LAZY);
    id_t libCls = K("PHPhotoLibrary");
    long auth = 0;
    if (libCls && respondsTo(libCls, "authorizationStatusForAccessLevel:"))
        auth = (long)((long (*)(id_t, SEL_T, long))objc_msgSend)(
            libCls, S("authorizationStatusForAccessLevel:"), 2L);
    if (auth == 0 && libCls &&
        respondsTo(libCls, "requestAuthorizationForAccessLevel:handler:")) {
        char *kindCopy = dbDup(kind);
        void (^handler)(long) = ^(long st) {
            refMain(^(void) {
                if (st == 3 || st == 4) wuiMediaListPhotos(kindCopy);
                else wuiEmitMediaList(kindCopy, st, "");
                free(kindCopy);
            });
        };
        ((void (*)(id_t, SEL_T, long, void *))objc_msgSend)(
            libCls, S("requestAuthorizationForAccessLevel:handler:"),
            2L, _Block_copy(handler));
        return;
    }
    if (auth != 3 && auth != 4) { wuiEmitMediaList(kind, auth, ""); return; }
    id_t assetCls = K("PHAsset");
    id_t optCls = K("PHFetchOptions");
    id_t opt = optCls ? m0(m0(optCls, "alloc"), "init") : NULL;
    long mediaType = !strcmp(kind, "video") ? 2L : 1L;
    if (opt) {
        if (respondsTo(opt, "setFetchLimit:"))
            v1Long(opt, "setFetchLimit:", 48);
        id_t sdCls = K("NSSortDescriptor");
        if (sdCls && respondsTo(opt, "setSortDescriptors:")) {
            id_t sd = ((id_t (*)(id_t, SEL_T, id_t, int))objc_msgSend)(
                sdCls, S("sortDescriptorWithKey:ascending:"),
                ns("creationDate"), 0);
            if (sd) { id_t arr[1] = { sd };
                      v1(opt, "setSortDescriptors:", arrOf(arr, 1)); }
        }
    }
    id_t result = assetCls
        ? ((id_t (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
              assetCls, S("fetchAssetsWithMediaType:options:"),
              mediaType, opt)
        : NULL;
    unsigned long total = result ? countOf(result) : 0;
    id_t mgrCls = K("PHImageManager");
    id_t mgr = mgrCls ? m0(mgrCls, "defaultManager") : NULL;
    id_t roptCls = K("PHImageRequestOptions");
    id_t ropt = roptCls ? m0(m0(roptCls, "alloc"), "init") : NULL;
    if (ropt) {
        if (respondsTo(ropt, "setSynchronous:"))
            vBool(ropt, "setSynchronous:", 1);
        if (respondsTo(ropt, "setResizeMode:"))
            v1Long(ropt, "setResizeMode:", 1);
        if (respondsTo(ropt, "setDeliveryMode:"))
            v1Long(ropt, "setDeliveryMode:", 2);
    }
    char *items = NULL; size_t len = 0, cap = 0; int ok = 1, emitted = 0;
    for (unsigned long i = 0; i < total && ok; i++) {
        id_t asset = atIndex(result, i);
        if (!asset) continue;
        const char *aid = refAssetId(asset);
        if (!aid[0]) continue;
        __block id_t thumb = NULL;
        if (mgr && respondsTo(mgr,
                "requestImageForAsset:targetSize:contentMode:options:resultHandler:")) {
            void (^h)(id_t, id_t) = ^(id_t img, id_t info) {
                (void)info;
                if (img) thumb = m0(img, "retain");
            };
            ((long (*)(id_t, SEL_T, id_t, CGSize_t, long, id_t, void *))
                objc_msgSend)(mgr,
                S("requestImageForAsset:targetSize:contentMode:options:resultHandler:"),
                asset, (CGSize_t){144, 144}, 2L, ropt, _Block_copy(h));
        }
        char *b64 = NULL;
        if (thumb) {
            id_t data = UIImageJPEGRepresentation(thumb, 0.62);
            if (data && respondsTo(data, "base64EncodedStringWithOptions:")) {
                id_t s = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
                    data, S("base64EncodedStringWithOptions:"), 0UL);
                if (s && utf8(s)[0]) b64 = dbDup(utf8(s));
            }
            v0(thumb, "release");
        }
        double dur = mediaType == 2 && respondsTo(asset, "duration")
            ? ((double (*)(id_t, SEL_T))objc_msgSend)(asset, S("duration"))
            : 0;
        char ea[512];
        wuiJsonEscape(ea, sizeof(ea), aid);
        char head[640];
        snprintf(head, sizeof(head),
                 "%s{\"id\":\"%s\",\"name\":\"%s\",\"dur\":%.0f,\"thumb\":\"%s",
                 emitted ? "," : "", ea,
                 mediaType == 2 ? "视频" : "照片", dur,
                 b64 ? "data:image/jpeg;base64," : "");
        ok = wuiBufAdd(&items, &len, &cap, head)
          && (!b64 || wuiBufAdd(&items, &len, &cap, b64))
          && wuiBufAdd(&items, &len, &cap, "\"}");
        free(b64);
        emitted++;
    }
    wuiEmitMediaList(kind, auth, items ? items : "");
    free(items);
    crumbLog("webui chatMediaList %s n=%d auth=%ld webui.chat",
             kind, emitted, auth);
}
static void wuiMediaList(id_t body) {
    const char *kk[1] = { "kind" };
    const char *kind = wuiGetStr(body, kk, 1);
    if (!kind) kind = "image";
    if (!strcmp(kind, "file")) wuiMediaListFiles();
    else wuiMediaListPhotos(!strcmp(kind, "video") ? "video" : "image");
}
static int g_wuiMediaAddLeft, g_wuiMediaAddOk;
static void wuiMediaAddDoneOne(int ok) {
    if (ok) g_wuiMediaAddOk++;
    if (--g_wuiMediaAddLeft > 0) { wuiEmitTray(); return; }
    wuiEmitTray();
    if (g_wuiMediaAddOk > 0) {
        char t[80];
        snprintf(t, sizeof(t), "已加入 %d 个附件，点发送即可",
                 g_wuiMediaAddOk);
        wuiToast(t);
    } else wuiToast("没能加入附件（可能在 iCloud 未下载或过大）");
}
static void wuiMediaAdd(id_t body) {
    const char *kk[1] = { "kind" };
    const char *kind = wuiGetStr(body, kk, 1);
    if (!kind) kind = "image";
    id_t ids = wuiGet(body, "ids");
    unsigned long n = ids && isKindOf(ids, "NSArray") ? countOf(ids) : 0;
    if (!n) { wuiToast("先选择要添加的内容"); return; }
    if (n > 10) n = 10;
    g_wuiMediaAddLeft = (int)n; g_wuiMediaAddOk = 0;
    static char dir[MAX_PATH]; /* 静态:异步 block 内引用,栈数组不可捕获 */
    snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
    dbMkdirs(dir);
    for (unsigned long i = 0; i < n; i++) {
        const char *idStr = utf8(atIndex(ids, i));
        if (!idStr || !idStr[0]) { wuiMediaAddDoneOne(0); continue; }
        if (!strcmp(kind, "file")) {
            char prefix[MAX_PATH];
            snprintf(prefix, sizeof(prefix), "%s/Documents/", g_root);
            int before = g_dbTrayN;
            if (!strncmp(idStr, prefix, strlen(prefix)) &&
                !strstr(idStr, ".."))
                musePickedURL(m1(K("NSURL"), "fileURLWithPath:",
                                 ns(idStr)));
            wuiMediaAddDoneOne(g_dbTrayN > before);
            continue;
        }
        dlopen("/System/Library/Frameworks/Photos.framework/Photos",
               RTLD_NOW_LAZY);
        id_t assetCls = K("PHAsset");
        id_t idArr[1] = { ns(idStr) };
        id_t result = assetCls
            ? m2(assetCls, "fetchAssetsWithLocalIdentifiers:options:",
                 arrOf(idArr, 1), NULL)
            : NULL;
        id_t asset = result && countOf(result) ? atIndex(result, 0) : NULL;
        id_t mgrCls = K("PHImageManager");
        id_t mgr = mgrCls ? m0(mgrCls, "defaultManager") : NULL;
        if (!asset || !mgr) { wuiMediaAddDoneOne(0); continue; }
        asset = m0(asset, "retain");
        if (!strcmp(kind, "video")) {
            id_t voptCls = K("PHVideoRequestOptions");
            id_t vopt = voptCls ? m0(m0(voptCls, "alloc"), "init") : NULL;
            if (vopt && respondsTo(vopt, "setNetworkAccessAllowed:"))
                vBool(vopt, "setNetworkAccessAllowed:", 1);
            void (^h)(id_t, id_t, id_t) = ^(id_t av, id_t audioMix, id_t info) {
                (void)audioMix; (void)info;
                const char *src = NULL;
                if (av && respondsTo(av, "URL"))
                    src = utf8(m0(m0(av, "URL"), "path"));
                char *srcCopy = src ? dbDup(src) : NULL;
                refMain(^(void) {
                    int ok = 0;
                    if (srcCopy) {
                        char dst[MAX_PATH];
                        snprintf(dst, sizeof(dst), "%s/video-%ld.mov",
                                 dir, (long)(dbNow() * 1000.0) % 100000000L);
                        id_t fm = m0(K("NSFileManager"), "defaultManager");
                        if (m3(fm, "copyItemAtPath:toPath:error:",
                               ns(srcCopy), ns(dst), NULL)) {
                            int before = g_dbTrayN;
                            musePickedURL(m1(K("NSURL"),
                                "fileURLWithPath:", ns(dst)));
                            ok = g_dbTrayN > before;
                        }
                    }
                    free(srcCopy);
                    v0(asset, "release");
                    wuiMediaAddDoneOne(ok);
                });
            };
            ((long (*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
                mgr, S("requestAVAssetForVideo:options:resultHandler:"),
                asset, vopt, _Block_copy(h));
        } else {
            id_t optCls = K("PHImageRequestOptions");
            id_t opt = optCls ? m0(m0(optCls, "alloc"), "init") : NULL;
            if (opt) {
                if (respondsTo(opt, "setNetworkAccessAllowed:"))
                    vBool(opt, "setNetworkAccessAllowed:", 1);
                if (respondsTo(opt, "setDeliveryMode:"))
                    v1Long(opt, "setDeliveryMode:", 1);
            }
            void (^h)(id_t, id_t, long, id_t) =
                ^(id_t data, id_t uti, long orient, id_t info) {
                (void)orient; (void)info;
                id_t dataCopy = data ? m0(data, "retain") : NULL;
                char ext[8];
                snprintf(ext, sizeof(ext), "%s", refExtForUTI(utf8(uti)));
                char *extCopy = dbDup(ext);
                refMain(^(void) {
                    int ok = 0;
                    if (dataCopy && lengthOf(dataCopy) > 0) {
                        char dst[MAX_PATH];
                        snprintf(dst, sizeof(dst), "%s/photo-%ld.%s",
                                 dir,
                                 (long)(dbNow() * 1000.0) % 100000000L,
                                 extCopy);
                        if (m2(dataCopy, "writeToFile:atomically:",
                               ns(dst), (id_t)1)) {
                            int before = g_dbTrayN;
                            musePickedURL(m1(K("NSURL"),
                                "fileURLWithPath:", ns(dst)));
                            ok = g_dbTrayN > before;
                        }
                    }
                    if (dataCopy) v0(dataCopy, "release");
                    free(extCopy);
                    v0(asset, "release");
                    wuiMediaAddDoneOne(ok);
                });
            };
            ((long (*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
                mgr,
                S("requestImageDataAndOrientationForAsset:options:resultHandler:"),
                asset, opt, _Block_copy(h));
        }
    }
    crumbLog("webui chatMediaAdd kind=%s n=%lu webui.chat", kind, n);
}
/* ---------- Chat 附件/开关/账号/登录 ---------- */
static void wuiChatAttach(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *kk[2] = { "kind", "type" };
    const char *kind = wuiGetStr(body, kk, 2);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    if (!kind) kind = "";
    /* 先切到该 AI(托盘是全局一份,发送对象与附件选择同 AI),
       面板/选择器盖网页:清通用宿主态保 ctlConnectedCard 宿主
       回 root。tick 监视托盘签名变化注入 __onNativeTray。 */
    wuiChatEnsureAI(idx);
    wuiPrepNativePanel("chatAttach");
    crumbLog("webui chatAttach kind=%s ai=%s tray=%d webui.chat",
             kind, daKeyOf(idx), g_dbTrayN);
    if (!strcmp(kind, "sendLib") || !strcmp(kind, "idLib") ||
        !strcmp(kind, "library"))
        dbIdMenuShow();            /* 36b 发送 ID 库面板 */
    else if (!strcmp(kind, "image") || !strcmp(kind, "photo"))
        dbOpenPhotoPicker(1);      /* 36 相册选图(只图)进托盘 */
    else if (!strcmp(kind, "file"))
        dbFileShow(NULL);          /* 36 自绘文件浏览器进托盘 */
    else if (!strcmp(kind, "camera"))
        dbCamShow(NULL, 0);        /* build408 自建取景展开,非系统相机 */
    else if (!strcmp(kind, "videoRec") || !strcmp(kind, "record"))
        dbCamShow(NULL, 1);        /* build408 自建取景录像 */
    else { wuiUnavailable("chatAttach.kind"); return; }
    wuiEmitTray();   /* 先回当前托盘,选完 tick 再推变化 */
}
static void wuiEmitToggle(int idx, id_t vc) {
    int thinking = vc && mBool0(vc, "hostThinkingOn") ? 1 : 0;
    int web = vc && mBool0(vc, "hostWebOn") ? 1 : 0;
    char js[220];
    snprintf(js, sizeof(js),
             "window.__onNativeToggle&&window.__onNativeToggle("
             "{ai:%d,thinking:%s,web:%s,webSearch:%s});",
             idx, thinking ? "true" : "false",
             web ? "true" : "false", web ? "true" : "false");
    wuiEval(js);
}
static void wuiChatToggle(id_t body, int setIt) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) { wuiToast("AI 核心没起来"); return; }
    if (setIt) {
        const char *nk[2] = { "name", "toggle" };
        const char *name = wuiGetStr(body, nk, 2);
        const char *ok3[2] = { "on", "value" };
        int on = wuiGetBool(body, ok3, 2, -1);
        const char *mapped = NULL;
        if (name && !strcmp(name, "thinking")) mapped = "thinking";
        else if (name && (!strcmp(name, "webSearch") ||
                          !strcmp(name, "web"))) mapped = "webSearch";
        if (!mapped || on < 0) {
            crumbLog("webui chatToggle 参数不对 name=%s on=%d webui.chat",
                     name ? name : "-", on);
            wuiUnavailable("chatToggle.name");
            wuiEmitToggle(idx, vc);
            return;
        }
        /* dualchat hostSetToggle:on: 只认 thinking/webSearch */
        ((void (*)(id_t, SEL_T, id_t, signed char))objc_msgSend)(
            vc, S("hostSetToggle:on:"), ns(mapped), (signed char)on);
        daToggleCapsulesRefresh();   /* 原生快捷栏开关胶囊同步 */
        crumbLog("webui chatToggle ai=%s %s=%d webui.chat",
                 daKeyOf(idx), mapped, on);
    }
    wuiEmitToggle(idx, vc);
}
static void wuiEmitAccount(void) {
    aiUnreadLoad();
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap,
                       "window.__onNativeAccount&&window.__onNativeAccount({ais:[");
    for (int i = 0; ok && i < 7; i++) {
        id_t vc = g_daVC[i];   /* 没建过的 AI 不为查状态而建:known=false */
        int known = vc && mBool0(vc, "loggedInKnown") ? 1 : 0;
        int logged = vc && known && mBool0(vc, "loggedIn") ? 1 : 0;
        char item[160];
        snprintf(item, sizeof(item),
                 "%s{\"idx\":%d,\"known\":%s,\"loggedIn\":%s,\"unread\":%d}",
                 i ? "," : "", i, known ? "true" : "false",
                 logged ? "true" : "false",
                 g_aiUnread[i] < 0 ? 0 : g_aiUnread[i]);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
}

/* DawnUI 全屏层(登录/扫码)进出:展开弹簧上滑淡入(damping 0.68
   同 --dawn-spring),关闭 dawn-exit 加速下滑淡出;全程 28 连续
   圆角裁切无矩形角。RM 只静态淡化。退场期容器保持交互拦截,
   点按不穿透下层;done 在动画完成才移除/释放。 */
static void wuiDawnRound(id_t box) {
    if (!box) return;
    vBool(box, "setClipsToBounds:", 1);
    id_t l = m0(box, "layer");
    if (l) { mD(l, "setCornerRadius:", 28.0);
             if (respondsTo(l, "setCornerCurve:"))
                 v1(l, "setCornerCurve:", ns("continuous"));
             vBool(l, "setMasksToBounds:", 1); }
}
static void wuiDawnIn(id_t box) {
    if (!box) return;
    wuiDawnRound(box);
    int rm = UIAccessibilityIsReduceMotionEnabled();
    CGAffine_t from = {1, 0, 0, 1, 0, rm ? 0.0 : 40.0};
    CGAffine_t to = {1, 0, 0, 1, 0, 0};
    ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box, S("setTransform:"), from);
    mD(box, "setAlpha:", 0.0);
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls,
        "animateWithDuration:delay:usingSpringWithDamping:"
        "initialSpringVelocity:options:animations:completion:")) {
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box, S("setTransform:"), to);
        mD(box, "setAlpha:", 1.0);
        return;
    }
    void (^anim)(void) = ^{
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box, S("setTransform:"), to);
        mD(box, "setAlpha:", 1.0); };
    void *ca = _Block_copy(anim);
    ((void(*)(id_t,SEL_T,double,double,double,double,unsigned long,
              void*,void*))objc_msgSend)(
        cls, S("animateWithDuration:delay:usingSpringWithDamping:"
               "initialSpringVelocity:options:animations:completion:"),
        rm ? 0.18 : 0.42, 0.0, rm ? 1.0 : CE_DAWN_DAMPING, 0.35,
        (1UL<<1)|(1UL<<2), ca, NULL);
    _Block_release(ca);
}
static void wuiDawnOut(id_t box, void (^done)(void)) {
    if (!box) { if (done) done(); return; }
    wuiDawnRound(box);
    int rm = UIAccessibilityIsReduceMotionEnabled();
    id_t cls = K("UIView");
    if (!cls || !respondsTo(cls,
        "animateWithDuration:delay:options:animations:completion:")) {
        if (done) done();
        return;
    }
    void (^anim)(void) = ^{
        CGAffine_t tr = {1, 0, 0, 1, 0, rm ? 0.0 : 40.0};
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box, S("setTransform:"), tr);
        mD(box, "setAlpha:", 0.0); };
    void (^comp)(signed char) = ^(signed char fin) {
        (void)fin; if (done) done(); };
    void *ca = _Block_copy(anim), *cc = _Block_copy(comp);
    ((void(*)(id_t,SEL_T,double,double,unsigned long,void*,void*))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        rm ? 0.18 : 0.34, 0.0,
        (1UL<<16)|(1UL<<2),   /* dawn-exit 近似 easeIn 加速离场 */
        ca, cc);
    _Block_release(ca); _Block_release(cc);
}
/* chatLogin:把该 AI 的 DA VC view 重挂进 root 最上层容器(盖
   webui),hostShowWebLayer 展开其登录网页;容器带「收起」钮。
   风险评估:VC view 本在 g_musePage(网页下)保活,重挂只是换
   superview+frame,bridge 的 WKWebView 是 VC view 子视图随迁,
   登录态/刮取不中断;收起时 hostHideWebLayer 后 daCoreMountChat
   把 view 挂回 Chat 页(其 freshMount 判定 superview 不符会
   重新 add+接手势?手势只接一次由 mountedView 静态守卫——
   重挂回 musePage 时 freshMount 因 superview 已是 musePage
   且 mountedView 同 view 而为假,手势不重复接,原手势仍在
   view 上随迁,无碍)。绝不藏 webui 露旧五页:容器不透明盖满,
   收起后底下仍是 webui。 */
static void wuiLoginClose(void) {
    if (!g_wuiLoginBox) return;
    int idx = g_wuiLoginAI;
    id_t vc = (idx >= 0 && idx < 7) ? g_daVC[idx] : NULL;
    if (vc) v0(vc, "hostHideWebLayer");
    g_dbWebVisible = 0;
    g_daWebAuto = 0;
    id_t box = g_wuiLoginBox;
    g_wuiLoginBox = NULL;
    g_wuiLoginAI = -1;
    v0(box, "retain");   /* 退场动画期保活,done 配平 */
    /* DawnUI 关闭:dawn-exit 下滑淡出完才移除;退场期容器仍拦截
       触摸不穿透。期间新开登录层则不抢挂 VC view(新层已接管)。 */
    wuiDawnOut(box, ^{
        v0(box, "removeFromSuperview");
        v0(box, "release");
        v0(box, "release");
        if (!g_wuiLoginBox) daCoreMountChat();   /* VC view 挂回原生 Chat 页保活 */
    });
    crumbLog("webui chatLogin 收起 ai=%d webui.login", idx);
    wuiEmitAccount();
}
static void wuiOnLoginCloseTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    wuiLoginClose();
}
static void wuiChatLogin(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    if (!g_rootView) { wuiToast("界面还没就绪,稍后再试"); return; }
    if (g_wuiLoginBox && g_wuiLoginAI == idx) {
        v1(g_rootView, "bringSubviewToFront:", g_wuiLoginBox);
        return;
    }
    if (g_wuiLoginBox) wuiLoginClose();   /* 换 AI 先收旧容器 */
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) { wuiToast("AI 核心没起来"); return; }
    id_t view = m0(vc, "view");
    if (!view) { wuiToast("AI 核心没起来"); return; }
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t box = initFrame(C("UIView"), RECT(0, 0, W, H));
    if (!box) { wuiToast("登录层没能打开,稍后再试"); return; }
    v1(box, "setBackgroundColor:", ceSoft());
    v0(box, "retain");
    g_wuiLoginBox = box;
    g_wuiLoginAI = idx;
    /* VC view 整框进容器;hostShowWebLayer 按 VC bounds+inset
       展开网页窗。inset 给顶栏(标题+收起)与底部留位。 */
    vR(view, "setFrame:", RECT(0, 0, W, H));
    vBool(view, "setHidden:", 0);
    v1(box, "addSubview:", view);
    ((void (*)(id_t, SEL_T, double, double))objc_msgSend)(
        vc, S("setHostTopInset:bottomInset:"),
        ceSafeTop() + 64.0, 24.0);
    /* 顶栏:AI 名 + 收起钮(恒在 VC view 之上) */
    char title[80];
    snprintf(title, sizeof(title), "%s 登录", aiCurName());
    newLabel(box, 20, ceSafeTop() + 14, W - 140, 28,
             title, 17.5, 0.36, ceInk());
    id_t closeBtn = btnGhost("收起", RECT(W - 92, ceSafeTop() + 10, 72, 36),
                             15.0);
    if (closeBtn) {
        v1(closeBtn, "setAccessibilityLabel:", ns("收起登录层"));
        vTarget(closeBtn, "addTarget:action:forControlEvents:",
                g_wuiBridge, S("wuiLoginCloseTap:"),
                BTN_EVENT_TOUCH_UP);
        v1(box, "addSubview:", closeBtn);
    }
    v1(g_rootView, "addSubview:", box);   /* 后加恒在 webui 之上 */
    g_dbWebVisible = 1;
    g_daWebAuto = 0;
    v0(vc, "hostShowWebLayer");
    if (closeBtn) v1(box, "bringSubviewToFront:", closeBtn);
    wuiDawnIn(box);   /* DawnUI 展开弹簧+圆角裁切 */
    crumbLog("webui chatLogin 展开 ai=%s webui.login", daKeyOf(idx));
}
/* build407 官方音乐网页版内嵌:用户在官方页自己登录,本 App 不收集
   密码、不注入脚本读凭据;全屏 WKWebView 可滚动,顶栏独立在网页
   之外(不遮登录按钮),无遮罩。仅白名单官方域名。 */
/* build408 DawnUI 动画:顶部两钮按压 squash、界面进入弹簧上滑、
   关闭下滑淡出(与快捷面板/ID库操作栏同一套 tide 时长) */
static void wuiAnimView(id_t view,double dur,double damping,
                        CGAffine_t tr,double alpha,void (^done)(void)){
    if(view&&UIAccessibilityIsReduceMotionEnabled()){
        /* RM 只静态淡化:变换直达终态,alpha 短淡 */
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
            view,S("setTransform:"),tr);
        id_t clsRM=K("UIView");
        if(clsRM&&respondsTo(clsRM,
            "animateWithDuration:delay:options:animations:completion:")){
            void (^animRM)(void)=^{ mD(view,"setAlpha:",alpha); };
            void (^compRM)(signed char)=^(signed char fin){
                (void)fin; if(done)done(); };
            void *caRM=_Block_copy(animRM),*ccRM=_Block_copy(compRM);
            ((void(*)(id_t,SEL_T,double,double,unsigned long,
                      void*,void*))objc_msgSend)(
                clsRM,S("animateWithDuration:delay:options:"
                        "animations:completion:"),
                0.18,0.0,(2UL<<16)|(1UL<<2),caRM,ccRM);
            _Block_release(caRM);_Block_release(ccRM);
        } else { mD(view,"setAlpha:",alpha); if(done)done(); }
        return;
    }
    id_t cls=K("UIView");
    if(!view||!cls||!respondsTo(cls,
        "animateWithDuration:delay:usingSpringWithDamping:"
        "initialSpringVelocity:options:animations:completion:")){
        if(view){((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
                     view,S("setTransform:"),tr);
                 mD(view,"setAlpha:",alpha);}
        if(done)done(); return;
    }
    void (^anim)(void)=^{
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
            view,S("setTransform:"),tr);
        mD(view,"setAlpha:",alpha);};
    void (^comp)(signed char)=^(signed char fin){(void)fin;if(done)done();};
    void *ca=_Block_copy(anim),*cc=_Block_copy(comp);
    ((void(*)(id_t,SEL_T,double,double,double,double,unsigned long,
              void*,void*))objc_msgSend)(
        cls,S("animateWithDuration:delay:usingSpringWithDamping:"
              "initialSpringVelocity:options:animations:completion:"),
        dur,0.0,damping,0.35,(1UL<<1)|(1UL<<2),ca,cc);
    _Block_release(ca);_Block_release(cc);
}
static void wuiOnMusicWebPressDown(id_t self,SEL_T cmd,id_t sender){
    (void)self;(void)cmd;
    CGAffine_t tr={0.9,0,0,0.9,0,0};
    wuiAnimView(sender,0.18,0.7,tr,0.85,NULL);}
static void wuiOnMusicWebPressUp(id_t self,SEL_T cmd,id_t sender){
    (void)self;(void)cmd;
    CGAffine_t tr={1,0,0,1,0,0};
    wuiAnimView(sender,0.34,0.55,tr,1.0,NULL);}
static void wuiEmitMusicWebState(const char *title){
    char et[256]; wuiJsonEscape(et,sizeof(et),title?title:"");
    char js[640];
    snprintf(js,sizeof(js),
        "window.__onNativeMusicWeb&&window.__onNativeMusicWeb("
        "{playing:%s,key:\"%s\",title:\"%s\"});",
        g_wuiMusicWebPlaying?"true":"false",g_wuiMusicWebKey,et);
    wuiEval(js);
}
/* build408 收起不中断:播放中收起=最小化(网页层保活继续播,
   顶部唱片转,点唱片回来);没在播收起=真关闭 */
static void wuiMusicWebMinimize(void){
    if(!g_wuiMusicWebBox)return;
    id_t box=g_wuiMusicWebBox;
    g_wuiMusicWebMinimized=1;
    vBool(box,"setUserInteractionEnabled:",0);
    wuiDawnOut(box,^{   /* DawnUI 关闭统一 dawn-exit */
        if(g_wuiMusicWebMinimized)vBool(box,"setHidden:",1);});
    wuiToast("已收起，顶部唱片继续转，点唱片回来");
    crumbLog("webui musicWeb 最小化 key=%s webui.musicweb",g_wuiMusicWebKey);
}
static void wuiMusicWebShow(void){
    if(!g_wuiMusicWebBox)return;
    id_t box=g_wuiMusicWebBox;
    g_wuiMusicWebMinimized=0;
    vBool(box,"setHidden:",0);
    vBool(box,"setUserInteractionEnabled:",1);
    if(g_rootView)v1(g_rootView,"bringSubviewToFront:",box);
    CGAffine_t from={0.98,0,0,0.98,0,28.0};
    CGAffine_t to={1,0,0,1,0,0};
    ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box,S("setTransform:"),from);
    mD(box,"setAlpha:",0.0);
    wuiAnimView(box,0.42,CE_DAWN_DAMPING,to,1.0,NULL);   /* DawnUI 展开弹簧 */
}
static void wuiMusicWebRestore(void){
    if(g_wuiMusicWebBox){wuiMusicWebShow();return;}
    wuiToast("网页版还没打开，先搜一首歌");
}
/* 轮询官方页 audio/video 播放态(只读播放状态,不碰账号凭据) */
static void wuiMusicWebPoll(void){
    if(!g_wuiMusicWeb||!g_wuiLoaded)return;
    if(++g_wuiMusicWebPollN%3)return; /* tick 0.4s -> 约1.2s 一查 */
    id_t web=g_wuiMusicWeb;
    void (^h)(id_t,id_t)=^(id_t res,id_t err){
        (void)err;
        const char *r=utf8(res);
        if(!r||!r[0])return;
        int playing=r[0]=='1';
        const char *title=strchr(r,'|');
        title=title?title+1:"";
        if(playing!=g_wuiMusicWebPlaying){
            g_wuiMusicWebPlaying=playing;
            wuiEmitMusicWebState(title);
            crumbLog("webui musicWeb 播放态=%d key=%s webui.musicweb",
                     playing,g_wuiMusicWebKey);
        }
    };
    ((void(*)(id_t,SEL_T,id_t,void*))objc_msgSend)(
        web,S("evaluateJavaScript:completionHandler:"),
        ns("(function(){var m=document.querySelectorAll('audio,video');"
           "for(var i=0;i<m.length;i++){if(!m[i].paused&&!m[i].ended"
           "&&m[i].readyState>2)return '1|'+document.title;}"
           "return '0|'+document.title;})()"),
        _Block_copy(h));
}
static void wuiMusicWebClose(void){
    if(!g_wuiMusicWebBox)return;
    id_t box=g_wuiMusicWebBox; g_wuiMusicWebBox=NULL; g_wuiMusicWeb=NULL;
    g_wuiMusicWebTitle=NULL; g_wuiMusicWebMinimized=0;
    if(g_wuiMusicWebPlaying){g_wuiMusicWebPlaying=0;wuiEmitMusicWebState("");}
    vBool(box,"setUserInteractionEnabled:",0);
    CGAffine_t tr={0.98,0,0,0.98,0,28.0};
    wuiAnimView(box,0.34,1.0,tr,0.0,^{
        v0(box,"removeFromSuperview"); v0(box,"release");});
    crumbLog("webui musicWeb 收起 webui.musicweb");}
static void wuiOnMusicWebCloseTap(id_t self,SEL_T cmd,id_t sender){
    (void)self;(void)cmd;(void)sender;
    if(g_wuiMusicWebPlaying)wuiMusicWebMinimize();
    else wuiMusicWebClose();}
static void wuiOnMusicWebBackTap(id_t self,SEL_T cmd,id_t sender){
    (void)self;(void)cmd;(void)sender;
    if(g_wuiMusicWeb&&mBool0(g_wuiMusicWeb,"canGoBack"))v0(g_wuiMusicWeb,"goBack");}
static void wuiMusicWeb(id_t body){
    const char *kk[1]={"key"}; const char *key=wuiGetStr(body,kk,1);
    const char *qk[1]={"query"}; const char *query=wuiGetStr(body,qk,1);
    const char *url=NULL,*title=NULL; int desktop=0;
    char urlBuf[1024];
    /* build408 逐个适配:有移动版且能登录的保留移动版;
       QQ 移动版无登录按钮->桌面版;波点/汽水官方页以桌面版打开 */
    if(key&&!strcmp(key,"qq")){url="https://y.qq.com/";
        title="QQ音乐 · 右上角登录";desktop=1;}
    else if(key&&!strcmp(key,"netease")){url="https://music.163.com/";
        title="网易云音乐 网页版";}
    else if(key&&!strcmp(key,"kugou")){url="https://www.kugou.com/";
        title="酷狗音乐 网页版";}
    /* build411 波点/汽水官网只是下载页、无网页登录播放(已核实):
       波点->同属酷我的酷我网页版(右上角登录,手机号/QQ/微信/扫码);
       汽水->抖音网页版(汽水与抖音同一账号,扫码/手机号登录) */
    else if(key&&!strcmp(key,"bodian")){url="https://www.kuwo.cn/";
        title="波点·酷我网页版 · 右上角登录";desktop=1;}
    else if(key&&!strcmp(key,"qishui")){url="https://www.douyin.com/";
        title="汽水·抖音网页版 · 右上角登录";desktop=1;}
    else if(key&&!strcmp(key,"youtube")){url="https://music.youtube.com/";
        title="YouTube Music · 右上角登录";desktop=1;}
    if(!url){wuiToast("入口不对");return;}
    if(!g_rootView){wuiToast("界面还没就绪,稍后再试");return;}
    /* 搜歌直达官方搜索页(点歌即播,不进播放器界面) */
    if(query&&query[0]){
        id_t cs=m1(K("NSCharacterSet"),
            "characterSetWithCharactersInString:",
            ns("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
               "0123456789-._~"));
        id_t enc=cs?m1(ns(query),
            "stringByAddingPercentEncodingWithAllowedCharacters:",cs):NULL;
        const char *e=utf8(enc);
        if(e&&e[0]){
            if(!strcmp(key,"qq"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://y.qq.com/n/ryqq/search?w=%s",e);
            else if(!strcmp(key,"netease"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://music.163.com/#/search/m/?s=%s&type=1",e);
            else if(!strcmp(key,"kugou"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://m.kugou.com/search/list/%s",e);
            else if(!strcmp(key,"bodian"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://www.kuwo.cn/search/list?key=%s",e);
            else if(!strcmp(key,"qishui"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://www.douyin.com/search/%s?type=music",e);
            else if(!strcmp(key,"youtube"))
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://music.youtube.com/search?q=%s",e);
            else urlBuf[0]=0;
            if(urlBuf[0])url=urlBuf;
            else wuiToast("已打开官方网页版，在页内搜");
        }
    }
    snprintf(g_wuiMusicWebKey,sizeof(g_wuiMusicWebKey),"%s",key);
    /* 已有网页层(最小化/登录态都在):复用不重建,登录不丢 */
    if(g_wuiMusicWebBox&&g_wuiMusicWeb){
        if(g_wuiMusicWebTitle)v1(g_wuiMusicWebTitle,"setText:",ns(title));
        wuiMusicWebShow();
        id_t u2=m1(K("NSURL"),"URLWithString:",ns(url));
        id_t req2=u2?m1(K("NSURLRequest"),"requestWithURL:",u2):NULL;
        if(req2)v1(g_wuiMusicWeb,"loadRequest:",req2);
        crumbLog("webui musicWeb 复用 key=%s desktop=%d webui.musicweb",
                 key,desktop);
        return;
    }
    CGRect_t sb=screenBounds(); double W=sb.size.w,H=sb.size.h;
    double top=ceSafeTop()+56.0;
    id_t box=initFrame(C("UIView"),RECT(0,0,W,H));
    if(!box){wuiToast("网页层没能打开");return;}
    v1(box,"setBackgroundColor:",ceSoft()); v0(box,"retain");
    g_wuiMusicWebBox=box;
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit",2);
    id_t cfg=m0(m0(K("WKWebViewConfiguration"),"alloc"),"init");
    id_t prefs=cfg?m0(cfg,"preferences"):NULL;
    if(prefs&&respondsTo(prefs,"setJavaScriptEnabled:"))
        vBool(prefs,"setJavaScriptEnabled:",1);
    /* 媒体内联自动播放(官方页播放器需要) */
    if(cfg&&respondsTo(cfg,"setAllowsInlineMediaPlayback:"))
        vBool(cfg,"setAllowsInlineMediaPlayback:",1);
    if(cfg&&respondsTo(cfg,"setMediaTypesRequiringUserActionForPlayback:"))
        ((void(*)(id_t,SEL_T,unsigned long))objc_msgSend)(
            cfg,S("setMediaTypesRequiringUserActionForPlayback:"),0UL);
    id_t web=((id_t(*)(id_t,SEL_T,CGRect_t,id_t))objc_msgSend)(
        m0(K("WKWebView"),"alloc"),S("initWithFrame:configuration:"),
        RECT(0,top,W,H-top),cfg);
    if(cfg)v0(cfg,"release");
    if(!web){wuiMusicWebClose();wuiToast("网页层没能打开");return;}
    g_wuiMusicWeb=web;
    vBool(web,"setAllowsBackForwardNavigationGestures:",1);
    id_t sv=m0(web,"scrollView");
    if(sv){vBool(sv,"setScrollEnabled:",1);vBool(sv,"setBounces:",1);
        vBool(sv,"setShowsVerticalScrollIndicator:",1);
        if(desktop){ /* 桌面版可双指缩放,登录按钮滑得到点得中 */
            mD(sv,"setMinimumZoomScale:",0.3);
            mD(sv,"setMaximumZoomScale:",3.0);}}
    if(respondsTo(web,"setCustomUserAgent:"))
        v1(web,"setCustomUserAgent:",ns(desktop?
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
          "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 "
          "Safari/605.1.15":
          "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
          "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 "
          "Mobile/15E148 Safari/604.1"));
    v1(box,"addSubview:",web); v0(web,"release");
    /* 顶栏:返回/标题/收起,全在网页区域之外,不挡登录 */
    id_t backBtn=btnGhost("‹ 返回",RECT(12,ceSafeTop()+10,72,36),15.0);
    if(backBtn){vTarget(backBtn,"addTarget:action:forControlEvents:",
        g_wuiBridge,S("wuiMusicWebBackTap:"),BTN_EVENT_TOUCH_UP);
        vTarget(backBtn,"addTarget:action:forControlEvents:",
            g_wuiBridge,S("wuiMusicWebPressDown:"),1UL);
        vTarget(backBtn,"addTarget:action:forControlEvents:",
            g_wuiBridge,S("wuiMusicWebPressUp:"),64UL|128UL|256UL);
        v1(box,"addSubview:",backBtn);}
    g_wuiMusicWebTitle=newLabel(box,92,ceSafeTop()+14,W-184,28,title,16.5,0.36,ceInk());
    id_t closeBtn=btnGhost("收起",RECT(W-84,ceSafeTop()+10,72,36),15.0);
    if(closeBtn){v1(closeBtn,"setAccessibilityLabel:",ns("收起音乐网页版"));
        vTarget(closeBtn,"addTarget:action:forControlEvents:",
            g_wuiBridge,S("wuiMusicWebCloseTap:"),BTN_EVENT_TOUCH_UP);
        vTarget(closeBtn,"addTarget:action:forControlEvents:",
            g_wuiBridge,S("wuiMusicWebPressDown:"),1UL);
        vTarget(closeBtn,"addTarget:action:forControlEvents:",
            g_wuiBridge,S("wuiMusicWebPressUp:"),64UL|128UL|256UL);
        v1(box,"addSubview:",closeBtn);}
    v1(g_rootView,"addSubview:",box);
    {   /* 进入:DawnUI 弹簧上滑+淡入 */
        CGAffine_t from={0.98,0,0,0.98,0,28.0};
        CGAffine_t to={1,0,0,1,0,0};
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
            box,S("setTransform:"),from);
        mD(box,"setAlpha:",0.0);
        wuiAnimView(box,0.42,CE_DAWN_DAMPING,to,1.0,NULL);   /* DawnUI 展开弹簧 */
    }
    id_t u=m1(K("NSURL"),"URLWithString:",ns(url));
    id_t req=u?m1(K("NSURLRequest"),"requestWithURL:",u):NULL;
    if(req)v1(web,"loadRequest:",req);
    crumbLog("webui musicWeb 打开 key=%s desktop=%d webui.musicweb",key,desktop);
}

/* ===== 网页版抖音:AI 切换器入口,应用内 WKWebView 登录(不收集
   密码),不用节点。纯视频:注入样式隐藏抖音自身右侧操作、作者
   文案、顶栏与底栏,画面只剩视频。评论/私信/转发/拍·上传为
   按批准预览图自绘的独立界面(液态玻璃/主题色跟随/开关动画),
   数据从抖音网页 DOM 抓取驱动,抓不到诚实提示并保留原页面入口;
   边缘手势进入,双击点赞,上下滑换视频,左上角色下滑退出。
   登录弹窗出现时自动解除纯净显示登录界面。 ===== */
static const char *kDyScript =
"(function(){if(window.__dyUI)return;window.__dyUI=1;\n"
"/* ===== 抖音子界面(自绘):纯视频无覆盖,评论/私信/转发/拍·上传\n"
"   按批准预览图独立成屏,液态玻璃+主题色跟随;玻璃样式参数借鉴 Dou Lite(yc2334756386-tech/Dou-Lite,MIT):面板悬浮视频上透背景、半透明+边缘高光;数据全部从抖音\n"
"   网页 DOM 抓取/驱动,抓不到诚实提示并保留网页原页面入口。 ===== */\n"
"var CSS=[\n"
"\"html.dyPure header,html.dyPure nav{opacity:0!important;pointer-events:none!important}\",\n"
"\"html.dyPure aside,\",\n"
"\"html.dyPure [class*='right-container'],html.dyPure [class*='video-info'],\",\n"
"\"html.dyPure [class*='author-card'],html.dyPure [class*='bottom-bar'],\",\n"
"\"html.dyPure [class*='tab-bar'],html.dyPure [data-e2e='feed-active-video'] [class*='action'],\",\n"
"\"html.dyPure [class*='sidebar'],html.dyPure [class*='side-bar'],\",\n"
"\"html.dyPure [class*='left-nav'],html.dyPure [class*='xgplayer-controls'],\",\n"
"\"html.dyPure [class*='player-controls'],html.dyPure [class*='control-bar']\",\n"
"\"html.dyPure [class*='search'],html.dyPure [class*='Search']\",\n"
"\"{display:none!important}\",\n"
"\"html.dyPure{overflow:hidden!important;background:#000!important}\",\n"
/* build438:www.douyin.com 不认手机 UA,仍下发桌面侧栏+横屏
   letterbox;纯视频时把当前 video 钉满屏 cover,上下黑边和
   侧栏/底栏全盖掉(自绘子屏 z 更高,不受影响) */
"\"html.dyPure video.dyStage{position:fixed!important;inset:0!important;left:0!important;top:0!important;\",\n"
"\"width:100vw!important;height:100vh!important;height:100dvh!important;\",\n"
"\"min-width:100vw!important;min-height:100dvh!important;\",\n"
"\"object-fit:cover!important;z-index:2147482998!important;background:#000!important;\",\n"
"\"border-radius:0!important;clip-path:none!important;transform:none!important;\",\n"
"\"margin:0!important;padding:0!important;max-width:none!important;max-height:none!important}\",\n"
/* 祖先 transform/filter 会让 fixed 相对祖先定位,清掉才真满屏 */
"\"html.dyPure .dyChain{transform:none!important;filter:none!important;\",\n"
"\"will-change:auto!important;contain:none!important;overflow:visible!important;\",\n"
"\"clip-path:none!important;border-radius:0!important;perspective:none!important}\",\n"
"\"#dyHeart{position:fixed;left:50%;top:50%;transform:translate(-50%,-50%) scale(.4);\",\n"
"\"font-size:96px;color:#FE2C55;z-index:2147483001;pointer-events:none;opacity:0;\",\n"
"\"text-shadow:0 8px 32px rgba(0,0,0,.35);transition:all .45s cubic-bezier(.2,1.4,.4,1)}\",\n"
"\"#dyHeart.on{opacity:1;transform:translate(-50%,-50%) scale(1.15)}\",\n"
/* 未登录登录胶囊:右上角小胶囊,不挡视频主体 */
"\"#dyLoginBtn{position:fixed;right:14px;top:calc(env(safe-area-inset-top,0px) + 14px);\",\n"
"\"z-index:2147483001;height:38px;padding:0 18px;border-radius:999px;border:.5px solid rgba(255,255,255,.55);\",\n"
"\"background:linear-gradient(160deg,rgba(255,255,255,.42),rgba(255,255,255,.18) 55%,rgba(255,255,255,.30));\",\n"
"\"box-shadow:0 10px 28px rgba(0,0,0,.30),inset 0 1px 0 rgba(255,255,255,.9),inset 0 -1px 0 rgba(255,255,255,.3);\",\n"
"\"color:#fff;font:700 15px -apple-system,'PingFang SC',sans-serif;text-shadow:0 1px 6px rgba(0,0,0,.45);\",\n"
"\"display:none;cursor:pointer;transition:transform .18s cubic-bezier(.2,1.4,.4,1)}\",\n"
"\"#dyLoginBtn.on{display:block}\",\n"
"\"#dyLoginBtn:active{transform:scale(.94)}\",\n"
/* 返回/AI 切换钮:纯视频左上角,与右上登录胶囊同高同玻璃 */
"\"#dyBackBtn{position:fixed;left:14px;top:calc(env(safe-area-inset-top,0px) + 14px);\",\n"
"\"z-index:2147483001;height:38px;padding:0 14px 0 10px;border-radius:999px;border:.5px solid rgba(255,255,255,.55);\",\n"
"\"background:linear-gradient(160deg,rgba(255,255,255,.42),rgba(255,255,255,.18) 55%,rgba(255,255,255,.30));\",\n"
"\"box-shadow:0 10px 28px rgba(0,0,0,.30),inset 0 1px 0 rgba(255,255,255,.9),inset 0 -1px 0 rgba(255,255,255,.3);\",\n"
"\"color:#fff;font:700 15px -apple-system,'PingFang SC',sans-serif;text-shadow:0 1px 6px rgba(0,0,0,.45);\",\n"
"\"display:none;align-items:center;gap:2px;cursor:pointer;transition:transform .18s cubic-bezier(.2,1.4,.4,1)}\",\n"
"\"#dyBackBtn.on{display:flex}\",\n"
"\"#dyBackBtn:active{transform:scale(.94)}\",\n"
"\"#dyBackBtn svg{filter:drop-shadow(0 1px 4px rgba(0,0,0,.45))}\",\n"
"\"#dyUI{--dyAcc:#34c759;\",\n"
"\"--dyBg:color-mix(in srgb,var(--dyAcc) 7%,#f5f5f6);\",\n"
"\"--dyCard:color-mix(in srgb,var(--dyAcc) 3%,#ffffff);\",\n"
"\"--dyTx:color-mix(in srgb,var(--dyAcc) 14%,#17181c);\",\n"
"\"--dySub:color-mix(in srgb,var(--dyAcc) 20%,#767a80);\",\n"
"\"--dyLine:color-mix(in srgb,var(--dyAcc) 12%,#e6e7e9);\",\n"
"\"--dyChip:color-mix(in srgb,var(--dyAcc) 10%,#ececed);\",\n"
"\"--dyMat:linear-gradient(160deg,rgba(255,255,255,.66),rgba(255,255,255,.42) 55%,rgba(255,255,255,.52));\",\n"
"\"--dyMatBrd:rgba(255,255,255,.55);\",\n"
"\"--dyMatSh:0 18px 44px rgba(10,10,16,.28),inset 0 1px 0 rgba(255,255,255,.85),inset 0 -1px 0 rgba(255,255,255,.28),inset 1px 0 0 rgba(255,255,255,.35);\",\n"
"\"--dySheet:linear-gradient(165deg,rgba(255,255,255,.72),rgba(255,255,255,.50) 58%,rgba(255,255,255,.60));\",\n"
"\"position:fixed;inset:0;z-index:2147483000;display:flex;flex-direction:column;\",\n"
"\"font-family:-apple-system,'SF Pro Text','PingFang SC','Helvetica Neue',sans-serif;color:var(--dyTx);font-size:15px;\",\n"
"\"background:linear-gradient(180deg,rgba(10,10,16,.34),transparent 22%,transparent 74%,rgba(10,10,16,.30));\",\n"
"\"opacity:0;transition:opacity .3s ease,transform .42s cubic-bezier(.22,1.25,.36,1)}\",\n"
"\"#dyUI.dyDark{--dyBg:color-mix(in srgb,var(--dyAcc) 12%,#101012);\",\n"
"\"--dyCard:color-mix(in srgb,var(--dyAcc) 10%,#1b1b1e);\",\n"
"\"--dyTx:color-mix(in srgb,var(--dyAcc) 10%,#f2f2f4);\",\n"
"\"--dySub:color-mix(in srgb,var(--dyAcc) 18%,#9a9da3);\",\n"
"\"--dyLine:color-mix(in srgb,var(--dyAcc) 14%,#2b2b2f);\",\n"
"\"--dyChip:color-mix(in srgb,var(--dyAcc) 14%,#242428);\",\n"
"\"--dyMat:linear-gradient(160deg,rgba(44,44,50,.62),rgba(24,24,28,.48) 55%,rgba(36,36,42,.56));\",\n"
"\"--dyMatBrd:rgba(255,255,255,.14);\",\n"
"\"--dyMatSh:0 12px 36px rgba(0,0,0,.45),inset 0 1px 0 rgba(255,255,255,.14);\",\n"
"\"--dySheet:linear-gradient(165deg,rgba(52,52,58,.68),rgba(28,28,32,.54) 58%,rgba(42,42,48,.62))}\",\n"
"\"#dyUI.dyDark{background:linear-gradient(180deg,rgba(0,0,0,.42),transparent 22%,transparent 74%,rgba(0,0,0,.38))}\",\n"
"\"#dyUI.dyFromR{transform:translateX(46px) scale(.985)}\",\n"
"\"#dyUI.dyFromL{transform:translateX(-46px) scale(.985)}\",\n"
"\"#dyUI.dyFromB{transform:translateY(52px) scale(.985)}\",\n"
"\"#dyUI.dyFromT{transform:translateY(-52px) scale(.985)}\",\n"
"\"#dyUI.dyOn{opacity:1;transform:none}\",\n"
"\"#dyUI *{box-sizing:border-box;-webkit-tap-highlight-color:transparent}\",\n"
"\"#dyUI button{font:inherit;color:inherit;background:none;border:none;padding:0;cursor:pointer;\",\n"
"\"transition:transform .18s cubic-bezier(.2,1.4,.4,1)}\",\n"
"\"#dyUI button:active{transform:scale(.94)}\",\n"
"\".dyGlass{background:var(--dyMat);border:.5px solid var(--dyMatBrd);border-radius:32px;box-shadow:var(--dyMatSh);\",\n"
"\"-webkit-backdrop-filter:blur(28px) saturate(1.9) brightness(1.06);backdrop-filter:blur(28px) saturate(1.9) brightness(1.06)}\",\n"
"\".dyHead{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;gap:9px;\",\n"
"\"padding:calc(env(safe-area-inset-top,0px) + 8px) 12px 8px}\",\n"
"\".dyTitle{color:#fff;text-shadow:0 1px 8px rgba(0,0,0,.45);font-size:16px;font-weight:800;line-height:1.2;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}\",\n"
"\".dyTitle small{display:block;font-size:12px;font-weight:500;color:rgba(255,255,255,.78);margin-top:1px}\",\n"
"\".dyIconBtn{width:44px;height:44px;border-radius:50%;display:grid;place-items:center;font-size:20px}\",\n"
"\".dyHead .dyIconBtn{background:var(--dyMat);border:.5px solid var(--dyMatBrd);box-shadow:var(--dyMatSh);-webkit-backdrop-filter:blur(24px) saturate(1.9);backdrop-filter:blur(24px) saturate(1.9)}\",\n"
"\".dyBody{flex:1;min-height:0;overflow-y:auto;padding:4px 12px 14px;-webkit-overflow-scrolling:touch}\",\n"
"\".dyCard{margin:10px 0;padding:6px 20px;background:var(--dySheet)}\",\n"
"\".dyRow{display:flex;align-items:center;gap:12px;width:100%;text-align:left;min-height:64px;\",\n"
"\"padding:10px 0;position:relative;animation:dyRowIn .4s cubic-bezier(.22,1.1,.36,1) both}\",\n"
"\".dyRow+.dyRow::before{content:'';position:absolute;left:0;right:0;top:0;height:.5px;background:var(--dyLine)}\",\n"
"\"@keyframes dyRowIn{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}\",\n"
"\".dyAva{width:44px;height:44px;border-radius:50%;object-fit:cover;flex:none;background:var(--dyChip)}\",\n"
"\".dyAvaFb{display:grid;place-items:center;color:#fff;font-weight:700;font-size:17px}\",\n"
"\".dyMain{flex:1;min-width:0}\",\n"
"\".dyName{font-size:14.5px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}\",\n"
"\".dyPrev{font-size:12px;color:var(--dySub);margin-top:1px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}\",\n"
"\".dyMeta{flex:none;text-align:right;font-size:12px;color:var(--dySub)}\",\n"
"\".dyBadge{display:inline-grid;place-items:center;min-width:19px;height:19px;padding:0 5px;margin-top:5px;\",\n"
"\"border-radius:999px;background:#FE2C55;color:#fff;font-size:11px;font-weight:700}\",\n"
"\".dyHeart{flex:none;width:44px;min-height:44px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:1px;color:#FE2C55}\",\n"
"\".dyHeart small{color:var(--dySub);font-size:11px}\",\n"
"\".dySearch{margin:6px 0 2px;height:44px;border-radius:999px;display:flex;align-items:center;padding:0 14px}\",\n"
"\".dySearch input{flex:1;border:none;outline:none;background:none;font-size:15px;color:var(--dyTx)}\",\n"
"\".dyFoot{margin:auto 12px calc(env(safe-area-inset-bottom,0px) + 8px);border-radius:30px;\",\n"
"\"display:flex;align-items:center;gap:7px;padding:6px}\",\n"
"\".dyFoot input{flex:1;min-width:0;border:none;outline:none;background:none;font-size:15px;line-height:1.4;padding:8px 2px 8px 10px;color:var(--dyTx)}\",\n"
"\".dyFoot input::placeholder{color:var(--dySub)}\",\n"
"\".dySend{flex:none;width:44px;height:44px;border-radius:50%;display:grid;place-items:center;background:var(--dyAcc);\",\n"
"\"color:#fff;font-size:18px;box-shadow:0 5px 14px color-mix(in srgb,var(--dyAcc) 50%,transparent)}\",\n"
"\".dyEmpty{margin:26px 0;padding:26px 20px;text-align:center;color:var(--dySub);font-size:14.5px;line-height:1.6}\",\n"
"\".dyEmpty b{display:block;color:var(--dyTx);font-size:16px;margin-bottom:6px}\",\n"
"\".dyOrig{margin-top:16px;min-height:48px;padding:12px 18px;border-radius:999px;background:var(--dyAcc);color:#fff;font-weight:700;box-shadow:0 8px 22px rgba(70,70,80,.12),inset 0 1px 0 rgba(255,255,255,.35)}\",\n"
"\".dyLoading{padding:44px 0;text-align:center;color:var(--dySub);font-size:14px}\",\n"
"\".dySecT{margin:18px 2px 10px;font-size:18px;font-weight:700;color:#fff;text-shadow:0 1px 8px rgba(0,0,0,.45)}\",\n"
"\".dyFriends{display:flex;gap:14px;padding:2px 2px 6px;overflow-x:auto}\",\n"
"\".dyFriend{flex:none;width:58px;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12.5px;color:#fff;text-shadow:0 1px 6px rgba(0,0,0,.5)}\",\n"
"\".dyFriend .dyAva{width:50px;height:50px}\",\n"
"\".dyFriend.sel .dyAva{box-shadow:0 0 0 2.5px var(--dyAcc)}\",\n"
"\".dyAct{display:flex;align-items:center;gap:12px;width:100%;text-align:left;min-height:64px;padding:10px 0;position:relative}\",\n"
"\".dyAct+.dyAct::before{content:'';position:absolute;left:0;right:0;top:0;height:.5px;background:var(--dyLine)}\",\n"
"\".dyActIc{width:40px;height:40px;border-radius:50%;flex:none;display:grid;place-items:center;font-size:17px;\",\n"
"\"background:var(--dyChip);color:var(--dyTx)}\",\n"
"\".dyVid{display:flex;gap:14px;margin:10px 0;padding:16px;align-items:center;background:var(--dySheet)}\",\n"
"\".dyVid img{width:76px;height:96px;border-radius:18px;object-fit:cover;flex:none;background:var(--dyChip)}\",\n"
"\".dyShoot{background:#101012!important;color:#fff}\",\n"
"\".dyCam{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;background:#1b1b1e}\",\n"
"\".dyShootShade{position:absolute;inset:0;background:linear-gradient(180deg,rgba(16,16,18,.42),transparent 26%,transparent 58%,rgba(16,16,18,.72))}\",\n"
"\".dyShootHead{position:relative;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;\",\n"
"\"padding:calc(env(safe-area-inset-top,0px) + 8px) 12px 8px}\",\n"
"\".dyShootHead .dyIconBtn{background:rgba(32,32,36,.44);color:#fff;border:.5px solid rgba(255,255,255,.28);\",\n"
"\"-webkit-backdrop-filter:blur(18px) saturate(1.7);backdrop-filter:blur(18px) saturate(1.7)}\",\n"
"\".dyShootPill{justify-self:center;height:44px;padding:0 15px;font-size:13px;font-weight:600;border-radius:999px;display:grid;place-items:center;\",\n"
"\"background:rgba(32,32,36,.5);border:.5px solid rgba(255,255,255,.28);font-weight:650;\",\n"
"\"-webkit-backdrop-filter:blur(18px) saturate(1.7);backdrop-filter:blur(18px) saturate(1.7)}\",\n"
"\".dyShootFoot{position:relative;margin-top:auto;padding:16px 22px calc(env(safe-area-inset-bottom,0px) + 20px);\",\n"
"\"border-radius:32px 32px 0 0;background:linear-gradient(180deg,rgba(32,32,36,.42),rgba(16,16,18,.78));\",\n"
"\"border-top:.5px solid rgba(255,255,255,.24);\",\n"
"\"-webkit-backdrop-filter:blur(26px) saturate(1.8);backdrop-filter:blur(26px) saturate(1.8)}\",\n"
"\".dyTabs{display:flex;justify-content:center;gap:44px;margin-bottom:18px}\",\n"
"\".dyTabs button{min-height:44px;font-size:15px;color:rgba(255,255,255,.72);position:relative}\",\n"
"\".dyTabs button.on{color:#fff;font-weight:700}\",\n"
"\".dyTabs button.on:after{content:'';position:absolute;left:50%;bottom:4px;width:5px;height:5px;border-radius:50%;background:#fff;transform:translateX(-50%)}\",\n"
"\".dyShootRow{display:flex;align-items:center;justify-content:space-between}\",\n"
"\".dyAlbum{width:56px;display:flex;flex-direction:column;align-items:center;gap:5px;font-size:11.5px;color:rgba(255,255,255,.85)}\",\n"
"\".dyAlbum span{width:50px;height:50px;border-radius:14px;display:grid;place-items:center;font-size:21px;\",\n"
"\"background:linear-gradient(160deg,rgba(255,255,255,.28),rgba(255,255,255,.08));border:.5px solid rgba(255,255,255,.4)}\",\n"
"\".dyRec{width:78px;height:78px;border-radius:50%;border:4px solid #fff;display:grid;place-items:center}\",\n"
"\".dyRec i{width:60px;height:60px;border-radius:50%;background:#FE2C55;display:block;transition:all .25s ease}\",\n"
"\".dyRec.rec i{width:30px;height:30px;border-radius:9px}\",\n"
"\".dyFlip{width:56px;display:flex;flex-direction:column;align-items:center;gap:5px;font-size:11.5px;color:rgba(255,255,255,.85)}\",\n"
"\".dyFlip span{width:50px;height:50px;border-radius:50%;display:grid;place-items:center;font-size:21px;\",\n"
"\"background:rgba(255,255,255,.14);border:.5px solid rgba(255,255,255,.34)}\",\n"
"\".dyRecTime{text-align:center;font-size:13px;color:#ffb3c2;min-height:18px;margin-bottom:8px;font-variant-numeric:tabular-nums}\",\n"
"\".dyBubbleRow{display:flex;margin:8px 0}\",\n"
"\".dyBubbleRow.me{justify-content:flex-end}\",\n"
"\".dyBubble{max-width:76%;padding:11px 16px;border-radius:24px;font-size:14.5px;line-height:1.55;word-break:break-word}\",\n"
"\".dyBubbleRow.me .dyBubble{background:var(--dyAcc);color:#fff;border-bottom-right-radius:8px}\",\n"
"\".dyBubbleRow.ta .dyBubble{background:var(--dySheet);border:.5px solid var(--dyMatBrd);border-bottom-left-radius:8px}\",\n"
"\"#dyToast{position:fixed;left:50%;bottom:calc(env(safe-area-inset-bottom,0px) + 92px);transform:translate(-50%,12px);\",\n"
"\"z-index:2147483002;max-width:84vw;padding:10px 18px;border-radius:999px;background:rgba(28,28,30,.88);color:#fff;border:.5px solid rgba(255,255,255,.18);box-shadow:0 14px 36px rgba(0,0,0,.28);\",\n"
"\"font-size:13.5px;opacity:0;pointer-events:none;transition:all .3s ease;text-align:center}\",\n"
"\"#dyToast.on{opacity:1;transform:translate(-50%,0)}\",\n"
"\"@media (prefers-reduced-motion:reduce){#dyUI,#dyUI *,#dyToast{transition:none!important;animation:none!important}}\",\n"
"].join(\"\");\n"
"var st=document.createElement(\"style\");st.textContent=CSS;\n"
"(document.head||document.documentElement).appendChild(st);\n"
"try{var vm=document.querySelector('meta[name=viewport]');\n"
"  if(!vm){vm=document.createElement('meta');vm.name='viewport';\n"
"    (document.head||document.documentElement).appendChild(vm);}\n"
"  vm.content='width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover';}catch(e){}\n"
"document.documentElement.classList.add(\"dyPure\");\n"
"function post(a,extra){try{var m={action:a};if(extra)for(var k in extra)m[k]=extra[k];\n"
"  window.webkit.messageHandlers.native.postMessage(m);}catch(e){}}\n"
"function esc(s){return String(s==null?\"\":s).replace(/[&<>\"']/g,function(c){\n"
"  return{\"&\":\"&amp;\",\"<\":\"&lt;\",\">\":\"&gt;\",'\"':\"&quot;\",\"'\":\"&#39;\"}[c];});}\n"
"function txt(el){return el?String(el.innerText||el.textContent||\"\").replace(/\\s+/g,\" \").trim():\"\";}\n"
"function vis(el){if(!el||el.closest(\"#dyUI\"))return false;\n"
"  var r=el.getBoundingClientRect();return r.width>8&&r.height>8;}\n"
"var toastT=0;\n"
"window.__dyToast=function(msg){var t=document.getElementById(\"dyToast\");\n"
"  if(!t){t=document.createElement(\"div\");t.id=\"dyToast\";document.body.appendChild(t);}\n"
"  t.textContent=msg;t.classList.add(\"on\");clearTimeout(toastT);\n"
"  toastT=setTimeout(function(){t.classList.remove(\"on\");},2600);};\n"
"function toast(m){window.__dyToast(m);}\n"
"window.__dySetTheme=function(hex,mode){var ui=document.getElementById(\"dyUI\");\n"
"  window.__dyTheme={hex:hex,mode:mode};\n"
"  if(ui){if(hex)ui.style.setProperty(\"--dyAcc\",hex);\n"
"    ui.classList.toggle(\"dyDark\",mode===\"dark\"||\n"
"      (mode===\"system\"&&matchMedia(\"(prefers-color-scheme: dark)\").matches));}};\n"
"function pure(on){document.documentElement.classList.toggle(\"dyPure\",!!on);\n"
"  if(on)stage();else unstage();dyBackBtn();}\n"
"function hasVideo(){return !!document.querySelector(\"video\");}\n"
/* 当前视频满屏 cover:选正在播/面积最大的 video 钉住,换视频时
   interval 反复校准;子屏/原页面 pure(false) 时还原 */
"var dyStaged=null;\n"
"function stage(){\n"
"  if(dyStaged&&dyStaged.isConnected&&!dyStaged.paused&&!dyStaged.ended){\n"
"    dyStaged.classList.add(\"dyStage\");return;}\n"
"  var vs=document.querySelectorAll(\"video\"),best=null,bs=-1;\n"
"  for(var i=0;i<vs.length;i++){var v=vs[i];\n"
"    if(v.closest(\"#dyUI\"))continue;\n"
"    if(!v.paused&&!v.ended){best=v;break;}}\n"
"  if(!best)vs.forEach(function(v){if(v.closest(\"#dyUI\"))return;\n"
"    var r=v.getBoundingClientRect();var sc=r.width*r.height;\n"
"    if(sc>bs){bs=sc;best=v;}});\n"
"  if(!best)return;\n"
"  var changed=best!==dyStaged;dyStaged=best;\n"
"  vs.forEach(function(v){if(v===best)return;\n"
"    v.classList.remove(\"dyStage\");\n"
"    if(!v.paused){try{v.pause();}catch(e){}}});\n"
"  if(changed){document.querySelectorAll(\".dyChain\").forEach(function(e){\n"
"      e.classList.remove(\"dyChain\");});\n"
"    for(var p=best.parentElement;p&&p!==document.body;p=p.parentElement)\n"
"      p.classList.add(\"dyChain\");\n"
"    try{best.muted=false;best.playsInline=true;\n"
"      var pr=best.play();if(pr&&pr.catch)pr.catch(function(){});}catch(e){}}\n"
"  best.classList.add(\"dyStage\");}\n"
"function unstage(){dyStaged=null;\n"
"  document.querySelectorAll(\"video.dyStage,.dyChain\").forEach(function(e){\n"
"    e.classList.remove(\"dyStage\");e.classList.remove(\"dyChain\");});}\n"
"function loginShown(){return !!document.querySelector(\n"
"  \"[class*='login'],[class*='Login'],[id*='login']\")&&\n"
"  !/\\/video\\//.test(location.pathname)&&!hasVideo();}\n"
"/* 登录入口:纯视频隐藏顶栏,未登录右上角出登录胶囊;\n"
"   点开原页面触发抖音登录弹窗,成功/取消后自动回纯视频 */\n"
"function dyLoginEl(){var all=document.querySelectorAll(\"button,a,[role=button]\");\n"
"  for(var i=0;i<all.length;i++){if(all[i].id===\"dyLoginBtn\"||all[i].closest(\"#dyUI\"))continue;\n"
"    var t=(all[i].getAttribute(\"aria-label\")||txt(all[i])).trim();\n"
"    if(t===\"登录\"&&vis(all[i]))return all[i];}return null;}\n"
"function dyLoggedIn(){if(dyLoginEl())return false;\n"
"  return !!document.querySelector(\"header a[href*='/user/'] img,nav a[href*='/user/'] img,\"\n"
"    +\"[data-e2e='user-avatar'],header [class*='avatar'] img,nav [class*='avatar'] img\");}\n"
"function dyLoginModal(){var els=document.querySelectorAll(\n"
"    \"[class*='login'],[class*='Login'],[id*='login'],[role=dialog]\");\n"
"  for(var i=0;i<els.length;i++){if(!vis(els[i])||els[i].closest(\"#dyUI\"))continue;\n"
"    if(/手机号登录|扫码登录|获取验证码|登录抖音|验证码登录/.test(txt(els[i])))return true;}\n"
"  return false;}\n"
"var dyLoginWait=0,dyLoginSeen=0,dyLoginAt=0;\n"
"/* 返回/AI 切换:纯视频左上角小钮,点按暂停全部视频后交原生\n"
"   收起抖音层并打开 AI 切换器;子屏/原页面/登录时隐藏 */\n"
"function dyBackBtn(){var b=document.getElementById(\"dyBackBtn\");\n"
"  if(!b){if(!document.body)return;b=document.createElement(\"button\");b.id=\"dyBackBtn\";\n"
"    b.setAttribute(\"aria-label\",\"返回切换 AI\");\n"
"    b.innerHTML='<svg width=\"18\" height=\"18\" viewBox=\"0 0 24 24\" fill=\"none\" aria-hidden=\"true\"><path d=\"M15 5L8 12l7 7\" stroke=\"currentColor\" stroke-width=\"2.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg><span>AI</span>';\n"
"    var stop=function(ev){ev.stopPropagation();};\n"
"    b.addEventListener(\"touchstart\",stop,{passive:true});\n"
"    b.addEventListener(\"touchend\",stop,{passive:true});\n"
"    b.onclick=function(ev){ev.stopPropagation();post(\"douyinHaptic\");\n"
"      document.querySelectorAll(\"video\").forEach(function(v){\n"
"        try{v.pause();}catch(e){}});\n"
"      b.classList.remove(\"on\");\n"
"      var lb=document.getElementById(\"dyLoginBtn\");\n"
"      if(lb)lb.classList.remove(\"on\");\n"
"      post(\"douyinSwitchAI\");};\n"
"    document.body.appendChild(b);}\n"
"  var show=!window.__dySub&&!dyLoginWait&&\n"
"    document.documentElement.classList.contains(\"dyPure\");\n"
"  b.classList.toggle(\"on\",!!show);}\n"
"var dyLoginScanAt=0,dyLoginShow=false;\n"
"function dyLoginBtn(){var b=document.getElementById(\"dyLoginBtn\");\n"
"  if(!b){b=document.createElement(\"button\");b.id=\"dyLoginBtn\";\n"
"    b.textContent=\"登录\";b.setAttribute(\"aria-label\",\"登录抖音\");\n"
"    b.onclick=function(ev){ev.stopPropagation();post(\"douyinHaptic\");\n"
"      dyLoginWait=1;dyLoginSeen=0;dyLoginAt=Date.now();\n"
"      b.classList.remove(\"on\");pure(false);\n"
"      setTimeout(function(){var e=dyLoginEl();\n"
"        if(e)e.click();else toast(\"已打开抖音原页面,点右上角登录\");},350);};\n"
"    document.body.appendChild(b);}\n"
"  var now=Date.now();\n"
"  if(now-dyLoginScanAt>2500){dyLoginScanAt=now;dyLoginShow=!!dyLoginEl();}\n"
"  var show=!window.__dySub&&!dyLoginWait&&dyLoginShow&&\n"
"    document.documentElement.classList.contains(\"dyPure\");\n"
"  b.classList.toggle(\"on\",!!show);dyBackBtn();}\n"
"var dyFeedTries=0;\n""var dyModalAt=0,dyModalVal=false;\n"
"function dyModalCached(){var n=Date.now();\n"
"  if(n-dyModalAt>1200){dyModalAt=n;dyModalVal=dyLoginModal();}\n"
"  return dyModalVal;}\n"
"setInterval(function(){if(window.__dySub){dyLoginBtn();return;}\n"
"  if(dyLoginWait){if(dyLoginModal()){dyLoginSeen=1;pure(false);return;}\n"
"    if(Date.now()-dyLoginAt>2500&&(dyLoggedIn()||dyLoginSeen)){\n"
"      var ok=dyLoggedIn();dyLoginWait=0;pure(true);dyLoginBtn();\n"
"      if(ok)toast(\"登录成功\");return;}\n"
"    pure(false);return;}\n"
"  if(dyModalCached()){pure(false);dyLoginBtn();return;}\n"
"  pure(true);dyLoginBtn();\n"
"  if(hasVideo())return;\n"
"  /* 精选/发现双列网格:自动进推荐流,别停在桌面布局 */\n"
"  if(dyFeedTries<8&&/^\\/(jingxuan|discover)?$/.test(location.pathname)){\n"
"    dyFeedTries++;\n"
"    var nav=document.querySelectorAll(\"a,button,[role=button]\");\n"
"    for(var i=0;i<nav.length;i++){var t=txt(nav[i]);\n"
"      if(t===\"推荐\"){nav[i].click();return;}}\n"
"    if(dyFeedTries>=4){var a=document.querySelector(\"a[href*='/video/']\");\n"
"      if(a){a.click();dyFeedTries=8;}}}},400);\n"
"function findBtn(words,sels){for(var i=0;i<sels.length;i++){\n"
"    var e=document.querySelector(sels[i]);if(e&&vis(e))return e;}\n"
"  var all=document.querySelectorAll(\"button,a,[role=button]\");\n"
"  for(var j=0;j<all.length;j++){if(!vis(all[j]))continue;\n"
"    var t=(all[j].getAttribute(\"aria-label\")||txt(all[j])).trim();\n"
"    for(var k=0;k<words.length;k++)if(t===words[k])return all[j];}\n"
"  return null;}\n"
"function clickBtn(words,sels){var e=findBtn(words,sels);\n"
"  if(e){e.click();return true;}return false;}\n"
"function avaHTML(name,src,big){\n"
"  if(src)return '<img class=\"dyAva\" src=\"'+esc(src)+'\" alt=\"\">';\n"
"  var hues=[\"#d96f4e\",\"#4e8fd9\",\"#43b581\",\"#c98bb9\",\"#c2a24d\",\"#5aa7c7\"];\n"
"  var h=0;for(var i=0;i<name.length;i++)h=(h*31+name.charCodeAt(i))%hues.length;\n"
"  return '<span class=\"dyAva dyAvaFb\" style=\"background:'+hues[h]+'\">'+\n"
"    esc((name||\"抖\").slice(0,1))+\"</span>\";}\n"
"function emptyHTML(title,desc,origLabel){\n"
"  return '<div class=\"dyEmpty dyGlass\"><b>'+esc(title)+\"</b>\"+esc(desc)+\n"
"    '<br><button class=\"dyOrig\" data-dy=\"orig\">'+esc(origLabel||\"打开网页原页面\")+\"</button></div>\";}\n"
"/* ---------- 抓取:评论 ---------- */\n"
"var refs={comments:[],convs:[],friends:[]};\n"
"var commentCache=[],convCache=[];\n"
"function scrapeComments(){\n"
"  var sels=[\"[data-e2e='comment-item']\",\"[class*='comment-item']\",\n"
"    \"[class*='CommentItem']\",\"[class*='commentItem']\"];\n"
"  var seen={},out=[];refs.comments=[];\n"
"  sels.forEach(function(sel){\n"
"    document.querySelectorAll(sel).forEach(function(el){\n"
"      if(!vis(el)||seen[txt(el).slice(0,80)])return;\n"
"      var nameEl=el.querySelector(\"a[href*='/user/'],[class*='name'],[class*='Name']\");\n"
"      var name=txt(nameEl);\n"
"      var lines=String(el.innerText||\"\").split(\"\\n\").map(function(x){return x.trim();})\n"
"        .filter(Boolean);\n"
"      var time=\"\",likes=\"\",body=\"\";\n"
"      lines.forEach(function(ln){\n"
"        if(/^(刚刚|\\d+\\s*(分钟|小时|天|周|月|年)前|\\d{1,2}[-月]\\d{1,2})/.test(ln)&&!time)time=ln;\n"
"        else if(/^[\\d.]+[万wW]?$/.test(ln)&&!likes)likes=ln;\n"
"        else if(ln!==name&&ln!==\"回复\"&&ln.length>body.length)body=ln;});\n"
"      if(!name&&lines.length)name=lines[0];\n"
"      if(!body||body===name)return;\n"
"      seen[txt(el).slice(0,80)]=1;\n"
"      var img=el.querySelector(\"img\");\n"
"      out.push({name:name,body:body,time:time,likes:likes,\n"
"        ava:img?(img.currentSrc||img.src||\"\"):\"\"});\n"
"      refs.comments.push(el);\n"
"    });});\n"
"  return out.slice(0,60);}\n"
"function commentTotal(){\n"
"  var m=txt(document.body).match(/([\\d.]+[万wW]?)\\s*条评论/);\n"
"  if(m)return m[1]+\" 条\";\n"
"  var b=findBtn([\"评论\"],[\"[data-e2e='feed-comment-icon']\",\"[class*='comment-icon']\"]);\n"
"  var n=b?txt(b.parentElement).match(/[\\d.]+[万wW]?/):null;\n"
"  return n?n[0]+\" 条\":\"\";}\n"
"function findInput(hints){\n"
"  var els=document.querySelectorAll(\n"
"    \"textarea,input[type='text'],[contenteditable='true']\");\n"
"  for(var i=0;i<els.length;i++){var e=els[i];\n"
"    if(e.closest(\"#dyUI\")||!vis(e))continue;\n"
"    var ph=(e.getAttribute(\"placeholder\")||e.getAttribute(\"aria-label\")||\"\");\n"
"    for(var j=0;j<hints.length;j++)if(ph.indexOf(hints[j])>=0)return e;}\n"
"  return null;}\n"
"function setInput(e,val){e.focus();\n"
"  if(e.isContentEditable){document.execCommand(\"selectAll\",false,null);\n"
"    if(!document.execCommand(\"insertText\",false,val))e.textContent=val;}\n"
"  else{var d=Object.getOwnPropertyDescriptor(\n"
"      e.tagName===\"TEXTAREA\"?HTMLTextAreaElement.prototype:HTMLInputElement.prototype,\"value\");\n"
"    if(d&&d.set)d.set.call(e,val);else e.value=val;}\n"
"  e.dispatchEvent(new Event(\"input\",{bubbles:true}));\n"
"  e.dispatchEvent(new Event(\"change\",{bubbles:true}));}\n"
"function inputVal(e){return e.isContentEditable?txt(e):String(e.value||\"\");}\n"
"function clickSendNear(input,words){\n"
"  var scope=input;\n"
"  for(var up=0;up<5&&scope;up++){scope=scope.parentElement;if(!scope)break;\n"
"    var btns=scope.querySelectorAll(\"button,[role=button]\");\n"
"    for(var i=0;i<btns.length;i++){var t=txt(btns[i])||\n"
"        btns[i].getAttribute(\"aria-label\")||\"\";\n"
"      for(var j=0;j<words.length;j++)if(t===words[j]){btns[i].click();return true;}}}\n"
"  return clickBtn(words,[\"[class*='send-btn']\",\"[class*='SendBtn']\"]);}\n"
"function driveSend(hints,val,verifyText,done){\n"
"  var input=findInput(hints);\n"
"  if(!input){done(false,\"没找到网页输入框\");return;}\n"
"  setInput(input,val);\n"
"  setTimeout(function(){\n"
"    if(!clickSendNear(input,[\"发送\",\"发布\",\"Send\"])){\n"
"      done(false,\"没找到发送按钮\");return;}\n"
"    setTimeout(function(){\n"
"      var ok=!inputVal(input)||txt(document.body).indexOf(verifyText)>=0;\n"
"      done(ok,ok?\"\":\"点了发送但没确认成功\");},800);\n"
"  },160);}\n"
"/* ---------- 抓取:私信 ---------- */\n"
"function scrapeConvs(){\n"
"  var sels=[\"[class*='conversation-item']\",\"[class*='ConversationItem']\",\n"
"    \"[class*='chat-item']\",\"[class*='message-item']\",\"[data-e2e*='conversation']\",\n"
"    \"[class*='session-item']\",\"[class*='SessionItem']\"];\n"
"  var seen={},out=[];refs.convs=[];\n"
"  sels.forEach(function(sel){\n"
"    document.querySelectorAll(sel).forEach(function(el){\n"
"      if(!vis(el))return;\n"
"      var lines=String(el.innerText||\"\").split(\"\\n\").map(function(x){return x.trim();})\n"
"        .filter(Boolean);\n"
"      if(lines.length<1)return;\n"
"      var name=lines[0];if(!name||name.length>30||seen[name])return;\n"
"      var time=\"\",badge=\"\",prev=\"\";\n"
"      lines.slice(1).forEach(function(ln){\n"
"        if(/^(刚刚|昨天|前天|周[一二三四五六日]|\\d{1,2}:\\d{2}|\\d{1,2}[-月]\\d{1,2})/.test(ln)&&!time)time=ln;\n"
"        else if(/^\\d{1,3}$/.test(ln)&&!badge)badge=ln;\n"
"        else if(!prev)prev=ln;});\n"
"      seen[name]=1;\n"
"      var img=el.querySelector(\"img\");\n"
"      out.push({name:name,prev:prev,time:time,badge:badge,\n"
"        ava:img?(img.currentSrc||img.src||\"\"):\"\"});\n"
"      refs.convs.push(el);});});\n"
"  return out.slice(0,60);}\n"
"function scrapeThread(){\n"
"  var sels=[\"[class*='message-bubble']\",\"[class*='MessageBubble']\",\n"
"    \"[class*='chat-bubble']\",\"[class*='msg-bubble']\"];\n"
"  var out=[];\n"
"  sels.forEach(function(sel){\n"
"    document.querySelectorAll(sel).forEach(function(el){\n"
"      if(!vis(el))return;var t=txt(el);if(!t||t.length>2000)return;\n"
"      var r=el.getBoundingClientRect();\n"
"      out.push({text:t,me:r.left+r.width/2>innerWidth*0.55});});});\n"
"  var seen={},uniq=[];\n"
"  out.forEach(function(m){var k=(m.me?\"1\":\"0\")+m.text;\n"
"    if(!seen[k]){seen[k]=1;uniq.push(m);}});\n"
"  return uniq.slice(-60);}\n"
"/* ---------- 抓取:转发 ---------- */\n"
"function videoInfo(){\n"
"  var v=document.querySelector(\"video\");\n"
"  var desc=txt(document.querySelector(\"[data-e2e='video-desc'],[class*='video-desc']\"));\n"
"  var author=txt(document.querySelector(\n"
"    \"[data-e2e='video-author-name'],[data-e2e='feed-author-name'],[class*='author-name']\"));\n"
"  var title=desc||document.title.replace(/[-|].*$/,\"\").trim()||\"抖音视频\";\n"
"  var link=\"\";\n"
"  var a=document.querySelector(\"a[href*='/video/']\");\n"
"  if(a)link=a.href;\n"
"  if(!link){var c=document.querySelector(\"link[rel='canonical']\");\n"
"    link=c?c.href:location.href;}\n"
"  function count(sel){var e=document.querySelector(sel);\n"
"    var m=e?txt(e.parentElement).match(/[\\d.]+[万wW]?/):null;return m?m[0]:\"\";}\n"
"  return {title:title.slice(0,80),author:author,link:link,\n"
"    poster:v?(v.poster||\"\"):\"\",src:v?(v.currentSrc||v.src||\"\"):\"\",\n"
"    likes:count(\"[data-e2e='video-player-digg'],[data-e2e='feed-digg-icon']\"),\n"
"    comments:count(\"[data-e2e='feed-comment-icon'],[data-e2e='video-player-comment']\")};}\n"
"function scrapeFriends(){\n"
"  var out=[],seen={};refs.friends=[];\n"
"  document.querySelectorAll(\n"
"    \"[class*='share'] [class*='user'],[class*='Share'] [class*='User'],\"+\n"
"    \"[class*='share-panel'] li,[class*='SharePanel'] li\")\n"
"  .forEach(function(el){\n"
"    if(!vis(el))return;\n"
"    var img=el.querySelector(\"img\");if(!img)return;\n"
"    var name=txt(el).split(\" \")[0];\n"
"    if(!name||name.length>20||seen[name])return;\n"
"    seen[name]=1;\n"
"    out.push({name:name,ava:img.currentSrc||img.src||\"\"});\n"
"    refs.friends.push(el);});\n"
"  return out.slice(0,12);}\n"
"/* ---------- 界面骨架 ---------- */\n"
"var curSub=null,selFriend=-1,threadName=\"\",camStream=null,recorder=null,\n"
"    recChunks=[],recStart=0,recTimer=0,facing=\"user\",recBlobUrl=\"\";\n"
"function ui(){return document.getElementById(\"dyUI\");}\n"
"function headHTML(title,sub,right){\n"
"  return '<div class=\"dyHead\"><button class=\"dyIconBtn dyGlass\" data-dy=\"back\" aria-label=\"返回\">‹</button>'+\n"
"    '<div class=\"dyTitle\">'+esc(title)+(sub?\"<small>\"+esc(sub)+\"</small>\":\"\")+\"</div>\"+\n"
"    (right||'<span></span>')+\"</div>\";}\n"
"function footHTML(ph,sendLabel){\n"
"  return '<div class=\"dyFoot dyGlass\"><input id=\"dyInput\" placeholder=\"'+esc(ph)+\n"
"    '\" autocomplete=\"off\"><button class=\"dySend\" data-dy=\"send\" aria-label=\"'+\n"
"    esc(sendLabel||\"发送\")+'\">↑</button></div>';}\n"
"function openSub(name){\n"
"  post(\"douyinHaptic\");curSub=name;window.__dySub=name;pure(false);\n"
"  selFriend=-1;\n"
"  var old=ui();if(old)old.remove();\n"
"  var d=document.createElement(\"div\");d.id=\"dyUI\";\n"
"  d.className=name===\"comment\"||name===\"share\"?\"dyFromR\":\n"
"    name===\"message\"?\"dyFromL\":name===\"shoot\"?\"dyFromT\":\"dyFromB\";\n"
"  if(name===\"share\")d.className=\"dyFromB\";\n"
"  document.body.appendChild(d);\n"
"  if(window.__dyTheme)window.__dySetTheme(window.__dyTheme.hex,window.__dyTheme.mode);\n"
"  requestAnimationFrame(function(){requestAnimationFrame(function(){\n"
"    d.classList.add(\"dyOn\");});});\n"
"  if(name===\"comment\")renderComment();\n"
"  else if(name===\"message\")renderMessage();\n"
"  else if(name===\"share\")renderShare();\n"
"  else if(name===\"shoot\")renderShoot();}\n"
"function closeSub(){\n"
"  var d=ui();curSub=null;window.__dySub=null;stopCam();\n"
"  if(sessionStorage.getItem(\"dyWantSub\"))sessionStorage.removeItem(\"dyWantSub\");\n"
"  if(/\\/message|creator\\.douyin/.test(location.href)){\n"
"    history.back();\n"
"    setTimeout(function(){if(/\\/message|creator\\.douyin/.test(location.href))\n"
"      location.href=\"https://www.douyin.com/\";},700);}\n"
"  else{document.dispatchEvent(new KeyboardEvent(\"keydown\",{key:\"Escape\",bubbles:true}));\n"
"    pure(true);}\n"
"  if(d){d.classList.remove(\"dyOn\");\n"
"    setTimeout(function(){d.remove();},320);}}\n"
"function openOriginal(){\n"
"  var d=ui();curSub=null;window.__dySub=\"orig\";stopCam();pure(false);\n"
"  if(d)d.remove();\n"
"  toast(\"已打开抖音网页原页面,左边缘右滑返回纯视频\");}\n"
"window.__dyBack=function(){\n"
"  if(curSub){closeSub();return true;}\n"
"  if(window.__dySub===\"orig\"){window.__dySub=null;\n"
"    if(/\\/message|creator\\.douyin/.test(location.href))history.back();\n"
"    pure(true);return true;}\n"
"  return false;};\n"
"/* ---------- 评论屏 ---------- */\n"
"function renderComment(){\n"
"  var d=ui();if(!d)return;\n"
"  d.innerHTML=headHTML(\"评论\",commentTotal())+\n"
"    '<div class=\"dyBody\" id=\"dyBody\"><div class=\"dyLoading\">正在读取评论…</div></div>'+\n"
"    footHTML(\"说点什么…\");\n"
"  bindCommon(d);\n"
"  clickBtn([\"评论\"],[\"[data-e2e='feed-comment-icon']\",\n"
"    \"[data-e2e='video-player-comment']\",\"[class*='comment-icon']\"]);\n"
"  var tries=0;\n"
"  (function poll(){\n"
"    if(curSub!==\"comment\")return;\n"
"    var list=scrapeComments();\n"
"    if(list.length){paintComments(list);return;}\n"
"    if(++tries<6){setTimeout(poll,450);return;}\n"
"    var b=document.getElementById(\"dyBody\");\n"
"    if(b)b.innerHTML=emptyHTML(\"没读到评论\",\n"
"      \"可能还没登录,或抖音网页结构变了。评论功能在原页面里照常能用。\",\"打开网页原评论\");\n"
"    bindCommon(d);})();}\n"
"function paintComments(list){\n"
"  commentCache=list;\n"
"  var b=document.getElementById(\"dyBody\");if(!b)return;\n"
"  b.innerHTML='<div class=\"dyCard dyGlass\">'+list.map(function(c,i){\n"
"    return '<div class=\"dyRow\" style=\"animation-delay:'+Math.min(i,10)*35+'ms\">'+\n"
"      avaHTML(c.name,c.ava)+'<div class=\"dyMain\"><div class=\"dyName\">'+esc(c.name)+\n"
"      '</div><div style=\"font-size:14.5px;line-height:1.45;margin-top:2px\">'+esc(c.body)+\n"
"      '</div><div class=\"dyPrev\">'+esc(c.time)+\n"
"      ' <button data-dy=\"reply\" data-i=\"'+i+'\" style=\"color:var(--dySub);min-height:32px;padding:0 6px\">回复</button></div></div>'+\n"
"      '<button class=\"dyHeart\" data-dy=\"likeComment\" data-i=\"'+i+'\" aria-label=\"点赞评论\">♥<small>'+\n"
"      esc(c.likes)+\"</small></button></div>\";}).join(\"\")+\"</div>\";\n"
"  bindCommon(ui());}\n"
"function sendComment(val){\n"
"  driveSend([\"评论\",\"说点什么\"],val,val,function(ok,why){\n"
"    if(ok){toast(\"评论已发送\");\n"
"      var inp=document.getElementById(\"dyInput\");if(inp)inp.value=\"\";\n"
"      setTimeout(function(){if(curSub===\"comment\")\n"
"        paintComments(scrapeComments());},900);}\n"
"    else toast(why+\"，可打开网页原评论发送\");});}\n"
"/* ---------- 私信屏 ---------- */\n"
"function renderMessage(){\n"
"  var d=ui();if(!d)return;\n"
"  if(!/\\/message/.test(location.pathname)){\n"
"    sessionStorage.setItem(\"dyWantSub\",\"message\");\n"
"    d.innerHTML=headHTML(\"私信\")+\n"
"      '<div class=\"dyBody\"><div class=\"dyLoading\">正在打开私信…</div></div>';\n"
"    bindCommon(d);\n"
"    location.href=\"https://www.douyin.com/message\";return;}\n"
"  d.innerHTML=headHTML(\"私信\",\"\",\n"
"    '<button class=\"dyIconBtn dyGlass\" data-dy=\"newMsg\" aria-label=\"新建私信\">＋</button>')+\n"
"    '<div class=\"dySearch dyGlass\"><input id=\"dySearch\" placeholder=\"搜索好友\"></div>'+\n"
"    '<div class=\"dyBody\" id=\"dyBody\"><div class=\"dyLoading\">正在读取私信…</div></div>'+\n"
"    footHTML(\"发消息…\");\n"
"  bindCommon(d);\n"
"  var tries=0;\n"
"  (function poll(){\n"
"    if(curSub!==\"message\")return;\n"
"    var list=scrapeConvs();\n"
"    if(list.length){paintConvs(list);return;}\n"
"    if(++tries<6){setTimeout(poll,500);return;}\n"
"    var b=document.getElementById(\"dyBody\");\n"
"    if(b)b.innerHTML=emptyHTML(\"没读到私信列表\",\n"
"      \"可能还没登录,或抖音网页结构变了。私信在原页面里照常能用。\",\"打开网页原私信\");\n"
"    bindCommon(d);})();}\n"
"function paintConvs(list,keepCache){\n"
"  if(!keepCache)convCache=list;\n"
"  var b=document.getElementById(\"dyBody\");if(!b)return;\n"
"  b.innerHTML='<div class=\"dyCard dyGlass\">'+list.map(function(c,i){\n"
"    return '<button class=\"dyRow\" data-dy=\"conv\" data-i=\"'+convCache.indexOf(c)+\n"
"      '\" style=\"animation-delay:'+Math.min(i,10)*35+'ms\">'+avaHTML(c.name,c.ava)+\n"
"      '<span class=\"dyMain\"><span class=\"dyName\">'+esc(c.name)+\n"
"      '</span><span class=\"dyPrev\" style=\"display:block\">'+esc(c.prev)+\n"
"      '</span></span><span class=\"dyMeta\">'+esc(c.time)+\n"
"      (c.badge?'<br><span class=\"dyBadge\">'+esc(c.badge)+\"</span>\":\"\")+\n"
"      \"</span></button>\";}).join(\"\")+\"</div>\";\n"
"  bindCommon(ui());\n"
"  var s=document.getElementById(\"dySearch\");\n"
"  if(s&&!s.__dyBound){s.__dyBound=1;\n"
"    s.oninput=function(){var q=s.value.trim();\n"
"      paintConvs(convCache.filter(function(c){\n"
"        return !q||c.name.indexOf(q)>=0;}),true);};}}\n"
"function renderThread(name){\n"
"  threadName=name;var d=ui();if(!d)return;\n"
"  d.innerHTML=headHTML(name)+\n"
"    '<div class=\"dyBody\" id=\"dyBody\"><div class=\"dyLoading\">正在读取对话…</div></div>'+\n"
"    footHTML(\"发消息…\");\n"
"  bindCommon(d);\n"
"  var tries=0;\n"
"  (function poll(){\n"
"    if(curSub!==\"message\")return;\n"
"    var list=scrapeThread();\n"
"    if(list.length){\n"
"      var b=document.getElementById(\"dyBody\");\n"
"      b.innerHTML=list.map(function(m){\n"
"        return '<div class=\"dyBubbleRow '+(m.me?\"me\":\"ta\")+\n"
"          '\"><div class=\"dyBubble'+(m.me?\"\":\" dyGlass\")+'\">'+esc(m.text)+\n"
"          \"</div></div>\";}).join(\"\");\n"
"      b.scrollTop=b.scrollHeight;return;}\n"
"    if(++tries<5){setTimeout(poll,500);return;}\n"
"    var b2=document.getElementById(\"dyBody\");\n"
"    if(b2)b2.innerHTML=emptyHTML(\"没读到对话内容\",\n"
"      \"可以直接在下面发消息,或打开网页原私信看。\",\"打开网页原私信\");\n"
"    bindCommon(d);})();}\n"
"/* ---------- 转发屏 ---------- */\n"
"function renderShare(){\n"
"  var d=ui();if(!d)return;\n"
"  var info=videoInfo();window.__dyShareInfo=info;\n"
"  clickBtn([\"分享\",\"转发\"],[\"[data-e2e='feed-share-icon']\",\n"
"    \"[data-e2e='video-player-share']\",\"[class*='share-icon']\"]);\n"
"  d.innerHTML='<div class=\"dyHead\"><button class=\"dyIconBtn dyGlass\" data-dy=\"back\" aria-label=\"返回\">‹</button>'+\n"
"    '<div class=\"dyTitle\">转发</div>'+\n"
"    '<button class=\"dyIconBtn dyGlass\" data-dy=\"back\" aria-label=\"关闭\">✕</button></div>'+\n"
"    '<div class=\"dyBody\">'+\n"
"    '<div class=\"dyVid dyGlass\">'+\n"
"      (info.poster?'<img src=\"'+esc(info.poster)+'\" alt=\"\">':\n"
"        '<img alt=\"\">')+\n"
"      '<div class=\"dyMain\"><div class=\"dyName\" style=\"white-space:normal\">'+esc(info.title)+\n"
"      '</div><div class=\"dyPrev\">'+esc(info.author)+'</div>'+\n"
"      '<div class=\"dyPrev\">▶ '+esc(info.likes||\"—\")+\" 赞 · \"+esc(info.comments||\"—\")+\n"
"      \" 评论</div></div></div>\"+\n"
"    '<div class=\"dySecT\">转发给好友</div><div id=\"dyFriends\">'+\n"
"      '<div class=\"dyLoading\" style=\"padding:14px 0\">正在读取好友…</div></div>'+\n"
"    '<div class=\"dyCard dyGlass\">'+\n"
"      actHTML(\"shareFriend\",'<svg width=\"19\" height=\"19\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\"><path d=\"M6 18L18 6M9 6h9v9\"/></svg>',\"转发到抖音好友\",\"私信里直接看\")+\n"
"      actHTML(\"copyLink\",'<svg width=\"19\" height=\"19\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\"><rect x=\"9\" y=\"9\" width=\"11\" height=\"11\" rx=\"2.5\"/><path d=\"M5 15V6a2 2 0 0 1 2-2h9\"/></svg>',\"复制链接\",\"粘贴到任何地方\")+\n"
"      actHTML(\"saveVideo\",'<svg width=\"19\" height=\"19\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\"><path d=\"M12 4v11m0 0l-4.5-4.5M12 15l4.5-4.5M5 20h14\"/></svg>',\"保存视频\",\"存到相册\")+\n"
"      actHTML(\"shareSys\",'<svg width=\"19\" height=\"19\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\"><circle cx=\"12\" cy=\"12\" r=\"8.5\"/><circle cx=\"12\" cy=\"12\" r=\"2.6\" fill=\"currentColor\" stroke=\"none\"/></svg>',\"分享到微信 / QQ\",\"跳过去发送\")+\n"
"    \"</div></div>\"+footHTML(\"说点什么…\");\n"
"  bindCommon(d);\n"
"  var tries=0;\n"
"  (function poll(){\n"
"    if(curSub!==\"share\")return;\n"
"    var list=scrapeFriends();\n"
"    var box=document.getElementById(\"dyFriends\");if(!box)return;\n"
"    if(list.length){\n"
"      box.innerHTML='<div class=\"dyFriends\">'+list.map(function(f,i){\n"
"        return '<button class=\"dyFriend\" data-dy=\"friend\" data-i=\"'+i+'\">'+\n"
"          avaHTML(f.name,f.ava)+\"<span>\"+esc(f.name)+\"</span></button>\";}).join(\"\")+\"</div>\";\n"
"      bindCommon(d);return;}\n"
"    if(++tries<5){setTimeout(poll,500);return;}\n"
"    box.innerHTML='<div style=\"padding:4px 22px;color:var(--dySub);font-size:13.5px\">'+\n"
"      \"没读到好友列表,点下面「转发到抖音好友」在原页面选人。</div>\";})();}\n"
"function actHTML(act,ic,title,sub){\n"
"  return '<button class=\"dyAct\" data-dy=\"'+act+'\"><span class=\"dyActIc\">'+ic+\n"
"    '</span><span class=\"dyMain\"><span class=\"dyName\" style=\"font-size:15.5px\">'+title+\n"
"    '</span><span class=\"dyPrev\" style=\"display:block\">'+sub+\"</span></span></button>\";}\n"
"/* ---------- 拍·上传屏 ---------- */\n"
"function renderShoot(){\n"
"  var d=ui();if(!d)return;d.classList.add(\"dyShoot\");\n"
"  d.innerHTML='<video class=\"dyCam\" id=\"dyCam\" autoplay muted playsinline></video>'+\n"
"    '<div class=\"dyShootShade\"></div>'+\n"
"    '<div class=\"dyShootHead\"><button class=\"dyIconBtn\" data-dy=\"back\" aria-label=\"关闭\">✕</button>'+\n"
"    '<div class=\"dyShootPill\">拍视频</div>'+\n"
"    '<button class=\"dyIconBtn\" data-dy=\"flip\" aria-label=\"翻转镜头\">⟳</button></div>'+\n"
"    '<div class=\"dyShootFoot\"><div class=\"dyRecTime\" id=\"dyRecTime\"></div>'+\n"
"    '<div class=\"dyTabs\"><button data-dy=\"upload\">上传</button>'+\n"
"    '<button class=\"on\" data-dy=\"shootTab\">拍视频</button>'+\n"
"    '<button data-dy=\"live\">直播</button></div>'+\n"
"    '<div class=\"dyShootRow\">'+\n"
"    '<button class=\"dyAlbum\" data-dy=\"upload\"><span>▦</span>相册</button>'+\n"
"    '<button class=\"dyRec\" id=\"dyRec\" data-dy=\"record\" aria-label=\"录制\"><i></i></button>'+\n"
"    '<button class=\"dyFlip\" data-dy=\"flip\"><span>⟳</span>翻转</button>'+\n"
"    \"</div></div>\";\n"
"  bindCommon(d);startCam();}\n"
"function startCam(){\n"
"  stopCam();\n"
"  if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia){\n"
"    toast(\"这个环境打不开相机,可点相册上传视频\");return;}\n"
"  navigator.mediaDevices.getUserMedia({video:{facingMode:facing},audio:true})\n"
"  .then(function(s){camStream=s;\n"
"    var v=document.getElementById(\"dyCam\");\n"
"    if(v){v.srcObject=s;v.style.transform=facing===\"user\"?\"scaleX(-1)\":\"\";}})\n"
"  .catch(function(){toast(\"相机没打开,检查相机/麦克风权限,或点相册上传\");});}\n"
"function stopCam(){\n"
"  if(recorder&&recorder.state!==\"inactive\"){try{recorder.stop();}catch(e){}}\n"
"  recorder=null;clearInterval(recTimer);\n"
"  if(camStream){camStream.getTracks().forEach(function(t){t.stop();});camStream=null;}}\n"
"function toggleRecord(){\n"
"  var btn=document.getElementById(\"dyRec\");\n"
"  if(recorder&&recorder.state===\"recording\"){recorder.stop();return;}\n"
"  if(!camStream){toast(\"相机还没打开,先允许相机权限或点相册上传\");startCam();return;}\n"
"  if(typeof MediaRecorder===\"undefined\"){toast(\"这个环境不支持录制,可点相册上传\");return;}\n"
"  recChunks=[];\n"
"  try{recorder=new MediaRecorder(camStream);}catch(e){\n"
"    toast(\"录制启动失败,可点相册上传\");return;}\n"
"  recorder.ondataavailable=function(e){if(e.data&&e.data.size)recChunks.push(e.data);};\n"
"  recorder.onstop=function(){\n"
"    clearInterval(recTimer);\n"
"    if(btn)btn.classList.remove(\"rec\");\n"
"    var t=document.getElementById(\"dyRecTime\");if(t)t.textContent=\"\";\n"
"    var blob=new Blob(recChunks,{type:recorder.mimeType||\"video/mp4\"});\n"
"    if(!blob.size){toast(\"没录到内容,再试一次\");return;}\n"
"    if(recBlobUrl)URL.revokeObjectURL(recBlobUrl);\n"
"    recBlobUrl=URL.createObjectURL(blob);\n"
"    var v=document.getElementById(\"dyCam\");\n"
"    if(v){v.srcObject=null;v.src=recBlobUrl;v.muted=false;v.controls=true;\n"
"      v.style.transform=\"\";v.play().catch(function(){});}\n"
"    var reader=new FileReader();\n"
"    reader.onload=function(){\n"
"      post(\"douyinSaveData\",{dataUrl:String(reader.result||\"\"),\n"
"        name:\"抖音录制\"});\n"
"      toast(\"录制完成,正在存到相册;存好后点相册上传到抖音\");};\n"
"    reader.readAsDataURL(blob);};\n"
"  recorder.start();recStart=Date.now();\n"
"  if(btn)btn.classList.add(\"rec\");\n"
"  recTimer=setInterval(function(){\n"
"    var s=Math.floor((Date.now()-recStart)/1000);\n"
"    var t=document.getElementById(\"dyRecTime\");\n"
"    if(t)t.textContent=\"● \"+Math.floor(s/60)+\":\"+\n"
"      (\"0\"+(s%60)).slice(-2);},250);}\n"
"function openUpload(){\n"
"  sessionStorage.setItem(\"dyWantSub\",\"orig\");\n"
"  openOriginal();\n"
"  if(!/creator\\.douyin/.test(location.href))\n"
"    location.href=\"https://creator.douyin.com/creator-micro/content/upload\";\n"
"  setTimeout(function(){\n"
"    var f=document.querySelector(\"input[type='file']\");\n"
"    if(f)f.click();},1600);}\n"
"/* ---------- 事件绑定 ---------- */\n"
"function bindCommon(d){\n"
"  if(!d)return;\n"
"  d.querySelectorAll(\"[data-dy]\").forEach(function(el){\n"
"    if(el.__dyBound)return;el.__dyBound=1;\n"
"    el.addEventListener(\"click\",function(){onAct(el);});});\n"
"  var inp=d.querySelector(\"#dyInput\");\n"
"  if(inp&&!inp.__dyBound){inp.__dyBound=1;\n"
"    inp.addEventListener(\"keydown\",function(e){\n"
"      if(e.key===\"Enter\"){e.preventDefault();submitInput();}});}}\n"
"function submitInput(){\n"
"  var inp=document.getElementById(\"dyInput\");\n"
"  var val=inp?inp.value.trim():\"\";\n"
"  if(curSub===\"comment\"){\n"
"    if(!val){toast(\"先写点什么\");return;}sendComment(val);return;}\n"
"  if(curSub===\"message\"){\n"
"    if(!val){toast(\"先写点什么\");return;}\n"
"    if(!threadName){toast(\"先点一个好友进对话再发\");return;}\n"
"    driveSend([\"发送消息\",\"发消息\",\"消息\"],val,val,function(ok,why){\n"
"      if(ok){toast(\"已发送\");inp.value=\"\";\n"
"        setTimeout(function(){if(curSub===\"message\")renderThread(threadName);},900);}\n"
"      else toast(why+\"，可打开网页原私信发送\");});\n"
"    return;}\n"
"  if(curSub===\"share\"){\n"
"    var info=window.__dyShareInfo||videoInfo();\n"
"    if(selFriend>=0&&refs.friends[selFriend]){\n"
"      refs.friends[selFriend].click();\n"
"      toast(\"已点转发给好友\"+(val?\"，留言请在抖音确认框里发\":\"\"));\n"
"      if(val)post(\"douyinCopy\",{text:val});\n"
"      return;}\n"
"    post(\"douyinCopy\",{text:(val?val+\" \":\"\")+info.link});\n"
"    toast(\"链接和留言已复制,粘贴就能发\");return;}}\n"
"function onAct(el){\n"
"  var act=el.getAttribute(\"data-dy\"),i=Number(el.getAttribute(\"data-i\")||-1);\n"
"  post(\"douyinHaptic\");\n"
"  if(act===\"back\"){if(curSub===\"message\"&&threadName){\n"
"      threadName=\"\";history.back();\n"
"      var d=ui();if(d)d.innerHTML=headHTML(\"私信\")+\n"
"        '<div class=\"dyBody\"><div class=\"dyLoading\">正在返回私信列表…</div></div>';\n"
"      setTimeout(function(){if(curSub===\"message\")renderMessage();},750);\n"
"    }else closeSub();}\n"
"  else if(act===\"orig\")openOriginal();\n"
"  else if(act===\"send\")submitInput();\n"
"  else if(act===\"reply\"){var c=commentCache[i];\n"
"    var inp=document.getElementById(\"dyInput\");\n"
"    if(inp&&c){inp.value=\"回复 @\"+c.name+\" \";inp.focus();}\n"
"    var ref=refs.comments[i];\n"
"    if(ref){var rb=ref.querySelector(\"[class*='reply'],[class*='Reply']\");\n"
"      if(rb)rb.click();}}\n"
"  else if(act===\"likeComment\"){var ref2=refs.comments[i];\n"
"    var lb=ref2&&ref2.querySelector(\n"
"      \"[data-e2e*='digg'],[class*='digg'],[class*='like']\");\n"
"    if(lb){lb.click();toast(\"已点赞\");}\n"
"    else toast(\"没找到这条评论的点赞按钮\");}\n"
"  else if(act===\"conv\"){var conv=convCache[i];\n"
"    if(refs.convs[i])refs.convs[i].click();\n"
"    renderThread(conv?conv.name:\"私信\");}\n"
"  else if(act===\"newMsg\")openOriginal();\n"
"  else if(act===\"friend\"){selFriend=i;\n"
"    document.querySelectorAll(\".dyFriend\").forEach(function(f,j){\n"
"      f.classList.toggle(\"sel\",j===i);});\n"
"    toast(\"已选好友,点发送转发\");}\n"
"  else if(act===\"shareFriend\")openOriginal();\n"
"  else if(act===\"copyLink\"){var info=window.__dyShareInfo||videoInfo();\n"
"    post(\"douyinCopy\",{text:info.link});}\n"
"  else if(act===\"saveVideo\"){var info2=window.__dyShareInfo||videoInfo();\n"
"    if(info2.src&&/^https?:/.test(info2.src))\n"
"      post(\"douyinSave\",{url:info2.src,name:info2.title,kind:\"video\",mode:\"album\"});\n"
"    else toast(\"没拿到视频直链,抖音可能限制下载;可复制链接分享\");}\n"
"  else if(act===\"shareSys\"){var info3=window.__dyShareInfo||videoInfo();\n"
"    post(\"douyinShare\",{text:info3.title,url:info3.link});}\n"
"  else if(act===\"upload\")openUpload();\n"
"  else if(act===\"live\"){toast(\"网页版开直播要看账号权限,已打开创作中心\");\n"
"    openUpload();}\n"
"  else if(act===\"shootTab\")toast(\"已在拍视频\");\n"
"  else if(act===\"flip\"){facing=facing===\"user\"?\"environment\":\"user\";startCam();}\n"
"  else if(act===\"record\")toggleRecord();}\n"
"/* ---------- 手势(与原版一致) ---------- */\n"
"window.__dyAct=function(name){post(\"douyinHaptic\");\n"
"  if(name===\"like\"){\n"
"    var ok=clickBtn([\"点赞\"],[\"[data-e2e='video-player-digg']\",\n"
"      \"[data-e2e='feed-digg-icon']\",\"[class*='digg']\"]);\n"
"    var h=document.getElementById(\"dyHeart\");\n"
"    if(!h){h=document.createElement(\"div\");h.id=\"dyHeart\";\n"
"      h.textContent=\"♥\";document.body.appendChild(h);}\n"
"    h.classList.add(\"on\");\n"
"    setTimeout(function(){h.classList.remove(\"on\");},650);\n"
"    return ok;}\n"
"  openSub(name);return true;};\n"
"var sx=0,sy=0,edge=\"\",lastTap=0;\n"
"document.addEventListener(\"touchstart\",function(e){\n"
"  var t=e.touches[0];sx=t.clientX;sy=t.clientY;\n"
"  var W=innerWidth,H=innerHeight;\n"
"  edge=sx<28?\"L\":sx>W-28?\"R\":sy<28?(sx<90?\"X\":\"T\"):sy>H-28?\"B\":\"\";\n"
"  var now=Date.now();\n"
"  if(!edge&&now-lastTap<320&&!window.__dySub)window.__dyAct(\"like\");\n"
"  lastTap=now;},{passive:true});\n"
"document.addEventListener(\"touchend\",function(e){\n"
"  var t=e.changedTouches[0],dx=t.clientX-sx,dy=t.clientY-sy;\n"
"  if(window.__dySub){if(edge===\"L\"&&dx>56)window.__dyBack();return;}\n"
"  if(edge===\"R\"&&dx<-56)window.__dyAct(\"comment\");\n"
"  else if(edge===\"L\"&&dx>56)window.__dyAct(\"message\");\n"
"  else if(edge===\"B\"&&dy<-56)window.__dyAct(\"share\");\n"
"  else if(edge===\"T\"&&dy>56)window.__dyAct(\"shoot\");\n"
"  else if(edge===\"X\"&&dy>56)post(\"douyinClose\");\n"
"  else if(!edge&&Math.abs(dy)>70&&Math.abs(dy)>Math.abs(dx)*1.4){\n"
"    document.dispatchEvent(new KeyboardEvent(\"keydown\",\n"
"      {key:dy<0?\"ArrowDown\":\"ArrowUp\",bubbles:true}));\n"
"    window.scrollBy(0,dy<0?innerHeight:-innerHeight);}},{passive:true});\n"
"/* 跨页恢复:私信/上传跳转后按意图开屏 */\n"
"var want=sessionStorage.getItem(\"dyWantSub\");\n"
"if(want&&want!==\"orig\"){sessionStorage.removeItem(\"dyWantSub\");\n"
"  setTimeout(function(){openSub(want);},600);}\n"
"else if(want===\"orig\"){sessionStorage.removeItem(\"dyWantSub\");\n"
"  window.__dySub=\"orig\";pure(false);}\n"
"})();\n";
static void wuiDouyinClose(void){
    if(!g_wuiDyBox)return;
    id_t box=g_wuiDyBox;g_wuiDyBox=NULL;g_wuiDyWeb=NULL;
    g_wuiDyVisible=0;g_wuiDyGen++;
    vBool(box,"setUserInteractionEnabled:",0);
    CGAffine_t tr={0.98,0,0,0.98,0,28.0};
    wuiAnimView(box,0.34,1.0,tr,0.0,^{
        v0(box,"removeFromSuperview");v0(box,"release");});
    crumbLog("webui douyin 收起 webui.douyin");
}
static void wuiDouyinHaptic(void){
    id_t cls=K("UIImpactFeedbackGenerator");
    if(!cls)return;
    id_t gen=((id_t(*)(id_t,SEL_T,long))objc_msgSend)(
        m0(cls,"alloc"),S("initWithStyle:"),1L); /* medium */
    if(gen){v0(gen,"prepare");v0(gen,"impactOccurred");v0(gen,"release");}
}
static void wuiDyEval(const char *js){
    if(!g_wuiDyWeb||!js)return;
    if(!respondsTo(g_wuiDyWeb,"evaluateJavaScript:completionHandler:"))return;
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        g_wuiDyWeb,S("evaluateJavaScript:completionHandler:"),ns(js),NULL);
}
/* 返回切换 AI:暂停视频,收起抖音层(保活登录态/播放位供切回),
   回聊天屏打开现有 AI 切换器选其他 AI */
static void wuiDouyinSwitchAI(void){
    wuiDyEval("document.querySelectorAll('video').forEach(function(v){"
              "try{v.pause();}catch(e){}});");
    g_wuiDyVisible=0;
    int gen=++g_wuiDyGen;
    id_t box=g_wuiDyBox;
    if(box){
        vBool(box,"setUserInteractionEnabled:",0);
        CGAffine_t tr={0.98,0,0,0.98,0,28.0};
        wuiAnimView(box,0.34,1.0,tr,0.0,^{
            if(gen==g_wuiDyGen&&box==g_wuiDyBox&&!g_wuiDyVisible)
                vBool(box,"setHidden:",1);});
    }
    dispatch_after(dispatch_time(0,200LL*1000000LL),
                   (void *)&_dispatch_main_q,^{
        if(gen!=g_wuiDyGen||g_wuiDyVisible)return;
        wuiEval("go('chat');openAISheet();");});
    crumbLog("webui douyin 返回切换AI webui.douyin");
}
static void wuiDyToast(const char *msg){
    char esc[512],js[640];
    wuiJsonEscape(esc,sizeof(esc),msg?msg:"");
    snprintf(js,sizeof(js),"window.__dyToast&&window.__dyToast(\"%s\");",esc);
    wuiDyEval(js);
}
/* 主题色/深浅跟随:开层与复用时注入,页面未就绪则延时补一发 */
static void wuiDyTheme(void){
    char hex[16];wuiThemeHex(hex,sizeof(hex));
    /* 对比度钳制(build435):白色/极浅主题色原样注入会让抖音发送钮/
       气泡白底白字,注入前按亮度压暗保色相(同网页/播放器口径) */
    if (hex[0] == '#' && strlen(hex) == 7) {
        long rgb = strtol(hex + 1, NULL, 16);
        double o[3] = {((rgb >> 16) & 255) / 255.0,
                       ((rgb >> 8) & 255) / 255.0, (rgb & 255) / 255.0};
        ceClampAccent435(o);
        snprintf(hex, sizeof(hex), "#%02x%02x%02x",
                 (int)(o[0] * 255.0 + 0.5), (int)(o[1] * 255.0 + 0.5),
                 (int)(o[2] * 255.0 + 0.5));
    }
    char js[160];
    snprintf(js,sizeof(js),
        "window.__dySetTheme&&window.__dySetTheme(\"%s\",\"%s\");",
        hex,wuiThemeModeStr());
    wuiDyEval(js);
    char *copy=wuiDup(js);
    dispatch_after(dispatch_time(0,1200LL*1000000LL),
                   (void *)&_dispatch_main_q,^{
        wuiDyEval(copy);free(copy);});
}
static void wuiDouyinCopy(id_t body){
    const char *tk[2]={"text","link"};
    const char *text=wuiGetStr(body,tk,2);
    if(!text||!text[0]){wuiDyToast("没有可复制的内容");return;}
    id_t pb=m0(K("UIPasteboard"),"generalPasteboard");
    if(pb&&respondsTo(pb,"setString:")){v1(pb,"setString:",ns(text));
        wuiDyToast("已复制");}
    else wuiDyToast("复制失败,长按链接手动复制");
    crumbLog("webui douyin copy len=%lu webui.douyin",
             (unsigned long)strlen(text));
}
static void wuiDouyinShare(id_t body){
    const char *tk[1]={"text"};const char *uk[1]={"url"};
    const char *text=wuiGetStr(body,tk,1);
    const char *url=wuiGetStr(body,uk,1);
    id_t cls=K("UIActivityViewController");
    id_t win=ceKeyWindow();
    id_t host=win?m0(win,"rootViewController"):NULL;
    if(!cls||!host||(!text&&!url)){wuiDyToast("分享面板打不开,可复制链接发送");return;}
    id_t items=m0(K("NSMutableArray"),"array");
    if(text&&text[0])v1(items,"addObject:",ns(text));
    if(url&&url[0]){id_t u=m1(K("NSURL"),"URLWithString:",ns(url));
        if(u)v1(items,"addObject:",u);}
    id_t vc=m2(m0(cls,"alloc"),
        "initWithActivityItems:applicationActivities:",items,NULL);
    if(!vc){wuiDyToast("分享面板打不开,可复制链接发送");return;}
    if(respondsTo(vc,"popoverPresentationController")){
        id_t pop=m0(vc,"popoverPresentationController");
        if(pop&&respondsTo(pop,"setSourceView:"))
            v1(pop,"setSourceView:",m0(host,"view"));}
    vPresent(host,"presentViewController:animated:completion:",vc,1);
    v0(vc,"release");
    crumbLog("webui douyin share webui.douyin");
}
/* 录制完成:base64 落 exports 再存相册(dbSaveVideoToAlbum 自带
   授权/成败提示);失败如实说,不假装已存 */
static void wuiDouyinSaveData(id_t body){
    const char *dk[2]={"dataUrl","data"};
    const char *nk[1]={"name"};
    const char *dataUrl=wuiGetStr(body,dk,2);
    const char *name=wuiGetStr(body,nk,1);
    if(!dataUrl||!dataUrl[0]){wuiDyToast("没有录制数据,没有保存");return;}
    const char *b64=strstr(dataUrl,"base64,");
    b64=b64?b64+7:dataUrl;
    if(strlen(b64)>96UL*1024*1024){
        wuiDyToast("录制文件太大了,没有保存");return;}
    id_t raw=m0(K("NSData"),"alloc");
    id_t data=(raw&&respondsTo(raw,"initWithBase64EncodedString:options:"))
        ?((id_t (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
            raw,S("initWithBase64EncodedString:options:"),ns(b64),0UL):NULL;
    if(!data||lengthOf(data)==0){
        wuiDyToast("录制数据读不出来,没有保存");
        if(data)v0(data,"release");return;}
    char safe[120];
    safeFolderName(name&&name[0]?name:"抖音录制",safe,sizeof(safe));
    if(!safe[0])snprintf(safe,sizeof(safe),"抖音录制");
    if(!g_exportsDir[0])
        snprintf(g_exportsDir,sizeof(g_exportsDir),
                 "%s/Documents/exports",g_root);
    mkdir(g_exportsDir,0755);
    char path[MAX_PATH];
    snprintf(path,sizeof(path),"%s/%s.mp4",g_exportsDir,safe);
    int wrote=m2(data,"writeToFile:atomically:",ns(path),(id_t)1)!=NULL;
    unsigned long bytes=lengthOf(data);
    v0(data,"release");
    crumbLog("webui douyin saveData bytes=%lu wrote=%d webui.douyin",
             bytes,wrote);
    if(!wrote){wuiDyToast("录制文件没写进去,没有保存");return;}
    dbSaveVideoToAlbum(path);
}
static void wuiSaveMedia(id_t body); /* 定义在后,抖音保存视频复用 */
static void wuiDouyin(id_t body){
    (void)body;
    if(!g_rootView){wuiToast("界面还没就绪,稍后再试");return;}
    if(g_wuiDyBox){ /* 复用保登录态 */
        g_wuiDyVisible=1;g_wuiDyGen++;
        if(g_dockBar)vBool(g_dockBar,"setHidden:",1);
        if(g_dbTitleAvatar)mD(g_dbTitleAvatar,"setAlpha:",0.01);
        vBool(g_wuiDyBox,"setHidden:",0);
        vBool(g_wuiDyBox,"setUserInteractionEnabled:",1);
        v1(g_rootView,"bringSubviewToFront:",g_wuiDyBox);
        CGAffine_t from={0.98,0,0,0.98,0,28.0},to={1,0,0,1,0,0};
        ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(
            g_wuiDyBox,S("setTransform:"),from);
        mD(g_wuiDyBox,"setAlpha:",0.0);
        wuiAnimView(g_wuiDyBox,0.42,CE_DAWN_DAMPING,to,1.0,NULL);
        wuiDyTheme();
        wuiDyEval("var v=document.querySelector('video.dyStage');"
                  "if(v){var p=v.play();if(p&&p.catch)p.catch(function(){});}");
        crumbLog("webui douyin 复用 webui.douyin");return;
    }
    CGRect_t sb=screenBounds();double W=sb.size.w,H=sb.size.h;
    id_t box=initFrame(C("UIView"),RECT(0,0,W,H));
    if(!box){wuiToast("抖音层没能打开");return;}
    v1(box,"setBackgroundColor:",m0(K("UIColor"),"blackColor"));
    v0(box,"retain");g_wuiDyBox=box;g_wuiDyVisible=1;g_wuiDyGen++;
    if(g_dockBar)vBool(g_dockBar,"setHidden:",1);
    if(g_dbTitleAvatar)mD(g_dbTitleAvatar,"setAlpha:",0.01);
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit",2);
    id_t cfg=m0(m0(K("WKWebViewConfiguration"),"alloc"),"init");
    id_t ucc=cfg?m0(cfg,"userContentController"):NULL;
    if(ucc&&respondsTo(ucc,"addScriptMessageHandler:name:")&&wuiBridgeEnsure())
        m2(ucc,"addScriptMessageHandler:name:",g_wuiBridge,ns("native"));
    if(ucc&&respondsTo(ucc,"addUserScript:")){
        id_t script=((id_t(*)(id_t,SEL_T,id_t,long,long))objc_msgSend)(
            m0(K("WKUserScript"),"alloc"),
            S("initWithSource:injectionTime:forMainFrameOnly:"),
            ns(kDyScript),1L,1L); /* documentEnd */
        if(script){v1(ucc,"addUserScript:",script);v0(script,"release");}
    }
    id_t prefs=cfg?m0(cfg,"preferences"):NULL;
    if(prefs&&respondsTo(prefs,"setJavaScriptEnabled:"))
        vBool(prefs,"setJavaScriptEnabled:",1);
    if(cfg&&respondsTo(cfg,"setAllowsInlineMediaPlayback:"))
        vBool(cfg,"setAllowsInlineMediaPlayback:",1);
    if(cfg&&respondsTo(cfg,"setMediaTypesRequiringUserActionForPlayback:"))
        ((void(*)(id_t,SEL_T,unsigned long))objc_msgSend)(
            cfg,S("setMediaTypesRequiringUserActionForPlayback:"),0UL);
    id_t web=((id_t(*)(id_t,SEL_T,CGRect_t,id_t))objc_msgSend)(
        m0(K("WKWebView"),"alloc"),S("initWithFrame:configuration:"),
        RECT(0,0,W,H),cfg);
    if(cfg)v0(cfg,"release");
    if(!web){wuiDouyinClose();wuiToast("抖音层没能打开");return;}
    g_wuiDyWeb=web;
    vBool(web,"setAllowsBackForwardNavigationGestures:",0);
    if(respondsTo(web,"setCustomUserAgent:"))
        v1(web,"setCustomUserAgent:",ns(
          "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
          "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 "
          "Mobile/15E148 Safari/604.1")); /* 手机UA:桌面UA会进精选双列网格 */
    v1(box,"addSubview:",web);v0(web,"release");
    v1(g_rootView,"addSubview:",box);
    CGAffine_t from={0.98,0,0,0.98,0,28.0},to={1,0,0,1,0,0};
    ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(box,S("setTransform:"),from);
    mD(box,"setAlpha:",0.0);
    wuiAnimView(box,0.42,CE_DAWN_DAMPING,to,1.0,NULL);
    id_t u=m1(K("NSURL"),"URLWithString:",ns("https://www.douyin.com/"));
    id_t req=u?m1(K("NSURLRequest"),"requestWithURL:",u):NULL;
    if(req)v1(web,"loadRequest:",req);
    wuiDyTheme();
    wuiToast("抖音:双击点赞,边缘滑动进评论/私信/转发/拍,左上角返回切换 AI");
    crumbLog("webui douyin 打开 webui.douyin");
}
/* ---------- tool / mine 按 name 真分发 ---------- */
static void wuiTool(id_t body) {
    const char *nk[2] = { "name", "tool" };
    const char *name = wuiGetStr(body, nk, 2);
    if (!name) name = "";
    char nameCopy[64];
    snprintf(nameCopy, sizeof(nameCopy), "%s", name);
    crumbLog("webui tool name=%s webui.tool", nameCopy);
    /* 不开面板的先走(不 prep,免清状态副作用) */
    if (!strcmp(nameCopy, "clearPending")) { wuiClearPending(); return; }
    if (!strcmp(nameCopy, "download")) {
        kickIconFetch();   /* 09 缺图自动补,补完自己刷回来 */
        wuiToast("正在补齐官方图标缓存");
        return;
    }
    if (!strcmp(nameCopy, "bindPack")) {
        const char *pk[2] = { "pack", "packName" };
        wuiPackSetCurrent(body, wuiGetStr(body, pk, 2));
        return;
    }
    if (!strcmp(nameCopy, "previewPack")) { wuiPackPreview(body); return; }
    if (!strcmp(nameCopy, "bind")) { wuiToolBind(body); return; }
    if (!strcmp(nameCopy, "chat_sendLib") ||
        !strcmp(nameCopy, "chat_image") ||
        !strcmp(nameCopy, "chat_file")) {
        const char *kind = !strcmp(nameCopy, "chat_sendLib") ? "sendLib" :
                           !strcmp(nameCopy, "chat_image") ? "image" : "file";
        /* 复用 chatAttach:临时拼 body 字典(kind+原 ai) */
        id_t d = m0(K("NSMutableDictionary"), "dictionary");
        m2(d, "setObject:forKey:", ns(kind), ns("kind"));
        id_t ai = wuiGet(body, "ai");
        if (ai) m2(d, "setObject:forKey:", ai, ns("ai"));
        wuiChatAttach(d);
        return;
    }
    /* 开原生面板的:先清通用宿主态,保弹窗盖网页不落网页下 */
    wuiPrepNativePanel(nameCopy);
    if (!strcmp(nameCopy, "scan")) stShowPanelAnchor(NULL);
    else if (!strcmp(nameCopy, "health")) packHealthCheck();
    else if (!strcmp(nameCopy, "cache")) mineShowDangerConfirm(1);
    else if (!strcmp(nameCopy, "backup")) mineShowBackup();
    else if (!strcmp(nameCopy, "restore")) onImportPicker(NULL, NULL, NULL);
    else if (!strcmp(nameCopy, "resetDb")) mineShowDangerConfirm(0);
    else if (!strcmp(nameCopy, "cutout")) cutShowPanelAnchor(NULL);
    else if (!strcmp(nameCopy, "daily")) dpShow();
    else if (!strcmp(nameCopy, "dlmgr")) dlShow(); /* build416 下载管理入口补回工具页(DawnUI) */
    else wuiUnavailable(nameCopy);
}
static void wuiMine(id_t body) {
    const char *nk[2] = { "name", "item" };
    const char *name = wuiGetStr(body, nk, 2);
    if (!name) name = "";
    char nameCopy[64];
    snprintf(nameCopy, sizeof(nameCopy), "%s", name);
    crumbLog("webui mine name=%s webui.mine", nameCopy);
    /* 联系外链:常量同 onContact(16)101/102/103,不经 sender tag */
    if (!strcmp(nameCopy, "contactQQ")) {
        openURLString("mqq://im/chat?chat_type=wpa&uin=530968131&version=1&src_type=web");
        wuiToast("正在打开 QQ 加好友…没反应说明没装 QQ");
        return;
    }
    if (!strcmp(nameCopy, "contactGroup")) {
        openURLString("mqqapi://card/show_pslcard?src_type=internal&version=1&uin=928618498&card_type=group&source=qrcode");
        wuiToast("正在打开 QQ 群…没反应说明没装 QQ");
        return;
    }
    if (!strcmp(nameCopy, "contactCoolapk")) {
        openURLString("https://www.coolapk.com/u/1783899");
        wuiToast("正在打开酷安主页");
        return;
    }
    wuiPrepNativePanel(nameCopy);
    if (!strcmp(nameCopy, "favorites")) mineShowFavorites();
    else if (!strcmp(nameCopy, "submit")) mineShowSubmit();
    else if (!strcmp(nameCopy, "loginExport")) {
        loginExportAsk();
        /* loginExportAsk(26)只建卡未调 minePresentModal(build335
           后 mineOpenModal 只建壳):补 present,否则卡不可见。
           minePresentModal 有 g_minePresented 守卫,重复调无害。 */
        minePresentModal();
    }
    else if (!strcmp(nameCopy, "loginImport")) loginImportAsk();
    else if (!strcmp(nameCopy, "about")) showAboutPanel();
    else wuiUnavailable(nameCopy);
}
/* ---------- saveImage / scanQR / 订阅 / 日志(build399 追加) ---------- */
static void wuiSaveImage(id_t body) {
    const char *dk[3] = { "dataUrl", "data", "base64" };
    const char *nk[2] = { "name", "fileName" };
    const char *dataUrl = wuiGetStr(body, dk, 3);
    const char *name = wuiGetStr(body, nk, 2);
    if (!dataUrl || !dataUrl[0]) { wuiToast("没有图片数据,没有保存"); return; }
    /* data:image/png;base64,XXXX 或裸 base64 都认 */
    const char *b64 = strstr(dataUrl, "base64,");
    b64 = b64 ? b64 + 7 : dataUrl;
    if (strlen(b64) > 32UL * 1024 * 1024) {
        wuiToast("图片太大了,没有保存");
        return;
    }
    id_t data = NULL;
    if (respondsTo(K("NSData"), "alloc")) {
        id_t raw = m0(K("NSData"), "alloc");
        if (raw && respondsTo(raw, "initWithBase64EncodedString:options:"))
            data = ((id_t (*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(
                raw, S("initWithBase64EncodedString:options:"), ns(b64), 0UL);
    }
    if (!data || lengthOf(data) == 0) {
        crumbLog("webui saveImage base64 解码失败 webui.save");
        wuiToast("图片数据读不出来,没有保存");
        if (data) v0(data, "release");
        return;
    }
    id_t img = m1(K("UIImage"), "imageWithData:", data);
    if (!img) {
        wuiToast("这不是能识别的图片,没有保存");
        v0(data, "release");
        return;
    }
    /* 落一份到 exports(文件名消毒)再走 discSaveToAlbum(18,
       PHPhotoLibrary addOnly 授权+完成提示齐全);相册失败时
       文件仍在应用内可取,不假装已存。 */
    char safe[120];
    safeFolderName(name && name[0] ? name : "image", safe, sizeof(safe));
    if (!safe[0]) snprintf(safe, sizeof(safe), "image");
    const char *ext = strstr(dataUrl, "image/jpeg") ? "jpg" :
                      strstr(dataUrl, "image/webp") ? "webp" : "png";
    if (!g_exportsDir[0])
        snprintf(g_exportsDir, sizeof(g_exportsDir),
                 "%s/Documents/exports", g_root);
    mkdir(g_exportsDir, 0755);
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/%s.%s", g_exportsDir, safe, ext);
    int wrote = m2(data, "writeToFile:atomically:", ns(path),
                   (id_t)1) != NULL;
    crumbLog("webui saveImage bytes=%lu wrote=%d path=%s webui.save",
             lengthOf(data), wrote, path);
    v0(data, "release");
    wuiPrepNativePanel("saveImage");
    discSaveToAlbum(img);   /* 成功/失败都 showNotice 盖网页 */
}
/* ---------- saveMedia 长按下载(网页媒体预览/附件格子) ----------
   逻辑复用既有下载链 dbDownloadUrl(35):真后台下载+cookie+进度
   胶囊,落 dlDir() 下载目录并写下载管理记录(dlRecOnDone);
   mode=album 走 thenAction=2,下完直存相册(dbSaveImage/VideoToAlbum,
   授权/失败提示齐全);mode=download 走 thenAction=1,下完弹完成
   去向(图/视频可再选存相册)。本桥只做校验/命名/分发,不另造
   下载实现,不在开始时假报已保存。 */
static void wuiSaveMediaUrlExt(const char *url, char *out, size_t cap);
static int wuiSaveMediaKind(const char *kind, const char *url) {
    /* dbDownloadUrl kind 口径:1图 2文件 3视频 */
    if (kind) {
        if (!strcmp(kind, "image")) return 1;
        if (!strcmp(kind, "video")) return 3;
        if (!strcmp(kind, "file") || !strcmp(kind, "link") ||
            !strcmp(kind, "audio")) return 2;
    }
    if (!strncmp(url, "data:image/", 11)) return 1;
    if (!strncmp(url, "data:video/", 11)) return 3;
    char ext[16]; wuiSaveMediaUrlExt(url, ext, sizeof(ext));
    const char *imgExts[] = { "png", "jpg", "jpeg", "gif", "webp",
                              "heic", "heif", "bmp", "svg" };
    const char *vidExts[] = { "mp4", "mov", "m4v", "webm", "mkv", "avi" };
    for (size_t i = 0; i < sizeof(imgExts) / sizeof(imgExts[0]); i++)
        if (strEqNoCase(ext, imgExts[i])) return 1;
    for (size_t i = 0; i < sizeof(vidExts) / sizeof(vidExts[0]); i++)
        if (strEqNoCase(ext, vidExts[i])) return 3;
    return 2;
}
/* 从 URL 路径取扩展名(去 query/fragment);取不到返回空串 */
static void wuiSaveMediaUrlExt(const char *url, char *out, size_t cap) {
    out[0] = 0;
    if (!strncmp(url, "data:", 5)) {
        const char *mime = url + 5;
        const char *slash = strchr(mime, '/');
        if (!slash) return;
        const char *end = slash + 1;
        while (*end && *end != ';' && *end != ',') end++;
        size_t n = (size_t)(end - (slash + 1));
        if (n == 0 || n >= cap) return;
        memcpy(out, slash + 1, n); out[n] = 0;
        if (!strcmp(out, "jpeg")) snprintf(out, cap, "jpg");
        else if (!strcmp(out, "quicktime")) snprintf(out, cap, "mov");
        else if (!strcmp(out, "x-m4v")) snprintf(out, cap, "m4v");
        else if (!strcmp(out, "svg+xml")) snprintf(out, cap, "svg");
        else if (!strcmp(out, "mpeg")) snprintf(out, cap, "mp3");
        return;
    }
    const char *pathEnd = url + strcspn(url, "?#");
    const char *dot = NULL;
    for (const char *p = url; p < pathEnd; p++)
        if (*p == '.') dot = p;
        else if (*p == '/') dot = NULL;
    if (!dot || dot + 1 >= pathEnd) return;
    size_t n = (size_t)(pathEnd - (dot + 1));
    if (n == 0 || n > 8 || n >= cap) return;
    for (size_t i = 0; i < n; i++) {
        char c = dot[1 + i];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9'))) { out[0] = 0; return; }
        out[i] = c;
    }
    out[n] = 0;
}
static void wuiSaveMedia(id_t body) {
    const char *uk[2] = { "url", "link" };
    const char *nk[2] = { "name", "fileName" };
    const char *kk[1] = { "kind" };
    const char *mk[1] = { "mode" };
    const char *ck[1] = { "cover" };
    const char *url = wuiGetStr(body, uk, 2);
    const char *name = wuiGetStr(body, nk, 2);
    const char *kind = wuiGetStr(body, kk, 1);
    const char *mode = wuiGetStr(body, mk, 1);
    /* 视频地址未就绪时网页已把封面作为 url 发来;此处再兜一层 */
    if ((!url || !url[0]) && wuiGetStr(body, ck, 1)) {
        url = wuiGetStr(body, ck, 1);
        kind = "image";
    }
    if (!url || !url[0]) { wuiToast("这个附件地址还没就绪,没有下载"); return; }
    if (!strncmp(url, "blob:", 5)) {
        wuiToast("这个附件还没转换好,暂时不能下载");
        return;
    }
    if (!strncmp(url, "idmedia://", 10)) {
        /* build427 已发附件长按保存:本地副本直存相册/拷下载目录 */
        char lpath[MAX_PATH];
        if (!wuiIdMediaPath(url, lpath, sizeof(lpath)) ||
            dbFileSize(lpath) <= 0) {
            wuiToast("这个附件文件不在了,没有保存");
            return;
        }
        int lkind = wuiSaveMediaKind(kind, lpath);
        int lal = mode && !strcmp(mode, "album") && lkind != 2;
        wuiPrepNativePanel("saveMedia");
        if (lal) {
            wuiToast("正在保存到相册…");
            if (lkind == 3) dbSaveVideoToAlbum(lpath);
            else dbSaveImageToAlbum(lpath);
        } else {
            char dir[MAX_PATH], dst[MAX_PATH];
            dlDir(dir, sizeof(dir)); dbMkdirs(dir);
            const char *bn = strrchr(lpath, '/');
            bn = bn ? bn + 1 : lpath;
            const char *nm2 = name && name[0] ? name : bn;
            char safe2[180]; size_t si2 = 0;
            for (const char *q = nm2; *q && si2 < sizeof(safe2) - 1; q++)
                safe2[si2++] = (*q == '/' || *q == '\\' ||
                                (unsigned char)*q < 32) ? '_' : *q;
            safe2[si2] = 0;
            if (!safe2[0]) snprintf(safe2, sizeof(safe2), "%s", bn);
            snprintf(dst, sizeof(dst), "%s/%s", dir, safe2);
            if (access(dst, F_OK) == 0) {
                char ts[32]; dbTimeStamp(ts, sizeof(ts));
                const char *dot = strrchr(safe2, '.');
                if (dot && dot != safe2)
                    snprintf(dst, sizeof(dst), "%s/%.*s-%s%s", dir,
                             (int)(dot - safe2), safe2, ts, dot);
                else snprintf(dst, sizeof(dst), "%s/%s-%s", dir, safe2, ts);
            }
            if (copyFileBytes(lpath, dst) > 0) {
                dlRecOnDone(dst, safe2);
                wuiToast("已下载,完成后在下载管理里查看");
            } else wuiToast("保存失败,没有下载");
        }
        return;
    }
    int isHttp = !strncmp(url, "http://", 7) || !strncmp(url, "https://", 8);
    int isData = !strncmp(url, "data:image/", 11) ||
                 !strncmp(url, "data:video/", 11) ||
                 !strncmp(url, "data:audio/", 11);
    if (!isHttp && !isData) { wuiToast("这个链接不能下载"); return; }
    /* http 链接进后台 job(url 缓冲 4096);data: 同步解码落盘不进 job,
       直传指针不截断。超长链接如实拒绝,不下半截地址。 */
    if (isHttp && strlen(url) > 4000) {
        wuiToast("链接太长了,没有下载");
        return;
    }
    if (isData && strlen(url) > 64UL * 1024 * 1024) {
        wuiToast("文件太大了,没有下载");
        return;
    }
    int dlKind = wuiSaveMediaKind(kind, url);
    int album = mode && !strcmp(mode, "album");
    if (album && dlKind == 2) {
        album = 0;
        wuiToast("文件不能存相册,改为下载文件");
    }
    /* 命名:清洗路径符/控制符,通用名或无扩展名时按 URL/类型补齐,
       保证下载管理分类与相册入册认得出格式 */
    char safe[180]; size_t si = 0;
    const char *nm = name && name[0] ? name : "";
    if (!strcmp(nm, "附件预览") || !strcmp(nm, "链接预览") ||
        !strcmp(nm, "扫码链接") || !strcmp(nm, "附件") ||
        !strcmp(nm, "图片") || !strcmp(nm, "视频") ||
        !strcmp(nm, "文件") || !strcmp(nm, "链接"))
        nm = "";
    for (const char *q = nm; *q && si < sizeof(safe) - 16; q++)
        safe[si++] = (*q == '/' || *q == '\\' || *q == ':' ||
                      (unsigned char)*q < 32) ? '_' : *q;
    safe[si] = 0;
    /* 截断不切半个 UTF-8,否则文件名转 NSString 可能失败 */
    if (si > 0) {
        size_t k = si;
        while (k > 0 && ((unsigned char)safe[k - 1] & 0xC0) == 0x80) k--;
        if (k > 0 && (unsigned char)safe[k - 1] >= 0xC0) {
            int need = (unsigned char)safe[k - 1] >= 0xF0 ? 4 :
                       (unsigned char)safe[k - 1] >= 0xE0 ? 3 : 2;
            if (si - (k - 1) < (size_t)need) { si = k - 1; safe[si] = 0; }
        }
    }
    while (si > 0 && (safe[si - 1] == ' ' || safe[si - 1] == '.'))
        safe[--si] = 0;
    char ext[16]; wuiSaveMediaUrlExt(url, ext, sizeof(ext));
    if (!ext[0])
        snprintf(ext, sizeof(ext), "%s",
                 dlKind == 1 ? "jpg" : dlKind == 3 ? "mp4" : "");
    if (!safe[0]) {
        if (isHttp) {
            /* URL 路径 basename 带扩展名时用它(签名参数不进文件名) */
            const char *pathEnd = url + strcspn(url, "?#");
            const char *base = url;
            for (const char *p = url; p < pathEnd; p++)
                if (*p == '/') base = p + 1;
            size_t bn = (size_t)(pathEnd - base);
            if (bn > 0 && bn < sizeof(safe) - 16 &&
                memchr(base, '.', bn)) {
                memcpy(safe, base, bn); safe[bn] = 0;
                id_t dec = m0(ns(safe), "stringByRemovingPercentEncoding");
                const char *decUtf8 = dec ? utf8(dec) : NULL;
                if (decUtf8 && decUtf8[0] &&
                    strlen(decUtf8) < sizeof(safe) - 16)
                    snprintf(safe, sizeof(safe), "%s", decUtf8);
                for (char *q = safe; *q; q++)
                    if (*q == '\\' || *q == ':' ||
                        (unsigned char)*q < 32) *q = '_';
            }
        }
        if (!safe[0])
            snprintf(safe, sizeof(safe), "%s",
                     dlKind == 1 ? "图片" : dlKind == 3 ? "视频" : "文件");
    }
    if (ext[0] && !extIs(safe, ext)) {
        const char *dot = strrchr(safe, '.');
        int hasExt = dot && dot != safe && dot[1] &&
                     strlen(dot + 1) <= 8 && !strchr(dot, ' ');
        if (!hasExt) {
            size_t sl = strlen(safe);
            snprintf(safe + sl, sizeof(safe) - sl, ".%s", ext);
        }
    }
    crumbLog("webui saveMedia kind=%d album=%d name=%s webui.save",
             dlKind, album, safe);
    wuiPrepNativePanel("saveMedia");
    if (album) wuiToast("正在保存到相册…");
    else wuiToast("开始下载,完成后在下载管理里查看");
    dbDownloadUrl(url, safe, dlKind, album ? 2 : 1);
}
/* scanQR:AVCaptureMetadataOutput 扫码覆盖层盖 webui。
   delegate 方法加在 CEWebUIBridge 类上(wuiBridgeEnsure 注册):
   captureOutput:didOutputMetadataObjects:fromConnection:。
   无权限如实 toast+引导去系统设置,不假装在扫。 */
static void wuiScanClose(void) {
    if (g_wuiScanSession) {
        if (respondsTo(g_wuiScanSession, "stopRunning"))
            v0(g_wuiScanSession, "stopRunning");
        v0(g_wuiScanSession, "release");
        g_wuiScanSession = NULL;
    }
    if (g_wuiScanBox) {
        id_t box = g_wuiScanBox;
        g_wuiScanBox = NULL;
        v0(box, "retain");   /* 退场动画期保活,done 配平 */
        /* DawnUI 关闭:dawn-exit 下滑淡出完才移除,退场不穿透 */
        wuiDawnOut(box, ^{
            v0(box, "removeFromSuperview");
            v0(box, "release");
            v0(box, "release");
        });
    }
}
static void wuiOnScanCloseTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    g_wuiScanDone = 1;
    wuiScanClose();
    crumbLog("webui scanQR 手动关闭 webui.scan");
}
static void wuiOnScanMetadata(id_t self, SEL_T cmd, id_t output,
                              id_t objects, id_t conn) {
    (void)self; (void)cmd; (void)output; (void)conn;
    if (g_wuiScanDone) return;
    unsigned long n = (objects && isKindOf(objects, "NSArray"))
                    ? countOf(objects) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t o = atIndex(objects, i);
        if (!o || !respondsTo(o, "stringValue")) continue;
        const char *text = utf8(m0(o, "stringValue"));
        if (!text || !text[0]) continue;
        g_wuiScanDone = 1;
        char *copy = wuiDup(text);
        /* metadata 回调在后台队列:回主队列关层+注入 */
        dispatch_after(dispatch_time(0, 0), (void *)&_dispatch_main_q, ^{
            wuiScanClose();
            size_t cap = strlen(copy ? copy : "") * 6 + 160;
            char *js = (char *)malloc(cap);
            if (js) {
                int head = snprintf(js, cap,
                    "window.__onNativeScan&&window.__onNativeScan({text:\"");
                size_t o2 = head > 0 ? (size_t)head : 0;
                if (o2 < cap) o2 += wuiJsonEscape(js + o2, cap - o2,
                                                  copy ? copy : "");
                if (o2 + 4 < cap) snprintf(js + o2, cap - o2, "\"});");
                wuiEval(js);
                free(js);
            }
            crumbLog("webui scanQR 扫到 len=%lu webui.scan",
                     (unsigned long)strlen(copy ? copy : ""));
            free(copy);
        });
        return;
    }
}
static void wuiScanBuild(void) {
    if (g_wuiScanBox || !g_rootView) return;
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",
           RTLD_NOW_LAZY);
    id_t sessCls = K("AVCaptureSession");
    id_t devCls = K("AVCaptureDevice");
    id_t dev = devCls && respondsTo(devCls, "defaultDeviceWithMediaType:")
             ? m1(devCls, "defaultDeviceWithMediaType:", ns("vide")) : NULL;
    if (!sessCls || !dev) {
        wuiToast("相机打不开,扫码用不了");
        return;
    }
    id_t session = m0(m0(sessCls, "alloc"), "init");
    id_t inCls = K("AVCaptureDeviceInput");
    id_t input = inCls ? ((id_t (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
        inCls, S("deviceInputWithDevice:error:"), dev, NULL) : NULL;
    id_t metaOut = m0(m0(K("AVCaptureMetadataOutput"), "alloc"), "init");
    int okIn = input && ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
        session, S("canAddInput:"), input);
    int okOut = metaOut && ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
        session, S("canAddOutput:"), metaOut);
    if (!session || !okIn || !okOut) {
        if (session) v0(session, "release");
        wuiToast("相机打不开,扫码用不了");
        return;
    }
    v1(session, "addInput:", input);
    v1(session, "addOutput:", metaOut);
    /* delegate 队列:后台串行队列(系统要求),回调里回主队列 */
    id_t queue = NULL;
    if (K("NSOperationQueue")) {
        queue = m0(m0(K("NSOperationQueue"), "alloc"), "init");
        if (queue && respondsTo(queue, "setMaxConcurrentOperationCount:"))
            v1Long(queue, "setMaxConcurrentOperationCount:", 1);
    }
    if (respondsTo(metaOut, "setMetadataObjectsDelegate:queue:"))
        m2(metaOut, "setMetadataObjectsDelegate:queue:",
           g_wuiBridge, queue);
    /* 只认二维码(须在 addOutput 后设,available 才准) */
    id_t types = m0(K("NSMutableArray"), "array");
    const char *want[3] = { "org.iso.QRCode", "org.iso.Aztec",
                            "org.iso.PDF417" };
    id_t avail = respondsTo(metaOut, "availableMetadataObjectTypes")
               ? m0(metaOut, "availableMetadataObjectTypes") : NULL;
    for (int i = 0; i < 3; i++) {
        int has = 0;
        unsigned long an = avail ? countOf(avail) : 0;
        for (unsigned long k = 0; k < an; k++)
            if (!strcmp(utf8(atIndex(avail, k)), want[i])) has = 1;
        if (has || !avail) v1(types, "addObject:", ns(want[i]));
    }
    if (respondsTo(metaOut, "setMetadataObjectTypes:"))
        v1(metaOut, "setMetadataObjectTypes:", types);
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t box = initFrame(C("UIView"), RECT(0, 0, W, H));
    if (!box) { v0(session, "release"); return; }
    v1(box, "setBackgroundColor:", m0(K("UIColor"), "blackColor"));
    v0(box, "retain");
    g_wuiScanBox = box;
    g_wuiScanSession = session;   /* alloc 持有,关层 release */
    g_wuiScanDone = 0;
    id_t prevCls = K("AVCaptureVideoPreviewLayer");
    id_t preview = prevCls ? ((id_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(prevCls, "alloc"), S("initWithSession:"), session) : NULL;
    if (preview) {
        vR(preview, "setFrame:", RECT(0, 0, W, H));
        if (respondsTo(preview, "setVideoGravity:"))
            v1(preview, "setVideoGravity:",
               ns("AVLayerVideoGravityResizeAspectFill"));
        id_t conn = respondsTo(preview, "connection")
                  ? m0(preview, "connection") : NULL;
        if (conn && respondsTo(conn, "isVideoOrientationSupported") &&
            mBool0(conn, "isVideoOrientationSupported"))
            v1Long(conn, "setVideoOrientation:", 1);   /* 竖屏 */
        id_t hostLayer = m0(box, "layer");
        if (hostLayer) v1(hostLayer, "addSublayer:", preview);
        v0(preview, "release");   /* layer 树持有 */
    }
    newLabel(box, 20, ceSafeTop() + 14, W - 140, 28,
             "扫一扫", 17.5, 0.36, m0(K("UIColor"), "whiteColor"));
    id_t closeBtn = btnGhost("关闭", RECT(W - 92, ceSafeTop() + 10, 72, 36),
                             15.0);
    if (closeBtn) {
        v1(closeBtn, "setAccessibilityLabel:", ns("关闭扫码"));
        vTarget(closeBtn, "addTarget:action:forControlEvents:",
                g_wuiBridge, S("wuiScanCloseTap:"),
                BTN_EVENT_TOUCH_UP);
        v1(box, "addSubview:", closeBtn);
    }
    /* 取景框提示(居中方框边框) */
    double fw = W - 120.0;
    id_t frame = initFrame(C("UIView"),
                           RECT(60, (H - fw) / 2.0, fw, fw));
    if (frame) {
        v1(frame, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(frame, "setUserInteractionEnabled:", 0);
        id_t fl = m0(frame, "layer");
        if (fl) {
            mD(fl, "setCornerRadius:", 24.0);
            mD(fl, "setBorderWidth:", 2.0);
            id_t green = m0(K("UIColor"), "systemGreenColor");
            if (green && respondsTo(fl, "setBorderColor:"))
                v1(fl, "setBorderColor:", (id_t)m0(green, "CGColor"));
        }
        v1(box, "addSubview:", frame);
    }
    v1(g_rootView, "addSubview:", box);   /* 盖 webui */
    wuiDawnIn(box);   /* DawnUI 展开弹簧+圆角裁切,预览层随容器 */
    /* startRunning 可能阻塞:后台线程启动(同相机控件口径) */
    id_t thrCls = K("NSThread");
    if (thrCls && respondsTo(thrCls, "detachNewThreadSelector:toTarget:withObject:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, id_t))objc_msgSend)(
            thrCls, S("detachNewThreadSelector:toTarget:withObject:"),
            S("startRunning"), session, NULL);
    else v0(session, "startRunning");
    crumbLog("webui scanQR 覆盖层打开 webui.scan");
}
static void wuiScanQR(void) {
    if (g_wuiScanBox) return;
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",
           RTLD_NOW_LAZY);
    id_t devCls = K("AVCaptureDevice");
    if (!devCls) { wuiToast("相机组件不可用,扫码用不了"); return; }
    long auth = respondsTo(devCls, "authorizationStatusForMediaType:")
        ? (long)((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
              devCls, S("authorizationStatusForMediaType:"), ns("vide"))
        : 3;
    if (auth == 3) { wuiScanBuild(); return; }   /* 已授权 */
    if (auth == 0 && respondsTo(devCls, "requestAccessForMediaType:completionHandler:")) {
        /* 未决定:系统弹窗问,同意后主队列建层 */
        void (^handler)(signed char) = ^(signed char granted) {
            dispatch_after(dispatch_time(0, 0),
                           (void *)&_dispatch_main_q, ^{
                if (granted) wuiScanBuild();
                else wuiToast("相机权限没开。去系统设置里允许本应用使用相机后再扫码");
            });
        };
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            devCls, S("requestAccessForMediaType:completionHandler:"),
            ns("vide"), _Block_copy(handler));
        return;
    }
    /* 拒绝/受限:如实引导,不假装在扫 */
    crumbLog("webui scanQR 无相机权限 auth=%ld webui.scan", auth);
    wuiToast("相机权限没开。去系统设置里允许本应用使用相机后再扫码");
}
/* 订阅:链接存 NSUserDefaults(ce.sub.urls 数组)只是中转,
   subAdd/subUpdate 保存后立刻触发原生网络中心导入解析
   (IDNetworkHubBridge.importWebSubscriptions,紫序原版资料库);
   后台拉取校验只作连通提示,节点以原生网络中心为准。
   日志环只记事件不记完整链接。 */
static void wuiSubImportNative(void) {
    id_t bridgeCls = objc_getClass("IDNetworkHubBridge");
    if (bridgeCls && respondsTo(bridgeCls, "importWebSubscriptions"))
        v0(bridgeCls, "importWebSubscriptions");
}
#define WUI_SUB_KEY "ce.sub.urls"
static void wuiSubLogAdd(const char *msg) {
    for (int i = 5; i > 0; i--)
        snprintf(g_wuiSubLog[i], sizeof(g_wuiSubLog[0]), "%s",
                 g_wuiSubLog[i - 1]);
    snprintf(g_wuiSubLog[0], sizeof(g_wuiSubLog[0]), "%s",
             msg ? msg : "");
}
static id_t wuiSubUrls(void) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    id_t arr = ud ? m1(ud, "objectForKey:", ns(WUI_SUB_KEY)) : NULL;
    id_t out = m0(K("NSMutableArray"), "array");
    if (arr && isKindOf(arr, "NSArray")) {
        unsigned long n = countOf(arr);
        for (unsigned long i = 0; i < n && i < 20; i++) {
            id_t v = atIndex(arr, i);
            if (v && isKindOf(v, "NSString") && utf8(v)[0])
                v1(out, "addObject:", v);
        }
    }
    return out;
}
static void wuiEmitSub(const char *note) {
    id_t urls = wuiSubUrls();
    unsigned long n = urls ? countOf(urls) : 0;
    char *js = NULL; size_t len = 0, cap = 0;
    long nodeCount = vpnNodeCount();
    char head[160];
    snprintf(head, sizeof(head),
        "window.__onNativeSub&&window.__onNativeSub({nodes:%ld,subs:[",
        nodeCount);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (unsigned long i = 0; ok && i < n; i++) {
        char eu[4096];
        wuiJsonEscape(eu, sizeof(eu), utf8(atIndex(urls, i)));
        ok = wuiBufAdd(&js, &len, &cap, i ? "\"" : "\"") &&
             wuiBufAdd(&js, &len, &cap, eu) &&
             wuiBufAdd(&js, &len, &cap, "\"");
        if (ok && i + 1 < n) ok = wuiBufAdd(&js, &len, &cap, ",");
    }
    if (ok && note && note[0]) {
        /* message 供网页 toast 更新结果;普通 subInfo 不带 note,
           不会反复弹旧结果。 */
        char em[1400];
        wuiJsonEscape(em, sizeof(em), note);
        ok = wuiBufAdd(&js, &len, &cap, "],message:\"") &&
             wuiBufAdd(&js, &len, &cap, em) &&
             wuiBufAdd(&js, &len, &cap, "\",rules:[");
    } else if (ok) ok = wuiBufAdd(&js, &len, &cap, "],rules:[");
    if (ok) ok = wuiBufAdd(&js, &len, &cap,
        "\"Muse / Gemini / ChatGPT 走线路\","
        "\"豆包 / DeepSeek / Kimi / 千问 直连\","
        "\"节点与规则以网络中心为准\"],logs:[");
    int first = 1;
    if (ok && note && note[0]) {
        char en[1400];
        wuiJsonEscape(en, sizeof(en), note);
        ok = wuiBufAdd(&js, &len, &cap, "\"") &&
             wuiBufAdd(&js, &len, &cap, en) &&
             wuiBufAdd(&js, &len, &cap, "\"");
        first = 0;
    }
    for (int i = 0; ok && i < 6; i++) {
        if (!g_wuiSubLog[i][0]) continue;
        char en[1400];
        wuiJsonEscape(en, sizeof(en), g_wuiSubLog[i]);
        ok = wuiBufAdd(&js, &len, &cap, first ? "\"" : ",\"") &&
             wuiBufAdd(&js, &len, &cap, en) &&
             wuiBufAdd(&js, &len, &cap, "\"");
        first = 0;
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
}
/* 后台拉取校验一条订阅:ceHttpSync(01,主线程误调自拒)须后台。
   结果回主队列:记日志环+emit+toast 如实报。 */
static void wuiSubFetchCheck(char *urlCopy) {
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlCopy));
    id_t req = url ? m1(K("NSMutableURLRequest"), "requestWithURL:", url)
                   : NULL;
    if (req && respondsTo(req, "setTimeoutInterval:"))
        mD(req, "setTimeoutInterval:", 15.0);
    if (req && respondsTo(req, "setValue:forHTTPHeaderField:"))
        m2(req, "setValue:forHTTPHeaderField:",
           ns("IDIconStudio/1.0"), ns("User-Agent"));
    id_t resp = NULL;
    id_t data = req ? ceHttpSync(req, &resp, 20.0) : NULL;
    long code = resp && respondsTo(resp, "statusCode")
              ? (long)mLL(resp, "statusCode") : 0;
    unsigned long bytes = data ? lengthOf(data) : 0;
    char note[300];
    if (data && bytes > 0 && (code == 0 || (code >= 200 && code < 400)))
        snprintf(note, sizeof(note),
                 "订阅拉取成功:%lu 字节(HTTP %ld),已交网络中心解析",
                 bytes, code);
    else if (code > 0)
        snprintf(note, sizeof(note),
                 "订阅拉取失败:HTTP %ld,链接已保存可稍后更新", code);
    else
        snprintf(note, sizeof(note),
                 "订阅拉取失败:连不上或超时,链接已保存可稍后更新");
    if (data) v0(data, "release");
    if (resp) v0(resp, "release");
    char *noteCopy = wuiDup(note);
    dispatch_after(dispatch_time(0, 0), (void *)&_dispatch_main_q, ^{
        g_wuiSubBusy = 0;
        wuiSubLogAdd(noteCopy);
        crumbLog("webui sub 拉取校验 %s webui.sub", noteCopy);
        wuiToast(noteCopy);
        wuiEmitSub(NULL);
        free(noteCopy);
        free(urlCopy);
    });
    if (pool) v0(pool, "release");
}
static void wuiSubKickFetch(const char *url) {
    if (g_wuiSubBusy) {
        wuiToast("订阅正在拉取校验,稍等");
        wuiEmitSub("订阅正在拉取校验");
        return;
    }
    g_wuiSubBusy = 1;
    char *copy = wuiDup(url);
    id_t queue = m0(m0(K("NSOperationQueue"), "alloc"), "init");
    void (^work)(void) = ^(void) { wuiSubFetchCheck(copy); };
    if (queue && respondsTo(queue, "addOperationWithBlock:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            queue, S("addOperationWithBlock:"), _Block_copy(work));
    else { g_wuiSubBusy = 0; free(copy); wuiToast("拉取没能启动,稍后再试"); }
}
/* 轮询原生更新结果(idhub.subUpdateResult.v1,NetworkHubModel
   刷新完落盘):拿到就记日志+回网页 toast+刷统计;90 秒没结果
   明说超时,不让用户对着节点 0 猜。只记计数/脱敏文案。 */
static double g_wuiSubStartAt;
static void wuiSubPollResult(int tries) {
    dispatch_after(dispatch_time(0, 2000000000LL),
                   (void *)&_dispatch_main_q, ^{
        id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
        id_t r = ud ? m1(ud, "objectForKey:",
                         ns("idhub.subUpdateResult.v1")) : NULL;
        double at = 0; const char *msg = "";
        if (r && isKindOf(r, "NSDictionary")) {
            id_t atV = m1(r, "objectForKey:", ns("at"));
            if (atV && respondsTo(atV, "doubleValue"))
                at = mDouble(atV, "doubleValue");
            msg = utf8(m1(r, "objectForKey:", ns("message")));
        }
        if (at > g_wuiSubStartAt && msg && msg[0]) {
            char copy[400];
            snprintf(copy, sizeof(copy), "%s", msg);
            wuiSubLogAdd(copy);
            crumbLog("webui sub 更新结果 %s webui.sub", copy);
            wuiEmitSub(copy);
            wuiInjectStats();
            wuiEval("window.__onNativeData&&window.__onNativeData();");
            return;
        }
        if (tries >= 45) {
            const char *note = "订阅更新超时:原生网络中心未回结果,请打开网络中心看订阅状态";
            wuiSubLogAdd(note);
            crumbLog("webui sub 更新超时 webui.sub");
            wuiEmitSub(note);
            return;
        }
        wuiSubPollResult(tries + 1);
    });
}
static void wuiSubUpdate(void) {
    id_t urls = wuiSubUrls();
    unsigned long n = countOf(urls);
    /* 内置订阅只在原生资料库里、不在 ce.sub.urls:旧版 n==0
       直接返回,更新按钮点了等于没点,节点永远 0。无论旧库
       有没有链接都触发原生真刷新(含内置)。 */
    g_wuiSubStartAt = (double)time(NULL);
    wuiSubLogAdd("开始更新订阅");
    crumbLog("webui sub 开始更新 webui.sub");
    wuiEmitSub(NULL);
    wuiSubImportNative();
    wuiSubPollResult(0);
    if (n > 0) {
        /* 旧库链接另做拉取校验提示(解析以原生为准) */
        const char *last = utf8(atIndex(urls, n - 1));
        if (last && last[0]) wuiSubKickFetch(last);
    }
}

/* ===== build406 音乐播放器(DawnUI vinyl-scrub/scrub-wave/squash-play/
   transcript-sync 真组件机制在网页层;原生 AVAudioPlayer 真播放) =====
   曲库 Documents/Music,导入复制进沙盒(音频+同名 .lrc 歌词);
   AVAudioSession playback + Info.plist UIBackgroundModes audio 后台播;
   状态经 __onNativeMusic 回网页,tick 0.4s 推进度/播完自动下一首。 */
static id_t g_musPlayer; static int g_musIdx=-1, g_musMode; /*0顺序1循环2随机*/
/* build407 在线流:AVPlayer 播电台/粘贴链接(mp3/aac/m4a/HLS m3u8) */
static id_t g_musStream; static int g_musIsStream;
static char g_musStreamTitle[256], g_musStreamArtist[160], g_musStreamURL[2048];
typedef struct { long long value; int timescale; unsigned flags; long long epoch; } WuiCMTime;
static double wuiCMTimeSec(WuiCMTime t){
    if(t.timescale<=0||!(t.flags&1)) return 0;
    double v=(double)t.value/(double)t.timescale;
    return (v>0&&v<1e9)?v:0;}
static char g_musFiles[300][256]; static int g_musN;
static void wuiMusicDir(char *out,size_t cap){
    if(!g_root[0]) preparePaths();
    snprintf(out,cap,"%s/Documents/Music",g_root); mkdir(out,0755);
}
static int wuiMusIsAudio(const char *n){
    const char *e=strrchr(n,'.'); if(!e) return 0; e++;
    const char *exts[]={"mp3","m4a","aac","wav","aiff","aif","caf","flac","ogg","opus",NULL};
    for(int i=0;exts[i];i++) if(!strcasecmp(e,exts[i])) return 1;
    return 0;
}
static void wuiMusicScan(void){
    char dir[MAX_PATH]; wuiMusicDir(dir,sizeof(dir));
    g_musN=0;
    id_t fm=m0(K("NSFileManager"),"defaultManager");
    id_t list=fm?m2(fm,"contentsOfDirectoryAtPath:error:",ns(dir),NULL):NULL;
    unsigned long n=list?countOf(list):0;
    for(unsigned long i=0;i<n&&g_musN<300;i++){
        const char *name=utf8(atIndex(list,i));
        if(name&&wuiMusIsAudio(name))
            snprintf(g_musFiles[g_musN++],256,"%s",name);
    }
    /* 简单排序(文件名) */
    for(int i=0;i<g_musN;i++)for(int j=i+1;j<g_musN;j++)
        if(strcmp(g_musFiles[i],g_musFiles[j])>0){
            char t[256];snprintf(t,sizeof(t),"%s",g_musFiles[i]);
            snprintf(g_musFiles[i],256,"%s",g_musFiles[j]);
            snprintf(g_musFiles[j],256,"%s",t);}
    if(g_musIdx>=g_musN) g_musIdx=g_musN?0:-1;
}
static void wuiMusicMeta(const char *file,char *title,size_t tc,
                         char *artist,size_t ac,double *dur){
    snprintf(title,tc,"%s",file);
    char *dot=strrchr(title,'.'); if(dot)*dot=0;
    snprintf(artist,ac,"本地音乐"); *dur=0;
    char dir[MAX_PATH],path[MAX_PATH];
    wuiMusicDir(dir,sizeof(dir));
    snprintf(path,sizeof(path),"%s/%s",dir,file);
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",2);
    id_t assetCls=K("AVURLAsset"); if(!assetCls) return;
    id_t url=m1(K("NSURL"),"fileURLWithPath:",ns(path));
    id_t asset=url?m2(assetCls,"URLAssetWithURL:options:",url,NULL):NULL;
    if(!asset) return;
    if(respondsTo(asset,"duration")){
        /* CMTime{value,timescale} 经 NSValue 不便读;用 player 时长兜底,
           这里以 commonMetadata 为主 */
    }
    id_t items=respondsTo(asset,"commonMetadata")?m0(asset,"commonMetadata"):NULL;
    unsigned long n=items?countOf(items):0;
    for(unsigned long i=0;i<n;i++){
        id_t it=atIndex(items,i);
        const char *key=respondsTo(it,"commonKey")?utf8(m0(it,"commonKey")):"";
        id_t val=respondsTo(it,"stringValue")?m0(it,"stringValue"):NULL;
        const char *v=val?utf8(val):"";
        if(!v||!v[0]) continue;
        if(!strcmp(key,"title")) snprintf(title,tc,"%s",v);
        else if(!strcmp(key,"artist")) snprintf(artist,ac,"%s",v);
    }
}
static char *wuiMusicLyrics(const char *file){
    char dir[MAX_PATH],path[MAX_PATH],base[256];
    wuiMusicDir(dir,sizeof(dir));
    snprintf(base,sizeof(base),"%s",file);
    char *dot=strrchr(base,'.'); if(dot)*dot=0;
    snprintf(path,sizeof(path),"%s/%s.lrc",dir,base);
    FILE *fp=fopen(path,"rb"); if(!fp) return NULL;
    fseek(fp,0,SEEK_END); long n=ftell(fp); fseek(fp,0,SEEK_SET);
    if(n<=0||n>200000){fclose(fp);return NULL;}
    char *buf=(char*)malloc(n+1);
    if(buf&&fread(buf,1,n,fp)==(size_t)n)buf[n]=0; else {free(buf);buf=NULL;}
    fclose(fp); return buf;
}
static void wuiMusicEmit(int withList){
    double pos=0,dur=0; int playing=0;
    if(g_musIsStream&&g_musStream){
        playing=mDouble(g_musStream,"rate")>0?1:0;
        pos=wuiCMTimeSec(((WuiCMTime(*)(id_t,SEL_T))objc_msgSend)(g_musStream,S("currentTime")));
        id_t item=respondsTo(g_musStream,"currentItem")?m0(g_musStream,"currentItem"):NULL;
        if(item)dur=wuiCMTimeSec(((WuiCMTime(*)(id_t,SEL_T))objc_msgSend)(item,S("duration")));
    }else if(g_musPlayer){
        if(respondsTo(g_musPlayer,"currentTime"))pos=mDouble(g_musPlayer,"currentTime");
        if(respondsTo(g_musPlayer,"duration"))dur=mDouble(g_musPlayer,"duration");
        if(respondsTo(g_musPlayer,"isPlaying"))playing=mBool0(g_musPlayer,"isPlaying")?1:0;
    }
    char *js=NULL;size_t len=0,cap=0; char tmp[512];
    snprintf(tmp,sizeof(tmp),
      "window.__onNativeMusic&&window.__onNativeMusic({index:%d,playing:%d,pos:%.2f,dur:%.2f,mode:%d,isStream:%d",
      g_musIdx,playing,pos,dur,g_musMode,g_musIsStream);
    int ok=wuiBufAdd(&js,&len,&cap,tmp);
    if(ok&&g_musIsStream){
        char et[1600],ea[1000],eu[9000],row[12000];
        wuiJsonEscape(et,sizeof(et),g_musStreamTitle);
        wuiJsonEscape(ea,sizeof(ea),g_musStreamArtist);
        wuiJsonEscape(eu,sizeof(eu),g_musStreamURL);
        snprintf(row,sizeof(row),",stream:{\"title\":\"%s\",\"artist\":\"%s\",\"url\":\"%s\"}",et,ea,eu);
        ok=wuiBufAdd(&js,&len,&cap,row);}
    if(ok&&withList){
        ok=wuiBufAdd(&js,&len,&cap,",list:[");
        for(int i=0;ok&&i<g_musN;i++){
            char title[256],artist[160],et[1600],ea[1000],ef[1600];double d=0;
            wuiMusicMeta(g_musFiles[i],title,sizeof(title),artist,sizeof(artist),&d);
            wuiJsonEscape(et,sizeof(et),title);
            wuiJsonEscape(ea,sizeof(ea),artist);
            wuiJsonEscape(ef,sizeof(ef),g_musFiles[i]);
            char row[4400];
            snprintf(row,sizeof(row),"%s{\"file\":\"%s\",\"title\":\"%s\",\"artist\":\"%s\"}",
                     i?",":"",ef,et,ea);
            ok=wuiBufAdd(&js,&len,&cap,row);
        }
        if(ok)ok=wuiBufAdd(&js,&len,&cap,"]");
        char *lyr=(g_musIdx>=0&&g_musIdx<g_musN)?wuiMusicLyrics(g_musFiles[g_musIdx]):NULL;
        if(ok&&lyr){
            size_t lc=strlen(lyr)*6+64; char *el=(char*)malloc(lc);
            if(el){wuiJsonEscape(el,lc,lyr);
                ok=wuiBufAdd(&js,&len,&cap,",lyrics:\"")&&
                   wuiBufAdd(&js,&len,&cap,el)&&wuiBufAdd(&js,&len,&cap,"\"");
                free(el);}
        }
        free(lyr);
    }
    if(ok)ok=wuiBufAdd(&js,&len,&cap,"});");
    if(ok&&js)wuiEval(js);
    free(js);
}
static void wuiMusicSession(void){
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",2);
    id_t cls=K("AVAudioSession"); if(!cls)return;
    id_t sess=m0(cls,"sharedInstance"); if(!sess)return;
    /* build431 音乐会话 MixWithOthers(1):视频/其他媒体播放不
       打断音乐(同 App 共用会话混播),音乐启动也不打断别人;
       不带 DuckOthers,音乐不压低视频声。 */
    if(respondsTo(sess,"setCategory:withOptions:error:"))
        ((signed char(*)(id_t,SEL_T,id_t,unsigned long,id_t*))objc_msgSend)(
            sess,S("setCategory:withOptions:error:"),
            ns("AVAudioSessionCategoryPlayback"),1UL,NULL);
    else if(respondsTo(sess,"setCategory:error:"))
        m2(sess,"setCategory:error:",ns("AVAudioSessionCategoryPlayback"),NULL);
    if(respondsTo(sess,"setActive:error:"))
        ((id_t(*)(id_t,SEL_T,int,id_t*))objc_msgSend)(sess,S("setActive:error:"),1,NULL);
}
static void wuiMusicPlayIdx(int idx,int autoplay){
    wuiMusicScan();
    if(idx<0||idx>=g_musN){wuiToast("还没有音乐，点导入添加本地音乐");wuiMusicEmit(1);return;}
    g_musIdx=idx; g_musIsStream=0;
    if(g_musStream){v0(g_musStream,"pause");v0(g_musStream,"release");g_musStream=NULL;}
    char dir[MAX_PATH],path[MAX_PATH];
    wuiMusicDir(dir,sizeof(dir));
    snprintf(path,sizeof(path),"%s/%s",dir,g_musFiles[idx]);
    wuiMusicSession();
    id_t url=m1(K("NSURL"),"fileURLWithPath:",ns(path));
    id_t cls=K("AVAudioPlayer");
    id_t player=(cls&&url)?((id_t(*)(id_t,SEL_T,id_t,id_t*))objc_msgSend)(
        m0(cls,"alloc"),S("initWithContentsOfURL:error:"),url,NULL):NULL;
    if(!player){wuiToast("这首歌打不开，换个文件试试");wuiMusicEmit(1);return;}
    if(g_musPlayer){v0(g_musPlayer,"stop");v0(g_musPlayer,"release");}
    g_musPlayer=player; /* alloc 持有 */
    if(respondsTo(player,"prepareToPlay"))v0(player,"prepareToPlay");
    if(autoplay&&respondsTo(player,"play"))v0(player,"play");
    crumbLog("webui music play idx=%d file=%s webui.music",idx,g_musFiles[idx]);
    wuiMusicEmit(1);
}
static void wuiMusicNext(int dirn){
    wuiMusicScan();
    if(!g_musN){wuiToast("还没有音乐，点导入添加本地音乐");return;}
    int idx;
    if(g_musMode==2&&g_musN>1){ do{idx=rand()%g_musN;}while(idx==g_musIdx); }
    else idx=(g_musIdx+dirn+g_musN)%g_musN;
    wuiMusicPlayIdx(idx,1);
}
/* build419 顶部胶囊跟随 Coda 播放状态:tick 读 IDCodaBridge.stateJSON
   推 __onNativeCoda;无曲/本地包无桥时推 null 清除。 */
static char g_codaStateCache[2048];
static void wuiCodaTick(void){
    id_t bridge=K("IDCodaBridge");
    const char *json=NULL;
    if(bridge&&ceSafeSel(bridge,"stateJSON")){
        id_t r=m0(bridge,"stateJSON");
        json=r?utf8(r):NULL;
    }
    if(!json||!json[0]){
        if(g_codaStateCache[0]){
            g_codaStateCache[0]=0;
            wuiEval("window.__onNativeCoda&&window.__onNativeCoda(null);");
        }
        return;
    }
    /* 标题/播放态变化才整推;进度每 tick 推(JS 侧只更新进度条/时间)。
       build422 审计:长歌名 JSON 超固定缓冲会截断成非法 JS,改动态分配。 */
    size_t need=strlen(json)+64;
    char *js=(char*)malloc(need);
    if(js){ snprintf(js,need,"window.__onNativeCoda&&window.__onNativeCoda(%s);",json); wuiEval(js); free(js); }
    snprintf(g_codaStateCache,sizeof(g_codaStateCache),"%s",json);
}
static void wuiCodaControl(const char *sel){
    id_t bridge=K("IDCodaBridge");
    if(bridge&&ceSafeSel(bridge,sel)) v0(bridge,sel);
}
/* build421 简单搜歌:Coda 全平台合并搜索,结果 JSON 回网页层渲染,
   点歌按下标直接播放(顶部胶囊跟随);本地包无桥时回空数组。 */
static void wuiCodaSearch(id_t body){
    const char *qk[2]={"query","q"};
    const char *q=wuiGetStr(body,qk,2);
    id_t bridge=K("IDCodaBridge");
    if(!q||!bridge||!ceSafeSel(bridge,"search:completion:")){
        wuiEval("window.__onNativeSongSearch&&window.__onNativeSongSearch([]);");
        return;
    }
    void (^done)(id_t)=^(id_t json){
        const char *s=json?utf8(json):NULL;
        if(!s||!s[0])s="[]";
        size_t cap=strlen(s)+96;
        char *js=(char*)malloc(cap);
        if(!js)return;
        snprintf(js,cap,"window.__onNativeSongSearch&&window.__onNativeSongSearch(%s);",s);
        wuiEval(js);
        free(js);
    };
    ((void(*)(id_t,SEL_T,id_t,void*))objc_msgSend)(
        bridge,S("search:completion:"),ns(q),(void*)done);
    crumbLog("webui codaSearch webui.music");
}
static void wuiCodaPlaySearch(id_t body){
    const char *ik[2]={"index","i"};
    int idx=wuiGetInt(body,ik,2,-1,NULL);
    id_t bridge=K("IDCodaBridge");
    if(idx>=0&&bridge&&ceSafeSel(bridge,"playSearch:"))
        ((void(*)(id_t,SEL_T,long))objc_msgSend)(bridge,S("playSearch:"),(long)idx);
    crumbLog("webui codaPlaySearch idx=%d webui.music",idx);
}
static void wuiMusicTick(void){
    if(g_musIsStream&&g_musStream){
        id_t item=respondsTo(g_musStream,"currentItem")?m0(g_musStream,"currentItem"):NULL;
        long st=item?(long)((long(*)(id_t,SEL_T))objc_msgSend)(item,S("status")):0;
        if(st==2){ /* failed */
            wuiToast("在线流连接失败，检查链接或网络");
            v0(g_musStream,"pause");v0(g_musStream,"release");
            g_musStream=NULL;g_musIsStream=0;wuiMusicEmit(1);return;}
        if(mDouble(g_musStream,"rate")>0)wuiMusicEmit(0);
        return;}
    if(!g_musPlayer||g_musIdx<0)return;
    int playing=respondsTo(g_musPlayer,"isPlaying")&&mBool0(g_musPlayer,"isPlaying");
    double pos=mDouble(g_musPlayer,"currentTime");
    double dur=mDouble(g_musPlayer,"duration");
    if(!playing&&dur>0&&pos>=dur-0.35){
        if(g_musMode==1){ /* 单曲循环 */
            if(respondsTo(g_musPlayer,"setCurrentTime:"))
                ((void(*)(id_t,SEL_T,double))objc_msgSend)(g_musPlayer,S("setCurrentTime:"),0);
            v0(g_musPlayer,"play"); wuiMusicEmit(0);
        } else wuiMusicNext(1);
        return;
    }
    if(playing) wuiMusicEmit(0);
}
static void wuiMusicPlayStream(const char *url,const char *title,const char *artist){
    if(!url||(strncmp(url,"http://",7)&&strncmp(url,"https://",8))){
        wuiToast("链接不对，要 http/https 的音频或电台地址");return;}
    wuiMusicSession();
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",2);
    id_t u=m1(K("NSURL"),"URLWithString:",ns(url));
    id_t cls=K("AVPlayer");
    id_t player=(cls&&u)?((id_t(*)(id_t,SEL_T,id_t))objc_msgSend)(
        m0(cls,"alloc"),S("initWithURL:"),u):NULL;
    if(!player){wuiToast("这个链接打不开，换个音频直链试试");return;}
    if(g_musPlayer){v0(g_musPlayer,"stop");}
    if(g_musStream){v0(g_musStream,"pause");v0(g_musStream,"release");}
    g_musStream=player; g_musIsStream=1;
    snprintf(g_musStreamURL,sizeof(g_musStreamURL),"%s",url);
    snprintf(g_musStreamTitle,sizeof(g_musStreamTitle),"%s",
             title&&title[0]?title:"在线音频");
    snprintf(g_musStreamArtist,sizeof(g_musStreamArtist),"%s",
             artist&&artist[0]?artist:"在线流");
    v0(player,"play");
    crumbLog("webui music stream host-len=%lu webui.music",(unsigned long)strlen(url));
    wuiToast("正在连接在线流…");
    wuiMusicEmit(1);
}
static void wuiMusicImport(void){
    static const char *const types[]={"public.audio","public.mp3","public.mpeg-4-audio",
        "com.apple.m4a-audio","public.wav","public.text","public.plain-text","public.data"};
    id_t picker=ceDocPicker(types,8);
    if(!picker){wuiToast("文件选择器打不开");return;}
    v1(picker,"setDelegate:",g_wuiBridge);
    vBool(picker,"setAllowsMultipleSelection:",1);
    id_t window=ceKeyWindow();
    id_t host=window?m0(window,"rootViewController"):NULL;
    if(!host){v0(picker,"release");return;}
    wuiPrepNativePanel("musicImport");
    vPresent(host,"presentViewController:animated:completion:",picker,1);
    v0(picker,"release");
}
static void wuiOnMusicPick(id_t self,SEL_T cmd,id_t picker,id_t urls){
    (void)self;(void)cmd;
    vDismiss(picker);
    char dir[MAX_PATH]; wuiMusicDir(dir,sizeof(dir));
    unsigned long n=urls?countOf(urls):0; int added=0;
    for(unsigned long i=0;i<n;i++){
        id_t url=atIndex(urls,i);
        const char *path=respondsTo(url,"path")?utf8(m0(url,"path")):"";
        if(!path||!path[0])continue;
        const char *base=strrchr(path,'/'); base=base?base+1:path;
        int isLrc=0; const char *e=strrchr(base,'.');
        if(e&&!strcasecmp(e+1,"lrc"))isLrc=1;
        if(!isLrc&&!wuiMusIsAudio(base))continue;
        char dst[MAX_PATH]; snprintf(dst,sizeof(dst),"%s/%s",dir,base);
        FILE *in=fopen(path,"rb"); if(!in)continue;
        FILE *out=fopen(dst,"wb");
        if(out){char buf[65536];size_t r;while((r=fread(buf,1,sizeof(buf),in))>0)fwrite(buf,1,r,out);fclose(out);added++;}
        fclose(in);
    }
    crumbLog("webui music import added=%d webui.music",added);
    wuiMusicScan();
    if(g_musIdx<0&&g_musN>0)g_musIdx=0;
    wuiToast(added?"已导入到曲库":"没导入成功，选音频或 .lrc 歌词文件");
    wuiMusicEmit(1);
}
static void wuiMusic(id_t body){
    const char *ok_[1]={"op"}; const char *op=wuiGetStr(body,ok_,1);
    if(!op)op="state";
    if(!strcmp(op,"state")){wuiMusicScan();wuiMusicEmit(1);}
    else if(!strcmp(op,"import"))wuiMusicImport();
    else if(!strcmp(op,"stream")){
        const char *uk[1]={"url"};const char *tk[1]={"title"};const char *ak[1]={"artist"};
        wuiMusicPlayStream(wuiGetStr(body,uk,1),wuiGetStr(body,tk,1),wuiGetStr(body,ak,1));
    }
    else if(!strcmp(op,"toggle")){
        if(g_musIsStream&&g_musStream){wuiMusicSession();
            if(mDouble(g_musStream,"rate")>0)v0(g_musStream,"pause");
            else v0(g_musStream,"play");
            wuiMusicEmit(0);return;}
        if(!g_musPlayer){wuiMusicPlayIdx(g_musIdx>=0?g_musIdx:0,1);return;}
        wuiMusicSession();
        if(mBool0(g_musPlayer,"isPlaying"))v0(g_musPlayer,"pause");
        else v0(g_musPlayer,"play");
        wuiMusicEmit(0);
    }
    else if(!strcmp(op,"next"))wuiMusicNext(1);
    else if(!strcmp(op,"prev"))wuiMusicNext(-1);
    else if(!strcmp(op,"play")){
        const char *ik[1]={"index"};int f=0;
        int idx=wuiGetInt(body,ik,1,g_musIdx,&f);
        wuiMusicPlayIdx(idx,1);
    }
    else if(!strcmp(op,"seek")){
        const char *sk[1]={"pos"}; id_t v=wuiGet(body,sk[0]);
        double pos=v?mDouble(v,"doubleValue"):0;
        if(!(pos>=0))pos=0; if(pos>86400)pos=86400; /* build422 防NaN/负/巨值进CMTime */
        if(g_musIsStream&&g_musStream){
            WuiCMTime t={(long long)(pos*600.0),600,1,0};
            ((void(*)(id_t,SEL_T,WuiCMTime))objc_msgSend)(g_musStream,S("seekToTime:"),t);
        }else if(g_musPlayer&&respondsTo(g_musPlayer,"setCurrentTime:"))
            ((void(*)(id_t,SEL_T,double))objc_msgSend)(g_musPlayer,S("setCurrentTime:"),pos);
        wuiMusicEmit(0);
    }
    else if(!strcmp(op,"mode")){
        const char *mk[1]={"mode"};int f=0;
        g_musMode=wuiGetInt(body,mk,1,0,&f)%3; if(g_musMode<0)g_musMode=0;
        wuiMusicEmit(0);
    }
    else if(!strcmp(op,"delete")){
        const char *ik[1]={"index"};int f=0;
        int idx=wuiGetInt(body,ik,1,-1,&f);
        wuiMusicScan();
        if(idx>=0&&idx<g_musN){
            char dir[MAX_PATH],path[MAX_PATH];
            wuiMusicDir(dir,sizeof(dir));
            snprintf(path,sizeof(path),"%s/%s",dir,g_musFiles[idx]);
            if(idx==g_musIdx&&g_musPlayer){v0(g_musPlayer,"stop");v0(g_musPlayer,"release");g_musPlayer=NULL;g_musIdx=-1;}
            unlink(path);
            wuiMusicScan(); if(g_musIdx<0&&g_musN)g_musIdx=0;
        }
        wuiMusicEmit(1);
    }
}

static void wuiExportLog(id_t body);

/* Muse实时头像 build421 DawnUI设计:原源码双浏览器逻辑——第二个
   WKWebView加载muse.ai,JS逐帧钉位真实头像DOM,68圆裁。网页层
   此前只贴静态muse-avatar.png+breathe假动画,故不实时。现网页
   上报头像位rect,原生把原实时容器叠到该位(等比缩放保钉位),
   未定位/未登录alpha0.01露静态poster兜底,不冒充实时。 */
static double g_wuiAvatarX,g_wuiAvatarY,g_wuiAvatarSize; /* build422 上次上报rect,tick自愈用 */
static void wuiMuseAvatar(id_t body){
 if(!body||!g_wuiWeb)return;
 id_t xv=m1(body,"objectForKey:",ns("x")),yv=m1(body,"objectForKey:",ns("y")),sv=m1(body,"objectForKey:",ns("size")),vv=m1(body,"objectForKey:",ns("visible"));
 /* build422 类型/数值守卫:visible直发boolValue遇字典/数组即未识别
    选择子崩溃,改mBool0(ceSafeSel);坐标/尺寸钳制防NaN/巨值transform */
 double x=xv?mDouble(xv,"doubleValue"):0,y=yv?mDouble(yv,"doubleValue"):0,size=sv?mDouble(sv,"doubleValue"):0;
 int vis=vv?mBool0(vv,"boolValue"):0;
 g_wuiAvatarOn=1;
 if(!(size>=20&&size<=160)||!(x>-200&&x<2000)||!(y>-200&&y<4000))vis=0;
 int prevVis422=g_wuiAvatarVisible;
 double prevAlpha422=(g_dbTitleAvatar&&respondsTo(g_dbTitleAvatar,"alpha"))
   ?mDouble(g_dbTitleAvatar,"alpha"):0.01;
 g_wuiAvatarVisible=vis?1:0;
 if(g_wuiDyVisible){ /* 抖音在场:只记上报位,不显头像不提层 */
  if(vis){g_wuiAvatarX=x;g_wuiAvatarY=y;g_wuiAvatarSize=size;}
  if(g_dbTitleAvatar)mD(g_dbTitleAvatar,"setAlpha:",0.01);
  return; }
 if(!vis){
  if(g_dbTitleAvatar){
   /* DawnUI 头像隐藏:dawn-exit 缩小淡出(模型alpha先落0.01防回弹,
      presentation 播退场);RM 只淡。圆裁容器恒定,不挡触摸。 */
   mD(g_dbTitleAvatar,"setAlpha:",0.01);
   if(prevVis422&&!g_splash){
    id_t al=m0(g_dbTitleAvatar,"layer");
    if(al&&respondsTo(al,"addAnimation:forKey:")){
     double sc0=g_wuiAvatarSize>=20?g_wuiAvatarSize/68.0:1.0;
     id_t op=basicAnim("opacity",numd(prevAlpha422>0.01?prevAlpha422:1.0),
                       numd(0.01),0.30,0.0,0,0);
     if(op)m2(al,"addAnimation:forKey:",op,ns("dawn.avatar.out.op"));
     if(!UIAccessibilityIsReduceMotionEnabled()){
      id_t sa=basicAnim("transform.scale",numd(sc0),numd(sc0*0.82),
                        0.30,0.0,0,0);
      if(sa)m2(al,"addAnimation:forKey:",sa,ns("dawn.avatar.out.sc"));
     }
    }
   }
  }
  return;
 }
 g_wuiAvatarX=x;g_wuiAvatarY=y;g_wuiAvatarSize=size;
 id_t root=m0(g_wuiWeb,"superview"); if(!root){g_wuiAvatarVisible=0;return;}
 /* build422 首次创建必须用规范居中位:ensure以x推整页宽(2x+68),
    若首报是左上38px小头像(x~16)整页宽只剩~100,muse页版式全错 */
 if(!g_dbTitleAvatar){double sw=screenBounds().size.w;dbAvatarWebEnsure(root,(sw-68.0)/2.0,y,68);dbAvatarWebLoad(0);}
 if(!g_dbTitleAvatar){g_wuiAvatarVisible=0;return;}
 if(m0(g_dbTitleAvatar,"superview")!=root)v1(root,"addSubview:",g_dbTitleAvatar);
 /* build422 开屏/登录/扫码/音乐网页层在场时不提层压它们(上报300ms
    一次,提层会让头像闪到开屏/面板之上);它们addSubview本就在其上 */
 /* build431 逐帧上报期只在不在最前时提层,每帧bringToFront
    会打断层动画致抽动 */
 if(!g_splash&&!g_wuiLoginBox&&!g_wuiScanBox&&!g_wuiMusicWebBox&&!g_wuiDyVisible){
  id_t subs431=m0(root,"subviews");
  if(!subs431||m0(subs431,"lastObject")!=g_dbTitleAvatar)
   v1(root,"bringSubviewToFront:",g_dbTitleAvatar);}
 double sc=size/68.0; CGAffine_t tr={sc,0,0,sc,0,0};
 ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(g_dbTitleAvatar,S("setTransform:"),tr);
 vPoint(g_dbTitleAvatar,"setCenter:",(CGPoint_t){x+size/2,y+size/2});
 vBool(g_dbTitleAvatar,"setUserInteractionEnabled:",0);
 /* build422 容器alpha恒1:未定位时容器内poster兜底(dbAvatarStaticRefresh
    管poster/实时层显隐),旧版容器0.01且网页rect不变不再上报,定位
    成功后alpha永远回不到1,实时头像恒不可见。开屏期压0.01防闪。 */
 mD(g_dbTitleAvatar,"setAlpha:",g_splash?0.01:1.0);
 if(g_dbAvatarWeb){vBool(g_dbAvatarWeb,"setHidden:",0);mD(g_dbAvatarWeb,"setAlpha:",g_dbAvatarWebReady?1.0:0.01);if(!g_dbAvatarWebLoaded)dbAvatarWebLoad(0);}
 /* build431 静态刷新(setImage/提层)只在显隐/尺寸变化时做,
    逐帧位置上报不再每帧换图闪烁 */
 { static int lastVis431=-1; static double lastSize431=-1;
   if(lastVis431!=vis||lastSize431!=size){lastVis431=vis;lastSize431=size;
    dbAvatarStaticRefresh();} }
 if(g_splash)mD(g_dbTitleAvatar,"setAlpha:",0.01);
 else if(!prevVis422||prevAlpha422<0.5){
  /* DawnUI 头像显现:dawn-spring 放大淡入;RM 只淡。模型alpha已落1,
     自愈 tick 认模型值不抢动画;上报去重不重播。 */
  id_t al=m0(g_dbTitleAvatar,"layer");
  if(al&&respondsTo(al,"addAnimation:forKey:")){
   if(respondsTo(al,"setCornerCurve:"))
    v1(al,"setCornerCurve:",ns("continuous"));   /* 全程圆裁 */
   id_t tf=ceEaseCurve(1);
   id_t op=basicAnim("opacity",numd(0.0),numd(1.0),0.42,0.0,0,0);
   if(op){if(tf)v1(op,"setTimingFunction:",tf);
          m2(al,"addAnimation:forKey:",op,ns("dawn.avatar.in.op"));}
   if(!UIAccessibilityIsReduceMotionEnabled()){
    id_t sa=basicAnim("transform.scale",numd(sc*0.82),numd(sc),
                      0.42,0.0,0,0);
    if(sa){if(tf)v1(sa,"setTimingFunction:",tf);
           m2(al,"addAnimation:forKey:",sa,ns("dawn.avatar.in.sc"));}
   }
  }
 }
}
/* build422 实时头像自愈:网页上报按rect去重,rect不变不再重报;
   开屏期压的alpha0.01/原生旧动画组(dbTopCapWebSync)写的0.01/
   容器被抢回原生页,都会让实时层恒不可见只剩静态poster。
   tick里按上次rect复位alpha/父视图/变换/中心,开屏期不抢。 */
/* build425 poster同步网页:原生抓到的真头像poster此前只落盘给原生层,
   网页消息/历史/模型/面板静态图恒是随包蓝M。现poster变化时推dataURL
   给网页 __setMusePoster,所有 Muse 头像位统一真图;实时层叠位处
   仍是真动画。按mtime+size节流,tick里查。 */
static void wuiMusePosterTick(void){
 if(!g_wuiWeb||!g_wuiLoaded)return;
 static double lastMt; static long long lastSz=-1; static double lastChk;
 double now=dbNow(); if(now-lastChk<3.0)return; lastChk=now;
 char lp[MAX_PATH]; dbAvatarLocalPath(lp,sizeof(lp));
 id_t fm425=filesDefaultManager();
 id_t at425=fm425?m2(fm425,"attributesOfItemAtPath:error:",ns(lp),NULL):NULL;
 if(!at425||!respondsTo(at425,"objectForKey:"))return;
 id_t md425=m1(at425,"objectForKey:",ns("NSFileModificationDate"));
 id_t sd425=m1(at425,"objectForKey:",ns("NSFileSize"));
 double mt425=md425?mDouble(md425,"timeIntervalSince1970"):0;
 long long sz425=sd425?mLL(sd425,"longLongValue"):-1;
 if(sz425<3000||sz425>3000000)return;
 if(mt425==lastMt&&sz425==lastSz)return;
 id_t data=m1(K("NSData"),"dataWithContentsOfFile:",ns(lp));
 if(!data||!respondsTo(data,"base64EncodedStringWithOptions:"))return;
 id_t b64=((id_t(*)(id_t,SEL_T,unsigned long))objc_msgSend)(data,S("base64EncodedStringWithOptions:"),0UL);
 const char *bs=utf8(b64); if(!bs||!bs[0])return;
 size_t cap=strlen(bs)+160; char *js=malloc(cap); if(!js)return;
 snprintf(js,cap,"window.__setMusePoster&&window.__setMusePoster('data:image/png;base64,%s');",bs);
 wuiEval(js); free(js);
 lastMt=mt425; lastSz=sz425;
 crumbLog("build425 Muse头像poster同步网页 size=%lld",sz425);
}
static void wuiMuseAvatarHeal(void){
 wuiMusePosterTick();
 if(g_wuiDyVisible){ /* 抖音在场不自愈显头像,切回后 tick 恢复 */
  if(g_dbTitleAvatar)mD(g_dbTitleAvatar,"setAlpha:",0.01);
  return; }
 if(!g_wuiAvatarOn||!g_wuiAvatarVisible||g_splash)return;
 /* build425 未ready节流重载:旧版重载只挂在静态刷新里,rect不变网页
    不重报就永不重试(节点恢复/登录后头像仍蓝M)。tick里25s一试。 */
 if(g_dbAvatarWeb&&!g_dbAvatarWebReady){
  static double lastReload425; double now425=dbNow();
  if(now425-lastReload425>25.0){lastReload425=now425;
   dbAvatarWebLoad(1);
   crumbLog("build425 Muse头像未ready tick节流重载");}}
 if(!g_dbTitleAvatar||!g_wuiWeb||g_wuiAvatarSize<20)return;
 id_t root=m0(g_wuiWeb,"superview"); if(!root)return;
 int bad=m0(g_dbTitleAvatar,"superview")!=root
  ||(respondsTo(g_dbTitleAvatar,"alpha")&&mDouble(g_dbTitleAvatar,"alpha")<0.5)
  ||(respondsTo(g_dbTitleAvatar,"isHidden")&&mBool0(g_dbTitleAvatar,"isHidden"));
 if(!bad)return;
 if(m0(g_dbTitleAvatar,"superview")!=root)v1(root,"addSubview:",g_dbTitleAvatar);
 if(!g_wuiLoginBox&&!g_wuiScanBox&&!g_wuiMusicWebBox&&!g_wuiDyVisible)
  v1(root,"bringSubviewToFront:",g_dbTitleAvatar);
 { id_t layer=m0(g_dbTitleAvatar,"layer");
   if(layer&&respondsTo(layer,"removeAnimationForKey:")){
    const char *ks[4]={"caphide.x","caphide.y","caphide.scale","caphide.opacity"};
    for(int j=0;j<4;j++)v1(layer,"removeAnimationForKey:",ns(ks[j]));} }
 double sc=g_wuiAvatarSize/68.0; CGAffine_t tr={sc,0,0,sc,0,0};
 ((void(*)(id_t,SEL_T,CGAffine_t))objc_msgSend)(g_dbTitleAvatar,S("setTransform:"),tr);
 vPoint(g_dbTitleAvatar,"setCenter:",(CGPoint_t){g_wuiAvatarX+g_wuiAvatarSize/2,g_wuiAvatarY+g_wuiAvatarSize/2});
 vBool(g_dbTitleAvatar,"setHidden:",0);
 mD(g_dbTitleAvatar,"setAlpha:",1.0);
 if(g_dbAvatarWeb){vBool(g_dbAvatarWeb,"setHidden:",0);
  mD(g_dbAvatarWeb,"setAlpha:",g_dbAvatarWebReady?1.0:0.01);}
 crumbLog("Muse实时头像自愈 alpha/父视图复位 avatar.heal422");
}


/* build433 网页抖音卡点按:只有封面+分享链时交 VC 点后台卡
   提取真流弹窗播(旧网页层直接开空预览报地址未就绪)。 */
static void wuiChatPlayVideo(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *lk[2] = { "link", "url" };
    const char *nk[1] = { "name" };
    const char *link = wuiGetStr(body, lk, 2);
    const char *name = wuiGetStr(body, nk, 1);
    char *linkCopy = wuiDup(link ? link : "");
    char *nameCopy = wuiDup(name && name[0] ? name : "抖音视频");
    id_t vc = valid ? wuiChatEnsureAI(idx) : NULL;
    if (!vc || !linkCopy || !nameCopy ||
        !ceSafeSel(vc, "hostPlayVideoLink:name:")) {
        free(linkCopy); free(nameCopy);
        wuiToast("视频打开失败，稍后再点");
        return;
    }
    crumbLog("webui chatPlayVideo ai=%d linkLen=%lu webui.chat",
             idx, (unsigned long)strlen(linkCopy));
    ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
        vc, S("hostPlayVideoLink:name:"), ns(linkCopy), ns(nameCopy));
    free(linkCopy); free(nameCopy);
}

/* ===== 液态玻璃强度跟随系统(透明0↔色调1) =====
   Apple 无公开 API 读「设置>显示与亮度>Liquid Glass」滑杆值;
   原生 glassEffect/UIGlassEffect regular 本体由系统自动跟随。
   网页层是 CSS 近似,需数值插值:经公开 NSUserDefaults(suiteName:)
   读 UIKit 自身偏好域 com.apple.UIKit(iOS27 UIViewGlassTintAmount
   0..1 步进.05 缺省.5;iOS26.1+ UIViewGlassLegibilitySetting
   0透明/1色调),Darwin 通知变化时重读推网页。读不到(域为空/
   旧系统)如实 known=0,网页用 App 内滑杆手动同步,不假装跟随。
   跟随开启且读到时同步原生 glassTone(白雾 overlay 同强度);
   手动拖网页滑杆同样写 glassTone,原生/网页一处强度。 */
extern void *CFNotificationCenterGetDarwinNotifyCenter(void);
extern void CFNotificationCenterAddObserver(void *center, const void *observer,
    void (*callback)(void *, void *, const void *, const void *, const void *),
    const void *name, const void *object, long suspensionBehavior);
static int g_wuiGlassFollow = 1;      /* 网页告知:1跟随系统 0手动 */
static int g_wuiGlassObsOn;
static double wuiSystemGlassTint(int *known, int *explicit_) {
    *known = 0; *explicit_ = 0;
    id_t cls = K("NSUserDefaults");
    if (!cls || !respondsTo(cls, "alloc")) return 0.5;
    id_t ud = m0(cls, "alloc");
    if (!ud || !respondsTo(ud, "initWithSuiteName:")) {
        if (ud) v0(ud, "release");
        return 0.5;
    }
    ud = m1(ud, "initWithSuiteName:", ns("com.apple.UIKit"));
    if (!ud) return 0.5;
    double amount = 0.5;
    id_t dict = respondsTo(ud, "dictionaryRepresentation")
        ? m0(ud, "dictionaryRepresentation") : NULL;
    unsigned long dn = dict ? countOf(dict) : 0;
    id_t v27 = m1(ud, "objectForKey:", ns("UIViewGlassTintAmount"));
    id_t v26 = m1(ud, "objectForKey:", ns("UIViewGlassLegibilitySetting"));
    /* 系统版本判缺省口径:27+ 缺省.5,26.1+ 缺省0(透明) */
    double osVer = 0;
    id_t dev = m0(K("UIDevice"), "currentDevice");
    const char *sv = dev ? utf8(m0(dev, "systemVersion")) : NULL;
    if (sv) { extern double atof(const char *); osVer = atof(sv); }
    if (v27 && respondsTo(v27, "doubleValue")) {
        amount = mDouble(v27, "doubleValue");
        /* UIKit 自身按 .05 步进取整 */
        amount = (double)((long)(amount * 20.0 + 0.5)) / 20.0;
        *known = 1; *explicit_ = 1;
    } else if (osVer >= 27.0 && dn > 0) {
        amount = 0.5; *known = 1;      /* 从未动过滑杆=系统缺省 */
    } else if (v26 && respondsTo(v26, "doubleValue")) {
        amount = mDouble(v26, "doubleValue") >= 1.0 ? 1.0 : 0.0;
        *known = 1; *explicit_ = 1;
    } else if (osVer >= 26.1 && osVer < 27.0 && dn > 0) {
        amount = 0.0; *known = 1;
    }
    if (amount < 0) amount = 0; if (amount > 1) amount = 1;
    v0(ud, "release");
    return amount;
}
static void wuiEmitGlassTint(void) {
    int known = 0, explicit_ = 0;
    double amount = wuiSystemGlassTint(&known, &explicit_);
    if (known && g_wuiGlassFollow) {
        glassToneSet(amount); glassToneFlush();
    }
    char js[320];
    snprintf(js, sizeof(js),
             "window.__onNativeGlass&&window.__onNativeGlass("
             "{amount:%.3f,known:%d,explicit:%d,reduceTransparency:%d,"
             "tone:%.3f});",
             amount, known, explicit_,
             UIAccessibilityIsReduceTransparencyEnabled() ? 1 : 0,
             glassToneVal());
    wuiEval(js);
    crumbLog("液态玻璃系统强度 amount=%.2f known=%d explicit=%d follow=%d glass.tint",
             amount, known, explicit_, g_wuiGlassFollow);
}
static void wuiGlassDarwinCb(void *center, void *observer, const void *name,
                             const void *object, const void *info) {
    (void)center; (void)observer; (void)name; (void)object; (void)info;
    dispatch_after(0, (void *)&_dispatch_main_q, ^{
        wuiEmitGlassTint();
    });
}
static void wuiGlassObserveOnce(void) {
    if (g_wuiGlassObsOn) return; g_wuiGlassObsOn = 1;
    void *dc = CFNotificationCenterGetDarwinNotifyCenter();
    if (!dc) return;
    CFNotificationCenterAddObserver(dc, NULL, wuiGlassDarwinCb,
        ns("UIViewGlassTintAmountUpdateNotification"), NULL, 0);
    CFNotificationCenterAddObserver(dc, NULL, wuiGlassDarwinCb,
        ns("UIViewGlassLegibilityUpdateNotification"), NULL, 0);
}
static void wuiGlassTintAction(id_t body) {
    const char *fk[1] = { "follow" };
    const char *ak[1] = { "amount" };
    g_wuiGlassFollow = wuiGetBool(body, fk, 1, 1) ? 1 : 0;
    id_t av = body && isKindOf(body, "NSDictionary")
        ? m1(body, "objectForKey:", ns(ak[0])) : NULL;
    if (!g_wuiGlassFollow && av && respondsTo(av, "doubleValue")) {
        glassToneSet(mDouble(av, "doubleValue"));   /* 手动强度同步原生 */
    }
    wuiGlassObserveOnce();
    wuiEmitGlassTint();
}
static void wuiHandleAction(const char *action, id_t body) {
    if (!action || !action[0]) return;
    if (!strcmp(action, "importPack")) {
        /* 直接调原生导入入口(onIconPick:13 模块,g_pickMode=1 批量
           导入图标包+presentIconPicker 系统选择器盖在网页上);
           选完 tick 监视 g_pickMode 1->0 自动刷新 __PACKS__ */
        wuiPrepNativePanel("importPack");
        crumbLog("webui importPack 弹系统选择器 webui.import");
        onIconPick(NULL, 0, NULL);
    }
    else if (!strcmp(action, "tunnel") || !strcmp(action, "networkHub") ||
             !strcmp(action, "vpn")) {
        wuiPrepNativePanel("tunnel");
        /* 网络中心:点入口直接打开原生网络中心页(云编译版);
           本地包无 Swift 桥时回退旧面板。 */
        {
            id_t bridgeCls = objc_getClass("IDNetworkHubBridge");
            if (bridgeCls && respondsTo(bridgeCls, "present"))
                v0(bridgeCls, "present");
            else
                vpnShowPanelAnchor(NULL);
        }
        crumbLog("webui tunnel 网络中心 webui.tunnel");
    }
    else if (!strcmp(action, "museAvatar")) wuiMuseAvatar(body);
    else if (!strcmp(action, "restore")) { /* build422 网页导入名单直发action:restore,此前无分发落未知动作;同tool/restore入口 */
        wuiPrepNativePanel("restore");
        crumbLog("webui restore 导入名单 webui.import");
        onImportPicker(NULL, NULL, NULL);
    }
    else if (!strcmp(action, "tool") || !strcmp(action, "tools") ||
             !strcmp(action, "maint")) wuiTool(body);
    else if (!strcmp(action, "mine") || !strcmp(action, "me"))
        wuiMine(body);
    else if (!strcmp(action, "exportPack")) wuiExportPack(body);
    else if (!strcmp(action, "pendingList")) wuiEmitPendingList();
    else if (!strcmp(action, "pendingCommit")) wuiPendingCommit(body);
    else if (!strcmp(action, "pendingDelete")) wuiPendingDelete(body);
    else if (!strcmp(action, "clearPending")) wuiClearPending();
    else if (!strcmp(action, "packPreview")) wuiPackPreview(body);
    else if (!strcmp(action, "bindIcon")) wuiBindIcon(body);
    else if (!strcmp(action, "packSetCurrent"))
        wuiPackSetCurrent(body, NULL);
    else if (!strcmp(action, "chatAttach")) wuiChatAttach(body);
    else if (!strcmp(action, "chatMediaList")) wuiMediaList(body);
    else if (!strcmp(action, "chatMediaAdd")) wuiMediaAdd(body);
    else if (!strcmp(action, "trayAddText")) wuiTrayAddText(body);
    else if (!strcmp(action, "trayClear")) {
        wuiTrayClearInternal();
        wuiEmitTray();
        crumbLog("webui trayClear webui.chat");
    }
    else if (!strcmp(action, "chatToggle")) wuiChatToggle(body, 1);
    else if (!strcmp(action, "chatToggleState")) wuiChatToggle(body, 0);
    else if (!strcmp(action, "accountInfo")) wuiEmitAccount();
    else if (!strcmp(action, "chatLogin")) wuiChatLogin(body);
    else if (!strcmp(action, "saveImage")) wuiSaveImage(body);
    else if (!strcmp(action, "saveMedia")) wuiSaveMedia(body);
    else if (!strcmp(action, "scanQR")) wuiScanQR();
    else if (!strcmp(action, "exportLog")) wuiExportLog(body);
    else if (!strcmp(action, "music")) wuiMusic(body);
    else if (!strcmp(action, "musicWeb")) wuiMusicWeb(body);
    else if (!strcmp(action, "musicWebRestore")) wuiMusicWebRestore();
    else if (!strcmp(action, "douyinOpen")) wuiDouyin(body);
    else if (!strcmp(action, "douyinClose")) wuiDouyinClose();
    else if (!strcmp(action, "douyinSwitchAI")) wuiDouyinSwitchAI();
    else if (!strcmp(action, "douyinHaptic")) wuiDouyinHaptic();
    else if (!strcmp(action, "douyinCopy")) wuiDouyinCopy(body);
    else if (!strcmp(action, "douyinShare")) wuiDouyinShare(body);
    else if (!strcmp(action, "douyinSave")) wuiSaveMedia(body);
    else if (!strcmp(action, "douyinSaveData")) wuiDouyinSaveData(body);
    else if (!strcmp(action, "codaToggle")) wuiCodaControl("toggle");
    else if (!strcmp(action, "codaNext")) wuiCodaControl("next");
    else if (!strcmp(action, "codaPrev")) wuiCodaControl("prev");
    else if (!strcmp(action, "codaSearch")) wuiCodaSearch(body);
    else if (!strcmp(action, "codaPlaySearch")) wuiCodaPlaySearch(body);
    else if (!strcmp(action, "codaOpen")) {
        /* build415 Coda 播放器:云编译版含 Swift 桥 IDCodaBridge;本地包无此类时静默 */
        id_t codaBridge = K("IDCodaBridge");
        if (codaBridge && ceSafeSel(codaBridge, "present"))
            v0(codaBridge, "present");
        crumbLog("webui codaOpen webui.music");
    }
    else if (!strcmp(action, "codaOpenCancel")) {
        /* 切界面取消播放器待呈现重试,防在新界面突然弹播放器 */
        id_t codaBridge = K("IDCodaBridge");
        if (codaBridge && ceSafeSel(codaBridge, "cancelPendingPresent"))
            v0(codaBridge, "cancelPendingPresent");
    }
    else if (!strcmp(action, "subInfo")) wuiEmitSub(NULL);
    else if (!strcmp(action, "subUpdate")) wuiSubUpdate();
    else if (!strcmp(action, "openURL")) {
        const char *uk[2] = { "url", "link" };
        const char *url = wuiGetStr(body, uk, 2);
        /* build407 官方音乐 App 跳转白名单(不接非官方曲库接口) */
        /* 视频/图片预览绝不跳系统浏览器:网页层统一控件展开,
           原生再兜底拦一层,防旧缓存页面误发 openURL */
        if (url && (strstr(url, ".mp4") || strstr(url, ".mov") ||
                    strstr(url, ".m3u8") || strstr(url, ".webm")))
            wuiToast("视频在界面内点开预览");
        else if (url && (!strncmp(url, "http://", 7) ||
                    !strncmp(url, "https://", 8) ||
                    !strcmp(url, "qqmusic://") ||
                    !strcmp(url, "orpheus://") ||
                    !strcmp(url, "kugou://"))) {
            char urlCopy[2048];
            snprintf(urlCopy, sizeof(urlCopy), "%s", url);
            crumbLog("webui openURL len=%lu webui.open",
                     (unsigned long)strlen(urlCopy));
            openURLString(urlCopy);
        } else wuiToast("这个链接打不开");
    }
    else if (!strcmp(action, "appLog")) {
        wuiPrepNativePanel("appLog");
        crumbLog("webui appLog 导出诊断日志 webui.log");
        appLogExport();   /* 36:写 exports 并系统分享 */
    }
    else if (!strcmp(action, "chatPlayVideo")) wuiChatPlayVideo(body);
    else if (!strcmp(action, "chatSend")) wuiChatSend(body);
    else if (!strcmp(action, "chatStop")) wuiChatStop(body);
    else if (!strcmp(action, "chatRetry")) wuiChatRetry(body);
    else if (!strcmp(action, "chatHistory")) wuiChatHistory(body);
    else if (!strcmp(action, "chatSwitch")) wuiChatSwitch(body);
    else if (!strcmp(action, "chatNew")) wuiChatNew(body);
    else if (!strcmp(action, "chatDelete")) wuiChatDelete(body);
    else if (!strcmp(action, "addPending")) wuiAddPending(body);
    else if (!strcmp(action, "theme")) wuiTheme(body);
    else if (!strcmp(action, "glassTint")) wuiGlassTintAction(body);
    else if (!strcmp(action, "chatSound")) {
        const char *ok[2] = { "on", "enabled" };
        dbChatSoundSetEnabled435(wuiGetBool(body, ok, 2, 1));
    }
    else if (!strcmp(action, "sourceFetch")) wuiSourceFetch(body);
    else if (!strcmp(action, "certImport") ||
             !strcmp(action, "certInfo") ||
             !strcmp(action, "certDelete")) wuiCertAction(action, body);
    else if (!strcmp(action, "signInstall")) wuiSignInstall(body);
    else if (!strcmp(action, "avatarPick") ||
             !strcmp(action, "avatarGet") ||
             !strcmp(action, "avatarClear")) wuiAvatarAction(action);
    else if (!strcmp(action, "getPacks")) wuiRefreshPacksStats(1);
    else if (!strcmp(action, "getStats")) {
        wuiInjectPacks(0);
        wuiInjectStats();
        wuiEval("if(window.__onNativeStats)window.__onNativeStats(window.__STATS__);"
                "else if(window.__onNativeData)window.__onNativeData();");
    }
    else if (!strcmp(action, "searchStore")) wuiSearchStore(body);
    else if (!strcmp(action, "iconArt")) wuiIconArt(body);
    else if (!strcmp(action, "ready") || !strcmp(action, "getData"))
        wuiInjectData(1);
    else if (!strcmp(action, "reloadWeb")) {
        g_wuiErrPage = 0;
        g_wuiRetryN = 0;
        crumbLog("webui 错误页手动重试 webui.reload");
        wuiLoadPage();
    }
    else if (!strcmp(action, "showWeb") || !strcmp(action, "backToWeb")) {
        crumbLog("webui showWeb(网页恒可见,只刷新数据) webui.show");
        wuiInjectData(0);
    }
    else if (!strcmp(action, "openNative") || !strcmp(action, "chat") ||
             !strcmp(action, "library") || !strcmp(action, "home") ||
             !strcmp(action, "settings"))
        wuiUnavailable(action);   /* 旧切页动作:功能已由真分发承接 */
    else if (!strcmp(action, "log")) {
        const char *lk[2] = { "msg", "message" };
        const char *m = wuiGetStr(body, lk, 2);
        crumbLog("webui page log: %s", m ? m : "-");
    }
    else {
        crumbLog("webui 未知动作 %s webui.unknown", action);
        wuiUnavailable(action);
    }
}
/* ---------- 桥对象(运行时拼类,不碰 g_actionTarget 的 dbScriptMessage) ---------- */
static void wuiOnScriptMessage(id_t self, SEL_T cmd, id_t ucc, id_t msg) {
    (void)self; (void)cmd; (void)ucc;
    if (!msg) return;
    id_t body = respondsTo(msg, "body") ? m0(msg, "body") : NULL;
    char action[64] = "";
    if (body && isKindOf(body, "NSString")) {
        snprintf(action, sizeof(action), "%s", utf8(body));
        wuiHandleAction(action, NULL);
    } else if (body && isKindOf(body, "NSDictionary")) {
        const char *ak[4] = { "action", "type", "name", "cmd" };
        const char *a = wuiGetStr(body, ak, 4);
        if (a) snprintf(action, sizeof(action), "%s", a);
        crumbLog("桥接动作 action=%s webui.bridge", action);
        wuiHandleAction(action, body);
    }
}
static void wuiOnNavFinish(id_t self, SEL_T cmd, id_t web, id_t nav) {
    (void)self; (void)cmd; (void)nav;
    if (web != g_wuiWeb) return;
    if (g_wuiErrPage) return;   /* 错误页自己的 didFinish,不算加载成功 */
    g_wuiRetryN = 0;
    g_wuiLoaded = 1;
    crumbLog("webui 页面加载完成,注入种子/包/统计 webui.load");
    wuiInjectData(1);
    /* 框架挂载可能晚于 load:1s 后补注入一次(幂等) */
    if (g_wuiBridge && respondsTo(g_wuiBridge, "wuiReinject:"))
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_wuiBridge, S("performSelector:withObject:afterDelay:"),
            S("wuiReinject:"), NULL, 1.0);
}
/* 加载失败留在网页层:限次退避重试,仍失败显网页层错误页(带重试
   按钮走 reloadWeb 桥),绝不藏网页退原生露旧界面。 */
static void wuiShowLoadError(void) {
    if (!g_wuiWeb || !respondsTo(g_wuiWeb, "loadHTMLString:baseURL:"))
        return;
    g_wuiErrPage = 1;
    const char *html =
        "<!doctype html><meta name=viewport content='width=device-width,"
        "initial-scale=1'><body style='margin:0;font-family:-apple-system;"
        "background:#f2f4f7;color:#222;display:flex;min-height:100vh;"
        "align-items:center;justify-content:center'>"
        "<div style='text-align:center;padding:32px'>"
        "<div style='font-size:17px;font-weight:600'>界面加载失败</div>"
        "<div style='font-size:14px;color:#666;margin:10px 0 22px'>"
        "新版界面没能打开,点下面重试。</div>"
        "<button onclick=\"window.webkit.messageHandlers.native."
        "postMessage({action:'reloadWeb'})\" style='font-size:15px;"
        "padding:10px 28px;border:0;border-radius:20px;background:#07c160;"
        "color:#fff'>重试</button></div></body>";
    m2(g_wuiWeb, "loadHTMLString:baseURL:", ns(html), NULL);
}
static void wuiOnNavFail(id_t self, SEL_T cmd, id_t web, id_t nav, id_t err) {
    (void)self; (void)cmd; (void)nav;
    if (web != g_wuiWeb || g_wuiErrPage) return;
    const char *d = err && respondsTo(err, "localizedDescription")
                  ? utf8(m0(err, "localizedDescription")) : "";
    if (g_wuiRetryN < 3) {
        double delay = 0.8 * (1 << g_wuiRetryN);   /* 0.8/1.6/3.2s 退避 */
        g_wuiRetryN++;
        crumbLog("webui 页面加载失败留网页层重试 %d/3 delay=%.1f err=%s webui.loadfail",
                 g_wuiRetryN, delay, d ? d : "-");
        if (g_wuiBridge && respondsTo(g_wuiBridge, "wuiRetryLoad:"))
            ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_wuiBridge, S("performSelector:withObject:afterDelay:"),
                S("wuiRetryLoad:"), NULL, delay);
        else
            wuiShowLoadError();
    } else {
        crumbLog("webui 页面加载重试耗尽显错误页 err=%s webui.loadfail",
                 d ? d : "-");
        wuiShowLoadError();
    }
}
static void wuiOnNavPolicy(id_t self, SEL_T cmd, id_t web, id_t act,
                           void *handler) {
    (void)self; (void)cmd; (void)web;
    int allow = 0;
    id_t req = act && respondsTo(act, "request") ? m0(act, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *scheme = url && respondsTo(url, "scheme")
                       ? utf8(m0(url, "scheme")) : "";
    if (scheme && (!strcmp(scheme, "file") || !strcmp(scheme, "about") ||
                   !strcmp(scheme, "blob") || !strcmp(scheme, "data")))
        allow = 1;
    else crumbLog("webui 拦截外跳 scheme=%s webui.navblock",
                  scheme ? scheme : "-");
    if (handler) ((void (^)(long))handler)(allow ? 1L : 0L);
}
static void wuiOnRetryLoad(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_wuiErrPage) wuiLoadPage();
}
static void wuiOnReinject(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_wuiWeb && g_wuiLoaded && !g_wuiErrPage) wuiInjectData(1);
}
static void wuiOnRefreshPacks(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_wuiWeb && g_wuiLoaded && !g_wuiErrPage) wuiRefreshPacksStats(1);
}
static void wuiOnChatHistoryLater(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    int idx = sender ? (int)mLL(sender, "intValue") : -1;
    if (idx >= 0 && idx < 7) wuiChatHistoryInject(idx);
}
static void wuiOnChatMessagesLater(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    int idx = sender ? (int)mLL(sender, "intValue") : -1;
    if (idx >= 0 && idx < 7) wuiChatMessagesInject(idx);
}
static void wuiOnPendRefreshLater(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_wuiWeb && g_wuiLoaded && !g_wuiErrPage)
        wuiEmitPendingAndStats();
}
static void wuiOnTick(id_t self, SEL_T cmd, id_t sender);
/* build403 键盘精确 inset:visualViewport 在 WKWebView 里报的高度
   比真键盘矮一截,输入栏下半被键盘割掉。改听系统键盘帧通知,
   把键盘顶边换算的精确高度+动画时长注入网页,网页以此为准
   压缩 #app,输入栏完整贴键盘上方,动画与键盘同步。 */
/* build411 键盘双算根治:日志校准差357=键盘高,输入栏底241/键盘顶598。
   WKWebView 聚焦后自动把主 scrollView 滚了约一个键盘高(scrollEnabled=0
   挡不住程序滚动),与网页 #app 压缩叠加。钉死 offset=0,每 tick 查。 */
static void wuiPinWebScroll(void){
    if(!g_wuiWeb)return;
    id_t sv=respondsTo(g_wuiWeb,"scrollView")?m0(g_wuiWeb,"scrollView"):NULL;
    if(!sv)return;
    CGPoint_t off=contentOffsetOf(sv);
    if(off.x!=0||off.y!=0){
        ((void(*)(id_t,SEL_T,CGPoint_t,signed char))objc_msgSend)(
            sv,S("setContentOffset:animated:"),(CGPoint_t){0,0},0);
        crumbLog("webui 键盘钉回 offset=%.0f,%.0f webui.keyboard",off.x,off.y);
    }
}
static void wuiOnKeyboard(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    if (!note || !g_wuiWeb) return;
    id_t info = respondsTo(note, "userInfo") ? m0(note, "userInfo") : NULL;
    if (!info) return;
    id_t fv = m1(info, "objectForKey:", ns("UIKeyboardFrameEndUserInfoKey"));
    if (!fv || !respondsTo(fv, "CGRectValue")) return;
    CGRect_t fr = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(fv, S("CGRectValue"));
    double dur = 0.25;
    id_t dv = m1(info, "objectForKey:",
                 ns("UIKeyboardAnimationDurationUserInfoKey"));
    if (dv && respondsTo(dv, "doubleValue"))
        dur = ((double (*)(id_t, SEL_T))objc_msgSend)(dv, S("doubleValue"));
    id_t ksv = respondsTo(g_wuiWeb, "scrollView") ? m0(g_wuiWeb, "scrollView") : NULL;
    if (ksv && respondsTo(ksv, "setContentOffset:animated:"))
        ((void (*)(id_t, SEL_T, CGPoint_t, signed char))objc_msgSend)(
            ksv, S("setContentOffset:animated:"), (CGPoint_t){0, 0}, 0);
    double screenH = screenBounds().size.h;
    /* build422 键盘帧是窗口/屏幕坐标,网页要的是webview本地CSS坐标:
       窗口非全屏/分屏时旧口径顶边错位。换算到webview坐标系,
       全高传webview高而非屏高。浮动/分离键盘底边不贴屏底,
       不压缩#app(旧口径按顶边压缩,输入栏被顶到浮动键盘上方)。 */
    CGRect_t wf = frameOf(g_wuiWeb);
    double viewH = wf.size.h > 0 ? wf.size.h : screenH;
    CGRect_t local = fr;
    if (respondsTo(g_wuiWeb, "convertRect:fromView:"))
        local = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_wuiWeb, S("convertRect:fromView:"), fr, NULL);
    double topY = local.origin.y;
    int docked = (fr.origin.y + fr.size.h >= screenH - 2.0) ||
                 (topY + local.size.h >= viewH - 2.0);
    double kb = viewH - topY;
    if (kb < 0) kb = 0;
    if (!docked || kb > viewH * 0.8) { kb = 0; topY = viewH; } /* 异常/浮动帧不采信 */
    if (!(dur >= 0 && dur <= 1.0)) dur = 0.25;
    /* build404:另传键盘顶边绝对 Y 与全高。只传高度时网页拿
       baseIH-键盘高,baseIH 若被收键盘动画期的矮 innerHeight
       污染就重复扣减,输入栏悬空大片空白。顶边绝对值不依赖基线。 */
    char js[220];
    snprintf(js, sizeof(js),
             "window.__onKeyboard&&window.__onKeyboard(%.1f,%.3f,%.1f,%.1f);",
             kb, dur, topY, viewH);
    wuiEval(js);
}

static void wuiExportLog(id_t body) {
    const char *uk[1] = { "uiState" };
    const char *ui = wuiGetStr(body, uk, 1);
    char path[MAX_PATH];
    if (appLogWriteTo(path, sizeof(path), ui)) {
        /* build405:附网页详细日志环(点击/跳转/桥接/JS错误堆栈,
           带毫秒时间戳),逐行同一套脱敏后追加 */
        const char *wk[1] = { "webLog" };
        const char *wl = wuiGetStr(body, wk, 1);
        if (wl && wl[0]) {
            FILE *fp = fopen(path, "a");
            if (fp) {
                dbLogWrite(fp, "\n--- 网页详细日志（点击/跳转/桥接/错误）---\n");
                dbLogWriteTail(fp, wl, (long)strlen(wl), 120000);
                fclose(fp);
            }
        }
        id_t p = ns(path);
        discSharePaths(&p, 1);
    }
}
static int g_wuiKbObserved;
static void wuiObserveKeyboard(void) {
    if (g_wuiKbObserved || !g_wuiBridge) return;
    id_t center = m0(K("NSNotificationCenter"), "defaultCenter");
    if (!center) return;
    const char *names[2] = {"UIKeyboardWillChangeFrameNotification",
                            "UIKeyboardWillHideNotification"};
    for (int i = 0; i < 2; i++)
        ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
            center, S("addObserver:selector:name:object:"),
            g_wuiBridge, S("wuiKeyboard:"), ns(names[i]), NULL);
    g_wuiKbObserved = 1;
}
static id_t wuiBridgeEnsure(void) {
    if (g_wuiBridge) return g_wuiBridge;
    void *cls = C("CEWebUIBridge");
    if (!cls) {
        cls = objc_allocateClassPair(C("NSObject"), "CEWebUIBridge", 0);
        if (!cls) return NULL;
        class_addMethod(cls, S("userContentController:didReceiveScriptMessage:"),
                        (void *)wuiOnScriptMessage, "v32@0:8@16@24");
        class_addMethod(cls, S("webView:didFinishNavigation:"),
                        (void *)wuiOnNavFinish, "v32@0:8@16@24");
        class_addMethod(cls, S("webView:didFailNavigation:withError:"),
                        (void *)wuiOnNavFail, "v40@0:8@16@24@32");
        class_addMethod(cls, S("webView:didFailProvisionalNavigation:withError:"),
                        (void *)wuiOnNavFail, "v40@0:8@16@24@32");
        class_addMethod(cls, S("webView:decidePolicyForNavigationAction:decisionHandler:"),
                        (void *)wuiOnNavPolicy, "v40@0:8@16@24@32");
        class_addMethod(cls, S("wuiTick:"), (void *)wuiOnTick, "v24@0:8@16");
        class_addMethod(cls, S("wuiKeyboard:"), (void *)wuiOnKeyboard, "v24@0:8@16");
        class_addMethod(cls, S("wuiRetryLoad:"), (void *)wuiOnRetryLoad, "v24@0:8@16");
        class_addMethod(cls, S("wuiReinject:"), (void *)wuiOnReinject, "v24@0:8@16");
        class_addMethod(cls, S("wuiRefreshPacks:"), (void *)wuiOnRefreshPacks, "v24@0:8@16");
        class_addMethod(cls, S("wuiChatHistoryLater:"), (void *)wuiOnChatHistoryLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiChatMessagesLater:"), (void *)wuiOnChatMessagesLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiPendRefreshLater:"), (void *)wuiOnPendRefreshLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiLoginCloseTap:"), (void *)wuiOnLoginCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiScanCloseTap:"), (void *)wuiOnScanCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebCloseTap:"), (void *)wuiOnMusicWebCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebBackTap:"), (void *)wuiOnMusicWebBackTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebPressDown:"), (void *)wuiOnMusicWebPressDown, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebPressUp:"), (void *)wuiOnMusicWebPressUp, "v24@0:8@16");
        class_addMethod(cls, S("documentPicker:didPickDocumentsAtURLs:"),
                        (void *)wuiOnMusicPick, "v32@0:8@16@24");
        class_addMethod(cls, S("webView:startURLSchemeTask:"),
                        (void *)wuiOnIdMediaStart, "v32@0:8@16@24");
        class_addMethod(cls, S("webView:stopURLSchemeTask:"),
                        (void *)wuiOnIdMediaStop, "v32@0:8@16@24");
        class_addMethod(cls, S("captureOutput:didOutputMetadataObjects:fromConnection:"),
                        (void *)wuiOnScanMetadata, "v40@0:8@16@24@32");
        objc_registerClassPair(cls);
    }
    g_wuiBridge = m0(m0((id_t)cls, "alloc"), "init");
    if (g_wuiBridge) v0(g_wuiBridge, "retain");
    return g_wuiBridge;
}
/* ---------- 安装/重挂 ---------- */
static int wuiIndexExists(void) {
    const char *bp = wuiBundle();
    if (!bp[0]) return 0;
    char path[MAX_PATH + 64];
    snprintf(path, sizeof(path), "%s/webui/index.html", bp);
    return access(path, F_OK) == 0;
}
static id_t wuiWebEnsure(void) {
    if (g_wuiWeb) return g_wuiWeb;
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 2);
    id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
    if (!wkCls || !cfgCls || !wuiBridgeEnsure()) return NULL;
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    id_t ucc = cfg && respondsTo(cfg, "userContentController")
             ? m0(cfg, "userContentController") : NULL;
    if (ucc && respondsTo(ucc, "addScriptMessageHandler:name:"))
        m2(ucc, "addScriptMessageHandler:name:", g_wuiBridge, ns("native"));
    id_t prefs = cfg && respondsTo(cfg, "defaultWebpagePreferences")
               ? m0(cfg, "defaultWebpagePreferences") : NULL;
    if (prefs && respondsTo(prefs, "setAllowsContentJavaScript:"))
        vBool(prefs, "setAllowsContentJavaScript:", 1);
    if (prefs && respondsTo(prefs, "setPreferredContentMode:"))
        v1Long(prefs, "setPreferredContentMode:", 1);   /* 手机内容模式 */
    if (cfg && respondsTo(cfg, "setURLSchemeHandler:forURLScheme:"))
        m2(cfg, "setURLSchemeHandler:forURLScheme:", g_wuiBridge,
           ns("idmedia")); /* build427 已发附件本地预览通道 */
    if (cfg && respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    CGRect_t sb = screenBounds();
    id_t web = m0(wkCls, "alloc");
    web = web ? ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                    web, S("initWithFrame:configuration:"), sb, cfg) : NULL;
    if (cfg) v0(cfg, "release");
    if (!web) return NULL;
    g_wuiWeb = web;
    v0(web, "retain");
    if (respondsTo(web, "setNavigationDelegate:"))
        v1(web, "setNavigationDelegate:", g_wuiBridge);
    v1Long(web, "setAutoresizingMask:", 18);
    v1(web, "setBackgroundColor:", ceSoft()); /* build421 不透明防底层聊天页透出重影 DawnUI */
    vBool(web, "setOpaque:", 1);
    if (respondsTo(web, "setUnderPageBackgroundColor:"))
        v1(web, "setUnderPageBackgroundColor:", ceSoft());
    id_t scroll = respondsTo(web, "scrollView") ? m0(web, "scrollView") : NULL;
    if (scroll) {
        v1(scroll, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(scroll, "setBounces:", 0);                 /* 不弹跳 */
        /* build409 根治键盘顶飞:WKWebView 聚焦输入框会自动滚动
           主 scrollView 把整页上推,与网页压缩叠加扣减→输入栏
           顶到上半屏。主层禁滚(页内列表各自滚动不受影响)。 */
        vBool(scroll, "setScrollEnabled:", 0);
        vBool(scroll, "setAlwaysBounceVertical:", 0);
        if (respondsTo(scroll, "setContentInsetAdjustmentBehavior:"))
            v1Long(scroll, "setContentInsetAdjustmentBehavior:", 2); /* never */
        vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
        vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
    }
    crumbLog("webui WKWebView 已建 webui.install");
    wuiObserveKeyboard();
    wuiLoadPage();
    return web;
}
static void wuiLoadPage(void) {
    if (!g_wuiWeb) return;
    char path[MAX_PATH + 64];
    snprintf(path, sizeof(path), "%s/webui/index.html", wuiBundle());
    id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(path));
    id_t dir = m1(K("NSURL"), "fileURLWithPath:", ns(wuiBundle()));
    if (url && dir &&
        respondsTo(g_wuiWeb, "loadFileURL:allowingReadAccessToURL:"))
        m2(g_wuiWeb, "loadFileURL:allowingReadAccessToURL:", url, dir);
    else
        crumbLog("webui loadFileURL 不可用 webui.loadfail");
}
static void wuiAttach(void) {
    if (!g_rootView) return;
    id_t web = wuiWebEnsure();
    if (!web) return;
    CGRect_t rf = frameOf(g_rootView);
    if (rf.size.w <= 0 || rf.size.h <= 0) rf = screenBounds();
    if (m0(web, "superview") != g_rootView) {
        v1(g_rootView, "addSubview:", web);   /* 后加:恒在 dock 之上 */
        crumbLog("webui 已挂 root(首装/软重启重挂) webui.attach");
    }
    CGRect_t wf = frameOf(web);
    if (wf.size.w != rf.size.w || wf.size.h != rf.size.h ||
        wf.origin.x != 0 || wf.origin.y != 0)
        vR(web, "setFrame:", RECT(0, 0, rf.size.w, rf.size.h));
    wuiZOrder();
}
static void wuiScheduleTick(double delay) {
    if (!g_wuiBridge) return;
    id_t modes[1]; modes[0] = ns("kCFRunLoopCommonModes");
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double, id_t))objc_msgSend)(
        g_wuiBridge, S("performSelector:withObject:afterDelay:inModes:"),
        S("wuiTick:"), NULL, delay, arrOf(modes, 1));
}
static void wuiOnTick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (g_wuiDead) { g_wuiTickOn = 0; return; }
    if (!wuiIndexExists()) {
        g_wuiDead = 1; g_wuiTickOn = 0;
        crumbLog("webui bundle 无 webui/index.html,整壳停用走原生 webui.absent");
        return;
    }
    /* buildUI 同步建完五页+dock+开屏后 tick 才跑:root 与 dock
       同在才安装,保证 webview 压 dock、开屏压 webview。软重启
       换 root 后 superview 不符,attach 自动重挂同一 webview。 */
    if (g_rootView && g_dockBar && m0(g_dockBar, "superview") == g_rootView)
        wuiAttach();
    else if (g_wuiWeb && g_rootView &&
             m0(g_wuiWeb, "superview") != g_rootView)
        wuiAttach();   /* dock 重建间隙也不让网页掉线 */
    else if (g_wuiWeb)
        wuiZOrder();
    wuiMuseAvatarHeal(); /* build422 实时头像alpha/父视图被旧逻辑写坏时复位 */
    wuiChatPollTick();   /* Chat 后台回复轮询(0.4s) */
    if (g_wuiLoaded && !g_wuiErrPage) wuiMusicTick(); /* build406 播放进度 */
    if (g_wuiLoaded && !g_wuiErrPage) wuiCodaTick(); /* build419 胶囊跟随 Coda */
    if (g_wuiLoaded && !g_wuiErrPage) wuiMusicWebPoll(); /* build408 网页播放态 */
    /* 导入选择器关闭(g_pickMode 1->0):后台解压导入后刷新图标包,
       2.5s/7s 两次补刷覆盖解压耗时,不等网页再问 */
    if (g_wuiPrevPickMode == 1 && g_pickMode == 0 && g_wuiLoaded &&
        g_wuiBridge && respondsTo(g_wuiBridge, "wuiRefreshPacks:")) {
        crumbLog("webui 导入选择器已关,排期刷新图标包 webui.import");
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_wuiBridge, S("performSelector:withObject:afterDelay:"),
            S("wuiRefreshPacks:"), NULL, 2.5);
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_wuiBridge, S("performSelector:withObject:afterDelay:"),
            S("wuiRefreshPacks:"), NULL, 7.0);
    }
    g_wuiPrevPickMode = g_pickMode;
    /* build399 托盘监视:签名(n+names)变化才注入 __onNativeTray,
       覆盖 chatAttach 选件/原生删件/发送清托盘各路径 */
    if (g_wuiLoaded && !g_wuiErrPage) {
        char sig[1200];
        wuiTraySig(sig, sizeof(sig));
        if (!g_wuiTraySigInit || strcmp(sig, g_wuiTraySig))
            wuiEmitTray();
    }
    /* build399 pendingDelete 确认弹窗关闭(确认/取消都关)即刷新
       pendingList+stats;延迟补发在 wuiPendingDelete 已排 */
    if (g_wuiPendWatch) {
        if (g_batchMask) g_wuiPendMaskSeen = 1;
        else if (g_wuiPendMaskSeen) {
            g_wuiPendWatch = 0;
            g_wuiPendMaskSeen = 0;
            if (g_wuiLoaded && !g_wuiErrPage) wuiEmitPendingAndStats();
        }
    }
    wuiPinWebScroll(); /* build411 */
    /* build422 生成期 150ms 合并推送,空闲回 0.4s 省电 */
    wuiScheduleTick(wuiChatAnyOn() ? 0.15 : 0.4);
}
static void wuiStart(void) {
    if (g_wuiTickOn || g_wuiDead) return;
    if (!wuiBridgeEnsure()) return;
    g_wuiTickOn = 1;
    wuiScheduleTick(0.05);
    crumbLog("webui 壳启动,等 root/dock 就绪 webui.start");
}
__attribute__((constructor))
static void wuiConstructor(void) {
    /* constructor 在 UIApplicationMain 前:只派发主队列,不碰 UIKit。
       0.3s 后主线程起 tick 链,等 scene/buildUI 就绪再安装。 */
    dispatch_after(dispatch_time(0, 300LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{ wuiStart(); });
}
