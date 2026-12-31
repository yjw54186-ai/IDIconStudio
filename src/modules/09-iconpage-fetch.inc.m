/* ============== 图标页：列表 / 导入 / 绑定 / 导出映射 ============== */

/* 前置声明（这些 helper 在界面块里定义） */
static id_t makeFilledButton(const char *title, CGRect_t r, id_t bg, id_t fg, double fontSize);
static id_t btnPrimary(const char *title, CGRect_t r, double fs);
static id_t btnSecondary(const char *title, CGRect_t r, double fs);
static id_t btnOutline(const char *title, CGRect_t r, double fs);
static id_t btnGhost(const char *title, CGRect_t r, double fs);
static id_t sfSymbol(const char *name, double pt);
static void btnSetSymbol(id_t b, const char *sym, double pt, id_t tint);
static void dbBottomGlassBtn(id_t b);   /* 底部玻璃钮:玻璃底+彩色图标叠层锁色(32定义) */
static id_t btnDanger(const char *title, CGRect_t r, double fs);
static id_t btnTeal(const char *title, CGRect_t r, double fs);
static void roundView(id_t v, double radius);
static void ivRoundMask(id_t iv, double radius);
static id_t roundedThumb(const char *path, id_t img, double size, double radius);
static id_t decodeThumbBG(const char *path, double size, double radius); /* 4.5 行缩略图降采样 */
static void decodeEnsureWorkers(void);
static id_t gridThumbCache(void);
static void applyDimGradient(id_t mask, double W, double H);
/* 动效与样式的定义在文件后部，这里先声明，前面的页面才能用 */
static void addShadow(id_t v, double opacity, double radius, double dy);
static void vFloat(id_t o, const char *s, float a);
static id_t tinted(id_t color, double alpha);
static id_t rgbd(double r, double g, double b, double a);
static id_t numd(double v);
static id_t basicAnim(const char *keyPath, id_t from, id_t to, double dur, double begin, int autorev, double repeat);
static void keepAnim(id_t a);
static void animFrameEase(id_t v, CGRect_t to, double dur, int opening);
static id_t arrOf(id_t *objs, unsigned long n);
static void iconCachePath(const char *bid, char *out, size_t cap);
static void scanMainTick(const char *sel);
static int sysIconIndex(const char *bid);
static int sysIconPathForBid(const char *bid, char *out, size_t cap);
static void kickSysIcons(void);
static void addIconLoading(id_t iv, double s);
static void iconSetImage(id_t iv, id_t img);
static void installBreathBackground(id_t view, double W, double H);
/* 统一色板：浅蓝波点底 + 白卡片 + 天蓝强调（小八涂鸦风格） */
static id_t ceAccent(void);
static id_t cePrimaryBlue(void);  /* 全局主按钮/选中底色深蓝实心 CE_PRIMARY_* */
static id_t ceInk(void);
static id_t ceMuted(void);
static id_t ceSoft(void);
static id_t ceTint(void);
static id_t ceRed(void);
static id_t ceWhite(void);
static void glassField(id_t f, double radius);
/* 统一液态玻璃组件：host 底下垫一层系统玻璃（UIGlassEffect/毛玻璃），触摸不挡 */
static void applyGlass(id_t host, double radius, id_t tint, double overlay, int interactive, id_t opaque);
static void applyGlassRow(id_t host, double radius, id_t tint, double overlay, id_t opaque, int rowTotal);
static void applyGlassUnified(id_t host, double radius);
static void cePrimarySolidFill(id_t host, double radius, int aboveGlass);
static void dbMenuShow(const char *title, const char **items, int n, void (^cb)(int));
static void dbDialogShow(const char *t, const char *b, const char *b1,
                         const char *b2, int danger, void (^cb)(int));
static void refreshGlassTree(id_t v);
static void vPoint(id_t o, const char *s, CGPoint_t pt);
static id_t bundleImage(const char *name, const char *ext);
static CGRect_t frameOf(id_t o);
static id_t valPoint(CGPoint_t p);
static void openURLString(const char *url);
static void installDotsBackground(id_t view, double W, double H);
static void bgPickedURL(id_t url);   /* 更换背景:选图保存重启保留 */
static void bgResetDefault(void);    /* 更换背景:恢复默认 */
static int bgIsCustom(void);
static id_t bgCurrentImage(void);
/* 2.7 酷安风头部压缩几何(单一出处):标题24+摘要两行收紧+搜索/导入导出/
   三栏各36/36/34,滚动顶 280/244 -> 244/200。07 号 packScrollTop/
   packTopBarY 写死旧值且不在本批分配内,12/15 调用点改走下面 *27
   helper;协调者后续应把 07 两函数同步为同值后删本段(见交付报告)。 */
static double packTopBarY27(void)   { return g_packView == 0 ? 202.0 : 158.0; }
static double packScrollTop27(void) { return g_packView == 0 ? 244.0 : 200.0; }
#define PACK_MF_FIXED_Y27   236.0   /* ID视图:三栏底(202+34),未入库固定区顶 */
#define PACK_MF_FIXED_H27   84.0
#define PACK_MF_SCROLL27    328.0   /* 236+84+8 */
#define PACK_PAGER_H27      38.0
static double packPagerY27(int withMf) { return withMf ? 324.0 : 236.0; }
static int bgPagesMask(void);        /* 应用界面勾选:发现1制作2聊天4我的8 */
static double bgScaleVal(void);      /* 背景缩放 1..2 */
static void bgSetScale(double v);
static void bgTogglePage(int idx);
static void bgInstallPageCover(id_t page, int idx, double W, double H);
static void popIn(id_t view, double delay, double rise);
static void animeFadeIn(id_t view, double delay, double rise); /* beta1轻量入场:opacity+位移,网格/胶囊/底栏用 */
static double animeGridDelay(int idx, int cols); /* anime stagger网格错峰 anime.stagger */
static void animePageTransition(id_t view, int forward); /* anime分页过渡 anime.page */
static void slideIn(id_t view, double rise);
static void tapFeedback(id_t view);
static void pickFxSel(id_t view, int on);   /* 选中特效:照抄「+」快捷面板果冻+粒子 */
static void dbBarParticleAt(double x, double y, double angle, double spin);
static void dbBarParticleStopLater(double delay);
static void showNotice(const char *title, const char *sub, int kind); /* 0失败1成功2警告3信息 */
static void fadeMaskIn(id_t mask);
static void fadeMaskOut(id_t mask);
static void scheduleRemove(id_t v, double dur);
static void presentModal(id_t mask, id_t card, id_t anchor);
static id_t topMostView(void);
static void softListTransition(int forward);  /* 3.3 ID显示/缩略图方向性交叉淡入 */
static void pageTransition(id_t view, int forward);  /* 4.4 全 App 分页方向性过渡 */
static double g_anchorX, g_anchorY; static int g_anchorValid;   /* 最近一次点按中心（窗口坐标） */
static double g_anchorRX, g_anchorRY, g_anchorRW, g_anchorRH; static int g_anchorRectValid; /* 触发卡整框(窗口坐标),方向跟随 */
static double g_modalAnchorX, g_modalAnchorY; static int g_modalAnchorValid; /* 当前弹窗入场锚点，退场缩回同处 */
static double g_modalRX, g_modalRY, g_modalRW, g_modalRH; static int g_modalRectValid; /* 入场来源卡整框,退场缩回同框 */
static id_t g_modalExitingMask; /* modal.relay 退场层:新卡入场前摘掉,防同位叠字 */
/* crash.writeid 退场层全局retain持有:mask移除后不留野指针,下次弹窗不闪退 */
/* crash.writeid2 全局遮罩指针可能已释放被UITouch复用:只认UIView,非视图不retain/release/remove */
static int ceIsView(id_t o){ return o && isKindOf(o,"UIView"); }
static void modalExitingSet(id_t m){ if(!ceIsView(m))m=NULL; if(g_modalExitingMask==m)return; if(m)v0(m,"retain"); if(ceIsView(g_modalExitingMask))v0(g_modalExitingMask,"release"); g_modalExitingMask=m; }
static void noteAnchor(id_t sender);
static double g_anchorAt;   /* 锚点时刻,过期不用防陈旧锚点飞错位 */
static void ceCrossfade(id_t v);
static void dismissModal(id_t mask, id_t card, id_t anchor);
static void topFeedback(id_t v);
static void rebuildIconList(void);
static void onRootLayout(id_t self, SEL_T _cmd);
static void onSplashOut(id_t self, SEL_T cmd, id_t sender);
static void showSplash(void);
static void gridLayoutWindow(int firstLoad);
static int g_gridEnterAnim = 0;  /* 3.4 仅点包进网格时首屏淡入，绑定/导入后刷新不淡入防闪 */
static void gridResetPool(void);
static void refreshPackButtons(int animate);
static void layoutTopBar(int animate);
static void showPackDrop(void);
static void hidePackDrop(void);
static void togglePackDrop(void);

static id_t g_iconPageVC;
static id_t g_iconScroll;
static id_t g_mfFixed;
static id_t g_pagerFixed;   /* 上一页/下一页固定区 */   /* 清单提示+入库按钮固定区（翻页/滚动不走） */
static id_t g_iconSummary;
static char g_bindBid[160];
static char g_bindPath[MAX_PATH];   /* 非空 = 替换这张图的图标 */
static int  g_rowMode;              /* 连列表时用：1=数据库App 2=图标包文件 */
#define ICON_PAGE_SIZE 100
static int  g_page;                 /* 图标页当前页，0 起 */
static char g_search[120];          /* 图标页搜索关键词，空=不过滤 */
static id_t g_searchField;
static id_t g_searchBtn;
#define MAX_HIT 1200
static int g_hitKind[MAX_HIT];      /* 1=数据库App 2=图标包文件 */
static int g_hitIdx[MAX_HIT];
static int g_hitN;
static int  g_pickMode;      /* 0=名字文件 1=批量导入图标 2=绑定单张 3=导出保存 4/5=发现工具选图 6=投稿选包 7=Muse参考图 8=清单合并/拼接 9/10=失效扫描修复 11=下载存储路径选文件夹 12=登录态导入 */

static void vDismiss(id_t vc) {
    ((void(*)(id_t, SEL_T, int, id_t))objc_msgSend)(
        vc, S("dismissViewControllerAnimated:completion:"), 1, NULL);
}

/* P4:文档选择器统一 UTType 口径 initForOpeningContentTypes:asCopy:(复制进沙盒),
   删已废弃 initWithDocumentTypes:inMode:。ids 为 UTI 标识符数组。 */
extern void *dlopen(const char *path, int mode);
static id_t ceDocPickerEx(const char *const *ids, int nIds, int asCopy) {
    dlopen("/System/Library/Frameworks/UniformTypeIdentifiers.framework/UniformTypeIdentifiers", 1);
    id_t cls = K("UIDocumentPickerViewController");
    id_t utCls = K("UTType");
    if (!cls || !utCls) return NULL;
    id_t uts = m0(K("NSMutableArray"), "array");
    for (int i = 0; i < nIds; i++) {
        id_t u = m1(utCls, "typeWithIdentifier:", ns(ids[i]));
        if (u) v1(uts, "addObject:", u);
    }
    if (countOf(uts) == 0) return NULL;
    id_t picker = m0(cls, "alloc");
    if (!picker || !respondsTo(picker, "initForOpeningContentTypes:asCopy:")) {
        if (picker) v0(picker, "release"); return NULL;
    }
    return m2(picker, "initForOpeningContentTypes:asCopy:", uts, (id_t)(long)(asCopy ? 1 : 0));
}
static id_t ceDocPicker(const char *const *ids, int nIds) {
    return ceDocPickerEx(ids, nIds, 1);
}
/* 文件 App 浏览界面(2026-12-26 01:15 用户截图定):UIDocumentPicker
   只是选择器(最近列表式),不是文件 App 的浏览界面;文件夹网格/搜索/
   底部最近项目·共享·浏览/我的iPhone·iCloud·第三方位置是
   UIDocumentBrowserViewController(系统文档浏览器)自带界面。
   initForOpeningContentTypes: 传 public.item+public.data 全类型,
   选文件走 delegate documentBrowser:didPickDocumentsAtURLs:,
   URL 为安全作用域原文件(非 asCopy 副本),musePickedURL 内
   start/stopAccessing 后同步拷进沙盒进托盘。无公开 API 指定初始
   浏览页/位置(浏览器自带恢复上次位置),directoryURL 只是选择器
   的初始目录、浏览器无此属性,不假报能直达「我的 iPhone」。 */
/* 系统文件选择器：single=1 单选（绑定），0 多选（导入图标包） */
static void presentIconPicker(int single) {
    dismissKeyboard();   /* 弹文件选择器前收键盘，回来不残留 */
    static const char *const kPickTypes[] = {
        "public.png", "public.image", "public.zip-archive",
        "com.pkware.zip-archive", "public.data", "public.text", "public.plain-text" };
    id_t picker = ceDocPicker(kPickTypes, 7);
    if (!picker) return;
    v1(picker, "setDelegate:", g_actionTarget);
    vBool(picker, "setAllowsMultipleSelection:", single ? 0 : 1);

    id_t window = ceKeyWindow();
    id_t host = window ? m0(window, "rootViewController") : NULL;  /* 2.5图标包内嵌页,选择器走root呈现链 */
    if (!host) { v0(picker, "release"); return; }
    if (respondsTo(picker, "popoverPresentationController")) {
        id_t pop = m0(picker, "popoverPresentationController");
        if (pop && respondsTo(pop, "setSourceView:")) v1(pop, "setSourceView:", m0(host, "view"));
    }
    vPresent(host, "presentViewController:animated:completion:", picker, 1);
    v0(picker, "release");   /* present 已持有,平衡 alloc/init */
}

/* 批量导入：把选中的图片文件复制进 Documents/图标包 */
/* zip 文件名 → 图标包名（去掉 .zip，非法字符换 _，中文原样保留） */
static void sanitizePackName(const char *base, char *out, size_t cap) {
    char t[160];
    snprintf(t, sizeof(t), "%s", base ? base : "");
    char *d = strrchr(t, '.');
    if (d && strEqNoCase(d + 1, "zip")) *d = 0;
    size_t k = 0;
    for (const char *q = t; *q && k + 1 < cap; q++) {
        unsigned char c = (unsigned char)*q;
        if (c >= 0x80) out[k++] = (char)c;
        else if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                 (c >= '0' && c <= '9') || c == '-' || c == '_' || c == ' ') out[k++] = (char)c;
        else out[k++] = '_';
    }
    out[k] = 0;
    while (k > 0 && (out[k - 1] == ' ' || out[k - 1] == '.')) out[--k] = 0;
    if (k == 0) snprintf(out, cap, "图标包");
}

/* P3:导入后台化。zip 解压/复制在 worker 线程,主线程只收结果刷新;
   security-scoped 访问在 worker 内 start/stop,urls 数组 retain 保活。 */
/* 单图导入校验(img.validate):扩展名与文件头 magic 必须一致
   (png/jpg/jpeg/webp,与图标扫描认的格式一致),大小 0<尺寸<=32MB
   (与 zip 单条配额同口径)。非法在复制前拒绝,同名已有图不被覆盖;
   HEIC/GIF 等扫描不认的格式以前会假报导入成功却看不见,现明确拒绝。
   返回 1=合法,0=非法(errOut 写明原因)。 */
#define SINGLE_IMG_MAX (32u << 20)
static int validateSingleImage(const char *path, char *errOut, size_t errCap) {
    const char *base = path ? strrchr(path, '/') : NULL;
    base = base ? base + 1 : (path ? path : "");
    int kind = extIs(base, "png") ? 1 :
               (extIs(base, "jpg") || extIs(base, "jpeg")) ? 2 :
               extIs(base, "webp") ? 3 : 0;
    if (!kind) {
        if (errOut) snprintf(errOut, errCap, "只支持 png/jpg/webp 图片：%s", base);
        return 0;
    }
    int fd = open(path, 0);
    if (fd < 0) {
        if (errOut) snprintf(errOut, errCap, "图片读不出来：%s", base);
        return 0;
    }
    long sz = lseek(fd, 0, SEEK_END);
    unsigned char head[16];
    long got = 0;
    if (sz > 0 && lseek(fd, 0, SEEK_SET) >= 0) {
        while (got < 16) {
            long r = read(fd, head + got, (size_t)(16 - got));
            if (r < 0 && errno == 4) continue;
            if (r <= 0) break;
            got += r;
        }
    }
    close(fd);
    if (sz <= 0 || got < 12) {
        if (errOut) snprintf(errOut, errCap, "图片为空或损坏：%s", base);
        return 0;
    }
    if (sz > (long)SINGLE_IMG_MAX) {
        if (errOut) snprintf(errOut, errCap, "图片超过 32MB 上限：%s", base);
        return 0;
    }
    int magicOk = 0;
    if (kind == 1)
        magicOk = head[0] == 0x89 && head[1] == 'P' && head[2] == 'N' && head[3] == 'G' &&
                  head[4] == 0x0D && head[5] == 0x0A && head[6] == 0x1A && head[7] == 0x0A;
    else if (kind == 2)
        magicOk = head[0] == 0xFF && head[1] == 0xD8 && head[2] == 0xFF;
    else
        magicOk = !memcmp(head, "RIFF", 4) && !memcmp(head + 8, "WEBP", 4);
    if (!magicOk) {
        if (errOut) snprintf(errOut, errCap, "图片内容与扩展名不符，已拒绝：%s", base);
        return 0;
    }
    return 1;
}

typedef struct {
    id_t urls; int ok; char lastPack[120]; char err[200];
    int rejected; int manifest; int single;   /* 被拒条目数/本次带 manifest/本次有单图 */
} ImportJob;
static void importJobErr(ImportJob *j, const char *msg) {
    if (!msg || !msg[0]) return;
    if (!j->err[0]) { snprintf(j->err, sizeof(j->err), "%s", msg); return; }
    size_t cur = strlen(j->err);
    if (cur + 4 < sizeof(j->err)) snprintf(j->err + cur, sizeof(j->err) - cur, "；%s", msg);
}
static volatile int g_importBusy;
static void *importWorker(void *arg) {
    ImportJob *j = (ImportJob *)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    unsigned long n = countOf(j->urls);
    iconsDirPath();
    for (unsigned long i = 0; i < n; i++) {
        id_t u = atIndex(j->urls, i);
        if (!u) continue;
        if (respondsTo(u, "startAccessingSecurityScopedResource")) mBool0(u, "startAccessingSecurityScopedResource");
        id_t ps = respondsTo(u, "path") ? m0(u, "path") : NULL;
        const char *pth = ps ? utf8(ps) : NULL;
        char pcopy[MAX_PATH];
        snprintf(pcopy, sizeof(pcopy), "%s", pth ? pth : "");
        if (pcopy[0]) {
            const char *base = strrchr(pcopy, '/');
            base = base ? base + 1 : pcopy;
            if (extIs(base, "zip")) {          /* 一个 zip = 一个独立图标包目录 */
                char pk[120];
                sanitizePackName(base, pk, sizeof(pk));
                char pkDir[MAX_PATH];
                snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, pk);
                int k = 1;
                while (dirExists(pkDir) && k < 200) {
                    char alt[150];
                    snprintf(alt, sizeof(alt), "%s_%d", pk, ++k);
                    snprintf(pkDir, sizeof(pkDir), "%s/%s", g_iconDir, alt);
                }
                /* 不预建 pkDir:解压先落临时目录,成功才提交成包,失败不留空包/半成品 */
                ZipImportResult zr;
                int n2 = extractZipIconsTo(pcopy, pkDir, &zr);
                j->rejected += zr.rejected;
                if (zr.manifest > 0) j->manifest = 1;
                if (n2 > 0 || zr.manifest > 0) {
                    if (n2 > 0) j->ok += n2;
                    const char *nn = strrchr(pkDir, '/');
                    nn = nn ? nn + 1 : pkDir;
                    snprintf(j->lastPack, sizeof(j->lastPack), "%s", nn);
                    if (n2 > 0) {
                        cleanDirPath();
                        char bDir[MAX_PATH];
                        snprintf(bDir, sizeof(bDir), "%s/%s", g_cleanDir, nn);
                        makeCleanCopy(pkDir, bDir);
                    }
                }
                if (zr.err[0]) importJobErr(j, zr.err);
            } else {                           /* 单张图片：进「手动添加」包 */
                char verr[200] = "";
                if (!validateSingleImage(pcopy, verr, sizeof(verr))) {
                    j->rejected++;             /* 非法图复制前拒绝,同名已有图不动 */
                    importJobErr(j, verr);
                } else {
                    char dstDir[MAX_PATH];
                    snprintf(dstDir, sizeof(dstDir), "%s/手动添加", g_iconDir);
                    if (mkdir(dstDir, 0755) != 0 && !dirExists(dstDir)) {
                        j->rejected++;
                        importJobErr(j, "「手动添加」目录创建失败");
                    } else {
                        char dst[MAX_PATH];
                        snprintf(dst, sizeof(dst), "%s/%s", dstDir, base);
                        if (copyFileBytes(pcopy, dst) > 0) { j->ok++; j->single = 1; }
                        else { j->rejected++; importJobErr(j, "单图复制失败"); }
                    }
                }
            }
        }
        if (respondsTo(u, "stopAccessingSecurityScopedResource")) v0(u, "stopAccessingSecurityScopedResource");
    }
    if (g_actionTarget) {
        id_t val = ((id_t (*)(id_t, SEL_T, void *))objc_msgSend)(
            K("NSValue"), S("valueWithPointer:"), j);
        ((void (*)(id_t, SEL_T, SEL_T, id_t, int))objc_msgSend)(
            g_actionTarget, S("performSelectorOnMainThread:withObject:waitUntilDone:"),
            S("doImportDone:"), val, 0);
    } else {
        if (j->urls) v0(j->urls, "release");
        free(j);
        g_importBusy = 0;
    }
    if (pool) v0(pool, "drain");
    return NULL;
}
static void loadManifest(int onlyPack);
static void showMfAskConfirm(void);
static void onImportDone(id_t self, SEL_T cmd, id_t obj) {
    (void)self; (void)cmd;
    ImportJob *j = obj ? (ImportJob *)((void *(*)(id_t, SEL_T))objc_msgSend)(obj, S("pointerValue")) : NULL;
    g_importBusy = 0;
    if (!j) return;
    if (j->lastPack[0]) {
        writeLastPack(j->lastPack);
        packsScan();
        for (int q = 0; q < g_packN; q++)
            if (strEqNoCase(g_packName[q], j->lastPack)) { g_curPack = q; break; }
        g_scopeAll = 0;
        traceNum("STEP icons.pack.new=", g_packN);
    } else if (j->single) {
        packsScan();   /* 单图进「手动添加」:刷新包列表,不切换当前包 */
    }
    char t[400];
    if (j->err[0] && j->ok == 0 && !j->manifest)
        snprintf(t, sizeof(t), "导入失败：%s", j->err);
    else if (j->ok == 0 && j->manifest)
        snprintf(t, sizeof(t), "已导入图标包清单（0 张图标）→ Documents/图标包%s%s%s",
                 j->err[0] ? "（部分拦截：" : "", j->err[0] ? j->err : "", j->err[0] ? "）" : "");
    else
        snprintf(t, sizeof(t), "已导入 %d 张图标 → Documents/图标包%s%s%s", j->ok,
                 j->err[0] ? "（部分拦截：" : "", j->err[0] ? j->err : "", j->err[0] ? "）" : "");
    if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
    rebuildIconList();
    /* 只有本次真带 manifest 才弹入库确认:导入 0 张且无 manifest 时
       不拿旧包清单弹窗;无 manifest 的纯图标包同理不弹 */
    if (j->manifest) {
        g_mfSuppressed = 0;
        loadManifest(g_curPack >= 0 ? g_curPack : -1);
        showMfAskConfirm();
    }
    if (j->urls) v0(j->urls, "release");
    free(j);
}
/* 返回 1=已派后台(完成走 onImportDone),0=忙(调用方提示等这次完成),
   2=启动失败且已在此提示准确原因(调用方勿再覆盖成「正在导入中」) */
static int importIconsFromURLs(id_t urls) {
    if (!urls) return 2;
    if (!__sync_bool_compare_and_swap(&g_importBusy, 0, 1)) return 0;
    ImportJob *j = (ImportJob *)calloc(1, sizeof(ImportJob));
    if (!j) {
        g_importBusy = 0;
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("导入失败：内存不足，请稍后再试"));
        return 2;
    }
    j->urls = urls;
    v0(urls, "retain");
    if (g_iconSummary) v1(g_iconSummary, "setText:", ns("正在后台导入图标包…"));
    unsigned long th = 0;
    if (pthread_create(&th, NULL, importWorker, j) == 0) { pthread_detach(th); return 1; }
    v0(urls, "release");
    free(j);
    g_importBusy = 0;
    if (g_iconSummary) v1(g_iconSummary, "setText:", ns("导入失败：后台线程启动失败，请稍后再试"));
    return 2;
}

/* 手动绑定一张图：复制成 <BundleID>.png */
static void handleBindURL(id_t url) {
    if (!url) {
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns("没有选中图片"));
        return;
    }
    if (respondsTo(url, "startAccessingSecurityScopedResource")) mBool0(url, "startAccessingSecurityScopedResource");
    id_t ps = respondsTo(url, "path") ? m0(url, "path") : NULL;
    const char *pth = ps ? utf8(ps) : NULL;

    {   /* img.validate:绑定/替换同样先校验,非法不覆盖原图不写绑定 */
        char verr[200] = "";
        int valid = (pth && pth[0]) && validateSingleImage(pth, verr, sizeof(verr));
        if (valid && g_bindPath[0]) {     /* 替换须与目标同格式,防 .png 名装 jpg 内容 */
            int srcPng = extIs(pth, "png"), dstPng = extIs(g_bindPath, "png");
            int srcJpg = extIs(pth, "jpg") || extIs(pth, "jpeg");
            int dstJpg = extIs(g_bindPath, "jpg") || extIs(g_bindPath, "jpeg");
            int srcWebp = extIs(pth, "webp"), dstWebp = extIs(g_bindPath, "webp");
            if (!((srcPng && dstPng) || (srcJpg && dstJpg) || (srcWebp && dstWebp))) {
                valid = 0;
                snprintf(verr, sizeof(verr), "替换图片格式须与原图一致（png/jpg/webp）");
            }
        }
        if (!valid) {
            if (respondsTo(url, "stopAccessingSecurityScopedResource")) v0(url, "stopAccessingSecurityScopedResource");
            if (g_iconSummary)
                v1(g_iconSummary, "setText:", ns(verr[0] ? verr : "这张图读不出来，换一张试试"));
            g_bindPath[0] = 0;
            return;
        }
    }

    if (g_bindPath[0]) {                  /* 替换图标包里的某一张 */
        int rc2 = (pth && pth[0]) ? copyFileBytes(pth, g_bindPath) : -1;
        if (respondsTo(url, "stopAccessingSecurityScopedResource")) v0(url, "stopAccessingSecurityScopedResource");
        const char *bn = strrchr(g_bindPath, '/');
        bn = bn ? bn + 1 : g_bindPath;
        char t2[300];
        if (rc2 > 0) snprintf(t2, sizeof(t2), "已替换：%s", bn);
        else snprintf(t2, sizeof(t2), "替换失败：这张图读不出来，换一张试试");
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t2));
        g_bindPath[0] = 0;
        if (rc2 > 0) rebuildIconList();
        return;
    }

    int rc = (pth && pth[0]) ? bindIconTo(g_bindBid, pth) : -1;
    if (respondsTo(url, "stopAccessingSecurityScopedResource")) v0(url, "stopAccessingSecurityScopedResource");
    if (rc > 0) {
        char t[260];
        snprintf(t, sizeof(t), "已绑定：%s（已存入 图标包/%s.png）", g_bindBid, g_bindBid);
        if (g_iconSummary) v1(g_iconSummary, "setText:", ns(t));
        rebuildIconList();
    } else if (g_iconSummary) {
        v1(g_iconSummary, "setText:", ns("绑定失败：这张图读不出来，换一张试试"));
    }
}

/* 一行：图标 + App 名 + Bundle ID + 状态，整行可点（点 = 手动绑定） */
/* 4.5 行图标：缓存命中直贴，未命中 ImageIO 降采样到行尺寸（旧版 100 行 x2 张原图同步解码） */
/* heat.thumb:同图多尺寸(42/46/52/56)不再逐档重复解码+存PNG。
   缓存未命中精确档时复用已缓存的稍大档(<=1.35倍,下采样显示
   清晰度不降,圆角烘焙比例差可忽略);精确档优先,视觉口径不变。 */
static id_t rowThumbCacheLookup(const char *path, double size) {
    static const double tiers[] = { 25, 30, 42, 46, 52, 54, 56, 84 };
    id_t cache = gridThumbCache();
    if (!cache || !path || !path[0]) return NULL;
    for (int t = -1; t < 8; t++) {
        double s = t < 0 ? size : tiers[t];
        if (t >= 0 && (s <= size || s > size * 1.35)) continue;
        char key[MAX_PATH + 40];
        snprintf(key, sizeof(key), "%s|%.0f|12.0", path, s);
        id_t hit = m1(cache, "objectForKey:", ns(key));
        if (hit) { v0(hit, "retain"); return hit; }
    }
    return NULL;
}
static id_t rowThumbCached(const char *path, double size) {
    /* 主线程专用：只查内存缓存，绝不在主线程同步解码（50张新图标
       同帧解码是卡屏/内存尖峰主因）。未命中返回NULL走占位，后台解好回填。 */
    return rowThumbCacheLookup(path, size);   /* heat.thumb */
}
static id_t rowThumb(const char *path, double size) {
    if (!path || !path[0]) return NULL;
    char key[MAX_PATH + 40];
    snprintf(key, sizeof(key), "%s|%.0f|12.0", path, size);
    id_t cache = gridThumbCache();
    id_t hit = rowThumbCacheLookup(path, size);   /* heat.thumb 稍大档复用不重解 */
    if (hit) return hit;
    decodeEnsureWorkers();   /* 确保 cgResolve 已做，降采样函数指针可用 */
    id_t img = decodeThumbBG(path, size, 12.0);   /* retained */
    if (img && cache) {   /* 带cost入缓存,totalCostLimit才生效防无界驻留 */
        double px = size * ceScreenScale();
        if (respondsTo(cache, "setObject:forKey:cost:"))
            ((void(*)(id_t, SEL_T, id_t, id_t, unsigned long))objc_msgSend)(
                cache, S("setObject:forKey:cost:"), img, ns(key),
                (unsigned long)(px * px * 4.0));
        else m2(cache, "setObject:forKey:", img, ns(key));
    }
    return img;   /* 调用方 setImage 后 release（缓存也持有） */
}
/* 行图标异步解码(row.async):11 的 decode worker 队列是包内网格
   idx 专用(按 g_iconPath[idx]+代次贴池 cell),接口不接受任意
   路径+视图,故本文件内同款做法:主线程只贴缓存/占位,未命中派
   后台队列 rowThumb 解码(结果入同一缩略图缓存),完成回主队列贴图。
   身份校验:视图 tag 记请求令牌,回填时令牌对不上或视图已不在
   层级里就不贴,防行重建后错位贴图。同图同尺寸在途只解一次,
   后到行登记为等待者一并回填。动画不砍:回填走 ceCrossfade。 */
#define ROW_THUMB_WAIT_MAX 256
typedef struct {
    char key[MAX_PATH + 40];
    id_t iv;
    long token;
    int active;
} RowThumbWait;
static RowThumbWait g_rowWaits[ROW_THUMB_WAIT_MAX];
static volatile int g_rowWaitLock;
static volatile long g_rowThumbSeq;
static id_t g_rowThumbQ;
static void rowWaitLock(void) {
    while (!__sync_bool_compare_and_swap(&g_rowWaitLock, 0, 1)) usleep(200);
}
static void rowWaitUnlock(void) { __sync_lock_release(&g_rowWaitLock); }
static void rowThumbFillAsync(id_t iv, const char *path, double size) {
    if (!iv || !path || !path[0]) return;
    if (!g_rowThumbQ) {   /* 主线程建队列 */
        g_rowThumbQ = m0(m0(K("NSOperationQueue"), "alloc"), "init");
        if (g_rowThumbQ) {
            v0(g_rowThumbQ, "retain");
            if (respondsTo(g_rowThumbQ, "setMaxConcurrentOperationCount:"))
                v1Long(g_rowThumbQ, "setMaxConcurrentOperationCount:", 6);
        }
    }
    if (!g_rowThumbQ) return;
    char key[MAX_PATH + 40];
    snprintf(key, sizeof(key), "%s|%.0f|12.0", path, size);
    long token = 880000000L + (__sync_add_and_fetch(&g_rowThumbSeq, 1) & 0x3FFFFFFFL);
    v1Long(iv, "setTag:", token);
    v0(iv, "retain");
    rowWaitLock();
    int inFlight = 0, slot = -1;
    for (int i = 0; i < ROW_THUMB_WAIT_MAX; i++) {
        if (g_rowWaits[i].active && !strcmp(g_rowWaits[i].key, key)) inFlight = 1;
        if (!g_rowWaits[i].active && slot < 0) slot = i;
    }
    if (slot >= 0) {
        snprintf(g_rowWaits[slot].key, sizeof(g_rowWaits[0].key), "%s", key);
        g_rowWaits[slot].iv = iv;
        g_rowWaits[slot].token = token;
        g_rowWaits[slot].active = 1;
    }
    rowWaitUnlock();
    if (slot < 0) { v0(iv, "release"); return; }   /* 等待表满:保留占位,下次重建命中缓存 */
    if (inFlight) return;                          /* 同图已在解,等一并回填 */
    char *pathCopy = strdup(path);
    double sizeCopy = size;
    char *keyCopy = strdup(key);
    if (!pathCopy || !keyCopy) {   /* 摘掉自己的等待登记,不留悬挂 */
        rowWaitLock();
        if (g_rowWaits[slot].active && g_rowWaits[slot].token == token) {
            g_rowWaits[slot].active = 0; g_rowWaits[slot].iv = NULL;
        }
        rowWaitUnlock();
        v0(iv, "release"); free(pathCopy); free(keyCopy);
        return;
    }
    void (^worker)(void) = ^(void) {
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        id_t th = pathCopy ? rowThumb(pathCopy, sizeCopy) : NULL;   /* 后台解码+入缓存 */
        /* 摘下本 key 全部等待者(堆分配,block 只捕获指针) */
        RowThumbWait *mine = (RowThumbWait *)malloc(sizeof(RowThumbWait) * ROW_THUMB_WAIT_MAX);
        int mineN = 0;
        if (!mine) {   /* 分配失败也要摘等待者放行,不留悬挂 retain */
            rowWaitLock();
            for (int i = 0; i < ROW_THUMB_WAIT_MAX; i++)
                if (g_rowWaits[i].active && keyCopy && !strcmp(g_rowWaits[i].key, keyCopy)) {
                    if (g_rowWaits[i].iv) v0(g_rowWaits[i].iv, "release");
                    g_rowWaits[i].active = 0; g_rowWaits[i].iv = NULL;
                }
            rowWaitUnlock();
            if (th) v0(th, "release"); free(pathCopy); free(keyCopy);
            if (pool) v0(pool, "drain"); return;
        }
        rowWaitLock();
        for (int i = 0; i < ROW_THUMB_WAIT_MAX; i++) {
            if (g_rowWaits[i].active && keyCopy && !strcmp(g_rowWaits[i].key, keyCopy)) {
                mine[mineN++] = g_rowWaits[i];
                g_rowWaits[i].active = 0;
                g_rowWaits[i].iv = NULL;
            }
        }
        rowWaitUnlock();
        id_t mq = m0(K("NSOperationQueue"), "mainQueue");
        if (mq && th && mineN > 0) {
            void (^fin)(void) = ^(void) {
                for (int i = 0; i < mineN; i++) {
                    id_t wiv = mine[i].iv;
                    if (wiv && m0(wiv, "superview") &&
                        ((long (*)(id_t, SEL_T))objc_msgSend)(wiv, S("tag")) == mine[i].token) {   /* 身份校验防错位 */
                        ceCrossfade(wiv);
                        iconSetImage(wiv, th);
                        /* 摘占位玻璃层+加载层:玻璃子视图在图片层之上,
                           不摘会把已贴图标蒙成毛玻璃(同 35b 回填口径) */
                        id_t subs = m0(wiv, "subviews");
                        unsigned long sn = subs ? countOf(subs) : 0;
                        for (unsigned long k = 0; k < sn; k++)
                            v0(atIndex(subs, k), "removeFromSuperview");
                        v1(wiv, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
                    }
                    if (wiv) v0(wiv, "release");
                }
                v0(th, "release"); free(pathCopy); free(keyCopy); free(mine);
            };
            void *cp2 = _Block_copy(fin);
            ((void (*)(id_t, SEL_T, void *))objc_msgSend)(mq, S("addOperationWithBlock:"), cp2);
            _Block_release(cp2);
        } else {
            for (int i = 0; i < mineN; i++) if (mine[i].iv) v0(mine[i].iv, "release");
            if (th) v0(th, "release");
            free(pathCopy); free(keyCopy); free(mine);
        }
        if (pool) v0(pool, "drain");
    };
    void *cp = _Block_copy(worker);
    ((void (*)(id_t, SEL_T, void *))objc_msgSend)(g_rowThumbQ, S("addOperationWithBlock:"), cp);
    _Block_release(cp);
}
/* 图标包 ID 显示网格:2.7 酷安风高密度——透明格,6列,官方缓存图
   44-48pt 圆角裁切居中+应用名两行+Bundle ID一行小字,已匹配状态
   小胶囊压图标底部(已替换主题色/替换橙字)+右上包图小缩略,
   未匹配无标;点格挑图绑定,长按取消绑定(手动+自动匹配同口径)。
   几何:边距12,格宽=(W-24)/6(390宽=61),图标=格宽-13钳44-48,
   格高92(图标48+名26+ID12+间距),行距94。tag mode*100000+idx 不变。 */
#define ICON_GRID_COLS 6
#define ICON_GRID_GAP  2.0
#define ICON_GRID_CELL_H 92.0
#define ICON_GRID_PITCH (ICON_GRID_CELL_H + ICON_GRID_GAP)
static double iconGridCellW(double pageW) {
    return (pageW - 24.0) / ICON_GRID_COLS;
}
static double iconGridX(double pageW, int col) {
    return 12.0 + col * iconGridCellW(pageW);
}
static void addIconRow(double pageW, double x, double y, int idx, const char *name, const char *bid,
                       const char *iconPath, int mode) {
    id_t cLabel = ceInk();
    id_t cSub = ceMuted();
    double cellW = iconGridCellW(pageW), cellH = ICON_GRID_CELL_H;

    double iconS = cellW - 13.0; if (iconS > 48.0) iconS = 48.0; if (iconS < 44.0) iconS = 44.0; /* 2.7 图标44-48 */
    double ix = (cellW - iconS) / 2.0;
    /* p1风格:透明格无白卡无玻璃无阴影 */
    id_t card = initFrame(C("UIView"), RECT(x, y, cellW, cellH));
    v1(card, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    vBool(card, "setOpaque:", 0);
    v1(g_iconScroll, "addSubview:", card);

    /* 原图标居中:原生官网图标优先;无原生缓存才用图标包图兜底 */
    const char *leftIcon = NULL;
    char nativeFb[MAX_PATH] = {0};
    if (mode != 2 && bid && bid[0]) {
        iconCachePath(bid, nativeFb, sizeof(nativeFb));
        if (!fileOk(nativeFb) && sysIconIndex(bid) >= 0) { sysIconPathForBid(bid, nativeFb, sizeof(nativeFb)); kickSysIcons(); }
        if (fileOk(nativeFb)) leftIcon = nativeFb;
    }
    if (!leftIcon && iconPath && iconPath[0]) leftIcon = iconPath;
    /* row.async 主线程只贴缓存,未命中占位+后台解码回填,不再同步解码 */
    id_t img = NULL;
    if (leftIcon && leftIcon[0]) img = rowThumbCached(leftIcon, iconS);
    id_t iv = NULL;
    if (img) {
        iv = m0(m1(m0(K("UIImageView"), "alloc"), "initWithImage:", img), "autorelease");
        v0(img, "release");
        v1Long(iv, "setContentMode:", 1);   /* scaleAspectFill */
    } else {
        iv = initFrame(C("UIImageView"), RECT(ix, 2, iconS, iconS));
        v1Long(iv, "setContentMode:", 1);
        applyGlass(iv, 12.0, ceTint(), 0.08, 0, ceTint());
        addIconLoading(iv, iconS);
        if (leftIcon && leftIcon[0]) rowThumbFillAsync(iv, leftIcon, iconS);
        if (bid && sysIconIndex(bid) >= 0) kickSysIcons();
    }
    vR(iv, "setFrame:", RECT(ix, 2, iconS, iconS));
    vBool(iv, "setClipsToBounds:", 1);
    id_t ivLayer = m0(iv, "layer");
    if (ivLayer) {
        mD(ivLayer, "setCornerRadius:", iconS * CE_ICON_RADIUS_RATIO);
        vBool(ivLayer, "setMasksToBounds:", 1);
    }
    v1(card, "addSubview:", iv);

    /* 已匹配:右上包图小缩略压图标角+状态条半透白胶囊压图标底部(p1片);
       已清空/取消的 ID 被排除集挡住 iconPath 为空,不再显示已替换 */
    const char *rightIcon = (mode != 2 && iconPath && iconPath[0]) ? iconPath : NULL;
    if (rightIcon) {
        id_t rimg = rowThumbCached(rightIcon, 20.0);   /* row.async 同左图,2.7小缩略20 */
        id_t rim = NULL;
        if (rimg) {
            rim = m0(m1(m0(K("UIImageView"), "alloc"), "initWithImage:", rimg), "autorelease");
            v0(rimg, "release");
        } else {
            rim = initFrame(C("UIImageView"), RECT(ix + iconS - 18.0, 0, 20.0, 20.0));
            applyGlass(rim, 20.0 * CE_ICON_RADIUS_RATIO, ceTint(), 0.08, 0, ceTint());
            rowThumbFillAsync(rim, rightIcon, 20.0);
        }
        if (rim) {
            vR(rim, "setFrame:", RECT(ix + iconS - 18.0, 0, 20.0, 20.0));
            v1Long(rim, "setContentMode:", 1);
            vBool(rim, "setClipsToBounds:", 1);
            id_t rl = m0(rim, "layer");
            if (rl) { vBool(rl, "setMasksToBounds:", 1); mD(rl, "setCornerRadius:", 20.0 * CE_ICON_RADIUS_RATIO); }
            v1(card, "addSubview:", rim);
        }
        int replaced = (bid && bid[0] && mapGet(bid) && fileOk(mapGet(bid))) ? 1 : 0;
        id_t badge = initFrame(C("UILabel"), RECT(ix + 3, 2 + iconS - 14, iconS - 6, 13));
        v1(badge, "setText:", ns(replaced ? "已替换" : "替换"));
        v1(badge, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 8.5, 0.3));
        v1(badge, "setTextColor:", replaced ? ceAccent() : rgbd(0.85, 0.55, 0.05, 1.0));
        v1Long(badge, "setTextAlignment:", 1);
        v1(badge, "setBackgroundColor:", tinted(ceCard(), 0.86));
        roundView(badge, 6.5); vBool(badge, "setClipsToBounds:", 1);
        v1(card, "addSubview:", badge);
    }

    /* 应用名两行居中截断,不与任何按钮同行相压 */
    id_t nameL = initFrame(C("UILabel"), RECT(1, iconS + 5, cellW - 2, 26));
    v1(nameL, "setText:", ns(name && name[0] ? name : "(未命名)"));
    v1(nameL, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", 10.0, 0.05));
    v1(nameL, "setTextColor:", cLabel);
    v1(nameL, "setBackgroundColor:", m0(K("UIColor"), "clearColor")); vBool(nameL, "setOpaque:", 0);
    v1Long(nameL, "setTextAlignment:", 1);
    v1Long(nameL, "setNumberOfLines:", 2);
    v1Long(nameL, "setLineBreakMode:", 4);
    v1(card, "addSubview:", nameL);

    /* Bundle ID 一行小字居中截断 */
    id_t bidL = initFrame(C("UILabel"), RECT(1, iconS + 32, cellW - 2, 12));
    v1(bidL, "setText:", ns(bid && bid[0] ? bid : "-"));
    v1(bidL, "setFont:", mDD(K("UIFont"), "monospacedSystemFontOfSize:weight:", 8.0, 0.06));
    v1(bidL, "setTextColor:", cSub);
    v1Long(bidL, "setTextAlignment:", 1);
    v1Long(bidL, "setNumberOfLines:", 1);
    v1Long(bidL, "setLineBreakMode:", 4);
    v1(card, "addSubview:", bidL);

    /* 整卡点击挑图绑定;长按取消绑定 */
    if (mode == 0) return;
    id_t btn = mLong(K("UIButton"), "buttonWithType:", 1);
    vR(btn, "setFrame:", RECT(0, 0, cellW, cellH));
    v1(btn, "setBackgroundColor:", m0(K("UIColor"), "clearColor"));
    v1Long(btn, "setTag:", (long)(mode * 100000 + idx));
    if (g_actionTarget && respondsTo(g_actionTarget, "doBind:")) {
        vTarget(btn, "addTarget:action:forControlEvents:", g_actionTarget, S("doBind:"), BTN_EVENT_TOUCH_UP);
    }
    v1(card, "addSubview:", btn);
    { id_t lpCls = K("UILongPressGestureRecognizer");
      if (lpCls && g_actionTarget && respondsTo(g_actionTarget, "doIconRowLong:")) {
          id_t lp = m0(lpCls, "alloc");
          lp = lp ? ((id_t(*)(id_t, SEL_T, id_t, SEL_T))objc_msgSend)(
              lp, S("initWithTarget:action:"), g_actionTarget, S("doIconRowLong:")) : NULL;
          if (lp) {
              mD(lp, "setMinimumPressDuration:", 0.45);
              vBool(lp, "setCancelsTouchesInView:", 1);   /* 长按不误触点按绑定 */
              v1(btn, "addGestureRecognizer:", m0(lp, "autorelease"));
          }
      } }
}

/* 日志只显示一行摘要，长清单不再铺满界面 */
static id_t g_logLabel;

static void logSet(const char *text) {
    if (g_textView) v1(g_textView, "setText:", ns(text ? text : ""));
    if (!g_logLabel) return;
    const char *best = NULL;
    size_t bestLen = 0;
    const char *q = text;
    while (q && *q) {
        const char *e = strchr(q, '\n');
        size_t len = e ? (size_t)(e - q) : strlen(q);
        int solid = 0;
        for (size_t k = 0; k < len; k++) {
            unsigned char c = (unsigned char)q[k];
            if (c > 0x20 && c != '-' && c != '=' && c != '_' && c != '|') { solid = 1; break; }
        }
        if (solid && len > 2) { best = q; bestLen = len; }
        if (!e) break;
        q = e + 1;
    }
    char buf[200];
    if (best) {
        if (bestLen > 150) {
            bestLen = 150;
            while (bestLen > 0 && ((unsigned char)best[bestLen] & 0xC0) == 0x80) bestLen--;
        }
        memcpy(buf, best, bestLen);
        buf[bestLen] = 0;
    } else {
        snprintf(buf, sizeof(buf), "准备就绪");
    }
    v1(g_logLabel, "setText:", ns(buf));
}

/* ---------- App 官方图标：按 Bundle ID 缓存到 exports/appicons/ ---------- */
static char g_fetchBid[1600][160];
static volatile int g_fetchNext;
static char g_fetchArt[1600][512];
static int  g_fetchN;
static volatile int g_fetchRunning;
static char g_fetchFail[512][160];
static long g_fetchFailAt[512];   /* 失败时刻:60秒过期重试,不永久跳过 */
static int  g_fetchFailN;
static int  g_fetchErrNet, g_fetchErrNotFound, g_fetchErrIcon;  /* 失败原因：网络无响应/商店查无此ID/图标下载失败 */
static int  g_repairRetryN, g_repairPrevMiss;
static int  g_fetchDone;                 /* 本批已完成条数（进度用） */
static int  g_fetchTotal;                 /* 本批总条数（进度用） */
static int  g_fetchShowProgress;
static int  g_progTotal;                 /* 本轮进度总条数（跨批次累计） */         /* 1=导入场景显示下载进度弹窗 */

static void iconCachePath(const char *bid, char *out, size_t cap) {
    char safe[160]; int si = 0;
    for (const char *q = bid ? bid : ""; *q && si < 150; q++) {
        char ch = *q;
        int ok = (ch>='A'&&ch<='Z')||(ch>='a'&&ch<='z')||(ch>='0'&&ch<='9')||ch=='.'||ch=='-'||ch=='_';
        safe[si++] = ok ? ch : '_';
    }
    safe[si] = 0;
    if (strstr(safe, "..")) { for (int i = 0; safe[i]; i++) if (safe[i]=='.'&&safe[i+1]=='.') safe[i+1]='_'; }
    snprintf(out, cap, "%s/appicons/%s.png", g_exportsDir, safe[0] ? safe : "unknown");
}
static void iconCacheInit(void) {
    /* 按钮延迟排查:图标路径查询每格都调这里,mkdir只做一次,不再逐格系统调用 */
    static volatile int done = 0;
    if (done) return;
    if (!__sync_bool_compare_and_swap(&done, 0, 1)) return;
    char d[MAX_PATH];
    snprintf(d, sizeof(d), "%s/appicons", g_exportsDir);
    mkdir(d, 0755);
}
static int saveBytes(const char *path, const char *buf, size_t n) {
    char tmp[MAX_PATH + 40];
    snprintf(tmp, sizeof(tmp), "%s.tmp%lu", path, (unsigned long)pthread_self());
    int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return 0;
    size_t off = 0;
    while (off < n) {
        long w = write(fd, buf + off, n - off);
        if (w < 0 && errno == 4) continue;   /* EINTR 重试 */
        if (w <= 0) break;
        off += (size_t)w;
    }
    if (close(fd) != 0) { unlink(tmp); return 0; }
    if (off != n) { unlink(tmp); return 0; }
    if (rename(tmp, path) != 0) { unlink(tmp); return 0; }   /* 原子替换，读者不见半截 */
    return 1;
}

/* 图标下载失败记录(fetch.fail):内存表+落盘文件双份,重启后仍可查;
   成功不删失败记录(历史保留,是否跳过重试只看 60 秒时效与图标文件
   是否已在)。48 路 worker 并发写:自旋锁串行化内存表与文件重写,
   文件经 saveBytes 临时件+rename 原子替换,并发读者不见半截。
   同 bid 只记一条(更新时刻);满 512 淘汰最旧,不再溢出丢新记录。
   外部(14 再次写入/20 清缓存)直接清 g_fetchFailN=0 表示真重试:
   影子计数发现清零即同步删落盘文件,不让旧记录复活挡重试。 */
static volatile int g_fetchFailLock;
static int g_fetchFailLoaded;
static int g_fetchFailShadow;
static void fetchFailLock(void) {
    while (!__sync_bool_compare_and_swap(&g_fetchFailLock, 0, 1)) usleep(200);
}
static void fetchFailUnlock(void) { __sync_lock_release(&g_fetchFailLock); }
static void fetchFailPath(char *out, size_t cap) {
    snprintf(out, cap, "%s/icon-fetch-fail.tsv", g_exportsDir);
}
static void fetchFailPersistLocked(void) {
    char p[MAX_PATH]; fetchFailPath(p, sizeof(p));
    size_t cap = 1024 + (size_t)(g_fetchFailN > 0 ? g_fetchFailN : 0) * 192;
    char *buf = (char *)malloc(cap);
    if (!buf) return;
    size_t w = 0;
    int fn = g_fetchFailN > 512 ? 512 : g_fetchFailN;
    for (int i = 0; i < fn; i++) {
        if (!g_fetchFail[i][0]) continue;
        w += (size_t)snprintf(buf + w, cap - w, "%s\t%ld\n", g_fetchFail[i], g_fetchFailAt[i]);
    }
    saveBytes(p, buf, w);
    free(buf);
}
static void fetchFailUpsertLocked(const char *bid, long at) {
    if (!bid || !bid[0]) return;
    int fn = g_fetchFailN > 512 ? 512 : g_fetchFailN;
    for (int i = 0; i < fn; i++)
        if (strEqNoCase(g_fetchFail[i], bid)) { g_fetchFailAt[i] = at; return; }
    int slot;
    if (fn < 512) { slot = fn; g_fetchFailN = fn + 1; }
    else {   /* 满表淘汰最旧一条,不丢新记录也不溢出计数 */
        slot = 0;
        for (int i = 1; i < 512; i++)
            if (g_fetchFailAt[i] < g_fetchFailAt[slot]) slot = i;
        g_fetchFailN = 512;
    }
    snprintf(g_fetchFail[slot], 160, "%s", bid);
    g_fetchFailAt[slot] = at;
}
static void fetchFailLoadLocked(void) {
    if (g_fetchFailLoaded) return;
    g_fetchFailLoaded = 1;
    char p[MAX_PATH]; fetchFailPath(p, sizeof(p));
    int fd = open(p, 0);
    if (fd < 0) { g_fetchFailShadow = g_fetchFailN; return; }
    static char buf[131072];
    long got = 0, r;
    while (got < (long)sizeof(buf) - 1 &&
           (r = read(fd, buf + got, sizeof(buf) - 1 - (size_t)got)) > 0) got += r;
    close(fd);
    if (got <= 0) { g_fetchFailShadow = g_fetchFailN; return; }
    buf[got] = 0;
    char *q = buf;
    while (*q) {
        char *eol = strchr(q, '\n');
        if (eol) *eol = 0;
        char *tab = strchr(q, '\t');
        if (tab) {
            *tab = 0;
            long at = strtol(tab + 1, NULL, 10);
            if (bidValidLoose(q)) fetchFailUpsertLocked(q, at);
        }
        if (!eol) break;
        q = eol + 1;
    }
    g_fetchFailShadow = g_fetchFailN;
}
static void fetchFailCheckClearLocked(void) {
    if (g_fetchFailLoaded && g_fetchFailN == 0 && g_fetchFailShadow > 0) {
        char p[MAX_PATH]; fetchFailPath(p, sizeof(p));
        unlink(p);                       /* 外部清零=真重试,落盘同步清 */
        g_fetchFailShadow = 0;
    }
}
static void fetchFailRecord(const char *bid) {
    fetchFailLock();
    fetchFailLoadLocked();
    fetchFailCheckClearLocked();
    fetchFailUpsertLocked(bid, (long)time(NULL));
    g_fetchFailShadow = g_fetchFailN;
    fetchFailPersistLocked();
    fetchFailUnlock();
}

/* ===== 系统应用真实图标：①系统图标服务按 Bundle ID 取当前系统图标
   ②取不到用随包打包的真实图标（官方接口 artwork 58 + 公开仓库补 3）
   结果缓存到 appicons/sys-<bid>.png，下次秒显。禁止首字/空白占位：
   未就绪一律转圈+「加载中」，就绪后平滑换入。 ===== */
extern id_t UIImagePNGRepresentation(id_t img);
static int sysIconIndex(const char *bid) {
    if (!bid || !bid[0]) return -1;
    for (int i = 0; i < SYS_APP_N; i++)
        if (strEqNoCase(kSystemApps[i].bid, bid)) return i;
    return -1;
}
static void sysIconCachePath(const char *bid, char *out, size_t cap) {
    char key[200]; snprintf(key, sizeof(key), "sys-%s", bid ? bid : "");
    iconCacheInit(); iconCachePath(key, out, cap);
}
static int sysBundledPath(const char *bid, char *out, size_t cap) {
    id_t b = m0(K("NSBundle"), "mainBundle");
    /* beta1深色适配打通:深色优先 sysicons-dark/<bid>.png 变体,没有
       回退原图不强行反色。当前随包61张无深色变体,后续把同名PNG放
       src/sysicons-dark/ 即接入(build.sh自动打包)。 */
    if (b && ceThemeIsDark()) {
        id_t dp = m3(b, "pathForResource:ofType:inDirectory:", ns(bid), ns("png"), ns("sysicons-dark"));
        const char *dcp = dp ? utf8(dp) : "";
        if (dcp[0] && fileOk(dcp)) { snprintf(out, cap, "%s", dcp); return 1; }
    }
    id_t p = b ? m3(b, "pathForResource:ofType:inDirectory:", ns(bid), ns("png"), ns("sysicons")) : NULL;
    const char *cp = p ? utf8(p) : "";
    if (!cp[0]) return 0;
    snprintf(out, cap, "%s", cp);
    return fileOk(out);
}
/* 主线程可读路径：随包真实图标优先（61/61 全覆盖），缓存兜底。
   真机确证：未安装的系统应用（体育/邀请/古典乐/TestFlight 等）系统图标
   服务返回灰色占位图，旧逻辑缓存优先把占位图存进沙盒后永久灰块、永不
   回退随包图。改随包优先后，旧沙盒里的灰占位缓存被直接绕过自愈。 */
static int sysIconPathForBid(const char *bid, char *out, size_t cap) {
    if (sysIconIndex(bid) < 0) return 0;
    if (sysBundledPath(bid, out, cap)) return 1;
    sysIconCachePath(bid, out, cap);
    return fileOk(out);
}
/* 后台：系统图标服务取图。两条私有通路都试，任一成功即存缓存。
   UIImage +_applicationIconImageForBundleIdentifier:format:scale:
   LSApplicationProxy -iconDataForVariant:（返回 PNG data） */
static int sysFetchFromSystem(const char *bid, const char *dst) {
    double scale = ceScreenScale();
    id_t ui = K("UIImage");
    if (ui && respondsTo(ui, "_applicationIconImageForBundleIdentifier:format:scale:")) {
        static const long fmts[4] = {2, 1, 3, 0};
        id_t best = NULL; double bestW = 0;
        for (int i = 0; i < 4; i++) {
            id_t img = ((id_t(*)(id_t, SEL_T, id_t, long, double))objc_msgSend)(
                ui, S("_applicationIconImageForBundleIdentifier:format:scale:"), ns(bid), fmts[i], scale);
            if (!img || !isKindOf(img, "UIImage")) continue;
            double w = sizeOf(img).w;
            if (w > bestW) { bestW = w; best = img; }
            if (bestW >= 60.0) break;
        }
        if (best && bestW >= 29.0) {
            id_t data = UIImagePNGRepresentation(best);
            if (data && lengthOf(data) > 100) {
                const void *bb = ((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
                if (bb && saveBytes(dst, (const char *)bb, (size_t)lengthOf(data))) return 1;
            }
        }
    }
    id_t proxyCls = K("LSApplicationProxy");
    if (proxyCls && respondsTo(proxyCls, "applicationProxyForIdentifier:")) {
        id_t proxy = m1(proxyCls, "applicationProxyForIdentifier:", ns(bid));
        if (proxy && respondsTo(proxy, "iconDataForVariant:")) {
            static const long vars[3] = {2, 1, 0};
            for (int i = 0; i < 3; i++) {
                id_t data = mLong(proxy, "iconDataForVariant:", vars[i]);
                if (data && isKindOf(data, "NSData") && lengthOf(data) > 100) {
                    const void *bb = ((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
                    if (bb && saveBytes(dst, (const char *)bb, (size_t)lengthOf(data))) return 1;
                }
            }
        }
    }
    return 0;
}
static volatile int g_sysIconRunning, g_sysIconNext, g_sysIconDone, g_sysIconRefs, g_sysIconEverDone253;
static void *sysIconWorker(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    for (;;) {
        int i = __sync_fetch_and_add(&g_sysIconNext, 1);
        if (i >= SYS_APP_N) break;
        const char *bid = kSystemApps[i].bid;
        char cp[MAX_PATH]; sysIconCachePath(bid, cp, sizeof(cp));
        char bp[MAX_PATH]; int haveBundled = sysBundledPath(bid, bp, sizeof(bp));
        if (haveBundled) {
            /* 随包真实图标覆盖落缓存：清掉旧版存入的灰色占位缓存（自愈），
               不再问系统图标服务要未安装应用的占位图。 */
            id_t data = m1(K("NSData"), "dataWithContentsOfFile:", ns(bp));
            if (data && lengthOf(data) > 100) {
                const void *bb = ((const void *(*)(id_t, SEL_T))objc_msgSend)(data, S("bytes"));
                if (bb) saveBytes(cp, (const char *)bb, (size_t)lengthOf(data));
            }
        } else if (!fileOk(cp)) {
            int ok = 0;
            for (int t = 0; t < 2 && !ok; t++) ok = sysFetchFromSystem(bid, cp);  /* 无随包图才问系统，失败重试一次 */
            (void)ok;
        }
        {   /* 后台解码暖缓存（随包路径+缓存路径都暖），主线程只贴图 */
            const char *warm = haveBundled ? bp : cp;
            if (fileOk(warm)) {
                id_t w1 = rowThumb(warm, 56.0); if (w1) v0(w1, "release");
                id_t w2 = rowThumb(warm, 46.0); if (w2) v0(w2, "release");
                id_t w3 = rowThumb(warm, 42.0); if (w3) v0(w3, "release");
            }
            if (haveBundled && fileOk(cp)) {
                id_t w1 = rowThumb(cp, 56.0); if (w1) v0(w1, "release");
            }
        }
        __sync_fetch_and_add(&g_sysIconDone, 1);
        scanMainTick("doCoIcons");
        scanMainTick("doScanIcons");
    }
    if (pool) v0(pool, "drain");
    crumbLog("sysIconWorker 出口 done=%d refs=%d", g_sysIconDone, g_sysIconRefs - 1);
    if (__sync_sub_and_fetch(&g_sysIconRefs, 1) == 0) { g_sysIconRunning = 0; g_sysIconEverDone253 = 1; }
    return NULL;
}
static void kickSysIcons(void) {
    /* build253 日志32轮全量重读61图标:全缓存齐备只跑一次,缺图才重跑 */
    if (g_sysIconEverDone253) {
        int missing = 0;
        for (int i = 0; i < SYS_APP_N; i++) { char cp[MAX_PATH]; sysIconCachePath(kSystemApps[i].bid, cp, sizeof(cp)); if (!fileOk(cp)) { missing = 1; break; } }
        if (!missing) return;
    }
    if (!__sync_bool_compare_and_swap(&g_sysIconRunning, 0, 1)) return;
    g_sysIconNext = 0; g_sysIconDone = 0;
    int workers = 4; g_sysIconRefs = workers;
    crumbLog("kickSysIcons 入口 workers=%d", workers);
    for (int w = 0; w < workers; w++) {
        unsigned long th = 0;
        if (pthread_create(&th, NULL, sysIconWorker, NULL) == 0) pthread_detach(th);
        else if (__sync_sub_and_fetch(&g_sysIconRefs, 1) == 0) { g_sysIconRunning = 0; return; }
    }
}
/* 图标缺失三控件合并:旧版每格缺失图标=底盒UIView+转圈+小字Label三控件,
   200格网格就是600个视图参与布局/合成。合并为一个控件:底盒一个UIView,
   转圈改CAShapeLayer弧线子图层(合成器旋转,零每帧CPU),「加载中」改
   CATextLayer子图层;视觉与旧版一致(半透浅蓝底+蓝弧+灰小字),贴图整盒移除。
   全 App 图标未就绪统一走这里，不空白、不首字。 */
#define ICON_LOADING_TAG 777001L
static void addIconLoading(id_t iv, double s) {
    if (!iv || s <= 0) return;
    if (mLong(iv, "viewWithTag:", ICON_LOADING_TAG)) return;
    id_t box = initFrame(C("UIView"), RECT(0, 0, s, s));
    v1Long(box, "setTag:", ICON_LOADING_TAG);
    /* 加载占位不挂UIGlassEffect(每格玻璃采样层堵合成),普通半透浅蓝底+圆角 */
    v1(box, "setBackgroundColor:", tinted(ceTint(), 0.55));
    roundView(box, s * CE_ICON_RADIUS_RATIO); vBool(box, "setClipsToBounds:", 1);
    vBool(box, "setUserInteractionEnabled:", 0);
    id_t host = m0(box, "layer");
    double spS = s >= 52 ? 22 : 18;
    /* 转圈:弧线子图层绕自身中心匀速旋转(同头像环扫动写法,线性不缓动) */
    id_t arcCls = K("CAShapeLayer");
    id_t arc = arcCls ? m0(m0(arcCls, "alloc"), "init") : NULL;
    if (host && arc) {
        vR(arc, "setFrame:", RECT((s - spS) / 2.0, s / 2.0 - spS + 2, spS, spS));
        double lw = 2.2;
        id_t path = mRectD(K("UIBezierPath"), "bezierPathWithRoundedRect:cornerRadius:",
                           RECT(lw / 2.0, lw / 2.0, spS - lw, spS - lw), (spS - lw) / 2.0);
        if (path) v1(arc, "setPath:", m0(path, "CGPath"));
        id_t clear = m0(K("UIColor"), "clearColor");
        if (clear) v1(arc, "setFillColor:", m0(clear, "CGColor"));
        v1(arc, "setStrokeColor:", m0(ceAccent(), "CGColor"));
        mD(arc, "setLineWidth:", lw);
        v1(arc, "setLineCap:", ns("round"));
        mD(arc, "setStrokeStart:", 0.0);
        mD(arc, "setStrokeEnd:", 0.72);
        v1(host, "addSublayer:", arc);
        v0(arc, "release");   /* addSublayer 已持有 */
        id_t spin = basicAnim("transform.rotation.z", numd(0.0),
                              numd(6.283185307179586), 0.9, 0, 0, 1.0e30);
        if (spin) {
            id_t tfCls = K("CAMediaTimingFunction");
            id_t lin = tfCls ? m1(tfCls, "functionWithName:", ns("linear")) : NULL;
            if (lin) v1(spin, "setTimingFunction:", lin);
            m2(arc, "addAnimation:forKey:", spin, ns("icon.loading.spin"));
        }
    } else if (arc) v0(arc, "release");
    /* 小字:CATextLayer子图层,不再单独UILabel控件;contentsScale对齐屏幕防糊 */
    id_t txCls = K("CATextLayer");
    id_t tx = txCls ? m0(m0(txCls, "alloc"), "init") : NULL;
    if (host && tx) {
        double fs = s >= 52 ? 10.0 : 9.0;
        vR(tx, "setFrame:", RECT(0, s / 2.0 + 4, s, 14));
        v1(tx, "setString:", ns("加载中"));
        v1(tx, "setFont:", mDD(K("UIFont"), "systemFontOfSize:weight:", fs, 0.18));
        mD(tx, "setFontSize:", fs);
        v1(tx, "setForegroundColor:", m0(ceMuted(), "CGColor"));
        v1(tx, "setAlignmentMode:", ns("center"));
        double sc = ceScreenScale();
        mD(tx, "setContentsScale:", sc);
        v1(host, "addSublayer:", tx);
        v0(tx, "release");   /* addSublayer 已持有 */
    } else if (tx) v0(tx, "release");
    v1(iv, "addSubview:", box);
}
static void iconSetImage(id_t iv, id_t img) {
    if (!iv || !img || !respondsTo(iv, "setImage:")) return;
    if (respondsTo(iv, "image") && m0(iv, "image") == img) return; /* 已贴同图不重贴,回填不占主线程 */
    v1(iv, "setImage:", img);
    id_t box = mLong(iv, "viewWithTag:", ICON_LOADING_TAG);
    if (box) v0(box, "removeFromSuperview");
}
static id_t newLabel(id_t parent, double x, double y, double w, double h,
                     const char *text, double fs, double weight, id_t color);
#define ICON_FAILED_TAG 777002L
/* 图标失败终态(2026-12-25真机):直连重试有限次仍失败显示首字占位,
   不许无限「加载中」转圈。系统应用随包图不走这里。 */
static void addIconFailed(id_t iv, double s, const char *name) {
    if (!iv || s <= 0) return;
    if (mLong(iv, "viewWithTag:", ICON_FAILED_TAG)) return;
    id_t old = mLong(iv, "viewWithTag:", ICON_LOADING_TAG);
    if (old) v0(old, "removeFromSuperview");
    char fc[8] = "?";
    if (name && name[0]) {   /* 首字:UTF-8首字符整字截取 */
        unsigned char c = (unsigned char)name[0];
        int n = c < 0x80 ? 1 : (c & 0xE0) == 0xC0 ? 2 : (c & 0xF0) == 0xE0 ? 3 : 4;
        if ((int)strlen(name) < n) n = (int)strlen(name);
        memcpy(fc, name, (size_t)n); fc[n] = 0;
    }
    id_t box = initFrame(C("UIView"), RECT(0, 0, s, s));
    v1Long(box, "setTag:", ICON_FAILED_TAG);
    v1(box, "setBackgroundColor:", tinted(ceTint(), 0.55));
    roundView(box, s * CE_ICON_RADIUS_RATIO); vBool(box, "setClipsToBounds:", 1);
    vBool(box, "setUserInteractionEnabled:", 0);
    id_t lb = newLabel(box, 0, (s - s * 0.5) / 2.0, s, s * 0.5, fc, s * 0.42, 0.30, ceAccent());
    if (lb) v1Long(lb, "setTextAlignment:", 1);
    v1(iv, "addSubview:", box);
}
static id_t jsonFromData(id_t data) {
    if (!data) return NULL;
    id_t root = ((id_t(*)(id_t, SEL_T, id_t, unsigned long, void *))objc_msgSend)(
        K("NSJSONSerialization"), S("JSONObjectWithData:options:error:"), data, 0UL, NULL);
    if (!root || !isKindOf(root, "NSDictionary")) return NULL;
    return root;
}
/* 把 iTunes 给的 100x100 换成 200x200，存盘；成功返回 1 */
static int saveIconFromArt(const char *bid, const char *art) {
    if (!bid || !bid[0] || !art || !art[0]) return 0;
    {   /* 已缓存就跳过：并行查询时同一 ID 多区/多名重复下载与写盘冲突一并避免 */
        char cp[MAX_PATH]; iconCacheInit(); iconCachePath(bid, cp, sizeof(cp));
        if (fileOk(cp)) return 1;
    }
    char url[700];
    snprintf(url, sizeof(url), "%s", art);
    char *p100 = strstr(url, "100x100bb");
    if (p100) memcpy(p100, "200x200bb", 9);        /* 同长度替换，不挪动尾部 */
    id_t img = httpGetSync(url);
    if (!img || lengthOf(img) < 100) {
        if (img) v0(img, "release");
        img = httpGetSync(art);
    }
    if (!img || lengthOf(img) < 100) { if (img) v0(img, "release"); return 0; }
    const void *bytes = ((const void *(*)(id_t, SEL_T))objc_msgSend)(img, S("bytes"));
    unsigned long len = lengthOf(img);
    if (!bytes || len < 100 || len > 1200000UL) { v0(img, "release"); return 0; }
    { const unsigned char *b = (const unsigned char *)bytes;
      int isPng = b[0]==0x89 && b[1]=='P' && b[2]=='N' && b[3]=='G';
      int isJpg = b[0]==0xFF && b[1]==0xD8;
      if (!isPng && !isJpg) { v0(img, "release"); return 0; } }   /* 坏响应不缓存成.png */
    iconCacheInit();
    char p[MAX_PATH];
    iconCachePath(bid, p, sizeof(p));
    int saved = saveBytes(p, (const char *)bytes, (size_t)len);
    v0(img, "release");   /* retained 数据用完释放,批量下载不堆内存 */
    if (saved) { id_t w = rowThumb(p, 42.0); if (w) v0(w, "release"); }
    return saved;
}
static int fetchIconForBid(const char *bid) {
    char p[MAX_PATH];
    iconCachePath(bid, p, sizeof(p));
    if (fileOk(p)) return 1;
    char url[600];
    snprintf(url, sizeof(url), "https://itunes.apple.com/lookup?bundleId=%s&country=cn", bid);
    id_t data = httpGetSync(url);
    id_t root = jsonFromData(data);
    if (!root) { if (data) v0(data, "release"); __sync_fetch_and_add(&g_fetchErrNet, 1); return 0; }
    id_t arr = m1(root, "objectForKey:", ns("results"));
    if (!arr || !isKindOf(arr, "NSArray") || countOf(arr) == 0) {
        v0(data, "release"); __sync_fetch_and_add(&g_fetchErrNotFound, 1); return 0; }
    id_t it = atIndex(arr, 0);
    if (!it || !isKindOf(it, "NSDictionary")) {
        v0(data, "release"); __sync_fetch_and_add(&g_fetchErrNotFound, 1); return 0; }
    char artBuf[700];
    snprintf(artBuf, sizeof(artBuf), "%s", utf8(m1(it, "objectForKey:", ns("artworkUrl100"))));
    if (!artBuf[0]) snprintf(artBuf, sizeof(artBuf), "%s", utf8(m1(it, "objectForKey:", ns("artworkUrl60"))));
    v0(data, "release");
    int okArt = saveIconFromArt(bid, artBuf);
    if (!okArt) __sync_fetch_and_add(&g_fetchErrIcon, 1);                    /* 查到了但图标下载失败 */
    return okArt;
}
static void homeIconTick(void);
static void mTSel(id_t o, const char *sel, SEL_T act, id_t arg, int wait) {
    ((void(*)(id_t, SEL_T, SEL_T, id_t, int))objc_msgSend)(o, S(sel), act, arg, wait);
}
void *fetchWorker(void *arg) {
    (void)arg;
    for (;;) {
        int i = __sync_fetch_and_add(&g_fetchNext, 1);
        if (i >= g_fetchN || i >= 1600) break;
        id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        int ok;
        if (g_fetchArt[i][0]) {
            ok = saveIconFromArt(g_fetchBid[i], g_fetchArt[i]);
            if (!ok) __sync_fetch_and_add(&g_fetchErrIcon, 1);
        } else ok = fetchIconForBid(g_fetchBid[i]);   /* 批量没查到的单查兜底 */
        if (!ok) {
            fetchFailRecord(g_fetchBid[i]);   /* fetch.fail 加锁去重+原子落盘 */
        } else {
            /* 成功不删失败记录:历史保留可查,跳过重试只看时效/文件已在 */
            /* heat.dedup:saveIconFromArt/fetchIconForBid 成功路径已暖42档,
               不再重复 rowThumb 查缓存;只派发回填 */
            homeIconTick();   /* 合并派发原地回填,不等整批、不整表重建 */
        }
        int doneNow = __sync_fetch_and_add(&g_fetchDone, 1) + 1;
        if (g_fetchShowProgress && g_actionTarget &&
            (doneNow == g_fetchN || (doneNow % 8) == 0) &&
            respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
            mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:", S("doFetchProgressTick"), NULL, 0);
        if (pool) v0(pool, "drain");
    }
    return NULL;
}
static void batchLookupArt(void) {
    for (int i = 0; i < g_fetchN; i++) g_fetchArt[i][0] = 0;
    for (int base = 0; base < g_fetchN; base += 200) {
        id_t batchPool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
        int end = base + 200; if (end > g_fetchN) end = g_fetchN;
        static char url[40000];
        int w = snprintf(url, sizeof(url), "https://itunes.apple.com/lookup?bundleId=");
        for (int i = base; i < end; i++)
            w += snprintf(url + w, sizeof(url) - (size_t)w, "%s%s", i > base ? "," : "", g_fetchBid[i]);
        snprintf(url + w, sizeof(url) - (size_t)w, "&country=cn");
        id_t data = httpGetSync(url);
        id_t root = jsonFromData(data);
        if (!root) { if (data) v0(data, "release"); if (batchPool) v0(batchPool, "drain"); continue; }
        id_t arr = m1(root, "objectForKey:", ns("results"));
        if (!arr || !isKindOf(arr, "NSArray")) {
            v0(data, "release"); if (batchPool) v0(batchPool, "drain"); continue; }
        for (long k = 0; k < countOf(arr); k++) {
            id_t it = atIndex(arr, k);
            if (!it || !isKindOf(it, "NSDictionary")) continue;
            const char *bid = utf8(m1(it, "objectForKey:", ns("bundleId")));
            const char *art = utf8(m1(it, "objectForKey:", ns("artworkUrl100")));
            if (!art[0]) art = utf8(m1(it, "objectForKey:", ns("artworkUrl60")));
            if (!bid[0] || !art[0]) continue;
            for (int i = base; i < end; i++)
                if (strEqNoCase(g_fetchBid[i], bid)) { snprintf(g_fetchArt[i], 512, "%s", art); break; }
        }
        v0(data, "release");
        if (batchPool) v0(batchPool, "drain");   /* 每批 JSON 对象及时释放 */
    }
}
static void *iconFetchMain(void *arg) {
    (void)arg;
    id_t pool = m0(m0(K("NSAutoreleasePool"), "alloc"), "init");
    iconCacheInit();
    g_fetchErrNet = g_fetchErrNotFound = g_fetchErrIcon = 0;
    g_fetchTotal = g_fetchN;
    g_fetchDone = 0;
    if (g_fetchShowProgress && g_actionTarget &&
        respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:", S("doFetchProgressOpen"), NULL, 0);
    batchLookupArt();   /* 先 200 个一批批量查图标地址，再 48 路并行下载小图 */
    g_fetchNext = 0;
    {
        extern int pthread_create(unsigned long *, const void *, void *(*)(void *), void *);
        /* worker 在下方 fetchWorker 定义处实现，这里只声明入口 */
    }
    {
        unsigned long ths[47];
        for (int w = 0; w < 47; w++) {
            ths[w] = 0;
            extern void *fetchWorker(void *);
            if (pthread_create(&ths[w], NULL, fetchWorker, NULL) == 0) pthread_detach(ths[w]);
            else ths[w] = 0;
        }
        fetchWorker(NULL);   /* 本线程也参与，共 48 路 */
        while (__sync_fetch_and_add(&g_fetchDone, 0) < g_fetchN) usleep(50000);
    }
    g_fetchRunning = 0;
    if (g_fetchShowProgress && g_actionTarget &&
        respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:", S("doFetchProgressDone"), NULL, 0);
    if (g_actionTarget && respondsTo(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:"))
        mTSel(g_actionTarget, "performSelectorOnMainThread:withObject:waitUntilDone:", S("doHomeReload"), NULL, 0);
    if (pool) v0(pool, "drain");
    return NULL;
}
static int alreadyFailed(const char *bid) {
    if (!bid || !bid[0]) return 0;
    fetchFailLock();
    fetchFailLoadLocked();
    fetchFailCheckClearLocked();
    long now = (long)time(NULL);
    int fn = g_fetchFailN > 512 ? 512 : g_fetchFailN;
    int hit = 0;
    for (int i = 0; i < fn; i++) {
        if (!strEqNoCase(g_fetchFail[i], bid)) continue;
        /* 60秒后可重试:过期记录保留可查,只不再挡重试,不删除 */
        if (!(g_fetchFailAt[i] > 0 && now - g_fetchFailAt[i] >= 60)) hit = 1;
        break;
    }
    fetchFailUnlock();
    return hit;
}
/* 入队统一口径(fetch.dedup):三来源(已入库/未确认/manifest)同 bid
   只入队一次——旧版已入库循环不去重,同 ID 多区服重复下载。
   已在队列/图标已缓存/60 秒内失败过都不重复入队。 */
static void fetchQueueAdd(const char *bid) {
    if (!bid || !bid[0] || g_fetchN >= 1600) return;
    for (int k = 0; k < g_fetchN; k++)
        if (strEqNoCase(g_fetchBid[k], bid)) return;
    char p[MAX_PATH];
    iconCachePath(bid, p, sizeof(p));
    if (fileOk(p)) return;
    if (alreadyFailed(bid)) return;
    snprintf(g_fetchBid[g_fetchN++], 160, "%s", bid);
}
/* 把缺图的条目打包进一次后台任务（每批最多 24 条）：已入库 + 未确认候选 + 图标包 manifest 都补 */
static int fetchQueueRemaining(void) {
    /* 按 Bundle ID 去重计数：数据库与包清单是同一批 ID，重复算会把 500 显示成 996 */
    static char seen[1600][160];
    int n = 0; char p[MAX_PATH];
    const char *lists[3]; int counts[3];
    for (int src = 0; src < 3; src++) {
        int cnt = src == 0 ? g_dbN : (src == 1 ? g_pendN : g_mfN);
        for (int i = 0; i < cnt; i++) {
            const char *bid = src == 0 ? g_dbBid[i] : (src == 1 ? g_pendBid[i] : g_mfBid[i]);
            if (!bid[0]) continue;
            int dup = 0;
            for (int k = 0; k < n; k++) if (strEqNoCase(seen[k], bid)) { dup = 1; break; }
            if (dup) continue;
            iconCachePath(bid, p, sizeof(p));
            if (fileOk(p) || alreadyFailed(bid)) continue;
            if (n < 1600) snprintf(seen[n], 160, "%s", bid);
            n++;
        }
    }
    (void)lists; (void)counts;
    return n;
}
static void kickIconFetch(void) {
    static double lastKick = 0;
    double nowK = CACurrentMediaTime();
    if (!g_fetchShowProgress && nowK - lastKick < 1.5) return;   /* 重建连发不反复全扫,进度续批不挡 */
    lastKick = nowK;
    if (!__sync_bool_compare_and_swap(&g_fetchRunning, 0, 1)) return;
    g_fetchN = 0;
    for (int i = 0; i < g_dbN && g_fetchN < 1600; i++) fetchQueueAdd(g_dbBid[i]);
    for (int i = 0; i < g_pendN && g_fetchN < 1600; i++) fetchQueueAdd(g_pendBid[i]);
    for (int i = 0; i < g_mfN && g_fetchN < 1600; i++) fetchQueueAdd(g_mfBid[i]);
    if (g_fetchN == 0) { g_fetchRunning = 0; return; }
    unsigned long th = 0;
    if (pthread_create(&th, NULL, iconFetchMain, NULL) == 0) pthread_detach(th);
    else g_fetchRunning = 0;
}
