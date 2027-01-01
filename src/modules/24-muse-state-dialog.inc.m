/* ==================== 移植B:24 以 3.0 接线为底 ====================
   禁区恢复 sixai:头像 WKWebView 全局/衔接尖/单行输入几何;其余消息/
   网页层/下载接线照 3.0(36b 新核心,六家隔离)。原 3.0 说明:
   旧 AI 功能代码（刮取/注入/容器/同步/cookie/头像Web/代理蒙版）全部删除，
   功能由 src/dualchat 新核心（DualAIChat 1.1.13）提供。宿主只保留 UI 与
   控件：通用功能（右卡）、快捷栏、控制面板菜单（+面板）、头像+状态气泡、
   最右侧通用工具页、左上角 AI 切换、输入框（含语音/草稿/开关胶囊）。
   液态玻璃与动画沿用现有体系（applyGlassUnified/真 UIGlassEffect/问问
   Muse 白玻璃口径、CE_ANIM_* 令牌），不换风格不砍动画。
   本模块保留段：小工具/通用弹窗/连体控件/工具表/快捷栏/+面板/下载小字。
   钩子同名接管（museEnsure/dbShowWeb/dbRestoreOnLeave/OnEnter/
   dbChatStatusRefresh/aiCurIdx/aiUnreadTopSync/aiWebClosePanel 等）
   实现在 36b-chat-core.inc.m，调用点尽量不动。 */
extern void *_Block_copy(const void *block);
extern void _Block_release(const void *block);
extern unsigned long strtoul(const char *, char **, int);
extern double atof(const char *);

/* ---------- 附件托盘（新实现：只存本地文件清单，发送交新核心） ---------- */
#define DB_TRAY_MAX 10
#define DB_TRAY_TAG0 10600   /* 托盘删除钮 tag 段(原值) */
#define DB_ATT_MAX 24
/* build431 isIdList431:网页 trayAddText kind=idlib/isIdList=1 才置位;
   普通文本附件=0,发送后长文永不折叠成清单占位。 */
typedef struct { char path[MAX_PATH]; char name[160]; char size[40]; int kind; int isIdList431; } DbTrayItem;
static DbTrayItem g_dbTrayItems[DB_TRAY_MAX]; static int g_dbTrayN, g_dbTrayFailed;

/* ---------- Chat 页 UI 句柄（装配在 34 museBuildPage） ---------- */
static id_t g_musePage, g_dbLoadBox, g_dbLoadLabel, g_dbRetryBtn;
static id_t g_dbStatus, g_dbTitleLabel, g_dbTitleAvatar, g_dbBanner;
static id_t g_dbAvatarBackdrop;   /* 头像浏览器未定位前的白玻璃占位底圈(sixai) */
static id_t g_dbAvatarWeb;        /* 双浏览器头像 WKWebView(sixai 禁区保留) */
static int g_dbAvatarWebReady, g_dbAvatarWebLoaded;
static int g_wuiAvatarOn, g_wuiAvatarVisible; /* build422 webui实时头像overlay托管:38上报置位,26/36b刷新不得把隐藏态写回显出 */
static int g_dbAvatarOutcomeBackup;
static char g_dbAvatarUrl[1200] = ""; static int g_dbAvatarReady;
static id_t g_aiStaticAvatar; static id_t g_aiTopAvatarBox[7];
static id_t g_dbWeb;              /* 旧主窗句柄恒 NULL:网页层已交 36b/dualchat 六家隔离 WebView */
static id_t g_dbAvatarRing, g_dbAvatarDot, g_dbAvatarConnBadge, g_dbAvatarConnBadgeLabel;
static id_t g_dbAvatarTap;
static int g_dbAvatarOutcome;     /* 0未发送 1发送中 2结果返回 3发送失败（状态气泡） */
static int g_dbConnOk, g_dbConnBadgeGen; static double g_dbConnBadgeUntil;
static int g_dbBadgeKind = -1;    /* 状态气泡:-1隐藏 0已连接 1发送中 2已完成 3发送失败 */
static double g_dbDoneBadgeUntil;
static id_t g_dbChatScroll, g_dbChatContent, g_dbInput, g_dbInputBar, g_dbInputPh;
static id_t g_dbQuickBar, g_dbQuickIdBtn, g_dbTray, g_dbSendBtn, g_dbWebCloseBtn, g_dbPlusBtn;
static id_t g_dbWebBtn;           /* 右上「网页版」段，与「收起」同位互换 */
static id_t g_dbMicBtn, g_dbVoiceBar, g_dbVoiceTime, g_dbVoiceWave[9];
static id_t g_dbInputCapsule253, g_dbEmojiBtn253; /* build253 输入框按图:左语音圆/中胶囊/右+圆 */
static id_t g_dbHoldBtn254, g_dbEmojiCircle254; static int g_dbHoldVoice254; /* g_dbHoldPress254 build263前移03 */ /* build254 微信按住说话模式 */
static id_t g_dbHoldOv256, g_dbHoldBubble256, g_dbHoldHint256, g_dbHoldCancel256, g_dbHoldText256, g_dbHoldWave256[15];
static int g_dbHoldZone256; /* build256 0松手发语音 1滑左取消 2滑右转文字 */
static id_t g_dbEmojiPanel257, g_dbEmojiSend257; static int g_dbEmojiOpen257; /* build257 微信表情面板 */
static void dbEmojiToggle257(void); static void dbEmojiClose257(void); static void dbEmojiTap257(long tag);
static void dbBtnSnap260(void); static void dbBtnRun260(void); /* build260 输入栏按钮动画 */
static id_t g_dbCloudBtn;         /* 豆包云电脑开关胶囊（快捷栏，只豆包显） */
static id_t g_dbVoiceBtn;         /* 喇叭已移除，恒 NULL */
static id_t g_dbCloudTopBtn;      /* 右上角声音钮 */
static id_t g_dbQuickRefBtn, g_dbQuickQpBtn;
static id_t g_dbTopCap, g_dbTopSubTap, g_dbTopLeft, g_dbTopRight;
static double g_dbTopInset, g_dbBottomInset;
static double g_dbPageW, g_dbPageH, g_dbKbH, g_dbInputExtra;
static int g_dbRightState;        /* 0只有麦克风 1麦克风+发送 2停止生成 */
/* g_dbVoiceState build263前移03供手势委托读录音态 */
static int g_dbVoiceGen, g_dbVoiceSendAfter, g_dbVoiceFinal;
static double g_dbVoiceStartAt, g_dbVoiceFinishAt, g_dbVoiceLevel;
static char *g_dbVoiceText;
static id_t g_dbVoiceEngine, g_dbVoiceTask, g_dbVoiceReq, g_dbVoiceRecog;

/* ---------- Chat 状态（新核心回写，宿主只读显示） ---------- */
static int g_dbGen;               /* 当前 AI 生成中 */
static int g_dbLoggedIn = -1;     /* -1未确认 0未登录 1已登录 */
static int g_dbWebAuto;
static int g_dbWebVisible;        /* 网页层（登录/云电脑）展开中 */
static int g_dbNetBad;            /* 新核心回写:网络未通 */           /* 网页层自动显示中（登录/云电脑） */
static char g_dbCurTitle[200] = "";        /* 当前对话标题（名字卡副行） */
static char g_dbSyncNote[220] = "正在连接…"; /* 状态行短词 */
static char g_dbThinkText[220] = "";
static int g_dbRestorePending, g_dbRestoreAway;
static double g_dbRestoreSavedAt;
static int g_dbForceScrollOnce;
static int g_dbStickBottom = 1;
static char *g_dbDraftText;       /* 草稿全文（32 dbDraft* 持久化） */
static int g_dbContPause;         /* 附件选择期间暂停发送收集（新托盘语义） */
static double g_dbContPauseAt;

/* ---------- 钩子/跨模块原型（实现见 26/32/34/35/35e/36/36b） ---------- */
static void museEnsure(void);
static void museBuildPage(id_t page, double W, double H);
static void dbShowWeb(int on, int automatic);
static void dbChatRender(int scrollBottom);
static void dbChatStatusRefresh(void);
static void dbChatLayout(void);
static void dbNote(const char *s);
static void dbTrayRefresh(void);
static void dbSendBtnRefresh(void);
static void dbInputRefresh(void);
static void dbQuickRefresh(void);
static void dbMenuShow(const char *t, const char **items, int n, void (^cb)(int));
static void dbOpenPhotoPicker(int mode);
static void dbOpenDocPicker(void);
static void dbCamShow(id_t sender, int mode);
static void dbFileShow(id_t sender);
static void qpShowAnchor(id_t sender);
static void dbAttachSheetShow(void);
static void dbRefBubbleShow(id_t sender);
static void dbIdMenuShow(void);
static void daRunPreviewClose(void); /* build179 运行预览快捷栏弹窗 */
static void daLinkClose(void); static void daLinkBack(void); /* build181 链接弹窗 */
static void daLinkForward(void); static void daLinkReload327(void); static void daSourcesClose(void); static void daSourcesTap(int idx); /* build182 */
static void qpShow(void);
static void dlShow(void);
static void dpShow(void);
static void aiShow(void);
static void stShowPanelAnchor(id_t anchor);
static void cutShowPanelAnchor(id_t anchor);
static void clrShowPanelAnchor(id_t anchor);
static void aiCloudToggle(void);
static void dbShowConvList(void);
static void dbClearConvConfirm(void);
static void dbProgressShow(const char *text);
static void dbProgressClose(void);
static void dbProgressUpdate(void);
static void dbSaveImageToAlbum(const char *path);
static void dbSaveVideoToAlbum(const char *path);
static void dbDlFinishAsk(const char *path, const char *name);
static void dlRecOnDone(const char *path, const char *name);
static void dlRecOnFail(const char *name, const char *detail);
static void dlRecOnCancel(const char *name);
static void dbDlTouch(long long received, long long total);
static void dbDownloadedAsk(const char *path, const char *name);
static void dbShowImageFileGroup(const char *path, int msgIdx, int attIdx);
static void dbShowTextFile(const char *path, const char *name);
static void dbVoiceStart(void);
static void dbVoiceFinish(int sendAfter);
static void dbVoiceCancel(int note);
static void dbVoiceLayout(double barH, double W);
static void dbSendCurrentInput(void);
static void dbStopGenerate(void);
static void dbInputRestoreCursor(const char *why);
static void dbInputRestoreCursorMode(const char *why, int allowRaise);
static double dbChatMaxOff(double contentH);
static int dbChatNearBottom(double margin);
void daCoreLayoutChat(void);
void dbChatLayoutAnim325(double dur325); /* build325 +面板气泡同拍跟随(32实现) */
static void aiChromeRefresh(void);
void daCoreEvalCurrent(const char *js, void (^cb)(id_t, id_t)); /* 36b:当前 AI 网页 eval */
int daCoreCurrentIdx(void);
void daCoreMountChat(void);        /* 36b:新核心挂载 */
void daCoreSaveState(void);
void daCoreRenameCurrent(const char *name);
void daCorePlayBlobCurrent(void);            /* blob 视频交网页层播放 */
void daCorePreviewRemoteImage(const char *url, const char *name);
static void dbDownloadUrl(const char *url, const char *name, int kind, int thenAction);
static void dbPlayVideoUrl(const char *url, const char *name, const char *posterPath);
static void dbPreviewPage(int dir);
static void dbClosePreview(void);        /* 36b:落盘当前 AI/草稿/未读 */
static void dbAvatarStaticRefresh(void); /* 36b:静态官方头像(容器非图片控件时自守卫) */
static id_t dbAvatarWebEnsure(id_t page, double x, double y, double size); /* 26 sixai 头像构建 */
static void dbAvatarWebLoad(int force);
static void dbAvatarKbSync(void);
static void dbScriptMessage(id_t self, SEL_T cmd, id_t ucc, id_t msg); /* 26 ceAvatar 回报,37 注册 */
static int aiCurIdx(void);
static const char *aiCurName(void);
static void dbHeaderRefresh(void);
static const char *dbAgentName(void);
static void dbAvatarAnimRefresh(void);
static void dbTopCapWebSync(int webOn, int animate); /* 36b:2.6原版头像+状态胶囊整组退让/落回 */
static void dbAvatarPauseSync(void);
static int dbReplyPendingNow(void);
static void dbRestoreOnLeave(void);
static void dbRestoreOnEnter(void);
static void dbProxyProbe(const char *reason, int force);
static void dbProxyMaskSync(void);
static void dbScrapeSoon(double delay);
static void dbContainerPause(int on);
static void dbTrayDropIdLists(void);
static void musePickedURL(id_t url);
static void dbEvalFwdIdle(int idle);
static void dbHistLayoutSync(int forceBottom);
static void aiWebClosePanel(void);
static void aiWebForceRemove(void);
static void aiWebRestoreChatPage(void);
static void aiUnreadTopSync(void);
static void dbDrawerForceClosedForTab(void);
static int dbDrawerIsOpen(void);
static void dbDrawerReset(void);
static void dbDrawerToast(const char *s);
static int aiAnyBusy(void);
#define DB_DL_STATUS_TAG 987010L


static double dbChatMaxOff(double contentH) {
    double sfh = g_dbChatScroll ? frameOf(g_dbChatScroll).size.h : 0;
    if (sfh > 0 && contentH + g_dbTopInset + g_dbBottomInset <= sfh)
        return -g_dbTopInset;
    double m = contentH - sfh + g_dbBottomInset;
    if (m < -g_dbTopInset) m = -g_dbTopInset;
    return m;
}
static int dbChatNearBottom(double margin) {
    if (!g_dbChatScroll || !g_dbChatContent) return 1;
    double dist = dbChatMaxOff(frameOf(g_dbChatContent).size.h) -
                  contentOffsetOf(g_dbChatScroll).y;
    return dist <= margin;
}
static int dbChatUserScrolled(id_t sv) {
    if (!sv || sv != g_dbChatScroll) return 0;
    int user = (respondsTo(sv, "isDragging") && mBool0(sv, "isDragging")) ||
               (respondsTo(sv, "isDecelerating") && mBool0(sv, "isDecelerating"));
    if (user) g_dbStickBottom = dbChatNearBottom(80.0);
    return 1;
}
/* ---------- 下载会话状态（新 URL 下载通道复用小字/进度 UI） ---------- */
static int g_dbDlGen, g_dbDlActive, g_dbDlStage, g_dbDlRetry;
static double g_dbDlStartAt, g_dbDlLastAt, g_dbDlActivityAt;
static int g_dbDlClickGen;
static long long g_dbDlReceived, g_dbDlTotal;
static char g_dbDlName[200] = "", g_dbDlCard[200] = "", g_dbDlTmp[MAX_PATH] = "";
static char g_dbDlFid[256] = "", g_dbDlApiStage[24] = "";
static int g_dbDlOccFromEnd, g_dbDlOccTotal = 1;
static int g_dbDlThenAlbum, g_dbDlThenPreview;
static int g_dbDlKind; static char g_dbDlUrl[1024] = "";
static FILE *g_dbDlFp;
static id_t g_dbDlNativeTask; static int g_dbDlNativeGen;
static id_t g_dbDlWeb; static int g_dbDlWebGen;
static char g_dbDlWebName[200] = "";
static id_t g_dbDlObj[8]; static char g_dbDlPath[8][MAX_PATH];
static int g_dbDlUiState, g_dbDlMsgIdx = -1, g_dbDlAttIdx = -1;
static char g_dbDlFailDetail[900] = "";
static int g_aiTopCapYielded;
static int g_dbDlgKeepKb;
static unsigned long g_dbLastRenderSig;
static char g_dbDraftSummary[640] = "";
static char *g_dbCookieHeader; static double g_dbCookieCapAt;
static volatile int g_dbCookieLock;
static int g_dbLoaded;
static int g_dbSendPhase;
static char g_dbSendDiag[4096];
static double g_dbGenStartAt; static int g_dbGenChars;
static int g_dbConvSwitchPending;
static int g_dbShowTurn = 1;
static int g_dbFirstEnterPending;


/* ===== 3.0 保留段:原 24-muse-state-dialog.inc.m 396-4961 ===== */
static double dbNow(void) {
    id_t d = m0(K("NSDate"), "date");
    return d ? mDouble(d, "timeIntervalSince1970") : 0;
}
/* 时间并入(03:41):同名清单/同名zip靠时间戳区分,不再每次一模一样 */
static void dbTimeStamp(char *out, size_t cap) {
    time_t tt = (time_t)dbNow();
    struct tm *lt = localtime(&tt);
    if (!lt || !strftime(out, cap, "%Y%m%d-%H%M%S", lt))
        snprintf(out, cap, "%lld", (long long)tt);
}
static char *dbDup(const char *s) {
    if (!s) s = "";
    size_t n = strlen(s) + 1; char *p = (char *)malloc(n);
    if (p) memcpy(p, s, n);
    return p;
}
static void dbCookieLock(void) { while (!__sync_bool_compare_and_swap(&g_dbCookieLock, 0, 1)) usleep(200); }
static void dbCookieUnlock(void) { __sync_lock_release(&g_dbCookieLock); }
/* cookie 分域存:每行 "domain\tsecure(0/1)\tname=value"(26 构造),
   发送时按 host 点边界匹配过滤,facebook/meta 的 cookie 不再发给
   muse.ai 反之亦然;secure cookie 只走 https。 */
static int dbCookieDomainMatch(const char *host, const char *domain) {
    if (!host || !domain || !host[0] || !domain[0]) return 0;
    int domainCookie = domain[0] == '.';   /* 前导点=域 cookie 可给子域;无点=host-only 只给精确 host */
    if (domainCookie) domain++;
    size_t hn = strlen(host), dn = strlen(domain);
    while (hn > 0 && host[hn - 1] == '.') hn--;
    while (dn > 0 && domain[dn - 1] == '.') dn--;
    if (!hn || !dn) return 0;
    if (hn == dn) return !strncasecmp(host, domain, hn);
    return domainCookie && hn > dn && host[hn - dn - 1] == '.' &&
           !strncasecmp(host + hn - dn, domain, dn);
}
/* P3:锁内按 host 过滤复制 cookie 头,调用方用完 free */
static char *dbCookieHeaderCopyForHost(const char *host, int isHttps) {
    if (!host || !host[0]) return NULL;
    dbCookieLock();
    char *all = g_dbCookieHeader ? dbDup(g_dbCookieHeader) : NULL;
    dbCookieUnlock();
    if (!all) return NULL;
    char *out = NULL; size_t outN = 0, outCap = 0;
    for (char *line = all; line && *line; ) {
        char *nl = strchr(line, '\n');
        if (nl) *nl = 0;
        char *t1 = strchr(line, '\t');
        char *t2 = t1 ? strchr(t1 + 1, '\t') : NULL;
        if (t1 && t2 && t2[1]) {
            *t1 = 0; *t2 = 0;
            int secure = t1[1] == '1';
            /* __Secure-/__Host- 前缀 cookie 即使 secure 标记丢了也只走 https;
               __Host- 还须 host-only(域不带前导点) */
            const char *cname = t2 + 1;
            if (!strncasecmp(cname, "__Secure-", 9) ||
                !strncasecmp(cname, "__Host-", 7)) secure = 1;
            int hostOnlyBad = !strncasecmp(cname, "__Host-", 7) && line[0] == '.';
            if (!hostOnlyBad && (!secure || isHttps) &&
                dbCookieDomainMatch(host, line)) {
                size_t need = strlen(t2 + 1) + 3;
                if (outN + need > outCap) {
                    size_t ncap = (outN + need) * 2 + 128;
                    char *nb = (char *)realloc(out, ncap);
                    if (!nb) { free(out); free(all); return NULL; }
                    out = nb; outCap = ncap;
                }
                if (outN) { memcpy(out + outN, "; ", 2); outN += 2; }
                size_t vn = strlen(t2 + 1);
                memcpy(out + outN, t2 + 1, vn); outN += vn; out[outN] = 0;
            }
        }
        line = nl ? nl + 1 : NULL;
    }
    free(all);
    if (out && !outN) { free(out); return NULL; }
    return out;
}
static int dbUtf8Count(const char *t) {
    int n = 0; if (!t) return 0;
    for (const unsigned char *q = (const unsigned char *)t; *q; q++)
        if ((*q & 0xC0) != 0x80) n++;
    return n;
}
static long long dbFileSize(const char *path) {
    int fd = open(path, 0);
    if (fd < 0) return -1;
    long sz = lseek(fd, 0, SEEK_END);
    close(fd);
    return sz;
}

/* ===== 下载完整性门(2026-12-25用户:这种方式下载,文件数据会缺失) =====
   根因:四条下载通道旧版只验PK头两字节,截断包(尾部中央目录没下全)
   也报下载成功,导入才发现图标缺失。现统一过门:应收字节数对账+
   zip尾EOCD定位(注释长须正好到文件尾)+中央目录逐条走完+
   每条本地头与数据区间不越界,全过才算下载完成;不过删残件、
   报候选失败自动试下一通道,绝不把残包当成功交付。 */
static unsigned long long zrd64(const unsigned char *p) {
    unsigned long long v = 0;
    for (int i = 7; i >= 0; i--) v = (v << 8) | p[i];
    return v;
}
static int dbReadExactAt(FILE *fp, long long off, void *buf, size_t n) {
    if (fseek(fp, (long)off, SEEK_SET) != 0) return 0;
    return n == 0 || fread(buf, 1, n, fp) == n;
}
static int dbZipCompleteFile(const char *path, char *why, size_t whyCap,
                             int *entriesOut) {
    if (entriesOut) *entriesOut = 0;
    long long size = dbFileSize(path);
    if (size < 22) {
        snprintf(why, whyCap, "zip太小 bytes=%lld", size);
        return 0;
    }
    FILE *fp = fopen(path, "rb");
    if (!fp) { snprintf(why, whyCap, "zip打不开"); return 0; }
    long long tailN = size < 65558 ? size : 65558;
    unsigned char *tail = (unsigned char *)malloc((size_t)tailN);
    if (!tail) { fclose(fp); snprintf(why, whyCap, "内存不足"); return 0; }
    int ok = 0;
    unsigned char *cd = NULL;
    if (!dbReadExactAt(fp, size - tailN, tail, (size_t)tailN)) {
        snprintf(why, whyCap, "zip尾读不到");
        goto out;
    }
    long long eocdOff = -1;
    for (long long i = tailN - 22; i >= 0; i--) {
        if (memcmp(tail + i, "PK\x05\x06", 4)) continue;
        unsigned comment = zrd16(tail + i + 20);
        if (size - tailN + i + 22 + comment == size) {
            eocdOff = size - tailN + i;
            break;
        }
    }
    if (eocdOff < 0) {
        snprintf(why, whyCap, "zip尾缺失(EOCD不在文件尾,已截断) bytes=%lld",
                 size);
        goto out;
    }
    {
        const unsigned char *e = tail + (eocdOff - (size - tailN));
        unsigned disk = zrd16(e + 4), cdDisk = zrd16(e + 6);
        unsigned long long total = zrd16(e + 10);
        unsigned long long cdSize = zrd32(e + 12);
        unsigned long long cdOff = zrd32(e + 16);
        long long cdEnd = eocdOff;
        if (disk || cdDisk) {
            snprintf(why, whyCap, "zip是分卷包,不完整");
            goto out;
        }
        if (total == 0xFFFF || cdSize == 0xFFFFFFFFULL ||
            cdOff == 0xFFFFFFFFULL) {   /* zip64:定位器+记录须齐 */
            unsigned char loc[20], rec[56];
            if (eocdOff < 20 ||
                !dbReadExactAt(fp, eocdOff - 20, loc, sizeof(loc)) ||
                memcmp(loc, "PK\x06\x07", 4)) {
                snprintf(why, whyCap, "zip64定位器缺失(已截断)");
                goto out;
            }
            unsigned long long recOff = zrd64(loc + 8);
            if (recOff + 56 > (unsigned long long)eocdOff - 20 ||
                !dbReadExactAt(fp, (long long)recOff, rec, sizeof(rec)) ||
                memcmp(rec, "PK\x06\x06", 4)) {
                snprintf(why, whyCap, "zip64尾记录缺失(已截断)");
                goto out;
            }
            total = zrd64(rec + 32);
            cdSize = zrd64(rec + 40);
            cdOff = zrd64(rec + 48);
            cdEnd = (long long)recOff;
        }
        if (cdOff + cdSize != (unsigned long long)cdEnd) {
            snprintf(why, whyCap,
                     "zip中央目录对不上 cdOff=%llu cdSize=%llu eocd=%lld(已截断)",
                     cdOff, cdSize, cdEnd);
            goto out;
        }
        if (total > 100000 || cdSize > (64ULL << 20)) {
            snprintf(why, whyCap, "zip条目/目录异常大 entries=%llu", total);
            goto out;
        }
        cd = (unsigned char *)malloc(cdSize ? (size_t)cdSize : 1);
        if (!cd) { snprintf(why, whyCap, "内存不足"); goto out; }
        if (!dbReadExactAt(fp, (long long)cdOff, cd, (size_t)cdSize)) {
            snprintf(why, whyCap, "zip中央目录读不全(已截断)");
            goto out;
        }
        unsigned long long p = 0, seen = 0;
        while (p < cdSize) {
            if (p + 46 > cdSize || memcmp(cd + p, "PK\x01\x02", 4)) {
                snprintf(why, whyCap, "zip中央目录第%llu条损坏/缺失", seen);
                goto out;
            }
            unsigned long long csize = zrd32(cd + p + 20);
            unsigned long long usize = zrd32(cd + p + 24);
            unsigned nlen = zrd16(cd + p + 28);
            unsigned elen = zrd16(cd + p + 30);
            unsigned clen = zrd16(cd + p + 32);
            unsigned long long loff = zrd32(cd + p + 42);
            if (p + 46 + nlen + elen + clen > cdSize) {
                snprintf(why, whyCap, "zip中央目录第%llu条越界(已截断)", seen);
                goto out;
            }
            if (csize == 0xFFFFFFFFULL || usize == 0xFFFFFFFFULL ||
                loff == 0xFFFFFFFFULL) {   /* zip64扩展字段按序补真值 */
                const unsigned char *x = cd + p + 46 + nlen;
                const unsigned char *xEnd = x + elen;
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
                if (!got64) {
                    snprintf(why, whyCap, "zip64条目真值缺失 entry=%llu", seen);
                    goto out;
                }
            }
            unsigned char lh[30];
            if (loff + 30 > cdOff ||
                !dbReadExactAt(fp, (long long)loff, lh, sizeof(lh)) ||
                memcmp(lh, "PK\x03\x04", 4)) {
                snprintf(why, whyCap, "zip第%llu条本地头缺失(已截断)", seen);
                goto out;
            }
            unsigned long long dataOff = loff + 30 + zrd16(lh + 26) +
                                         zrd16(lh + 28);
            if (dataOff > cdOff || csize > cdOff - dataOff) {
                snprintf(why, whyCap,
                         "zip第%llu条数据缺失 dataOff=%llu csize=%llu cdOff=%llu",
                         seen, dataOff, csize, cdOff);
                goto out;
            }
            p += 46 + nlen + elen + clen;
            seen++;
        }
        if (seen != total) {
            snprintf(why, whyCap, "zip条目数对不上 目录%llu/尾记%llu",
                     seen, total);
            goto out;
        }
        if (entriesOut) *entriesOut = (int)seen;
        ok = 1;
    }
out:
    free(cd);
    free(tail);
    fclose(fp);
    return ok;
}
/* expected>0时字节数必须分毫不差;zip/ipa再过完整性门 */
static int dbDlVerifyComplete(const char *path, const char *name,
                              long long expected, char *why, size_t whyCap) {
    long long size = dbFileSize(path);
    if (size <= 0) {
        snprintf(why, whyCap, "下载内容为空 bytes=%lld", size);
        return 0;
    }
    if (expected > 0 && size != expected) {
        snprintf(why, whyCap, "下载截断 应收%lld字节 实收%lld字节",
                 expected, size);
        return 0;
    }
    const char *nm = name && name[0] ? name : path;
    /* build331 豆包生成图灰占位:下载size=87占位小图旧门只查非空就报成功,
       灰图进预览/缓存。图片目标加内容门:非图片魔数(错误页/JSON冒充)
       或占位小图(<=128字节,或<1KB且边<=8px)一律不算成功;
       真图标256px即使<1KB边长过门不误杀。 */
    {
        int wantImg331 = extIs(nm, "png") || extIs(nm, "jpg") ||
            extIs(nm, "jpeg") || extIs(nm, "webp") || extIs(nm, "gif") ||
            extIs(nm, "heic") || extIs(nm, "bmp") || extIs(nm, "svg") ||
            extIs(nm, "tif") || extIs(nm, "tiff") || extIs(nm, "avif") ||
            (g_dbDlActive && g_dbDlKind == 1);
        FILE *fp331 = fopen(path, "rb");
        unsigned char mg331[512] = {0};
        size_t mn331 = fp331 ? fread(mg331, 1, sizeof(mg331), fp331) : 0;
        if (fp331) fclose(fp331);
        /* svg 是文本:头 512 字节内有 <svg 才算图,空壳占位不算 */
        int isSvg331 = 0;
        if (mn331 >= 4) {
            mg331[mn331 < sizeof(mg331) ? mn331 : sizeof(mg331) - 1] = 0;
            const char *sv = strstr((const char *)mg331, "<svg");
            if (!sv) sv = strstr((const char *)mg331, "<SVG");
            isSvg331 = sv != NULL;
        }
        int isImg331 = mn331 >= 4 &&
            ((mg331[0] == 0x89 && mg331[1] == 'P' && mg331[2] == 'N' &&
              mg331[3] == 'G') ||
             (mg331[0] == 0xFF && mg331[1] == 0xD8) ||
             !memcmp(mg331, "GIF8", 4) ||
             (mn331 >= 12 && !memcmp(mg331, "RIFF", 4) &&
              !memcmp(mg331 + 8, "WEBP", 4)) ||
             (mg331[0] == 'B' && mg331[1] == 'M') ||
             (mg331[0] == 'I' && mg331[1] == 'I' && mg331[2] == 42) ||
             (mg331[0] == 'M' && mg331[1] == 'M' && mg331[3] == 42) ||
             isSvg331 ||
             (mn331 >= 12 && !memcmp(mg331 + 4, "ftyp", 4)));
        if (wantImg331 && !isImg331) {
            snprintf(why, whyCap,
                     "下到的不是图片 bytes=%lld(占位/错误页冒充)", size);
            return 0;
        }
        if (isImg331 && !isSvg331 && (wantImg331 || size <= 128)) {
            double iw331 = 0, ih331 = 0;
            id_t im331 = m1(K("UIImage"), "imageWithContentsOfFile:",
                            ns(path));
            if (im331 && respondsTo(im331, "size")) {
                CGSize_t sz331 = ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(
                    im331, S("size"));
                iw331 = sz331.w; ih331 = sz331.h;
            }
            if (size <= 128 || !im331 ||
                (size < 1024 && (iw331 <= 8.0 || ih331 <= 8.0))) {
                snprintf(why, whyCap,
                         "下到占位小图 bytes=%lld %.0fx%.0f,不算成功",
                         size, iw331, ih331);
                return 0;
            }
        }
    }
    {
        FILE *fp443 = fopen(path, "rb");
        unsigned char mg443[16] = {0};
        size_t mn443 = fp443 ? fread(mg443, 1, sizeof(mg443), fp443) : 0;
        if (fp443) fclose(fp443);
        int wantVid443 = extIs(nm, "mp4") || extIs(nm, "mov") ||
            extIs(nm, "m4v") || extIs(nm, "webm") || extIs(nm, "mkv") ||
            extIs(nm, "avi") ||
            (g_dbDlActive && g_dbDlKind == 3);
        int isVid443 = mn443 >= 4 &&
            ((mn443 >= 12 && !memcmp(mg443 + 4, "ftyp", 4)) ||
             (mg443[0] == 0x1A && mg443[1] == 0x45 &&
              mg443[2] == 0xDF && mg443[3] == 0xA3) ||
             (mn443 >= 12 && !memcmp(mg443, "RIFF", 4) &&
              !memcmp(mg443 + 8, "AVI ", 4)) ||
             !memcmp(mg443, "FLV", 3) ||
             (mg443[0] == 0 && mg443[1] == 0 && mg443[2] == 1 &&
              (mg443[3] == 0xBA || mg443[3] == 0xB3)));
        int isImg443 = mn443 >= 3 &&
            ((mg443[0] == 0xFF && mg443[1] == 0xD8) ||
             !memcmp(mg443, "\x89PNG", 4) ||
             !memcmp(mg443, "GIF8", 4) ||
             (mn443 >= 12 && !memcmp(mg443, "RIFF", 4) &&
              !memcmp(mg443 + 8, "WEBP", 4)));
        if (wantVid443 && !isVid443 && !isImg443) {
            snprintf(why, whyCap,
                     "下到的不是视频 bytes=%lld(错误页冒充)", size);
            return 0;
        }
        int wantAud443 = extIs(nm, "mp3") || extIs(nm, "m4a") ||
            extIs(nm, "aac") || extIs(nm, "wav") || extIs(nm, "ogg") ||
            extIs(nm, "flac");
        int isAud443 = mn443 >= 4 &&
            (!memcmp(mg443, "ID3", 3) ||
             (mg443[0] == 0xFF && (mg443[1] & 0xE0) == 0xE0) ||
             (mn443 >= 12 && !memcmp(mg443 + 4, "ftyp", 4)) ||
             (mn443 >= 12 && !memcmp(mg443, "RIFF", 4) &&
              !memcmp(mg443 + 8, "WAVE", 4)) ||
             !memcmp(mg443, "OggS", 4) || !memcmp(mg443, "fLaC", 4));
        if (wantAud443 && !isAud443) {
            snprintf(why, whyCap,
                     "下到的不是音频 bytes=%lld(错误页冒充)", size);
            return 0;
        }
        if (extIs(nm, "pdf") &&
            !(mn443 >= 5 && !memcmp(mg443, "%PDF-", 5))) {
            snprintf(why, whyCap,
                     "下到的不是 PDF bytes=%lld(错误页冒充)", size);
            return 0;
        }
    }
    /* 下错json:目标是zip时完整性门认目标名,不认落盘名/建议名。
       旧版落盘名被换成stem.json后extIs全假,json内容直接放行报完成。 */
    int wantZip = extIs(nm, "zip") || extIs(nm, "ipa") ||
                  extIs(path, "zip") || extIs(path, "ipa") ||
                  (g_dbDlActive && g_dbDlName[0] &&
                   (extIs(g_dbDlName, "zip") || extIs(g_dbDlName, "ipa")));
    if (wantZip) {
        char zw[260] = "";
        int entries = 0;
        if (!dbZipCompleteFile(path, zw, sizeof(zw), &entries)) {
            snprintf(why, whyCap, "下载截断/损坏 %s", zw);
            return 0;
        }
        crumbLog("下载完整性校验通过 bytes=%lld zipEntries=%d", size, entries);
    }
    return 1;
}
/* 附件内容指纹:选一图发多张防重复(托盘累加/重试注入/同步合并三层都靠它) */
static unsigned long long dbFileHash(const char *path) {
    int fd = open(path, 0); if (fd < 0) return 0;
    unsigned long long h = 1469598103934665603ULL; unsigned char buf[8192]; long r;
    while ((r = read(fd, buf, sizeof(buf))) > 0)
        for (long i = 0; i < r; i++) { h ^= buf[i]; h *= 1099511628211ULL; }
    close(fd); return h ? h : 1;
}
static void dbFmtSize(unsigned long long n, char *out, size_t cap) {
    if (n < 1024) snprintf(out, cap, "%llu 字节", n);
    else if (n < 1048576ULL) snprintf(out, cap, "%.1f KB", n / 1024.0);
    else snprintf(out, cap, "%.1f MB", n / 1048576.0);
}
static void dbMkdirs(const char *dir) {
    char tmp[MAX_PATH]; snprintf(tmp, sizeof(tmp), "%s", dir ? dir : "");
    for (char *q = tmp + 1; *q; q++)
        if (*q == '/') { *q = 0; mkdir(tmp, 0755); *q = '/'; }
    mkdir(tmp, 0755);
}
static void dbEval(const char *js, void (^cb)(id_t, id_t)) {
    /* 3.0:eval 交新核心当前 AI 的 WKWebView（36b daCoreEvalCurrent）。 */
    if (!js) { if (cb) cb(NULL, NULL); return; }
    daCoreEvalCurrent(js, cb);
}
static void dbEvalFwdIdle(int idle) {
    /* C 组:旧刮取 idle 标记已删，新核心自带轮询，此处保留空实现兼容调用点。 */
    (void)idle;
}
static void dbLater(const char *sel, id_t obj, double delay) {
    if (!g_actionTarget) return;
    /* send.switch 关键定时器(容器2秒/停止确认/发送超时/stream/sync)
       走 common modes:发送后立即切dock的触摸tracking/切页动画期
       默认mode的performSelector被推迟,状态机与切页互相饿死像卡死;
       common modes下照常推进,消息不丢不重复,后台继续生成。 */
    if (respondsTo(g_actionTarget,
                   "performSelector:withObject:afterDelay:inModes:")) {
        id_t modes[1]; modes[0] = ns("kCFRunLoopCommonModes");
        ((void (*)(id_t, SEL_T, SEL_T, id_t, double, id_t))objc_msgSend)(
            g_actionTarget,
            S("performSelector:withObject:afterDelay:inModes:"),
            S(sel), obj, delay, arrOf(modes, 1));
        return;
    }
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S(sel), obj, delay);
}
static id_t dbRootVC(void) {
    id_t win = ceKeyWindow();
    id_t vc = win ? m0(win, "rootViewController") : NULL;
    while (vc && respondsTo(vc, "presentedViewController")) {
        id_t presented = m0(vc, "presentedViewController");
        if (!presented) break;
        vc = presented;
    }
    return vc;
}
static void dbRound(id_t v, double radius) {
    if (!v) return;
    id_t layer = m0(v, "layer");
    if (!layer) return;
    mD(layer, "setCornerRadius:", radius);
    if (respondsTo(layer, "setCornerCurve:"))
        v1(layer, "setCornerCurve:", ns("continuous"));
    vBool(layer, "setMasksToBounds:", 1);
    mD(layer, "setBorderWidth:", 0.0);   /* 无手动白边，只留系统玻璃高光 */
}

/* ---------- 通用玻璃弹窗/菜单/进度（tag 2400 段） ---------- */
static id_t g_dbDlgMask, g_dbMenuMask;
static id_t g_dbConvPanel, g_dbConvSearch, g_dbConvScroll, g_dbConvContent;
static id_t g_dbPreview, g_dbVideoPlayer, g_dbVideoBtn;
static int g_dbPreviewMsg = -1, g_dbPreviewAtt = -1, g_dbPreviewPrev = -1;
static int g_dbPreviewNext = -1, g_dbVideoPlaying, g_dbNewChatPending;
static char g_dbPreviewPath[MAX_PATH] = "";
static id_t g_dbPromptField;
static int g_dbKbForModal;   /* 键盘是命名/搜索弹窗的,不是聊天输入的:不抬聊天输入栏 */
static void (^g_dbDlgCb)(int);
/* 下载弹窗并入:弹窗已开时新弹窗排队,不再顶掉旧弹窗丢回调
   (下载完成/跳转/导入链被同步提示顶掉就再也回不来) */
typedef struct { char *t, *b, *b1, *b2; int danger; void (^cb)(int); } DbDlgQ;
static DbDlgQ g_dbDlgQueue[4];
static int g_dbDlgQN;
static int g_dbJustJumped;   /* 跳转IconPack后弹窗关闭不抢焦点 */
static void (^g_dbMenuCb)(int);
static void (^g_dbPromptCb)(id_t);
static double dbMeasureH(const char *text, double w, double fs) {
    id_t probe = initFrame(C("UILabel"), RECT(0, 0, w, 10));
    v1(probe, "setText:", ns(text && text[0] ? text : " "));
    v1(probe, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.06));
    v1Long(probe, "setNumberOfLines:", 0);
    CGSize_t sz = ((CGSize_t (*)(id_t, SEL_T, CGSize_t))objc_msgSend)(
        probe, S("sizeThatFits:"), (CGSize_t){w, 4000.0});
    return sz.h < fs + 6 ? fs + 6 : sz.h;
}
static id_t dbModalMask(int bgTag) {
    id_t host = topMostView();
    if (!host) return NULL;
    CGRect_t sb = screenBounds();
    id_t mask = initFrame(C("UIView"), RECT(0, 0, sb.size.w, sb.size.h));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", mask);
    if (g_dbGenHostOn && host == g_dbGenHostView) g_dbGenHostMask = mask; /* ai.db78 子菜单mask记通用宿主防被列表提层盖住 */
    /* 控件都不能压暗整个背景底色(23:28/23:40):mask 恒透明,不加渐变 */
    if (bgTag > 0) {
        id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
        vR(bg, "setFrame:", RECT(0, 0, sb.size.w, sb.size.h));
        v1(bg, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        newTap(bg, "doMuse:", bgTag);
        v1(mask, "addSubview:", bg);
    }
    return mask;
}
/* +面板不压暗背景(2026-12-25 23:19用户定):同图片窗口液态玻璃控件,
   mask 只接点外关闭,clearColor 且不加 applyDimGradient 压暗渐变,
   背景原样透出不压暗 */
static id_t dbModalMaskClear(int bgTag) {
    id_t host = topMostView();
    if (!host) return NULL;
    CGRect_t sb = screenBounds();
    id_t mask = initFrame(C("UIView"), RECT(0, 0, sb.size.w, sb.size.h));
    v1(mask, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1(host, "addSubview:", mask);
    if (g_dbGenHostOn && host == g_dbGenHostView) g_dbGenHostMask = mask; /* ai.db78 通用子菜单mask在通用内 */
    if (bgTag > 0) {
        id_t bg = mLong(K("UIButton"), "buttonWithType:", 1);
        vR(bg, "setFrame:", RECT(0, 0, sb.size.w, sb.size.h));
        v1(bg, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        newTap(bg, "doMuse:", bgTag);
        v1(mask, "addSubview:", bg);
    }
    return mask;
}
static id_t dbGlassCard(id_t mask, double x, double y, double w, double h) {
    id_t card = initFrame(C("UIView"), RECT(x, y, w, h));
    applyGlassUnified(card, CE_MODAL_RADIUS);   /* glass.unify 弹窗外框同三处配方跟随系统 */
    roundView(card, CE_MODAL_RADIUS);   /* glass.unify 不裁玻璃折射边 */
    v1(mask, "addSubview:", card);
    return card;
}
/* 衔接处颜色液态效果和快捷工具按钮一样(2026-12-26 00:54用户截图:
   人字小尖发白发淡、像插进按钮里)。根因:快捷按钮 btnGhost 走系统
   glassButtonConfiguration(regular 雾面白玻璃+可交互,baseBackground
   置空无染色),旧 ctlGlassCard 却走 applyGlass interactive=1 被绑死
   UIGlassEffect clear 透玻璃+淡蓝 tint0.10,clear 采样浅蓝聊天背景
   就是一层发白发淡的透明片,主体和尖与按钮根本两种材质;尖再叠入
   按钮顶部8,双层玻璃+按钮顶高光横穿尖部,看着像插进去的。
   修:主体与尖同一块玻璃改 regular 样式+interactive+无染色白雾0.10,
   与系统玻璃按钮同参数同采样;尖叠入减到2.5(见CTL_TIP_OVERLAP),
   双层重叠带几乎消失,尖与按钮熔接一体。所有工具控件与+面板共用
   本函数,主体颜色同步核对一致,只圆角按主体 CE_MODAL_RADIUS。 */
static id_t ctlGlassCard(id_t mask, double x, double y, double w, double h) {
    id_t card = initFrame(C("UIView"), RECT(x, y, w, h));
    applyGlassUnified(card, CE_MODAL_RADIUS);   /* glass.unify 面板外框同头像胶囊/输入栏 */
    roundView(card, CE_MODAL_RADIUS);   /* glass.unify 不裁玻璃折射边 */
    v1(mask, "addSubview:", card);
    return card;
}
/* 嵌入系统界面圆角+自有顶部按钮(2026-12-26 01:13用户截图:照片控件
   系统相册四角直角没圆角、顶部系统X/勾不要用系统的,照片/精选集也
   用自有按钮排版美观)。圆角没了根因:旧版对picker view先
   setClipsToBounds:1再roundView(22),而roundView为保阴影把
   layer.masksToBounds置0,正好盖掉clips,四角直角。修:嵌入区先放
   圆角裁切容器(wrap,半径=控件32-内边距12≈22,dbRound开
   masksToBounds),系统view放容器内并同样dbRound+clips双保险,
   照片/文件同口径。
   顶部自有按钮:PHPicker无公开API编程确认/切照片精选集,系统勾与
   分段只能由用户点系统控件触发,藏掉即功能失效。故自有❌/✅液态
   圆钮与自有照片/精选集分段以不透明底盖住系统对应位置(系统按钮
   不露出不重复),且全部userInteractionEnabled=0点按透传到系统
   控件,功能不丢;分段选中态由卡片旁路手势观察点按位置同步。 */
#define CTL_EMBED_RADIUS 22.0
static id_t ctlEmbedWrap(id_t card, double x, double y, double w, double h) {
    id_t wrap = initFrame(C("UIView"), RECT(x, y, w, h));
    /* 嵌入区背景透明统一玻璃(2026-12-26 01:17截图:文件控件左上
       圆角处近白底和控件玻璃不一致):容器只做圆角裁切不铺底色,
       圆角外透出卡片液态玻璃,系统界面自有底色在圆角内显示 */
    v1(wrap, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    dbRound(wrap, CTL_EMBED_RADIUS);          /* masksToBounds=1真裁切 */
    vBool(wrap, "setClipsToBounds:", 1);
    v1(card, "addSubview:", wrap);
    return wrap;
}
static void ctlEmbedClip(id_t pv) {
    if (!pv) return;
    dbRound(pv, CTL_EMBED_RADIUS);
    vBool(pv, "setClipsToBounds:", 1);
}
/* 自有顶部圆钮视觉层:不透明液态底盘盖住系统按钮+btnGhost同图片
   控件❌/✅口径;不接触摸,点按透传系统控件 */
/* ---------- 连体控件(2026-12-25 23:26-23:28用户定) ----------
   拍摄/视频/文件/快捷短语都和按钮衔接形状:同图片窗口单控件连体,
   玻璃块下伸一小块收窄成人字小尖角对准按钮(00:32),无间隙;
   mask 透明,控件都不压暗背景。 */
/* 工具控件统一规格(2026-12-25 23:40用户定):凡调用系统的都把控件
   显示在这个位置——快捷栏上方、x=12、宽=W-24、主体高=min(0.58H,560)、
   圆角CE_MODAL_RADIUS、同一块液态玻璃(dbGlassCard)、透明mask
   不压暗整个背景底色。每个工具展开的控件单独一份状态(CtlCard),
   不共用全局几何/卡片,避免互相覆盖与逐帧重采样卡顿;只共用规格令牌。 */
#define CTL_CARD_X 12.0
#define CTL_NECK_H 18.0
/* 控件位置与衔接空隙(2026-12-26 00:48用户三图定版):先定控件位置——
   主体最高/最低点固定:主体底边(最低点)=快捷栏顶-CTL_GAP_H,不盖
   快捷栏整行、不贴按钮顶;快捷按钮顶=快捷栏顶+2(按钮92x32,y=2),
   主体底到按钮顶空隙=CTL_GAP_H+2=18。定下位置后空隙里做衔接:
   主体底边向下伸一小块收窄成人字小尖角,尖对准按钮顶部中心,
   桥接空隙并只叠入按钮顶部2.5熔接,尖长=空隙18+2.5=20.5。面板控件不需要
   衔接处(2026-12-26 00:51用户定):+面板主体底同为快捷栏顶-16,
   位置/空隙不变,但不下伸人字小尖,只是一块圆角液态玻璃。 */
#define CTL_GAP_H 16.0
#define CTL_TIP_OVERLAP 2.5
/* 空快捷栏面板进工具(2026-12-26 02:42用户定):快捷栏一个按钮都
   没有时直接从面板点图标进工具,不自动关闭面板,工具界面最低位置
   和面板最低位置一样。override=面板底边,面板关/确定添加后清零;
   图片权限异步回调建窗时仍认此值。 */
static double g_dbSheetToolBottom;
static double ctlCardW(void) { return screenBounds().size.w - 24.0; }
static double ctlBodyH(void) {
    double h = screenBounds().size.h * 0.58;
    return h > 560.0 ? 560.0 : h;
}
typedef struct {
    id_t mask, card, anchor, pillHit; /* db115 pillHit指针:newTap会覆盖987011标记tag,viewWithTag找不到 */
    double cardW, px0, anchorW, anchorH, neckH, bodyH;
    double anchorDy, coverDy;   /* 相对主体底:锚点顶偏移(空隙)/衔接起点偏移恒0 */
    int quickAnchor;            /* 锚点是快捷栏工具按钮:衔接按钮顶部,不衔接消息框 */
} CtlCard;
/* 所有控件衔接人字小尖角(2026-12-26 00:32用户定,00:48三图定版):
   别搞特殊形状。主体位置先定:最高/最低点固定,主体底边停在
   快捷栏工具按钮上方留空隙(见CTL_GAP_H),不盖快捷栏整行、
   不贴按钮顶;然后在空隙里做衔接——主体底边向下伸一小块,
   对着下面椭圆按钮的那一头收窄成一个小尖角,尖角中心刚好
   对准按钮顶部中心,桥接空隙,两边斜收像「人」字。快捷按钮
   与+按钮同一套形状,不再分大括号软尖/凹形熔接两种特殊形状。
   衔接液态玻璃颜色和展开控件一样(00:33用户定):小尖是同一块
   ctlGlassCard 玻璃的轮廓伸出,不另加底色/霜面/描边。 */
/* 衔接仍指向消息框/+根因(2026-12-26 00:41真机截图00:40):旧版靠
   anchorH<=34+anchorTop落在quickTop附近的几何猜测判快捷锚点,锚点
   一旦回退成+按钮(40x40,输入框内)或几何对不上就走盖满快捷栏行+
   尖伸到输入框那条路;且ctlConnectedCard算出的quickAnchor从未赋给
   st->quickAnchor(memset后恒0),盖栏霜面永远加。改身份判定:锚点
   父视图就是快捷栏本身才算快捷工具按钮,不猜尺寸/位置。 */
static int ctlAnchorIsQuick(id_t anchor) {
    return anchor && g_dbQuickBar &&
           m0(anchor, "superview") == g_dbQuickBar;
}
static double ctlClampD(double v, double lo, double hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}
static double ctlTipH(double coverDy, double anchorDy, double anchorH) {
    /* 空隙衔接(00:48三图定版):尖从主体底边(coverDy=0)向下桥接
       空隙,尖底只叠入锚点按钮顶部CTL_TIP_OVERLAP=2.5熔接收住
       (00:54:叠入8双层玻璃+按钮顶高光横穿尖部像插进去),绝不
       伸过按钮底边碰消息框。快捷按钮:空隙anchorDy=18,尖长20.5。
       钳制20-84只防快捷锚点异常;非快捷锚点根本不走本函数(见下)。 */
    (void)anchorH;
    double want = anchorDy - coverDy + CTL_TIP_OVERLAP;
    return ctlClampD(want, 20.0, 84.0);
}
/* 衔接还有白色插入尖根因(2026-12-26 01:03真机截图01:02):图片不在
   快捷栏(栏里只有发送ID库/快捷短语),从+面板打开时dbQuickToolAnchor
   回退+按钮,主体底到+顶空隙67,旧代码不分锚点无条件ctlTipH=
   67+2.5=69.5生成白色长尖伸到+/发送ID库。定版:只有从快捷栏工具
   按钮打开的控件才做人字小尖衔接该按钮顶部;从+面板打开/工具不在
   快捷栏/锚点回退+时不做衔接尖(同+面板无衔接),主体位置空隙不变,
   卡高=主体高,只是一块圆角液态玻璃。 */
static double ctlTipHFor(int quickAnchor, double coverDy, double anchorDy,
                         double anchorH) {
    /* 移植禁区:衔接模糊/圆角保留 sixai 原样,不移植 build179 去尖 */
    return quickAnchor ? ctlTipH(coverDy, anchorDy, anchorH) : 0.0;
}
static double ctlCoverCardH(int quickAnchor, double bodyH, double coverDy,
                            double anchorDy, double anchorH, double cardW,
                            double px0, double anchorW) {
    (void)cardW; (void)px0; (void)anchorW;
    return bodyH + coverDy +
           ctlTipHFor(quickAnchor, coverDy, anchorDy, anchorH);
}
static id_t ctlJunctionPath(double cardW, double bodyH, double coverDy,
                            double anchorDy, double px0, double anchorW,
                            double anchorH, double cardH) {
    (void)anchorDy; (void)anchorH;
    id_t path = m0(K("UIBezierPath"), "bezierPath");
    if (!path) return NULL;
    #define JP_MOVE(x, y) ((void (*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(path, S("moveToPoint:"), (CGPoint_t){x, y})
    #define JP_LINE(x, y) ((void (*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(path, S("addLineToPoint:"), (CGPoint_t){x, y})
    #define JP_QUAD(x, y, cx, cy) ((void (*)(id_t, SEL_T, CGPoint_t, CGPoint_t))objc_msgSend)(path, S("addQuadCurveToPoint:controlPoint:"), (CGPoint_t){x, y}, (CGPoint_t){cx, cy})
    #define JP_CURVE(x, y, a, b, c, d) ((void (*)(id_t, SEL_T, CGPoint_t, CGPoint_t, CGPoint_t))objc_msgSend)(path, S("addCurveToPoint:controlPoint1:controlPoint2:"), (CGPoint_t){x, y}, (CGPoint_t){a, b}, (CGPoint_t){c, d})
    double R = CE_MODAL_RADIUS, Rb = 26.0;
    double coverY = bodyH + coverDy;
    double cx = px0 + anchorW / 2.0;          /* 尖角对准按钮中心 */
    double tipY = cardH;                       /* 人字尖底 */
    double tipH = tipY - coverY; if (tipH < 8.0) tipH = 8.0;
    /* 小尖基宽:随按钮宽收窄,钳制38-52,别搞特殊形状 */
    double half = ctlClampD(anchorW * 0.28, 19.0, 26.0);
    double xR = cx + half; if (xR > cardW - Rb) xR = cardW - Rb;
    double xL = cx - half; if (xL < Rb) xL = Rb;
    double rTip = 9.0;                         /* 尖角圆润熔接按钮顶,不要太尖不显插入 */
    JP_MOVE(R, 0); JP_LINE(cardW - R, 0); JP_QUAD(cardW, R, cardW, 0);
    JP_LINE(cardW, coverY - Rb); JP_QUAD(cardW - Rb, coverY, cardW, coverY);
    JP_LINE(xR, coverY);
    /* 人字右斜边:肩部微凹收窄到尖角右侧 */
    JP_CURVE(cx + rTip, tipY - rTip,
             xR - half * 0.30, coverY + tipH * 0.16,
             cx + half * 0.34, tipY - tipH * 0.42);
    JP_QUAD(cx - rTip, tipY - rTip, cx, tipY + rTip * 0.6);
    /* 人字左斜边:尖角左侧斜收回底边 */
    JP_CURVE(xL, coverY,
             cx - half * 0.34, tipY - tipH * 0.42,
             xL + half * 0.30, coverY + tipH * 0.16);
    JP_LINE(Rb, coverY);
    JP_QUAD(0, coverY - Rb, 0, coverY);
    JP_LINE(0, R); JP_QUAD(R, 0, 0, 0); v0(path, "closePath");
    #undef JP_MOVE
    #undef JP_LINE
    #undef JP_QUAD
    #undef JP_CURVE
    return path;
}
static void ctlShapeApply(CtlCard *st, id_t card, double bodyH) {
    if (!st || !card) return;
    st->bodyH = bodyH;
    double cardW = st->cardW;
    /* 只有快捷栏工具按钮打开才衔接:非快捷卡高=主体高、无尖 */
    double cardH = ctlCoverCardH(st->quickAnchor, bodyH, st->coverDy,
                                 st->anchorDy, st->anchorH, cardW,
                                 st->px0, st->anchorW);
    CGRect_t cf = frameOf(card);
    double bottom = cf.origin.y + cf.size.h;
    vR(card, "setFrame:", RECT(cf.origin.x, bottom - cardH, cardW, cardH));
    if (st->quickAnchor) {
        id_t path = ctlJunctionPath(cardW, bodyH, st->coverDy, st->anchorDy,
                                    st->px0, st->anchorW, st->anchorH, cardH);
        if (path) {
            id_t shape = m0(m0(K("CAShapeLayer"), "alloc"), "init");
            if (shape) {
                vR(shape, "setFrame:", RECT(0, 0, cardW, cardH));
                v1(shape, "setPath:", m0(path, "CGPath"));
                id_t cl = m0(card, "layer");
                if (cl && respondsTo(cl, "setMask:")) v1(cl, "setMask:", shape);
                v0(shape, "release");   /* alloc/init +1,setMask 已 retain */
            }
        }
    } else {
        /* 无衔接尖:清掉轮廓mask,ctlGlassCard自带圆角32就是整卡形状 */
        id_t cl = m0(card, "layer");
        if (cl && respondsTo(cl, "setMask:")) v1(cl, "setMask:", NULL);
    }
    /* 空隙衔接:不盖快捷栏整行、无盖栏霜面,空隙两侧透出背景与按钮 */
    id_t pillLab = mLong(card, "viewWithTag:", 987010L);
    if (pillLab) vR(pillLab, "setFrame:",
                    RECT(st->px0, bodyH + st->anchorDy, st->anchorW, st->anchorH));
    id_t pillHit = st->pillHit;
    if (pillHit && m0(pillHit, "superview") == card) {
        if (st->quickAnchor) {
            /* 人字小尖命中区只留尖部一带,不挡主体底部内容 */
            double hitY = bodyH + st->coverDy - 10.0;
            vBool(pillHit, "setHidden:", 0);
            vR(pillHit, "setFrame:",
               RECT(st->px0, hitY, st->anchorW, cardH - hitY));
        } else vBool(pillHit, "setHidden:", 1);  /* 无尖不留隐形命中区 */
    }
}
static int g_ctlAvatarYield = 0;   /* build335 切换AI头像退让中,展开顶可到titleY+60 */
static int ctlConnectedCard(CtlCard *st, id_t anchor, const char *label,
                            int bgTag, int closeTag, double wantBodyH) {
    if (!st) return 0;
    memset(st, 0, sizeof(*st));   /* 每工具独立状态,不共用 */
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    /* build335 自适应:宽封顶560居中(横屏/大屏不铺满压原生控件),
       窄屏 W-24;通用宿主下方同心分支覆盖为 W-8 */
    double cardW = ctlCardW(); if (cardW > 560.0) cardW = 560.0;
    double cardX = (W - cardW) / 2.0;
    double bodyH = wantBodyH > 0 ? wantBodyH : ctlBodyH();
    double anchorX = W / 2.0 - 55.0, anchorTop = H - 210.0;
    double anchorW = 110.0, anchorH = 40.0;
    int anchorIsQuick = ctlAnchorIsQuick(anchor);
    if (anchor && respondsTo(anchor, "window") && m0(anchor, "window")) {
        CGRect_t af = frameOf(anchor);
        CGRect_t wr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            anchor, S("convertRect:toView:"), RECT(0, 0, af.size.w, af.size.h),
            m0(anchor, "window"));
        if (wr.size.w > 0 && wr.size.h > 0) {
            anchorX = wr.origin.x; anchorTop = wr.origin.y;
            anchorW = wr.size.w; anchorH = wr.size.h;
        }
    } else if (anchorIsQuick && g_dbQuickBar) {
        /* 按钮还在快捷栏里但window暂空(页面切换/重建间隙):按栏框+
           按钮框-横滚偏移算位置,不回退+按钮指向消息框 */
        CGRect_t af = frameOf(anchor), qf = frameOf(g_dbQuickBar);
        CGPoint_t off = contentOffsetOf(g_dbQuickBar);
        anchorX = qf.origin.x + af.origin.x - off.x;
        anchorTop = qf.origin.y + af.origin.y;
        anchorW = af.size.w; anchorH = af.size.h;
    }
    /* 控件位置先定(00:48三图定版):主体最高/最低点固定,主体底边
       =快捷栏顶-CTL_GAP_H(快捷栏顶上方16),与按钮顶留18空隙 */
    double quickTop = anchorTop - (anchorIsQuick ? frameOf(anchor).origin.y : 51.0);
    if (!anchorIsQuick && g_dbQuickBar && m0(g_dbQuickBar, "window")) {
        CGRect_t qf = frameOf(g_dbQuickBar);
        CGRect_t qr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_dbQuickBar, S("convertRect:toView:"),
            RECT(0, 0, qf.size.w, qf.size.h), m0(g_dbQuickBar, "window"));
        if (qr.size.h > 0) quickTop = qr.origin.y;
    }
    /* 两行下沉(2026-12-26 02:20用户选方案3):第二行按钮展开时主体
       底边停在该行按钮上方18空隙,人字尖只桥接这一段,不穿过第一行;
       第一行同旧口径(quickTop-16);非快捷锚点停整个快捷栏上方 */
    double bodyBottom = anchorIsQuick ? anchorTop - (CTL_GAP_H + 2.0)
                                      : quickTop - CTL_GAP_H;
    if (g_dbSheetToolBottom > 0 && !anchorIsQuick)
        bodyBottom = g_dbSheetToolBottom;   /* 空栏面板进工具:底边=面板底边 */
    if (g_curDockTab != 2) bodyBottom = H - 116.0;   /* 2.5:维护/我的页打开停dock上方,不借Claude快捷栏几何 */
    if (g_dbGenHostOn) bodyBottom = H - 102.0 + CE_DOCK_H; /* build343 右展开底=dock底不低于dock最低点 */
    if (bodyBottom < 304.0 && g_dbKbH <= 0) bodyBottom = H - 232.0; /* switchlist.geom 快捷栏几何失效回退;键盘升起时底边真上移不回退压快捷栏 */
    /* build401 网页界面在前:原生锚点几何是网页下的旧快捷栏,不可信;
       面板底边停网页输入栏上方(输入顶约H-176),不压输入栏/Dock;
       网页点附件已先收快捷栏,故不压快捷栏 */
    if (g_dbWebVisible && !g_dbGenHostOn) bodyBottom = H - 196.0;
    /* build335 避让原生控件:顶不压头像+状态胶囊(contentTop=
       titleY+134;切换AI头像已退让时 g_ctlAvatarYield 放行到
       titleY+60 同网页版),底不压快捷栏/输入栏(bodyBottom 已按
       锚点行/快捷栏顶-16);空间不足缩高不重叠,不再240下限硬撑 */
    double topLimit = (g_curDockTab == 2 && !g_dbGenHostOn)
        ? ceHeaderTitleY(H) + (g_ctlAvatarYield ? 60.0 : 134.0)
        : ceSafeTop() + 8.0;
    if (bodyBottom > H - 116.0 && g_curDockTab != 2) bodyBottom = H - 116.0;
    double cardY = bodyBottom - bodyH;
    if (cardY < topLimit) { cardY = topLimit; bodyH = bodyBottom - cardY; }
    if (bodyH < 120.0) bodyH = 120.0;   /* 极端小高保可滚,不再上顶重叠 */
    if (g_dbGenHostOn) {
        /* ai.db103 通用列表展开顶对齐覆盖:展开卡向下覆盖列表,
           锚点仍是通用行,展开/缩回动画不变。
           build335 同心:列表卡 x12/w=W-24/顶listTop(150/166)/底H-130
           圆角24,展开卡圆角32,差8;展开卡四边外扩8(x4/w=W-8/
           顶listTop-8/底H-122)使内外圆弧同心,圆角数值不动 */
        double listTop = ceGenListTop(H);
        double maxH = (H - 102.0 + CE_DOCK_H) - (listTop - 8.0); /* build343 展开自适应底钳dock底 */
        if (bodyH > maxH) bodyH = maxH;
        if (bodyH < 120.0) bodyH = 120.0;   /* 横屏小高缩高不压dock */
        cardX = 4.0; cardW = W - 8.0;
        cardY = listTop - 8.0;
        bodyBottom = cardY + bodyH;
    }
    double px0 = anchorX - cardX;
    if (px0 < 0) px0 = 0;
    if (px0 + anchorW > cardW) px0 = cardW - anchorW;
    double anchorDy = anchorTop - bodyBottom;   /* 空隙高度:快捷18/+67 */
    /* 空隙里衔接(00:48):衔接起点=主体底边(coverDy=0),人字小尖
       向下桥接空隙对准按钮顶部中心;不盖快捷栏整行、不贴按钮顶、
       不伸到消息框。只有快捷栏工具按钮打开才衔接(01:03定版):
       从+面板打开/不在快捷栏/回退+不做衔接尖,主体位置空隙不变。 */
    int quickAnchor = anchorIsQuick;   /* sixai:身份判定,不再几何猜测(禁区) */
    double coverDy = 0.0;
    double cardH = ctlCoverCardH(quickAnchor, bodyH, coverDy, anchorDy,
                                 anchorH, cardW, px0, anchorW);
    id_t mask = dbModalMaskClear(bgTag);   /* 不压暗背景 */
    if (!mask) return 0;
    v1Long(mask, "setTag:", 987020L);   /* build335 展开层标记:布局提原生控件后把展开层提回其上 */
    id_t card = ctlGlassCard(mask, cardX, cardY, cardW, cardH);
    st->mask = mask; st->card = card; st->anchor = anchor;
    st->cardW = cardW; st->anchorW = anchorW; st->anchorH = anchorH;
    st->neckH = CTL_NECK_H; st->bodyH = bodyH; st->px0 = px0;
    st->anchorDy = anchorDy; st->coverDy = coverDy;
    st->quickAnchor = quickAnchor;   /* 旧版漏赋值恒0:盖栏霜面永远加 */
    /* 空隙衔接:不盖快捷栏整行、无盖栏霜面,空隙两侧透出背景与按钮 */
    id_t pillLab = newLabel(card, px0, bodyH + anchorDy, anchorW, anchorH,
                            anchorW > 60.0 ? label : "＋",
                            anchorW > 60.0 ? 13.0 : 20.0, 0.26, ceAccent());
    if (pillLab) {
        v1Long(pillLab, "setTag:", 987010L);
        v1Long(pillLab, "setTextAlignment:", 1);
        vBool(pillLab, "setUserInteractionEnabled:", 0);
        /* 人字小尖(00:32):底部只留玻璃小尖对准按钮,不复刻按钮文字,
           真按钮在空隙下,复刻会留空白底带或压住尖角 */
        vBool(pillLab, "setHidden:", 1);
    }
    if (quickAnchor) {   /* 无尖不建尖部命中区,不挡主体底部内容 */
        id_t pillHit = initFrame(C("UIButton"),
                                 RECT(px0, bodyH, anchorW, cardH - bodyH));
        if (respondsTo(pillHit, "setConfiguration:"))
            v1(pillHit, "setConfiguration:", NULL);
        v1(pillHit, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        newTap(pillHit, "doMuse:", closeTag);   /* 点连着的按钮收起;db115存指针不靠tag标记 */
        st->pillHit = pillHit;
        v1(card, "addSubview:", pillHit);
    }
    ctlShapeApply(st, card, bodyH);
    crumbLog("连体控件 %s anchor=%.0f,%.0f %.0fx%.0f bodyTop=%.0f bodyBottom=%.0f bodyH=%.0f quickAnchor=%d gapH=%.0f tipH=%.0f cardBottom=%.0f 控件位置固定 空隙衔接 人字小尖角桥接空隙 衔接快捷栏按钮顶部 不盖快捷栏整行 不衔接消息框 不压暗 独立状态",
             label, anchorX, anchorTop, anchorW, anchorH, cardY, bodyBottom,
             bodyH, quickAnchor, anchorDy,
             ctlTipHFor(quickAnchor, coverDy, anchorDy, anchorH),
             cardY + cardH);
    return 1;
}
static void dbDialogShow(const char *title, const char *body, const char *b1,
                         const char *b2, int danger, void (^cb)(int)) {
    if (g_dbDlgMask && g_dbDlgQN < 4) {
        DbDlgQ *q = &g_dbDlgQueue[g_dbDlgQN++];
        q->t = dbDup(title ? title : ""); q->b = dbDup(body ? body : "");
        q->b1 = dbDup(b1 ? b1 : "确定"); q->b2 = b2 ? dbDup(b2) : NULL;
        q->danger = danger;
        q->cb = cb ? (void (^)(int))_Block_copy(cb) : NULL;
        crumbLog("弹窗排队 title=%s q=%d", title ? title : "", g_dbDlgQN);
        return;
    }
    if (!g_dbDlgKeepKb) dismissKeyboard();   /* beta1切换确认不收键盘,关着也不弹 */
    if (g_dbDlgMask) { fadeMaskOut(g_dbDlgMask); g_dbDlgMask = NULL; }
    if (g_dbDlgCb) { void (^oc)(int) = g_dbDlgCb; g_dbDlgCb = NULL; oc(0); _Block_release(oc); }   /* 队列满替换:旧回调以取消值调用,不堵容器/JS */
    g_dbDlgCb = cb ? (void (^)(int))_Block_copy(cb) : NULL;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h, cw = W - 56.0;
    double bodyH = dbMeasureH(body, cw - 40, 13.5);
    if (bodyH > H - 320.0) bodyH = H - 320.0;
    double cardH = 62.0 + bodyH + 82.0;
    id_t mask = dbModalMask(2402);
    if (!mask) {
        if (g_dbDlgCb) { void (^c)(int) = g_dbDlgCb; g_dbDlgCb = NULL;
                         c(0); _Block_release(c); }
        return;
    }
    g_dbDlgMask = mask;
    double dlgY = (H - cardH) / 2.0 - 20.0;
    if (g_dbDlgKeepKb && g_dbKbH > 0) {   /* beta1键盘保持时卡居中于键盘上方可见区,不跑偏不被盖 */
        dlgY = (H - g_dbKbH - cardH) / 2.0;
        if (dlgY < 70.0) dlgY = 70.0;
    }
    id_t card = ctlGlassCard(mask, (W - cw) / 2.0, dlgY, cw, cardH); /* ai.txtpreview 下载框圆角液态玻璃与预览一致 CE_MODAL_RADIUS */
    newLabel(card, 20, 22, cw - 40, 28, title ? title : "", 17.5, 0.36, ceInk());
    if (dbMeasureH(body, cw - 40, 13.5) > bodyH + 4) {
        id_t tv = initFrame(C("UITextView"), RECT(20, 60, cw - 40, bodyH));
        v1(tv, "setText:", ns(body ? body : ""));
        v1(tv, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 13.5, 0.06));
        v1(tv, "setTextColor:", ceMuted());
        v1(tv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(tv, "setEditable:", 0);
        v1(card, "addSubview:", tv);
    } else {
        id_t bl = newLabel(card, 20, 60, cw - 40, bodyH, body ? body : "",
                           13.5, 0.06, ceMuted());
        vBool(bl, "setAdjustsFontSizeToFitWidth:", 0);
    }
    /* build335 同心:钮圆角18/卡32差14,左右底 inset 均14
       (声明高46实际36居中,y=cardH-55 时实际底 inset14) */
    double bw = b2 ? (cw - 38.0) / 2.0 : cw - 28.0;
    if (b2) {
        id_t cancel = btnGhost(b2, RECT(14, cardH - 55, bw, 46), 15.5);
        newTap(cancel, "doMuse:", 2401);
        v1(card, "addSubview:", cancel);
    }
    id_t ok = danger ? btnDanger(b1 ? b1 : "确定",
                                 RECT(b2 ? 24 + bw : 14, cardH - 55, bw, 46), 15.5)
                     : btnPrimary(b1 ? b1 : "确定",
                                  RECT(b2 ? 24 + bw : 14, cardH - 55, bw, 46), 15.5);
    newTap(ok, "doMuse:", 2400);
    v1(card, "addSubview:", ok);
    /* 确认弹窗恒最顶层:菜单面板每轮布局提回最顶会把弹窗压到底层
       (21:05真机偶尔底层显示);zPosition+提层双保险,布局侧再提一次 */
    { id_t ml = m0(mask, "layer");
      if (ml && respondsTo(ml, "setZPosition:")) mD(ml, "setZPosition:", 9999.0);
      id_t sup = m0(mask, "superview");
      if (sup) v1(sup, "bringSubviewToFront:", mask); }
    g_anchorValid = 0; g_anchorRectValid = 0;   /* 确认弹窗居中轻弹,不从长按行整框飞入与菜单退场抢帧卡屏 */
    presentModal(mask, card, NULL);
}
static void dbDialogDone(int result) {
    if (!g_dbDlgMask && !g_dbDlgCb) return;   /* 退场中连点不叠层不重复回调 */
    if (g_dbDlgMask) { fadeMaskOut(g_dbDlgMask); g_dbDlgMask = NULL; }
    void (^cb)(int) = g_dbDlgCb; g_dbDlgCb = NULL;
    if (cb) { cb(result); _Block_release(cb); }
    if (!g_dbDlgMask && g_dbDlgQN > 0) {
        DbDlgQ q = g_dbDlgQueue[0];
        memmove(&g_dbDlgQueue[0], &g_dbDlgQueue[1],
                sizeof(DbDlgQ) * (g_dbDlgQN - 1));
        g_dbDlgQN--;
        dbDialogShow(q.t, q.b, q.b1, q.b2, q.danger, q.cb);
        if (q.cb) _Block_release(q.cb);
        free(q.t); free(q.b); free(q.b1); free(q.b2);
        return;
    }
    if (g_dbJustJumped) { g_dbJustJumped = 0; g_dbDlgKeepKb = 0; return; }  /* 刚跳IconPack退后台,不抢焦点 */
    if (g_dbDlgKeepKb) {   /* beta1切换确认取消/确定:只在键盘本来升着时还光标,关着绝不弹 */
        g_dbDlgKeepKb = 0;
        dbInputRestoreCursorMode("切换助手确认关闭", 0);
        return;
    }
    dbInputRestoreCursor("弹窗关闭");   /* 光标不丢失:弹窗收键盘后还焦点 */
}
static void dbMenuShow(const char *title, const char **items, int n,
                       void (^cb)(int)) {
    if (g_dbMenuMask) { fadeMaskOut(g_dbMenuMask); g_dbMenuMask = NULL; }
    if (g_dbMenuCb) {   /* 被新菜单顶掉:旧回调以取消收尾,不漏不悬空 */
        void (^old)(int) = g_dbMenuCb; g_dbMenuCb = NULL;
        old(-1); _Block_release(old);
        if (g_dbMenuMask) { fadeMaskOut(g_dbMenuMask); g_dbMenuMask = NULL; }
    }
    g_dbMenuCb = cb ? (void (^)(int))_Block_copy(cb) : NULL;
    dismissKeyboard();
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h, cw = W - 40.0;
    if (n > 8) n = 8;
    double cardH = 58.0 + n * 54.0 + 66.0;
    double bottom = H - 118.0;
    if (cardH > bottom - 112.0) cardH = bottom - 112.0;
    id_t mask = dbModalMask(2409);
    if (!mask) {   /* 面板打不开也要回调取消,调用方释放拷贝不悬空 */
        void (^c)(int) = g_dbMenuCb; g_dbMenuCb = NULL;
        if (c) { c(-1); _Block_release(c); }
        return;
    }
    g_dbMenuMask = mask;
    id_t card = ctlGlassCard(mask, 20, bottom - cardH, cw, cardH); /* ai.txtpreview 长按菜单框圆角液态玻璃与预览一致 */
    newLabel(card, 20, 16, cw - 40, 28, title ? title : "选择操作", 17, 0.36, ceInk());
    for (int i = 0; i < n; i++) {
        id_t b = btnGhost(items[i], RECT(14, 56.0 + i * 54.0, cw - 28, 46), 15.5);
        newTap(b, "doMuse:", 2410 + i);
        v1(card, "addSubview:", b);
    }
    /* build335 同心:取消钮圆角18/卡32,左右底 inset14(声明42实际36) */
    id_t cancel = btnOutline("取消", RECT(14, cardH - 53, cw - 28, 42), 15);
    newTap(cancel, "doMuse:", 2409);
    v1(card, "addSubview:", cancel);
    presentModal(mask, card, NULL);
}
static void dbMenuDone(int idx) {
    if (g_dbMenuMask) { fadeMaskOut(g_dbMenuMask); g_dbMenuMask = NULL; }
    void (^cb)(int) = g_dbMenuCb; g_dbMenuCb = NULL;
    if (cb) { cb(idx); _Block_release(cb); }
    dbInputRestoreCursor("菜单关闭");   /* 光标不丢失 */
}
/* ---------- + 附件面板(抄微信,2026-12-25 用户定) ----------
   点 + 出面板:4 列网格、每页 2 行 8 格、横滑分页+页点,白圆角方块+
   深灰图标+下方灰字(微信样式)。
   挪上来连着+按钮不压暗(2026-12-25 23:19用户定):面板不再贴底全宽
   压住 dock/输入栏,主体挪到快捷栏上方,同图片窗口液态玻璃控件——
   单控件连体形状,玻璃块下伸一小块收窄成人字小尖角对准+按钮,
   连接处无间隙;mask 透明不压暗背景,点背景/再点+关闭。
   格子全接现有真实功能,不做空壳:照片/拍摄/视频/文件/图片/发送ID库/
   快捷短语 | 下载管理/每日推荐/切换助手/云电脑/历史对话/清除对话。
   语音输入已删(2026-12-26 01:22用户定):面板/快捷栏不再放该项,
   下标7保留占位防已存快捷栏顺序错位,存量顺序加载时清掉该项;
   输入栏麦克风与系统键盘听写不受影响。
   左上角菜单只保留 AI 切换,其他功能全部移到面板(2026-12-25 23:30用户定):
   每日推荐/下载管理本就在面板,历史对话/清除对话本次一并搬入(追加末尾,
   旧快捷栏顺序下标 0-11 不变)。 */
#define DB_SHEET_N 19
#define DB_SHEET_PAGE_N 8
static const char *kSheetLabels[DB_SHEET_N] = {"照片", "拍摄", "视频", "文件",
    "图片", "发送ID库", "快捷短语", "",   /* 7=已删语音输入占位 */
    "下载管理", "每日推荐", "切换助手", "云电脑", "历史对话", "清除对话",
    "失效扫描", "", "抠图换背景", "清空编辑", "换背景"};   /* 14=失效扫描 15=已删线路管理占位 16=抠图换背景 17=清空编辑 18=build278 Chat换背景(右卡) */
static const char *kSheetQuickLabels[DB_SHEET_N] = {"照片", "拍摄", "视频", "文件",
    "图片", "发送 ID 库", "快捷短语", "",
    "下载管理", "每日推荐", "切换助手", "云电脑 关", "历史对话", "清除对话",
    "失效扫描", "", "抠图换背景", "清空编辑", "Chat 背景"};
/* 面板显示序:切换助手(10)只在左上角、语音输入(7)已删,面板都不放格;
   真实下标保留,已存快捷栏顺序不因删格错位 */
/* 照片(0)/云电脑(11)面板移除(2026-12-26 02:51用户定):云电脑挪右上角。
   面板顺序用户按编号定(2026-12-26 02:58-03:00):5421 / 379 10 / 8 6 失效扫描,
   即发送ID库 图片 视频 拍摄 / 文件 下载管理 历史对话 清除对话 /
   每日推荐 快捷短语 失效扫描,每行4个换行。只加失效扫描不加切换助手/
   导出日志(不要冗余)。真实下标不变,已存快捷栏顺序不因重排错位。 */
#define DB_SHEET_SHOW_N 8
static const int kSheetShow[DB_SHEET_SHOW_N] = {5, 4, 2, 1, 3, 13, 6, 17}; /* ai.db78 重复功能去重:下载/每日/线路/抠图只在通用,+面板不重复保留 */
/* ai.db78 通用只有下载管理+7每日推荐+9线路管理+10抠图换背景,其余从通用删
   (功能本身在快捷栏/+面板保留);四项重复去重:+面板/快捷栏不再保留 */
#define DB_GEN_SHOW_N 4
static const int kGenShow[DB_GEN_SHOW_N] = {8, 9, 16, 18}; /* 右卡通用四项:下载管理/每日推荐/抠图换背景/Chat换背景(线路管理已删) */
static const char *kSheetSyms[DB_SHEET_N] = {"photo", "camera.fill", "video.fill", "folder.fill",
    "photo.stack", "list.bullet.rectangle", "text.bubble", "",
    "arrow.down.circle", "sparkles", "person.2", "cloud",
    "clock.arrow.circlepath", "trash", "checkmark.shield", "", "person.crop.rectangle", "eraser.fill", "photo.on.rectangle"};
/* 快捷栏添加(2026-12-26 01:26用户定删中间水泡太卡):点「添加」直接
   勾选工具(原格不消失,可多选,按勾选先后顺序),点添加直接应用
   快捷栏顺序/删除并关面板;顺序存 SQLite KV。 */
static int g_dbQuickOrder[DB_SHEET_N] = {5, 4, 6};
static int g_dbQuickN = 3, g_dbQuickLoaded;
static id_t g_dbQuickBtns[DB_SHEET_N];
static int dbQuickHas(int idx) {
    for (int i = 0; i < g_dbQuickN; i++) if (g_dbQuickOrder[i] == idx) return 1;
    return 0;
}
static void dbQuickToolsSave(void);
static void dbQuickToolsLoad(void) {
    if (g_dbQuickLoaded) return;
    g_dbQuickLoaded = 1;
    long len = 0;
    char *txt = storeKvGet("quick_bar", "tools", &len);
    if (!txt) return;   /* 没存过:默认四件 */
    int order[DB_SHEET_N], n = 0;
    for (char *q = txt; *q && n < DB_SHEET_N; ) {
        char *q0 = q;
        long v = strtol(q, &q, 10);
        if (q == q0) { q++; continue; }   /* "-"/垃圾字节 strtol 不前进,强制推进防死循环 */
        if (v >= 0 && v < DB_SHEET_N && v != 10 && v != 7 && v != 0 && v != 11 && v != 8 && v != 9 && v != 15 && v != 16 && v != 18 && v != 14 && v != 12 /* ai.db78 重复去重旧快捷栏四项清掉 */ /* ai.db14 历史旧快捷栏清掉 */) {  /* 2.5:下载管理/失效扫描已迁页,旧快捷栏清掉 */   /* 切换助手只在左上角、语音输入已删,旧快捷栏里的这两项清掉 */
            int dup = 0;
            for (int i = 0; i < n; i++) if (order[i] == (int)v) dup = 1;
            if (!dup) order[n++] = (int)v;
        }
        while (*q && (*q < '0' || *q > '9') && *q != '-') q++;
    }
    int hadTxt = txt[0] != 0;
    free(txt);
    /* 存过非空但全被去重过滤(旧版四项8/9/16/18等)剩0:恢复默认
       三件并落盘,不然快捷栏永远空着打不开(445日志n=0反复);
       真删光存的是空串,认账不复活 */
    if (n == 0 && hadTxt) {
        order[0] = 5; order[1] = 4; order[2] = 6; n = 3;
        memcpy(g_dbQuickOrder, order, sizeof(int) * n); g_dbQuickN = n;
        dbQuickToolsSave();
        crumbLog("快捷栏存档全被过滤,恢复默认 n=%d", n);
        return;
    }
    memcpy(g_dbQuickOrder, order, sizeof(int) * n); g_dbQuickN = n;
}
static void dbQuickToolsSave(void) {
    char buf[96]; int w = 0;
    for (int i = 0; i < g_dbQuickN; i++)
        w += snprintf(buf + w, sizeof(buf) - w, "%s%d", i ? "," : "", g_dbQuickOrder[i]);
    if (g_store) ids_kv_set(g_store, "quick_bar", "tools", buf, (unsigned long)w);
}
/* 快捷工具展开动画按控件位置判断(2026-12-25 23:45用户定):
   按钮位置会因添加顺序不同而改变,入场/衔接颈部/退场每次都现查
   该工具当前在快捷栏的按钮整框,不存打开时旧位置、不固定锚+;
   工具不在快捷栏才锚+;横滚时先把目标按钮滚进可见区再量位置,
   防锚到屏外。关闭时同样现查:顺序/云电脑显隐/重建后位置变了,
   退场缩回新位置。 */
/* 快捷栏两行下沉(2026-12-26 02:20用户选方案3):按钮太多太长不协调,
   超一行(每行4个)自动排第二行,高度随行数长(1行36/2行74/3行112),
   底边固定在输入框上方、向上长高,不再整排横滑。按钮等宽按屏宽算
   满4列(393屏约86.8宽),全部可见不用滚动跟随。 */
#define DB_QUICK_COLS 4
#define DB_QUICK_ROW_H 34.0   /* build272 整体瘦:快捷行38->34 */
static int g_dbQuickRows = 1, g_dbQuickCloudVis;
static int g_dbSheetQuickLifted; static double g_dbSheetQuickLiftY;
double daToggleReserveW(void);   /* build176 开关进快捷栏行最前占宽(无开关0) */
static void daToggleCapsulesRefresh(void); /* build176 开关胶囊(36b) */
/* build228 胶囊整体缩放适配:开关与功能胶囊同比例,布局算定后提交,
   开关刷新按此定宽;拖动预览只算 pending 不提交,防开关跟预览跳 */
static double g_dbQuickScale = 1.0, g_dbQuickScalePending = 1.0;
double log(double);   /* build228 无 math.h,同 01 手写声明口径 */
static double dbQuickBarHForRows(int rows) {
    if (rows < 1) rows = 1;
    double s272 = ceSlimScale272(g_dbPageW);
    return (36.0 + (rows - 1) * 34.0) * s272; /* build272 瘦+等比:胶囊30行34 */
}
/* ai.p10 每颗快捷胶囊按文字实测宽自适应,横向一行排布(豆包手机版快捷栏形态) */
static double g_dbQuickChipW[DB_SHEET_N];
static double g_dbQuickTextWv[DB_SHEET_N]; /* build228 文字实测宽:缩放下限=文字+18,不切字 */
static double dbQuickTextW(id_t btn, const char *fallback) {
    double w = 0;
    id_t tl = (btn && respondsTo(btn, "titleLabel")) ? m0(btn, "titleLabel") : NULL;
    if (tl && respondsTo(tl, "text") && respondsTo(tl, "font")) {
        id_t t = m0(tl, "text");
        id_t f = m0(tl, "font");
        if (t && f && respondsTo(t, "sizeWithAttributes:")) {
            id_t attrs = m0(K("NSMutableDictionary"), "dictionary");
            if (attrs) {
                m2(attrs, "setObject:forKey:", f, ns("NSFont"));
                CGSize_t sz = ((CGSize_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
                    t, S("sizeWithAttributes:"), attrs);
                if (sz.w > 0) w = sz.w;
            }
        }
    }
    if (w <= 0 && fallback) w = (double)strlen(fallback) * 12.0; /* 实测失败兜底 */
    return w;
}
static double dbQuickChipWidthOf(int idx) {
    if (idx < 0 || idx >= DB_SHEET_N) return 88.0;
    return g_dbQuickChipW[idx] > 0 ? g_dbQuickChipW[idx] : 88.0;
}
static double dbQuickBarHeight(void) {
    return dbQuickBarHForRows(g_dbQuickRows);
}
/* build228 快捷栏铺满换行(用户令):前面两个开关固定底行最前,
   其余胶囊贪心填排——一排必须铺满、胶囊整颗放得下(不切割、
   不越右缘)才往上一排移,装不下整颗上移。整体大小适配:开关
   与功能胶囊同比例缩放 0.78~1.00 逐档试排,取行数少、每排拉伸
   变形小、缩放离原尺寸近的一档;缩放下限=文字实测宽+18,文字
   不被切。每排定排后行尾空白按胶囊宽比例匀进各颗,整排右缘
   精确贴 W-14 铺满,不留行尾空白。输入可见 idx 序,输出每颗
   栏内 frame,返回总行数。布局/拖动预览/落点判定三处共口径。 */
static double dbQuickToggleWForScale(double s) {
    double tw = 110.0 * s;
    return tw < 84.0 ? 84.0 : tw;   /* 开关文字+内边距下限,不切字 */
}
static int daToggleCount(int idx);   /* build229 逐AI开关数(36b) */
static double dbQuickReserveForScale(double s) {
    return (dbQuickToggleWForScale(s) + 8.0) * daToggleCount(aiCurIdx());
}
static double dbQuickScaledW(int idx, double s) {
    double cw = dbQuickChipWidthOf(idx) * s;
    double tw = (idx >= 0 && idx < DB_SHEET_N) ? g_dbQuickTextWv[idx] : 0;
    double minW = tw > 0 ? tw + 18.0 : dbQuickChipWidthOf(idx) * 0.67 + 18.0;
    return cw < minW ? minW : cw;
}
/* 按缩放 s 贪心试排:输出每颗行号(0=底行)与缩放后宽,返回行数 */
static int dbQuickPackTry(int *vis, int vn, double W, double s,
                          int *rowOf, double *widths) {
    double right = W - 14.0;
    double cx = 14.0 + dbQuickReserveForScale(s);
    int row = 0, inRow = 0, maxRow = 0;
    for (int i = 0; i < vn; i++) {
        double cw = dbQuickScaledW(vis[i], s);
        if (inRow && cx + cw > right + 0.5) {
            row++; cx = 14.0; inRow = 0;   /* 本排已满,整颗往上移 */
        } else if (!inRow && row == 0 && cx > 14.5 &&
                   cx + cw > right + 0.5) {
            row = 1; cx = 14.0;   /* 底行开关后放不下整颗:上移不切割 */
        }
        if (cw > right - 14.0) cw = right - 14.0;   /* 单颗不越右缘 */
        widths[i] = cw;
        rowOf[i] = row;
        if (row > maxRow) maxRow = row;
        cx += cw + 8.0;
        inRow++;
    }
    return vn > 0 ? maxRow + 1 : 1;
}
static int dbQuickFlowFrames(int *vis, int vn, double W, CGRect_t *out) {
    double right = W - 14.0;
    if (vn <= 0) { g_dbQuickScalePending = 1.0; return 1; }
    /* 逐档试排选缩放:行数惩罚+各排拉伸变形(log^2)+缩放偏离 */
    double bestCost = 1e18, bestS = 1.0;
    int bestRows = 1;
    int rowOf[DB_SHEET_N];
    double widths[DB_SHEET_N];
    for (int si = 78; si <= 100; si++) {
        double s = si / 100.0;
        int tRow[DB_SHEET_N];
        double tW[DB_SHEET_N];
        int rows = dbQuickPackTry(vis, vn, W, s, tRow, tW);
        double reserve = dbQuickReserveForScale(s);
        double dist = 0;
        for (int r = 0; r < rows; r++) {
            double sum = 0; int n = 0;
            for (int i = 0; i < vn; i++)
                if (tRow[i] == r) { sum += tW[i]; n++; }
            if (!n) { dist += 0.5; continue; }   /* 底行空:开关行未铺满 */
            double cap = (r == 0 ? right - 14.0 - reserve : right - 14.0);
            double f = (cap - 8.0 * (n - 1)) / sum;
            if (f < 1.0) f = 1.0;
            double lg = log(f);
            dist += lg * lg;
        }
        double cost = 0.35 * (rows - 1) + dist + 1.2 * (1.0 - s) * (1.0 - s);
        if (cost < bestCost - 1e-9) {
            bestCost = cost; bestS = s; bestRows = rows;
            memcpy(rowOf, tRow, sizeof(int) * vn);
            memcpy(widths, tW, sizeof(double) * vn);
        }
    }
    g_dbQuickScalePending = bestS;
    double reserve = dbQuickReserveForScale(bestS);
    /* 每排拉伸铺满:行尾空白按宽比例匀进各颗,右缘精确贴 right */
    for (int r = 0; r < bestRows; r++) {
        double sum = 0; int n = 0, last = -1;
        for (int i = 0; i < vn; i++)
            if (rowOf[i] == r) { sum += widths[i]; n++; last = i; }
        if (!n) continue;
        double startX = r == 0 ? 14.0 + reserve : 14.0;
        double cap = right - startX;
        double f = (cap - 8.0 * (n - 1)) / sum;
        if (f < 1.0) f = 1.0;
        double cx = startX;
        for (int i = 0; i < vn; i++) {
            if (rowOf[i] != r) continue;
            double w = widths[i] * f;
            if (i == last) w = right - cx;   /* 末颗收口:整排精确铺满 */
            { double s272 = ceSlimScale272(g_dbPageW); out[i] = RECT(cx, 3.0 * s272 + (bestRows - 1 - r) * 34.0 * s272, w, 30.0 * s272); } /* build272 瘦+等比 */
            cx += w + 8.0;
        }
    }
    return bestRows;
}
static int dbQuickToolPos(int idx) {
    dbQuickToolsLoad();
    for (int i = 0; i < g_dbQuickN; i++)
        if (g_dbQuickOrder[i] == idx) return i;
    return -1;
}
static void dbQuickBarRebuild(void);
static void dbQuickEditSync(void);   /* ai.quickedit4 重建后恢复编辑态 */
static unsigned int g_dbQuickEditSelMask;
static unsigned int g_dbQuickEditPrevSelMask;
static unsigned int g_dbQuickEditPrevDragMask;   /* ai.quickdraglag 影子脏检查认拖动态变化 */   /* ai.quickabsorb 选中样式只在变化帧切,防每帧重建配置闪卡 */
/* 快捷栏跟随过渡(2026-12-26 01:31用户定):从面板点击已添加功能,
   且该功能在快捷栏未显示/未完全显示时,弹出控件界面时快捷栏工具
   按钮要跟随过渡动画滚动到完全显示,衔接尖对准它,不能闪屏卡顿。
   旧版dbQuickToolAnchor在控件打开那一帧setContentOffset瞬跳,整排
   按钮硬切一帧=闪屏。改动画滚动:面板点击时与面板退场同一帧起滚,
   时长=退场CE_ANIM_CLOSE+间隔0.04+控件入场CE_ANIM_OPEN,滚完正好
   控件展开到位;模型层contentOffset先落终态,控件建卡/入场锚点量到
   的就是按钮终位,人字尖对准终位、按钮滑到尖下收住。只动
   contentOffset合成器动画,不重建快捷栏/不重排按钮,不占主线程逐帧
   布局;已完全显示不滚。非面板路径(直达/关闭现查)同函数按入场
   时长跟随,不再瞬跳。 */
static int dbQuickBarRevealTool(int idx, double dur) {
    (void)dur;
    if (!g_dbQuickBar || idx < 0 || idx >= DB_SHEET_N) return 0;
    id_t btn = g_dbQuickBtns[idx];
    if (!btn || m0(btn, "superview") != g_dbQuickBar) return 0;
    if (idx != 11 && respondsTo(btn, "isHidden") &&
        ((int (*)(id_t, SEL_T))objc_msgSend)(btn, S("isHidden")))
        vBool(btn, "setHidden:", 0);   /* 非云电脑不该藏:显回 */
    /* 快捷栏跟随过渡(2026-12-26 01:31用户定)两行下沉后全部可见:
       不用滚动跟随,衔接尖直接对准按钮终位,已完全显示:不滚,
       不瞬跳不闪屏 */
    return 0;
}
static id_t dbQuickToolAnchor(int idx) {
    /* ai.db78 通用内展开锚通用行:子菜单从通用行展开缩回通用行,不锚中间快捷栏/+跨界面 */
    if (g_dbGenHostOn && g_dbGenHostAnchor &&
        (idx == 8 || idx == 9 || idx == 16 || idx == 18))
        return g_dbGenHostAnchor;
    if (idx < 0 || idx >= DB_SHEET_N || dbQuickToolPos(idx) < 0)
        return g_dbPlusBtn;   /* 不在快捷栏:从+面板打开,锚+ */
    id_t btn = g_dbQuickBtns[idx];
    if (!btn) {   /* 在快捷栏但按钮表丢了(重建间隙):重建再取,不回退+ */
        dbQuickBarRebuild();
        btn = g_dbQuickBtns[idx];
    }
    if (!btn || m0(btn, "superview") != g_dbQuickBar) {
        crumbLog("快捷工具锚点回退+ idx=%d btn=%d supIsQuick=%d",
                 idx, btn ? 1 : 0,
                 btn && m0(btn, "superview") == g_dbQuickBar ? 1 : 0);
        return g_dbPlusBtn;
    }
    if (idx != 11 && respondsTo(btn, "isHidden") &&
        ((int (*)(id_t, SEL_T))objc_msgSend)(btn, S("isHidden")))
        vBool(btn, "setHidden:", 0);   /* 非云电脑不该藏:显回,不回退+ */
    /* 跟随过渡不瞬跳(01:31):面板路径已在点击帧起滚(模型层已落
       终态,这里want==off不重滚);直达/关闭现查未滚过才按入场时长滚 */
    dbQuickBarRevealTool(idx, CE_ANIM_OPEN);
    crumbLog("快捷工具锚点现查 idx=%d pos=%d/%d 按当前按钮位置展开收回",
             idx, dbQuickToolPos(idx), g_dbQuickN);
    return btn;
}
static long dbSheetQuickTag(int idx) {
    switch (idx) {
        case 4: return 2263;    /* 参考图气泡(锚点=胶囊) */
        case 5: return 2260;    /* 发送 ID 库下拉 */
        case 6: return 24052;   /* 快捷短语 */
        case 8: return 24051;   /* 下载管理 */
        case 9: return 24050;   /* 每日推荐 */
        case 10: return 24053;  /* 切换助手 */
        case 11: return 24523;  /* 云电脑开关 */
        default: return 24600 + idx;
    }
}
static int g_dbChatLayoutDepth387; /* build387 布局重入守卫:嵌套趟跳过,外层续算 */
static void dbQuickBarLayout(int cloudVisible) {
    if (!g_dbQuickBar) return;
    g_dbQuickCloudVis = cloudVisible;
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    int vis[DB_SHEET_N], vn = 0;
    for (int i = 0; i < g_dbQuickN; i++) {
        int idx = g_dbQuickOrder[i];
        id_t b = g_dbQuickBtns[idx];
        if (!b) continue;
        int show = idx != 11 || cloudVisible;
        vBool(b, "setHidden:", show ? 0 : 1);
        if (show) vis[vn++] = idx;
    }
    /* build228 铺满换行:前两个开关固定底行最前,其余整排铺满才
       往上移,胶囊不切割;整体缩放适配,行尾空白匀进各颗 */
    CGRect_t frames[DB_SHEET_N];
    double prevScale = g_dbQuickScale;
    int rows = dbQuickFlowFrames(vis, vn, W, frames);
    g_dbQuickScale = g_dbQuickScalePending;   /* 提交缩放:开关同比例定宽 */
    if (rows != g_dbQuickRows || fabs(g_dbQuickScale - prevScale) > 0.005)
        crumbLog("快捷栏铺满适配 build228 rows=%d vn=%d scale=%.2f 每排铺满才上移 胶囊不切割 行尾空白匀",
                 rows, vn, g_dbQuickScale);
    double barH = dbQuickBarHForRows(rows);
    int hChanged = rows != g_dbQuickRows;
    g_dbQuickRows = rows;
    for (int i = 0; i < vn; i++) {
        /* build387 按压transform下setFrame反放大bounds,改bounds+center */
        vR(g_dbQuickBtns[vis[i]], "setBounds:", RECT(0,0,frames[i].size.w,frames[i].size.h));
        vPoint(g_dbQuickBtns[vis[i]], "setCenter:", (CGPoint_t){frames[i].origin.x+frames[i].size.w/2.0, frames[i].origin.y+frames[i].size.h/2.0});
    }
    vSize(g_dbQuickBar, "setContentSize:", (CGSize_t){W, barH});
    vBool(g_dbQuickBar, "setAlwaysBounceHorizontal:", 0);
    vBool(g_dbQuickBar, "setScrollEnabled:", 0);   /* build227 换行全显,不横滑 */
    vBool(g_dbQuickBar, "setShowsHorizontalScrollIndicator:", 0);
    vPoint(g_dbQuickBar, "setContentOffset:", (CGPoint_t){0, 0});
    if (hChanged) {
        /* 高度随行数长:底边不动向上长。抬升态底边贴面板卡顶-8,
           原位底边贴输入框上方;托盘/inset/网页窗由dbChatLayout重算。
           本函数被dbChatLayout经aiNativeLayout调用时高度已定格,
           嵌套重算一轮即收敛不递归 */
        CGRect_t bf = frameOf(g_dbQuickBar);
        if (bf.size.h > 0 && fabs(bf.size.h - barH) > 0.5) {
            double bottom = bf.origin.y + bf.size.h;
            vR(g_dbQuickBar, "setFrame:", RECT(0, bottom - barH, W, barH));
            if (g_dbSheetQuickLifted) g_dbSheetQuickLiftY = bottom - barH;
        }
        crumbLog("快捷栏铺满换行 build228 rows=%d barH=%.0f vn=%d 前两开关固定底行 整排铺满才上移",
                 rows, barH, vn);
        if (!g_dbChatLayoutDepth387) dbChatLayout(); /* build387 嵌套不重入绕抑制门 */
        /* build326 末条被快捷栏压根因:行数变(1->2排)bottomInset
           已按新栏高重算,但只推旧滚动区,新核心消息表inset仍旧
           值,末条底/底排钻到快捷栏下。行数变当场推新inset到
           消息表(daCoreLayoutChat按g_dbBottomInset几何推导:
           H-(quickY-4),quickY含dbQuickBarHeight实际行高),
           末条恒贴快捷栏顶之上。 */
        if (!g_dbChatLayoutDepth387) daCoreLayoutChat(); /* build387 同上,外层尾部按抑制门推 */
        crumbLog("build326 快捷栏行数变推inset rows=%d barH=%.0f bottomInset=%.0f", rows, barH, g_dbBottomInset);
        /* ai.db60 快捷栏行数变三行底部inset变大贴底跟随,末条不被三行栏压住 */
        if (g_dbStickBottom && g_dbChatScroll && g_dbChatContent) {
            double ch = frameOf(g_dbChatContent).size.h;
            if (ch > 0) vPoint(g_dbChatScroll, "setContentOffset:",
                               (CGPoint_t){0, dbChatMaxOff(ch)}); }
    }
    daToggleCapsulesRefresh();   /* build176 重建删子视图后开关补回行首 */
}
/* 滑动历史误开快捷钮 hist.quickguard:快捷栏压在历史底部上方,手指
   从「图片」等胶囊起滑看历史时触摸被按钮截走,滑出再回内松手仍
   触发 TouchUpInside 误开面板。TouchDown 记 tag,DragExit/Outside/
   Cancel 标记取消,onMuseAction 对同 tag 吞掉这次松手;正常点按不滑出不受影响。 */
static long g_quickDragCancelTag;
static void onMuseQuickDown(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    g_quickDragCancelTag = 0;
}
static void onMuseQuickDragOut(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    g_quickDragCancelTag = sender
        ? (long)((long (*)(id_t, SEL_T))objc_msgSend)(sender, S("tag")) : 0;
}
static int g_dbQuickDragActive;
static int g_dbQuickDelBusy;   /* ai.quickdelfade 前置声明面板关闭锁 */
static void dbQuickBarRebuild(void) {
    if (!g_dbQuickBar) return;
    if (g_dbQuickDragActive) return;   /* ai.quicklongdrag 拖动中不重建防驱动悬空,落位后自会重建 */
    dbQuickToolsLoad();
    int cloudWasVisible = g_dbCloudBtn &&
        !((int (*)(id_t, SEL_T))objc_msgSend)(g_dbCloudBtn, S("isHidden"));
    /* subviews 是快照数组:while删首元素count永不减少会死循环卡死
       (01:37确定卡死根因),必须按快照下标逐个删一遍 */
    /* ai.quickabsorb 光晕整链砍除(18:12用户令):无跨重建保留子视图表,悬空闪退类消失 */
    { id_t subs = m0(g_dbQuickBar, "subviews");
      unsigned long sn = subs ? countOf(subs) : 0;
      for (unsigned long i = 0; i < sn; i++)
          v0(atIndex(subs, i), "removeFromSuperview"); }
    memset(g_dbQuickBtns, 0, sizeof(g_dbQuickBtns));
    g_dbQuickIdBtn = NULL; g_dbQuickRefBtn = NULL;
    g_dbQuickQpBtn = NULL; g_dbCloudBtn = NULL;
    for (int i = 0; i < g_dbQuickN; i++) {
        int idx = g_dbQuickOrder[i];
        id_t qb = btnGhost(kSheetQuickLabels[idx], RECT(14, 2, 92, 30), 13.0);
        newTap(qb, "doMuse:", dbSheetQuickTag(idx));
        if (g_actionTarget) {   /* 滑动防误触 hist.quickguard */
            vTarget(qb, "addTarget:action:forControlEvents:",
                    g_actionTarget, S("doMuseQuickDown:"), 1UL);          /* TouchDown */
            vTarget(qb, "addTarget:action:forControlEvents:",
                    g_actionTarget, S("doMuseQuickDragOut:"), 8UL|16UL|256UL); /* DragOutside|DragExit|Cancel */
        }
        v1(qb, "setAccessibilityLabel:", ns(kSheetLabels[idx]));
        if (g_actionTarget) {   
/* 长按快捷栏按钮移回面板(01:33用户定) */
            id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
            lp = lp ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
                lp, S("initWithTarget:action:"), g_actionTarget, S("doMuseSheetLong:")) : NULL;
            if (lp) {
                mD(lp, "setMinimumPressDuration:", 0.45);
                mD(lp, "setAllowableMovement:", 100000.0); /* ai.quickcrashfix 长按拖远不cancel断流 */   /* ai.quicklongdragfix began后changed持续送达跟手拖,面板格子长按不动 */
                if (g_actionTarget) v1(lp, "setDelegate:", g_actionTarget);   /* ai.quickbaseline 长按登记同时识别 */
                if (respondsTo(lp, "setName:")) v1(lp, "setName:", ns("quick.long"));
                vBool(lp, "setCancelsTouchesInView:", 1);   /* 长按不触发点按功能 */
                v1(qb, "addGestureRecognizer:", lp);
            }
            /* ai.quickedit4 编辑态拖动整组:pan 只编辑态启用(sync 开关) */
            id_t pan = m0(K("UIPanGestureRecognizer"), "alloc");
            pan = pan ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
                pan, S("initWithTarget:action:"), g_actionTarget, S("doQuickEditPan:")) : NULL;
            if (pan) {
                vBool(pan, "setCancelsTouchesInView:", 0);   /* ai.quickbubblefix2 pan不取消触摸杀长按 */
                vBool(pan, "setEnabled:", 1);   /* ai.quicklongdragfix pan常开跟踪同一指,长按武装后pan双驱动兜底 */
                v1(pan, "setDelegate:", g_actionTarget);   /* ai.quickabsorb 与长按同时识别 */
                if (respondsTo(pan, "setMaximumNumberOfTouches:"))
                    v1Long(pan, "setMaximumNumberOfTouches:", 1);
                if (respondsTo(pan, "setName:")) v1(pan, "setName:", ns("quick.pan"));   /* ai.quicknobubble 同时识别 */
                v1(qb, "addGestureRecognizer:", pan);
            }
        }
        vBool(qb, "setMultipleTouchEnabled:", 1);   /* ai.quickabsorb 双指跟踪 */
        v1(g_dbQuickBar, "addSubview:", qb);
        g_dbQuickBtns[idx] = qb;
        { double tw = dbQuickTextW(qb, kSheetQuickLabels[idx]);
          double cw = tw + 30.0;
          if (cw < 74.0) cw = 74.0;
          if (cw > 152.0) cw = 152.0;
          g_dbQuickChipW[idx] = cw;
          g_dbQuickTextWv[idx] = tw; } /* ai.p10 胶囊宽=文字实测+左右内边距 build228 存文字宽作缩放下限 */
        if (idx == 5) g_dbQuickIdBtn = qb;
        if (idx == 4) g_dbQuickRefBtn = qb;
        if (idx == 6) g_dbQuickQpBtn = qb;
        if (idx == 11) { g_dbCloudBtn = qb; vBool(qb, "setHidden:", 1); }
    }
    dbQuickBarLayout(cloudWasVisible);
    g_dbQuickEditPrevSelMask = 0;   /* ai.quickglasssel 重建后选中放大重落 */
    g_dbQuickEditPrevDragMask = 0;
    dbQuickEditSync();   /* ai.quickedit4 重建后抖动/选中样式/pan 按 idx 恢复 */
    crumbLog("快捷栏重建 n=%d", g_dbQuickN);
}
static id_t g_dbSheetMask, g_dbSheetCard, g_dbSheetScroll, g_dbSheetDots;
static id_t g_dbSheetBadges[DB_SHEET_N];
static id_t g_dbSheetBoxes[DB_SHEET_N], g_dbSheetHits[DB_SHEET_N];
static id_t g_dbSheetTileIcons[DB_SHEET_N], g_dbSheetTileLabels[DB_SHEET_N];
static void dbQuickSetCenter(id_t v, double cx, double cy);   /* ai.quickpanelnest 前置 */
static int g_dbSheetConfirming;   /* ai.quickpanelnest 添加吸附中锁关面板(前置声明) */
/* ai.quickpanelnest 图标嵌套液态容器:图标是box子视图,显隐只写box+label
   一处收口,图标alpha恒1不再单独写(双写乘积=永久空玻璃格) */
static void dbSheetTileAlphaViews(id_t box, id_t lb, double a) {
    if (box) mD(box, "setAlpha:", a);
    if (lb) mD(lb, "setAlpha:", a);
}
static void dbSheetTileAlphaIdx(int idx, double a) {
    if (idx < 0 || idx >= DB_SHEET_N) return;
    dbSheetTileAlphaViews(g_dbSheetBoxes[idx], g_dbSheetTileLabels[idx], a);
    if (g_dbSheetHits[idx]) vBool(g_dbSheetHits[idx], "setUserInteractionEnabled:", a > 0.01 ? 1 : 0);
}
static double g_dbSheetY, g_dbSheetH;
static double g_dbSheetCardX, g_dbSheetBodyH, g_dbSheetCardW, g_dbSheetRowH;
static double g_dbSheetAnchorX, g_dbSheetAnchorY, g_dbSheetAnchorW, g_dbSheetAnchorH;
/* 添加模式状态(2026-12-26 01:26用户定:删中间水泡太卡):直接勾选,
   pick 按勾选先后顺序,点添加直接应用,不移中间不破开。
   面板/快捷栏逻辑(2026-12-26 01:33用户定):功能被添加到快捷栏后
   不在面板显示,面板只显未添加工具;回面板只有两条路——快捷栏
   长按该按钮移回,或面板点「清空所有快捷栏功能」全部回面板。
   旧待删除逻辑随之删除:已添加工具面板里根本没有格子可取消,
   添加改为追加勾选到现有快捷栏(旧版按勾选整表替换会误删
   面板里看不见的已有快捷工具,审计发现并修)。 */
static id_t g_dbSheetAddBtn, g_dbSheetOkBtn, g_dbSheetClearBtn;
static id_t g_dbSheetHintLbl, g_dbSheetEmptyLbl;
static id_t g_dbQuickEditBar, g_dbQuickEditDelBtn;
static int g_dbQuickDelShown, g_dbQuickDelExpanding, g_dbQuickDelExpandGen;   /* ai.quickdelbtn 前置:FitHeight展开中不重置删钮frame */   /* ai.quickdelbottom 前置:面板高度变化删钮跟底部槽 */
static int g_dbSheetAddMode, g_dbSheetResetPage;
static int g_dbSheetClearing;   /* 清空容器动画进行中:锁面板防打断 */
static int g_dbSheetPresented;  /* 面板已呈现:收高/长高走动画 */
static int g_dbSheetActPending = -1;   /* ai.quickvideotap 关面板延迟开工具待发,防连点反手关 */
static double g_dbSheetActPendingT;
static int g_dbSheetActGen;   /* ai.quickvideotap 待发代次:重开面板作废旧待发 */
static int g_dbSheetPick[DB_SHEET_N], g_dbSheetPickN;
static void dbSheetRenderTiles(void);
static void dbSheetSyncChrome(void);
static void dbQuickEditJiggle(id_t b, int idx, int on, double amp);   /* ai.db112 面板格抖动同快捷栏前置 */
static void dbQuickSelParticles(id_t b, int idx, int on);   /* ai.db112 面板格粒子环同快捷栏前置 */
static CGRect_t dbSheetRectInHost(id_t v, id_t host);   /* ai.quickdelbottom 关面板删钮屏位换算 */
static int dbSheetVisibleCount(void) {   /* 面板只显未添加工具 */
    dbQuickToolsLoad();
    int n = 0;
    for (int pos = 0; pos < DB_SHEET_SHOW_N; pos++)
        if (!dbQuickHas(kSheetShow[pos])) n++;
    return n;
}
/* 面板展开快捷栏顶到面板上方(2026-12-26 01:51用户定):展开面板时
   快捷栏功能按钮被顶到面板上方显示,丝滑过渡;关闭面板后回到原
   位置。旧版面板开着快捷栏仍停在面板下方原位。实现:开面板时把
   快捷栏临时提到面板遮罩的宿主层(压过透明遮罩,按钮可点/可长按
   移回,不被点外关闭层挡),同临界阻尼弹簧(animFrameEase,呈现位置
   起滑连点改向不跳)上移到面板卡顶上方8pt;布局函数认抬升态
   (32 dbChatLayout)不把栏拉回原位,托盘/底部inset仍按原位算。
   关面板同帧动画落回原位,落稳后归还原父视图;代次号防关了又开
   时旧归位回调把新抬升的栏摘回去。下拉面板时快捷栏跟手贴卡顶,
   松手回弹同动画。 */
/* build173 开关胶囊跟随快捷栏(36b 实现):面板开合/下拉/高度变化同步 */
void daToggleLiftFollow(id_t host, double quickLiftY);
void daToggleFollowQuickY(double quickY, int animated, double dur,
                          int opening);
void daToggleRestoreFollow(void);
void daToggleHomeReparent(void);
static int g_dbSheetQuickGen, g_dbSheetQuickAway;
static double g_dbSheetQuickHomeY, g_dbSheetQuickHostHomeY;
static double g_dbSheetQuickHomeBottom, g_dbSheetQuickHostHomeBottom;
static id_t g_dbSheetQuickHome;
static void dbSheetQuickLift(double cardY) {
    if (!g_dbQuickBar || !g_dbSheetMask) return;
    id_t host = m0(g_dbSheetMask, "superview");
    if (!host) return;
    CGRect_t bf = frameOf(g_dbQuickBar);
    double W = screenBounds().size.w;
    g_dbSheetQuickGen++;   /* 作废未执行的落回归位 */
    if (!g_dbSheetQuickAway) {   /* 落回动画中重开:栏还在宿主层,不重记原父视图 */
        g_dbSheetQuickHome = m0(g_dbQuickBar, "superview");
        g_dbSheetQuickHomeY = bf.origin.y;
        g_dbSheetQuickHomeBottom = bf.origin.y + bf.size.h;
        CGRect_t hr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_dbQuickBar, S("convertRect:toView:"),
            RECT(0, 0, bf.size.w, bf.size.h), host);
        g_dbSheetQuickHostHomeY = hr.size.h > 0 ? hr.origin.y : bf.origin.y;
        g_dbSheetQuickHostHomeBottom = g_dbSheetQuickHostHomeY + bf.size.h;
        if (m0(g_dbQuickBar, "superview") != host) {
            g_dbSheetQuickAway = 1;
            v1(host, "addSubview:", g_dbQuickBar);
            vR(g_dbQuickBar, "setFrame:",
               RECT(0, g_dbSheetQuickHostHomeY, W, dbQuickBarHeight()));
        }
    }
    double liftY = cardY - 8.0 - dbQuickBarHeight();   /* 栏底贴面板卡顶上方8,两行栏整体顶上去 */
    if (liftY < 58.0) liftY = 58.0;
    g_dbSheetQuickLiftY = liftY;
    g_dbSheetQuickLifted = 1;
    v1(host, "bringSubviewToFront:", g_dbQuickBar);
    animFrameEase(g_dbQuickBar, RECT(0, liftY, W, dbQuickBarHeight()), CE_ANIM_OPEN, 1);
    daToggleLiftFollow(host, liftY);   /* build173 开关胶囊同动画顶上去不被面板覆盖 */
    dbChatLayoutAnim325(CE_ANIM_OPEN); /* build325 气泡随面板/快捷栏同拍上抬,不停原位被盖 */
    crumbLog("面板展开快捷栏顶到面板上方 homeY=%.0f liftY=%.0f 丝滑过渡 不挡点按长按",
             g_dbSheetQuickHostHomeY, liftY);
}
static void dbSheetQuickRestore(void) {
    if (!g_dbSheetQuickLifted || !g_dbQuickBar) return;
    g_dbSheetQuickLifted = 0;
    int gen = ++g_dbSheetQuickGen;
    double W = screenBounds().size.w;
    { /* bugfix.layoutsplit 落回位按当前键盘态重算,不用开面板时旧home */
      double H = screenBounds().size.h;
      double dockTopY = H - 108.0;
      double kbTop = (g_dbKbH > 0 && !g_dbKbForModal) ? H - g_dbKbH : dockTopY;
      double barH = 52.0 * ceSlimScale272(screenBounds().size.w) + g_dbInputExtra; /* build272 瘦输入栏同口径 */
      double barY = kbTop - barH - 8.0;
      if (g_dbKbH <= 0 && barY + barH > dockTopY - 4.0) barY = dockTopY - barH - 4.0;
      g_dbSheetQuickHostHomeBottom = barY - 6.0;
      g_dbSheetQuickHomeBottom = barY - 6.0;
      g_dbSheetQuickHostHomeY = barY - 6.0 - dbQuickBarHeight();
      g_dbSheetQuickHomeY = g_dbSheetQuickHostHomeY;
    }
    /* 落回原位底边:行数在面板里变了(添加/清空)按新高度算顶 */
    animFrameEase(g_dbQuickBar,
                  RECT(0, g_dbSheetQuickHostHomeBottom - dbQuickBarHeight(),
                       W, dbQuickBarHeight()),
                  CE_ANIM_CLOSE, 0);
    daToggleRestoreFollow();   /* build173 开关胶囊同动画落回第二行 */
    dbChatLayoutAnim325(CE_ANIM_CLOSE); /* build325 气泡随面板收起同拍落回 */
    dbLater("doMuseSheetQuickHome:",
            mLong(K("NSNumber"), "numberWithInt:", gen), CE_ANIM_CLOSE + 0.08);
    crumbLog("关闭面板快捷栏落回原位置 homeY=%.0f gen=%d",
             g_dbSheetQuickHostHomeY, gen);
}
static void onMuseSheetQuickHome(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    if (gen != g_dbSheetQuickGen || g_dbSheetQuickLifted) return;  /* 已重开面板:不摘 */
    daToggleHomeReparent();   /* build173 开关落稳归还输入框 */
    if (!g_dbQuickBar || !g_dbSheetQuickHome) return;
    if (m0(g_dbQuickBar, "superview") == g_dbSheetQuickHome) {
        g_dbSheetQuickAway = 0; return;
    }
    double W = screenBounds().size.w;
    g_dbSheetQuickAway = 0;
    v1(g_dbSheetQuickHome, "addSubview:", g_dbQuickBar);
    vR(g_dbQuickBar, "setFrame:",
       RECT(0, g_dbSheetQuickHomeBottom - dbQuickBarHeight(), W,
            dbQuickBarHeight()));
    crumbLog("快捷栏落稳归还原父视图 homeY=%.0f", g_dbSheetQuickHomeY);
    dbChatLayout();   /* bugfix.layoutsplit 落稳后三栏同轮对齐 */
}
/* 打开面板后+变x(2026-12-26 02:08用户定):必须手动再点下面+
   才关面板;+变x不是字符,是系统xmark图标形状,同按钮圆形液态,
   x图标居中同风格(主蓝);关面板恢复plus。
   02:37真机白圆无图标+没随动画消失:旧版只换legacy image/title,
   玻璃配置图为空且imageView被dbBottomGlassBtn隐藏,xmark被盖没,
   字符标题又被配置attributedTitle压住。改同麦克风正路:btnSetSymbol
   定图后重套dbBottomGlassBtn,图标走锁色叠层(tag987002)恒主蓝;
   开合与面板presentModal/dismissModal同帧同长(CE_ANIM_OPEN/CLOSE)
   旋转45度+缩放+淡入,旧图标随动画消失、新图标转进来,不硬切。 */
static void dbSheetPlusSync(int open) {
    if (!g_dbPlusBtn) return;
    mCN(g_dbPlusBtn, "setTitle:forState:", ns(""), 0);
    btnSetSymbol(g_dbPlusBtn, open ? "xmark" : "plus",
                 open ? 17.0 : 20.0, ceAccent());
    if (!sfSymbol(open ? "xmark" : "plus", 17.0)) {
        mCN(g_dbPlusBtn, "setTitle:forState:", ns(open ? "✕" : "＋"), 0);
        mCN(g_dbPlusBtn, "setTitleColor:forState:", ceAccent(), 0);
    }
    dbBottomGlassBtn(g_dbPlusBtn);   /* 重套玻璃:锁色叠层显新图标 */
    v1(g_dbPlusBtn, "setAccessibilityLabel:",
       ns(open ? "关闭面板" : "添加附件"));
    /* 图标随面板动画转入:开-45度转正,关+45度转正,同长同曲线 */
    id_t ov = mLong(g_dbPlusBtn, "viewWithTag:", 987002L);
    id_t layer = ov ? m0(ov, "layer") : NULL;
    if (layer && respondsTo(layer, "addAnimation:forKey:")) {
        double dur = open ? CE_ANIM_OPEN : CE_ANIM_CLOSE;
        id_t tf = ceEaseCurve(open);
        id_t rot = basicAnim("transform.rotation.z",
                             numd(open ? -0.7853981633974483
                                       : 0.7853981633974483),
                             numd(0.0), dur, 0.0, 0, 0);
        id_t sc = basicAnim("transform.scale", numd(0.55), numd(1.0),
                            dur, 0.0, 0, 0);
        id_t op = basicAnim("opacity", numd(0.0), numd(1.0),
                            dur, 0.0, 0, 0);
        keepAnim(rot); keepAnim(sc); keepAnim(op);
        if (rot) { if (tf) v1(rot, "setTimingFunction:", tf);
                   m2(layer, "addAnimation:forKey:", rot, ns("plus.rot")); }
        if (sc) { if (tf) v1(sc, "setTimingFunction:", tf);
                  m2(layer, "addAnimation:forKey:", sc, ns("plus.scale")); }
        if (op) { if (tf) v1(op, "setTimingFunction:", tf);
                  m2(layer, "addAnimation:forKey:", op, ns("plus.opacity")); }
    }
    crumbLog("面板开关按钮 +变x系统xmark图标锁色叠层随动画转入 open=%d 手动点+关面板", open);
}
static void dbAttachSheetClose(int idx) {
    if (!g_dbSheetMask) return;
    if (g_dbSheetClearing) return;   /* 清空容器动画中不关面板,防克隆/格子对不上 */
    if (g_dbSheetConfirming) return;   /* ai.quickpanelnest 添加吸附中不关面板,防finish误伤新面板 */
    if (g_dbQuickDelBusy) return;   /* ai.quickdelfade 删除释放中不关面板等图标到位 */
    g_dbSheetToolBottom = 0;
    dbSheetPlusSync(0);   /* 关面板x恢复＋ */
    if (idx != -2) {   /* 普通关闭:勾选状态清零 */
        g_dbSheetAddMode = 0; g_dbSheetPickN = 0;
    }
    id_t mask = g_dbSheetMask, card = g_dbSheetCard;
    /* ai.quickdelbottom 收起面板删钮从面板最底层回栏上方居中:先记屏位 */
    id_t delQHost = g_dbQuickBar ? m0(g_dbQuickBar, "superview") : NULL;
    int delInCard = g_dbQuickEditBar && card &&
                    m0(g_dbQuickEditBar, "superview") == card &&
                    !mBool0(g_dbQuickEditBar, "isHidden");
    CGRect_t delFrom = delInCard && delQHost
        ? dbSheetRectInHost(g_dbQuickEditBar, delQHost) : RECT(0, 0, 0, 0);
    g_dbSheetMask = NULL; g_dbSheetCard = NULL;
    g_dbSheetScroll = NULL; g_dbSheetDots = NULL;
    g_dbSheetAddBtn = NULL; g_dbSheetOkBtn = NULL; g_dbSheetClearBtn = NULL;
    g_dbSheetHintLbl = NULL; g_dbSheetEmptyLbl = NULL;
    g_dbSheetPresented = 0;
    memset(g_dbSheetBadges, 0, sizeof(g_dbSheetBadges));
    memset(g_dbSheetBoxes, 0, sizeof(g_dbSheetBoxes));
    memset(g_dbSheetHits, 0, sizeof(g_dbSheetHits));
    memset(g_dbSheetTileIcons, 0, sizeof(g_dbSheetTileIcons));
    memset(g_dbSheetTileLabels, 0, sizeof(g_dbSheetTileLabels));
    crumbLog("附件面板关闭 idx=%d 连着+按钮缩回不压暗", idx);
    dbSheetQuickRestore();   /* 快捷栏同帧丝滑落回原位置(01:51) */
    dbQuickEditSync();   /* ai.quickdelbottom 收起删钮回栏上方居中箭头位 */
    if (delInCard && g_dbQuickEditBar && delFrom.size.w > 0 &&
        !mBool0(g_dbQuickEditBar, "isHidden")) {
        CGRect_t delTo = frameOf(g_dbQuickEditBar);
        /* 快捷栏落回终位:删钮目标按落回后栏顶算,不停在抬升位 */
        if (g_dbSheetQuickHostHomeY > 0)
            delTo.origin.y = g_dbSheetQuickHostHomeY - 52.0;
        vR(g_dbQuickEditBar, "setFrame:", delFrom);
        animFrameEase(g_dbQuickEditBar, delTo, CE_ANIM_CLOSE, 0);
    }
    /* 快捷栏跟随过渡(01:31;01:33后已添加不在面板,此路只剩
       陈旧格子/直达兜底):按钮未完全显示时,
       与面板退场同一帧起滚,时长覆盖退场+间隔+控件入场,按钮滑到
       完全显示、衔接尖对准终位;不在快捷栏/无展开界面(切换助手左
       上角、云电脑开关、清除对话)不滚,主体无尖口径不变 */
    if (idx >= 0 && idx != 7 && idx != 10 && idx != 11 && idx != 13 &&
        dbQuickToolPos(idx) >= 0)
        dbQuickBarRevealTool(idx, CE_ANIM_CLOSE + 0.04 + CE_ANIM_OPEN);
    /* 同图片窗口:连体液态玻璃缩回 + 按钮整框,不再贴底下滑;
       mask 本来透明不压暗,dismissModal 只淡出透明层 */
    if (card) dismissModal(mask, card, g_dbPlusBtn);
    else { freezeFadeOut(mask, CE_ANIM_CLOSE);
           scheduleRemove(mask, CE_ANIM_CLOSE); }
    if (idx >= 0 && g_actionTarget) {   /* 退场后再开功能,不与面板抢呈现 */
        g_dbSheetActPending = idx; g_dbSheetActPendingT = CACurrentMediaTime();
        dbLater("doMuseSheetAct:",
                mLong(K("NSNumber"), "numberWithInt:", idx + (++g_dbSheetActGen) * 1000),
                CE_ANIM_CLOSE + 0.04);
    }
}
static void onMuseSheetAct(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int raw = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    int idx = raw >= 1000 ? raw % 1000 : raw;
    if (raw >= 1000 && raw / 1000 != g_dbSheetActGen) {
        crumbLog("ai.quickvideotap 待发已作废 idx=%d", idx); return;
    }
    if (g_dbSheetActPending == idx) g_dbSheetActPending = -1;   /* ai.quickvideotap 待发已执行清闩 */
    crumbLog("附件面板动作 idx=%d", idx);
    if (idx == 0) dbOpenPhotoPicker(1);            /* 照片:只图 */
    else if (idx == 1) dbCamShow(dbQuickToolAnchor(1), 0);  /* 拍摄:画面在控件里,不打开系统相机 */
    else if (idx == 2) dbCamShow(dbQuickToolAnchor(2), 1);  /* 视频:也是控件里录 */
    else if (idx == 3) dbFileShow(dbQuickToolAnchor(3));    /* 文件:也是控件里浏览 */
    else if (idx == 4) dbRefBubbleShow(dbQuickToolAnchor(4)); /* 参考图气泡 */
    else if (idx == 5) dbIdMenuShow();             /* 发送 ID 库 */
    else if (idx == 6) qpShowAnchor(dbQuickToolAnchor(6));  /* 快捷短语:连体可调大小控件 */
    /* idx==7 语音输入已删:面板/快捷栏无入口,误达也不触发 */
    else if (idx == 8) dlShow();                  /* ai.db77 下载管理通用功能入口,我的页不再保留 */
    else if (idx == 9) dpShow();                   /* 每日推荐 */
    else if (idx == 10) aiShow();                  /* 切换助手 */
    else if (idx == 11) aiCloudToggle();           /* 云电脑开关 */
    else if (idx == 12) dbShowConvList();          /* 历史对话:左菜单移入面板 */
    else if (idx == 13) dbClearConvConfirm();      /* 清除对话:左菜单移入面板 */
    /* idx==14 失效扫描已升格维护页,面板无入口 */
    /* idx==15 线路管理已删:无入口,误达也不触发 */
    else if (idx == 16) cutShowPanelAnchor(dbQuickToolAnchor(16)); /* 抠图换背景:统一展开界面 */
    else if (idx == 17) clrShowPanelAnchor(dbQuickToolAnchor(17)); /* 清空编辑:统一展开界面 */
    else if (idx == 18) { crumbLog("build278 Chat换背景 右卡入口"); mineShowBackground(); } /* build278 右卡换背景:复用完整面板(预览Chat/缩放/选图/恢复默认) */
}
static void dbSheetToolAct(int idx) {   /* 快捷栏胶囊直达(面板没开时) */
    onMuseSheetAct(NULL, NULL, mLong(K("NSNumber"), "numberWithInt:", idx));
}
/* 空快捷栏从面板点图标进工具(02:42):不关面板(+保持x,工具关后回
   面板),工具底边对齐面板底边;快捷栏有按钮时仍旧关面板再开 */
static void dbSheetToolFromPanel(int idx) {
    g_dbSheetToolBottom = g_dbSheetY + g_dbSheetH;
    crumbLog("空快捷栏面板进工具 idx=%d 不自动关闭面板 工具最低位置=面板最低位置 bottom=%.0f",
             idx, g_dbSheetToolBottom);
    dbSheetToolAct(idx);
}
/* ---------- 添加模式:直接勾选 -> 添加应用(删中间水泡 01:26) ---------- */
static int dbSheetPickPos(int idx) {
    for (int i = 0; i < g_dbSheetPickN; i++) if (g_dbSheetPick[i] == idx) return i;
    return -1;
}
static void dbSheetSyncChrome(void) {
    int vis = dbSheetVisibleCount();
    if (g_dbSheetHintLbl)
        v1(g_dbSheetHintLbl, "setText:",
           ns(g_dbSheetAddMode ? "点工具勾选 · 全选一键勾全部"
              : vis <= 0 ? "功能都在快捷栏 · 长按按钮移回面板"
                         : "点工具使用 · 长按勾选到快捷栏"));
    if (g_dbSheetAddBtn) {
        /* 添加按钮去掉替换为全选(2026-12-26 02:38用户定):长按工具
           进勾选模式,全选一键勾全部,添加保留;全勾时变取消全选 */
        btnRetitle(g_dbSheetAddBtn,
                   (g_dbSheetAddMode && vis > 0 && g_dbSheetPickN >= vis)
                       ? "取消全选" : "全选");
        /* 全添加空面板:无格可勾,藏全选钮不留死按钮 */
        vBool(g_dbSheetAddBtn, "setHidden:", vis <= 0 ? 1 : 0);
    }
    if (g_dbSheetOkBtn) vBool(g_dbSheetOkBtn, "setHidden:",
                              g_dbSheetAddMode ? 0 : 1);
    if (g_dbSheetClearBtn)   /* 快捷栏已空:清空钮变淡,点按给提示 */
        mD(g_dbSheetClearBtn, "setAlpha:", g_dbQuickN > 0 ? 1.0 : 0.4);
}
/* 勾选动画(2026-12-27用户定):角标不再突然出现,整格像果冻被选中。
   选中:角标弹入(0.4->1,回弹)+整格 scale 1->1.07->0.97->1.02->1;
   取消:角标缩回淡出后隐藏,整格轻压一下。减弱动态直接切到终态。 */
static unsigned int g_dbSheetPrevPickMask = 0;
static void dbSheetPickAnim(int i, int on) {
    id_t box = (i >= 0 && i < DB_SHEET_N) ? g_dbSheetBoxes[i] : NULL;
    id_t badge = (i >= 0 && i < DB_SHEET_N) ? g_dbSheetBadges[i] : NULL;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        if (box) { CGAffine_t tr = {1, 0, 0, 1, 0, 0};
                   ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(box, S("setTransform:"), tr); }
        if (badge) { mD(badge, "setAlpha:", on ? 1.0 : 0.0); vBool(badge, "setHidden:", on ? 0 : 1);
                     CGAffine_t bt = {1, 0, 0, 1, 0, 0};
                     ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(badge, S("setTransform:"), bt); }
        return;
    }
    if (box) {
        id_t bl = m0(box, "layer");
        if (bl) { v1(bl, "removeAnimationForKey:", ns("quick.pick.jelly"));
                  /* ai.db101 工具栏选中动画查bug:numberWithDouble:要double,
                     旧版把numd()的NSNumber指针当double传,果冻scale是垃圾值
                     (指针位模式)真机闪跳;改numd直给+keyTimes/曲线/120帧/
                     同步起点,同pickFxSel口径 */
                  id_t kf = m1(K("CAKeyframeAnimation"), "animationWithKeyPath:",
                               ns("transform.scale"));
                  if (kf) {
                      double vals[5] = {1.0, 1.07, 0.97, 1.02, 1.0};
                      double kts[5] = {0.0, 0.32, 0.58, 0.80, 1.0};
                      id_t arr = m0(K("NSMutableArray"), "array");
                      id_t kt = m0(K("NSMutableArray"), "array");
                      for (int k = 0; k < 5; k++) {
                          if (arr) v1(arr, "addObject:", numd(vals[k]));
                          if (kt) v1(kt, "addObject:", numd(kts[k]));
                      }
                      v1(kf, "setValues:", arr);
                      v1(kf, "setKeyTimes:", kt);
                      ceAnim120(kf);
                      mD(kf, "setDuration:", on ? 0.36 : 0.24);
                      mD(kf, "setBeginTime:", ceAnimBeginTime(0.0));
                      { id_t tf = ceEaseCurve(on ? 1 : 0);
                        if (tf) v1(kf, "setTimingFunction:", tf); }
                      vBool(kf, "setRemovedOnCompletion:", 1);
                      m2(bl, "addAnimation:forKey:", kf, ns("quick.pick.jelly"));
                  } }
    }
    if (badge) {
        id_t bl = m0(badge, "layer");
        if (on) {
            vBool(badge, "setHidden:", 0);
            if (bl) {
                id_t sp = m1(K("CASpringAnimation"), "animationWithKeyPath:",
                             ns("transform.scale"));
                if (sp) {
                    ceAnim120(sp);
                    v1(sp, "setFromValue:", numd(0.40));   /* ai.db101 同上双重包装bug */
                    v1(sp, "setToValue:", numd(1.00));
                    mD(sp, "setMass:", 1.0);
                    mD(sp, "setStiffness:", 180.0);   /* DawnUI 弹簧同 ceSpringAnim */
                    mD(sp, "setDamping:", 18.25);
                    mD(sp, "setInitialVelocity:", 2.0);
                    mD(sp, "setDuration:", 0.42);
                    mD(sp, "setBeginTime:", ceAnimBeginTime(0.0));
                    /* ai.db101 终值=模型层1.0,完成自动移除不残留forwards
                       动画与下轮勾选叠加 */
                    vBool(sp, "setRemovedOnCompletion:", 1);
                    m2(bl, "addAnimation:forKey:", sp, ns("quick.badge.pop"));
                }
                id_t fo = basicAnim("opacity", numd(0), numd(1), CE_TOOL_PRESS, 0, 0, 0);
                if (fo) { id_t tf = ceEaseCurve(1); if (tf) v1(fo, "setTimingFunction:", tf);
                          m2(bl, "addAnimation:forKey:", fo, ns("quick.badge.fade")); }
            }
            mD(badge, "setAlpha:", 1.0);
        } else {
            /* ai.db101 取消角标缩回淡出(旧注释说缩回淡出、代码却瞬藏=闪):
               alpha模型层落0+opacity/scale动画,下轮refresh见alpha~0再藏;
               期间再勾选on分支alpha回1并换新动画,不串 */
            if (bl) {
                v1(bl, "removeAnimationForKey:", ns("quick.badge.pop"));
                id_t fo = basicAnim("opacity", numd(1), numd(0), CE_TOOL_PRESS, 0, 0, 0);
                if (fo) m2(bl, "addAnimation:forKey:", fo, ns("quick.badge.fade"));
                id_t sc = basicAnim("transform.scale", numd(1), numd(0.4), CE_TOOL_PRESS, 0, 0, 0);
                if (sc) m2(bl, "addAnimation:forKey:", sc, ns("quick.badge.shrink"));
            }
            mD(badge, "setAlpha:", 0.0);
        }
    }

}
static void dbSheetRefreshTiles(void) {
    for (int i = 0; i < DB_SHEET_N; i++) {
        int picked = dbSheetPickPos(i) >= 0;
        /* 选中不刷底色(2026-12-26 01:46用户截图):图标格恒按钮式
           液态玻璃,选中只显蓝勾角标,底色不再变淡蓝 */
        /* 面板只显未添加工具(01:33):勾只表示本轮勾选,
           已添加工具不在面板出现,不再有已添加蓝勾 */
        int was = (g_dbSheetPrevPickMask & (1u << i)) ? 1 : 0;
        if (picked != was) {           /* 只在勾选状态真变化时播动画,重复刷新不抖 */
            if (g_dbSheetBadges[i]) {
                vBool(g_dbSheetBadges[i], "setHidden:", 0);   /* 退场动画期间先显示 */
                id_t sup = m0(g_dbSheetBadges[i], "superview");
                if (sup) v1(sup, "bringSubviewToFront:", g_dbSheetBadges[i]);
            }
            dbSheetPickAnim(i, picked);
        }
        if (g_dbSheetBadges[i] && !picked &&
            (UIAccessibilityIsReduceMotionEnabled() ||
             mDouble(g_dbSheetBadges[i], "alpha") < 0.01))
            vBool(g_dbSheetBadges[i], "setHidden:", 1);   /* ai.db101 淡出完才藏 */
        /* ai.db112 下面粒子抖动补:面板格此前只播果冻+角标,上面快捷栏
           选中却有全员抖动+粒子环,同屏两套特效不一致(用户圈图)。
           勾选模式全格同快捷栏数据抖动(选中0.055/未选0.035/0.13往返
           easeInEaseOut/错峰0.026,dbQuickEditJiggle单一来源),格+标签+
           角标同相位一起抖不散架;选中格挂同款粒子环
           (dbQuickSelParticles虚线点环流动),取消/退勾选模式摘环停抖。
           同幅重复refresh不重起相位(函数内amp守卫),重渲染新格自动补挂 */
        { int jig = g_dbSheetAddMode &&
                    !UIAccessibilityIsReduceMotionEnabled();
          double amp = picked ? 0.055 : 0.035;
          dbQuickEditJiggle(g_dbSheetBoxes[i], i, jig, amp);
          dbQuickEditJiggle(g_dbSheetTileLabels[i], i, jig, amp);
          dbQuickEditJiggle(g_dbSheetBadges[i], i, jig, amp);
          dbQuickSelParticles(g_dbSheetBoxes[i], i,
                              g_dbSheetAddMode && picked); }
    }
    if (g_dbSheetOkBtn) {
        /* 面板按钮文案确定改添加(2026-12-26 17:28用户定):动作是
           勾选追加到快捷栏且面板不自动关闭,添加比确定准确;
           计数保留,吸入落点仍取本按钮中心不变 */
        char t[48];
        snprintf(t, sizeof(t), "添加（%d）", g_dbSheetPickN);
        btnRetitle(g_dbSheetOkBtn, t);
        char a[96];
        if (g_dbSheetPickN > 0)
            snprintf(a, sizeof(a), "添加所选 %d 个工具到快捷栏", g_dbSheetPickN);
        else
            snprintf(a, sizeof(a), "添加工具到快捷栏，先勾选工具");
        v1(g_dbSheetOkBtn, "setAccessibilityLabel:", ns(a));
    }
    unsigned int pm = 0;
    for (int i = 0; i < DB_SHEET_N; i++)
        if (dbSheetPickPos(i) >= 0) pm |= (1u << i);
    g_dbSheetPrevPickMask = pm;
}
/* 面板高度按内容收紧不留大空白(2026-12-26 02:04用户定)+图标
   超一行往下沉(02:05用户定):添加多少算多少,超过单行4个就
   往下排新行,面板高度随行数向下长,不分页不留空白。旧版固定
   两行高+横向分页,只有一排时下半截空白、多了还要翻页。改
   行数=ceil(可见/4),无页点位;最低点不动,行数变多卡顶上移
   长高(底边贴输入栏上方不能再往下),快捷栏抬升位跟随卡顶。
   清空释放/长按移回后格子变多,原地动画长高。 */
static int dbSheetRowsFor(int vn) { return vn <= 0 ? 1 : (vn + 3) / 4; }   /* 每行4个换行(03:00推翻单行横滚误解) */
static double dbSheetFitBodyH(int vn, double rowH) {
    return 54.0 + (rowH * dbSheetRowsFor(vn) + 8.0) + 6.0 + 48.0;
}
static void dbSheetFitHeight(void) {
    if (!g_dbSheetCard || !g_dbSheetScroll) return;
    int vn = dbSheetVisibleCount();
    int rows = dbSheetRowsFor(vn);
    int pages = 1;   /* 不分页:每行4个换行往下排 */
    double rowH = g_dbSheetRowH, cardW = g_dbSheetCardW;
    double bodyH = dbSheetFitBodyH(vn, rowH);
    double bottom = g_dbSheetY + g_dbSheetH;   /* 最低点不动 */
    double cardY = bottom - bodyH;
    if (cardY < 70.0) cardY = 70.0;
    double scrollH = rowH * rows + 8.0;
    id_t card = g_dbSheetCard, scroll = g_dbSheetScroll;
    id_t dots = g_dbSheetDots, clearBtn = g_dbSheetClearBtn;
    double cardX = g_dbSheetCardX;
    void (^apply)(void) = ^{
        vR(card, "setFrame:", RECT(cardX, cardY, cardW, bodyH));
        vR(scroll, "setFrame:", RECT(0, 54, cardW, scrollH));
        if (dots) vR(dots, "setFrame:",
                     RECT((cardW - 80.0) / 2.0, 54.0 + scrollH, 80, 22));
        if (clearBtn) vR(clearBtn, "setFrame:",
                         RECT(14, bodyH - 48.0, cardW - 28, CE_BTN_H));
        if (g_dbQuickEditBar && m0(g_dbQuickEditBar, "superview") == card) {
            /* ai.quickdelbottom 面板高度变化删钮始终面板最底层底部槽居中 */
            vR(g_dbQuickEditBar, "setFrame:",
               RECT((cardW - 108.0) / 2.0, bodyH - 48.0, 108, CE_BTN_H));
            if (g_dbQuickEditDelBtn && !g_dbQuickDelExpanding)
                vR(g_dbQuickEditDelBtn, "setFrame:", RECT(0, 0, 108, CE_BTN_H));
        }
    };
    if (g_dbSheetPresented && fabs(bodyH - g_dbSheetH) > 0.5) {
        id_t cls = K("UIView");
        /* ai.db101 工具栏参数:长高OPEN+easeOut,收矮CLOSE+easeIn */
        int toolGrow = bodyH > g_dbSheetH;
        unsigned long opts = (1UL << 2) | (1UL << 1) |
                             ((toolGrow ? 2UL : 1UL) << 16);
        v0(card, "retain"); v0(scroll, "retain");   /* ai.quickcrashfix2 高度动画裸指针保活,关面板不悬空 */
        if (dots) v0(dots, "retain"); if (clearBtn) v0(clearBtn, "retain");
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            toolGrow ? CE_TOOL_OPEN : CE_TOOL_CLOSE, 0.0, opts, (void *)apply,
            (void *)(void (^)(int))^(int fin) { (void)fin;
                v0(card, "release"); v0(scroll, "release");
                if (dots) v0(dots, "release"); if (clearBtn) v0(clearBtn, "release"); });
        if (g_dbSheetQuickLifted && g_dbQuickBar) {   /* 抬升栏跟随卡顶 */
            double liftY = cardY - 8.0 - dbQuickBarHeight();
            if (liftY < 58.0) liftY = 58.0;
            g_dbSheetQuickLiftY = liftY;
            animFrameEase(g_dbQuickBar,
                          RECT(0, liftY, frameOf(g_dbQuickBar).size.w,
                               dbQuickBarHeight()),
                          CE_ANIM_OPEN, 1);
            daToggleFollowQuickY(liftY, 1, CE_ANIM_OPEN, 1);   /* build173 开关跟随卡顶 */
        }
    } else apply();
    g_dbSheetY = cardY; g_dbSheetH = bodyH; g_dbSheetBodyH = bodyH;
    crumbLog("面板高度按内容收紧 每行4个换行 visible=%d rows=%d pages=%d bodyH=%.0f 不留大空白",
             vn, rows, pages, bodyH);
}
/* 面板格子渲染:只渲染未添加工具,动态分页;全添加显空状态。
   清空/长按移回后原地重渲染,不关面板重开不闪屏;页码钳制。 */
static void dbSheetRenderTiles(void) {
    if (!g_dbSheetScroll || !g_dbSheetCard) return;
    dbQuickToolsLoad();
    /* 同快捷栏重建:subviews快照逐个删,while删首元素死循环卡死 */
    { id_t subs = m0(g_dbSheetScroll, "subviews");
      unsigned long sn = subs ? countOf(subs) : 0;
      for (unsigned long i = 0; i < sn; i++)
          v0(atIndex(subs, i), "removeFromSuperview"); }
    memset(g_dbSheetBadges, 0, sizeof(g_dbSheetBadges));
    memset(g_dbSheetBoxes, 0, sizeof(g_dbSheetBoxes));
    memset(g_dbSheetHits, 0, sizeof(g_dbSheetHits));
    memset(g_dbSheetTileIcons, 0, sizeof(g_dbSheetTileIcons));
    memset(g_dbSheetTileLabels, 0, sizeof(g_dbSheetTileLabels));
    g_dbSheetEmptyLbl = NULL;
    int vis[DB_SHEET_SHOW_N], vn = 0;
    for (int pos = 0; pos < DB_SHEET_SHOW_N; pos++)
        if (!dbQuickHas(kSheetShow[pos])) vis[vn++] = kSheetShow[pos];
    double cardW = g_dbSheetCardW, rowH = g_dbSheetRowH, tile = 64.0;
    int pages = 1;   /* 每行4个换行(2026-12-26 03:00用户定) */
    { int rows0 = dbSheetRowsFor(vn);
      vSize(g_dbSheetScroll, "setContentSize:",
            (CGSize_t){cardW, rowH * rows0 + 8.0}); }
    g_dbSheetResetPage = 0;
    vPoint(g_dbSheetScroll, "setContentOffset:", (CGPoint_t){0, 0});
    if (g_dbSheetDots) vBool(g_dbSheetDots, "setHidden:", 1);   /* 无页点 */
    if (vn <= 0) {   /* 空面板:功能全在快捷栏 */
        id_t lb = newLabel(g_dbSheetScroll, 24, rowH - 30.0, cardW - 48, 72,
                           "功能都在快捷栏\n长按快捷栏按钮移回面板，或点下方清空",
                           14, 0.10, ceMuted());
        if (lb) v1Long(lb, "setTextAlignment:", 1);
        vBool(lb, "setUserInteractionEnabled:", 0);
        g_dbSheetEmptyLbl = lb;
    }
    double colW = cardW / 4.0;
    for (int pos = 0; pos < vn; pos++) {
        int i = vis[pos];
        int col = pos % 4, row = pos / 4;   /* 每行4个换行 */
        double cx = col * colW + colW / 2.0;
        double ty = 8.0 + row * rowH;
        id_t box = initFrame(C("UIView"), RECT(cx - tile / 2.0, ty, tile, tile));
        /* 面板图标按钮式液态玻璃(2026-12-26 01:46-01:47用户定):
           旧版普通白底UIView无液态效果。改同按钮控件材质——
           regular样式+interactive+无染色白雾0.10,与系统玻璃按钮/
           快捷工具按钮同参数(同ctlGlassCard/mxRow),圆角16保方格;
           选中不刷底色,只蓝勾角标(见dbSheetRefreshTiles) */
        applyGlassUnified(box, 16.0);   /* glass.unify 面板格同外框配方不叠第二种玻璃 */
        vBool(box, "setUserInteractionEnabled:", 0);
        v1(g_dbSheetScroll, "addSubview:", box);
        g_dbSheetBoxes[i] = box;
        /* ai.quickpanelnest 图标嵌套进液态玻璃容器(box子视图,玻璃层在
           index0图标在其上):容器消失/渐隐图标同步,不再散件平级固定残留 */
        id_t iv = initFrame(C("UIImageView"),
                            RECT((tile - 34.0) / 2.0, (tile - 34.0) / 2.0, 34, 34));
        id_t sym = sfSymbol(kSheetSyms[i], 30.0);
        if (sym) v1(iv, "setImage:", sym);
        v1(iv, "setTintColor:", ceInk());   /* theme.darkpanel 深色面板图标刷新 */
        v1Long(iv, "setContentMode:", 1);
        v1Long(iv, "setAutoresizingMask:", 45);   /* 四边弹性边距恒居中 */
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(box, "addSubview:", iv);
        g_dbSheetTileIcons[i] = iv;
        id_t lb = newLabel(g_dbSheetScroll, cx - colW / 2.0, ty + tile + 4.0,
                           colW, 20, kSheetLabels[i], 13, 0.10,
                           ceMuted());   /* theme.darkpanel */
        if (lb) v1Long(lb, "setTextAlignment:", 1);
        vBool(lb, "setUserInteractionEnabled:", 0);
        g_dbSheetTileLabels[i] = lb;
        /* 2026-12-27 用户圈红:清除对话格描边比别的格重 → 全部格子强制同款 */
        if (g_dbSheetBoxes[vis[0]] && g_dbSheetBoxes[vis[0]] != box) {
            id_t ref0 = g_dbSheetBoxes[vis[0]];
            v1(box, "setBackgroundColor:", m0(ref0, "backgroundColor"));
            v1(box, "setTintColor:", m0(ref0, "tintColor"));
            id_t l0 = m0(ref0, "layer"), l1 = m0(box, "layer");
            if (l0 && l1) {
                #define CE_LDBL(O,SELN) ((double)((double(*)(id_t,SEL_T))objc_msgSend)((O), S(SELN)))
                mD(l1, "setBorderWidth:", CE_LDBL(l0, "borderWidth"));   /* ai.db101 CGFloat=double,float通道写坏值 */
                v1(l1, "setBorderColor:", m0(l0, "borderColor"));
                mD(l1, "setCornerRadius:", CE_LDBL(l0, "cornerRadius"));
                vFloat(l1, "setShadowOpacity:", CE_LDBL(l0, "shadowOpacity"));
                mD(l1, "setShadowRadius:", CE_LDBL(l0, "shadowRadius"));
                #undef CE_LDBL
            }
        }
        id_t hit = initFrame(C("UIButton"),
                             RECT(col * colW, ty - 4.0, colW, rowH));
        v1(hit, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        v1(hit, "setAccessibilityLabel:", ns(kSheetLabels[i]));
        newTap(hit, "doMuse:", 24600 + i);
        v1Long(hit, "setTag:", 24600 + i);
        g_dbSheetHits[i] = hit;
        if (g_actionTarget) {   /* 长按直达添加模式并勾选该工具 */
            id_t lp = m0(K("UILongPressGestureRecognizer"), "alloc");
            lp = lp ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
                lp, S("initWithTarget:action:"), g_actionTarget, S("doMuseSheetLong:")) : NULL;
            if (lp) {
                mD(lp, "setMinimumPressDuration:", 0.45);
                vBool(lp, "setCancelsTouchesInView:", 1);
                v1(hit, "addGestureRecognizer:", lp);
            }
        }
        v1(g_dbSheetScroll, "addSubview:", hit);
        id_t badge = initFrame(C("UIImageView"),
                               RECT(cx + tile / 2.0 - 10, ty - 6, 20, 20));
        id_t bs = sfSymbol("checkmark.circle.fill", 18.0);
        if (bs) v1(badge, "setImage:", bs);
        v1(badge, "setTintColor:", ceAccent());
        vBool(badge, "setHidden:", dbSheetPickPos(i) >= 0 ? 0 : 1);
        vBool(badge, "setUserInteractionEnabled:", 0);
        v1(g_dbSheetScroll, "addSubview:", badge);
        g_dbSheetBadges[i] = badge;
    }
    dbSheetSyncChrome();
    dbSheetRefreshTiles();
    dbSheetFitHeight();   /* 按内容收高不留大空白(02:04) */
    crumbLog("面板只显未添加工具 每行4个换行 visible=%d quick=%d pages=%d",
             vn, g_dbQuickN, pages);
}
static void dbSheetAddModeSet(int on) {
    if (g_dbSheetConfirming) return;   /* ai.quickpanelnest 吸附中不改添加模式防重置勾选 */
    if (on && dbSheetVisibleCount() <= 0) {
        dbNote("功能都在快捷栏，长按快捷栏按钮移回面板");
        return;   /* 空面板不进添加模式,不留死状态 */
    }
    g_dbSheetAddMode = on ? 1 : 0;
    g_dbSheetPickN = 0;
    dbSheetSyncChrome();
    dbSheetRefreshTiles();
    crumbLog("添加模式直接勾选 on=%d 删中间水泡", on);
}
/* 全选(2026-12-26 02:38用户定):添加按钮去掉替换为全选,保留长按
   进勾选模式;全选一键勾全部可见工具(面板顺序即追加顺序),添加
   保留;已全勾再点取消全选清勾选留在勾选模式。 */
static void dbSheetSelectAll(void) {
    if (!g_dbSheetMask || g_dbSheetConfirming) return;   /* ai.quickpanelnest 吸附中不全选防重置勾选 */
    dbQuickToolsLoad();
    int vis = dbSheetVisibleCount();
    if (vis <= 0) { dbNote("功能都在快捷栏，长按快捷栏按钮移回面板"); return; }
    if (g_dbSheetAddMode && g_dbSheetPickN >= vis) {
        g_dbSheetPickN = 0;
        dbSheetRefreshTiles();
        dbSheetSyncChrome();
        crumbLog("取消全选清勾选 留在勾选模式");
        return;
    }
    if (!g_dbSheetAddMode) dbSheetAddModeSet(1);   /* 进勾选模式 */
    g_dbSheetPickN = 0;
    for (int pos = 0; pos < DB_SHEET_SHOW_N; pos++) {
        int idx = kSheetShow[pos];
        if (!dbQuickHas(idx) && g_dbSheetPickN < DB_SHEET_N)
            g_dbSheetPick[g_dbSheetPickN++] = idx;
    }
    dbSheetRefreshTiles();
    dbSheetSyncChrome();
    crumbLog("全选一键勾全部 n=%d 添加保留", g_dbSheetPickN);
}
/* 点工具直接勾选/取消:未添加格保留,可多选,勾选先后即追加顺序 */
static void dbSheetPickToggle(int idx, id_t sender) {
    (void)sender;
    if (!g_dbSheetAddMode || !g_dbSheetMask || g_dbSheetConfirming) return;   /* ai.quickpanelnest 吸附中不改勾选防角标复活 */
    if (idx < 0 || idx >= DB_SHEET_N) return;
    dbQuickToolsLoad();
    if (dbQuickHas(idx)) return;   /* 已添加不在面板:陈旧格子不勾 */
    int pos = dbSheetPickPos(idx);
    if (pos >= 0) {   /* 再点取消勾选,其余按顺序补位 */
        memmove(&g_dbSheetPick[pos], &g_dbSheetPick[pos + 1],
                sizeof(int) * (g_dbSheetPickN - pos - 1));
        g_dbSheetPickN--;
        dbSheetRefreshTiles();
        dbSheetSyncChrome();   /* 全选/取消全选标题跟随 */
        crumbLog("取消勾选工具 idx=%d n=%d", idx, g_dbSheetPickN);
        return;
    }
    if (g_dbSheetPickN >= DB_SHEET_N) return;
    g_dbSheetPick[g_dbSheetPickN++] = idx;   /* 勾选先后顺序即追加排列顺序 */
    dbSheetRefreshTiles();
    dbSheetSyncChrome();   /* 全选/取消全选标题跟随 */
    crumbLog("直接勾选工具 idx=%d n=%d 原格保留", idx, g_dbSheetPickN);
}
/* 添加按钮作容器(2026-12-26 01:59用户定,17:28文案确定改添加):选中面板图标点添加后,
   图标先消失动画飞入添加按钮;快捷栏功能按钮再从添加按钮释放到
   快捷栏;数量多时超一行排第二行,按钮逐个释放到对应行位置。轻量动画:只克隆小图标/小药丸走
   UIView补间,不用已删水泡的整泡扭曲/看门狗重活,不移中间不破开。
   顺序仍按勾选先后追加到现有快捷栏末尾,已有顺序原样保留不整表
   替换误删;应用完不自动关闭面板(02:07),被添加工具立刻从面板消失。 */
static int g_dbSheetFlyIdx[DB_SHEET_N], g_dbSheetFlyN, g_dbSheetFlyGen;
static int g_dbSheetFlyLeft;
static double g_dbSheetFlyOkX, g_dbSheetFlyOkY;
static id_t g_dbSheetFlyHost;
static CGRect_t dbSheetRectInHost(id_t v, id_t host) {
    CGRect_t f = frameOf(v);
    if (!v || !host || m0(v, "superview") == host) return f;
    CGRect_t r = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
        v, S("convertRect:toView:"), RECT(0, 0, f.size.w, f.size.h), host);
    return r.size.w > 0 ? r : f;
}
static void dbSheetFlyFinish(void) {
    /* 点添加面板不会自动关闭(2026-12-26 02:07用户定):添加动画
       后留在面板,退出添加模式,用户手动关;快捷栏保持顶在面板
       上方,关面板时才落回原位置 */
    g_dbSheetConfirming = 0;
    g_dbSheetAddMode = 0; g_dbSheetPickN = 0;
    if (g_dbSheetCard) vBool(g_dbSheetCard, "setUserInteractionEnabled:", 1);
    if (g_dbSheetMask) dbSheetRenderTiles();   /* 已添加消失,高度收紧 */
    crumbLog("添加容器释放完成 面板不自动关闭 退出添加模式用户手动关");
    dbNote("已添加到快捷栏");
}
static void onMuseSheetFlyStep(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int code = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    int gen = code / 100, step = code % 100;
    if (gen != g_dbSheetFlyGen || step < 0 || step >= g_dbSheetFlyN) return;
    int idx = g_dbSheetFlyIdx[step];
    /* 两行下沉全部可见:释放到对应行列位置,不用滚动前推 */
    dbQuickBarRevealTool(idx, CE_TOOL_OPEN);
    id_t host = g_dbSheetFlyHost;
    id_t real = g_dbQuickBtns[idx];
    if (!host || !real || m0(real, "superview") != g_dbQuickBar) {
        if (real) mD(real, "setAlpha:", 1.0);
        if (--g_dbSheetFlyLeft <= 0) dbSheetFlyFinish();
        return;
    }
    CGRect_t bf = frameOf(g_dbQuickBar), rf = frameOf(real);
    CGPoint_t off = contentOffsetOf(g_dbQuickBar);
    CGRect_t to = RECT(bf.origin.x + rf.origin.x - off.x,
                       bf.origin.y + rf.origin.y, rf.size.w, rf.size.h);
    id_t pill = btnGhost(kSheetQuickLabels[idx],
                         RECT(g_dbSheetFlyOkX - 22, g_dbSheetFlyOkY - 11, 44, 22), 13);
    vBool(pill, "setUserInteractionEnabled:", 0);
    mD(pill, "setAlpha:", 0.95);
    v1(host, "addSubview:", pill);
    v1(host, "bringSubviewToFront:", pill);
    v0(pill, "retain"); v0(real, "retain");   /* ai.quickcrashfix2 飞行动画裸指针保活,点来点去重建不闪退 */
    id_t cls = K("UIView");
    unsigned long opts = (1UL << 2) | (1UL << 16);   /* BeginFromCurrentState+CurveEaseOut */
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        CE_TOOL_OPEN, 0.0, opts,
        (void *)(void (^)(void))^{ vR(pill, "setFrame:", to); mD(pill, "setAlpha:", 1.0); },
        (void *)(void (^)(int))^(int fin) { (void)fin;
            mD(real, "setAlpha:", 1.0);   /* 克隆落位才显真按钮,不重影 */
            v0(pill, "removeFromSuperview"); v0(pill, "release"); v0(real, "release");
            if (--g_dbSheetFlyLeft <= 0) dbSheetFlyFinish();
        });
    crumbLog("添加容器释放按钮 idx=%d step=%d/%d 两行下沉释放到对应行",
             idx, step + 1, g_dbSheetFlyN);
}
static void dbSheetFlyReleaseStart(void) {
    dbQuickBarRebuild();
    for (int i = 0; i < g_dbSheetFlyN; i++)   /* 真按钮先藏,克隆落位才显 */
        if (g_dbQuickBtns[g_dbSheetFlyIdx[i]])
            mD(g_dbQuickBtns[g_dbSheetFlyIdx[i]], "setAlpha:", 0.0);
    g_dbSheetFlyLeft = g_dbSheetFlyN;
    for (int i = 0; i < g_dbSheetFlyN; i++)   /* 逐个释放到对应行,间隔0.13 */
        dbLater("doMuseSheetFlyStep:",
                mLong(K("NSNumber"), "numberWithInt:", g_dbSheetFlyGen * 100 + i),
                0.02 + i * 0.13);
}
static void dbSheetConfirm(void) {
    if (g_dbQuickDragActive) { dbNote("拖动中，先松手再添加"); return; }   /* ai.quickorb 拖中添加防落位覆盖 */
    crumbLog("面板添加入口 pick=%d addMode=%d", g_dbSheetPickN, g_dbSheetAddMode);
    if (!g_dbSheetAddMode || g_dbSheetConfirming) return;
    if (g_dbSheetPickN <= 0) { dbNote("先点工具勾选"); return; }
    dbQuickToolsLoad();
    g_dbSheetFlyN = 0;
    for (int i = 0; i < g_dbSheetPickN && g_dbQuickN < DB_SHEET_N; i++) {
        int idx = g_dbSheetPick[i];
        if (idx < 0 || idx >= DB_SHEET_N || idx == 7 || idx == 10) continue;
        if (dbQuickHas(idx)) continue;   /* 防重复添加 */
        g_dbQuickOrder[g_dbQuickN++] = idx;
        g_dbSheetFlyIdx[g_dbSheetFlyN++] = idx;
    }
    dbQuickToolsSave();
    g_dbSheetToolBottom = 0;   /* 快捷栏已有按钮:空栏底边覆盖作废 */
    crumbLog("添加直接应用追加快捷栏 added=%d n=%d 已有顺序保留不整表替换",
             g_dbSheetFlyN, g_dbQuickN);
    id_t host = g_dbSheetMask ? m0(g_dbSheetMask, "superview") : NULL;
    if (g_dbSheetFlyN <= 0 || !host || !g_dbSheetOkBtn) {
        dbQuickBarRebuild();
        g_dbSheetAddMode = 0; g_dbSheetPickN = 0;   /* 不自动关闭(02:07) */
        if (g_dbSheetMask) dbSheetRenderTiles();
        dbNote("已添加到快捷栏");
        return;
    }
    g_dbSheetConfirming = 1;
    g_dbSheetFlyGen++;
    g_dbSheetFlyHost = host;
    if (g_dbSheetCard) vBool(g_dbSheetCard, "setUserInteractionEnabled:", 0);
    CGRect_t okF = dbSheetRectInHost(g_dbSheetOkBtn, host);
    g_dbSheetFlyOkX = okF.origin.x + okF.size.w / 2.0;
    g_dbSheetFlyOkY = okF.origin.y + okF.size.h / 2.0;
    /* 第一程:面板图标消失飞入添加按钮(克隆小图标,原格淡出) */
    g_dbSheetFlyLeft = 0;
    id_t cls = K("UIView");
    for (int i = 0; i < g_dbSheetFlyN; i++) {
        int idx = g_dbSheetFlyIdx[i];
        id_t box = g_dbSheetBoxes[idx];
        CGRect_t from = box ? dbSheetRectInHost(box, host)
                            : RECT(g_dbSheetFlyOkX - 32, g_dbSheetFlyOkY + 60, 64, 64);
        id_t clone = initFrame(C("UIView"), from);
        applyGlassEx(clone, 16.0, NULL, 0.10, 0, ceCard(),
                     CE_GLASS_STYLE_REGULAR);
        vBool(clone, "setUserInteractionEnabled:", 0); vBool(clone, "setAccessibilityElementsHidden:", 1);
        id_t iv = initFrame(C("UIImageView"),
                            RECT((from.size.w - 34) / 2.0, (from.size.h - 34) / 2.0, 34, 34));
        id_t sym = sfSymbol(kSheetSyms[idx], 30.0);
        if (sym) v1(iv, "setImage:", sym);
        v1(iv, "setTintColor:", ceInk());   /* theme.darkpanel 克隆图标 */
        v1Long(iv, "setContentMode:", 1);
        v1Long(iv, "setAutoresizingMask:", 45);   /* ai.quickpanelnest 克隆收缩图标恒居中不偏落点 */
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(clone, "addSubview:", iv);
        v1Long(clone, "setTag:", 24950);   /* ai.quickpanelnest 切页清吸附克隆 */
        v1(host, "addSubview:", clone);
        v1(host, "bringSubviewToFront:", clone);
        v0(clone, "retain");   /* ai.quickcrashfix2 吸入动画裸指针保活 */
        /* ai.quickpanelnest 原格同步慢慢消失:与克隆同delay起步,前0.20s
           easeIn渐隐(box含嵌套图标+label+badge一体),克隆飞走时原格
           已被吸走不残留不瞬消;hit同刻停用防点隐形格 */
        { id_t tileBox = box, tileLb = g_dbSheetTileLabels[idx];
          id_t tileBadge = g_dbSheetBadges[idx];
          if (g_dbSheetHits[idx]) vBool(g_dbSheetHits[idx], "setUserInteractionEnabled:", 0);
          if (tileBox) v0(tileBox, "retain");
          if (tileLb) v0(tileLb, "retain");
          if (tileBadge) v0(tileBadge, "retain");
          ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
              cls, S("animateWithDuration:delay:options:animations:completion:"),
              0.20, i * 0.04, (1UL << 2),   /* CurveEaseInOut慢慢消失 */
              (void *)(void (^)(void))^{ dbSheetTileAlphaViews(tileBox, tileLb, 0.0);
                  if (tileBadge) mD(tileBadge, "setAlpha:", 0.0); },
              (void *)(void (^)(int))^(int fin) { (void)fin;
                  if (tileBadge) vBool(tileBadge, "setHidden:", 1);
                  if (tileBox) v0(tileBox, "release");
                  if (tileLb) v0(tileLb, "release");
                  if (tileBadge) v0(tileBadge, "release"); }); }
        g_dbSheetFlyLeft++;
        /* ai.quickpanelnest 克隆delay期alpha0不上屏叠原格(防12格奶白双影),
           起飞帧才显;飞行走center+transform缩放图标随框吸小不逐帧改frame */
        mD(clone, "setAlpha:", 0.0);
        { id_t layer = m0(clone, "layer");
          id_t kc = K("CAKeyframeAnimation");
          id_t ka = (kc && layer) ? m1(kc, "animationWithKeyPath:", ns("opacity")) : NULL;
          if (ka) { ceAnim120(ka);
              id_t vals[4]; vals[0]=numd(0.0); vals[1]=numd(1.0); vals[2]=numd(1.0); vals[3]=numd(0.0);
              v1(ka, "setValues:", arrOf(vals, 4));
              id_t kt[4]; kt[0]=numd(0.0); kt[1]=numd(0.03); kt[2]=numd(0.65); kt[3]=numd(1.0);
              v1(ka, "setKeyTimes:", arrOf(kt, 4));
              mD(ka, "setDuration:", CE_TOOL_OPEN);
              mD(ka, "setBeginTime:", ceAnimBeginTime(i * 0.04));
              v1(ka, "setFillMode:", ns("backwards"));
              m2(layer, "addAnimation:forKey:", ka, ns("panelnest.absorb")); } }
        unsigned long opts = (1UL << 2) | (1UL << 16);   /* BeginFromCurrentState+CurveEaseIn加速吸入 */
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            CE_TOOL_OPEN, i * 0.04, opts,
            (void *)(void (^)(void))^{ dbQuickSetCenter(clone, g_dbSheetFlyOkX, g_dbSheetFlyOkY);
                CGAffine_t tr = {0.3125, 0, 0, 0.3125, 0, 0};
                ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(clone, S("setTransform:"), tr); },
            (void *)(void (^)(int))^(int fin) { (void)fin;
                v0(clone, "removeFromSuperview"); v0(clone, "release");
                if (--g_dbSheetFlyLeft <= 0) dbSheetFlyReleaseStart();
            });
    }
    crumbLog("添加按钮作容器 面板图标飞入添加 n=%d 轻量动画不用水泡",
             g_dbSheetFlyN);
    if (g_dbSheetFlyLeft <= 0) dbSheetFlyReleaseStart();
}
/* 清空按钮作容器(2026-12-26 02:02用户定):清空所有快捷栏功能
   按钮也作容器存图标和快捷栏按钮——点清空先把快捷栏按钮按
   先来后到(快捷栏顺序)逐个吸到清空按钮里,再按同一顺序从
   清空按钮释放面板图标回面板格子。轻量动画同添加容器:只克隆
   小药丸/小图标走UIView补间,不用水泡重活。两行按钮全部可见
   直接按行列位置吸入。存空串
   重启不复活默认四件(01:33口径不变)。 */
static int g_dbSheetClearIdx[DB_SHEET_N], g_dbSheetClearN, g_dbSheetClearGen;
static int g_dbSheetClearLeft;
static double g_dbSheetClearX, g_dbSheetClearY;
static id_t g_dbSheetClearHost;
static void dbSheetClearFinish(void) {
    g_dbSheetClearing = 0;
    if (g_dbSheetCard) vBool(g_dbSheetCard, "setUserInteractionEnabled:", 1);
    if (g_dbQuickBar) vBool(g_dbQuickBar, "setUserInteractionEnabled:", 1);
    if (g_dbSheetScroll)   /* 释放完回第一页看全部功能 */
        ((void (*)(id_t, SEL_T, CGPoint_t, int))objc_msgSend)(
            g_dbSheetScroll, S("setContentOffset:animated:"), (CGPoint_t){0, 0}, 1);
    dbSheetSyncChrome();
    crumbLog("清空容器释放完成 面板图标全部回面板 n=%d", g_dbSheetClearN);
    dbNote("已清空快捷栏，功能已回面板");
}
static void dbSheetClearApply(void) {   /* 吸完才真清空+重渲染,释放前藏格 */
    g_dbQuickN = 0;
    dbQuickToolsSave();
    dbQuickBarRebuild();
    g_dbSheetResetPage = 1;   /* 清空后回面板第一页 */
    if (g_dbSheetMask) dbSheetRenderTiles();
    for (int i = 0; i < g_dbSheetClearN; i++) {   /* 真格先藏,克隆落位才显 */
        int idx = g_dbSheetClearIdx[i];
        dbSheetTileAlphaIdx(idx, 0.0);   /* ai.quickpanelnest 藏格收口含hit停用 */
    }
    g_dbSheetClearLeft = g_dbSheetClearN;
    for (int i = 0; i < g_dbSheetClearN; i++)   /* 先来后到逐个释放 */
        dbLater("doMuseSheetClearStep:",
                mLong(K("NSNumber"), "numberWithInt:",
                      g_dbSheetClearGen * 1000 + 100 + i),
                0.04 + i * 0.16);
    crumbLog("清空容器吸入完成 真清空重渲染 开始释放面板图标 n=%d",
             g_dbSheetClearN);
}
static void onMuseSheetClearStep(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int code = obj && respondsTo(obj, "intValue") ? (int)mLL(obj, "intValue") : -1;
    int gen = code / 1000, phase = (code % 1000) / 100, step = code % 100;
    if (gen != g_dbSheetClearGen || step < 0 || step >= g_dbSheetClearN) return;
    int idx = g_dbSheetClearIdx[step];
    id_t host = g_dbSheetClearHost;
    id_t cls = K("UIView");
    if (phase == 0) {   /* 第一程:快捷栏按钮吸入清空按钮 */
        dbQuickBarRevealTool(idx, 0.20);   /* 两行全部可见直接吸 */
        id_t real = g_dbQuickBtns[idx];
        CGRect_t from;
        if (real && m0(real, "superview") == g_dbQuickBar &&
            !((int (*)(id_t, SEL_T))objc_msgSend)(real, S("isHidden"))) {
            CGRect_t bf = frameOf(g_dbQuickBar), rf = frameOf(real);
            CGPoint_t off = contentOffsetOf(g_dbQuickBar);
            from = RECT(bf.origin.x + rf.origin.x - off.x,
                        bf.origin.y + rf.origin.y, rf.size.w, rf.size.h);
            mD(real, "setAlpha:", 0.0);   /* 克隆起飞真按钮消失 */
        } else {   /* 云电脑非豆包隐藏等:从快捷栏中部起吸,不丢序 */
            CGRect_t bf = g_dbQuickBar ? frameOf(g_dbQuickBar)
                                       : RECT(g_dbSheetClearX - 46, g_dbSheetClearY - 80, 92, 32);
            from = RECT(bf.origin.x + bf.size.w / 2.0 - 46,
                        bf.origin.y + 2, 92, 32);
            if (real) mD(real, "setAlpha:", 0.0);
        }
        id_t pill = btnGhost(kSheetQuickLabels[idx], from, 13);
        vBool(pill, "setUserInteractionEnabled:", 0);
        v1(host, "addSubview:", pill);
        v1(host, "bringSubviewToFront:", pill);
        v0(pill, "retain");   /* ai.quickcrashfix2 清空吸入裸指针保活 */
        CGRect_t to = RECT(g_dbSheetClearX - 22, g_dbSheetClearY - 11, 44, 22);
        unsigned long opts = (1UL << 2) | (1UL << 16);   /* DawnUI 关闭 dawn-exit easeIn吸入 */
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            CE_TOOL_CLOSE, 0.0, opts,
            (void *)(void (^)(void))^{ vR(pill, "setFrame:", to); mD(pill, "setAlpha:", 0.0); },
            (void *)(void (^)(int))^(int fin) { (void)fin;
                v0(pill, "removeFromSuperview"); v0(pill, "release");
                if (--g_dbSheetClearLeft <= 0) dbSheetClearApply();
            });
        crumbLog("清空容器吸入按钮 idx=%d step=%d/%d 先来后到",
                 idx, step + 1, g_dbSheetClearN);
        return;
    }
    /* 第二程:面板图标从清空按钮释放回面板格子 */
    /* 不分页:图标都在往下排的行里,直接释放到格子 */
    id_t box = g_dbSheetBoxes[idx];
    if (!host || !box) {
        dbSheetTileAlphaIdx(idx, 1.0);   /* ai.quickpanelnest 显格收口含hit恢复防清空后点不动 */
        if (--g_dbSheetClearLeft <= 0) dbSheetClearFinish();
        return;
    }
    CGRect_t to = dbSheetRectInHost(box, host);
    id_t clone = initFrame(C("UIView"),
                           RECT(g_dbSheetClearX - 10, g_dbSheetClearY - 10, 20, 20));
    applyGlassEx(clone, 16.0, NULL, 0.10, 0, ceCard(),
                 CE_GLASS_STYLE_REGULAR);
    vBool(clone, "setUserInteractionEnabled:", 0); vBool(clone, "setAccessibilityElementsHidden:", 1);
    id_t iv = initFrame(C("UIImageView"),
                        RECT(-7, -7, 34, 34));   /* ai.quickpanelnest 生长克隆20起步图标先居中,mask45长到64仍居中 */
    id_t sym = sfSymbol(kSheetSyms[idx], 30.0);
    if (sym) v1(iv, "setImage:", sym);
    v1(iv, "setTintColor:", ceInk());   /* theme.darkpanel 克隆图标 */
    v1Long(iv, "setContentMode:", 1);
    v1Long(iv, "setAutoresizingMask:", 45);   /* ai.quickpanelnest 克隆收缩图标恒居中不偏落点 */
    vBool(iv, "setUserInteractionEnabled:", 0);
    v1(clone, "addSubview:", iv);
    mD(clone, "setAlpha:", 0.0);
    v1(host, "addSubview:", clone);
    v1(host, "bringSubviewToFront:", clone);
    v0(clone, "retain"); v0(box, "retain");   /* ai.quickcrashfix2 清空释放裸指针保活 */
    unsigned long opts = (1UL << 2) | (1UL << 16);   /* EaseOut释放 */
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls, S("animateWithDuration:delay:options:animations:completion:"),
        CE_TOOL_OPEN, 0.0, opts,
        (void *)(void (^)(void))^{ vR(clone, "setFrame:", to); mD(clone, "setAlpha:", 1.0); },
        (void *)(void (^)(int))^(int fin) { (void)fin;
            dbSheetTileAlphaIdx(idx, 1.0);   /* ai.quickpanelnest 克隆落位才显真格含hit恢复,不重影不点不动 */
            v0(clone, "removeFromSuperview"); v0(clone, "release"); v0(box, "release");
            if (--g_dbSheetClearLeft <= 0) dbSheetClearFinish();
        });
    crumbLog("清空容器释放面板图标 idx=%d step=%d/%d 先来后到",
             idx, step + 1, g_dbSheetClearN);
}
static void dbSheetClearQuick(void) {
    if (g_dbQuickDragActive) { dbNote("拖动中，先松手再清空"); return; }
    dbQuickToolsLoad();
    if (g_dbSheetClearing || g_dbSheetConfirming) return;
    if (g_dbQuickN <= 0) { dbNote("快捷栏已空，功能都在面板"); return; }
    g_dbSheetClearN = 0;
    for (int i = 0; i < g_dbQuickN; i++)   /* 先来后到:快捷栏顺序原样 */
        g_dbSheetClearIdx[g_dbSheetClearN++] = g_dbQuickOrder[i];
    g_dbSheetAddMode = 0; g_dbSheetPickN = 0;   /* 添加模式中点清空先取消勾选 */
    dbSheetSyncChrome(); dbSheetRefreshTiles();
    id_t host = g_dbSheetMask ? m0(g_dbSheetMask, "superview") : NULL;
    if (!host || !g_dbSheetClearBtn) {   /* 无面板兜底:直接清空 */
        g_dbQuickN = 0; dbQuickToolsSave(); dbQuickBarRebuild();
        g_dbSheetResetPage = 1;
        if (g_dbSheetMask) dbSheetRenderTiles();
        crumbLog("清空所有快捷栏功能 n=%d 全部回面板", g_dbSheetClearN);
        dbNote("已清空快捷栏，功能已回面板");
        return;
    }
    g_dbSheetClearing = 1;
    g_dbSheetClearGen++;
    g_dbSheetClearHost = host;
    if (g_dbSheetCard) vBool(g_dbSheetCard, "setUserInteractionEnabled:", 0);
    if (g_dbQuickBar) vBool(g_dbQuickBar, "setUserInteractionEnabled:", 0);
    CGRect_t cf = dbSheetRectInHost(g_dbSheetClearBtn, host);
    g_dbSheetClearX = cf.origin.x + cf.size.w / 2.0;
    g_dbSheetClearY = cf.origin.y + cf.size.h / 2.0;
    g_dbSheetClearLeft = g_dbSheetClearN;
    for (int i = 0; i < g_dbSheetClearN; i++)
        dbLater("doMuseSheetClearStep:",
                mLong(K("NSNumber"), "numberWithInt:",
                      g_dbSheetClearGen * 1000 + i),
                0.02 + i * 0.13);
    crumbLog("清空按钮作容器 快捷栏按钮吸入清空 n=%d 先来后到 轻量动画不用水泡",
             g_dbSheetClearN);
}
/* 长按快捷栏按钮移回面板(01:33用户定):只删这一项,其余顺序
   原样保留;面板开着时原地重渲染让它立刻回面板 */
/* ai.quickedit4 快捷栏多选拖动(17:40用户定):长按进编辑全员抖动
   无红×无✔无完成;点选多选(选中停抖蓝圈放大,其余继续抖);
   已选中项上拖动整组克隆跟手满聊天界面拖着玩,原位半透明占位,
   拖出去空位剩下按钮实时补齐动画;近槽插入预览让位,松手落位
   持久化;远释放克隆弹簧飞回原位、补位恢复原序;删除多选吸入。 */
static int g_dbQuickEdit;
/* g_dbQuickEditSelMask 前置声明在重建处 */
static id_t g_dbQuickEditBlankTap;
static int dbQuickEditSelCount(void) {
    int n = 0; unsigned int m = g_dbQuickEditSelMask;
    while (m) { n += (int)(m & 1u); m >>= 1; }
    return n;
}
static int dbQuickEditIsSel(int idx) {
    return idx >= 0 && idx < DB_SHEET_N &&
           (g_dbQuickEditSelMask & (1u << idx)) != 0;
}
static void dbQuickEditJiggle(id_t b, int idx, int on, double amp) { /* ai.quickorbblur 选中抖幅加大只抖动无底色 */
    if (!b) return;
    id_t layer = m0(b, "layer");
    if (!layer) return;
    if (!on) { v1(layer, "removeAnimationForKey:", ns("quick.jiggle")); return; }
    /* ai.db101 快捷栏抖动查bug:已有动画直接return会让选中抖幅
       (0.035->0.055)永不生效;按amp记tag,幅变才重起,同幅不重起防相位跳 */
    { static char kJigAmp;
      id_t prev = objc_getAssociatedObject(b, &kJigAmp);
      double prevAmp = prev ? mDouble(prev, "doubleValue") : -1.0;
      int has = respondsTo(layer, "animationForKey:") &&
                m1(layer, "animationForKey:", ns("quick.jiggle")) != NULL;
      if (has && fabs(prevAmp - amp) < 0.001) return;
      objc_setAssociatedObject(b, &kJigAmp, numd(amp), 1); }
    id_t rot = basicAnim("transform.rotation.z", numd(-amp/2),   /* ai.quickreturnanim 落位抖动半幅起对称不单侧偏摆 */
                         numd(amp/2), 0.13, (idx % 5) * 0.026, 1, 1e9);
    if (rot) { keepAnim(rot);
        /* ai.db101 无限抖动不钉120帧(全员抖动发热)+往返端点
           easeInOut速度连续,旧easeOut每半周期顿挫 */
        ceAnimSlow(rot);
        id_t tf = m1(K("CAMediaTimingFunction"), "functionWithName:",
                     ns("easeInEaseOut"));
        if (tf) v1(rot, "setTimingFunction:", tf);
        m2(layer, "addAnimation:forKey:", rot, ns("quick.jiggle")); }
}
/* 拖动态(克隆/原序/预览序)前置声明,sync 要认拖动中原按钮半透明 */
static int g_dbQuickDragMoved, g_dbQuickDragValid;
static int g_dbQuickDragIdx[DB_SHEET_N], g_dbQuickDragN;
static int g_dbQuickDragOrig[DB_SHEET_N], g_dbQuickDragOrigN;
static int g_dbQuickDragPreview[DB_SHEET_N], g_dbQuickDragPreviewN;
static id_t g_dbQuickDragClones[DB_SHEET_N];
static int g_dbQuickDragAnchor = -1;   /* ai.quickabsorb 拖动指锚点,第二指 pan 不抢拖动/不误结束 */
static int g_dbQuickAbsorbLatch;
static id_t g_dbQuickParticleLink;      /* ai.quickparticle 磁吸粒子 displayLink */
static double g_dbQuickConverge;        /* 0展开 1铁屑聚集指尖 */
static double g_dbQuickParticleT0, g_dbQuickParticleLastT;
static int g_dbQuickDelGen;
static void dbQuickParticleLinkStart(void);
static void dbQuickParticleLinkStop(void);  /* ai.quickdelfade 删除钮等落位慢慢消失 */       /* ai.quickabsorb 吸附指未松不转水泡,松指清 */
static double g_dbQuickDragFlyT0[DB_SHEET_N];      /* 吸附飞行起始时刻,0=未飞 */
static double g_dbQuickDragFlyFromX[DB_SHEET_N], g_dbQuickDragFlyFromY[DB_SHEET_N];
static CGRect_t g_dbQuickDragHome[DB_SHEET_N];
static double g_dbQuickDragOffX[DB_SHEET_N], g_dbQuickDragOffY[DB_SHEET_N];
/* ai.quickorb 小水泡物理(21:03用户定):拖动胶囊缩小成不规则小圆泡,
   弹簧+轨道+噪声自由运动,手指不动也动;松手慢慢恢复胶囊回原位。
   与已砍大水泡无关:无驻留/盾层/成泡,只是拖组克隆的运动形态 */
static double g_dbQuickOrbX[DB_SHEET_N], g_dbQuickOrbY[DB_SHEET_N];
static double g_dbQuickOrbVX[DB_SHEET_N], g_dbQuickOrbVY[DB_SHEET_N];
static double g_dbQuickOrbS[DB_SHEET_N];   /* 每克隆泡化量0胶囊1小圆泡 */
/* ai.quickdraglag 圆泡倍数(21:32用户定):按选中个数查表随机分配,
   4个1/0.8/0.6/0.4,5个1/0.7/0.5/0.3/0.1,6个1/0.9/0.7/0.6/0.4/0.2,
   12个分4组四档x3;基准42pt呼吸1.025封顶43.05<左上44圆钮。
   当前直径平滑趋向目标,吸附换表不瞬跳 */
static double g_dbQuickOrbMul[DB_SHEET_N], g_dbQuickOrbDia[DB_SHEET_N];
static double g_dbQuickOrbU[DB_SHEET_N], g_dbQuickOrbJit[DB_SHEET_N];   /* ai.quickdragalgo 持久秩+抖动,吸附不重洗全员 */
static double g_dbQuickOrbLastW[DB_SHEET_N], g_dbQuickOrbLastH[DB_SHEET_N];
static double g_dbQuickOrbLastSW[DB_SHEET_N];
static double g_dbQuickOrbLastTA[DB_SHEET_N];
static id_t g_dbQuickDragCloneLayer[DB_SHEET_N], g_dbQuickDragCloneTitle[DB_SHEET_N];
static int g_dbQuickFrameN, g_dbQuickFrameSlow, g_dbQuickFrameWorse;
static int g_dbQuickBoundsWrites, g_dbQuickParticleDots, g_dbQuickWatchdogLogged;
static double g_dbQuickTickMaxMs, g_dbQuickDragBeginT;
double pow(double, double);
static double dbQuickRand01(void) { unsigned int r = 0; arc4random_buf(&r, sizeof(r)); return (r % 100000) / 100000.0; }
/* ai.quickdragalgo 倍数算法(21:56用户:表只是参考不行写算法):
   分层秩u保证有大有小不全小,几何档位,最小19.5pt可辨(旧0.1档4.2pt
   与粒子同尺寸看不见),最大40呼吸41<左上44,吸附只给新泡找最大空隙
   已有泡不重洗不塌缩,直径限速平滑过渡 */
static void dbQuickOrbAssignMuls(int redraw, int onlyPos) {
    int n = g_dbQuickDragN; if (n < 1) return;
    if (redraw) {
        double u[DB_SHEET_N];
        for (int i = 0; i < n; i++) u[i] = (i + 0.15 + 0.7 * dbQuickRand01()) / n;
        for (int i = n - 1; i > 0; i--) {
            int j = (int)(dbQuickRand01() * (i + 1)); if (j > i) j = i;
            double t = u[i]; u[i] = u[j]; u[j] = t;
        }
        for (int k = 0; k < n; k++) {
            g_dbQuickOrbU[k] = u[k];
            g_dbQuickOrbJit[k] = exp((dbQuickRand01() - 0.5) * 0.06);
        }
    }
    if (n == 1) { g_dbQuickOrbMul[0] = 34.0 / 42.0; return; }
    int G = n <= 6 ? n : (n <= 12 ? 4 : 5);
    double dmax = n <= 12 ? 40.0 : (40.0 - (n - 12) * 0.5 > 34.0 ? 40.0 - (n - 12) * 0.5 : 34.0);
    double ratio = 1.0 + 0.39 * (n - 1); if (ratio > 2.05) ratio = 2.05;
    double dmin = n <= 12 ? dmax / ratio : 19.0;
    for (int k = 0; k < n; k++) {
        if (!redraw && k != onlyPos) continue;   /* ai.quickdragalgo 吸附冻结已有直径只给新泡赋值不塌缩 */
        int g = (int)(g_dbQuickOrbU[k] * G); if (g >= G) g = G - 1; if (g < 0) g = 0;
        double dia = dmax * pow(dmin / dmax, G > 1 ? (double)g / (G - 1) : 0);
        dia *= g_dbQuickOrbJit[k] > 0 ? g_dbQuickOrbJit[k] : 1.0;
        if (dia < 18.8) dia = 18.8; if (dia > 40.5) dia = 40.5;
        g_dbQuickOrbMul[k] = dia / 42.0;
    }
}
static double g_dbQuickOrbAmt;             /* 全组泡化量平滑值 */
static int g_dbQuickOrbRestoreGen;
static unsigned int g_dbQuickOrbPendingMask;   /* ai.quickdragalgo 飞回待交接集sync不误显 */
static unsigned int g_dbQuickOrbLandedMask;
static int g_dbQuickDelQueued, g_dbQuickPanelDropBusy;
static unsigned int g_dbQuickDelQueuedMask;   /* ai.quickreturnanim 排队删除快照选集变化即取消不误删 */
static void dbQuickEditDelete(void);   /* ai.quickreturnanim 排队删除前置声明 */   /* ai.quickreturnanim 展开期点删除排队落位自动执行/面板飞格期删除不提前 */   /* ai.quickreturnanim 圆已落位集:删除钮与胶囊恢复并行展开不等B播完 */
static double g_dbQuickDragStartX, g_dbQuickDragStartY;
static double g_dbQuickDragLastX, g_dbQuickDragLastY;
static double g_dbQuickDragVelX, g_dbQuickDragVelY;
static int g_dbQuickDragTarget;   /* 预览插入位(剩余序坐标),-1=远拖补位 */
/* ai.quicknobubble 水泡功能已砍(2026-12-26用户定):双指成泡/驻留盾/
   散泡/团泡/彩球逻辑整链删除,只留长按直拖粒子+第二指点剩余按钮吸附。
   防闪退:无水泡视图/盾层/散泡克隆/displayLink残留,中断走拖动取消回原位。 */
static id_t g_dbQuickAbsorbGesture;
static id_t g_dbQuickParticleLayer;   /* ai.quickfullparticle 全粒子层 */
static double g_dbQuickParticlePathT;
static int g_dbQuickLongDrag, g_dbQuickLongDragIdx = -1;   /* ai.quicklongdrag 长按直拖中 */
static int g_dbQuickPanDead, g_dbQuickLongDead;   /* ai.quickbaseline 双驱动单路取消不互杀 */
static void dbQuickAbsorbEnsure(void);
static void dbQuickDragAbort(const char *why);
/* ai.quickabsorb 克隆挂窗口顶层全屏拖,不被页面/dock/输入栏压住裁剪 */
static id_t dbQuickOverlayHost(void) {
    id_t host = g_dbQuickBar ? m0(g_dbQuickBar, "superview") : NULL;
    id_t win = host && respondsTo(host, "window") ? m0(host, "window") : NULL;
    return win ? win : host;
}
static CGPoint_t dbQuickHostToOverlay(double x, double y) {
    id_t host = g_dbQuickBar ? m0(g_dbQuickBar, "superview") : NULL;
    id_t ov = dbQuickOverlayHost();
    if (!host || !ov || host == ov || !respondsTo(host, "convertPoint:toView:"))
        return (CGPoint_t){x, y};
    return ((CGPoint_t (*)(id_t, SEL_T, CGPoint_t, id_t))objc_msgSend)(
        host, S("convertPoint:toView:"), (CGPoint_t){x, y}, ov);
}
static CGRect_t dbQuickRectHostToOverlay(CGRect_t r) {
    CGPoint_t p = dbQuickHostToOverlay(r.origin.x, r.origin.y);
    return RECT(p.x, p.y, r.size.w, r.size.h);
}
/* ce.kit 内置框架接口(src/core/ce_kit.c 编进主二进制) */
extern double ce_kit_clamp(double, double, double);
extern const char *ce_kit_version(void); extern int ce_kit_particle_budget(int,int,int); /* framework.big CEKit静态大框架 */
extern void *CGPathCreateMutable(void);   /* ai.quickperf 粒子路径走CG直建,免每帧数百UIBezierPath分配 */
extern void CGPathAddEllipseInRect(void *, const void *, CGRect_t);
extern void CGPathRelease(void *);
extern void *CGPathCreateWithRoundedRect(CGRect_t, double, double, const void *);   /* ai.quickdraglag 影路径量化更新 */
/* ai.quickglasssel 选中保液态玻璃(18:21用户:不要蓝底别动玻璃)
   ai.quickorbblur 释放只抖动(22:23用户:底色朦胧去掉只抖动不要底色层):
   选中不放大不软影不停抖,抖幅加大区分,配置一帧不换。 */
static void dbQuickSetCenter(id_t v, double cx, double cy);
/* ai.quickdelbtn 选中粒子环(22:28用户:选中抖动保留+粒子区分不变长):
   虚线椭圆环挂钮自身layer跟随抖动,轨道全在bounds内不变长不重叠;
   lineDashPhase交合成器零tick零主线程,ceAnimSlow30档不发热;
   减弱动态静止点环仍可区分(补orbblur零区分缺口) */
static void dbQuickSelParticles(id_t b, int idx, int on) {
    if (!b) return;
    id_t layer = m0(b, "layer"); if (!layer) return;
    id_t subs = respondsTo(layer, "sublayers") ? m0(layer, "sublayers") : NULL;
    unsigned long sn = subs ? countOf(subs) : 0;
    id_t found = NULL;
    for (unsigned long i = 0; i < sn; i++) {
        id_t sl = atIndex(subs, i);
        id_t nm = sl && respondsTo(sl, "name") ? m0(sl, "name") : NULL;
        if (nm && respondsTo(nm, "isEqualToString:") &&
            ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(nm, S("isEqualToString:"), ns("quick.sel.particles")))
            found = sl;
    }
    /* ai.db101 环按bounds建:抖动transform下frame已变形,旧版拿frame
       尺寸建环会漂移;bounds才是钮自身坐标 */
    CGRect_t bf = respondsTo(b, "bounds")
        ? ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(b, S("bounds"))
        : frameOf(b);
    if (found && (fabs(frameOf(found).size.w - bf.size.w) > 1.0 || fabs(frameOf(found).size.h - bf.size.h) > 1.0)) {
        v0(found, "removeFromSuperlayer"); found = NULL;   /* 栏宽变化旧环作废重建 */
    }
    if (!on) { if (found) v0(found, "removeFromSuperlayer"); return; }
    if (found) { v1(found, "setStrokeColor:", m0(ceAccent(), "CGColor")); return; }   /* ai.quickdelbtn 主题色切换旧环跟随 */
    if (bf.size.w < 20.0) return;
    id_t ring = m0(K("CAShapeLayer"), "layer");
    if (!ring) return;
    v1(ring, "setName:", ns("quick.sel.particles"));
    vR(ring, "setFrame:", RECT(0, 0, bf.size.w, bf.size.h));
    void *path = CGPathCreateMutable();
    if (path) {
        CGPathAddEllipseInRect(path, NULL,
            RECT(6.0, 5.0, bf.size.w - 12.0, bf.size.h - 10.0));
        v1(ring, "setPath:", (id_t)path); CGPathRelease(path);
    }
    id_t clear = m0(K("UIColor"), "clearColor");
    if (clear) v1(ring, "setFillColor:", m0(clear, "CGColor"));
    v1(ring, "setStrokeColor:", m0(ceAccent(), "CGColor"));
    mD(ring, "setLineWidth:", 3.0);
    v1(ring, "setLineCap:", ns("round"));
    double perim = 3.14159 * ((bf.size.w - 12.0) / 2.0 + (bf.size.h - 10.0) / 2.0);
    double spacing = perim / 10.0; if (spacing < 8.0) spacing = 8.0;
    id_t dash = m0(K("NSMutableArray"), "array");
    if (dash) { v1(dash, "addObject:", numd(0.01));
                v1(dash, "addObject:", numd(spacing));
                v1(ring, "setLineDashPattern:", dash); }
    vFloat(ring, "setOpacity:", 0.9f);
    { id_t fade = basicAnim("opacity", numd(0), numd(0.9), 0.15, 0, 0, 0);   /* ai.quickreturnanim 粒子环淡入不pop */
      if (fade) { ceAnimSlow(fade); m2(ring, "addAnimation:forKey:", fade, ns("quick.sel.fade")); } }
    v1(layer, "addSublayer:", ring);
    if (!UIAccessibilityIsReduceMotionEnabled()) {
        double frac = (idx % 5) / 5.0;
        id_t flow = basicAnim("lineDashPhase", numd(-spacing * frac),
                              numd(-spacing * (1.0 + frac)), 1.25, 0, 0, 1e9);
        if (flow) { ceAnimSlow(flow); v1(flow, "setTimingFunction:", m1(K("CAMediaTimingFunction"), "functionWithName:", ns("linear")));   /* ai.quickdelbtn 粒子匀速流不脉动 */   /* ai.quickdelbtn 粒子环30档不钉120防发热 */
            m2(ring, "addAnimation:forKey:", flow, ns("quick.sel.flow")); }
    }
}
static void dbQuickEditSync(void) {
    for (int i = 0; i < DB_SHEET_N; i++) {
        id_t b = g_dbQuickBtns[i];
        if (!b) continue;
        int sel = g_dbQuickEdit && dbQuickEditIsSel(i);
        int dragging = 0;
        if (g_dbQuickDragActive)
            for (int k = 0; k < g_dbQuickDragN; k++)
                if (g_dbQuickDragIdx[k] == i) dragging = 1;
        int wasSel = (g_dbQuickEditPrevSelMask & (1u << i)) != 0;
        int wasDragging = (g_dbQuickEditPrevDragMask & (1u << i)) != 0; (void)wasDragging;
        if (sel != wasSel) { /* ai.quickorbblur 选中变化重起抖动换抖幅,无放大无底色;ai.quickcrashfix2 id_t裸指针block不保活,此处无block直改 */
            id_t bl0 = m0(b, "layer");
            if (bl0) { v1(bl0, "removeAnimationForKey:", ns("quick.jiggle"));
                       v1(bl0, "removeAnimationForKey:", ns("quick.jiggle.decay")); }
            /* build387 不抹模型transform:抖动是CA动画,抹掉会杀foot按压0.96 */
        }
        dbQuickEditJiggle(b, i, g_dbQuickEdit && !dragging && !(g_dbQuickOrbPendingMask & (1u << i)) && !UIAccessibilityIsReduceMotionEnabled(), sel ? 0.055 : 0.035); /* ai.quickorbblur 全员抖动选中抖幅大 ai.quickdelbtn 飞回pending不挂抖落位相位干净 */
        dbQuickSelParticles(b, i, sel && !dragging && !(g_dbQuickOrbPendingMask & (1u << i)));   /* ai.quickdelbtn 选中粒子环落位后才显 */
        mD(b, "setAlpha:", (dragging || (g_dbQuickOrbPendingMask & (1u << i))) ? 0.0 : 1.0);   /* ai.quickorb 原位完全不显示无残影 ai.quickdragalgo 飞回待交接不误显 */
        { /* ai.quickorbblur 无条件清影:选中软影叠成朦胧底色,脏检查会残留 */
            id_t layer = m0(b, "layer");
            if (layer) {
                mD(layer, "setBorderWidth:", 0.0);
                vFloat(layer, "setShadowOpacity:", 0.0f);
                mD(layer, "setShadowRadius:", 0.0);
                v1(layer, "setShadowPath:", NULL);
            }
        }
        v1Long(b, "setAccessibilityTraits:", sel ? 17 : 1);   /* Button|Selected */
        /* build387 dragging同不抹transform */
    }
    g_dbQuickEditPrevSelMask = g_dbQuickEdit ? g_dbQuickEditSelMask : 0;
    { unsigned int dm = 0;
      if (g_dbQuickDragActive)
          for (int k = 0; k < g_dbQuickDragN; k++) dm |= (1u << g_dbQuickDragIdx[k]);
      g_dbQuickEditPrevDragMask = dm; }
    int n = dbQuickEditSelCount();
    if (g_dbQuickEditBar && g_dbQuickBar) {   /* ai.quickdelpos 删除钮不重叠落点 */
        if (g_dbSheetCard) {
            /* ai.quickdelbottom 删除按钮始终在面板最底层(19:12):面板开恒钉
               面板底部槽居中(p2按钮位),内容层最底(玻璃层之上index1,
               格子/页点/清空钮之下不压内容),busy/行数变化不漂移;
               占清空槽,选中或删除中清空钮隐藏,消失完回 */
            /* ai.db101 已在面板内且层级正确不重复insert(每次sync
               重排层级=闪烁/布局抖) */
            if (m0(g_dbQuickEditBar, "superview") != g_dbSheetCard) {
                if (respondsTo(g_dbSheetCard, "insertSubview:atIndex:"))
                    mCN(g_dbSheetCard, "insertSubview:atIndex:", g_dbQuickEditBar, 1);
                else v1(g_dbSheetCard, "addSubview:", g_dbQuickEditBar);
            }
            double cw = g_dbSheetCardW > 0 ? g_dbSheetCardW : frameOf(g_dbSheetCard).size.w;
            double ch = g_dbSheetH > 0 ? g_dbSheetH : frameOf(g_dbSheetCard).size.h;
            vR(g_dbQuickEditBar, "setFrame:",
               RECT((cw - 108.0) / 2.0, ch - 48.0, 108, CE_BTN_H));
            if (g_dbQuickEditDelBtn && !g_dbQuickDelExpanding)
                vR(g_dbQuickEditDelBtn, "setFrame:", RECT(0, 0, 108, CE_BTN_H));
            if (g_dbSheetHintLbl) vBool(g_dbSheetHintLbl, "setHidden:", 0);
            if (g_dbSheetClearBtn)
                vBool(g_dbSheetClearBtn, "setHidden:", (n > 0 || g_dbQuickDelBusy) ? 1 : 0);
        } else {
            /* ai.quickdelpos2 面板收起删钮回快捷栏上方居中(19:10截图箭头位) */
            id_t qhost = m0(g_dbQuickBar, "superview");
            if (qhost && m0(g_dbQuickEditBar, "superview") != qhost)
                v1(qhost, "addSubview:", g_dbQuickEditBar);
            id_t dhost = m0(g_dbQuickEditBar, "superview");
            CGRect_t bf = dhost ? dbSheetRectInHost(g_dbQuickBar, dhost) : frameOf(g_dbQuickBar);
            double W = screenBounds().size.w;
            vR(g_dbQuickEditBar, "setFrame:", RECT((W - 108.0) / 2.0, bf.origin.y - 44, 108, CE_BTN_H));   /* ai.quickreturnanim 删除钮恒36高与面板分支一致不跳高 */
            if (g_dbQuickEditDelBtn && !g_dbQuickDelExpanding) vR(g_dbQuickEditDelBtn, "setFrame:", RECT(0, 0, 108, CE_BTN_H));
            if (qhost) v1(qhost, "bringSubviewToFront:", g_dbQuickEditBar);
        }
        /* ai.quickdelbtn 删除钮等全部落位才出现(22:32用户:没落回原位
           删除钮就出现挡住):pending门加sync本体,13处sync都挡;
           形态讨论定版保留带字胶囊108宽不放大(计数语义清/不更挡路),
           出现从小圆展开:圆径=钮高纯横向长到108,标题后段淡入 */
        if (g_dbQuickEditDelBtn && !g_dbQuickDelBusy) { char dt0[32];   /* ai.quickreturnanim 删除中不刷删除(0) */ snprintf(dt0, sizeof(dt0), "删除（%d）", n);
            btnRetitle(g_dbQuickEditDelBtn, dt0); }   /* ai.quickreturnanim 计数三通道同字先写好再露面,展开/按压不再露灰删除(0) */
        int wantDel = (g_curDockTab == 2 && ((g_dbQuickEdit && n > 0 && !g_dbQuickDragActive &&
              (g_dbQuickOrbPendingMask & ~g_dbQuickOrbLandedMask) == 0 && !g_dbQuickPanelDropBusy) || g_dbQuickDelBusy)) ? 1 : 0;   /* ai.quickreturnanim 圆落位即展开与恢复并行 */
        vBool(g_dbQuickEditBar, "setHidden:", wantDel ? 0 : 1);   /* ai.quickpageleave 删除钮只限Chat界面 */
        if (wantDel && !g_dbQuickDelShown && !g_dbQuickDelBusy &&
            g_dbQuickEditDelBtn && !UIAccessibilityIsReduceMotionEnabled()) {
            double dh = frameOf(g_dbQuickEditBar).size.h;
            if (dh < 30.0) dh = 36.0;
            id_t db2 = g_dbQuickEditDelBtn;
            g_dbQuickDelExpanding = 1;
            int capDelGen = ++g_dbQuickDelExpandGen;
            vBool(db2, "setEnabled:", 1);   /* ai.quickreturnanim 展开期不禁用:禁用态露灰字且不可点,删除入口pending门已挡 */
            dbQuickSetCenter(db2, 54.0, dh / 2.0);
            vR(db2, "setBounds:", RECT(0, 0, dh, dh));   /* ai.quickdelbtn 小圆起点圆径=钮高 */
            roundView(db2, dh / 2.0);
            id_t dtl = respondsTo(db2, "titleLabel") ? m0(db2, "titleLabel") : NULL;
            if (dtl) mD(dtl, "setAlpha:", 0.0);
            v0(db2, "retain"); if (dtl) v0(dtl, "retain");
            id_t clsD = K("UIView");
            ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                clsD, S("animateWithDuration:delay:options:animations:completion:"),
                0.24, 0.0, (1UL << 1) | (1UL << 2) | (2UL << 16),   /* ai.quickreturnanim 删除展开期可点排队不吞点按 */
                (void *)(void (^)(void))^{ vR(db2, "setBounds:", RECT(0, 0, 108, dh)); },
                (void *)(void (^)(int))^(int fin) { (void)fin;
                    if (capDelGen == g_dbQuickDelExpandGen) {
                        g_dbQuickDelExpanding = 0;
                        vBool(db2, "setEnabled:", 1);
                    }
                    v0(db2, "release"); if (dtl) v0(dtl, "release"); });   /* ai.quickreturnanim 展开完不再全量sync顿一帧 */
            if (dtl) ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                clsD, S("animateWithDuration:delay:options:animations:completion:"),
                0.12, 0.06, (1UL << 1) | (1UL << 2) | (2UL << 16),   /* ai.quickreturnanim 删除标题钮宽过半再显不截断不空白 */
                (void *)(void (^)(void))^{ mD(dtl, "setAlpha:", 1.0); },
                (void *)(void (^)(int))^(int fin) { (void)fin; });
            crumbLog("ai.quickdelbtn 删除钮全部落位后小圆展开 n=%d", n);
        }
        if (!wantDel && g_dbQuickDelExpanding) { g_dbQuickDelExpanding = 0; g_dbQuickDelExpandGen++;
            if (g_dbQuickEditDelBtn) { vBool(g_dbQuickEditDelBtn, "setEnabled:", 1);
                vR(g_dbQuickEditDelBtn, "setBounds:", RECT(0, 0, 108, CE_BTN_H));   /* ai.quickreturnanim 展开作废复位bounds/标题不留半宽 */
                id_t dtl2 = respondsTo(g_dbQuickEditDelBtn, "titleLabel") ? m0(g_dbQuickEditDelBtn, "titleLabel") : NULL;
                if (dtl2) mD(dtl2, "setAlpha:", 1.0); } }   /* ai.quickdelbtn 展开作废代次旧completion不提前可点 */
        g_dbQuickDelShown = wantDel;
    }
}

/* ai.quicknobubble 重建拖动链(水泡删除时误删段按现行定版重写):
   长按直拖粒子/多选/第二指吸附/落位飞回/删除,无成泡驻留散泡。 */
static void dbQuickParticleLayerClear(void) {
    if (g_dbQuickParticleLayer) {
        v0(g_dbQuickParticleLayer, "removeFromSuperlayer");
        g_dbQuickParticleLayer = NULL;
    }
}
static void dbQuickParticleLayerFront(void) { /* ai.quickorbblur 粒子提层:吸附克隆bringToFront盖粒子层,泡内粒子被雾面玻璃糊朦胧 */
    if (!g_dbQuickParticleLayer) return;
    id_t host = dbQuickOverlayHost();
    id_t hl = host ? m0(host, "layer") : NULL;
    if (!hl) return;
    v0(g_dbQuickParticleLayer, "removeFromSuperlayer");
    v1(hl, "addSublayer:", g_dbQuickParticleLayer);
}
static void dbQuickDragCleanupClones(void) {
    for (int k = 0; k < DB_SHEET_N; k++) {
        if (g_dbQuickDragClones[k]) {
            id_t cl = m0(g_dbQuickDragClones[k], "layer");
            if (cl) v0(cl, "removeAllAnimations");
            v0(g_dbQuickDragClones[k], "removeFromSuperview");
            g_dbQuickDragClones[k] = NULL;
            g_dbQuickDragCloneLayer[k] = NULL;
            g_dbQuickDragCloneTitle[k] = NULL;
        }
        g_dbQuickDragFlyT0[k] = 0;
    }
    dbQuickParticleLayerClear();
}
static void dbQuickParticleTick(void);
static void onQuickParticleTick(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    dbQuickParticleTick();
}
static void dbQuickParticleLinkStart(void) {
    if (g_dbQuickParticleLink || !g_actionTarget) return;
    id_t cls = K("CADisplayLink");
    if (!cls) return;
    id_t link = ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        cls, S("displayLinkWithTarget:selector:"), g_actionTarget,
        S("doQuickParticleTick:"));
    if (!link) return;
    ceAnim120(link);   /* ai.quickdraglag DisplayLink钉120帧同CA动画口径 */
    v0(link, "retain");
    id_t runLoop = m0(K("NSRunLoop"), "mainRunLoop");
    if (runLoop) m2(link, "addToRunLoop:forMode:", runLoop, ns("kCFRunLoopCommonModes") /* ai.quickdragalgo 真值kCFRunLoopCommonModes,字面量NSRunLoopCommonModes是永不运行的mode=link死tick零帧 */);
    g_dbQuickParticleLink = link;
    g_dbQuickParticleT0 = CACurrentMediaTime();
    g_dbQuickParticleLastT = 0;
    crumbLog("ai.quickdragalgo DisplayLink启动 mode=kCFRunLoopCommonModes");
}
static void dbQuickParticleLinkStop(void) {
    if (g_dbQuickParticleLink) {
        v0(g_dbQuickParticleLink, "invalidate");
        v0(g_dbQuickParticleLink, "release");
        g_dbQuickParticleLink = NULL;
    }
    dbQuickParticleLayerClear();
}
static double dbQuickParticlePhase(int idx) {
    unsigned int h = (unsigned int)(idx + 1) * 2654435761u;
    return (h % 6283) / 1000.0;
}
static void dbQuickSetCenter(id_t v, double cx, double cy) {
    ((void (*)(id_t, SEL_T, CGPoint_t))objc_msgSend)(v, S("setCenter:"), (CGPoint_t){cx, cy});
}
static CGRect_t g_dbQuickPreviewFrame[DB_SHEET_N];
static void dbQuickDragPreviewLayout(void) {
    if (!g_dbQuickBar) return;
    double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
    /* build228 预览补位同铺满换行口径:整排铺满才上移,胶囊不切割 */
    CGRect_t frames[DB_SHEET_N];
    dbQuickFlowFrames(g_dbQuickDragPreview, g_dbQuickDragPreviewN, W, frames);
    for (int i = 0; i < g_dbQuickDragPreviewN; i++) {
        int idx = g_dbQuickDragPreview[i];
        id_t b = (idx >= 0 && idx < DB_SHEET_N) ? g_dbQuickBtns[idx] : NULL;
        if (!b || m0(b, "superview") != g_dbQuickBar) continue;
        CGRect_t to = frames[i];
        /* ai.quickdraglag 补位只动真变位按钮:位置没变/被拖原按钮
           (alpha0)不起弹簧,横扫槽位不再全员重启12条动画 */
        int dragging = 0;
        for (int k = 0; k < g_dbQuickDragN; k++)
            if (g_dbQuickDragIdx[k] == idx) dragging = 1;
        CGRect_t last = g_dbQuickPreviewFrame[idx];
        int same = fabs(last.origin.x - to.origin.x) < 0.5 &&
                   fabs(last.origin.y - to.origin.y) < 0.5 &&
                   fabs(last.size.w - to.size.w) < 0.5;
        g_dbQuickPreviewFrame[idx] = to;
        if (same) continue;
        if (dragging) { vR(b, "setFrame:", to); continue; }
        animFrameEase(b, to, CE_ANIM_CLOSE, 1);   /* ai.quickedit4 拖出去空位实时补齐动画 */
    }
}
static void dbQuickDragUpdatePreview(double px, double py) {
    if (!g_dbQuickDragActive || !g_dbQuickBar) return;
    int remain[DB_SHEET_N], rn = 0;
    for (int i = 0; i < g_dbQuickDragOrigN; i++) {
        int idx = g_dbQuickDragOrig[i], inDrag = 0;
        for (int k = 0; k < g_dbQuickDragN; k++)
            if (g_dbQuickDragIdx[k] == idx) inDrag = 1;
        if (!inDrag) remain[rn++] = idx;
    }
    CGRect_t bf = frameOf(g_dbQuickBar);
    int near = px >= bf.origin.x - 24 && px <= bf.origin.x + bf.size.w + 24 &&
               py >= bf.origin.y - 56 && py <= bf.origin.y + bf.size.h + 56;
    if (near && g_dbSheetMask && g_dbSheetCard) {
        /* ai.quickdelbtn 面板优先:近栏下扩侵入卡顶48pt,卡内一律落面板
           预览切仅剩余补位,不误判近槽换位 */
        id_t phost = m0(g_dbQuickBar, "superview");
        CGRect_t pr = phost ? dbSheetRectInHost(g_dbSheetCard, phost) : RECT(0,0,0,0);
        if (px >= pr.origin.x && px <= pr.origin.x + pr.size.w &&
            py >= pr.origin.y && py <= pr.origin.y + pr.size.h) near = 0;
    }
    int target = -1;
    if (near) {
        /* build228 落点判定同铺满换行口径:逐个插入位模拟整序排版,
           取拖动态首颗槽中心离手指最近的插入位(前两开关固定底行) */
        double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
        double bestD = 1e18;
        for (int i = 0; i <= rn; i++) {
            int seq[DB_SHEET_N], sn = 0;
            for (int j = 0; j < i; j++) seq[sn++] = remain[j];
            int slotPos = sn;
            for (int k = 0; k < g_dbQuickDragN; k++) seq[sn++] = g_dbQuickDragIdx[k];
            for (int j = i; j < rn; j++) seq[sn++] = remain[j];
            CGRect_t frames[DB_SHEET_N];
            dbQuickFlowFrames(seq, sn, W, frames);
            double cx = bf.origin.x + frames[slotPos].origin.x
                      + frames[slotPos].size.w / 2.0;
            double cy = bf.origin.y + frames[slotPos].origin.y + 17.0;
            double d = (px - cx) * (px - cx) + (py - cy) * (py - cy);
            if (d < bestD) { bestD = d; target = i; }
        }
    }
    if (target == g_dbQuickDragTarget && g_dbQuickDragPreviewN == rn + (target >= 0 ? g_dbQuickDragN : 0))
        return;
    g_dbQuickDragTarget = target;
    int pn = 0;
    if (target < 0) {
        for (int i = 0; i < rn; i++) g_dbQuickDragPreview[pn++] = remain[i];
    } else {
        for (int i = 0; i < target && i < rn; i++) g_dbQuickDragPreview[pn++] = remain[i];
        for (int k = 0; k < g_dbQuickDragN; k++) g_dbQuickDragPreview[pn++] = g_dbQuickDragIdx[k];
        for (int i = target; i < rn; i++) g_dbQuickDragPreview[pn++] = remain[i];
    }
    g_dbQuickDragPreviewN = pn;
    dbQuickDragPreviewLayout();
}
static void dbQuickParticleTick(void) {
    if (!g_dbQuickDragActive) { dbQuickParticleLinkStop(); return; }
    double tickT0 = CACurrentMediaTime();
    double now = tickT0;
    double rawDt = g_dbQuickParticleLastT > 0 ? now - g_dbQuickParticleLastT : 0.016;
    /* ai.quickdraglag 帧统计埋点:真机日志验收掉帧,不靠感觉 */
    if (g_dbQuickParticleLastT > 0) {
        g_dbQuickFrameN++;
        if (rawDt > 0.0125) g_dbQuickFrameSlow++;
        if (rawDt > 0.025) g_dbQuickFrameWorse++;
    }
    double dt = rawDt;
    if (dt < 0.001) dt = 0.001; if (dt > 0.05) dt = 0.05;
    g_dbQuickParticleLastT = now;
    int reduce = UIAccessibilityIsReduceMotionEnabled();
    double t = reduce ? 0 : now - g_dbQuickParticleT0;
    double target = (g_dbQuickDragMoved || g_dbQuickLongDrag) ? 1.0 : 0.0;   /* ai.quickbaseline 长按拾起即全粒子不靠越阈 ai.quickparticlevisible 拖起即全粒子 */
    g_dbQuickConverge += (target - g_dbQuickConverge) * (1.0 - exp(-dt / 0.16));
    double cv = g_dbQuickConverge;
    CGPoint_t op = dbQuickHostToOverlay(g_dbQuickDragLastX, g_dbQuickDragLastY);
    id_t host = dbQuickOverlayHost();
    if (host && !g_dbQuickParticleLayer) {
        id_t layer = m0(K("CAShapeLayer"), "layer");   /* ai.quickfullparticle 全粒子层:按钮本体碎成粒子磁吸手指 */
        if (layer) {
            v0(layer, "retain");
            id_t col = ceAccent();
            id_t cg = col && respondsTo(col, "CGColor") ? m0(col, "CGColor") : NULL;
            if (cg) v1(layer, "setFillColor:", cg);
            vFloat(layer, "setOpacity:", 0.85f);
            id_t hl = m0(host, "layer");
            if (hl) v1(hl, "addSublayer:", layer);
            g_dbQuickParticleLayer = layer;
        }
    }
    /* ai.quickorb 小水泡物理模型:半隐式欧拉积分弹簧(刚度110/阻尼比
       0.5欠阻尼有弹性)+每泡独立轨道(半径/角速度/相位各异,手指不动
       也绕指自由运动)+正弦噪声力;近栏落位区泡化量降到0.2展开回
       胶囊看落位,远拖全泡化;减弱动态不泡化只跟手 */
    /* ai.quickdragalgo 近栏连续泡化:栏内0.72已是可辨圆泡(旧二值0.2
       吸附全程还是胶囊看不到圆),离栏90pt渐到1.0,去cv串联提速 */
    double orbTarget = 0.0;
    if (!reduce && (g_dbQuickDragMoved || g_dbQuickLongDrag)) {
        CGRect_t bf2 = frameOf(g_dbQuickBar);
        double odx = bf2.origin.x - g_dbQuickDragLastX;
        if (g_dbQuickDragLastX - (bf2.origin.x + bf2.size.w) > odx)
            odx = g_dbQuickDragLastX - (bf2.origin.x + bf2.size.w);
        if (odx < 0) odx = 0;
        double ody = bf2.origin.y - g_dbQuickDragLastY;
        if (g_dbQuickDragLastY - (bf2.origin.y + bf2.size.h) > ody)
            ody = g_dbQuickDragLastY - (bf2.origin.y + bf2.size.h);
        if (ody < 0) ody = 0;
        double od = sqrt(odx * odx + ody * ody);
        orbTarget = 0.72 + 0.28 * ce_kit_clamp(od / 90.0, 0.0, 1.0);
    }
    g_dbQuickOrbAmt += (orbTarget - g_dbQuickOrbAmt) * (1.0 - exp(-dt / 0.10));
    double amt = g_dbQuickOrbAmt;
    double scrW = screenBounds().size.w, scrH = screenBounds().size.h;
    /* ai.quickdragalgo 粒子总量封顶96+隔帧重建path(旧每克隆18x12=216椭圆/帧) */
    void *path = (g_dbQuickFrameN % 2 == 0) ? CGPathCreateMutable() : NULL;
    id_t txn0 = K("CATransaction"); v0(txn0, "begin");
    vBool(txn0, "setDisableActions:", 1);   /* ai.quickdraglag 整tick禁隐式动画 */
    for (int k = 0; k < g_dbQuickDragN; k++) {
        id_t clone = g_dbQuickDragClones[k];
        if (!clone) continue;
        int idx = g_dbQuickDragIdx[k];
        double ph = dbQuickParticlePhase(idx * 17);   /* ai.quickdraglag 相位只认idx,吸附插入不跳轨 */
        /* ai.quickdraglag 倍数随机分配:目标直径42*倍数,当前平滑趋向 */
        double diaT = 42.0 * (g_dbQuickOrbMul[k] > 0 ? g_dbQuickOrbMul[k] : 0.6);
        if (g_dbQuickOrbDia[k] <= 0) g_dbQuickOrbDia[k] = 32.0;
        { double dd = (diaT - g_dbQuickOrbDia[k]) * (1.0 - exp(-dt / 0.20));
          double mx = 30.0 * dt;   /* ai.quickdragalgo 直径限速防塌缩 */
          g_dbQuickOrbDia[k] += ce_kit_clamp(dd, -mx, mx); }
        double dia = g_dbQuickOrbDia[k];
        double orbitR = g_dbQuickDragN <= 1 ? 12.0
            : 22.0 + (k % 3) * 11.0 + g_dbQuickDragN * 1.2;
        if (orbitR > 58.0) orbitR = 58.0;
        double omega = (k % 2 ? -1.0 : 1.0) * (0.85 + 0.15 * (k % 4));
        double ang = ph + t * omega;
        double tx = op.x + cos(ang) * orbitR;
        double ty = op.y - 24.0 + sin(ang) * orbitR * 0.8
                  + sin(t * 1.7 + ph * 2.0) * 4.0;
        double capX = op.x + g_dbQuickDragOffX[k];
        double capY = op.y + g_dbQuickDragOffY[k];
        tx = capX + (tx - capX) * amt;
        ty = capY + (ty - capY) * amt;
        if (g_dbQuickDragFlyT0[k] > 0 && now - g_dbQuickDragFlyT0[k] > 0.6)
            g_dbQuickDragFlyT0[k] = 0;   /* 吸附飞入由弹簧自然完成 */
        /* 弹簧积分两子步防大dt发散;吸附飞入磁吸簇由弹簧完成 ai.quickbubblefix2 粒子贴克隆按钮中心跟随 */
        for (int sub = 0; sub < 2; sub++) {
            double h = dt / 2.0;
            double ax = 110.0 * (tx - g_dbQuickOrbX[k])
                      - 10.5 * g_dbQuickOrbVX[k]
                      + sin(t * 2.1 + ph * 3.0) * 90.0 * amt;
            double ay = 110.0 * (ty - g_dbQuickOrbY[k])
                      - 10.5 * g_dbQuickOrbVY[k]
                      + cos(t * 1.7 + ph * 2.0) * 70.0 * amt;
            g_dbQuickOrbVX[k] += ax * h;
            g_dbQuickOrbVY[k] += ay * h;
            g_dbQuickOrbX[k] += g_dbQuickOrbVX[k] * h;
            g_dbQuickOrbY[k] += g_dbQuickOrbVY[k] * h;
        }
        if (g_dbQuickOrbX[k] < 24.0) { g_dbQuickOrbX[k] = 24.0; g_dbQuickOrbVX[k] *= 0.4; }
        if (g_dbQuickOrbX[k] > scrW - 24.0) { g_dbQuickOrbX[k] = scrW - 24.0; g_dbQuickOrbVX[k] *= 0.4; }
        if (g_dbQuickOrbY[k] < 56.0) { g_dbQuickOrbY[k] = 56.0; g_dbQuickOrbVY[k] *= 0.4; }
        if (g_dbQuickOrbY[k] > scrH - 36.0) { g_dbQuickOrbY[k] = scrH - 36.0; g_dbQuickOrbVY[k] *= 0.4; }
        double cx = g_dbQuickOrbX[k], cy = g_dbQuickOrbY[k];
        g_dbQuickOrbS[k] += (amt - g_dbQuickOrbS[k]) * (1.0 - exp(-dt / 0.08));   /* ai.quickdragalgo 泡化提速 */
        double bs = g_dbQuickOrbS[k];
        double hw = g_dbQuickDragHome[k].size.w > 0 ? g_dbQuickDragHome[k].size.w : 86.0;
        /* ai.quickorbshape 真几何morph禁非均匀缩放:宽高插值到dia正圆,
           圆角=min(w,h)/2,呼吸均匀1.025封顶36.9<左上44圆钮,不压扁 */
        /* ai.quickdraglag 呼吸改均匀transform scale不进bounds:
           泡化饱和后bounds冻结,玻璃不再逐帧resize重采样;
           bounds变化<0.5pt不写,圆角/影路径随量化档位更新永不置空
           (置空=动态阴影离屏重算),alpha建克隆时设一次tick不写 */
        double shapeM = 1.0 - (1.0 - bs) * (1.0 - bs);   /* ai.quickdragalgo 形状easeOut先圆位置后到 */
        double breathe = 1.0 + 0.025 * sin(t * 3.1 + ph) * shapeM;
        double w = hw + (dia - hw) * shapeM;
        double h = 32.0 + (dia - 32.0) * shapeM;
        double rot = 0.03 * sin(t * 1.3 + ph) * bs
                   + ce_kit_clamp(g_dbQuickOrbVX[k] * 0.0002, -0.04, 0.04);
        CGAffine_t tr = {cos(rot) * breathe, sin(rot) * breathe,
                         -sin(rot) * breathe, cos(rot) * breathe, 0, 0};
        ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(clone, S("setTransform:"), tr);
        if (fabs(w - g_dbQuickOrbLastW[k]) > 1.0 ||
            fabs(h - g_dbQuickOrbLastH[k]) > 1.0) {   /* ai.quickdragalgo morph期1pt量化降玻璃resize */
            g_dbQuickOrbLastW[k] = w; g_dbQuickOrbLastH[k] = h;
            g_dbQuickBoundsWrites++;
            vR(clone, "setBounds:", RECT(0, 0, w, h));
            id_t cl2 = g_dbQuickDragCloneLayer[k];
            if (cl2) {
                double cr = (w < h ? w : h) / 2.0;
                mD(cl2, "setCornerRadius:", cr);
                if (fabs(w - g_dbQuickOrbLastSW[k]) > 4.0 || bs > 0.95) {
                    g_dbQuickOrbLastSW[k] = w;   /* ai.quickdragalgo 影路径稀疏更新 */
                    void *sp = CGPathCreateWithRoundedRect(RECT(0, 0, w, h), cr, cr, NULL);
                    if (sp) { v1(cl2, "setShadowPath:", (id_t)sp); CGPathRelease(sp); }
                    double sr = dia * 0.28; if (sr < 2.0) sr = 2.0; if (sr > 10.0) sr = 10.0;
                    mD(cl2, "setShadowRadius:", sr);
                }
            }
        }
        dbQuickSetCenter(clone, cx, cy);
        { double ta = 1.0 - 1.6 * bs;   /* ai.quickdragalgo 文字早淡出不挤竖条 */ if (ta < 0) ta = 0;
          if (fabs(ta - g_dbQuickOrbLastTA[k]) > 0.02) {
              g_dbQuickOrbLastTA[k] = ta;
              if (g_dbQuickDragCloneTitle[k])
                  mD(g_dbQuickDragCloneTitle[k], "setAlpha:", ta);
          } }   /* ai.quickorb 泡化文字淡出不挤成竖条 */
        if (!path || reduce) continue;
        int per = 96 / (g_dbQuickDragN > 0 ? g_dbQuickDragN : 1);
        if (per < 4) per = 4; if (per > 14) per = 14;
        g_dbQuickParticleDots += per;
        for (int j = 0; j < per; j++) {
            double pph = dbQuickParticlePhase(idx * 31 + j);
            double pang = pph + t * (1.4 + 0.3 * (j % 3));
            double rad = (8.0 + (j % 5) * 5.0) * (1.0 - 0.45 * cv);
            double x = cx + cos(pang) * rad;
            double y = cy + sin(pang) * rad * 0.72;
            double dr = 1.4 + (j % 3) * 0.6;   /* ai.quickparticlevisible 深色粒子浅底可见 */
            CGPathAddEllipseInRect(path, NULL, RECT(x - dr, y - dr, dr * 2, dr * 2));
        }
    }
    if (g_dbQuickParticleLayer) {
        id_t txn = K("CATransaction"); v0(txn, "begin");
        vBool(txn, "setDisableActions:", 1);   /* ai.quickbubblefix2 禁隐式动画粒子不滞后 */
        if (path) v1(g_dbQuickParticleLayer, "setPath:", (id_t)path);
        v0(txn, "commit");
    }
    if (path) CGPathRelease(path);
    v0(txn0, "commit");
    double tickMs = (CACurrentMediaTime() - tickT0) * 1000.0;
    if (tickMs > g_dbQuickTickMaxMs) g_dbQuickTickMaxMs = tickMs;
}
static void dbQuickEditEnsureBar(void) {
    if (g_dbQuickEditBar || !g_dbQuickBar) return;
    id_t host = m0(g_dbQuickBar, "superview");
    if (!host) return;
    id_t bar = initFrame(C("UIView"), RECT(0, 0, 108, 44));
    if (!bar) return;
    v0(bar, "retain");
    vBool(bar, "setHidden:", 1);
    id_t del = btnDanger("删除（0）", RECT(0, 0, 108, 44), 14);   /* ai.quickedit4 删除按钮单层玻璃 */
    if (del) {
        v0(del, "retain");
        newTap(del, "doMuse:", 24623);
        v1(bar, "addSubview:", del);
    }
    v1(host, "addSubview:", bar);
    g_dbQuickEditBar = bar;
    g_dbQuickEditDelBtn = del;
}
static void dbQuickEditExit(void) {
    if (g_dbQuickDragActive) dbQuickDragAbort("退出编辑");
    g_dbQuickEdit = 0;
    g_dbQuickEditSelMask = 0;
    g_dbQuickDelQueued = 0; g_dbQuickPanelDropBusy = 0;   /* ai.quickreturnanim 退编辑清排队不跨轮 */
    g_dbQuickLongDrag = 0; g_dbQuickLongDragIdx = -1;
    g_dbQuickPanDead = 0; g_dbQuickLongDead = 0;
    if (g_dbQuickEditBlankTap) vBool(g_dbQuickEditBlankTap, "setEnabled:", 0);
    if (g_dbQuickAbsorbGesture) vBool(g_dbQuickAbsorbGesture, "setEnabled:", 0);
    dbQuickEditSync();
}
static void onQuickEditBlank(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    if (!g_dbQuickEdit || g_dbQuickDragActive || g_dbQuickDelBusy) return;   /* ai.quickdelfade busy锁空白退出等落位 */
    dbQuickEditExit();
}
static void dbQuickEditEnter(void) {
    if (!g_dbQuickBar) return;
    g_dbQuickEdit = 1;
    g_dbQuickEditSelMask = 0;
    g_dbQuickEditPrevSelMask = 0;
    dbQuickEditEnsureBar();
    dbQuickAbsorbEnsure();
    id_t host = m0(g_dbQuickBar, "superview");
    if (host && !g_dbQuickEditBlankTap && g_actionTarget) {
        id_t tap = m0(K("UITapGestureRecognizer"), "alloc");
        tap = tap ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            tap, S("initWithTarget:action:"), g_actionTarget,
            S("doQuickEditBlank:")) : NULL;
        if (tap) {
            v0(tap, "retain");
            vBool(tap, "setCancelsTouchesInView:", 0);
            v1(tap, "setDelegate:", g_actionTarget);
            if (respondsTo(tap, "setName:")) v1(tap, "setName:", ns("quick.blank"));
            v1(host, "addGestureRecognizer:", tap);
            g_dbQuickEditBlankTap = tap;
        }
    }
    if (g_dbQuickEditBlankTap) vBool(g_dbQuickEditBlankTap, "setEnabled:", 1);
    dbQuickEditSync();
    dbNote("编辑快捷栏：长按直接拖，点选多选；拖着时第二指点剩余按钮吸附加入；点空白退出");
    crumbLog("ai.quickedit4 长按进入抖动编辑 多选拖动 无×无完成");
}
static void dbQuickEditTap(int idx) {
    if (!g_dbQuickEdit || idx < 0 || idx >= DB_SHEET_N) return;
    g_dbQuickEditSelMask ^= (1u << idx);   /* ai.quickedit4 点选多选:再点已选取消,其余选中保留 */
    dbQuickEditEnsureBar();   /* ai.quickdelbottom 点选不置顶,层级位置全交sync(面板内最底层) */
    dbQuickEditSync();
}
static void dbQuickDragBegin(int anchor, double px, double py) {
    if (g_dbQuickDragActive || !g_dbQuickBar || anchor < 0 || anchor >= DB_SHEET_N) return;
    if (!g_dbQuickEdit) dbQuickEditEnter();
    if (!dbQuickEditIsSel(anchor)) g_dbQuickEditSelMask |= (1u << anchor);
    dbQuickToolsLoad();
    id_t host = dbQuickOverlayHost();
    if (!host) return;
    g_dbQuickDragOrigN = g_dbQuickN;
    for (int i = 0; i < g_dbQuickN; i++) g_dbQuickDragOrig[i] = g_dbQuickOrder[i];
    g_dbQuickDragN = 0;
    for (int i = 0; i < g_dbQuickN; i++)
        if (dbQuickEditIsSel(g_dbQuickOrder[i]))
            g_dbQuickDragIdx[g_dbQuickDragN++] = g_dbQuickOrder[i];
    if (g_dbQuickDragN <= 0) return;
    g_dbQuickDragActive = 1;
    g_dbQuickDragMoved = 0;
    g_dbQuickDragValid = 1;
    g_dbQuickDragAnchor = anchor;
    g_dbQuickAbsorbLatch = 0;
    g_dbQuickDragStartX = px; g_dbQuickDragStartY = py;
    g_dbQuickDragLastX = px; g_dbQuickDragLastY = py;
    g_dbQuickDragVelX = 0; g_dbQuickDragVelY = 0;
    g_dbQuickDragTarget = -2;
    g_dbQuickConverge = 0;
    g_dbQuickOrbAmt = 0;
    g_dbQuickFrameN = 0; g_dbQuickFrameSlow = 0;
    g_dbQuickFrameWorse = 0; g_dbQuickTickMaxMs = 0;
    g_dbQuickBoundsWrites = 0; g_dbQuickParticleDots = 0;
    g_dbQuickWatchdogLogged = 0; g_dbQuickDragBeginT = CACurrentMediaTime();
    g_dbQuickOrbRestoreGen++;   /* ai.quickdragalgo 新拖作废旧飞回交接 */
    for (int i = 0; i < DB_SHEET_N; i++) {   /* ai.quickdelbtn 新拖作废面板飞格真格alpha恢复防永久隐形 */
        dbSheetTileAlphaIdx(i, 1.0);   /* ai.quickpanelnest 新拖恢复真格含hit */
    }
    for (int i = 0; i < DB_SHEET_N; i++) {
        id_t b0 = g_dbQuickBtns[i];
        g_dbQuickPreviewFrame[i] = b0 ? frameOf(b0) : RECT(0, 0, 0, 0);
    }
    { /* ai.quickdragalgo 新拖先清旧飞回克隆一次交接清账防双影 */
        id_t subs = respondsTo(host, "subviews") ? m0(host, "subviews") : NULL;
        unsigned long sn = subs ? countOf(subs) : 0;
        id_t dead[64]; int dn2 = 0;
        for (unsigned long i2 = 0; i2 < sn && dn2 < 64; i2++) {
            id_t sv = atIndex(subs, i2);
            if (sv && respondsTo(sv, "tag") &&
                ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 24950)
                dead[dn2++] = sv;
        }
        for (int i2 = 0; i2 < dn2; i2++) v0(dead[i2], "removeFromSuperview");
        g_dbQuickOrbPendingMask = 0; g_dbQuickOrbLandedMask = 0; g_dbQuickDelQueued = 0; g_dbQuickPanelDropBusy = 0;   /* ai.quickreturnanim 新拖清排队不跨轮误删 */
    }
    dbQuickOrbAssignMuls(1, -1);   /* ai.quickdragalgo 起拖分层秩随机分配 */
    dbQuickAbsorbEnsure();
    CGRect_t bf = frameOf(g_dbQuickBar);
    CGPoint_t op = dbQuickHostToOverlay(px, py);
    for (int k = 0; k < g_dbQuickDragN; k++) {
        int idx = g_dbQuickDragIdx[k];
        id_t b = g_dbQuickBtns[idx];
        CGRect_t rf = b ? frameOf(b) : RECT(14, 2, 86, 32);
        CGRect_t home = dbQuickRectHostToOverlay(
            RECT(bf.origin.x + rf.origin.x, bf.origin.y + rf.origin.y,
                 rf.size.w, rf.size.h));
        g_dbQuickDragHome[k] = home;
        g_dbQuickDragOffX[k] = home.origin.x + home.size.w / 2.0 - op.x;
        g_dbQuickDragOffY[k] = home.origin.y + home.size.h / 2.0 - op.y;
        g_dbQuickDragFlyT0[k] = 0;
        g_dbQuickOrbX[k] = home.origin.x + home.size.w / 2.0;   /* ai.quickorb 泡物理初值=原位中心 */
        g_dbQuickOrbY[k] = home.origin.y + home.size.h / 2.0;
        g_dbQuickOrbVX[k] = 0; g_dbQuickOrbVY[k] = 0; g_dbQuickOrbS[k] = 0;
        g_dbQuickOrbDia[k] = 32.0;   /* ai.quickdragalgo 从胶囊高滑向目标不上来就小 */
        g_dbQuickOrbLastSW[k] = 0;
        g_dbQuickOrbLastW[k] = home.size.w; g_dbQuickOrbLastH[k] = home.size.h;
        g_dbQuickOrbLastTA[k] = 1.0;
        id_t clone = btnGhost(kSheetQuickLabels[idx], home, 13);   /* ai.quickglasssel 克隆保液态玻璃 */
        if (clone) {
            vBool(clone, "setUserInteractionEnabled:", 0);
            vBool(clone, "setAccessibilityElementsHidden:", 1);
            v1Long(clone, "setTag:", 24950);
            mD(clone, "setAlpha:", 1.0); /* ai.quickorbblur 克隆不透明去朦胧 */
            { id_t cl0 = m0(clone, "layer"); if (cl0) vFloat(cl0, "setShadowOpacity:", 0.0f); }   /* ai.quickdraglag alpha设一次tick不写 */
            /* ai.quickorbblur 克隆去蓝灰影,叠泡朦胧 */
            v1(host, "addSubview:", clone);
            v1(host, "bringSubviewToFront:", clone);
        }
        g_dbQuickDragClones[k] = clone;
        g_dbQuickDragCloneLayer[k] = clone ? m0(clone, "layer") : NULL;
        g_dbQuickDragCloneTitle[k] = clone && respondsTo(clone, "titleLabel")
            ? m0(clone, "titleLabel") : NULL;
    }
    dbQuickParticleLayerFront(); /* ai.quickorbblur 残留粒子层起拖先回顶防克隆盖整场 */
    dbQuickEditSync();
    dbQuickDragUpdatePreview(px, py);
    dbQuickParticleLinkStart();   /* ai.quickparticle 磁吸铁屑聚集指尖 */
    dbQuickParticleTick();   /* ai.quickdragalgo 首帧同步tick克隆不闪原位 */
    crumbLog("ai.quicklongdrag 拖起 anchor=%d n=%d 粒子跟手", anchor, g_dbQuickDragN);
}
static void dbQuickDragMove(double px, double py) {
    if (!g_dbQuickDragActive) return;
    /* ai.quickdraglag 单驱动:pan+长按双路同坐标去重,tick只走
       DisplayLink(原每触摸采样跑2-3遍全量tick=全程卡主因) */
    if (fabs(px - g_dbQuickDragLastX) < 0.01 &&
        fabs(py - g_dbQuickDragLastY) < 0.01 && g_dbQuickDragMoved) return;
    double dx = px - g_dbQuickDragStartX, dy = py - g_dbQuickDragStartY;
    if (dx * dx + dy * dy > 16.0) g_dbQuickDragMoved = 1;
    g_dbQuickDragVelX = px - g_dbQuickDragLastX;
    g_dbQuickDragVelY = py - g_dbQuickDragLastY;
    g_dbQuickDragLastX = px; g_dbQuickDragLastY = py;   /* ai.quicklongdragfix 阈值内也跟手不钉原位 */
    dbQuickDragUpdatePreview(px, py);
    /* ai.quickdragalgo 看门狗:link正常永不触发,驱动再死补一帧不整组静止 */
    if (g_dbQuickParticleLastT <= 0 ||
        CACurrentMediaTime() - g_dbQuickParticleLastT > 0.05) {
        if (!g_dbQuickWatchdogLogged) { g_dbQuickWatchdogLogged = 1;
            crumbLog("ai.quickdragalgo 看门狗补帧 link未驱动"); }
        dbQuickParticleTick();
    }
}
static void dbQuickDragEnd(int cancelled) {
    if (!g_dbQuickDragActive) return;
    /* ai.quickdelbtn 面板释放落面板(22:30用户:面板展开时在面板里释放
       就放面板不出现在快捷栏):面板判定优先近槽,取消不落面板 */
    int panelDrop = 0;
    if (!cancelled && g_dbSheetMask && g_dbSheetCard && g_dbQuickBar) {
        id_t phost = m0(g_dbQuickBar, "superview");
        CGRect_t pr = phost ? dbSheetRectInHost(g_dbSheetCard, phost) : RECT(0,0,0,0);
        if (g_dbQuickDragLastX >= pr.origin.x &&
            g_dbQuickDragLastX <= pr.origin.x + pr.size.w &&
            g_dbQuickDragLastY >= pr.origin.y &&
            g_dbQuickDragLastY <= pr.origin.y + pr.size.h) panelDrop = 1;
    }
    int commit = !cancelled && !panelDrop && g_dbQuickDragTarget >= 0;
    int order[DB_SHEET_N], on = 0;
    if (commit) {
        for (int i = 0; i < g_dbQuickDragPreviewN; i++) order[on++] = g_dbQuickDragPreview[i];
        crumbLog("ai.quickedit4 近槽落位换位 n=%d", on);
    } else if (panelDrop) {
        for (int i = 0; i < g_dbQuickDragOrigN; i++) {
            int idx = g_dbQuickDragOrig[i], inDrag = 0;
            for (int k = 0; k < g_dbQuickDragN; k++)
                if (g_dbQuickDragIdx[k] == idx) inDrag = 1;
            if (!inDrag) order[on++] = idx;
        }
        crumbLog("ai.quickdelbtn 面板内释放落面板 移出快捷栏剩=%d", on);
    } else {
        for (int i = 0; i < g_dbQuickDragOrigN; i++) order[on++] = g_dbQuickDragOrig[i];
        crumbLog("ai.quickedit4 远释放弹簧回原位 补位恢复 cancelled=%d", cancelled);
    }
    int restoreIdx[DB_SHEET_N], restoreN = g_dbQuickDragN;
    id_t clones[DB_SHEET_N]; CGRect_t homes[DB_SHEET_N]; double dias[DB_SHEET_N];
    for (int k = 0; k < restoreN; k++) {
        restoreIdx[k] = g_dbQuickDragIdx[k];
        clones[k] = g_dbQuickDragClones[k];
        homes[k] = g_dbQuickDragHome[k];
        dias[k] = g_dbQuickOrbDia[k] > 0 ? g_dbQuickOrbDia[k] : 32.0;
        if (dias[k] < 19.0) dias[k] = 19.0; if (dias[k] > 42.0) dias[k] = 42.0;
    }
    g_dbQuickOrbRestoreGen++;
    int capGen = g_dbQuickOrbRestoreGen;
    for (int k = 0; k < restoreN; k++)
        g_dbQuickOrbPendingMask |= (1u << restoreIdx[k]);
    if (panelDrop) g_dbQuickPanelDropBusy = 1;
    g_dbQuickDragActive = 0;
    g_dbQuickDragMoved = 0;
    g_dbQuickDragValid = 0;
    g_dbQuickDragN = 0;
    g_dbQuickDragTarget = -2;
    g_dbQuickDragAnchor = -1;
    g_dbQuickAbsorbLatch = 0; g_dbQuickLongDrag = 0;
    g_dbQuickLongDragIdx = -1;
    dbQuickParticleLinkStop();
    dbQuickParticleLayerClear(); g_dbQuickLongDrag = 0;
    if (panelDrop) {
        /* 先提交数据重建渲染,真格先藏,圆泡飞格落位才显格 */
        memcpy(g_dbQuickOrder, order, sizeof(int) * on);
        g_dbQuickN = on;
        for (int k = 0; k < restoreN; k++)
            g_dbQuickEditSelMask &= ~(1u << restoreIdx[k]);
        dbQuickToolsSave();
        dbQuickBarRebuild();   /* ai.quickdelbtn 落面板才重建,远释放/落位不重建保帧 */
        if (g_dbSheetMask) dbSheetRenderTiles();
    } else if (commit && on > 0) {
        memcpy(g_dbQuickOrder, order, sizeof(int) * on);
        g_dbQuickN = on;
        dbQuickToolsSave();
    }
    double stagger = restoreN > 1 ? (0.16 / (restoreN - 1) < 0.03 ? 0.16 / (restoreN - 1) : 0.03) : 0;   /* ai.quickreturnanim 错峰封顶0.16 */
    double durA = UIAccessibilityIsReduceMotionEnabled() ? 0.12 : 0.34;   /* ai.quickreturnanim A缩短消停滞带 */   /* ai.quickdelbtn 减弱动态恢复段降档 */
    double durB = UIAccessibilityIsReduceMotionEnabled() ? 0.12 : 0.24;
    if (UIAccessibilityIsReduceMotionEnabled()) stagger = 0;
    /* ai.quickparticlevisible 粒子回拢本体可见飞回 ai.quickorb 松手原按钮等克隆落位再显 ai.quickdragalgo 克隆落位即显对应原按钮无空窗 ai.quickdelbtn 圆落位再恢复(22:32用户:释放飞回圆形大小不变,
       落到原位置才慢慢恢复胶囊,不然途中矩形重叠显卡):
       A段只飞center+bounds收圆定格dia,标题隐藏;
       B段落位后bounds长回胶囊/面板格,标题淡入,完成才交接 */
    for (int k = 0; k < restoreN; k++) {
        int capIdx = restoreIdx[k];
        id_t clone = clones[k];
        if (!clone) { g_dbQuickOrbPendingMask &= ~(1u << capIdx); continue; }
        v0(clone, "retain");   /* ai.quickcrashfix2 completion remove+release须先retain配平 */
        CGRect_t to = homes[k];
        id_t tileBox = NULL, tileIcon = NULL, tileLabel = NULL;
        if (panelDrop) {
            tileBox = g_dbSheetBoxes[capIdx];
            tileIcon = g_dbSheetTileIcons[capIdx];
            tileLabel = g_dbSheetTileLabels[capIdx];
            if (tileBox) {
                dbSheetTileAlphaIdx(capIdx, 0.0);   /* ai.quickpanelnest 飞格藏格收口含hit停用 */
                v0(tileBox, "retain");
                if (tileIcon) v0(tileIcon, "retain");
                if (tileLabel) v0(tileLabel, "retain");
                to = dbSheetRectInHost(tileBox, dbQuickOverlayHost());
            } else if (g_dbSheetCard) {
                to = dbSheetRectInHost(g_dbSheetCard, dbQuickOverlayHost());
                to = RECT(to.origin.x + to.size.w / 2.0 - 32,
                          to.origin.y + to.size.h / 2.0 - 32, 64, 64);
            }
        } else {
            int pos = -1;
            for (int i = 0; i < on; i++) if (order[i] == capIdx) pos = i;
            if (pos >= 0 && g_dbQuickBar) {
                /* build235 远释放回原位也按释放时栏位重算终位:起拖时面板
                   展开栏被抬到面板上方,homes是抬升旧位;拖动中面板关闭
                   栏已落回底部,克隆还飞旧位展开、真按钮再从底部跳出
                   (录屏全部释放回来位置不对)。commit/远释放同口径:
                   整序流式帧+当前栏frame,面板仍开则栏在抬升位同样对。 */
                double W = g_dbPageW > 0 ? g_dbPageW : screenBounds().size.w;
                CGRect_t frames[DB_SHEET_N];
                dbQuickFlowFrames(order, on, W, frames);
                CGRect_t bf = frameOf(g_dbQuickBar);
                to = dbQuickRectHostToOverlay(RECT(
                    bf.origin.x + frames[pos].origin.x,
                    bf.origin.y + frames[pos].origin.y,
                    frames[pos].size.w, 34));
                if (k == 0) crumbLog("build235 快捷释放终位按当前栏位重算 commit=%d barY=%.0f toY=%.0f n=%d",
                                     commit, bf.origin.y, to.origin.y, restoreN);
            }
        }
        double dia = dias[k];
        { id_t tl0 = respondsTo(clone, "titleLabel") ? m0(clone, "titleLabel") : NULL;
          if (tl0) { v0(tl0, "retain");
              ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                  K("UIView"), S("animateWithDuration:delay:options:animations:completion:"),
                  0.08, k * stagger, (1UL << 2) | (2UL << 16),
                  (void *)(void (^)(void))^{ mD(tl0, "setAlpha:", 0.0); },   /* ai.quickreturnanim 标题快淡出不瞬消不挤压 */
                  (void *)(void (^)(int))^(int fin0) { (void)fin0; v0(tl0, "release"); }); } }
        CGRect_t cbf = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(clone, S("bounds"));   /* ai.quickreturnanim 读bounds判定呼吸旋转不误判morph */
        int needMorph = (fabs(cbf.size.w - dia) > 1.5 || fabs(cbf.size.h - dia) > 1.5);   /* ai.quickreturnanim 已是圆A段纯平移不逐帧玻璃resize */
        double tcx = to.origin.x + to.size.w / 2.0;
        double tcy = to.origin.y + to.size.h / 2.0;
        id_t cls = K("UIView");
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            durA, k * stagger, (1UL << 2) | (2UL << 16),
            (void *)(void (^)(void))^{ /* ai.quickorb 松手小圆慢慢恢复胶囊回原位 ai.quickdelbtn A段圆飞:圆形大小不变只动center */
                CGAffine_t tr0 = {1, 0, 0, 1, 0, 0};
                ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(clone, S("setTransform:"), tr0);
                if (needMorph) { vR(clone, "setBounds:", RECT(0, 0, dia, dia));
                    roundView(clone, dia / 2.0); }
                dbQuickSetCenter(clone, tcx, tcy);
                { id_t cl3 = m0(clone, "layer");
                  if (cl3) vFloat(cl3, "setShadowOpacity:", 0.0f); } },
            (void *)(void (^)(int))^(int fin) { (void)fin;
                if (capGen != g_dbQuickOrbRestoreGen) {
                    dbSheetTileAlphaIdx(capIdx, 1.0);   /* ai.quickpanelnest 作废飞格真格恢复含hit不隐形不点不动 */
                    v0(clone, "removeFromSuperview"); v0(clone, "release");
                    if (tileBox) { v0(tileBox, "release");
                        if (tileIcon) v0(tileIcon, "release");
                        if (tileLabel) v0(tileLabel, "release"); }
                    return;
                }
                g_dbQuickOrbLandedMask |= (1u << capIdx);   /* ai.quickreturnanim 圆已落位 */
                if ((g_dbQuickOrbPendingMask & ~g_dbQuickOrbLandedMask) == 0 && !panelDrop)
                    dbQuickEditSync();   /* 删除钮与胶囊恢复同帧并行展开不串行等 */
                id_t cls2 = K("UIView");
                if (!panelDrop) { id_t tl = respondsTo(clone, "titleLabel") ? m0(clone, "titleLabel") : NULL;
                    if (tl) { v0(tl, "retain");
                        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                            cls2, S("animateWithDuration:delay:options:animations:completion:"),
                            durB * 0.5, durB * 0.2, (1UL << 2) | (2UL << 16),   /* ai.quickreturnanim 标题淡入随B缩放减弱动态不超时 */
                            (void *)(void (^)(void))^{ mD(tl, "setAlpha:", 1.0); },   /* ai.quickreturnanim 标题独立快淡入不等胶囊长满先空白 */
                            (void *)(void (^)(int))^(int fin3) { (void)fin3; v0(tl, "release"); }); } }
                ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                    cls2, S("animateWithDuration:delay:options:animations:completion:"),
                    durB, 0.0, (1UL << 2) | (2UL << 16),   /* ai.quickreturnanim B easeOut接A尾速不双慢停滞 */
                    (void *)(void (^)(void))^{ /* ai.quickdelbtn B段落位后慢慢恢复胶囊 */
                        vR(clone, "setBounds:", RECT(0, 0, to.size.w, to.size.h));
                        roundView(clone, panelDrop ? 16.0 : to.size.h / 2.0);
                        dbQuickSetCenter(clone, tcx, tcy);
                        if (panelDrop) { mD(clone, "setAlpha:", 0.0);
                            if (tileBox) mD(tileBox, "setAlpha:", 1.0);   /* ai.quickdelbtn 真格交叉淡入不弹出 */
                            if (tileLabel) mD(tileLabel, "setAlpha:", 1.0); } },
                    (void *)(void (^)(int))^(int fin2) { (void)fin2;
                        if (capGen == g_dbQuickOrbRestoreGen && !g_dbQuickDragActive) {
                            g_dbQuickOrbPendingMask &= ~(1u << capIdx);
                            g_dbQuickOrbLandedMask &= ~(1u << capIdx);
                            if (panelDrop) {
                                if (tileBox && m0(tileBox, "superview") == g_dbSheetScroll)
                                    dbSheetTileAlphaIdx(capIdx, 1.0);   /* ai.quickpanelnest 面板落格显格含hit恢复 */
                            } else {
                                id_t ob = g_dbQuickBtns[capIdx];
                                if (ob) mD(ob, "setAlpha:", 1.0);
                            }
                            crumbLog("ai.quickdelbtn 落位恢复完成 idx=%d pending=%u", capIdx, g_dbQuickOrbPendingMask);
                            if (g_dbQuickOrbPendingMask == 0) {
                                g_dbQuickPanelDropBusy = 0;
                                if (panelDrop && g_dbQuickN <= 0) dbQuickEditExit();
                                else dbQuickEditSync();   /* 全部落位删除钮才小圆展开 */
                                if (g_dbQuickDelQueued) { g_dbQuickDelQueued = 0; if (g_dbQuickDelQueuedMask == g_dbQuickEditSelMask) dbQuickEditDelete(); }   /* ai.quickreturnanim 排队删除落位自动执行 */
                            }
                        }
                        v0(clone, "removeFromSuperview"); v0(clone, "release");
                        if (tileBox) { v0(tileBox, "release");
                            if (tileIcon) v0(tileIcon, "release");
                            if (tileLabel) v0(tileLabel, "release"); } });
            });
        g_dbQuickDragClones[k] = NULL;
        g_dbQuickDragCloneLayer[k] = NULL;
        g_dbQuickDragCloneTitle[k] = NULL;
    }
    /* ai.quickdraglag 松手不重建:远释放补位动画回原序/落位直排复用按钮 */
    { double dur = CACurrentMediaTime() - g_dbQuickDragBeginT;
      crumbLog("ai.quickdraglag 拖动帧统计 frames=%d slow=%d worse=%d tickmax=%.2fms n=%d dur=%.2fs fps=%.0f bounds=%d dots=%d",
             g_dbQuickFrameN, g_dbQuickFrameSlow, g_dbQuickFrameWorse,
             g_dbQuickTickMaxMs, restoreN, dur,
             dur > 0.05 ? g_dbQuickFrameN / dur : 0,
             g_dbQuickBoundsWrites, g_dbQuickParticleDots); }
    if (commit) {
        dbQuickBarLayout(g_dbQuickCloudVis);
        for (int i = 0; i < g_dbQuickN; i++) {
            id_t b0 = g_dbQuickBtns[g_dbQuickOrder[i]];
            if (b0) g_dbQuickPreviewFrame[g_dbQuickOrder[i]] = frameOf(b0);
        }
    } else if (!panelDrop) {
        memcpy(g_dbQuickDragPreview, g_dbQuickDragOrig,
               sizeof(int) * g_dbQuickDragOrigN);
        g_dbQuickDragPreviewN = g_dbQuickDragOrigN;
        dbQuickDragPreviewLayout();
    }
    dbQuickEditSync();   /* pending门:删除钮此时不出现 */
    if (panelDrop && g_dbQuickOrbPendingMask == 0 && g_dbQuickN <= 0)
        dbQuickEditExit();   /* ai.quickdelbtn 克隆全nil落面板清空也退编辑 */
    for (int k = 0; k < restoreN; k++) {
        id_t b = g_dbQuickBtns[restoreIdx[k]];
        if (b && !panelDrop) { mD(b, "setAlpha:", 0.0);
            /* ai.quickorbblur 松手只抖动:alpha0期直设identity不放大 */
            { CGAffine_t tr = {1.0, 0, 0, 1.0, 0, 0};
              ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(b, S("setTransform:"), tr); } }
    }
    if (restoreN > 0) dbLater("doQuickOrbRestore:",
        mLong(K("NSNumber"), "numberWithInt:", capGen),
        durA + (restoreN - 1) * stagger + durB + 0.12);   /* ai.quickdelbtn 看门狗=A+B+余量,主裁决completion计数 */
    if (panelDrop) {
        char t[96];
        snprintf(t, sizeof(t), "已移回面板 %d 个快捷工具", restoreN);
        dbNote(t);
    }
}
static void onQuickOrbRestore(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (sender && respondsTo(sender, "intValue") &&
        (int)mLL(sender, "intValue") != g_dbQuickOrbRestoreGen) return;
    g_dbQuickOrbPendingMask = 0; g_dbQuickOrbLandedMask = 0;
    g_dbQuickPanelDropBusy = 0; g_dbQuickDelQueued = 0;
    if (!g_dbQuickDelBusy && !g_dbQuickDragActive) { id_t host2 = dbQuickOverlayHost();   /* ai.quickreturnanim 看门狗清残留克隆不误杀删除释放克隆 */
      id_t subs2 = host2 && respondsTo(host2, "subviews") ? m0(host2, "subviews") : NULL;
      unsigned long sn2 = subs2 ? countOf(subs2) : 0;
      id_t dead2[64]; int dn3 = 0;
      for (unsigned long i2 = 0; i2 < sn2 && dn3 < 64; i2++) { id_t sv = atIndex(subs2, i2);
          if (sv && respondsTo(sv, "tag") && ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 24950) dead2[dn3++] = sv; }
      for (int i2 = 0; i2 < dn3; i2++) v0(dead2[i2], "removeFromSuperview"); }
    for (int i = 0; i < DB_SHEET_N; i++) {
        if (g_dbQuickBtns[i]) mD(g_dbQuickBtns[i], "setAlpha:", 1.0);
        dbSheetTileAlphaIdx(i, 1.0);   /* ai.quickpanelnest 看门狗兜底显面板格含hit恢复 */
    }
    dbQuickEditSync();   /* 拖动中新一轮原位alpha0由sync重申不误显 */
}
/* ai.quicknobubble 第二指吸附捕获:只吸附,不成泡不驻留不吞触摸。 */
static void dbQuickAbsorbTouches(id_t touches, id_t event, int kind);
static void onQuickAbsorbTouchBegan(id_t self, SEL_T cmd, id_t touches, id_t event) {
    (void)cmd; if (respondsTo(self, "setState:")) v1Long(self, "setState:", 1);
    dbQuickAbsorbTouches(touches, event, 0);
}
static void onQuickAbsorbTouchMoved(id_t self, SEL_T cmd, id_t touches, id_t event) {
    (void)cmd; if (respondsTo(self, "setState:")) v1Long(self, "setState:", 2);
    dbQuickAbsorbTouches(touches, event, 1);
}
static void onQuickAbsorbTouchEnded(id_t self, SEL_T cmd, id_t touches, id_t event) {
    (void)cmd; dbQuickAbsorbTouches(touches, event, 2);
    id_t allSet = event && respondsTo(event, "allTouches") ? m0(event, "allTouches") : NULL; /* crash.fix allTouches是NSSet禁objectAtIndex */
    id_t all = allSet && respondsTo(allSet, "allObjects") ? m0(allSet, "allObjects") : NULL;
    unsigned long an = all ? countOf(all) : 0; int remain = 0;
    for (unsigned long i = 0; i < an; i++) { id_t t = atIndex(all, i); long ph = t && respondsTo(t, "phase") ? (long)mLL(t, "phase") : 3; if (ph < 3) remain++; }
    if (respondsTo(self, "setState:")) v1Long(self, "setState:", remain > 0 ? 2 : 3);
}
static void onQuickAbsorbTouchCancelled(id_t self, SEL_T cmd, id_t touches, id_t event) {
    (void)cmd; dbQuickAbsorbTouches(touches, event, 3);
    if (respondsTo(self, "setState:")) v1Long(self, "setState:", 4);
}
static id_t dbQuickAbsorbGestureClass(void) {
    static id_t cls;
    if (cls) return cls;
    cls = K("CEQuickAbsorbGesture");
    if (cls) return cls;
    cls = (id_t)objc_allocateClassPair(C("UIGestureRecognizer"), "CEQuickAbsorbGesture", 0);
    if (!cls) return NULL;
    class_addMethod(cls, S("touchesBegan:withEvent:"), (void *)onQuickAbsorbTouchBegan, "v32@0:8@16@24");
    class_addMethod(cls, S("touchesMoved:withEvent:"), (void *)onQuickAbsorbTouchMoved, "v32@0:8@16@24");
    class_addMethod(cls, S("touchesEnded:withEvent:"), (void *)onQuickAbsorbTouchEnded, "v32@0:8@16@24");
    class_addMethod(cls, S("touchesCancelled:withEvent:"), (void *)onQuickAbsorbTouchCancelled, "v32@0:8@16@24");
    objc_registerClassPair(cls);
    return cls;
}
static void dbQuickAbsorbEnsure(void) {
    if (!g_dbQuickBar || !g_actionTarget) return;
    id_t host = m0(g_dbQuickBar, "superview");
    if (!host) return;
    if (g_dbQuickAbsorbGesture) {
        id_t gv = respondsTo(g_dbQuickAbsorbGesture, "view") ? m0(g_dbQuickAbsorbGesture, "view") : NULL;
        if (gv != host) {
            if (gv) v1(gv, "removeGestureRecognizer:", g_dbQuickAbsorbGesture);
            v1(host, "addGestureRecognizer:", g_dbQuickAbsorbGesture);
        }
        vBool(g_dbQuickAbsorbGesture, "setEnabled:", g_dbQuickEdit ? 1 : 0);
        return;
    }
    id_t gcls = dbQuickAbsorbGestureClass();
    id_t gr = gcls ? m0(gcls, "alloc") : NULL;
    gr = gr ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        gr, S("initWithTarget:action:"), g_actionTarget, S("doQuickAbsorb:")) : NULL;
    if (!gr) return;
    v0(gr, "retain");
    vBool(gr, "setCancelsTouchesInView:", 0);
    vBool(gr, "setDelaysTouchesBegan:", 0);
    vBool(gr, "setDelaysTouchesEnded:", 0);
    v1(gr, "setDelegate:", g_actionTarget);
    if (respondsTo(gr, "setName:")) v1(gr, "setName:", ns("quick.absorb"));
    vBool(gr, "setEnabled:", g_dbQuickEdit ? 1 : 0);
    v1(host, "addGestureRecognizer:", gr);
    g_dbQuickAbsorbGesture = gr;
}
static void dbQuickDragAbort(const char *why) {
    if (g_dbQuickDragActive) { crumbLog("ai.quicknobubble 拖动中断回原位 why=%s", why ? why : ""); dbQuickDragEnd(1); }
}
/* ai.quickabsorb 拖动中第二指点未拖按钮吸附到拖组 ai.quickabsorb 第二指点剩余按钮变粒子吸附第一指当前位置
   ai.quickabsorb 粒子从被点按钮原位生出,流向第一指当前位 */
static int dbQuickDragAbsorbAt(double px, double py) {
    if (!g_dbQuickDragActive || !g_dbQuickBar) return 0;
    if (g_dbQuickDragN >= DB_SHEET_N) return 0;
    CGRect_t bf = frameOf(g_dbQuickBar);
    int hit = -1; double bestD = 1e18;
    for (int i = 0; i < g_dbQuickDragOrigN; i++) {
        int idx = g_dbQuickDragOrig[i];
        if (dbQuickEditIsSel(idx)) continue;
        id_t b = g_dbQuickBtns[idx];
        if (!b || m0(b, "superview") != g_dbQuickBar || mBool0(b, "isHidden")) continue;
        CGRect_t rf = frameOf(b);
        double x0 = bf.origin.x + rf.origin.x - 4, y0 = bf.origin.y + rf.origin.y - 4;
        double x1 = x0 + rf.size.w + 8, y1 = y0 + rf.size.h + 8;
        if (px < x0 || px > x1 || py < y0 || py > y1) continue;
        double cx = (x0 + x1) / 2.0, cy = (y0 + y1) / 2.0;
        double d = (px - cx) * (px - cx) + (py - cy) * (py - cy);
        if (d < bestD) { bestD = d; hit = idx; }
    }
    if (hit < 0) return 0;
    id_t host = dbQuickOverlayHost();
    if (!host) return 0;
    int oldN = g_dbQuickDragN;
    int pos = oldN;
    for (int k = 0; k < oldN; k++) {
        int a = -1, c = -1;
        for (int i = 0; i < g_dbQuickDragOrigN; i++) {
            if (g_dbQuickDragOrig[i] == g_dbQuickDragIdx[k]) a = i;
            if (g_dbQuickDragOrig[i] == hit) c = i;
        }
        if (c >= 0 && a > c) { pos = k; break; }
    }
    for (int k = oldN; k > pos; k--) {
        g_dbQuickDragIdx[k] = g_dbQuickDragIdx[k - 1];
        g_dbQuickDragClones[k] = g_dbQuickDragClones[k - 1];
        g_dbQuickDragHome[k] = g_dbQuickDragHome[k - 1];
        g_dbQuickDragOffX[k] = g_dbQuickDragOffX[k - 1];
        g_dbQuickDragOffY[k] = g_dbQuickDragOffY[k - 1];
        g_dbQuickDragFlyT0[k] = g_dbQuickDragFlyT0[k - 1];
        g_dbQuickDragFlyFromX[k] = g_dbQuickDragFlyFromX[k - 1];
        g_dbQuickDragFlyFromY[k] = g_dbQuickDragFlyFromY[k - 1];
        g_dbQuickOrbX[k] = g_dbQuickOrbX[k - 1];   /* ai.quickorb 吸附插入泡物理状态同步移位 */
        g_dbQuickOrbY[k] = g_dbQuickOrbY[k - 1];
        g_dbQuickOrbVX[k] = g_dbQuickOrbVX[k - 1];
        g_dbQuickOrbVY[k] = g_dbQuickOrbVY[k - 1];
        g_dbQuickOrbS[k] = g_dbQuickOrbS[k - 1];
        g_dbQuickOrbMul[k] = g_dbQuickOrbMul[k - 1];
        g_dbQuickOrbDia[k] = g_dbQuickOrbDia[k - 1];
        g_dbQuickOrbU[k] = g_dbQuickOrbU[k - 1];
        g_dbQuickOrbJit[k] = g_dbQuickOrbJit[k - 1];
        g_dbQuickOrbLastSW[k] = g_dbQuickOrbLastSW[k - 1];
        g_dbQuickOrbLastW[k] = g_dbQuickOrbLastW[k - 1];
        g_dbQuickOrbLastH[k] = g_dbQuickOrbLastH[k - 1];
        g_dbQuickOrbLastTA[k] = g_dbQuickOrbLastTA[k - 1];
        g_dbQuickDragCloneLayer[k] = g_dbQuickDragCloneLayer[k - 1];
        g_dbQuickDragCloneTitle[k] = g_dbQuickDragCloneTitle[k - 1];
    }
    g_dbQuickEditSelMask |= (1u << hit);
    g_dbQuickDragIdx[pos] = hit;
    g_dbQuickDragN = oldN + 1;
    id_t b = g_dbQuickBtns[hit];
    CGRect_t rf = b ? frameOf(b) : RECT(14, 2, 86, 32);
    CGRect_t home = dbQuickRectHostToOverlay(RECT(bf.origin.x + rf.origin.x,
                         bf.origin.y + rf.origin.y, rf.size.w, rf.size.h));
    g_dbQuickDragHome[pos] = home;
    double maxOffX = -1e9, maxOffY = -1e9, anchorOffX = 0, anchorOffY = 0;
    for (int k = 0; k < g_dbQuickDragN; k++) {
        if (k == pos) continue;
        if (g_dbQuickDragOffX[k] > maxOffX) maxOffX = g_dbQuickDragOffX[k];
        if (g_dbQuickDragOffY[k] > maxOffY) maxOffY = g_dbQuickDragOffY[k];
        if (g_dbQuickDragIdx[k] == g_dbQuickDragAnchor) {
            anchorOffX = g_dbQuickDragOffX[k]; anchorOffY = g_dbQuickDragOffY[k];
        }
    }
    double offX = maxOffX + home.size.w + 6.0, offY = anchorOffY;
    CGPoint_t pop = dbQuickHostToOverlay(g_dbQuickDragLastX, g_dbQuickDragLastY);
    double scrW = screenBounds().size.w;
    if (pop.x + offX + home.size.w > scrW - 8.0) {
        offX = anchorOffX; offY = maxOffY + 38.0;
    }
    g_dbQuickDragOffX[pos] = offX; g_dbQuickDragOffY[pos] = offY;
    g_dbQuickDragFlyFromX[pos] = home.origin.x + home.size.w / 2.0;
    g_dbQuickDragFlyFromY[pos] = home.origin.y + home.size.h / 2.0;
    g_dbQuickDragFlyT0[pos] = CACurrentMediaTime();
    g_dbQuickOrbX[pos] = g_dbQuickDragFlyFromX[pos];   /* ai.quickorb 吸附泡从原位弹簧飞入簇 */
    g_dbQuickOrbY[pos] = g_dbQuickDragFlyFromY[pos];
    g_dbQuickOrbVX[pos] = 0; g_dbQuickOrbVY[pos] = 0; g_dbQuickOrbS[pos] = g_dbQuickOrbAmt;   /* ai.quickdragalgo 吸附即当前泡化量飞入 */
    g_dbQuickOrbLastW[pos] = home.size.w; g_dbQuickOrbLastH[pos] = home.size.h;
    g_dbQuickOrbLastTA[pos] = 1.0;
    id_t clone = btnGhost(kSheetQuickLabels[hit], home, 13);
    if (!clone) clone = initFrame(C("UIView"), home);   /* 兜底不addSubview:nil */
    vBool(clone, "setUserInteractionEnabled:", 0); vBool(clone, "setAccessibilityElementsHidden:", 1);
    v1Long(clone, "setTag:", 24950);
    mD(clone, "setAlpha:", 1.0); /* ai.quickorbblur 克隆不透明去朦胧 */
    { id_t cl0 = m0(clone, "layer"); if (cl0) vFloat(cl0, "setShadowOpacity:", 0.0f); }
    /* ai.quickorbblur 克隆去蓝灰影,叠泡朦胧 */
    v1(host, "addSubview:", clone);
    v1(host, "bringSubviewToFront:", clone);
    dbQuickParticleLayerFront(); /* ai.quickorbblur 吸附后粒子回泡面之上 */
    g_dbQuickDragClones[pos] = clone;
    g_dbQuickDragCloneLayer[pos] = m0(clone, "layer");
    g_dbQuickDragCloneTitle[pos] = respondsTo(clone, "titleLabel")
        ? m0(clone, "titleLabel") : NULL;
    { /* ai.quickdragalgo 新泡u取最大空隙中点,已有泡不重洗 */
        double sorted[DB_SHEET_N]; int sn = 0;
        for (int k = 0; k < g_dbQuickDragN; k++)
            if (k != pos) sorted[sn++] = g_dbQuickOrbU[k];
        for (int a = 0; a < sn; a++) for (int b2 = a + 1; b2 < sn; b2++)
            if (sorted[b2] < sorted[a]) { double t = sorted[a]; sorted[a] = sorted[b2]; sorted[b2] = t; }
        double bestGap = -1, bestU = 0.5;
        for (int i = 0; i <= sn; i++) {
            double lo = i == 0 ? 0.0 : sorted[i - 1];
            double hi = i >= sn ? 1.0 : sorted[i];
            if (hi - lo > bestGap) { bestGap = hi - lo; bestU = (lo + hi) / 2.0; }
        }
        g_dbQuickOrbU[pos] = bestU;
        g_dbQuickOrbJit[pos] = exp((dbQuickRand01() - 0.5) * 0.06);
    }
    dbQuickOrbAssignMuls(0, pos);
    g_dbQuickOrbDia[pos] = 32.0; g_dbQuickOrbLastSW[pos] = 0;
    g_dbQuickAbsorbLatch = 1;
    g_dbQuickDragTarget = -2;
    dbQuickDragUpdatePreview(g_dbQuickDragLastX, g_dbQuickDragLastY);
    dbQuickEditSync();
    if (b) mD(b, "setAlpha:", 0.0);
    crumbLog("ai.quickabsorb 第二指点未拖吸附 idx=%d n=%d->%d 飞入拖组过渡",
             hit, oldN, g_dbQuickDragN);
    /* ai.quickdraglag 吸附不弹dbNote:提示走整页布局两遍=逐个吸附
       一顿一顿,个数看泡组本身 */
    return 1;
}
static void onQuickAbsorb(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
}
static void dbQuickAbsorbTouches(id_t touches, id_t event, int kind) {
    (void)touches;
    if (!g_dbQuickEdit || !g_dbQuickBar || !event) return;
    id_t host = m0(g_dbQuickBar, "superview");
    if (!host) return;
    id_t all = respondsTo(event, "allTouches") ? m0(event, "allTouches") : NULL;
    id_t arr = all && respondsTo(all, "allObjects") ? m0(all, "allObjects") : NULL;
    unsigned long an = arr ? countOf(arr) : 0;
    double tx[4], ty[4]; int tn = 0;
    for (unsigned long i = 0; i < an && tn < 4; i++) {
        id_t t = atIndex(arr, i);
        if (!t) continue;
        long phase = respondsTo(t, "phase") ? (long)mLL(t, "phase") : 0;
        if (phase >= 3) continue;
        if (!respondsTo(t, "locationInView:")) continue;
        CGPoint_t pt = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(t, S("locationInView:"), host);
        tx[tn] = pt.x; ty[tn] = pt.y; tn++;
    }
    if (kind == 2 || kind == 3) { if (tn < 2) g_dbQuickAbsorbLatch = 0; return; }
    if (kind != 0) return;
    if (tn < 2) { g_dbQuickAbsorbLatch = 0; return; }
    if (!g_dbQuickDragActive || g_dbQuickAbsorbLatch) return;
    int pick = 0; double best = -1;
    for (int i = 0; i < tn; i++) {
        double d = (tx[i]-g_dbQuickDragLastX)*(tx[i]-g_dbQuickDragLastX)+(ty[i]-g_dbQuickDragLastY)*(ty[i]-g_dbQuickDragLastY);
        if (d > best) { best = d; pick = i; }
    }
    dbQuickDragAbsorbAt(tx[pick], ty[pick]);   /* 点空白无事发生,不成泡 */
}

static void dbQuickPageLeave(void) {
    if (!g_dbQuickEdit && !g_dbQuickDragActive && !g_dbQuickEditBar && !g_dbQuickDelBusy) return;
    g_dbQuickDelGen++; g_dbQuickDelBusy = 0;
    g_dbQuickOrbRestoreGen++; g_dbQuickOrbPendingMask = 0; g_dbQuickOrbLandedMask = 0; g_dbQuickDelExpandGen++; g_dbQuickDelQueued = 0; g_dbQuickPanelDropBusy = 0;   /* ai.quickdelbtn 切页作废飞回pending防按钮隐形 ai.quickreturnanim 展开代次作废 */
    for (int i = 0; i < DB_SHEET_N; i++) {
        dbSheetTileAlphaIdx(i, 1.0);   /* ai.quickpanelnest 切页恢复真格含hit */
    }
    g_dbQuickDelShown = 0; g_dbQuickDelExpanding = 0;
    g_dbQuickLongDrag = 0; g_dbQuickLongDragIdx = -1; g_dbQuickPanDead = 0; g_dbQuickLongDead = 0;
    if (g_dbQuickDragActive) {
        memcpy(g_dbQuickDragPreview, g_dbQuickDragOrig,
               sizeof(int) * g_dbQuickDragOrigN);
        g_dbQuickDragPreviewN = g_dbQuickDragOrigN;
        dbQuickDragPreviewLayout();
    }
    g_dbQuickDragActive = 0; g_dbQuickDragMoved = 0; g_dbQuickDragValid = 0;
    g_dbQuickDragN = 0; g_dbQuickDragTarget = -2;
    g_dbQuickDragAnchor = -1; g_dbQuickAbsorbLatch = 0;
    dbQuickDragCleanupClones();
    dbQuickParticleLinkStop();
    { id_t hosts[2] = {g_dbQuickBar ? m0(g_dbQuickBar, "superview") : NULL,
                       dbQuickOverlayHost()};
      for (int h = 0; h < 2; h++) {
          if (!hosts[h] || (h == 1 && hosts[1] == hosts[0])) continue;
          id_t subs = respondsTo(hosts[h], "subviews") ? m0(hosts[h], "subviews") : NULL;
          unsigned long sn = subs ? countOf(subs) : 0;
          id_t dead[64]; int dn2 = 0;
          for (unsigned long i = 0; i < sn && dn2 < 64; i++) {
              id_t sv = atIndex(subs, i);
              if (sv && respondsTo(sv, "tag") &&
                  ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 24950)
                  dead[dn2++] = sv;
          }
          for (int i = 0; i < dn2; i++) {
              id_t dl2 = m0(dead[i], "layer");
              if (dl2) v0(dl2, "removeAllAnimations");
              v0(dead[i], "removeFromSuperview");
          }
      } }
    g_dbQuickEdit = 0; g_dbQuickEditSelMask = 0;
    if (g_dbQuickEditBar) { id_t el = m0(g_dbQuickEditBar, "layer");
        if (el) v0(el, "removeAllAnimations");
        v0(g_dbQuickEditBar, "removeFromSuperview");
        g_dbQuickEditBar = NULL; g_dbQuickEditDelBtn = NULL; }
    if (g_dbQuickEditBlankTap) vBool(g_dbQuickEditBlankTap, "setEnabled:", 0);
    if (g_dbQuickAbsorbGesture) vBool(g_dbQuickAbsorbGesture, "setEnabled:", 0);
    dbQuickEditSync();
    crumbLog("ai.quickpageleave 切页清克隆删除钮 只限Chat界面 ai.quicknobubble");
}
static void onQuickEditPan(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !g_dbQuickEdit || !g_dbQuickBar) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    id_t view = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    int anchor = -1;
    for (int i = 0; i < DB_SHEET_N; i++)
        if (view && view == g_dbQuickBtns[i]) anchor = i;
    if (anchor < 0) return;
    id_t host = m0(g_dbQuickBar, "superview");
    if (!host || !respondsTo(sender, "locationInView:")) return;
    CGPoint_t pt = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        sender, S("locationInView:"), host);
    if (g_dbQuickLongDrag) {   /* ai.quicklongdragfix pan双驱动兜底,长按changed断流pan接管 */
        if (anchor != g_dbQuickDragAnchor) return;
        if (state == 2) dbQuickDragMove(pt.x, pt.y);
        else if (state == 3 || state == 4 || state == 5) {
            if (state == 3) dbQuickDragMove(pt.x, pt.y);   /* ai.quickdelbtn 松手点喂判定不按陈旧位置 */
            crumbLog("ai.quicklongdragfix pan收尾 state=%ld", state);
            if (state != 3 && !g_dbQuickLongDead) {
                g_dbQuickPanDead = 1;   /* ai.quickbaseline pan单路取消长按继续驱动不互杀 */
                crumbLog("ai.quickbaseline pan取消长按续拖");
                return; }
            g_dbQuickLongDrag = 0;
            dbQuickDragEnd(state != 3); }
        return; }
    if (!g_dbQuickEdit) return;   /* pan常开跟踪,非编辑不驱动不误触 */
    if (state == 1) {   /* began:只拖已选中组,未选中不毁多选集 */
        crumbLog("ai.quickabsorb pan began idx=%d sel=%d", anchor, dbQuickEditIsSel(anchor));
        if (g_dbQuickDragActive) return;
        if (!dbQuickEditIsSel(anchor)) {
            crumbLog("ai.quickedit4 未选中项拖动忽略 idx=%d", anchor);
            return;
        }
        dbQuickDragBegin(anchor, pt.x, pt.y);
        if (g_dbQuickDragActive) { g_dbQuickLongDrag = 1; g_dbQuickLongDragIdx = anchor; } /* ai.quickcrashfix pan先起拖也武装长按驱动 */
    } else if (state == 2) {
        if (!g_dbQuickDragActive && dbQuickEditIsSel(anchor)) { dbQuickDragBegin(anchor, pt.x, pt.y); if (g_dbQuickDragActive) { g_dbQuickLongDrag = 1; g_dbQuickLongDragIdx = anchor; } crumbLog("ai.quickcrashfix pan changed合成起拖 idx=%d", anchor); return; }
        if (g_dbQuickDragActive && anchor != g_dbQuickDragAnchor) return;
        dbQuickDragMove(pt.x, pt.y);
    } else if (state == 3) {
        if (g_dbQuickDragActive && anchor != g_dbQuickDragAnchor) return;
        dbQuickDragEnd(0);
        /* pan cancelsTouches 已吞松手,不设取消标记防误吞下一次点按 */
    } else if (state == 4 || state == 5) {
        if (g_dbQuickDragActive && anchor != g_dbQuickDragAnchor) return;
        crumbLog("ai.quickdragfix pan cancelled/failed state=%ld idx=%d", state, anchor);
        dbQuickDragEnd(1);
    }
}
static void onQuickDelFade(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!g_dbQuickDelBusy || !g_dbQuickEditBar) return;
    int delGen = g_dbQuickDelGen;
    if (sender && respondsTo(sender, "intValue")) {   /* ai.quickbaseline 旧定时器不提前触发新一轮淡出 */
        if ((int)mLL(sender, "intValue") != delGen) return;
    }
    id_t bar = g_dbQuickEditBar;
    id_t cls4 = K("UIView");
    ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
        cls4, S("animateWithDuration:delay:options:animations:completion:"),
        0.55, 0.0, (1UL << 2),
        (void *)(void (^)(void))^{ if (bar && delGen == g_dbQuickDelGen) { mD(bar, "setAlpha:", 0.0);
            CGAffine_t tr = {0.96, 0, 0, 0.96, 0, 6};
            ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(bar, S("setTransform:"), tr); } },
        (void *)(void (^)(int))^(int fin) { (void)fin;
            if (delGen != g_dbQuickDelGen) return;
            g_dbQuickDelBusy = 0;
            if (bar) { vBool(bar, "setHidden:", 1); mD(bar, "setAlpha:", 1.0);
                CGAffine_t tr = {1, 0, 0, 1, 0, 0};
                ((void (*)(id_t, SEL_T, CGAffine_t))objc_msgSend)(bar, S("setTransform:"), tr); }
            if (g_dbQuickEditDelBtn) vBool(g_dbQuickEditDelBtn, "setEnabled:", 1);
            if (g_dbQuickN <= 0) dbQuickEditExit(); else dbQuickEditSync();
            crumbLog("ai.quickdelfade 面板图标到位删除按钮慢慢消失完成"); });
}
static void dbQuickEditDelete(void) {
    int n = dbQuickEditSelCount();
    if (g_dbQuickEdit && !g_dbQuickDragActive && g_dbQuickOrbPendingMask != 0 && n > 0) {
        g_dbQuickDelQueued = 1; g_dbQuickDelQueuedMask = g_dbQuickEditSelMask; crumbLog("ai.quickreturnanim 展开期点删除排队落位执行"); return; }
    if (!g_dbQuickEdit || g_dbQuickDragActive || g_dbQuickOrbPendingMask != 0 || n <= 0 || !g_dbQuickBar) return;   /* ai.quickdelbtn 飞回中禁删除防两套动画叠打 */
    id_t host = m0(g_dbQuickBar, "superview");
    CGRect_t bf = frameOf(g_dbQuickBar);
    /* ai.quickdelparticle 删除吸入目标跟随删除钮下落实时位置(20:20用户定):
       三排删多行数减少,栏顶与删除钮同帧下落(38/76pt),旧版提交前
       快照删除钮中心,克隆飞向已空旧位。定版时序:先存克隆起点,
       提交/重建/sync让删除钮落到新位,再读其实时中心作吸入终点;
       下落是sync直设frame同帧落定,读终位即实时位,不必每帧跟踪 */
    int delIdx[DB_SHEET_N], dn = 0;
    CGRect_t delFrom[DB_SHEET_N];
    dbQuickToolsLoad();
    for (int i = 0; i < g_dbQuickN; i++)
        if (dbQuickEditIsSel(g_dbQuickOrder[i])) delIdx[dn++] = g_dbQuickOrder[i];
    for (int k = 0; k < dn; k++) {
        id_t b = g_dbQuickBtns[delIdx[k]];
        CGRect_t rf = b ? frameOf(b) : RECT(0, 0, 0, 0);
        delFrom[k] = RECT(bf.origin.x + rf.origin.x,
                          bf.origin.y + rf.origin.y, rf.size.w, rf.size.h);
    }
    int panelWasOpen = g_dbSheetMask != NULL;
    g_dbQuickDelBusy = 1; int delGen = ++g_dbQuickDelGen;   /* ai.quickdelfade 删除钮保持可见等落位 */
    if (g_dbQuickEditDelBtn) vBool(g_dbQuickEditDelBtn, "setEnabled:", 0);
    int keep[DB_SHEET_N], kn = 0;
    for (int i = 0; i < g_dbQuickN; i++)
        if (!dbQuickEditIsSel(g_dbQuickOrder[i])) keep[kn++] = g_dbQuickOrder[i];
    memcpy(g_dbQuickOrder, keep, sizeof(int) * kn);
    g_dbQuickN = kn;
    g_dbQuickEditSelMask = 0;
    dbQuickToolsSave();
    dbQuickBarRebuild();   /* 行数减少栏顶下落,sync把删除钮带到新位 */
    if (g_dbSheetMask) dbSheetRenderTiles();   /* 面板已开格子立刻回 */
    dbQuickEditSync();   /* ai.quickdelparticle 面板高/栏高变化后删除钮落位再读中心 */
    CGRect_t bf2 = frameOf(g_dbQuickBar);
    double cx = bf2.origin.x + bf2.size.w / 2.0, cy = bf2.origin.y;
    if (g_dbQuickEditBar) {
        CGRect_t df = host ? dbSheetRectInHost(g_dbQuickEditBar, host) : frameOf(g_dbQuickEditBar);   /* ai.quickdelpos 删除钮中心换算host坐标吸入不偏 */
        cx = df.origin.x + df.size.w / 2.0;
        cy = df.origin.y + df.size.h / 2.0;
        id_t dl = g_dbQuickEditDelBtn ? m0(g_dbQuickEditDelBtn, "layer") : NULL;
        id_t pulse = basicAnim("transform.scale", numd(1.0), numd(1.18),
                               0.25, 0.28, 1, 1);
        if (dl && pulse) { keepAnim(pulse);
            m2(dl, "addAnimation:forKey:", pulse, ns("quick.del.pulse")); }
    }
    crumbLog("ai.quickdelparticle 吸入目标删除钮下落实时中心 cx=%.0f cy=%.0f dn=%d", cx, cy, dn);
    /* ai.quickedit4 多选删除吸入:克隆错峰飞删除钮,数据一次提交 */
    for (int k = 0; k < dn; k++) {
        int idx = delIdx[k];
        if (!host || delFrom[k].size.w <= 0) continue;
        id_t clone = btnGhost(kSheetQuickLabels[idx], delFrom[k], 13);
        /* ai.quickglasssel 克隆保液态玻璃,不染蓝 */
        vBool(clone, "setUserInteractionEnabled:", 0); vBool(clone, "setAccessibilityElementsHidden:", 1);
        v1Long(clone, "setTag:", 24950);   /* ai.quickpageleave 切页清删除克隆 */
        mD(clone, "setAlpha:", 0.95);
        v0(clone, "retain");   /* ai.quickcrashfix2 删除吸入裸指针保活,切页清场后completion不悬空 */
        v1(host, "addSubview:", clone);
        v1(host, "bringSubviewToFront:", clone);
        id_t cls = K("UIView");
        ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
            cls, S("animateWithDuration:delay:options:animations:completion:"),
            0.45, k * 0.05, (1UL << 2) | (1UL << 16),
            (void *)(void (^)(void))^{ vR(clone, "setFrame:",
                                           RECT(cx - 11, cy - 8, 22, 16));
                                       mD(clone, "setAlpha:", 0.0); },
            (void *)(void (^)(int))^(int fin) { (void)fin;
                v0(clone, "removeFromSuperview"); v0(clone, "release"); });
    }
    if (panelWasOpen) {
        /* ai.quickdelrelease 删除释放动画(18:07截图:删时没动画直接出现):
           真格先藏,吸入完成后克隆从删除按钮处逐个释放回面板格子,
           落位才显真格,面板开时不重叠不瞬现。克隆挂窗口顶层压面板上。 */
        id_t win = dbQuickOverlayHost();
        CGPoint_t dc = dbQuickHostToOverlay(cx, cy);
        for (int k = 0; k < dn; k++) {
            int idx = delIdx[k];
            id_t box = g_dbSheetBoxes[idx];
            id_t ticon = g_dbSheetTileIcons[idx];
            id_t tlabel = g_dbSheetTileLabels[idx];
            if (!win || !box) continue;
            dbSheetTileAlphaIdx(idx, 0.0);   /* ai.quickpanelnest 删除释放藏格收口含hit停用 */
            v0(box, "retain"); if (ticon) v0(ticon, "retain");
            if (tlabel) v0(tlabel, "retain");
            CGRect_t to = dbSheetRectInHost(box, win);
            id_t clone = initFrame(C("UIView"),
                                   RECT(dc.x - 10, dc.y - 10, 20, 20));
            applyGlassEx(clone, 16.0, NULL, 0.10, 0, ceCard(),
                         CE_GLASS_STYLE_REGULAR);
            vBool(clone, "setUserInteractionEnabled:", 0); vBool(clone, "setAccessibilityElementsHidden:", 1);
            v1Long(clone, "setTag:", 24950);   /* ai.quickpageleave 切页清释放克隆 */
            id_t iv = initFrame(C("UIImageView"),
                                RECT(-7, -7, 34, 34));   /* ai.quickpanelnest 生长克隆20起步图标先居中 */
            id_t sym = sfSymbol(kSheetSyms[idx], 30.0);
            if (sym) v1(iv, "setImage:", sym);
            v1(iv, "setTintColor:", ceInk());   /* theme.darkpanel 克隆图标 */
            v1Long(iv, "setContentMode:", 1);
            v1Long(iv, "setAutoresizingMask:", 45);   /* ai.quickpanelnest 克隆收缩图标恒居中不偏落点 */
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(clone, "addSubview:", iv);
            id_t ll = newLabel(clone, 2, to.size.h - 20, to.size.w - 4, 16,
                               kSheetLabels[idx], 11, 0, ceInk());
            if (ll) v1Long(ll, "setTextAlignment:", 1);
            mD(clone, "setAlpha:", 0.0);
            v0(clone, "retain");   /* ai.quickcrashfix2 删除释放克隆裸指针保活 */
            v1(win, "addSubview:", clone);
            v1(win, "bringSubviewToFront:", clone);
            id_t cls = K("UIView");
            ((void (*)(id_t, SEL_T, double, double, unsigned long, void *, void *))objc_msgSend)(
                cls, S("animateWithDuration:delay:options:animations:completion:"),
                0.34, 0.45 + k * 0.05, (1UL << 2) | (1UL << 16),
                (void *)(void (^)(void))^{ vR(clone, "setFrame:", to);
                                           mD(clone, "setAlpha:", 1.0); },
                (void *)(void (^)(int))^(int fin) { (void)fin;
                    if (m0(box, "superview") == g_dbSheetScroll)
                        dbSheetTileAlphaIdx(idx, 1.0);   /* ai.quickpanelnest 删除落位显格含hit恢复 */
                    v0(clone, "removeFromSuperview"); v0(clone, "release");
                    v0(box, "release"); if (ticon) v0(ticon, "release");
                    if (tlabel) v0(tlabel, "release"); });
            crumbLog("ai.quickdelrelease 删除处释放回面板格 idx=%d step=%d/%d",
                     idx, k + 1, dn);
        }
        crumbLog("ai.quickedit4 面板已开多选删除收回面板 n=%d", dn);
    }
    if (g_dbQuickN > 0) dbQuickEditSync();
    {   /* ai.quickdelfade 等面板图标到位+停留0.12,删除钮0.55s慢慢消失 */
        double waitT = panelWasOpen ? (0.45 + (dn > 0 ? (dn - 1) * 0.05 : 0) + 0.34 + 0.12) : (0.45 + (dn > 0 ? (dn - 1) * 0.05 : 0) + 0.12);
        if (g_actionTarget) ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
            g_actionTarget, S("performSelector:withObject:afterDelay:"),
            S("doQuickDelFade:"), numd(delGen), waitT);   /* ai.quickbaseline 定时器带gen旧轮不误触发 ai.quickdelfade 图标到位后才启动淡出 */
        crumbLog("ai.quickdelfade 删除钮等落位 wait=%.2f 后慢慢消失", waitT);
    }
    char t[96];
    snprintf(t, sizeof(t), "已删除 %d 个快捷工具，移回面板", dn);
    dbNote(t);
    crumbLog("ai.quickedit4 多选删除吸入删除按钮 n=%d 剩=%d", dn, g_dbQuickN);
}
static void onMuseSheetLong(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    id_t view = respondsTo(sender, "view") ? m0(sender, "view") : NULL;
    if (!view) return;
    for (int i = 0; i < DB_SHEET_N; i++)   /* ai.quicklongdrag 长按不松手直接拖 */
        if (view == g_dbQuickBtns[i]) {
            id_t host = g_dbQuickBar ? m0(g_dbQuickBar, "superview") : NULL;
            if (!host || !respondsTo(sender, "locationInView:")) return;
            CGPoint_t pt = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
                sender, S("locationInView:"), host);
            if (state == 1) {   /* began:进编辑+自动选中该钮+直接拖,其他按钮抖动 */
                if (g_dbQuickDragActive && i == g_dbQuickDragAnchor) { g_dbQuickLongDrag = 1; g_dbQuickLongDragIdx = i; crumbLog("ai.quickcrashfix pan先起拖长按补武装 idx=%d", i); return; }
                if (g_dbQuickDragActive || g_dbQuickDelBusy) { crumbLog("ai.quickcrashfix 长按began拒绝 drag=%d busy=%d", g_dbQuickDragActive, g_dbQuickDelBusy); return; }
                /* ai.quickbubblefix2 长按武装前滑动滑出按钮也起拖,不静默return卡住 */
                if (!g_dbQuickEdit) dbQuickEditEnter();
                g_dbQuickEditSelMask |= (1u << i);   /* Enter清mask后并入,不用先选 */
                dbQuickEditEnsureBar();
                dbQuickDragBegin(i, pt.x, pt.y);   /* 内含sync:未选抖动/选中停抖 */
                if (g_dbQuickDragActive) { g_dbQuickLongDrag = 1; g_dbQuickLongDragIdx = i; } else crumbLog("ai.quickcrashfix 长按DragBegin未启动 idx=%d", i);
                crumbLog("ai.quicklongdrag 长按直拖 idx=%d 其他按钮抖动不用先选", i);
            } else if (state == 2) {
                if (g_dbQuickLongDrag && i == g_dbQuickLongDragIdx) dbQuickDragMove(pt.x, pt.y);
            } else if (state == 3 || state == 4 || state == 5) {
                crumbLog("ai.quicklongdragfix 长按收尾 state=%ld", state);
                if (state != 3 && g_dbQuickLongDrag && i == g_dbQuickLongDragIdx &&
                    !g_dbQuickPanDead) {
                    g_dbQuickLongDead = 1;   /* ai.quickbaseline 长按单路取消pan继续驱动不互杀 */
                    crumbLog("ai.quickbaseline 长按取消pan续拖");
                    return; }
                if (g_dbQuickLongDrag && i == g_dbQuickLongDragIdx) { g_dbQuickLongDrag = 0;
                    if (state == 3) dbQuickDragMove(pt.x, pt.y);   /* ai.quickdelbtn 松手点喂判定 */
                    dbQuickDragEnd(state != 3); }
            }
            return; }
    if (state != 1) return;   /* 面板格子只认began */
    long tag = mLL(view, "tag");
    int idx = (int)(tag - 24600);
    if (idx < 0 || idx >= DB_SHEET_N) return;
    dbQuickToolsLoad();
    if (dbQuickHas(idx)) return;   /* 已添加不在面板,陈旧格子不响应 */
    if (!g_dbSheetAddMode) dbSheetAddModeSet(1);   /* 长按直达添加模式 */
    if (dbSheetPickPos(idx) < 0) dbSheetPickToggle(idx, view);
}
static void onMuseSheetPan(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    if (!sender || !g_dbSheetCard || !g_dbSheetMask) return;
    long state = respondsTo(sender, "state") ? (long)mLL(sender, "state") : 0;
    CGPoint_t tr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        sender, S("translationInView:"), g_dbSheetCard);
    CGRect_t cf = frameOf(g_dbSheetCard);
    if (state == 2 && (tr.x > tr.y || -tr.x > tr.y)) return;  /* 横滑分页不抢 */
    if (state == 2) {                                /* changed 跟手下拉 */
        double y = g_dbSheetY + (tr.y > 0 ? tr.y : 0);
        vR(g_dbSheetCard, "setFrame:", RECT(cf.origin.x, y, cf.size.w, cf.size.h));
        if (g_dbSheetQuickLifted && g_dbQuickBar) {  /* 快捷栏跟手贴面板卡顶上方 */
            CGRect_t qf = frameOf(g_dbQuickBar);
            double qy = y - 8.0 - dbQuickBarHeight();
            if (qy < 58.0) qy = 58.0;
            vR(g_dbQuickBar, "setFrame:",
               RECT(0, qy, qf.size.w, dbQuickBarHeight()));
            daToggleFollowQuickY(qy, 0, 0, 0);   /* build173 开关跟手 */
        }
        return;
    }
    if (state == 3 && tr.y > 60.0) { dbAttachSheetClose(-1); return; }
    animFrameEase(g_dbSheetCard, RECT(cf.origin.x, g_dbSheetY, cf.size.w, cf.size.h), CE_ANIM_CLOSE, 1);
    if (g_dbSheetQuickLifted && g_dbQuickBar) {      /* 松手回弹:快捷栏同动画回卡顶上方 */
        animFrameEase(g_dbQuickBar,
                      RECT(0, g_dbSheetQuickLiftY, frameOf(g_dbQuickBar).size.w,
                           dbQuickBarHeight()),
                      CE_ANIM_CLOSE, 1);
        daToggleFollowQuickY(g_dbSheetQuickLiftY, 1, CE_ANIM_CLOSE, 1);
    }
}
/* 分页滚动:页点跟随(11 onScrollDidScroll 转发) */
static int dbAttachSheetOnScroll(id_t sv) {
    if (!sv || sv != g_dbSheetScroll) return 0;
    double pw = frameOf(sv).size.w;
    if (pw <= 0) return 1;
    long page = (long)((contentOffsetOf(sv).x + pw / 2.0) / pw);
    if (page < 0) page = 0;
    long maxPage = 0;
    if (g_dbSheetDots && respondsTo(g_dbSheetDots, "numberOfPages"))
        maxPage = mLL(g_dbSheetDots, "numberOfPages") - 1;
    if (page > maxPage) page = maxPage;
    if (g_dbSheetDots) v1Long(g_dbSheetDots, "setCurrentPage:", page);
    return 1;
}
static void dbAttachSheetShow(void) {
    dismissKeyboard();
    if (g_dbSheetMask) { fadeMaskOut(g_dbSheetMask); g_dbSheetMask = NULL; g_dbSheetCard = NULL; g_dbSheetScroll = NULL; g_dbSheetDots = NULL; }
    g_dbSheetAddMode = 0; g_dbSheetPickN = 0;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    /* 挪上来不压暗(2026-12-25 23:19用户定):旧版全宽贴底压dock/输入栏
       背景压暗。改主体在快捷栏上方,单块液态玻璃,透明mask不压暗,
       4列分页不变。面板控件不需要衔接处(2026-12-26 00:51用户定):
       +面板不下伸人字小尖,主体位置/空隙不变;快捷栏工具展开控件
       保留空隙+人字小尖衔接按钮顶部(ctlConnectedCard不变)。 */
    double tile = 64.0, labelH = 26.0, rowH = tile + labelH + 14.0;
    /* +添加按钮和面板控件挨得太紧贴上边(2026-12-26 01:04用户截图):
       顶栏整体下移拉开间距,主体高同步+12保底部间距不变 */
    /* 面板高度按内容收紧(02:04):按可见工具行数算,不固定两行 */
    double bodyH = dbSheetFitBodyH(dbSheetVisibleCount(), rowH);
    double cardW = W - 24.0; if (cardW > 560.0) cardW = 560.0;
    double cardX = (W - cardW) / 2.0;   /* build335 自适应封顶居中 */
    /* +按钮锚点:读实际window位置;键盘升起时按收键盘终态下移估算,
       防收键盘后颈部与+脱节(dockTop=H-108,quickY=dockTop-42-?) */
    double ax = 18.0, ay = H - 108.0 - 42.0 + 51.0, aw = 40.0, ah = 40.0;
    if (g_dbPlusBtn && m0(g_dbPlusBtn, "window")) {
        CGRect_t pf = frameOf(g_dbPlusBtn);
        CGRect_t pr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_dbPlusBtn, S("convertRect:toView:"),
            RECT(0, 0, pf.size.w, pf.size.h), m0(g_dbPlusBtn, "window"));
        if (pr.size.w > 0 && pr.size.h > 0) {
            ax = pr.origin.x; ay = pr.origin.y; aw = pr.size.w; ah = pr.size.h;
            if (g_dbKbH > 0) ay += g_dbKbH - 108.0;
        }
    }
    double quickBottom = ay - 15.0;           /* 快捷栏原位底边(+顶上方15) */
    (void)dbQuickBarHeight();   /* 两行栏顶=quickBottom-栏高,随行数上移 */
    /* 快捷栏顶上去了面板最低点往下挪(2026-12-26 02:04用户截图):
       面板展开时快捷栏被顶到面板上方,原快捷栏行空出来,面板
       整体下移填下方空隙——不能贴紧输入框(02:06用户纠正):
       面板最低点是快捷栏功能按钮底部(原位底边),面板底边对齐
       快捷栏原位底边(quickBottom=ay-15,两行时栏顶更高),卡高按内容收紧整体
       下移;快捷工具展开控件位置口径不变(仍快捷栏顶-CTL_GAP_H)。
       面板控件不需要衔接处(00:51):卡高=主体高,不留尖长。 */
    double bodyBottom = quickBottom;   /* 面板底边对齐快捷栏原位底边 */
    double bodyY = bodyBottom - bodyH;
    /* build335 顶不压头像胶囊:空间不足缩高(格子区滚动),不重叠 */
    double sheetTop = ceHeaderTitleY(H) + 134.0;
    if (bodyY < sheetTop) { bodyY = sheetTop; bodyH = bodyBottom - bodyY; }
    double cardY = bodyY;
    double cardH = bodyH;   /* 无衔接小尖:整卡就是主体圆角玻璃 */
    id_t mask = dbModalMaskClear(2419);       /* 不压暗背景,点外关闭 */
    if (!mask) { dbSheetQuickRestore(); return; }
    v1Long(mask, "setTag:", 987020L);   /* build335 展开层标记 */
    g_dbSheetMask = mask;
    id_t card = ctlGlassCard(mask, cardX, cardY, cardW, cardH);
    if (!card) { fadeMaskOut(mask); g_dbSheetMask = NULL; dbSheetQuickRestore(); return; }
    /* 面板控件不需要衔接处(00:51):不加衔接轮廓mask、
       不下伸人字小尖、不设尖部命中区;ctlGlassCard自带圆角32。
       点外/点+/下拉关闭走原mask与手势,不靠尖部按钮。 */
    g_dbSheetAnchorX = ax; g_dbSheetAnchorY = ay;
    g_dbSheetAnchorW = aw; g_dbSheetAnchorH = ah;
    g_dbSheetCard = card; g_dbSheetY = cardY; g_dbSheetH = cardH;
    g_dbSheetCardX = cardX; g_dbSheetBodyH = bodyH;
    g_dbSheetCardW = cardW; g_dbSheetRowH = rowH;
    dbQuickToolsLoad();   /* 面板只显未添加工具,格子由 dbSheetRenderTiles 动态渲染 */
    id_t hint = newLabel(card, 92, 20, cardW - 184, 18, "点工具使用 · 长按勾选到快捷栏", 12, 0.10, ceMuted());
    if (hint) v1Long(hint, "setTextAlignment:", 1);
    vBool(hint, "setUserInteractionEnabled:", 0);
    g_dbSheetHintLbl = hint;
    id_t addBtn = btnGhost("全选", RECT(14, 14, 76, CE_BTN_H), CE_BTN_FS);
    newTap(addBtn, "doMuse:", 24620);
    v1(card, "addSubview:", addBtn);
    g_dbSheetAddBtn = addBtn;
    id_t okBtn = btnPrimary("添加（0）", RECT(cardW - 90, 14, 76, CE_BTN_H), CE_BTN_FS);
    v1(okBtn, "setAccessibilityLabel:", ns("添加工具到快捷栏，先勾选工具"));
    newTap(okBtn, "doMuse:", 24621);
    vBool(okBtn, "setHidden:", 1);
    v1(card, "addSubview:", okBtn);
    g_dbSheetOkBtn = okBtn;
    int sheetRows = dbSheetRowsFor(dbSheetVisibleCount());
    id_t scroll = initFrame(C("UIScrollView"), RECT(0, 54, cardW, rowH * sheetRows + 8.0));
    vBool(scroll, "setPagingEnabled:", 0);   /* 不分页:每行4个换行 */
    vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
    vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
    vBool(scroll, "setBounces:", 1);
    vSize(scroll, "setContentSize:", (CGSize_t){cardW, rowH * sheetRows + 8.0});
    if (g_actionTarget) v1(scroll, "setDelegate:", g_actionTarget);
    v1(card, "addSubview:", scroll);
    g_dbSheetScroll = scroll;
    id_t dots = initFrame(C("UIPageControl"),
                          RECT((cardW - 80.0) / 2.0, 54.0 + rowH * sheetRows + 8.0, 80, 22));
    v1Long(dots, "setNumberOfPages:", 1);
    v1Long(dots, "setCurrentPage:", 0);
    v1(dots, "setCurrentPageIndicatorTintColor:", rgbd(0.35, 0.35, 0.38, 1.0));
    v1(dots, "setPageIndicatorTintColor:", rgbd(0.78, 0.78, 0.80, 1.0));
    vBool(dots, "setUserInteractionEnabled:", 0);
    v1(card, "addSubview:", dots);
    g_dbSheetDots = dots;
    /* 清空所有快捷栏功能(01:33用户定):面板底部整宽危险钮,
       点击全部功能回面板并原地重渲染 */
    id_t clearBtn = btnDanger("清空所有快捷栏功能",
                              RECT(14, bodyH - 50.0, cardW - 28, CE_BTN_H), CE_BTN_FS);
    newTap(clearBtn, "doMuse:", 24622);
    v1(clearBtn, "setAccessibilityLabel:", ns("清空所有快捷栏功能"));
    v1(card, "addSubview:", clearBtn);
    g_dbSheetClearBtn = clearBtn;
    dbSheetRenderTiles();   /* 只显未添加;全添加显空状态 */
    dbQuickEditSync();   /* ai.quickdelbottom 调出面板删钮自动挪面板最底层底部槽,随卡展开 */
    if (g_actionTarget) {                            /* 下拉关闭 */
        id_t pan = m0(K("UIPanGestureRecognizer"), "alloc");
        pan = pan ? ((id_t (*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
            pan, S("initWithTarget:action:"), g_actionTarget, S("doMuseSheetPan:")) : NULL;
        if (pan) { vBool(pan, "setCancelsTouchesInView:", 0); v1(card, "addGestureRecognizer:", pan); }
    }
    /* 从+按钮整框液态展开(入场锚点),不压暗背景;无衔接小尖 */
    presentModal(mask, card, g_dbPlusBtn);
    g_dbSheetPresented = 1;
    dbSheetPlusSync(1);   /* 打开面板后+变x */
    dbSheetQuickLift(cardY);   /* 快捷栏被顶到面板上方丝滑过渡(01:51) */
    crumbLog("附件面板打开 快捷栏顶上去面板底边对齐快捷栏原位底边 面板控件不需要衔接处 无人字小尖 visible=%d quick=%d bodyTop=%.0f bodyBottom=%.0f bodyH=%.0f gapH=%.0f tipH=0", dbSheetVisibleCount(), g_dbQuickN, cardY, bodyBottom, bodyH, ay - bodyBottom);
}
static void dbPromptShow(const char *title, const char *def, void (^cb)(id_t)) {
    /* 顶掉现有 dialog/prompt:旧回调以取消值调用一次,不悬空等不到结果
       (回调里又开弹窗则循环一并取消,防新 mask 被本 prompt 盖掉丢回调) */
    while (g_dbDlgCb || g_dbPromptCb) {
        if (g_dbDlgMask) { fadeMaskOut(g_dbDlgMask); g_dbDlgMask = NULL; }
        if (g_dbDlgCb) { void (^oc)(int) = g_dbDlgCb; g_dbDlgCb = NULL;
                         oc(0); _Block_release(oc); continue; }
        if (g_dbPromptCb) { void (^op)(id_t) = g_dbPromptCb; g_dbPromptCb = NULL;
                            op(NULL); _Block_release(op); }
    }
    if (g_dbDlgMask) { fadeMaskOut(g_dbDlgMask); g_dbDlgMask = NULL; }
    g_dbPromptCb = cb ? (void (^)(id_t))_Block_copy(cb) : NULL;
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h, cw = W - 56.0, cardH = 208.0;
    id_t mask = dbModalMask(2402);
    if (!mask) {
        if (g_dbPromptCb) { void (^c)(id_t) = g_dbPromptCb; g_dbPromptCb = NULL;
                            c(NULL); _Block_release(c); }
        return;
    }
    g_dbDlgMask = mask;
    id_t card = dbGlassCard(mask, (W - cw) / 2.0, (H - cardH) / 2.0 - 60.0, cw, cardH);
    id_t tl = newLabel(card, 20, 20, cw - 40, 52, title ? title : "", 15.5, 0.30, ceInk());
    vBool(tl, "setAdjustsFontSizeToFitWidth:", 0);
    g_dbPromptField = initFrame(C("UITextField"), RECT(20, 82, cw - 40, 44));
    v1Long(g_dbPromptField, "setBorderStyle:", 0);
    v1(g_dbPromptField, "setFont:",
       mDD(K("UIFont"), "systemFontOfSize:weight:", 15.0, 0.06));
    if (def) v1(g_dbPromptField, "setText:", ns(def));
    glassField(g_dbPromptField, 14);
    dbRound(g_dbPromptField, 14.0);
    id_t pad = initFrame(C("UIView"), RECT(0, 0, 12, 44));
    v1(g_dbPromptField, "setLeftView:", pad);
    v1Long(g_dbPromptField, "setLeftViewMode:", 3);
    v1(card, "addSubview:", g_dbPromptField);
    double bw = (cw - 38.0) / 2.0;   /* build335 同心 inset14 */
    id_t cancel = btnGhost("取消", RECT(14, cardH - 55, bw, 46), 15.5);
    newTap(cancel, "doMuse:", 2403);
    v1(card, "addSubview:", cancel);
    id_t ok = btnPrimary("确定", RECT(24 + bw, cardH - 55, bw, 46), 15.5);
    newTap(ok, "doMuse:", 2404);
    v1(card, "addSubview:", ok);
    presentModal(mask, card, NULL);
    /* 命名弹窗的键盘不抬聊天输入栏:先置标记并把栏落回 dock;
       beta1死规矩:不自动弹键盘,手动点命名框才弹 */
    g_dbKbForModal = 1; dbChatLayout();
}
static void dbPromptDone(int ok) {
    id_t val = (ok && g_dbPromptField) ? m0(g_dbPromptField, "text") : NULL;
    if (val) v0(val, "retain");
    if (g_dbDlgMask) { fadeMaskOut(g_dbDlgMask); g_dbDlgMask = NULL; }
    g_dbPromptField = NULL;
    if (g_dbKbH <= 0) g_dbKbForModal = 0;   /* 键盘没起来就别留标记;起来了等收键盘通知清,防栏跳起 */
    void (^cb)(id_t) = g_dbPromptCb; g_dbPromptCb = NULL;
    if (cb) { cb(val); _Block_release(cb); }
    if (val) v0(val, "release");
    /* prompt 占 mask 期间排队的 dialog 续上,不永久堵队列
       (回调已开新弹窗时不抢,等其 done 再排空) */
    if (!g_dbDlgMask && !g_dbPromptCb && g_dbDlgQN > 0) {
        DbDlgQ q = g_dbDlgQueue[0];
        memmove(&g_dbDlgQueue[0], &g_dbDlgQueue[1],
                sizeof(DbDlgQ) * (g_dbDlgQN - 1));
        g_dbDlgQN--;
        dbDialogShow(q.t, q.b, q.b1, q.b2, q.danger, q.cb);
        if (q.cb) _Block_release(q.cb);
        free(q.t); free(q.b); free(q.b1); free(q.b2);
    }
}
/* 下载状态小字(气泡下面,不弹窗挡界面,可点其他空白处):
   下载中显百分比/字节,失败红字「下载失败 · 请点击查看失败原因」,
   成功由 dbDownloadedAsk 弹跳转/导入弹窗。 */
static void dbDlStatusText(char *out, size_t cap) {
    if (g_dbDlUiState == 2) {
        snprintf(out, cap, "下载失败 · 请点击查看失败原因");
        return;
    }
    if (g_dbDlUiState == 3) {
        snprintf(out, cap, "已取消下载 · 再点附件可重新下载");
        return;
    }
    char got[40], tot[40];
    dbFmtSize((unsigned long long)(g_dbDlReceived > 0 ? g_dbDlReceived : 0),
              got, sizeof(got));
    double elapsed = g_dbDlStartAt > 0 ? dbNow() - g_dbDlStartAt : 0;
    if (elapsed < 0) elapsed = 0;
    if (g_dbDlTotal > 0 && g_dbDlStage == 1) {
        double frac = (double)g_dbDlReceived / (double)g_dbDlTotal;
        if (frac < 0) frac = 0; if (frac > 1) frac = 1;
        dbFmtSize((unsigned long long)g_dbDlTotal, tot, sizeof(tot));
        snprintf(out, cap, "正在下载 %s · %.0f%% · %s / %s · 点按取消",
                 g_dbDlName, frac * 100.0, got, tot);
    } else if (g_dbDlStage == 1) {
        snprintf(out, cap, "正在下载 %s · 已接收 %s · 点按取消",
                 g_dbDlName, got);
    } else if (g_dbDlCard[0]) {
        snprintf(out, cap, "正在识别附件位置 %s · %s · %.0f 秒 · 点按取消",
                 g_dbDlName, g_dbDlApiStage[0] ? g_dbDlApiStage : "CLICK",
                 elapsed);
    } else {
        snprintf(out, cap, "正在下载 %s · 原生通道连接中… %.0f 秒 · 点按取消",
                 g_dbDlName, elapsed);
    }
}
static id_t g_dbDlPill, g_dbDlPillLabel;
static void dbProgressUpdate(void) {
    /* 3.0:下载小字改输入栏上方悬浮玻璃胶囊（气泡在新核心表格里，
       不再挂气泡行）；点按胶囊走 tag 2405/2406 取消/看原因。 */
    if (!g_dbDlUiState || !g_musePage) {
        if (g_dbDlPill) vBool(g_dbDlPill, "setHidden:", 1);
        return;
    }
    if (!g_dbDlPill) {
        g_dbDlPill = initFrame(C("UIView"), RECT(24, 0, g_dbPageW - 48, 30));
        applyGlassUnified(g_dbDlPill, 15.0);
        roundView(g_dbDlPill, 15.0);
        g_dbDlPillLabel = newLabel(g_dbDlPill, 12, 5, g_dbPageW - 72, 20, "", 12.5, 0.20, ceAccent());
        v1Long(g_dbDlPillLabel, "setTextAlignment:", 1);
        vBool(g_dbDlPillLabel, "setUserInteractionEnabled:", 0);
        id_t tap = newOverlayBtn(g_dbDlPill, 0, 0, g_dbPageW - 48, 30, "doMuse:", 2405);
        (void)tap;
        v1(g_musePage, "addSubview:", g_dbDlPill);
    }
    char text[420]; dbDlStatusText(text, sizeof(text));
    v1(g_dbDlPillLabel, "setText:", ns(text));
    v1(g_dbDlPillLabel, "setTextColor:",
       g_dbDlUiState == 2 ? ceRed() : g_dbDlUiState == 3 ? ceMuted() : ceAccent());
    double y = g_dbInputBar ? frameOf(g_dbInputBar).origin.y - 40.0 : g_dbPageH - 260.0;
    vR(g_dbDlPill, "setFrame:", RECT(24, y, g_dbPageW - 48, 30));
    vBool(g_dbDlPill, "setHidden:", 0);
    v1(g_musePage, "bringSubviewToFront:", g_dbDlPill);
}
static void dbProgressShow(const char *text) {
    (void)text;
    if (g_dbDlActive) g_dbDlUiState = 1;
    dbProgressUpdate();
}
static void dbProgressClose(void) {
    if (!g_dbDlActive && g_dbDlUiState == 1) {
        g_dbDlUiState = 0;
        dbProgressUpdate();
    }
}
/* 非会话内失败(网页手动下载等)同样落红字小字,不弹窗 */
/* ---------- 下载会话:进度/启动确认/停滞超时/取消 ---------- */
static void dbDlCleanupTmp(void) {
    if (g_dbDlFp) { fclose(g_dbDlFp); g_dbDlFp = NULL; }
    if (g_dbDlTmp[0]) { unlink(g_dbDlTmp); g_dbDlTmp[0] = 0; }
}
static int dbDlBegin(const char *name, const char *card,
                     int msgIdx, int attIdx) {
    dbDlCleanupTmp();
    g_dbDlGen++;
    g_dbDlActive = 1; g_dbDlStage = 0; g_dbDlRetry = 0; g_dbDlClickGen = 0;
    g_dbDlReceived = 0; g_dbDlTotal = 0;
    g_dbDlStartAt = dbNow(); g_dbDlLastAt = g_dbDlStartAt; g_dbDlActivityAt = g_dbDlStartAt;
    snprintf(g_dbDlName, sizeof(g_dbDlName), "%s",
             name && name[0] ? name : "附件");
    snprintf(g_dbDlCard, sizeof(g_dbDlCard), "%s", card ? card : "");
    g_dbDlMsgIdx = msgIdx; g_dbDlAttIdx = attIdx;
    g_dbDlOccFromEnd = 0; g_dbDlOccTotal = 1;
    g_dbDlUiState = 1; g_dbDlFailDetail[0] = 0;
    g_dbDlUrl[0] = 0;   /* 防 data:/本地下载记录串上一个 http 链接 */
    g_dbDlFid[0] = 0; g_dbDlThenAlbum = 0; g_dbDlThenPreview = 0;
    snprintf(g_dbDlApiStage, sizeof(g_dbDlApiStage), "HTTP");
    char t[260];
    snprintf(t, sizeof(t), "正在下载 %s", g_dbDlName);
    dbProgressShow(t);
    dbProgressUpdate();
    crumbLog("下载开始 gen=%d name=%s card=%d msgIdx=%d attIdx=%d occ=%d/%d",
             g_dbDlGen, g_dbDlName, g_dbDlCard[0] ? 1 : 0,
             g_dbDlMsgIdx, g_dbDlAttIdx, g_dbDlOccFromEnd, g_dbDlOccTotal);
    dbLater("doMuseDlTick:", mLong(K("NSNumber"), "numberWithInt:", g_dbDlGen),
            0.5);
    return g_dbDlGen;
}
static void dbDlTouch(long long received, long long total) {
    if (!g_dbDlActive) return;
    g_dbDlActivityAt = dbNow();
    if (received > g_dbDlReceived) {
        g_dbDlReceived = received;
        g_dbDlLastAt = dbNow();
    }
    if (total > 0) g_dbDlTotal = total;
    if (g_dbDlStage != 1) {
        g_dbDlStage = 1;
        g_dbDlLastAt = dbNow();   /* 启动确认刷新停滞计时,原生慢连接不误杀 */
        crumbLog("下载已启动 gen=%d received=%lld total=%lld",
                 g_dbDlGen, g_dbDlReceived, g_dbDlTotal);
    }
    dbProgressUpdate();
}
static void dbDlEnd(int ok) {
    g_dbDlActive = 0; g_dbDlClickGen = 0;
    if (!ok) g_dbDlThenPreview = 0; /* ai.txtpreview 失败/取消清预览标志防串话 */
    g_dbDlGen++;   /* 迟到 chunk/回调按 gen 丢弃 */
    if (ok) g_dbDlUiState = 0;   /* 成功:小字撤掉,随后弹跳转/导入弹窗 */
    /* 失败/取消:uiState 已由 dbDlFail/dbDlCancel 置 2/3,红字/灰字留气泡下 */
    dbProgressUpdate();
}
static void dbDlFail(const char *reason) {
    if (!g_dbDlActive) return;
    char got[40], msg[640];
    dbFmtSize((unsigned long long)(g_dbDlReceived > 0 ? g_dbDlReceived : 0),
              got, sizeof(got));
    double elapsed = dbNow() - g_dbDlStartAt;
    snprintf(msg, sizeof(msg),
             "%s\n文件「%s」已接收 %s，用时 %.0f 秒，下载没有完成。\n"
             "已按附件位置点右侧预览下载试过了；再点一次附件可重试。",
             reason ? reason : "下载失败。", g_dbDlName, got, elapsed);
    crumbLog("下载失败 gen=%d stage=%d received=%lld total=%lld card=%s occ=%d/%d retry=%d reason=%s",
             g_dbDlGen, g_dbDlStage, g_dbDlReceived, g_dbDlTotal,
             g_dbDlCard, g_dbDlOccFromEnd, g_dbDlOccTotal, g_dbDlRetry,
             reason ? reason : "");
    snprintf(g_dbDlFailDetail, sizeof(g_dbDlFailDetail), "%s", msg);
    dlRecOnFail(g_dbDlName, reason ? reason : "下载失败。");   /* 下载管理记录 */
    g_dbDlUiState = 2;
    dbDlCleanupTmp();
    dbDlEnd(0);
}
static void dbDlCancel(void) {
    if (!g_dbDlActive) { dbProgressClose(); return; }
    char js[96];
    snprintf(js, sizeof(js), "window.__ceDlAbort=%d;'ok'", g_dbDlGen);
    dbEval(js, NULL);
    for (int i = 0; i < 8; i++) if (g_dbDlObj[i]) {
        if (respondsTo(g_dbDlObj[i], "cancel:"))
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                g_dbDlObj[i], S("cancel:"), NULL);
        g_dbDlObj[i] = NULL; g_dbDlPath[i][0] = 0;
    }
    if (g_dbDlNativeTask) {
        if (respondsTo(g_dbDlNativeTask, "cancel"))
            v0(g_dbDlNativeTask, "cancel");
        v0(g_dbDlNativeTask, "release"); g_dbDlNativeTask = NULL;
        g_dbDlNativeGen = 0;
    }
    if (g_dbDlWeb && g_dbDlWebGen == g_dbDlGen) {
        if (respondsTo(g_dbDlWeb, "stopLoading"))
            v0(g_dbDlWeb, "stopLoading");
        g_dbDlWebGen = 0; g_dbDlWebName[0] = 0;
    }
    g_dbDlClickGen = 0;
    dlRecOnCancel(g_dbDlName);   /* 下载管理记录 */
    crumbLog("下载取消 gen=%d received=%lld", g_dbDlGen, g_dbDlReceived);
    g_dbDlUiState = 3;   /* 小字显已取消,不弹窗 */
    dbDlCleanupTmp();
    dbDlEnd(0);
}
static void onMuseDlTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    int gen = obj && respondsTo(obj, "intValue")
            ? (int)mLL(obj, "intValue") : -1;
    if (!g_dbDlActive || gen != g_dbDlGen) return;
    /* WKDownload 路径:轮询 NSProgress 真字节数 */
    for (int i = 0; i < 8; i++) if (g_dbDlObj[i]) {
        id_t prog = respondsTo(g_dbDlObj[i], "progress")
                  ? m0(g_dbDlObj[i], "progress") : NULL;
        if (prog) {
            long long done = respondsTo(prog, "completedUnitCount")
                           ? mLL(prog, "completedUnitCount") : 0;
            long long tot = respondsTo(prog, "totalUnitCount")
                          ? mLL(prog, "totalUnitCount") : 0;
            if (done > 0 || tot > 0) dbDlTouch(done, tot > 0 ? tot : 0);
            else if (g_dbDlStage != 1) dbDlTouch(0, 0);
        }
        if (g_dbDlPath[i][0]) {
            long long sz = dbFileSize(g_dbDlPath[i]);
            if (sz > 0) dbDlTouch(sz, 0);
        }
    }
    if (g_dbDlNativeTask && respondsTo(g_dbDlNativeTask, "progress")) {
        id_t prog = m0(g_dbDlNativeTask, "progress");
        if (prog) {
            long long done = respondsTo(prog, "completedUnitCount")
                           ? mLL(prog, "completedUnitCount") : 0;
            long long tot = respondsTo(prog, "totalUnitCount")
                          ? mLL(prog, "totalUnitCount") : 0;
            if (done > 0 || tot > 0) dbDlTouch(done, tot > 0 ? tot : 0);
        }
    }
    double now = dbNow(), elapsed = now - g_dbDlStartAt;
    dbProgressUpdate();
    if (g_dbDlStage == 3) {
        /* 候选失败后 JS 继续试下一候选:不重跑整轮 RESOLVE 防双下 */
        if (now - g_dbDlLastAt > 60.0) {
            dbDlFail("点击下载候选全失败：60 秒内没有下到文件。");
            return;
        }
        if (elapsed > 300.0) {
            dbDlFail("下载超过 5 分钟仍未完成，已停止。");
            return;
        }
    } else if (g_dbDlStage != 1) {
        /* 推倒重来:只等识别附件/点预览下载启动,无活动35秒或总180秒失败,
           不重跑解析、不并发第二轮点击。 */
        double idle = now - (g_dbDlActivityAt > 0 ? g_dbDlActivityAt
                                                  : g_dbDlStartAt);
        if (idle > 35.0 || elapsed > 180.0) {
            char t[320];
            snprintf(t, sizeof(t), g_dbDlCard[0]
                ? "点击下载没启动（卡在 %s）：没识别到附件位置或右侧预览下载按钮，诊断已记日志。"
                : "下载没启动（连接没建立）。",
                g_dbDlApiStage[0] ? g_dbDlApiStage : "CLICK");
            dbDlFail(t);
            return;
        }
    } else if (now - g_dbDlLastAt > 30.0) {
        dbDlFail("下载停滞：30 秒没有收到新数据。");
        return;
    } else if (elapsed > 300.0) {
        dbDlFail("下载超过 5 分钟仍未完成，已停止。");
        return;
    }
    dbLater("doMuseDlTick:", mLong(K("NSNumber"), "numberWithInt:", gen),
            0.5);
}
