/* ===== 移植C:36 日志/相册/相机/文件页保留,tag 分发改新核心
   (清除当前/左卡行/网页版2222-2223/预览组/开关胶囊);版本保留 2.6.6 ===== */

/* ---------- 日志导出（我的页入口，脱敏） ---------- */
static int dbLogContainsCI(const char *s, long len, const char *key) {
    long kn = (long)strlen(key);
    if (kn == 0 || kn > len) return 0;
    for (long i = 0; i + kn <= len; i++) {
        long j = 0;
        while (j < kn) {
            char a = s[i + j], b = key[j];
            if (a >= 'A' && a <= 'Z') a = (char)(a + 32);
            if (b >= 'A' && b <= 'Z') b = (char)(b + 32);
            if (a != b) break;
            j++;
        }
        if (j == kn) return 1;
    }
    return 0;
}
/* 整行查关键字(不限前 1000 字节):关键字在超长行尾部也整行脱敏。
   中文关键字非 ASCII 字节原样比对,大小写只折 ASCII。 */
static int dbLogLineSensitiveN(const char *s, long len) {
    const char *keys[] = { "cookie", "token", "password", "passwd", "secret",
                           "authorization", "bearer", "api-key", "apikey",
                           "session", "sk-", "socks5",
                           "密码", "密钥", "ss://", "vmess://",
                           "vless://", "trojan://", "hysteria2://", "tuic://",
                           "订阅链接", NULL };
    if (!s || len <= 0) return 0;
    for (int i = 0; keys[i]; i++)
        if (dbLogContainsCI(s, len, keys[i])) return 1;
    /* auth 单独判:auth= / auth: / auth 空格才算,author 不误伤 */
    for (long i = 0; i + 4 <= len; i++) {
        char a = s[i], b = s[i + 1], c = s[i + 2], d = s[i + 3];
        if (a >= 'A' && a <= 'Z') a = (char)(a + 32);
        if (b >= 'A' && b <= 'Z') b = (char)(b + 32);
        if (c >= 'A' && c <= 'Z') c = (char)(c + 32);
        if (d >= 'A' && d <= 'Z') d = (char)(d + 32);
        if (a == 'a' && b == 'u' && c == 't' && d == 'h' &&
            (i + 4 == len || s[i + 4] == '=' || s[i + 4] == ':' ||
             s[i + 4] == ' ' || s[i + 4] == '\t' || s[i + 4] == '"' ||
             s[i + 4] == '\''))
            return 1;
    }
    /* JWT 头 eyJ 大小写敏感(base64 的 {" ),不折大小写防误伤普通词 */
    for (long i = 0; i + 3 <= len; i++)
        if (s[i] == 'e' && s[i + 1] == 'y' && s[i + 2] == 'J') return 1;
    /* 代理凭据 user:pass@: @ 前同段(无空格/引号)里有冒号且冒号不在段首;
       http://host:8080/path 无 @ 不误伤,邮箱无冒号不误伤 */
    for (long i = 0; i < len; i++) {
        if (s[i] != '@' || i + 1 >= len) continue;
        long j = i - 1;
        while (j >= 0 && s[j] != ' ' && s[j] != '\t' && s[j] != '"' &&
               s[j] != '\'' && s[j] != '<' && s[j] != '(')
            j--;
        for (long k = j + 2; k < i; k++)
            if (s[k] == ':' && k + 1 < i) return 1;
    }
    return 0;
}
static void dbLogWrite(FILE *fp, const char *fmt, ...) {
    char buf[8192];
    va_list_t ap; __builtin_va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    __builtin_va_end(ap);
    fwrite(buf, 1, strlen(buf), fp);
}
/* 尾部导出:切 tail 字节后先跳到下一行(残行可能正是敏感行后半,
   整段丢弃),再逐行整行查关键字脱敏;输出每行仍截 1000 字节 */
static void dbLogWriteTail(FILE *fp, const char *text, long total, long tail) {
    if (!text || total <= 0) return;
    const char *q = text;
    long remain = total;
    if (total > tail) {
        q = text + total - tail; remain = tail;
        const char *eol = (const char *)memchr(q, '\n', (size_t)remain);
        if (!eol) return;
        remain -= (long)(eol - q) + 1;
        q = eol + 1;
    }
    while (remain > 0) {
        const char *eol = (const char *)memchr(q, '\n', (size_t)remain);
        long len = eol ? (long)(eol - q) : remain;
        if (dbLogLineSensitiveN(q, len)) dbLogWrite(fp, "[已脱敏]\n");
        else {
            char line[1024];
            long cn = len > 1000 ? 1000 : len;
            memcpy(line, q, (size_t)cn); line[cn] = 0;
            dbLogWrite(fp, "%s\n", line);
        }
        if (!eol) break;
        remain -= len + 1;
        q = eol + 1;
    }
}
/* 只读文件尾部 tail 字节(seek 到尾部),不整文件读入内存;
   seek 进中间时首段残行由 dbLogWriteTail 跳过。header 非空且文件
   非空才打(同旧版 prev/crash 口径)。 */
static void dbLogWriteFileTail(FILE *fp, const char *path, long tail,
                               const char *header) {
    FILE *in = fopen(path, "rb");
    if (!in) return;
    long size = 0;
    if (fseek(in, 0, SEEK_END) == 0) size = ftell(in);
    if (size <= 0) { fclose(in); return; }
    long want = size > tail ? tail : size;
    if (fseek(in, size - want, SEEK_SET) != 0) { fclose(in); return; }
    char *buf = (char *)malloc((size_t)want);
    if (!buf) { fclose(in); return; }
    long got = (long)fread(buf, 1, (size_t)want, in);
    fclose(in);
    if (got > 0) {
        if (header) dbLogWrite(fp, "%s", header);
        /* 截断读入时传 want-1 触发残行跳过;整文件读入不跳首行 */
        dbLogWriteTail(fp, buf, got, size > tail && got > 1 ? got - 1 : got);
    }
    free(buf);
}
/* build404:日志生成抽出供上传 GitHub 复用;uiState 为网页界面
   状态(屏/标签/主题/AI,不含输入内容),逐行同一套脱敏。 */
static int appLogWriteTo(char *pathOut, size_t pathCap,
                         const char *uiState) {
    char dir[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/exports", g_root);
    dbMkdirs(dir);
    id_t dfmt = m0(m0(K("NSDateFormatter"), "alloc"), "init");
    v1(dfmt, "setDateFormat:", ns("yyyyMMdd-HHmmss"));
    id_t stamp = m1(dfmt, "stringFromDate:", m0(K("NSDate"), "date"));
    char path[MAX_PATH];
    snprintf(path, sizeof(path), "%s/idiconstudio-log-%s.txt", dir,
             stamp ? utf8(stamp) : "now");
    if (pathOut && pathCap) snprintf(pathOut, pathCap, "%s", path);
    FILE *fp = fopen(path, "w");
    if (!fp) {
        showNotice("日志导出失败", "写不进 exports 目录。", 0);
        return 0;
    }
    id_t bundle = m0(K("NSBundle"), "mainBundle");
    id_t info = bundle ? m0(bundle, "infoDictionary") : NULL;
    const char *ver = "2.2", *build = "";
    if (info) {
        id_t v = m1(info, "objectForKey:", ns("CFBundleShortVersionString"));
        id_t b = m1(info, "objectForKey:", ns("CFBundleVersion"));
        if (v) ver = utf8(v);
        if (b) build = utf8(b);
    }
    id_t dev = m0(K("UIDevice"), "currentDevice");
    const char *model = dev ? utf8(m0(dev, "model")) : "";
    const char *sysv = dev ? utf8(m0(dev, "systemVersion")) : "";
    dbLogWrite(fp, "IDIconStudio 日志导出\n版本 %s (%s)\n设备 %s iOS %s\n",
            ver, build, model ? model : "", sysv ? sysv : "");
    if (uiState && uiState[0]) {
        dbLogWrite(fp, "界面状态 ");
        dbLogWriteTail(fp, uiState, (long)strlen(uiState),
                       (long)strlen(uiState));
    }
    dbLogWrite(fp, "当前AI %s 登录态 %d（-1未确认 0未登录 1已登录）\n",
            aiCurName(), g_dbLoggedIn);
    dbLogWrite(fp, "生成态 %d 发送阶段 %d\n", g_dbGen, g_dbSendPhase);
    dbLogWrite(fp, "当前对话 %s\n",
            dbLogLineSensitiveN(g_dbCurTitle, (long)strlen(g_dbCurTitle))
                ? "[已脱敏]" : g_dbCurTitle);
    dbLogWrite(fp, "\n--- 发送诊断 ---\n");
    if (g_dbSendDiag[0])   /* 诊断逐行走同一套脱敏,不整段直写 */
        dbLogWriteTail(fp, g_dbSendDiag, (long)strlen(g_dbSendDiag),
                       (long)strlen(g_dbSendDiag));
    else dbLogWrite(fp, "（暂无）\n");
    dbLogWrite(fp, "\n--- 内存环日志（最近1024条，分级T/I/W/E，已脱敏）---\n");
    { /* 环段写入时脱敏在 02(旧模式),导出时捕获后用本文件新模式
         二次逐行脱敏(session/sk-/eyJ/代理凭据等),与文件段同口径 */
      extern FILE *tmpfile(void);
      FILE *tf = tmpfile();
      if (tf) {
          ceLogRingWrite(tf);
          long sz = fseek(tf, 0, SEEK_END) == 0 ? ftell(tf) : 0;
          if (sz > 0 && fseek(tf, 0, SEEK_SET) == 0) {
              char *rb = (char *)malloc((size_t)sz);
              long got = rb ? (long)fread(rb, 1, (size_t)sz, tf) : 0;
              if (got > 0) dbLogWriteTail(fp, rb, got, got);
              free(rb);
          }
          fclose(tf);
      } else dbLogWrite(fp, "（环日志捕获失败，未导出）\n");
    }
    dbLogWrite(fp, "\n--- 运行日志（尾部，敏感行已脱敏）---\n");
    { char lp[MAX_PATH];
      snprintf(lp, sizeof(lp), "%s/Documents/exports/app-log.txt", g_root);
      dbLogWriteFileTail(fp, lp, 120000, NULL); }
    { char cd321[MAX_PATH]; /* build321 导出附最近Muse诊断段 */
      snprintf(cd321, sizeof(cd321), "%s/Documents/exports/claude-diag.txt", g_root);
      dbLogWriteFileTail(fp, cd321, 60000,
          "\n--- Muse诊断段 build321（持久落盘，不被刷掉）---\n"); }
    { char pp[MAX_PATH];
      snprintf(pp, sizeof(pp), "%s/Documents/exports/prev-run.log", g_root);
      dbLogWriteFileTail(fp, pp, 8000,
          "\n--- 上次运行轨迹 prev-run（尾部，敏感行已脱敏）---\n"); }
    { char crumb[MAX_PATH];
      snprintf(crumb, sizeof(crumb), "%s/Documents/exports/crash-crumb.txt",
               g_root);
      dbLogWriteFileTail(fp, crumb, 8000,
          "\n--- 崩溃面包屑（尾部，敏感行已脱敏）---\n"); }
    fclose(fp);
    return 1;
}
static void appLogExport(void) {
    char path[MAX_PATH];
    if (appLogWriteTo(path, sizeof(path), NULL)) {
        id_t p = ns(path);
        discSharePaths(&p, 1);
    }
}
/* ---------- 相册/文件选择 ---------- */
static int g_phDest;   /* 相册结果去向:0=Muse托盘 5=Dock工具 6/7=抠图 8=更换背景 */
static CtlCard g_phCtl; static id_t g_phPickerVC;   /* 照片独立控件状态 */
#define PH_TAG_CLOSE 24730
/* 自有照片/精选集分段(01:13用户定):盖住系统分段,点按透传,
   选中高光由卡片旁路手势观察同步(不拦截系统点按) */
static id_t g_phSegHi, g_phSegLab[2];
static double g_phSegX, g_phSegY, g_phSegW, g_phSegH;   /* 卡片坐标 */
static void phCtlClose(void) {
    if (!g_phCtl.mask) return;
    id_t mask = g_phCtl.mask, card = g_phCtl.card, picker = g_phPickerVC;
    memset(&g_phCtl, 0, sizeof(g_phCtl)); g_phPickerVC = NULL;
    g_phSegHi = NULL; g_phSegLab[0] = NULL; g_phSegLab[1] = NULL;
    if (picker) {
        if (respondsTo(picker, "willMoveToParentViewController:"))
            v1(picker, "willMoveToParentViewController:", NULL);
        id_t pv = m0(picker, "view");
        if (pv) v0(pv, "removeFromSuperview");
        if (respondsTo(picker, "removeFromParentViewController"))
            v0(picker, "removeFromParentViewController");
        v0(picker, "release");
    }
    dismissModal(mask, card, dbQuickToolAnchor(0));
    crumbLog("照片控件关闭 系统组件在控件里不全屏");
}
static void dbOpenPhotoPickerEx(int mode, int limit, int dest) {   /* 0图+视频 1只图 2只视频 */
    if (dest == 0) dbContainerPause(1);   /* 选图暂停容器计时 */
    id_t cfgCls = K("PHPickerConfiguration");
    id_t pickerCls = K("PHPickerViewController");
    if (!cfgCls || !pickerCls) {
        showNotice("相册打不开", "系统相册组件不可用。", 2);
        if (dest == 0) dbContainerPause(0);
        return;
    }
    id_t cfg = m0(m0(cfgCls, "alloc"), "init");
    if (cfg && respondsTo(cfg, "setSelectionLimit:"))
        mLong(cfg, "setSelectionLimit:", limit > 0 ? limit : 10); /* bugfix.tray10 */
    id_t filterCls = K("PHPickerFilter");
    if (cfg && filterCls && respondsTo(cfg, "setFilter:")) {
        id_t f = mode == 1 ? m0(filterCls, "imagesFilter")
               : mode == 2 ? m0(filterCls, "videosFilter")
                            : m0(filterCls, "anyFilterMatchingSubfilters:");
        if (mode == 0 && filterCls) {
            id_t imgs = m0(filterCls, "imagesFilter");
            id_t vids = m0(filterCls, "videosFilter");
            id_t arr = imgs && vids
                ? ((id_t (*)(id_t, SEL_T, id_t, ...))objc_msgSend) /* build214 真variadic只定参first */(
                      K("NSArray"), S("arrayWithObjects:"), imgs, vids, NULL)
                : NULL;
            f = arr ? m1(filterCls, "anyFilterMatchingSubfilters:", arr)
                    : imgs;
        }
        if (f) v1(cfg, "setFilter:", f);
    }
    id_t picker = ((id_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(pickerCls, "alloc"), S("initWithConfiguration:"), cfg);
    if (!picker) {
        showNotice("相册打不开", "相册选择器创建失败。", 2);
        if (dest == 0) dbContainerPause(0);
        return;
    }
    if (g_actionTarget && respondsTo(picker, "setDelegate:"))
        v1(picker, "setDelegate:", g_actionTarget);
    g_pickMode = 7; g_phDest = dest;
    crumbLog("打开相册 mode=%d limit=%d dest=%d", mode, limit, dest);
    /* build401 系统相册原生全屏 sheet 正常弹出,不再嵌入网页卡片
       (嵌入致几何错乱/分段重复/自有红X绿勾重影);取消/确认走系统
       自带按钮,delegate onPhPicked 收口 dismiss+恢复容器暂停 */
    if (respondsTo(picker, "setModalPresentationStyle:"))
        v1Long(picker, "setModalPresentationStyle:", 0); /* fullScreen */
    { id_t host = dbRootVC();
      if (host) vPresent(host, "presentViewController:animated:completion:", picker, 1); }
}
static void dbOpenPhotoPicker(int mode) { int rem = DB_TRAY_MAX - g_dbTrayN; if (rem <= 0) { showNotice("附件太多了", "附件最多 10 个，已暂存 10/10，先发送或删掉几个。", 2); return; } dbOpenPhotoPickerEx(mode, rem, 0); } /* bugfix.tray10 扣已有 */
static void fileThumbApplyPending(void);
static int g_docPaused;   /* 全屏文件选择器那次暂停,回调收口恢复(见 fileCtlPickedClose) */
static id_t g_docPicker;  /* retain 的全屏选择器,看门狗判是否已消失 */
static id_t g_docWatchStub;
static void dbDocWatchSchedule(void) {
    if (!g_actionTarget) return;
    if (!g_docWatchStub) {
        g_docWatchStub = initFrame(C("UIView"), RECT(0, 0, 1, 1));
        if (!g_docWatchStub) return;
        mLong(g_docWatchStub, "setTag:", 2341);
        v0(g_docWatchStub, "retain");
    }
    ((void (*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
        g_actionTarget, S("performSelector:withObject:afterDelay:"),
        S("doMuse:"), g_docWatchStub, 1.0);
}
/* 15 onPickedURLs 空 urls 早退不经收口、下拉关闭无回调时兜底:
   选择器已不在呈现且 pause 未恢复 -> 在此恢复,不永久暂停容器 */
static void dbDocPauseWatch(void) {
    if (!g_docPaused) return;
    id_t presenting = g_docPicker ? m0(g_docPicker, "presentingViewController") : NULL;
    if (presenting) { dbDocWatchSchedule(); return; }
    crumbLog("文件选择器已消失但pause未恢复,看门狗兜底恢复");
    g_docPaused = 0;
    dbContainerPause(0);
    if (g_pickMode == 7) g_pickMode = 0;
    if (g_docPicker) { v0(g_docPicker, "release"); g_docPicker = NULL; }
}
static void dbOpenDocPicker(void) {
    dbContainerPause(1);
    id_t cls = K("UIDocumentPickerViewController");
    if (!cls) {
        showNotice("文件选择打不开", "系统文件组件不可用。", 2);
        dbContainerPause(0);
        return;
    }
    /* P4:UTType 口径(ceDocPicker),asCopy 复制进沙盒 */
    static const char *const kDocTypes[] = { "public.item", "public.data" };
    id_t picker = ceDocPicker(kDocTypes, 2);
    crumbLog("文件选择器创建 via=uttype-asCopy picker=%d", picker ? 1 : 0);
    if (!picker) {
        showNotice("文件选择打不开", "文件选择器创建失败。", 2);
        dbContainerPause(0);
        return;
    }
    if (respondsTo(picker, "setAllowsMultipleSelection:"))
        vBool(picker, "setAllowsMultipleSelection:", 1);
    if (g_actionTarget && respondsTo(picker, "setDelegate:"))
        v1(picker, "setDelegate:", g_actionTarget);
    g_pickMode = 7;
    { id_t host = dbRootVC();
      if (!host) {
          showNotice("文件选择打不开", "没有活动窗口，稍后再试。", 2);
          dbContainerPause(0);
          return;
      }
      if (respondsTo(picker, "popoverPresentationController")) {
          id_t pop = m0(picker, "popoverPresentationController");
          if (pop && respondsTo(pop, "setSourceView:"))
              v1(pop, "setSourceView:", m0(host, "view"));
      }
      g_docPaused = 1;   /* 已呈现:选完/取消回调经 fileCtlPickedClose 恢复 */
      if (g_docPicker) v0(g_docPicker, "release");
      g_docPicker = m0(picker, "retain");
      vPresent(host, "presentViewController:animated:completion:", picker, 1);
      dbDocWatchSchedule(); }
}
extern id_t UIImageJPEGRepresentation(id_t img, double quality);
/* 相机(附件抽屉第一行):拍照/录像进托盘,与相册同一暂存路 */
static void onCameraPicked(id_t self, SEL_T cmd, id_t picker, id_t info) {
    (void)self; (void)cmd;
    dbContainerPause(0);   /* 入口先恢复,后面所有早退都不漏(同 onPhPicked) */
    crumbLog("onCameraPicked 入口");
    if (picker) vDismiss(picker);   /* 两参 dismiss 走 vDismiss,同相册防崩 */
    if (!info) return;
    id_t mediaURL = respondsTo(info, "objectForKey:")
        ? m1(info, "objectForKey:", ns("UIImagePickerControllerMediaURL")) : NULL;
    if (mediaURL) { musePickedURL(mediaURL); return; }   /* 录像 */
    id_t img = m1(info, "objectForKey:", ns("UIImagePickerControllerOriginalImage"));
    if (!img) return;
    id_t data = UIImageJPEGRepresentation(img, 0.85);
    if (!data) { showNotice("照片读不出来", "再拍一次试试。", 0); return; }
    char dir[MAX_PATH], dst[MAX_PATH];
    snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
    dbMkdirs(dir);
    snprintf(dst, sizeof(dst), "%s/camera-%ld.jpg", dir,
             (long)(dbNow() * 1000.0) % 100000000L);
    if (!m2(data, "writeToFile:atomically:", ns(dst), (id_t)1)) {
        showNotice("照片存不下来", "再拍一次试试。", 0);
        return;
    }
    musePickedURL(m1(K("NSURL"), "fileURLWithPath:", ns(dst)));
}
static void onCameraCancel(id_t self, SEL_T cmd, id_t picker) {
    (void)self; (void)cmd;
    dbContainerPause(0);
    crumbLog("onCameraCancel");
    if (picker) vDismiss(picker);
}
static void onPhPicked(id_t self, SEL_T cmd, id_t picker, id_t results) {
    (void)self; (void)cmd;
    if (g_phDest == 0) dbContainerPause(0);   /* 选完恢复,重计2秒 */
    crumbLog("onPhPicked 入口 n=%lu", results ? countOf(results) : 0UL);
    /* dismiss 是 (BOOL, completion) 两参：vBool 只传一参会让 completion
       寄存器是垃圾值，UIKit 关闭动画结束回调它即崩（确认/取消都崩）。
       必须走 vDismiss 传 NULL completion。 */
    if (g_phCtl.mask && picker == g_phPickerVC) phCtlClose();
    else if (picker) vDismiss(picker);
    crumbLog("onPhPicked dismiss已发出");
    unsigned long n = results ? countOf(results) : 0;
    int phDest = g_phDest; g_phDest = 0;   /* Dock选图回Dock工具,其余进Claude托盘 */
    if (n == 0) return;
    for (unsigned long i = 0; i < n; i++) {
        id_t r = atIndex(results, i);
        id_t prov = r && respondsTo(r, "itemProvider")
                  ? m0(r, "itemProvider") : NULL;
        if (!prov) continue;
        const char *types[2] = { "public.movie", "public.image" };
        int handled = 0;
        for (int ti = 0; ti < 2 && !handled; ti++) {
            id_t typeId = ns(types[ti]);
            int has = respondsTo(prov, "hasItemConformingToTypeIdentifier:")
                ? ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
                      prov, S("hasItemConformingToTypeIdentifier:"), typeId)
                : 0;
            if (!has) continue;
            handled = 1;
            void (^handler)(id_t, id_t) = ^(id_t url, id_t err) {
                (void)err;
                if (!url) return;
                const char *p = utf8(m0(url, "path"));
                if (!p) return;
                /* loadFileRepresentation 临时文件回调返回即删，必须同步复制 */
                char dir[MAX_PATH], dst[MAX_PATH];
                snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
                dbMkdirs(dir);
                const char *bn = strrchr(p, '/');
                snprintf(dst, sizeof(dst), "%s/ph-%ld-%s", dir,
                         (long)(dbNow() * 1000.0) % 100000000L,
                         bn ? bn + 1 : "photo.jpg");
                if (copyFileBytes(p, dst) <= 0) {
                    crumbLog("onPhPicked 同步复制失败");
                    return;
                }
                char *pc = dbDup(dst);
                id_t mq = m0(K("NSOperationQueue"), "mainQueue");
                void (^work)(void) = ^(void) {
                    id_t fu = m1(K("NSURL"), "fileURLWithPath:", ns(pc));
                    if (phDest == 6 || phDest == 7) cutPickedURL(fu, phDest); else if (phDest == 8) bgPickedURL(fu); else musePickedURL(fu);
                    free(pc);
                };
                if (mq) ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
                            mq, S("addOperationWithBlock:"),
                            _Block_copy(work));
                else { id_t fu = m1(K("NSURL"), "fileURLWithPath:", ns(pc));
                       if (phDest == 6 || phDest == 7) cutPickedURL(fu, phDest); else if (phDest == 8) bgPickedURL(fu); else musePickedURL(fu);
                       free(pc); }
            };
            crumbLog("onPhPicked loadFileRepresentation i=%lu ti=%d", i, ti);
            ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
                prov, S("loadFileRepresentationForTypeIdentifier:"
                        "completionHandler:"), typeId,
                _Block_copy(handler));
        }
    }
}
/* ---------- 参考图气泡直读相册(2026-12-25 用户定) ----------
   点「参考图」不调用系统相册弹窗(PHPicker),PhotoKit 直接读取相册最近照片,
   单独气泡从参考图按钮向上延伸展开(类似输入框展开:窗口与按钮连成一体,
   玻璃块下伸一小块收窄成人字小尖角对准按钮,无间隙无独立尾巴);
   点按切换选择(再点取消,不需长按),点✅进托盘。
   照片/精选集切换(2026-12-25 23:15用户定,系统相册功能):照片=全部照片,
   精选集=智能相册+用户相册列表,点相册进其照片;切换不丢已选(按
   localIdentifier 认同一张),✅只留图标液态玻璃无蓝底。
   直读相册需读权限:首次点按系统会弹一次权限询问(不是相册弹窗),授权后
   不再弹;有限授权只显示已授权照片。附件抽屉「添加照片」仍走系统相册不变。 */
/* 照片加载不完根因(2026-12-26 01:06用户截图):旧版 fetchLimit=96 硬上限
   且无滚动续载,超过96张永远看不到;精选集内同路。改全量 fetch 不设
   fetchLimit,PHFetchResult 全量保留(懒加载),网格虚拟窗口只渲染可见
   行±缓冲(REF_BUBBLE_MAX 格),滚动到边续载下一窗,能滚完全部照片;
   照片页/精选集内照片同路,已选按 localIdentifier 存不随窗口丢。 */
#define REF_BUBBLE_MAX 96   /* 虚拟窗口格数,不是照片上限 */
#define REF_CELL_TAG0 248000L
static id_t g_refMask, g_refCard, g_refAnchorBtn, g_refTitleLab, g_refConfirmBtn;
static id_t g_refSegPhoto, g_refSegColl, g_refScroll, g_refHeadLab;
static id_t g_refPillHit;   /* 小尖命中区指针:tag会被newTap(24702)覆盖,不能靠987011标记找回 */
static id_t g_refResult;    /* PHFetchResult 全量保留,atIndex 懒取 */
static int g_refTotal;      /* 当前照片页/精选集内照片总数(无上限) */
static int g_refWinStart, g_refWinN;   /* 当前窗口起始绝对下标/格数 */
static id_t g_refAssets[REF_BUBBLE_MAX];
static id_t g_refCells[REF_BUBBLE_MAX];
static id_t g_refBadges[REF_BUBBLE_MAX];
static id_t g_refRings[REF_BUBBLE_MAX];
#define REF_COLL_MAX 256
static id_t g_refColls[REF_COLL_MAX];
static char g_refCollNames[REF_COLL_MAX][96];
static int g_refCollCounts[REF_COLL_MAX], g_refCollN;
static id_t g_refSelAssets[DB_TRAY_MAX];   /* 已选按资产存,切照片/精选集不丢 */
static int g_refSelN, g_refLimit;
static int g_refMode;        /* 0照片 1精选集列表 2精选集内照片 */
static long g_refAuth;
static double g_refCardW, g_refBodyH;
static char g_refAlbumName[96];
static int g_refGen, g_refPaused, g_refBusy;
static id_t g_refConfirmAssets[DB_TRAY_MAX];
static int g_refConfirmN, g_refConfirmIdx, g_refConfirmFail;
static void refBubbleClose(void);
static void refConfirmNext(void);
static void refMain(void (^work)(void)) {
    id_t mq = m0(K("NSOperationQueue"), "mainQueue");
    if (mq) {
        void *cp = _Block_copy(work);
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(
            mq, S("addOperationWithBlock:"), cp);
        _Block_release(cp);
    } else work();
}
static const char *refAssetId(id_t a) {
    return (a && respondsTo(a, "localIdentifier"))
         ? utf8(m0(a, "localIdentifier")) : "";
}
static int refSelOrderSlot(int slot) {
    if (slot < 0 || slot >= g_refWinN) return 0;
    const char *id = refAssetId(g_refAssets[slot]);
    if (!id[0]) return 0;
    for (int i = 0; i < g_refSelN; i++)
        if (!strcmp(refAssetId(g_refSelAssets[i]), id)) return i + 1;
    return 0;
}
static void refSelClear(void) {
    for (int i = 0; i < g_refSelN; i++)
        if (g_refSelAssets[i]) { v0(g_refSelAssets[i], "release");
                                 g_refSelAssets[i] = NULL; }
    g_refSelN = 0;
}
static void refCollClear(void) {
    for (int i = 0; i < g_refCollN; i++)
        if (g_refColls[i]) { v0(g_refColls[i], "release"); g_refColls[i] = NULL; }
    g_refCollN = 0;
}
static void refSegRefresh(void) {
    int coll = g_refMode != 0;
    /* 照片/精选集按钮液态无蓝底(2026-12-25 23:16用户定):两态都普通
       glassButtonConfiguration(baseBackgroundColor 置空),选中墨字全显、
       未选灰字半透,不用深蓝实心底区分 */
    if (g_refSegPhoto) {
        if (!glassBtnConfig(g_refSegPhoto, "照片", 13.5, coll ? 0.10 : 0.36,
                            0, coll ? ceMuted() : ceInk(),
                            coll ? ceMuted() : ceInk()))
            { btnRetitle(g_refSegPhoto, "照片");
              applyLiquidGlass(g_refSegPhoto, 17.0, NULL); /* 浮层钮液态回退 */
              mCN(g_refSegPhoto, "setTitleColor:forState:", coll ? ceMuted() : ceInk(), 0); } /* legacy.refseg 毛玻璃回退 */
        mD(g_refSegPhoto, "setAlpha:", coll ? 0.55 : 1.0);
    }
    if (g_refSegColl) {
        if (!glassBtnConfig(g_refSegColl, "精选集", 13.5, coll ? 0.36 : 0.10,
                            0, coll ? ceInk() : ceMuted(),
                            coll ? ceInk() : ceMuted()))
            { btnRetitle(g_refSegColl, "精选集");
              applyLiquidGlass(g_refSegColl, 17.0, NULL);
              mCN(g_refSegColl, "setTitleColor:forState:", coll ? ceInk() : ceMuted(), 0); } /* legacy.refseg 毛玻璃回退 */
        mD(g_refSegColl, "setAlpha:", coll ? 1.0 : 0.55);
    }
    if (g_refHeadLab)
        v1(g_refHeadLab, "setText:",
           ns(g_refMode == 2 && g_refAlbumName[0] ? g_refAlbumName : "图片"));
}
static void refBubbleRefresh(void) {
    for (int i = 0; i < g_refWinN; i++) {
        int ord = refSelOrderSlot(i);
        if (g_refBadges[i]) {
            vBool(g_refBadges[i], "setHidden:", ord == 0);
            if (ord) { char t[8]; snprintf(t, sizeof(t), "%d", ord);
                       v1(g_refBadges[i], "setText:", ns(t)); }
        }
        if (g_refRings[i]) vBool(g_refRings[i], "setHidden:", ord == 0);
    }
    if (g_refTitleLab) {
        char t[120];
        char tot[32] = "";
        if (g_refMode != 1) snprintf(tot, sizeof(tot), "共 %d 张 · ", g_refTotal);
        snprintf(t, sizeof(t), "%s%s%s最多 10 张 · 已选 %d/10 · 还可加 %d",
                 g_refAuth == 4 ? "有限授权 · " : "", tot,
                 g_refMode == 1 ? "点相册看照片 · " : "",
                 g_dbTrayN + g_refSelN, g_refLimit - g_refSelN); /* bugfix.tray10 */
        v1(g_refTitleLab, "setText:", ns(t));
    }
    if (g_refConfirmBtn) {
        /* 确定文字不要只留✅(2026-12-25 23:13用户定,上一包做反了):
           不带已选数(副标题已显已选 n/上限),btnRetitle 三通道同字
           (含 attributedTitle),防旧「确定」残留盖住✅ */
        btnRetitle(g_refConfirmBtn, "✓"); /* build401 */
        mD(g_refConfirmBtn, "setAlpha:", g_refSelN > 0 ? 1.0 : 0.45);
    }
}
static void refWinClearAssets(void) {
    for (int i = 0; i < REF_BUBBLE_MAX; i++) {
        if (g_refAssets[i]) { v0(g_refAssets[i], "release"); g_refAssets[i] = NULL; }
        g_refCells[i] = NULL; g_refBadges[i] = NULL; g_refRings[i] = NULL;
    }
    g_refWinStart = 0; g_refWinN = 0;
}
static void refBubbleCleanupAssets(void) {
    refWinClearAssets();
    if (g_refResult) { v0(g_refResult, "release"); g_refResult = NULL; }
    g_refTotal = 0;   /* 已选单独存,切换照片/精选集不清 */
}
static void refBubbleClose(void) {
    if (!g_refMask) return;
    g_refGen++;   /* 缩略图旧回调作废,不碰已关气泡 */
    id_t mask = g_refMask, card = g_refCard, anchor = g_refAnchorBtn;
    g_refMask = NULL; g_refCard = NULL; g_refAnchorBtn = NULL;
    g_refTitleLab = NULL; g_refConfirmBtn = NULL;
    g_refSegPhoto = NULL; g_refSegColl = NULL; g_refScroll = NULL;
    g_refHeadLab = NULL; g_refPillHit = NULL;
    g_refMode = 0; g_refAlbumName[0] = 0;
    refBubbleCleanupAssets(); refSelClear(); refCollClear();
    if (g_refPaused) { g_refPaused = 0; dbContainerPause(0); }
    dismissModal(mask, card, dbQuickToolAnchor(4));   /* 现查图片按钮位置缩回 */
    if (anchor) v0(anchor, "release");
    crumbLog("参考图气泡关闭");
}
static void refBubbleTapCell(int idx) {   /* idx=绝对下标,虚拟窗口滚动后不变 */
    if (g_refBusy || idx < 0 || idx >= g_refTotal || !g_refResult) return;
    id_t asset = atIndex(g_refResult, (unsigned long)idx);
    if (!asset) return;
    const char *aid = refAssetId(asset);
    int ord = 0;
    for (int i = 0; i < g_refSelN; i++)
        if (aid[0] && !strcmp(refAssetId(g_refSelAssets[i]), aid)) ord = i + 1;
    /* 点按切换(2026-12-25 22:58用户定):已选再点直接取消,不需要长按 */
    if (ord > 0) {
        int i = ord - 1;
        if (g_refSelAssets[i]) v0(g_refSelAssets[i], "release");
        memmove(&g_refSelAssets[i], &g_refSelAssets[i + 1],
                sizeof(id_t) * (g_refSelN - i - 1));
        g_refSelN--; g_refSelAssets[g_refSelN] = NULL;
        int slot = idx - g_refWinStart;
        if (slot >= 0 && slot < g_refWinN && g_refCells[slot])
            tapFeedback(g_refCells[slot]);
        refBubbleRefresh();   /* 序号角标重排 */
        return;
    }
    if (g_refSelN >= g_refLimit) {
        char t[96];
        snprintf(t, sizeof(t), "附件最多 10 张，已选满 10/10，点一张已选的取消再选");
        dbNote(t);
        return;
    }
    g_refSelAssets[g_refSelN++] = m0(asset, "retain");
    { int slot = idx - g_refWinStart;
      if (slot >= 0 && slot < g_refWinN && g_refCells[slot])
          tapFeedback(g_refCells[slot]); }
    refBubbleRefresh();
}
static const char *refExtForUTI(const char *uti) {
    if (!uti) return "jpg";
    if (strstr(uti, "png")) return "png";
    if (strstr(uti, "heic")) return "heic";
    if (strstr(uti, "heif")) return "heif";
    if (strstr(uti, "gif")) return "gif";
    if (strstr(uti, "webp")) return "webp";
    if (strstr(uti, "tiff")) return "tiff";
    return "jpg";
}
static void refConfirmNext(void) {
    if (g_refConfirmIdx >= g_refConfirmN) {
        int fail = g_refConfirmFail, total = g_refConfirmN;
        for (int i = 0; i < g_refConfirmN; i++) {
            if (g_refConfirmAssets[i]) {
                v0(g_refConfirmAssets[i], "release");
                g_refConfirmAssets[i] = NULL;
            }
        }
        g_refConfirmN = 0; g_refConfirmIdx = 0; g_refConfirmFail = 0;
        g_refBusy = 0;
        crumbLog("参考图确认完成 total=%d fail=%d", total, fail);
        if (fail > 0) {
            char t[160];
            snprintf(t, sizeof(t),
                     "%d 张没读进来（可能在 iCloud 还没下载或超 12MB），其余已进托盘。",
                     fail);
            showNotice("图片没全进来", t, 2);
        }
        return;
    }
    int idx = g_refConfirmIdx;
    id_t asset = g_refConfirmAssets[idx];
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t mgrCls = K("PHImageManager");
    id_t mgr = mgrCls ? m0(mgrCls, "defaultManager") : NULL;
    id_t optCls = K("PHImageRequestOptions");
    id_t opt = optCls ? m0(m0(optCls, "alloc"), "init") : NULL;
    if (opt) {
        if (respondsTo(opt, "setNetworkAccessAllowed:"))
            vBool(opt, "setNetworkAccessAllowed:", 1);   /* iCloud 图也读 */
        if (respondsTo(opt, "setDeliveryMode:"))
            v1Long(opt, "setDeliveryMode:", 1);          /* HighQualityFormat */
        if (respondsTo(opt, "setVersion:"))
            v1Long(opt, "setVersion:", 0);               /* Current */
    }
    if (!mgr || !asset ||
        !respondsTo(mgr, "requestImageDataAndOrientationForAsset:options:resultHandler:")) {
        g_refConfirmFail++; g_refConfirmIdx++;
        refConfirmNext();
        return;
    }
    void (^handler)(id_t, id_t, long, id_t) =
        ^(id_t data, id_t uti, long orient, id_t info) {
        (void)orient; (void)info;
        id_t dataCopy = data ? m0(data, "retain") : NULL;
        char ext[8];
        snprintf(ext, sizeof(ext), "%s", refExtForUTI(utf8(uti)));
        char *extCopy = dbDup(ext);
        refMain(^(void) {
            int ok = 0;
            if (dataCopy && lengthOf(dataCopy) > 0) {
                char dir[MAX_PATH], dst[MAX_PATH];
                snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
                dbMkdirs(dir);
                snprintf(dst, sizeof(dst), "%s/reference-%ld-%d.%s", dir,
                         (long)(dbNow() * 1000.0) % 100000000L, idx, extCopy);
                if (m2(dataCopy, "writeToFile:atomically:", ns(dst), (id_t)1)) {
                    int before = g_dbTrayN;
                    musePickedURL(m1(K("NSURL"), "fileURLWithPath:", ns(dst)));
                    ok = g_dbTrayN > before;
                }
            }
            if (!ok) g_refConfirmFail++;
            if (dataCopy) v0(dataCopy, "release");
            free(extCopy);
            g_refConfirmIdx++;
            refConfirmNext();   /* 逐张顺序进托盘,不乱序 */
        });
    };
    ((long (*)(id_t, SEL_T, id_t, id_t, void *))objc_msgSend)(
        mgr, S("requestImageDataAndOrientationForAsset:options:resultHandler:"),
        asset, opt, _Block_copy(handler));
}
static void refBubbleConfirm(void) {
    if (g_refBusy) return;
    if (g_refSelN <= 0) { dbNote("先点按选择图片"); return; }
    if (g_dbSendPhase) {
        showNotice("正在发送", "等这一条发完再加图片。", 3);
        return;
    }
    g_refBusy = 1;
    g_refConfirmN = g_refSelN;
    g_refConfirmIdx = 0; g_refConfirmFail = 0;
    for (int i = 0; i < g_refSelN; i++) {
        id_t a = g_refSelAssets[i];
        g_refConfirmAssets[i] = a ? m0(a, "retain") : NULL;
    }
    crumbLog("参考图确定 n=%d", g_refConfirmN);
    refBubbleClose();       /* 气泡缩回按钮,后台逐张读原图进托盘 */
    dbNote("正在读取图片…");
    refConfirmNext();
}

/* 照片/精选集切换(2026-12-25 23:15用户定):系统相册功能口径 */
static id_t refFetchOptions(int limit) {
    id_t optCls = K("PHFetchOptions");
    id_t opt = optCls ? m0(m0(optCls, "alloc"), "init") : NULL;
    if (!opt) return NULL;
    if (limit > 0 && respondsTo(opt, "setFetchLimit:"))
        v1Long(opt, "setFetchLimit:", limit);
    id_t sdCls = K("NSSortDescriptor");
    if (sdCls && respondsTo(opt, "setSortDescriptors:")) {
        id_t sd = ((id_t (*)(id_t, SEL_T, id_t, int))objc_msgSend)(
            sdCls, S("sortDescriptorWithKey:ascending:"),
            ns("creationDate"), 0);   /* 最近的在前,同系统相册 */
        if (sd) { id_t arr[1] = { sd };
                  v1(opt, "setSortDescriptors:", arrOf(arr, 1)); }
    }
    id_t predCls = K("NSPredicate");
    if (predCls && respondsTo(opt, "setPredicate:") &&
        respondsTo(predCls, "predicateWithFormat:")) {
        id_t pred = m1(predCls, "predicateWithFormat:", ns("mediaType == 1"));
        if (pred) v1(opt, "setPredicate:", pred);   /* 只照片,不混视频 */
    }
    return opt;
}
static int refFetchAssets(id_t coll) {
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t assetCls = K("PHAsset");
    if (!assetCls) return 0;
    id_t opt = refFetchOptions(0);   /* 不设 fetchLimit:全量,虚拟窗口滚动续载 */
    id_t result = coll
        ? ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
              assetCls, S("fetchAssetsInAssetCollection:options:"), coll, opt)
        : ((id_t (*)(id_t, SEL_T, long, id_t))objc_msgSend)(
              assetCls, S("fetchAssetsWithMediaType:options:"), 1L, opt);
    refBubbleCleanupAssets();
    g_refResult = result ? m0(result, "retain") : NULL;
    g_refTotal = result ? (int)countOf(result) : 0;
    crumbLog("参考图全量fetch total=%d coll=%d 虚拟窗口滚动续载",
             g_refTotal, coll ? 1 : 0);
    return g_refTotal;
}
static int refFetchColls(void) {
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t collCls = K("PHAssetCollection");
    id_t assetCls = K("PHAsset");
    refCollClear();
    if (!collCls || !assetCls) return 0;
    /* 精选集=智能相册(type2)+用户相册(type1),同系统相册精选集页 */
    for (int t = 0; t < 2 && g_refCollN < REF_COLL_MAX; t++) {
        long type = t == 0 ? 2L : 1L;
        id_t result = ((id_t (*)(id_t, SEL_T, long, long, id_t))objc_msgSend)(
            collCls, S("fetchAssetCollectionsWithType:subtype:options:"),
            type, (long)0x7fffffffffffffffL /* subtype Any */, NULL);
        unsigned long total = result ? countOf(result) : 0;
        for (unsigned long i = 0; i < total && g_refCollN < REF_COLL_MAX; i++) {
            id_t c = atIndex(result, i);
            if (!c) continue;
            id_t assets = ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                assetCls, S("fetchAssetsInAssetCollection:options:"),
                c, refFetchOptions(0));
            unsigned long n = assets ? countOf(assets) : 0;
            if (n == 0) continue;   /* 空相册不列,同系统相册 */
            const char *nm = respondsTo(c, "localizedTitle")
                           ? utf8(m0(c, "localizedTitle")) : "";
            int dup = 0;
            for (int j = 0; j < g_refCollN; j++)
                if (!strcmp(g_refCollNames[j], nm[0] ? nm : "相册")) dup = 1;
            if (dup) continue;
            g_refColls[g_refCollN] = m0(c, "retain");
            snprintf(g_refCollNames[g_refCollN], 96, "%s", nm[0] ? nm : "相册");
            g_refCollCounts[g_refCollN] = (int)n;
            g_refCollN++;
        }
    }
    crumbLog("参考图精选集 n=%d", g_refCollN);
    return g_refCollN;
}
/* 缩略图缓存 ref.thumbcache:虚拟窗口滚动重建96格时旧版全量重请求,
   回调被 gen 作废+96请求排队=整屏空白闪。按 localIdentifier 缓存
   UIImage,重建命中即贴不请求;降级图先贴终图后到覆盖。 */
static id_t g_refThumbCache;
static id_t refThumbCache(void) {
    if (!g_refThumbCache) {
        g_refThumbCache = m0(m0(K("NSCache"), "alloc"), "init");
        if (g_refThumbCache && respondsTo(g_refThumbCache, "setCountLimit:"))
            v1Long(g_refThumbCache, "setCountLimit:", 320);
        if (g_refThumbCache && respondsTo(g_refThumbCache, "setTotalCostLimit:"))
            v1Long(g_refThumbCache, "setTotalCostLimit:", 16L*1024*1024);   /* perf444:32->16MB 参考图缓存封顶 */
    }
    return g_refThumbCache;
}
static void refThumbCacheClear(void) {   /* bg.trim:进后台/内存警告全放 */
    if (g_refThumbCache && respondsTo(g_refThumbCache, "removeAllObjects"))
        v0(g_refThumbCache, "removeAllObjects");
}
typedef struct { volatile int refs; id_t iv; id_t key; int gen; } RefThumbCtx;
static void refThumbCtxRetain(RefThumbCtx *c) {
    if (c) __sync_add_and_fetch(&c->refs, 1);
}
static void refThumbCtxRelease(RefThumbCtx *c) {
    if (!c) return;
    if (__sync_sub_and_fetch(&c->refs, 1) == 0) {
        if (c->iv) v0(c->iv, "release");
        if (c->key) v0(c->key, "release");
        free(c);
    }
}
static void refThumbInto(id_t iv, id_t asset, double px, int gen) {
    if (!iv || !asset) return;
    const char *aid = refAssetId(asset);
    id_t cacheKey = aid[0] ? ns(aid) : NULL;
    if (cacheKey && refThumbCache()) {
        id_t hit = m1(g_refThumbCache, "objectForKey:", cacheKey);
        if (hit) { v1(iv, "setImage:", hit); return; }   /* 命中即贴 ref.thumbcache */
    }
    id_t mgrCls = K("PHImageManager");
    id_t mgr = mgrCls ? m0(mgrCls, "defaultManager") : NULL;
    id_t roptCls = K("PHImageRequestOptions");
    id_t ropt = roptCls ? m0(m0(roptCls, "alloc"), "init") : NULL;
    if (ropt) {
        if (respondsTo(ropt, "setNetworkAccessAllowed:"))
            vBool(ropt, "setNetworkAccessAllowed:", 1);
        if (respondsTo(ropt, "setResizeMode:"))
            v1Long(ropt, "setResizeMode:", 1);   /* Fast */
        if (respondsTo(ropt, "setDeliveryMode:"))
            v1Long(ropt, "setDeliveryMode:", 0); /* Opportunistic:降级图先到先贴,不等终图 */
    }
    if (!mgr || !respondsTo(mgr, "requestImageForAsset:targetSize:contentMode:options:resultHandler:"))
        return;
    /* 闪退修(2026-12-26 15:22日志参考图重开闪退 ref.thumbctx):
       cacheKey 是 ns() 自动释放对象,id_t 为 C 指针,_Block_copy 不替
       捕获 retain,滚动/关窗后迟到回调踩野指针 key;ivCopy 终图先释放、
       降级图后入队同样踩。改堆上下文原子引用计数:ctx 持有 iv+key,
       每次回调 retain ctx 入主队列、用完 release,终局释放请求引用,
       归零才释放 iv/key。降级/终图任意顺序、关窗后迟到都不野。 */
    RefThumbCtx *ctx = (RefThumbCtx *)calloc(1, sizeof(RefThumbCtx));
    if (!ctx) return;
    ctx->refs = 1;   /* 请求引用,终局回调释放 */
    ctx->iv = m0(iv, "retain");
    ctx->key = cacheKey ? m0(cacheKey, "retain") : NULL;
    ctx->gen = gen;
    void (^handler)(id_t, id_t) = ^(id_t img, id_t info) {
        int degraded = 0;
        if (info && respondsTo(info, "objectForKey:")) {
            id_t d = m1(info, "objectForKey:", ns("PHImageResultIsDegradedKey"));
            if (d && respondsTo(d, "boolValue")) degraded = mBool0(d, "boolValue");
        }
        if (!img) {
            if (!degraded) refThumbCtxRelease(ctx);   /* 终局:释放请求引用 */
            return;
        }
        id_t imgCopy = m0(img, "retain");
        if (ctx->key && refThumbCache())
            m2(g_refThumbCache, "setObject:forKey:", imgCopy, ctx->key);
        refThumbCtxRetain(ctx);   /* 主队列块持有一份,用完释放 */
        refMain(^(void) {
            if (ctx->gen == g_refGen && g_refMask)
                v1(ctx->iv, "setImage:", imgCopy);
            v0(imgCopy, "release");
            refThumbCtxRelease(ctx);
        });
        if (!degraded) refThumbCtxRelease(ctx);   /* 终图:释放请求引用 */
    };
    ((long (*)(id_t, SEL_T, id_t, CGSize_t, long, id_t, void *))objc_msgSend)(
        mgr, S("requestImageForAsset:targetSize:contentMode:options:resultHandler:"),
        asset, (CGSize_t){px, px}, 2L, ropt, _Block_copy(handler));
}

/* 虚拟窗口渲染(2026-12-26 01:06):只建窗口内96格,格子按绝对下标
   定位/tag,contentSize 按全量总数,滚动到窗口边续载下一窗;
   已选角标由 refBubbleRefresh 按 localIdentifier 重贴,不丢已选 */
static int g_refRendering;
static double refCellPitch(void) {
    double gap = 8.0;
    double cell = (g_refCardW - 24.0 - gap * 3.0) / 4.0;
    return cell + gap;
}
static void refRenderWindow(int startRow) {
    if (!g_refScroll || g_refMode == 1 || g_refRendering) return;
    g_refRendering = 1;
    int gen = ++g_refGen;   /* 旧窗口缩略图回调作废 */
    id_t subs = m0(g_refScroll, "subviews");
    unsigned long sn = subs ? countOf(subs) : 0;
    /* subviews 是快照数组,逐个 remove 安全 */
    id_t snap[REF_BUBBLE_MAX + 8]; unsigned long sn2 = 0;
    for (unsigned long i = 0; i < sn && sn2 < REF_BUBBLE_MAX + 8; i++)
        snap[sn2++] = atIndex(subs, i);
    for (unsigned long i = 0; i < sn2; i++)
        if (snap[i]) v0(snap[i], "removeFromSuperview");
    refWinClearAssets();
    int cols = 4; double gap = 8.0;
    double cell = (g_refCardW - 24.0 - gap * (cols - 1)) / cols;
    int totalRows = (g_refTotal + cols - 1) / cols;
    int winRows = REF_BUBBLE_MAX / cols;
    if (startRow < 0) startRow = 0;
    if (startRow > totalRows - winRows) startRow = totalRows - winRows;
    if (startRow < 0) startRow = 0;
    int start = startRow * cols;
    int end = start + REF_BUBBLE_MAX;
    if (end > g_refTotal) end = g_refTotal;
    g_refWinStart = start; g_refWinN = end - start;
    double px = cell * ceScreenScale(); if (px < 160.0) px = 160.0; if (px > 200.0) px = 200.0; /* 缩略图够用即可,请求更快 ref.thumbcache */
    for (int absIdx = start; absIdx < end; absIdx++) {
        int slot = absIdx - start;
        id_t asset = g_refResult ? atIndex(g_refResult, (unsigned long)absIdx) : NULL;
        g_refAssets[slot] = asset ? m0(asset, "retain") : NULL;
        double x = (absIdx % cols) * (cell + gap);
        double y = (absIdx / cols) * (cell + gap);
        id_t btn = initFrame(C("UIButton"), RECT(x, y, cell, cell));
        if (respondsTo(btn, "setConfiguration:"))
            v1(btn, "setConfiguration:", NULL);
        v1(btn, "setBackgroundColor:", tinted(ceTint(), 0.65));
        roundView(btn, 14.0); vBool(btn, "setClipsToBounds:", 1);
        newTap(btn, "doMuse:", (long)(REF_CELL_TAG0 + absIdx));
        id_t iv = initFrame(C("UIImageView"), RECT(0, 0, cell, cell));
        v1Long(iv, "setContentMode:", 2);
        vBool(iv, "setClipsToBounds:", 1);
        vBool(iv, "setUserInteractionEnabled:", 0);
        v1(btn, "addSubview:", iv);
        id_t ring = initFrame(C("UIView"), RECT(1.5, 1.5, cell - 3, cell - 3));
        v1(ring, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        { id_t rl = m0(ring, "layer");
          if (rl) { mD(rl, "setCornerRadius:", 13.0);
                    mD(rl, "setBorderWidth:", 3.0);
                    v1(rl, "setBorderColor:", m0(ceAccent(), "CGColor")); } }
        vBool(ring, "setUserInteractionEnabled:", 0);
        vBool(ring, "setHidden:", 1);
        v1(btn, "addSubview:", ring);
        id_t badge = initFrame(C("UILabel"), RECT(cell - 30, 6, 24, 24));
        v1(badge, "setBackgroundColor:", cePrimaryBlue()); /* theme.settings 角标实心 */
        v1(badge, "setTextColor:", ceWhite());
        v1(badge, "setFont:",
           mDD(K("UIFont"), "systemFontOfSize:weight:", 13.0, 0.36));
        v1Long(badge, "setTextAlignment:", 1);
        { id_t bl = m0(badge, "layer");
          if (bl) { mD(bl, "setCornerRadius:", 12.0);
                    vBool(bl, "setMasksToBounds:", 1); } }
        vBool(badge, "setUserInteractionEnabled:", 0);
        vBool(badge, "setHidden:", 1);
        v1(btn, "addSubview:", badge);
        v1(g_refScroll, "addSubview:", btn);
        g_refCells[slot] = btn; g_refBadges[slot] = badge; g_refRings[slot] = ring;
        if (asset) refThumbInto(iv, asset, px, gen);
    }
    g_refRendering = 0;
    crumbLog("参考图虚拟窗口 start=%d n=%d total=%d 滚动续载",
             g_refWinStart, g_refWinN, g_refTotal);
}
/* 11 onScrollDidScroll 转发:滚到窗口边续载,照片/精选集内同路 */
static int refOnScroll(id_t sv) {
    if (!sv || sv != g_refScroll || !g_refMask || g_refMode == 1) return 0;
    if (g_refTotal <= REF_BUBBLE_MAX) return 1;   /* 一窗装得下不续载 */
    double pitch = refCellPitch();
    if (pitch <= 0) return 1;
    double offY = contentOffsetOf(sv).y;
    double viewH = frameOf(sv).size.h;
    int topRow = (int)(offY / pitch); if (topRow < 0) topRow = 0;
    int botRow = (int)((offY + viewH) / pitch);
    int winTopRow = g_refWinStart / 4;
    int winBotRow = (g_refWinStart + g_refWinN + 3) / 4;
    if (topRow >= winTopRow + 2 && botRow <= winBotRow - 2) return 1;
    int wantRow = topRow - 6; if (wantRow < 0) wantRow = 0;
    if (wantRow == winTopRow) return 1;   /* 同窗不重建整屏 ref.thumbcache */
    refRenderWindow(wantRow);   /* 可见行上下各留缓冲 */
    refBubbleRefresh();            /* 已选角标重贴 */
    return 1;
}
static void refRenderContent(void) {
    if (!g_refScroll) return;
    int gen = ++g_refGen;   /* 切换作废旧缩略图回调 */
    id_t subs = m0(g_refScroll, "subviews");
    unsigned long sn = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < sn; i++) {
        id_t v = atIndex(subs, i);
        if (v) v0(v, "removeFromSuperview");
    }
    for (int i = 0; i < REF_BUBBLE_MAX; i++)
        g_refCells[i] = NULL, g_refBadges[i] = NULL, g_refRings[i] = NULL;
    double cardW = g_refCardW;
    if (g_refMode == 1) {   /* 精选集列表:封面+名+张数+› */
        refWinClearAssets();
        double rowH = 66.0, w = cardW - 24.0;
        vSize(g_refScroll, "setContentSize:",
              (CGSize_t){w, g_refCollN * rowH + 4.0});
        vPoint(g_refScroll, "setContentOffset:", (CGPoint_t){0, 0});
        for (int i = 0; i < g_refCollN; i++) {
            id_t row = initFrame(C("UIButton"), RECT(0, i * rowH, w, rowH - 6));
            if (respondsTo(row, "setConfiguration:"))
                v1(row, "setConfiguration:", NULL);
            v1(row, "setBackgroundColor:", tinted(ceCard(), 0.35));
            roundView(row, 16.0); vBool(row, "setClipsToBounds:", 1);
            newTap(row, "doMuse:", 24900 + i);
            id_t iv = initFrame(C("UIImageView"), RECT(6, 4, 52, 52));
            v1Long(iv, "setContentMode:", 2);
            vBool(iv, "setClipsToBounds:", 1);
            roundView(iv, 12.0);
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(row, "addSubview:", iv);
            id_t nm = newLabel(row, 70, 10, w - 110, 24,
                               g_refCollNames[i], 15.5, 0.30, ceInk());
            if (nm) vBool(nm, "setUserInteractionEnabled:", 0);
            char ct[32]; snprintf(ct, sizeof(ct), "%d 张", g_refCollCounts[i]);
            id_t cl = newLabel(row, 70, 36, w - 110, 18, ct, 12.5, 0.06, ceMuted());
            if (cl) vBool(cl, "setUserInteractionEnabled:", 0);
            id_t ch = newLabel(row, w - 34, 14, 24, 32, "›", 22, 0.10, ceMuted());
            if (ch) vBool(ch, "setUserInteractionEnabled:", 0);
            v1(g_refScroll, "addSubview:", row);
            /* 封面=相册最新一张 */
            id_t assetCls = K("PHAsset");
            id_t assets = assetCls
                ? ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
                      assetCls, S("fetchAssetsInAssetCollection:options:"),
                      g_refColls[i], refFetchOptions(1)) : NULL;
            if (assets && countOf(assets) > 0)
                refThumbInto(iv, atIndex(assets, 0), 160.0, gen);
        }
        if (g_refCollN == 0) {
            id_t e = newLabel(g_refScroll, 12, 24, w - 24, 24,
                              "还没有精选集", 14, 0.10, ceMuted());
            if (e) v1Long(e, "setTextAlignment:", 1);
        }
        return;
    }
    int cols = 4; double gap = 8.0;
    double cell = (cardW - 24.0 - gap * (cols - 1)) / cols;
    int rows = (g_refTotal + cols - 1) / cols;   /* 全量行数,能滚到底 */
    vSize(g_refScroll, "setContentSize:",
          (CGSize_t){cardW - 24.0, rows * (cell + gap) + 4.0});
    vPoint(g_refScroll, "setContentOffset:", (CGPoint_t){0, 0});
    refRenderWindow(0);   /* 首窗,滚动续载其余全部 */
}
static void refSwitchMode(int mode) {
    if (!g_refMask || g_refBusy) return;
    if (mode == 0) {
        if (g_refMode == 0) return;
        g_refMode = 0; g_refAlbumName[0] = 0;
        refFetchAssets(NULL);
    } else {
        if (g_refMode == 1) return;
        g_refMode = 1; g_refAlbumName[0] = 0;
        refFetchColls();
    }
    crumbLog("参考图切换 mode=%d n=%d coll=%d sel=%d",
             g_refMode, g_refTotal, g_refCollN, g_refSelN);
    refSegRefresh(); refRenderContent(); refBubbleRefresh();
}
static void refOpenColl(int idx) {
    if (!g_refMask || g_refBusy || idx < 0 || idx >= g_refCollN) return;
    snprintf(g_refAlbumName, sizeof(g_refAlbumName), "%s", g_refCollNames[idx]);
    if (refFetchAssets(g_refColls[idx]) == 0) {
        dbNote("这个精选集里没有照片"); g_refAlbumName[0] = 0; return;
    }
    g_refMode = 2;
    crumbLog("参考图打开精选集 %s n=%d sel=%d", g_refAlbumName, g_refTotal, g_refSelN);
    refSegRefresh(); refRenderContent(); refBubbleRefresh();
}
static void refBubbleBuild(long authStatus) {
    if (g_refMask) return;
    /* 衔接指向消息框根因(00:41):旧版权限异步返回后无条件现查,
       现查回退成+按钮就把快捷栏「图片」按钮锚点冲掉,尖指向输入框。
       已有锚点是快捷栏按钮(身份判定)就保留sender原按钮;只有锚+
       时才现查(等待期间刚加进快捷栏可升级锚点)。 */
    if (!ctlAnchorIsQuick(g_refAnchorBtn)) {
        if (g_refAnchorBtn) v0(g_refAnchorBtn, "release");
        g_refAnchorBtn = m0(dbQuickToolAnchor(4), "retain");
    }
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t assetCls = K("PHAsset");
    id_t optCls = K("PHFetchOptions");
    if (!assetCls || !optCls) {
        showNotice("相册读不了", "相册组件不可用。", 2);
        if (g_refPaused) { g_refPaused = 0; dbContainerPause(0); }
        if (g_refAnchorBtn) { v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL; }
        return;
    }
    (void)optCls;
    g_refAuth = authStatus; g_refMode = 0; g_refAlbumName[0] = 0;
    refSelClear(); refCollClear();
    refFetchAssets(NULL);
    crumbLog("参考图气泡直读相册 n=%d auth=%ld", g_refTotal, authStatus);
    if (g_refTotal == 0) {
        showNotice("相册里没有照片",
                   authStatus == 4
                     ? "当前是有限授权，已授权的照片里没有图片。去系统设置里把本应用相册权限改成全部照片再试。"
                     : "相册里还没有图片，先拍一张或存一张图再选图片。", 2);
        if (g_refPaused) { g_refPaused = 0; dbContainerPause(0); }
        if (g_refAnchorBtn) { v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL; }
        return;
    }
    CGRect_t sb = screenBounds();
    double W = sb.size.w, H = sb.size.h;
    /* 窗口连着按钮(2026-12-25 23:12用户定,00:32改人字小尖角):
       单控件连体形状,玻璃块下伸一小块收窄成小尖角对准按钮,
       连接处无间隙无拼接接缝,不复刻按钮文字压住尖角 */
    double cardW = ctlCardW();
    double bodyH = ctlBodyH();   /* 统一主体高 */
    double anchorX = W / 2.0 - 55.0, anchorTop = H - 210.0;
    double anchorW = 110.0, anchorH = 40.0;
    if (g_refAnchorBtn && respondsTo(g_refAnchorBtn, "window") &&
        m0(g_refAnchorBtn, "window")) {
        CGRect_t af = frameOf(g_refAnchorBtn);
        CGRect_t wr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_refAnchorBtn, S("convertRect:toView:"),
            RECT(0, 0, af.size.w, af.size.h),
            m0(g_refAnchorBtn, "window"));
        if (wr.size.w > 0 && wr.size.h > 0) {
            anchorX = wr.origin.x; anchorTop = wr.origin.y;
            anchorW = wr.size.w; anchorH = wr.size.h;
        }
    }
    /* 控件位置先定(00:48三图定版):主体最高/最低点固定,主体底边
       =快捷栏顶-CTL_GAP_H,与按钮顶留18空隙,不盖快捷栏整行 */
    int anchorIsQuick = ctlAnchorIsQuick(g_refAnchorBtn);
    if (anchorIsQuick && !(g_refAnchorBtn && m0(g_refAnchorBtn, "window")) &&
        g_dbQuickBar) {
        CGRect_t af = frameOf(g_refAnchorBtn), qf = frameOf(g_dbQuickBar);
        CGPoint_t off = contentOffsetOf(g_dbQuickBar);
        anchorX = qf.origin.x + af.origin.x - off.x;
        anchorTop = qf.origin.y + af.origin.y;
        anchorW = af.size.w; anchorH = af.size.h;
    }
    double quickTop = anchorTop - (anchorIsQuick ? frameOf(g_refAnchorBtn).origin.y : 51.0);
    if (!anchorIsQuick && g_dbQuickBar && m0(g_dbQuickBar, "window")) {
        CGRect_t qf = frameOf(g_dbQuickBar);
        CGRect_t qr = ((CGRect_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
            g_dbQuickBar, S("convertRect:toView:"),
            RECT(0, 0, qf.size.w, qf.size.h), m0(g_dbQuickBar, "window"));
        if (qr.size.h > 0) quickTop = qr.origin.y;
    }
    /* 两行下沉:第二行图片按钮主体底停该行上方18,尖不穿第一行 */
    double bodyBottom = anchorIsQuick ? anchorTop - (CTL_GAP_H + 2.0)
                                      : quickTop - CTL_GAP_H;
    if (g_dbSheetToolBottom > 0 && !anchorIsQuick)
        bodyBottom = g_dbSheetToolBottom;   /* 空栏面板进图片:底边=面板底边 */
    double cardY = bodyBottom - bodyH;          /* 主体最高点随之固定 */
    if (cardY < 64.0) { bodyH = bodyBottom - 64.0; cardY = 64.0; }   /* 顶边钳制同ctlConnectedCard统一 */
    double px0 = anchorX - 12.0;
    if (px0 < 0) px0 = 0;
    if (px0 + anchorW > cardW) px0 = cardW - anchorW;
    double anchorDy = anchorTop - bodyBottom;   /* 空隙:快捷18/+67 */
    /* 空隙里衔接(00:48):主体底边向下伸人字小尖桥接空隙,尖对准
       按钮顶部中心;不盖快捷栏整行、不贴按钮顶、不伸到消息框。
       只有快捷栏工具按钮打开才衔接(01:03定版):图片不在快捷栏/
       从+面板打开/回退+不做衔接尖,主体位置空隙不变,卡高=主体高 */
    int quickAnchor = anchorIsQuick;   /* 身份判定:父视图就是快捷栏 */
    double coverDy = 0.0;
    double cardH = ctlCoverCardH(quickAnchor, bodyH, coverDy, anchorDy,
                                 anchorH, cardW, px0, anchorW);
    id_t mask = dbModalMaskClear(24700);   /* 点气泡外关闭,不压暗背景 */
    if (!mask) {
        refBubbleCleanupAssets();
        if (g_refPaused) { g_refPaused = 0; dbContainerPause(0); }
        if (g_refAnchorBtn) { v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL; }
        return;
    }
    g_refMask = mask; g_refPillHit = NULL;   /* 本轮重建,旧指针作废 */
    id_t card = ctlGlassCard(mask, CTL_CARD_X, cardY, cardW, cardH);
    g_refCard = card;
    {
        /* 空隙衔接:无盖栏霜面,空隙两侧透出背景与快捷按钮;
           非快捷锚点不设轮廓mask,圆角玻璃整卡无尖 */
        id_t path = quickAnchor
            ? ctlJunctionPath(cardW, bodyH, coverDy, anchorDy,
                              px0, anchorW, anchorH, cardH)
            : NULL;
        if (path) {
            id_t shape = m0(m0(K("CAShapeLayer"), "alloc"), "init");
            if (shape) {
                vR(shape, "setFrame:", RECT(0, 0, cardW, cardH));
                v1(shape, "setPath:", m0(path, "CGPath"));
                id_t cl = m0(card, "layer");
                if (cl && respondsTo(cl, "setMask:")) v1(cl, "setMask:", shape);
            }
        }
        /* 按钮区同位文字:连体形状底部就是按钮本身,再点它收起窗口 */
        id_t pillLab = newLabel(card, px0, bodyH + anchorDy, anchorW, anchorH,
                                anchorW > 60.0 ? "图片" : "＋",
                                anchorW > 60.0 ? 13.0 : 20.0, 0.26, ceAccent());
        if (pillLab) {
            v1Long(pillLab, "setTextAlignment:", 1);
            vBool(pillLab, "setUserInteractionEnabled:", 0);
            /* 人字小尖(00:32):不复刻「图片」标签压住尖角/留空白底带 */
            vBool(pillLab, "setHidden:", 1);
        }
        if (quickAnchor) {   /* 无尖不建尖部命中区,不挡底部照片点选 */
            double hitY = bodyH + coverDy - 10.0;  /* 人字小尖命中区只留尖部 */
            id_t pillHit = initFrame(C("UIButton"),
                                     RECT(px0, hitY, anchorW, cardH - hitY));
            if (respondsTo(pillHit, "setConfiguration:"))
                v1(pillHit, "setConfiguration:", NULL);
            v1(pillHit, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            newTap(pillHit, "doMuse:", 24702);   /* 点连着的按钮收起(tag=24702,勿再用987011标记) */
            v1(card, "addSubview:", pillHit);
            g_refPillHit = pillHit;
        }
        crumbLog("参考图窗口连着按钮 控件位置固定 空隙衔接 人字小尖角桥接空隙 衔接快捷栏按钮顶部 不盖快捷栏整行 不衔接消息框 quickAnchor=%d bodyTop=%.0f bodyBottom=%.0f gapH=%.0f tipH=%.0f cardBottom=%.0f anchor=%.0f,%.0f %.0fx%.0f",
                 quickAnchor, cardY, bodyBottom, anchorDy,
                 ctlTipHFor(quickAnchor, coverDy, anchorDy, anchorH),
                 cardY + cardH,
                 anchorX, anchorTop, anchorW, anchorH);
    }
    g_refHeadLab = newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cardW - 140, 28, "图片", CE_TOOL_TITLE_FS, 0.36, ceInk());
    g_refTitleLab = newLabel(card, 20, 42, cardW - 40, 20,
                             "点按选择 · 再点取消", 12.5, 0.06, ceMuted());
    id_t closeBtn = btnGhost("❌", RECT(cardW - 94, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);   /* ×换❌(23:14用户定) */
    newTap(closeBtn, "doMuse:", 24702);
    v1(card, "addSubview:", closeBtn);
    /* 确定文字不要换成✅,液态玻璃不要蓝色底(2026-12-25 23:13用户定,
       上一包做反了只去蓝底还留「确定」):btnGhost=系统
       glassButtonConfiguration 普通液态玻璃,baseBackgroundColor 置空、
       背景 clear,无深蓝/浅蓝实心底;与❌同为 CE_CLOSE_BTN 36x36 圆钮 */
    g_refConfirmBtn = btnGhost("✅", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    if (respondsTo(g_refConfirmBtn, "setAccessibilityLabel:"))
        v1(g_refConfirmBtn, "setAccessibilityLabel:", ns("确定"));
    newTap(g_refConfirmBtn, "doMuse:", 24701);
    v1(card, "addSubview:", g_refConfirmBtn);
    /* 照片/精选集切换(23:15用户定)+按钮液态无蓝底(23:16用户定) */
    double segW = (cardW - 40.0 - 8.0) / 2.0;
    g_refSegPhoto = btnGhost("照片", RECT(20, 64, segW, CE_BTN_H), CE_BTN_FS);
    newTap(g_refSegPhoto, "doMuse:", 24703);
    v1(card, "addSubview:", g_refSegPhoto);
    g_refSegColl = btnGhost("精选集", RECT(20 + segW + 8, 64, segW, CE_BTN_H), CE_BTN_FS);
    newTap(g_refSegColl, "doMuse:", 24704);
    v1(card, "addSubview:", g_refSegColl);
    g_refCardW = cardW; g_refBodyH = bodyH;
    /* 网格填满主体(00:48空隙定版):网格下延到主体底边-4为止,
       主体下方是18空隙+人字小尖,不再盖快捷栏行;底部inset让
       最后一行能滚出小尖区 */
    double gridY = 106.0, gridH = bodyH - gridY - 4.0;
    g_refScroll = initFrame(C("UIScrollView"), RECT(12, gridY, cardW - 24, gridH));
    if (g_actionTarget) v1(g_refScroll, "setDelegate:", g_actionTarget);   /* 滚动续载虚拟窗口 */
    vBool(g_refScroll, "setShowsVerticalScrollIndicator:", 0);
    if (respondsTo(g_refScroll, "setContentInset:")) {
        UIEdgeInsets_t ins = {0, 0, 22.0, 0};
        ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
            g_refScroll, S("setContentInset:"), ins);
    }
    v1(card, "addSubview:", g_refScroll);
    if (g_refPillHit && m0(g_refPillHit, "superview") == card)
        v1(card, "bringSubviewToFront:", g_refPillHit);   /* 小尖命中区在网格之上 */
    refSegRefresh(); refRenderContent(); refBubbleRefresh();
    presentModal(mask, card, g_refAnchorBtn);   /* 按图片按钮本身展开,不再现查回退+ */
}
static void dbRefBubbleShow(id_t sender) {
    if (g_refMask) { refBubbleClose(); return; }   /* 再点参考图收起气泡 */
    if (g_refBusy) { dbNote("图片正在读取，等一下"); return; }
    if (g_dbSendPhase) {
        showNotice("正在发送", "等这一条发完再加图片。", 3);
        return;
    }
    g_refLimit = DB_TRAY_MAX - g_dbTrayN;
    if (g_refLimit <= 0) {
        showNotice("附件太多了", "一次最多暂存 10 个，先发送或删掉几个。", 2);
        return;
    }
    dismissKeyboard();
    dbContainerPause(1); g_refPaused = 1;
    /* 从快捷栏点「图片」:sender就是那个按钮,直接用它,不现查回退+ */
    g_refAnchorBtn = m0(ctlAnchorIsQuick(sender) ? sender
                                                 : dbQuickToolAnchor(4),
                        "retain");
    dlopen("/System/Library/Frameworks/Photos.framework/Photos", RTLD_NOW_LAZY);
    id_t phCls = K("PHPhotoLibrary");
    if (!phCls) {
        showNotice("相册读不了", "相册组件不可用。", 2);
        g_refPaused = 0; dbContainerPause(0);
        if (g_refAnchorBtn) { v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL; }
        return;
    }
    long status = respondsTo(phCls, "authorizationStatusForAccessLevel:")
        ? (long)((long (*)(id_t, SEL_T, long))objc_msgSend)(
              phCls, S("authorizationStatusForAccessLevel:"), 2L)
        : 3;
    crumbLog("参考图气泡打开 auth=%ld limit=%d", status, g_refLimit);
    if (status == 3 || status == 4) { refBubbleBuild(status); return; }
    if (status == 0 &&
        respondsTo(phCls, "requestAuthorizationForAccessLevel:handler:")) {
        /* 首次直读相册:系统只弹一次权限询问,不是相册弹窗 */
        void (^handler)(long) = ^(long st) {
            refMain(^(void) {
                if (st == 3 || st == 4) { refBubbleBuild(st); return; }
                showNotice("没拿到相册权限",
                           "直读相册选图片需要照片权限。去系统设置里允许本应用访问全部照片后再点图片。",
                           2);
                if (g_refPaused) { g_refPaused = 0; dbContainerPause(0); }
                if (g_refAnchorBtn) {
                    v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL;
                }
            });
        };
        ((void (*)(id_t, SEL_T, long, void *))objc_msgSend)(
            phCls, S("requestAuthorizationForAccessLevel:handler:"),
            2L /* ReadWrite */, _Block_copy(handler));
        return;
    }
    showNotice("没拿到相册权限",
               "直读相册选图片需要照片权限。去系统设置里允许本应用访问全部照片后再点图片。",
               2);
    g_refPaused = 0; dbContainerPause(0);
    if (g_refAnchorBtn) { v0(g_refAnchorBtn, "release"); g_refAnchorBtn = NULL; }
}

/* ---------- 拍摄/视频控件内相机 + 文件控件(2026-12-25 23:26-23:28用户定) ----------
   点拍摄相机画面出现在控件里,不直接打开系统相机;视频也是控件里
   (控件内录像);文件也是控件里(控件内浏览沙盒文件,不弹系统文件选择)。
   都和按钮衔接形状(ctlConnectedCard),都不压暗背景。 */
#define CAM_TAG_CLOSE 24710
#define CAM_TAG_SHUTTER 24711
#define CAM_TAG_FLIP 24712
#define CAM_TAG_MODE_PHOTO 24713
#define CAM_TAG_MODE_VIDEO 24714
#define CAM_TAG_USE 24715
#define CAM_TAG_RETAKE 24716
static id_t g_camMask, g_camCard, g_camAnchor, g_camSession, g_camPreview;
static CtlCard g_camCtl;   /* 拍摄/视频独立控件状态,不与文件/短语共用 */
static id_t g_camPhotoOut, g_camMovieOut, g_camInput, g_camDevice, g_camRotCoord; /* camflip.coord */
static int g_camFlipSeq; /* camflip.seq 翻转序号,延时重设防串 */
static id_t g_camShutterBtn, g_camModePhotoBtn, g_camModeVideoBtn, g_camStateLab;
static int g_camMode;          /* 0拍摄 1视频 */
static int g_camFront, g_camRecording, g_camBusy, g_camPaused, g_camGen;
static double g_camStartAt;
static char g_camMoviePath[MAX_PATH];
static char g_camPendingPath[MAX_PATH]; static int g_camPendingMode;
static id_t g_camConfirmView;   /* bugfix.camconfirm 拍完确认层 */
static void camClose(void);
static void camStateRefresh(void) {
    if (g_camModePhotoBtn) mD(g_camModePhotoBtn, "setAlpha:", g_camMode == 0 ? 1.0 : 0.5);
    if (g_camModeVideoBtn) mD(g_camModeVideoBtn, "setAlpha:", g_camMode == 1 ? 1.0 : 0.5);
    if (g_camShutterBtn) btnRetitle(g_camShutterBtn, g_camRecording ? "■" : "●");
    if (g_camStateLab) {
        char t[64];
        if (g_camRecording) {
            long s = (long)(dbNow() - g_camStartAt); if (s < 0) s = 0;
            snprintf(t, sizeof(t), "● 录像中 %02ld:%02ld · 再点 ■ 停止", s / 60, s % 60);
        } else snprintf(t, sizeof(t), "%s · 点 ● %s · 附件 %d/10（最多 10 个）",
                        g_camFront ? "前置" : "后置",
                        g_camMode ? "开始录像" : "拍照", g_dbTrayN); /* bugfix.tray10 */
        v1(g_camStateLab, "setText:", ns(t));
    }
}
static void camStopSession(void) {
    if (g_camSession && respondsTo(g_camSession, "stopRunning"))
        v0(g_camSession, "stopRunning");
}
static void camReleaseAll(void) {
    id_t objs[7] = { g_camPreview, g_camPhotoOut, g_camMovieOut,
                     g_camInput, g_camDevice, g_camSession, g_camRotCoord };
    for (int i = 0; i < 7; i++) if (objs[i]) v0(objs[i], "release");
    g_camPreview = NULL; g_camPhotoOut = NULL; g_camMovieOut = NULL;
    g_camInput = NULL; g_camDevice = NULL; g_camSession = NULL; g_camRotCoord = NULL;
}
static void camClose(void) {
    if (!g_camMask) return;
    if (g_camRecording && g_camMovieOut &&
        respondsTo(g_camMovieOut, "stopRecording")) {
        g_camBusy = 2;   /* 等录像落盘回调再关,视频进托盘 */
        v0(g_camMovieOut, "stopRecording");
        dbNote("正在保存录像…");
        return;
    }
    g_camGen++;
    if (g_camPendingPath[0]) { unlink(g_camPendingPath); g_camPendingPath[0] = 0; } /* bugfix.camconfirm 未确认关闭删暂存 */
    g_camConfirmView = NULL;
    id_t mask = g_camMask, card = g_camCard, anchor = g_camAnchor;
    g_camMask = NULL; g_camCard = NULL; g_camAnchor = NULL;
    g_camShutterBtn = NULL; g_camModePhotoBtn = NULL;
    g_camModeVideoBtn = NULL; g_camStateLab = NULL;
    g_camRecording = 0; g_camBusy = 0;
    camStopSession(); camReleaseAll();
    if (g_camPaused) { g_camPaused = 0; dbContainerPause(0); }
    dismissModal(mask, card, dbQuickToolAnchor(g_camMode ? 2 : 1));
    if (anchor) v0(anchor, "release");
    crumbLog("相机控件关闭");
}
static id_t camDeviceFor(int front) {
    id_t devCls = K("AVCaptureDevice");
    if (!devCls) return NULL;
    /* defaultDeviceWithMediaType: vide;翻转用 discoverySession */
    if (!front && respondsTo(devCls, "defaultDeviceWithMediaType:"))
        return m1(devCls, "defaultDeviceWithMediaType:", ns("vide"));
    id_t discCls = K("AVCaptureDeviceDiscoverySession");
    if (discCls && respondsTo(discCls, "discoverySessionWithDeviceTypes:mediaType:position:")) {
        id_t types[1]; types[0] = ns("AVCaptureDeviceTypeBuiltInWideAngleCamera");
        id_t sess = ((id_t (*)(id_t, SEL_T, id_t, id_t, long))objc_msgSend)(
            discCls, S("discoverySessionWithDeviceTypes:mediaType:position:"),
            arrOf(types, 1), ns("vide"), front ? 2L : 1L);
        id_t devs = sess ? m0(sess, "devices") : NULL;
        if (devs && countOf(devs) > 0) return atIndex(devs, 0);
    }
    return respondsTo(devCls, "defaultDeviceWithMediaType:")
         ? m1(devCls, "defaultDeviceWithMediaType:", ns("vide")) : NULL;
}
/* camflip.coord 翻转画面歪根因:旧版所有摄像头/连接盲设90度,17PM前置
   (方形Center Stage传感器)竖屏正确角不是90,翻前置必横转被宽框裁切显歪。
   改走 AVCaptureDeviceRotationCoordinator 按当前设备+预览层给角,预览与
   输出同用 preview 角(所见即成片,竖屏锁定界面口径),capture角只记日志对照。
   设前查 isVideoRotationAngleSupported:(不支持硬设会抛异常),设后读回打日志。 */
static signed char camBoolD(id_t o, const char *sel, double a) {
    return ((signed char (*)(id_t, SEL_T, double))objc_msgSend)(o, S(sel), a);
}
static void camMakeRotCoord(id_t dev) {
    if (g_camRotCoord) { v0(g_camRotCoord, "release"); g_camRotCoord = NULL; }
    id_t cls = K("AVCaptureDeviceRotationCoordinator");
    if (!cls || !dev || !g_camPreview) return;
    id_t c = ((id_t (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
        m0(cls, "alloc"), S("initWithDevice:previewLayer:"), dev, g_camPreview);
    g_camRotCoord = c;   /* alloc 持有,releaseAll/下次重建释放 */
}
static void camOrientConn(id_t conn, const char *kind, const char *phase) {
    if (!conn) { crumbLog("cam.orient phase=%s kind=%s conn=nil front=%d seq=%d", phase, kind, g_camFront, g_camFlipSeq); return; }
    double req = -1, capAngle = -1;
    if (g_camRotCoord && respondsTo(g_camRotCoord, "videoRotationAngleForHorizonLevelPreview"))
        req = mDouble(g_camRotCoord, "videoRotationAngleForHorizonLevelPreview");
    if (g_camRotCoord && respondsTo(g_camRotCoord, "videoRotationAngleForHorizonLevelCapture"))
        capAngle = mDouble(g_camRotCoord, "videoRotationAngleForHorizonLevelCapture");
    if (req < 0) req = g_camFront ? 0.0 : 90.0; /* camflip.coord 无协调器兜底:前置0后置90,非常规路径 */
    int supported = -1;
    if (respondsTo(conn, "isVideoRotationAngleSupported:"))
        supported = camBoolD(conn, "isVideoRotationAngleSupported:", req) ? 1 : 0;
    if (supported != 0 && respondsTo(conn, "setVideoRotationAngle:"))
        mD(conn, "setVideoRotationAngle:", req);
    else if (!respondsTo(conn, "setVideoRotationAngle:") &&
             respondsTo(conn, "isVideoOrientationSupported") &&
             mBool0(conn, "isVideoOrientationSupported") &&
             respondsTo(conn, "setVideoOrientation:"))
        /* legacy.camorient:iOS16无RotationCoordinator/rotationAngle,回退旧videoOrientation竖屏=1 */
        v1Long(conn, "setVideoOrientation:", 1);
    else if (supported == 0)
        crumbLog("cam.orient phase=%s kind=%s req=%.0f unsupported不硬设 front=%d", phase, kind, req, g_camFront);
    /* bugfix.cammirror 真实方向:一律不镜像,所见即真实,成片字不反 */
    if (respondsTo(conn, "isVideoMirroringSupported") &&
        mBool0(conn, "isVideoMirroringSupported")) {
        if (respondsTo(conn, "setAutomaticallyAdjustsVideoMirroring:"))
            vBool(conn, "setAutomaticallyAdjustsVideoMirroring:", 0);
        if (respondsTo(conn, "setVideoMirrored:"))
            vBool(conn, "setVideoMirrored:", 0);
    }
    double readAngle = respondsTo(conn, "videoRotationAngle") ? mDouble(conn, "videoRotationAngle") : -1;
    long devPos = g_camDevice && respondsTo(g_camDevice, "position") ? (long)mLL(g_camDevice, "position") : -1;
    int mirrored = respondsTo(conn, "isVideoMirrored") ? (mBool0(conn, "isVideoMirrored") ? 1 : 0) : -1;
    int autoMir = respondsTo(conn, "automaticallyAdjustsVideoMirroring") ? (mBool0(conn, "automaticallyAdjustsVideoMirroring") ? 1 : 0) : -1;
    crumbLog("cam.orient seq=%d phase=%s kind=%s front=%d devicePos=%ld req=%.0f cap=%.0f supported=%d read=%.0f mirrored=%d autoMirror=%d coord=%d",
             g_camFlipSeq, phase, kind, g_camFront, devPos, req, capAngle, supported, readAngle, mirrored, autoMir, g_camRotCoord ? 1 : 0);
}
static void camOrientAll(const char *phase) {
    if (g_camPreview && respondsTo(g_camPreview, "connection"))
        camOrientConn(m0(g_camPreview, "connection"), "preview", phase);
    if (g_camPhotoOut && respondsTo(g_camPhotoOut, "connectionWithMediaType:"))
        camOrientConn(m1(g_camPhotoOut, "connectionWithMediaType:", ns("vide")), "photo", phase);
    if (g_camMovieOut && respondsTo(g_camMovieOut, "connectionWithMediaType:"))
        camOrientConn(m1(g_camMovieOut, "connectionWithMediaType:", ns("vide")), "movie", phase);
}
static void onCamOrientLater(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (!g_camMask || !g_camSession) return;
    camOrientAll("flip+350ms"); /* camflip.coord 系统异步重置连接后延时重设读回 */
}
static int camBuildSession(id_t previewHost, double pw, double ph) {
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",
           RTLD_NOW_LAZY);
    id_t sessCls = K("AVCaptureSession");
    id_t dev = camDeviceFor(g_camFront);
    if (!sessCls || !dev) return 0;
    id_t session = m0(m0(sessCls, "alloc"), "init");
    if (!session) return 0;
    if (respondsTo(session, "setSessionPreset:"))
        v1(session, "setSessionPreset:", ns("AVCaptureSessionPresetPhoto"));
    id_t inCls = K("AVCaptureDeviceInput");
    id_t input = inCls ? ((id_t (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
        inCls, S("deviceInputWithDevice:error:"), dev, NULL) : NULL;
    if (!input || !((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
            session, S("canAddInput:"), input)) {
        v0(session, "release"); return 0;
    }
    v1(session, "addInput:", input);
    /* 视频带声音:麦克风输入(没权限也不挡画面) */
    id_t micCls = K("AVCaptureDevice");
    id_t mic = micCls && respondsTo(micCls, "defaultDeviceWithMediaType:")
             ? m1(micCls, "defaultDeviceWithMediaType:", ns("soun")) : NULL;
    if (mic && inCls) {
        id_t micIn = ((id_t (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
            inCls, S("deviceInputWithDevice:error:"), mic, NULL);
        if (micIn && ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
                session, S("canAddInput:"), micIn))
            v1(session, "addInput:", micIn);
    }
    id_t photoOut = m0(m0(K("AVCapturePhotoOutput"), "alloc"), "init");
    if (photoOut && ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
            session, S("canAddOutput:"), photoOut))
        v1(session, "addOutput:", photoOut);
    id_t movieOut = m0(m0(K("AVCaptureMovieFileOutput"), "alloc"), "init");
    if (movieOut && ((int (*)(id_t, SEL_T, id_t))objc_msgSend)(
            session, S("canAddOutput:"), movieOut))
        v1(session, "addOutput:", movieOut);
    id_t prevCls = K("AVCaptureVideoPreviewLayer");
    id_t preview = prevCls ? ((id_t (*)(id_t, SEL_T, id_t))objc_msgSend)(
        m0(prevCls, "alloc"), S("initWithSession:"), session) : NULL;
    if (!preview) { v0(session, "release"); return 0; }
    vR(preview, "setFrame:", RECT(0, 0, pw, ph));
    if (respondsTo(preview, "setVideoGravity:"))
        v1(preview, "setVideoGravity:", ns("AVLayerVideoGravityResizeAspectFill"));
    mD(preview, "setCornerRadius:", 22.0);
    vBool(preview, "setMasksToBounds:", 1);
    id_t hostLayer = m0(previewHost, "layer");
    if (hostLayer) v1(hostLayer, "addSublayer:", preview);
    g_camSession = session; g_camDevice = m0(dev, "retain");
    g_camInput = m0(input, "retain");
    g_camPhotoOut = photoOut ? m0(photoOut, "retain") : NULL;
    g_camMovieOut = movieOut ? m0(movieOut, "retain") : NULL;
    g_camPreview = preview;
    camMakeRotCoord(dev); camOrientAll("build"); /* camflip.coord */
    /* startRunning 可能阻塞,后台线程启动,画面在控件里出 */
    id_t thrCls = K("NSThread");
    if (thrCls && respondsTo(thrCls, "detachNewThreadSelector:toTarget:withObject:")) {
        ((void (*)(id_t, SEL_T, SEL_T, id_t, id_t))objc_msgSend)(
            thrCls, S("detachNewThreadSelector:toTarget:withObject:"),
            S("startRunning"), session, NULL);
    } else v0(session, "startRunning");
    crumbLog("相机控件会话启动 front=%d mode=%d", g_camFront, g_camMode);
    return 1;
}
static void camBuildUI(long auth) {
    if (g_camMask) return;
    if (g_camAnchor) v0(g_camAnchor, "release");
    g_camAnchor = m0(dbQuickToolAnchor(g_camMode ? 2 : 1), "retain");
    if (auth != 3) {
        showNotice("相机打不开",
                   "相机权限没开。去系统设置里允许本应用使用相机后再点拍摄，画面会在控件里显示。",
                   2);
        if (g_camPaused) { g_camPaused = 0; dbContainerPause(0); }
        if (g_camAnchor) { v0(g_camAnchor, "release"); g_camAnchor = NULL; }
        return;
    }
    double bodyH = ctlBodyH();   /* 统一主体高 */
    if (!ctlConnectedCard(&g_camCtl, dbQuickToolAnchor(g_camMode ? 2 : 1), g_camMode ? "视频" : "拍摄",
                          CAM_TAG_CLOSE, CAM_TAG_CLOSE, bodyH)) {
        crumbLog("ai.quickvideotap 相机控件卡建失败 mode=%d 不静默", g_camMode);
        showNotice(g_camMode ? "视频打不开" : "拍摄打不开", "控件没建起来，再点一次试试。", 2);
        if (g_camPaused) { g_camPaused = 0; dbContainerPause(0); }
        if (g_camAnchor) { v0(g_camAnchor, "release"); g_camAnchor = NULL; }
        return;
    }
    id_t mask = g_camCtl.mask, card = g_camCtl.card;
    double cardW = g_camCtl.cardW, bh = g_camCtl.bodyH;
    g_camMask = mask; g_camCard = card;
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, cardW - 140, 28,
             g_camMode ? "视频" : "拍摄", CE_TOOL_TITLE_FS, 0.36, ceInk());
    g_camStateLab = newLabel(card, 20, 42, cardW - 40, 20, "", 12.5, 0.06, ceMuted());
    id_t closeBtn = btnGhost("❌", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    newTap(closeBtn, "doMuse:", CAM_TAG_CLOSE);
    v1(card, "addSubview:", closeBtn);
    double segW = (cardW - 40.0 - 8.0) / 2.0;
    g_camModePhotoBtn = btnGhost("拍摄", RECT(20, 64, segW, CE_BTN_H), CE_BTN_FS);
    newTap(g_camModePhotoBtn, "doMuse:", CAM_TAG_MODE_PHOTO);
    v1(card, "addSubview:", g_camModePhotoBtn);
    g_camModeVideoBtn = btnGhost("视频", RECT(20 + segW + 8, 64, segW, CE_BTN_H), CE_BTN_FS);
    newTap(g_camModeVideoBtn, "doMuse:", CAM_TAG_MODE_VIDEO);
    v1(card, "addSubview:", g_camModeVideoBtn);
    double prevY = 106.0, prevH = bh - prevY - 96.0; prevH = (cardW - 24) * 0.84; if (prevH > bh - prevY - 96.0) prevH = bh - prevY - 96.0; /* bugfix.camaspect 宽矩形非近方 */
    if (prevH < 180.0) prevH = 180.0;
    id_t host = initFrame(C("UIView"), RECT(12, prevY, cardW - 24, prevH));
    v1(host, "setBackgroundColor:", rgbd(0.05, 0.06, 0.08, 1.0));
    roundView(host, 22.0); vBool(host, "setClipsToBounds:", 1);
    v1(card, "addSubview:", host);
    if (!camBuildSession(host, cardW - 24, prevH)) {
        id_t e = newLabel(host, 16, prevH / 2.0 - 24, cardW - 56, 48,
                          "相机画面出不来，这台设备可能没有可用相机。去系统设置确认相机权限后再试。",
                          13.5, 0.08, ceWhite());
        if (e) { v1Long(e, "setTextAlignment:", 1); v1Long(e, "setNumberOfLines:", 0); }
    }
    double by = prevY + prevH + 14.0;
    id_t flip = btnGhost("翻转", RECT(18, by + 16, 76, CE_BTN_H), CE_BTN_FS);
    newTap(flip, "doMuse:", CAM_TAG_FLIP);
    v1(card, "addSubview:", flip);
    g_camShutterBtn = btnGhost("●", RECT(cardW / 2.0 - 34, by, 68, 68), 30);
    if (respondsTo(g_camShutterBtn, "setAccessibilityLabel:"))
        v1(g_camShutterBtn, "setAccessibilityLabel:", ns("拍照或录像"));
    newTap(g_camShutterBtn, "doMuse:", CAM_TAG_SHUTTER);
    v1(card, "addSubview:", g_camShutterBtn);
    camStateRefresh();
    presentModal(mask, card, dbQuickToolAnchor(g_camMode ? 2 : 1));
}
static void camConfirmShow(const char *path, int mode) {
    /* bugfix.camconfirm 拍完先确认:使用进托盘/重拍删暂存回拍摄,不直接进待选 */
    if (!g_camCard || !path || !path[0]) return;
    snprintf(g_camPendingPath, sizeof(g_camPendingPath), "%s", path);
    g_camPendingMode = mode;
    CGRect_t cf = frameOf(g_camCard); cf.size.h = g_camCtl.bodyH > 0 ? g_camCtl.bodyH + 12 : cf.size.h; /* bugfix.camconfirm 按bodyH */
    /* 2026-12-27用户定:预览区底色不再白底、照片四周不留白边——
       面板本体与「+」功能面板同一块液态玻璃,照片按自身比例缩到
       刚好贴边并给圆角,白边收敛掉 */
    id_t ov = initFrame(C("UIView"), RECT(12, 100, cf.size.w - 24, cf.size.h - 116));
    applyGlassUnified(ov, 22.0);
    v1(ov, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(ov, "setClipsToBounds:", 1);
    double boxW = cf.size.w - 24.0;
    double boxH = cf.size.h - 196.0;
    if (boxH < 120.0) boxH = 120.0;
    double ivW = boxW, ivH = boxH, ivX = 0, ivY = 0;
    {   /* 按真实像素比例定框,只留极小内边距,照片四周贴住 */
        CGSize_t isz = {0, 0};
        id_t img0 = (mode == 0) ? m1(K("UIImage"), "imageWithContentsOfFile:", ns(path)) : NULL;
        if (img0) isz = ((CGSize_t(*)(id_t, SEL_T))objc_msgSend)(img0, S("size"));
        if (isz.w > 1.0 && isz.h > 1.0) {
            double pad = 0.0;   /* 用户定:白色收敛,照片刚好贴住预览区 */
            double aw = boxW - pad * 2.0, ah = boxH - pad * 2.0;
            double k = aw / isz.w; if (isz.h * k > ah) k = ah / isz.h;
            ivW = isz.w * k; ivH = isz.h * k;
            ivX = (boxW - ivW) / 2.0; ivY = (boxH - ivH) / 2.0;
        }
    }
    id_t iv = initFrame(C("UIImageView"), RECT(ivX, ivY, ivW, ivH));
    v1Long(iv, "setContentMode:", 1); vBool(iv, "setClipsToBounds:", 1); /* aspectFit完整成片 */
    roundView(iv, 16.0); dbRound(iv, 16.0);   /* 照片自身圆角 */
    if (mode == 1) { id_t pl = newLabel(ov, (boxW-64)/2, (boxH-64)/2, 64, 64, "▶", 44, 0.30, ceInk()); v1Long(pl, "setTextAlignment:", 1); }
    if (mode == 0) { id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(path)); if (img) v1(iv, "setImage:", img); }
    v1(ov, "addSubview:", iv);
    const char *base = strrchr(path, '/'); base = base ? base + 1 : path;
    char lab[240]; snprintf(lab, sizeof(lab), "%s · %s", mode ? "视频拍好了" : "照片拍好了", base);
    id_t lb = newLabel(ov, 14, cf.size.h - 216, cf.size.w - 52, 22, lab, 13, 0.20, ceInk());
    vBool(lb, "setAdjustsFontSizeToFitWidth:", 1);
    double bw = (cf.size.w - 24 - 36) / 2.0;
    id_t re = btnGhost(mode ? "重录" : "重拍", RECT(12, cf.size.h - 188, bw, 44), 15);
    newTap(re, "doMuse:", CAM_TAG_RETAKE); v1(ov, "addSubview:", re);
    id_t use = btnPrimary("使用", RECT(24 + bw, cf.size.h - 188, bw, 44), 15);
    newTap(use, "doMuse:", CAM_TAG_USE); v1(ov, "addSubview:", use);
    v1(g_camCard, "addSubview:", ov);
    g_camConfirmView = ov;
    crumbLog("相机控件拍完待确认 mode=%d file=%s bugfix.camconfirm", mode, base);
}
static void camConfirmUse(void) {
    if (!g_camPendingPath[0]) return;
    char path[MAX_PATH]; snprintf(path, sizeof(path), "%s", g_camPendingPath);
    if (g_dbTrayN >= DB_TRAY_MAX || dbFileSize(path) > 12LL * 1024 * 1024 || dbFileSize(path) <= 0) {
        dbNote(g_dbTrayN >= DB_TRAY_MAX ? "附件最多 10 个，已满，先删掉几个再使用" : "这个文件超 12MB 或为空，托盘装不下，可重拍");
        return; } /* bugfix.camconfirm 先校验后关,不丢片 */
    g_camPendingPath[0] = 0; g_camConfirmView = NULL;
    int before = g_dbTrayN; camClose();
    musePickedURL(m1(K("NSURL"), "fileURLWithPath:", ns(path)));
    if (g_dbTrayN > before) unlink(path); /* 复制件进托盘,删pending原文件 */
    crumbLog("相机控件确认使用进托盘 bugfix.camconfirm");
}
static void camConfirmRetake(void) {
    if (g_camPendingPath[0]) unlink(g_camPendingPath);
    g_camPendingPath[0] = 0;
    if (g_camConfirmView) v0(g_camConfirmView, "removeFromSuperview");
    g_camConfirmView = NULL; camStateRefresh();
    crumbLog("相机控件重拍删暂存 bugfix.camconfirm");
}
static void dbCamShow(id_t sender, int mode) {
    if (g_camMask) {
        if (g_camMode == mode) { camClose(); return; }
        g_camMode = mode; camStateRefresh(); return;
    }
    if (g_dbSendPhase) { showNotice("正在发送", "等这一条发完再拍摄。", 3); return; }
    if (g_dbTrayN >= DB_TRAY_MAX) {
        showNotice("附件太多了", "一次最多暂存 10 个，先发送或删掉几个。", 2);
        return;
    }
    dismissKeyboard();
    dbContainerPause(1); g_camPaused = 1;
    g_camMode = mode; g_camFront = 0; g_camRecording = 0; g_camBusy = 0;
    (void)sender; g_camAnchor = m0(dbQuickToolAnchor(mode ? 2 : 1), "retain");
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation",
           RTLD_NOW_LAZY);
    id_t devCls = K("AVCaptureDevice");
    long auth = devCls && respondsTo(devCls, "authorizationStatusForMediaType:")
        ? (long)((long (*)(id_t, SEL_T, id_t))objc_msgSend)(
              devCls, S("authorizationStatusForMediaType:"), ns("vide")) : 0;
    crumbLog("相机控件打开 mode=%d auth=%ld 画面在控件里", mode, auth);
    if (auth == 3) { camBuildUI(3); return; }
    if (auth == 0 && devCls &&
        respondsTo(devCls, "requestAccessForMediaType:completionHandler:")) {
        void (^handler)(int) = ^(int granted) {
            refMain(^(void) { camBuildUI(granted ? 3 : 2); });
        };
        ((void (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
            devCls, S("requestAccessForMediaType:completionHandler:"),
            ns("vide"), _Block_copy(handler));
        return;
    }
    camBuildUI(auth);
}
static void camFlip(void) {
    if (!g_camMask) return;
    if (g_camRecording || g_camBusy) { /* camflip.guard 忙时翻转给反馈不静默 */
        crumbLog("cam.flip blocked recording=%d busy=%d front=%d", g_camRecording, g_camBusy, g_camFront);
        dbNote(g_camRecording ? "录像中不能翻转，停录后再翻" : "正在处理，稍后再翻转");
        return;
    }
    g_camFront = !g_camFront;
    id_t dev = camDeviceFor(g_camFront);
    id_t inCls = K("AVCaptureDeviceInput");
    id_t input = dev && inCls ? ((id_t (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
        inCls, S("deviceInputWithDevice:error:"), dev, NULL) : NULL;
    if (!input || !g_camSession) { g_camFront = !g_camFront; dbNote("翻转失败"); return; }
    v0(g_camSession, "beginConfiguration");
    if (g_camInput) v1(g_camSession, "removeInput:", g_camInput);
    if (((int (*)(id_t, SEL_T, id_t))objc_msgSend)(g_camSession, S("canAddInput:"), input)) {
        v1(g_camSession, "addInput:", input);
        if (g_camInput) v0(g_camInput, "release");
        g_camInput = m0(input, "retain");
        if (g_camDevice) v0(g_camDevice, "release");
        g_camDevice = m0(dev, "retain");
    } else {
        if (g_camInput) v1(g_camSession, "addInput:", g_camInput);
        g_camFront = !g_camFront; /* camflip.rollback canAdd失败回滚状态不串位 */
        v0(g_camSession, "commitConfiguration");
        camStateRefresh(); dbNote("翻转失败，还是原来的摄像头");
        crumbLog("cam.flip canAdd失败回滚 front=%d", g_camFront);
        return;
    }
    v0(g_camSession, "commitConfiguration");
    g_camFlipSeq++;
    camMakeRotCoord(g_camDevice); camOrientAll("flip-post"); /* camflip.coord 新设备重建协调器三连接同设 */
    if (g_actionTarget) dbLater("doCamOrient:", NULL, 0.35);
    camStateRefresh();
    crumbLog("相机控件翻转 front=%d seq=%d", g_camFront, g_camFlipSeq);
}
static void camShutter(void) {
    if (!g_camMask || g_camBusy == 1) return;
    if (g_camMode == 1) {   /* 视频也在控件里录 */
        if (g_camRecording) {
            if (g_camMovieOut) v0(g_camMovieOut, "stopRecording");
            return;
        }
        if (!g_camMovieOut) { dbNote("录像出不来，相机不可用"); return; }
        char dir[MAX_PATH];
        snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
        dbMkdirs(dir);
        { char stamp[24]; dbTimeStamp(stamp, sizeof(stamp));
          snprintf(g_camMoviePath, sizeof(g_camMoviePath), "%s/video-%s.mov", dir, stamp); } /* bugfix.camname */
        if (g_camMovieOut && respondsTo(g_camMovieOut, "connectionWithMediaType:")) {
            id_t conn = m1(g_camMovieOut, "connectionWithMediaType:", ns("vide"));
            camOrientConn(conn, "movie", "shutter");
        }
        g_camRecording = 1; g_camStartAt = dbNow();
        ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
            g_camMovieOut, S("startRecordingToOutputFileURL:recordingDelegate:"),
            m1(K("NSURL"), "fileURLWithPath:", ns(g_camMoviePath)),
            g_actionTarget);
        camStateRefresh();
        if (g_actionTarget)
            dbLater("doCamTick:", NULL, 0.5);
        crumbLog("相机控件开始录像");
        return;
    }
    if (!g_camPhotoOut) { dbNote("拍照出不来，相机不可用"); return; }
    g_camBusy = 1;
    id_t setCls = K("AVCapturePhotoSettings");
    id_t settings = setCls && respondsTo(setCls, "photoSettings")
                  ? m0(setCls, "photoSettings") : NULL;
    if (!settings) { g_camBusy = 0; dbNote("拍照出不来，再试一次"); return; }
    if (g_camPhotoOut && respondsTo(g_camPhotoOut, "connectionWithMediaType:")) {
        id_t conn = m1(g_camPhotoOut, "connectionWithMediaType:", ns("vide"));
        camOrientConn(conn, "photo", "shutter");
    }
    ((void (*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(
        g_camPhotoOut, S("capturePhotoWithSettings:delegate:"),
        settings, g_actionTarget);
    crumbLog("相机控件拍照");
}
static void onCamTick(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd; (void)obj;
    if (!g_camMask || !g_camRecording) return;
    camStateRefresh();
    if (g_actionTarget) dbLater("doCamTick:", NULL, 0.5);
}
static void onCamPhoto(id_t self, SEL_T cmd, id_t output, id_t photo, id_t err) {
    (void)self; (void)cmd; (void)output;
    id_t data = (!err && photo && respondsTo(photo, "fileDataRepresentation"))
              ? m0(photo, "fileDataRepresentation") : NULL;
    id_t dataCopy = data ? m0(data, "retain") : NULL;
    int gen = g_camGen;
    refMain(^(void) {
        if (gen != g_camGen || !g_camMask) { if (dataCopy) v0(dataCopy, "release"); return; }
        g_camBusy = 0;
        if (!dataCopy || lengthOf(dataCopy) == 0) {
            if (dataCopy) v0(dataCopy, "release");
            showNotice("照片拍不下来", "再点一次 ● 试试。", 2);
            return;
        }
        char dir[MAX_PATH], dst[MAX_PATH];
        snprintf(dir, sizeof(dir), "%s/Documents/exports/muse-ref", g_root);
        dbMkdirs(dir);
        { char stamp[24]; dbTimeStamp(stamp, sizeof(stamp));
          snprintf(dst, sizeof(dst), "%s/photo-%s.jpg", dir, stamp); } /* bugfix.camname */
        int ok = m2(dataCopy, "writeToFile:atomically:", ns(dst), (id_t)1) ? 1 : 0;
        v0(dataCopy, "release");
        if (!ok) { showNotice("照片存不下来", "再拍一次试试。", 2); return; }
        camConfirmShow(dst, 0);
        crumbLog("相机控件照片待确认");
    });
}
static void onCamMovie(id_t self, SEL_T cmd, id_t output, id_t url,
                       id_t conns, id_t err) {
    (void)self; (void)cmd; (void)output; (void)conns;
    char path[MAX_PATH];
    const char *p = url && respondsTo(url, "path") ? utf8(m0(url, "path")) : NULL;
    snprintf(path, sizeof(path), "%s", p && p[0] ? p : g_camMoviePath);
    int hasErr = err ? 1 : 0;
    char *pathCopy = dbDup(path);
    refMain(^(void) {
        g_camRecording = 0;
        int wantClose = g_camBusy == 2;
        g_camBusy = 0;
        long long sz = pathCopy ? dbFileSize(pathCopy) : -1;
        crumbLog("相机控件录像结束 err=%d size=%lld", hasErr, sz);
        if (sz <= 0) {
            free(pathCopy);
            camStateRefresh();
            showNotice("录像没存下来", "再录一次试试。", 2);
            return;
        }
        if (wantClose) dbNote("录像已保存，确认后进托盘");
        camConfirmShow(pathCopy, 1);
        free(pathCopy);
        crumbLog("相机控件视频待确认");
    });
}

/* 文件控件(2026-12-26 01:09 用户定把系统文件界面拿到控件里;
   01:15 用户截图纠正:要文件 App 浏览界面——我的 iPhone 文件夹
   网格/搜索/底部最近项目·共享·浏览)。旧版嵌 UIDocumentPicker
   选择器只是最近列表式,不对;改嵌 UIDocumentBrowserViewController
   系统文档浏览器(ceDocBrowser),其自带界面即文件夹网格/搜索/
   最近·共享·浏览/我的iPhone·iCloud·第三方位置。public.item+
   public.data 全类型多选,delegate 回调安全作用域原文件 URL,
   musePickedURL 同步拷进 exports/muse-ref 进托盘(先拷后关控件)。
   限制明说:无公开 API 指定初始浏览页/位置(directoryURL 只是
   选择器的初始目录),浏览器自带恢复上次位置,不能假报直达
   「我的 iPhone」;浏览器官方口径为文档型 App 根 VC,嵌入子 VC
   为非官方用法,真机若空白/不可交互,点右上「全屏」走模态
   选择器(dbOpenDocPicker)兜底;沙盒外文件仍只能经系统授权,
   不能绕过沙盒直读其它 App 私有目录。旧沙盒列表代码保留未用。 */
#define FILE_TAG_CLOSE 24720
#define FILE_TAG_CONFIRM 24721
#define FILE_TAG_BACK 24722
#define FILE_TAG_FULL 24723   /* 嵌入空白时手动全屏兜底 */
#define FILE_ROW0 25100
#define FILE_PV0 25400   /* file.preview 预览钮 */
#define FILE_TAG_PVSEL 24724   /* file.preview 预览内选中发送 */
#define FILE_MAX 200
static id_t g_fileMask, g_fileCard, g_fileAnchor, g_fileScroll, g_fileTitleLab;
static CtlCard g_fileCtl;   /* 文件独立控件状态 */
static id_t g_fileConfirmBtn, g_fileBackBtn;
static id_t g_filePickerVC;   /* 嵌入控件的系统文档选择器(保活) */
static char g_fileDir[MAX_PATH], g_fileRoot[MAX_PATH];
static char g_fileNames[FILE_MAX][256];   /* file.folderopen 长文件夹名不截断,截断后路径不存在点不开 */
static int g_fileIsDir[FILE_MAX], g_fileN, g_filePaused;
static char g_fileSel[DB_TRAY_MAX][MAX_PATH];
static int g_fileSelN, g_fileLimit;
static double g_fileCardW, g_fileBodyH;
static int g_filePvIdx = -1;   /* file.preview 当前预览行 */
static void fileClose(void) {
    if (!g_fileMask && !g_filePickerVC) return;
    id_t mask = g_fileMask, card = g_fileCard, anchor = g_fileAnchor;
    id_t picker = g_filePickerVC; g_filePickerVC = NULL;
    g_fileMask = NULL; g_fileCard = NULL; g_fileAnchor = NULL;
    if (picker) {
        if (respondsTo(picker, "willMoveToParentViewController:"))
            v1(picker, "willMoveToParentViewController:", NULL);
        id_t pv = m0(picker, "view");
        if (pv) v0(pv, "removeFromSuperview");
        if (respondsTo(picker, "removeFromParentViewController"))
            v0(picker, "removeFromParentViewController");
        v0(picker, "release");
    }
    g_fileScroll = NULL; g_fileTitleLab = NULL;
    g_fileConfirmBtn = NULL; g_fileBackBtn = NULL;
    g_fileN = 0; g_fileSelN = 0;
    if (g_filePaused) { g_filePaused = 0; dbContainerPause(0); }
    if (mask) dismissModal(mask, card, dbQuickToolAnchor(3));
    if (anchor) v0(anchor, "release");
    crumbLog("文件控件关闭 系统文档浏览器已摘除");
}
static int fileSelPos(const char *path) {
    for (int i = 0; i < g_fileSelN; i++)
        if (!strcmp(g_fileSel[i], path)) return i;
    return -1;
}
static void fileRefreshHead(void) {
    if (g_fileTitleLab) {
        const char *rel = g_fileDir + strlen(g_fileRoot);
        char t[220];
        snprintf(t, sizeof(t), "我的 iPhone/Documents%s · 最多 10 个 · 已选 %d/10",
                 rel[0] ? rel : "", g_dbTrayN + g_fileSelN); /* bugfix.tray10 */
        v1(g_fileTitleLab, "setText:", ns(t));
    }
    if (g_fileBackBtn)
        mD(g_fileBackBtn, "setAlpha:", strcmp(g_fileDir, g_fileRoot) ? 1.0 : 0.35);
    if (g_fileConfirmBtn)
        mD(g_fileConfirmBtn, "setAlpha:", g_fileSelN > 0 ? 1.0 : 0.45);
}

/* file.preview 图片/视频有预览图,文本/网页/PDF点开预览(2026-12-27用户定):
   网格图片降采样缩略图、视频抽帧封面+播放标,眼钮点开统一预览容器;
   点格本体仍多选发送,预览内可选中发送。 */
static int fileKindOf(const char *name) {
    const char *e = name ? strrchr(name, '.') : NULL;
    if (!e || !e[1]) return 0;
    e++;
    static const char *img[] = {"jpg","jpeg","png","gif","webp","heic","heif","bmp",NULL};
    static const char *vid[] = {"mp4","mov","m4v",NULL};
    static const char *txt[] = {"txt","md","log","json","csv","xml","yml","yaml","ini","plist",NULL};
    static const char *web[] = {"html","htm","pdf","doc","docx","xls","xlsx","ppt","pptx","rtf",NULL};
    for (int i = 0; img[i]; i++) if (!strcasecmp(e, img[i])) return 1;
    for (int i = 0; vid[i]; i++) if (!strcasecmp(e, vid[i])) return 3;
    for (int i = 0; txt[i]; i++) if (!strcasecmp(e, txt[i])) return 4;
    for (int i = 0; web[i]; i++) if (!strcasecmp(e, web[i])) return 5;
    return 0;
}
/* ai.p24 视频真帧封面(并发):不看网页给的抖音占位图,直接从视频源抽首帧。
   同一时刻最多 4 路并行,谁先抽完谁先上封面,不排队等确认。 */
typedef struct { char key[24]; char src[900]; char out[MAX_PATH]; } DbVfJob;
/* CeCMTime typedef 在35旧控件移植段 */
static id_t fileVideoThumb(const char *path) {
    dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
    id_t assetCls = K("AVURLAsset"), genCls = K("AVAssetImageGenerator");
    if (!assetCls || !genCls) return NULL;
    id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(path));
    id_t asset = url ? m2(assetCls, "URLAssetWithURL:options:", url, NULL) : NULL;
    id_t gen = asset ? m1(genCls, "assetImageGeneratorWithAsset:", asset) : NULL;
    if (!gen) return NULL;
    if (respondsTo(gen, "setAppliesPreferredTrackTransform:"))
        vBool(gen, "setAppliesPreferredTrackTransform:", 1);
    if (respondsTo(gen, "setMaximumSize:"))
        vSize(gen, "setMaximumSize:", (CGSize_t){360, 360});
    CeCMTime t = { 600, 600, 1, 0 };   /* 1秒处抽帧避黑帧 */
    void *cg = ((void *(*)(id_t, SEL_T, CeCMTime, void *, void *))objc_msgSend)(
        gen, S("copyCGImageAtTime:actualTime:error:"), t, NULL, NULL);
    if (!cg) return NULL;
    id_t img = ((id_t (*)(id_t, SEL_T, void *, double, long))objc_msgSend)(
        K("UIImage"), S("imageWithCGImage:scale:orientation:"), cg, 2.0, 0L);
    /* CGImageRef 释放:CFRelease 经 dlsym,拿不到也不崩(小图泄漏封顶) */
    void *cf = dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", 2);
    void (*rel)(void *) = cf ? (void (*)(void *))dlsym(cf, "CFRelease") : NULL;
    if (rel) rel(cg);
    return img;
}
/* 文件网格视频缩略图异步抽帧:主线程只查缓存/贴图,抽帧在后台
   (上限 2 路),完成回主线程原地贴进对应格,不重渲染不跳滚动位。
   缓存 key=路径+大小,含失败负缓存防反复抽坏文件。 */
#define FILE_THUMB0 25700
typedef struct FileThumbJob {
    char path[MAX_PATH]; char key[MAX_PATH + 32];
    int idx, gen;
    struct FileThumbJob *next;
} FileThumbJob;
typedef struct FileThumbDone {
    char path[MAX_PATH]; int idx, gen; id_t img;   /* img retained */
    struct FileThumbDone *next;
} FileThumbDone;
static char g_ftKey[64][MAX_PATH + 32];
static id_t g_ftImg[64];            /* retained;NULL=负缓存 */
static int g_ftN, g_ftBusy, g_fileThumbGen;
static FileThumbJob *g_ftQueue, *g_ftQueueTail;
static FileThumbDone *g_ftDone;
static volatile int g_ftLock;
static id_t g_ftStub;
static void ftLock(void) {
    while (!__sync_bool_compare_and_swap(&g_ftLock, 0, 1)) usleep(200);   /* 纯忙等会饿死持有者/发热,与全仓自旋锁一致 */
}
static void ftUnlock(void) { __sync_lock_release(&g_ftLock); }
static void fileThumbKeyOf(const char *path, char *out, size_t cap) {
    snprintf(out, cap, "%s|%lld", path, dbFileSize(path));
}
/* 主线程查缓存:命中返图(缓存持有),负缓存 *found=1 返 NULL */
static id_t fileThumbLookup(const char *key, int *found) {
    *found = 0;
    ftLock();
    for (int i = 0; i < g_ftN; i++)
        if (!strcmp(g_ftKey[i], key)) {
            *found = 1;
            id_t img = g_ftImg[i];
            ftUnlock();
            return img;
        }
    ftUnlock();
    return NULL;
}
static void fileThumbWakeMain(void) {
    if (!g_actionTarget || !g_ftStub) return;
    ((void (*)(id_t, SEL_T, SEL_T, id_t, char))objc_msgSend)(
        g_actionTarget, S("performSelectorOnMainThread:withObject:waitUntilDone:"),
        S("doMuse:"), g_ftStub, 0);
}
static void *fileThumbWorker(void *arg) {
    (void)arg;
    for (;;) {
        ftLock();
        FileThumbJob *j = g_ftQueue;
        if (j) {
            g_ftQueue = j->next;
            if (!g_ftQueue) g_ftQueueTail = NULL;
        }
        ftUnlock();
        if (!j) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        id_t img = fileVideoThumb(j->path);
        if (img) v0(img, "retain");
        if (pool) v0(pool, "drain");
        ftLock();
        /* 入缓存(满了轮替最旧槽) */
        int slot = -1;
        for (int i = 0; i < g_ftN; i++)
            if (!strcmp(g_ftKey[i], j->key)) { slot = i; break; }
        if (slot < 0) {
            if (g_ftN < 64) slot = g_ftN++;
            else {
                static int ftVictim;
                slot = ftVictim; ftVictim = (ftVictim + 1) & 63;
                if (g_ftImg[slot]) v0(g_ftImg[slot], "release");
            }
            snprintf(g_ftKey[slot], sizeof(g_ftKey[0]), "%s", j->key);
        } else if (g_ftImg[slot]) v0(g_ftImg[slot], "release");
        g_ftImg[slot] = img;        /* 所有权转缓存(NULL=负缓存) */
        if (img) {
            FileThumbDone *d = (FileThumbDone *)calloc(1, sizeof(FileThumbDone));
            if (d) {
                snprintf(d->path, sizeof(d->path), "%s", j->path);
                d->idx = j->idx; d->gen = j->gen;
                d->img = m0(img, "retain");
                d->next = g_ftDone; g_ftDone = d;
            }
        }
        ftUnlock();
        free(j);
        fileThumbWakeMain();
    }
    ftLock(); g_ftBusy--; ftUnlock();
    return NULL;
}
static void fileThumbQueue(int idx, const char *path, const char *key) {
    ftLock();
    for (FileThumbJob *j = g_ftQueue; j; j = j->next)
        if (!strcmp(j->key, key)) { ftUnlock(); return; }   /* 已排队去重 */
    FileThumbJob *j = (FileThumbJob *)calloc(1, sizeof(FileThumbJob));
    if (!j) { ftUnlock(); return; }
    snprintf(j->path, sizeof(j->path), "%s", path);
    snprintf(j->key, sizeof(j->key), "%s", key);
    j->idx = idx; j->gen = g_fileThumbGen;
    if (g_ftQueueTail) g_ftQueueTail->next = j; else g_ftQueue = j;
    g_ftQueueTail = j;
    int start = g_ftBusy < 2;
    if (start) g_ftBusy++;
    ftUnlock();
    if (!g_ftStub) {                /* 主线程建唤醒 stub */
        g_ftStub = initFrame(C("UIView"), RECT(0, 0, 1, 1));
        if (g_ftStub) { mLong(g_ftStub, "setTag:", 2340); v0(g_ftStub, "retain"); }
    }
    if (start) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, fileThumbWorker, NULL) == 0)
            pthread_detach(th);
        else { ftLock(); g_ftBusy--; ftUnlock(); }
    }
}
static void fileThumbApplyPending(void) {
    for (;;) {
        ftLock();
        FileThumbDone *d = g_ftDone;
        if (d) g_ftDone = d->next;
        ftUnlock();
        if (!d) return;
        /* 代次/路径双校验:渲染已换目录或格已换文件就不贴 */
        if (d->gen == g_fileThumbGen && g_fileScroll &&
            d->idx >= 0 && d->idx < g_fileN && !g_fileIsDir[d->idx]) {
            char full[MAX_PATH];
            snprintf(full, sizeof(full), "%s/%s", g_fileDir, g_fileNames[d->idx]);
            if (!strcmp(full, d->path)) {
                id_t subs = m0(g_fileScroll, "subviews");
                unsigned long sn = subs ? countOf(subs) : 0;
                for (unsigned long i = 0; i < sn; i++) {
                    id_t row = atIndex(subs, i);
                    if (!row || ((long (*)(id_t, SEL_T))objc_msgSend)(row, S("tag")) != FILE_ROW0 + d->idx) continue;
                    id_t rsubs = m0(row, "subviews");
                    unsigned long rn = rsubs ? countOf(rsubs) : 0;
                    for (unsigned long k = 0; k < rn; k++) {
                        id_t iv = atIndex(rsubs, k);
                        if (!iv || ((long (*)(id_t, SEL_T))objc_msgSend)(iv, S("tag")) != FILE_THUMB0 + d->idx)
                            continue;
                        CGRect_t rf = frameOf(row);
                        vR(iv, "setFrame:", RECT(6, 6, rf.size.w - 12, rf.size.w - 12));
                        v1Long(iv, "setContentMode:", 2);
                        vBool(iv, "setClipsToBounds:", 1);
                        roundView(iv, 12.0);
                        v1(iv, "setImage:", d->img);
                        id_t play = newLabel(row, (rf.size.w - 34) / 2,
                                             (rf.size.w - 40) / 2, 34, 34,
                                             "▶", 20, 0.3, ceWhite());
                        if (play) {
                            v1Long(play, "setTextAlignment:", 1);
                            vBool(play, "setUserInteractionEnabled:", 0);
                        }
                        break;
                    }
                    break;
                }
            }
        }
        if (d->img) v0(d->img, "release");
        free(d);
    }
}
static void filePreview(int idx) {
    if (idx < 0 || idx >= g_fileN || g_fileIsDir[idx]) return;
    char full[MAX_PATH];
    snprintf(full, sizeof(full), "%s/%s", g_fileDir, g_fileNames[idx]);
    int kind = fileKindOf(g_fileNames[idx]);
    g_filePvIdx = idx;
    int sel = fileSelPos(full) >= 0;
    const char *selLab = sel ? "取消选中" : "选中发送";
    if (kind == 3) {   /* 视频本地播,同统一容器 */
        dbPlayVideoUrl(full, g_fileNames[idx], NULL);
        const char *bl[3] = { "暂停", "分享", selLab };
        const int bt[3] = { 2317, 2318, FILE_TAG_PVSEL };
        dbPreviewSetActions(bl, bt, 3, 2);
        crumbLog("file.preview 视频预览 name=%s", g_fileNames[idx]);
        return;
    }
    if (g_dbVideoPlayer) { v0(g_dbVideoPlayer, "pause");
        v0(g_dbVideoPlayer, "release"); g_dbVideoPlayer = NULL;
        g_dbVideoPlaying = 0; }
    g_dbVideoPreviewLock = 0; /* build221 文件非视频预览解除边缘门 */
    g_pvGroupN = 0; g_pvGen++;
    snprintf(g_dbPreviewPath, sizeof(g_dbPreviewPath), "%s", full);
    dbPreviewEnsure(g_fileNames[idx]);
    if (kind == 1) {
        id_t img = m1(K("UIImage"), "imageWithContentsOfFile:", ns(full));
        CGSize_t sz = img ? ((CGSize_t (*)(id_t, SEL_T))objc_msgSend)(img, S("size"))
                          : (CGSize_t){4, 3};
        dbPreviewLayoutForMedia(sz.w, sz.h, 0);
        double hw = g_pvMediaW, hh = g_pvMediaH;
        double iw = hw, ih = hh;
        if (sz.w > 0 && sz.h / sz.w > 2.5) ih = hw * sz.h / sz.w;
        id_t scroll = initFrame(C("UIScrollView"), RECT(0, 0, hw, hh));
        mD(scroll, "setMinimumZoomScale:", 1.0);
        mD(scroll, "setMaximumZoomScale:", 4.0);
        if (g_actionTarget && respondsTo(scroll, "setDelegate:"))
            v1(scroll, "setDelegate:", g_actionTarget);
        vBool(scroll, "setShowsHorizontalScrollIndicator:", 0);
        vBool(scroll, "setShowsVerticalScrollIndicator:", 0);
        id_t iv = initFrame(C("UIImageView"), RECT(0, 0, iw, ih));
        mLong(iv, "setTag:", 2310);
        v1Long(iv, "setContentMode:", 1);
        if (img) v1(iv, "setImage:", img);
        v1(scroll, "addSubview:", iv);
        vSize(scroll, "setContentSize:", (CGSize_t){iw, ih});
        dbPreviewSwap(scroll);
    } else if (kind == 4) {
        dbPreviewLayoutForMedia(3, 4, 0);
        double hw = g_pvMediaW, hh = g_pvMediaH;
        long long fsz = dbFileSize(full);
        char *buf = (char *)malloc(512 * 1024 + 1);
        int nb = buf ? readFileBytes(full, buf, 512 * 1024) : -1;
        if (nb > 8 && fsz > 512 * 1024) nb -= 8;
        char *decoded = (buf && nb > 0) ? impDecodeNames(buf, nb) : NULL;
        const char *body = fsz == 0 ? "（空文件）"
            : decoded ? decoded : "（文本编码无法识别或内容像二进制）";
        if (decoded && !strncmp(decoded, "\xEF\xBB\xBF", 3)) body = decoded + 3;
        id_t tv = initFrame(C("UITextView"), RECT(0, 0, hw, hh));
        v1(tv, "setText:", ns(body));
        free(decoded); free(buf);
        v1(tv, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 14.5, 0.06));
        v1(tv, "setTextColor:", ceInk());
        v1(tv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(tv, "setEditable:", 0);
        vBool(tv, "setSelectable:", 1);
        dbPreviewSwap(tv);
    } else if (kind == 5) {
        dbPreviewLayoutForMedia(3, 4, 0);
        double hw = g_pvMediaW, hh = g_pvMediaH;
        dlopen("/System/Library/Frameworks/WebKit.framework/WebKit", 2);
        id_t wkCls = K("WKWebView"), cfgCls = K("WKWebViewConfiguration");
        id_t web = NULL;
        if (wkCls && cfgCls) {
            id_t cfg = m0(m0(cfgCls, "alloc"), "init");
            web = ((id_t (*)(id_t, SEL_T, CGRect_t, id_t))objc_msgSend)(
                m0(wkCls, "alloc"), S("initWithFrame:configuration:"),
                RECT(0, 0, hw, hh), cfg);
            if (cfg) v0(cfg, "release");
        }
        if (web) {
            id_t url = m1(K("NSURL"), "fileURLWithPath:", ns(full));
            id_t dir = m1(K("NSURL"), "fileURLWithPath:", ns(g_fileDir));
            if (url && respondsTo(web, "loadFileURL:allowingReadAccessToURL:"))
                m2(web, "loadFileURL:allowingReadAccessToURL:", url, dir);
            v1(web, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            dbPreviewSwap(web);
        } else {
            id_t lb = newLabel(g_pvHost, 12, 24, hw - 24, 48,
                               "网页预览组件不可用", 14, 0.1, ceMuted());
            if (lb) v1Long(lb, "setTextAlignment:", 1);
        }
    } else {
        dbPreviewLayoutForMedia(4, 3, 0);
        id_t lb = newLabel(g_pvHost, 12, 24, g_pvMediaW - 24, 64,
                           "这个格式暂不支持预览\n点下方选中发送", 14, 0.1, ceMuted());
        if (lb) { v1Long(lb, "setTextAlignment:", 1);
                  v1Long(lb, "setNumberOfLines:", 0); }
    }
    const char *bl[1] = { selLab };
    const int bt[1] = { FILE_TAG_PVSEL };
    dbPreviewSetActions(bl, bt, 1, 0);
    dbPreviewNavRefresh();
    crumbLog("file.preview 预览 kind=%d name=%s", kind, g_fileNames[idx]);
}
static void fileRender(void) {
    if (!g_fileScroll) return;
    g_fileThumbGen++;   /* 旧代次抽帧完成不贴新格 */
    id_t subs = m0(g_fileScroll, "subviews");
    unsigned long sn = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < sn; i++) {
        id_t v = atIndex(subs, i);
        if (v) v0(v, "removeFromSuperview");
    }
    g_fileN = 0;
    id_t fm = m0(K("NSFileManager"), "defaultManager");
    id_t names = fm ? m2(fm, "contentsOfDirectoryAtPath:error:",
                         ns(g_fileDir), NULL) : NULL;
    unsigned long total = names ? countOf(names) : 0;
    /* 文件夹在前,名字排序由系统数组顺序近似;逐个查类型/大小 */
    for (int pass = 0; pass < 2 && g_fileN < FILE_MAX; pass++) {
        for (unsigned long i = 0; i < total && g_fileN < FILE_MAX; i++) {
            const char *nm = utf8(atIndex(names, i));
            if (!nm || !nm[0] || nm[0] == '.') continue;
            char full[MAX_PATH];
            snprintf(full, sizeof(full), "%s/%s", g_fileDir, nm);
            id_t attrs = fm ? m2(fm, "attributesOfItemAtPath:error:",
                                 ns(full), NULL) : NULL;
            const char *ft = attrs ? utf8(m1(attrs, "objectForKey:",
                                             ns("NSFileType"))) : "";
            /* file.folderopen 符号链接/文件提供方文件夹 attributes 报
               NSFileTypeSymbolicLink 等非 Directory,旧版当文件点选不进目录;
               fileExistsAtPath:isDirectory: 跟随链接判真文件夹 */
            int isDir = dlPathIsDir(full) ||
                        (ft && !strcmp(ft, "NSFileTypeDirectory"));
            if ((pass == 0) != isDir) continue;
            snprintf(g_fileNames[g_fileN], 256, "%s", nm);
            g_fileIsDir[g_fileN] = isDir;
            g_fileN++;
        }
    }
    /* 自绘文件浏览器同照片界面样式(2026-12-26 02:53用户定:
       不要系统调出样式):4列网格,文件夹/文件图标+名字+大小,
       选中蓝勾角标,点文件夹进目录,点文件多选 */
    double w = g_fileCardW - 24.0;
    int cols = 4; double gap = 10.0;
    double cell = (w - gap * (cols - 1)) / cols;
    double cellH = cell + 34.0;
    int rows = g_fileN > 0 ? (g_fileN + cols - 1) / cols : 0;
    vSize(g_fileScroll, "setContentSize:",
          (CGSize_t){w, rows * (cellH + gap) + 4.0});
    vPoint(g_fileScroll, "setContentOffset:", (CGPoint_t){0, 0});
    for (int i = 0; i < g_fileN; i++) {
        char full[MAX_PATH];
        snprintf(full, sizeof(full), "%s/%s", g_fileDir, g_fileNames[i]);
        int sel = !g_fileIsDir[i] && fileSelPos(full) >= 0;
        double cx = (i % cols) * (cell + gap), cy = (i / cols) * (cellH + gap);
        id_t row = initFrame(C("UIButton"), RECT(cx, cy, cell, cellH));
        if (respondsTo(row, "setConfiguration:"))
            v1(row, "setConfiguration:", NULL);
        applyGlassEx(row, 16.0, ceCard(), 0.10, 1, ceCard(), 0);
        if (sel) { id_t ly = m0(row, "layer");
            if (ly) { mD(ly, "setBorderWidth:", 2.5);
                      v1(ly, "setBorderColor:", m0(ceAccent(), "CGColor")); } }
        vBool(row, "setUserInteractionEnabled:", 1);   /* file.folderopen 行本体可点,玻璃/图标/文字不挡 */
        newTap(row, "doMuse:", FILE_ROW0 + i);
        int fkind = g_fileIsDir[i] ? 0 : fileKindOf(g_fileNames[i]);
        id_t thumb = NULL;
        int ftQueued = 0;
        if (fkind == 1) { decodeEnsureWorkers();
            thumb = decodeThumbBG(full, cell, 12.0); }
        else if (fkind == 3) {
            /* 视频不主线程同步抽帧:命中缓存直贴,未命中占位+后台抽 */
            char ftKey[MAX_PATH + 32];
            fileThumbKeyOf(full, ftKey, sizeof(ftKey));
            int ftFound = 0;
            thumb = fileThumbLookup(ftKey, &ftFound);
            if (!thumb && !ftFound) {
                fileThumbQueue(i, full, ftKey);
                ftQueued = 1;
            }
        }
        if (thumb) {   /* file.preview 图片/视频预览图铺满格顶 */
            id_t iv = initFrame(C("UIImageView"),
                                RECT(6, 6, cell - 12, cell - 12));
            v1Long(iv, "setContentMode:", 2);   /* AspectFill */
            vBool(iv, "setClipsToBounds:", 1);
            roundView(iv, 12.0);
            v1(iv, "setImage:", thumb);
            if (fkind == 1) v0(thumb, "release");   /* decodeThumbBG retained */
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(row, "addSubview:", iv);
            if (fkind == 3) {
                id_t play = newLabel(row, (cell - 34) / 2, (cell - 40) / 2,
                                     34, 34, "▶", 20, 0.3, ceWhite());
                if (play) { v1Long(play, "setTextAlignment:", 1);
                    vBool(play, "setUserInteractionEnabled:", 0); }
            }
        } else {
            id_t iv = initFrame(C("UIImageView"),
                                RECT((cell - 40) / 2, 10, 40, 40));
            if (ftQueued) mLong(iv, "setTag:", FILE_THUMB0 + i);
            const char *symName = g_fileIsDir[i] ? "folder.fill"
                : fkind == 3 ? "play.rectangle.fill"
                : fkind == 1 ? "photo.fill"
                : fkind == 4 ? "doc.text.fill"
                : fkind == 5 ? "globe" : "doc.fill";
            id_t sym = sfSymbol(symName, 34.0);
            if (sym) v1(iv, "setImage:", sym);
            v1(iv, "setTintColor:", g_fileIsDir[i] ? ceAccent() : ceMuted());
            vBool(iv, "setUserInteractionEnabled:", 0);
            v1(row, "addSubview:", iv);
        }
        if (fkind > 0) {   /* file.preview 眼钮点开预览,格本体仍选中 */
            id_t eye = btnGhost("👁", RECT(4, 4, 30, 30), 13);
            newTap(eye, "doMuse:", FILE_PV0 + i);
            v1(row, "addSubview:", eye);
            v1(row, "bringSubviewToFront:", eye);
        }
        char line[220];
        if (g_fileIsDir[i]) snprintf(line, sizeof(line), "%s", g_fileNames[i]);
        else {
            long long sz = dbFileSize(full);
            if (sz >= 1024 * 1024)
                snprintf(line, sizeof(line), "%s\n%.1fMB", g_fileNames[i], (double)sz / 1048576.0);
            else
                snprintf(line, sizeof(line), "%s\n%lldKB", g_fileNames[i],
                         sz > 0 ? (sz + 1023) / 1024 : 0LL);
        }
        id_t lb = newLabel(row, 4, cell - 2, cell - 8, 34, line, 11, 0.08, ceInk());
        if (lb) { vBool(lb, "setUserInteractionEnabled:", 0);
                  v1Long(lb, "setNumberOfLines:", 2);
                  v1Long(lb, "setTextAlignment:", 1); }
        if (sel) {
            id_t badge = initFrame(C("UILabel"), RECT(cell - 24, 4, 20, 20));
            v1(badge, "setText:", ns("✓"));
            v1(badge, "setTextColor:", ceWhite());
            v1(badge, "setBackgroundColor:", cePrimaryBlue()); /* theme.settings 角标实心 */
            v1Long(badge, "setTextAlignment:", 1);
            roundView(badge, 10.0); vBool(badge, "setClipsToBounds:", 1);
            vBool(badge, "setUserInteractionEnabled:", 0);
            v1(row, "addSubview:", badge);
        }
        v1(g_fileScroll, "addSubview:", row);
        v1(g_fileScroll, "bringSubviewToFront:", row);   /* file.folderopen 行恒在最上层接点按 */
    }
    if (g_fileN == 0) {
        id_t e = newLabel(g_fileScroll, 12, 24, w - 24, 48,
                          "这个文件夹是空的。下载的文件在 muse-downloads，导出的在 exports。",
                          13.5, 0.08, ceMuted());
        if (e) { v1Long(e, "setTextAlignment:", 1); v1Long(e, "setNumberOfLines:", 0); }
    }
    fileRefreshHead();
    crumbLog("文件控件列表 dir=%s n=%d sel=%d", g_fileDir, g_fileN, g_fileSelN);
}
static void fileTapRow(int idx) {
    if (idx < 0 || idx >= g_fileN) return;
    char full[MAX_PATH];
    snprintf(full, sizeof(full), "%s/%s", g_fileDir, g_fileNames[idx]);
    /* file.folderopen 点按时复判真文件夹(渲染后类型/链接变化也进得去) */
    if (g_fileIsDir[idx] || dlPathIsDir(full)) {
        crumbLog("文件控件点文件夹进目录 name=%s", g_fileNames[idx]);
        snprintf(g_fileDir, sizeof(g_fileDir), "%s", full);
        fileRender();
        return;
    }
    int pos = fileSelPos(full);
    if (pos >= 0) {
        memmove(&g_fileSel[pos], &g_fileSel[pos + 1],
                sizeof(g_fileSel[0]) * (g_fileSelN - pos - 1));
        g_fileSelN--;
    } else {
        if (g_fileSelN >= g_fileLimit) {
            char t[96];
            snprintf(t, sizeof(t), "附件最多 10 个，已选满 10/10，先点已选的取消");
            dbNote(t);
            return;
        }
        if (dbFileSize(full) > 12LL * 1024 * 1024) {
            dbNote("这个文件超 12MB，托盘装不下");
            return;
        }
        snprintf(g_fileSel[g_fileSelN++], MAX_PATH, "%s", full);
    }
    fileRender();
}
static void fileConfirm(void) {
    if (g_fileSelN <= 0) { dbNote("先点文件选择"); return; }
    char sel[DB_TRAY_MAX][MAX_PATH];
    int n = g_fileSelN;
    memcpy(sel, g_fileSel, sizeof(sel));
    fileClose();
    for (int i = 0; i < n; i++)
        musePickedURL(m1(K("NSURL"), "fileURLWithPath:", ns(sel[i])));
    crumbLog("文件控件确定 n=%d 进托盘", n);
}
static void dbFileShow(id_t sender) {
    /* file.folderopen 陈旧 mask(退场/切页被摘除但全局未清)旧版首点只关不打开,
       看着点文件夹没反应;mask 不在窗口即清状态直接打开,真开着才切换关闭 */
    if (g_fileMask && (!ceIsView(g_fileMask) || !m0(g_fileMask, "window"))) {
        crumbLog("文件控件陈旧mask清状态直接打开 file.folderopen");
        g_fileMask = NULL; g_fileCard = NULL; g_fileScroll = NULL;
        g_fileTitleLab = NULL; g_fileConfirmBtn = NULL; g_fileBackBtn = NULL;
        if (g_fileAnchor) { v0(g_fileAnchor, "release"); g_fileAnchor = NULL; }
        if (g_filePaused) { g_filePaused = 0; dbContainerPause(0); }
    }
    if (g_fileMask) { fileClose(); return; }
    if (g_dbSendPhase) { showNotice("正在发送", "等这一条发完再加文件。", 3); return; }
    g_fileLimit = DB_TRAY_MAX - g_dbTrayN;
    if (g_fileLimit <= 0) {
        showNotice("附件太多了", "一次最多暂存 10 个，先发送或删掉几个。", 2);
        return;
    }
    dismissKeyboard();
    dbContainerPause(1); g_filePaused = 1;
    (void)sender; g_fileAnchor = m0(dbQuickToolAnchor(3), "retain");
    snprintf(g_fileRoot, sizeof(g_fileRoot), "%s/Documents", g_root);
    snprintf(g_fileDir, sizeof(g_fileDir), "%s", g_fileRoot);
    g_fileSelN = 0;
    double bodyH = ctlBodyH();
    if (!ctlConnectedCard(&g_fileCtl, dbQuickToolAnchor(3), "文件", FILE_TAG_CLOSE,
                          FILE_TAG_CLOSE, bodyH)) {
        if (g_filePaused) { g_filePaused = 0; dbContainerPause(0); }
        if (g_fileAnchor) { v0(g_fileAnchor, "release"); g_fileAnchor = NULL; }
        return;
    }
    id_t mask = g_fileCtl.mask, card = g_fileCtl.card;
    double cardW = g_fileCtl.cardW, bh = g_fileCtl.bodyH;
    g_fileMask = mask; g_fileCard = card; g_fileCardW = cardW; g_fileBodyH = bh;
    /* 自绘文件浏览器(2026-12-26 02:53用户定:文件用照片界面样式,
       显示我的iPhone目录,不要系统调出样式):顶栏❌/✅同照片控件,
       面包屑我的iPhone/Documents目录树,4列网格多选进托盘。
       限制明说:只能浏览本应用沙盒/Documents;沙盒外文件(iCloud/
       其它App)系统不允许直读,点底部按钮走系统授权选择器。 */
    /* 文件顶栏统一(03:06):标题左上同其他工具,❌右上同位,✅其左,返回在标题右 */
    newLabel(card, CE_TOOL_TITLE_X, CE_TOOL_TITLE_Y, 72, 28, "文件", CE_TOOL_TITLE_FS, 0.36, ceInk());
    id_t closeBtn = btnGhost("❌", RECT(cardW - 50, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    newTap(closeBtn, "doMuse:", FILE_TAG_CLOSE);
    v1(card, "addSubview:", closeBtn);
    id_t backBtn = btnGhost("‹ 返回", RECT(84, 14, 72, CE_BTN_H), CE_BTN_FS);
    newTap(backBtn, "doMuse:", FILE_TAG_BACK);
    v1(card, "addSubview:", backBtn);
    g_fileBackBtn = backBtn;
    id_t okBtn = btnGhost("✅", RECT(cardW - 94, 14, CE_CLOSE_BTN, CE_CLOSE_BTN), 15);
    newTap(okBtn, "doMuse:", FILE_TAG_CONFIRM);
    v1(card, "addSubview:", okBtn);
    g_fileConfirmBtn = okBtn;
    g_fileTitleLab = newLabel(card, 20, 52, cardW - 40, 22, "", 13, 0.30, ceInk());
    g_fileScroll = initFrame(C("UIScrollView"),
                             RECT(12, 76, cardW - 24, bh - 76 - 58));
    vBool(g_fileScroll, "setShowsVerticalScrollIndicator:", 0);
    vBool(g_fileScroll, "setUserInteractionEnabled:", 1);
    vBool(g_fileScroll, "setDelaysContentTouches:", 0);   /* file.folderopen 点文件夹即时响应不被滚动延迟吞 */
    vBool(g_fileScroll, "setCanCancelContentTouches:", 1);
    v1(card, "addSubview:", g_fileScroll);
    v1(card, "bringSubviewToFront:", g_fileScroll);
    id_t sysBtn = btnGhost("系统授权选沙盒外文件（iCloud/其它 App）",
                           RECT(14, bh - 50, cardW - 28, CE_BTN_H), CE_BTN_FS);
    newTap(sysBtn, "doMuse:", FILE_TAG_FULL);
    v1(card, "addSubview:", sysBtn);
    presentModal(mask, card, dbQuickToolAnchor(3));
    fileRender();
    crumbLog("文件控件打开 自绘文件浏览器同照片样式 我的iPhone/Documents目录树 沙盒外系统授权");
}
/* 嵌入选择器回调收口(15 onPickedURLs/onPickCancel 调用):
   选完/取消先关控件摘除子 VC,再进托盘;全屏兜底 picker 非嵌入
   实例时无操作,模态由系统自动关闭。 */
static void fileCtlPickedClose(id_t ctrl) {
    /* 全屏选择器选完/取消都经这里(15 回调):恢复它那次暂停;
       15 只在 g_pickMode==0 时恢复,本选择器 mode=7 原先永久暂停 */
    if (g_docPaused) { g_docPaused = 0; dbContainerPause(0); }
    if (g_docPicker) { v0(g_docPicker, "release"); g_docPicker = NULL; }
    if (!ctrl || ctrl != g_filePickerVC) return;
    crumbLog("文件控件系统选择器回调 关控件");
    fileClose();
}
static void fileOpenFull(void) {
    fileClose();
    crumbLog("文件控件手动全屏兜底");
    dbOpenDocPicker();
}
/* ---------- 总分发 ---------- */
void daCoreRefreshCurrent(void);
void daCoreClearCurrent(void);
static void dbSendIdFlow(void);
static void dbIdMenuClose(void);   /* build331 ID库面板关闭直达(36b) */
static void dbSendSavedFlow(int idx);
static void dbDefaultIdPrompt(char *out, size_t cap, int withName);
static void daToggleTap(int which);   /* 36b 开关胶囊 */
/* 清除对话确认:入口已移+面板(2026-12-25 23:30用户定),历史卡内
   不再放清除行;从面板/快捷栏/历史卡触发都走这里,确认后关历史卡 */
static void dbClearConvConfirm(void) {
    if (g_dbGen || g_dbSendPhase) {
        showNotice("正在回复", "等回复完或点停止后再清除对话。", 3);
        return;
    }
    char ct[96], cb[320];
    snprintf(ct, sizeof(ct), "清除%s对话？", aiCurName());
    snprintf(cb, sizeof(cb),
             "只清这台手机上%s的本地对话记录，不删%s账号里的对话，也不影响其他 AI。",
             aiCurName(), aiCurName());
    dbDialogShow(ct, cb, "清除", "取消", 1, ^(int r) {
        if (!r) return;
        aiUnreadClearIdx(aiCurIdx());
        daCoreClearCurrent();
    });
}
/* build273 架构优化:按住/文字模式单一设置入口。声波钮与空内容
   手动点发送箭头共用,避免两处图标/收键盘/刷新口径漂移。
   调用方负责dbBtnSnap260/dbEmojiClose257/dbBtnRun260同拍动画。 */
static void dbHoldModeApply273(int hold, int refreshSend) {
    g_dbHoldVoice254 = hold ? 1 : 0;
    if (g_dbHoldVoice254 && g_dbInput &&
        respondsTo(g_dbInput, "resignFirstResponder"))
        v0(g_dbInput, "resignFirstResponder");
    if (g_dbMicBtn) {
        dbLeftIcon271(g_dbMicBtn,
            g_dbHoldVoice254 ? "keyboard" : "dot.radiowaves.left.and.right",
            24.0);
        v1(g_dbMicBtn, "setAccessibilityLabel:",
           ns(g_dbHoldVoice254 ? "切换键盘" : "语音输入"));
    }
    if (refreshSend) dbSendBtnRefresh();
}
static void onMuseAction(id_t self, SEL_T cmd, id_t sender) {
    (void)self; (void)cmd;
    long tag = sender ? (long)((long (*)(id_t, SEL_T))objc_msgSend)(
                            sender, S("tag")) : 0;
    if (tag >= 25700 && tag < 26000 && tag != 25902) { dbEmojiTap257(tag); return; } /* build257 表情面板 */
    if (tag == 25902) tag = 2225; /* build257 面板发送走原发送链 */
    if (tag == 24544) { aiVoiceToggle(); return; }   /* 喇叭=自动朗读开关,最前置 */
    /* 滑动历史误开快捷钮 hist.quickguard:滑出胶囊的松手吞掉;
       历史滚动拖动/惯性中快捷 tag 一律不触发 */
    if (tag != 0 && tag == g_quickDragCancelTag) {
        g_quickDragCancelTag = 0;
        crumbLog("快捷钮滑动取消 tag=%ld hist.quickguard", tag);
        return;
    }
    if ((tag == 2260 || tag == 2263 || (tag >= 24050 && tag <= 24053) ||
         tag == 24523 || (tag >= 24600 && tag < 24620)) &&
        g_dbChatScroll &&
        ((respondsTo(g_dbChatScroll, "isDragging") &&
          mBool0(g_dbChatScroll, "isDragging")) ||
         (respondsTo(g_dbChatScroll, "isDecelerating") &&
          mBool0(g_dbChatScroll, "isDecelerating")))) {
        crumbLog("历史滑动中忽略快捷钮 tag=%ld hist.quickguard", tag);
        return;
    }
    /* file.folderopen 文件控件 tag 前置分发,不被快捷编辑/失效/菜单段拦截吞掉 */
    if (tag == FILE_TAG_CLOSE) { fileClose(); return; }
    if (tag == FILE_TAG_FULL) { fileOpenFull(); return; }
    if (tag == FILE_TAG_CONFIRM) { fileConfirm(); return; }
    if (tag == FILE_TAG_BACK) {
        if (strcmp(g_fileDir, g_fileRoot)) {
            char *slash = strrchr(g_fileDir, '/');
            if (slash && slash != g_fileDir) *slash = 0;
            if (strlen(g_fileDir) < strlen(g_fileRoot))
                snprintf(g_fileDir, sizeof(g_fileDir), "%s", g_fileRoot);
            fileRender();
        }
        return; }
    if (tag >= FILE_PV0 && tag < FILE_PV0 + FILE_MAX) { filePreview((int)(tag - FILE_PV0)); return; }   /* file.preview */
    if (tag == FILE_TAG_PVSEL) { int pi = g_filePvIdx; dbClosePreview(); if (pi >= 0) fileTapRow(pi); return; }
    if (tag >= FILE_ROW0 && tag < FILE_ROW0 + FILE_MAX) { fileTapRow((int)(tag - FILE_ROW0)); return; }
    if (tag == 24623) { dbQuickEditDelete(); return; }   /* ai.quickedit3 选中后删除吸入 */
    if (g_dbQuickEdit && !g_dbQuickDragActive) {   /* ai.quickedit3 编辑中点胶囊只选中停抖,不打开工具;拖动中第二指松手不toggle吸附选中 */
        for (int i = 0; i < DB_SHEET_N; i++)
            if (sender && sender == g_dbQuickBtns[i]) {
                dbQuickEditTap(i); return;
            }
    }
    if (g_dbQuickDragActive && sender) {   /* ai.quickorb 拖动中胶囊点按全吞防状态错位 */
        for (int i = 0; i < DB_SHEET_N; i++)
            if (sender == g_dbQuickBtns[i]) return;
    }
    if ((tag >= 2530 && tag <= 2599) || (tag >= 20000 && tag < 24000)) {
        noteAnchor(sender);   /* stale.liquid 子页从点按按钮液态展开 */
        if (stxHandleTag(tag)) return;
    }
    /* ai.db113 左侧绑定target分派修:左页模式行newTap绑doMuse:+tag24800段,
       旧分派门只放24000-24599,24800行点按全被挡在mxHandleTag外无反应;
       模式旧tag24660段同理一并放行,只放这两段不吞24600快捷/24700预览 */
    if (tag >= 24590 && tag < 24590 + DB_GEN_SHOW_N) {
        /* 右卡通用四行:旧版tag24590-24593分派链无处理,点按落空打不开;
           置通用宿主(子菜单在通用内展开锚通用行)后走工具动作 */
        int pos = (int)(tag - 24590), idx = kGenShow[pos];
        /* build340 子功能弹窗展开,不再同界面铺满:下载/每日/线路/抠图
           先置宿主认锚点行,建卡点(35e)消费弹窗标志改 root 弹窗几何;
           Chat换背景本就是 mine 弹窗,不置宿主直接挂 root 居中展开 */
        if (idx != 18) {
            g_dbGenHostOn = 1; g_dbGenHostView = g_dbGenDrawer;
            g_dbGenHostAnchor = sender; g_dbGenHostMask = NULL;
            g_dbGenPopup340 = 1; g_dbGenPopupAnchor340 = sender;
        }
        noteAnchor(sender);
        crumbLog("通用四行点按 pos=%d idx=%d 弹窗展开build340", pos, idx);
        dbSheetToolAct(idx);
        if (g_dbGenPopup340) { /* 已开/打开失败未消费:清标志不残留 */
            g_dbGenPopup340 = 0; g_dbGenPopupAnchor340 = NULL;
            g_dbGenHostOn = 0; g_dbGenHostMask = NULL;
        }
        return;
    }
    if ((tag >= 24000 && tag < 24600) ||
        (tag >= 24660 && tag < 24664) ||
        (tag >= 24800 && tag < 25060)) {   /* 菜单扩展+左页模式行+3.0左卡行24840-25039(build175:旧门只到24840,左卡功能全被挡死点不动) */
        if (mxHandleTag(tag)) return;
    }
    if (tag == 2400) { dbDialogDone(1); return; }
    if (tag == 2401 || tag == 2402) { dbDialogDone(0); return; }
    if (tag == 2403) { dbPromptDone(0); return; }
    if (tag == 2404) { dbPromptDone(1); return; }
    if (tag == 2405 || tag == 2406) {   /* 气泡下下载小字点按 */
        if (g_dbDlActive) dbDlCancel();
        else if (g_dbDlUiState == 2)
            dbDialogShow("下载失败",
                         g_dbDlFailDetail[0] ? g_dbDlFailDetail
                                             : "下载失败。",
                         "知道了", NULL, 0, ^(int r) { (void)r; });
        else if (g_dbDlUiState == 3) g_dbDlUiState = 0;
        return;
    }
    if (tag == 2409) { dbMenuDone(-1); return; }
    if (tag >= 2410 && tag < 2410 + 8) { dbMenuDone((int)(tag - 2410)); return; }
    if (tag == 2204) {           /* 加载失败重试:核心刷新当前AI */
        daCoreRefreshCurrent();
        return;
    }
    if (tag == 2205) { dbClearConvConfirm(); return; }
    if (tag == 2220) {   /* 左上角只保留 AI 切换(2026-12-25 23:30用户定):
                            历史卡开着时同位×先关历史,其余直达切换面板 */
        noteAnchor(sender);
        aiShow();
        return;
    }
    if (tag == 2221) { stShowPanel(); return; }   /* 失效扫描已移植面板,旧 tag 仅兼容无按钮 */
    /* 失效扫描tag全段分发 stale.tagdispatch:旧版只放行2500-2503,
       2504忽略/2505全量/2506导出/2507撤销/2508非商店修复/2520分类卡/
       2529返回/应用行点按全被吞,点非商店修复没框即此根因 */
    if ((tag >= 2500 && tag <= 2508) || (tag >= 2520 && tag <= 2529) ||
        (tag >= ST_ROW_TAG0 && tag < ST_ROW_TAG0 + g_stN)) { stHandleTag(tag); return; }
    if (tag == 2222) {           /* 网页版：用户主动显示(当前助手的登录/手动层) */
        noteAnchor(sender);
        museEnsure();
        dbShowWeb(1, 0);
        return;
    }
    if (tag == 2223) { dbShowWeb(0, 0); return; }   /* 收起 */
    if (tag == 2419) { dbAttachSheetClose(-1); return; }        /* 抽屉背景 */
    if (tag == 24620) { dbSheetSelectAll(); return; }   /* 全选:一键勾全部,长按进勾选模式 */
    if (tag == 24621) { dbSheetConfirm(); return; }        /* 添加:勾选追加到快捷栏,面板不自动关闭 */
    if (tag == 24622) { dbSheetClearQuick(); return; }           /* 清空所有快捷栏功能:全部回面板 */
    if (tag >= 24600 && tag < 24600 + DB_SHEET_N) { int si = (int)(tag - 24600);
        /* ai.quickvideotap 面板格与快捷胶囊共用tag:面板开时已添加工具
           不在面板,陈旧格子不响应;但快捷胶囊本身点按不能吞(截图6B15
           面板开点快捷栏视频没反应即此),按sender区分,胶囊走关面板
           再开工具,与面板格点按同路 */
        int fromQuick = sender && sender == g_dbQuickBtns[si];
        crumbLog("ai.quickvideotap 快捷/面板点按 si=%d fromQuick=%d sheet=%d", si, fromQuick, g_dbSheetMask != NULL);
        if (g_dbSheetActPending >= 0 &&
            CACurrentMediaTime() - g_dbSheetActPendingT < 0.6) {   /* ai.quickvideotap 待发窗内任意工具点按都挡防双开 */
            crumbLog("ai.quickvideotap 延迟开工具待发连点忽略 si=%d", si);
            return;
        }
        if (g_dbSheetMask && dbQuickHas(si) && !fromQuick) return;
        if (g_dbSheetMask && fromQuick && !g_dbSheetAddMode)
            dbAttachSheetClose(si);   /* ai.quickvideotap 关面板后延迟开工具 */
        else if (g_dbSheetMask && g_dbSheetAddMode && !fromQuick) dbSheetPickToggle(si, sender);   /* 直接勾选/取消,原格保留 */
        else if (g_dbSheetMask && g_dbQuickN <= 0) dbSheetToolFromPanel(si);   /* 空栏不关面板 */
        else if (g_dbSheetMask) dbAttachSheetClose(si);
        else if (si == 1) dbCamShow(sender, 0);   /* 快捷栏拍摄连着胶囊 */
        else if (si == 2) dbCamShow(sender, 1);   /* 快捷栏视频连着胶囊 */
        else if (si == 3) dbFileShow(sender);     /* 快捷栏文件连着胶囊 */
        else if (si == 6) qpShowAnchor(sender);   /* 快捷短语连着胶囊可调大小 */
        else dbSheetToolAct(si);
        return; }
    if (tag == 2224) {           /* +/x:打开面板后+变x,必须手动再点才关(02:08) */
        if (g_dbSheetMask) dbAttachSheetClose(-1);
        else { g_dbSheetActGen++; g_dbSheetActPending = -1;   /* ai.quickvideotap 重开面板作废待发工具 */
               dbAttachSheetShow(); }
        return;
    }
    if (tag == 24830 || tag == 24831) { daToggleTap((int)(tag - 24830)); return; }
    if (tag == 2225) {           /* 右键:有内容收进容器(生成中=打断收集)/无内容生成中停止/空=麦克风 */
        const char *t0 = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
        int has0 = 0;
        if (t0) for (const char *q = t0; *q; q++)
            if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t') { has0 = 1; break; }
        if (g_dbGen && !has0 && g_dbTrayN == 0 && !g_dbDraftText &&
            g_dbVoiceState != 1 && g_dbVoiceState != 2) {
            dbStopGenerate();
        } else {
            const char *t = g_dbInput ? utf8(m0(g_dbInput, "text")) : "";
            int hasText = 0;
            if (t) for (const char *q = t; *q; q++)
                if (*q != ' ' && *q != '\n' && *q != '\r' && *q != '\t') { hasText = 1; break; }
            if (g_dbVoiceState == 1 || g_dbVoiceState == 2) dbVoiceFinish(1);
            else if (!hasText && g_dbTrayN == 0 && !g_dbDraftText &&
                     g_dbCursorSendLatch273) {
                /* build273 必须手动点发送箭头才能切换:空内容点↑解除
                   光标锁并切按住说话(不直接录音);有字/附件/草稿仍发送,
                   生成中无内容上方已走停止■。双向过渡与整栏morph同拍。 */
                dbBtnSnap260();
                dbEmojiClose257();
                g_dbCursorSendLatch273 = 0;
                g_dbInputWantFocus = 0;
                g_dbKeepInputGen272++;
                dbHoldModeApply273(1, 1); /* state回0,发送叠层淡出/键盘图标淡入 */
                crumbLog("build273 手动点发送箭头切换按住说话 latch=0 hold=1");
                dbBtnRun260();
            }
            else if (!hasText && g_dbTrayN == 0 && !g_dbDraftText)
                dbVoiceStart();
            else dbSendCurrentInput();
        }
        return;
    }
    if (tag == 2490) { /* build254 左圆切换文字/按住说话(微信视频),不直接录音 */
        dbBtnSnap260(); /* build260 快照旧帧同拍过渡 */
        dbEmojiClose257(); /* build257 切按住说话先收表情面板 */
        dbHoldModeApply273(!g_dbHoldVoice254, 0); /* build273 共用模式入口 */
        crumbLog("build260 按住说话模式 hold=%d", g_dbHoldVoice254);
        dbBtnRun260(); return; } /* build260 删整栏交叉淡化缩放,同视频 morph */
    if (tag == 2496) { crumbLog("build256 旧按住toggle不应触发,走doHoldVoice"); return; }
    if (tag == 2495) { dbEmojiToggle257(); return; } /* build257 表情钮开/关微信表情面板 */
    if (tag == 2491) { dbVoiceCancel(1); return; }       /* 垃圾桶取消录音 */
    if (tag == 2492) { dbVoiceFinish(0); return; }       /* ■完成转文字 */
    if (tag == 2493) { dbVoiceFinish(1); return; }       /* ↑转文字直接发送 */
    if (tag == 2226) {           /* 点标题命名对话;未登录点按去登录 */
        if (g_dbLoggedIn == 0) { museEnsure(); dbShowWeb(1, 0); }
        else dbConvNamePrompt();
        return;
    }
    if (tag == 2227) { dbAvatarNameRefreshTap(); return; }  /* 点头像刷新 */
    if (tag == 2427) { daRunPreviewClose(); return; } /* build179 运行预览关闭 */
    if (tag == 2428) { daLinkClose(); return; } /* build181 链接弹窗关闭 */
    if (tag == 2429) { daLinkBack(); return; } /* build181 链接弹窗返回 */
    if (tag == 2431) { daLinkForward(); return; } /* build182 下一页 */
    if (tag == 2433) { daLinkReload327(); return; } /* build327 刷新 */
    if (tag == 2432) { dbLeftCardRefresh(); daToggleCapsulesRefresh(); return; } /* build182 切AI延后刷新 */
    if (tag == 2430) { daSourcesClose(); return; } /* build182 搜索结果关闭 */
    if (tag >= 24340 && tag < 24380) { daSourcesTap((int)(tag - 24340)); return; }
    /* build331 ID库面板独立段:遮罩/尖/×=26010直接dbIdMenuClose,
       当前库行26011发送整库,保存行26100+i发该清单;旧2428/2429死分支
       (被链接弹窗分发遮蔽)与24210段(撞mx下载/短语)一并删除 */
    if (tag == 26010) { dbIdMenuClose(); return; }
    if (tag == 26011) { dbSendIdFlow(); return; }
    if (tag >= 26100 && tag < 26100 + 64) {
        dbSendSavedFlow((int)(tag - 26100)); return; }
    if (tag == 2260) { noteAnchor(sender); dbIdMenuShow(); return; }
    if (tag == 24730) { phCtlClose(); return; }
    if (tag == 24700 || tag == 24702) { refBubbleClose(); return; }
    if (tag == 24701) { refBubbleConfirm(); return; }
    if (tag == 24703) { refSwitchMode(0); return; }   /* 照片 */
    if (tag == 24704) { refSwitchMode(1); return; }   /* 精选集 */
    if (tag >= 24900 && tag < 24900 + REF_COLL_MAX) { refOpenColl((int)(tag - 24900)); return; }
    if (tag >= REF_CELL_TAG0 && tag < REF_CELL_TAG0 + 10000000L) { refBubbleTapCell((int)(tag - REF_CELL_TAG0)); return; }
    if (tag == CAM_TAG_CLOSE) { camClose(); return; }
    if (tag == CAM_TAG_SHUTTER) { camShutter(); return; }
    if (tag == CAM_TAG_FLIP) { camFlip(); return; }
    if (tag == CAM_TAG_MODE_PHOTO) { if (!g_camRecording) { g_camMode = 0; camStateRefresh(); } return; }
    if (tag == CAM_TAG_USE) { camConfirmUse(); return; }
    if (tag == CAM_TAG_RETAKE) { camConfirmRetake(); return; }
    if (tag == CAM_TAG_MODE_VIDEO) { if (!g_camRecording) { g_camMode = 1; camStateRefresh(); } return; }
    if (tag == FILE_TAG_CLOSE) { fileClose(); return; }
    if (tag == FILE_TAG_FULL) { fileOpenFull(); return; }
    if (tag == FILE_TAG_CONFIRM) { fileConfirm(); return; }
    if (tag == FILE_TAG_BACK) {
        if (strcmp(g_fileDir, g_fileRoot)) {
            char *slash = strrchr(g_fileDir, '/');
            if (slash && slash != g_fileDir) *slash = 0;
            if (strlen(g_fileDir) < strlen(g_fileRoot))
                snprintf(g_fileDir, sizeof(g_fileDir), "%s", g_fileRoot);
            fileRender();
        }
        return; }
    if (tag >= FILE_ROW0 && tag < FILE_ROW0 + FILE_MAX) { fileTapRow((int)(tag - FILE_ROW0)); return; }
    if (tag == 2263) { noteAnchor(sender); dbRefBubbleShow(sender); return; }
    if (tag == 2272) {           /* 建议卡 */
        { char prompt[1400]; dbDefaultIdPrompt(prompt, sizeof(prompt), 0); dbInputSetText(prompt, 1); }
        return;
    }
    if (tag >= DB_TRAY_TAG0 && tag < DB_TRAY_TAG0 + DB_TRAY_MAX) {
        int i = (int)(tag - DB_TRAY_TAG0);
        if (i < g_dbTrayN) {
            int wasId = !strncmp(g_dbTrayItems[i].name,
                                 "iconpack-id-list-", 17);
            memmove(&g_dbTrayItems[i], &g_dbTrayItems[i + 1],
                    sizeof(DbTrayItem) * (g_dbTrayN - i - 1));
            g_dbTrayN--;
            (void)wasId;
            g_dbTrayFailed = 0;
            g_dbTrayAnimNext = 1; dbTrayRefresh();
        }
        return;
    }
    if (tag == 2311) { dbClosePreview(); return; }
    if (tag == 2318) {   /* 预览分享:本地文件走分享面板,远程先下载 */
        if (g_dbPreviewPath[0] && access(g_dbPreviewPath, F_OK) == 0) {
            id_t pth = ns(g_dbPreviewPath);
            discSharePaths(&pth, 1);
        } else if (g_pvGroupN > 0 && g_pvGroupUrl[g_pvGroupIdx][0] &&
                   g_pvGroupUrl[g_pvGroupIdx][0] != '/')
            dbDownloadUrl(g_pvGroupUrl[g_pvGroupIdx],
                          g_pvGroupName[g_pvGroupIdx],
                          g_pvGroupKind[g_pvGroupIdx], 1);
        else dbNote("没有可分享的文件");
        return;
    }
    if (tag == 2312 || tag == 2313) {
        dbPreviewPage(tag == 2312 ? -1 : 1);   /* attpreview.unify 同容器翻页 */
        return;
    }
    if (tag == 2314) {   /* 保存相册:本地原图直存,远程下载后入册 */
        if (g_dbPreviewPath[0] && access(g_dbPreviewPath, F_OK) == 0)
            dbSaveImageToAlbum(g_dbPreviewPath);
        else if (g_pvGroupN > 0 && g_pvGroupUrl[g_pvGroupIdx][0])
            dbDownloadUrl(g_pvGroupUrl[g_pvGroupIdx],
                          g_pvGroupName[g_pvGroupIdx], 1, 2);
        else dbNote("图片还没下载好");
        return;
    }
    if (tag == 2315) { dbImportSingleIcon(g_dbPreviewPath); return; }
    if (tag == 2316) {
        const char *bn = strrchr(g_dbPreviewPath, '/');
        dbAttachToTray(g_dbPreviewPath, bn ? bn + 1 : "reference.png", 1);
        dbClosePreview();
        return;
    }
    if (tag == 2319) {   /* build213 旧控件:进度拖动 seek */
        float frac = sender && respondsTo(sender, "value")
            ? ((float (*)(id_t, SEL_T))objc_msgSend)(sender, S("value")) : 0;
        dbVideoSeekFrac(frac);
        return;
    }
    if (tag == 2321) { dbVideoFullscreen(); return; }   /* build213 旧控件全屏 */
    if (tag == 2322) { dbVideoTick(sender); return; }   /* build213 旧控件 tick */
    if (tag == 2320) {   /* 预览内下载当前附件 */
        if (g_pvGroupN > 0 && g_pvGroupUrl[g_pvGroupIdx][0]) {
            char u[1024], nm[160]; int kd = g_pvGroupKind[g_pvGroupIdx];
            snprintf(u, sizeof(u), "%s", g_pvGroupUrl[g_pvGroupIdx]);
            snprintf(nm, sizeof(nm), "%s", g_pvGroupName[g_pvGroupIdx]);
            dbClosePreview();
            dbDownloadUrl(u, nm, kd, 1);
        } else if (g_dbPreviewPath[0] &&
                   access(g_dbPreviewPath, F_OK) == 0) {
            char dir[MAX_PATH], dst[MAX_PATH];
            dlDir(dir, sizeof(dir)); dbMkdirs(dir);
            const char *bn = strrchr(g_dbPreviewPath, '/');
            bn = bn ? bn + 1 : "附件";
            snprintf(dst, sizeof(dst), "%s/%s", dir, bn);
            if (strcmp(dst, g_dbPreviewPath) &&
                access(dst, F_OK) == 0) {
                /* 同名不覆盖已有下载,加时间戳另存 */
                char ts[32]; dbTimeStamp(ts, sizeof(ts));
                const char *dot = strrchr(bn, '.');
                if (dot && dot != bn)
                    snprintf(dst, sizeof(dst), "%s/%.*s-%s%s", dir,
                             (int)(dot - bn), bn, ts, dot);
                else snprintf(dst, sizeof(dst), "%s/%s-%s",
                              dir, bn, ts);
            }
            if (!strcmp(dst, g_dbPreviewPath) ||
                (copyFileBytes(g_dbPreviewPath, dst) > 0 &&
                 dbFileSize(dst) == dbFileSize(g_dbPreviewPath))) {
                const char *dbn = strrchr(dst, '/');
                dlRecOnDone(dst, dbn ? dbn + 1 : bn);
                dbNote("已下载保存到下载目录");
            } else { unlink(dst); dbNote("下载保存失败"); }
        } else dbNote("没有可下载的附件");
        return;
    }
    if (tag == 2326) {   /* 浏览器打开当前附件 URL */
        const char *u = g_pvGroupN > 0 ? g_pvGroupUrl[g_pvGroupIdx] : NULL;
        if (u && (!strncmp(u, "http://", 7) || !strncmp(u, "https://", 8)))
            openURLString(u);
        else dbNote("这条附件没有可外开的链接");
        return;
    }
    if (tag == 2341) { dbDocPauseWatch(); return; }
    if (tag == 2340) { fileThumbApplyPending(); return; }
    if (tag == 2317) {
        if (g_dbVideoPlayer) {
            if (g_dbVideoPlaying) {
                v0(g_dbVideoPlayer, "pause");
                g_dbVideoPlaying = 0;
                if (g_dbVideoBtn)
                    mCN(g_dbVideoBtn, "setTitle:forState:", ns("播放"), 0);
            } else {
                /* 播到结尾再点播放从头播,不停在最后一帧假装在播 */
                double dur = dbVideoDurSec(), cur = dbVideoCurSec();
                if (dur > 0 && cur >= dur - 0.05) dbVideoSeekFrac(0);
                v0(g_dbVideoPlayer, "play");
                g_dbVideoPlaying = 1;
                if (g_dbVideoBtn)
                    mCN(g_dbVideoBtn, "setTitle:forState:", ns("暂停"), 0);
            }
        }
        return;
    }
    /* 3.0 左卡行 tag 24840+ 由 mxHandleTag 分发(新核心会话/左侧功能) */
}

/* ---------- 2.5 五页版式组件(学参考视频:一功能一白卡容器/大数字hero/
   身份色只染小面积/分组卡;控件真玻璃,内容卡走 newCard 玻璃令牌) ---------- */
static id_t pageScroll(id_t page, double W, double H) {
    id_t sv = initFrame(C("UIScrollView"), RECT(0, 0, W, H));
    v1(sv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    { UIEdgeInsets_t ins = { 0, 0, 116.0, 0 };   /* dock悬浮让位,底部不重叠 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(sv, S("setContentInset:"), ins); }
    styleScrollIndicator(sv, 6, 116, 2); vBool(sv, "setShowsVerticalScrollIndicator:", 0);
    kbScroll(sv);
    v1(page, "addSubview:", sv);
    return sv;
}
/* 2.7定版酷安风页头:左当前AI官方头像圆钮+中液态玻璃搜索胶囊占位
   +右圆形消息钮(红角标=AI未读总数);下标题24+副题紧凑排。
   返回内容起始y,调用方不再写死134/118。 */
static double pageHead(id_t sv, double margin, double cw, int compact,
                     const char *title, const char *sub, id_t accent) {
    double rowY = compact ? 42 : 52, rowH = 38;
    int aiIdx = aiCurIdx();
    if (aiIdx < 0 || aiIdx >= MX_AI_N) aiIdx = 0;
    /* 左:当前AI官方头像圆钮,点进Chat;缺图主题色圆+首字兜底 */
    id_t ab = initFrame(C("UIButton"), RECT(margin, rowY, rowH, rowH));
    v1(ab, "setBackgroundColor:", accent);
    roundView(ab, rowH / 2.0); vBool(ab, "setClipsToBounds:", 1);
    { id_t abl = m0(ab, "layer");
      if (abl) { mD(abl, "setBorderWidth:", 1.0);
                 v1(abl, "setBorderColor:", m0(tinted(ceMuted(), 0.35), "CGColor")); } }
    id_t avImg = aiAvatarImage(aiIdx);
    if (avImg) {
        id_t aiv = initFrame(C("UIImageView"), RECT(0, 0, rowH, rowH));
        v1(aiv, "setImage:", avImg);
        v1Long(aiv, "setContentMode:", 2);   /* aspectFill */
        roundView(aiv, rowH / 2.0); vBool(aiv, "setClipsToBounds:", 1);
        vBool(aiv, "setUserInteractionEnabled:", 0);
        v1Long(aiv, "setTag:", 987410L); /* 页头头像:dock同步时换当前AI图 */
        v1(ab, "addSubview:", aiv);
    } else {
        id_t gl = newLabel(ab, 0, 7, rowH, 24, kMxAssistants[aiIdx].glyph,
                           17, 0.42, ceWhite());
        if (gl) v1Long(gl, "setTextAlignment:", 1);
    }
    if (g_actionTarget)
        vTarget(ab, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doDockAvatar:"), 64UL);
    { char abuf[96]; snprintf(abuf, sizeof(abuf), "%s,点按进 Chat", kMxAssistants[aiIdx].name);
      v1(ab, "setAccessibilityLabel:", ns(abuf)); }
    v1(sv, "addSubview:", ab);
    /* 中:液态玻璃胶囊搜索占位 */
    double sx = margin + rowH + 10, sw = cw - rowH * 2 - 20;
    id_t sb = initFrame(C("UIView"), RECT(sx, rowY, sw, rowH));
    vBool(sb, "setUserInteractionEnabled:", 0);
    v1(sv, "addSubview:", sb);
    applyLiquidGlass(sb, rowH / 2.0, NULL);
    { id_t iv = initFrame(C("UIImageView"), RECT(13, 10, 18, 18));
      id_t im = sfSymbol("magnifyingglass", 15.0);
      if (im) v1(iv, "setImage:", im);
      v1(iv, "setTintColor:", ceMuted());
      v1Long(iv, "setContentMode:", 1);
      vBool(iv, "setUserInteractionEnabled:", 0);
      v1(sb, "addSubview:", iv); }
    newLabel(sb, 37, 8, sw - 45, 22, "搜索 ID / 图标包 / 功能", 13.5, 0.06, ceMuted());
    /* 右:圆形消息钮(液态玻璃)+未读红角标,点进Chat */
    id_t mb = initFrame(C("UIButton"), RECT(margin + cw - rowH, rowY, rowH, rowH));
    v1(sv, "addSubview:", mb);
    applyLiquidGlass(mb, rowH / 2.0, NULL);
    { id_t iv = initFrame(C("UIImageView"), RECT(9, 9, 20, 20));
      id_t im = sfSymbol("bell.fill", 17.0);
      if (im) v1(iv, "setImage:", im);
      v1(iv, "setTintColor:", ceInk());
      v1Long(iv, "setContentMode:", 1);
      vBool(iv, "setUserInteractionEnabled:", 0);
      v1(mb, "addSubview:", iv); }
    if (g_actionTarget)
        vTarget(mb, "addTarget:action:forControlEvents:",
                g_actionTarget, S("doDockAvatar:"), 64UL);
    aiUnreadLoad();
    int unread = aiUnreadTotal();
    { char ut[8]; snprintf(ut, sizeof(ut), "%s", unread > 99 ? "99+" : "");
      if (unread <= 99) snprintf(ut, sizeof(ut), "%d", unread);
      id_t bd = newLabel(sv, margin + cw - 20, rowY - 4, 24, 17,
                         ut, 10.5, 0.42, ceWhite());
      if (bd) { v1Long(bd, "setTextAlignment:", 1);
                v1Long(bd, "setTag:", 987411L); /* 页头未读角标:dock同步时刷新 */
                v1(bd, "setBackgroundColor:", ceRed());
                roundView(bd, 8.5); vBool(bd, "setClipsToBounds:", 1);
                vBool(bd, "setUserInteractionEnabled:", 0);
                vBool(bd, "setHidden:", unread > 0 ? 0 : 1); } }
    /* 标题行:身份色小圆点+标题24+副题,间距收紧 */
    double ty = rowY + rowH + 12;
    { id_t dot = initFrame(C("UIView"), RECT(margin + 2, ty + 11, 8, 8));
      v1(dot, "setBackgroundColor:", accent); roundView(dot, 4);
      vBool(dot, "setClipsToBounds:", 1);
      vBool(dot, "setUserInteractionEnabled:", 0); v1(sv, "addSubview:", dot); }
    double tx = margin + 16;
    newLabel(sv, tx, ty, cw - 20, 32, title, 24, 0.42, ceInk());
    newLabel(sv, tx, ty + 31, cw - 20, 19, sub, 12.5, 0.06, ceMuted());
    return ty + 31 + 19 + 12;
}
/* 数据 hero 卡:四格大数字(ID条数/未确认/图标包/绑定),labs 回填刷新 */
static double statHeroCard(id_t sv, double margin, double y, double cw,
                           id_t labs[4], id_t accent, const char *cap,
                           const char *names[4]) {
    double h = 76;   /* 2.7定版紧凑统计:高132->76,不再占屏 */
    id_t card = newCard(sv, margin, y, cw, h, ceCard());
    { id_t dot = initFrame(C("UIView"), RECT(16, 13, 7, 7));
      v1(dot, "setBackgroundColor:", accent); roundView(dot, 3.5);
      vBool(dot, "setClipsToBounds:", 1); vBool(dot, "setUserInteractionEnabled:", 0);
      v1(card, "addSubview:", dot); }
    newLabel(card, 29, 7, cw - 45, 18, cap, 12.5, 0.32, ceInk());
    double gw = (cw - 32) / 4.0;
    for (int i = 0; i < 4; i++) {
        double cx = 16 + i * gw;
        if (i > 0) { id_t sep = initFrame(C("UIView"), RECT(cx, 32, 0.5, 36));
            v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.18)); /* beta1四格去白底盒:整卡液态玻璃上直接排,格间极浅竖线分隔 */
            vBool(sep, "setUserInteractionEnabled:", 0); v1(card, "addSubview:", sep); }
        labs[i] = newLabel(card, cx, 28, gw, 28, "–", 22, 0.44, accent); /* 2.7数字22紧凑四列 */
        if (labs[i]) v1Long(labs[i], "setTextAlignment:", 1);
        { id_t nl = newLabel(card, cx, 55, gw, 16, names[i], 11, 0.10, ceMuted()); /* 文字居中 */
          if (nl) v1Long(nl, "setTextAlignment:", 1); }
    } /* beta1未确认数字与四格统一主题色,0也不灰 beta1维护四格数字统一主题色 */
    return y + h + 12;
}
/* 分组行卡:身份色图标底+标题+副题+›,整卡点按(少按钮) */
typedef struct { const char *sym, *title, *sub, *sel; long tag; int danger; } RowSpec;
static double groupCard(id_t sv, double margin, double y, double cw,
                        id_t accent, const RowSpec *rows, int n) {
    double rh = 54, h = rh * n;   /* 2.7定版紧凑分组行 */
    id_t card = newCard(sv, margin, y, cw, h, ceCard());
    for (int i = 0; i < n; i++) {
        double ry = i * rh;
        if (i > 0) { id_t sep = initFrame(C("UIView"), RECT(54, ry, cw - 54 - 14, 0.5));
            v1(sep, "setBackgroundColor:", tinted(ceMuted(), 0.20));
            vBool(sep, "setUserInteractionEnabled:", 0); v1(card, "addSubview:", sep); }
        id_t chip = initFrame(C("UIView"), RECT(12, ry + 11, 32, 32));
        v1(chip, "setBackgroundColor:", tinted(rows[i].danger ? ceRed() : accent, 0.14) /* controlbg 图标底跟随页色统一alpha */);
        roundView(chip, 10); vBool(chip, "setClipsToBounds:", 1); /* 酷安方圆图标底,非全圆 */
        vBool(chip, "setUserInteractionEnabled:", 0); v1(card, "addSubview:", chip);
        id_t iv = initFrame(C("UIImageView"), RECT(7, 7, 18, 18));
        id_t im = sfSymbol(rows[i].sym, 16.0);
        if (im) v1(iv, "setImage:", im);
        v1(iv, "setTintColor:", rows[i].danger ? ceRed() : accent);
        v1Long(iv, "setContentMode:", 1); vBool(iv, "setUserInteractionEnabled:", 0);
        v1(chip, "addSubview:", iv);
        { id_t tl = newLabel(card, 54, ry + 7, cw - 92, 22, rows[i].title, 15, 0.34,
                 rows[i].danger ? ceRed() : ceInk());
          if (tl) { v1Long(tl, "setNumberOfLines:", 1);
                    v1Long(tl, "setLineBreakMode:", 4); } }
        { id_t sl = newLabel(card, 54, ry + 29, cw - 92, 17, rows[i].sub, 11.5, 0.06, ceMuted());
          if (sl) { v1Long(sl, "setNumberOfLines:", 1); v1Long(sl, "setLineBreakMode:", 4);
                    vBool(sl, "setAdjustsFontSizeToFitWidth:", 0);
                    if (rows[i].tag == 13) { v0(sl, "retain"); g_ceThemeRowSub = sl; } } } /* theme.settings 副标题同步 */
        /* build332 隐藏底部文字行(tag12)尾部是开关,› 会被开关压住露边,不显 */
        if (rows[i].tag != 12)
            newLabel(card, cw - 32, ry + 15, 18, 24, "›", 19, 0.2, ceMuted());
        { id_t ob = newOverlayBtn(card, 0, ry, cw, rh, rows[i].sel, rows[i].tag);
          char ab[256]; snprintf(ab, sizeof(ab), "%s，%s", rows[i].title, rows[i].sub);
          if (ob) { v1(ob, "setAccessibilityLabel:", ns(ab));
                    if (rows[i].tag == 13) { v0(ob, "retain"); g_ceThemeRowBtn = ob; } } }
    }
    return y + h + 12;
}
static double groupLabel(id_t sv, double margin, double y, double cw, const char *t) {
    newLabel(sv, margin + 4, y, cw - 8, 22, t, 14.5, 0.36, ceInk());
    return y + 28;
}
static void buildNewPages(id_t root, double W, double H) {
    double margin = CE_PAGE_MARGIN, cw = W - margin * 2;
    int compact = (H < 740.0);
    double pageH = H;                    /* 全屏滚动,dock悬浮玻璃下透过滑过 */

    /* ---------- 制作页容器：主页本体收进独立不透明页 ----------
       此前主页控件直接铺在 root 上，发现/我的只是透明覆盖层，
       切换时主页不隐藏，三页叠在一起透视。现把 root 上除背景层
       （超铺底 + 背景图层，前两个子视图）外的全部主页控件移入
       libraryPage，三页各自独立容器、互斥 hidden。 */
    /* 背景独立常驻 root（超铺底+背景图层），三页透明并排在 strip 里滑动，
       切页背景纹丝不动；页内不再自带背景图跟着滑。 */
    g_pageW = W;
    g_pageStrip = initFrame(C("UIView"), RECT(0, 0, W * 5, H));
    v1(g_pageStrip, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_pageStrip, "setOpaque:", 0);
    v1(root, "addSubview:", g_pageStrip);
    v0(g_pageStrip, "retain");
    {
        id_t lp = initFrame(C("UIView"), RECT(0, 0, W, H));   /* tab0 查ID 最左 */
        v1(lp, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(lp, "setOpaque:", 0);
        v1(g_pageStrip, "addSubview:", lp);
        v0(lp, "retain");
        g_libraryPage = lp;
        id_t subs = respondsTo(root, "subviews") ? m0(root, "subviews") : NULL;
        unsigned long n = subs ? countOf(subs) : 0;
        id_t move[64]; int mn = 0;
        for (unsigned long i = 0; i < n && mn < 64; i++) {
            id_t sv = atIndex(subs, i);
            if (!sv || sv == lp) continue;
            /* 全幅背景层（超铺底/背景图层，宽>=屏宽）留 root，其余主页控件全移入 */
            if (frameOf(sv).size.w >= W) continue;
            move[mn++] = sv;
        }
        for (int i = 0; i < mn; i++) v1(lp, "addSubview:", move[i]);  /* 坐标不变，整页同尺寸 */
    }

    /* ---------- tab1 图标包页:内容首次进页懒内嵌(packPageEnsure) ---------- */
    {
        id_t pp = initFrame(C("UIView"), RECT(W, 0, W, H));
        v1(pp, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(pp, "setOpaque:", 0);
        v1(g_pageStrip, "addSubview:", pp);
        v0(pp, "retain");
        g_packPage = pp;
    }

    /* ---------- Muse 页（2.2）：整页网页对话窗，webview 首次进入懒加载 ---------- */
    {
        id_t bp = initFrame(C("UIView"), RECT(W * 2, 0, W, H));
        v1(bp, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(bp, "setOpaque:", 0);
        v1(g_pageStrip, "addSubview:", bp);
        v0(bp, "retain");
        g_musePageFwd = bp;
        g_musePageW = W; g_musePageH = H;
        /* 启动快：Muse 页延后建，首屏先显；进 Muse 页前由 museBuildLazy 兜底建 */
        if (g_actionTarget)
            ((void(*)(id_t, SEL_T, SEL_T, id_t, double))objc_msgSend)(
                g_actionTarget, S("performSelector:withObject:afterDelay:"),
                S("doMuseBuildLazy"), NULL, 0.35);
    }

    /* ---------- tab3 维护页:失效扫描升格+数据维护分组卡 ---------- */
    {
        id_t tp = initFrame(C("UIView"), RECT(W * 3, 0, W, H));
        v1(tp, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
        vBool(tp, "setOpaque:", 0);
        v1(g_pageStrip, "addSubview:", tp);
        v0(tp, "retain");
        g_maintPage = tp;
        id_t tsv = pageScroll(tp, W, pageH);
        id_t orange = ceMaintAccent(); /* controlbg 维护橙动态跟随深浅 */
        double ty = pageHead(tsv, margin, cw, compact, "维护", "失效扫描 · 备份还原 · 数据健康", orange);
        ty = statHeroCard(tsv, margin, ty, cw, g_maintStatLab, orange, "ID 库健康",
                          (const char *[4]){"ID 条数", "未确认", "失效待处理", "绑定"});
        ty = groupLabel(tsv, margin, ty + 2, cw, "失效扫描");
        /* 主卡:整卡打开失效扫描单页(五分类/更多与设置/导出报告全在内) */
        {
            double rh = 76;   /* 2.7定版紧凑主卡 */
            id_t rc = newCard(tsv, margin, ty, cw, rh, ceCard());
            id_t chip = initFrame(C("UIView"), RECT(14, 16, 44, 44));
            v1(chip, "setBackgroundColor:", tinted(orange, 0.14) /* controlbg 图标底跟随页色统一alpha */);
            roundView(chip, 13); vBool(chip, "setClipsToBounds:", 1);
            vBool(chip, "setUserInteractionEnabled:", 0); v1(rc, "addSubview:", chip);
            id_t iv = initFrame(C("UIImageView"), RECT(10, 10, 24, 24));
            id_t im = sfSymbol("checkmark.shield", 22.0);
            if (im) v1(iv, "setImage:", im);
            v1(iv, "setTintColor:", orange); v1Long(iv, "setContentMode:", 1);
            vBool(iv, "setUserInteractionEnabled:", 0); v1(chip, "addSubview:", iv);
            newLabel(rc, 72, 13, cw - 112, 26, "失效扫描", 17.5, 0.40, ceInk());
            g_maintStaleLab = newLabel(rc, 72, 41, cw - 112, 30,
                     "批量校验 ID 库在架/改名/换 ID，失效一键清理或换正确 ID", 13, 0.06, ceMuted());
            v0(g_maintStaleLab, "retain");
            newLabel(rc, cw - 40, (rh - 26) / 2, 24, 26, "›", 22, 0.2, ceMuted());
            { id_t ob = newOverlayBtn(rc, 0, 0, cw, rh, "doMaintRow:", 0);
              if (ob) v1(ob, "setAccessibilityLabel:", ns("失效扫描，批量校验 ID 库在架、改名、换 ID")); }
            ty += rh + 12;
        }
        ty = groupLabel(tsv, margin, ty + 2, cw, "数据维护");
        { static const RowSpec rows[] = {
            {"arrow.up.arrow.down.circle", "备份与还原", "导出 ID 清单 · 导入名单还原", "doMaintRow:", 1, 0},
            {"stethoscope", "图标包体检", "导出前查缺图/尺寸/非法命名/空文件", "doMaintRow:", 5, 0},
            {"folder.badge.gearshape", "整理旧导出", "根目录多余导出文件夹收进归档 · 只移动不删除", "doMaintRow:", 6, 0},
            {"doc.text.magnifyingglass", "日志导出", "导出诊断日志 txt，发给作者分析", "doMaintRow:", 4, 0},
          }; ty = groupCard(tsv, margin, ty, cw, orange, rows, 4); }
        ty = groupLabel(tsv, margin, ty + 2, cw, "危险操作");
        { static const RowSpec rows[] = {
            {"trash", "清空 ID 库", "清空前自动备份 · 连带未确认与保存清单", "doMaintRow:", 2, 1},
            {"eraser", "清除缓存", "官网图标缓存 · 不动 ID 库和图标包", "doMaintRow:", 3, 0},
          }; ty = groupCard(tsv, margin, ty, cw, orange, rows, 2); }
        vSize(tsv, "setContentSize:", (CGSize_t){W, ty + 20.0});
    }

    /* ---------- 我的页 ---------- */
    id_t mp = initFrame(C("UIView"), RECT(W * 4, 0, W, H));   /* tab4 我的最右 */
    v1(mp, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(mp, "setOpaque:", 0);
    v1(g_pageStrip, "addSubview:", mp);
    v0(mp, "retain");
    g_minePage = mp;
    id_t msv = initFrame(C("UIScrollView"), RECT(0, 0, W, pageH));
    v1(msv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    { UIEdgeInsets_t ins = { 0, 0, 116.0, 0 };   /* dock悬浮让位 */
      ((void (*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
          msv, S("setContentInset:"), ins); }
    styleScrollIndicator(msv, 6, 116, 2); vBool(msv, "setShowsVerticalScrollIndicator:", 0);
    kbScroll(msv);
    v1(mp, "addSubview:", msv);
    id_t greyGreen = ceMineAccent(); /* controlbg 我的绿动态跟随深浅 */
    double ry = pageHead(msv, margin, cw, compact, "我的", "收藏下载 · 外观 · 关于", greyGreen);
    ry = statHeroCard(msv, margin, ry, cw, g_mineStatLab, greyGreen, "数据概览",
                          (const char *[4]){"ID 条数", "未确认", "图标包", "绑定"});
    ry = groupLabel(msv, margin, ry + 2, cw, "登录态");
    { static const RowSpec rows[] = {
        {"key.fill", "导出登录态", "六助手全部 cookie · 存文件App · 勿外传", "doMineRow:", 14, 0},
        {"key", "导入登录态", "选导出的 json 恢复六助手登录", "doMineRow:", 15, 0},
      }; ry = groupCard(msv, margin, ry, cw, greyGreen, rows, 2); }
    ry = groupLabel(msv, margin, ry + 2, cw, "收藏与下载");
    { static const RowSpec rows[] = {
        {"star", "我的收藏 / 我的下载", "本地图标包与下载记录", "doMineRow:", 0, 0},
        {"tray.and.arrow.up", "投稿上架", "投稿图标包给作者上架精选", "doMineRow:", 2, 0},
      }; ry = groupCard(msv, margin, ry, cw, greyGreen, rows, 2); } /* ai.db77 下载管理移通用功能,我的不保留 */
    ry = groupLabel(msv, margin, ry + 2, cw, "外观");
    { char themeSub[96]; ceThemeSubtitle(themeSub, sizeof(themeSub));
      const RowSpec rows[] = {
        {"paintpalette.fill", "外观主题", themeSub, "doMineRow:", 13, 0}, /* 2.7 只留模式+主题色;换背景/液态玻璃调节/隐藏底栏文字已删 */
      };
      ry = groupCard(msv, margin, ry, cw, greyGreen, rows, 1); }
    ry = groupLabel(msv, margin, ry + 2, cw, "联系作者");
    /* 联系卡:QQ好友/QQ群/酷安三行(buildAccountCard 内建) */
    double acctH = 344.0;
    g_acctCard = initFrame(C("UIView"), RECT(margin, ry, cw, acctH));
    v1(g_acctCard, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(g_acctCard, "setOpaque:", 0);
    vBool(g_acctCard, "setClipsToBounds:", 0);
    v1(msv, "addSubview:", g_acctCard);
    buildAccountCard();
    ry += acctH + 14;
    ry = groupLabel(msv, margin, ry + 2, cw, "关于");
    { /* build431 版本号恒读 bundle(与主/扩展 CURRENT_PROJECT_VERSION
         同源),不再写死旧 build 号;读不到才回退当前版 */
      char verSub431[64], verFoot431[64];
      const char *vs431 = NULL, *vb431 = NULL;
      id_t bun431 = m0(K("NSBundle"), "mainBundle");
      id_t info431 = bun431 ? m0(bun431, "infoDictionary") : NULL;
      if (info431) {
        vs431 = utf8(m1(info431, "objectForKey:", ns("CFBundleShortVersionString")));
        vb431 = utf8(m1(info431, "objectForKey:", ns("CFBundleVersion")));
      }
      if (!vs431 || !vs431[0] || vs431[0] == '$') vs431 = "1.0";
      if (!vb431 || !vb431[0] || vb431[0] == '$') vb431 = "435";
      snprintf(verSub431, sizeof(verSub431), "版本 %s（build%s）", vs431, vb431);
      snprintf(verFoot431, sizeof(verFoot431), "Version %s (%s)", vs431, vb431);
      const RowSpec rows[] = {
        {"info.circle", "必看·版本介绍", verSub431, "doAbout", 4, 0},
        {"arrow.clockwise", "重启 App", "保存设置后自动重新加载 · 不退出", "doMineRow:", 10, 0}, /* build333 软重启 */
      }; ry = groupCard(msv, margin, ry, cw, greyGreen, rows, 2);
    { /* version.foot */ id_t vf = newLabel(msv, margin, ry + 2, cw, 20, verFoot431, 12.5, 0.06, ceMuted());
      if (vf) v1Long(vf, "setTextAlignment:", 1); } }
    vSize(msv, "setContentSize:", (CGSize_t){W, ry + 44.0});

    /* 背景应用界面勾选:五页盖层,未勾选盖住root背景 */
    bgInstallPageCover(g_libraryPage, 0, W, H);
    bgInstallPageCover(g_packPage, 1, W, H);
    bgInstallPageCover(g_musePageFwd, 2, W, H);
    bgInstallPageCover(g_maintPage, 3, W, H);
    bgInstallPageCover(g_minePage, 4, W, H);

    /* ---------- 底部悬浮图标 dock(仿真 Muse):玻璃底座+原生分段四图标 ----------
       长按液态用未确认/已入库那个按钮那种:同为系统原生 UISegmentedControl,
       长按指示块放大成液态玻璃透镜折射图标、跟手拖动、松手定选,全是系统
       行为,不再自绘胶囊模拟(自绘胶囊长按只有白块滑动,没有系统透镜)。
       dock.sel 选中中灰底色深浅适配不蓝。
       发现=safari 制作=hammer Muse=bubble.left 我的=person,纯图标无文字。 */
    id_t bar = initFrame(C("UIView"), RECT(CE_DOCK_MARGIN, H - 102, W - CE_DOCK_MARGIN * 2, CE_DOCK_H));   /* build272 整体瘦:dock高66,底边位置不变 */
    g_dockBar = bar; g_dockBarFwd = bar; v0(bar, "retain");
    /* dock.sel 底座玻璃,选中中灰胶囊;删透明图后未选轨道真机看 */
    /* dock.glass 原生液态玻璃实时模糊:无实色tint,弱雾overlay,降低透明度回退中性实底;等高70布局不变 */
    applyLiquidGlass(bar, 33.0, NULL);   /* 2.7定版底栏浮层液态玻璃 */
    { /* dock.glass 弱环境高光:顶部渐变,深浅由ce.dock.hilite重染,不挡触摸 */
      id_t hv = initFrame(C("UIView"), RECT(28, 1, W - 80, 30));
      v1Long(hv, "setTag:", 987080); /* ai.db80 高光层标记供两端对称同步 */
      vBool(hv, "setUserInteractionEnabled:", 0);
      v1(hv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
      id_t gcls = K("CAGradientLayer");
      if (gcls && respondsTo(gcls, "layer")) { id_t gl = m0(gcls, "layer");
        vR(gl, "setFrame:", RECT(0, 0, W - 80, 30));
        if (respondsTo(gl, "setName:")) v1(gl, "setName:", ns("ce.dock.hilite"));
        v1(gl, "setColors:", ceThemeGradColors("ce.dock.hilite", ceThemeIsDark()));
        mD(gl, "setCornerRadius:", 17.0);
        if (respondsTo(gl, "setCornerCurve:")) v1(gl, "setCornerCurve:", ns("continuous"));
        vBool(gl, "setMasksToBounds:", 1);
        id_t hl = m0(hv, "layer"); if (hl) v1(hl, "addSublayer:", gl); }
      v1(bar, "addSubview:", hv); }
    roundView(bar, 33);
    vBool(bar, "setClipsToBounds:", 0);   /* 长按透镜放大不被裁,同未确认分段 */
    /* dock悬浮无黑边:不加阴影,玻璃自身高光分层 */
    v1(root, "addSubview:", bar);
    g_newNav = bar;
    {
        const char *names[5] = {"查ID", "图标包", "Chat", "维护", "我的"}; /* dock.chat 中间页六AI,标签不绑单个助手 */
        const char *syms[5] = {"magnifyingglass", "square.grid.2x2.fill", "bubble.left.fill",
                               "checkmark.shield.fill", "person.fill"};
        id_t items = m0(K("NSMutableArray"), "array");
        for (int i = 0; i < 5; i++) {
            id_t im = sfSymbol(syms[i], 20.0);   /* build272 整体瘦:dock图标22->20 */
            if (im && respondsTo(im, "setAccessibilityLabel:"))
                v1(im, "setAccessibilityLabel:", ns(names[i]));   /* 无障碍页名保留 */
            if (items) v1(items, "addObject:", im ? im : ns(names[i])); /* 图标取不到回退页名,不留空白段 */
        }
        id_t segCls = K("UISegmentedControl");
        id_t seg = NULL;
        if (segCls && items && respondsTo(segCls, "alloc")) {
            seg = m0(segCls, "alloc");
            if (seg && respondsTo(seg, "initWithItems:"))
                seg = m1(seg, "initWithItems:", items);
            else seg = NULL;
        }
        if (seg) {
            vR(seg, "setFrame:", RECT(6, 5, W - CE_DOCK_MARGIN * 2 - 12, 56));   /* build272 整体瘦 */   /* dock.ui 分段高60,胶囊上下留白约5 */
            /* dock.align 五段等分:不按图标内容宽分配,选中胶囊与标签同几何不偏位 */
            if (respondsTo(seg, "setApportionsSegmentWidthsByContent:"))
                vBool(seg, "setApportionsSegmentWidthsByContent:", 0);
            if (respondsTo(seg, "setWidth:forSegmentAtIndex:"))
                for (int i = 0; i < 5; i++)
                    ((void (*)(id_t, SEL_T, double, long))objc_msgSend)(
                        seg, S("setWidth:forSegmentAtIndex:"),
                        (W - CE_DOCK_MARGIN * 2 - 12.0) / 5.0, (long)i);
            { id_t bl2 = m0(bar, "layer");   /* dock.align 去右侧灰影 */
              if (bl2) vFloat(bl2, "setShadowOpacity:", 0.0f);
              id_t sl2 = m0(seg, "layer");
              if (sl2) vFloat(sl2, "setShadowOpacity:", 0.0f); }
            v1Long(seg, "setAutoresizingMask:", 2);          /* flexibleWidth */
            vBool(seg, "setClipsToBounds:", 0);              /* 长按玻璃放大不被裁 */
            /* 原生分段自带系统液态玻璃指示块+长按拖动折射,不自垫玻璃层盖住它 */
            /* build255 dock选中胶囊主题洗色ceTint,深浅动态;不设背景图走原生胶囊+长按液态。 */
            if (respondsTo(seg, "setBackgroundColor:"))
                v1(seg, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); /* dock.glass 轨道透明透出实时模糊 */
            if (respondsTo(seg, "setSelectedSegmentTintColor:"))
                v1(seg, "setSelectedSegmentTintColor:", ceSelTint262()); /* build262 选中胶囊非蓝跟主题 */
            /* dock.sel 不设透明背景图/分隔图:旧外观压掉选中胶囊tint,深色无底色 */
            if (respondsTo(seg, "setTintColor:"))
                v1(seg, "setTintColor:", ceMuted()); /* build352 未选描边灰,选中圆主题色 */
            if (respondsTo(seg, "setMomentary:")) vBool(seg, "setMomentary:", 0);
            if (g_actionTarget && respondsTo(g_actionTarget, "doDockChanged:"))
                /* UIControlEventValueChanged = 1<<12,点按/长按拖动定选都走它 */
                vTarget(seg, "addTarget:action:forControlEvents:",
                        g_actionTarget, S("doDockChanged:"), 4096UL);
            if (g_actionTarget && respondsTo(g_actionTarget, "doDockTap:"))
                /* TouchUpInside=64:同段点按无ValueChanged,兜底关失效扫描 stale.dockclose2 */
                vTarget(seg, "addTarget:action:forControlEvents:",
                        g_actionTarget, S("doDockTap:"), 64UL);
            /* 图标上移给文字让位(学参考视频 dock:图标+2字标签,选中白底衬) */
            if (respondsTo(seg, "setContentOffset:forSegmentAtIndex:"))
                for (int i = 0; i < 5; i++)
                    ((void (*)(id_t, SEL_T, CGSize_t, long))objc_msgSend)(
                        seg, S("setContentOffset:forSegmentAtIndex:"),
                        (CGSize_t){0, -9.0}, (long)i);   /* build272 图标上移9配瘦dock */
            v1(bar, "addSubview:", seg);
            g_dockSeg = seg;
            { double segW = (W - CE_DOCK_MARGIN * 2 - 12.0) / 5.0;
              for (int i = 0; i < 5; i++) {
                  id_t lab = newLabel(bar, 6 + i * segW, 38, segW, 14,
                                      names[i], 10.0, 0.24,
                                      ceDockLab272(i == 2)); /* build272 图标下文字跟主题 */
                  if (lab) { v1Long(lab, "setTextAlignment:", 1);
                             vBool(lab, "setAdjustsFontSizeToFitWidth:", 0);
                             vBool(lab, "setUserInteractionEnabled:", 0);
                             v0(lab, "retain"); g_dockLabs[i] = lab; }
              } }
            { /* 2.7 底栏中间:当前AI头像圆钮(代＋/Chat图标),点进Chat,切换同步 */
              double cx2 = dockSegCenterX(W - CE_DOCK_MARGIN * 2, 2); /* 与seg段中心同几何 */
              id_t ab = initFrame(C("UIButton"), RECT(cx2 - 23, -12, 46, 46));
              v1(ab, "setBackgroundColor:", ceCard());
              roundView(ab, 23.0);
              { id_t abl = m0(ab, "layer");
                mD(abl, "setBorderWidth:", 2.0);
                v1(abl, "setBorderColor:", m0(ceAccent(), "CGColor"));
                v1(abl, "setShadowColor:", m0(rgbd(0.10,0.14,0.20,1.0), "CGColor"));
                vFloat(abl, "setShadowOpacity:", 0.18f);
                mD(abl, "setShadowRadius:", 8.0);
                vSize(abl, "setShadowOffset:", (CGSize_t){0, 3}); }
              id_t aiv = initFrame(C("UIImageView"), RECT(2, 2, 42, 42));
              v1Long(aiv, "setContentMode:", 2);   /* aspectFill */
              v1(aiv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
              /* 根因修:roundView恒masksToBounds=0会撤销先设的clips,
                 头像方图露白方底;必须roundView后补clips(46钮内42图同心,2pt描边环贴合) */
              roundView(aiv, 21.0);
              vBool(aiv, "setClipsToBounds:", 1);
              vBool(aiv, "setUserInteractionEnabled:", 0);
              v1(ab, "addSubview:", aiv);
              if (g_actionTarget)
                  vTarget(ab, "addTarget:action:forControlEvents:",
                          g_actionTarget, S("doDockAvatar:"), 64UL);
              v1(bar, "addSubview:", ab);
              v0(ab, "retain"); g_dockAvatarBtn = ab;
              v0(aiv, "retain"); g_dockAvatarImg = aiv;
              dockAvatarSync();
            }
            dockPillSync(2, 0);   /* 启动默认Claude段;g_newTab此时为未定位哨兵-1不读它 */
            dockTextApply(0);   /* dock.hidetext 重启按存档布局,首帧即对无动画 */
            v0(seg, "release");      /* bar 持有;平衡 alloc,g_dockSeg 随 bar 常驻 */
        } else crumbLog("dock原生分段创建失败");
    }
    /* 顶部/底部渐变遮罩：滚动内容不裸奔到状态栏下与时间重叠；
       dock 下方到屏幕底边渐变延展，无黑色断层带。遮罩不挡触摸，常驻 root。 */
    {
        /* 只留顶部极淡渐变护状态栏;底部不加遮罩带,dock玻璃下内容透过滑过不割裂 */
        struct { double y, h; int top; } fades[1] = {{0, 88, 1}};
        for (int i = 0; i < 1; i++) {
            id_t fv = initFrame(C("UIView"), RECT(0, fades[i].y, W, fades[i].h));
            vBool(fv, "setUserInteractionEnabled:", 0);
            v1(fv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
            id_t gcls = K("CAGradientLayer");
            if (gcls && respondsTo(gcls, "layer")) {
                id_t gl = m0(gcls, "layer");
                vR(gl, "setFrame:", RECT(0, 0, W, fades[i].h));
                if (respondsTo(gl, "setName:")) v1(gl, "setName:", ns("ce.topfade"));
                v1(gl, "setColors:", ceThemeGradColors("ce.topfade", ceThemeIsDark()));   /* theme.dark */
                id_t layer = m0(fv, "layer");
                if (layer) v1(layer, "addSublayer:", gl);
            }
            v1(root, "addSubview:", fv);
            if (fades[i].top) { g_topFade = fv;
                vBool(fv, "setHidden:", 0);
            } else g_bottomFade = fv;
        }
        if (g_dockBar) v1(root, "bringSubviewToFront:", g_dockBar);
        if (g_topFade) v0(g_topFade, "retain");
        if (g_bottomFade) v0(g_bottomFade, "retain");
    }
    newShowTab(uiStateRestoredTab());   /* snapshot 恢复上次退出页,无快照默认Chat */
}
/* build255 红圈元素跟系统主题:输入栏(语音圆/胶囊占位与输入字/表情/+/
   按住说话)+dock(图标/标签/选中胶囊/角标)统一ceAccent/ceTint,
   换主题色与深浅切换时烘色图标叠层重烘,不再黑/灰残留。 */
/* build272 图标跟主题:烘色图标叠层(987002 AlwaysOriginal)换色扫换
   改不了图本身,换主题色/深浅时遍历聊天页按钮按当前图重烘 ceAccent;
   开关胶囊无图标叠层,build284起跟主题色由daToggleCapsulesRefresh重染。预算防失控。 */
/* build297 单按钮烘色叠层重烘(分帧全树共用,不再只聊天页) */
static void ceIconRebakeOne297(id_t v) {
    if (!v || isKindOf(v, "WKWebView")) return;
    /* build284 主题色统一:左圆两钮跳过全量重烘防重复,已在
       ceRedThemeRefresh255显式按ceAccent重烘,与全量同色源 */
    if (v != g_dbMicBtn && v != g_dbSendBtn &&
        isKindOf(v, "UIButton") && respondsTo(v, "currentImage")) {
        id_t img = m0(v, "currentImage");
        id_t subs0 = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
        unsigned long n0 = subs0 ? countOf(subs0) : 0;
        for (unsigned long i = 0; img && i < n0; i++) {
            id_t sv = atIndex(subs0, i);
            if (sv && isKindOf(sv, "UIImageView") && respondsTo(sv, "tag") &&
                ((long (*)(id_t, SEL_T))objc_msgSend)(sv, S("tag")) == 987002L) {
                dbBottomIconOverlay(v, img, ceAccent());
                break;
            }
        }
    }
}
static void ceIconOverlayRebake272(id_t v, int depth, int *budget) {
    if (!v || depth > 24 || *budget <= 0) return;
    (*budget)--;
    ceIconRebakeOne297(v);
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n && *budget > 0; i++)
        ceIconOverlayRebake272(atIndex(subs, i), depth + 1, budget);
}
static void ceRedThemeRefresh255(void) {
    /* build333 合并去重:点选入口与trait回调同代次同明暗各跑一遍
       (符号图重烘/开关胶囊/快捷栏全套)=同帧双倍重活卡屏。同签名
       只跑一次;软重启bump代次后新dock必重跑。dock/快捷栏/深度
       思考恒ceAccent动态色,明暗/主题色统一跟随不写固定色。 */
    int chatReady387 = g_museBuilt && g_musePage && g_musePageFwd && g_musePage==g_musePageFwd;
    { static int lastSig333 = -1;
      int sig333 = g_ceThemeGen297 * 64 + g_ceThemeColorGen * 8
                 + ceThemeColorIdx() * 2 + (ceThemeIsDark() ? 1 : 0);
      if (sig333 == lastSig333) return;
      if (chatReady387) lastSig333 = sig333; } /* build387 Chat未建不消费签名不碰旧控件 */
    if (g_dockSeg) {
        if (respondsTo(g_dockSeg, "setTintColor:"))
            v1(g_dockSeg, "setTintColor:", ceMuted()); /* build352 未选描边灰 */
        if (respondsTo(g_dockSeg, "setSelectedSegmentTintColor:"))
            v1(g_dockSeg, "setSelectedSegmentTintColor:", ceSelTint262()); /* build262 */
        long sel = respondsTo(g_dockSeg, "selectedSegmentIndex")
                 ? (long)mLL(g_dockSeg, "selectedSegmentIndex") : 2;
        for (int i = 0; i < 5; i++) if (g_dockLabs[i])
            v1(g_dockLabs[i], "setTextColor:", ceDockLab272(i == sel)); /* build272 */
    }
    if (g_dockBadge) v1(g_dockBadge, "setBackgroundColor:", ceAccent());
    if (!chatReady387) return; /* build387 只刷dock,Chat建好后补刷 */
    if (g_dbMicBtn) {
        dbLeftIcon271(g_dbMicBtn, g_dbHoldVoice254 ? "keyboard"
                     : "dot.radiowaves.left.and.right", 24.0); /* build271 */
    }
    if (g_dbPlusBtn) dbBottomGlassBtnColor(g_dbPlusBtn, ceAccent());
    if (g_dbEmojiBtn253) {
        btnSetSymbol(g_dbEmojiBtn253, g_dbEmojiOpen257 ? "keyboard" : "face.smiling",
                     g_dbEmojiOpen257 ? 24.0 : 27.0, ceAccent()); /* build260 面板开键盘图标跟主题 */
        mCN(g_dbEmojiBtn253, "setTitleColor:forState:", ceAccent(), 0);
    }
    if (g_dbEmojiCircle254) {
        btnSetSymbol(g_dbEmojiCircle254, "face.smiling", 27.0, ceAccent());
        dbBottomGlassBtnColor(g_dbEmojiCircle254, ceAccent());
    }
    if (g_dbHoldBtn254) {
        mCN(g_dbHoldBtn254, "setTitleColor:forState:", ceAccent(), 0);
        btnSetSymbol(g_dbHoldBtn254, "speaker.wave.2", 15.0, ceAccent()); /* build263 主题刷新图标同调小不回弹 */ /* 不套玻璃配置防叠层压标题 */
    }
    if (g_dbInput) {
        v1(g_dbInput, "setTextColor:", ceAccent());
        v1(g_dbInput, "setTintColor:", ceAccent());
    }
    if (g_dbInputPh) v1(g_dbInputPh, "setTextColor:", tinted(ceAccent(), 0.55));
    g_dbRightState = -1; dbSendBtnRefresh();   /* build271 换主题强制↑/■图标叠层重烘色(平时同态不重刷不闪) */
    daToggleCapsulesRefresh();   /* build284 深度思考等开关胶囊换主题即时重染主题色 */
    { /* build284 底部气泡主题色统一:快捷栏气泡文字/tint恒ceAccent,
         不靠扫换碰运气;开关气泡已由daToggleCapsulesRefresh重染 */
      for (int i = 0; i < DB_SHEET_N; i++) if (g_dbQuickBtns[i]) {
          mCN(g_dbQuickBtns[i], "setTitleColor:forState:", ceAccent(), 0);
          mCN(g_dbQuickBtns[i], "setTitleColor:forState:", ceAccent(), 1);
          v1(g_dbQuickBtns[i], "setTintColor:", ceAccent());
      } }
    { /* build297 聊天页6000预算同步重烘改分帧全树(全界面按钮都覆盖),
         此处只同步顶栏三钮即时 */
      if (g_dbTopLeft) mCN(g_dbTopLeft, "setTitleColor:forState:", ceAccent(), 0);
      if (g_dbWebBtn) mCN(g_dbWebBtn, "setTitleColor:forState:", ceAccent(), 0);
      if (g_dbWebCloseBtn) mCN(g_dbWebCloseBtn, "setTitleColor:forState:", ceAccent(), 0);
      static int logged272; if (!logged272) { logged272 = 1;
          crumbLog("build284 主题色统一 左圆+深度思考开关+底部气泡恒ceAccent"); } }
    { static int logged255; if (!logged255) { logged255 = 1;
        crumbLog("build255 红圈输入栏+dock跟系统主题"); }
    { static int logged262; if (!logged262) { logged262 = 1;
        crumbLog("build262 底部选择色非蓝跟主题 菜单不贴dock宽不超"); } } }
}
