/* ===== 38 WebUI 浏览器界面 + 原生后台服务 (2.7 build399) =====
   打开就是网页界面且恒可见:全屏 WKWebView 恒盖原生五页+dock,
   无「新版界面」悬浮钮、无切回原生页路径(build396 双界面来回跳
   已删)。原生五页保留在网页之下作后台服务:Chat 六家 VC 在原生
   Chat 页内保活抓取、图标包/ID 库/主题经桥供网页调用。
   本模块只新增,不改 01~37 任何模块:靠 constructor 派发主队列
   轮询等 g_rootView+g_dockBar 就绪后安装(buildUI 同步执行完
   才轮到 tick,故开屏已挂好),软重启换新 root 后 tick 自动把
   同一 WKWebView 重挂新 root,页面状态不丢。系统文件选择器与
   原生面板呈现/挂载在网页之上,属无感调用,不跳旧页。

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
                      state=thinking/streaming/done/error(无进展60s/附件120s/绝对30分钟)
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
     tool{name,...}   按 name 分发真实原生功能(失效扫描/体检/清
                      缓存/备份/还原/清未确认/重置ID库/补图标/抠图/
                      每日推荐/设当前包/包预览/手动绑定/chat附件);
                      未知 name toast「该功能暂不可用」+日志
     mine{name}       收藏/投稿/登录态导出导入/关于/联系外链
     exportPack{name?}当前包导出(重名走 openDupPanel 覆盖/追加/换名)
     pendingList/pendingCommit{items}/pendingDelete{items}/
     clearPending     未确认列表注入/勾选入库/确认删除/真清空
     packPreview/packIcons{pack,offset,limit?} 包内图标分页注入
                      (缺省60/页,limit上限500,回 total/limit/
                      hasMore/nextOffset,循环拉全量)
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
     avatarPick/avatarGet/avatarClear 自定义头像,回 __onNativeAvatar
     theme 扩展:color=9 白色 / color=-1+custom:"#rrggbb" 自定义色
     审计补缺(契约详见文件尾「审计补缺」块注释):
     dbList{q?,offset?,limit?}/dbDelete{bid,region?} 已入库列表
                      (分页/搜索)/删单条,回 __onNativeDbList/
                      __onNativeDbDelete
     packDelete{pack,confirmed:true}/packRename{pack,newName}/
     packRestore{pack?}/packScope{scopeAll?|scope?} 删包/改名/
                      恢复已停用内置包/匹配范围,回
                      __onNativePackManage+__PACKS__/__STATS__
     unbindIcon{bid?,name?,file?,pack?} 解除绑定,回 __onNativeUnbind
     exportPackFull{pack?,share?} 真整包导出全部图标 zip(旧
                      exportPack 只导已匹配保留),回
                      __onNativePackExport(stage started/done/error)
     downloadList/downloadCancel{id} 进行中下载(附件/每日推荐/
                      网盘)列表+取消,回
                      __onNativeDownloads/__onNativeDownloadCancel
     music/localMusic{op:list|localList|playFile{file}|playIndex
                      {index}|...} 本地音乐列表/播放,回 __onNativeMusic
     chatDeleteAll{ai,gen?} 真 delete-all(主聊天除外,异步串行,
                      只回 stage:started 不假报删完);
                      chatDelete{all:true} 同路
     resetAll{confirmed?} 重置全部:未确认只弹原生确认面板不删
                      数据,确认后才执行,回 __onNativeResetAll;
                      tool{name:"resetAll"} 同路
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
static unsigned long long g_wuiPacksSig; /* 上次真注入的包数据签名,未变跳过全量注入 */
static int  g_wuiPacksSkipN;     /* 签名未变跳过次数,攒够/下次真注入时汇总记一条 */
static int  g_wuiPacksDirtyBg;   /* 后台期收到刷新:不注入,回前台 tick 补刷 */
/* Chat 后台轮询态(每 AI 一槽,生成期 tick 0.15s 驱动,见 wuiChatPollTick。
   build422 标准:思考/正文/附件/搜索任一增量下个 tick 即推(≤150ms
   合并,首字不等 done);8s 无增量自动重刮,20s 发 stalled 给网页层
   出停止/重试/登录层入口,60s 无增量定稿保留已生成(附件期待 120s,桥心跳在不杀,
   绝对上限 30 分钟防卡死);error 后 park 基线供 chatRetry 幂等续等。) */
static int    g_wuiChatOn[7];        /* 1=正在等该 AI 回复 */
static int    g_wuiChatSawGen[7];    /* 见过 generating=YES */
static int    g_wuiChatStopped[7];   /* chatStop 已发,等桥确认生成态真停 */
static double g_wuiChatStopAt[7];    /* chatStop 下发时刻(确认超时判定) */
static double g_wuiChatStart[7];     /* 发送时刻 caNow,绝对上限30分钟 */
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
static const char *g_wuiEmitTurn443; /* 非空时 emit 回带此 turnId(失败队列排放) */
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
static int g_wuiPendDelBefore, g_wuiPendDelMatched;
static int  g_wuiPendMaskSeen;  /* 确认弹窗出现过(关掉才刷新,不误触发) */
static id_t g_wuiLoginBox;
static id_t g_wuiMusicWebBox, g_wuiMusicWeb; /* build407 官方音乐网页版内嵌 */
static id_t g_wuiMusicWebTitle;
static char g_wuiMusicWebKey[32];
static int g_wuiMusicWebPlaying, g_wuiMusicWebMinimized, g_wuiMusicWebPollN;      /* chatLogin 容器(root 最上层,盖 webui) */
static int  g_wuiLoginAI = -1;  /* 容器里当前 AI,-1=未展开 */
static id_t wuiBridgeEnsure(void);
static id_t g_wuiDyBox, g_wuiDyWeb; /* 抖音单 WebView 全屏层 */
static int g_wuiDyVisible; /* 抖音层在场:压原生 Dock/Muse 头像,防透出 */
static int g_wuiDyGen;     /* 收起/重开代次,防迟到动画藏掉新层 */
static void wuiDouyinLayout(void);
static void wuiDyLayoutIfChanged443(void);
static void wuiSaveMedia(id_t body); /* 定义在后,saveMedia 分发用 */
static id_t g_wuiScanBox;       /* scanQR 覆盖层 */
static id_t g_wuiScanSession;   /* AVCaptureSession(retain,关层释放) */
static int  g_wuiScanDone;      /* 本轮已扫到/已关,防重复回调 */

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
    ceMemDiag("seed注入", (double)rawLen / 1048576.0);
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
    ceMemDiag("company注入", (double)rawLen / 1048576.0);
    free(raw);
}
/* 包数据便宜签名(FNV-1a64):包数/当前包/溢出/匹配范围/绑定数
   (g_mapN)+每包名/路径/停用/图标数+前4张封面候选名/大小/mtime。
   增删包、切当前包、绑定变化、封面增删换图都会变签名;未变则
   页面里 __PACKS__ 仍是真值,跳过 1.2MB 级 base64 组装+eval
   (旧版切页/getPacks 每次全量注入,日志 17 次约 20MB)。只列
   目录+stat,不读图内容。packsScan 后调用。 */
static unsigned long long wuiPacksSignature(void) {
    unsigned long long h = 1469598103934665603ULL;
    #define WUI_SIG_MIX(v) do { unsigned long long _v = (unsigned long long)(v); \
        for (int _i = 0; _i < 8; _i++) { h ^= (_v >> (_i * 8)) & 0xFF; \
            h *= 1099511628211ULL; } } while (0)
    #define WUI_SIG_STR(t) do { const char *_t = (t) ? (t) : ""; \
        for (; *_t; _t++) { h ^= (unsigned char)*_t; h *= 1099511628211ULL; } \
        h ^= 0xFF; h *= 1099511628211ULL; } while (0)
    int packN = g_packN < 0 ? 0 : (g_packN > MAX_PACK ? MAX_PACK : g_packN);
    WUI_SIG_MIX(packN); WUI_SIG_MIX(g_curPack + 2);
    WUI_SIG_MIX(g_packOverflowN); WUI_SIG_MIX(g_scopeAll);
    WUI_SIG_MIX(g_mapN);
    for (int i = 0; i < packN; i++) {
        WUI_SIG_STR(g_packName[i]); WUI_SIG_STR(g_packPath[i]);
        WUI_SIG_MIX(g_packDisabled[i]); WUI_SIG_MIX(g_packIconN[i]);
        if (g_packDisabled[i] || !g_packPath[i][0]) continue;
        id_t fm = filesDefaultManager();
        id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                            ns(g_packPath[i]), NULL) : NULL;
        unsigned long sn = list ? countOf(list) : 0;
        int covers = 0;
        for (unsigned long k = 0; k < sn && covers < 4; k++) {
            const char *nm = utf8(atIndex(list, k));
            if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm)) continue;
            char fp[MAX_PATH + 160];
            snprintf(fp, sizeof(fp), "%s/%s", g_packPath[i], nm);
            id_t at = fm ? m2(fm, "attributesOfItemAtPath:error:",
                              ns(fp), NULL) : NULL;
            long long fsz = at ? mLL(m1(at, "objectForKey:",
                                        ns("NSFileSize")), "longLongValue") : 0;
            if (fsz <= 0 || fsz > 200 * 1024) continue;   /* 同注入封面口径 */
            double mt = at ? mDouble(m1(at, "objectForKey:",
                                        ns("NSFileModificationDate")),
                                     "timeIntervalSince1970") : 0;
            WUI_SIG_STR(nm); WUI_SIG_MIX(fsz);
            WUI_SIG_MIX((long long)(mt * 1000.0));
            covers++;
        }
    }
    #undef WUI_SIG_MIX
    #undef WUI_SIG_STR
    return h;
}
/* 真实图标包注入:packsScan(07)后按 g_pack* 全局组 __PACKS__。
   covers=包目录(g_packPath[i])前 4 张图片 base64 data URI,
   单张 >200KB 跳过(继续找后面的图凑满 4 张);无包注入 []。
   注入后调 __onNativePacks(__PACKS__);__onNativeData 由调用方调。 */
/* force:0=常规(ready/getStats) 1=显式刷新(getPacks/包变更后,
   仍认签名:数据真变才全量注入) 2=页面探针报 __PACKS__ 缺失
   (新 JS 上下文)无条件注入 */
static void wuiInjectPacks(int force) {
    /* 真后台不做注入/扫包:页面 JS 已挂起,eval 只会排队;记脏,
       回前台 tick 补刷一次,不在后台做可见行式无谓重配 */
    if (g_ceInBackground && force != 2) {
        if (!g_wuiPacksDirtyBg)
            crumbLog("webui 图标包刷新后台延后,回前台补刷 webui.packs");
        g_wuiPacksDirtyBg = 1;
        return;
    }
    /* didFinish/ready/1s补注入常在 1.5s 内连发:合并成一次真扫,
       后到者只重发回调(__PACKS__ 已在页面里) */
    if (!force && g_wuiPacksDone && caNow() - g_wuiPacksAt < 1.5) {
        wuiEval("window.__onNativePacks&&window.__onNativePacks(window.__PACKS__);");
        return;
    }
    g_wuiPacksAt = caNow();
    packsScan();
    unsigned long long sig = wuiPacksSignature();
    if (force != 2 && g_wuiPacksDone && sig == g_wuiPacksSig) {
        /* 数据未变:只探针+回调。页面若是新上下文(__PACKS__ 缺失)
           探针回 post getPacksForce 走 force=2 真注入,不假跳过。
           跳过不逐条记日志(防冲环),攒 20 次汇总一条。 */
        g_wuiPacksSkipN++;
        if (g_wuiPacksSkipN >= 20) {
            crumbLog("webui 图标包未变跳过全量注入 x%d packs=%d cur=%d webui.packs",
                     g_wuiPacksSkipN, g_packN, g_curPack);
            g_wuiPacksSkipN = 0;
        }
        wuiEval("if(window.__PACKS__){window.__onNativePacks&&"
                "window.__onNativePacks(window.__PACKS__);}"
                "else{window.webkit.messageHandlers.native.postMessage("
                "{action:'getPacksForce'});}");
        return;
    }
    g_wuiPacksDone = 1;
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
                 "\"disabled\":%s,\"truncated\":%s,\"iconLimit\":%d,"
                 "\"covers\":[",
                 i ? "," : "", en,
                 g_packIconN[i] < 0 ? 0 : g_packIconN[i],
                 i == g_curPack ? "true" : "false",
                 g_packDisabled[i] ? "true" : "false",
                 g_packIconN[i] > MAX_ICONS ? "true" : "false",
                 MAX_ICONS);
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
    if (ok) {
        /* 上限截断明示:超 32 包未登记数/单包超 2000 图匹配截断,
           网页据 __PACKS_META__.truncated 提示,不静默少包少图 */
        char meta[320];
        snprintf(meta, sizeof(meta),
                 "];window.__PACKS_META__={shown:%d,overflow:%d,"
                 "packLimit:%d,iconLimit:%d,truncated:%s};"
                 "window.__onNativePacks&&"
                 "window.__onNativePacks(window.__PACKS__);",
                 packN, g_packOverflowN < 0 ? 0 : g_packOverflowN,
                 MAX_PACK, MAX_ICONS,
                 g_packOverflowN > 0 ? "true" : "false");
        ok = wuiBufAdd(&js, &len, &cap, meta);
    }
    if (ok && js) {
        wuiEval(js);
        g_wuiPacksSig = sig;   /* 真注入成功才落签名,失败下次重试 */
        crumbLog("webui 图标包注入 packs=%d cur=%d bytes=%lu skipped=%d webui.packs",
                 packN, g_curPack, (unsigned long)len, g_wuiPacksSkipN);
        g_wuiPacksSkipN = 0;
        ceMemDiag("packs注入", (double)len / 1048576.0);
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
static int wuiDbUniqueN447(void) {
    /* 447 统一口径:ID总数/已入库/发送清单全按库内行数,
       不再各报一个(2269 vs 2268) */
    if (storeReady()) { long c = ids_id_count(g_store);
        if (c >= 0) return (int)c; }
    loadDbEntries();
    return g_dbN < 0 ? 0 : g_dbN;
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
             "window.__STATS__={dbN:%d,pendN:%d,iconN:%d,missN:%d,"
             "themeColor:\"%s\",themeMode:\"%s\",tab:%d,seedLoaded:%d,"
             "packCount:%d,packOverflow:%d,curPack:%s,themeCustom:\"%s\","
             "themeColorIdx:%d,appVersion:\"%s\",appBuild:\"%s\"};\n",
             wuiDbUniqueN447(), g_pendN < 0 ? 0 : g_pendN,
             g_iconN < 0 ? 0 : g_iconN, g_missN < 0 ? 0 : g_missN,
             hex, wuiThemeModeStr(), g_newTab, g_wuiSeedLoaded,
             g_packN < 0 ? 0 : g_packN,
             g_packOverflowN < 0 ? 0 : g_packOverflowN,
             curJson, customHex, webIdx,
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
static void wuiInjectSeedForce(void) {
    wuiBuildSeedJS(); if (g_wuiSeedJS) wuiEval(g_wuiSeedJS);
    wuiBuildCompanyJS(); if (g_wuiCompanyJS) wuiEval(g_wuiCompanyJS);
}
static void wuiInjectData(int withSeed) {
    if (withSeed) {
        /* 种子/公司分组是随包静态数据:已在页面里就不重复整段
           eval(ready/1s补注入连发);新 JS 上下文缺失时探针回
           post seedForce 真注入(__SEED__=null 也算已注入,只认
           undefined 为缺失) */
        static int seedDone;
        if (!seedDone) { wuiInjectSeedForce(); seedDone = 1; }
        else wuiEval("if(window.__SEED__===undefined||"
                     "window.__COMPANY__===undefined){"
                     "window.webkit.messageHandlers.native.postMessage("
                     "{action:'seedForce'});}");
    }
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
        wuiDyLayoutIfChanged443(); /* tick 不再 0.4s 全量 layout */
        v1(g_rootView, "bringSubviewToFront:", g_wuiDyBox);
    }
    /* build444 附件预览恒盖 webui/登录层:预览挂 root 后 tick
       提登录/抖音层不得再把它盖回去(豆包视频预览打不开) */
    if (g_dbPreview && m0(g_dbPreview, "superview") == g_rootView)
        v1(g_rootView, "bringSubviewToFront:", g_dbPreview);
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
    const char *emitTurn443 = g_wuiEmitTurn443 ? g_wuiEmitTurn443
        : (idx >= 0 && idx < 7 ? g_wuiChatTurnId[idx] : NULL);
    if (ok && emitTurn443 && emitTurn443[0]) {
        char et[512];
        wuiJsonEscape(et, sizeof(et), emitTurn443);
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
    /* 匿名家未登录不是卡住原因:游客可聊,只须登录家报 login */
    if (vc && mBool0(vc, "loggedInKnown") && !mBool0(vc, "loggedIn") &&
        (!ceSafeSel(vc, "aiIdx") || (long)mLL(vc, "aiIdx") <= 2))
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
    g_wuiChatStopAt[idx] = 0;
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
    g_wuiChatStopAt[idx] = 0;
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
    if (range && !strncmp(range, "bytes=", 6) &&
        !strchr(range, ',')) {   /* 多段 range 不拼,按整文件回 */
        long long a = -1, b = -1;
        if (sscanf(range + 6, "%lld-%lld", &a, &b) >= 1 && a >= 0) {
            start = a; ranged = 1;
            if (b >= a && b < fsz) end = b;
        } else if (sscanf(range + 6, "-%lld", &b) == 1 && b > 0) {
            start = fsz > b ? fsz - b : 0; ranged = 1;
        }
    }
    id_t fh = m1(K("NSFileHandle"), "fileHandleForReadingAtPath:", ns(path));
    if (!fh) {
        id_t err = ((id_t (*)(id_t, SEL_T, id_t, long, id_t))objc_msgSend)(
            K("NSError"), S("errorWithDomain:code:userInfo:"),
            ns("idmedia"), 500L, NULL);
        if (err) v1(task, "didFailWithError:", err);
        return;
    }
    id_t hd = m0(K("NSMutableDictionary"), "dictionary");
    const char *mime443 = dbMime300(path);
    if (!strcmp(mime443, "application/octet-stream")) {
        if (extIs(path, "svg")) mime443 = "image/svg+xml";
        else if (extIs(path, "tif") || extIs(path, "tiff"))
            mime443 = "image/tiff";
        else if (extIs(path, "avif")) mime443 = "image/avif";
        else if (extIs(path, "aac")) mime443 = "audio/aac";
        else if (extIs(path, "ogg") || extIs(path, "oga"))
            mime443 = "audio/ogg";
        else if (extIs(path, "flac")) mime443 = "audio/flac";
        else if (extIs(path, "html") || extIs(path, "htm"))
            mime443 = "text/html";
    }
    m2(hd, "setObject:forKey:", ns(mime443), ns("Content-Type"));
    m2(hd, "setObject:forKey:", ns("bytes"), ns("Accept-Ranges"));
    if (ranged && start >= fsz) {
        /* seek 越界如实 416,不回整文件冒充该段(播放器会错位) */
        char cr[96];
        snprintf(cr, sizeof(cr), "bytes */%lld", fsz);
        m2(hd, "setObject:forKey:", ns(cr), ns("Content-Range"));
        m2(hd, "setObject:forKey:", ns("0"), ns("Content-Length"));
        id_t resp = m0(K("NSHTTPURLResponse"), "alloc");
        resp = resp ? ((id_t (*)(id_t, SEL_T, id_t, long, id_t, id_t))
            objc_msgSend)(resp,
            S("initWithURL:statusCode:HTTPVersion:headerFields:"),
            urlObj, 416L, ns("HTTP/1.1"), hd) : NULL;
        if (resp) { v1(task, "didReceiveResponse:", resp);
                    v0(resp, "release"); }
        v0(fh, "closeFile");
        v0(task, "didFinish");
        return;
    }
    long long want = end - start + 1;
    char cl[64]; snprintf(cl, sizeof(cl), "%lld", want);
    m2(hd, "setObject:forKey:", ns(cl), ns("Content-Length"));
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
    /* 分块回数据:大视频整段 readDataOfLength 全进内存会爆;
       短读(文件被截)如实 fail,不报与 Content-Length 不符的完成 */
    ((void (*)(id_t, SEL_T, unsigned long long))objc_msgSend)(
        fh, S("seekToFileOffset:"), (unsigned long long)start);
    long long left = want;
    int shortRead = 0;
    while (left > 0) {
        unsigned long chunk = left > 262144 ? 262144
                                             : (unsigned long)left;
        id_t data = ((id_t (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            fh, S("readDataOfLength:"), chunk);
        unsigned long dn = data ? lengthOf(data) : 0;
        if (!dn) { shortRead = 1; break; }
        v1(task, "didReceiveData:", data);
        left -= (long long)dn;
    }
    v0(fh, "closeFile");
    if (shortRead) {
        id_t err = ((id_t (*)(id_t, SEL_T, id_t, long, id_t))objc_msgSend)(
            K("NSError"), S("errorWithDomain:code:userInfo:"),
            ns("idmedia"), 500L, NULL);
        if (err) v1(task, "didFailWithError:", err);
        return;
    }
    v0(task, "didFinish");
}
static void wuiOnIdMediaStop(id_t self, SEL_T cmd, id_t web, id_t task) {
    (void)self; (void)cmd; (void)web; (void)task; /* 同步回完,无在途 */
}
/* 附件托盘持久:托盘数据在原生侧(文件路径/名称/大小/类型,
   文件本体在 Documents/exports/muse-ref 托盘副本),清单落盘
   后杀进程重启可恢复;文件已被删的条目恢复时剔除并记日志,
   不假装还在。清单每行 tab 分隔 path/name/size/kind/isIdList,
   字段内 \t \n \\ 转义;写入 tmp+rename 原子替换。 */
static int g_wuiTrayRestored443;
static void wuiTrayManifestPath443(char *out, size_t cap) {
    if (!g_root[0]) preparePaths();
    snprintf(out, cap, "%s/Documents/exports/muse-ref/tray-manifest443.tsv",
             g_root);
}
static void wuiTrayFieldEsc443(FILE *fp, const char *s) {
    for (const char *p = s ? s : ""; *p; p++) {
        if (*p == '\\') fputs("\\\\", fp);
        else if (*p == '\t') fputs("\\t", fp);
        else if (*p == '\n') fputs("\\n", fp);
        else if (*p == '\r') fputs("\\r", fp);
        else fwrite(p, 1, 1, fp);
    }
}
static void wuiTrayPersist443(void) {
    if (!g_wuiTrayRestored443) return; /* 恢复前不写,防空托盘盖清单 */
    char path[MAX_PATH], tmp[MAX_PATH], dir[MAX_PATH];
    wuiTrayManifestPath443(path, sizeof(path));
    snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
    dbMkdirs(dir);
    snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    FILE *fp = fopen(tmp, "wb");
    if (!fp) return;
    int n = g_dbTrayN;
    if (n < 0) n = 0;
    if (n > DB_TRAY_MAX) n = DB_TRAY_MAX;
    for (int i = 0; i < n; i++) {
        DbTrayItem *it = &g_dbTrayItems[i];
        wuiTrayFieldEsc443(fp, it->path); fwrite("\t", 1, 1, fp);
        wuiTrayFieldEsc443(fp, it->name); fwrite("\t", 1, 1, fp);
        wuiTrayFieldEsc443(fp, it->size);
        fprintf(fp, "\t%d\t%d\n", it->kind, it->isIdList431);
    }
    if (fclose(fp) != 0 || rename(tmp, path) != 0) unlink(tmp);
}
static void wuiTrayFieldUnesc443(char *s) {
    char *r = s, *w = s;
    while (*r) {
        if (*r == '\\' && r[1]) {
            r++;
            *w++ = *r == 't' ? '\t' : *r == 'n' ? '\n'
                 : *r == 'r' ? '\r' : *r;
            r++;
        } else *w++ = *r++;
    }
    *w = 0;
}
static void wuiTrayRestore443(void) {
    if (g_wuiTrayRestored443) return;
    g_wuiTrayRestored443 = 1;
    if (g_dbTrayN > 0) return; /* 本会话已有托盘,不覆盖 */
    char path[MAX_PATH];
    wuiTrayManifestPath443(path, sizeof(path));
    FILE *fp = fopen(path, "rb");
    if (!fp) return;
    char line[MAX_PATH + 512];
    int restored = 0, dropped = 0;
    char prefix[MAX_PATH];
    snprintf(prefix, sizeof(prefix), "%s/Documents/", g_root);
    while (fgets(line, sizeof(line), fp) && g_dbTrayN < DB_TRAY_MAX) {
        char *fields[5]; int nf = 0;
        char *save = NULL;
        for (char *tok = strtok_r(line, "\t\n", &save);
             tok && nf < 5; tok = strtok_r(NULL, "\t\n", &save))
            fields[nf++] = tok;
        if (nf < 2) continue;
        wuiTrayFieldUnesc443(fields[0]);
        wuiTrayFieldUnesc443(fields[1]);
        if (nf > 2) wuiTrayFieldUnesc443(fields[2]);
        /* 只认本机 Documents 下仍存在的真文件,清单被篡改/
           文件已删不恢复假附件 */
        if (strncmp(fields[0], prefix, strlen(prefix)) ||
            dbFileSize(fields[0]) <= 0 || !fields[1][0]) {
            dropped++;
            continue;
        }
        int dup = 0;
        for (int i = 0; i < g_dbTrayN; i++)
            if (!strcmp(g_dbTrayItems[i].path, fields[0])) dup = 1;
        if (dup) continue;
        DbTrayItem *it = &g_dbTrayItems[g_dbTrayN];
        memset(it, 0, sizeof(*it));
        snprintf(it->path, sizeof(it->path), "%s", fields[0]);
        snprintf(it->name, sizeof(it->name), "%s", fields[1]);
        if (nf > 2) snprintf(it->size, sizeof(it->size), "%s", fields[2]);
        it->kind = nf > 3 ? atoi(fields[3]) : 2;
        it->isIdList431 = nf > 4 ? atoi(fields[4]) : 0;
        g_dbTrayN++;
        restored++;
    }
    fclose(fp);
    if (restored) {
        g_dbTrayFailed = 0;
        dbTrayRefresh();
        crumbLog("webui 托盘恢复 n=%d dropped=%d webui.chat",
                 restored, dropped);
        wuiTrayPersist443(); /* 剔除失效条后清单与托盘一致 */
    } else if (dropped)
        crumbLog("webui 托盘清单全失效 dropped=%d webui.chat", dropped);
}
static void wuiEmitTray(void) {
    wuiTrayRestore443(); /* 首次注入前先恢复,防空托盘先推网页 */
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
        char es[256];
        wuiJsonEscape(es, sizeof(es), g_dbTrayItems[i].size);
        snprintf(item, sizeof(item),
                 "%s{kind:\"%s\",name:\"%s\",url:\"%s\",size:\"%s\",bytes:%lld}",
                 i ? "," : "", kind, en, mu, es,
                 dbFileSize(g_dbTrayItems[i].path));
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
    wuiTraySig(g_wuiTraySig, sizeof(g_wuiTraySig));
    g_wuiTraySigInit = 1;
    wuiTrayPersist443(); /* 托盘增删/清空/发送清后清单同步落盘 */
}
/* 用户删附件同步删后台:只删托盘自有副本(muse-ref 下),
   原始文件不动;重试保留副本同路径一并摘除,防已删附件被
   重试/队列误发。发送清托盘走 ClearInternal 不删文件。 */
static void wuiTrayPurgeFile(const char *path) {
    if (!path || !path[0]) return;
    for (int a = 0; a < 7; a++)
        for (int i = g_wuiTrayRetainN[a] - 1; i >= 0; i--)
            if (!strcmp(g_wuiTrayRetain[a][i].path, path)) {
                memmove(&g_wuiTrayRetain[a][i], &g_wuiTrayRetain[a][i + 1],
                        sizeof(DbTrayItem) * (g_wuiTrayRetainN[a] - i - 1));
                g_wuiTrayRetainN[a]--;
            }
    if (strstr(path, "/muse-ref/")) unlink(path);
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
    /* turnId 最先读、先给 g_wuiChatTurnId 赋值再走任何 emit:
       早期 error(核心没起/托盘编码失败)回带本轮 id,网页才认
       这条气泡,不再被当迟到回调吞掉 */
    const char *turnKeys[3] = { "turnId", "turn", "requestId" };
    const char *turnId = wuiGetStr(body, turnKeys, 3);
    if (valid) {
        free(g_wuiChatTurnId[idx]);
        g_wuiChatTurnId[idx] = wuiDup(turnId ? turnId : "");
    }
    if (!valid) {
        crumbLog("webui chatSend ai 参数认不出 webui.chat");
        wuiToast("AI 参数不对,没有发送");
        return;
    }
    /* build399 useTray:1 托盘附件随发,text 可空(附件-only);
       编码失败 emit error 且不清托盘,成功才清+回 __onNativeTray */
    const char *uk[2] = { "useTray", "withTray" };
    int useTray = wuiGetBool(body, uk, 2, 0);
    /* build431 preserveText/isIdList */
    const char *pk[1] = { "preserveText" };
    const char *ik[1] = { "isIdList" };
    int preserveText = wuiGetBool(body, pk, 1, 0);
    int isIdList = wuiGetBool(body, ik, 1, 0);
    /* 重试重发 useTray 但托盘已清:恢复保留副本重挂附件 */
    if (useTray && g_dbTrayN <= 0 && wuiTrayRestore431(idx, turnId))
        wuiEmitTray();
    int trayN = useTray ? g_dbTrayN : 0;
    int hasText460 = 0;
    if (text) for (const char *q460 = text; *q460; q460++) {
        if ((unsigned char)q460[0] == 0xE2 &&
            (unsigned char)q460[1] == 0x80 &&
            ((unsigned char)q460[2] == 0x8B ||
             (unsigned char)q460[2] == 0x8C ||
             (unsigned char)q460[2] == 0x8D)) { q460 += 2; continue; }
        if (*q460 != ' ' && *q460 != '\n' && *q460 != '\r' &&
            *q460 != '\t' && *q460 != '\v' && *q460 != '\f') {
            hasText460 = 1; break;
        }
    }
    if (!hasText460 && trayN <= 0) {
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
        files = dbTrayFilesForAI460(idx, &err); /* 36b逐家预检+HEIC转JPEG */
        if (!files) {
            crumbLog("webui chatSend 托盘编码失败 %s webui.chat",
                     err ? err : "?");
            wuiEmitChat(idx, "error",
                        err ? err : "附件没准备好,没有发送");
            free(copy);
            return;   /* 不清托盘,用户可删件/重试 */
        }
    }
    wuiChatClearPoll(idx); /* Clear 会清 turnId,随即按本轮重赋 */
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
    /* turnId 贯通 VC->桥:回执/队列失败按 id 挂回本气泡;
       发送音等桥真接受事件,不下桥武装 */
    if (files) m3(vc, "hostSendText:files:turnId:", ns(copy), files,
                  ns(turnId ? turnId : ""));
    else m2(vc, "hostSendText:turnId:", ns(copy),
            ns(turnId ? turnId : ""));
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
    if (!valid) return;
    id_t vc = g_daVC[idx];   /* 没建过的 AI 无可停,不为停而切 */
    /* 停止不假成功:网页 stopChat 先报「正在停止…」,等原生
       终态回调(done/error/定案 stalled)才报已停止,3s 无终态
       报「停止未确认」。原生下发 hostStop 后保留轮询,等桥
       确认生成态真变 false(VC hostStopState443=2)才 emit
       done 收尾;超时未确认 emit 非定案 stalled
       reason=stop-unconfirmed,网页 3s 定时如实报未确认,
       不拿 done 冒充已停。轮询 stopped 分支处理确认/超时。 */
    g_wuiChatStopped[idx] = 1;
    g_wuiChatStopAt[idx] = caNow();
    if (!g_wuiChatOn[idx]) {
        /* 网页会话在等终态但轮询已 park/清:重开轮询只为等
           停止确认,stopped 分支先于增量/看门狗处理,不串旧回复 */
        g_wuiChatOn[idx] = 1;
        g_wuiChatStart[idx] = caNow();
        g_wuiChatLastInc[idx] = caNow();
    }
    if (vc) v0(vc, "hostStop");
    crumbLog("webui chatStop ai=%d vc=%d 等桥确认 webui.chat",
             idx, vc ? 1 : 0);
    wuiChatPollTick(); /* 立即查一轮,已停的当场确认不等 tick */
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
    if (ceSafeSel(vc, "hostRetryPending443:"))
        code = (long)((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
            vc, S("hostRetryPending443:"), ns(turnId ? turnId : ""));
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
/* build415 历史对话删除/清除:单删 hostDeleteConversation,全清逐个删。
   终态口径:下发只回 stage:started,不再下发即 toast「已删除」;
   真终态经 36b 钩子 wuiChatDeleteTerminal(桥 deleteResult 成功
   daHostDeleteOk346/失败 daHostLeftNote334)逐条对账,整批齐了才回
   __onNativeChatDelete{stage:done|partial|failed,ok,total,done,
   failed,failedList:[cid]};55s 无终态按 timeout 失败回,不假成功。
   失败信号无 cid:桥串行删,按同 AI 最旧一条对账(同墓碑口径)。 */
#define WUI_DEL_PEND_MAX 256
typedef struct {
    int used, ai, gen, clearCurrent, batch;
    char cid[160];
    double at;
} WuiDelPend;
static WuiDelPend g_wuiDelPend[WUI_DEL_PEND_MAX];
typedef struct {
    int used, batch, ai, gen, clearCurrent, total, done, fail, failN;
    char failed[64][160];
    char err[200];
} WuiDelBatch;
static WuiDelBatch g_wuiDelBatch[16];
static int g_wuiDelBatchSeq;
static struct { int used, gen; double at; } g_wuiDelAllPend[7];

static void wuiChatDeleteBatchFinish(WuiDelBatch *b) {
    if (!b || !b->used) return;
    if (b->done + b->fail < b->total) return;
    int okAll = b->fail == 0;
    char *js = NULL; size_t len = 0, cap = 0;
    char head[420];
    snprintf(head, sizeof(head),
             "window.__onNativeChatDelete&&window.__onNativeChatDelete("
             "{ai:%d,gen:%d,stage:\"%s\",ok:%s,partial:%s,total:%d,"
             "done:%d,failed:%d,failedList:[",
             b->ai, b->gen,
             okAll ? "done" : (b->done > 0 ? "partial" : "failed"),
             okAll ? "true" : "false",
             (!okAll && b->done > 0) ? "true" : "false",
             b->total, b->done, b->fail);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < b->failN; i++) {
        char ec[1100], item[1200];
        wuiJsonEscape(ec, sizeof(ec), b->failed[i]);
        snprintf(item, sizeof(item), "%s\"%s\"", i ? "," : "", ec);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) {
        char ee[1300], tail[1500];
        wuiJsonEscape(ee, sizeof(ee), b->err);
        snprintf(tail, sizeof(tail), "],error:\"%s\"});", ee);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    free(js);
    if (okAll) {
        wuiToast(b->total > 1 ? "历史对话已清除" : "对话已删除");
        if (b->clearCurrent) {
            wuiChatClearedInject(b->ai, b->gen);
            wuiChatMessagesLater(b->ai, 1.4);
        }
    } else {
        wuiToast(b->done > 0 ? "部分对话没删掉,列表已刷新"
                             : "对话没删掉,列表已刷新");
    }
    wuiChatHistoryLater(b->ai, 0.8);
    crumbLog("webui chatDelete 终态 ai=%d total=%d done=%d fail=%d webui.chat",
             b->ai, b->total, b->done, b->fail);
    b->used = 0;
}
void wuiChatDeleteTerminal(int aiIdx, const char *cid, int ok,
                           const char *err) {
    if (aiIdx < 0 || aiIdx >= 7) return;
    int pick = -1;
    for (int i = 0; i < WUI_DEL_PEND_MAX; i++) {
        if (!g_wuiDelPend[i].used || g_wuiDelPend[i].ai != aiIdx) continue;
        if (cid && cid[0]) {
            if (!strcmp(g_wuiDelPend[i].cid, cid) ||
                (strlen(g_wuiDelPend[i].cid) > strlen(cid) &&
                 !strcmp(g_wuiDelPend[i].cid +
                         strlen(g_wuiDelPend[i].cid) - strlen(cid), cid)) ||
                (strlen(cid) > strlen(g_wuiDelPend[i].cid) &&
                 !strcmp(cid + strlen(cid) -
                         strlen(g_wuiDelPend[i].cid),
                         g_wuiDelPend[i].cid))) { pick = i; break; }
        } else if (pick < 0 ||
                   g_wuiDelPend[i].at < g_wuiDelPend[pick].at) {
            pick = i;   /* 无 cid:同 AI 最旧一条(串行删口径) */
        }
    }
    if (pick < 0) return;   /* 非网页发起的删除,不冒充网页终态 */
    WuiDelPend e = g_wuiDelPend[pick];
    g_wuiDelPend[pick].used = 0;
    for (int i = 0; i < 16; i++) {
        WuiDelBatch *b = &g_wuiDelBatch[i];
        if (!b->used || b->batch != e.batch) continue;
        if (ok) b->done++;
        else {
            b->fail++;
            if (b->failN < 64)
                snprintf(b->failed[b->failN++], 160, "%s", e.cid);
            if (err && err[0] && !b->err[0])
                snprintf(b->err, sizeof(b->err), "%s", err);
        }
        wuiChatDeleteBatchFinish(b);
        return;
    }
}
void wuiChatDeleteAllTerminal(int aiIdx, int ok, int done, int total,
                              int remaining, int failed,
                              const char *err) {
    if (aiIdx < 0 || aiIdx >= 7 || !g_wuiDelAllPend[aiIdx].used) return;
    int gen = g_wuiDelAllPend[aiIdx].gen;
    g_wuiDelAllPend[aiIdx].used = 0;
    char ee[1300], js[1900];
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    snprintf(js, sizeof(js),
             "window.__onNativeChatDeleteAll&&"
             "window.__onNativeChatDeleteAll({ai:%d,gen:%d,"
             "stage:\"%s\",ok:%s,partial:%s,done:%d,total:%d,"
             "remaining:%d,failed:%d,error:\"%s\"});",
             aiIdx, gen, ok ? "done" : "partial",
             ok ? "true" : "false", ok ? "false" : "true",
             done, total, remaining, failed, ee);
    wuiEval(js);
    wuiToast(ok ? "全部历史已清除" : "清除未完成,列表已刷新");
    wuiChatHistoryLater(aiIdx, 0.8);
    crumbLog("webui chatDeleteAll 终态 ai=%d ok=%d done=%d total=%d "
             "remaining=%d failed=%d webui.chat",
             aiIdx, ok, done, total, remaining, failed);
}
/* tick 兜底:单删 55s 无终态按超时失败回;清除全部 620s(桥总看门狗
   600s)无终态按超时 partial 回,都不无限等/假成功 */
static void wuiChatDeleteTimeoutTick(void) {
    double now = caNow();
    for (int i = 0; i < WUI_DEL_PEND_MAX; i++)
        if (g_wuiDelPend[i].used && now - g_wuiDelPend[i].at > 55.0) {
            char cid[160];
            snprintf(cid, sizeof(cid), "%s", g_wuiDelPend[i].cid);
            int ai = g_wuiDelPend[i].ai;
            wuiChatDeleteTerminal(ai, cid, 0, "删除超时未确认");
        }
    for (int ai = 0; ai < 7; ai++)
        if (g_wuiDelAllPend[ai].used &&
            now - g_wuiDelAllPend[ai].at > 620.0)
            wuiChatDeleteAllTerminal(ai, 0, 0, 0, -1, 1,
                                     "清除全部超时未确认");
}
static void wuiChatDeleteAll(id_t body);
static void wuiChatDelete(id_t body) {
    const char *ak[1] = { "all" };
    if (body && wuiGetBool(body, ak, 1, 0)) {
        wuiChatDeleteAll(body);   /* 真 delete-all 通道 */
        return;
    }
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *gk[1] = { "gen" };
    int gen = body ? wuiGetInt(body, gk, 1, 0, NULL) : 0;
    if (!valid) {
        wuiToast("AI 参数不对");
        char js[220];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatDelete&&window.__onNativeChatDelete("
                 "{ai:%d,gen:%d,stage:\"failed\",ok:false,total:0,done:0,"
                 "failed:0,failedList:[],error:\"AI 参数不对\"});", idx, gen);
        wuiEval(js);
        return;
    }
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) {
        wuiToast("聊天页没就绪,没有删除");
        char js[260];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatDelete&&window.__onNativeChatDelete("
                 "{ai:%d,gen:%d,stage:\"failed\",ok:false,total:0,done:0,"
                 "failed:0,failedList:[],error:\"聊天页没就绪\"});", idx, gen);
        wuiEval(js);
        return;
    }
    const char *ck[4] = { "cid", "convId", "id", "conversationId" };
    const char *cid = wuiGetStr(body, ck, 4);
    id_t cids = wuiGet(body, "cids");
    /* 先收集去重,再登记终态账本,最后才下发(终态可能同步回来) */
    static char list[200][160];
    int n = 0;
    if (cid && cid[0]) snprintf(list[n++], 160, "%s", cid);
    if (cids && isKindOf(cids, "NSArray")) {
        unsigned long total = countOf(cids);
        if (total > 200) total = 200;
        for (unsigned long i = 0; i < total && n < 200; i++) {
            const char *c = utf8(atIndex(cids, i));
            if (!c || !c[0]) continue;
            int dup = 0;
            for (int k = 0; k < n; k++)
                if (!strcmp(list[k], c)) dup = 1;
            if (!dup) snprintf(list[n++], 160, "%s", c);
        }
    }
    const char *cck[1] = { "clearCurrent" };
    int clearCur = wuiGetBool(body, cck, 1, 0);
    if (n <= 0) {
        wuiToast("没有要删除的对话");
        char js[260];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatDelete&&window.__onNativeChatDelete("
                 "{ai:%d,gen:%d,stage:\"failed\",ok:false,total:0,done:0,"
                 "failed:0,failedList:[],error:\"没有要删除的对话\"});",
                 idx, gen);
        wuiEval(js);
        return;
    }
    WuiDelBatch *b = NULL;
    for (int i = 0; i < 16; i++)
        if (!g_wuiDelBatch[i].used) { b = &g_wuiDelBatch[i]; break; }
    if (!b) {
        wuiToast("删除任务太多了,等前面的完成再试");
        return;
    }
    memset(b, 0, sizeof(*b));
    b->used = 1; b->batch = ++g_wuiDelBatchSeq; b->ai = idx;
    b->gen = gen; b->clearCurrent = clearCur; b->total = n;
    int registered = 0;
    for (int i = 0; i < n; i++) {
        for (int k = 0; k < WUI_DEL_PEND_MAX; k++)
            if (!g_wuiDelPend[k].used) {
                g_wuiDelPend[k].used = 1;
                g_wuiDelPend[k].ai = idx;
                g_wuiDelPend[k].gen = gen;
                g_wuiDelPend[k].clearCurrent = clearCur;
                g_wuiDelPend[k].batch = b->batch;
                g_wuiDelPend[k].at = caNow();
                snprintf(g_wuiDelPend[k].cid, 160, "%s", list[i]);
                registered++;
                break;
            }
    }
    if (registered < n) {   /* 账本满:未登记条直接计失败,不假等 */
        b->fail += n - registered;
        snprintf(b->err, sizeof(b->err), "删除任务队列已满");
    }
    if (clearCur) wuiChatClearPoll(idx);
    {
        char js[300];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatDelete&&window.__onNativeChatDelete("
                 "{ai:%d,gen:%d,stage:\"started\",ok:false,total:%d,"
                 "done:0,failed:0,failedList:[]});", idx, gen, n);
        wuiEval(js);
    }
    for (int i = 0; i < n; i++)
        v1(vc, "hostDeleteConversation:", ns(list[i]));
    crumbLog("webui chatDelete ai=%s n=%d 已下发等终态 webui.chat",
             daKeyOf(idx), n);
    wuiChatDeleteBatchFinish(b);   /* 全未登记等极端情况当场收尾 */
    wuiChatHistoryLater(idx, 1.2);
}
static void wuiChatNew(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    const char *gk[1] = { "gen" };
    int gen = body ? wuiGetInt(body, gk, 1, 0, NULL) : 0;
    if (!valid) {
        wuiToast("AI 参数不对");
        char js[240];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatNew&&window.__onNativeChatNew("
                 "{ai:%d,gen:%d,ok:false,stage:\"failed\","
                 "error:\"AI 参数不对\"});", idx, gen);
        wuiEval(js);
        return;
    }
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) {
        wuiToast("聊天页没就绪,没有新建");
        char js[260];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatNew&&window.__onNativeChatNew("
                 "{ai:%d,gen:%d,ok:false,stage:\"failed\","
                 "error:\"聊天页没就绪\"});", idx, gen);
        wuiEval(js);
        return;
    }
    wuiChatClearPoll(idx);
    v0(vc, "hostNewConversation"); /* 模型已同步清 */
    /* 终态以本地模型真空为准回读,不下发即报成功 */
    int canRead = ceSafeSel(vc, "messagesJSON");
    const char *mj = canRead ? utf8(m0(vc, "messagesJSON")) : NULL;
    /* 回读不到不算成功,防假成功 */
    int empty = canRead && mj && (!strcmp(mj, "[]") || !mj[0]);
    if (empty) wuiChatClearedInject(idx, gen);
    {
        char js[300];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatNew&&window.__onNativeChatNew("
                 "{ai:%d,gen:%d,ok:%s,stage:\"%s\",error:\"%s\"});",
                 idx, gen, empty ? "true" : "false",
                 empty ? "done" : "failed",
                 empty ? "" : "新对话没清干净,列表已刷新");
        wuiEval(js);
    }
    if (!empty) wuiToast("新对话没清干净,列表已刷新");
    crumbLog("webui chatNew ai=%s gen=%d empty=%d webui.chat",
             daKeyOf(idx), gen, empty);
    wuiChatHistoryLater(idx, 1.2);
    wuiChatMessagesLater(idx, 1.4);
}
/* build422 回复轮询(生成期 tick 150ms):思考/正文/附件/搜索任一
   增量立即推,不等 done/稳定性门整段推出;done 只收尾定稿。
   收尾标准:gen 转 NO 且有新正文/附件立即 done;没见过 gen 的新
   回复稳定门 0.6s(流式已上屏,只防半截定稿);同文宽限 1.2s;
   空正文附件宽限仅生图迹象等 12s,无迹象 2.5s 快速报;思考完
   正文没刮到等 6s。看门狗:8s 无增量重刮,20s stalled 出入口,
   60s 无增量定稿保留已生成(附件期待 120s;桥进展心跳在不杀,
   绝对上限 30 分钟防卡死)。登录失效 6s 明示,验证码/网络按
   DA 阻断原因分类。 */
/* VC 定案发送失败队列排放:queue-full/expired/stale/stopped/
   附件超限/看门狗定案,按原 turnId emit error 到对应气泡明示
   失败可重试,不串当前轮;网页未加载时不取走,加载后 tick 再排。 */
static void wuiDrainSendFailures443(void) {
    if (!g_wuiLoaded) return;
    for (int idx = 0; idx < 7; idx++) {
        id_t vc = g_daVC[idx];
        if (!vc || !ceSafeSel(vc, "hostTakeSendFailures443")) continue;
        id_t list = m0(vc, "hostTakeSendFailures443");
        unsigned long n = list ? countOf(list) : 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t d = atIndex(list, i);
            if (!d || !isKindOf(d, "NSDictionary")) continue;
            const char *tk[1] = { "turnId" };
            const char *dk[1] = { "detail" };
            const char *mk[1] = { "method" };
            const char *turn = wuiGetStr(d, tk, 1);
            const char *detail = wuiGetStr(d, dk, 1);
            const char *method = wuiGetStr(d, mk, 1);
            if (!turn || !turn[0]) continue;
            char turnCopy[256], detailCopy[512];
            snprintf(turnCopy, sizeof(turnCopy), "%s", turn);
            snprintf(detailCopy, sizeof(detailCopy), "%s",
                     detail && detail[0] ? detail : "发送失败，请重试");
            int isCurrent = g_wuiChatOn[idx] && g_wuiChatTurnId[idx] &&
                !strcmp(g_wuiChatTurnId[idx], turnCopy);
            g_wuiEmitTurn443 = turnCopy;
            wuiEmitChatEx(idx, "error", detailCopy, "", "", NULL,
                          "send-failed", 2);
            g_wuiEmitTurn443 = NULL;
            crumbLog("webui chat 发送失败回气泡 ai=%s method=%s turn=%s webui.chat",
                     daKeyOf(idx), method ? method : "-", turnCopy);
            if (isCurrent) wuiChatParkPoll(idx); /* 本轮定案,保留基线供重试 */
        }
    }
}
static void wuiChatPollTick(void) {
    wuiDrainSendFailures443();
    double now = caNow();
    for (int idx = 0; idx < 7; idx++) {
        if (!g_wuiChatOn[idx]) continue;
        id_t vc = g_daVC[idx];
        if (!vc) {
            if (g_wuiChatStopped[idx]) {
                /* 没建过的 AI 本就没在生成:确认已停,不假报错 */
                wuiEmitChat(idx, "done", "");
                wuiChatClearPoll(idx);
            } else {
                wuiEmitChat(idx, "error", "AI 核心不见了");
                wuiChatParkPoll(idx);
            }
            continue;
        }
        double elapsed = now - g_wuiChatStart[idx];
        int gen = mBool0(vc, "generating") ? 1 : 0;
        /* 桥进展(VC 转发 lastProgressAt443/bridgeGenerating443):
           progAge>=0 为距上次正文增量/生成心跳秒数,看门狗按它
           判无进展,不按发送起总时长硬杀长回复 */
        double progAge443 = ceSafeSel(vc, "hostProgressAge443")
            ? mDouble(vc, "hostProgressAge443") : -1;
        int bridgeGen443 = ceSafeSel(vc, "hostBridgeGenerating443") &&
            mBool0(vc, "hostBridgeGenerating443");
        /* 本轮仍在空白恢复队列(最长90s):看门狗/宽限/登录
           定案一律延期,过期/丢弃由队列带 turnId 明示失败,
           防先报失败用户重试、队列又自动发原消息双发 */
        double queuedLeft443 = -1;
        if (g_wuiChatTurnId[idx] && g_wuiChatTurnId[idx][0] &&
            ceSafeSel(vc, "hostQueuedRemaining443:"))
            queuedLeft443 = ((double (*)(id_t, SEL_T, id_t))objc_msgSend)(
                vc, S("hostQueuedRemaining443:"),
                ns(g_wuiChatTurnId[idx]));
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
           即算活动重置idle;有桥进展证据时以距上次进展为准
           (gen 卡死不无限重置),真卡死由无进展60s/绝对30分钟
           兜底,重刮仍按
           LastProg真增量判,不被证据重置饿死。其它AI不变
           (build431 gen卡死须20/35/60s介入) */
        if (isDS433 && progNew)
            g_wuiChatLastInc[idx] = now;
        else if (isDS433 && gen && progAge443 < 0)
            g_wuiChatLastInc[idx] = now; /* 无桥进展证据才走旧 gen 证据口径 */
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
            /* 等桥确认:VC hostStopState443 2=生成态真停才 emit
               done(网页报已停止);3=未确认或下发超2.6s 仍在
               生成,emit 非定案 stalled(stop-unconfirmed 不在
               网页定案 reason 集),网页 3s 定时如实报「停止
               未确认」,不假成功。等待期增量照常上屏。 */
            long stopState443 = ceSafeSel(vc, "hostStopState443")
                ? (long)mLL(vc, "hostStopState443") : 0;
            double stopAge443 = g_wuiChatStopAt[idx]
                ? now - g_wuiChatStopAt[idx] : 99.0;
            int stopConfirmed443 = stopState443 == 2 ||
                (!gen && !bridgeGen443 && stopAge443 > 0.7);
            if (stopConfirmed443) {
                const char *doneText443 =
                    (g_wuiChatBase[idx] && replyNew) ? text
                    : (g_wuiChatLast[idx] ? g_wuiChatLast[idx] : "");
                wuiEmitChatEx(idx, "done", doneText443,
                              thinkNew ? think : "",
                              searchNew ? search : "", NULL,
                              "stopped", 0);
                crumbLog("webui chat 已停止确认 ai=%s age=%.2fs webui.chat",
                         daKeyOf(idx), stopAge443);
                wuiChatClearPoll(idx);
                continue;
            }
            if (stopState443 == 3 || stopAge443 >= 2.6) {
                wuiEmitChatEx(idx, "stalled",
                              g_wuiChatLast[idx] ? g_wuiChatLast[idx] : "",
                              g_wuiChatLastThink[idx]
                                  ? g_wuiChatLastThink[idx] : "",
                              "", NULL, "stop-unconfirmed", 1);
                crumbLog("webui chat 停止未确认 ai=%s gen=%d bridgeGen=%d age=%.2fs webui.chat",
                         daKeyOf(idx), gen, bridgeGen443, stopAge443);
                wuiChatParkPoll(idx); /* 后台可能还在生成,不再推本轮 */
                continue;
            }
            if (changed && replyNew) {
                wuiEmitChatEx2(idx, "streaming",
                              (textNew || sameTextNew) ? text : "",
                              thinkNew ? think : "",
                              searchNew ? search : "",
                              attNew ? attsNow : NULL,
                              srcNew ? srcsNow : NULL, "", 0);
                free(g_wuiChatLast[idx]);
                g_wuiChatLast[idx] =
                    wuiDup((textNew || sameTextNew) ? text : "");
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
            }
            continue; /* 确认等待期不走看门狗定案 */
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
            if (!g_wuiChatSawGen[idx] && elapsed <= 1800.0) {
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
                if (ceSafeSel(vc, "hostRetryPending443:"))
                    v1(vc, "hostRetryPending443:",
                       ns(g_wuiChatTurnId[idx] ? g_wuiChatTurnId[idx] : ""));
                crumbLog("webui chat 宽限首次到期强制重刮续等 ai=%s build431 webui.chat",
                         daKeyOf(idx));
                continue;
            } else if (now - g_wuiChatGenOffAt[idx] >= grace &&
                       bridgeGen443 && progAge443 >= 0 &&
                       progAge443 < (g_wuiChatAttExpect[idx] ? 120.0 : 60.0) &&
                       elapsed < 1800.0) {
                /* gen 标志掉但桥心跳/出字还在(生图期常见):续等
                   不误杀,无进展到限或绝对上限才收尾 */
                g_wuiChatGenOffAt[idx] = now;
                if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
                continue;
            } else if (now - g_wuiChatGenOffAt[idx] >= grace &&
                       queuedLeft443 >= 0) {
                /* 仍在恢复队列:宽限不定案,等队列下发/过期明示 */
                g_wuiChatGenOffAt[idx] = now;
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
        if (elapsed > 6.0 && !gen && !bridgeGen443 && !replyNew && !progNew &&
            queuedLeft443 < 0 && idx <= 2 &&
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
        /* 还在出字/心跳就不杀:桥进展比本地增量新时 idle 取进展龄 */
        double idleEff443 = idle;
        if (progAge443 >= 0 && progAge443 < idleEff443)
            idleEff443 = progAge443;
        if (bridgeGen443 && progAge443 >= 0 && progAge443 < 8.0)
            idleEff443 = progAge443;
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
        if (idleEff443 >= 35.0 && !replyNew && !progNew &&
            queuedLeft443 < 0 && !g_wuiChatAutoRetry431[idx]) {
            g_wuiChatAutoRetry431[idx] = 1;
            long code431 = ceSafeSel(vc, "hostRetryPending443:")
                ? (long)((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
                      vc, S("hostRetryPending443:"),
                      ns(g_wuiChatTurnId[idx] ? g_wuiChatTurnId[idx] : ""))
                : 0;
            if (ceSafeSel(vc, "hostScrapeNow")) v0(vc, "hostScrapeNow");
            crumbLog("webui chat 卡住自动恢复 ai=%s idle=%.0fs code=%ld webui.chat",
                     daKeyOf(idx), idleEff443, code431);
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
        if (idleEff443 >= stallAt435 && !g_wuiChatStalled[idx] &&
            queuedLeft443 < 0 && !preScrape433) {
            g_wuiChatStalled[idx] = 1;
            const char *reason = wuiChatReason(vc);
            wuiEmitChatEx(idx, "stalled",
                          g_wuiChatLast[idx] ? g_wuiChatLast[idx] : "",
                          g_wuiChatLastThink[idx] ?
                              g_wuiChatLastThink[idx] : "",
                          "", NULL, reason, 1);
            crumbLog("webui chat 卡住提示 ai=%s idle=%.0fs reason=%s webui.chat",
                     daKeyOf(idx), idleEff443, reason);
        }
        /* 无进展 60s 定稿保留已生成;附件期待放宽到无进展 120s;
           桥心跳/出字在(idleEff 小)不杀,长回复不被总时长硬杀 */
        if (idleEff443 >= 60.0 && queuedLeft443 < 0 &&
            !(g_wuiChatAttExpect[idx] && (gen || bridgeGen443) &&
              idleEff443 < 120.0)) {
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
            crumbLog("webui chat 无进展定稿 ai=%s idle=%.0f hasPart=%d reason=%s webui.chat",
                     daKeyOf(idx), idleEff443, hasPart, reason);
            wuiChatParkPoll(idx);
            continue;
        }
        if (elapsed > 1800.0 && queuedLeft443 < 0) {
            /* 绝对上限 30 分钟防卡死:此前只按无进展判,还在出字/
               心跳的长回复不被总时长硬杀 */
            v0(vc, "hostStop");
            wuiEmitChatEx(idx, "error",
                          replyNew ? "等待超时，已保留生成内容，请重试"
                                   : "等待回复超时，请重试",
                          thinkNew ? think : "", searchNew ? search : "",
                          attNew ? attsNow : NULL, wuiChatReason(vc), 2);
            crumbLog("webui chat 绝对上限30分钟 ai=%s webui.chat", daKeyOf(idx));
            wuiChatParkPoll(idx);
            continue;
        }
    }
}
/* addPending:逐条认 name/region(条目 region 优先,其次批 region,
   都没有才 cn,不拿 cn 覆盖美/港/日等已给地区);按地区分组落批,
   逐条终态回 accepted/rejected 列表(超上限/重复/无效地区都明示,
   不假报全加入)。单次最多处理 PEND_BATCH_MAX(5000) 条,多批累积无总上限,超出进 rejected。 */
static int wuiRegionValid(const char *r, char *out, size_t cap) {
    if (!r || !r[0]) return 0;
    char low[8];
    size_t n = strlen(r);
    if (n >= sizeof(low)) return 0;
    for (size_t i = 0; i < n; i++) {
        char c = r[i];
        if (c >= 'A' && c <= 'Z') c += 32;
        low[i] = c;
    }
    low[n] = 0;
    for (int i = 0; i < 5; i++)
        if (!strcmp(low, kScanRegion[i])) {
            snprintf(out, cap, "%s", low);
            return 1;
        }
    if (!strcmp(low, "sys")) { snprintf(out, cap, "sys"); return 1; }
    return 0;
}
typedef struct {
    ScanItem it;
    char region[8];
    int verdict;   /* 0加入 1已入库 2已在未确认 3容量拒绝 4无效地区 5超单次上限 6无bid */
} WuiPendAddRow;
static void wuiAddPending(id_t body) {
    id_t ids = wuiGet(body, "ids");
    if (!ids) ids = wuiGet(body, "items");
    if (!ids) ids = wuiGet(body, "list");
    unsigned long totalUl = (ids && isKindOf(ids, "NSArray"))
                            ? countOf(ids) : 0;
    const char *singleKeys[3] = { "bundleId", "bid", "id" };
    const char *single = totalUl ? NULL : wuiGetStr(body, singleKeys, 3);
    if (!totalUl && !single) {
        wuiToast("没有要加入的 ID");
        wuiEval("window.__onNativeAddPending&&window.__onNativeAddPending("
                "{ok:false,added:0,total:0,accepted:[],rejected:[],"
                "error:\"没有要加入的 ID\"});");
        return;
    }
    int total = totalUl ? (int)totalUl : 1;
    int capRows = total < PEND_BATCH_MAX ? total : PEND_BATCH_MAX;
    WuiPendAddRow *rows = (WuiPendAddRow *)calloc(
        (size_t)(capRows > 0 ? capRows : 1), sizeof(WuiPendAddRow));
    if (!rows) { wuiToast("加入未确认失败:内存不足"); return; }
    char batchRegion[8] = "";
    const char *rk[1] = { "region" };
    const char *brs = wuiGetStr(body, rk, 1);
    int batchRegionOk = brs && wuiRegionValid(brs, batchRegion,
                                              sizeof(batchRegion));
    int m = 0;
    for (int i = 0; i < capRows; i++) {
        WuiPendAddRow *row = &rows[m];
        row->verdict = 6;
        const char *itemRegion = NULL;
        if (single) {
            copyUtf8Safe(row->it.bid, sizeof(row->it.bid), single);
            const char *nk[2] = { "name", "trackName" };
            const char *nm = wuiGetStr(body, nk, 2);
            copyUtf8Safe(row->it.name, sizeof(row->it.name),
                         nm ? nm : single);
            itemRegion = brs;
        } else {
            id_t e = atIndex(ids, (unsigned long)i);
            if (e && isKindOf(e, "NSString")) {
                copyUtf8Safe(row->it.bid, sizeof(row->it.bid), utf8(e));
                copyUtf8Safe(row->it.name, sizeof(row->it.name), utf8(e));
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
                itemRegion = wuiGetStr(e, rk, 1);
                if (bid) copyUtf8Safe(row->it.bid, sizeof(row->it.bid), bid);
                copyUtf8Safe(row->it.name, sizeof(row->it.name),
                             nm ? nm : (bid ? bid : ""));
                if (ar) copyUtf8Safe(row->it.artist,
                                     sizeof(row->it.artist), ar);
                if (ver) copyUtf8Safe(row->it.ver, sizeof(row->it.ver), ver);
                if (art) copyUtf8Safe(row->it.art, sizeof(row->it.art), art);
            }
        }
        if (!row->it.bid[0]) { m++; continue; }   /* verdict 6 无 bid */
        if (itemRegion && itemRegion[0]) {
            if (!wuiRegionValid(itemRegion, row->region,
                                sizeof(row->region))) {
                row->verdict = 4;   /* 给了地区但认不出:拒绝不默认 cn */
                snprintf(row->region, sizeof(row->region), "%s",
                         itemRegion);
                m++; continue;
            }
        } else if (batchRegionOk) {
            snprintf(row->region, sizeof(row->region), "%s", batchRegion);
        } else if (brs && brs[0]) {
            row->verdict = 4;       /* 批地区无效同样不默认 cn */
            snprintf(row->region, sizeof(row->region), "%s", brs);
            m++; continue;
        } else {
            snprintf(row->region, sizeof(row->region), "cn");
        }
        row->verdict = -1;          /* 待落批判定 */
        m++;
    }
    int added = 0, dupLib = 0, dupPend = 0, full = 0;
    /* 按地区分组落批(同地区保持原序),逐条 verdict 回填 */
    static const char *const kRegions[6] =
        { "cn", "us", "hk", "tw", "jp", "sys" };
    for (int g = 0; g < 6; g++) {
        ScanItem **ptrs = (ScanItem **)malloc(
            sizeof(ScanItem *) * (size_t)(m > 0 ? m : 1));
        int *rowIdx = (int *)malloc(sizeof(int) * (size_t)(m > 0 ? m : 1));
        if (!ptrs || !rowIdx) { free(ptrs); free(rowIdx); continue; }
        int gn = 0;
        for (int i = 0; i < m; i++)
            if (rows[i].verdict == -1 &&
                !strcmp(rows[i].region, kRegions[g])) {
                ptrs[gn] = &rows[i].it;
                rowIdx[gn++] = i;
            }
        if (gn > 0) {
            pendAddBatch512(ptrs, gn, kRegions[g],
                            &added, &dupLib, &dupPend, &full);
            for (int i = 0; i < gn; i++)
                rows[rowIdx[i]].verdict =
                    i < g_pendAddVerdictN ? g_pendAddVerdict[i] : 3;
        }
        free(ptrs); free(rowIdx);
    }
    int overLimit = total > capRows ? total - capRows : 0;
    int rejectedTotal = overLimit;
    for (int i = 0; i < m; i++) if (rows[i].verdict != 0) rejectedTotal++;
    crumbLog("webui addPending total=%d added=%d dupLib=%d dupPend=%d "
             "full=%d rejected=%d webui.pend",
             total, added, dupLib, dupPend, full, rejectedTotal);
    char msg[256];
    if (added > 0)
        snprintf(msg, sizeof(msg), "已加入未确认 %d 条%s%s",
                 added, dupLib + dupPend > 0 ? "(重复已跳过)" : "",
                 rejectedTotal > dupLib + dupPend ? "(部分未加入)" : "");
    else if (dupLib > 0) snprintf(msg, sizeof(msg), "已在 ID 库,未重复加入");
    else if (dupPend > 0) snprintf(msg, sizeof(msg), "已在未确认,未重复加入");
    else snprintf(msg, sizeof(msg), "没有可加入的 ID");
    wuiToast(msg);
    /* accepted/rejected 逐条列表(各上限 512 条回传,总数另报) */
    char *js = NULL; size_t len = 0, cap = 0;
    char head[420];
    snprintf(head, sizeof(head),
             "window.__onNativeAddPending&&window.__onNativeAddPending("
             "{ok:%s,partial:%s,total:%d,added:%d,dupLib:%d,dupPend:%d,"
             "full:%d,rejectedTotal:%d,pendN:%d,accepted:[",
             rejectedTotal == 0 ? "true" : "false",
             (added > 0 && rejectedTotal > 0) ? "true" : "false",
             total, added, dupLib, dupPend, full, rejectedTotal,
             g_pendN < 0 ? 0 : g_pendN);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    static const char *const kReason[7] = {
        "", "alreadyInLibrary", "alreadyPending", "capacityFull",
        "invalidRegion", "overLimit", "missingBid" };
    for (int pass = 0; ok && pass < 2; pass++) {
        if (pass == 1) ok = wuiBufAdd(&js, &len, &cap, "],rejected:[");
        int emitted = 0;
        for (int i = 0; ok && i < m && emitted < 512; i++) {
            int isAcc = rows[i].verdict == 0;
            if ((pass == 0) != isAcc) continue;
            char en[1300], eb[1100], er[64], item[2900];
            wuiJsonEscape(en, sizeof(en), rows[i].it.name);
            wuiJsonEscape(eb, sizeof(eb), rows[i].it.bid);
            wuiJsonEscape(er, sizeof(er), rows[i].region);
            if (isAcc)
                snprintf(item, sizeof(item),
                         "%s{\"bid\":\"%s\",\"name\":\"%s\","
                         "\"region\":\"%s\"}",
                         emitted ? "," : "", eb, en, er);
            else
                snprintf(item, sizeof(item),
                         "%s{\"bid\":\"%s\",\"name\":\"%s\","
                         "\"region\":\"%s\",\"reason\":\"%s\"}",
                         emitted ? "," : "", eb, en, er,
                         kReason[rows[i].verdict >= 0 &&
                                 rows[i].verdict < 7
                                 ? rows[i].verdict : 3]);
            ok = wuiBufAdd(&js, &len, &cap, item);
            if (ok) emitted++;
        }
        /* 超单次上限的条目只回计数+一条汇总,防超大列表刷爆注入 */
        if (ok && pass == 1 && overLimit > 0) {
            char item[200];
            snprintf(item, sizeof(item),
                     "%s{\"bid\":\"\",\"name\":\"\",\"region\":\"\","
                     "\"reason\":\"overLimit\",\"count\":%d}",
                     emitted ? "," : "", overLimit);
            ok = wuiBufAdd(&js, &len, &cap, item);
        }
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "]});");
    if (ok && js) wuiEval(js);
    free(js);
    free(rows);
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
#define WUI_ICON_WORKERS 4 /* perf444:8->4 路并发,冷启动少抢 CPU/内存带宽 */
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
        ceMemDiag("iconArt批次", (double)len / 1048576.0);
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
    /* 高频幂等请求:真入队才记,纯缓存命中重复请求采样 1/20,
       免冲掉环日志里的真错误(请求本身照常处理) */
    static int iconArtSkipN;
    if (queued > 0 || ++iconArtSkipN >= 20) {
        crumbLog("webui iconArt req=%lu uniq=%d queued=%d skip=%d webui.icon",
                 single ? 1UL : total, seen, queued, iconArtSkipN);
        iconArtSkipN = 0;
    }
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
/* ================= 自定义头像原生桥 =================
   真逻辑在 cloud/IDAvatarBridge.swift(云编译版);本地包无此类时回
   诚实错误回调。回调 JSON 由 Swift JSONSerialization 生成,
   此处只拼 window.__onNativeAvatar(<json>)。
   软件源/证书/签名安装已删除:wuiStart 启动时调
   purgeLegacySignData 清旧证书文件/签名缓存/钥匙串密码。 */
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
static id_t wuiAvatarBridgeCls(const char *sel) {
    id_t cls = K("IDAvatarBridge");
    return (cls && ceSafeSel(cls, sel)) ? cls : NULL;
}
static void wuiAvatarAction(const char *action) {
    const char *sel = !strcmp(action, "avatarPick")
        ? "avatarPickWithCompletion:"
        : !strcmp(action, "avatarClear")
        ? "avatarClearWithCompletion:"
        : "avatarGetWithCompletion:";
    id_t cls = wuiAvatarBridgeCls(sel);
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
static void wuiEmitPendingListBody(id_t body) {
    pendLoad();   /* g_batch -> g_pend* 现解析,不吃节流旧值 */
    int n = g_pendN;
    if (n < 0) n = 0;
    /* 分页:offset/limit(缺省 0/500,limit 上限 500),回 total/
       hasMore/nextOffset,网页循环拉全量,不再只给前 500 无提示 */
    const char *ok_[2] = { "offset", "start" };
    const char *lk[2] = { "limit", "pageSize" };
    int offset = body ? wuiGetInt(body, ok_, 2, 0, NULL) : 0;
    int limit = body ? wuiGetInt(body, lk, 2, 500, NULL) : 500;
    if (offset < 0) offset = 0;
    if (limit <= 0) limit = 500;
    if (limit > 500) limit = 500;
    if (offset > n) offset = n;
    int emitN = n - offset;
    if (emitN > limit) emitN = limit;
    char *js = NULL; size_t len = 0, cap = 0;
    char head[128];
    snprintf(head, sizeof(head),
             "window.__onNativePending&&window.__onNativePending("
             "{list:[");
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < emitN; i++) {
        int idx = offset + i;
        char en[1280], eb[1024], er[64], item[2600];
        wuiJsonEscape(en, sizeof(en), pendDisplayName(idx));
        wuiJsonEscape(eb, sizeof(eb), g_pendBid[idx]);
        wuiJsonEscape(er, sizeof(er), g_pendRegion[idx]);
        snprintf(item, sizeof(item),
                 "%s{\"name\":\"%s\",\"bid\":\"%s\",\"region\":\"%s\"}",
                 i ? "," : "", en, eb, er);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) {
        char tail[220];
        int next = offset + emitN;
        snprintf(tail, sizeof(tail),
                 "],total:%d,offset:%d,limit:%d,hasMore:%s,"
                 "nextOffset:%d});",
                 n, offset, limit, next < n ? "true" : "false", next);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    else wuiEval("window.__onNativePending&&window.__onNativePending({list:[],total:0,offset:0,limit:0,hasMore:false,nextOffset:0,error:\"列表生成失败\"});");
    free(js);
    crumbLog("webui pendingList n=%d offset=%d emit=%d webui.pend",
             n, offset, emitN);
}
static void wuiEmitPendingList(void) { wuiEmitPendingListBody(NULL); }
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
    for (int i = 0; i < g_pendCap; i++) g_pendSel[i] = 0;
    id_t items = wuiGet(body, "items");
    if (!items) items = wuiGet(body, "list");
    unsigned long total = (items && isKindOf(items, "NSArray"))
                        ? countOf(items) : 0;
    int matched = 0;
    int pn = g_pendN;
    if (pn < 0) pn = 0;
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
        wuiEval("window.__onNativePendingCommit&&"
                "window.__onNativePendingCommit({ok:false,partial:false,"
                "selected:0,added:0,failed:0,dup:0,rolledBack:0,"
                "failedList:[],error:\"选中的条目已不在未确认里\"});");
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
    onCommitDb(NULL, NULL, NULL);   /* 同步入库,跑完才回终态 */
    {
        /* 终态:成功/部分成功/失败+失败列表(kind1已存在/kind2真失败,
           真失败已回滚回未确认 rolledBack 条),不提前报成功 */
        pendLoad();
        char *js = NULL; size_t len = 0, cap = 0;
        int added = g_commitLastValid ? g_commitLastAdded : 0;
        int fail = g_commitLastValid ? g_commitLastFail : matched;
        int dup = g_commitLastValid ? g_commitLastDup : 0;
        char head[420];
        snprintf(head, sizeof(head),
                 "window.__onNativePendingCommit&&"
                 "window.__onNativePendingCommit({ok:%s,partial:%s,"
                 "selected:%d,added:%d,failed:%d,dup:%d,rolledBack:%d,"
                 "pendN:%d,failedList:[",
                 (g_commitLastValid && fail == 0) ? "true" : "false",   /* dup不算失败 */
                 (added > 0 && fail > 0) ? "true" : "false",
                 matched, added, fail, dup,
                 g_commitLastValid ? g_commitLastRolledBack : 0,
                 g_pendN < 0 ? 0 : g_pendN);
        int ok = wuiBufAdd(&js, &len, &cap, head);
        int emitted = 0;
        for (int i = 0; ok && g_commitLastValid && i < g_failN &&
             i < g_failN; i++) {
            char nm[160], bid[160], reg[8];
            bidFromRow(g_failRow[i], strlen(g_failRow[i]), bid, sizeof(bid));
            nameOfRow(g_failRow[i], strlen(g_failRow[i]), nm, sizeof(nm));
            regionFromRow(g_failRow[i], strlen(g_failRow[i]), reg, sizeof(reg));
            char en[1000], eb[1000], er[64], item[2400];
            wuiJsonEscape(en, sizeof(en), nm);
            wuiJsonEscape(eb, sizeof(eb), bid);
            wuiJsonEscape(er, sizeof(er), reg);
            snprintf(item, sizeof(item),
                     "%s{\"name\":\"%s\",\"bid\":\"%s\","
                     "\"region\":\"%s\",\"reason\":\"%s\"}",
                     emitted ? "," : "", en, eb, er,
                     g_failKind[i] == 1 ? "alreadyInLibrary"
                     : g_failKind[i] == 3 ? "invalidBid"
                     : g_failKind[i] == 4 ? "overflow"
                     : g_failKind[i] == 5 ? "parseFailed" : "writeFailed");
            ok = wuiBufAdd(&js, &len, &cap, item);
            if (ok) emitted++;
        }
        if (ok) ok = wuiBufAdd(&js, &len, &cap,
            g_commitLastValid ? "],error:\"\"});"
                              : "],error:\"入库没跑完,未确认未改动\"});");
        if (ok && js) wuiEval(js);
        free(js);
        crumbLog("webui pendingCommit 终态 added=%d fail=%d dup=%d rolled=%d webui.pend",
                 added, fail, dup, g_commitLastRolledBack);
    }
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
        wuiEval("window.__onNativePendingDelete&&"
                "window.__onNativePendingDelete({stage:\"failed\","
                "ok:false,matched:0,deleted:0,"
                "error:\"选中的条目已不在未确认里\"});");
        wuiEmitPendingAndStats();
        return;
    }
    /* batchShowDeleteConfirm(0,n)(11):确认弹窗挂 topMostView,
       先清通用宿主态保它盖网页;真删在 onBatchDelConfirm 用未勾
       选行重建 g_batch。完成无回调:tick 监视 g_batchMask 关掉
       即刷新,另延迟 1.5s/4s 补发兜底(幂等)。 */
    wuiPrepNativePanel("pendingDelete");
    crumbLog("webui pendingDelete matched=%d 弹确认 webui.pend", matched);
    pendLoad();
    g_wuiPendDelBefore = g_pendN < 0 ? 0 : g_pendN;
    g_wuiPendDelMatched = matched;
    batchShowDeleteConfirm(0, matched);
    g_wuiPendWatch = 1;
    g_wuiPendMaskSeen = g_batchMask ? 1 : 0;
    {
        char js[240];
        snprintf(js, sizeof(js),
                 "window.__onNativePendingDelete&&"
                 "window.__onNativePendingDelete({stage:\"started\","
                 "ok:false,matched:%d,deleted:0,pendN:%d});",
                 matched, g_wuiPendDelBefore);
        wuiEval(js);
    }
    wuiPendRefreshLater(1.5);
    wuiPendRefreshLater(4.0);
}
static void wuiClearPending(void) {
    /* 真清未确认:清内存组 + 同步删落盘存档(pendPersist),
       重启不复活。不动 ID 库/保存清单(那是 resetDb 的事)。 */
    pendLoad();
    int before = g_pendN > 0 ? g_pendN : g_pendingCount;
    g_pendingCount = 0;
    g_pendingLen = 0;
    if (g_batch) g_batch[0] = 0;
    g_pendingIsNew = 0;
    g_pendingHuman[0] = 0;
    g_remainLen = 0; g_remainN = 0; if (g_remainBuf) g_remainBuf[0] = 0;
    if (g_pendRow) memset(g_pendRow, 0, (size_t)g_pendCap * sizeof(*g_pendRow));
    if (g_pendSel) memset(g_pendSel, 0, (size_t)g_pendCap * sizeof(*g_pendSel));
    if (g_pendBid) memset(g_pendBid, 0, (size_t)g_pendCap * sizeof(*g_pendBid));
    if (g_pendDup) memset(g_pendDup, 0, (size_t)g_pendCap * sizeof(*g_pendDup));
    g_pendN = 0;
    pendSelReset();
    pendPersist();       /* 清空同步落盘,防重启恢复出已清结果 */
    rebuildHomeList();   /* 原生列表/计数同步,防回原生残留 */
    crumbLog("webui clearPending before=%d webui.pend", before);
    char msg[128];
    if (before > 0)
        snprintf(msg, sizeof(msg), "已清空未确认 %d 条", before);
    else
        snprintf(msg, sizeof(msg), "未确认本来就是空的");
    wuiToast(msg);
    {
        char js[220];
        snprintf(js, sizeof(js),
                 "window.__onNativeClearPending&&"
                 "window.__onNativeClearPending({ok:true,cleared:%d,"
                 "pendN:0});", before > 0 ? before : 0);
        wuiEval(js);
    }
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
    /* 审计补缺:分页拉全量 limit(缺省60,上限500),网页按
       offset=nextOffset 循环至 hasMore=false */
    const char *lk[2] = { "limit", "pageSize" };
    int pageSize = wuiGetInt(body, lk, 2, 60, NULL);
    if (pageSize <= 0) pageSize = 60;
    if (pageSize > 500) pageSize = 500;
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
    if (pageN > pageSize) pageN = pageSize;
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
    if (ok) {
        int nextOff = offset + pageN;
        char tail[220];
        snprintf(tail, sizeof(tail),
                 "],limit:%d,hasMore:%s,nextOffset:%d,"
                 "truncated:%s,iconLimit:%d});",
                 pageSize, nextOff < total ? "true" : "false",
                 nextOff, total > MAX_ICONS ? "true" : "false",
                 MAX_ICONS);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    else wuiToast("图标预览没能生成,稍后再试");
    free(js);
    for (int i = 0; i < total; i++) free(files[i]);
    free(files);
    crumbLog("webui packPreview pack=%s total=%d offset=%d page=%d webui.pack",
             g_packName[idx], total, offset, pageN);
}
static void wuiEmitBind(const char *bid, const char *pack,
                        const char *file, int ok, int partial,
                        const char *err) {
    char eb[1100], ep[1000], ef[1400], ee[900], js[4800];
    wuiJsonEscape(eb, sizeof(eb), bid ? bid : "");
    wuiJsonEscape(ep, sizeof(ep), pack ? pack : "");
    wuiJsonEscape(ef, sizeof(ef), file ? file : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    snprintf(js, sizeof(js),
             "window.__onNativeBind&&window.__onNativeBind("
             "{ok:%s,partial:%s,bid:\"%s\",pack:\"%s\",file:\"%s\","
             "error:\"%s\"});",
             ok ? "true" : "false", partial ? "true" : "false",
             eb, ep, ef, ee);
    wuiEval(js);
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
        wuiEmitBind(bid, pack, file, 0, 0, "绑定参数不全,没有绑定");
        return;
    }
    if (strchr(file, '/') || strstr(file, "..")) {
        crumbLog("webui bindIcon file 路径非法 %s webui.pack", file);
        wuiToast("图标文件名不对,没有绑定");
        wuiEmitBind(bid, pack, file, 0, 0, "图标文件名不对,没有绑定");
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
        wuiEmitBind(bidCopy, packCopy, fileCopy, 0, 0,
                    "没有可用的图标包,没有绑定");
        wuiRefreshPacksStats(1);
        return;
    }
    char full[MAX_PATH + 240];
    snprintf(full, sizeof(full), "%s/%s", g_packPath[idx], fileCopy);
    if (access(full, F_OK) != 0 || !isImgName(fileCopy)) {
        crumbLog("webui bindIcon 文件不在包内 pack=%s file=%s webui.pack",
                 g_packName[idx], fileCopy);
        wuiToast("这张图标已不在包里,没有绑定");
        wuiEmitBind(bidCopy, g_packName[idx], fileCopy, 0, 0,
                    "这张图标已不在包里,没有绑定");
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
        wuiEmitBind(bidCopy, g_packName[idx], fileCopy, 1, 0, "");
    } else if (rc == -2) {
        /* 旧绑定清理失败已回滚:回失败+partial,不报绑定成功 */
        wuiToast("绑定失败:旧绑定清理没干净,已回滚,稍后再试");
        wuiEmitBind(bidCopy, g_packName[idx], fileCopy, 0, 1,
                    "旧绑定清理失败,已回滚,没有绑定");
    } else {
        wuiToast("绑定失败,这张图读不出来,换一张试试");
        wuiEmitBind(bidCopy, g_packName[idx], fileCopy, 0, 0,
                    "绑定失败,这张图读不出来,换一张试试");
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
        {
            char ep[900], js[1400];
            wuiJsonEscape(ep, sizeof(ep), nameCopy);
            snprintf(js, sizeof(js),
                     "window.__onNativePackSetCurrent&&"
                     "window.__onNativePackSetCurrent({ok:false,"
                     "pack:\"%s\",error:\"这个图标包已不在\"});", ep);
            wuiEval(js);
        }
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
    {
        char ep[900], js[1400];
        wuiJsonEscape(ep, sizeof(ep),
                      idx >= 0 ? g_packName[idx] : nameCopy);
        snprintf(js, sizeof(js),
                 "window.__onNativePackSetCurrent&&"
                 "window.__onNativePackSetCurrent({ok:%s,"
                 "pack:\"%s\",error:\"%s\"});",
                 idx >= 0 ? "true" : "false", ep,
                 idx >= 0 ? "" : "切换后包没扫到,列表已刷新");
        wuiEval(js);
    }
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
static void wuiEmitToggleVals(int idx, int thinking, int web,
                              const char *name, int requested,
                              int ok, const char *err) {
    int work447 = 0;
    { id_t vc447 = (idx >= 0 && idx < 7) ? g_daVC[idx] : NULL;
      work447 = vc447 && mBool0(vc447, "hostWorkOn") ? 1 : 0; }
    char en[128], ee[700], js[1300];
    wuiJsonEscape(en, sizeof(en), name ? name : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    /* ok=false 时网页按 thinking/webSearch 真值回滚开关,不假生效 */
    snprintf(js, sizeof(js),
             "window.__onNativeToggle&&window.__onNativeToggle("
             "{ai:%d,thinking:%s,web:%s,webSearch:%s,work:%s,name:\"%s\","
             "requested:%s,ok:%s,error:\"%s\"});",
             idx, thinking ? "true" : "false",
             web ? "true" : "false", web ? "true" : "false",
             work447 ? "true" : "false",
             en, requested ? "true" : "false",
             ok ? "true" : "false", ee);
    wuiEval(js);
}
static void wuiEmitToggleEx(int idx, id_t vc, const char *name,
                            int requested, int ok, const char *err) {
    int thinking = vc && mBool0(vc, "hostThinkingOn") ? 1 : 0;
    int web = vc && mBool0(vc, "hostWebOn") ? 1 : 0;
    wuiEmitToggleVals(idx, thinking, web, name, requested, ok, err);
}
/* 开关 pending:下发 hostSetToggle 前登记(idx/name/requested),
   不再按乐观本地态立即 emit ok 假成功;桥验证终态经 VC
   didChangeToggle -> daHostToggleResult 回来才 emit 终态。
   网页侧已有「正在切换」+5s 超时回滚兜底桥无回复;pending
   15s 过期作废,防迟到的自发 toggleState 误配旧请求。 */
static struct {
    int valid, idx, requested;
    char name[16];
    double at;
} g_wuiTogglePend[21];   /* 7 AI x thinking/webSearch/work */
void daHostTogglePending443(int aiIdx, const char *name, int requested) {
    if (aiIdx < 0 || aiIdx >= 7 || !name) return;
    if (strcmp(name, "thinking") && strcmp(name, "webSearch") &&
        strcmp(name, "work")) return;
    int slot = -1;
    for (int i = 0; i < 21; i++) {
        if (g_wuiTogglePend[i].valid &&
            g_wuiTogglePend[i].idx == aiIdx &&
            !strcmp(g_wuiTogglePend[i].name, name)) { slot = i; break; }
        if (slot < 0 && !g_wuiTogglePend[i].valid) slot = i;
    }
    if (slot < 0) slot = 0;
    g_wuiTogglePend[slot].valid = 1;
    g_wuiTogglePend[slot].idx = aiIdx;
    g_wuiTogglePend[slot].requested = requested ? 1 : 0;
    snprintf(g_wuiTogglePend[slot].name,
             sizeof(g_wuiTogglePend[slot].name), "%s", name);
    g_wuiTogglePend[slot].at = caNow();
}
/* VC 终态入口(DAHost.h):on 为回滚落定后的真值。匹配 pending
   才按请求判 ok(found 且真值==requested);无 pending 的桥自发
   toggleState(页面加载同步)emit 普通状态同步,网页开关与页面
   一致。name 对应开关真值以入参 on 为准,不读可能未落定的
   乐观本地态;另一开关读 VC 当前态。 */
void daHostToggleResult(int aiIdx, const char *name, int on, int found) {
    if (aiIdx < 0 || aiIdx >= 7 || !name) return;
    int isThink = !strcmp(name, "thinking");
    if (!isThink && strcmp(name, "webSearch") && strcmp(name, "work"))
        return;
    int trueOn = on ? 1 : 0;
    int requested = trueOn, ok = 1;
    const char *err = "";
    double nowT = caNow();
    for (int i = 0; i < 21; i++) {
        if (!g_wuiTogglePend[i].valid ||
            g_wuiTogglePend[i].idx != aiIdx ||
            strcmp(g_wuiTogglePend[i].name, name)) continue;
        if (nowT - g_wuiTogglePend[i].at <= 15.0) {
            requested = g_wuiTogglePend[i].requested;
            ok = found && trueOn == requested;
            err = ok ? "" : (found ? "开关没生效,已回滚"
                                   : "开关没找到,已回滚");
        }
        g_wuiTogglePend[i].valid = 0;
        break;
    }
    id_t vc = g_daVC[aiIdx];
    int isWork460 = !strcmp(name, "work");
    int thinking = isThink ? trueOn
                   : (vc && mBool0(vc, "hostThinkingOn") ? 1 : 0);
    int web = (!isThink && !isWork460) ? trueOn
              : (vc && mBool0(vc, "hostWebOn") ? 1 : 0);
    crumbLog("webui chatToggle 终态 ai=%s %s=%d found=%d req=%d ok=%d webui.chat",
             daKeyOf(aiIdx), name, trueOn, found ? 1 : 0, requested, ok);
    wuiEmitToggleVals(aiIdx, thinking, web, name, requested, ok, err);
}
static void wuiEmitToggle(int idx, id_t vc) {
    wuiEmitToggleEx(idx, vc, "", 0, 1, "");
}
static void wuiChatToggle(id_t body, int setIt) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);
    if (!vc) {
        wuiToast("AI 核心没起来");
        wuiEmitToggleEx(idx, NULL, "", 0, 0, "AI 核心没起来,开关未改动");
        return;
    }
    if (setIt) {
        const char *nk[2] = { "name", "toggle" };
        const char *name = wuiGetStr(body, nk, 2);
        const char *ok3[2] = { "on", "value" };
        int on = wuiGetBool(body, ok3, 2, -1);
        const char *mapped = NULL;
        if (name && !strcmp(name, "thinking")) mapped = "thinking";
        else if (name && (!strcmp(name, "webSearch") ||
                          !strcmp(name, "web"))) mapped = "webSearch";
        else if (name && !strcmp(name, "work")) mapped = "work";
        if (!mapped || on < 0) {
            crumbLog("webui chatToggle 参数不对 name=%s on=%d webui.chat",
                     name ? name : "-", on);
            wuiUnavailable("chatToggle.name");
            wuiEmitToggleEx(idx, vc, name ? name : "", on > 0, 0,
                            "开关参数不对,未改动");
            return;
        }
        /* 须登录家已确认未登录:不改本地态假报成功。匿名家
           游客可聊,开关照常下发,网页拒了桥 found=false 明示。 */
        if (idx <= 2 && ceSafeSel(vc, "loggedInKnown") &&
            mBool0(vc, "loggedInKnown") &&
            ceSafeSel(vc, "loggedIn") && !mBool0(vc, "loggedIn")) {
            wuiToast("这个 AI 还没登录,开关没改动");
            wuiEmitToggleEx(idx, vc, mapped, on, 0,
                            "还没登录,开关未改动");
            return;
        }
        /* 先登记 pending 再下发:桥验证终态回来才 emit ok/失败,
           不按乐观本地态立即报成功(网页显「正在切换」,5s 无
           终态自行超时回滚)。dualchat hostSetToggle:on: 只认
           thinking/webSearch */
        daHostTogglePending443(idx, mapped, on);
        ((void (*)(id_t, SEL_T, id_t, signed char))objc_msgSend)(
            vc, S("hostSetToggle:on:"), ns(mapped), (signed char)on);
        daToggleCapsulesRefresh();   /* 原生快捷栏开关胶囊同步 */
        crumbLog("webui chatToggle ai=%s %s=%d 已下发等桥终态 webui.chat",
                 daKeyOf(idx), mapped, on);
        return;
    }
    /* 进 Chat/切 AI 查开关:先按落盘恢复值显示,再触发桥回读
       校准(diagnostic->toggleState->终态链更新落盘+回网页,
       以桥真值为准);本 AI 有开关 pending 时不触发,防回读
       旧值误判正在切换的终态(终态链口径不变) */
    wuiEmitToggle(idx, vc);
    int togglePend443 = 0;
    for (int i443 = 0; i443 < 21; i443++)
        if (g_wuiTogglePend[i443].valid &&
            g_wuiTogglePend[i443].idx == idx &&
            caNow() - g_wuiTogglePend[i443].at <= 15.0)
            togglePend443 = 1;
    if (!togglePend443 && ceSafeSel(vc, "hostRefreshToggle443"))
        v0(vc, "hostRefreshToggle443");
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
        /* 当前态未知:提供上次已知+确认时刻供网页显「上次已知
           (时间)」,known/loggedIn 仍如实 false,不假报当前态。
           来源优先桥落盘 daLogin443_<provider>(VC 出口),未建
           VC 直读同键;再兜底 ceAiLoggedIn282(+_at)。 */
        long lastKnown = -1; double lastKnownAt = 0;
        if (!known) {
            if (vc && ceSafeSel(vc, "hostLastKnownLogin443")) {
                lastKnown = (long)mLL(vc, "hostLastKnownLogin443");
                if (ceSafeSel(vc, "hostLastKnownLoginAt443"))
                    lastKnownAt = mDouble(vc, "hostLastKnownLoginAt443");
            }
            if (lastKnown != 0 && lastKnown != 1) {
                id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
                char k443[64];
                snprintf(k443, sizeof(k443), "daLogin443_%s", daKeyOf(i));
                id_t v = ud ? m1(ud, "objectForKey:", ns(k443)) : NULL;
                if (v && isKindOf(v, "NSNumber")) {
                    long lv = (long)mLL(v, "integerValue");
                    if (lv == 0 || lv == 1) {
                        lastKnown = lv;
                        char ka443[72];
                        snprintf(ka443, sizeof(ka443), "%s_at", k443);
                        id_t tv = m1(ud, "objectForKey:", ns(ka443));
                        if (tv && isKindOf(tv, "NSNumber"))
                            lastKnownAt = mDouble(tv, "doubleValue");
                    }
                }
            }
            if (lastKnown != 0 && lastKnown != 1) {
                id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
                char k282[48];
                snprintf(k282, sizeof(k282), "ceAiLoggedIn282_%d", i);
                long v282 = ud && respondsTo(ud, "integerForKey:")
                    ? (long)((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
                          ud, S("integerForKey:"), ns(k282)) : 0;
                if (v282 == 1 || v282 == 2) {
                    lastKnown = v282 == 2 ? 1 : 0;
                    char ka282[56];
                    snprintf(ka282, sizeof(ka282),
                             "ceAiLoggedIn282_%d_at", i);
                    id_t tv = ud ? m1(ud, "objectForKey:", ns(ka282))
                                 : NULL;
                    if (tv && isKindOf(tv, "NSNumber"))
                        lastKnownAt = mDouble(tv, "doubleValue");
                }
            }
        }
        char item[320];
        snprintf(item, sizeof(item),
                 "%s{\"idx\":%d,\"known\":%s,\"loggedIn\":%s,\"unread\":%d,"
                 "\"lastKnown\":%ld,\"lastKnownLoggedIn\":%s,"
                 "\"lastKnownAt\":%.0f}",
                 i ? "," : "", i, known ? "true" : "false",
                 logged ? "true" : "false",
                 g_aiUnread[i] < 0 ? 0 : g_aiUnread[i],
                 lastKnown, lastKnown == 1 ? "true" : "false",
                 lastKnownAt);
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

/* ===== 套壳网页(抖音/音乐网页版)原生代理:导航拦截/JS 弹窗/文件选择 =====
   抖音(汽水已并入新抖音单 WebView 层,不再走旧音乐套壳)
   主框架只放行抖音及必要登录域名,
   外链/App 跳转 scheme 一律拦截+提示,不带出 App;子框架放行
   http/https(登录/验证码 iframe 需要),其顶层跳转仍走主框架拦截。
   其他音乐网页版放行 http/https(官方+登录跳转域名多),只拦
   非 http/https scheme。JS alert/confirm/prompt 原生弹窗呈现,
   文件选择走系统文档选择器 asCopy 回调,不再无反应。 */
static int wuiHostSuffix(const char *host, const char *suffix) {
    if (!host || !suffix) return 0;
    size_t hl = strlen(host), sl = strlen(suffix);
    if (hl < sl) return 0;
    if (strcasecmp(host + hl - sl, suffix)) return 0;
    return hl == sl || host[hl - sl - 1] == '.';
}
static int wuiDouyinHostAllowed(const char *host) {
    static const char *const kAllow[] = {
        "douyin.com", "iesdouyin.com", "amemv.com", "snssdk.com",
        "bytedance.com", "byteimg.com", "douyinpic.com",
        "douyinstatic.com", "toutiao.com", "geetest.com", NULL };
    if (!host || !host[0]) return 0;
    for (int i = 0; kAllow[i]; i++)
        if (wuiHostSuffix(host, kAllow[i])) return 1;
    return 0;
}
static int wuiWebIsDouyinShell(id_t web) {
    /* 汽水已并入抖音层,旧音乐套壳不再承载抖音页 */
    return web && web == g_wuiDyWeb;
}
static id_t wuiTopPresenter(void) {
    id_t window = ceKeyWindow();
    id_t vc = window ? m0(window, "rootViewController") : NULL;
    int guard = 0;
    while (vc && respondsTo(vc, "presentedViewController") &&
           m0(vc, "presentedViewController") && guard++ < 8)
        vc = m0(vc, "presentedViewController");
    return vc;
}
static int wuiPresenterBusy(id_t vc) {
    if (!vc) return 1;
    id_t cls = K("UIAlertController");
    if (cls && isKindOf(vc, "UIAlertController")) return 1;
    if (respondsTo(vc, "isBeingPresented") &&
        mBool0(vc, "isBeingPresented")) return 1;
    return 0;
}
/* JS alert:webView:runJavaScriptAlertPanelWithMessage:initiatedByFrame:completionHandler: */
static void wuiOnJSAlert(id_t self, SEL_T cmd, id_t web, id_t msg,
                         id_t frame, void *done) {
    (void)self; (void)cmd; (void)web; (void)frame;
    void (^cb)(void) = (void (^)(void))_Block_copy(done);
    id_t host = wuiTopPresenter();
    id_t cls = K("UIAlertController");
    id_t actCls = K("UIAlertAction");
    if (!cls || !actCls || wuiPresenterBusy(host)) {
        if (cb) cb();
        return;
    }
    id_t alert = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
        cls, S("alertControllerWithTitle:message:preferredStyle:"),
        ns("提示"), msg ? msg : ns(""), 1L);
    void (^handler)(id_t) = ^(id_t action) { (void)action; if (cb) cb(); };
    id_t ok = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("好"), 0L, _Block_copy(handler));
    if (alert && ok) {
        v1(alert, "addAction:", ok);
        vPresent(host, "presentViewController:animated:completion:",
                 alert, 1);
    } else if (cb) cb();
}
static void wuiOnJSConfirm(id_t self, SEL_T cmd, id_t web, id_t msg,
                           id_t frame, void *done) {
    (void)self; (void)cmd; (void)web; (void)frame;
    void (^cb)(signed char) =
        (void (^)(signed char))_Block_copy(done);
    id_t host = wuiTopPresenter();
    id_t cls = K("UIAlertController");
    id_t actCls = K("UIAlertAction");
    if (!cls || !actCls || wuiPresenterBusy(host)) {
        if (cb) cb(0);
        return;
    }
    id_t alert = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
        cls, S("alertControllerWithTitle:message:preferredStyle:"),
        ns("确认"), msg ? msg : ns(""), 1L);
    void (^yesH)(id_t) = ^(id_t a) { (void)a; if (cb) cb(1); };
    void (^noH)(id_t) = ^(id_t a) { (void)a; if (cb) cb(0); };
    id_t yes = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("确定"), 0L, _Block_copy(yesH));
    id_t no = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("取消"), 1L, _Block_copy(noH));
    if (alert && yes && no) {
        v1(alert, "addAction:", no);
        v1(alert, "addAction:", yes);
        vPresent(host, "presentViewController:animated:completion:",
                 alert, 1);
    } else if (cb) cb(0);
}
static void wuiOnJSPrompt(id_t self, SEL_T cmd, id_t web, id_t msg,
                          id_t defText, id_t frame, void *done) {
    (void)self; (void)cmd; (void)web; (void)frame;
    void (^cb)(id_t) = (void (^)(id_t))_Block_copy(done);
    id_t host = wuiTopPresenter();
    id_t cls = K("UIAlertController");
    id_t actCls = K("UIAlertAction");
    if (!cls || !actCls || wuiPresenterBusy(host)) {
        if (cb) cb(NULL);
        return;
    }
    id_t alert = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
        cls, S("alertControllerWithTitle:message:preferredStyle:"),
        ns("输入"), msg ? msg : ns(""), 1L);
    if (alert && respondsTo(alert, "addTextFieldWithConfigurationHandler:")) {
        id_t defCopy = defText;
        void (^cfg)(id_t) = ^(id_t tf) {
            if (defCopy && respondsTo(tf, "setText:"))
                v1(tf, "setText:", defCopy);
        };
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            alert, S("addTextFieldWithConfigurationHandler:"),
            _Block_copy(cfg));
    }
    void (^yesH)(id_t) = ^(id_t a) {
        (void)a;
        id_t text = NULL;
        id_t fields = alert && respondsTo(alert, "textFields")
                      ? m0(alert, "textFields") : NULL;
        if (fields && countOf(fields) > 0) {
            id_t tf = atIndex(fields, 0);
            if (tf && respondsTo(tf, "text")) text = m0(tf, "text");
        }
        if (cb) cb(text ? text : ns(""));
    };
    void (^noH)(id_t) = ^(id_t a) { (void)a; if (cb) cb(NULL); };
    id_t yes = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("确定"), 0L, _Block_copy(yesH));
    id_t no = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("取消"), 1L, _Block_copy(noH));
    if (alert && yes && no) {
        v1(alert, "addAction:", no);
        v1(alert, "addAction:", yes);
        vPresent(host, "presentViewController:animated:completion:",
                 alert, 1);
    } else if (cb) cb(NULL);
}
/* 文件选择/上传:webView:runOpenPanelWithParameters:initiatedByFrame:completionHandler:
   系统文档选择器 asCopy(副本进沙盒,网页可读),选完/取消都回调,
   与音乐导入共用 documentPicker delegate,靠 picker 身份区分。 */
static id_t g_wuiPanelPicker;
static void *g_wuiPanelDone;
static void wuiOnOpenPanel(id_t self, SEL_T cmd, id_t web, id_t params,
                           id_t frame, void *done) {
    (void)self; (void)cmd; (void)web; (void)frame;
    void (^cb)(id_t) = (void (^)(id_t))_Block_copy(done);
    if (g_wuiPanelPicker) {   /* 已有选择器在场,不叠弹 */
        if (cb) cb(NULL);
        return;
    }
    int multi = params && respondsTo(params, "allowsMultipleSelection")
                ? mBool0(params, "allowsMultipleSelection") : 0;
    const char *typeIds[16];
    int nTypes = 0;
    id_t types = params && respondsTo(params, "allowedContentTypes")
                 ? m0(params, "allowedContentTypes") : NULL;
    unsigned long tn = types ? countOf(types) : 0;
    for (unsigned long i = 0; i < tn && nTypes < 16; i++) {
        id_t t = atIndex(types, i);
        const char *tid = t && respondsTo(t, "identifier")
                          ? utf8(m0(t, "identifier")) : NULL;
        if (tid && tid[0]) typeIds[nTypes++] = tid;
    }
    if (nTypes == 0) {
        typeIds[0] = "public.item";
        typeIds[1] = "public.data";
        nTypes = 2;
    }
    id_t picker = ceDocPickerEx(typeIds, nTypes, 1);
    id_t host = wuiTopPresenter();
    if (!picker || !host || wuiPresenterBusy(host)) {
        if (picker) v0(picker, "release");
        wuiToast("文件选择器打不开");
        if (cb) cb(NULL);
        return;
    }
    g_wuiPanelPicker = picker;
    g_wuiPanelDone = (void *)cb;
    v1(picker, "setDelegate:", g_wuiBridge);
    vBool(picker, "setAllowsMultipleSelection:", multi);
    wuiPrepNativePanel("openPanel");
    vPresent(host, "presentViewController:animated:completion:",
             picker, 1);
    crumbLog("webui openPanel 文件选择 multi=%d types=%d webui.panel",
             multi, nTypes);
}
static void wuiOnDocPickerCancel(id_t self, SEL_T cmd, id_t picker) {
    (void)self; (void)cmd;
    if (picker && picker == g_wuiPanelPicker) {
        void (^cb)(id_t) = (void (^)(id_t))g_wuiPanelDone;
        g_wuiPanelPicker = NULL;
        g_wuiPanelDone = NULL;
        v0(picker, "release");
        if (cb) cb(NULL);   /* 取消也回调,网页不挂死 */
    }
}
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
static void wuiMusicWebApplyUA(id_t web,const char *key,int desktop){
    (void)key;   /* 汽水已并入抖音层,此处无 qishui 特例 */
    if(!web||!respondsTo(web,"setCustomUserAgent:"))return;
    v1(web,"setCustomUserAgent:",ns(desktop?
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
      "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 "
      "Safari/605.1.15":
      "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
      "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 "
      "Mobile/15E148 Safari/604.1"));
}
/* 抖音段在后:汽水并入新抖音单 WebView 用前向声明(mode 用 int,
   0=DY_MODE_FEED 推荐流,2=DY_MODE_PAGE 整页) */
static void wuiDouyin(id_t body);
static void wuiDouyinLoad(const char *url, int mode, const char *title);
static void wuiMusicWeb(id_t body){
    const char *kk[1]={"key"}; const char *key=wuiGetStr(body,kk,1);
    const char *qk[1]={"query"}; const char *query=wuiGetStr(body,qk,1);
    const char *url=NULL,*title=NULL; int desktop=0;
    char urlBuf[1024];
    /* 汽水并入新抖音层(注入/铬件齐全),不再走旧音乐套壳开
       douyin.com:先真关旧音乐套壳防双音频;有 query 直达抖音
       音乐搜索整页,无 query 推荐流(标题用「推荐」,不覆盖
       整页标题逻辑)。新建抖音层时 wuiDouyin 已 load 推荐流,
       无 query 不重复 load。 */
    if(key&&!strcmp(key,"qishui")){
        if(!g_rootView){wuiToast("界面还没就绪,稍后再试");return;}
        if(g_wuiMusicWebBox){
            if(g_wuiMusicWeb&&respondsTo(g_wuiMusicWeb,
                "pauseAllMediaPlaybackWithCompletionHandler:"))
                ((void(*)(id_t,SEL_T,void*))objc_msgSend)(
                    g_wuiMusicWeb,
                    S("pauseAllMediaPlaybackWithCompletionHandler:"),
                    NULL);
            wuiMusicWebClose();
        }
        int dyExisted=(g_wuiDyBox&&g_wuiDyWeb)?1:0;
        wuiDouyin(NULL);   /* 建层/复用显示,新建即 load 推荐流 */
        if(query&&query[0]){
            id_t cs=m1(K("NSCharacterSet"),
                "characterSetWithCharactersInString:",
                ns("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
                   "0123456789-._~"));
            id_t enc=cs?m1(ns(query),
                "stringByAddingPercentEncodingWithAllowedCharacters:",
                cs):NULL;
            const char *e=utf8(enc);
            if(e&&e[0]){
                snprintf(urlBuf,sizeof(urlBuf),
                    "https://www.douyin.com/search/%s?type=music",e);
                wuiDouyinLoad(urlBuf,2,"汽水音乐");
            }else if(dyExisted)
                wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                              0,"推荐");
        }else if(dyExisted)
            wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                          0,"推荐");
        crumbLog("webui musicWeb qishui 并入抖音层 query=%d webui.musicweb",
                 (query&&query[0])?1:0);
        return;
    }
    /* build408 逐个适配:有移动版且能登录的保留移动版;
       QQ 移动版无登录按钮->桌面版;波点官方页以桌面版打开 */
    if(key&&!strcmp(key,"qq")){url="https://y.qq.com/";
        title="QQ音乐 · 右上角登录";desktop=1;}
    else if(key&&!strcmp(key,"netease")){url="https://music.163.com/";
        title="网易云音乐 网页版";}
    else if(key&&!strcmp(key,"kugou")){url="https://www.kugou.com/";
        title="酷狗音乐 网页版";}
    /* build411 波点官网只是下载页、无网页登录播放(已核实):
       波点->同属酷我的酷我网页版(右上角登录,手机号/QQ/微信/扫码);
       汽水已并入抖音层,见上方早分支,不进旧套壳 */
    else if(key&&!strcmp(key,"bodian")){url="https://www.kuwo.cn/";
        title="波点·酷我网页版 · 右上角登录";desktop=1;}
    /* YouTube 只是网页平台入口(官方网页版内嵌),不在原生
       播放引擎内,不假装原生支持 */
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
        /* 复用也按当前 key 重设 UA:桌面/移动版平台互切不串 UA */
        wuiMusicWebApplyUA(g_wuiMusicWeb,key,desktop);
        if(respondsTo(g_wuiMusicWeb,"setNavigationDelegate:"))
            v1(g_wuiMusicWeb,"setNavigationDelegate:",g_wuiBridge);
        if(respondsTo(g_wuiMusicWeb,"setUIDelegate:"))
            v1(g_wuiMusicWeb,"setUIDelegate:",g_wuiBridge);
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
    /* 持久化数据仓用默认仓:音乐网页版登录态跨开保留 */
    if(cfg&&respondsTo(cfg,"setWebsiteDataStore:")&&K("WKWebsiteDataStore"))
        v1(cfg,"setWebsiteDataStore:",
           m0(K("WKWebsiteDataStore"),"defaultDataStore"));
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
    wuiMusicWebApplyUA(web,key,desktop);
    if(respondsTo(web,"setNavigationDelegate:"))
        v1(web,"setNavigationDelegate:",g_wuiBridge);
    if(respondsTo(web,"setUIDelegate:"))
        v1(web,"setUIDelegate:",g_wuiBridge);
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

/* ===== 抖音整个功能重做(DeepSeek 新答口径) =====
   官方网页版只用同一个 WKWebView:沉浸推荐流 / 官方评论·分享·
   登录面板 / 私信·创作者·搜索等整页,靠原生模式切换与一次性
   CSS 适配,不自绘抓取视频列表,不搬/删 React DOM,不周期扫描。
   远程页只有一个隔离桥 idDouyin:只收状态、进度、打开子功能、
   显隐原生铬件四类消息,校验主框架与抖音域名;签名/证书/下载
   等 App 动作不在此桥上,页面伪造消息也调不到。 */
#define DY_MODE_FEED 0
#define DY_MODE_PANEL 1
#define DY_MODE_PAGE 2
#define DY_MODE_OFFICIAL 3
#define DY_TAG_BACK 7101
#define DY_TAG_LOGIN 7102
#define DY_TAG_MORE 7103
#define DY_TAG_CLOSE_PANEL 7104
#define DY_TAG_MESSAGE 7105
#define DY_TAG_COMMENT 7106
#define DY_TAG_SHARE 7107
#define DY_TAG_CREATE 7108
#define DY_TAG_RETRY 7109
#define DY_TAG_PAGE_BACK 7110
#define DY_TAG_PAGE_REFRESH 7111
#define DY_TAG_PAGE_SWITCH 7112
#define DY_TAG_MENU_DIM 7113
#define DY_TAG_FOLLOW 7114
#define DY_TAG_RECOMMEND 7115
#define DY_TAG_PAGE_MORE 7116
#define DY_TAG_MENU_ROW 7200

static id_t g_wuiDyBridge;
static id_t g_wuiDyTopBack, g_wuiDyTopLogin, g_wuiDyTopMore;
static id_t g_wuiDyTopGroup, g_wuiDyTopPill, g_wuiDyTopDivider;
static id_t g_wuiDyTabFollow, g_wuiDyTabRecommend, g_wuiDyTabUnderline;
static int g_wuiDyFeedTab; /* v9 顶部纯文字切换:0推荐 1关注 */
static id_t g_wuiDyTopClose, g_wuiDyBottomBar, g_wuiDyHint;
static id_t g_wuiDyProgressTrack, g_wuiDyProgressFill;
static id_t g_wuiDyLoading, g_wuiDyLoadingCard, g_wuiDySpinner;
static id_t g_wuiDyLoadingLabel;
static id_t g_wuiDyRetry, g_wuiDyToast;
static id_t g_wuiDyPageBar, g_wuiDyPageTitle;
static id_t g_wuiDyMenuDim, g_wuiDyMenuSheet, g_wuiDyMenuTitle;
static id_t g_wuiDyMenuSub, g_wuiDyMenuGrabber;
static int g_wuiDyMode = DY_MODE_FEED;
static int g_wuiDyReady, g_wuiDyLoadingOn, g_wuiDyChromeOn = 1;
static int g_wuiDyLogin = -1, g_wuiDyPlaying, g_wuiDyHintShown;
/* 登录态落盘:上次已知+时间,重启先显示上次已知(登录钮不闪丢),
   本会话确认 0/1 后更新;未知(-1)永不覆盖已知/已确认态 */
static int g_wuiDyLoginConfirmed443, g_wuiDyLoginLoaded443;
static int g_wuiDyZoomCreator443 = -1; /* pageZoom 只在 creator 变化时设 */
static double g_wuiDyLayoutW443, g_wuiDyLayoutH443;
static int g_wuiDyLayoutMode443 = -1, g_wuiDyLayoutLogin443 = -2;
static void wuiDyLoginLoad443(void) {
    if (g_wuiDyLoginLoaded443) return;
    g_wuiDyLoginLoaded443 = 1;
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (!ud) return;
    id_t v = m1(ud, "objectForKey:", ns("idDyLogin443"));
    if (v) {
        long val = ((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
            ud, S("integerForKey:"), ns("idDyLogin443"));
        if (val == 0 || val == 1) g_wuiDyLogin = (int)val;
    }
}
static void wuiDyLoginPersist443(int login) {
    id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
    if (!ud) return;
    ((void (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
        ud, S("setInteger:forKey:"), (long)login, ns("idDyLogin443"));
    ((void (*)(id_t, SEL_T, double, id_t))objc_msgSend)(
        ud, S("setDouble:forKey:"), caNow(), ns("idDyLogin443_at"));
}
static int g_wuiDyChromeGen, g_wuiDyToastGen, g_wuiDyLoadGen;
static char g_wuiDyPanel[24], g_wuiDyRoute[1024];
static char g_wuiDyVideoId[96], g_wuiDyVideoUrl[1024];
static char g_wuiDyPageTitleText[64] = "抖音";
static char g_wuiDyMenuKind[16];
static double g_wuiDyProgress;
static char g_wuiDyLoadTarget461[1024];
static double g_wuiDyLoadStarted461;
static int g_wuiDyLoadTimeoutPending461;
static id_t g_wuiDyLastNav461;
static int g_wuiDyCmdEpoch461;
static double g_wuiDyBackAt461;
static int g_wuiDyMediaYield461;
static double g_wuiDyMenuRowH461 = 54;
static int g_wuiDyLifecycle461;
static int g_wuiDyMutedToast461;

static id_t wuiDouyinBridgeEnsure(void);
static void wuiDouyinLayout(void);
static void wuiDouyinOpenKind(const char *kind);
static void wuiDouyinMenu(const char *kind);
static void wuiDouyinLoad(const char *url, int mode, const char *title);
static void wuiDouyinCommand(const char *cmd,
                             void (^done)(const char *result));
static void wuiDouyinToast(const char *msg);
static void wuiDouyinChrome(int show, int autoHide);
static void wuiDyTabStyle(id_t btn, int active);
static void wuiDouyinHideNow(void);
static void wuiDouyinSwitchAINow(void);

static const char *kWuiDouyinJS =
"(() => {\n"
"  if (window.__idDy) { window.__idDy.refresh(); return; }\n"
"\n"
"  const post = (type, data) => {\n"
"    try {\n"
"      window.webkit.messageHandlers.idDouyin.postMessage(\n"
"        Object.assign({ type: type }, data || {}));\n"
"    } catch (e) {}\n"
"  };\n"
"  const norm = (s) => String(s || '').replace(/\\s+/g, ' ').trim();\n"
"  const textOf = (el) => {\n"
"    if (!el) return '';\n"
"    return norm([\n"
"      el.getAttribute && el.getAttribute('aria-label'),\n"
"      el.getAttribute && el.getAttribute('title'),\n"
"      el.getAttribute && el.getAttribute('data-e2e'),\n"
"      el.textContent\n"
"    ].filter(Boolean).join(' ')).slice(0, 240);\n"
"  };\n"
"  const rectOf = (el) => {\n"
"    try { return el && el.getBoundingClientRect(); } catch (e) { return null; }\n"
"  };\n"
"  const visible = (el, min) => {\n"
"    const r = rectOf(el);\n"
"    if (!r || r.width < (min || 2) || r.height < (min || 2)) return false;\n"
"    const cs = getComputedStyle(el);\n"
"    return cs.display !== 'none' && cs.visibility !== 'hidden' &&\n"
"      Number(cs.opacity || 1) > 0.01;\n"
"  };\n"
"  const clickEl = (el) => {\n"
"    if (!el) return false;\n"
"    try {\n"
"      el.scrollIntoView({ block: 'nearest', inline: 'nearest' });\n"
"    } catch (e) {}\n"
"    try {\n"
"      const r = rectOf(el);\n"
"      const x = r ? r.left + r.width / 2 : 0;\n"
"      const y = r ? r.top + r.height / 2 : 0;\n"
"      ['pointerdown', 'mousedown', 'pointerup', 'mouseup'].forEach((name) => {\n"
"        el.dispatchEvent(new MouseEvent(name, {\n"
"          bubbles: true, cancelable: true, view: window,\n"
"          clientX: x, clientY: y\n"
"        }));\n"
"      });\n"
"      el.click();\n"
"      return true;\n"
"    } catch (e) {\n"
"      try { el.click(); return true; } catch (e2) { return false; }\n"
"    }\n"
"  };\n"
"\n"
"  const CSS = `\n"
"html,body{background:#000!important;margin:0!important;padding:0!important}\n"
"html[data-id-dy=\"feed\"],html[data-id-dy=\"feed\"] body,\n"
"html[data-id-dy=\"panel\"],html[data-id-dy=\"panel\"] body{\n"
"  width:100vw!important;height:100dvh!important;overflow:hidden!important;\n"
"  overscroll-behavior:none!important}\n"
"html[data-id-dy=\"page\"] body,html[data-id-dy=\"official\"] body{\n"
"  min-height:100dvh!important;overflow-x:hidden!important}\n"
"[data-id-dy-hide=\"1\"]{display:none!important}\n"
"html[data-id-dy=\"feed\"] aside,html[data-id-dy=\"panel\"] aside,\n"
"html[data-id-dy=\"feed\"] header,html[data-id-dy=\"panel\"] header,\n"
"html[data-id-dy=\"feed\"] footer,html[data-id-dy=\"panel\"] footer,\n"
"html[data-id-dy=\"feed\"] [class*=\"sidebar\" i],\n"
"html[data-id-dy=\"panel\"] [class*=\"sidebar\" i],\n"
"html[data-id-dy=\"feed\"] [class*=\"side-bar\" i],\n"
"html[data-id-dy=\"panel\"] [class*=\"side-bar\" i],\n"
"html[data-id-dy=\"feed\"] [class*=\"left-nav\" i],\n"
"html[data-id-dy=\"panel\"] [class*=\"left-nav\" i]{display:none!important}\n"
"[data-id-dy-feedwrap=\"1\"]{position:fixed!important;inset:0!important;\n"
"  width:100vw!important;height:100dvh!important;max-width:none!important;\n"
"  margin:0!important;padding:0!important;left:0!important;top:0!important;\n"
"  transform:none!important;background:#000!important}\n"
"[data-id-dy-soft-hide=\"1\"]{opacity:0!important;pointer-events:none!important}\n"
"html[data-id-dy=\"feed\"] #slidelist,\n"
"html[data-id-dy=\"panel\"] #slidelist,\n"
"html[data-id-dy=\"feed\"] .page-recommend-container,\n"
"html[data-id-dy=\"panel\"] .page-recommend-container{\n"
"  width:100vw!important;height:100dvh!important;max-width:none!important;\n"
"  margin:0!important;padding:0!important;left:0!important;right:0!important;\n"
"  top:0!important;bottom:0!important;border-radius:0!important}\n"
"html[data-id-dy=\"feed\"] [data-e2e=\"feed-item\"],\n"
"html[data-id-dy=\"panel\"] [data-e2e=\"feed-item\"],\n"
"html[data-id-dy=\"feed\"] .dySwiperSlide.page-recommend-container,\n"
"html[data-id-dy=\"panel\"] .dySwiperSlide.page-recommend-container{\n"
"  width:100vw!important;height:100dvh!important;max-width:none!important;\n"
"  min-height:100dvh!important;margin:0!important;padding:0!important;\n"
"  border-radius:0!important;overflow:hidden!important;background:#000!important}\n"
"html[data-id-dy=\"feed\"] [data-e2e=\"feed-item\"] video,\n"
"html[data-id-dy=\"panel\"] [data-e2e=\"feed-item\"] video,\n"
"html[data-id-dy=\"feed\"] video[data-id-dy-active=\"1\"],\n"
"html[data-id-dy=\"panel\"] video[data-id-dy-active=\"1\"]{\n"
"  width:100%!important;height:100%!important;max-width:none!important;\n"
"  max-height:none!important;object-fit:contain!important;\n"
"  background:transparent!important;border-radius:0!important;\n"
"  position:relative!important;z-index:1!important}\n"
"/* v9 留边模糊填充:同视频帧/poster 放大模糊垫底,视频边缘羽化融合 */\n"
".id-dy-backdrop{position:absolute!important;inset:0!important;\n"
"  z-index:0!important;overflow:hidden!important;\n"
"  pointer-events:none!important;background:#141414!important}\n"
".id-dy-backdrop img,.id-dy-backdrop canvas{\n"
"  position:absolute!important;inset:0!important;width:100%!important;\n"
"  height:100%!important;object-fit:cover!important;display:block!important;\n"
"  filter:brightness(.82) saturate(1.18)!important}\n"
".id-dy-backdrop::after{content:\"\";position:absolute;inset:0;\n"
"  background:linear-gradient(to bottom,rgba(0,0,0,.42),\n"
"  transparent 22%,transparent 68%,rgba(0,0,0,.55));\n"
"  pointer-events:none}\n"
"html:not([data-id-dy=\"feed\"]):not([data-id-dy=\"panel\"]) \n"
"  .id-dy-backdrop{display:none!important}\n"
"[data-id-dy-video-wrap=\"1\"]{\n"
"  position:absolute!important;inset:0!important;width:100%!important;\n"
"  height:100%!important;margin:0!important;padding:0!important;\n"
"  border-radius:0!important;overflow:hidden!important;background:#000!important}\n"
"[data-id-dy-rail=\"1\"]{display:none!important}\n"
"/* v9 只留文案+话题:右竖排/作者头像/购物标签整组隐藏(点击仍走程序派发) */\n"
"html:is([data-id-dy=\"feed\"],[data-id-dy=\"panel\"]) \n"
"  [data-e2e=\"feed-item\"] :is([data-e2e*=\"digg\"],\n"
"  [data-e2e*=\"collect\"],[data-e2e*=\"comment\"],\n"
"  [data-e2e*=\"share\"],[data-e2e*=\"follow\"],\n"
"  [data-e2e*=\"avatar\"],[data-e2e*=\"author\"],\n"
"  [data-e2e*=\"goods\"],[data-e2e*=\"shop\"],\n"
"  [class*=\"goods\" i],[class*=\"shop-card\" i]){\n"
"  display:none!important}\n"
"[data-id-dy-meta=\"1\"]{\n"
"  position:fixed!important;\n"
"  left:28px!important;right:28px!important;bottom:210px!important;\n"
"  max-height:22dvh!important;overflow:hidden!important;\n"
"  max-width:calc(100vw - 56px)!important;z-index:2147482000!important;\n"
"  font-size:26px!important;\n"
"  color:#fff!important;line-height:1.45!important;\n"
"  text-shadow:0 1px 8px rgba(0,0,0,.55)!important}\n"
"[data-id-dy-meta=\"1\"] :is([data-e2e=\"feed-author-name\"],\n"
"  [data-e2e*=\"avatar\"],[data-e2e*=\"author\"],img,time,\n"
"  a[href*=\"/user/\"]),\n"
"html[data-id-dy=\"feed\"] [data-e2e=\"feed-author-name\"]{\n"
"  display:none!important}\n"
"html[data-id-dy=\"page\"] [data-id-dy-main=\"1\"]{\n"
"  margin-left:0!important;margin-right:0!important;width:100%!important;\n"
"  max-width:none!important;left:0!important;right:0!important}\n"
"html[data-id-dy=\"page\"] [data-id-dy-chat-root=\"1\"]{\n"
"  width:100vw!important;max-width:none!important;margin:0!important;\n"
"  overflow:hidden!important}\n"
"html[data-id-dy=\"page\"] [data-id-dy-chat-list=\"1\"],\n"
"html[data-id-dy=\"page\"] [data-id-dy-chat-pane=\"1\"]{\n"
"  min-width:0!important;max-width:100vw!important}\n"
"html[data-id-dy=\"page\"][data-id-dy-chat=\"list\"] [data-id-dy-chat-pane=\"1\"],\n"
"html[data-id-dy=\"page\"][data-id-dy-chat=\"pane\"] [data-id-dy-chat-list=\"1\"]{\n"
"  display:none!important}\n"
"html[data-id-dy=\"page\"][data-id-dy-chat=\"list\"] [data-id-dy-chat-list=\"1\"],\n"
"html[data-id-dy=\"page\"][data-id-dy-chat=\"pane\"] [data-id-dy-chat-pane=\"1\"]{\n"
"  display:flex!important;width:100vw!important;flex:1 1 auto!important}\n"
"[data-id-dy-dialog]{\n"
"  position:fixed!important;left:0!important;right:0!important;bottom:0!important;\n"
"  top:auto!important;width:100vw!important;max-width:none!important;\n"
"  max-height:92dvh!important;margin:0!important;border-radius:28px 28px 0 0!important;\n"
"  overflow:auto!important;z-index:2147483000!important;\n"
"  box-shadow:0 -12px 44px rgba(0,0,0,.38)!important}\n"
"[data-id-dy-dialog=\"comments\"]{height:min(74dvh,760px)!important}\n"
"[data-id-dy-dialog=\"share\"]{height:auto!important;max-height:72dvh!important}\n"
"[data-id-dy-dialog=\"login\"],[data-id-dy-dialog=\"message\"]{\n"
"  height:92dvh!important}\n"
"[data-id-dy-dialog] iframe{max-width:100vw!important}\n"
".id-dy-heart{\n"
"  position:fixed;z-index:2147483100;pointer-events:none;color:#fe2c55;\n"
"  font-size:92px;line-height:1;transform:translate(-50%,-50%) scale(.35) rotate(-8deg);\n"
"  text-shadow:0 8px 28px rgba(0,0,0,.35);animation:id-dy-heart .72s ease-out forwards}\n"
"@keyframes id-dy-heart{\n"
"  0%{opacity:0;transform:translate(-50%,-50%) scale(.35) rotate(-8deg)}\n"
"  28%{opacity:1;transform:translate(-50%,-58%) scale(1.08) rotate(3deg)}\n"
"  100%{opacity:0;transform:translate(-50%,-96%) scale(1.18) rotate(0)}}\n"
"@media (prefers-reduced-motion:reduce){\n"
"  .id-dy-heart{animation-duration:.01s!important}}\n"
"`;\n"
"\n"
"  let styleEl = null;\n"
"  const installStyle = () => {\n"
"    if (styleEl && styleEl.isConnected) return;\n"
"    styleEl = document.createElement('style');\n"
"    styleEl.id = 'id-dy-style';\n"
"    styleEl.textContent = CSS;\n"
"    (document.head || document.documentElement).appendChild(styleEl);\n"
"  };\n"
"  let viewportKey = '';\n"
"  const viewport = () => {\n"
"    const creator = location.hostname === 'creator.douyin.com';\n"
"    const p = location.pathname || '/';\n"
"    const feedRoute = !creator && (p === '/' ||\n"
"      p.indexOf('/follow') === 0 || p.indexOf('/video/') === 0);\n"
"    /* 桌面版写死 initial-scale=0.5 字小一半:feed 按屏宽重写,\n"
"       布局宽 L=max(屏宽,760),缩放=屏宽/L 铺满不挤压;整页\n"
"       (私信/搜索/个人)保持 device-width 可读,创作者页不变 */\n"
"    const sw = Math.min(window.screen.width || innerWidth,\n"
"      innerWidth || window.screen.width || 440);\n"
"    const L = Math.max(760, Math.round(sw));\n"
"    const key = creator ? 'creator'\n"
"      : feedRoute ? 'feed' + L : 'page';\n"
"    if (key === viewportKey) return; /* 不反复写 meta 触发重排/重置缩放 */\n"
"    viewportKey = key;\n"
"    let m = document.querySelector('meta[name=\"viewport\"]');\n"
"    if (!m) {\n"
"      m = document.createElement('meta');\n"
"      m.name = 'viewport';\n"
"      (document.head || document.documentElement).appendChild(m);\n"
"    }\n"
"    const want = creator\n"
"      ? 'width=1280,initial-scale=0.32,minimum-scale=0.2,maximum-scale=3,user-scalable=yes,viewport-fit=cover'\n"
"      : feedRoute\n"
"        ? 'width=' + L + ',initial-scale=' + (sw / L).toFixed(4) +\n"
"          ',maximum-scale=1,user-scalable=no,viewport-fit=cover'\n"
"        : 'width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover';\n"
"    if (m.content !== want) {\n"
"      m.content = want;\n"
"      /* 改完补 resize 让页面按新布局宽重排 */\n"
"      setTimeout(() => {\n"
"        try { window.dispatchEvent(new Event('resize')); } catch (e) {}\n"
"      }, 60);\n"
"    }\n"
"  };\n"
"\n"
"  let mode = 'feed';\n"
"  let official = false;\n"
"  let userPaused = false;\n"
"  let lastStateSig = '';\n"
"  let lastProgressAt = 0;\n"
"  let recommendAttempts = 0;\n"
"  let recommendFixAt = 0;\n"
"  let panelKind = '';\n"
"  let chatPaneOpen = false;\n"
"  let loginCache = -1;\n"
"  let loginCacheAt = 0;\n"
"  let loginZeroStreak461 = 0; /* 已登录粘性:连续两次未登录证据才翻 0 */\n"
"  let loginZeroAt461 = 0;\n"
"  let chromeSig = '';\n"
"  let suppressPauseMark461 = 0; /* 程序暂停不算用户暂停 */\n"
"  let mediaSuppress461 = false; /* 隐藏/整页后不重发锁屏条目 */\n"
"  let lastVideoSrc461 = '';\n"
"  let navSeq461 = 0;\n"
"  let userGesture461 = false;\n"
"  const dirtyFields461 = new WeakSet();\n"
"  let chromeDirty = true;\n"
"\n"
"  const routeMode = () => {\n"
"    if (official) return 'official';\n"
"    const p = location.pathname || '/';\n"
"    if (location.hostname !== 'www.douyin.com') return 'page';\n"
"    if (p === '/' || p.indexOf('/follow') === 0 ||\n"
"        p.indexOf('/video/') === 0) return 'feed';\n"
"    /* 未知/话题/@/登录/精选等一律整页,不套 feed 规则挡表单/滚动 */\n"
"    return 'page';\n"
"  };\n"
"  const setMode = (next) => {\n"
"    mode = next || routeMode();\n"
"    document.documentElement.dataset.idDy = mode;\n"
"    if (mode === 'page' && location.pathname.indexOf('/chat') === 0) {\n"
"      document.documentElement.dataset.idDyChat =\n"
"        chatPaneOpen ? 'pane' : 'list';\n"
"    }\n"
"  };\n"
"\n"
"  const candidates = (root, selector) => {\n"
"    try {\n"
"      return Array.from((root || document).querySelectorAll(selector));\n"
"    } catch (e) { return []; }\n"
"  };\n"
"  const exactTextEl = (root, words, selector) => {\n"
"    const els = candidates(root,\n"
"      selector || 'a,button,[role=\"button\"],[role=\"tab\"],li,[data-e2e]');\n"
"    let best = null;\n"
"    let bestScore = 1e18;\n"
"    /* 限候选/限深度:大容器 textContent 子树扫描近 O(n^2),\n"
"       精确文案元素必是叶子附近,子元素过多直接跳过 */\n"
"    const cap = Math.min(els.length, 700);\n"
"    for (let i = 0; i < cap; i++) {\n"
"      const el = els[i];\n"
"      if (el.childElementCount > 8) continue;\n"
"      const raw = el.textContent || '';\n"
"      if (raw.length > 80) continue;\n"
"      const t = norm(raw);\n"
"      if (!words.includes(t)) continue;\n"
"      const r = rectOf(el);\n"
"      if (!r || r.width < 12 || r.height < 12) continue;\n"
"      const score = r.width * r.height;\n"
"      if (score < bestScore) { best = el; bestScore = score; }\n"
"    }\n"
"    return best;\n"
"  };\n"
"  const labelsIn = (root, words) => {\n"
"    const found = new Set();\n"
"    const els = candidates(root,\n"
"      'a,button,[role=\"button\"],[role=\"tab\"],li,div,span');\n"
"    const cap = Math.min(els.length, 400);\n"
"    for (let i = 0; i < cap && found.size < words.length; i++) {\n"
"      const el = els[i];\n"
"      if (el.childElementCount > 4) continue;\n"
"      const raw = el.textContent || '';\n"
"      if (raw.length > 40) continue;\n"
"      const t = norm(raw);\n"
"      if (words.includes(t)) found.add(t);\n"
"    }\n"
"    return found.size;\n"
"  };\n"
"  const semanticEl = (root, words, selector) => {\n"
"    const els = candidates(root,\n"
"      selector || 'a,button,[role=\"button\"],[role=\"tab\"],[data-e2e]');\n"
"    let best = null;\n"
"    let bestScore = -1;\n"
"    els.forEach((el) => {\n"
"      const t = textOf(el).toLowerCase();\n"
"      let score = 0;\n"
"      words.forEach((w) => {\n"
"        const ww = String(w).toLowerCase();\n"
"        if (t === ww) score += 100;\n"
"        else if (t.includes(ww)) score += 30;\n"
"      });\n"
"      const e2e = (el.getAttribute && el.getAttribute('data-e2e') || '')\n"
"        .toLowerCase();\n"
"      words.forEach((w) => {\n"
"        if (e2e.includes(String(w).toLowerCase())) score += 60;\n"
"      });\n"
"      if (!score) return;\n"
"      const r = rectOf(el);\n"
"      if (r && r.width > 0 && r.height > 0) score += 5;\n"
"      if (score > bestScore) { best = el; bestScore = score; }\n"
"    });\n"
"    return best;\n"
"  };\n"
"  const clickableAncestor = (el, root) => {\n"
"    let n = el;\n"
"    for (let i = 0; n && i < 7; i++, n = n.parentElement) {\n"
"      const tag = (n.tagName || '').toLowerCase();\n"
"      if (tag === 'button' || tag === 'a' ||\n"
"          n.getAttribute('role') === 'button' ||\n"
"          n.getAttribute('role') === 'tab' ||\n"
"          n.hasAttribute('data-e2e')) return n;\n"
"      if (n === root) break;\n"
"    }\n"
"    return el;\n"
"  };\n"
"\n"
"  const activeVideo = () => {\n"
"    /* 按可见面积+中心距离+播放态评分:看不见/已结束/上一条\n"
"       不再冒充当前条(画面 A 声音 B 的根源) */\n"
"    let best = null;\n"
"    let bestScore = 0;\n"
"    candidates(document, 'video').forEach((v) => {\n"
"      const r = rectOf(v);\n"
"      if (!r || r.width < 40 || r.height < 40) return;\n"
"      const w = Math.max(0, Math.min(r.right, innerWidth) -\n"
"        Math.max(r.left, 0));\n"
"      const h = Math.max(0, Math.min(r.bottom, innerHeight) -\n"
"        Math.max(r.top, 0));\n"
"      if (w < innerWidth * 0.35 || h < innerHeight * 0.3) return;\n"
"      if (v.ended) return;\n"
"      const cx = (r.left + r.right) / 2 - innerWidth / 2;\n"
"      const cy = (r.top + r.bottom) / 2 - innerHeight / 2;\n"
"      const dist = Math.hypot(cx, cy) /\n"
"        Math.max(1, Math.hypot(innerWidth, innerHeight));\n"
"      let score = (w * h) * (1.25 - dist);\n"
"      if (!v.paused) score *= 1.35;\n"
"      const item = v.closest &&\n"
"        v.closest('[data-e2e=\"feed-item\"],.dySwiperSlide');\n"
"      if (item && item.querySelector(\n"
"          '[data-e2e=\"feed-active-video\"]')) score *= 1.2;\n"
"      if (v.hasAttribute('autoplay')) score *= 1.05;\n"
"      if (score > bestScore) { best = v; bestScore = score; }\n"
"    });\n"
"    return best;\n"
"  };\n"
"  const feedItemOf = (video) => {\n"
"    if (!video) return null;\n"
"    return video.closest('[data-e2e=\"feed-item\"],.dySwiperSlide,article,li') ||\n"
"      video.parentElement;\n"
"  };\n"
"  const actionIn = (item, kind) => {\n"
"    if (!item) return null;\n"
"    const known = {\n"
"      like: '[data-e2e=\"video-player-digg\"],[data-e2e*=\"digg\"],[data-e2e*=\"like\"]',\n"
"      favorite: '[data-e2e=\"video-player-collect\"],[data-e2e*=\"collect\"],[data-e2e*=\"favorite\"]',\n"
"      comment: '[data-e2e*=\"comment\"]',\n"
"      share: '[data-e2e*=\"share\"]',\n"
"      follow: '[data-e2e*=\"follow\"]'\n"
"    }[kind];\n"
"    if (known) {\n"
"      const el = item.querySelector(known);\n"
"      if (el) return clickableAncestor(el, item);\n"
"    }\n"
"    const words = {\n"
"      like: ['点赞', '赞', 'like', 'digg'],\n"
"      favorite: ['收藏', 'collect', 'favorite'],\n"
"      comment: ['评论', 'comment'],\n"
"      share: ['分享', 'share'],\n"
"      follow: ['关注', '已关注', '互相关注', 'follow']\n"
"    }[kind] || [kind];\n"
"    const exact = exactTextEl(item, words);\n"
"    if (exact) return clickableAncestor(exact, item);\n"
"    const sem = semanticEl(item, words);\n"
"    if (sem) return clickableAncestor(sem, item);\n"
"    return actionGeometry(item, kind);\n"
"  };\n"
"  const actionGeometry = (item, kind) => {\n"
"    if (!item || (kind !== 'comment' && kind !== 'share')) return null;\n"
"    const like = actionIn(item, 'like');\n"
"    const collect = actionIn(item, 'favorite');\n"
"    const lr = rectOf(like), cr = rectOf(collect);\n"
"    const els = candidates(item,\n"
"      'button,a,[role=\"button\"],[data-e2e],div');\n"
"    const rail = [];\n"
"    els.forEach((el) => {\n"
"      const r = rectOf(el);\n"
"      if (!r || r.width < 24 || r.width > 96 ||\n"
"          r.height < 24 || r.height > 110 ||\n"
"          r.left < innerWidth * 0.72 || r.top < innerHeight * 0.25) return;\n"
"      if (!el.querySelector || !el.querySelector('svg,img')) return;\n"
"      rail.push({ el: el, r: r });\n"
"    });\n"
"    rail.sort((a, b) => a.r.top - b.r.top);\n"
"    const unique = [];\n"
"    rail.forEach((x) => {\n"
"      if (!unique.some((y) => Math.abs(y.r.top - x.r.top) < 18 &&\n"
"          Math.abs(y.r.left - x.r.left) < 18)) unique.push(x);\n"
"    });\n"
"    if (kind === 'comment' && lr && cr) {\n"
"      const mid = (lr.top + cr.top) / 2;\n"
"      unique.sort((a, b) =>\n"
"        Math.abs(a.r.top - mid) - Math.abs(b.r.top - mid));\n"
"      const hit = unique.find((x) => x.r.top > lr.top + 18 &&\n"
"        x.r.top < cr.top - 18);\n"
"      return hit ? clickableAncestor(hit.el, item) : null;\n"
"    }\n"
"    if (kind === 'share' && cr) {\n"
"      const hit = unique.find((x) => x.r.top > cr.top + 28);\n"
"      return hit ? clickableAncestor(hit.el, item) : null;\n"
"    }\n"
"    return null;\n"
"  };\n"
"  const globalAction = (kind) => {\n"
"    if (kind === 'message') {\n"
"      const el = document.querySelector('[data-e2e=\"im-entry\"]');\n"
"      if (el) return clickableAncestor(el, document.body);\n"
"    }\n"
"    const words = {\n"
"      login: ['登录', '登录/注册', '立即登录', 'login'],\n"
"      message: ['私信', '消息', 'message', 'im-entry'],\n"
"      search: ['搜索', 'search'],\n"
"      publish: ['发布', '投稿', '创作', 'upload', 'publish'],\n"
"      profile: ['我的', '主页', 'profile'],\n"
"      recommend: ['推荐', 'recommend']\n"
"    }[kind] || [kind];\n"
"    const scopes = candidates(document,\n"
"      'header,nav,aside,[data-e2e*=\"header\"],[data-e2e*=\"sidebar\"]');\n"
"    for (const scope of scopes) {\n"
"      const scoped = exactTextEl(scope, words,\n"
"        'a,button,[role=\"button\"],[role=\"tab\"],li,div,span');\n"
"      if (scoped) return clickableAncestor(scoped, document.body);\n"
"    }\n"
"    const exact = exactTextEl(document, words);\n"
"    if (exact) return clickableAncestor(exact, document.body);\n"
"    const sem = semanticEl(document, words);\n"
"    return sem ? clickableAncestor(sem, document.body) : null;\n"
"  };\n"
"  /* 已登录只认强证据:顶栏/侧栏账号入口(user-info/账号语义/\n"
"     本人主页链接/退出登录/账号设置)、我的页账号信息(编辑资料)。\n"
"     推荐流作者头像 a[href*=/user/] img、任意 avatar、侧栏「我的」\n"
"     (未登录也在)都不算;证据不足报未知(-1),原生保留登录钮。 */\n"
"  const accountEntry = () => {\n"
"    const scopes = candidates(document, 'header,nav,aside');\n"
"    for (const scope of scopes) {\n"
"      const el = scope.querySelector(\n"
"        '[data-e2e=\"user-info\"],[aria-label*=\"账号\"],' +\n"
"        '[aria-label*=\"账户\"],[aria-label*=\"个人中心\"],' +\n"
"        '[aria-label*=\"退出登录\"],[aria-label*=\"profile\" i],' +\n"
"        '[aria-label*=\"account\" i],a[href*=\"/user/self\"]');\n"
"      if (el && visible(el)) return el;\n"
"      const exact = exactTextEl(scope, ['退出登录', '账号设置'],\n"
"        'a,button,[role=\"button\"],[role=\"tab\"],li,div,span');\n"
"      if (exact && visible(exact)) return exact;\n"
"      /* 作者头像 a[href*=/user/] 不算账号入口(未登录误判根源),\n"
"         只认 /user/self 与账号语义强证据 */\n"
"    }\n"
"    return null;\n"
"  };\n"
"  const loginState = () => {\n"
"    const now = Date.now();\n"
"    const ttl = loginCache === -1 ? 700 : 5000; /* 已确认长缓存减全扫 */ /* 未知短缓存快确认 */\n"
"    if (now - loginCacheAt < ttl) return loginCache;\n"
"    loginCacheAt = now;\n"
"    const login = globalAction('login');\n"
"    const loginVis = !!(login && visible(login));\n"
"    const acct = accountEntry();\n"
"    let myPage = false;\n"
"    if (/\\/user\\/self/.test(location.pathname || '')) {\n"
"      const main = document.querySelector('main,[role=\"main\"]') ||\n"
"        document.body;\n"
"      myPage = !!exactTextEl(main, ['编辑资料', '退出登录'],\n"
"        'a,button,[role=\"button\"],div,span');\n"
"    }\n"
"    if (acct || myPage) { loginCache = 1; loginZeroStreak461 = 0; }\n"
"    else if (loginVis) {\n"
"      /* 登录粘性461:已确认登录后顶栏重渲染/login 钮瞬现不翻 0,\n"
"         间隔>=2s 的第二次未登录证据才确认退出/失效 */\n"
"      if (loginCache === 1 &&\n"
"          (loginZeroStreak461 < 1 || now - loginZeroAt461 < 2000)) {\n"
"        if (!loginZeroStreak461) loginZeroAt461 = now;\n"
"        loginZeroStreak461++;\n"
"        loginCacheAt = now - 1800; /* 700ms 后复核,不等 2.5s 缓存 */\n"
"      } else { loginCache = 0; loginZeroStreak461 = 0; }\n"
"    } else if (loginCache !== 1) loginCache = -1;\n"
"    /* 无证据时已登录保持 1,不报未知让原生闪登录钮 */\n"
"    return loginCache;\n"
"  };\n"
"  const videoIdentity = (item, video) => {\n"
"    let id = '';\n"
"    const holder = item && (item.getAttribute('data-e2e-vid') ||\n"
"      item.getAttribute('data-aweme-id') || item.getAttribute('data-id'));\n"
"    if (holder && /^\\d{8,}$/.test(holder)) id = holder;\n"
"    if (!id) {\n"
"      const a = item && item.querySelector('a[href*=\"/video/\"]');\n"
"      const m = ((a && a.href) || location.href).match(/\\/video\\/(\\d+)/);\n"
"      if (m) id = m[1];\n"
"    }\n"
"    if (!id) {\n"
"      const m = location.href.match(/[?&]modal_id=(\\d+)/);\n"
"      if (m) id = m[1];\n"
"    }\n"
"    return {\n"
"      id: id,\n"
"      url: id ? 'https://www.douyin.com/video/' + id : location.href\n"
"    };\n"
"  };\n"
"\n"
"  const clearTags = (attr) => {\n"
"    candidates(document, '[' + attr + ']').forEach((el) => {\n"
"      el.removeAttribute(attr);\n"
"    });\n"
"  };\n"
"  const tagDesktopChrome = () => {\n"
"    /* 不用 sig 门:React 重渲染边栏后路由/mode 不变,旧门会挡住\n"
"       重挂隐藏(截图边栏整条露出);full layout 已由 observer\n"
"       相关性过滤+命令触发,此处全扫不进播放热路径 */\n"
"    chromeSig = mode + '|' + location.pathname;\n"
"    chromeDirty = false;\n"
"    if (!official) {\n"
"      clearTags('data-id-dy-hide');\n"
"      clearTags('data-id-dy-soft-hide');\n"
"    }\n"
"    if (official) {\n"
"      clearTags('data-id-dy-hide');\n"
"      clearTags('data-id-dy-soft-hide');\n"
"      return;\n"
"    }\n"
"    candidates(document, 'header,nav,aside,footer').forEach((el) => {\n"
"      const r = rectOf(el);\n"
"      if (!r) return;\n"
"      const t = textOf(el);\n"
"      const leftNav = r.left < 140 && r.width >= 40 && r.width < 300 &&\n"
"        r.height > innerHeight * 0.4 &&\n"
"        /(精选|推荐|关注|朋友|我的)/.test(t);\n"
"      const topBar = r.top < 90 && r.height < 96 &&\n"
"        r.width > innerWidth * 0.72;\n"
"      const footer = r.bottom > innerHeight - 8 && r.height < 110 &&\n"
"        /(下载|打开抖音|精选|推荐)/.test(t);\n"
"      if (leftNav || footer) el.dataset.idDyHide = '1';\n"
"      else if (topBar && mode !== 'page') el.dataset.idDyHide = '1';\n"
"      else if (topBar && location.hostname !== 'creator.douyin.com') {\n"
"        el.dataset.idDySoftHide = '1';\n"
"      }\n"
"    });\n"
"    const chromeDivs = candidates(document, 'div,section');\n"
"    const chromeCap = Math.min(chromeDivs.length, 500);\n"
"    for (let i = 0; i < chromeCap; i++) {\n"
"      const el = chromeDivs[i];\n"
"      if (el.childElementCount < 3 || el.childElementCount > 60) continue;\n"
"      const r = rectOf(el);\n"
"      if (!r || r.width < 44 || r.width > 300 || r.height < innerHeight * 0.4) {\n"
"        continue;\n"
"      }\n"
"      if (r.left > 110) continue;\n"
"      /* 单趟 labelsIn 代替每候选 5 次 exactTextEl 子树扫描 */\n"
"      if (labelsIn(el, ['精选', '推荐', 'AI抖音', '关注', '朋友', '我的', '短剧']) >= 3) {\n"
"        el.dataset.idDyHide = '1';\n"
"      }\n"
"    }\n"
"    /* 标签锚点爬升:边栏结构再变,只要左侧竖排出现多个导航\n"
"       标签,就爬到左侧窄高容器整条隐藏;不碰视频区作者/文案 */\n"
"    if (mode === 'feed' || mode === 'panel') {\n"
"      const navWords = ['精选', '推荐', 'AI抖音', '关注', '朋友', '短剧'];\n"
"      const hits = [];\n"
"      navWords.forEach((w) => {\n"
"        const el = exactTextEl(document, [w],\n"
"          'a,button,[role=\"button\"],[role=\"tab\"],li,div,span');\n"
"        const r = el && rectOf(el);\n"
"        if (r && r.left < 150 && r.width < 170) hits.push(el);\n"
"      });\n"
"      if (hits.length >= 3) {\n"
"        let n = hits[0];\n"
"        for (let i = 0; n && n !== document.body && i < 10;\n"
"             i++, n = n.parentElement) {\n"
"          const r = rectOf(n);\n"
"          if (!r) continue;\n"
"          if (r.left < 60 && r.width >= 44 && r.width < 320 &&\n"
"              r.height > innerHeight * 0.55 &&\n"
"              !n.querySelector('video')) {\n"
"            n.dataset.idDyHide = '1';\n"
"            break;\n"
"          }\n"
"        }\n"
"        hits.forEach((el) => {\n"
"          let m = el;\n"
"          for (let i = 0; m && i < 4; i++, m = m.parentElement) {\n"
"            const r = rectOf(m);\n"
"            if (r && r.left < 150 && r.width < 200 &&\n"
"                r.height < innerHeight * 0.3 &&\n"
"                !m.querySelector('video')) {\n"
"              m.dataset.idDyHide = '1';\n"
"            }\n"
"          }\n"
"        });\n"
"      }\n"
"    }\n"
"    const search = document.querySelector(\n"
"      '[data-e2e=\"search-guess-container\"],[data-e2e=\"search-hot-container\"]');\n"
"    if (search && mode === 'feed') search.dataset.idDyHide = '1';\n"
"  };\n"
"  /* v9 留边填充:单个复用 backdrop 垫在活动视频下层,同帧小画布\n"
"     模糊放大;仅条目切换/元数据到达/播放中 2.4s 节流取帧,\n"
"     不周期全页扫描。满屏竖屏视频隐藏填充且不加羽化。 */\n"
"  let backdropEl = null;\n"
"  let backdropImg = null;\n"
"  let backdropCanvas = null;\n"
"  let backdropVideo = null;\n"
"  let backdropDone = false;\n"
"  let backdropMask = '';\n"
"  const clearBackdrop = () => {\n"
"    if (backdropEl) backdropEl.style.display = 'none';\n"
"    if (backdropVideo) {\n"
"      backdropVideo.style.removeProperty('-webkit-mask-image');\n"
"      backdropVideo.style.removeProperty('mask-image');\n"
"    }\n"
"    backdropVideo = null;\n"
"    backdropMask = '';\n"
"  };\n"
"  const ensureBackdrop = (video, item) => {\n"
"    if (!backdropEl) {\n"
"      backdropEl = document.createElement('div');\n"
"      backdropEl.className = 'id-dy-backdrop';\n"
"      backdropImg = document.createElement('img');\n"
"      backdropImg.alt = '';\n"
"      backdropCanvas = document.createElement('canvas');\n"
"      backdropEl.appendChild(backdropImg);\n"
"      backdropEl.appendChild(backdropCanvas);\n"
"    }\n"
"    const parent = video.parentElement || item;\n"
"    if (parent && backdropEl.parentElement !== parent) {\n"
"      if (getComputedStyle(parent).position === 'static') {\n"
"        parent.style.position = 'relative';\n"
"      }\n"
"      parent.insertBefore(backdropEl, video);\n"
"    }\n"
"    return backdropEl;\n"
"  };\n"
"  const updateBackdrop = (video, item) => {\n"
"    if (official || mode === 'page' || mode === 'official' ||\n"
"        !video || !item) { clearBackdrop(); return; }\n"
"    const vw = video.videoWidth || 0;\n"
"    const vh = video.videoHeight || 0;\n"
"    if (!vw || !vh) return; /* 尺寸未知不建层,等 metadata */\n"
"    const va = vw / vh;\n"
"    const sa = innerWidth / Math.max(1, innerHeight);\n"
"    let cw = 1; let ch = 1;\n"
"    if (va > sa) ch = sa / va; else cw = va / sa;\n"
"    if (cw > 0.97 && ch > 0.97) { clearBackdrop(); return; }\n"
"    const el = ensureBackdrop(video, item);\n"
"    if (backdropVideo !== video) {\n"
"      if (backdropVideo) {\n"
"        backdropVideo.style.removeProperty('-webkit-mask-image');\n"
"        backdropVideo.style.removeProperty('mask-image');\n"
"      }\n"
"      backdropVideo = video;\n"
"      backdropDone = false;\n"
"      backdropMask = '';\n"
"    }\n"
"    el.style.display = '';\n"
"    /* 一次性 48px 小画布取帧/封面,放大即模糊;不逐帧取帧、\n"
"       不实时 blur(44px) 大面合成(卡顿主源) */\n"
"    if (!backdropDone && video.readyState >= 2) {\n"
"      try {\n"
"        const w = 48;\n"
"        const h = Math.max(27, Math.min(85, Math.round(w * vh / vw)));\n"
"        backdropCanvas.width = w; backdropCanvas.height = h;\n"
"        const cx2 = backdropCanvas.getContext('2d');\n"
"        if (cx2) { cx2.drawImage(video, 0, 0, w, h); backdropDone = true; }\n"
"      } catch (e) { backdropDone = true; }\n"
"    }\n"
"    if (backdropImg) backdropImg.style.display = 'none';\n"
"    let mask = '';\n"
"    if (ch < 0.97) {\n"
"      const top = (1 - ch) / 2 * 100; const bot = 100 - top;\n"
"      const f = Math.min(3.2, top * 0.45 + 0.8);\n"
"      mask = 'linear-gradient(to bottom, transparent 0%, ' +\n"
"        'transparent ' + (top - f).toFixed(2) + '%, #000 ' +\n"
"        (top + f).toFixed(2) + '%, #000 ' + (bot - f).toFixed(2) +\n"
"        '%, transparent ' + (bot + f).toFixed(2) +\n"
"        '%, transparent 100%)';\n"
"    } else if (cw < 0.97) {\n"
"      const left = (1 - cw) / 2 * 100; const right = 100 - left;\n"
"      const f2 = Math.min(5, left * 0.45 + 1);\n"
"      mask = 'linear-gradient(to right, transparent 0%, ' +\n"
"        'transparent ' + (left - f2).toFixed(2) + '%, #000 ' +\n"
"        (left + f2).toFixed(2) + '%, #000 ' +\n"
"        (right - f2).toFixed(2) + '%, transparent ' +\n"
"        (right + f2).toFixed(2) + '%, transparent 100%)';\n"
"    }\n"
"    if (mask && mask !== backdropMask) {\n"
"      backdropMask = mask;\n"
"      video.style.setProperty('-webkit-mask-image', mask);\n"
"      video.style.setProperty('mask-image', mask);\n"
"    }\n"
"  };\n"
"  const tagFeed = (item, video) => {\n"
"    if (item) { /* React 复用元素:先清旧标签再重标,防旧文案残留 */\n"
"      candidates(item, '[data-id-dy-hide],[data-id-dy-meta]')\n"
"        .forEach((el) => {\n"
"          el.removeAttribute('data-id-dy-hide');\n"
"          el.removeAttribute('data-id-dy-meta');\n"
"        });\n"
"    }\n"
"    clearTags('data-id-dy-active');\n"
"    clearTags('data-id-dy-video-wrap');\n"
"    clearTags('data-id-dy-rail');\n"
"    clearTags('data-id-dy-meta');\n"
"    if (!item || !video) { clearBackdrop(); return; }\n"
"    video.dataset.idDyActive = '1';\n"
"    clearTags('data-id-dy-feedwrap');\n"
"    let fw = item;\n"
"    for (let i = 0; fw && fw !== document.body && i < 8;\n"
"         i++, fw = fw.parentElement) {\n"
"      const r = rectOf(fw);\n"
"      if (r && (r.left > 4 || r.width < innerWidth * 0.98)) {\n"
"        fw.dataset.idDyFeedwrap = '1';\n"
"      }\n"
"    }\n"
"    let n = video.parentElement;\n"
"    for (let i = 0; n && n !== item && i < 6; i++, n = n.parentElement) {\n"
"      n.dataset.idDyVideoWrap = '1';\n"
"    }\n"
"    const like = actionIn(item, 'like');\n"
"    const collect = actionIn(item, 'favorite');\n"
"    [like, collect].forEach((btn) => {\n"
"      let p = btn && btn.parentElement;\n"
"      for (let i = 0; p && p !== item && i < 5; i++, p = p.parentElement) {\n"
"        const r = rectOf(p);\n"
"        if (r && r.left > innerWidth * 0.68 && r.width < 150 &&\n"
"            r.height > 150) {\n"
"          p.dataset.idDyRail = '1';\n"
"          break;\n"
"        }\n"
"      }\n"
"    });\n"
"    /* 购物/同款标签隐藏;作者文案保留在原生底栏上方 */\n"
"    candidates(item, 'a,div,span').forEach((el) => {\n"
"      if (el.childElementCount > 6) return;\n"
"      const t = norm(el.textContent);\n"
"      if (t.length > 40) return;\n"
"      if (!/(购物|视频同款|同款|商品|橱窗)/.test(t)) return;\n"
"      const r = rectOf(el);\n"
"      if (!r || r.top < innerHeight * 0.45 || r.width > innerWidth * 0.85) {\n"
"        return;\n"
"      }\n"
"      let m = el;\n"
"      for (let i = 0; m && m !== item && i < 3; i++, m = m.parentElement) {\n"
"        const mr = rectOf(m);\n"
"        if (mr && mr.height < 90 && !m.querySelector('video')) {\n"
"          m.dataset.idDyHide = '1';\n"
"        }\n"
"      }\n"
"    });\n"
"    const meta = item.querySelector(\n"
"      '[data-e2e=\"video-desc\"],[data-e2e=\"feed-title\"],' +\n"
"      '.video-info-detail');\n"
"    let p = meta && meta.parentElement;\n"
"    for (let i = 0; p && p !== item && i < 5; i++, p = p.parentElement) {\n"
"      const r = rectOf(p);\n"
"      if (r && r.left < innerWidth * 0.35 && r.bottom > innerHeight * 0.55 &&\n"
"          r.width < innerWidth * 0.9) {\n"
"        p.dataset.idDyMeta = '1';\n"
"        candidates(p, 'span,div,time').forEach((el) => {\n"
"          if (el.childElementCount > 2) return;\n"
"          const t = norm(el.textContent);\n"
"          if (/^\\d{4}年\\d{1,2}月\\d{1,2}日$/.test(t) ||\n"
"              /^\\d{4}-\\d{2}-\\d{2}$/.test(t)) {\n"
"            el.dataset.idDyHide = '1';\n"
"          }\n"
"        });\n"
"        break;\n"
"      }\n"
"    }\n"
"    updateBackdrop(video, item);\n"
"  };\n"
"  const tagPage = () => {\n"
"    if (mode !== 'page') return;\n"
"    if (location.hostname === 'creator.douyin.com') {\n"
"      candidates(document, 'input[type=\"file\"]').forEach((i) => {\n"
"        const acc = i.getAttribute('accept') || '';\n"
"        if (!/image/.test(acc)) {\n"
"          i.setAttribute('accept',\n"
"            (acc ? acc + ',' : '') + 'image/*,video/*');\n"
"        }\n"
"      });\n"
"    }\n"
"    const mains = candidates(document, 'main,[role=\"main\"]');\n"
"    mains.forEach((el) => { el.dataset.idDyMain = '1'; });\n"
"    if (location.pathname.indexOf('/chat') !== 0) return;\n"
"    const conv = document.querySelector('[data-e2e=\"conversation-item\"]');\n"
"    const msg = document.querySelector('[data-e2e=\"msg-item-content\"]');\n"
"    let root = conv && msg && conv.closest('main,[role=\"main\"]');\n"
"    if (!root && conv) {\n"
"      root = conv.parentElement;\n"
"      for (let i = 0; root && i < 6; i++, root = root.parentElement) {\n"
"        const r = rectOf(root);\n"
"        if (r && r.width > innerWidth * 0.9 &&\n"
"            r.height > innerHeight * 0.55) break;\n"
"      }\n"
"    }\n"
"    if (root) root.dataset.idDyChatRoot = '1';\n"
"    const paneOf = (el) => {\n"
"      let n = el;\n"
"      for (let i = 0; n && n !== root && i < 8; i++, n = n.parentElement) {\n"
"        const r = rectOf(n);\n"
"        if (r && r.height > innerHeight * 0.45 && r.width > 180) return n;\n"
"      }\n"
"      return el && el.parentElement;\n"
"    };\n"
"    const list = paneOf(conv);\n"
"    const pane = paneOf(msg);\n"
"    if (list) list.dataset.idDyChatList = '1';\n"
"    if (pane && pane !== list) pane.dataset.idDyChatPane = '1';\n"
"    document.documentElement.dataset.idDyChat =\n"
"      chatPaneOpen && pane ? 'pane' : 'list';\n"
"  };\n"
"\n"
"  const dialogKind = (el) => {\n"
"    const t = textOf(el).toLowerCase();\n"
"    const e2e = (el.getAttribute('data-e2e') || '').toLowerCase();\n"
"    const cls = String(el.className || '').toLowerCase();\n"
"    if (e2e.includes('comment') || cls.includes('comment')) return 'comments';\n"
"    if (e2e.includes('share') || cls.includes('share')) return 'share';\n"
"    if (e2e.includes('login') || cls.includes('login')) return 'login';\n"
"    if (e2e === 'im-dialog') return 'message';\n"
"    if (/全部评论|说点什么|评论/.test(t)) return 'comments';\n"
"    if (/分享到|复制链接/.test(t)) return 'share';\n"
"    if (/验证码登录|扫码登录|手机号登录/.test(t)) return 'login';\n"
"    if (/消息列表/.test(t)) return 'message';\n"
"    return 'generic';\n"
"  };\n"
"  const findDialog = () => {\n"
"    const els = candidates(document,\n"
"      '[data-e2e=\"im-dialog\"],[role=\"dialog\"],[aria-modal=\"true\"],' +\n"
"      '[data-e2e*=\"comment\"],[data-e2e*=\"share\"],[data-e2e*=\"login\"],' +\n"
"      '[class*=\"comment\" i],[class*=\"share-panel\" i],' +\n"
"      '[class*=\"login-panel\" i],[class*=\"drawer\" i]')\n"
"      .filter((el) => {\n"
"        const r = rectOf(el);\n"
"        return r && r.width > innerWidth * 0.55 &&\n"
"          r.height > innerHeight * 0.18;\n"
"      });\n"
"    const vis = els.filter((el) => visible(el, 40));\n"
"    vis.sort((a, b) => {\n"
"      const ra = rectOf(a), rb = rectOf(b);\n"
"      return (rb.width * rb.height) - (ra.width * ra.height);\n"
"    });\n"
"    return vis[0] || null;\n"
"  };\n"
"  const tagDialog = () => {\n"
"    if (!panelKind && mode !== 'panel' &&\n"
"        !document.querySelector(\n"
"          '[role=\"dialog\"],[aria-modal=\"true\"],[data-e2e=\"im-dialog\"],' +\n"
"          '[data-e2e*=\"comment\"],[class*=\"comment\" i]')) {\n"
"      return null; /* 无面板迹象不做全量 findDialog 扫描 */\n"
"    }\n"
"    clearTags('data-id-dy-dialog');\n"
"    const d = findDialog();\n"
"    panelKind = d ? dialogKind(d) : '';\n"
"    if (d && !official) d.dataset.idDyDialog = panelKind;\n"
"    if (d && mode === 'feed') setMode('panel');\n"
"    if (!d && mode === 'panel') setMode(routeMode());\n"
"    return d;\n"
"  };\n"
"\n"
"  /* artworkStable446:网页视频默认只给系统标题「抖音」无封面;\n"
"     把当前条文案/作者/poster 写进 Media Session,锁屏/控制中心\n"
"     才有封面。poster 缺失用抖音 favicon 占位,不留空白方块。 */\n"
"  let lastMediaSig446 = '';\n"
"  let mediaYield446 = false;\n"
"  const clearMediaSession446 = () => {\n"
"    mediaSuppress461 = true; /* 清后不立刻重发,等真播放再发布 */\n"
"    try {\n"
"      if (!('mediaSession' in navigator)) return;\n"
"      navigator.mediaSession.metadata = null;\n"
"      navigator.mediaSession.playbackState = 'none';\n"
"      lastMediaSig446 = '';\n"
"    } catch (e) {}\n"
"  };\n"
"  const updateMediaSession446 = (video, item) => {\n"
"    try {\n"
"      if (!('mediaSession' in navigator) || !window.MediaMetadata) return;\n"
"      /* 音乐在播时抖音不发布 Now Playing,不抢控制中心/锁屏 */\n"
"      if (mediaYield446) { clearMediaSession446(); return; }\n"
"      if (!video || video.paused || video.ended ||\n"
"          document.visibilityState !== 'visible' ||\n"
"          mode === 'page') {\n"
"        if (!mediaSuppress461) clearMediaSession446();\n"
"        return;\n"
"      }\n"
"      mediaSuppress461 = false;\n"
"      const pickText = (sel) => {\n"
"        const el = item && item.querySelector(sel);\n"
"        const t = el ? textOf(el).trim() : '';\n"
"        return t && t.length <= 160 ? t : '';\n"
"      };\n"
"      const title = pickText('[data-e2e=\"video-desc\"],[data-e2e=\"feed-title\"],[class*=\"video-desc\"],[class*=\"desc\"]') || '抖音';\n"
"      const artist = pickText('[data-e2e=\"feed-author-name\"],[data-e2e=\"author-name\"],[class*=\"author-name\"]') || '抖音';\n"
"      let poster = video.poster || video.getAttribute('poster') || '';\n"
"      if (!poster && item) {\n"
"        const imgs = candidates(item, 'img');\n"
"        for (const img of imgs) {\n"
"          const src = img.currentSrc || img.src || img.getAttribute('data-src') || '';\n"
"          if (/douyinpic\\.com|byteimg\\.com/.test(src)) { poster = src; break; }\n"
"          if (!poster && /^https?:/.test(src)) poster = src;\n"
"        }\n"
"      }\n"
"      if (!poster) {\n"
"        const og = document.querySelector('meta[property=\"og:image\"]');\n"
"        poster = (og && og.getAttribute('content')) || '';\n"
"      }\n"
"      const artwork = poster\n"
"        ? [{ src: poster, sizes: '512x512', type: 'image/jpeg' }]\n"
"        : [{ src: 'https://www.douyin.com/favicon.ico', sizes: '64x64', type: 'image/x-icon' }];\n"
"      const sig = title + '|' + artist + '|' + artwork[0].src;\n"
"      if (sig !== lastMediaSig446) {\n"
"        lastMediaSig446 = sig;\n"
"        navigator.mediaSession.metadata = new MediaMetadata({\n"
"          title: title, artist: artist, album: '抖音', artwork: artwork\n"
"        });\n"
"      }\n"
"      navigator.mediaSession.playbackState =\n"
"        (!video.paused && !video.ended) ? 'playing' : 'paused';\n"
"      if (video.duration > 0 && isFinite(video.duration) &&\n"
"          navigator.mediaSession.setPositionState) {\n"
"        try {\n"
"          navigator.mediaSession.setPositionState({\n"
"            duration: video.duration,\n"
"            playbackRate: video.playbackRate || 1,\n"
"            position: Math.min(video.currentTime || 0, video.duration)\n"
"          });\n"
"        } catch (e) {}\n"
"      }\n"
"    } catch (e) {}\n"
"  };\n"
"  try {\n"
"    if ('mediaSession' in navigator &&\n"
"        navigator.mediaSession.setActionHandler) {\n"
"      navigator.mediaSession.setActionHandler('play', () => {\n"
"        userPaused = false; schedule(false);\n"
"      });\n"
"      navigator.mediaSession.setActionHandler('pause', () => {\n"
"        userPaused = true;\n"
"        candidates(document, 'video').forEach((v) => {\n"
"          try { v.pause(); } catch (e) {}\n"
"        });\n"
"        clearMediaSession446();\n"
"      });\n"
"    }\n"
"  } catch (e) {}\n"
"  let lastEmitAt = 0;\n"
"  const emitState = (force) => {\n"
"    const emitNow = Date.now();\n"
"    if (!force && emitNow - lastEmitAt < 400) return null;\n"
"    lastEmitAt = emitNow;\n"
"    const video = mode === 'page' ? null : activeVideo();\n"
"    const item = feedItemOf(video);\n"
"    const ident = videoIdentity(item, video);\n"
"    const state = {\n"
"      ready: !!(video || mode === 'page' || panelKind),\n"
"      mode: mode,\n"
"      panel: panelKind,\n"
"      login: loginState(),\n"
"      playing: !!(video && !video.paused && !video.ended),\n"
"      videoId: ident.id,\n"
"      videoUrl: ident.url,\n"
"      route: location.pathname || '/',\n"
"      href: location.href,\n"
"      navSeq: navSeq461,\n"
"      muted: !!(video && (video.muted || video.volume === 0))\n"
"    };\n"
"    updateMediaSession446(video, item);\n"
"    const sig = JSON.stringify(state);\n"
"    if (force || sig !== lastStateSig) {\n"
"      lastStateSig = sig;\n"
"      post('state', state);\n"
"    }\n"
"    return state;\n"
"  };\n"
"\n"
"  const ensureRecommend = () => {\n"
"    if (official || location.hostname !== 'www.douyin.com') return;\n"
"    if (location.pathname.indexOf('/follow') === 0) return;\n"
"    if (location.pathname.indexOf('/jingxuan') === 0) {\n"
"      /* 主动进精选(菜单 page 意图)不纠正;推荐流被导回精选才\n"
"         点导航「推荐」进流,不整页 load ?recommend=1 重载循环。\n"
"         导航未渲染时延迟重找几次,找不到就停在精选不硬跳。\n"
"         30s 内只纠一轮,防反复横跳 */\n"
"      let intent = '';\n"
"      let intentAt = 0;\n"
"      try {\n"
"        intent = sessionStorage.getItem('idDyIntent') || '';\n"
"        intentAt = Number(sessionStorage.getItem('idDyIntentAt') || 0);\n"
"      } catch (e) {}\n"
"      /* intent 残留461:page 意图只认 10 分钟内主动进精选,\n"
"         过期/无时间戳的旧残留清除后照常纠正回推荐 */\n"
"      if (intent === 'page' && intentAt &&\n"
"          Date.now() - intentAt < 600000) return;\n"
"      if (intent === 'page') {\n"
"        try { sessionStorage.removeItem('idDyIntent');\n"
"          sessionStorage.removeItem('idDyIntentAt'); } catch (e) {}\n"
"      }\n"
"      if (Date.now() - recommendFixAt < 30000) return;\n"
"      recommendFixAt = Date.now();\n"
"      let tries = 0;\n"
"      const goRec = () => {\n"
"        if (location.pathname.indexOf('/jingxuan') !== 0) return;\n"
"        const rec = globalAction('recommend');\n"
"        if (rec) { clickEl(rec); return; }\n"
"        if (++tries < 4) { setTimeout(goRec, 800); return; }\n"
"        /* 精选兜底461:导航「推荐」始终找不到不再停精选,\n"
"           整页跳推荐一次;60s 内只兜底一次防重载循环 */\n"
"        let fbAt = 0;\n"
"        try { fbAt = Number(sessionStorage.getItem(\n"
"          'idDyRecFallbackAt') || 0); } catch (e) {}\n"
"        if (Date.now() - fbAt < 60000) return;\n"
"        try { sessionStorage.setItem('idDyRecFallbackAt',\n"
"          String(Date.now())); } catch (e) {}\n"
"        location.replace('https://www.douyin.com/?recommend=1');\n"
"      };\n"
"      goRec();\n"
"      return;\n"
"    }\n"
"    const hasFeed = document.querySelector(\n"
"      '#slidelist [data-e2e=\"feed-item\"],.page-recommend-container');\n"
"    if (hasFeed) recommendAttempts = 0; /* 成功后重置,不终身停网格 */\n"
"    const waterfall = document.querySelector(\n"
"      'div[class*=\"waterfall-videoCardContainer\"],[class*=\"waterfall\"]');\n"
"    if (!hasFeed && waterfall && location.pathname === '/') {\n"
"      const rec = globalAction('recommend');\n"
"      if (rec && recommendAttempts < 2) {\n"
"        recommendAttempts++;\n"
"        clickEl(rec);\n"
"      }\n"
"    }\n"
"  };\n"
"\n"
"  /* layout 增量/节流:mutation 高频时只做轻量检查(活动视频/\n"
"     状态上报节流),chrome 标记/面板/整页标记只在路由/面板/\n"
"     条目变化时全扫,不再每帧全文档扫描+getComputedStyle */\n"
"  let scheduled = false;\n"
"  let scheduledFull = false;\n"
"  let lastRoute = '';\n"
"  let lastTaggedItem = null;\n"
"  let lastTaggedVideo = null;\n"
"  const bindVideo = (video) => {\n"
"    if (!video || video.__idDyBound) return;\n"
"    video.__idDyBound = true;\n"
"    try {\n"
"      video.setAttribute('playsinline', '');\n"
"      video.setAttribute('webkit-playsinline', '');\n"
"      video.playsInline = true;\n"
"      video.removeAttribute('controls');\n"
"      video.disablePictureInPicture = true;\n"
"      video.disableRemotePlayback = true;\n"
"    } catch (e) {}\n"
"    video.addEventListener('webkitbeginfullscreen', () => {\n"
"      try { video.webkitExitFullscreen(); } catch (e) {}\n"
"    });\n"
"    video.addEventListener('timeupdate', () => {\n"
"      if (video.dataset.idDyActive !== '1') return; /* 旧条不串进度 */\n"
"      const now = Date.now();\n"
"      if (now - lastProgressAt < 500) return;\n"
"      lastProgressAt = now;\n"
"      if (video.duration > 0 && isFinite(video.duration)) {\n"
"        post('progress', {\n"
"          value: Math.max(0, Math.min(1,\n"
"            video.currentTime / video.duration))\n"
"        });\n"
"      }\n"
"    }, { passive: true });\n"
"    ['loadedmetadata', 'canplay'].forEach((name) => {\n"
"      video.addEventListener(name, () => {\n"
"        if (video.dataset.idDyActive === '1') {\n"
"          updateBackdrop(video, feedItemOf(video));\n"
"        }\n"
"      }, { passive: true });\n"
"    });\n"
"    video.addEventListener('play', () => {\n"
"      /* 双播守卫:任一视频起播,非活动条立刻暂停(含广告/预览) */\n"
"      if (mode === 'feed' || mode === 'panel') {\n"
"        const act = activeVideo();\n"
"        candidates(document, 'video').forEach((v) => {\n"
"          if (v !== act && !v.paused) {\n"
"            suppressPauseMark461++;\n"
"            try { v.pause(); } catch (e) {}\n"
"            setTimeout(() => suppressPauseMark461--, 50);\n"
"          }\n"
"        });\n"
"        if (act && userGesture461 && (act.muted || act.volume === 0)) {\n"
"          try { act.muted = false; act.volume = 1; } catch (e) {}\n"
"        }\n"
"      }\n"
"      emitState(true);\n"
"      if (video.dataset.idDyActive === '1') {\n"
"        updateBackdrop(video, feedItemOf(video));\n"
"      }\n"
"    }, { passive: true });\n"
"    video.addEventListener('pause', () => {\n"
"      /* 页面内暂停活动条=用户暂停,layout 不再立刻复活 */\n"
"      if (video.dataset.idDyActive === '1' &&\n"
"          !suppressPauseMark461 && mode === 'feed' &&\n"
"          document.visibilityState === 'visible') userPaused = true;\n"
"      emitState(true);\n"
"    }, { passive: true });\n"
"    ['ended', 'error', 'stalled'].forEach((name) => {\n"
"      video.addEventListener(name, () => {\n"
"        if (video.dataset.idDyActive !== '1') return;\n"
"        post('progress', { value: 0 });\n"
"        if (name !== 'ended' && !userPaused &&\n"
"            document.visibilityState === 'visible') {\n"
"          setTimeout(() => {\n"
"            try {\n"
"              const pr = video.play && video.play();\n"
"              if (pr && pr.catch) pr.catch(() => {});\n"
"            } catch (e) {}\n"
"          }, 800);\n"
"        }\n"
"        emitState(true);\n"
"      }, { passive: true });\n"
"    });\n"
"  };\n"
"  const layout = (full) => {\n"
"    scheduled = false;\n"
"    installStyle();\n"
"    const route = location.pathname || '/';\n"
"    const routeChanged = route !== lastRoute;\n"
"    if (routeChanged) {\n"
"      lastRoute = route;\n"
"      if (route.indexOf('/jingxuan') !== 0) {\n"
"        try { /* 离开精选即清 page 意图,不残留到下次推荐 */\n"
"          if (sessionStorage.getItem('idDyIntent') === 'page') {\n"
"            sessionStorage.removeItem('idDyIntent');\n"
"            sessionStorage.removeItem('idDyIntentAt');\n"
"          }\n"
"        } catch (e) {}\n"
"      }\n"
"      chromeDirty = true;\n"
"      full = true;\n"
"      viewport(); /* 路由/host 变化才校 viewport,不重置缩放 */\n"
"    }\n"
"    if (!official && mode !== 'panel') setMode(routeMode());\n"
"    const video = mode === 'page' ? null : activeVideo();\n"
"    const item = feedItemOf(video);\n"
"    const itemChanged = item !== lastTaggedItem ||\n"
"      video !== lastTaggedVideo;\n"
"    if (full) {\n"
"      if (routeChanged ||\n"
"          location.pathname.indexOf('/jingxuan') === 0) {\n"
"        ensureRecommend();\n"
"      }\n"
"      /* 边栏全扫只在路由变/chrome 结构变时;播放中 feed-item\n"
"         mutation 不再触发 exactTextEl 六词全文档扫描 */\n"
"      if (routeChanged || chromeDirty) tagDesktopChrome();\n"
"      if (panelKind || document.querySelector(\n"
"          '[role=\"dialog\"],[aria-modal=\"true\"],' +\n"
"          '[data-e2e=\"im-dialog\"],[data-e2e*=\"comment\"],' +\n"
"          '[class*=\"comment\" i]')) tagDialog();\n"
"    }\n"
"    if (itemChanged || routeChanged) {\n"
"      if (mode === 'feed' || mode === 'panel') {\n"
"        tagFeed(item, video);\n"
"        post('progress', { value: 0 }); /* 切条进度不留上一条 */\n"
"        const srcNow = video ? (video.currentSrc || video.src || '') : '';\n"
"        if (srcNow && srcNow !== lastVideoSrc461) {\n"
"          lastVideoSrc461 = srcNow;\n"
"          backdropDone = false; /* React 复用:新源重取垫底帧 */\n"
"        }\n"
"        /* 预载按距视口中心排序:真邻居预载,远条卸载防内存单调涨 */\n"
"        const vids = candidates(document, 'video').map((v) => {\n"
"          const r = rectOf(v);\n"
"          const d = r ? Math.abs((r.top + r.bottom) / 2 -\n"
"            innerHeight / 2) : 1e9;\n"
"          return { v: v, d: d };\n"
"        }).sort((a, b) => a.d - b.d);\n"
"        vids.forEach((x, idx) => {\n"
"          const v = x.v;\n"
"          try {\n"
"            v.setAttribute('playsinline', '');\n"
"            v.setAttribute('webkit-playsinline', '');\n"
"            v.playsInline = true;\n"
"          } catch (e) {}\n"
"          bindVideo(v);\n"
"          if (v !== video) {\n"
"            if (!v.paused) {\n"
"              suppressPauseMark461++;\n"
"              try { v.pause(); } catch (e) {}\n"
"              setTimeout(() => suppressPauseMark461--, 50);\n"
"            }\n"
"            try {\n"
"              v.preload = idx <= 2 ? 'metadata' : 'none';\n"
"            } catch (e) {}\n"
"            if (idx > 6 && x.d > innerHeight * 3 &&\n"
"                v.getAttribute('src')) {\n"
"              try {\n"
"                v.removeAttribute('src');\n"
"                v.load();\n"
"              } catch (e) {}\n"
"            }\n"
"          }\n"
"        });\n"
"        /* 同源 iframe 视频一并受控(跨源靠原生 suspend) */\n"
"        candidates(document, 'iframe').forEach((f) => {\n"
"          try {\n"
"            const d = f.contentDocument;\n"
"            if (d) d.querySelectorAll('video').forEach((v) => {\n"
"              if (!v.paused) v.pause();\n"
"            });\n"
"          } catch (e) {}\n"
"        });\n"
"      } else {\n"
"        clearBackdrop();\n"
"        tagPage();\n"
"        clearMediaSession446();\n"
"        candidates(document, 'video').forEach((v) => {\n"
"          /* 官方界面用户点播不暂停;精选网格预览/整页预览暂停防叠声 */\n"
"          if (official) return;\n"
"          if (location.hostname !== 'creator.douyin.com' && !v.paused) {\n"
"            suppressPauseMark461++;\n"
"            try { v.pause(); } catch (e) {}\n"
"            setTimeout(() => suppressPauseMark461--, 50);\n"
"          }\n"
"        });\n"
"      }\n"
"      lastTaggedItem = item;\n"
"      lastTaggedVideo = video;\n"
"    }\n"
"    if (video && mode === 'feed' && !userPaused &&\n"
"        document.visibilityState === 'visible' && video.paused) {\n"
"      if (userGesture461 && (video.muted || video.volume === 0)) {\n"
"        try { video.muted = false; video.volume = 1; } catch (e) {}\n"
"      }\n"
"      const pr = video.play && video.play();\n"
"      if (pr && pr.catch) pr.catch(() => {});\n"
"    }\n"
"    emitState(false);\n"
"  };\n"
"  let lastFullAt461 = 0;\n"
"  const schedule = (full) => {\n"
"    if (full) scheduledFull = true;\n"
"    if (scheduled) return;\n"
"    scheduled = true;\n"
"    const run = () => {\n"
"      const f = scheduledFull;\n"
"      scheduledFull = false;\n"
"      if (f) lastFullAt461 = Date.now();\n"
"      layout(f);\n"
"    };\n"
"    /* 全量 layout 最多约 8 次/秒,播放中 mutation 不尖峰卡顿 */\n"
"    if (scheduledFull && Date.now() - lastFullAt461 < 120) {\n"
"      setTimeout(() => requestAnimationFrame(run), 120);\n"
"    } else requestAnimationFrame(run);\n"
"  };\n"
"\n"
"  const heart = (x, y) => {\n"
"    const el = document.createElement('div');\n"
"    el.className = 'id-dy-heart';\n"
"    el.textContent = '♥';\n"
"    el.style.left = x + 'px';\n"
"    el.style.top = y + 'px';\n"
"    document.documentElement.appendChild(el);\n"
"    setTimeout(() => el.remove(), 760);\n"
"  };\n"
"  const isLiked = (item) => {\n"
"    const btn = actionIn(item, 'like');\n"
"    if (!btn) return false;\n"
"    const state = btn.getAttribute('data-e2e-state') ||\n"
"      (btn.querySelector('[data-e2e-state]') || {}).getAttribute &&\n"
"      btn.querySelector('[data-e2e-state]').getAttribute('data-e2e-state');\n"
"    return state === 'is-digged' ||\n"
"      btn.getAttribute('aria-pressed') === 'true' ||\n"
"      /(^|\\s)(active|liked|is-digged)(\\s|$)/i.test(btn.className || '');\n"
"  };\n"
"  /* 点击验证:派发 click 成功不算成功,短时验证面板出现/\n"
"     状态变化/路由变化,未验证报 unconfirmed 走原生兜底。\n"
"     异步结果经 cmdResult{gen,name,result} 回原生,同步命令\n"
"     仍直接返回。验证超时短(≤1.1s)不卡手势。 */\n"
"  const verify = (gen, name, check, timeout, cb) => {\n"
"    const t0 = Date.now();\n"
"    const finish = (r) => {\n"
"      if (cb) cb(r);\n"
"      else if (gen) post('cmdResult', { gen: gen, name: name, result: r });\n"
"      schedule(true);\n"
"    };\n"
"    const tick = () => {\n"
"      let r = '';\n"
"      try { r = check() || ''; } catch (e) {}\n"
"      if (r) { finish(r); return; }\n"
"      if (Date.now() - t0 >= timeout) { finish('unconfirmed'); return; }\n"
"      setTimeout(tick, 90);\n"
"    };\n"
"    setTimeout(tick, 120);\n"
"    return 'pending';\n"
"  };\n"
"  const actionState = (btn) => {\n"
"    if (!btn) return '';\n"
"    const inner = btn.querySelector &&\n"
"      btn.querySelector('[data-e2e-state]');\n"
"    return [\n"
"      btn.getAttribute('aria-pressed') || '',\n"
"      btn.getAttribute('data-e2e-state') ||\n"
"        (inner && inner.getAttribute('data-e2e-state')) || '',\n"
"      String(btn.className || ''),\n"
"      norm(btn.textContent).slice(0, 40)\n"
"    ].join('|');\n"
"  };\n"
"  const actionMarked = (btn) => {\n"
"    if (!btn) return false;\n"
"    return btn.getAttribute('aria-pressed') === 'true' ||\n"
"      /(active|liked|collected|is-digged|is-collected|selected)/i\n"
"        .test(actionState(btn));\n"
"  };\n"
"  /* 上传/草稿守卫:扫相关区域(主区/表单/弹窗/上传容器),\n"
"     不全页乱扫;已选文件/进度条/草稿字段都算未发布草稿 */\n"
"  const uploadBusy = () => {\n"
"    const creator = location.hostname === 'creator.douyin.com';\n"
"    const path = location.pathname || '';\n"
"    if (!creator && !/upload|publish/.test(path)) return false;\n"
"    const files = candidates(document, 'input[type=\"file\"]');\n"
"    if (files.some((i) => i.files && i.files.length)) return true;\n"
"    const bars = candidates(document, '[role=\"progressbar\"],progress');\n"
"    if (bars.some((b) => {\n"
"      if (!visible(b, 4)) return false;\n"
"      const now = Number(b.getAttribute &&\n"
"        b.getAttribute('aria-valuenow'));\n"
"      const max = Number(b.getAttribute &&\n"
"        b.getAttribute('aria-valuemax'));\n"
"      if (isFinite(now) && isFinite(max) && max > 0) return now < max;\n"
"      return b.value !== undefined && b.max !== undefined &&\n"
"        b.value < b.max; /* 无数值普通 progressbar 不误拦 */\n"
"    })) return true;\n"
"    const scopes = candidates(document,\n"
"      'main,[role=\"main\"],form,[role=\"dialog\"],' +\n"
"      '[class*=\"upload\" i],[class*=\"publish\" i]').slice(0, 8);\n"
"    const re = new RegExp(\n"
"      '正在上传|上传中|上传进度|等待上传|正在发布|发布中|转码中|' +\n"
"      '草稿未发布|未发布草稿|草稿未保存|已选文件|文件已选|' +\n"
"      '已选择.{0,8}文件|上传失败|' +\n"
"      '(上传|发布|视频|作品).{0,6}处理中|处理中.{0,6}(上传|发布)');\n"
"    let scanned = 0;\n"
"    for (const scope of scopes) {\n"
"      const t = norm(scope.textContent).slice(0, 6000);\n"
"      scanned += t.length;\n"
"      if (re.test(t)) return true;\n"
"      if (scanned > 24000) break;\n"
"    }\n"
"    if (/upload|publish/.test(path)) {\n"
"      const fields = candidates(document,\n"
"        'main input[type=\"text\"],main textarea,' +\n"
"        '[role=\"main\"] input[type=\"text\"],[role=\"main\"] textarea')\n"
"        .slice(0, 12);\n"
"      const draft = fields.some((f) => {\n"
"        const ph = (f.getAttribute('placeholder') || '') +\n"
"          (f.getAttribute('aria-label') || '');\n"
"        /* 只认用户真改过的字段,预填标题不算草稿 */\n"
"        return dirtyFields461.has(f) && visible(f, 20) &&\n"
"          !/搜索|search/i.test(ph) && norm(f.value).length >= 2;\n"
"      });\n"
"      if (draft) return true;\n"
"    }\n"
"    return false;\n"
"  };\n"
"  let pendingLeave = null;\n"
"  let leaveBypass = false;\n"
"  const command = (name, gen, cb) => {\n"
"    const video = activeVideo();\n"
"    const item = feedItemOf(video);\n"
"    if (name === 'refresh') {\n"
"      chromeDirty = true;\n"
"      loginCacheAt = 0;\n"
"      schedule(true);\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'pause') {\n"
"      userPaused = true;\n"
"      suppressPauseMark461++;\n"
"      candidates(document, 'video').forEach((v) => {\n"
"        try { v.pause(); } catch (e) {}\n"
"      });\n"
"      setTimeout(() => suppressPauseMark461--, 80);\n"
"      clearMediaSession446();\n"
"      emitState(true);\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'mediaYield') {\n"
"      mediaYield446 = true;\n"
"      clearMediaSession446();\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'mediaResume') {\n"
"      mediaYield446 = false;\n"
"      emitState(true);\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'resume') {\n"
"      userPaused = false;\n"
"      const tryPlay461 = () => {\n"
"        if (userPaused || mode !== 'feed') return;\n"
"        const v = activeVideo();\n"
"        if (v && v.paused) {\n"
"          if (v.muted || v.volume === 0) {\n"
"            try { v.muted = false; v.volume = 1; } catch (e) {}\n"
"          }\n"
"          const pr = v.play && v.play();\n"
"          if (pr && pr.catch) pr.catch(() => {});\n"
"        }\n"
"        schedule(false);\n"
"      };\n"
"      tryPlay461();\n"
"      /* 返回/复用 resume 重试461:goBack/unsuspend 后视频未就绪\n"
"         时单次 play 必落空,0.6/1.5/3s 复查补播(用户暂停即停) */\n"
"      [600, 1500, 3000].forEach((ms) => setTimeout(() => {\n"
"        const v = activeVideo();\n"
"        if (!v || v.paused) tryPlay461();\n"
"      }, ms));\n"
"      return video ? 'ok' : 'missing';\n"
"    }\n"
"    if (name === 'like' || name === 'likeOnly' ||\n"
"        name === 'favorite' || name === 'follow') {\n"
"      const kind = name === 'likeOnly' ? 'like' : name;\n"
"      if (name === 'likeOnly' && isLiked(item)) return 'already';\n"
"      const btn = actionIn(item, kind);\n"
"      if (!btn) return 'missing';\n"
"      if (loginState() === 0 && kind !== 'like') return 'login';\n"
"      const beforeLiked = isLiked(item);\n"
"      const beforeState = actionState(btn);\n"
"      const beforeMarked = actionMarked(btn);\n"
"      if (!clickEl(btn)) return 'missing';\n"
"      return verify(gen, name, () => {\n"
"        if (kind === 'like') {\n"
"          const d0 = findDialog();\n"
"          if (d0 && dialogKind(d0) === 'login') return 'login';\n"
"          const nowLiked = isLiked(item);\n"
"          if (name === 'likeOnly') return nowLiked ? 'ok' : '';\n"
"          return nowLiked !== beforeLiked ? 'ok' : '';\n"
"        }\n"
"        const nowBtn = actionIn(item, kind) || btn;\n"
"        if (kind === 'follow' &&\n"
"            /已关注|互相关注/.test(norm(nowBtn.textContent)) &&\n"
"            !/已关注|互相关注/.test(beforeState)) return 'ok';\n"
"        if (actionMarked(nowBtn) !== beforeMarked) return 'ok';\n"
"        if (actionState(nowBtn) !== beforeState) return 'ok';\n"
"        const d = findDialog();\n"
"        if (d && dialogKind(d) === 'login') return 'login';\n"
"        return '';\n"
"      }, 900, cb);\n"
"    }\n"
"    if (name === 'comment' || name === 'share') {\n"
"      const btn = actionIn(item, name);\n"
"      if (!btn) return 'missing';\n"
"      const beforeRoute = location.pathname;\n"
"      if (!clickEl(btn)) return 'missing';\n"
"      const want = name === 'comment' ? 'comments' : 'share';\n"
"      return verify(gen, name, () => {\n"
"        const d = findDialog();\n"
"        if (d) {\n"
"          const k = dialogKind(d);\n"
"          if (k === want) return 'ok';\n"
"          if (k === 'login') return 'login';\n"
"          /* 无关弹窗不算成功,继续等真面板 */\n"
"        }\n"
"        if (panelKind === want) return 'ok';\n"
"        return '';\n"
"      }, 1100, cb);\n"
"    }\n"
"    if (name === 'login' || name === 'message' ||\n"
"        name === 'search' || name === 'profile' || name === 'publish') {\n"
"      const btn = globalAction(name);\n"
"      if (!btn) return 'missing';\n"
"      const beforeRoute = location.pathname;\n"
"      if (!clickEl(btn)) return 'missing';\n"
"      return verify(gen, name, () => {\n"
"        const d = findDialog();\n"
"        if (name === 'login') {\n"
"          if (d && dialogKind(d) === 'login') return 'ok';\n"
"          if (/login|passport|signin|sign-in/.test(location.pathname)) {\n"
"            return 'ok';\n"
"          }\n"
"          const pwd = candidates(document,\n"
"            'input[type=\"password\"],input[type=\"tel\"]');\n"
"          if (pwd.some((i) => visible(i, 40))) return 'ok';\n"
"          return '';\n"
"        }\n"
"        const p = location.pathname;\n"
"        if (name === 'message' && p.indexOf('/chat') === 0) return 'ok';\n"
"        if (name === 'search' && p.indexOf('/search') === 0) return 'ok';\n"
"        if (name === 'profile' && /\\/user\\//.test(p)) return 'ok';\n"
"        if (name === 'publish' &&\n"
"            (location.hostname === 'creator.douyin.com' ||\n"
"             /upload|publish/.test(p))) return 'ok';\n"
"        if (d && dialogKind(d) === 'login') return 'login';\n"
"        if (p !== beforeRoute && name === 'message') return '';\n"
"        return '';\n"
"      }, 1100, cb);\n"
"    }\n"
"    if (name === 'closePanel') {\n"
"      const d = findDialog();\n"
"      if (!d) { panelKind = ''; return 'ok'; }\n"
"      const close = semanticEl(d, ['关闭', 'close', '×', '✕']) ||\n"
"        exactTextEl(d, ['×', '✕', '关闭']);\n"
"      if (close) clickEl(clickableAncestor(close, d));\n"
"      document.dispatchEvent(new KeyboardEvent('keydown', {\n"
"        key: 'Escape', code: 'Escape', bubbles: true\n"
"      }));\n"
"      /* 关面板验证:面板真消失才 ok,没关掉报 unconfirmed */\n"
"      return verify(gen, name, () => {\n"
"        const now = findDialog();\n"
"        if (!now || !visible(now, 40)) {\n"
"          panelKind = '';\n"
"          if (mode === 'panel') setMode(routeMode());\n"
"          return 'ok';\n"
"        }\n"
"        return '';\n"
"      }, 900, cb);\n"
"    }\n"
"    if (name === 'author') {\n"
"      const a = item && item.querySelector(\n"
"        'a[href*=\"/user/\"]:not([href*=\"/user/self\"])');\n"
"      if (!a) return 'missing';\n"
"      const beforeRoute = location.pathname;\n"
"      if (!clickEl(a)) return 'missing';\n"
"      return verify(gen, name, () =>\n"
"        /\\/user\\//.test(location.pathname) &&\n"
"        location.pathname !== beforeRoute ? 'ok' : '', 1100, cb);\n"
"    }\n"
"    if (name === 'chatBack') {\n"
"      if (chatPaneOpen) {\n"
"        chatPaneOpen = false;\n"
"        schedule(true);\n"
"        return 'ok';\n"
"      }\n"
"      return 'missing';\n"
"    }\n"
"    if (name === 'official') {\n"
"      official = true;\n"
"      try { sessionStorage.setItem('idDyOfficial', '1'); } catch (e) {}\n"
"      clearBackdrop();\n"
"      chromeDirty = true;\n"
"      setMode('official');\n"
"      schedule(true);\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'immersive') {\n"
"      official = false;\n"
"      try { sessionStorage.removeItem('idDyOfficial'); } catch (e) {}\n"
"      chromeDirty = true;\n"
"      setMode(routeMode());\n"
"      /* 官方精选纠正461:官方界面停在精选时退出沉浸,\n"
"         intent 非主动精选则纠正回推荐,不卡精选整页 */\n"
"      ensureRecommend();\n"
"      schedule(true);\n"
"      [600].forEach((ms) => setTimeout(() => {\n"
"        if (!official) { chromeDirty = true; schedule(true); }\n"
"      }, ms));\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'checkLeave') {\n"
"      return uploadBusy() ? 'busy' : 'ok';\n"
"    }\n"
"    if (name === 'leaveProceed') {\n"
"      const pending = pendingLeave;\n"
"      pendingLeave = null;\n"
"      if (!pending) return 'missing';\n"
"      leaveBypass = true;\n"
"      setTimeout(() => { leaveBypass = false; }, 800);\n"
"      if (pending.href) location.href = pending.href;\n"
"      else if (pending.el) clickEl(pending.el);\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'leaveCancel') {\n"
"      pendingLeave = null;\n"
"      return 'ok';\n"
"    }\n"
"    if (name === 'state') {\n"
"      emitState(true);\n"
"      return 'ok';\n"
"    }\n"
"    return 'missing';\n"
"  };\n"
"\n"
"  let touch = null;\n"
"  let lastTap = null;\n"
"  let singleTimer = 0;\n"
"  let longTimer = 0;\n"
"  const interactiveTarget = (el) => {\n"
"    return !!(el && el.closest &&\n"
"      el.closest('button,a,input,textarea,select,[role=\"button\"],' +\n"
"        '[role=\"dialog\"],[contenteditable=\"true\"]'));\n"
"  };\n"
"  document.addEventListener('touchstart', (e) => {\n"
"    userGesture461 = true;\n"
"    if (e.touches.length !== 1) {\n"
"      touch = null; clearTimeout(longTimer); return; /* 多指/捏合不误触 */\n"
"    }\n"
"    if (mode !== 'feed' || panelKind) return;\n"
"    const t = e.touches[0];\n"
"    touch = {\n"
"      x: t.clientX, y: t.clientY, at: Date.now(),\n"
"      target: e.target, moved: false\n"
"    };\n"
"    clearTimeout(longTimer);\n"
"    longTimer = setTimeout(() => {\n"
"      if (touch && !touch.moved && !interactiveTarget(touch.target)) {\n"
"        post('panel', { kind: 'share' });\n"
"        touch = null;\n"
"      }\n"
"    }, 560);\n"
"  }, { passive: true, capture: true });\n"
"  document.addEventListener('touchmove', (e) => {\n"
"    if (!touch || e.touches.length !== 1) return;\n"
"    const t = e.touches[0];\n"
"    const dx = t.clientX - touch.x, dy = t.clientY - touch.y;\n"
"    if (Math.hypot(dx, dy) > 14) {\n"
"      touch.moved = true;\n"
"      clearTimeout(longTimer);\n"
"    }\n"
"    /* feed 内纵向滑动接管:阻止页面 swiper 跟滚,松手转方向键\n"
"       切视频,防双重切条;面板/整页不接管,滚动照常 */\n"
"    if (mode === 'feed' && !panelKind &&\n"
"        Math.abs(dy) > 14 && Math.abs(dy) > Math.abs(dx) * 1.2 &&\n"
"        e.cancelable) e.preventDefault();\n"
"  }, { passive: false, capture: true });\n"
"  document.addEventListener('touchend', (e) => {\n"
"    clearTimeout(longTimer);\n"
"    if (!touch || mode !== 'feed' || panelKind) { touch = null; return; }\n"
"    const t = e.changedTouches[0];\n"
"    const dx = t.clientX - touch.x;\n"
"    const dy = t.clientY - touch.y;\n"
"    const adx = Math.abs(dx), ady = Math.abs(dy);\n"
"    const start = touch;\n"
"    touch = null;\n"
"    if (interactiveTarget(start.target)) return;\n"
"    if (adx > 58 && adx > ady * 1.35) {\n"
"      if (start.x < 34 && dx > 0) post('panel', { kind: 'message' });\n"
"      else if (start.x > innerWidth - 34 && dx < 0) {\n"
"        post('panel', { kind: 'comments' });\n"
"      }\n"
"      return;\n"
"    }\n"
"    if (ady > 72 && ady > adx * 1.35) {\n"
"      if (start.y > innerHeight - 42 && dy < 0) {\n"
"        post('panel', { kind: 'share' }); /* 底边上滑分享优先 */\n"
"      } else if (start.y < 42 && dy > 0) {\n"
"        post('panel', { kind: 'create' }); /* 顶边下滑发布优先 */\n"
"      } else if (document.querySelector(\n"
"          '[data-e2e=\"feed-active-video\"],[data-e2e=\"slideList\"],' +\n"
"          '#slidelist,[data-e2e=\"feed-item\"]')) {\n"
"        /* 中间上下滑转键盘方向键切视频(桌面版推荐流原生支持),\n"
"           上滑下一条 ArrowDown,下滑上一条 ArrowUp;350ms 防连发 */\n"
"        const nowMs = Date.now();\n"
"        const sendArrow = (down) => {\n"
"          const opts = { key: down ? 'ArrowDown' : 'ArrowUp',\n"
"            code: down ? 'ArrowDown' : 'ArrowUp',\n"
"            keyCode: down ? 40 : 38, which: down ? 40 : 38,\n"
"            bubbles: true, cancelable: true };\n"
"          /* 焦点在输入框也发给 document,不只移光标 */\n"
"          document.dispatchEvent(new KeyboardEvent('keydown', opts));\n"
"          document.dispatchEvent(new KeyboardEvent('keyup', opts));\n"
"          setTimeout(() => schedule(false), 300);\n"
"        };\n"
"        if (nowMs - (window.__idDyArrowAt || 0) > 220) {\n"
"          window.__idDyArrowAt = nowMs;\n"
"          sendArrow(dy < 0);\n"
"        } else {\n"
"          /* 节流期快速连跳排队一条,不吞 */\n"
"          const wait = 220 - (nowMs - (window.__idDyArrowAt || 0));\n"
"          const downQ = dy < 0;\n"
"          setTimeout(() => {\n"
"            window.__idDyArrowAt = Date.now();\n"
"            sendArrow(downQ);\n"
"          }, wait);\n"
"        }\n"
"      }\n"
"      return;\n"
"    }\n"
"    if (adx > 14 || ady > 14 || Date.now() - start.at > 420) return;\n"
"    const now = Date.now();\n"
"    if (lastTap && now - lastTap.at < 330 &&\n"
"        Math.hypot(t.clientX - lastTap.x, t.clientY - lastTap.y) < 48) {\n"
"      clearTimeout(singleTimer);\n"
"      lastTap = null;\n"
"      heart(t.clientX, t.clientY); /* 手势反馈,不是成功宣称 */\n"
"      const result = command('likeOnly', 0, (r) => {\n"
"        post('liked', { result: r }); /* 验证到已赞才报 ok */\n"
"      });\n"
"      if (result !== 'pending') post('liked', { result: result });\n"
"      return;\n"
"    }\n"
"    lastTap = { x: t.clientX, y: t.clientY, at: now };\n"
"    clearTimeout(singleTimer);\n"
"    singleTimer = setTimeout(() => {\n"
"      lastTap = null;\n"
"      /* 单击暂停/续播+显隐 chrome,暂停得住不再被 layout 复活 */\n"
"      const v = activeVideo();\n"
"      if (v && mode === 'feed') {\n"
"        if (!v.paused) {\n"
"          userPaused = true;\n"
"          suppressPauseMark461++;\n"
"          try { v.pause(); } catch (e) {}\n"
"          setTimeout(() => suppressPauseMark461--, 80);\n"
"          post('chromeToggle', { show: 1 });\n"
"        } else {\n"
"          userPaused = false;\n"
"          if (v.muted || v.volume === 0) {\n"
"            try { v.muted = false; v.volume = 1; } catch (e) {}\n"
"          }\n"
"          const pr = v.play && v.play();\n"
"          if (pr && pr.catch) pr.catch(() => {});\n"
"          post('chromeToggle', {});\n"
"        }\n"
"        emitState(true);\n"
"      } else post('chromeToggle', {});\n"
"    }, 340);\n"
"  }, { passive: true, capture: true });\n"
"  document.addEventListener('touchcancel', () => {\n"
"    touch = null;\n"
"    clearTimeout(longTimer);\n"
"  }, { passive: true, capture: true });\n"
"  document.addEventListener('input', (e) => {\n"
"    if (e.target) dirtyFields461.add(e.target);\n"
"  }, { passive: true, capture: true });\n"
"  document.addEventListener('change', (e) => {\n"
"    if (e.target) dirtyFields461.add(e.target);\n"
"    if (e.target && e.target.type === 'file') schedule(true);\n"
"  }, { passive: true, capture: true });\n"
"  document.addEventListener('click', (e) => {\n"
"    userGesture461 = true;\n"
"    /* 创作者页内导航守卫:上传/草稿未发布时点侧栏导航先拦截\n"
"       确认,确认后原生 leaveProceed 放行,不误拦正常浏览 */\n"
"    if (location.hostname === 'creator.douyin.com' && !leaveBypass &&\n"
"        e.target && e.target.closest) {\n"
"      const nav = e.target.closest(\n"
"        'aside,nav,header,main,[class*=\"sidebar\" i],[class*=\"menu\" i]');\n"
"      const a = e.target.closest('a[href]');\n"
"      if (nav && a && !/upload|publish/.test(a.href || '') &&\n"
"          (a || e.target.closest('button,[role=\"button\"],li'))) {\n"
"        const href = a ? a.href : '';\n"
"        const samePage = href && href.split('#')[0] ===\n"
"          location.href.split('#')[0];\n"
"        if (!samePage && uploadBusy()) {\n"
"          e.preventDefault();\n"
"          e.stopPropagation();\n"
"          e.stopImmediatePropagation();\n"
"          pendingLeave = {\n"
"            el: a || e.target.closest('button,[role=\"button\"],li'),\n"
"            href: href\n"
"          };\n"
"          post('leaveGuard', { url: href });\n"
"          return;\n"
"        }\n"
"      }\n"
"    }\n"
"    if (location.pathname.indexOf('/chat') === 0) {\n"
"      const conv = e.target && e.target.closest &&\n"
"        e.target.closest('[data-e2e=\"conversation-item\"]');\n"
"      if (conv) {\n"
"        chatPaneOpen = true;\n"
"        [250, 800, 1600].forEach((ms) =>\n"
"          setTimeout(() => schedule(true), ms));\n"
"      }\n"
"    }\n"
"    setTimeout(() => schedule(false), 250);\n"
"  }, { passive: false, capture: true });\n"
"\n"
"  const dyNodeRelevant = (node, added) => {\n"
"    if (!node || node.nodeType !== 1) return false;\n"
"    const tag = node.tagName || '';\n"
"    if (tag === 'VIDEO') return true;\n"
"    if (added && (tag === 'HEADER' || tag === 'NAV' ||\n"
"        tag === 'ASIDE' || tag === 'FOOTER')) {\n"
"      chromeDirty = true; return true;\n"
"    }\n"
"    if (added && node.className &&\n"
"        /sidebar|side-bar|left-nav/i.test(String(node.className))) {\n"
"      chromeDirty = true; return true;\n"
"    }\n"
"    const e2e = node.getAttribute &&\n"
"      node.getAttribute('data-e2e');\n"
"    if (e2e === 'feed-item' || e2e === 'im-dialog') return true;\n"
"    if (node.getAttribute &&\n"
"        (node.getAttribute('role') === 'dialog' ||\n"
"         node.getAttribute('aria-modal') === 'true')) return true;\n"
"    if (!node.childElementCount || !node.querySelector) return false;\n"
"    return !!node.querySelector(\n"
"      'video,[data-e2e=\"feed-item\"],[data-e2e=\"im-dialog\"],' +\n"
"      '[role=\"dialog\"],[aria-modal=\"true\"]');\n"
"  };\n"
"  const observer = new MutationObserver((records) => {\n"
"    /* 相关性过滤:只有视频/条目/面板/顶侧栏结构变化才全量\n"
"       layout;播放中评论数/文案等 mutation 不触发全文档扫描 */\n"
"    let relevant = false;\n"
"    for (const rec of records) {\n"
"      if (rec.target === styleEl) continue;\n"
"      for (const node of rec.addedNodes || []) {\n"
"        if (dyNodeRelevant(node, true)) { relevant = true; break; }\n"
"      }\n"
"      if (!relevant) {\n"
"        for (const node of rec.removedNodes || []) {\n"
"          if (dyNodeRelevant(node, false)) {\n"
"            relevant = true; break;\n"
"          }\n"
"        }\n"
"      }\n"
"      if (relevant) break;\n"
"    }\n"
"    if (relevant) schedule(true);\n"
"  });\n"
"  try {\n"
"    window.open = function (url) {\n"
"      const u = String(url || '');\n"
"      if (/^https?:\\/\\/([^/]+\\.)?(douyin\\.com|iesdouyin\\.com)/.test(u)) {\n"
"        location.href = u; /* 新窗口进同一状态机,不绕过 */\n"
"        return window;\n"
"      }\n"
"      if (u && u !== 'about:blank') post('external', { url: u });\n"
"      return null;\n"
"    };\n"
"  } catch (e) {}\n"
"  window.addEventListener('offline', () => {\n"
"    post('net', { online: 0 });\n"
"  }, { passive: true });\n"
"  window.addEventListener('online', () => {\n"
"    post('net', { online: 1 });\n"
"    schedule(true);\n"
"  }, { passive: true });\n"
"  const start = () => {\n"
"    installStyle();\n"
"    try {\n"
"      official = sessionStorage.getItem('idDyOfficial') === '1';\n"
"    } catch (e) {}\n"
"    viewport();\n"
"    setMode(routeMode());\n"
"    try {\n"
"      observer.observe(document.documentElement,\n"
"        { childList: true, subtree: true });\n"
"    } catch (e) {}\n"
"    schedule(true);\n"
"    setTimeout(() => { chromeDirty = true; schedule(true); }, 900);\n"
"  };\n"
"  window.addEventListener('resize', () => {\n"
"    chromeDirty = true;\n"
"    viewportKey = ''; /* 旋转/站点改 meta 后重校 viewport */\n"
"    viewport();\n"
"    schedule(true);\n"
"  }, { passive: true });\n"
"  window.addEventListener('orientationchange', () => {\n"
"    chromeDirty = true;\n"
"    viewportKey = '';\n"
"    setTimeout(() => { viewport(); schedule(true); }, 120);\n"
"  }, { passive: true });\n"
"  window.addEventListener('popstate', () => {\n"
"    navSeq461++;\n"
"    recommendAttempts = 0;\n"
"    chromeDirty = true;\n"
"    loginCacheAt = 0;\n"
"    schedule(true);\n"
"  }, { passive: true });\n"
"  document.addEventListener('visibilitychange', () => {\n"
"    if (document.visibilityState !== 'visible') {\n"
"      clearMediaSession446();\n"
"      suppressPauseMark461++;\n"
"      candidates(document, 'video').forEach((v) => {\n"
"        try { v.pause(); } catch (e) {}\n"
"      });\n"
"      setTimeout(() => suppressPauseMark461--, 80);\n"
"    } else {\n"
"      navSeq461++;\n"
"      emitState(true); /* 回前台状态校准 */\n"
"    }\n"
"    schedule(false);\n"
"  }, { passive: true });\n"
"  const wrapHistory = (name) => {\n"
"    const orig = history[name];\n"
"    if (!orig || orig.__idDyWrapped) return;\n"
"    const wrapped = function () {\n"
"      const r = orig.apply(this, arguments);\n"
"      navSeq461++;\n"
"      chromeDirty = true;\n"
"      loginCacheAt = 0;\n"
"      setTimeout(() => schedule(true), 60);\n"
"      return r;\n"
"    };\n"
"    wrapped.__idDyWrapped = true;\n"
"    history[name] = wrapped;\n"
"  };\n"
"  wrapHistory('pushState');\n"
"  wrapHistory('replaceState');\n"
"\n"
"  document.addEventListener('fullscreenchange', () => {\n"
"    if (mode === 'feed' && document.fullscreenElement) {\n"
"      try { document.exitFullscreen(); } catch (e) {}\n"
"    }\n"
"  });\n"
"  window.__idDy = { refresh: () => schedule(true), command: command };\n"
"  window.__idDyCmd = command;\n"
"  if (document.readyState === 'loading') {\n"
"    document.addEventListener('DOMContentLoaded', start, { once: true });\n"
"  } else start();\n"
"})();\n";
static double wuiDySafeBottom(void) {
    id_t views[2] = { ceKeyWindow(), g_rootView };
    for (int i = 0; i < 2; i++) {
        id_t v = views[i];
        if (v && respondsTo(v, "safeAreaInsets")) {
            UIEdgeInsets_t ins =
                ((UIEdgeInsets_t (*)(id_t, SEL_T))objc_msgSend)(
                    v, S("safeAreaInsets"));
            if (ins.bottom > 0) return ins.bottom;
        }
    }
    return 0;
}
static void wuiDyHaptic(void) {
    id_t cls = K("UIImpactFeedbackGenerator");
    if (!cls || !respondsTo(cls, "alloc")) return;
    id_t gen = m0(cls, "alloc");
    if (gen && respondsTo(gen, "initWithStyle:"))
        gen = mLong(gen, "initWithStyle:", 1);
    if (!gen) return;
    if (respondsTo(gen, "prepare")) v0(gen, "prepare");
    if (respondsTo(gen, "impactOccurred")) v0(gen, "impactOccurred");
    v0(gen, "release");
}
static void wuiDySetText(id_t view, const char *text) {
    if (view && respondsTo(view, "setText:"))
        v1(view, "setText:", ns(text ? text : ""));
}
static id_t wuiDyLabel(id_t parent, CGRect_t r, const char *text,
                       double fs, double weight, id_t color,
                       long align, long lines) {
    id_t l = initFrame(C("UILabel"), r);
    if (!l) return NULL;
    wuiDySetText(l, text);
    v1(l, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:",
                          fs, weight));
    v1(l, "setTextColor:", color ? color : ceWhite());
    v1Long(l, "setTextAlignment:", align);
    v1Long(l, "setNumberOfLines:", lines);
    vBool(l, "setAdjustsFontSizeToFitWidth:", 1);
    mD(l, "setMinimumScaleFactor:", 0.82);
    vBool(l, "setUserInteractionEnabled:", 0);
    if (parent) v1(parent, "addSubview:", l);
    return l;
}
static id_t wuiDyButton(id_t parent, CGRect_t r, const char *symbol,
                        const char *title, long tag, double fs,
                        int glass, id_t fg) {
    id_t b = initFrame(C("UIButton"), r);
    if (!b) return NULL;
    if (respondsTo(b, "setConfiguration:"))
        v1(b, "setConfiguration:", NULL);
    v1(b, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(b, "setOpaque:", 0);
    if (glass) applyLiquidGlass(b, r.size.h / 2.0, NULL);
    roundView(b, r.size.h / 2.0);
    vBool(b, "setClipsToBounds:", 1);
    if (title && title[0]) {
        mCN(b, "setTitle:forState:", ns(title), 0);
        mCN(b, "setTitleColor:forState:", fg ? fg : ceWhite(), 0);
        id_t lbl = respondsTo(b, "titleLabel") ? m0(b, "titleLabel") : NULL;
        if (lbl)
            v1(lbl, "setFont:",
               mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.34));
    }
    if (symbol && symbol[0]) {
        id_t img = sfSymbol(symbol, fs + 3.0);
        if (img) mCN(b, "setImage:forState:", img, 0);
        v1(b, "setTintColor:", fg ? fg : ceWhite());
        id_t iv = respondsTo(b, "imageView") ? m0(b, "imageView") : NULL;
        if (iv) v1(iv, "setTintColor:", fg ? fg : ceWhite());
        if (title && title[0] && respondsTo(b, "setImageEdgeInsets:"))
            vEdge(b, "setImageEdgeInsets:",
                  (UIEdgeInsets_t){0, -4, 0, 4});
    }
    mLong(b, "setTag:", tag);
    if (title && title[0])
        v1(b, "setAccessibilityLabel:", ns(title));
    id_t bridge = wuiDouyinBridgeEnsure();
    if (bridge) {
        vTarget(b, "addTarget:action:forControlEvents:", bridge,
                S("wuiDouyinButton:"), BTN_EVENT_TOUCH_UP);
        if (tag != DY_TAG_MENU_DIM) {
            /* 按压 squash + 松手过冲回弹,与全 App 按钮同一手感 */
            vTarget(b, "addTarget:action:forControlEvents:", bridge,
                    S("wuiDouyinPressDown:"), 1UL);
            vTarget(b, "addTarget:action:forControlEvents:", bridge,
                    S("wuiDouyinPressUp:"), 64UL | 128UL | 256UL);
        }
    }
    if (parent) v1(parent, "addSubview:", b);
    return b;
}
static void wuiDouyinToast(const char *msg) {
    if (!g_wuiDyToast || !msg || !msg[0]) return;
    wuiDySetText(g_wuiDyToast, msg);
    vBool(g_wuiDyToast, "setHidden:", 0);
    if (g_wuiDyBox) v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyToast);
    if (g_wuiDyMenuSheet && g_wuiDyMenuKind[0])
        v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyToast);
    int gen = ++g_wuiDyToastGen;
    CGAffine_t from = {0.94, 0, 0, 0.94, 0, 14.0};
    ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
        g_wuiDyToast, S("setTransform:"), from);
    mD(g_wuiDyToast, "setAlpha:", 0.0);
    CGAffine_t to = {1, 0, 0, 1, 0, 0};
    wuiAnimView(g_wuiDyToast, CE_ANIM_OPEN, CE_DAWN_DAMPING, to, 1.0, NULL);
    dispatch_after(dispatch_time(0, 2200LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        if (gen != g_wuiDyToastGen || !g_wuiDyToast) return;
        CGAffine_t tr = {0.96, 0, 0, 0.96, 0, 10.0};
        wuiAnimView(g_wuiDyToast, CE_ANIM_CLOSE, 1.0, tr, 0.0, ^{
            if (gen == g_wuiDyToastGen && g_wuiDyToast)
                vBool(g_wuiDyToast, "setHidden:", 1);
        });
    });
}
static void wuiDyLoading(int on, const char *text, int retry) {
    g_wuiDyLoadingOn = on ? 1 : 0;
    if (!g_wuiDyLoading) return;
    vBool(g_wuiDyLoading, "setHidden:", on ? 0 : 1);
    vBool(g_wuiDyLoading, "setUserInteractionEnabled:", on ? 1 : 0);
    if (text) wuiDySetText(g_wuiDyLoadingLabel, text);
    if (g_wuiDyRetry) vBool(g_wuiDyRetry, "setHidden:", retry ? 0 : 1);
    if (g_wuiDySpinner) {
        if (on && !retry) ceSpinStart(g_wuiDySpinner);
        else v0(g_wuiDySpinner, "stopAnimating");
        vBool(g_wuiDySpinner, "setHidden:", retry ? 1 : 0);
    }
    if (on && g_wuiDyBox) {
        v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyLoading);
        if (g_wuiDyLoadingCard) {
            CGAffine_t from = {0.92, 0, 0, 0.92, 0, 18.0};
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                g_wuiDyLoadingCard, S("setTransform:"), from);
            mD(g_wuiDyLoadingCard, "setAlpha:", 0.0);
            CGAffine_t to = {1, 0, 0, 1, 0, 0};
            wuiAnimView(g_wuiDyLoadingCard, CE_ANIM_OPEN,
                        CE_DAWN_DAMPING, to, 1.0, NULL);
        }
        if (g_wuiDyTopBack)
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyTopBack);
        if (g_wuiDyTopGroup)
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyTopGroup);
        if (g_wuiDyTopPill)
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyTopPill);
        if (g_wuiDyTopLogin)
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyTopLogin);
        if (g_wuiDyPageBar && !mBool0(g_wuiDyPageBar, "isHidden"))
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyPageBar);
        if (g_wuiDyBottomBar)
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyBottomBar);
        if (g_wuiDyToast && !mBool0(g_wuiDyToast, "isHidden"))
            v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyToast);
    }
}
static void wuiDouyinChrome(int show, int autoHide) {
    g_wuiDyChromeOn = show ? 1 : 0;
    int gen = ++g_wuiDyChromeGen;
    int feedLike = g_wuiDyMode == DY_MODE_FEED;
    /* 顶部组/状态丸自上滑入,悬浮栏/提示自下滑入,方向与位置一致 */
    id_t views[5] = { g_wuiDyBottomBar, g_wuiDyHint,
                      g_wuiDyTopGroup, g_wuiDyTopPill,
                      g_wuiDyTopLogin };
    for (int i = 0; i < 5; i++) {
        id_t v = views[i];
        if (!v) continue;
        int should = show && feedLike;
        if (v == g_wuiDyHint && g_wuiDyHintShown) should = 0;
        if (v == g_wuiDyTopLogin && g_wuiDyLogin == 1) should = 0;
        if (should) vBool(v, "setHidden:", 0);
        /* 状态丸/提示纯展示,不挡视频点按显隐 */
        int tappable = should && v != g_wuiDyHint;
        vBool(v, "setUserInteractionEnabled:", tappable ? 1 : 0);
        double dy = (i < 2) ? 16.0 : -14.0;
        CGAffine_t tr = should ? (CGAffine_t){1, 0, 0, 1, 0, 0}
                               : (CGAffine_t){0.97, 0, 0, 0.97, 0, dy};
        id_t viewCopy = v;
        int genCopy = gen;
        wuiAnimView(v, should ? CE_ANIM_OPEN : CE_ANIM_CLOSE,
                    should ? CE_DAWN_DAMPING : 1.0, tr,
                    should ? 1.0 : 0.0, ^{
            if (!should && genCopy == g_wuiDyChromeGen)
                vBool(viewCopy, "setHidden:", 1);
        });
    }
    if (show && feedLike && g_wuiDyBottomBar) {
        /* 栏内四钮依次升起落定,最近的先出来 */
        id_t subs = respondsTo(g_wuiDyBottomBar, "subviews")
                    ? m0(g_wuiDyBottomBar, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        int slot = 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t b = atIndex(subs, i);
            if (!b || !isKindOf(b, "UIButton")) continue;
            CGAffine_t from = {0.9, 0, 0, 0.9, 0, 12.0};
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
                b, S("setTransform:"), from);
            mD(b, "setAlpha:", 0.0);
            id_t btnCopy = b;
            int genCopy = gen;
            long delayMs = slot * 45L;
            dispatch_after(dispatch_time(0, delayMs * 1000000LL),
                           (void *)&_dispatch_main_q, ^{
                if (genCopy != g_wuiDyChromeGen) return;
                CGAffine_t to = {1, 0, 0, 1, 0, 0};
                wuiAnimView(btnCopy, 0.36, 0.58, to, 1.0, NULL);
            });
            slot++;
        }
    }
    if (g_wuiDyTopBack) {
        int should = g_wuiDyMode == DY_MODE_FEED ||
                     g_wuiDyMode == DY_MODE_PANEL;
        vBool(g_wuiDyTopBack, "setHidden:", should ? 0 : 1);
    }
    if (g_wuiDyTopClose)
        vBool(g_wuiDyTopClose, "setHidden:",
              g_wuiDyMode == DY_MODE_PANEL ? 0 : 1);
    if (g_wuiDyPageBar)
        vBool(g_wuiDyPageBar, "setHidden:",
              (g_wuiDyMode == DY_MODE_PAGE ||
               g_wuiDyMode == DY_MODE_OFFICIAL) ? 0 : 1);
    if (show && autoHide && feedLike) {
        dispatch_after(dispatch_time(0, 3400LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            if (gen == g_wuiDyChromeGen && g_wuiDyVisible &&
                g_wuiDyMode == DY_MODE_FEED && !g_wuiDyMenuKind[0])
                wuiDouyinChrome(0, 0);
        });
    }
}
static void wuiDyProgressLayout443(void) {
    /* progress 只更新进度条,不再 500ms 全量 layout */
    if (!g_wuiDyProgressTrack) return;
    CGRect_t rf = g_rootView ? frameOf(g_rootView) : screenBounds();
    if (rf.size.w <= 0 || rf.size.h <= 0) rf = screenBounds();
    double W = rf.size.w, H = rf.size.h;
    int showProgress = g_wuiDyMode == DY_MODE_FEED ||
                       g_wuiDyMode == DY_MODE_PANEL;
    vBool(g_wuiDyProgressTrack, "setHidden:", showProgress ? 0 : 1);
    if (g_wuiDyProgressFill)
        vBool(g_wuiDyProgressFill, "setHidden:", showProgress ? 0 : 1);
    double py461 = H - wuiDySafeBottom() - 4;
    if (py461 > H - 8) py461 = H - 8;
    vR(g_wuiDyProgressTrack, "setFrame:", RECT(18, py461, W - 36, 3));
    if (g_wuiDyProgressFill)
        vR(g_wuiDyProgressFill, "setFrame:",
           RECT(18, py461, (W - 36) * g_wuiDyProgress, 3));
}
static void wuiDouyinLayout(void) {
    if (!g_wuiDyBox) return;
    wuiDyLoginLoad443();
    CGRect_t rf = g_rootView ? frameOf(g_rootView) : screenBounds();
    if (rf.size.w <= 0 || rf.size.h <= 0) rf = screenBounds();
    double W = rf.size.w, H = rf.size.h;
    double safeTop = ceSafeTop();
    if (safeTop < 20) safeTop = 20;
    double safeBottom = wuiDySafeBottom();
    vR(g_wuiDyBox, "setFrame:", RECT(0, 0, W, H));
    if (g_wuiDyWeb) {
        int pageLike = g_wuiDyMode == DY_MODE_PAGE ||
                       g_wuiDyMode == DY_MODE_OFFICIAL;
        double top = pageLike ? safeTop + 68.0 : 0;
        vR(g_wuiDyWeb, "setFrame:", RECT(0, top, W, H - top));
        id_t sv = respondsTo(g_wuiDyWeb, "scrollView")
                  ? m0(g_wuiDyWeb, "scrollView") : NULL;
        if (sv) {
            vBool(sv, "setBounces:", pageLike ? 1 : 0);
            vBool(sv, "setAlwaysBounceVertical:", pageLike ? 1 : 0);
            vBool(sv, "setShowsVerticalScrollIndicator:", pageLike ? 1 : 0);
            int creator = strstr(g_wuiDyRoute, "creator") != NULL;
            if (creator != g_wuiDyZoomCreator443) {
                g_wuiDyZoomCreator443 = creator;
                mD(sv, "setMinimumZoomScale:", creator ? 0.35 : 1.0);
                mD(sv, "setMaximumZoomScale:", creator ? 3.0 : 2.0);
                /* 只在进入/路由变化时设 pageZoom;creator 页不重置
                   用户缩放,非 creator 进入时才回 1.0 */
                if (!creator && respondsTo(g_wuiDyWeb, "setPageZoom:"))
                    mD(g_wuiDyWeb, "setPageZoom:", 1.0);
            }
        }
        vBool(g_wuiDyWeb, "setAllowsBackForwardNavigationGestures:",
              pageLike ? 1 : 0);
    }
    /* v9 顶部同中心线高40边距16:左‹AI胶囊/中关注·推荐纯文字/
       右···圆;未登录时登录小胶囊在···左侧同高同规格 */
    if (g_wuiDyTopBack)
        vR(g_wuiDyTopBack, "setFrame:",
           RECT(16, safeTop + 10, 64, 40));
    if (g_wuiDyTopPill) {
        vR(g_wuiDyTopPill, "setFrame:",
           RECT((W - 124) / 2, safeTop + 10, 124, 40));
        if (g_wuiDyTabFollow)
            vR(g_wuiDyTabFollow, "setFrame:", RECT(0, 0, 56, 40));
        if (g_wuiDyTabRecommend)
            vR(g_wuiDyTabRecommend, "setFrame:", RECT(68, 0, 56, 40));
        if (g_wuiDyTabUnderline)
            vR(g_wuiDyTabUnderline, "setFrame:",
               RECT(g_wuiDyFeedTab ? 16 : 84, 36, 24, 3));
        wuiDyTabStyle(g_wuiDyTabFollow, g_wuiDyFeedTab == 1);
        wuiDyTabStyle(g_wuiDyTabRecommend, g_wuiDyFeedTab == 0);
    }
    if (g_wuiDyTopGroup) {
        int logged = g_wuiDyLogin == 1;
        vR(g_wuiDyTopGroup, "setFrame:",
           RECT(W - 16 - 40, safeTop + 10, 40, 40));
        if (g_wuiDyTopLogin) {
            if (logged) vBool(g_wuiDyTopLogin, "setHidden:", 1);
            vR(g_wuiDyTopLogin, "setFrame:",
               RECT(W - 16 - 40 - 8 - 56, safeTop + 10, 56, 40));
        }
        if (g_wuiDyTopDivider)
            vBool(g_wuiDyTopDivider, "setHidden:", 1);
        if (g_wuiDyTopMore)
            vR(g_wuiDyTopMore, "setFrame:", RECT(0, 0, 40, 40));
    }
    if (g_wuiDyTopClose)
        vR(g_wuiDyTopClose, "setFrame:",
           RECT(W - 56, safeTop + 10, 40, 40));
    /* v9 底部一整条玻璃栏:宽约320高60居中,圆角=高/2 */
    double barW = W - 32 > 320 ? 320 : W - 32;
    double barH = 60, barY = H - safeBottom - barH - 10;
    if (g_wuiDyBottomBar) {
        vR(g_wuiDyBottomBar, "setFrame:",
           RECT((W - barW) / 2, barY, barW, barH));
        id_t subs = respondsTo(g_wuiDyBottomBar, "subviews")
                    ? m0(g_wuiDyBottomBar, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        int slot = 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t b = atIndex(subs, i);
            if (!b || !isKindOf(b, "UIButton")) continue;
            double bw = barW / 4.0;
            vR(b, "setFrame:", RECT(slot * bw, 0, bw, barH));
            id_t bsubs = respondsTo(b, "subviews")
                         ? m0(b, "subviews") : NULL;
            unsigned long bn = bsubs ? countOf(bsubs) : 0;
            for (unsigned long k = 0; k < bn; k++) {
                id_t sv2 = atIndex(bsubs, k);
                if (!sv2 || !respondsTo(sv2, "tag")) continue;
                long tg = (long)mLL(sv2, "tag");
                if (tg == 7198)
                    vR(sv2, "setFrame:",
                       RECT(0, barH - 22, bw, 16));
                else if (tg == 7199)
                    vR(sv2, "setFrame:",
                       RECT((bw - 30) / 2, 5, 30, 30));
            }
            slot++;
        }
    }
    if (g_wuiDyHint) {
        double hw = W - 72 > 320 ? 320 : W - 72;
        vR(g_wuiDyHint, "setFrame:",
           RECT((W - hw) / 2, barY - 44, hw, 32));
    }
    wuiDyProgressLayout443();
    if (g_wuiDyPageBar) {
        /* 整页模式悬浮胶囊顶栏,与推荐流顶部同高同边距 */
        vR(g_wuiDyPageBar, "setFrame:",
           RECT(12, safeTop + 8, W - 24, 52));
        id_t subs = respondsTo(g_wuiDyPageBar, "subviews")
                    ? m0(g_wuiDyPageBar, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t v = atIndex(subs, i);
            if (!v || !respondsTo(v, "tag")) continue;
            long tag = (long)mLL(v, "tag");
            if (tag == DY_TAG_PAGE_BACK)
                vR(v, "setFrame:", RECT(6, 6, 74, 40));
            else if (tag == DY_TAG_PAGE_MORE)
                vR(v, "setFrame:", RECT(W - 24 - 136, 6, 40, 40));
            else if (tag == DY_TAG_PAGE_REFRESH)
                vR(v, "setFrame:", RECT(W - 24 - 92, 6, 40, 40));
            else if (tag == DY_TAG_PAGE_SWITCH)
                vR(v, "setFrame:", RECT(W - 24 - 48, 6, 42, 40));
        }
        if (g_wuiDyPageTitle)
            vR(g_wuiDyPageTitle, "setFrame:",
               RECT(86, 11, W - 24 - 230, 30));
    }
    if (g_wuiDyLoading) {
        vR(g_wuiDyLoading, "setFrame:", RECT(0, 0, W, H));
        double cw = 252, ch = 196;
        if (g_wuiDyLoadingCard)
            vR(g_wuiDyLoadingCard, "setFrame:",
               RECT((W - cw) / 2, (H - ch) / 2, cw, ch));
        if (g_wuiDySpinner)
            vR(g_wuiDySpinner, "setFrame:",
               RECT((cw - 44) / 2, 26, 44, 44));
        if (g_wuiDyLoadingLabel)
            vR(g_wuiDyLoadingLabel, "setFrame:",
               RECT(20, 80, cw - 40, 52));
        if (g_wuiDyRetry)
            vR(g_wuiDyRetry, "setFrame:",
               RECT((cw - 132) / 2, ch - 58, 132, 44));
    }
    if (g_wuiDyToast)
        vR(g_wuiDyToast, "setFrame:",
           RECT(52, barY - 92, W - 104, 44));
    if (g_wuiDyMenuDim) vR(g_wuiDyMenuDim, "setFrame:", RECT(0, 0, W, H));
    if (g_wuiDyMenuSheet && g_wuiDyMenuKind[0]) {
        CGRect_t sf = frameOf(g_wuiDyMenuSheet);
        double sh = sf.size.h > 0 ? sf.size.h : 400;
        double maxSh461 = H - safeBottom - 110;
        if (sh > maxSh461) sh = maxSh461; /* 小屏/横屏不顶出屏幕 */
        vR(g_wuiDyMenuSheet, "setFrame:",
           RECT(12, H - safeBottom - sh - 12, W - 24, sh));
        if (g_wuiDyMenuGrabber)
            vR(g_wuiDyMenuGrabber, "setFrame:",
               RECT((W - 24 - 38) / 2, 9, 38, 5));
        if (g_wuiDyMenuTitle)
            vR(g_wuiDyMenuTitle, "setFrame:", RECT(22, 22, W - 68, 28));
        if (g_wuiDyMenuSub)
            vR(g_wuiDyMenuSub, "setFrame:", RECT(22, 50, W - 68, 20));
        id_t subs = respondsTo(g_wuiDyMenuSheet, "subviews")
                    ? m0(g_wuiDyMenuSheet, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        int row = 0;
        for (unsigned long i = 0; i < n; i++) {
            id_t b = atIndex(subs, i);
            if (!b || !isKindOf(b, "UIButton")) continue;
            vR(b, "setFrame:",
               RECT(14, 82 + row * g_wuiDyMenuRowH461, W - 52,
                    g_wuiDyMenuRowH461 - 6));
            row++;
        }
    }
    g_wuiDyLayoutW443 = W;
    g_wuiDyLayoutH443 = H;
    g_wuiDyLayoutMode443 = g_wuiDyMode;
    g_wuiDyLayoutLogin443 = g_wuiDyLogin;
}
static void wuiDyLayoutIfChanged443(void) {
    if (!g_wuiDyBox) return;
    CGRect_t rf = g_rootView ? frameOf(g_rootView) : screenBounds();
    if (rf.size.w <= 0 || rf.size.h <= 0) rf = screenBounds();
    if (rf.size.w == g_wuiDyLayoutW443 &&
        rf.size.h == g_wuiDyLayoutH443 &&
        g_wuiDyMode == g_wuiDyLayoutMode443 &&
        g_wuiDyLogin == g_wuiDyLayoutLogin443)
        return; /* 尺寸/mode/login 未变:tick 跳过全量 layout */
    wuiDouyinLayout();
}
static void wuiDySetMode(int mode, const char *title) {
    g_wuiDyMode = mode;
    if (title && title[0]) {
        snprintf(g_wuiDyPageTitleText, sizeof(g_wuiDyPageTitleText),
                 "%s", title);
        wuiDySetText(g_wuiDyPageTitle, title);
    }
    wuiDouyinLayout();
    wuiDouyinChrome(mode == DY_MODE_FEED, mode == DY_MODE_FEED);
}
/* 点击验证异步结果:JS 派发后短时验证,pending 的等 cmdResult
   回执(gen 关联),1.6s 未回执报 unconfirmed,不假报 ok */
static void (^g_wuiDyCmdDone443[32])(const char *result);
static int g_wuiDyCmdGen443[32];
static int g_wuiDyCmdNext443;
static void wuiDyCmdResolve443(int gen, const char *result) {
    for (int i = 0; i < 32; i++) {
        if (g_wuiDyCmdGen443[i] != gen || !g_wuiDyCmdDone443[i])
            continue;
        void (^done)(const char *) = g_wuiDyCmdDone443[i];
        g_wuiDyCmdDone443[i] = NULL;
        g_wuiDyCmdGen443[i] = 0;
        done(result ? result : "unconfirmed");
        _Block_release(done);
        return;
    }
}
static void wuiDouyinCommand(const char *cmd,
                             void (^done)(const char *result)) {
    if (!g_wuiDyWeb || !cmd) {
        if (done) done("missing");
        return;
    }
    if (!strcmp(cmd, "mediaYield")) g_wuiDyMediaYield461 = 1;
    else if (!strcmp(cmd, "mediaResume")) g_wuiDyMediaYield461 = 0;
    int gen = ++g_wuiDyCmdNext443;
    if (gen <= 0) gen = g_wuiDyCmdNext443 = 1;
    /* 找空槽:无回调命令不占槽,32 槽不互相驱逐未确认命令 */
    int slot = -1;
    for (int i = 0; i < 32; i++)
        if (!g_wuiDyCmdDone443[i]) { slot = i; break; }
    if (slot < 0) slot = gen % 32;
    if (g_wuiDyCmdDone443[slot]) {
        void (^old)(const char *) = g_wuiDyCmdDone443[slot];
        g_wuiDyCmdDone443[slot] = NULL;
        g_wuiDyCmdGen443[slot] = 0;
        old("unconfirmed");
        _Block_release(old);
    }
    if (done) {
        g_wuiDyCmdDone443[slot] = _Block_copy(done);
        g_wuiDyCmdGen443[slot] = gen;
        dispatch_after(dispatch_time(0, 1600LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            wuiDyCmdResolve443(gen, "unconfirmed");
        });
    }
    char js[192];
    snprintf(js, sizeof(js),
             "window.__idDyCmd?window.__idDyCmd('%s',%d):'missing'",
             cmd, gen);
    void (^h)(id_t, id_t) = ^(id_t res, id_t err) {
        (void)err;
        const char *r = utf8(res);
        if (!r || !r[0]) r = "missing";
        if (!strcmp(r, "pending")) return; /* 等 cmdResult 验证回执 */
        wuiDyCmdResolve443(gen, r);
    };
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        g_wuiDyWeb, S("evaluateJavaScript:completionHandler:"),
        ns(js), h); /* WK 拷贝 block,手动 copy 泄漏 */
}
static void wuiDyLoadURL(const char *url) {
    if (!g_wuiDyWeb || !url || !url[0]) return;
    id_t u = m1(K("NSURL"), "URLWithString:", ns(url));
    id_t req = u ? m1(K("NSURLRequest"), "requestWithURL:", u) : NULL;
    if (req) v1(g_wuiDyWeb, "loadRequest:", req);
}
static void wuiDyGuardLeave(void (^action)(void));
static char g_wuiDyLastLoadUrl[512];
static long long g_wuiDyLastLoadAt;
static void wuiDouyinLoadNow(const char *url, int mode,
                             const char *title) {
    if (!url) return;
    /* 同 URL 3s 内重复 load 直接跳过(推荐重复加载整页重跑) */
    {
        long long nowMs = (long long)time(NULL) * 1000;
        if (!strcmp(g_wuiDyLastLoadUrl, url) &&
            nowMs - g_wuiDyLastLoadAt < 3000) {
            /* 去重不吞 tab/mode 同步:切回当前 tab 也能恢复 */
            if (strstr(url, "douyin.com/follow")) g_wuiDyFeedTab = 1;
            else if (strstr(url, "recommend=1")) g_wuiDyFeedTab = 0;
            wuiDySetMode(mode, title);
            if (mode == DY_MODE_FEED)
                wuiDouyinCommand("resume", NULL);
            return;
        }
        snprintf(g_wuiDyLastLoadUrl, sizeof(g_wuiDyLastLoadUrl),
                 "%s", url);
        g_wuiDyLastLoadAt = nowMs;
    }
    g_wuiDyCmdEpoch461++; /* 旧异步命令回调作废 */
    snprintf(g_wuiDyLoadTarget461, sizeof(g_wuiDyLoadTarget461),
             "%s", url);
    g_wuiDyLoadStarted461 = caNow();
    g_wuiDyLoadTimeoutPending461 = 0;
    /* 桌面 Safari UA 全抖音统一:手机 UA 会被导去下载/唤起 App,
       桌面版才有完整登录(短信/验证码)且布局自适应;私信/搜索/
       个人页同 UA 不串,登录态靠持久化 data store 不丢 */
    if (g_wuiDyWeb && respondsTo(g_wuiDyWeb, "setCustomUserAgent:"))
        v1(g_wuiDyWeb, "setCustomUserAgent:", ns(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            "AppleWebKit/605.1.15 (KHTML, like Gecko) "
            "Version/18.4 Safari/605.1.15"));
    /* 意图标记461:只有主动进精选才写 page 意图+时间戳(10 分钟
       有效);私信/搜索/发布等整页不再写 page 残留,改清除意图,
       免得之后推荐被导精选时误判主动精选不纠正 */
    if (g_wuiDyWeb && respondsTo(g_wuiDyWeb,
            "evaluateJavaScript:completionHandler:"))
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            g_wuiDyWeb,
            S("evaluateJavaScript:completionHandler:"),
            ns(mode == DY_MODE_FEED
               ? "try{sessionStorage.setItem('idDyIntent','feed');"
                 "sessionStorage.setItem('idDyIntentAt',"
                 "String(Date.now()))}catch(e){}"
               : (strstr(url, "/jingxuan")
                  ? "try{sessionStorage.setItem('idDyIntent','page');"
                    "sessionStorage.setItem('idDyIntentAt',"
                    "String(Date.now()))}catch(e){}"
                  : "try{sessionStorage.removeItem('idDyIntent');"
                    "sessionStorage.removeItem('idDyIntentAt')"
                    "}catch(e){}")),
            NULL);
    id_t cfgNow = g_wuiDyWeb && respondsTo(g_wuiDyWeb, "configuration")
                  ? m0(g_wuiDyWeb, "configuration") : NULL;
    id_t prefsNow = cfgNow &&
        respondsTo(cfgNow, "defaultWebpagePreferences")
        ? m0(cfgNow, "defaultWebpagePreferences") : NULL;
    if (prefsNow && respondsTo(prefsNow, "setPreferredContentMode:"))
        v1Long(prefsNow, "setPreferredContentMode:", 2); /* 桌面内容模式 */
    snprintf(g_wuiDyRoute, sizeof(g_wuiDyRoute), "%s", url);
    if (strstr(url, "douyin.com/follow")) g_wuiDyFeedTab = 1;
    else if (strstr(url, "recommend=1")) g_wuiDyFeedTab = 0;
    g_wuiDyPanel[0] = 0;
    wuiDySetMode(mode, title);
    if (mode == DY_MODE_PAGE || !g_wuiDyReady)
        wuiDyLoading(1, mode == DY_MODE_PAGE ? "正在打开…" : "正在打开抖音…", 0);
    int gen = ++g_wuiDyLoadGen;
    if (strstr(url, "creator.douyin.com")) {
        /* 发布 8s 提示重试461:创作者/发布页 8 秒没加载完先给
           重试入口,不等 16s 通用超时干等 */
        dispatch_after(dispatch_time(0, 8000LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            if (gen == g_wuiDyLoadGen && g_wuiDyVisible &&
                g_wuiDyLoadingOn && g_wuiDyMode == DY_MODE_PAGE)
                wuiDyLoading(1, "发布页打开得有点慢，检查网络后重试。", 1);
        });
    }
    dispatch_after(dispatch_time(0, 16000LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        if (gen != g_wuiDyLoadGen || !g_wuiDyLoadingOn ||
            !(g_wuiDyMode == DY_MODE_PAGE || !g_wuiDyReady)) return;
        if (!g_wuiDyVisible) {
            g_wuiDyLoadTimeoutPending461 = 1; /* 隐藏期不烧掉超时 */
            return;
        }
        wuiDyLoading(1, "抖音打开得有点慢，检查网络后重试。", 1);
    });
    wuiDyLoadURL(url);
    crumbLog("webui douyin load mode=%d route=%s webui.douyin",
             mode, url);
}
static void wuiDouyinLoad(const char *url, int mode, const char *title) {
    if (!url) return;
    if (strstr(g_wuiDyRoute, "creator") && strcmp(g_wuiDyRoute, url)) {
        char *urlCopy = wuiDup(url);
        char *titleCopy = wuiDup(title ? title : "");
        wuiDyGuardLeave(^{
            wuiDouyinLoadNow(urlCopy, mode, titleCopy);
            free(urlCopy);
            free(titleCopy);
        });
        return;
    }
    wuiDouyinLoadNow(url, mode, title);
}
static void wuiDyConfirmLeave443(int unknown, void (^action)(void),
                                 void (^cancel)(void)) {
    id_t host = wuiTopPresenter();
    id_t cls = K("UIAlertController");
    id_t actCls = K("UIAlertAction");
    if (!host || !cls || !actCls || wuiPresenterBusy(host)) {
        /* 确认框弹不出:留在原页不直接离开(fail-closed) */
        wuiDouyinToast(unknown ? "没确认上传状态，先留在发布页"
                               : "正在上传或发布，先等它完成");
        if (cancel) cancel();
        return;
    }
    id_t alert = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
        cls, S("alertControllerWithTitle:message:preferredStyle:"),
        ns(unknown ? "没确认上传状态" : "正在上传或发布"),
        ns(unknown ? "没能确认有没有未发布草稿，现在离开可能丢草稿，确定离开吗？"
                   : "现在离开可能中断当前作品，确定离开吗？"), 1L);
    void (^yesH)(id_t) = ^(id_t a) {
        (void)a;
        if (action) action();
    };
    void (^noH)(id_t) = ^(id_t a) {
        (void)a;
        if (cancel) cancel();
    };
    id_t yes = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("离开"), 2L, yesH);
    id_t no = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("继续发布"), 1L, noH);
    if (alert && yes && no) {
        v1(alert, "addAction:", no);
        v1(alert, "addAction:", yes);
        vPresent(host, "presentViewController:animated:completion:",
                 alert, 1);
    } else {
        wuiDouyinToast("没确认上传状态，先留在发布页");
        if (cancel) cancel();
    }
}
static void wuiDyGuardLeave(void (^action)(void)) {
    if (!strstr(g_wuiDyRoute, "creator")) {
        if (action) action(); /* 普通推荐页不拦 */
        return;
    }
    wuiDouyinCommand("checkLeave", ^(const char *result) {
        if (result && !strcmp(result, "ok")) {
            if (action) action();
            return;
        }
        if (!(result && !strcmp(result, "busy"))) {
            /* 离开 creator 超时放行461:checkLeave 是同步 JS,
               unconfirmed/missing 只可能是桥超时/页面已走,
               再 fail-closed 会把人困在发布页;放行并记日志。
               真 busy(上传/草稿证据)仍走确认框不放行 */
            crumbLog("webui douyin 离开creator超时放行 result=%s "
                     "webui.douyin", result ? result : "-");
            if (action) action();
            return;
        }
        wuiDyConfirmLeave443(0, action, NULL);
    });
}
static void wuiDyReturnFeed(void) {
    wuiDyGuardLeave(^{
        g_wuiDyPanel[0] = 0;
        if (g_wuiDyWeb && mBool0(g_wuiDyWeb, "canGoBack")) {
            if (respondsTo(g_wuiDyWeb, "setCustomUserAgent:"))
                v1(g_wuiDyWeb, "setCustomUserAgent:",
                   ns("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
                      "AppleWebKit/605.1.15 (KHTML, like Gecko) "
                      "Version/18.4 Safari/605.1.15"));
            wuiDySetMode(DY_MODE_FEED, "推荐");
            /* 返回推荐清精选意图461:goBack 落精选也要纠正 */
            if (respondsTo(g_wuiDyWeb,
                    "evaluateJavaScript:completionHandler:"))
                ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
                    g_wuiDyWeb,
                    S("evaluateJavaScript:completionHandler:"),
                    ns("try{sessionStorage.setItem('idDyIntent','feed');"
                       "sessionStorage.setItem('idDyIntentAt',"
                       "String(Date.now()))}catch(e){}"), NULL);
            v0(g_wuiDyWeb, "goBack");
            /* 返回 resume 重试461:700ms 单次常赶在页面恢复前,
               未播则 1.8/3.5s 再补 immersive+resume */
            long long delays461[3] = {700, 1800, 3500};
            for (int i = 0; i < 3; i++) {
                dispatch_after(
                    dispatch_time(0, delays461[i] * 1000000LL),
                    (void *)&_dispatch_main_q, ^{
                    if (!g_wuiDyVisible ||
                        g_wuiDyMode != DY_MODE_FEED) return;
                    if (i > 0 && g_wuiDyPlaying) return;
                    wuiDouyinCommand("immersive", NULL);
                    wuiDouyinCommand("resume", NULL);
                });
            }
        } else {
            wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                          DY_MODE_FEED, "推荐");
        }
        /* goBack 挂起兜底:4s 还停整页/官方就直达推荐 */
        int epoch461 = g_wuiDyCmdEpoch461;
        dispatch_after(dispatch_time(0, 4200LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            if (!g_wuiDyVisible || epoch461 != g_wuiDyCmdEpoch461)
                return;
            if (g_wuiDyMode == DY_MODE_PAGE &&
                !strstr(g_wuiDyRoute, "creator"))
                wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                              DY_MODE_FEED, "推荐");
        });
    });
}
static void wuiDyOfficial(int on) {
    wuiDouyinCommand(on ? "official" : "immersive",
                     ^(const char *result) {
        (void)result;
        wuiDySetMode(on ? DY_MODE_OFFICIAL : DY_MODE_FEED,
                     on ? "官方界面" : "推荐");
        if (!on) wuiDouyinCommand("resume", NULL);
    });
}
static void wuiDySearchPrompt(void) {
    id_t host = wuiTopPresenter();
    id_t cls = K("UIAlertController");
    id_t actCls = K("UIAlertAction");
    if (!host || !cls || !actCls || wuiPresenterBusy(host)) {
        wuiDouyinToast("搜索暂时打不开");
        return;
    }
    id_t alert = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
        cls, S("alertControllerWithTitle:message:preferredStyle:"),
        ns("搜索抖音"), ns("输入关键词"), 1L);
    if (alert && respondsTo(alert, "addTextFieldWithConfigurationHandler:")) {
        void (^cfg)(id_t) = ^(id_t tf) {
            if (respondsTo(tf, "setPlaceholder:"))
                v1(tf, "setPlaceholder:", ns("视频、用户或话题"));
            if (respondsTo(tf, "setReturnKeyType:"))
                v1Long(tf, "setReturnKeyType:", 9);
        };
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            alert, S("addTextFieldWithConfigurationHandler:"),
            cfg);
    }
    void (^yesH)(id_t) = ^(id_t a) {
        (void)a;
        id_t fields = alert && respondsTo(alert, "textFields")
                      ? m0(alert, "textFields") : NULL;
        id_t tf = fields && countOf(fields) ? atIndex(fields, 0) : NULL;
        const char *q0 = tf && respondsTo(tf, "text")
                        ? utf8(m0(tf, "text")) : "";
        char qbuf461[256];
        snprintf(qbuf461, sizeof(qbuf461), "%s", q0 ? q0 : "");
        char *q = qbuf461;
        while (*q == ' ' || *q == '\t' || *q == '\n') q++;
        char *qe461 = q + strlen(q);
        while (qe461 > q && (qe461[-1] == ' ' || qe461[-1] == '\t' ||
               qe461[-1] == '\n')) *--qe461 = 0;
        if (!q[0]) return;
        if (strlen(q) > 180) q[180] = 0; /* 超长截断不拼坏 URL */
        id_t cs = m1(K("NSCharacterSet"),
                     "characterSetWithCharactersInString:",
                     ns("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
                        "0123456789-._~"));
        id_t enc = cs ? m1(ns(q),
            "stringByAddingPercentEncodingWithAllowedCharacters:", cs) : NULL;
        const char *e = utf8(enc);
        if (!e || !e[0]) return;
        char url[1024];
        snprintf(url, sizeof(url), "https://www.douyin.com/search/%s", e);
        wuiDouyinLoad(url, DY_MODE_PAGE, "搜索");
    };
    id_t yes = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("搜索"), 0L, yesH);
    id_t no = ((id_t (*)(id_t, SEL_T, id_t, long, void *))objc_msgSend)(
        actCls, S("actionWithTitle:style:handler:"),
        ns("取消"), 1L, NULL);
    if (alert && yes && no) {
        v1(alert, "addAction:", no);
        v1(alert, "addAction:", yes);
        vPresent(host, "presentViewController:animated:completion:",
                 alert, 1);
    }
}
static void wuiDyCopyLink(void) {
    /* 先刷 state 拿当前条链接,防快速切条复制上一条/整页 URL */
    wuiDouyinCommand("state", NULL);
    dispatch_after(dispatch_time(0, 350LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        const char *url = strstr(g_wuiDyVideoUrl, "/video/")
            ? g_wuiDyVideoUrl : NULL;
        if (!url) {
            wuiDouyinToast("没拿到这条视频链接");
            return;
        }
        id_t pb = m0(K("UIPasteboard"), "generalPasteboard");
        if (!pb || !respondsTo(pb, "setString:")) {
            wuiDouyinToast("复制失败");
            return;
        }
        v1(pb, "setString:", ns(url));
        const char *back = respondsTo(pb, "string")
            ? utf8(m0(pb, "string")) : "";
        if (back && !strcmp(back, url)) {
            wuiDouyinToast("链接已复制");
            wuiDyHaptic();
        } else wuiDouyinToast("复制失败");
    });
}
static void wuiDySystemShare(void) {
    const char *urlText = g_wuiDyVideoUrl[0] ? g_wuiDyVideoUrl
                                             : "https://www.douyin.com/";
    id_t url = m1(K("NSURL"), "URLWithString:", ns(urlText));
    id_t items = m0(K("NSMutableArray"), "array");
    if (items && url) v1(items, "addObject:", url);
    id_t cls = K("UIActivityViewController");
    id_t host = wuiTopPresenter();
    if (!cls || !host || !items || !countOf(items)) {
        wuiDyCopyLink();
        return;
    }
    id_t vc = m2(m0(cls, "alloc"),
                 "initWithActivityItems:applicationActivities:",
                 items, NULL);
    if (!vc) { wuiDyCopyLink(); return; }
    if (respondsTo(vc, "popoverPresentationController")) {
        id_t pop = m0(vc, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:"))
            v1(pop, "setSourceView:", g_wuiDyBox);
    }
    vPresent(host, "presentViewController:animated:completion:", vc, 1);
}
static void wuiDouyinOpenKind(const char *kind) {
    if (!kind || !g_wuiDyWeb) return;
    wuiDyHaptic();
    int epoch461 = ++g_wuiDyCmdEpoch461;
    if (!strcmp(kind, "comments") || !strcmp(kind, "comment")) {
        wuiDouyinCommand("comment", ^(const char *result) {
            if (epoch461 != g_wuiDyCmdEpoch461) return; /* 迟到回调不改模式 */
            if (!result || strcmp(result, "ok")) {
                wuiDouyinToast(result &&
                    !strcmp(result, "unconfirmed")
                    ? "评论没打开，已恢复官方界面"
                    : "评论入口没找到，已恢复官方界面");
                wuiDyOfficial(1);
            }
        });
    } else if (!strcmp(kind, "share")) {
        wuiDouyinMenu("share");
    } else if (!strcmp(kind, "message")) {
        wuiDouyinLoad("https://www.douyin.com/chat",
                      DY_MODE_PAGE, "私信");
    } else if (!strcmp(kind, "create")) {
        wuiDouyinLoad(
            "https://creator.douyin.com/creator-micro/content/upload",
            DY_MODE_PAGE, "发布视频");
    } else if (!strcmp(kind, "createImage")) {
        wuiDouyinLoad(
            "https://creator.douyin.com/creator-micro/content/upload?default-tab=3",
            DY_MODE_PAGE, "发布图文");
    } else if (!strcmp(kind, "login")) {
        if (g_wuiDyLogin == 1) {
            wuiDouyinOpenKind("profile");
            return;
        }
        wuiDouyinCommand("login", ^(const char *result) {
            if (epoch461 != g_wuiDyCmdEpoch461) return;
            if (!result || strcmp(result, "ok")) {
                wuiDouyinToast(result &&
                    !strcmp(result, "unconfirmed")
                    ? "登录没打开，已恢复官方界面"
                    : "登录入口没找到，已恢复官方界面");
                wuiDyOfficial(1);
            }
        });
    } else if (!strcmp(kind, "profile")) {
        snprintf(g_wuiDyPageTitleText, sizeof(g_wuiDyPageTitleText),
                 "%s", "我的主页");
        wuiDySetText(g_wuiDyPageTitle, "我的主页");
        wuiDouyinCommand("profile", ^(const char *result) {
            if (epoch461 != g_wuiDyCmdEpoch461) return;
            if (!result || strcmp(result, "ok")) wuiDyOfficial(1);
            else wuiDySetMode(DY_MODE_PAGE, "我的主页");
        });
    } else if (!strcmp(kind, "author")) {
        wuiDouyinCommand("author", ^(const char *result) {
            if (epoch461 != g_wuiDyCmdEpoch461) return;
            if (!result || strcmp(result, "ok"))
                wuiDouyinToast("作者主页入口没找到");
            else wuiDySetMode(DY_MODE_PAGE, "作者主页");
        });
    } else if (!strcmp(kind, "search")) {
        wuiDySearchPrompt();
    }
}
static void wuiDyMenuClose(void) {
    if (g_wuiDyMenuSheet)
        vBool(g_wuiDyMenuSheet, "setUserInteractionEnabled:", 0);
    int wasOpen = g_wuiDyMenuKind[0] != 0;
    g_wuiDyMenuKind[0] = 0;
    if (!wasOpen) {
        if (g_wuiDyMenuDim) vBool(g_wuiDyMenuDim, "setHidden:", 1);
        if (g_wuiDyMenuSheet) vBool(g_wuiDyMenuSheet, "setHidden:", 1);
    } else {
        if (g_wuiDyMenuDim)
            wuiAnimView(g_wuiDyMenuDim, CE_ANIM_CLOSE, 1.0,
                        (CGAffine_t){1, 0, 0, 1, 0, 0}, 0.0, ^{
                if (!g_wuiDyMenuKind[0] && g_wuiDyMenuDim)
                    vBool(g_wuiDyMenuDim, "setHidden:", 1);
            });
        if (g_wuiDyMenuSheet)
            wuiAnimView(g_wuiDyMenuSheet, CE_ANIM_CLOSE, 1.0,
                        (CGAffine_t){0.97, 0, 0, 0.97, 0, 40.0},
                        0.0, ^{
                if (!g_wuiDyMenuKind[0] && g_wuiDyMenuSheet)
                    vBool(g_wuiDyMenuSheet, "setHidden:", 1);
            });
    }
    if (g_wuiDyMode == DY_MODE_FEED) wuiDouyinChrome(1, 1);
}
static void wuiDouyinMenu(const char *kind) {
    if (!kind || !g_wuiDyMenuSheet) return;
    snprintf(g_wuiDyMenuKind, sizeof(g_wuiDyMenuKind), "%s", kind);
    int share = !strcmp(kind, "share");
    const char *titlesShare[] = {
        "官方分享", "复制链接", "系统分享", "私信好友",
        "打开官方视频页", "取消", NULL };
    const char *iconsShare[] = {
        "square.and.arrow.up", "link", "person.2",
        "bubble.left.and.bubble.right", "play.rectangle", "xmark" };
    const char *titlesMore[] = {
        "搜索", "我的主页", "作者主页", "私信", "发布视频", "发布图文",
        "创作者中心", "作品管理", "精选",
        g_wuiDyMode == DY_MODE_OFFICIAL ? "沉浸模式" : "恢复官方界面",
        "刷新推荐", "取消", NULL };
    const char *iconsMore[] = {
        "magnifyingglass", "person.crop.circle", "person.crop.square",
        "bubble.left.and.bubble.right", "video.badge.plus",
        "photo.badge.plus", "wand.and.stars", "rectangle.stack",
        "sparkles", "rectangle.inset.filled", "arrow.clockwise",
        "xmark" };
    const char **titles = share ? titlesShare : titlesMore;
    const char **icons = share ? iconsShare : iconsMore;
    int n = 0;
    while (titles[n]) n++;
    { /* 菜单高度封顶:行高按屏高压缩,顶部行点得到 */
        CGRect_t sb461 = screenBounds();
        double avail461 = sb461.size.h - wuiDySafeBottom() - 110 - 86;
        g_wuiDyMenuRowH461 = avail461 / n;
        if (g_wuiDyMenuRowH461 > 54) g_wuiDyMenuRowH461 = 54;
        if (g_wuiDyMenuRowH461 < 40) g_wuiDyMenuRowH461 = 40;
    }
    if (g_wuiDyMenuSheet)
        vBool(g_wuiDyMenuSheet, "setUserInteractionEnabled:", 1);
    wuiDySetText(g_wuiDyMenuTitle, share ? "分享这条视频" : "抖音");
    wuiDySetText(g_wuiDyMenuSub,
                 share ? "选一种方式发出去" : "推荐、私信、评论与发布都在这里");
    id_t subs = respondsTo(g_wuiDyMenuSheet, "subviews")
                ? m0(g_wuiDyMenuSheet, "subviews") : NULL;
    unsigned long oldN = subs ? countOf(subs) : 0;
    for (long i = (long)oldN - 1; i >= 0; i--) {
        id_t v = atIndex(subs, (unsigned long)i);
        if (v && isKindOf(v, "UIButton")) v0(v, "removeFromSuperview");
    }
    CGRect_t sf = frameOf(g_wuiDyMenuSheet);
    double W = sf.size.w > 0 ? sf.size.w + 24 : screenBounds().size.w;
    for (int i = 0; i < n; i++) {
        int cancel = i == n - 1;
        id_t b = initFrame(C("UIButton"),
                           RECT(14, 82 + i * g_wuiDyMenuRowH461, W - 52, g_wuiDyMenuRowH461 - 6));
        if (!b) continue;
        v1(b, "setBackgroundColor:",
           cancel ? m0(K("UIColor"), "clearColor") : ceSoft());
        roundView(b, 16);
        vBool(b, "setClipsToBounds:", 1);
        /* 左图标圆 + 标题 + 右箭头,整行可点 */
        id_t disc = initFrame(C("UIView"), RECT(10, 8, 32, 32));
        if (disc) {
            v1(disc, "setBackgroundColor:",
               cancel ? ceSoft() : tinted(ceAccent(), 0.14));
            roundView(disc, 16);
            vBool(disc, "setUserInteractionEnabled:", 0);
            v1(b, "addSubview:", disc);
            id_t iv = initFrame(C("UIImageView"), RECT(7, 7, 18, 18));
            if (iv) {
                v1(iv, "setImage:", sfSymbol(icons[i], 15.0));
                v1(iv, "setTintColor:",
                   cancel ? ceMuted() : ceAccent());
                v1Long(iv, "setContentMode:", 4);
                vBool(iv, "setUserInteractionEnabled:", 0);
                v1(disc, "addSubview:", iv);
            }
        }
        id_t tl = wuiDyLabel(b, RECT(54, 0, W - 52 - 88, 48),
                             titles[i], 15.5, 0.32,
                             cancel ? ceMuted() : ceInk(), 0, 1);
        (void)tl;
        if (!cancel) {
            id_t ch = initFrame(C("UIImageView"),
                                RECT(W - 52 - 30, 16, 16, 16));
            if (ch) {
                v1(ch, "setImage:", sfSymbol("chevron.right", 12.0));
                v1(ch, "setTintColor:", ceMuted());
                v1Long(ch, "setContentMode:", 4);
                vBool(ch, "setUserInteractionEnabled:", 0);
                v1(b, "addSubview:", ch);
            }
        }
        mLong(b, "setTag:", DY_TAG_MENU_ROW + i);
        v1(b, "setAccessibilityLabel:", ns(titles[i]));
        id_t bridge = wuiDouyinBridgeEnsure();
        if (bridge) {
            vTarget(b, "addTarget:action:forControlEvents:", bridge,
                    S("wuiDouyinButton:"), BTN_EVENT_TOUCH_UP);
            vTarget(b, "addTarget:action:forControlEvents:", bridge,
                    S("wuiDouyinPressDown:"), 1UL);
            vTarget(b, "addTarget:action:forControlEvents:", bridge,
                    S("wuiDouyinPressUp:"), 64UL | 128UL | 256UL);
        }
        v1(g_wuiDyMenuSheet, "addSubview:", b);
        /* 行依次升起,取消行最后落定 */
        CGAffine_t rfrom = {0.97, 0, 0, 0.97, 0, 14.0};
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
            b, S("setTransform:"), rfrom);
        mD(b, "setAlpha:", 0.0);
        id_t rowCopy = b;
        dispatch_after(dispatch_time(0, (30L + i * 35L) * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            CGAffine_t rto = {1, 0, 0, 1, 0, 0};
            wuiAnimView(rowCopy, 0.36, 0.62, rto, 1.0, NULL);
        });
    }
    double sh = 82 + n * g_wuiDyMenuRowH461 + 4;
    vR(g_wuiDyMenuSheet, "setFrame:", RECT(12, 0, W - 24, sh));
    vBool(g_wuiDyMenuDim, "setHidden:", 0);
    mD(g_wuiDyMenuDim, "setAlpha:", 0.0);
    wuiAnimView(g_wuiDyMenuDim, CE_ANIM_OPEN, 1.0,
                (CGAffine_t){1, 0, 0, 1, 0, 0}, 1.0, NULL);
    vBool(g_wuiDyMenuSheet, "setHidden:", 0);
    wuiDouyinLayout();
    if (g_wuiDyBox) {
        v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyMenuDim);
        v1(g_wuiDyBox, "bringSubviewToFront:", g_wuiDyMenuSheet);
    }
    CGAffine_t from = {0.96, 0, 0, 0.96, 0, 36.0};
    CGAffine_t to = {1, 0, 0, 1, 0, 0};
    ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
        g_wuiDyMenuSheet, S("setTransform:"), from);
    mD(g_wuiDyMenuSheet, "setAlpha:", 0.0);
    wuiAnimView(g_wuiDyMenuSheet, CE_ANIM_OPEN, CE_DAWN_DAMPING,
                to, 1.0, NULL);
}
static void wuiDyMenuRow(long row) {
    int share = !strcmp(g_wuiDyMenuKind, "share");
    wuiDyMenuClose();
    if (share) {
        if (row == 0) {
            wuiDouyinCommand("share", ^(const char *result) {
                if (!result || strcmp(result, "ok")) {
                    wuiDouyinToast("官方分享没打开，可复制链接分享");
                    wuiDouyinMenu("share");
                }
            });
        } else if (row == 1) wuiDyCopyLink();
        else if (row == 2) wuiDySystemShare();
        else if (row == 3) {
            wuiDyCopyLink(); /* 私信好友带链接:先复制再进私信粘贴 */
            wuiDouyinToast("链接复制后粘贴给好友");
            dispatch_after(dispatch_time(0, 450LL * 1000000LL),
                           (void *)&_dispatch_main_q, ^{
                wuiDouyinOpenKind("message");
            });
        }
        else if (row == 4 && g_wuiDyVideoUrl[0])
            wuiDouyinLoad(g_wuiDyVideoUrl, DY_MODE_FEED, "推荐");
        return;
    }
    if (row == 0) wuiDySearchPrompt();
    else if (row == 1) wuiDouyinOpenKind("profile");
    else if (row == 2) wuiDouyinOpenKind("author");
    else if (row == 3) wuiDouyinOpenKind("message");
    else if (row == 4) wuiDouyinOpenKind("create");
    else if (row == 5) wuiDouyinOpenKind("createImage");
    else if (row == 6)
        wuiDouyinLoad("https://creator.douyin.com",
                      DY_MODE_PAGE, "创作者中心");
    else if (row == 7)
        wuiDouyinLoad(
            "https://creator.douyin.com/creator-micro/content/manage",
            DY_MODE_PAGE, "作品管理");
    else if (row == 8)
        wuiDouyinLoad("https://www.douyin.com/jingxuan",
                      DY_MODE_PAGE, "精选");
    else if (row == 9)
        wuiDyOfficial(g_wuiDyMode != DY_MODE_OFFICIAL);
    else if (row == 10)
        wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                      DY_MODE_FEED, "推荐");
}
static void wuiDyPause(int suspend) {
    if (!g_wuiDyWeb) return;
    wuiDouyinCommand("pause", NULL);
    /* suspend 时序461:先 pauseAll 完成再 suspend,同帧连发时
       suspend 可能赶在 pause 落地前、恢复时状态不一致 */
    void (^doSuspend461)(void) = ^{
        if (!suspend || !g_wuiDyWeb || g_wuiDyVisible) return;
        if (respondsTo(g_wuiDyWeb,
                       "setAllMediaPlaybackSuspended:completionHandler:"))
            ((void (*)(id_t, SEL_T, signed char, void *))objc_msgSend)(
                g_wuiDyWeb,
                S("setAllMediaPlaybackSuspended:completionHandler:"),
                1, NULL);
    };
    if (respondsTo(g_wuiDyWeb, "pauseAllMediaPlaybackWithCompletionHandler:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            g_wuiDyWeb, S("pauseAllMediaPlaybackWithCompletionHandler:"),
            doSuspend461);
    else doSuspend461();
}
static void wuiDouyinHideNow(void) {
    if (!g_wuiDyBox) return;
    g_wuiDyToastGen++;
    if (g_wuiDyToast) vBool(g_wuiDyToast, "setHidden:", 1);
    wuiDyMenuClose();
    g_wuiDyVisible = 0; /* 先标不可见再 pause/suspend,防时序竞态 */
    int gen = ++g_wuiDyGen;
    wuiDyPause(1);
    id_t box = g_wuiDyBox;
    vBool(box, "setUserInteractionEnabled:", 0);
    CGAffine_t tr = {0.97, 0, 0, 0.97, 0, 32.0};
    wuiAnimView(box, CE_ANIM_CLOSE, 1.0, tr, 0.0, ^{
        if (gen == g_wuiDyGen && box == g_wuiDyBox && !g_wuiDyVisible)
            vBool(box, "setHidden:", 1);
    });
}
static void wuiDouyinClose(void) {
    wuiDyGuardLeave(^{ wuiDouyinHideNow(); });
    crumbLog("webui douyin 收起 webui.douyin");
}
static void wuiDouyinSwitchAI(void) {
    wuiDyGuardLeave(^{ wuiDouyinSwitchAINow(); });
}
static void wuiDouyinSwitchAINow(void) {
    if (!g_wuiDyBox) return;
    wuiDouyinHideNow();
    int gen = g_wuiDyGen;
    dispatch_after(dispatch_time(0, 200LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        if (gen != g_wuiDyGen || g_wuiDyVisible) return;
        wuiEval("go('chat');openAISheet();");
    });
    crumbLog("webui douyin 返回切换AI webui.douyin");
}
static void wuiDyBack(void) {
    double now461 = caNow();
    if (now461 - g_wuiDyBackAt461 < 0.6) return; /* 连点不跨级 */
    g_wuiDyBackAt461 = now461;
    if (g_wuiDyMenuKind[0]) { wuiDyMenuClose(); return; }
    if (g_wuiDyMode == DY_MODE_PANEL) {
        int epoch461 = ++g_wuiDyCmdEpoch461;
        wuiDouyinCommand("closePanel", ^(const char *result) {
            if (epoch461 != g_wuiDyCmdEpoch461) return;
            if (result && !strcmp(result, "ok")) {
                g_wuiDyPanel[0] = 0;
                wuiDySetMode(DY_MODE_FEED, "推荐");
                wuiDouyinCommand("resume", NULL);
            } else {
                wuiDouyinToast("面板没关掉，已恢复官方界面");
                wuiDyOfficial(1);
            }
        });
        return;
    }
    if (g_wuiDyMode == DY_MODE_PAGE ||
        g_wuiDyMode == DY_MODE_OFFICIAL) {
        if (strstr(g_wuiDyRoute, "/chat")) {
            wuiDouyinCommand("chatBack", ^(const char *result) {
                if (!result || strcmp(result, "ok")) wuiDyReturnFeed();
            });
        } else if (g_wuiDyMode == DY_MODE_OFFICIAL) {
            wuiDyOfficial(0);
        } else wuiDyReturnFeed();
        return;
    }
    wuiDyGuardLeave(^{ wuiDouyinSwitchAINow(); });
}
static void wuiOnDouyinButton(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long tag = sender && respondsTo(sender, "tag")
               ? (long)mLL(sender, "tag") : 0;
    if (tag >= DY_TAG_MENU_ROW) {
        wuiDyMenuRow(tag - DY_TAG_MENU_ROW);
        return;
    }
    switch (tag) {
        case DY_TAG_BACK:
        case DY_TAG_PAGE_BACK:
            wuiDyBack();
            break;
        case DY_TAG_LOGIN:
            wuiDouyinOpenKind("login");
            break;
        case DY_TAG_MORE:
            wuiDouyinMenu("more");
            break;
        case DY_TAG_FOLLOW:
            g_wuiDyFeedTab = 1;
            wuiDouyinLayout();
            wuiDouyinLoad("https://www.douyin.com/follow",
                          DY_MODE_FEED, "关注");
            break;
        case DY_TAG_RECOMMEND:
            g_wuiDyFeedTab = 0;
            wuiDouyinLayout();
            wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                          DY_MODE_FEED, "推荐");
            break;
        case DY_TAG_PAGE_MORE:
            wuiDouyinMenu("more");
            break;
        case DY_TAG_CLOSE_PANEL:
            wuiDyBack();
            break;
        case DY_TAG_MESSAGE:
            wuiDouyinOpenKind("message");
            break;
        case DY_TAG_COMMENT:
            wuiDouyinOpenKind("comments");
            break;
        case DY_TAG_SHARE:
            wuiDouyinOpenKind("share");
            break;
        case DY_TAG_CREATE:
            wuiDouyinOpenKind("create");
            break;
        case DY_TAG_RETRY: {
            g_wuiDyReady = 0;
            g_wuiDyLastLoadUrl[0] = 0; /* 重试不被 3s 去重吞 */
            const char *tgt461 = g_wuiDyLoadTarget461[0]
                ? g_wuiDyLoadTarget461
                : (g_wuiDyRoute[0] ? g_wuiDyRoute
                   : "https://www.douyin.com/?recommend=1");
            char tgtCopy461[1024];
            snprintf(tgtCopy461, sizeof(tgtCopy461), "%s", tgt461);
            wuiDouyinLoad(tgtCopy461, g_wuiDyMode,
                          g_wuiDyPageTitleText);
            break;
        }
        case DY_TAG_PAGE_REFRESH:
            wuiDyGuardLeave(^{
                int gen461 = ++g_wuiDyLoadGen;
                g_wuiDyLoadStarted461 = caNow();
                snprintf(g_wuiDyLoadTarget461,
                         sizeof(g_wuiDyLoadTarget461), "%s",
                         g_wuiDyRoute);
                if (g_wuiDyWeb && respondsTo(g_wuiDyWeb, "reload"))
                    v0(g_wuiDyWeb, "reload");
                wuiDyLoading(1, "正在刷新…", 0);
                dispatch_after(dispatch_time(0, 16000LL * 1000000LL),
                               (void *)&_dispatch_main_q, ^{
                    if (gen461 == g_wuiDyLoadGen && g_wuiDyLoadingOn)
                        wuiDyLoading(1, "刷新得有点慢，检查网络后重试。", 1);
                });
            });
            break;
        case DY_TAG_PAGE_SWITCH:
            wuiDyGuardLeave(^{ wuiDouyinSwitchAINow(); });
            break;
        case DY_TAG_MENU_DIM:
            wuiDyMenuClose();
            break;
        default:
            break;
    }
}
static void wuiDyApplyState(id_t body) {
    const char *modeK[1] = { "mode" };
    const char *panelK[1] = { "panel" };
    const char *routeK[1] = { "route" };
    const char *idK[1] = { "videoId" };
    const char *urlK[1] = { "videoUrl" };
    const char *mode = wuiGetStr(body, modeK, 1);
    const char *panel = wuiGetStr(body, panelK, 1);
    const char *route = wuiGetStr(body, routeK, 1);
    const char *href461 = wuiGetStr(body, (const char *[]){"href"}, 1);
    int muted461 = wuiGetBool(body, (const char *[]){"muted"}, 1, 0);
    /* 旧页 state 不关新整页 loading:loading 中且 href 与目标
       路径不符(非重定向同 host)直接忽略本条 */
    if (g_wuiDyLoadingOn && g_wuiDyMode == DY_MODE_PAGE &&
        g_wuiDyLoadTarget461[0] && href461 && href461[0]) {
        const char *tp461 = strstr(g_wuiDyLoadTarget461, ".com");
        tp461 = tp461 ? tp461 + 4 : g_wuiDyLoadTarget461;
        char tpath461[256];
        snprintf(tpath461, sizeof(tpath461), "%s", tp461);
        char *tq461 = strchr(tpath461, '?');
        if (tq461) *tq461 = 0;
        if (tpath461[0] && strcmp(tpath461, "/") &&
            !(route && !strncmp(route, tpath461, strlen(tpath461))) &&
            !strstr(href461, "creator.douyin.com"))
            return;
    }
    const char *vid = wuiGetStr(body, idK, 1);
    const char *vurl = wuiGetStr(body, urlK, 1);
    int ready = wuiGetBool(body, (const char *[]){"ready"}, 1, 0);
    int login = wuiGetInt(body, (const char *[]){"login"}, 1, -1, NULL);
    int playing = wuiGetBool(body, (const char *[]){"playing"}, 1, 0);
    int wasReady = g_wuiDyReady;
    int wasLogin = g_wuiDyLogin;
    int wasConfirmed = g_wuiDyLoginConfirmed443;
    if (ready) g_wuiDyReady = 1;
    wuiDyLoginLoad443();
    if (login == 0 || login == 1) {
        /* 确定态才更新显示+落盘;未知不覆盖上次已知/已确认 */
        if (g_wuiDyLogin != login || !g_wuiDyLoginConfirmed443)
            wuiDyLoginPersist443(login);
        g_wuiDyLogin = login;
        g_wuiDyLoginConfirmed443 = 1;
    }
    int wasPlaying461 = g_wuiDyPlaying;
    g_wuiDyPlaying = playing;
    if (playing && !wasPlaying461 && g_wuiDyVisible) {
        /* 音频互斥:抖音起播暂停音乐,不双音频叠播 */
        id_t bridge461 = K("IDMusicBridge");
        if (bridge461 && ceSafeSel(bridge461, "stateJSON") &&
            ceSafeSel(bridge461, "toggle")) {
            const char *mj461 = utf8(m0(bridge461, "stateJSON"));
            if (mj461 && strstr(mj461, "\"playing\":true")) {
                v0(bridge461, "toggle");
                crumbLog("webui douyin 起播暂停音乐 webui.douyin");
            }
        }
        if (muted461 && !g_wuiDyMutedToast461) {
            g_wuiDyMutedToast461 = 1;
            wuiDouyinToast("抖音静音中，点一下画面恢复声音");
        }
    }
    if (!muted461) g_wuiDyMutedToast461 = 0;
    snprintf(g_wuiDyPanel, sizeof(g_wuiDyPanel), "%s",
             panel ? panel : "");
    if (href461 && href461[0] &&
        (strstr(href461, "douyin.com") || strstr(href461, "iesdouyin.com")))
        snprintf(g_wuiDyRoute, sizeof(g_wuiDyRoute), "%s", href461);
    else if (route && route[0])
        snprintf(g_wuiDyRoute, sizeof(g_wuiDyRoute),
                 "https://www.douyin.com%s", route);
    if (route && !strncmp(route, "/follow", 7)) g_wuiDyFeedTab = 1;
    else if (route && (!strcmp(route, "/") ||
             !strncmp(route, "/?recommend", 11)))
        g_wuiDyFeedTab = 0;
    if (vid) snprintf(g_wuiDyVideoId, sizeof(g_wuiDyVideoId), "%s", vid);
    if (vurl && (!strncmp(vurl, "https://", 8) ||
                 !strncmp(vurl, "http://", 7)))
        snprintf(g_wuiDyVideoUrl, sizeof(g_wuiDyVideoUrl), "%s", vurl);
    int modeBefore461 = g_wuiDyMode;
    if (mode && !strcmp(mode, "panel") &&
        g_wuiDyMode == DY_MODE_FEED)
        wuiDySetMode(DY_MODE_PANEL, "抖音");
    else if (mode && !strcmp(mode, "feed") &&
             g_wuiDyMode != DY_MODE_FEED &&
             g_wuiDyMode != DY_MODE_OFFICIAL)
        wuiDySetMode(DY_MODE_FEED, "推荐"); /* 整页 SPA 回流恢复底栏/tab */
    else if (mode && !strcmp(mode, "page") &&
             (g_wuiDyMode == DY_MODE_FEED ||
              g_wuiDyMode == DY_MODE_PANEL))
        wuiDySetMode(DY_MODE_PAGE, g_wuiDyPageTitleText);
    else if (mode && !strcmp(mode, "official") &&
             g_wuiDyMode != DY_MODE_OFFICIAL)
        wuiDySetMode(DY_MODE_OFFICIAL, "官方界面");
    if (g_wuiDyReady) wuiDyLoading(0, NULL, 0);
    if (!wasReady && g_wuiDyReady && !g_wuiDyHintShown) {
        wuiDouyinChrome(1, 1);
        dispatch_after(dispatch_time(0, 3400LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            g_wuiDyHintShown = 1;
        });
    } else if (wasLogin != g_wuiDyLogin &&
               g_wuiDyMode == DY_MODE_FEED) {
        wuiDouyinChrome(g_wuiDyChromeOn, g_wuiDyChromeOn);
    }
    if (wasConfirmed && wasLogin == 0 && login == 1)
        wuiDouyinToast("抖音已登录"); /* 上次已知→1 不重复报 */
    /* 每条 state 不全量 layout:mode/login/ready 变才布局 */
    if (modeBefore461 != g_wuiDyMode || wasLogin != g_wuiDyLogin ||
        wasReady != g_wuiDyReady)
        wuiDouyinLayout();
    else
        wuiDyLayoutIfChanged443();
    /* 状态低频日志:旧版只有打开/复用/返回,加载完成/登录态/
       推荐或精选/播放状态全缺。元组(ready/login/feed/playing/
       mode)变化才记;仅 playing 变化(刷视频 pause/play 连发)
       5s 节流,节流期不更新已记元组,到期后下一状态补记现值 */
    { const char *r = route ? route : "";
      const char *feed = strstr(r, "jingxuan") ? "精选"
          : (g_wuiDyMode == DY_MODE_FEED ? "推荐"
          : (g_wuiDyMode == DY_MODE_PANEL ? "面板"
          : (g_wuiDyMode == DY_MODE_OFFICIAL ? "官方" : "整页")));
      static int logReady = -1, logLogin = -2, logPlaying = -1, logMode = -1;
      static char logFeed[16]; static double logAt;
      int keyChanged = g_wuiDyReady != logReady ||
                       g_wuiDyLogin != logLogin ||
                       g_wuiDyMode != logMode || strcmp(feed, logFeed);
      int playChanged = playing != logPlaying;
      double nowDy = caNow();
      if (keyChanged || (playChanged && nowDy - logAt >= 5.0)) {
          logReady = g_wuiDyReady; logLogin = g_wuiDyLogin;
          logPlaying = playing; logMode = g_wuiDyMode; logAt = nowDy;
          snprintf(logFeed, sizeof(logFeed), "%s", feed);
          crumbLog("webui douyin 状态 ready=%d login=%d feed=%s playing=%d "
                   "mode=%d route=%s webui.douyin",
                   g_wuiDyReady, g_wuiDyLogin, feed, playing,
                   g_wuiDyMode,
                   r[0] ? r : "-");
          if (g_wuiDyReady && !wasReady)
              ceMemDiag("douyin就绪", 0);
      } }
}
static void wuiOnDouyinMessage(id_t self, SEL_T cmd, id_t ucc, id_t msg) {
    (void)self; (void)cmd; (void)ucc;
    if (!msg || !respondsTo(msg, "name") ||
        strcmp(utf8(m0(msg, "name")), "idDouyin")) return;
    id_t frame = respondsTo(msg, "frameInfo") ? m0(msg, "frameInfo") : NULL;
    if (!frame || !mBool0(frame, "isMainFrame")) return;
    id_t req = respondsTo(frame, "request") ? m0(frame, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *host = url && respondsTo(url, "host")
                       ? utf8(m0(url, "host")) : "";
    if (!wuiDouyinHostAllowed(host)) return;
    id_t body = respondsTo(msg, "body") ? m0(msg, "body") : NULL;
    if (!body || !isKindOf(body, "NSDictionary")) return;
    const char *typeK[1] = { "type" };
    const char *type = wuiGetStr(body, typeK, 1);
    if (!type) return;
    if (!strcmp(type, "state")) {
        wuiDyApplyState(body);
    } else if (!strcmp(type, "progress")) {
        id_t v = wuiGet(body, "value");
        double p = v ? mDouble(v, "doubleValue") : 0;
        if (p < 0) p = 0;
        if (p > 1) p = 1;
        g_wuiDyProgress = p;
        wuiDyProgressLayout443(); /* 只更新进度,不全量 layout */
    } else if (!strcmp(type, "cmdResult")) {
        int gen = wuiGetInt(body, (const char *[]){"gen"}, 1, 0, NULL);
        const char *resultK[1] = { "result" };
        const char *result = wuiGetStr(body, resultK, 1);
        if (gen > 0)
            wuiDyCmdResolve443(gen, result ? result : "unconfirmed");
    } else if (!strcmp(type, "leaveGuard")) {
        /* 创作者页内导航被 JS 拦截:确认后放行原点击/跳转 */
        wuiDyConfirmLeave443(0, ^{
            wuiDouyinCommand("leaveProceed", NULL);
        }, ^{
            wuiDouyinCommand("leaveCancel", NULL);
        });
    } else if (!strcmp(type, "net")) {
        int online461 = wuiGetBool(body, (const char *[]){"online"}, 1, 1);
        if (!online461) wuiDouyinToast("网络断了，恢复后自动续播");
        else {
            wuiDouyinToast("网络恢复了");
            if (g_wuiDyVisible && g_wuiDyMode == DY_MODE_FEED)
                wuiDouyinCommand("resume", NULL);
        }
    } else if (!strcmp(type, "external")) {
        const char *url461 = wuiGetStr(body, (const char *[]){"url"}, 1);
        if (url461 && (!strncmp(url461, "tel:", 4) ||
                       !strncmp(url461, "mailto:", 7) ||
                       !strncmp(url461, "sms:", 4)))
            openURLString(url461);
        else wuiDouyinToast("已拦截外部跳转，不跳出抖音");
    } else if (!strcmp(type, "panel")) {
        if (!g_wuiDyVisible) return; /* 后台桥消息不切页 */
        const char *kindK[1] = { "kind" };
        const char *kind = wuiGetStr(body, kindK, 1);
        if (kind && (!strcmp(kind, "comments") ||
                     !strcmp(kind, "message") ||
                     !strcmp(kind, "share") ||
                     !strcmp(kind, "create")))
            wuiDouyinOpenKind(kind);
    } else if (!strcmp(type, "chromeToggle")) {
        if (!g_wuiDyVisible) return;
        int show461 = wuiGetBool(body, (const char *[]){"show"}, 1, -1);
        if (show461 == 1) wuiDouyinChrome(1, 1);
        else wuiDouyinChrome(!g_wuiDyChromeOn, !g_wuiDyChromeOn);
    } else if (!strcmp(type, "liked")) {
        const char *resultK[1] = { "result" };
        const char *result = wuiGetStr(body, resultK, 1);
        if (result && (!strcmp(result, "ok") ||
                       !strcmp(result, "already"))) {
            wuiDyHaptic();
            if (!strcmp(result, "ok")) wuiDouyinToast("已点赞");
        } else if (result && !strcmp(result, "unconfirmed"))
            wuiDouyinToast("点赞没确认，再点一次看看");
        else if (result && !strcmp(result, "login"))
            wuiDouyinToast("先登录抖音再点赞");
        else wuiDouyinToast("点赞入口没找到");
    }
}
static id_t wuiOnDouyinCreateWebView(id_t self, SEL_T cmd, id_t web,
                                     id_t cfg, id_t act, id_t features) {
    (void)self; (void)cmd; (void)cfg; (void)features;
    id_t req = act && respondsTo(act, "request") ? m0(act, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *scheme = url && respondsTo(url, "scheme")
                         ? utf8(m0(url, "scheme")) : "";
    const char *host = url && respondsTo(url, "host")
                       ? utf8(m0(url, "host")) : "";
    int httpOk = scheme && (!strcmp(scheme, "http") ||
                            !strcmp(scheme, "https"));
    if (httpOk && wuiDouyinHostAllowed(host)) {
        /* _blank 进同一状态机:mode/标题/route/草稿守卫都更新 */
        const char *u461 = url && respondsTo(url, "absoluteString")
            ? utf8(m0(url, "absoluteString")) : "";
        if (u461 && u461[0]) {
            int page461 = strstr(u461, "creator.douyin.com") ||
                strstr(u461, "/chat") || strstr(u461, "/search") ||
                strstr(u461, "/user/") || strstr(u461, "/jingxuan") ||
                strstr(u461, "passport");
            wuiDouyinLoad(u461, page461 ? DY_MODE_PAGE : DY_MODE_FEED,
                          page461 ? "抖音" : "推荐");
        }
    } else if (scheme && !strcmp(scheme, "about")) {
        wuiDouyinOpenKind("login"); /* about:blank 登录流程不吞 */
    } else if (scheme) {
        wuiDouyinToast("已拦截外部跳转，不跳出抖音");
        crumbLog("webui douyin 拦截新窗口 host=%s webui.douyin",
                 host ? host : "-");
    }
    return NULL;
}
static void wuiOnDouyinNavStart(id_t self, SEL_T cmd, id_t web, id_t nav) {
    (void)self; (void)cmd;
    if (web != g_wuiDyWeb) return;
    g_wuiDyLastNav461 = nav;
    if (g_wuiDyMode == DY_MODE_PAGE || !g_wuiDyReady)
        wuiDyLoading(1, g_wuiDyMode == DY_MODE_PAGE
                     ? "正在打开…" : "正在打开抖音…", 0);
}
static void wuiOnDouyinNavFinish(id_t self, SEL_T cmd, id_t web, id_t nav) {
    (void)self; (void)cmd;
    if (web != g_wuiDyWeb) return;
    if (nav && g_wuiDyLastNav461 && nav != g_wuiDyLastNav461)
        return; /* 旧导航 finish 不串扰新页面 */
    id_t url = respondsTo(web, "URL") ? m0(web, "URL") : NULL;
    const char *u = url && respondsTo(url, "absoluteString")
                    ? utf8(m0(url, "absoluteString")) : "";
    if (u && u[0]) snprintf(g_wuiDyRoute, sizeof(g_wuiDyRoute), "%s", u);
    if (g_wuiDyMode == DY_MODE_PAGE) wuiDyLoading(0, NULL, 0);
    if (g_wuiDyMediaYield461)
        wuiDouyinCommand("mediaYield", NULL); /* 新页面恢复让位 */
    wuiDouyinCommand("refresh", NULL);
    dispatch_after(dispatch_time(0, 900LL * 1000000LL),
                   (void *)&_dispatch_main_q, ^{
        if (g_wuiDyVisible) wuiDouyinCommand("state", NULL);
    });
    crumbLog("webui douyin 加载完成 route=%s mode=%d ready=%d login=%d "
             "playing=%d webui.douyin",
             g_wuiDyRoute, g_wuiDyMode, g_wuiDyReady, g_wuiDyLogin,
             g_wuiDyPlaying);
}
static void wuiOnDouyinNavFail(id_t self, SEL_T cmd, id_t web,
                               id_t nav, id_t err) {
    (void)self; (void)cmd;
    if (web != g_wuiDyWeb) return;
    if (nav && g_wuiDyLastNav461 && nav != g_wuiDyLastNav461)
        return;
    long code = err && respondsTo(err, "code")
                ? (long)mLL(err, "code") : 0;
    if (code == -999) return;
    const char *d = err && respondsTo(err, "localizedDescription")
                    ? utf8(m0(err, "localizedDescription")) : "";
    crumbLog("webui douyin 加载失败 code=%ld err=%s webui.douyin",
             code, d ? d : "-");
    if (!g_wuiDyReady || g_wuiDyMode == DY_MODE_PAGE)
        wuiDyLoading(1, "抖音没打开，检查网络后重试。", 1);
    else wuiDouyinToast("页面加载失败");
}
static void wuiOnDouyinNavPolicy(id_t self, SEL_T cmd, id_t web,
                                 id_t act, void *handler) {
    (void)self; (void)cmd; (void)web;
    int allow = 0;
    id_t req = act && respondsTo(act, "request") ? m0(act, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *scheme = url && respondsTo(url, "scheme")
                         ? utf8(m0(url, "scheme")) : "";
    const char *host = url && respondsTo(url, "host")
                       ? utf8(m0(url, "host")) : "";
    id_t target = act && respondsTo(act, "targetFrame")
                  ? m0(act, "targetFrame") : NULL;
    int mainFrame = !target ||
        (respondsTo(target, "isMainFrame") &&
         mBool0(target, "isMainFrame"));
    int httpOk = scheme && (!strcmp(scheme, "http") ||
                            !strcmp(scheme, "https"));
    if (!httpOk) {
        if (scheme && (!strcmp(scheme, "about") ||
                       !strcmp(scheme, "blob") ||
                       !strcmp(scheme, "data")))
            allow = 1;
        else {
            /* snssdk/itms 等私有唤起 scheme 静默拦截不弹提示,
               页面常自动尝试唤起 App,弹 toast 反而打扰刷视频 */
            if (scheme && (!strcmp(scheme, "tel") ||
                           !strcmp(scheme, "mailto") ||
                           !strcmp(scheme, "sms"))) {
                const char *u461 = url &&
                    respondsTo(url, "absoluteString")
                    ? utf8(m0(url, "absoluteString")) : "";
                if (u461 && u461[0]) openURLString(u461);
            } else if (scheme && !strcmp(scheme, "download")) {
                wuiDouyinToast("下载链接已拦截");
            }
            int priv = scheme && (!strncmp(scheme, "snssdk", 6) ||
                !strncmp(scheme, "itms", 4) ||
                !strcmp(scheme, "douyin") || !strcmp(scheme, "aweme") ||
                !strncmp(scheme, "sslocal", 7) ||
                !strcmp(scheme, "bitbrowser"));
            if (!priv && scheme && strcmp(scheme, "tel") &&
                strcmp(scheme, "mailto") && strcmp(scheme, "sms") &&
                strcmp(scheme, "download"))
                wuiDouyinToast("已拦截外部跳转，不跳出抖音");
            crumbLog("webui douyin 拦截 scheme=%s host=%s webui.douyin",
                     scheme ? scheme : "-", host ? host : "-");
        }
    } else if (mainFrame && !wuiDouyinHostAllowed(host)) {
        wuiDouyinToast("已拦截外部链接，不跳出抖音");
        crumbLog("webui douyin 拦截外链 host=%s webui.douyin",
                 host ? host : "-");
    } else allow = 1;
    if (handler) ((void (^)(long))handler)(allow ? 1L : 0L);
}
static void wuiOnDouyinMediaCapture(id_t self, SEL_T cmd, id_t web,
                                    id_t origin, id_t frame, long type,
                                    void *handler) {
    (void)self; (void)cmd; (void)web; (void)frame; (void)type;
    const char *host = origin && respondsTo(origin, "host")
                       ? utf8(m0(origin, "host")) : "";
    long decision = 0; /* deny */
    if (host && !strcmp(host, "creator.douyin.com") &&
        g_wuiDyMode == DY_MODE_PAGE)
        decision = 1; /* grant,系统仍弹相机/麦克风权限 */
    if (handler) ((void (^)(long))handler)(decision);
}
static void wuiDyReleaseHidden461(void) {
    if (g_wuiDyVisible || !g_wuiDyBox) return;
    /* 内存警告且隐藏:整层释放,下次打开重建(登录靠持久化 store) */
    id_t box = g_wuiDyBox;
    if (respondsTo(box, "removeFromSuperview"))
        v0(box, "removeFromSuperview");
    g_wuiDyBox = NULL; g_wuiDyWeb = NULL;
    g_wuiDyTopBack = g_wuiDyTopLogin = g_wuiDyTopMore = NULL;
    g_wuiDyTopGroup = g_wuiDyTopPill = g_wuiDyTopDivider = NULL;
    g_wuiDyTabFollow = g_wuiDyTabRecommend = NULL;
    g_wuiDyTabUnderline = NULL;
    g_wuiDyTopClose = g_wuiDyBottomBar = g_wuiDyHint = NULL;
    g_wuiDyProgressTrack = g_wuiDyProgressFill = NULL;
    g_wuiDyLoading = g_wuiDyLoadingCard = g_wuiDySpinner = NULL;
    g_wuiDyLoadingLabel = g_wuiDyRetry = g_wuiDyToast = NULL;
    g_wuiDyPageBar = g_wuiDyPageTitle = NULL;
    g_wuiDyMenuDim = g_wuiDyMenuSheet = g_wuiDyMenuTitle = NULL;
    g_wuiDyMenuSub = g_wuiDyMenuGrabber = NULL;
    g_wuiDyReady = 0; g_wuiDyPlaying = 0; g_wuiDyMode = DY_MODE_FEED;
    g_wuiDyPanel[0] = 0; g_wuiDyMenuKind[0] = 0;
    v0(box, "release");
    crumbLog("webui douyin 内存警告释放隐藏层 webui.douyin");
}
static void wuiOnDouyinLifecycle461(id_t self, SEL_T cmd, id_t note) {
    (void)self; (void)cmd;
    const char *name = note && respondsTo(note, "name")
        ? utf8(m0(note, "name")) : "";
    if (!name) return;
    if (strstr(name, "DidReceiveMemoryWarning")) {
        if (!g_wuiDyVisible) wuiDyReleaseHidden461();
        else wuiDouyinCommand("pause", NULL);
    } else if (strstr(name, "DidEnterBackground")) {
        if (g_wuiDyWeb) wuiDyPause(1); /* 后台不出声 */
    } else if (strstr(name, "WillEnterForeground")) {
        if (g_wuiDyVisible && g_wuiDyWeb) {
            wuiDouyinCommand("state", NULL);
            if (g_wuiDyMode == DY_MODE_FEED)
                wuiDouyinCommand("resume", NULL);
        }
    }
}
static void wuiOnDouyinWebContentTerminate461(id_t self, SEL_T cmd,
                                              id_t web) {
    (void)self; (void)cmd;
    if (web != g_wuiDyWeb) return;
    g_wuiDyReady = 0;
    wuiDouyinToast("抖音页面崩溃，正在恢复");
    char route461[1024];
    snprintf(route461, sizeof(route461), "%s",
             g_wuiDyRoute[0] ? g_wuiDyRoute
             : "https://www.douyin.com/?recommend=1");
    g_wuiDyLastLoadUrl[0] = 0;
    wuiDyLoading(1, "正在恢复抖音…", 0);
    wuiDyLoadURL(route461);
}
static void wuiOnDouyinJSAlert461(id_t self, SEL_T cmd, id_t web,
                                  id_t msg, id_t frame, void *done) {
    /* 已有弹窗时排队重试,不静默取消 */
    id_t host = wuiTopPresenter();
    if (host && wuiPresenterBusy(host)) {
        void *doneCopy461 = _Block_copy(done);
        id_t msgCopy461 = msg;
        dispatch_after(dispatch_time(0, 900LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            wuiOnDouyinJSAlert461(self, cmd, web, msgCopy461,
                                  frame, doneCopy461);
        });
        return;
    }
    wuiOnJSAlert(self, cmd, web, msg, frame, done);
}
static void wuiOnDouyinJSConfirm461(id_t self, SEL_T cmd, id_t web,
                                    id_t msg, id_t frame, void *done) {
    id_t host = wuiTopPresenter();
    if (host && wuiPresenterBusy(host)) {
        void *doneCopy461 = _Block_copy(done);
        id_t msgCopy461 = msg;
        dispatch_after(dispatch_time(0, 900LL * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            wuiOnDouyinJSConfirm461(self, cmd, web, msgCopy461,
                                    frame, doneCopy461);
        });
        return;
    }
    wuiOnJSConfirm(self, cmd, web, msg, frame, done);
}
static id_t wuiDouyinBridgeEnsure(void) {
    if (g_wuiDyBridge) return g_wuiDyBridge;
    void *cls = C("CEDouyinBridge");
    if (!cls) {
        cls = objc_allocateClassPair(C("NSObject"), "CEDouyinBridge", 0);
        if (!cls) return NULL;
        class_addMethod(cls,
            S("userContentController:didReceiveScriptMessage:"),
            (void *)wuiOnDouyinMessage, "v32@0:8@16@24");
        class_addMethod(cls, S("wuiDouyinButton:"),
                        (void *)wuiOnDouyinButton, "v24@0:8@16");
        class_addMethod(cls, S("wuiDouyinPressDown:"),
                        (void *)wuiOnMusicWebPressDown, "v24@0:8@16");
        class_addMethod(cls, S("wuiDouyinPressUp:"),
                        (void *)wuiOnMusicWebPressUp, "v24@0:8@16");
        class_addMethod(cls, S("webView:didStartProvisionalNavigation:"),
                        (void *)wuiOnDouyinNavStart, "v32@0:8@16@24");
        class_addMethod(cls, S("webView:didFinishNavigation:"),
                        (void *)wuiOnDouyinNavFinish, "v32@0:8@16@24");
        class_addMethod(cls,
            S("webView:didFailNavigation:withError:"),
            (void *)wuiOnDouyinNavFail, "v40@0:8@16@24@32");
        class_addMethod(cls,
            S("webView:didFailProvisionalNavigation:withError:"),
            (void *)wuiOnDouyinNavFail, "v40@0:8@16@24@32");
        class_addMethod(cls,
            S("webView:decidePolicyForNavigationAction:decisionHandler:"),
            (void *)wuiOnDouyinNavPolicy, "v40@0:8@16@24@32");
        class_addMethod(cls,
            S("webView:createWebViewWithConfiguration:"
              "forNavigationAction:windowFeatures:"),
            (void *)wuiOnDouyinCreateWebView, "@48@0:8@16@24@32@40");
        class_addMethod(cls,
            S("webView:runJavaScriptAlertPanelWithMessage:"
              "initiatedByFrame:completionHandler:"),
            (void *)wuiOnDouyinJSAlert461, "v48@0:8@16@24@32@40");
        class_addMethod(cls,
            S("webView:runJavaScriptConfirmPanelWithMessage:"
              "initiatedByFrame:completionHandler:"),
            (void *)wuiOnDouyinJSConfirm461, "v48@0:8@16@24@32@40");
        class_addMethod(cls,
            S("webViewWebContentProcessDidTerminate:"),
            (void *)wuiOnDouyinWebContentTerminate461, "v24@0:8@16");
        class_addMethod(cls, S("wuiDyLifecycle461:"),
                        (void *)wuiOnDouyinLifecycle461, "v24@0:8@16");
        class_addMethod(cls,
            S("webView:runJavaScriptTextInputPanelWithPrompt:"
              "defaultText:initiatedByFrame:completionHandler:"),
            (void *)wuiOnJSPrompt, "v56@0:8@16@24@32@40@48");
        class_addMethod(cls,
            S("webView:runOpenPanelWithParameters:"
              "initiatedByFrame:completionHandler:"),
            (void *)wuiOnOpenPanel, "v48@0:8@16@24@32@40");
        class_addMethod(cls,
            S("webView:requestMediaCapturePermissionForOrigin:"
              "initiatedByFrame:type:decisionHandler:"),
            (void *)wuiOnDouyinMediaCapture, "v56@0:8@16@24@32q40@48");
        objc_registerClassPair(cls);
    }
    g_wuiDyBridge = m0(m0((id_t)cls, "alloc"), "init");
    if (g_wuiDyBridge) v0(g_wuiDyBridge, "retain");
    if (g_wuiDyBridge && !g_wuiDyLifecycle461) {
        g_wuiDyLifecycle461 = 1;
        id_t center461 = m0(K("NSNotificationCenter"), "defaultCenter");
        const char *names461[3] = {
            "UIApplicationDidReceiveMemoryWarningNotification",
            "UIApplicationDidEnterBackgroundNotification",
            "UIApplicationWillEnterForegroundNotification" };
        for (int i = 0; i < 3; i++)
            if (center461)
                ((void (*)(id_t, SEL_T, id_t, SEL_T, id_t, id_t))objc_msgSend)(
                    center461, S("addObserver:selector:name:object:"),
                    g_wuiDyBridge, S("wuiDyLifecycle461:"),
                    ns(names461[i]), NULL);
    }
    return g_wuiDyBridge;
}
static void wuiDyShow(void) {
    if (!g_wuiDyBox || !g_rootView) return;
    g_wuiDyVisible = 1;
    int showGen461 = ++g_wuiDyGen;
    /* suspend 时序461:unsuspend 完成回调里才 resume,同帧
       resume 会在仍 suspended 时 play 失败且无重试 */
    void (^afterUnsuspend461)(void) = ^{
        if (showGen461 != g_wuiDyGen || !g_wuiDyVisible) return;
        if (g_wuiDyMode == DY_MODE_FEED)
            wuiDouyinCommand("resume", NULL);
        wuiDouyinCommand("state", NULL);
    };
    if (g_wuiDyWeb && respondsTo(g_wuiDyWeb,
            "setAllMediaPlaybackSuspended:completionHandler:"))
        ((void (*)(id_t, SEL_T, signed char, void *))objc_msgSend)(
            g_wuiDyWeb,
            S("setAllMediaPlaybackSuspended:completionHandler:"),
            0, afterUnsuspend461);
    else afterUnsuspend461();
    if (g_wuiDyLoadTimeoutPending461 && g_wuiDyLoadingOn) {
        g_wuiDyLoadTimeoutPending461 = 0;
        wuiDyLoading(1, "抖音打开得有点慢，检查网络后重试。", 1);
    } else if (g_wuiDyLoadingOn && g_wuiDyLoadStarted461 > 0 &&
               caNow() - g_wuiDyLoadStarted461 > 16) {
        wuiDyLoading(1, "抖音打开得有点慢，检查网络后重试。", 1);
    }
    if (g_wuiDyMediaYield461)
        wuiDouyinCommand("mediaYield", NULL);
    if (g_dockBar) vBool(g_dockBar, "setHidden:", 1);
    if (g_dbTitleAvatar) mD(g_dbTitleAvatar, "setAlpha:", 0.01);
    vBool(g_wuiDyBox, "setHidden:", 0);
    vBool(g_wuiDyBox, "setUserInteractionEnabled:", 1);
    v1(g_rootView, "bringSubviewToFront:", g_wuiDyBox);
    wuiDouyinLayout();
    CGAffine_t from = {0.96, 0, 0, 0.96, 0, 32.0};
    CGAffine_t to = {1, 0, 0, 1, 0, 0};
    ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(
        g_wuiDyBox, S("setTransform:"), from);
    mD(g_wuiDyBox, "setAlpha:", 0.0);
    wuiAnimView(g_wuiDyBox, CE_ANIM_OPEN, CE_DAWN_DAMPING, to, 1.0, NULL);
    wuiDouyinChrome(g_wuiDyMode == DY_MODE_FEED,
                    g_wuiDyMode == DY_MODE_FEED);
    /* 复用自动播461:unsuspend 回调外再兜底补播两次,
       复用层视频未就绪/回调丢失也不停在暂停画面 */
    long long showDelays461[2] = {900, 2200};
    for (int i = 0; i < 2; i++) {
        dispatch_after(dispatch_time(0, showDelays461[i] * 1000000LL),
                       (void *)&_dispatch_main_q, ^{
            if (showGen461 != g_wuiDyGen || !g_wuiDyVisible ||
                g_wuiDyMode != DY_MODE_FEED || g_wuiDyPlaying)
                return;
            wuiDouyinCommand("resume", NULL);
        });
    }
}
/* v9 单层轻透玻璃:顶部胶囊/圆与底部栏同一规格——只留一层
   玻璃本体,宿主透明无描边,不裁剪玻璃边缘(裁剪=内高光错位/
   双边),阴影走同圆角路径一份。 */
static void wuiDyGlassV9(id_t view, double radius) {
    if (!view) return;
    applyLiquidGlass(view, radius, NULL);
    roundView(view, radius);
    vBool(view, "setClipsToBounds:", 0);
    v1(view, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    id_t layer = m0(view, "layer");
    if (layer) {
        vBool(layer, "setMasksToBounds:", 0);
        mD(layer, "setBorderWidth:", 0.0);
    }
    addShadow(view, 1.0, 14.0, 5.0);
}
static void wuiDyTabStyle(id_t btn, int active) {
    if (!btn) return;
    mCN(btn, "setTitleColor:forState:",
        rgbd(1, 1, 1, active ? 1.0 : 0.55), 0);
    id_t lbl = respondsTo(btn, "titleLabel") ? m0(btn, "titleLabel")
                                             : NULL;
    if (lbl) {
        v1(lbl, "setFont:",
           mDD(K("UIFont"), "systemFontOfSize:weight:",
               17.0, active ? 0.46 : 0.28));
        v1(lbl, "setShadowColor:", rgbd(0, 0, 0, 0.45));
        vSize(lbl, "setShadowOffset:", (CGSize_t){0, 1});
    }
}
static id_t wuiDyDockButton(id_t bar, const char *symbol,
                            const char *title, long tag, int primary) {
    id_t b = wuiDyButton(bar, RECT(0, 0, 80, 60), symbol, NULL,
                         tag, primary ? 15 : 19, 0, ceWhite());
    if (!b) return NULL;
    v1(b, "setAccessibilityLabel:", ns(title));
    if (respondsTo(b, "setImageEdgeInsets:"))
        vEdge(b, "setImageEdgeInsets:",
              (UIEdgeInsets_t){-20, 0, 0, 0});
    if (primary) {
        /* v9 发布:细描边圆圈+加号,不再主题色实心圆 */
        id_t disc = initFrame(C("UIView"), RECT(25, 5, 30, 30));
        if (disc) {
            mLong(disc, "setTag:", 7199);
            v1(disc, "setBackgroundColor:",
               m0(K("UIColor"), "clearColor"));
            roundView(disc, 15);
            id_t dl = m0(disc, "layer");
            if (dl) {
                mD(dl, "setBorderWidth:", 1.4);
                v1(dl, "setBorderColor:",
                   m0(rgbd(1, 1, 1, 0.92), "CGColor"));
            }
            vBool(disc, "setUserInteractionEnabled:", 0);
            if (respondsTo(b, "insertSubview:atIndex:"))
                mCN(b, "insertSubview:atIndex:", disc, 0L);
            else v1(b, "addSubview:", disc);
        }
    }
    id_t tl = wuiDyLabel(b, RECT(0, 38, 80, 16), title,
                         11.5, 0.32, ceWhite(), 1, 1);
    if (tl) mLong(tl, "setTag:", 7198);
    return b;
}
static int wuiDyBuildUI(id_t box, double W, double H) {
    /* v9 顶部:左‹AI胶囊 / 中关注·推荐纯文字(推荐加粗+下划线)/
       右···圆,三者同高40同中心线左右边距16;未登录登录胶囊
       在···左侧,已登录只剩···与预览一致 */
    g_wuiDyTopBack = wuiDyButton(box, RECT(16, 70, 64, 40),
                                 "chevron.left", "AI",
                                 DY_TAG_BACK, 15, 0, ceWhite());
    wuiDyGlassV9(g_wuiDyTopBack, 20);
    g_wuiDyTopPill = initFrame(C("UIView"),
                               RECT((W - 124) / 2, 70, 124, 40));
    if (!g_wuiDyTopPill) return 0;
    v1(g_wuiDyTopPill, "setBackgroundColor:",
       m0(K("UIColor"), "clearColor"));
    v1(box, "addSubview:", g_wuiDyTopPill);
    g_wuiDyTabFollow = wuiDyButton(g_wuiDyTopPill, RECT(0, 0, 56, 40),
                                   NULL, "关注",
                                   DY_TAG_FOLLOW, 17, 0, ceWhite());
    g_wuiDyTabRecommend = wuiDyButton(g_wuiDyTopPill,
                                      RECT(68, 0, 56, 40),
                                      NULL, "推荐",
                                      DY_TAG_RECOMMEND, 17, 0,
                                      ceWhite());
    wuiDyTabStyle(g_wuiDyTabFollow, g_wuiDyFeedTab == 1);
    wuiDyTabStyle(g_wuiDyTabRecommend, g_wuiDyFeedTab == 0);
    g_wuiDyTabUnderline = initFrame(C("UIView"),
                                    RECT(g_wuiDyFeedTab ? 16 : 84,
                                         36, 24, 3));
    if (g_wuiDyTabUnderline) {
        v1(g_wuiDyTabUnderline, "setBackgroundColor:", ceWhite());
        roundView(g_wuiDyTabUnderline, 1.5);
        vBool(g_wuiDyTabUnderline, "setUserInteractionEnabled:", 0);
        v1(g_wuiDyTopPill, "addSubview:", g_wuiDyTabUnderline);
    }
    g_wuiDyTopGroup = initFrame(C("UIView"), RECT(W - 56, 70, 40, 40));
    if (!g_wuiDyTopGroup) return 0;
    v1(g_wuiDyTopGroup, "setBackgroundColor:",
       m0(K("UIColor"), "clearColor"));
    v1(box, "addSubview:", g_wuiDyTopGroup);
    g_wuiDyTopLogin = wuiDyButton(box, RECT(W - 120, 70, 56, 40),
                                  NULL, "登录",
                                  DY_TAG_LOGIN, 14.5, 0, ceWhite());
    wuiDyGlassV9(g_wuiDyTopLogin, 20);
    g_wuiDyTopDivider = initFrame(C("UIView"), RECT(0, 0, 0.5, 22));
    if (g_wuiDyTopDivider) {
        vBool(g_wuiDyTopDivider, "setHidden:", 1);
        vBool(g_wuiDyTopDivider, "setUserInteractionEnabled:", 0);
        v1(g_wuiDyTopGroup, "addSubview:", g_wuiDyTopDivider);
    }
    g_wuiDyTopMore = wuiDyButton(g_wuiDyTopGroup, RECT(0, 0, 40, 40),
                                 "ellipsis", NULL,
                                 DY_TAG_MORE, 16, 0, ceWhite());
    wuiDyGlassV9(g_wuiDyTopMore, 20);
    if (g_wuiDyTopMore)
        v1(g_wuiDyTopMore, "setAccessibilityLabel:", ns("更多"));
    g_wuiDyTopClose = wuiDyButton(box, RECT(W - 56, 70, 40, 40),
                                  "xmark", NULL,
                                  DY_TAG_CLOSE_PANEL, 16, 0, ceWhite());
    wuiDyGlassV9(g_wuiDyTopClose, 20);
    if (g_wuiDyTopClose) {
        v1(g_wuiDyTopClose, "setAccessibilityLabel:", ns("关闭面板"));
        vBool(g_wuiDyTopClose, "setHidden:", 1);
    }
    g_wuiDyHint = wuiDyLabel(box, RECT(28, H - 156, W - 56, 32),
                             "左滑私信 · 右滑评论 · 上滑分享 · 下滑发布",
                             12.5, 0.30, ceWhite(), 1, 1);
    if (g_wuiDyHint) {
        v1(g_wuiDyHint, "setBackgroundColor:",
           rgbd(0, 0, 0, 0.30));
        applyLiquidGlass(g_wuiDyHint, 16, NULL);
        roundView(g_wuiDyHint, 16);
        vBool(g_wuiDyHint, "setClipsToBounds:", 1);
    }
    /* v9 底部一整条玻璃栏:宽约320高60居中,与顶部同规格单层玻璃 */
    double dyBarW0 = W - 32 > 320 ? 320 : W - 32;
    g_wuiDyBottomBar = initFrame(C("UIView"),
                                 RECT((W - dyBarW0) / 2, H - 104,
                                      dyBarW0, 60));
    if (!g_wuiDyBottomBar) return 0;
    v1(g_wuiDyBottomBar, "setBackgroundColor:",
       m0(K("UIColor"), "clearColor"));
    wuiDyGlassV9(g_wuiDyBottomBar, 30);
    v1(box, "addSubview:", g_wuiDyBottomBar);
    wuiDyDockButton(g_wuiDyBottomBar,
                    "envelope", "私信",
                    DY_TAG_MESSAGE, 0);
    wuiDyDockButton(g_wuiDyBottomBar, "text.bubble", "评论",
                    DY_TAG_COMMENT, 0);
    wuiDyDockButton(g_wuiDyBottomBar, "square.and.arrow.up", "分享",
                    DY_TAG_SHARE, 0);
    wuiDyDockButton(g_wuiDyBottomBar, "plus", "发布",
                    DY_TAG_CREATE, 1);
    g_wuiDyProgressTrack = initFrame(C("UIView"), RECT(18, H - 5, W - 36, 3));
    if (g_wuiDyProgressTrack) {
        v1(g_wuiDyProgressTrack, "setBackgroundColor:",
           rgbd(1, 1, 1, 0.20));
        roundView(g_wuiDyProgressTrack, 1.5);
        vBool(g_wuiDyProgressTrack, "setClipsToBounds:", 1);
        vBool(g_wuiDyProgressTrack, "setUserInteractionEnabled:", 0);
        v1(box, "addSubview:", g_wuiDyProgressTrack);
    }
    g_wuiDyProgressFill = initFrame(C("UIView"), RECT(18, H - 5, 0, 3));
    if (g_wuiDyProgressFill) {
        v1(g_wuiDyProgressFill, "setBackgroundColor:", ceAccent());
        roundView(g_wuiDyProgressFill, 1.5);
        vBool(g_wuiDyProgressFill, "setClipsToBounds:", 1);
        vBool(g_wuiDyProgressFill, "setUserInteractionEnabled:", 0);
        v1(box, "addSubview:", g_wuiDyProgressFill);
    }
    /* 整页模式悬浮胶囊顶栏 */
    g_wuiDyPageBar = initFrame(C("UIView"), RECT(12, 68, W - 24, 52));
    if (!g_wuiDyPageBar) return 0;
    v1(g_wuiDyPageBar, "setBackgroundColor:",
       m0(K("UIColor"), "clearColor"));
    applyGlassUnified(g_wuiDyPageBar, 26);
    roundView(g_wuiDyPageBar, 26);
    vBool(g_wuiDyPageBar, "setClipsToBounds:", 1);
    v1(box, "addSubview:", g_wuiDyPageBar);
    wuiDyButton(g_wuiDyPageBar, RECT(6, 6, 74, 40),
                "chevron.left", "返回", DY_TAG_PAGE_BACK,
                14.5, 0, ceInk());
    g_wuiDyPageTitle = wuiDyLabel(g_wuiDyPageBar,
                                  RECT(86, 11, W - 254, 30),
                                  "抖音", 16.5, 0.36, ceInk(), 1, 1);
    id_t pageMore461 = wuiDyButton(g_wuiDyPageBar,
                               RECT(W - 160, 6, 40, 40),
                               "ellipsis", NULL,
                               DY_TAG_PAGE_MORE, 15, 0, ceInk());
    if (pageMore461)
        v1(pageMore461, "setAccessibilityLabel:", ns("抖音菜单"));
    id_t refresh = wuiDyButton(g_wuiDyPageBar,
                               RECT(W - 116, 6, 40, 40),
                               "arrow.clockwise", NULL,
                               DY_TAG_PAGE_REFRESH, 15, 0, ceInk());
    if (refresh)
        v1(refresh, "setAccessibilityLabel:", ns("刷新"));
    id_t sw = wuiDyButton(g_wuiDyPageBar, RECT(W - 72, 6, 42, 40),
                          NULL, "AI", DY_TAG_PAGE_SWITCH,
                          14.5, 0, ceAccent());
    if (sw)
        v1(sw, "setAccessibilityLabel:", ns("返回切换 AI"));
    vBool(g_wuiDyPageBar, "setHidden:", 1);
    g_wuiDyToast = wuiDyLabel(box, RECT(52, H - 204, W - 104, 44),
                              "", 14, 0.32, ceWhite(), 1, 2);
    if (g_wuiDyToast) {
        v1(g_wuiDyToast, "setBackgroundColor:", rgbd(0, 0, 0, 0.48));
        applyLiquidGlass(g_wuiDyToast, 22, NULL);
        roundView(g_wuiDyToast, 22);
        vBool(g_wuiDyToast, "setClipsToBounds:", 1);
        vBool(g_wuiDyToast, "setHidden:", 1);
        mD(g_wuiDyToast, "setAlpha:", 0);
    }
    g_wuiDyMenuDim = wuiDyButton(box, RECT(0, 0, W, H),
                                 NULL, NULL, DY_TAG_MENU_DIM,
                                 14, 0, ceWhite());
    if (g_wuiDyMenuDim) {
        v1(g_wuiDyMenuDim, "setBackgroundColor:", rgbd(0, 0, 0, 0.36));
        roundView(g_wuiDyMenuDim, 0);
        vBool(g_wuiDyMenuDim, "setHidden:", 1);
        v1(g_wuiDyMenuDim, "setAccessibilityLabel:", ns("关闭菜单"));
    }
    g_wuiDyMenuSheet = initFrame(C("UIView"), RECT(12, H - 420, W - 24, 400));
    if (!g_wuiDyMenuSheet) return 0;
    v1(g_wuiDyMenuSheet, "setBackgroundColor:", ceCard());
    applyGlassUnified(g_wuiDyMenuSheet, 32);
    roundView(g_wuiDyMenuSheet, 32);
    vBool(g_wuiDyMenuSheet, "setClipsToBounds:", 1);
    v1(box, "addSubview:", g_wuiDyMenuSheet);
    g_wuiDyMenuGrabber = initFrame(C("UIView"),
                                   RECT((W - 62) / 2, 9, 38, 5));
    if (g_wuiDyMenuGrabber) {
        v1(g_wuiDyMenuGrabber, "setBackgroundColor:",
           tinted(ceMuted(), 0.45));
        roundView(g_wuiDyMenuGrabber, 2.5);
        vBool(g_wuiDyMenuGrabber, "setUserInteractionEnabled:", 0);
        v1(g_wuiDyMenuSheet, "addSubview:", g_wuiDyMenuGrabber);
    }
    g_wuiDyMenuTitle = wuiDyLabel(g_wuiDyMenuSheet,
                                  RECT(22, 22, W - 68, 28),
                                  "抖音", 19, 0.40, ceInk(), 0, 1);
    g_wuiDyMenuSub = wuiDyLabel(g_wuiDyMenuSheet,
                                RECT(22, 50, W - 68, 20),
                                "", 12.5, 0.28, ceMuted(), 0, 1);
    vBool(g_wuiDyMenuSheet, "setHidden:", 1);
    /* 加载:轻遮罩 + 居中玻璃卡,不再整屏黑 */
    g_wuiDyLoading = initFrame(C("UIView"), RECT(0, 0, W, H));
    if (!g_wuiDyLoading) return 0;
    v1(g_wuiDyLoading, "setBackgroundColor:", rgbd(0, 0, 0, 0.36));
    v1(box, "addSubview:", g_wuiDyLoading);
    g_wuiDyLoadingCard = initFrame(C("UIView"),
                                   RECT((W - 252) / 2, (H - 196) / 2,
                                        252, 196));
    if (!g_wuiDyLoadingCard) return 0;
    v1(g_wuiDyLoadingCard, "setBackgroundColor:", ceCard());
    applyGlassUnified(g_wuiDyLoadingCard, 30);
    roundView(g_wuiDyLoadingCard, 30);
    vBool(g_wuiDyLoadingCard, "setClipsToBounds:", 1);
    v1(g_wuiDyLoading, "addSubview:", g_wuiDyLoadingCard);
    id_t spinCls = K("UIActivityIndicatorView");
    g_wuiDySpinner = spinCls
        ? mLong(m0(spinCls, "alloc"),
                "initWithActivityIndicatorStyle:", 101)
        : NULL;
    if (g_wuiDySpinner) {
        if (respondsTo(g_wuiDySpinner, "autorelease"))
            g_wuiDySpinner = m0(g_wuiDySpinner, "autorelease");
        vR(g_wuiDySpinner, "setFrame:", RECT(104, 26, 44, 44));
        v1(g_wuiDySpinner, "setColor:", ceAccent());
        v1(g_wuiDyLoadingCard, "addSubview:", g_wuiDySpinner);
    }
    g_wuiDyLoadingLabel = wuiDyLabel(g_wuiDyLoadingCard,
                                     RECT(20, 80, 212, 52),
                                     "正在打开抖音…", 15.5, 0.32,
                                     ceInk(), 1, 2);
    g_wuiDyRetry = wuiDyButton(g_wuiDyLoadingCard,
                               RECT(60, 138, 132, 44),
                               "arrow.clockwise", "重试",
                               DY_TAG_RETRY, 15, 1, ceAccent());
    if (g_wuiDyRetry) vBool(g_wuiDyRetry, "setHidden:", 1);
    return g_wuiDyTopBack && g_wuiDyBottomBar && g_wuiDyWeb;
}
static void wuiDouyin(id_t body) {
    (void)body;
    if (!g_rootView) {
        wuiToast("界面还没就绪，稍后再试");
        return;
    }
    if (g_wuiDyBox && g_wuiDyWeb) {
        wuiDyShow();
        crumbLog("webui douyin 复用 ready=%d login=%d playing=%d mode=%d webui.douyin",
                 g_wuiDyReady, g_wuiDyLogin, g_wuiDyPlaying, g_wuiDyMode);
        return;
    }
    if (!wuiDouyinBridgeEnsure()) {
        wuiToast("抖音层没能打开");
        return;
    }
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    id_t box = initFrame(C("UIView"), RECT(0, 0, W, H));
    if (!box) { wuiToast("抖音层没能打开"); return; }
    v1(box, "setBackgroundColor:", m0(K("UIColor"), "blackColor"));
    v1Long(box, "setAutoresizingMask:", 18);
    vBool(box, "setClipsToBounds:", 1);
    v0(box, "retain");
    g_wuiDyBox = box;
    dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 2);
    id_t cfg = m0(m0(K("WKWebViewConfiguration"), "alloc"), "init");
    if (!cfg) {
        v0(box, "release");
        g_wuiDyBox = NULL;
        wuiToast("抖音层没能打开");
        return;
    }
    if (respondsTo(cfg, "setWebsiteDataStore:") &&
        K("WKWebsiteDataStore"))
        v1(cfg, "setWebsiteDataStore:",
           m0(K("WKWebsiteDataStore"), "defaultDataStore"));
    if (respondsTo(cfg, "setAllowsInlineMediaPlayback:"))
        vBool(cfg, "setAllowsInlineMediaPlayback:", 1);
    if (respondsTo(cfg, "setMediaTypesRequiringUserActionForPlayback:"))
        ((void (*)(id_t, SEL_T, unsigned long))objc_msgSend)(
            cfg, S("setMediaTypesRequiringUserActionForPlayback:"), 0UL);
    if (respondsTo(cfg, "setAllowsPictureInPictureMediaPlayback:"))
        vBool(cfg, "setAllowsPictureInPictureMediaPlayback:", 0); /* 内联播放,不跳系统全屏/PiP */
    id_t prefs = respondsTo(cfg, "preferences")
                 ? m0(cfg, "preferences") : NULL;
    if (prefs && respondsTo(prefs, "setJavaScriptEnabled:"))
        vBool(prefs, "setJavaScriptEnabled:", 1);
    id_t webPrefs = respondsTo(cfg, "defaultWebpagePreferences")
                    ? m0(cfg, "defaultWebpagePreferences") : NULL;
    if (webPrefs && respondsTo(webPrefs, "setAllowsContentJavaScript:"))
        vBool(webPrefs, "setAllowsContentJavaScript:", 1);
    if (webPrefs && respondsTo(webPrefs, "setPreferredContentMode:"))
        v1Long(webPrefs, "setPreferredContentMode:", 2); /* 桌面内容模式 */
    id_t ucc = respondsTo(cfg, "userContentController")
               ? m0(cfg, "userContentController") : NULL;
    if (ucc && respondsTo(ucc, "addScriptMessageHandler:name:"))
        m2(ucc, "addScriptMessageHandler:name:",
           g_wuiDyBridge, ns("idDouyin"));
    if (ucc && respondsTo(ucc, "addUserScript:") && K("WKUserScript")) {
        id_t script = ((id_t (*)(id_t, SEL_T, id_t, long, long))objc_msgSend)(
            m0(K("WKUserScript"), "alloc"),
            S("initWithSource:injectionTime:forMainFrameOnly:"),
            ns(kWuiDouyinJS), 0L, 1L);
        if (script) {
            v1(ucc, "addUserScript:", script);
            v0(script, "release");
        }
    }
    id_t web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        m0(K("WKWebView"), "alloc"), S("initWithFrame:configuration:"),
        RECT(0, 0, W, H), cfg);
    v0(cfg, "release");
    if (!web) {
        v0(box, "release");
        g_wuiDyBox = NULL;
        wuiToast("抖音层没能打开");
        return;
    }
    g_wuiDyWeb = web;
    v1Long(web, "setAutoresizingMask:", 18);
    vBool(web, "setOpaque:", 1);
    v1(web, "setBackgroundColor:", m0(K("UIColor"), "blackColor"));
    if (respondsTo(web, "setUnderPageBackgroundColor:"))
        v1(web, "setUnderPageBackgroundColor:",
           m0(K("UIColor"), "blackColor"));
    if (respondsTo(web, "setCustomUserAgent:"))
        v1(web, "setCustomUserAgent:",
           ns("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
              "AppleWebKit/605.1.15 (KHTML, like Gecko) "
              "Version/18.4 Safari/605.1.15"));
    if (respondsTo(web, "setNavigationDelegate:"))
        v1(web, "setNavigationDelegate:", g_wuiDyBridge);
    if (respondsTo(web, "setUIDelegate:"))
        v1(web, "setUIDelegate:", g_wuiDyBridge);
    id_t sv = respondsTo(web, "scrollView") ? m0(web, "scrollView") : NULL;
    if (sv) {
        if (respondsTo(sv, "setContentInsetAdjustmentBehavior:"))
            v1Long(sv, "setContentInsetAdjustmentBehavior:", 2);
        vBool(sv, "setBounces:", 0);
        vBool(sv, "setAlwaysBounceVertical:", 0);
        vBool(sv, "setShowsVerticalScrollIndicator:", 0);
        vBool(sv, "setShowsHorizontalScrollIndicator:", 0);
        mD(sv, "setMinimumZoomScale:", 1.0);
        mD(sv, "setMaximumZoomScale:", 2.0);
    }
    v1(box, "addSubview:", web);
    v0(web, "release");
    if (!wuiDyBuildUI(box, W, H)) {
        v0(box, "release");
        g_wuiDyBox = NULL;
        g_wuiDyWeb = NULL;
        wuiToast("抖音层没能打开");
        return;
    }
    v1(g_rootView, "addSubview:", box);
    g_wuiDyMode = DY_MODE_FEED;
    g_wuiDyReady = 0;
    g_wuiDyLoginConfirmed443 = 0;
    wuiDyLoginLoad443(); /* 先显示上次已知,确认后更新 */
    g_wuiDyPanel[0] = 0;
    wuiDyShow();
    wuiDouyinLoad("https://www.douyin.com/?recommend=1",
                  DY_MODE_FEED, "推荐");
    crumbLog("webui douyin 打开 webui.douyin");
    ceMemDiag("douyin打开", 0);
}

/* ---------- tool / mine 按 name 真分发 ---------- */
static void wuiResetAll(id_t body);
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
    else if (!strcmp(nameCopy, "resetAll")) wuiResetAll(body);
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
/* ---------- saveImage / scanQR / 日志(build399 追加) ---------- */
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
    if (!strncasecmp(url, "data:image/", 11)) return 1;
    if (!strncasecmp(url, "data:video/", 11)) return 3;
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
    if (!strncasecmp(url, "data:", 5)) {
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
        else if (!strcmp(out, "plain")) snprintf(out, cap, "txt");
        else if (!strcmp(out, "octet-stream")) out[0] = 0;
        else if (!strcmp(out, "x-zip-compressed"))
            snprintf(out, cap, "zip");
        else if (strchr(out, '+') || strchr(out, '-')) {
            /* vnd 复合子类型不硬凑扩展名,靠文件名 */
            if (strstr(out, "+json")) snprintf(out, cap, "json");
            else if (strstr(out, "+xml")) snprintf(out, cap, "xml");
            else out[0] = 0;
        }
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
    if (!strncasecmp(url, "blob:", 5)) {
        wuiToast("这个附件还没转换好,暂时不能下载");
        return;
    }
    if (!strncasecmp(url, "idmedia://", 10)) {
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
            if (!strrchr(safe2, '.')) {
                const char *lext = strrchr(bn, '.');
                if (lext && lext[1] && strlen(lext) <= 9) {
                    size_t sl2 = strlen(safe2);
                    snprintf(safe2 + sl2, sizeof(safe2) - sl2,
                             "%s", lext);
                }
            }
            snprintf(dst, sizeof(dst), "%s/%s", dir, safe2);
            if (access(dst, F_OK) == 0) {
                char ts[32]; dbTimeStamp(ts, sizeof(ts));
                const char *dot = strrchr(safe2, '.');
                if (dot && dot != safe2)
                    snprintf(dst, sizeof(dst), "%s/%.*s-%s%s", dir,
                             (int)(dot - safe2), safe2, ts, dot);
                else snprintf(dst, sizeof(dst), "%s/%s-%s", dir, safe2, ts);
            }
            if (copyFileBytes(lpath, dst) > 0 &&
                dbFileSize(dst) == dbFileSize(lpath)) {
                const char *dbn = strrchr(dst, '/');
                dlRecOnDone(dst, dbn ? dbn + 1 : safe2);
                wuiToast("已下载,完成后在下载管理里查看");
            } else { unlink(dst); wuiToast("保存失败,没有下载"); }
        }
        return;
    }
    int isHttp = !strncasecmp(url, "http://", 7) ||
                 !strncasecmp(url, "https://", 8);
    /* data: 文件类(pdf/zip/txt 等)同媒体类可下载落盘;
       旧版只认 image/video/audio,文件附件长按恒报不能下载 */
    int isData = !strncasecmp(url, "data:", 5) &&
                 strchr(url, ',') && strchr(url, '/') &&
                 strchr(url, '/') < strchr(url, ',');
    if (!isHttp && !isData) { wuiToast("这个链接不能下载"); return; }
    if (isHttp && (strchr(url, ' ') || strchr(url, '\t') ||
                   strchr(url, '\r') || strchr(url, '\n'))) {
        wuiToast("这个链接格式不对,没有下载"); return;
    }
    if (isHttp) {
        char uext[16]; wuiSaveMediaUrlExt(url, uext, sizeof(uext));
        if (strEqNoCase(uext, "m3u8")) {
            wuiToast("这是流媒体链接,不能直接保存,可复制链接");
            return;
        }
    }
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
static int g_musTotal;   /* 曲库音频总数(>300 时列表截断明示) */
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
    g_musTotal=0;
    for(unsigned long i=0;i<n;i++){
        const char *name=utf8(atIndex(list,i));
        if(name&&wuiMusIsAudio(name)){
            g_musTotal++;
            if(g_musN<300)
                snprintf(g_musFiles[g_musN++],256,"%s",name);
        }
    }
    /* 简单排序(文件名) */
    for(int i=0;i<g_musN;i++)for(int j=i+1;j<g_musN;j++)
        if(strcmp(g_musFiles[i],g_musFiles[j])>0){
            char t[256];snprintf(t,sizeof(t),"%s",g_musFiles[i]);
            snprintf(g_musFiles[i],256,"%s",g_musFiles[j]);
            snprintf(g_musFiles[j],256,"%s",t);}
    if(g_musIdx>=g_musN) g_musIdx=g_musN?0:-1;
}
/* 内嵌封面小图:原图数据封顶 12MB,重绘最长边 160px JPEG,
   成品超 120KB 再降 96px;读不到回 NULL 明示无封面不假图。
   返回 malloc 的 data URI,调用方 free。结果按 文件名+大小
   缓存(空串=确认无封面),列表反复 emit 不重复解码。 */
static id_t g_musArtCache443;
static char *wuiMusicArtThumb443(id_t data){
    if(!data||!lengthOf(data)||lengthOf(data)>12UL*1024*1024) return NULL;
    id_t img=m1(K("UIImage"),"imageWithData:",data);
    if(!img) return NULL;
    CGSize_t is=sizeOf(img);
    if(is.w<=0||is.h<=0) return NULL;
    const double edges[2]={160.0,96.0};
    const double quals[2]={0.72,0.60};
    for(int pass=0;pass<2;pass++){
        double k=edges[pass]/(is.w>is.h?is.w:is.h);
        if(k>1)k=1;
        double dw=is.w*k,dh=is.h*k;
        if(dw<1)dw=1; if(dh<1)dh=1;
        void *ctx=ceBitmapBegin((CGSize_t){dw,dh},0,1.0);
        if(!ctx) return NULL;
        mRect(img,"drawInRect:",RECT(0,0,dw,dh));
        id_t out=ceBitmapEnd(ctx,1.0);
        id_t jpg=out?UIImageJPEGRepresentation(out,quals[pass]):NULL;
        if(!jpg||!lengthOf(jpg)) return NULL;
        if(lengthOf(jpg)>120UL*1024&&pass==0) continue;
        if(lengthOf(jpg)>160UL*1024) return NULL;
        id_t b64=((id_t(*)(id_t,SEL_T,unsigned long))objc_msgSend)(
            jpg,S("base64EncodedStringWithOptions:"),0UL);
        const char *bs=b64?utf8(b64):"";
        if(!bs||!bs[0]) return NULL;
        size_t need=strlen(bs)+32;
        char *uri=(char*)malloc(need);
        if(uri) snprintf(uri,need,"data:image/jpeg;base64,%s",bs);
        return uri;
    }
    return NULL;
}
static void wuiMusicMeta(const char *file,char *title,size_t tc,
                         char *artist,size_t ac,double *dur,
                         char **artOut){
    snprintf(title,tc,"%s",file);
    char *dot=strrchr(title,'.'); if(dot)*dot=0;
    snprintf(artist,ac,"本地音乐"); *dur=0;
    if(artOut)*artOut=NULL;
    char dir[MAX_PATH],path[MAX_PATH];
    wuiMusicDir(dir,sizeof(dir));
    snprintf(path,sizeof(path),"%s/%s",dir,file);
    /* 封面缓存命中(空串=无封面)仍要读时长/标题,只跳解码 */
    char cacheKey[400];
    snprintf(cacheKey,sizeof(cacheKey),"%s|%lld",file,dbFileSize(path));
    int artCached=0;
    if(artOut){
        if(!g_musArtCache443){
            g_musArtCache443=m0(m0(K("NSMutableDictionary"),"alloc"),"init");
        }
        id_t hit=g_musArtCache443
            ? m1(g_musArtCache443,"objectForKey:",ns(cacheKey)) : NULL;
        if(hit){ artCached=1;
            const char *hv=utf8(hit);
            if(hv&&hv[0]) *artOut=wuiDup(hv);
        }
    }
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",2);
    id_t assetCls=K("AVURLAsset"); if(!assetCls) return;
    id_t url=m1(K("NSURL"),"fileURLWithPath:",ns(path));
    id_t asset=url?m2(assetCls,"URLAssetWithURL:options:",url,NULL):NULL;
    if(!asset) return;
    if(respondsTo(asset,"duration"))
        *dur=wuiCMTimeSec(((WuiCMTime(*)(id_t,SEL_T))objc_msgSend)(
            asset,S("duration")));
    id_t items=respondsTo(asset,"commonMetadata")?m0(asset,"commonMetadata"):NULL;
    unsigned long n=items?countOf(items):0;
    for(unsigned long i=0;i<n;i++){
        id_t it=atIndex(items,i);
        const char *key=respondsTo(it,"commonKey")?utf8(m0(it,"commonKey")):"";
        if(artOut&&!artCached&&!strcmp(key,"artwork")){
            id_t dv=respondsTo(it,"dataValue")?m0(it,"dataValue"):NULL;
            char *uri=wuiMusicArtThumb443(dv);
            if(uri) *artOut=uri;
            continue;
        }
        id_t val=respondsTo(it,"stringValue")?m0(it,"stringValue"):NULL;
        const char *v=val?utf8(val):"";
        if(!v||!v[0]) continue;
        if(!strcmp(key,"title")) snprintf(title,tc,"%s",v);
        else if(!strcmp(key,"artist")) snprintf(artist,ac,"%s",v);
    }
    if(artOut&&!artCached&&g_musArtCache443){
        if(countOf(g_musArtCache443)>64){
            ceMemDiag("musicArt缓存清", 0);
            v0(g_musArtCache443,"removeAllObjects");}
        m2(g_musArtCache443,"setObject:forKey:",
           ns(*artOut?*artOut:""),ns(cacheKey));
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
      "window.__onNativeMusic&&window.__onNativeMusic({index:%d,playing:%d,pos:%.2f,dur:%.2f,mode:%d,isStream:%d,total:%d,truncated:%s",
      g_musIdx,playing,pos,dur,g_musMode,g_musIsStream,
      g_musTotal,g_musTotal>g_musN?"true":"false");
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
            char *art=NULL;
            wuiMusicMeta(g_musFiles[i],title,sizeof(title),artist,sizeof(artist),&d,&art);
            wuiJsonEscape(et,sizeof(et),title);
            wuiJsonEscape(ea,sizeof(ea),artist);
            wuiJsonEscape(ef,sizeof(ef),g_musFiles[i]);
            /* duration/artwork/hasArtwork 可选字段:无封面 artwork
               空串+hasArtwork:false 明示,不给假图;旧网页忽略 */
            char row[4400];
            snprintf(row,sizeof(row),
                     "%s{\"file\":\"%s\",\"title\":\"%s\",\"artist\":\"%s\","
                     "\"duration\":%.1f,\"hasArtwork\":%s,\"artwork\":\"",
                     i?",":"",ef,et,ea,d,art?"true":"false");
            ok=wuiBufAdd(&js,&len,&cap,row)
              &&(!art||wuiBufAdd(&js,&len,&cap,art))
              &&wuiBufAdd(&js,&len,&cap,"\"}");
            free(art);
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
    /* 混音开关 ce.musicMix(播放器选项「不被其他应用打断」,
       默认开):开=MixWithOthers(1)视频/其他媒体不打断音乐,
       音乐启动也不打断别人,不带 DuckOthers 不压低别人;
       关=无混音独占,其他应用播放时按系统规则中断。 */
    id_t mixUd=m0(K("NSUserDefaults"),"standardUserDefaults");
    id_t mixV=mixUd?m1(mixUd,"objectForKey:",ns("ce.musicMix")):NULL;
    int musicMix=mixV?(mBool0(mixV,"boolValue")?1:0):1;
    if(respondsTo(sess,"setCategory:withOptions:error:"))
        ((signed char(*)(id_t,SEL_T,id_t,unsigned long,id_t*))objc_msgSend)(
            sess,S("setCategory:withOptions:error:"),
            ns("AVAudioSessionCategoryPlayback"),musicMix?1UL:0UL,NULL);
    else if(respondsTo(sess,"setCategory:error:"))
        m2(sess,"setCategory:error:",ns("AVAudioSessionCategoryPlayback"),NULL);
    if(respondsTo(sess,"setActive:error:"))
        ((id_t(*)(id_t,SEL_T,int,id_t*))objc_msgSend)(sess,S("setActive:error:"),1,NULL);
}

/* artworkStable446:本地/在线流此前从不发布 Now Playing,锁屏只能
   显示上一来源或空白。播放/暂停/切歌/进度发布标题+内嵌封面,
   无内嵌封面发占位图,不留空白。 */
extern void *dlsym(void *, const char *);
static id_t wuiMusicPlaceholder446(void){
    static id_t cached;
    if(cached) return cached;
    void *ctx=ceBitmapBegin((CGSize_t){512,512},1,1.0);
    if(!ctx) return NULL;
    void CGContextSetRGBFillColor(void *,double,double,double,double);
    void CGContextFillRect(void *,CGRect_t);
    void CGContextFillEllipseInRect(void *,CGRect_t);
    CGContextSetRGBFillColor(ctx,0.16,0.18,0.24,1);
    CGContextFillRect(ctx,RECT(0,0,512,512));
    CGContextSetRGBFillColor(ctx,1,1,1,0.92);
    CGContextFillEllipseInRect(ctx,RECT(156,156,200,200));
    CGContextSetRGBFillColor(ctx,0.16,0.18,0.24,1);
    CGContextFillEllipseInRect(ctx,RECT(226,226,60,60));
    cached=ceBitmapEnd(ctx,1.0);
    if(cached) v0(cached,"retain");
    return cached;
}
static void wuiMusicPublishNowPlaying446(void){
    void *mp=dlopen("/System/Library/Frameworks/MediaPlayer.framework/MediaPlayer",2);
    id_t centerCls=K("MPNowPlayingInfoCenter");
    id_t artCls=K("MPMediaItemArtwork");
    if(!mp||!centerCls||!artCls) return;
    char title[256]="本地音乐",artist[160]="本地音乐";
    double pos=0,dur=0; int playing=0; id_t image=NULL;
    if(g_musIsStream&&g_musStream){
        snprintf(title,sizeof(title),"%s",g_musStreamTitle);
        snprintf(artist,sizeof(artist),"%s",g_musStreamArtist);
        playing=mDouble(g_musStream,"rate")>0;
        pos=wuiCMTimeSec(((WuiCMTime(*)(id_t,SEL_T))objc_msgSend)(g_musStream,S("currentTime")));
        id_t item=respondsTo(g_musStream,"currentItem")?m0(g_musStream,"currentItem"):NULL;
        if(item)dur=wuiCMTimeSec(((WuiCMTime(*)(id_t,SEL_T))objc_msgSend)(item,S("duration")));
    }else if(g_musPlayer&&g_musIdx>=0&&g_musIdx<g_musN){
        char *art=NULL;
        wuiMusicMeta(g_musFiles[g_musIdx],title,sizeof(title),artist,sizeof(artist),&dur,&art);
        if(art){
            const char *b64=strstr(art,"base64,");
            if(b64){
                id_t data=((id_t(*)(id_t,SEL_T,id_t,unsigned long))objc_msgSend)(
                    m0(K("NSData"),"alloc"),S("initWithBase64EncodedString:options:"),
                    ns(b64+7),0UL);
                if(data) image=m1(K("UIImage"),"imageWithData:",data);
            }
            free(art);
        }
        pos=mDouble(g_musPlayer,"currentTime");
        if(!(dur>0)) dur=mDouble(g_musPlayer,"duration");
        playing=mBool0(g_musPlayer,"isPlaying");
    }else return;
    if(!image) image=wuiMusicPlaceholder446();
    if(!image) return;
    v0(image,"retain");
    CGSize_t is=sizeOf(image);
    if(!(is.w>0&&is.h>0)) is=(CGSize_t){512,512};
    id_t (^handler)(CGSize_t)=^id_t(CGSize_t sz){(void)sz;return image;};
    id_t artwork=((id_t(*)(id_t,SEL_T,CGSize_t,void*))objc_msgSend)(
        m0(artCls,"alloc"),S("initWithBoundsSize:requestHandler:"),is,_Block_copy(handler));
    if(!artwork) return;
    id_t info=m0(K("NSMutableDictionary"),"dictionary");
    if(!info) return;
    struct { const char *sym; id_t val; } rows[]={
        {"MPMediaItemPropertyTitle",ns(title)},
        {"MPMediaItemPropertyArtist",ns(artist)},
        {"MPMediaItemPropertyAlbumTitle",ns("IDIconStudio")},
        {"MPMediaItemPropertyArtwork",artwork},
        {"MPMediaItemPropertyPlaybackDuration",
            ((id_t(*)(id_t,SEL_T,double))objc_msgSend)(K("NSNumber"),S("numberWithDouble:"),dur>0?dur:0)},
        {"MPNowPlayingInfoPropertyElapsedPlaybackTime",
            ((id_t(*)(id_t,SEL_T,double))objc_msgSend)(K("NSNumber"),S("numberWithDouble:"),pos>0?pos:0)},
        {"MPNowPlayingInfoPropertyPlaybackRate",
            ((id_t(*)(id_t,SEL_T,double))objc_msgSend)(K("NSNumber"),S("numberWithDouble:"),playing?1.0:0.0)},
        {NULL,NULL}};
    for(int i=0;rows[i].sym;i++){
        id_t *key=(id_t*)dlsym(mp,rows[i].sym);
        if(key&&*key&&rows[i].val) m2(info,"setObject:forKey:",rows[i].val,*key);
    }
    id_t center=m0(centerCls,"defaultCenter");
    if(!center) return;
    v1(center,"setNowPlayingInfo:",info);
    if(respondsTo(center,"setPlaybackState:"))
        ((void(*)(id_t,SEL_T,long))objc_msgSend)(center,S("setPlaybackState:"),playing?1L:2L);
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
    wuiMusicPublishNowPlaying446();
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
/* build419 顶部胶囊跟随 Coda 播放状态:tick 读 IDMusicBridge.stateJSON
   推 __onNativeCoda;无曲/本地包无桥时推 null 清除。 */
static char g_codaStateCache[2048];
static void wuiMusicArbitrate446(int codaPlaying){
    int localPlaying=0;
    if(g_musIsStream&&g_musStream)
        localPlaying=mDouble(g_musStream,"rate")>0;
    else if(g_musPlayer&&respondsTo(g_musPlayer,"isPlaying"))
        localPlaying=mBool0(g_musPlayer,"isPlaying");
    int musicPlaying=(codaPlaying||localPlaying)?1:0;
    static int lastYield=-1;
    if(musicPlaying==lastYield) return;
    lastYield=musicPlaying;
    /* 音乐在播:抖音让位不发布 Now Playing;音乐停:抖音恢复。
       本地音乐让位时重发自身 Now Playing 夺回控制中心/锁屏。 */
    if(g_wuiDyWeb)
        wuiDouyinCommand(musicPlaying?"mediaYield":"mediaResume",NULL);
    if(musicPlaying&&localPlaying) wuiMusicPublishNowPlaying446();
    crumbLog("webui musicArbitrate music=%d local=%d webui.music",
             musicPlaying,localPlaying);
}
static void wuiCodaTick(void){
    id_t bridge=K("IDMusicBridge");
    const char *json=NULL;
    if(bridge&&ceSafeSel(bridge,"stateJSON")){
        id_t r=m0(bridge,"stateJSON");
        json=r?utf8(r):NULL;
    }
    wuiMusicArbitrate446(json&&strstr(json,"\"playing\":true")?1:0);
    {   /* 诊断面包屑447:封面/播放态变化记一条,日志能查岛封面与
           Now Playing 发布(此前日志无封面/NowPlaying 记录) */
        static unsigned long lastCoverHash; static int lastPlaying=-1;
        const char *cv=json?strstr(json,"\"cover\":\""):NULL;
        unsigned long h=0; int coverLen=0;
        if(cv){ cv+=9; while(cv[coverLen]&&cv[coverLen]!='"'){
            h=h*131+(unsigned char)cv[coverLen]; coverLen++; } }
        int playing=(json&&strstr(json,"\"playing\":true"))?1:0;
        if(h!=lastCoverHash||playing!=lastPlaying){
            lastCoverHash=h; lastPlaying=playing;
            crumbLog("webui nowPlaying coverLen=%d playing=%d webui.music",
                     coverLen,playing);
        }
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
    id_t bridge=K("IDMusicBridge");
    if(bridge&&ceSafeSel(bridge,sel)){ v0(bridge,sel); return; }
    /* 桥缺失不静默:明示播放器未就绪,不假装已切歌/暂停 */
    wuiToast("播放器未就绪，稍后再试");
    crumbLog("webui codaControl 桥缺失 sel=%s webui.music",sel?sel:"-");
}
/* 搜歌错误态:回 {error} 对象+toast 明示,不拿空数组冒充无结果;
   网页侧认数组渲染,错误对象走空结果文案时 toast 已明示原因 */
static void wuiCodaSearchError(const char *msg){
    wuiToast(msg);
    char js[320],em[200];
    wuiJsonEscape(em,sizeof(em),msg);
    snprintf(js,sizeof(js),
        "window.__onNativeSongSearch&&window.__onNativeSongSearch("
        "{error:\"%s\",list:[]});",em);
    wuiEval(js);
}
/* build421 简单搜歌:Coda 全平台合并搜索,结果 JSON 回网页层渲染,
   点歌按下标直接播放(顶部胶囊跟随);桥缺失明示错误不回空数组。 */
static void wuiCodaSearch(id_t body){
    const char *qk[2]={"query","q"};
    const char *q=wuiGetStr(body,qk,2);
    id_t bridge=K("IDMusicBridge");
    if(!q||!q[0]){
        wuiEval("window.__onNativeSongSearch&&window.__onNativeSongSearch([]);");
        return;
    }
    if(!bridge||!ceSafeSel(bridge,"search:completion:")){
        wuiCodaSearchError("播放器未就绪，搜歌暂时用不了");
        crumbLog("webui codaSearch 桥缺失 webui.music");
        return;
    }
    void (^done)(id_t)=^(id_t json){
        const char *s=json?utf8(json):NULL;
        if(!s||!s[0]){
            wuiCodaSearchError("搜歌失败，播放器未就绪或网络异常");
            return;
        }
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
    id_t bridge=K("IDMusicBridge");
    if(idx>=0&&bridge&&ceSafeSel(bridge,"playSearch:"))
        ((void(*)(id_t,SEL_T,long))objc_msgSend)(bridge,S("playSearch:"),(long)idx);
    else wuiToast("播放器未就绪，稍后再试");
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
        if(mDouble(g_musStream,"rate")>0){static int t446;if(++t446>=12){t446=0;wuiMusicPublishNowPlaying446();}wuiMusicEmit(0);}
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
    if(playing){static int t446;if(++t446>=12){t446=0;wuiMusicPublishNowPlaying446();}wuiMusicEmit(0);}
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
    wuiMusicPublishNowPlaying446();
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
    if(picker&&picker==g_wuiPanelPicker){
        /* 套壳网页文件选择:URL 原样回网页上传,不进音乐导入 */
        void (^cb)(id_t)=(void (^)(id_t))g_wuiPanelDone;
        g_wuiPanelPicker=NULL; g_wuiPanelDone=NULL;
        vDismiss(picker); v0(picker,"release");
        if(cb)cb(urls);
        return;
    }
    vDismiss(picker);
    char dir[MAX_PATH]; wuiMusicDir(dir,sizeof(dir));
    unsigned long n=urls?countOf(urls):0;
    int added=0,failed=0;
    char *js=NULL;size_t len=0,cap=0;
    int ok=wuiBufAdd(&js,&len,&cap,
        "window.__onNativeMusicImport&&window.__onNativeMusicImport("
        "{files:[");
    int emitted=0;
    for(unsigned long i=0;i<n;i++){
        id_t url=atIndex(urls,i);
        const char *path=respondsTo(url,"path")?utf8(m0(url,"path")):"";
        if(!path||!path[0]){failed++;continue;}
        const char *base=strrchr(path,'/'); base=base?base+1:path;
        int isLrc=0; const char *e=strrchr(base,'.');
        if(e&&!strcasecmp(e+1,"lrc"))isLrc=1;
        if(!isLrc&&!wuiMusIsAudio(base)){failed++;continue;}
        char dst[MAX_PATH]; snprintf(dst,sizeof(dst),"%s/%s",dir,base);
        /* 原子拷贝(copyFileBytes 临时件+rename):失败不截断曲库
           已有同名文件,半截文件不计导入成功 */
        int copied=copyFileBytes(path,dst)>0;
        if(copied)added++; else failed++;
        if(ok&&emitted<100){
            char en[1600],item[1900];
            wuiJsonEscape(en,sizeof(en),base);
            snprintf(item,sizeof(item),"%s{\"file\":\"%s\",\"ok\":%s}",
                     emitted?",":"",en,copied?"true":"false");
            ok=wuiBufAdd(&js,&len,&cap,item);
            if(ok)emitted++;
        }
    }
    crumbLog("webui music import added=%d failed=%d webui.music",
             added,failed);
    wuiMusicScan();
    if(g_musIdx<0&&g_musN>0)g_musIdx=0;
    if(ok){
        char tail[320];
        snprintf(tail,sizeof(tail),
                 "],ok:%s,partial:%s,added:%d,failed:%d,total:%d,"
                 "error:\"%s\"});",
                 failed==0&&added>0?"true":"false",
                 added>0&&failed>0?"true":"false",
                 added,failed,g_musTotal,
                 added?"":"没导入成功，选音频或 .lrc 歌词文件");
        ok=wuiBufAdd(&js,&len,&cap,tail);
    }
    if(ok&&js)wuiEval(js);
    free(js);
    wuiToast(added?(failed?"部分导入成功，失败的已明示":"已导入到曲库")
                  :"没导入成功，选音频或 .lrc 歌词文件");
    wuiMusicEmit(1);
}
static void wuiMusic(id_t body){
    const char *ok_[1]={"op"}; const char *op=wuiGetStr(body,ok_,1);
    if(!op)op="state";
    if(!strcmp(op,"state")||!strcmp(op,"list")||
       !strcmp(op,"localList")||!strcmp(op,"local")){
        /* 本地音乐入口:扫 Documents/Music 回列表(__onNativeMusic.list) */
        wuiMusicScan();wuiMusicEmit(1);}
    else if(!strcmp(op,"playFile")){
        const char *fk[3]={"file","name","title"};
        const char *file=wuiGetStr(body,fk,3);
        char fileCopy[256]="";
        if(file)snprintf(fileCopy,sizeof(fileCopy),"%s",file);
        wuiMusicScan();
        int found=-1;
        for(int i=0;i<g_musN;i++)
            if(fileCopy[0]&&!strcmp(g_musFiles[i],fileCopy)){found=i;break;}
        if(found>=0)wuiMusicPlayIdx(found,1);
        else{wuiToast("本地音乐里没找到这首,先导入");wuiMusicEmit(1);}
    }
    else if(!strcmp(op,"import")||!strcmp(op,"importFile")||
            !strcmp(op,"addLocal")||!strcmp(op,"pick"))wuiMusicImport();
    else if(!strcmp(op,"stream")){
        const char *uk[1]={"url"};const char *tk[1]={"title"};const char *ak[1]={"artist"};
        wuiMusicPlayStream(wuiGetStr(body,uk,1),wuiGetStr(body,tk,1),wuiGetStr(body,ak,1));
    }
    else if(!strcmp(op,"toggle")){
        if(g_musIsStream&&g_musStream){wuiMusicSession();
            if(mDouble(g_musStream,"rate")>0)v0(g_musStream,"pause");
            else v0(g_musStream,"play");
            wuiMusicPublishNowPlaying446();wuiMusicEmit(0);return;}
        if(!g_musPlayer){wuiMusicPlayIdx(g_musIdx>=0?g_musIdx:0,1);return;}
        wuiMusicSession();
        if(mBool0(g_musPlayer,"isPlaying"))v0(g_musPlayer,"pause");
        else v0(g_musPlayer,"play");
        wuiMusicPublishNowPlaying446();wuiMusicEmit(0);
    }
    else if(!strcmp(op,"next"))wuiMusicNext(1);
    else if(!strcmp(op,"prev"))wuiMusicNext(-1);
    else if(!strcmp(op,"play")||!strcmp(op,"playIndex")){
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
            if(unlink(path)!=0)wuiToast("这首歌没删掉,文件还在");
            wuiMusicScan(); if(g_musIdx<0&&g_musN)g_musIdx=0;
        }
        wuiMusicEmit(1);
    }
}

/* 自定义壁纸文件存储:网页 localStorage 配额小,大图存文件
   Documents/wallpaper-custom.<ext>,回 __onNativeWallpaper。
   wallpaperSave{dataUrl|base64} / wallpaperGet / wallpaperClear,
   回 {ok,exists,dataUrl,bytes,error}。上限 20MB,原子写。 */
static void wuiWallpaperPath(char *out,size_t cap,const char *ext){
    if(!g_root[0])preparePaths();
    snprintf(out,cap,"%s/Documents/wallpaper-custom.%s",g_root,ext);
}
static const char *wuiWallpaperFind(char *out,size_t cap){
    static const char *const exts[]={"jpg","png","webp","heic",NULL};
    for(int i=0;exts[i];i++){
        wuiWallpaperPath(out,cap,exts[i]);
        if(access(out,F_OK)==0)return exts[i];
    }
    out[0]=0;
    return NULL;
}
static void wuiEmitWallpaper(int ok,const char *err,int withData){
    char path[MAX_PATH];
    const char *ext=wuiWallpaperFind(path,sizeof(path));
    long bytes=0;
    if(ext){
        FILE *fp=fopen(path,"rb");
        if(fp){fseek(fp,0,SEEK_END);bytes=ftell(fp);fclose(fp);}
    }
    char ee[700];
    wuiJsonEscape(ee,sizeof(ee),err?err:"");
    if(!withData||!ext||bytes<=0||bytes>20L*1024*1024){
        char js[1100];
        snprintf(js,sizeof(js),
                 "window.__onNativeWallpaper&&window.__onNativeWallpaper("
                 "{ok:%s,exists:%s,dataUrl:\"\",bytes:%ld,error:\"%s\"});",
                 ok?"true":"false",ext?"true":"false",bytes,ee);
        wuiEval(js);
        return;
    }
    id_t data=m1(K("NSData"),"dataWithContentsOfFile:",ns(path));
    id_t b64=data&&respondsTo(data,"base64EncodedStringWithOptions:")
        ?((id_t(*)(id_t,SEL_T,unsigned long))objc_msgSend)(
            data,S("base64EncodedStringWithOptions:"),0UL):NULL;
    const char *b64s=b64?utf8(b64):"";
    const char *mime=!strcmp(ext,"png")?"image/png":
                     !strcmp(ext,"webp")?"image/webp":
                     !strcmp(ext,"heic")?"image/heic":"image/jpeg";
    size_t cap2=strlen(b64s)+512;
    char *js=(char*)malloc(cap2);
    if(!js)return;
    snprintf(js,cap2,
             "window.__onNativeWallpaper&&window.__onNativeWallpaper("
             "{ok:%s,exists:true,dataUrl:\"data:%s;base64,%s\","
             "bytes:%ld,error:\"%s\"});",
             ok?"true":"false",mime,b64s,bytes,ee);
    wuiEval(js);
    free(js);
}
static void wuiWallpaperAction(const char *action,id_t body){
    if(!strcmp(action,"wallpaperGet")){
        wuiEmitWallpaper(1,"",1);
        return;
    }
    if(!strcmp(action,"wallpaperClear")){
        static const char *const exts[]={"jpg","png","webp","heic",NULL};
        int fail=0;
        for(int i=0;exts[i];i++){
            char path[MAX_PATH];
            wuiWallpaperPath(path,sizeof(path),exts[i]);
            if(access(path,F_OK)==0&&unlink(path)!=0)fail=1;
        }
        wuiEmitWallpaper(!fail,fail?"壁纸文件没删干净":"",0);
        return;
    }
    /* wallpaperSave */
    const char *dk[3]={"dataUrl","base64","data"};
    const char *v=wuiGetStr(body,dk,3);
    if(!v||!v[0]){
        wuiEmitWallpaper(0,"没有壁纸图片数据",0);
        return;
    }
    const char *ext="jpg";
    const char *b64=v;
    if(!strncmp(v,"data:",5)){
        if(strstr(v,"image/png"))ext="png";
        else if(strstr(v,"image/webp"))ext="webp";
        else if(strstr(v,"image/heic"))ext="heic";
        const char *comma=strchr(v,',');
        if(!comma){wuiEmitWallpaper(0,"壁纸数据格式不对",0);return;}
        b64=comma+1;
    }
    if(strlen(b64)>28UL*1024*1024){
        wuiEmitWallpaper(0,"壁纸太大了(上限约20MB),换一张小一点的",0);
        return;
    }
    id_t data=((id_t(*)(id_t,SEL_T,id_t,unsigned long))objc_msgSend)(
        m0(K("NSData"),"alloc"),
        S("initWithBase64EncodedString:options:"),ns(b64),1UL);
    if(!data||lengthOf(data)==0||lengthOf(data)>20UL*1024*1024){
        if(data)v0(data,"release");
        wuiEmitWallpaper(0,"壁纸数据解不开,没有保存",0);
        return;
    }
    char dst[MAX_PATH],tmp[MAX_PATH+16];
    wuiWallpaperPath(dst,sizeof(dst),ext);
    snprintf(tmp,sizeof(tmp),"%s.tmp",dst);
    int wrote=respondsTo(data,"writeToFile:atomically:")&&
        ((signed char(*)(id_t,SEL_T,id_t,signed char))objc_msgSend)(
            data,S("writeToFile:atomically:"),ns(tmp),0);
    v0(data,"release");
    if(!wrote||rename(tmp,dst)!=0){
        unlink(tmp);
        wuiEmitWallpaper(0,"壁纸保存失败",0);
        return;
    }
    /* 清其他扩展名旧壁纸,只留一份 */
    static const char *const exts[]={"jpg","png","webp","heic",NULL};
    for(int i=0;exts[i];i++){
        if(!strcmp(exts[i],ext))continue;
        char p2[MAX_PATH];
        wuiWallpaperPath(p2,sizeof(p2),exts[i]);
        unlink(p2);
    }
    crumbLog("webui wallpaper 已存文件 ext=%s webui.wallpaper",ext);
    wuiEmitWallpaper(1,"",0);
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
     /* build441 去缩放退场,头像不飘出圈 */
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
   /* build441 去缩放显现,尺寸恒定钉圈内 */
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
 double now=dbNow(); if(now-lastChk<10.0)return; lastChk=now; /* perf444 poster查盘3s->10s */
 char lp[MAX_PATH]; dbAvatarLocalPath(lp,sizeof(lp));
 id_t fm425=filesDefaultManager();
 id_t at425=fm425?m2(fm425,"attributesOfItemAtPath:error:",ns(lp),NULL):NULL;
 if(!at425||!respondsTo(at425,"objectForKey:"))return;
 id_t md425=m1(at425,"objectForKey:",ns("NSFileModificationDate"));
 id_t sd425=m1(at425,"objectForKey:",ns("NSFileSize"));
 double mt425=md425?mDouble(md425,"timeIntervalSince1970"):0;
 long long sz425=sd425?mLL(sd425,"longLongValue"):-1;
 if(sz425<3000||sz425>400000)return; /* perf444 poster上限3MB->400KB,头像位只需小图 */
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
 ceMemDiag("avatarPoster", (double)sz425 / 1048576.0);
}
static void wuiMuseAvatarHeal(void){
 wuiMusePosterTick();
 if(g_wuiDyVisible){ /* 抖音在场不自愈显头像,切回后 tick 恢复 */
  if(g_dbTitleAvatar)mD(g_dbTitleAvatar,"setAlpha:",0.01);
  return; }
 if(!g_wuiAvatarOn||!g_wuiAvatarVisible||g_splash)return;
 /* build425 未ready节流重载:旧版重载只挂在静态刷新里,rect不变网页
    不重报就永不重试(网络恢复/登录后头像仍蓝M)。tick里25s一试。 */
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
    const char *ck[1] = { "cover" };
    const char *link = wuiGetStr(body, lk, 2);
    const char *name = wuiGetStr(body, nk, 1);
    const char *cover = wuiGetStr(body, ck, 1);
    char *linkCopy = wuiDup(link ? link : "");
    char *nameCopy = wuiDup(name && name[0] ? name : "抖音视频");
    char *coverCopy = wuiDup(cover ? cover : "");
    id_t vc = valid ? wuiChatEnsureAI(idx) : NULL;
    if (!vc || !linkCopy || !nameCopy || !coverCopy ||
        !ceSafeSel(vc, "hostPlayVideoLink:name:cover:")) {
        free(linkCopy); free(nameCopy); free(coverCopy);
        wuiToast("视频打开失败，稍后再点");
        return;
    }
    crumbLog("webui chatPlayVideo ai=%d linkLen=%lu coverLen=%lu webui.chat",
             idx, (unsigned long)strlen(linkCopy),
             (unsigned long)strlen(coverCopy));
    ((void (*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(
        vc, S("hostPlayVideoLink:name:cover:"),
        ns(linkCopy), ns(nameCopy), ns(coverCopy));
    free(linkCopy); free(nameCopy); free(coverCopy);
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
static int g_wuiGlassDirtyBg;         /* 后台期玻璃强度变化待回前台补发网页 */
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
    if (g_ceInBackground) { g_wuiGlassDirtyBg = 1; return; }   /* 后台不 eval/记日志,回前台 tick 补发 */
    wuiEval(js);
    /* 高频幂等:值未变不逐条进环日志,只记变化(动作照常执行) */
    static double lastAmt = -1; static int lastKnown = -1, lastExpl = -1, lastFollow = -1;
    if (amount != lastAmt || known != lastKnown ||
        explicit_ != lastExpl || g_wuiGlassFollow != lastFollow) {
        lastAmt = amount; lastKnown = known;
        lastExpl = explicit_; lastFollow = g_wuiGlassFollow;
        crumbLog("液态玻璃系统强度 amount=%.2f known=%d explicit=%d follow=%d glass.tint",
                 amount, known, explicit_, g_wuiGlassFollow);
    }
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
/* ================= 审计补缺:已入库/包管理/整包导出/下载/重置 =================
   网页对接契约(动作 -> 回调):
   dbList{q?,offset?,limit?} -> __onNativeDbList({list:[{name,bid,
     region,developer,version,score,source,created,updated}],
     total,totalAll,offset,limit,hasMore,nextOffset})
     q 匹配 name/bid/developer(不分大小写子串);limit 缺省100
     上限10000(全选拉全);score 未知为 null;created/updated 为 epoch 秒。
   dbDelete{bid,region?} -> __onNativeDbDelete({ok,removed,bid,
     region,error});region 须与列表条目一致(缺省空区服),删后
     同 bid 无其他区服才解除绑定(同原生批量删口径)。
   packDelete{pack,confirmed:true} / packRename{pack,newName} /
   packRestore{pack?} / packScope{scopeAll?:bool,scope?:"all"|
     "current"} -> __onNativePackManage({ok,op,pack,error,
     scopeAll,curPack}) + __PACKS__/__STATS__ 刷新。packDelete
     未带 confirmed:true 只回 error:"confirmRequired" 不删。
     packScope 不带参数=只查询当前范围。
   unbindIcon{bid?,name?,file?,pack?} ->
     __onNativeUnbind({ok,bid,file,error});bid 优先(手动+自动
     匹配同口径取消,备份可恢复);只给 file+pack 按图反查 bid。
   exportPackFull{pack?,share?:bool(缺省true)} 真整包导出:
     包内全部图标(原始包优先,含 manifest.csv/json)打 zip 到
     Documents/导出图标包/<包名>-整包.zip(重名加序号不覆盖),
     后台打包 -> __onNativePackExport({ok,pack,count,path,
     file,error,stage:"started"|"done"|"error"});旧 exportPack
     (只导已匹配)保留不变。
   downloadList -> __onNativeDownloads({list:[{id,source,kind,
     name,got,total,percent,state}],total});percent 未知=-1;
     source=attach(附件)/bg(每日推荐/网盘)。downloadCancel{id} ->
     __onNativeDownloadCancel({ok,id,error}) + 刷新下载列表。
   chatDeleteAll{ai,gen?} 真 delete-all 通道(daDelAllStart346
     -> hostDeleteAllConversations,主聊天除外,串行异步删):
     只回 __onNativeChatDeleteAll({ai,ok,stage:"started"}),
     不假报已删完;完成以随后 __onNativeChatHistory 为准。
   resetAll{confirmed?:bool}:未确认只弹原生确认面板并回
     __onNativeResetAll({stage:"confirmRequired",ok:false}),
     确认前不删任何数据;原生确认后才执行(清 ID 库+未确认+
     保存清单,备份成功才清;成功后主题恢复白色/跟随系统),
     回 {stage:"done"|"cancelled",ok,error}。confirmed:true
     表示网页已做二次确认,直接执行不重复弹原生面板。 */
static int wuiContainsNoCase(const char *hay, const char *needle) {
    if (!needle || !needle[0]) return 1;
    if (!hay) return 0;
    size_t nl = strlen(needle);
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (i < nl && p[i]) {
            char a = p[i], b = needle[i];
            if (a >= 'A' && a <= 'Z') a += 32;
            if (b >= 'A' && b <= 'Z') b += 32;
            if (a != b) break;
            i++;
        }
        if (i == nl) return 1;
    }
    return 0;
}
/* ---------- 已入库列表/删除 ---------- */
typedef struct {
    char bid[160], name[200], region[8], dev[160], ver[60], src[60];
    double score; long long created, updated;
} WuiDbRow;
typedef struct { WuiDbRow *rows; int n, cap, bad; const char *q; int totalAll; } WuiDbCollect;
static int wuiDbCollectCb(void *ctx, const IDSIdEntry *r,
                          long long created, long long updated) {
    WuiDbCollect *c = (WuiDbCollect *)ctx;
    c->totalAll++;
    const char *name = (r->store_name && r->store_name[0]) ? r->store_name
                     : (r->input_name ? r->input_name : "");
    if (c->q && c->q[0] &&
        !wuiContainsNoCase(name, c->q) &&
        !wuiContainsNoCase(r->bundle_id, c->q) &&
        !wuiContainsNoCase(r->developer, c->q))
        return 0;
    if (c->n >= c->cap) {
        int nc = c->cap ? c->cap * 2 : 256;
        WuiDbRow *nr = (WuiDbRow *)realloc(c->rows,
                                           sizeof(WuiDbRow) * (size_t)nc);
        if (!nr) { c->bad = 1; return 1; }
        c->rows = nr; c->cap = nc;
    }
    WuiDbRow *w = &c->rows[c->n++];
    memset(w, 0, sizeof(*w));
    snprintf(w->bid, sizeof(w->bid), "%s", r->bundle_id ? r->bundle_id : "");
    snprintf(w->name, sizeof(w->name), "%s", name[0] ? name : w->bid);
    snprintf(w->region, sizeof(w->region), "%s", r->region ? r->region : "");
    snprintf(w->dev, sizeof(w->dev), "%s", r->developer ? r->developer : "");
    snprintf(w->ver, sizeof(w->ver), "%s", r->version ? r->version : "");
    snprintf(w->src, sizeof(w->src), "%s", r->source ? r->source : "");
    w->score = r->score; w->created = created; w->updated = updated;
    return 0;
}
static void wuiDbList(id_t body) {
    const char *qk[3] = { "q", "query", "keyword" };
    const char *ok_[2] = { "offset", "start" };
    const char *lk[2] = { "limit", "pageSize" };
    const char *q = body ? wuiGetStr(body, qk, 3) : NULL;
    char qCopy[160] = "";
    if (q) snprintf(qCopy, sizeof(qCopy), "%s", q);
    int offset = body ? wuiGetInt(body, ok_, 2, 0, NULL) : 0;
    int limit = body ? wuiGetInt(body, lk, 2, 100, NULL) : 100;
    if (offset < 0) offset = 0;
    if (limit <= 0) limit = 100;
    if (limit > 10000) limit = 10000; /* 已入库跨页全选一次拉全 */
    storeEnsureOpen();
    WuiDbCollect c; memset(&c, 0, sizeof(c)); c.q = qCopy;
    int listRc = -1;
    if (storeReady()) listRc = ids_id_list(g_store, wuiDbCollectCb, &c);
    if (listRc != 0 || c.bad) {
        /* 仓储不可用/查询失败:如实回空+error,不拿内存旧值冒充 */
        free(c.rows);
        wuiEval("window.__onNativeDbList&&window.__onNativeDbList("
                "{list:[],total:0,totalAll:0,offset:0,limit:0,"
                "hasMore:false,nextOffset:0,error:\"本地数据库不可用\"});");
        crumbLog("webui dbList 仓储不可用 webui.db");
        return;
    }
    int total = c.n;
    if (offset > total) offset = total;
    int pageN = total - offset;
    if (pageN > limit) pageN = limit;
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap,
                       "window.__onNativeDbList&&window.__onNativeDbList({list:[");
    for (int i = 0; ok && i < pageN; i++) {
        WuiDbRow *w = &c.rows[offset + i];
        char en[1300], eb[1100], er[64], ed[1100], ev[420], es[420];
        wuiJsonEscape(en, sizeof(en), w->name);
        wuiJsonEscape(eb, sizeof(eb), w->bid);
        wuiJsonEscape(er, sizeof(er), w->region);
        wuiJsonEscape(ed, sizeof(ed), w->dev);
        wuiJsonEscape(ev, sizeof(ev), w->ver);
        wuiJsonEscape(es, sizeof(es), w->src);
        char scoreBuf[32];
        if (w->score < 0) snprintf(scoreBuf, sizeof(scoreBuf), "null");
        else snprintf(scoreBuf, sizeof(scoreBuf), "%.3f", w->score);
        char item[5200];
        snprintf(item, sizeof(item),
                 "%s{\"name\":\"%s\",\"bid\":\"%s\",\"region\":\"%s\","
                 "\"developer\":\"%s\",\"version\":\"%s\",\"score\":%s,"
                 "\"source\":\"%s\",\"created\":%lld,\"updated\":%lld}",
                 i ? "," : "", en, eb, er, ed, ev, scoreBuf, es,
                 w->created, w->updated);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) {
        char tail[320];
        int next = offset + pageN;
        snprintf(tail, sizeof(tail),
                 "],total:%d,totalAll:%d,offset:%d,limit:%d,"
                 "hasMore:%s,nextOffset:%d,error:\"\"});",
                 total, wuiDbUniqueN447(), offset, limit,
                 next < total ? "true" : "false", next);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    else wuiToast("已入库列表没能生成,稍后再试");
    free(js); free(c.rows);
    crumbLog("webui dbList q=%s total=%d all=%d offset=%d page=%d webui.db",
             qCopy[0] ? qCopy : "-", total, c.totalAll, offset, pageN);
}
static void wuiDbDelete(id_t body) {
    const char *bk[3] = { "bid", "bundleId", "id" };
    const char *rk[1] = { "region" };
    const char *bid = body ? wuiGetStr(body, bk, 3) : NULL;
    const char *region = body ? wuiGetStr(body, rk, 1) : NULL;
    char bidCopy[180] = "", regionCopy[8] = "";
    if (bid) snprintf(bidCopy, sizeof(bidCopy), "%s", bid);
    if (region) snprintf(regionCopy, sizeof(regionCopy), "%s", region);
    int removed = -1;
    const char *err = "";
    if (!bidCopy[0]) err = "缺少 bid,没有删除";
    else {
        removed = removeDbEntryByBid(bidCopy, regionCopy);
        if (removed > 0) {
            loadDbEntries();
            if (!dbHasBid(bidCopy) && !mapRemoveBid(bidCopy))
                err = "条目已删,但绑定解除失败";
            dbSelRemove(bidCopy, regionCopy);
            rebuildHomeList();
        } else if (removed == 0)
            err = "库里没有这条(区服须与列表一致),没有删除";
        else err = "删除失败,数据库未改动";
    }
    char eb[1200], er[64], ee[512], js[2400];
    wuiJsonEscape(eb, sizeof(eb), bidCopy);
    wuiJsonEscape(er, sizeof(er), regionCopy);
    wuiJsonEscape(ee, sizeof(ee), err);
    /* 条目删了但绑定清理失败=partial,不报全成功 */
    int partial = (removed > 0 && err[0]) ? 1 : 0;
    snprintf(js, sizeof(js),
             "window.__onNativeDbDelete&&window.__onNativeDbDelete("
             "{ok:%s,partial:%s,removed:%d,bid:\"%s\",region:\"%s\","
             "error:\"%s\"});",
             (removed > 0 && !partial) ? "true" : "false",
             partial ? "true" : "false",
             removed > 0 ? removed : 0, eb, er, ee);
    wuiEval(js);
    if (removed > 0 && !partial) {
        wuiToast("已删除这条 ID"); wuiInjectStats();
    } else if (partial) {
        wuiToast(err); wuiInjectStats();
    } else wuiToast(err);
    crumbLog("webui dbDelete bid=%s region=%s removed=%d webui.db",
             bidCopy, regionCopy[0] ? regionCopy : "-", removed);
}
/* ---------- 图标包管理:删包/改名/恢复/范围/解除绑定 ---------- */
static void wuiEmitPackManage(const char *op, const char *pack,
                              int ok, const char *err) {
    char eo[128], ep[900], ee[900], curJson[960], js[3400];
    wuiJsonEscape(eo, sizeof(eo), op ? op : "");
    wuiJsonEscape(ep, sizeof(ep), pack ? pack : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    if (g_curPack >= 0 && g_curPack < g_packN && g_curPack < MAX_PACK &&
        g_packName[g_curPack][0] && !g_packDisabled[g_curPack]) {
        char ec[900];
        wuiJsonEscape(ec, sizeof(ec), g_packName[g_curPack]);
        snprintf(curJson, sizeof(curJson), "\"%s\"", ec);
    } else snprintf(curJson, sizeof(curJson), "null");
    snprintf(js, sizeof(js),
             "window.__onNativePackManage&&window.__onNativePackManage("
             "{ok:%s,op:\"%s\",pack:\"%s\",error:\"%s\",scopeAll:%s,"
             "curPack:%s});",
             ok ? "true" : "false", eo, ep, ee,
             g_scopeAll ? "true" : "false", curJson);
    wuiEval(js);
    wuiRefreshPacksStats(1);
}
static void wuiPackDelete(id_t body) {
    const char *pk[3] = { "pack", "name", "packName" };
    const char *ck[1] = { "confirmed" };
    const char *pack = body ? wuiGetStr(body, pk, 3) : NULL;
    char packCopy[160] = "";
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    if (!body || !wuiGetBool(body, ck, 1, 0)) {
        wuiEmitPackManage("delete", packCopy, 0, "confirmRequired");
        crumbLog("webui packDelete 未确认不删 pack=%s webui.pack", packCopy);
        return;
    }
    int idx = wuiPackIndexByName(packCopy);
    if (idx < 0) {
        wuiEmitPackManage("delete", packCopy, 0, "这个图标包已不在");
        return;
    }
    if (g_packDisabled[idx]) {
        wuiEmitPackManage("delete", packCopy, 0,
                          "这个包已停用,要恢复请用 packRestore");
        return;
    }
    /* 同原生删包(13 mode4):原始包+去 ID 副本都删,内置包写停用
       标记保持移除;删后按名找回选中,不指向已删包。 */
    int wasBuiltin = strEqNoCase(g_packName[idx], BUILTIN_PACK_NAME);
    char delName[140], keepCur[140] = "", keepInner[140] = "";
    snprintf(delName, sizeof(delName), "%s", g_packName[idx]);
    if (g_curPack >= 0 && g_curPack < g_packN && g_curPack != idx)
        snprintf(keepCur, sizeof(keepCur), "%s", g_packName[g_curPack]);
    if (g_innerPack >= 0 && g_innerPack < g_packN && g_innerPack != idx)
        snprintf(keepInner, sizeof(keepInner), "%s",
                 g_packName[g_innerPack]);
    char rawPath[MAX_PATH], cleanPath[MAX_PATH], usePath[MAX_PATH];
    snprintf(rawPath, sizeof(rawPath), "%s", g_packRawPath[idx]);
    snprintf(cleanPath, sizeof(cleanPath), "%s", g_packCleanPath[idx]);
    snprintf(usePath, sizeof(usePath), "%s", g_packPath[idx]);
    hidePackDrop();
    id_t fm = filesDefaultManager();
    if (strEqNoCase(usePath, g_iconDir)) {
        id_t list = m2(fm, "contentsOfDirectoryAtPath:error:",
                       ns(g_iconDir), NULL);
        if (list) {
            unsigned long n = countOf(list);
            for (unsigned long k = 0; k < n; k++) {
                const char *nm = utf8(atIndex(list, k));
                if (!nm || !nm[0] || nm[0] == '.' || !isImgName(nm))
                    continue;
                char full[MAX_PATH];
                snprintf(full, sizeof(full), "%s/%s", g_iconDir, nm);
                m2(fm, "removeItemAtPath:error:", ns(full), NULL);
            }
        }
    } else {
        if (rawPath[0])
            m2(fm, "removeItemAtPath:error:", ns(rawPath), NULL);
        if (cleanPath[0])
            m2(fm, "removeItemAtPath:error:", ns(cleanPath), NULL);
        if (usePath[0])
            m2(fm, "removeItemAtPath:error:", ns(usePath), NULL);
    }
    if (wasBuiltin) builtinSetDisabled(1);
    g_curPack = -1; g_innerPack = -1; g_packView = 1;
    packsScan();
    if (keepCur[0])
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], keepCur)) { g_curPack = q; break; }
    if (keepInner[0])
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], keepInner)) { g_innerPack = q; break; }
    if (g_curPack < 0 || g_curPack >= g_packN ||
        strEqNoCase(g_packName[g_curPack], delName)) {
        g_curPack = -1;
        for (int q = 0; q < g_packN; q++)
            if (!g_packDisabled[q]) { g_curPack = q; break; }
    }
    if (g_curPack >= 0) writeLastPack(g_packName[g_curPack]);
    scanIcons(); loadManifest(-1);
    refreshPackButtons(0); rebuildIconList();
    int gone = 1;
    for (int q = 0; q < g_packN; q++)
        if (strEqNoCase(g_packName[q], delName) && !g_packDisabled[q])
            gone = 0;
    crumbLog("webui packDelete pack=%s builtin=%d gone=%d webui.pack",
             delName, wasBuiltin, gone);
    if (gone) wuiToast("已删除图标包");
    wuiEmitPackManage("delete", delName, gone,
                      gone ? "" : "删除没删干净,包还在列表里");
}
static void wuiPackRename(id_t body) {
    const char *pk[3] = { "pack", "name", "packName" };
    const char *nk[3] = { "newName", "to", "renameTo" };
    const char *pack = body ? wuiGetStr(body, pk, 3) : NULL;
    const char *newName = body ? wuiGetStr(body, nk, 3) : NULL;
    char packCopy[160] = "", newCopy[160] = "";
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    if (newName) snprintf(newCopy, sizeof(newCopy), "%s", newName);
    /* 去首尾空白 */
    char *b = newCopy;
    while (*b == ' ' || *b == '\t') b++;
    if (b != newCopy) memmove(newCopy, b, strlen(b) + 1);
    size_t nl = strlen(newCopy);
    while (nl > 0 && (newCopy[nl-1] == ' ' || newCopy[nl-1] == '\t'))
        newCopy[--nl] = 0;
    int idx = wuiPackIndexByName(packCopy);
    const char *err = NULL;
    if (idx < 0) err = "这个图标包已不在";
    else if (g_packDisabled[idx]) err = "已停用的包不能改名,先恢复";
    else if (strEqNoCase(g_packName[idx], BUILTIN_PACK_NAME))
        err = "内置素材包不能改名";
    else if (strEqNoCase(g_packPath[idx], g_iconDir))
        err = "未分组散图不能改名";
    else if (!newCopy[0] || nl >= 120 || strchr(newCopy, '/') ||
             strchr(newCopy, '\\') || strchr(newCopy, ':') ||
             !strcmp(newCopy, ".") || !strcmp(newCopy, "..") ||
             newCopy[0] == '.')
        err = "新包名不对(不能为空/不能带路径符号/不能以点开头)";
    else if (strEqNoCase(newCopy, packCopy)) err = "新包名和原来一样";
    else {
        for (int q = 0; q < g_packN; q++)
            if (q != idx && strEqNoCase(g_packName[q], newCopy)) {
                err = "已经有同名图标包"; break;
            }
    }
    if (err) { wuiEmitPackManage("rename", packCopy, 0, err); return; }
    char oldName[140], rawPath[MAX_PATH], cleanPath[MAX_PATH];
    snprintf(oldName, sizeof(oldName), "%s", g_packName[idx]);
    snprintf(rawPath, sizeof(rawPath), "%s", g_packRawPath[idx]);
    snprintf(cleanPath, sizeof(cleanPath), "%s", g_packCleanPath[idx]);
    int wasCur = (idx == g_curPack);
    char newRaw[MAX_PATH] = "", newClean[MAX_PATH] = "";
    if (rawPath[0]) {
        char parent[MAX_PATH];
        snprintf(parent, sizeof(parent), "%s", rawPath);
        char *sl = strrchr(parent, '/');
        if (sl) *sl = 0;
        snprintf(newRaw, sizeof(newRaw), "%s/%s", parent, newCopy);
    }
    if (cleanPath[0]) {
        char parent[MAX_PATH];
        snprintf(parent, sizeof(parent), "%s", cleanPath);
        char *sl = strrchr(parent, '/');
        if (sl) *sl = 0;
        snprintf(newClean, sizeof(newClean), "%s/%s", parent, newCopy);
    }
    if ((newRaw[0] && access(newRaw, F_OK) == 0) ||
        (newClean[0] && access(newClean, F_OK) == 0)) {
        wuiEmitPackManage("rename", packCopy, 0, "目标包名目录已存在");
        return;
    }
    int movedRaw = 0, ok = 1;
    if (newRaw[0]) {
        if (rename(rawPath, newRaw) == 0) movedRaw = 1;
        else ok = 0;
    }
    if (ok && newClean[0] && rename(cleanPath, newClean) != 0) {
        if (movedRaw) rename(newRaw, rawPath);   /* 回滚,不留半改名 */
        ok = 0;
    }
    if (!ok) {
        wuiEmitPackManage("rename", packCopy, 0, "改名失败,包名未改动");
        return;
    }
    char last[140]; readLastPack(last, sizeof(last));
    if (strEqNoCase(last, oldName)) writeLastPack(newCopy);
    packsScan();
    int nidx = -1;
    for (int q = 0; q < g_packN; q++)
        if (strEqNoCase(g_packName[q], newCopy)) { nidx = q; break; }
    if (wasCur && nidx >= 0) {
        g_curPack = nidx;
        writeLastPack(newCopy);
    }
    scanIcons(); loadManifest(-1);
    refreshPackButtons(0); rebuildIconList();
    crumbLog("webui packRename %s -> %s idx=%d webui.pack",
             oldName, newCopy, nidx);
    if (nidx >= 0) wuiToast("已改名");
    wuiEmitPackManage("rename", newCopy, nidx >= 0,
                      nidx >= 0 ? "" : "改名后包没扫到,列表已刷新");
}
static void wuiPackRestore(id_t body) {
    const char *pk[3] = { "pack", "name", "packName" };
    const char *pack = body ? wuiGetStr(body, pk, 3) : NULL;
    char packCopy[160] = "";
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    if (packCopy[0] && !strEqNoCase(packCopy, BUILTIN_PACK_NAME)) {
        wuiEmitPackManage("restore", packCopy, 0,
                          "只有已停用的内置素材包能恢复");
        return;
    }
    packsScan();
    int disabled = 0;
    for (int q = 0; q < g_packN; q++)
        if (g_packDisabled[q]) disabled = 1;
    if (!disabled && !builtinIsDisabled()) {
        wuiEmitPackManage("restore", BUILTIN_PACK_NAME, 0,
                          "内置素材包没有停用,不用恢复");
        return;
    }
    builtinSetDisabled(0);
    ensureBuiltinPack();
    packsScan(); scanIcons(); loadManifest(-1);
    int ri = -1;
    for (int q = 0; q < g_packN; q++)
        if (strEqNoCase(g_packName[q], BUILTIN_PACK_NAME) &&
            !g_packDisabled[q]) { ri = q; break; }
    if (ri >= 0) {
        g_curPack = ri; g_scopeAll = 0;
        writeLastPack(g_packName[ri]);
        loadManifest(ri);
    }
    refreshPackButtons(0); rebuildIconList();
    crumbLog("webui packRestore idx=%d webui.pack", ri);
    if (ri >= 0) wuiToast("内置素材已恢复");
    wuiEmitPackManage("restore", BUILTIN_PACK_NAME, ri >= 0,
                      ri >= 0 ? "" : "恢复没成功,素材包没释放出来");
}
static void wuiPackScope(id_t body) {
    scopeLoad();
    const char *sk[2] = { "scopeAll", "all" };
    const char *vk[1] = { "scope" };
    int has = 0;
    int want = -1;
    if (body && (wuiGet(body, sk[0]) || wuiGet(body, sk[1]))) {
        want = wuiGetBool(body, sk, 2, g_scopeAll);
        has = 1;
    } else if (body) {
        const char *v = wuiGetStr(body, vk, 1);
        if (v) {
            has = 1;
            want = (!strcmp(v, "all") || !strcmp(v, "全部包")) ? 1 : 0;
        }
    }
    if (has && want != g_scopeAll) {
        g_scopeAll = want ? 1 : 0;
        scopePersist();
        scanIcons(); loadManifest(-1);
        refreshPackButtons(0); rebuildIconList();
        wuiToast(g_scopeAll ? "匹配范围:全部包" : "匹配范围:只当前包");
    }
    crumbLog("webui packScope set=%d scopeAll=%d webui.pack",
             has, g_scopeAll);
    wuiEmitPackManage("scope", "", 1, "");
}
static void wuiUnbindIcon(id_t body) {
    const char *bk[3] = { "bid", "bundleId", "id" };
    const char *nk[2] = { "name", "title" };
    const char *fk[3] = { "file", "icon", "fileName" };
    const char *pk[3] = { "pack", "packName", "name2" };
    const char *bid = body ? wuiGetStr(body, bk, 3) : NULL;
    const char *name = body ? wuiGetStr(body, nk, 2) : NULL;
    const char *file = body ? wuiGetStr(body, fk, 3) : NULL;
    const char *pack = body ? wuiGetStr(body, pk, 2) : NULL;
    char bidCopy[180] = "", nameCopy[200] = "", fileCopy[220] = "";
    char packCopy[160] = "", iconPath[MAX_PATH] = "";
    if (bid) snprintf(bidCopy, sizeof(bidCopy), "%s", bid);
    if (name) snprintf(nameCopy, sizeof(nameCopy), "%s", name);
    if (file) snprintf(fileCopy, sizeof(fileCopy), "%s", file);
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    int ok = 0;
    const char *err = "";
    if (!bidCopy[0] && fileCopy[0] && !strchr(fileCopy, '/')) {
        int idx = packCopy[0] ? wuiPackIndexByName(packCopy) : -1;
        if (idx < 0) { packsScan(); idx = g_curPack; }
        if (idx >= 0 && idx < MAX_PACK && g_packPath[idx][0]) {
            snprintf(iconPath, sizeof(iconPath), "%s/%s",
                     g_packPath[idx], fileCopy);
            const char *found = mapGetSrc(iconPath);
            if (found) snprintf(bidCopy, sizeof(bidCopy), "%s", found);
        }
    }
    if (bidCopy[0]) {
        if (!iconPath[0]) {
            const char *ic = iconForBid(bidCopy,
                                        nameCopy[0] ? nameCopy : NULL);
            if (ic) snprintf(iconPath, sizeof(iconPath), "%s", ic);
        }
        /* 手动+自动匹配同口径取消(备份+排除集),可经恢复找回 */
        ok = mapCancelBid(bidCopy, nameCopy[0] ? nameCopy : NULL,
                          iconPath[0] ? iconPath : NULL);
        if (!ok) err = "解除绑定失败,绑定未改动";
    } else if (iconPath[0]) {
        ok = mapRemoveIconExact(iconPath);
        if (!ok) err = "这张图没有绑定记录";
    } else err = "参数不全:要 bid,或 file+pack";
    if (ok) {
        loadManifest(-1);
        rebuildIconList();
        wuiToast("已解除绑定");
    } else wuiToast(err);
    char eb[1200], ef[1500], ee[700], js[3800];
    wuiJsonEscape(eb, sizeof(eb), bidCopy);
    wuiJsonEscape(ef, sizeof(ef), fileCopy);
    wuiJsonEscape(ee, sizeof(ee), err);
    snprintf(js, sizeof(js),
             "window.__onNativeUnbind&&window.__onNativeUnbind("
             "{ok:%s,bid:\"%s\",file:\"%s\",error:\"%s\"});",
             ok ? "true" : "false", eb, ef, ee);
    wuiEval(js);
    wuiRefreshPacksStats(1);
    crumbLog("webui unbindIcon bid=%s file=%s ok=%d webui.pack",
             bidCopy, fileCopy, ok);
}
/* 批量解除绑定(已入库全选):items:[{bid,name}] 或 bids:[...]。
   进度 __onNativeUnbindBatch{stage:progress,done,total},
   终态 {stage:done,ok,total,done,failed,failedList,error}。
   失败 bid 回传,网页只清成功勾选,失败保留可重试。 */
static void wuiUnbindBatchProgress(int done, int total) {
    char js[220];
    snprintf(js, sizeof(js),
             "window.__onNativeUnbindBatch&&window.__onNativeUnbindBatch("
             "{stage:\"progress\",done:%d,total:%d});", done, total);
    wuiEval(js);
}
static void wuiUnbindBatch(id_t body) {
    id_t items = body ? wuiGet(body, "items") : NULL;
    if (!items && body) items = wuiGet(body, "bids");
    unsigned long total = (items && isKindOf(items, "NSArray"))
                          ? countOf(items) : 0;
    if (total == 0 || total > 10000) {
        wuiEval("window.__onNativeUnbindBatch&&window.__onNativeUnbindBatch("
                "{stage:\"done\",ok:false,total:0,done:0,failed:0,"
                "failedList:[],error:\"没有要解除绑定的 ID\"});");
        return;
    }
    int n = (int)total;
    char (*bids)[160] = (char (*)[160])calloc((size_t)n, sizeof(char[160]));
    char (*names)[72] = (char (*)[72])calloc((size_t)n, sizeof(char[72]));
    char (*failed)[160] = (char (*)[160])calloc((size_t)n, sizeof(char[160]));
    if (!bids || !names || !failed) {
        free(bids); free(names); free(failed);
        wuiEval("window.__onNativeUnbindBatch&&window.__onNativeUnbindBatch("
                "{stage:\"done\",ok:false,total:0,done:0,failed:0,"
                "failedList:[],error:\"内存不足,绑定未改动\"});");
        return;
    }
    int m = 0;
    for (unsigned long k = 0; k < total; k++) {
        id_t e = atIndex(items, k);
        const char *bid = NULL, *name = NULL;
        if (e && isKindOf(e, "NSString")) bid = utf8(e);
        else if (e && isKindOf(e, "NSDictionary")) {
            const char *bk[3] = { "bid", "bundleId", "id" };
            const char *nk[2] = { "name", "title" };
            bid = wuiGetStr(e, bk, 3);
            name = wuiGetStr(e, nk, 2);
        }
        if (!bid || !bid[0]) continue;
        snprintf(bids[m], sizeof(bids[0]), "%s", bid);
        if (name) snprintf(names[m], sizeof(names[0]), "%s", name);
        m++;
    }
    wuiUnbindBatchProgress(0, m);
    int failedN = 0;
    int doneN = mapCancelBidsBatch(bids, names, m, failed, &failedN,
                                   wuiUnbindBatchProgress);
    if (doneN < 0) {
        wuiToast("批量解除绑定失败,绑定未改动");
        wuiEval("window.__onNativeUnbindBatch&&window.__onNativeUnbindBatch("
                "{stage:\"done\",ok:false,total:0,done:0,failed:0,"
                "failedList:[],error:\"备份或落盘失败,绑定未改动\"});");
        crumbLog("webui unbindBatch 中止 n=%d webui.pack", m);
        free(bids); free(names); free(failed);
        return;
    }
    loadManifest(-1);
    rebuildIconList();
    char *js = NULL; size_t len = 0, cap = 0;
    char head[320];
    snprintf(head, sizeof(head),
             "window.__onNativeUnbindBatch&&window.__onNativeUnbindBatch("
             "{stage:\"done\",ok:%s,total:%d,done:%d,failed:%d,failedList:[",
             failedN == 0 ? "true" : "false", m, doneN, failedN);
    int ok = wuiBufAdd(&js, &len, &cap, head);
    for (int i = 0; ok && i < failedN; i++) {
        char eb[1000], item[1100];
        wuiJsonEscape(eb, sizeof(eb), failed[i]);
        snprintf(item, sizeof(item), "%s\"%s\"", i ? "," : "", eb);
        ok = wuiBufAdd(&js, &len, &cap, item);
    }
    if (ok) ok = wuiBufAdd(&js, &len, &cap, "],error:\"\"});");
    if (ok && js) wuiEval(js);
    free(js);
    {
        char msg[160];
        if (failedN == 0)
            snprintf(msg, sizeof(msg), "已解除绑定 %d 个", doneN);
        else
            snprintf(msg, sizeof(msg), "已解除 %d 个,失败 %d 个已保留",
                     doneN, failedN);
        wuiToast(msg);
    }
    wuiRefreshPacksStats(1);
    crumbLog("webui unbindBatch n=%d done=%d failed=%d webui.pack",
             m, doneN, failedN);
    free(bids); free(names); free(failed);
}
/* ---------- 真整包导出(全部图标 zip,后台打包) ---------- */
static volatile int g_wuiFullExportBusy;
typedef struct {
    char pack[160], srcDir[MAX_PATH], zipPath[MAX_PATH], file[220];
    char **files; int fileN, share;
} WuiFullExportJob;
static void wuiEmitPackExport(const char *pack, int ok, int count,
                              const char *path, const char *file,
                              const char *stage, const char *err) {
    char ep[900], epath[4200], ef[1500], es[64], ee[900];
    wuiJsonEscape(ep, sizeof(ep), pack ? pack : "");
    wuiJsonEscape(epath, sizeof(epath), path ? path : "");
    wuiJsonEscape(ef, sizeof(ef), file ? file : "");
    wuiJsonEscape(es, sizeof(es), stage ? stage : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    size_t cap = strlen(ep) + strlen(epath) + strlen(ef) +
                 strlen(ee) + 320;
    char *js = (char *)malloc(cap);
    if (!js) return;
    snprintf(js, cap,
             "window.__onNativePackExport&&window.__onNativePackExport("
             "{ok:%s,pack:\"%s\",count:%d,path:\"%s\",file:\"%s\","
             "stage:\"%s\",error:\"%s\"});",
             ok ? "true" : "false", ep, count, epath, ef, es, ee);
    wuiEval(js);
    free(js);
}
static int wuiZipStoreFiles(const char *zipPath, const char *srcDir,
                            char **files, int fileN, int *outCount,
                            char *err, size_t errCap) {
    *outCount = 0;
    if (!g_crcReady) crcInit();
    static volatile int fullZipSeq;
    char tmpPath[MAX_PATH + 48];
    if (snprintf(tmpPath, sizeof(tmpPath), "%s.tmp%lu-%d", zipPath,
                 (unsigned long)pthread_self(),
                 __sync_add_and_fetch(&fullZipSeq, 1)) >=
        (int)sizeof(tmpPath)) {
        snprintf(err, errCap, "导出路径过长");
        return 0;
    }
    int fd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) { snprintf(err, errCap, "zip 建不出来(目录不可写)"); return 0; }
    unsigned *crcs = (unsigned *)calloc((size_t)fileN, sizeof(unsigned));
    unsigned *sizes = (unsigned *)calloc((size_t)fileN, sizeof(unsigned));
    unsigned *offs = (unsigned *)calloc((size_t)fileN, sizeof(unsigned));
    unsigned *dts = (unsigned *)calloc((size_t)fileN, sizeof(unsigned));
    unsigned *dds = (unsigned *)calloc((size_t)fileN, sizeof(unsigned));
    unsigned char *buf = (unsigned char *)malloc(1 << 16);
    if (!crcs || !sizes || !offs || !dts || !dds || !buf) {
        free(crcs); free(sizes); free(offs); free(dts); free(dds);
        free(buf); close(fd); unlink(tmpPath);
        snprintf(err, errCap, "内存不足");
        return 0;
    }
    int rec = 0, bad = 0;
    unsigned offset = 0;
    for (int i = 0; i < fileN && !bad; i++) {
        char src[MAX_PATH + 240];
        snprintf(src, sizeof(src), "%s/%s", srcDir, files[i]);
        int in = open(src, 0);
        if (in < 0) { bad = 1; break; }
        unsigned crc = 0xFFFFFFFFu, total = 0;
        long got; int readErr = 0;
        for (;;) {
            got = read(in, buf, 1 << 16);
            if (got < 0 && errno == 4) continue;
            if (got < 0) { readErr = 1; break; }
            if (got == 0) break;
            crc = crcUpdate(crc, buf, (size_t)got);
            total += (unsigned)got;
        }
        close(in);
        if (readErr || total == 0) { bad = 1; break; }
        crc ^= 0xFFFFFFFFu;
        unsigned dd = 0, dt = 0;
        dosStamp(nowLocal(), &dd, &dt);
        unsigned nameLen = (unsigned)strlen(files[i]);
        unsigned char hdr[30];
        memset(hdr, 0, sizeof(hdr));
        put32(hdr + 0, 0x04034B50); put16(hdr + 4, 20);
        put16(hdr + 6, 0x0800); put16(hdr + 8, 0);
        put16(hdr + 10, dt); put16(hdr + 12, dd);
        put32(hdr + 14, crc); put32(hdr + 18, total);
        put32(hdr + 22, total); put16(hdr + 26, nameLen);
        put16(hdr + 28, 0);
        if (!ceWriteAll(fd, (const char *)hdr, sizeof(hdr)) ||
            !ceWriteAll(fd, files[i], nameLen)) { bad = 1; break; }
        in = open(src, 0);
        if (in < 0) { bad = 1; break; }
        unsigned wrote = 0;
        for (;;) {
            got = read(in, buf, 1 << 16);
            if (got < 0 && errno == 4) continue;
            if (got < 0) { bad = 1; break; }
            if (got == 0) break;
            if (!ceWriteAll(fd, (const char *)buf, (size_t)got)) {
                bad = 1; break;
            }
            wrote += (unsigned)got;
        }
        close(in);
        if (bad || wrote != total) { bad = 1; break; }
        crcs[rec] = crc; sizes[rec] = total; offs[rec] = offset;
        dts[rec] = dt; dds[rec] = dd;
        offset += (unsigned)sizeof(hdr) + nameLen + total;
        rec++;
    }
    unsigned cdStart = offset, cdSize = 0;
    for (int i = 0; i < rec && !bad; i++) {
        unsigned nameLen = (unsigned)strlen(files[i]);
        unsigned char cd[46];
        memset(cd, 0, sizeof(cd));
        put32(cd + 0, 0x02014B50); put16(cd + 4, 0x031E);
        put16(cd + 6, 20); put16(cd + 8, 0x0800); put16(cd + 10, 0);
        put16(cd + 12, dts[i]); put16(cd + 14, dds[i]);
        put32(cd + 16, crcs[i]); put32(cd + 20, sizes[i]);
        put32(cd + 24, sizes[i]); put16(cd + 28, nameLen);
        put32(cd + 38, 0x81A40000u); put32(cd + 42, offs[i]);
        if (!ceWriteAll(fd, (const char *)cd, sizeof(cd)) ||
            !ceWriteAll(fd, files[i], nameLen)) { bad = 1; break; }
        cdSize += (unsigned)sizeof(cd) + nameLen;
    }
    if (!bad) {
        unsigned char eocd[22];
        memset(eocd, 0, sizeof(eocd));
        put32(eocd + 0, 0x06054B50);
        put16(eocd + 8, (unsigned)rec); put16(eocd + 10, (unsigned)rec);
        put32(eocd + 12, cdSize); put32(eocd + 16, cdStart);
        if (!ceWriteAll(fd, (const char *)eocd, sizeof(eocd))) bad = 1;
    }
    if (close(fd) != 0) bad = 1;
    if (!bad && rec == 0) bad = 1;
    if (!bad && rename(tmpPath, zipPath) != 0) bad = 1;
    if (bad) {
        unlink(tmpPath);
        snprintf(err, errCap, "整包打包失败,没留坏包");
    }
    free(crcs); free(sizes); free(offs); free(dts); free(dds); free(buf);
    *outCount = rec;
    return !bad;
}
static void *wuiFullExportWorker(void *arg) {
    WuiFullExportJob *j = (WuiFullExportJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    int count = 0;
    char err[200] = "";
    int ok = wuiZipStoreFiles(j->zipPath, j->srcDir, j->files, j->fileN,
                              &count, err, sizeof(err));
    g_wuiFullExportBusy = 0;
    /* block 不能捕获数组:堆拷贝,block 内释放 */
    char *pack = wuiDup(j->pack);
    char *zipPath = wuiDup(j->zipPath);
    char *file = wuiDup(j->file);
    char *errCopy = wuiDup(err);
    int share = j->share;
    for (int i = 0; i < j->fileN; i++) free(j->files[i]);
    free(j->files); free(j);
    dispatch_after(dispatch_time(0, 0), (void *)&_dispatch_main_q, ^{
        if (ok) {
            char msg[320];
            snprintf(msg, sizeof(msg), "整包已导出 %d 张图标", count);
            wuiToast(msg);
            wuiEmitPackExport(pack, 1, count, zipPath, file, "done", "");
            if (share) {
                wuiPrepNativePanel("exportPackFull");
                id_t p = ns(zipPath);
                discSharePaths(&p, 1);
            }
        } else {
            wuiToast(errCopy[0] ? errCopy : "整包导出失败");
            wuiEmitPackExport(pack, 0, 0, "", file, "error",
                              errCopy[0] ? errCopy : "整包导出失败");
        }
        crumbLog("webui exportPackFull pack=%s ok=%d count=%d webui.pack",
                 pack, ok, count);
        free(pack); free(zipPath); free(file); free(errCopy);
    });
    if (pool) v0(pool, "release");
    return NULL;
}
static void wuiExportPackFull(id_t body) {
    const char *pk[3] = { "pack", "name", "packName" };
    const char *sk[1] = { "share" };
    const char *pack = body ? wuiGetStr(body, pk, 3) : NULL;
    char packCopy[160] = "";
    if (pack) snprintf(packCopy, sizeof(packCopy), "%s", pack);
    int share = body ? wuiGetBool(body, sk, 1, 1) : 1;
    int idx = packCopy[0] ? wuiPackIndexByName(packCopy) : -1;
    if (idx < 0) {
        packsScan();
        idx = g_curPack;
        if (idx >= 0 && idx < MAX_PACK)
            snprintf(packCopy, sizeof(packCopy), "%s", g_packName[idx]);
    }
    if (idx < 0 || idx >= MAX_PACK || g_packDisabled[idx] ||
        !g_packPath[idx][0]) {
        wuiToast("还没有可导出的图标包");
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error",
                          "还没有可导出的图标包");
        wuiRefreshPacksStats(1);
        return;
    }
    if (g_wuiFullExportBusy || g_exportBusy) {
        wuiToast("正在导出中,等这次完成再导");
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error", "正在导出中");
        return;
    }
    if (g_importBusy) {
        wuiToast("正在导入图标包,等导入完成再导出");
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error", "正在导入中");
        return;
    }
    /* 原始包(带 ID 原名)优先,整包原样可再导入;无原始包用当前目录 */
    char srcDir[MAX_PATH];
    snprintf(srcDir, sizeof(srcDir), "%s",
             g_packRawPath[idx][0] ? g_packRawPath[idx]
                                   : g_packPath[idx]);
    id_t fm = filesDefaultManager();
    id_t list = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                        ns(srcDir), NULL) : NULL;
    unsigned long sn = list ? countOf(list) : 0;
    char **files = (char **)calloc(sn ? sn : 1, sizeof(char *));
    if (!files) {
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error", "内存不足");
        return;
    }
    int n = 0;
    for (unsigned long k = 0; k < sn && n < 10000; k++) {
        const char *nm = utf8(atIndex(list, k));
        if (!nm || !nm[0] || nm[0] == '.') continue;
        if (!isImgName(nm) && strEqNoCase(nm, "manifest.csv") == 0 &&
            strEqNoCase(nm, "manifest.json") == 0) continue;
        char fp[MAX_PATH + 200];
        snprintf(fp, sizeof(fp), "%s/%s", srcDir, nm);
        if (!fileOk(fp)) continue;
        files[n] = wuiDup(nm);
        if (files[n]) n++;
    }
    for (int i = 1; i < n; i++) {
        char *key = files[i]; int j = i - 1;
        while (j >= 0 && strcmp(files[j], key) > 0) {
            files[j + 1] = files[j]; j--;
        }
        files[j + 1] = key;
    }
    if (n == 0) {
        free(files);
        wuiToast("这个包里没有图标可导出");
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error",
                          "包内没有图标");
        return;
    }
    char safe[140];
    safeFolderName(packCopy, safe, sizeof(safe));
    if (!safe[0]) snprintf(safe, sizeof(safe), "图标包");
    char base[MAX_PATH];
    exportBase(base, sizeof(base));
    mkdir(base, 0755);
    char file[220], zipPath[MAX_PATH];
    snprintf(file, sizeof(file), "%s-整包.zip", safe);
    snprintf(zipPath, sizeof(zipPath), "%s/%s", base, file);
    for (int k = 2; access(zipPath, F_OK) == 0 && k < 200; k++) {
        snprintf(file, sizeof(file), "%s-整包-%d.zip", safe, k);
        snprintf(zipPath, sizeof(zipPath), "%s/%s", base, file);
    }
    if (!g_crcReady) crcInit();   /* 主线程预初始化,worker 只读 CRC 表 */
    WuiFullExportJob *j =
        (WuiFullExportJob *)calloc(1, sizeof(WuiFullExportJob));
    if (!j) {
        for (int i = 0; i < n; i++) free(files[i]);
        free(files);
        wuiEmitPackExport(packCopy, 0, 0, "", "", "error", "内存不足");
        return;
    }
    snprintf(j->pack, sizeof(j->pack), "%s", packCopy);
    snprintf(j->srcDir, sizeof(j->srcDir), "%s", srcDir);
    snprintf(j->zipPath, sizeof(j->zipPath), "%s", zipPath);
    snprintf(j->file, sizeof(j->file), "%s", file);
    j->files = files; j->fileN = n; j->share = share;
    g_wuiFullExportBusy = 1;
    wuiToast("正在打包整包…");
    wuiEmitPackExport(packCopy, 1, n, zipPath, file, "started", "");
    unsigned long th = 0;
    if (pthread_create(&th, NULL, wuiFullExportWorker, j) == 0)
        pthread_detach(th);
    else wuiFullExportWorker(j);   /* 线程起不来主线程同步打完 */
    crumbLog("webui exportPackFull 开始 pack=%s files=%d webui.pack",
             packCopy, n);
}
/* ---------- 进行中下载列表/取消 ---------- */
static void wuiCancelTasksByKey(id_t session, char keys[][64], int nKeys) {
    if (!session || !nKeys ||
        !respondsTo(session, "getAllTasksWithCompletionHandler:"))
        return;
    /* keys 拷贝进堆,block 异步用 */
    char (*copy)[64] = (char (*)[64])calloc((size_t)nKeys, sizeof(char[64]));
    if (!copy) return;
    memcpy(copy, keys, sizeof(char[64]) * (size_t)nKeys);
    void (^done)(id_t) = ^(id_t tasks) {
        for (unsigned long i = 0; tasks && i < countOf(tasks); i++) {
            id_t t = atIndex(tasks, i);
            const char *k = t ? utf8(m0(t, "taskDescription")) : "";
            for (int q = 0; q < nKeys; q++)
                if (k[0] && !strcmp(k, copy[q]) &&
                    respondsTo(t, "cancel"))
                    v0(t, "cancel");
        }
        free(copy);
    };
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
        session, S("getAllTasksWithCompletionHandler:"),
        _Block_copy(done));
}
static void wuiEmitDownloads(void) {
    char *js = NULL; size_t len = 0, cap = 0;
    int ok = wuiBufAdd(&js, &len, &cap,
                       "window.__onNativeDownloads&&"
                       "window.__onNativeDownloads({list:[");
    int emitted = 0;
    /* 附件后台下载(35) */
    attLock(); attLoadLocked();
    AttBgJob attSnap[ATTBG_MAX]; int attN = 0;
    for (int i = 0; i < g_attJobN; i++)
        if (g_attJobs[i].state == 0) attSnap[attN++] = g_attJobs[i];
    attUnlock();
    for (int i = 0; ok && i < attN; i++) {
        char en[1300], ek[500], item[2400];
        wuiJsonEscape(en, sizeof(en), attSnap[i].name);
        wuiJsonEscape(ek, sizeof(ek), attSnap[i].key);
        long long pct = attSnap[i].total > 0
            ? attSnap[i].got * 100 / attSnap[i].total : -1;
        snprintf(item, sizeof(item),
                 "%s{\"id\":\"att:%s\",\"source\":\"attach\","
                 "\"kind\":\"attach\",\"name\":\"%s\",\"got\":%lld,"
                 "\"total\":%lld,\"percent\":%lld,"
                 "\"state\":\"downloading\"}",
                 emitted ? "," : "", ek, en, attSnap[i].got,
                 attSnap[i].total, pct);
        ok = wuiBufAdd(&js, &len, &cap, item);
        if (ok) emitted++;
    }
    /* 每日推荐/网盘后台下载(35e) */
    bgLock(); bgJobsLoadLocked();
    BgJob bgSnap[BGDL_MAX]; int bgN = 0;
    for (int i = 0; i < g_bgJobN; i++)
        if (g_bgJobs[i].state == 0) bgSnap[bgN++] = g_bgJobs[i];
    bgUnlock();
    for (int i = 0; ok && i < bgN; i++) {
        char en[1300], ek[500], item[2400];
        wuiJsonEscape(en, sizeof(en),
                      bgSnap[i].name[0] ? bgSnap[i].name : "后台下载");
        wuiJsonEscape(ek, sizeof(ek), bgSnap[i].key);
        long long tot = bgSnap[i].kind == BGDL_SEG
            ? (bgSnap[i].segEnd - bgSnap[i].segStart + 1)
            : bgSnap[i].total;
        long long pct = tot > 0 ? bgSnap[i].got * 100 / tot : -1;
        const char *kind = bgSnap[i].kind == BGDL_DP ? "dailyPack"
                         : bgSnap[i].kind == BGDL_SEG ? "panSeg" : "pan";
        snprintf(item, sizeof(item),
                 "%s{\"id\":\"bg:%s\",\"source\":\"bg\","
                 "\"kind\":\"%s\",\"name\":\"%s\",\"got\":%lld,"
                 "\"total\":%lld,\"percent\":%lld,"
                 "\"state\":\"downloading\"}",
                 emitted ? "," : "", ek, kind, en, bgSnap[i].got,
                 tot, pct);
        ok = wuiBufAdd(&js, &len, &cap, item);
        if (ok) emitted++;
    }
    if (ok) {
        char tail[160];
        snprintf(tail, sizeof(tail), "],total:%d});", attN + bgN);
        ok = wuiBufAdd(&js, &len, &cap, tail);
    }
    if (ok && js) wuiEval(js);
    else wuiEval("window.__onNativeDownloads&&"
                 "window.__onNativeDownloads({list:[],total:0});");
    free(js);
    crumbLog("webui downloadList att=%d bg=%d webui.dl", attN, bgN);
}
static void wuiDownloadList(void) { wuiEmitDownloads(); }
static void wuiEmitDownloadCancel(const char *idStr, int ok,
                                  const char *err) {
    char ei[700], ee[700], js[1800];
    wuiJsonEscape(ei, sizeof(ei), idStr ? idStr : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    snprintf(js, sizeof(js),
             "window.__onNativeDownloadCancel&&"
             "window.__onNativeDownloadCancel({ok:%s,id:\"%s\","
             "error:\"%s\"});",
             ok ? "true" : "false", ei, ee);
    wuiEval(js);
}
static void wuiDownloadCancel(id_t body) {
    const char *ik[2] = { "id", "key" };
    const char *idStr = body ? wuiGetStr(body, ik, 2) : NULL;
    char idCopy[160] = "";
    if (idStr) snprintf(idCopy, sizeof(idCopy), "%s", idStr);
    if (!idCopy[0]) {
        wuiEmitDownloadCancel(idCopy, 0, "缺少下载 id");
        return;
    }
    if (!strncmp(idCopy, "att:", 4)) {
        const char *key = idCopy + 4;
        attLock(); attLoadLocked();
        AttBgJob *j = attFindLocked(key);
        if (!j || j->state != 0) {
            attUnlock();
            wuiEmitDownloadCancel(idCopy, 0, "这个下载已不在进行中");
            wuiDownloadList();
            return;
        }
        AttBgJob snap = *j;
        attRemoveLocked(key);   /* 先删 job,防对账/取消回调复活重下 */
        attUnlock();
        char keys[1][64];
        snprintf(keys[0], sizeof(keys[0]), "%s", key);
        wuiCancelTasksByKey(g_attSession, keys, 1);
        if (snap.gen == g_dbDlGen && g_dbDlActive)
            dbDlCancel();       /* 当前胶囊同步收尾+记录已取消 */
        else
            dlRecOnCancel(snap.name);
        wuiToast("已取消下载");
        wuiEmitDownloadCancel(idCopy, 1, "");
        wuiDownloadList();
        crumbLog("webui downloadCancel att key=%s webui.dl", key);
        return;
    }
    if (!strncmp(idCopy, "bg:", 3)) {
        const char *key = idCopy + 3;
        bgLock(); bgJobsLoadLocked();
        BgJob *j = bgFindLocked(key);
        if (!j || j->state != 0) {
            bgUnlock();
            wuiEmitDownloadCancel(idCopy, 0, "这个下载已不在进行中");
            wuiDownloadList();
            return;
        }
        BgJob snap = *j;
        char keys[BGDL_MAX][64]; int nKeys = 0;
        /* 分片下载:同 dest 全部分片一并取消,不留半截续下 */
        for (int i = 0; i < g_bgJobN; i++) {
            BgJob *o = &g_bgJobs[i];
            if (o->state != 0) continue;
            int same = !strcmp(o->key, key) ||
                (snap.kind == BGDL_SEG && o->kind == BGDL_SEG &&
                 !strcmp(o->dest, snap.dest));
            if (same && nKeys < BGDL_MAX)
                snprintf(keys[nKeys++], sizeof(keys[0]), "%s", o->key);
        }
        for (int i = 0; i < nKeys; i++) bgRemoveLocked(keys[i]);
        bgUnlock();
        wuiCancelTasksByKey(g_bgSession, keys, nKeys);
        dlRecOnCancel(snap.name[0] ? snap.name : "后台下载");
        wuiToast("已取消下载");
        wuiEmitDownloadCancel(idCopy, 1, "");
        wuiDownloadList();
        crumbLog("webui downloadCancel bg key=%s segs=%d webui.dl",
                 key, nKeys);
        return;
    }
    wuiEmitDownloadCancel(idCopy, 0, "下载 id 不对");
}
/* ---------- 清除全部历史(真 delete-all)/重置全部 ---------- */
static void wuiChatDeleteAll(id_t body) {
    int valid = 0;
    int idx = wuiAiValue(body, &valid);
    if (!valid) { wuiToast("AI 参数不对"); return; }
    id_t vc = wuiChatEnsureAI(idx);   /* 切到该 AI,delete-all 按当前 AI 走 */
    if (!vc) {
        wuiEval("window.__onNativeChatDeleteAll&&"
                "window.__onNativeChatDeleteAll({ok:false,"
                "stage:\"error\",error:\"聊天页没就绪\"});");
        return;
    }
    wuiChatClearPoll(idx);
    const char *gk[1] = { "gen" };
    int gen = body ? wuiGetInt(body, gk, 1, 0, NULL) : 0;
    /* 先登记终态账本再下发:终态经 daHostClearAllProgress 钩子回
       __onNativeChatDeleteAll stage done/partial,不只报 started */
    g_wuiDelAllPend[idx].used = 1;
    g_wuiDelAllPend[idx].gen = gen;
    g_wuiDelAllPend[idx].at = caNow();
    daDelAllStart346();   /* 真通道:墓碑+hostDeleteAllConversations 串行删 */
    char js[256];
    snprintf(js, sizeof(js),
             "window.__onNativeChatDeleteAll&&"
             "window.__onNativeChatDeleteAll({ai:%d,ok:true,"
             "stage:\"started\",gen:%d});", idx, gen);
    wuiEval(js);
    wuiToast("正在清除全部历史…");
    wuiChatHistoryLater(idx, 1.2);
    wuiChatHistoryLater(idx, 4.0);
    crumbLog("webui chatDeleteAll ai=%s 已下发真delete-all webui.chat",
             daKeyOf(idx));
}
static void wuiEmitResetAll(const char *stage, int ok, const char *err) {
    char es[64], ee[700], js[1100];
    wuiJsonEscape(es, sizeof(es), stage ? stage : "");
    wuiJsonEscape(ee, sizeof(ee), err ? err : "");
    snprintf(js, sizeof(js),
             "window.__onNativeResetAll&&window.__onNativeResetAll("
             "{stage:\"%s\",ok:%s,error:\"%s\"});",
             es, ok ? "true" : "false", ee);
    wuiEval(js);
}
static void wuiResetAllExecute(void) {
    /* 确认后才执行:先清 ID 库+未确认+保存清单(onClearDb 内
       备份成功才清,失败原样保留),成功后才恢复主题。 */
    wuiPrepNativePanel("resetAll");
    onClearDb(NULL, NULL, NULL);
    if (g_clearDbBackedUp == 0) {
        wuiEmitResetAll("done", 0,
                        "备份没写成功,已取消重置,数据原样保留");
        wuiEmitPendingAndStats();
        crumbLog("webui resetAll 备份失败取消,主题未动 webui.reset");
        return;
    }
    id_t d = m0(K("NSMutableDictionary"), "dictionary");
    m2(d, "setObject:forKey:",
       mLong(K("NSNumber"), "numberWithInt:", 9), ns("color"));
    m2(d, "setObject:forKey:", ns("system"), ns("mode"));
    wuiTheme(d);   /* 白色+跟随系统,回调 __onNativeTheme */
    wuiEmitResetAll("done", 1, "");
    wuiEmitPendingAndStats();
    wuiToast("已重置全部");
    crumbLog("webui resetAll 已执行 webui.reset");
}
static void wuiOnResetTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long t = (sender && respondsTo(sender, "tag"))
             ? (long)m0(sender, "tag") : -1;
    mineCloseModal();
    if (t == 1) wuiResetAllExecute();
    else {
        wuiEmitResetAll("cancelled", 0, "");
        crumbLog("webui resetAll 原生确认取消,未删数据 webui.reset");
    }
}
static void wuiResetAll(id_t body) {
    const char *ck[1] = { "confirmed" };
    if (body && wuiGetBool(body, ck, 1, 0)) {
        wuiResetAllExecute();   /* 网页已二次确认,直接执行 */
        return;
    }
    /* 未确认:只弹原生确认面板,确认前不删任何数据 */
    wuiPrepNativePanel("resetAll");
    id_t card = mineOpenModal("重置全部？", 330);
    if (!card) {
        wuiEmitResetAll("error", 0, "确认面板打不开,没有重置");
        return;
    }
    double cw = g_mineCardW, ch = g_mineCardH;
    newLabel(card, 22, 60, cw - 44, 84,
             "将清空全部已入库 ID、未确认结果和保存清单"
             "(清空前自动备份),并把主题恢复为默认"
             "(白色 · 跟随系统)。图标包文件与 AI 登录态"
             "不在此范围内。",
             13.5, 0.06, ceMuted());
    double bw = (cw - 28 - 12) / 2.0;
    id_t del = btnDanger("确认重置", RECT(14, ch - 54, bw, 44), 15);
    mLong(del, "setTag:", 1);
    if (g_wuiBridge)
        vTarget(del, "addTarget:action:forControlEvents:",
                g_wuiBridge, S("wuiResetTap:"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", del);
    id_t cancel = btnSecondary("取消",
                               RECT(14 + bw + 12, ch - 54, bw, 44), 15);
    mLong(cancel, "setTag:", 0);
    if (g_wuiBridge)
        vTarget(cancel, "addTarget:action:forControlEvents:",
                g_wuiBridge, S("wuiResetTap:"), BTN_EVENT_TOUCH_UP);
    v1(card, "addSubview:", cancel);
    minePresentModal();
    wuiEmitResetAll("confirmRequired", 0, "");
    crumbLog("webui resetAll 已弹原生确认,未删数据 webui.reset");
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
    else if (!strcmp(action, "pendingList")) wuiEmitPendingListBody(body);
    else if (!strcmp(action, "pendingCommit")) wuiPendingCommit(body);
    else if (!strcmp(action, "pendingDelete")) wuiPendingDelete(body);
    else if (!strcmp(action, "clearPending")) wuiClearPending();
    else if (!strcmp(action, "packPreview") ||
             !strcmp(action, "packIcons")) wuiPackPreview(body);
    else if (!strcmp(action, "dbList") ||
             !strcmp(action, "storedList")) wuiDbList(body);
    else if (!strcmp(action, "dbDelete") ||
             !strcmp(action, "storedDelete")) wuiDbDelete(body);
    else if (!strcmp(action, "packDelete")) wuiPackDelete(body);
    else if (!strcmp(action, "packRename")) wuiPackRename(body);
    else if (!strcmp(action, "packRestore")) wuiPackRestore(body);
    else if (!strcmp(action, "packScope")) wuiPackScope(body);
    else if (!strcmp(action, "unbindIcon")) wuiUnbindIcon(body);
    else if (!strcmp(action, "unbindBatch")) wuiUnbindBatch(body);
    else if (!strcmp(action, "exportPackFull"))
        wuiExportPackFull(body);
    else if (!strcmp(action, "downloadList")) wuiDownloadList();
    else if (!strcmp(action, "downloadCancel"))
        wuiDownloadCancel(body);
    else if (!strcmp(action, "chatDeleteAll"))
        wuiChatDeleteAll(body);
    else if (!strcmp(action, "resetAll")) wuiResetAll(body);
    else if (!strcmp(action, "bindIcon")) wuiBindIcon(body);
    else if (!strcmp(action, "packSetCurrent"))
        wuiPackSetCurrent(body, NULL);
    else if (!strcmp(action, "chatAttach")) wuiChatAttach(body);
    else if (!strcmp(action, "chatMediaList")) wuiMediaList(body);
    else if (!strcmp(action, "chatMediaAdd")) wuiMediaAdd(body);
    else if (!strcmp(action, "trayAddText")) wuiTrayAddText(body);
    else if (!strcmp(action, "sendIdLibNative")) {
        const char *kk[1] = { "kind" };
        const char *kind = wuiGetStr(body, kk, 1);
        if (kind && !strcmp(kind, "pend")) {
            pendRestoreOnce();
            if (g_pendN <= 0) wuiToast("未确认 ID 是空的");
            else {
                size_t cap = 1024 + (size_t)g_pendN * 420;
                char *buf = (char *)malloc(cap); size_t len = 0; int wrote = 0;
                if (buf) {
                    int sn = snprintf(buf, cap, "%s", CE_UTF8_BOM);
                    len = sn > 0 ? (size_t)sn : 0;
                    for (int i = 0; i < g_pendN; i++) {
                        if (!g_pendBid[i][0]) continue;
                        int dup = 0;
                        for (int j = 0; j < i; j++)
                            if (strEqNoCase(g_pendBid[j], g_pendBid[i])) { dup = 1; break; }
                        if (dup) continue;
                        sn = snprintf(buf + len, cap - len, "%s\t%s\n",
                                      pendDisplayName(i), g_pendBid[i]);
                        if (sn < 0 || (size_t)sn >= cap - len) break;
                        len += (size_t)sn; wrote++;
                    }
                    char stamp[24]; dbTimeStamp(stamp, sizeof(stamp));
                    char name[160], path[MAX_PATH];
                    snprintf(name, sizeof(name),
                             "iconpack-id-list-pending-%d-%s.txt", wrote, stamp);
                    if (wrote > 0 && daWriteIdListFile(name, buf, (long)len,
                                                       wrote, path, sizeof(path))) {
                        daTrayReplaceIdList(path, name, wrote);
                        char prompt[1400];
                        dbDefaultIdPrompt(prompt, sizeof(prompt), wrote);
                        dbInputSetText(prompt, 1);
                        dbTrayRefresh(); dbQuickRefresh(); wuiEmitTray();
                        wuiToast("未确认 ID 已进附件托盘");
                    } else wuiToast("未确认清单没生成成，再点一次");
                    free(buf);
                }
            }
        } else dbSendIdFlow();
        wuiInjectStats();
    }
    else if (!strcmp(action, "trayRemove")) {
        const char *ik[1] = { "index" };
        int ti = wuiGetInt(body, ik, 1, -1, NULL);
        if (ti >= 0 && ti < g_dbTrayN) {
            char delPath[MAX_PATH];
            snprintf(delPath, sizeof(delPath), "%s", g_dbTrayItems[ti].path);
            memmove(&g_dbTrayItems[ti], &g_dbTrayItems[ti + 1],
                    sizeof(DbTrayItem) * (g_dbTrayN - ti - 1));
            g_dbTrayN--;
            wuiTrayPurgeFile(delPath);
            dbTrayRefresh(); dbSendBtnRefresh();
        }
        wuiEmitTray();
        crumbLog("webui trayRemove idx=%d n=%d webui.chat", ti, g_dbTrayN);
    }
    else if (!strcmp(action, "trayClear")) {
        for (int i = 0; i < g_dbTrayN && i < DB_TRAY_MAX; i++)
            wuiTrayPurgeFile(g_dbTrayItems[i].path);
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
    else if (!strcmp(action, "music") ||
             !strcmp(action, "localMusic")) wuiMusic(body);
    else if (!strcmp(action, "musicImport") ||
             !strcmp(action, "localMusicImport")) wuiMusicImport();
    else if (!strcmp(action, "musicWeb")) wuiMusicWeb(body);
    else if (!strcmp(action, "musicWebRestore")) wuiMusicWebRestore();
    else if (!strcmp(action, "douyinOpen")) wuiDouyin(body);
    else if (!strcmp(action, "douyinClose")) wuiDouyinClose();
    else if (!strcmp(action, "douyinSwitchAI")) wuiDouyinSwitchAI();
    else if (!strcmp(action, "codaToggle")) wuiCodaControl("toggle");
    else if (!strcmp(action, "codaNext")) wuiCodaControl("next");
    else if (!strcmp(action, "codaPrev")) wuiCodaControl("prev");
    else if (!strcmp(action, "codaSearch")) wuiCodaSearch(body);
    else if (!strcmp(action, "codaPlaySearch")) wuiCodaPlaySearch(body);
    else if (!strcmp(action, "codaOpen")) {
        /* build415 Coda 播放器:云编译版含 Swift 桥 IDMusicBridge;本地包无此类时静默 */
        id_t codaBridge = K("IDMusicBridge");
        if (codaBridge && ceSafeSel(codaBridge, "presentWithX:y:w:h:")) {
            id_t xv=m1(body,"objectForKey:",ns("x")),yv=m1(body,"objectForKey:",ns("y")),
                 wv=m1(body,"objectForKey:",ns("w")),hv=m1(body,"objectForKey:",ns("h"));
            double px=xv?mDouble(xv,"doubleValue"):0,py=yv?mDouble(yv,"doubleValue"):0,
                   pw=wv?mDouble(wv,"doubleValue"):0,ph=hv?mDouble(hv,"doubleValue"):0;
            ((void (*)(id_t,SEL_T,double,double,double,double))objc_msgSend)
                (codaBridge,S("presentWithX:y:w:h:"),px,py,pw,ph);
        } else if (codaBridge && ceSafeSel(codaBridge, "present"))
            v0(codaBridge, "present");
        else {
            /* 桥缺失不静默:明示播放器未就绪 */
            wuiToast("播放器未就绪，稍后再试");
            crumbLog("webui codaOpen 桥缺失 webui.music");
        }
        crumbLog("webui codaOpen webui.music");
    }
    else if (!strcmp(action, "codaOpenCancel")) {
        /* 切界面取消播放器待呈现重试,防在新界面突然弹播放器 */
        id_t codaBridge = K("IDMusicBridge");
        if (codaBridge && ceSafeSel(codaBridge, "cancelPendingPresent"))
            v0(codaBridge, "cancelPendingPresent");
    }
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
    else if (!strcmp(action, "glassPersist443")) {
        /* 液态玻璃开关落盘 ce.theme.glass(播放器侧读此键):
           写后回读真值确认,网页开关失败可回滚 */
        const char *ok443[3] = { "on", "enabled", "value" };
        int want = wuiGetBool(body, ok443, 3, -1);
        id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
        int cur = -1;
        if (ud && want >= 0 && respondsTo(ud, "setBool:forKey:"))
            ((void (*)(id_t, SEL_T, int, id_t))objc_msgSend)(
                ud, S("setBool:forKey:"), want ? 1 : 0,
                ns("ce.theme.glass"));
        if (ud) {
            id_t v = m1(ud, "objectForKey:", ns("ce.theme.glass"));
            if (v) cur = mBool0(v, "boolValue") ? 1 : 0;
        }
        int okv = want >= 0 && cur == want;
        char js443[220];
        snprintf(js443, sizeof(js443),
                 "window.__onNativeGlassPersist443&&"
                 "window.__onNativeGlassPersist443({ok:%s,on:%s});",
                 okv ? "true" : "false",
                 cur == 1 ? "true" : "false");
        wuiEval(js443);
        crumbLog("webui glassPersist443 want=%d cur=%d ok=%d webui.theme",
                 want, cur, okv);
    }
    else if (!strcmp(action, "chatSound")) {
        const char *ok[2] = { "on", "enabled" };
        int want = wuiGetBool(body, ok, 2, 1);
        dbChatSoundSetEnabled435(want);
        /* 回读落盘真值回终态,网页开关失败可回滚 */
        id_t ud = m0(K("NSUserDefaults"), "standardUserDefaults");
        id_t v = ud ? m1(ud, "objectForKey:", ns("ceChatSound435")) : NULL;
        int cur = v ? (mBool0(v, "boolValue") ? 1 : 0) : 1;
        char js[220];
        snprintf(js, sizeof(js),
                 "window.__onNativeChatSound&&window.__onNativeChatSound("
                 "{ok:%s,on:%s});",
                 cur == want ? "true" : "false",
                 cur ? "true" : "false");
        wuiEval(js);
    }
    else if (!strcmp(action, "wallpaperSave") ||
             !strcmp(action, "wallpaperGet") ||
             !strcmp(action, "wallpaperClear"))
        wuiWallpaperAction(action, body);
    else if (!strcmp(action, "avatarPick") ||
             !strcmp(action, "avatarGet") ||
             !strcmp(action, "avatarClear")) wuiAvatarAction(action);
    else if (!strcmp(action, "getPacks")) wuiRefreshPacksStats(1);
    else if (!strcmp(action, "getPacksForce")) {
        /* packs 探针:页面 __PACKS__ 缺失(新上下文)无条件真注入 */
        wuiInjectPacks(2); wuiInjectStats();
        wuiEval("window.__onNativeData&&window.__onNativeData();");
    }
    else if (!strcmp(action, "seedForce")) wuiInjectSeedForce();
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
        /* 页面日志 8 槽表去重(A/B 交替也压得住):5s 内同文只
           计数,过期再来时日志带合并次数;首条照常进环 */
        static struct {
            char text[256]; int dup, used; double at;
        } pageLogTab[8];
        char mm[256];
        snprintf(mm, sizeof(mm), "%s", m ? m : "-");
        double nowLog = caNow();
        int slot = -1, empty = -1, oldest = 0;
        for (int i = 0; i < 8; i++) {
            if (pageLogTab[i].used &&
                !strcmp(mm, pageLogTab[i].text)) { slot = i; break; }
            if (!pageLogTab[i].used && empty < 0) empty = i;
            if (pageLogTab[i].at < pageLogTab[oldest].at) oldest = i;
        }
        if (slot < 0) slot = empty >= 0 ? empty : oldest;
        if (pageLogTab[slot].used &&
            !strcmp(mm, pageLogTab[slot].text) &&
            nowLog - pageLogTab[slot].at < 5.0) {
            pageLogTab[slot].dup++;
            pageLogTab[slot].at = nowLog;
        } else {
            int dup = (pageLogTab[slot].used &&
                       !strcmp(mm, pageLogTab[slot].text))
                      ? pageLogTab[slot].dup : 0;
            pageLogTab[slot].used = 1;
            pageLogTab[slot].dup = 0;
            pageLogTab[slot].at = nowLog;
            snprintf(pageLogTab[slot].text,
                     sizeof(pageLogTab[slot].text), "%s", mm);
            if (dup)
                crumbLog("webui page log: %s (同文重复 x%d 已合并)",
                         mm, dup);
            else
                crumbLog("webui page log: %s", mm);
        }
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
        /* 高频幂等动作(glassTint 滑杆/museAvatar 逐帧上报/
           getStats/getData/ready 切页/iconArt 批量)逐条进 1024
           环日志会冲掉真错误:只压日志采样(首条+每50条/60s
           汇总 suppressed),动作本身照常全量执行 */
        static const char *hiFreq[6] = { "glassTint", "museAvatar",
            "getStats", "getData", "ready", "iconArt" };
        static int hiSeen[6], hiSupp[6]; static double hiAt[6];
        int hi = -1;
        for (int i = 0; i < 6; i++)
            if (!strcmp(action, hiFreq[i])) { hi = i; break; }
        if (hi < 0) {
            /* 非高频动作 16 槽表按 action 去重(A/B 交替也压):
               2s 内同 action 只计数,过期下一次带 xN 汇总;
               只压日志,动作照常全量执行 */
            static struct {
                char name[64]; int dup, used; double at;
            } bridgeLogTab[16];
            double nowA = caNow();
            int slot = -1, empty = -1, oldest = 0;
            for (int i = 0; i < 16; i++) {
                if (bridgeLogTab[i].used &&
                    !strcmp(action, bridgeLogTab[i].name)) {
                    slot = i; break;
                }
                if (!bridgeLogTab[i].used && empty < 0) empty = i;
                if (bridgeLogTab[i].at < bridgeLogTab[oldest].at)
                    oldest = i;
            }
            if (slot >= 0 && nowA - bridgeLogTab[slot].at < 2.0) {
                bridgeLogTab[slot].dup++;
                bridgeLogTab[slot].at = nowA;
            } else {
                int dup = slot >= 0 ? bridgeLogTab[slot].dup : 0;
                if (slot < 0) slot = empty >= 0 ? empty : oldest;
                bridgeLogTab[slot].used = 1;
                bridgeLogTab[slot].dup = 0;
                bridgeLogTab[slot].at = nowA;
                snprintf(bridgeLogTab[slot].name,
                         sizeof(bridgeLogTab[slot].name), "%s", action);
                if (dup)
                    crumbLog("桥接动作 action=%s x%d(含本次,重复已合并) webui.bridge",
                             action, dup + 1);
                else
                    crumbLog("桥接动作 action=%s webui.bridge", action);
            }
        } else {
            double nowB = caNow();
            if (!hiSeen[hi]) {
                hiSeen[hi] = 1; hiAt[hi] = nowB;
                crumbLog("桥接动作 action=%s webui.bridge", action);
            } else if (++hiSupp[hi] >= 50 || nowB - hiAt[hi] >= 60.0) {
                crumbLog("桥接动作 action=%s x%d(采样合并) webui.bridge",
                         action, hiSupp[hi] + 1);
                hiSupp[hi] = 0; hiAt[hi] = nowB;
            }
        }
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
    (void)self; (void)cmd;
    int allow = 0;
    id_t req = act && respondsTo(act, "request") ? m0(act, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *scheme = url && respondsTo(url, "scheme")
                       ? utf8(m0(url, "scheme")) : "";
    const char *host = url && respondsTo(url, "host")
                       ? utf8(m0(url, "host")) : "";
    if (web == g_wuiWeb) {
        /* 主界面:主框架只放行本地页;子框架是媒体预览 iframe
           (文件/链接/idmedia 本地附件),放行 http/https/idmedia
           在界面内展开。旧版一律拦 https/idmedia,预览恒空白。
           主框架外跳/App scheme 仍拦,不跳 Safari/其它 App。 */
        id_t tgt = act && respondsTo(act, "targetFrame")
                 ? m0(act, "targetFrame") : NULL;
        int mainFr = !tgt || (respondsTo(tgt, "isMainFrame") &&
                              mBool0(tgt, "isMainFrame"));
        if (scheme && (!strcmp(scheme, "file") || !strcmp(scheme, "about") ||
                       !strcmp(scheme, "blob") || !strcmp(scheme, "data")))
            allow = 1;
        else if (!mainFr && scheme &&
                 (!strcmp(scheme, "http") || !strcmp(scheme, "https") ||
                  !strcmp(scheme, "idmedia")))
            allow = 1;
        else {
            crumbLog("webui 拦截外跳 scheme=%s main=%d webui.navblock",
                     scheme ? scheme : "-", mainFr);
            if (mainFr && scheme && strcmp(scheme, "about"))
                wuiToast("已拦截外部跳转，在界面内预览");
        }
    } else if (web == g_wuiDyWeb || web == g_wuiMusicWeb) {
        int httpOk = scheme && (!strcmp(scheme, "http") ||
                                !strcmp(scheme, "https"));
        id_t target = act && respondsTo(act, "targetFrame")
                      ? m0(act, "targetFrame") : NULL;
        int mainFrame = !target ||
            (respondsTo(target, "isMainFrame") &&
             mBool0(target, "isMainFrame"));
        if (!httpOk) {
            if (scheme && (!strcmp(scheme, "about") ||
                           !strcmp(scheme, "blob") ||
                           !strcmp(scheme, "data")))
                allow = 1;
            else {
                /* App 跳转 scheme(snssdk1128:// 等)不带出 App */
                wuiToast("已拦截外部跳转,不跳出应用");
                crumbLog("webui 套壳拦截 scheme=%s host=%s webui.navblock",
                         scheme ? scheme : "-", host ? host : "-");
            }
        } else if (wuiWebIsDouyinShell(web) && mainFrame &&
                   !wuiDouyinHostAllowed(host)) {
            wuiToast("已拦截外部链接,不跳出抖音");
            crumbLog("webui douyin 拦截外链 host=%s webui.douyin",
                     host ? host : "-");
        } else {
            allow = 1;   /* 抖音/登录域名、子框架、其他音乐官方页 */
        }
    } else {
        allow = 1;
    }
    if (handler) ((void (^)(long))handler)(allow ? 1L : 0L);
}
static id_t wuiOnCreateWebView(id_t self, SEL_T cmd, id_t web, id_t cfg,
                               id_t act, id_t feats) {
    (void)self; (void)cmd; (void)cfg; (void)feats;
    id_t req = act && respondsTo(act, "request") ? m0(act, "request") : NULL;
    id_t url = req && respondsTo(req, "URL") ? m0(req, "URL") : NULL;
    const char *u = url ? utf8(m0(url, "absoluteString")) : NULL;
    if (web == g_wuiWeb && u &&
        (!strncmp(u, "http://", 7) || !strncmp(u, "https://", 8) ||
         !strncmp(u, "idmedia://", 10))) {
        size_t cap = strlen(u) * 6 + 220;
        char *js = (char *)malloc(cap);
        if (js) {
            size_t o = (size_t)snprintf(js, cap,
                "(function(){var f=document.querySelector("
                "'#mediaView iframe');if(f){f.src=\"");
            o += wuiJsonEscape(js + o, cap - o, u);
            snprintf(js + o, cap - o,
                     "\";return 1;}return 0;})();");
            wuiEval(js);
            free(js);
        }
        crumbLog("webui 新窗口链接载入预览 iframe webui.navblock");
    } else if (web == g_wuiWeb) {
        wuiToast("已拦截外部跳转，在界面内预览");
        crumbLog("webui 拦截新窗口 scheme 外跳 webui.navblock");
    }
    return NULL;   /* 不建新窗,系统不接管去 Safari */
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
    /* DidHide 兜底:第三方键盘/焦点被原生层抢走时 WillHide 可能不来,
       kb-open 卡住底下露白块;DidHide 帧在屏外,kb 换算为 0 恢复 */
    const char *names[3] = {"UIKeyboardWillChangeFrameNotification",
                            "UIKeyboardWillHideNotification",
                            "UIKeyboardDidHideNotification"};
    for (int i = 0; i < 3; i++)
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
        class_addMethod(cls, S("webView:createWebViewWithConfiguration:"
                               "forNavigationAction:windowFeatures:"),
                        (void *)wuiOnCreateWebView, "@48@0:8@16@24@32@40");
        class_addMethod(cls, S("wuiTick:"), (void *)wuiOnTick, "v24@0:8@16");
        class_addMethod(cls, S("wuiKeyboard:"), (void *)wuiOnKeyboard, "v24@0:8@16");
        class_addMethod(cls, S("wuiRetryLoad:"), (void *)wuiOnRetryLoad, "v24@0:8@16");
        class_addMethod(cls, S("wuiReinject:"), (void *)wuiOnReinject, "v24@0:8@16");
        class_addMethod(cls, S("wuiRefreshPacks:"), (void *)wuiOnRefreshPacks, "v24@0:8@16");
        class_addMethod(cls, S("wuiChatHistoryLater:"), (void *)wuiOnChatHistoryLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiChatMessagesLater:"), (void *)wuiOnChatMessagesLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiPendRefreshLater:"), (void *)wuiOnPendRefreshLater, "v24@0:8@16");
        class_addMethod(cls, S("wuiResetTap:"), (void *)wuiOnResetTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiLoginCloseTap:"), (void *)wuiOnLoginCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiScanCloseTap:"), (void *)wuiOnScanCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebCloseTap:"), (void *)wuiOnMusicWebCloseTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebBackTap:"), (void *)wuiOnMusicWebBackTap, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebPressDown:"), (void *)wuiOnMusicWebPressDown, "v24@0:8@16");
        class_addMethod(cls, S("wuiMusicWebPressUp:"), (void *)wuiOnMusicWebPressUp, "v24@0:8@16");
        class_addMethod(cls, S("documentPicker:didPickDocumentsAtURLs:"),
                        (void *)wuiOnMusicPick, "v32@0:8@16@24");
        class_addMethod(cls, S("documentPickerWasCancelled:"),
                        (void *)wuiOnDocPickerCancel, "v24@0:8@16");
        class_addMethod(cls, S("webView:runJavaScriptAlertPanelWithMessage:initiatedByFrame:completionHandler:"),
                        (void *)wuiOnJSAlert, "v48@0:8@16@24@32@40");
        class_addMethod(cls, S("webView:runJavaScriptConfirmPanelWithMessage:initiatedByFrame:completionHandler:"),
                        (void *)wuiOnJSConfirm, "v48@0:8@16@24@32@40");
        class_addMethod(cls, S("webView:runJavaScriptTextInputPanelWithPrompt:defaultText:initiatedByFrame:completionHandler:"),
                        (void *)wuiOnJSPrompt, "v56@0:8@16@24@32@40@48");
        class_addMethod(cls, S("webView:runOpenPanelWithParameters:initiatedByFrame:completionHandler:"),
                        (void *)wuiOnOpenPanel, "v48@0:8@16@24@32@40");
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
    if (respondsTo(web, "setUIDelegate:"))
        v1(web, "setUIDelegate:", g_wuiBridge);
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
    if (!g_ceInBackground) {
        wuiMuseAvatarHeal(); /* build422 实时头像alpha/父视图被旧逻辑写坏时复位;真后台不做 UI 自愈/poster 读盘 */
        if (g_wuiPacksDirtyBg && g_wuiLoaded && !g_wuiErrPage) {
            g_wuiPacksDirtyBg = 0;
            wuiRefreshPacksStats(1);   /* 后台延后的包刷新回前台补一次 */
        }
        if (g_wuiGlassDirtyBg && g_wuiLoaded && !g_wuiErrPage) {
            g_wuiGlassDirtyBg = 0;
            wuiEmitGlassTint();   /* 后台延后的玻璃强度回前台补发 */
        }
    }
    wuiChatPollTick();   /* Chat 后台回复轮询(0.4s) */
    wuiChatDeleteTimeoutTick();   /* 删除终态超时兜底 */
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
        wuiTrayRestore443(); /* 重启恢复托盘后再比签名注入网页 */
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
            if (g_wuiLoaded && !g_wuiErrPage) {
                /* 确认弹窗关闭=终态:按未确认真数差报删了几条,
                   取消则 deleted=0/ok=false,不假报已删除 */
                pendLoad();
                int nowN = g_pendN < 0 ? 0 : g_pendN;
                int deleted = g_wuiPendDelBefore - nowN;
                if (deleted < 0) deleted = 0;
                char js[340];
                snprintf(js, sizeof(js),
                         "window.__onNativePendingDelete&&"
                         "window.__onNativePendingDelete("
                         "{stage:\"%s\",ok:%s,partial:%s,matched:%d,"
                         "deleted:%d,pendN:%d});",
                         deleted > 0 ? "done" : "cancelled",
                         deleted > 0 ? "true" : "false",
                         (deleted > 0 &&
                          deleted < g_wuiPendDelMatched)
                             ? "true" : "false",
                         g_wuiPendDelMatched, deleted, nowN);
                wuiEval(js);
                wuiEmitPendingAndStats();
            }
        }
    }
    wuiPinWebScroll(); /* build411 */
    /* build422 生成期 150ms 合并推送,空闲回 0.4s 省电 */
    wuiScheduleTick(wuiChatAnyOn() ? 0.15 : 0.4);
}
static void wuiStart(void) {
    if (g_wuiTickOn || g_wuiDead) return;
    if (!wuiBridgeEnsure()) return;
    {   /* 软件源/证书已删:清旧证书/签名缓存/钥匙串密码(幂等) */
        id_t cls = wuiAvatarBridgeCls("purgeLegacySignData");
        if (cls) v0(cls, "purgeLegacySignData");
    }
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
