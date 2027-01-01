
/* ============================ 4.5 崩溃诊断 ============================ */
/* 崩溃后进程会立刻消失，界面上的文字留不下。
   所以每一步都同步写进 Documents/exports/last-run.log，
   下次启动先读它：如果里面有 CRASH 或最后一步停在 export，就能定位到具体环节。 */

static int g_traceFd = -1;
static char g_tracePath[MAX_PATH];
static char g_prevCrash[1600];
#define CE_TRACE_CAP 524288
static volatile long g_traceBytes;
static void traceWriteN(const char *s, size_t n, int force) {
    if (g_traceFd < 0 || !s || n == 0) return;
    if (!force) {
        long old = __sync_fetch_and_add(&g_traceBytes, (long)n);
        if (old >= CE_TRACE_CAP) return;   /* 普通 trace 封顶,CRASH 走 force 不受限 */
        if (old + (long)n > CE_TRACE_CAP) n = (size_t)(CE_TRACE_CAP - old);
    }
    size_t off = 0;
    while (off < n) {
        long w = write(g_traceFd, s + off, n - off);
        if (w < 0 && errno == 4) continue;
        if (w <= 0) return;
        off += (size_t)w;
    }
}
static void traceRaw(const char *s) {
    if (s) traceWriteN(s, strlen(s), 0);
}
static void traceRawForce(const char *s) {
    if (s) traceWriteN(s, strlen(s), 1);
}
static void traceClose(void) {
    if (g_traceFd >= 0) { close(g_traceFd); g_traceFd = -1; }
    g_traceBytes = 0;
}
static void trace(const char *label) {
    if (g_traceFd < 0) return;
    traceRaw(label);
    traceRaw("\n");
}
static void traceNum(const char *label, long long value) {
    if (g_traceFd < 0) return;
    char buf[128];
    int n = snprintf(buf, sizeof(buf), "%s%lld\n", label, value);
    if (n > 0) traceWriteN(buf, snClamp(n, sizeof(buf)), 0);
}
/* 把一个 CGRect 四值写进日志 */
static void traceRect(const char *label, CGRect_t f) {
    if (g_traceFd < 0) return;
    char buf[220];
    int n = snprintf(buf, sizeof(buf), "%s x=%.1f y=%.1f w=%.1f h=%.1f\n",
                     label, f.origin.x, f.origin.y, f.size.w, f.size.h);
    if (n > 0) traceWriteN(buf, snClamp(n, sizeof(buf)), 0);
}
/* 把某个视图/窗口的 frame 四值写进日志，供真机回传排查黑边（单位 pt） */
static void traceFrame(const char *label, id_t o) {
    if (g_traceFd < 0) return;
    CGRect_t f;
    if (o) f = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(o, S("frame"));
    else f = ((CGRect_t){{0,0},{0,0}});
    traceRect(label, f);
}

extern int backtrace(void **buffer, int size);
extern void backtrace_symbols_fd(void *const *buffer, int size, int fd);
static void ceSignalWrite(const char *s, long n) {
    if (g_traceFd >= 0 && s && n > 0) write(g_traceFd, s, (size_t)n);
}
static void ceSignalHandler(int sig) {
    /* async-signal-safe:只 write 定长快照 + backtrace_symbols_fd,
       不 snprintf/不 malloc/不碰 ObjC。sig=11 多次无栈的补证。 */
    ceSignalWrite("CRASH signal\nsig=", 17);
    char d[4]; int dn = 0;
    if (sig >= 10) d[dn++] = (char)('0' + sig / 10);
    d[dn++] = (char)('0' + sig % 10);
    d[dn++] = '\n';
    ceSignalWrite(d, dn);
    ceSignalWrite("lastCrumb=", 10);
    ceSignalWrite(g_ceLastCrumb, g_ceLastCrumbLen);
    ceSignalWrite("\nevalGen=", 9);
    { char nb[24]; int nn = 0; long v = g_ceEvalGenLast;
      if (v <= 0) nb[nn++] = '0';
      else { char rev[24]; int rn = 0;
             while (v > 0) { rev[rn++] = (char)('0' + v % 10); v /= 10; }
             while (rn > 0) nb[nn++] = rev[--rn]; }
      ceSignalWrite(nb, nn); }
    ceSignalWrite("\ndelStage=", 10);
    ceSignalWrite(g_ceDelStage, g_ceDelStageLen);
    ceSignalWrite("\nbacktrace:\n", 12);
    if (g_traceFd >= 0) {
        void *frames[40];
        int fn = backtrace(frames, 40);
        if (fn > 0) backtrace_symbols_fd(frames, fn, g_traceFd);
    }
    signal(sig, NULL);
    raise(sig);
}

/* ===== 统一 eval 所有权+串行化(eval.registry) =====
   根因(sig=11 无栈嫌疑):三处 handler 所有权不一致——aiEval 单 static
   slot 下一次先 _Block_release 可能释放 WebKit 仍持有的 handler;
   aiEvalDel/dbEval 传完立即 release。删除队列每 0.3 秒 eval 又与
   刮取/发送/网页层并发同窗。
   修法:每次 eval 独立 registry 条目(gen+idx+web+handler+wrapper),
   持有到回调或超时清理;禁止单 slot 覆盖释放、禁止传完立即 release;
   每 WebView 串行化,同一 webview 同时只一个在途,其余 FIFO 排队
   (对话窗/删除窗/头像窗各自按 web 身份串行);回调验 gen/idx/web
   再应用,迟到回调 gen 对不上直接丢弃。wrapper 退休延迟释放,
   不在自身执行中 release。超时 20 秒清理并以空结果回调,防队列卡死。 */
typedef struct {
    int used, inFlight, gen, idx;
    id_t web;
    char *js;
    void *handler;    /* 用户回调 Block_copy,registry 持有 */
    void *wrapper;    /* 交 WebKit 的 wrapper Block_copy,registry 持有 */
    double startedAt; double queuedAt; /* ai.ds-sendfix eval超时终止排队项 */
} CeEvalSlot;
#define CE_EVAL_MAX 128
static CeEvalSlot g_ceEvals[CE_EVAL_MAX];
static int g_ceEvalGenSeq;
static void *g_ceEvalRetired[16];
static int g_ceEvalRetiredN;
static id_t g_ceEvalFinishing[8];
static int g_ceEvalFinishingN;
static void ceEvalPump(id_t web);
static id_t g_actionTarget;   /* 定义在下文,eval sweep 排程先用 */
static int g_ceEvalSweepScheduled;
static volatile int g_ceEvalLock;
static void ceEvalLock(void) {
    while (!__sync_bool_compare_and_swap(&g_ceEvalLock, 0, 1)) usleep(200);
}
static void ceEvalUnlock(void) { __sync_lock_release(&g_ceEvalLock); }
static void ceEvalTimeoutSweep(void);
static void ceEvalScheduleSweep(void);
static void ceEvalRetiredRelease(void) {
    void *old[16]; int n;
    ceEvalLock();
    n = g_ceEvalRetiredN;
    for (int i = 0; i < n; i++) old[i] = g_ceEvalRetired[i];
    g_ceEvalRetiredN = 0;
    ceEvalUnlock();
    for (int i = 0; i < n; i++) if (old[i]) _Block_release(old[i]);
}
static void ceEvalRetire(void *wrapper) {
    if (!wrapper) return;
    ceEvalLock();
    int full = g_ceEvalRetiredN >= 16;
    if (!full) g_ceEvalRetired[g_ceEvalRetiredN++] = wrapper;
    ceEvalUnlock();
    if (full) { ceEvalRetiredRelease(); ceEvalRetire(wrapper); }
}
static int ceEvalWebFinishing(id_t web) {   /* 调用方须持 ceEvalLock */
    for (int i = 0; i < g_ceEvalFinishingN; i++)
        if (g_ceEvalFinishing[i] == web) return 1;
    return 0;
}
static void ceEvalFinish(int gen, id_t web, id_t r, id_t e, int timedOut) {
    ceEvalLock();
    CeEvalSlot *slot = NULL;
    for (int i = 0; i < CE_EVAL_MAX; i++)
        if (g_ceEvals[i].used && g_ceEvals[i].gen == gen) {
            slot = &g_ceEvals[i]; break;
        }
    if (!slot) {
        ceEvalUnlock();
        crumbLog("eval迟到回调丢弃 gen=%d timedOut=%d", gen, timedOut);
        return;
    }
    int mismatch = web && slot->web != web;   /* web=NULL:wrapper 路径,信任 slot */
    id_t slotWeb = slot->web;
    void (^cb)(id_t, id_t) = (void (^)(id_t, id_t))slot->handler;
    void *wrapper = slot->wrapper;
    char *js = slot->js;
    memset(slot, 0, sizeof(*slot));
    int pushed = 0;
    if (g_ceEvalFinishingN < 8) {
        g_ceEvalFinishing[g_ceEvalFinishingN++] = slotWeb;
        pushed = 1;
    }
    ceEvalUnlock();
    free(js);
    if (mismatch)
        crumbLog("eval web不匹配清理 gen=%d timedOut=%d", gen, timedOut);
    ceEvalGenSnapshot(gen);
    if (cb) cb(mismatch ? NULL : r, mismatch ? NULL : e);   /* 回调在锁外,可重入 submit */
    if (pushed) {
        ceEvalLock();
        for (int i = g_ceEvalFinishingN - 1; i >= 0; i--)
            if (g_ceEvalFinishing[i] == slotWeb) {
                memmove(&g_ceEvalFinishing[i], &g_ceEvalFinishing[i + 1],
                        (size_t)(g_ceEvalFinishingN - i - 1) * sizeof(id_t));
                g_ceEvalFinishingN--;
                break;
            }
        ceEvalUnlock();
    }
    if (cb) _Block_release(cb);
    ceEvalPump(slotWeb);
    ceEvalRetire(wrapper);
    if (slotWeb) v0(slotWeb, "release");
}
static void ceEvalTimeoutSweep(void) {
    double now = CACurrentMediaTime();
    for (;;) {
        int gen = 0, idx = 0, inFlight = 0; id_t web = NULL;
        ceEvalLock();
        for (int i = 0; i < CE_EVAL_MAX; i++) {
            CeEvalSlot *s = &g_ceEvals[i];
            if (s->used && ((s->inFlight && s->startedAt > 0 &&
                now - s->startedAt > 8.0) ||
                (!s->inFlight && s->queuedAt > 0 &&
                 now - s->queuedAt > 12.0))) {
                gen = s->gen; idx = s->idx;
                inFlight = s->inFlight; web = s->web;
                break;
            }
        }
        ceEvalUnlock();
        if (!gen) return;
        crumbLog("eval超时终止 gen=%d idx=%d inFlight=%d ai.ds-sendfix", gen, idx, inFlight);
        ceEvalFinish(gen, web, NULL, NULL, 1);
    }
}
static void ceEvalSweepAction(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    ceEvalLock(); g_ceEvalSweepScheduled = 0; ceEvalUnlock();
    ceEvalTimeoutSweep();
    ceEvalScheduleSweep();   /* 仍有在途/排队项则续排 */
}
static void ceEvalScheduleSweep(void) {
    if (!pthread_main_np() || !g_actionTarget) return;
    ceEvalLock();
    int any = 0;
    for (int i = 0; i < CE_EVAL_MAX; i++) if (g_ceEvals[i].used) { any = 1; break; }
    int already = g_ceEvalSweepScheduled;
    if (any && !already) g_ceEvalSweepScheduled = 1;
    ceEvalUnlock();
    if (!any || already) return;
    void *cls = object_getClass(g_actionTarget);
    if (!cls) return;
    if (!class_getInstanceMethod(cls, S("ceEvalSweep:")))
        class_addMethod(cls, S("ceEvalSweep:"), (void *)ceEvalSweepAction, "v24@0:8@16");
    if (!respondsTo(g_actionTarget, "performSelector:withObject:afterDelay:")) {
        ceEvalLock(); g_ceEvalSweepScheduled = 0; ceEvalUnlock();
        return;
    }
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("ceEvalSweep:"), NULL, 8.5);
}
static void ceEvalPump(id_t web) {
    if (!web) return;
    if (!pthread_main_np()) {
        /* WebKit evaluateJavaScript 必须主线程:后台调用方只派发,
           web 手动 retain 到主线程块执行后 release(id_t 是 struct 指针,
           block 捕获不 retain,见 ceEvalSubmit 同口径)。 */
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq && respondsTo(mq, "addOperationWithBlock:")) {
            id_t webR = web; v0(webR, "retain");
            void *cp = _Block_copy(^(void) {
                ceEvalPump(webR);
                v0(webR, "release");
            });
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                mq, S("addOperationWithBlock:"), cp);
            _Block_release(cp);   /* 队列已 copy,释放自己这份配平 */
            return;
        }
        crumbLog("eval pump 后台且无 mainQueue,降级直跑");
    }
    ceEvalScheduleSweep();
    ceEvalRetiredRelease();
    ceEvalLock();
    if (ceEvalWebFinishing(web)) { ceEvalUnlock(); return; }
    for (int i = 0; i < CE_EVAL_MAX; i++)
        if (g_ceEvals[i].used && g_ceEvals[i].inFlight &&
            g_ceEvals[i].web == web) { ceEvalUnlock(); return; }
    CeEvalSlot *next = NULL;
    for (int i = 0; i < CE_EVAL_MAX; i++) {
        CeEvalSlot *s = &g_ceEvals[i];
        if (s->used && !s->inFlight && s->web == web &&
            (!next || s->gen < next->gen))
            next = s;
    }
    if (!next) { ceEvalUnlock(); return; }
    next->inFlight = 1;
    next->startedAt = CACurrentMediaTime();
    int gen = next->gen;
    /* id_t=struct objc_object*,block 捕获不 retain:wrapper 不捕获 web,
       只捕获 gen(int);ceEvalFinish 按 gen 查 slot 取 slot->web
       (slot 持有 retain 到 finish),超时先 finish 后迟到回调也只比
       gen 不碰已释放 web 指针,无 UAF 面、无需额外 retain 配平。
       web 传 NULL 表示信任 slot 身份(wrapper 与 slot 一一对应)。 */
    void (^wrap)(id_t, id_t) = ^(id_t r, id_t e) {
        ceEvalFinish(gen, NULL, r, e, 0);
    };
    next->wrapper = _Block_copy(wrap);
    void *wrapper = next->wrapper;
    char *js = next->js;
    ceEvalUnlock();
    ceEvalGenSnapshot(gen);
    if (!respondsTo(web, "evaluateJavaScript:completionHandler:")) {
        ceEvalFinish(gen, web, NULL, NULL, 0);
        return;
    }
    ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        web, S("evaluateJavaScript:completionHandler:"),
        ns(js), wrapper);
}
static void ceEvalSubmitMain(id_t web, int idx, const char *js,
                             void (^cb)(id_t, id_t)) {
    if (!web || !js) { if (cb) cb(NULL, NULL); return; }
    ceEvalTimeoutSweep();
    size_t n = strlen(js) + 1;
    char *jsCopy = (char *)malloc(n);
    if (!jsCopy) { if (cb) cb(NULL, NULL); return; }
    memcpy(jsCopy, js, n);
    void *handler = cb ? _Block_copy(cb) : NULL;
    ceEvalLock();
    CeEvalSlot *slot = NULL;
    for (int i = 0; i < CE_EVAL_MAX; i++)
        if (!g_ceEvals[i].used) { slot = &g_ceEvals[i]; break; }
    if (!slot) {
        ceEvalUnlock();
        free(jsCopy);
        if (handler) _Block_release(handler);
        crumbLog("eval队列满丢弃 idx=%d", idx);
        if (cb) cb(NULL, NULL);
        return;
    }
    slot->js = jsCopy;
    slot->used = 1;
    slot->inFlight = 0;
    slot->gen = ++g_ceEvalGenSeq;
    slot->idx = idx;
    slot->web = web;
    v0(web, "retain");
    slot->handler = handler;
    slot->wrapper = NULL;
    slot->startedAt = 0; slot->queuedAt = CACurrentMediaTime();
    ceEvalUnlock();
    ceEvalScheduleSweep();
    ceEvalPump(web);
}
/* 后台调用方入口:超时清理回调/evaluateJavaScript/用户 cb 都可能碰
   WebKit 与 UI,一律派发主线程;后台只做纯计算(js 拷贝/handler copy)。
   配平:web retain→块内 release;jsCopy malloc→块内 free;
   handlerCopy Block_copy→SubmitMain 内再 copy 入 registry 后 release 本份;
   派发块 copy→入队后 release 本份。id_t 捕获不 retain,靠手动 retain。 */
static void ceEvalSubmit(id_t web, int idx, const char *js,
                         void (^cb)(id_t, id_t)) {
    if (pthread_main_np()) { ceEvalSubmitMain(web, idx, js, cb); return; }
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (!mq || !respondsTo(mq, "addOperationWithBlock:")) {
        crumbLog("eval submit 后台且无 mainQueue idx=%d,降级直跑", idx);
        ceEvalSubmitMain(web, idx, js, cb);
        return;
    }
    char *jsCopy = NULL;
    if (js) {
        size_t n = strlen(js) + 1;
        jsCopy = (char *)malloc(n);
        if (!jsCopy) {   /* cb 可能碰 UI:仍派发主线程以空结果回调 */
            void *handler0 = cb ? _Block_copy(cb) : NULL;
            void *cp0 = _Block_copy(^(void) {
                if (handler0) {
                    ((void (^)(id_t, id_t))handler0)(NULL, NULL);
                    _Block_release(handler0);
                }
            });
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                mq, S("addOperationWithBlock:"), cp0);
            _Block_release(cp0);
            return;
        }
        memcpy(jsCopy, js, n);
    }
    id_t webR = web;
    if (webR) v0(webR, "retain");
    void *handler = cb ? _Block_copy(cb) : NULL;
    void *cp = _Block_copy(^(void) {
        ceEvalSubmitMain(webR, idx, jsCopy,
                         (void (^)(id_t, id_t))handler);
        if (handler) _Block_release(handler);
        free(jsCopy);
        if (webR) v0(webR, "release");
    });
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
        mq, S("addOperationWithBlock:"), cp);
    _Block_release(cp);
}

static void ceExceptionHandler(void *rawException) {
    id_t exception = (id_t)rawException;
    traceRawForce("CRASH exception\n");
    if (exception) {
        id_t name = m0(exception, "name");
        id_t reason = m0(exception, "reason");
        traceRawForce(utf8(name));
        traceRawForce(": ");
        traceRawForce(utf8(reason));
        traceRawForce("\n");
        id_t stack = m0(exception, "callStackSymbols");
        if (stack) { traceRawForce("STACK "); traceRawForce(utf8(m0(stack, "description"))); traceRawForce("\n"); }
    }
}

static void installDiagnostics(void) {
    traceClose();   /* 重装诊断先关旧 fd,不泄漏不双写 */
    if (!g_exportsDir[0]) return;
    { /* 上次轨迹先转存 prev-run.log 再截断，崩后重启导出仍能看到崩前尾部 */
        char oldp[MAX_PATH], newp[MAX_PATH];
        snprintf(oldp, sizeof(oldp), "%s/last-run.log", g_exportsDir);
        snprintf(newp, sizeof(newp), "%s/prev-run.log", g_exportsDir);
        rename(oldp, newp);
    }
    if (snprintf(g_tracePath, sizeof(g_tracePath), "%s/last-run.log",
                 g_exportsDir) >= (int)sizeof(g_tracePath)) return;
    g_traceBytes = 0;
    g_traceFd = open(g_tracePath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    trace("BOOT");
    crumbLog("installDiagnostics 出口 BOOT");
    signal(4, ceSignalHandler);    // SIGILL
    signal(5, ceSignalHandler);    // SIGTRAP build205
    signal(6, ceSignalHandler);    // SIGABRT
    signal(7, ceSignalHandler);    // SIGEMT build205
    signal(8, ceSignalHandler);    // SIGFPE build205
    signal(11, ceSignalHandler);   // SIGSEGV
    signal(10, ceSignalHandler);   // SIGBUS
    signal(12, ceSignalHandler);   // SIGSYS build205
    signal(24, ceSignalHandler);   // SIGXCPU build205
    signal(25, ceSignalHandler);   // SIGXFSZ build205
    NSSetUncaughtExceptionHandler((void *)ceExceptionHandler);
}

/* 在 O_TRUNC 之前读上次的轨迹 */
static void loadPreviousTrace(void) {
    if (!g_exportsDir[0]) return;
    char path[MAX_PATH];
    if (snprintf(path, sizeof(path), "%s/prev-run.log", /* build253 installDiagnostics已转存prev,旧读last永远查不到CRASH */
                 g_exportsDir) >= (int)sizeof(path)) return;
    int fd = open(path, 0);
    if (fd < 0) return;
    char buf[1500];
    long total = (long)lseek(fd, 0, SEEK_END);
    if (total <= 0) { close(fd); return; }
    long want = total > (long)sizeof(buf) - 1 ? (long)sizeof(buf) - 1 : total;
    lseek(fd, total - want, 0);   /* 读尾部:CRASH 在文件末尾 */
    long n = 0;
    while (n < want) {
        long got = read(fd, buf + n, (size_t)(want - n));
        if (got <= 0) break;
        n += got;
    }
    close(fd);
    if (n <= 0) return;
    buf[n] = 0;
    if (!strstr(buf, "CRASH")) return;
    snprintf(g_prevCrash, sizeof(g_prevCrash), "%s", buf);
}


#define MAX_IDS 512
static char g_ids[MAX_IDS][160];     // bundle id
static char g_idNames[MAX_IDS][72];  // 显示名
static char g_idSrc[MAX_IDS][8];     // SELF / API / PROBE / ESC
static char g_idUUID[MAX_IDS][40];   // 数据容器 UUID（ESC 来源才有）
static int  g_idCount;
static char g_lastIds[MAX_PATH];
static char g_lastShare[MAX_PATH];
static id_t g_homeList;                // 主页结果列表（只显示 应用名 + Bundle ID）
static double g_homeListH;             // 结果区列表可视高度
static id_t   g_rootView;             // 根视图（弹窗挂这里）
static id_t   g_dbGenHostView, g_dbGenHostAnchor, g_dbGenHostMask; /* ai.db78 通用子菜单宿主:通用卡/行锚点/当前子菜单mask */
static int    g_dbGenHostOn; /* ai.db78 通用内展开:子菜单只在通用界面显示不跨其他界面 */
static id_t   g_splash;               // 启动动画全屏遮罩
// splash.revert frozen removed
static double g_splashRevealUntil;    // 圆洞退场截止(caNow):退场完前不跑建页/建网格重活防卡动画
static double caNow(void);            /* 定义在后,先声明 */
static id_t   g_okMask;               // 导出成功弹窗遮罩
static id_t   g_exMask;               // 导出确认弹窗遮罩
static id_t   g_aboutMask;            // 版本介绍弹窗遮罩
static id_t   g_dupMask;             // 重复处理弹窗遮罩
static id_t   g_unbindMask;           // 跨 ID 改绑解除确认弹窗遮罩
static id_t   g_mfAskMask;             // 导入后是否写入 ID 库确认弹窗遮罩
static id_t   g_packRepairMask;        // 包写入/重写修复失败重试确认弹窗遮罩
static int    g_packRepairActive;      // 1=本次包写入/重写处于修复中，下载完成后做包级比对
static id_t   g_fetchMask;             // 图标缓存下载进度弹窗遮罩
static id_t   g_fetchCard;
static id_t   g_fetchBarFill;
static id_t   g_fetchPctLabel;
static double g_fetchBarW;
static id_t   g_homeCard;              // 结果卡
static id_t   g_loadingMask;          // 查询中遮罩（结果区覆盖）
static id_t   g_homeLogBox;            // 卡片底部一行摘要容器
static double g_homeCardW;             // 结果卡内宽
static double g_homeListTop;           // 列表在卡内的起点 y
static double g_homeLogH;              // 摘要行高
static double g_homeInset;             // 卡片内边距
static double g_homeBodyH;             // 结果区最大高度
static id_t g_homeSum;                 // 列表上方汇总：共 N 条
static id_t g_homeSumSub;              // 汇总右侧：文件名 / 页码
static int  g_homePage;                // 主页列表分页，0 起
static int  g_homeTab; static int g_segPrevTab = -1; static id_t g_segInd, g_libSeg, g_libEmptyTip, g_scanFixedFwd; /* g_libEmptyTip:空状态常驻标签,固定不抽搐 */ static double g_segX, g_segW, g_segBW, g_segH, g_segPad;                // 主页分区：0=未确认 1=已入库
static volatile int g_segSwitching;
#define HOME_PAGE 50
static void rebuildHomeList(void);
static void scanShowLibrary(void); /* 制作页内嵌商店：切到我的库页签 */
static void newShowTab(int tab);
static void dbDrawerReset(void); /* ai.db13 */
static int dbDrawerActive(void); /* ai.db17 抽屉打开dock禁用不能跳转 */
static int dbDrawerIsOpen(void); /* ai.db29 堆叠状态判定 */
static void scanRenderFooter(void);
static void dbQuickRefresh(void); /* 清空/删除后发送 ID 库数字同步归零 */
static void dbTrayDropIdLists(void); /* 清空 ID 库时托盘里已选清单一并去掉,显示不残留 */
static int g_dbQuickSkipLoad;
static void scanLayout(void);
static void scanRenderHead(void); /* build387 主题入口刷新扫描头 */
static id_t g_scanHead; /* build387 tentative,定义21 */
static id_t g_scanBody;
static int g_scanTab;
static char g_libFilterText[128];
static int g_dbN;                 /* 定义在后,清空路径先声明 */
static char g_pendFilter[128];

static void newRefreshStats(void); /* 新版发现/我的页数据概览 */
static int saveIconFromArt(const char *bid, const char *art);
static void logSet(const char *text);
static int saveIconFromArt(const char *bid, const char *art);
static void kickIconFetch(void);
static void showUnbindConfirm(void);
static void onFetchProgressOpen(id_t self, SEL_T cmd, id_t obj);
static void onFetchProgressTick(id_t self, SEL_T cmd, id_t obj);
static void onFetchProgressDone(id_t self, SEL_T cmd, id_t obj);
static void onMfAskYes(id_t self, SEL_T cmd, id_t obj);
static void onMfAskNo(id_t self, SEL_T cmd, id_t obj);
static void startFetchWithProgress(void);
static void onHomeReload(id_t self, SEL_T cmd, id_t obj);
static void shakeView(id_t view);
static void restoreFieldStyle(void);
static void showLoading(void);
static void hideLoading(void);

static id_t g_inputField;              // 顶部输入框（App 名字）
static id_t g_inputCard;               // 顶部输入卡片（用于空输入抖动提示）
static id_t g_textView, g_titleLabel, g_statusLabel;
static id_t g_actionTarget;            // CEActionTarget 的实例，按钮回调必须发给它
/* ---------- 键盘收起（全 App 统一） ----------
   根因：此前只有制作页查询框 resignFirstResponder，登录/注册/激活/投稿等
   输入框从不收键盘；登录成功只是 hideGate 把页面 hidden，输入框仍是
   first responder，键盘就一直挂在发现页上收不掉。现统一走 dismissKeyboard：
   对所有 window endEditing，覆盖主界面、登录门、present 出来的图标页与各弹窗。 */
static int g_museActive;   /* 2.2 Muse 页当前页 */
static int g_dbInputWantFocus;
static int g_dbKeepInputGen272; /* build272 发送保留输入代次:手动收键盘/切模式作废延迟还焦点 */
static int g_dbCursorSendLatch273; /* build273 光标出现固定发送键:删空不自动切回,空内容手动点↑才切换 */
static double g_dbArrowFix308Until; /* build308 发送飞行期箭头固定截止时刻:粒子吸入/放出全程左圆恒↑不切界面 */
static int g_dbArrowFix308Gen; /* build308 箭头固定代次:连发只认最新一轮解锁 */
static double g_dbInputManualTapAt; /* kb.manualgate 最近手动点输入框时刻 */ /* 光标不丢失:用户键盘意图。发送时网页fillText的
   el.focus()会抢走原生输入框第一响应(键盘还在、光标没了,02:43截图),
   生成结束后按此意图把焦点/光标还回原生输入框;点空白/切页/录音才清。 */
static id_t g_packPage;   /* 2.5 tab1图标包页(18 shell赋值,15内嵌建页) */
static int g_curDockTab = 2;     /* 当前 dock 页 0查ID 1图标包 2Muse 3维护 4我的（后台降频判定） */
static void dbEvalFwdIdle(int idle);
static void dbAvatarPauseSync(void);   /* 头像不可见暂停/可见恢复 heat.avatar */
static void dbRestoreOnLeave(void);
static void dbRestoreOnEnter(void);
static void dbChatRender(int scrollBottom);
static void dbHistLayoutSync(int forceBottom); /* Chat 进页滚底同步(32定义) */
static void dbChatStatusRefresh(void);
static int dbChatUserScrolled(id_t sv); /* 锁住:聊天滚动区用户滑动判定 */
static int dbReplyPendingNow(void);
static void dbScrapeSoon(double delay);   /* Muse 后台同步 */
static int g_dbWebVisible;
static int g_dbVoiceState;        /* build263 前移:0空闲 1录音中 2收尾转写 3请求权限(原24) */
static int g_dbHoldPress254;      /* build263 前移:按住说话手指按住中(原24) */
static int g_wuiVoiceOn; /* 网页微信输入栏录音:结果回网页不落原生框 */
static void wuiVoiceResult(const char *text,int send,const char *err);
static int dbRecordingLock263(void) { /* build263 录音中禁左右滑三卡 */
    return g_dbHoldPress254 || g_dbVoiceState == 1 || g_dbVoiceState == 2 || g_dbVoiceState == 3;
}   /* 网页层显示中才不 resign webview 输入法；原生聊天要能收键盘 */
/* build221 视频打开时三卡横滑只留屏幕左右边缘24pt:中间滑不切换,
   边缘仍可滑开/回中间。旧预览与无真流DA弹窗分开记,免一路关闭
   误解锁另一路;35/36b置位清位,本文件手势委托只读。 */
#define DB_VIDEO_EDGE_PAN_W 24.0
static int g_dbVideoPreviewLock; /* 旧控件视频预览打开中 */
static int g_daVideoPopupLock;   /* DA无真流视频弹窗打开计数 */
static int dbVideoEdgeOnlyLock(void) {
    return g_dbVideoPreviewLock || g_daVideoPopupLock > 0;
}
static void dismissKeyboard(void) {
    if (g_museActive && g_dbWebVisible) return;   /* 网页层显示时不误杀 webview 键盘 */
    ceForEachWindow(^(id_t w, void *ctx) { (void)ctx;
        if (respondsTo(w, "endEditing:")) vBool(w, "endEditing:", 1);
    }, NULL);
    if (g_rootView && respondsTo(g_rootView, "endEditing:"))
        vBool(g_rootView, "endEditing:", 1);
}
/* 点空白收键盘：手势挂页面根视图，cancelsTouchesInView=NO 不吞触摸；
   delegate 对 UIControl（按钮/输入框/分段）一律放行不触发，防误触与抢焦点。 */
static void onKeyboardTap(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd; (void)sender;
    g_dbInputWantFocus = 0;   /* 用户主动点空白收键盘:结束后不强弹 */
    dismissKeyboard();
}
static signed char kbShouldReceiveTouch(id_t self, SEL_T cmd, id_t gesture, id_t touch) {
    (void)self; (void)cmd;
    /* ai.quickdragfix 共享委托手势登记表:quick.pan 挂在按钮(UIControl)上,
       quick.absorb 全收第二指,两者必须在此放行;只豁免 bubble 时 pan 触摸
       在 shouldReceiveTouch 阶段被 UIControl 过滤拒掉,拖动永不 began
       (18:03日志 pan began/拖起/水泡0次)。新增共享委托手势必须在此登记,
       与 kbSimultaneous 豁免名单保持一致;收键盘/空白 tap 无名,继续过滤。 */
    if (gesture && respondsTo(gesture, "name")) {
        const char *gn = utf8(m0(gesture, "name"));
        if (gn && strstr(gn, "db.drawer.pan")) {
            if (dbRecordingLock263()) return 0; /* build263 录音禁左右滑:三卡pan不收触摸,按住滑动取消/转文字不受影响 */
            /* build221 视频中:触摸起点不在左右24pt边缘,三卡pan不收触摸,
               中间左右滑归视频控件/进度条,不切换三卡;边缘照常切换。 */
            if (dbVideoEdgeOnlyLock()) {
                if (!touch || !respondsTo(touch, "locationInView:")) return 0;
                CGPoint_t pt = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
                    touch, S("locationInView:"), NULL);
                double sw = screenBounds().size.w;
                if (sw > DB_VIDEO_EDGE_PAN_W * 2.0 &&
                    pt.x > DB_VIDEO_EDGE_PAN_W &&
                    pt.x < sw - DB_VIDEO_EDGE_PAN_W)
                    return 0;
            }
            return 1;
        }
        if (gn && (strstr(gn, "quick.pan") || strstr(gn, "quick.long") || strstr(gn, "db.stack.vpan")))   /* ai.quickbaseline 长按登记放行 ai.db29 堆叠上下滑放行每触摸不落盘日志 */
            return 1;
        if (gn && strstr(gn, "quick.absorb")) return 1;
    }
    id_t v = (touch && respondsTo(touch, "view")) ? m0(touch, "view") : NULL;
    { id_t ev = v;   /* build301 表情禁键盘:手指落表情钮(tag2495)当场清
       手动时刻+焦点意图,按下到抬起之间任何延迟还焦点都过不了手动门,
       点表情绝不唤起输入框;手动点输入框的记时刻逻辑在下方不变 */
      while (ev) {
          long etg = respondsTo(ev, "tag")
              ? ((long (*)(id_t, SEL_T))objc_msgSend)(ev, S("tag")) : 0;
          if (etg == 2495) { g_dbInputManualTapAt = 0; g_dbInputWantFocus = 0; break; }
          ev = respondsTo(ev, "superview") ? m0(ev, "superview") : NULL;
      } }
    { id_t tv = v;   /* kb.manualgate 手动点到可编辑框才记时刻 */
      while (tv) {
          if (isKindOf(tv, "UITextView") || isKindOf(tv, "UITextField")) {
              g_dbInputManualTapAt = CACurrentMediaTime(); break;
          }
          tv = respondsTo(tv, "superview") ? m0(tv, "superview") : NULL;
      } }
    while (v) {
        if (isKindOf(v, "UIControl")) return 0;
        if (C("WKWebView") && isKindOf(v, "WKWebView")) return 0; /* 网页层触摸不被收键盘手势干扰 */
        v = respondsTo(v, "superview") ? m0(v, "superview") : NULL;
    }
    return 1;
}
/* ai.quicknobubble 吸附手势与 pan/滚动/点按同时识别,不互抢 */
static signed char kbSimultaneous(id_t self, SEL_T cmd, id_t g1, id_t g2) {
    (void)self; (void)cmd;
    id_t gs[2] = {g1, g2};
    for (int i = 0; i < 2; i++)
        if (gs[i] && respondsTo(gs[i], "name")) {
            const char *gn = utf8(m0(gs[i], "name"));
            if (gn && (strstr(gn, "db.drawer.pan") || strstr(gn, "db.stack.vpan")))
                return 0; /* ai.db28 横滑锁定独占:抽屉pan不与滚动/按钮/长按同时识别,滑动只滑不触发主功能 ai.db29 堆叠上下滑独占 */
            if (gn && (strstr(gn, "quick.absorb") || strstr(gn, "quick.pan") || strstr(gn, "quick.long")))   /* ai.quickbaseline 长按同时识别 */
                return 1;
        }
    return 0;
}
/* ai.db28 横滑锁定:抽屉pan只在横向占优时才开始,纵向占优直接失败让滚动接管;
   横向一旦开始即独占(见kbSimultaneous),之后上下滑也不串滚动/按钮 */
static signed char kbShouldBegin(id_t self, SEL_T cmd, id_t gesture) {
    (void)self; (void)cmd;
    if (!gesture || !respondsTo(gesture, "name")) return 1;
    const char *gn = utf8(m0(gesture, "name"));
    /* build173 网页层展开后不能滑动输入:三卡pan在musePage上began后
       cancelsTouchesInView取消网页触摸,页面上下滑/点输入框全死。
       网页层显示中三卡手势一律不开始,触摸全归网页。 */
    if (g_dbWebVisible && gn &&
        (strstr(gn, "db.drawer.pan") || strstr(gn, "db.stack.vpan")))
        return 0;
    if (dbRecordingLock263() && gn && strstr(gn, "db.drawer.pan"))
        return 0; /* build263 录音禁左右滑:三卡横滑不开始 */
    if (gn && strstr(gn, "db.stack.vpan")) {
        if (!dbDrawerIsOpen()) return 0; /* ai.db29 未堆叠不抢上下滚动 */
        id_t vview = respondsTo(gesture, "view") ? m0(gesture, "view") : NULL;
        if (!vview || !respondsTo(gesture, "translationInView:")) return 0;
        CGPoint_t vtr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
            gesture, S("translationInView:"), vview);
        return fabs(vtr.y) >= fabs(vtr.x) * 1.2 ? 1 : 0; /* ai.db29 堆叠状态上下滑只滑整个界面 */
    }
    if (!gn || !strstr(gn, "db.drawer.pan")) return 1;
    id_t view = respondsTo(gesture, "view") ? m0(gesture, "view") : NULL;
    if (!view || !respondsTo(gesture, "translationInView:")) return 1;
    CGPoint_t tr = ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        gesture, S("translationInView:"), view);
    CGPoint_t vel = respondsTo(gesture, "velocityInView:")
        ? ((CGPoint_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
              gesture, S("velocityInView:"), view)
        : (CGPoint_t){0, 0};
    if (fabs(tr.y) >= fabs(tr.x))
        return 0; /* build194 纵向不弱于横向即失败让左卡列表滚,斜纵滑不被抽屉pan吞 */
    return fabs(tr.x) > fabs(tr.y) * 1.2 ? 1 : 0; /* build172 横向明显占优才抢,斜纵滑归列表纵滚 */
}
static void installKeyboardTap(id_t view) {
    if (!view || !g_actionTarget) return;
    id_t tapAlloc = m0(K("UITapGestureRecognizer"), "alloc");
    if (!tapAlloc) return;
    id_t tap = ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
        tapAlloc, S("initWithTarget:action:"), g_actionTarget, S("doKeyboardTap:"));
    if (!tap) { v0(tapAlloc, "release"); return; }
    if (tap != tapAlloc) v0(tapAlloc, "release");
    vBool(tap, "setCancelsTouchesInView:", 0);
    v1(tap, "setDelegate:", g_actionTarget);
    v1(view, "addGestureRecognizer:", tap);
    v0(tap, "release");   /* addGestureRecognizer 已 retain */
}
/* 滚动拖动收键盘：interactive 跟手收起 */
static void kbScroll(id_t sv) {
    if (sv && respondsTo(sv, "setKeyboardDismissMode:"))
        v1Long(sv, "setKeyboardDismissMode:", 2);
}
/* 输入框回车键接线：EndOnExit 触发指定处理，returnKeyType 一并设定 */
static void wireReturn(id_t field, const char *sel, long returnKey) {
    if (!field) return;
    v1Long(field, "setReturnKeyType:", returnKey);
    if (g_actionTarget)
        vTarget(field, "addTarget:action:forControlEvents:",
                g_actionTarget, S(sel), 524288UL);  /* EditingDidEndOnExit */
}
static id_t g_rootVCCls;               // 根 VC 子类（布局时跟随窗口铺满全屏）

/* 网格虚拟化复用（2.1）：5 列大图，只建可见+缓冲行 cell 池，后台降采样解码。
   旧版全量建 500 个视图 + 主线程同步解码原图，是卡顿主因。 */
static int gGridActiveGen = 0;
static int gGridTotal = 0;
static int gGridCols = 5;
static double gGridSide = 16.0, gGridGapC = 10.0, gGridCell = 74.0, gGridRad = 16.0, gGridYBase = 8.0;
#define GRID_POOL 120                  /* 2.7六列:20行x6,可见+缓冲 */
typedef struct { id_t box, iv, btn; int idx; int inScroll; double reqAt; int loaded; } GridSlot;
static int gGridWinLo = -1, gGridWinHi = -1;   /* 布局窗口缓存：窗口没变不重排 */
static GridSlot gPool[GRID_POOL];
static int gPoolN = 0;
/* 后台解码队列：2 个 pthread worker，降采样到 cell 像素尺寸，结果回主线程入缓存 */
#define DECODE_Q 256
typedef struct { int idx, gen, prio; char path[MAX_PATH]; double cell, rad; } DecodeReq;   /* prio:1=可见区 0=预取,worker 先解可见 */
static DecodeReq gDQ[DECODE_Q]; static int gDQHead=0, gDQTail=0;
typedef struct { int idx, gen; id_t img; char key[MAX_PATH + 40]; } DecodeDone;
static DecodeDone gDone[DECODE_Q]; static int gDoneN=0;
static int gDecodeStarted=0;
static id_t gDQCondObj;                /* NSCondition，兼作队列锁（Darwin mutex 不能零初始化） */
static void dqLock(void) { if (gDQCondObj) v0(gDQCondObj, "lock"); }
static void dqUnlock(void) { if (gDQCondObj) v0(gDQCondObj, "unlock"); }
static id_t gPackSubLabel[32];         /* 包行副标题弱引用，切包原地更新不重建 */
static id_t gPackCard[32];
static id_t g_scene;                   /* 当前 UIWindowScene */
static id_t g_mainWindow;              /* 主窗口（scene 后连上时补绑） */
static int g_uiBuilt = 0;

/* ==================== 4.5 Bundle ID 清单（仅公开/私有只读接口，无逃逸） ====================
   来源分三类：
     SELF  — 本应用 [[NSBundle mainBundle] bundleIdentifier]
     API   — LSApplicationWorkspace（系统私有只读接口，动态查找，不链接 framework）
     PROBE — UIApplication canOpenURL: + Info.plist 的 LSApplicationQueriesSchemes 白名单
   没有任何代码去访问其他 App 的容器目录，也不会读取文件内容。
==================================================================================== */

typedef struct { const char *scheme; const char *bid; const char *name; } Probe_t;

static const Probe_t kProbes[] = {
    {"weixin://",           "com.tencent.xin",             "微信"},
    {"alipay://",           "com.alipay.iphoneclient",     "支付宝"},
    {"taobao://",           "com.taobao.taobao4iphone",    "淘宝"},
    {"tmall://",            "com.taobao.tmall",            "天猫"},
    {"mqq://",              "com.tencent.mqq",             "QQ"},
    {"sinaweibo://",        "com.sina.weibo",              "微博"},
    {"snssdk1128://",       "com.ss.iphone.ugc.Aweme",     "抖音"},
    {"xhsdiscover://",      "com.xingin.discover",         "小红书"},
    {"zhihu://",            "com.zhihu.iphone",            "知乎"},
    {"bilibili://",         "tv.danmaku.bilianime",        "哔哩哔哩"},
    {"orpheus://",          "com.netease.cloudmusic",      "网易云音乐"},
    {"qqmusic://",          "com.tencent.QQMusic",         "QQ音乐"},
    {"iqiyi://",            "com.qiyi.video",              "爱奇艺"},
    {"tenvideo://",         "com.tencent.live4iphone",     "腾讯视频"},
    {"youku://",            "com.youku.iphone",            "优酷"},
    {"imeituan://",         "com.meituan.imeituan",        "美团"},
    {"dianping://",         "com.dianping.dpscope",        "大众点评"},
    {"eleme://",            "me.ele.ios.eleme",            "饿了么"},
    {"openapp.jdmobile://", "com.360buy.jdmobile",         "京东"},
    {"pinduoduo://",        "com.xunmeng.pinduoduo",       "拼多多"},
    {"cn12306://",          "com.12306.railway360",        "铁路12306"},
    {"ctrip://",            "com.ctrip.tour",              "携程旅行"},
    {"diditaxi://",         "com.xiaojukeji.didi",         "滴滴出行"},
    {"dingtalk://",         "com.laiwang.DingTalk",        "钉钉"},
    {"wxwork://",           "com.tencent.ww",              "企业微信"},
    {"lark://",             "com.bytedance.ee.lark",       "飞书"},
    {"douban://",           "com.douban.frodo",            "豆瓣"},
    {"kwai://",             "com.jiangjia.gif",            "快手"},
    {"snssdk141://",        "com.ss.iphone.article.News",  "今日头条"},
    {"iting://",            "com.ximalaya.ting.Ximalaya",  "喜马拉雅"},
    {"baidumap://",         "com.baidu.map",               "百度地图"},
    {"iosamap://",          "com.autonavi.amap",           "高德地图"},
    {"qqmap://",            "com.tencent.map",             "腾讯地图"},
    {"mqqbrowser://",       "com.tencent.mttlite",         "QQ浏览器"},
    {"ucweb://",            "com.ucweb.iphone.lowversion", "UC浏览器"},
    {"newsapp://",          "com.tencent.news",            "腾讯新闻"},
    {"youdaonote://",       "com.youdao.note",             "有道云笔记"},
    {"baidunetdisk://",     "com.baidu.netdisk",           "百度网盘"},
    {"thunder://",          "com.xunlei.mvideo",          "迅雷"},
    {"wps://",              "com.kingsoft.wpsoffice",      "WPS Office"},
    {"mfw://",              "com.mfw.roadbook",            "马蜂窝"},
    {"qunariphone://",      "com.Qunar.QunarApp",          "去哪儿旅行"},
};

static void ceCopyUtf8(char *dst, size_t cap, const char *src) {
    if (!dst || cap == 0) return;
    if (!src) src = "";
    size_t n = strlen(src);
    if (n >= cap) {
        n = cap - 1;
        while (n > 0 && ((unsigned char)src[n] & 0xC0) == 0x80) n--;
    }
    memcpy(dst, src, n); dst[n] = 0;
}
/* 逐字节查找：二进制 plist 里有 0x00，不能用 strstr */
static int readFileBytes(const char *path, char *buf, size_t cap) {
    int fd = open(path, 0, 0);
    if (fd < 0) return -1;
    long n = 0;
    while ((size_t)n < cap - 1) {
        long r = read(fd, buf + n, cap - 1 - (size_t)n);
        if (r <= 0) break;
        n += r;
    }
    close(fd);
    if (n <= 0) return -1;
    buf[n] = 0;
    return (int)n;
}

/* 在 key 后的一段窗口里抓出第一个合法 bundle id（二进制 plist 用的是 ASCII key + ASCII string） */
/* 从一个数据容器目录反推 bundle id：偏好文件名 → 容器 metadata → 启动快照目录名 → iTunesMetadata */
/* 扫描数据容器根目录。沙盒正常时这里会被直接拒绝（返回 nil），自动落到降级路径；
   只有在系统已解除沙盒限制的环境里才会真正列出全部容器。
   这一段只做「按路径读目录 + 读 plist 取标识」，不含任何 exploit / 提权步骤。 */
/* 私有只读接口：LSApplicationWorkspace。iOS 对普通签名 App 通常只回本应用或空数组，
   但有返回就收到，不做任何进一步取数。 */
/* 公开接口：canOpenURL: 探测。只会返回 YES/NO，拿不到对方任何数据。 */
/* 原 ID 清单写文件入口已删除(2026-12-27):全仓无调用方的死代码;
   其 SELF/API/ESC/PROBE 收集链保留待后续清理(build 有 -Wno-unused-function)。 */
