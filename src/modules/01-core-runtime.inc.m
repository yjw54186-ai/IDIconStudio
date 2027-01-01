//  ContainerExporter (iOS, arm64) — 单文件 Objective-C 实现
//  Linux 上用 clang-18 + 极简 sysroot 交叉编译，不依赖 iOS SDK 头文件：
//  UIKit / Foundation 全部经 objc_msgSend 直接派发，链接期 -undefined dynamic_lookup。
//
//  能力（降级模式，只访问本应用沙盒，无需任何越权）：
//   1. 递归列出本应用容器文件（中文 / emoji 文件名、大小、修改时间）
//   2. 一键打包 ZIP（STORE，自实现，无第三方库）
//   3. 系统分享面板 + 写入 Documents（「文件」App 可见）
//   4. 内置局域网 HTTP 下载服务（电脑浏览器 ip:8899 下载）

typedef __SIZE_TYPE__ size_t;
extern void *dlopen(const char *path, int mode); /* ai.db118 音频会话 helper 用 */
double sqrt(double);
int strcasecmp(const char *, const char *);
int strncasecmp(const char *, const char *, unsigned long);
char *strcasestr(const char *, const char *); char *strcat(char *, const char *); double strtod(const char *, char **); int fsync(int); void arc4random_buf(void *, unsigned long); double cos(double); double sin(double); double exp(double); double fmod(double, double); double atan2(double, double);
typedef unsigned long long u64;
typedef long long i64;
typedef __builtin_va_list va_list_t;

#define NULL ((void *)0)
#define O_WRONLY 0x0001
#define O_CREAT 0x0200
#define O_TRUNC 0x0400
#define O_APPEND 0x0008
#define O_EXCL 0x0800
#define AF_INET 2
#define SOCK_STREAM 1
#define SOCK_DGRAM 2
#define MAX_ENTRIES 3000
static void dbContainerPause(int on);
#define MAX_PATH 512
#define BTN_EVENT_TOUCH_UP 64UL
/* ===== 2.5 设计令牌单一来源(全App唯一口径,勿散写魔法数) =====
   页边距20 / 内容卡实色圆角28 / 弹窗圆角32 / 按钮胶囊圆角22
   行卡圆角22 / 小控件圆角14 / 铬件真UIGlassEffect无手动白边
   字阶:页标题32 / hero数字32 / 卡标题16.5 / 正文13.5-15 / 副题12.5-13 / 角注11
   动画量级看齐不强制统一:打开0.38/关闭0.30/切页0.28/按压0.16 */
#define CE_PAGE_MARGIN   12.0   /* beta1全页对齐dock:x=12宽416 */
#define CE_CARD_PAD      16.0
#define CE_MODAL_PAD     20.0
#define CE_CARD_RADIUS   16.0   /* 2.7定版酷安风:内容白分组卡圆角16 */
#define CE_MODAL_RADIUS  20.0   /* 2.7定版:弹窗/展开面板圆角20 */
#define CE_BTN_RADIUS    16.0   /* 2.7定版:按钮圆角16(胶囊钮走高/2) */
/* 按钮统一令牌(2026-12-26 01:44用户定):所有界面❌同尺寸适当调小36,
   ✅与❌一样大;快捷工具展开内按钮高同36与❌协调;风格液态颜色全走
   btnGhost/btnPrimary同一玻璃配置(主按钮深蓝#377AF6例外保留) */
#define CE_CLOSE_BTN     36.0
#define CE_BTN_H         36.0
#define CE_BTN_FS        13.5
/* 全工具展开界面统一(2026-12-26 03:06用户定):卡x12宽W-24高ctlBodyH圆角32底边/顶边ctlConnectedCard定,标题/关闭同位同字号,动画presentModal同长 */
#define CE_TOOL_TITLE_X  20.0
#define CE_TOOL_TITLE_Y  14.0
#define CE_TOOL_TITLE_FS 17.5
#define CE_ROW_RADIUS    14.0   /* 2.7定版:行卡圆角14 */
#define CE_SMALL_RADIUS  14.0
#define CE_ICON_RADIUS_RATIO 0.24   /* 图标圆角协调:所有图标位统一边长*0.24连续圆角 */
#define CE_CARD_SHADOW   0.06
#define CE_MODAL_SHADOW  0.0   /* 3.6 删弹窗黑底阴影/底板层 */
#define CE_BTN_SHADOW    0.16
#define CE_ROW_SHADOW    0.05
/* DawnUI 动效令牌(与网页 --dawn-spring/--dawn-exit 同语言):
   展开=弹簧 cubic-bezier(.34,1.56,.64,1)(ceEaseCurve(1)/
   CASpring/UIView spring damping 0.68 同档过冲),关闭统一
   exit cubic-bezier(.5,0,.8,.4)(ceEaseCurve(0))加速离场。
   打开0.38/关闭0.30;Reduce Motion 无限动画停、空间动画只淡。 */
#define CE_DAWN_DAMPING  0.68
#define CE_ANIM_OPEN     0.38
#define CE_ANIM_CLOSE    0.30
#define CE_ANIM_PAGE     0.28   /* 切页/dock选中滑动档 */
#define CE_ANIM_PRESS    0.16   /* 按钮按压/小状态档 */
/* ai.db101 工具栏动画参数单一来源:面板/快捷栏开=OPEN+easeOut,
   关/吸入=CLOSE+easeIn,选中果冻0.36/0.24,抖动0.13往返;
   其他展示组件照此参数,不散写0.26/0.30/0.34 */
#define CE_TOOL_OPEN     CE_ANIM_OPEN
#define CE_TOOL_CLOSE    CE_ANIM_CLOSE
#define CE_TOOL_PRESS    CE_ANIM_PRESS
/* ai.db102 除dock外全部控件照工具栏参数:容器玻璃regular+白雾0.10
   (ctlGlassCard/applyGlassUnified同款),按钮系统glassButtonConfiguration
   无底色,开CE_TOOL_OPEN+easeOut/关CE_TOOL_CLOSE+easeIn/按压CE_TOOL_PRESS,
   选中果冻0.36/0.24同工具栏格;排版功能不动,聊天/通用衔接模糊圆角不动 */
#define CE_TOOL_GLASS_OVERLAY 0.10
#define CE_TOOL_SELECT_ON  0.36
#define CE_TOOL_SELECT_OFF 0.24
#define CE_TOOL_PAGE       CE_ANIM_PAGE
/* 五页身份色(2.5单一来源,只染小面积:图标底/大数字/标题竖条,铬件单色) */
#define CE_ID_BLUE_R 0.216
#define CE_ID_BLUE_G 0.478
#define CE_ID_BLUE_B 0.965   /* 查ID=主蓝 */
#define CE_ID_PURPLE_R 0.48
#define CE_ID_PURPLE_G 0.42
#define CE_ID_PURPLE_B 0.85  /* 图标包紫 */
#define CE_ID_ORANGE_R 0.85
#define CE_ID_ORANGE_G 0.52
#define CE_ID_ORANGE_B 0.28  /* 维护橙(失效转红) */
#define CE_ID_GREEN_R 0.25
#define CE_ID_GREEN_G 0.55
#define CE_ID_GREEN_B 0.45   /* 我的灰绿;Muse页自有色不另染 */
/* P4 令牌配置中心(单一出处):玻璃/dock 令牌原散在 10/18 模块,收口至此。
   玻璃口径:静态 regular(style0)/交互 clear(style1),跟随问问Claude常规白玻璃,
   dock 同款参数不变;手动白边禁止,选中蓝/红框仅作状态指示。 */
#define CE_GLASS_TAG     987001L
#define CE_GLASS_ROW_MAX 640
#define CE_GLASS_STYLE_REGULAR 0
#define CE_GLASS_STYLE_CLEAR   1
#define CE_DOCK_RADIUS_IOS27   56.0
/* 全局主按钮/选中态底色唯一令牌(2026-12-25 用户定):以「图标包·自动匹配
   与导出」深蓝实心+白字为准 #377AF6,主按钮/选中胶囊/分段选中全走此色,
   不许各处写死不同蓝;次按钮白玻璃蓝字、危险红字不变。 */
#define CE_PRIMARY_R     0.216
#define CE_PRIMARY_G     0.478
#define CE_PRIMARY_B     0.965
/* 制作页整页排版令牌(2026-12-25 与我的库网格同步重设计):
   边距16/胶囊34高/底栏按钮40高,标题-区服-页签-分段-网格-底栏同一节奏 */
#define CE_MAKE_MARGIN   16.0
#define CE_MAKE_HEAD_H   50.0   /* beta1真机反馈:头高50,分段/区服触控44 */
static int ceDoodle369(void); /* build369 涂鸦主题判定(01b实现) */
#define CE_DOCK_MARGIN   (ceDoodle369() ? 16.0 : 12.0) /* build369 Dock小比例边距16 */   /* beta1真机反馈:dock适当放大,查询页全宽对齐dock */
#define CE_DOCK_H        (ceDoodle369() ? 88.0 : 66.0) /* build369 Dock高88小比例 */   /* build272 整体瘦:dock高74->66,底边位置不变 */
#define CE_MAKE_FOOT_LIB_H 108.0   /* 2.6我的库底栏重排:筛选+五钮两行呼吸排版,不挤一坨 */
#define CE_MAKE_FOOT_H   64.0   /* 2.5.beta1:查询底部动作独立容器高,按钮44居中,与dock分层 */

extern void *calloc(size_t n, size_t size);
extern int memcmp(const void *a, const void *b, unsigned long n);
extern void *memchr(const void *s, int c, size_t n);
extern void *malloc(size_t n);
extern void *realloc(void *p, size_t n);
extern void free(void *p);
extern void *memcpy(void *dst, const void *src, size_t n);
extern void *memset(void *dst, int c, size_t n);
extern void *memmove(void *dst, const void *src, size_t n);
extern size_t strlen(const char *s);
extern int strcmp(const char *a, const char *b);
extern int strncmp(const char *a, const char *b, size_t n);
extern char *strchr(const char *s, int c);
extern char *strtok(char *s, const char *delim);
extern char *strstr(const char *haystack, const char *needle);
extern char *strrchr(const char *s, int c);
extern int snprintf(char *buf, size_t cap, const char *fmt, ...);
extern long strtol(const char *, char **, int);
extern char *strcpy(char *, const char *);
extern int vsnprintf(char *buf, size_t cap, const char *fmt, va_list_t ap);
extern int open(const char *path, int flags, ...);
extern long read(int fd, void *buf, size_t n);
extern long write(int fd, const void *buf, size_t n);
extern int close(int fd);
extern int mkdir(const char *path, unsigned mode);
extern int unlink(const char *path);
#ifndef F_OK
#define F_OK 0
#endif
extern int access(const char *path, int mode);
extern unsigned sleep(unsigned seconds);
extern int socket(int domain, int type, int protocol);
extern int bind(int fd, const void *addr, unsigned len);
extern int listen(int fd, int backlog);
extern int accept(int fd, void *addr, unsigned *len);
extern int connect(int fd, const void *addr, unsigned len);
extern int getsockname(int fd, void *addr, unsigned *len);
extern int setsockopt(int fd, int level, int name, const void *value, unsigned len);
extern long send(int fd, const void *buf, size_t len, int flags);
extern long recv(int fd, void *buf, size_t len, int flags);
extern int pthread_create(unsigned long *thread, const void *attr, void *(*start)(void *), void *arg);
/* Darwin pthread_once_t 是 16 字节结构体 { long __sig; char __opaque[8]; }，
   绝不能手写成 long（8 字节）：pthread_once 会写满 16 字节，越界踩坏相邻全局
   （上一版 _fastSession.once 后紧跟 _g_fastSession，首次预热即把 session 指针
   写成垃圾，进制作页点 dock 直接闪退的根因）。 */
typedef struct { long __sig; char __opaque[8]; } pthread_once_t;
#define PTHREAD_ONCE_INIT {0x30B1BCBA,{0}}
extern int pthread_once(pthread_once_t *once, void (*init)(void));
extern unsigned long pthread_self(void);
extern int rename(const char *oldp, const char *newp);
typedef struct __sFILE FILE;
extern FILE *fopen(const char *, const char *);
extern size_t fwrite(const void *, size_t, size_t, FILE *);
extern size_t fread(void *, size_t, size_t, FILE *);
extern size_t fread(void *, size_t, size_t, FILE *);
extern int fclose(FILE *);
extern int fflush(FILE *);
extern int fputs(const char *, FILE *);
extern int fseek(FILE *, long, int);
extern long ftell(FILE *);
extern int *__error(void);          /* Darwin errno 地址 */
#define errno (*__error())
extern char *strerror(int);
extern int atoi(const char *);
extern long long atoll(const char *);
extern char *fgets(char *, int, FILE *);
extern int fprintf(FILE *, const char *, ...);
extern long atol(const char *);
extern size_t strcspn(const char *, const char *);
typedef long time_t;
extern time_t time(time_t *);
extern int rand(void);
struct tm;
extern struct tm *localtime(const time_t *);
extern size_t strftime(char *, size_t, const char *, const struct tm *);
extern int pthread_detach(unsigned long thread);
extern void (*signal(int sig, void (*func)(int)))(int);
extern int raise(int sig);
extern double CACurrentMediaTime(void);   /* QuartzCore，做动画起点用 */
extern double sin(double x);
extern double fabs(double x);
extern signed char UIAccessibilityIsReduceTransparencyEnabled(void);
extern signed char UIAccessibilityIsReduceMotionEnabled(void);
extern void *objc_getProtocol(const char *name);
extern void *_Block_copy(const void *block);
extern void _Block_release(const void *block);
extern signed char class_addProtocol(void *cls, void *protocol);
extern void objc_setAssociatedObject(void *object, const void *key, void *value, unsigned long policy);
extern void *objc_getAssociatedObject(void *object, const void *key);
extern double CGColorGetAlpha(void *color);
extern const double *CGColorGetComponents(void *color);
extern unsigned long CGColorGetNumberOfComponents(void *color);
extern void NSSetUncaughtExceptionHandler(void (*handler)(void *));

typedef struct objc_object *id_t;
typedef struct objc_selector *SEL_T;
typedef struct { double x, y; } CGPoint_t;
typedef struct { double w, h; } CGSize_t;
typedef struct { CGPoint_t origin; CGSize_t size; } CGRect_t;
typedef struct { double top, left, bottom, right; } UIEdgeInsets_t;
typedef struct { double a, b, c, d, tx, ty; } CGAffine_t;

#define RECT(xx, yy, ww, hh) ((CGRect_t){(CGPoint_t){(xx), (yy)}, (CGSize_t){(ww), (hh)}})

extern id_t objc_getClass(const char *name);
extern SEL_T sel_registerName(const char *name);
extern id_t objc_msgSend(id_t self, SEL_T op); /* build214 非variadic声明,裸多参调用编译报错防重演 */
/* P4:位图上下文走 CGBitmapContext+UIGraphicsPushContext(ceBitmapBegin/End),
   不再用已废弃的 UIGraphicsBeginImageContextWithOptions 全局上下文栈。 */
extern void *CGBitmapContextCreate(void *data, unsigned long w, unsigned long h,
    unsigned long bpc, unsigned long bpr, void *space, unsigned info);
extern void *CGColorSpaceCreateDeviceRGB(void);
extern void CGColorSpaceRelease(void *space);
extern void CGContextRelease(void *ctx);
extern void *CGBitmapContextCreateImage(void *ctx);
extern void CGImageRelease(void *img);
extern void CGContextTranslateCTM(void *ctx, double tx, double ty);
extern void CGContextScaleCTM(void *ctx, double sx, double sy);
extern void UIGraphicsPushContext(void *ctx);
extern void UIGraphicsPopContext(void);
extern void *dispatch_semaphore_create(long value);
extern long dispatch_semaphore_wait(void *sem, unsigned long long timeout);
extern long dispatch_semaphore_signal(void *sem);
extern void dispatch_release(void *object);
extern int pthread_main_np(void);
extern unsigned long long dispatch_time(unsigned long long when, long long delta);
extern void *objc_allocateClassPair(void *superclass, const char *name, unsigned long extra);
extern void objc_registerClassPair(void *cls);
extern signed char class_addMethod(void *cls, SEL_T sel, void *imp, const char *types);
extern void *class_replaceMethod(void *cls, SEL_T sel, void *imp, const char *types);
extern void *class_getInstanceMethod(void *cls, SEL_T sel);
extern void *class_getSuperclass(void *cls); /* build314 内容视图类链全覆盖 */
extern void *method_getImplementation(void *method);
extern void *object_getClass(id_t obj);
extern const char *class_getName(void *cls);
extern int UIApplicationMain(int argc, char *argv[], void *principal, void *delegate);
extern long lseek(int fd, long off, int whence);
extern int usleep(unsigned int usec);
#define SEEK_END 2
#define SEEK_SET 0
#define SEEK_CUR 1
#define SIGPIPE 13
#define SIG_IGN ((void *)1)

static inline SEL_T S(const char *n) { return sel_registerName(n); }
/* P3:全局数据锁。后台线程改全局数组前持锁做快照;
   主线程重建 tryLock 失败登记 pending 延后补跑,不读半更新、不卡 UI。 */
static volatile int g_dataLock;
static unsigned long g_dataLockOwner;
static int g_dataLockDepth;
static void crumbLog(const char *fmt, ...);   /* 02 定义,锁误用留痕 */
static int dataTryLock(void) {
    unsigned long self = pthread_self();
    if (g_dataLock && g_dataLockOwner == self) { g_dataLockDepth++; return 1; }
    if (!__sync_bool_compare_and_swap(&g_dataLock, 0, 1)) return 0;
    g_dataLockOwner = self; g_dataLockDepth = 1;
    return 1;
}
static void dataUnlock(void) {
    if (!g_dataLock || g_dataLockOwner != pthread_self()) {
        crumbLog("dataUnlock 非归属线程调用已忽略");
        return;
    }
    if (--g_dataLockDepth <= 0) {
        g_dataLockDepth = 0; g_dataLockOwner = 0;
        __sync_lock_release(&g_dataLock);
    }
}
/* P3:snprintf 返回值钳制(返回值可大于缓冲,累加前钳到 cap-1) */
static size_t snClamp(int w, size_t cap) {
    if (w <= 0 || cap == 0) return 0;
    return (size_t)w < cap ? (size_t)w : cap - 1;
}
/* P3:CRLF 清洗,防响应头注入/请求走私 */
static void stripCRLF(char *s) {
    if (!s) return;
    for (char *q = s; *q; q++) if (*q == '\r' || *q == '\n') *q = '_';
}
static inline void *C(const char *n) { return (void *)objc_getClass(n); }
static inline id_t K(const char *n) { return (id_t)objc_getClass(n); }

/* build253 全日志bug:历史unrecognized selector(setContentSize/setText/objectAtIndex/
   removeFromSuperview/resolvedColor等)全是错类型/野指针误发。核心消息统一
   responds守卫+集合越界守卫,误发变空操作不崩;正常路径语义不变。 */
static int ceSafeSel(id_t o, const char *s) {
    if (!o || !s) return 0;
    return ((signed char(*)(id_t, SEL_T, SEL_T))objc_msgSend)(o, S("respondsToSelector:"), S(s)) ? 1 : 0;
}
static id_t m0(id_t o, const char *s) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T))objc_msgSend)(o, S(s)) : NULL; }
static id_t m1(id_t o, const char *s, id_t a) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, id_t))objc_msgSend)(o, S(s), a) : NULL; }
static id_t m2(id_t o, const char *s, id_t a, id_t b) { if (s && (!a||!b) && (!strcmp(s,"setObject:forKey:")||!strcmp(s,"insertSubview:aboveSubview:")||!strcmp(s,"insertSubview:belowSubview:"))) return NULL; /* build389 双参nil插入真拦截 */ /* build387 nil入字典拦截 */ return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(o, S(s), a, b) : NULL; }
static id_t m3(id_t o, const char *s, id_t a, id_t b, id_t c) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(o, S(s), a, b, c) : NULL; }
static id_t mStrC(id_t o, const char *s, const char *a) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, const char *))objc_msgSend)(o, S(s), a) : NULL; }
static id_t mD(id_t o, const char *s, double a) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, double))objc_msgSend)(o, S(s), a) : NULL; }
static id_t mRectD(id_t o, const char *s, CGRect_t r, double a) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, CGRect_t, double))objc_msgSend)(o, S(s), r, a) : NULL; }
static id_t mDD(id_t o, const char *s, double a, double b) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, double, double))objc_msgSend)(o, S(s), a, b) : NULL; }
static id_t mLong(id_t o, const char *s, long a) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, long))objc_msgSend)(o, S(s), a) : NULL; }
static id_t mCN(id_t o, const char *s, id_t a, unsigned long b) { if (!a && s && (!strcmp(s,"insertSubview:atIndex:")||!strcmp(s,"insertObject:atIndex:"))) return NULL; /* build389 */ return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, id_t, unsigned long))objc_msgSend)(o, S(s), a, b) : NULL; }
static id_t mOO(id_t o, const char *s, id_t a, id_t b) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, id_t, id_t))objc_msgSend)(o, S(s), a, b) : NULL; }
static long long mLL(id_t o, const char *s) { return ceSafeSel(o,s) ? ((long long(*)(id_t, SEL_T))objc_msgSend)(o, S(s)) : 0; }
static double mDouble(id_t o, const char *s) { return ceSafeSel(o,s) ? ((double(*)(id_t, SEL_T))objc_msgSend)(o, S(s)) : 0; }
static float mFloat(id_t o, const char *s) { return ceSafeSel(o,s) ? ((float(*)(id_t, SEL_T))objc_msgSend)(o, S(s)) : 0; }
static signed char mBool0(id_t o, const char *s) {
    return ceSafeSel(o,s) ? ((signed char(*)(id_t, SEL_T))objc_msgSend)(o, S(s)) : 0;
}
static signed char mBool(id_t o, const char *s, id_t a) {
    return ceSafeSel(o,s) ? ((signed char(*)(id_t, SEL_T, id_t))objc_msgSend)(o, S(s), a) : 0;
}
static void v0(id_t o, const char *s) { if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T))objc_msgSend)(o, S(s)); }
static void v1(id_t o, const char *s, id_t a) {
    if (!a && s && (!strcmp(s,"addObject:")||!strcmp(s,"insertObject:atIndex:")||
        !strcmp(s,"addSubview:")||!strcmp(s,"bringSubviewToFront:")||
        !strcmp(s,"sendSubviewToBack:")||!strcmp(s,"insertSubview:atIndex:")||
        !strcmp(s,"insertSubview:aboveSubview:")||!strcmp(s,"insertSubview:belowSubview:"))) return; /* build387/388 nil插入/挂载中央拦截防NSInvalidArgument闪退(setImage:nil等清零不拦) */
    /* build253 集合越界:removeObjectAtIndex:参数是整数装id,先界检 */
    if (o && s && !strcmp(s, "removeObjectAtIndex:")) {
        unsigned long i = (unsigned long)a;
        if (!ceSafeSel(o,"count") || i >= ((unsigned long(*)(id_t, SEL_T))objc_msgSend)(o, S("count"))) return;
    }
    if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, id_t))objc_msgSend)(o, S(s), a);
}
static void v1Long(id_t o, const char *s, long a) { if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, long))objc_msgSend)(o, S(s), a); }
static void vR(id_t o, const char *s, CGRect_t r) { if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, CGRect_t))objc_msgSend)(o, S(s), r); }
static id_t mRect(id_t o, const char *s, CGRect_t r) { return ceSafeSel(o,s) ? ((id_t(*)(id_t, SEL_T, CGRect_t))objc_msgSend)(o, S(s), r) : NULL; }
static CGSize_t sizeOf(id_t o) { CGSize_t z = {0,0}; return ceSafeSel(o,"size") ? ((CGSize_t(*)(id_t, SEL_T))objc_msgSend)(o, S("size")) : z; }
static void vSize(id_t o, const char *s, CGSize_t v) {
    if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, CGSize_t))objc_msgSend)(o, S(s), v);
}
/* build392 崩溃修复:UIEdgeInsets 类 setter 只有 UIButton/UIScrollView 等
   子类才有。build385 的涂鸦层把胶囊形 UIView 也送进按钮打漆函数,
   直接 objc_msgSend 未守卫 → -[UIView setImageEdgeInsets:] 无法识别,
   启动到扫ID页即 SIGABRT 闪退。统一走此守卫。 */
static void vEdge(id_t o, const char *s, UIEdgeInsets_t v) {
    if (ceSafeSel(o, s)) ((void(*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(o, S(s), v);
}
static void vBool(id_t o, const char *s, int value) { if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, int))objc_msgSend)(o, S(s), value); }
/* DawnUI/Reduce Motion:系统转圈在 RM 下停转留静态辐条
   (hidesWhenStopped=0 不消失,加载状态仍可读),绝不加速。 */
static void ceSpinStart(id_t sp) {
    if (!sp) return;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        vBool(sp, "setHidesWhenStopped:", 0);
        v0(sp, "stopAnimating");
    } else v0(sp, "startAnimating");
}
static void vPresent(id_t o, const char *s, id_t a, int flag) {
    if (ceSafeSel(o,s)) ((void(*)(id_t, SEL_T, id_t, int, void *))objc_msgSend)(o, S(s), a, flag, NULL);
}
static void vTarget(id_t o, const char *s, id_t target, SEL_T action, unsigned long events) {
    if (!ceSafeSel(o,s)) return;
    ((void(*)(id_t, SEL_T, id_t, SEL_T, unsigned long))objc_msgSend)(o, S(s), target, action, events);
    if (events == 64UL && o && target && action != S("doAnchorDown:") &&
        ((signed char(*)(id_t, SEL_T, id_t))objc_msgSend)(o, S("isKindOfClass:"),
            (id_t)objc_getClass("UIButton")) &&
        ((signed char(*)(id_t, SEL_T, SEL_T))objc_msgSend)(target,
            S("respondsToSelector:"), S("doAnchorDown:")))
        ((void(*)(id_t, SEL_T, id_t, SEL_T, unsigned long))objc_msgSend)(
            o, S(s), target, S("doAnchorDown:"), 1UL);
}
static unsigned long countOf(id_t o) { return ceSafeSel(o,"count") ? ((unsigned long(*)(id_t, SEL_T))objc_msgSend)(o, S("count")) : 0; }
static unsigned long lengthOf(id_t o) { return ceSafeSel(o,"length") ? ((unsigned long(*)(id_t, SEL_T))objc_msgSend)(o, S("length")) : 0; }
static id_t atIndex(id_t o, unsigned long i) {
    if (!ceSafeSel(o,"objectAtIndex:") || !ceSafeSel(o,"count")) return NULL;
    if (i >= ((unsigned long(*)(id_t, SEL_T))objc_msgSend)(o, S("count"))) return NULL;
    return ((id_t(*)(id_t, SEL_T, unsigned long))objc_msgSend)(o, S("objectAtIndex:"), i);
}
static long respondsTo(id_t o, const char *sel) {
    if (!o) return 0;
    return ((signed char(*)(id_t, SEL_T, SEL_T))objc_msgSend)(o, S("respondsToSelector:"), S(sel)) ? 1 : 0;
}
static long isKindOf(id_t o, const char *cls) {
    if (!o || !cls) return 0;
    return mBool(o, "isKindOfClass:", (id_t)C(cls)) ? 1 : 0;
}
static const char *utf8(id_t s) {
    if (!s) return "";
    if (!mBool(s, "isKindOfClass:", (id_t)objc_getClass("NSString"))) return "";   // 防 NSNull/NSNumber
    const char *p = ((const char *(*)(id_t, SEL_T))objc_msgSend)(s, S("UTF8String"));
    return p ? p : "";
}
/* 图标登记表保活:登记的 UIImageView 只靠父视图持有时,清屏摘下+autorelease池排空后
   登记表就是野指针,连 superview 判断本身都踩已释放内存(搜索跨分类闪退二轮)。
   登记表统一 retain 持有,清登记/覆盖时 release,指针永远有效。 */
static void iconViewSlotSet(id_t *slot, id_t v) {
    if (!slot || *slot == v) return;
    if (v) v0(v, "retain");
    if (*slot) v0(*slot, "release");
    *slot = v;
}
static id_t ns(const char *s) { id_t r = s ? mStrC(K("NSString"), "stringWithUTF8String:", s) : NULL; return r ? r : mStrC(K("NSString"), "stringWithUTF8String:", ""); }
/* ai.db118 豆包回复走听筒根治:网页自动朗读在生成中就出声,旧版只在
   回复完成后切 Playback,且从不重置 mode(WebKit 麦克风/语音通话会把
   mode 留在 voiceChat,默认听筒)、从不 overrideOutputAudioPort。
   统一播放路由:Playback + mode Default + 激活 + 无外接时 override
   扬声器;有蓝牙/有线耳机/AirPlay 等外接输出时清 override 尊重外接,
   不强切扬声器盖掉耳机。录音路径只借外接判定+override,不改录音类别。 */
static int ceAudioRouteExternal(id_t sess, char *routeOut, size_t routeCap) {
    int external = 0;
    if (routeOut && routeCap) routeOut[0] = 0;
    if (!sess || !respondsTo(sess, "currentRoute")) return 0;
    id_t route = m0(sess, "currentRoute");
    id_t outs = route && respondsTo(route, "outputs")
        ? m0(route, "outputs") : NULL;
    unsigned long n = outs ? countOf(outs) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t port = atIndex(outs, i);
        const char *pt = port && respondsTo(port, "portType")
            ? utf8(m0(port, "portType")) : "";
        if (!pt) pt = "";
        if (routeOut && routeCap) {
            size_t used = strlen(routeOut);
            if (used + 1 < routeCap)
                snprintf(routeOut + used, routeCap - used, "%s%s",
                         used ? "," : "", pt);
        }
        if (strstr(pt, "Bluetooth") || strstr(pt, "Headphones") ||
            strstr(pt, "AirPlay") || strstr(pt, "CarAudio") ||
            strstr(pt, "USB") || strstr(pt, "HDMI") ||
            strstr(pt, "LineOut"))
            external = 1;   /* ai.db118 蓝牙/耳机等外接不强切扬声器 */
    }
    return external;
}
static signed char ceAudioOverrideSpeaker(id_t sess, int external) {
    if (!sess || !respondsTo(sess, "overrideOutputAudioPort:error:"))
        return 0;
    id_t err = NULL;
    /* AVAudioSessionPortOverrideNone=0 / Speaker=1 */
    return ((signed char (*)(id_t, SEL_T, unsigned long, id_t *))objc_msgSend)(
        sess, S("overrideOutputAudioPort:error:"),
        external ? 0UL : 1UL, &err);
}
static int ceAudioPlaybackSpeaker(const char *why) {
    @try {
        dlopen("/System/Library/Frameworks/AVFAudio.framework/AVFAudio", 2);
        dlopen("/System/Library/Frameworks/AVFoundation.framework/AVFoundation", 2);
        id_t cls = K("AVAudioSession");
        id_t sess = cls ? m0(cls, "sharedInstance") : NULL;
        if (!sess) return 0;
        char route[160];
        int external = ceAudioRouteExternal(sess, route, sizeof(route));
        id_t err = NULL;
        signed char catOk = 0, modeOk = 0, actOk = 0, ovOk = 0;
        /* 混音开关 ce.musicMix(播放器选项「不被其他应用打断」,
           默认开):开=MixWithOthers+DuckOthers+A2DP+AirPlay,
           其他媒体/TTS不打断音乐,音乐压低混播结束恢复;
           关=只留 A2DP+AirPlay 独占,按系统规则中断。 */
        id_t mixUd = m0(K("NSUserDefaults"), "standardUserDefaults");
        id_t mixV = mixUd ? m1(mixUd, "objectForKey:", ns("ce.musicMix")) : NULL;
        int musicMix = mixV ? (mBool0(mixV, "boolValue") ? 1 : 0) : 1;
        if (respondsTo(sess, "setCategory:withOptions:error:"))
            catOk = ((signed char (*)(id_t, SEL_T, id_t, unsigned long, id_t *))objc_msgSend)(
                sess, S("setCategory:withOptions:error:"),
                ns("AVAudioSessionCategoryPlayback"),
                musicMix ? (1UL | 2UL | 32UL | 64UL) : (32UL | 64UL), &err);
        err = NULL;
        if (respondsTo(sess, "setMode:error:"))
            modeOk = ((signed char (*)(id_t, SEL_T, id_t, id_t *))objc_msgSend)(
                sess, S("setMode:error:"),
                ns("AVAudioSessionModeDefault"), &err); /* ai.db118 清 voiceChat 听筒模式 */
        err = NULL;
        if (respondsTo(sess, "setActive:withOptions:error:"))
            actOk = ((signed char (*)(id_t, SEL_T, signed char, unsigned long, id_t *))objc_msgSend)(
                sess, S("setActive:withOptions:error:"), 1, 0UL, &err);
        ovOk = ceAudioOverrideSpeaker(sess, external);
        crumbLog("ai.db118 扬声器路由 why=%s ext=%d cat=%d mode=%d act=%d override=%d route=%s",
                 why ? why : "-", external, (int)catOk, (int)modeOk,
                 (int)actOk, (int)ovOk, route[0] ? route : "-");
        return catOk && actOk;
    } @catch (...) {
        crumbLog("ai.db118 扬声器路由异常已兜底 why=%s", why ? why : "-");
        return 0;
    }
}
/* 数字闪根治:计数/标题同字不重设,换字关 UIKit 隐式动画原地换,
   不走 CATransition 交叉淡化(整钮淡入=数字闪),也不重建玻璃配置。 */
static void ceNoAnim(void (^block)(void)) {
    if (!block) return;
    id_t cls = K("UIView");
    if (cls && respondsTo(cls, "performWithoutAnimation:"))
        ((void (*)(id_t, SEL_T, void *))objc_msgSend)(cls, S("performWithoutAnimation:"), (void *)block);
    else if (block) block();
}
static void ceSetLabelText(id_t label, const char *text) {
    if (!label || !text || !respondsTo(label, "setText:")) return;
    id_t cur = respondsTo(label, "text") ? m0(label, "text") : NULL;
    if (cur && !strcmp(utf8(cur), text)) return;
    ceNoAnim(^{ v1(label, "setText:", ns(text)); });
}
static volatile int g_appBackground;
/* 优化不砍动画:不再按低电量降帧/降频,性能靠缓存/预算/合成器动画 */
static void ceSetButtonTitle(id_t btn, const char *title) {
    if (!btn || !title || !respondsTo(btn, "setTitle:forState:")) return;
    id_t cur = respondsTo(btn, "currentTitle") ? m0(btn, "currentTitle") : NULL;
    if (cur && !strcmp(utf8(cur), title)) return;
    ceNoAnim(^{ mCN(btn, "setTitle:forState:", ns(title), 0); });
}
/* DawnUI 曲线:展开 --dawn-spring (.34,1.56,.64,1) 弹簧过冲落位,
   关闭 --dawn-exit (.5,0,.8,.4) 加速离场,全 App 展开/关闭统一;
   与 CASpringAnimation/UIView spring damping 0.68 同语言。
   建不出回退系统 easeOut/easeIn。 */
static id_t ceEaseCurve(int opening) {
    id_t cls = K("CAMediaTimingFunction");
    if (cls && respondsTo(cls, "functionWithControlPoints::::")) {
        float x1 = opening ? 0.34f : 0.50f, y1 = opening ? 1.56f : 0.0f;
        float x2 = opening ? 0.64f : 0.80f, y2 = opening ? 1.0f : 0.40f;
        id_t tf = ((id_t(*)(id_t, SEL_T, float, float, float, float))objc_msgSend)(
            cls, S("functionWithControlPoints::::"), x1, y1, x2, y2);
        if (tf) return tf;
    }
    return cls ? m1(cls, "functionWithName:", ns(opening ? "easeOut" : "easeIn")) : NULL;
}
/* 键盘条去掉(2026-12-25真机两轮仍显^/v/✓,02:24截图定案):那条是
   WKWebView内容视图(WKContentView)的系统表单条。它的inputAccessoryView
   是只读重写、每次现造表单条,setInputAccessoryView:根本压不住——上一版
   递归清树清错了层,所以条还在、还把原生输入胶囊顶没了。根治:运行时把
   WKContentView的inputAccessoryView换成恒返回空,系统无条可挂;类名带
   WK+Content的实例类同样处理防系统改名。只换这一个类,不动UIView/
   UIResponder,原生输入框走下面0高空条。换成功后只reload一次,防键盘
   通知回环。后台网页JS focus抢第一响应时也不再出条。 */
static id_t ceNilInputAccessory(id_t self, SEL_T cmd) {
    (void)self; (void)cmd;
    return NULL;   /* 键盘条根治:WKContentView无accessory可挂 */
}
static int ceWKAccessoryKilledFor(void *cls) {
    if (!cls) return 0;
    void *mth = class_getInstanceMethod(cls, S("inputAccessoryView"));
    return mth && method_getImplementation(mth) == (void *)ceNilInputAccessory;
}
static void ceKillWKFormAccessoryClass(void *cls) {
    /* build314 六家网页表单条(^v勾)漏网:旧版只在旧Muse网页窗创建/加载
       回调里换WKContentView,sixai六家DAWebBridge的WKWebView从没调用,
       用户先用DeepSeek等家时类方法根本没换,发送填字网页focus抢第一
       响应即挂系统条。现:类链上所有WK*类逐个换(防子类重写/系统改名
       子类),类不存在安全跳过;由宿主API在六桥创建/加载/登录/发送前调。 */
    for (void *c = cls; c; c = class_getSuperclass(c)) {
        const char *cn = class_getName(c);
        if (!cn || !strstr(cn, "WK")) break;   /* 出WK类链即停,不动UIView/UIResponder */
        if (!ceWKAccessoryKilledFor(c))
            class_replaceMethod(c, S("inputAccessoryView"),
                                (void *)ceNilInputAccessory, "@16@0:8");
    }
}
static void ceKillWKFormAccessoryByName314(void) {
    const char *names[3] = {"WKContentView", "_WKContentView", "WKWebViewContentView"};
    for (int i = 0; i < 3; i++) ceKillWKFormAccessoryClass(C(names[i])); /* 类缺失C()回NULL安全跳过 */
}
/* 禁用头像控件键盘请求 avatar.nokb:头像 WKWebView 本来不吃触摸,但
   页面脚本/autofocus 仍可能对输入框 focus,抢 first responder 后请求
   键盘并触发头像页 resize/scroll。原生层只拦头像浏览器及其内容视图
   become/canBecomeFirstResponder,主网页窗/下载窗走原实现不受影响。
   注意:这只能禁头像页自己请求/抢键盘;原生输入框升起的系统键盘仍会
   改变 visualViewport,所以逐帧钉位 avatar.pinframe 必须保留。 */
static id_t g_ceAvatarNoKbWeb;
static void *g_ceWKWebBecomeOrig, *g_ceWKWebCanBecomeOrig;
static void *g_ceWKContentBecomeOrig, *g_ceWKContentCanBecomeOrig;
static int g_ceWKWebNoKbInstalled, g_ceWKContentNoKbInstalled;
static int ceIsAvatarNoKbView(id_t v) {
    for (int i = 0; i < 16 && v; i++) {
        if (v == g_ceAvatarNoKbWeb) return 1;
        v = respondsTo(v, "superview") ? m0(v, "superview") : NULL;
    }
    return 0;
}
/* build431 六 AI 焦点门:此前只有头像页有门,六家后台 WKWebView
   (alpha0.001 沉底保活)页面 autofocus/脚本 focus 能抢 first
   responder,键盘升起又被原生收回,日志 1-2s 一轮连抢四次。
   现统一门:后台/不可见网页一律不得成为第一响应;放行只有三路——
   ①已登记的可见登录层(showLogin 登记/hideLogin 摘除)②显式发送
   窗口(sendText/editResend 武装,程序化填字/点发送键照常,到期
   自动失效)③真前台网页(在 window 内、祖先链不隐藏、alpha 积
   >0.5 且自身可交互:主界面/链接弹窗等)。头像页恒拦不走放行。 */
#define CE_FOCUS_GATE_SLOTS 8
static id_t g_ceFocusVisible431[CE_FOCUS_GATE_SLOTS];
static id_t g_ceFocusSendWeb431[CE_FOCUS_GATE_SLOTS];
static double g_ceFocusSendUntil431[CE_FOCUS_GATE_SLOTS];
static void ceFocusGateSlotSet431(id_t *slots, id_t web, int on) {
    if (!web) return;
    int freeIdx = -1;
    for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++) {
        if (slots[i] == web) {
            if (!on) { v0(slots[i], "release"); slots[i] = NULL; }
            return;
        }
        if (!slots[i] && freeIdx < 0) freeIdx = i;
    }
    if (on && freeIdx >= 0) {
        slots[freeIdx] = web; v0(web, "retain"); /* 防释放后野指针比对 */
    }
}
static int ceFocusGateSlotHas431(id_t *slots, id_t web) {
    for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++)
        if (slots[i] == web) return 1;
    return 0;
}
static void ceFocusGateSetVisible431(id_t web, int on) {
    ceFocusGateSlotSet431(g_ceFocusVisible431, web, on);
}
static void ceFocusGateArmSend431(id_t web, double seconds) {
    if (!web) return;
    if (seconds <= 0) {   /* 桥销毁:摘发送登记释放 retain */
        for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++)
            if (g_ceFocusSendWeb431[i] == web) {
                v0(web, "release"); g_ceFocusSendWeb431[i] = NULL;
                g_ceFocusSendUntil431[i] = 0;
            }
        return;
    }
    double until = CACurrentMediaTime() + seconds;
    for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++) {
        if (g_ceFocusSendWeb431[i] == web) {
            if (until > g_ceFocusSendUntil431[i])
                g_ceFocusSendUntil431[i] = until;
            return;
        }
    }
    for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++) {
        if (!g_ceFocusSendWeb431[i] ||
            g_ceFocusSendUntil431[i] < CACurrentMediaTime()) {
            if (g_ceFocusSendWeb431[i]) v0(g_ceFocusSendWeb431[i], "release");
            g_ceFocusSendWeb431[i] = web; v0(web, "retain");
            g_ceFocusSendUntil431[i] = until;
            return;
        }
    }
}
static int ceFocusGateSendArmed431(id_t web) {
    double now = CACurrentMediaTime();
    for (int i = 0; i < CE_FOCUS_GATE_SLOTS; i++)
        if (g_ceFocusSendWeb431[i] == web &&
            g_ceFocusSendUntil431[i] >= now) return 1;
    return 0;
}
static id_t ceFocusGateWebAncestor431(id_t v) {
    for (int i = 0; i < 16 && v; i++) {
        if (isKindOf(v, "WKWebView")) return v;
        v = respondsTo(v, "superview") ? m0(v, "superview") : NULL;
    }
    return NULL;
}
static int ceFocusGateForeground431(id_t web) {
    if (!web || !m0(web, "window")) return 0;
    if (!respondsTo(web, "isUserInteractionEnabled") ||
        !mBool0(web, "isUserInteractionEnabled")) return 0;
    double alpha = 1.0;
    for (id_t v = web; v; v = respondsTo(v, "superview") ? m0(v, "superview") : NULL) {
        if (respondsTo(v, "isHidden") && mBool0(v, "isHidden")) return 0;
        if (respondsTo(v, "alpha")) alpha *= mDouble(v, "alpha");
        if (alpha <= 0.5) return 0;
    }
    return 1;
}
static int ceFocusGateBlocked431(id_t self) {
    if (ceIsAvatarNoKbView(self)) return 1;   /* 头像恒拦 avatar.nokb */
    id_t web = ceFocusGateWebAncestor431(self);
    if (!web) return 0;   /* 非网页内容视图不归本门 */
    if (ceFocusGateSlotHas431(g_ceFocusVisible431, web)) return 0;
    if (ceFocusGateSendArmed431(web)) return 0;
    if (ceFocusGateForeground431(web)) return 0;
    return 1;   /* 后台 AI 网页 autofocus/脚本 focus 不得抢键盘 */
}
static signed char ceAvatarBecomeFirstResponder(id_t self, SEL_T cmd) {
    if (ceFocusGateBlocked431(self)) {
        static double lastLog431; static long suppressed431;
        double now431 = CACurrentMediaTime();
        if (now431 - lastLog431 > 5.0) {
            crumbLog("build431 焦点门拦截后台网页抢键盘 suppressed=%ld kb.focusgate",
                     suppressed431);
            lastLog431 = now431; suppressed431 = 0;
        } else suppressed431++;
        return 0;
    }
    void *orig = isKindOf(self, "WKWebView") ? g_ceWKWebBecomeOrig
                                             : g_ceWKContentBecomeOrig;
    return orig ? ((signed char (*)(id_t, SEL_T))orig)(self, cmd) : 0;
}
static signed char ceAvatarCanBecomeFirstResponder(id_t self, SEL_T cmd) {
    if (ceFocusGateBlocked431(self)) return 0;
    void *orig = isKindOf(self, "WKWebView") ? g_ceWKWebCanBecomeOrig
                                             : g_ceWKContentCanBecomeOrig;
    return orig ? ((signed char (*)(id_t, SEL_T))orig)(self, cmd) : 0;
}
/* ai.p17 左页键盘锁(2026-12-27用户定):左页任何按钮点按都不许把输入法顶出来。
   左页(抽屉/通用页)打开期间,UITextField/UITextView/WKWebView/WKContentView
   的 becomeFirstResponder 一律拒绝——程序化聚焦、网页 JS focus 都弹不起来;
   回聊天页解锁,输入框仍只靠用户手点。 */
static void crumbLog(const char *fmt, ...);   /* 定义在 02,这里先用 */
static int g_dbLeftKbLock;
static int g_ceKbPanelInput;   /* 面板原生输入已聚焦,键盘升起不拦 */
static void *g_ceKbTfOrig, *g_ceKbTvOrig, *g_ceKbWvOrig, *g_ceKbWcOrig;
/* 面板原生输入(线路管理订阅框等)用户手点要能输:只锁聊天主输入(tag24597)与网页 */
static int ceKbLockBlocked(id_t self) {
    if (!g_dbLeftKbLock) return 0;
    long tg = respondsTo(self, "tag") ? ((long (*)(id_t, SEL_T))objc_msgSend)(self, S("tag")) : 0;
    return tg == 24597;
}
static signed char ceKbLockTF(id_t self, SEL_T cmd) {
    (void)cmd;
    if (ceKbLockBlocked(self)) { crumbLog("左页键盘锁 拒绝文本框聚焦 kb.leftlock"); return 0; }
    g_ceKbPanelInput = 1;
    return g_ceKbTfOrig ? ((signed char (*)(id_t, SEL_T))g_ceKbTfOrig)(self, cmd) : 0;
}
static signed char ceKbLockTV(id_t self, SEL_T cmd) {
    (void)cmd;
    if (ceKbLockBlocked(self)) { crumbLog("左页键盘锁 拒绝输入视图聚焦 kb.leftlock"); return 0; }
    g_ceKbPanelInput = 1;
    return g_ceKbTvOrig ? ((signed char (*)(id_t, SEL_T))g_ceKbTvOrig)(self, cmd) : 0;
}
static signed char ceKbLockWV(id_t self, SEL_T cmd) {
    (void)cmd;
    if (g_dbLeftKbLock) { crumbLog("左页键盘锁 拒绝网页聚焦 kb.leftlock"); return 0; }
    return g_ceKbWvOrig ? ((signed char (*)(id_t, SEL_T))g_ceKbWvOrig)(self, cmd) : 0;
}
static signed char ceKbLockWC(id_t self, SEL_T cmd) {
    (void)cmd;
    if (g_dbLeftKbLock) { crumbLog("左页键盘锁 拒绝网页内容聚焦 kb.leftlock"); return 0; }
    return g_ceKbWcOrig ? ((signed char (*)(id_t, SEL_T))g_ceKbWcOrig)(self, cmd) : 0;
}
static void ceInstallLeftKbLock(void) {
    static int installedMask;
    if (installedMask == 0xF) return;
    const char *names[4] = {"UITextField", "UITextView", "WKWebView", "WKContentView"};
    void *imps[4] = {(void *)ceKbLockTF, (void *)ceKbLockTV,
                     (void *)ceKbLockWV, (void *)ceKbLockWC};
    void **orig[4] = {&g_ceKbTfOrig, &g_ceKbTvOrig,
                      &g_ceKbWvOrig, &g_ceKbWcOrig};
    for (int i = 0; i < 4; i++) {
        if (installedMask & (1 << i)) continue;
        id_t cls = K(names[i]);
        if (!cls) continue;   /* 类未注册不置位,下次补装 */
        void *mth = class_getInstanceMethod(cls, S("becomeFirstResponder"));
        if (!mth) continue;
        void *o = method_getImplementation(mth);
        if (!o) continue;
        if (o == imps[i]) { installedMask |= 1 << i; continue; }
        *orig[i] = o;
        class_replaceMethod(cls, S("becomeFirstResponder"), imps[i], "c16@0:8");
        installedMask |= 1 << i;
    }
    crumbLog("左页键盘锁 已安装 kb.leftlock");
}
static void ceLeftKbLockSet(int on) {
    if (on && !g_dbLeftKbLock) ceInstallLeftKbLock();
    g_dbLeftKbLock = on ? 1 : 0;
    crumbLog("左页键盘锁 %s kb.leftlock", on ? "开" : "关");
}
static void ceInstallAvatarNoKeyboardClass(void *cls, int isWeb) {
    if (!cls) return;
    if (isWeb ? g_ceWKWebNoKbInstalled : g_ceWKContentNoKbInstalled) return;
    void *become = class_getInstanceMethod(cls, S("becomeFirstResponder"));
    void *can = class_getInstanceMethod(cls, S("canBecomeFirstResponder"));
    if (!become || !can) return;
    void *becomeOrig = method_getImplementation(become);
    void *canOrig = method_getImplementation(can);
    if (!becomeOrig || !canOrig ||
        becomeOrig == (void *)ceAvatarBecomeFirstResponder ||
        canOrig == (void *)ceAvatarCanBecomeFirstResponder) return;
    if (isWeb) {
        g_ceWKWebBecomeOrig = becomeOrig;
        g_ceWKWebCanBecomeOrig = canOrig;
    } else {
        g_ceWKContentBecomeOrig = becomeOrig;
        g_ceWKContentCanBecomeOrig = canOrig;
    }
    class_replaceMethod(cls, S("becomeFirstResponder"),
                        (void *)ceAvatarBecomeFirstResponder, "c16@0:8");
    class_replaceMethod(cls, S("canBecomeFirstResponder"),
                        (void *)ceAvatarCanBecomeFirstResponder, "c16@0:8");
    if (isWeb) g_ceWKWebNoKbInstalled = 1;
    else g_ceWKContentNoKbInstalled = 1;
}
static void ceAvatarResignKeyboardTree(id_t v, int depth) {
    if (!v || depth > 8) return;
    if (respondsTo(v, "isFirstResponder") && mBool0(v, "isFirstResponder") &&
        respondsTo(v, "resignFirstResponder"))
        v0(v, "resignFirstResponder");   /* 头像页已抢到焦点也立即交还 avatar.nokb */
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++)
        ceAvatarResignKeyboardTree(atIndex(subs, i), depth + 1);
}
static void ceInstallAvatarNoKeyboard(id_t web) {
    if (!web) return;
    iconViewSlotSet(&g_ceAvatarNoKbWeb, web);   /* retain:裸指针被释放后禁键盘判定读野指针 */
    ceInstallAvatarNoKeyboardClass(C("WKWebView"), 1);
    ceInstallAvatarNoKeyboardClass(C("WKContentView"), 0);
    ceAvatarResignKeyboardTree(web, 0);
}
/* build431 焦点门类级安装:六桥创建即装(经 daHostKillWKAccessory314),
   不等头像页建好才装——DeepSeek 等先加载 autofocus 时门必须已在。 */
static void ceInstallBtnHit44_431(void);
static void ceInstallFocusGate431(void) {
    ceInstallBtnHit44_431();   /* build431 小按钮 44pt 触控区同批安装 */
    ceInstallAvatarNoKeyboardClass(C("WKWebView"), 1);
    ceInstallAvatarNoKeyboardClass(C("WKContentView"), 0);
}
/* build431 原生小按钮触控区:关闭钮等视觉 36pt(CE_CLOSE_BTN 令牌)
   低于 HIG 44pt。只扩 UIButton pointInside 判定区到至少 44x44
   (居中扩张,视觉不变);已达标按钮走原实现。扩张区仍受父视图
   hitTest 裁剪,不会越过容器抢触摸;密集相邻钮扩张至多补到
   44,重叠区由层级最上者得,与系统小控件行为一致。 */
static void *g_ceBtnPointInsideOrig431;
static signed char ceBtnPointInside431(id_t self, SEL_T cmd,
                                       CGPoint_t pt, id_t event) {
    if (respondsTo(self, "bounds")) {
        CGRect_t b = ((CGRect_t (*)(id_t, SEL_T))objc_msgSend)(self, S("bounds"));
        double dw = b.size.w < 44.0 ? (44.0 - b.size.w) / 2.0 : 0;
        double dh = b.size.h < 44.0 ? (44.0 - b.size.h) / 2.0 : 0;
        if ((dw > 0 || dh > 0) && b.size.w > 0 && b.size.h > 0 &&
            pt.x >= b.origin.x - dw && pt.x <= b.origin.x + b.size.w + dw &&
            pt.y >= b.origin.y - dh && pt.y <= b.origin.y + b.size.h + dh)
            return 1;
    }
    return g_ceBtnPointInsideOrig431
        ? ((signed char (*)(id_t, SEL_T, CGPoint_t, id_t))
               g_ceBtnPointInsideOrig431)(self, cmd, pt, event)
        : 0;
}
static void ceInstallBtnHit44_431(void) {
    static int installed431;
    if (installed431) return;
    void *cls = C("UIButton");
    if (!cls) return;
    void *mth = class_getInstanceMethod(cls, S("pointInside:withEvent:"));
    if (!mth) return;
    void *o = method_getImplementation(mth);
    if (!o || o == (void *)ceBtnPointInside431) { installed431 = 1; return; }
    g_ceBtnPointInsideOrig431 = o;
    /* c{CGPoint=dd}@:{CGPoint=dd}@ 编码:arm64 结构体按值传递 */
    class_replaceMethod(cls, S("pointInside:withEvent:"),
                        (void *)ceBtnPointInside431,
                        "c48@0:8{CGPoint=dd}16@32");
    installed431 = 1;
}
/* 后台定格时若该网页仍握着第一响应(收起登录层/切 AI 前抢到),
   当场交还;显式发送窗口内不摘,免填字中途丢焦点。 */
static void ceFocusGateResignIfBackground431(id_t web) {
    if (!web || ceFocusGateSendArmed431(web)) return;
    if (ceFocusGateSlotHas431(g_ceFocusVisible431, web)) return;
    ceAvatarResignKeyboardTree(web, 0);
}
/* build230 第三方输入法适配:键盘升起/显示期间绝不 reloadInputViews、
   绝不反复改 inputAssistantItem。旧版 onMuseKb 每个键盘通知(WillShow/
   WillChangeFrame/DidChangeFrame)都调本函数,即使已是0高空条也无条件
   重设左右按钮组,accessory 未清时还 setInputAccessoryView+reload——
   系统键盘能自愈,第三方键盘扩展被反复拆建就只剩灰底空白(14:37截图)。
   现:真幂等(已清零直接return不碰任何setter),且第一响应期间不reload,
   改动下次升起自然生效;原生框创建期(initFrame)已清好,不损失卸条。 */
static void ceKillInputAccessory(id_t v) {
    if (!v) return;
    /* 内容视图实例:只换类方法,不reload已升起的键盘(下次升起生效) */
    void *cls = object_getClass(v);
    const char *cn = cls ? class_getName(cls) : NULL;
    if (cn && strstr(cn, "WK") && strstr(cn, "Content")) {
        ceKillWKFormAccessoryClass(cls);
        /* build314 assistant按钮组一并清(确有才setter幂等,不reload):
           accessory已恒nil,防系统凭assistantItem再拼一条 */
        if (respondsTo(v, "inputAssistantItem")) {
            id_t item314 = m0(v, "inputAssistantItem");
            id_t none314 = m0(K("NSArray"), "array");
            if (item314 && none314) {
                id_t lead314 = respondsTo(item314, "leadingBarButtonGroups") ? m0(item314, "leadingBarButtonGroups") : NULL;
                if (lead314 && countOf(lead314) > 0 && respondsTo(item314, "setLeadingBarButtonGroups:"))
                    v1(item314, "setLeadingBarButtonGroups:", none314);
                id_t trail314 = respondsTo(item314, "trailingBarButtonGroups") ? m0(item314, "trailingBarButtonGroups") : NULL;
                if (trail314 && countOf(trail314) > 0 && respondsTo(item314, "setTrailingBarButtonGroups:"))
                    v1(item314, "setTrailingBarButtonGroups:", none314);
            }
        }
        return;
    }
    if (!respondsTo(v, "setInputAccessoryView:")) return;
    int already = 0;
    if (respondsTo(v, "inputAccessoryView")) {
        id_t cur = m0(v, "inputAccessoryView");
        if (cur && respondsTo(cur, "frame")) {
            CGRect_t cf = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(cur, S("frame"));
            if (cf.size.h <= 0.5) already = 1;   /* 已是0高空条,不重复reload */
        }
    }
    /* inputAssistantItem左右按钮组一并清空,防系统再拼一条;
       build230 只在确有按钮组时才setter,已空不碰(幂等,防第三方键盘重建) */
    if (respondsTo(v, "inputAssistantItem")) {
        id_t item = m0(v, "inputAssistantItem");
        id_t none = m0(K("NSArray"), "array");
        if (item && none) {
            id_t lead = respondsTo(item, "leadingBarButtonGroups")
                ? m0(item, "leadingBarButtonGroups") : NULL;
            if (lead && countOf(lead) > 0 &&
                respondsTo(item, "setLeadingBarButtonGroups:"))
                v1(item, "setLeadingBarButtonGroups:", none);
            id_t trail = respondsTo(item, "trailingBarButtonGroups")
                ? m0(item, "trailingBarButtonGroups") : NULL;
            if (trail && countOf(trail) > 0 &&
                respondsTo(item, "setTrailingBarButtonGroups:"))
                v1(item, "setTrailingBarButtonGroups:", none);
        }
    }
    /* build246 键盘只一层:原生框accessory恒nil,不再塞0高空view——
       空accessory会让系统再拼^v✓表单条,第三方键盘两层错位重叠。
       已nil直接return不碰setter;有残留条才清nil,不reload下次升起生效 */
    { id_t cur246 = respondsTo(v, "inputAccessoryView") ? m0(v, "inputAccessoryView") : NULL;
      if (!cur246) return;
      (void)already;
      v1(v, "setInputAccessoryView:", NULL); }
}
static void ceKillInputAccessoryTree(id_t v, int depth) {
    if (!v || depth > 8) return;
    if (depth == 0)
        ceKillWKFormAccessoryByName314();   /* build314 类已注册就先换,不等实例 */
    ceKillInputAccessory(v);
    id_t subs = respondsTo(v, "subviews") ? m0(v, "subviews") : NULL;
    unsigned long n = subs ? countOf(subs) : 0;
    for (unsigned long i = 0; i < n; i++)
        ceKillInputAccessoryTree(atIndex(subs, i), depth + 1);
}
static id_t initFrame(void *cls, CGRect_t r) {
    if (!cls || !respondsTo((id_t)cls, "alloc")) return NULL;
    /* 无 ARC 泄漏根治：alloc/init 后 autorelease，addSubview 的 retain 接管；
       弹窗/抽屉/行内容 removeFromSuperview 后正常释放，不再整树泄漏。
       需跨 remove 复用的全局视图（气泡行/网格池/胶囊盒）在赋值处显式 retain。 */
    id_t o = m0((id_t)cls, "alloc");
    id_t v = o ? ((id_t(*)(id_t, SEL_T, CGRect_t))objc_msgSend)(o, S("initWithFrame:"), r) : NULL;
    if (!v) { if (o) v0(o, "release"); return NULL; }
    if (v != o) v0(o, "release");   /* init 返回异对象:alloc 的那份放掉 */
    if (isKindOf(v, "UITextField") || isKindOf(v, "UITextView"))
        ceKillInputAccessory(v);   /* 键盘工具条残留:原生输入框禁用系统表单条 */
    return m0(v, "autorelease");
}
/* P4:iOS26 scene 口径取窗口/屏幕,不再用 UIApplication.windows/keyWindow
   与 UIScreen.mainScreen(均已废弃)。connectedScenes->UIWindowScene.windows。 */
static id_t ceSceneWindows(void) {   /* 返回 autoreleased NSMutableArray */
    id_t out = m0(K("NSMutableArray"), "array");
    id_t app = m0(K("UIApplication"), "sharedApplication");
    id_t scenes = (app && respondsTo(app, "connectedScenes"))
        ? m0(app, "connectedScenes") : NULL;
    id_t all = (scenes && respondsTo(scenes, "allObjects"))
        ? m0(scenes, "allObjects") : NULL;
    unsigned long n = all ? countOf(all) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t sc = atIndex(all, i);
        if (!sc || !respondsTo(sc, "windows")) continue;
        id_t ws = m0(sc, "windows");
        unsigned long m = ws ? countOf(ws) : 0;
        for (unsigned long j = 0; j < m; j++) {
            id_t w = atIndex(ws, j);
            if (w) v1(out, "addObject:", w);
        }
    }
    return out;
}
static id_t ceKeyWindow(void) {
    id_t ws = ceSceneWindows();
    unsigned long n = ws ? countOf(ws) : 0;
    id_t first = NULL;
    for (unsigned long i = 0; i < n; i++) {
        id_t w = atIndex(ws, i);
        if (!w) continue;
        if (!first) first = w;
        if (respondsTo(w, "isKeyWindow") && mBool0(w, "isKeyWindow")) return w;
    }
    return first;
}
static void ceForEachWindow(void (^fn)(id_t, void *), void *ctx) {
    if (!fn) return;
    id_t ws = ceSceneWindows();
    unsigned long n = ws ? countOf(ws) : 0;
    for (unsigned long i = 0; i < n; i++) {
        id_t w = atIndex(ws, i);
        if (w) fn(w, ctx);
    }
}
/* 真机开屏只占左上89%根因(2026-12-25):P4 把 screenBounds 改成先取
   ceKeyWindow().bounds,buildUI 首调时窗口尚未创建,落到硬编码
   393x852 回退;17PM 真尺寸 440x956,开屏按 393x852 建且不跟随,
   右/底露出主页。旧 mainScreen.bounds 在无窗口时就是设备全屏尺寸,
   等价物是 connectedScenes 里 UIWindowScene.screen.bounds——scene
   连接后、窗口创建前即可取。优先前台活跃 scene,其次任一带 screen
   的 scene。ceScreenScale 同口径。 */
static id_t ceWindowScene(void) {
    id_t app = m0(K("UIApplication"), "sharedApplication");
    id_t scenes = (app && respondsTo(app, "connectedScenes"))
        ? m0(app, "connectedScenes") : NULL;
    id_t all = (scenes && respondsTo(scenes, "allObjects"))
        ? m0(scenes, "allObjects") : NULL;
    unsigned long n = all ? countOf(all) : 0;
    id_t any = NULL;
    for (unsigned long i = 0; i < n; i++) {
        id_t sc = atIndex(all, i);
        if (!sc || !respondsTo(sc, "screen")) continue;
        if (!any) any = sc;
        /* UISceneActivationStateForegroundActive=0 */
        if (respondsTo(sc, "activationState") &&
            ((long (*)(id_t, SEL_T))objc_msgSend)(sc, S("activationState")) == 0)
            return sc;
    }
    return any;
}
static id_t ceSceneScreen(void) {
    id_t scn = ceWindowScene();
    return (scn && respondsTo(scn, "screen")) ? m0(scn, "screen") : NULL;
}
/* 主线程缓存:后台线程(如 09 sysFetchFromSystem)不得遍历 UIKit scene,
   只读缓存;缓存未建(0)回退 3.0,等任一主线程调用更新。
   注:11 模块另有 gScreenScale 快照(decodeEnsureWorkers 时取本函数值),
   同源但只取一次,scale 变化时两处口径可能短暂不一致(11 不在本轮范围)。 */
static volatile double g_ceScreenScaleCache;
static double ceScreenScale(void) {
    if (!pthread_main_np()) {
        double cached = g_ceScreenScaleCache;
        return cached >= 1.0 && cached <= 4.0 ? cached : 3.0;
    }
    /* 优先 scene.screen.scale:启动早期无窗口也能拿到真 scale,
       不把回退 3.0 误当真值缓存给后台解码快照 */
    id_t scr = ceSceneScreen();
    if (scr && respondsTo(scr, "scale")) {
        double sc = mDouble(scr, "scale");
        if (sc >= 1.0 && sc <= 4.0) { g_ceScreenScaleCache = sc; return sc; }
    }
    id_t w = ceKeyWindow();
    id_t tc = (w && respondsTo(w, "traitCollection")) ? m0(w, "traitCollection") : NULL;
    if (tc && respondsTo(tc, "displayScale")) {
        double sc = mDouble(tc, "displayScale");
        if (sc >= 1.0 && sc <= 4.0) { g_ceScreenScaleCache = sc; return sc; }
    }
    double cached = g_ceScreenScaleCache;
    return cached >= 1.0 && cached <= 4.0 ? cached : 3.0;
}
static CGRect_t g_screenBoundsCache;
static CGRect_t screenBounds(void) {
    if (!pthread_main_np()) {   /* 后台只读缓存,不遍历 UIKit scene */
        if (g_screenBoundsCache.size.w > 0 && g_screenBoundsCache.size.h > 0)
            return g_screenBoundsCache;
        return RECT(0, 0, 393, 852);
    }
    /* 1) scene.screen.bounds:设备全屏尺寸,窗口创建前可取(旧
       mainScreen 语义)。只认正尺寸,防早期 0x0 污染缓存。 */
    id_t scr = ceSceneScreen();
    if (scr && respondsTo(scr, "bounds")) {
        CGRect_t b = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(scr, S("bounds"));
        if (b.size.w > 0 && b.size.h > 0) { g_screenBoundsCache = b; return b; }
    }
    /* 2) 窗口 bounds(scene 暂不可用时) */
    id_t w = ceKeyWindow();
    if (w && respondsTo(w, "bounds")) {
        CGRect_t b = ((CGRect_t(*)(id_t, SEL_T))objc_msgSend)(w, S("bounds"));
        if (b.size.w > 0 && b.size.h > 0) { g_screenBoundsCache = b; return b; }
    }
    /* 3) 上次真值缓存;4) 仅 scene 与窗口都拿不到的极早期兜底,
       不是正常路径——正常启动 scene 先连,走不到这里 */
    if (g_screenBoundsCache.size.w > 0 && g_screenBoundsCache.size.h > 0)
        return g_screenBoundsCache;
    return RECT(0, 0, 393, 852);
}
/* P4:同步 HTTP 统一走 NSURLSession+信号量(调用方均在后台线程),
   替代已废弃的 NSURLConnection sendSynchronousRequest。
   超时/完成竞态用 state CAS+引用计数收尾,不泄漏 ctx/data。 */
typedef struct { volatile int refs; volatile int state; id_t data; id_t resp; void *sem; } CeSyncHttp;
/* VPN分流(2026-12-25真机):苹果接口/图标CDN挂VPN走代理加载不出来,
   这些请求用独立直连session:connectionProxyDictionary设空字典禁用
   系统代理。只限苹果域名请求(httpGetSync/fastSession两管线收口);
   Muse WKWebView与附件下载不碰,保持走系统代理/VPN。 */
static id_t ceDirectSession(void) {
    static id_t sess = NULL;
    static volatile int lock;
    while (!__sync_bool_compare_and_swap(&lock, 0, 1)) usleep(200);
    if (!sess && K("NSURLSession") && K("NSURLSessionConfiguration")) {
        id_t cfg = m0(K("NSURLSessionConfiguration"), "defaultSessionConfiguration");
        if (cfg) {
            id_t empty = m0(K("NSDictionary"), "dictionary");
            if (empty) v1(cfg, "setConnectionProxyDictionary:", empty);  /* 空字典=不走代理直连 */
            v1Long(cfg, "setHTTPMaximumConnectionsPerHost:", 64);
            if (K("NSURLCache") && ((signed char(*)(id_t, SEL_T, SEL_T))objc_msgSend)(K("NSURLCache"), S("instancesRespondToSelector:"), S("initWithMemoryCapacity:diskCapacity:directoryURL:"))) { id_t uc = ((id_t(*)(id_t,SEL_T,unsigned long,unsigned long,id_t))objc_msgSend)(m0(K("NSURLCache"),"alloc"), S("initWithMemoryCapacity:diskCapacity:directoryURL:"), 32UL*1024*1024, 256UL*1024*1024, NULL); if (uc) { v1(cfg, "setURLCache:", uc); v0(uc, "release"); } } /* ai.audit26 */
            mD(cfg, "setTimeoutIntervalForRequest:", 8.0);
            mD(cfg, "setTimeoutIntervalForResource:", 20.0);
            sess = ((id_t(*)(id_t, SEL_T, id_t, id_t, id_t))objc_msgSend)(
                K("NSURLSession"), S("sessionWithConfiguration:delegate:delegateQueue:"),
                cfg, NULL, NULL);
            if (sess) v0(sess, "retain");
        }
    }
    __sync_lock_release(&lock);
    return sess;
}
static void ceSyncHttpRelease(CeSyncHttp *c) {
    /* sem 随 ctx 引用归零释放:超时路径等待方先放引用时 refs 仍为 1,
       sem 活到回调 signal/收尾后才 dispatch_release,不会提前回收。 */
    if (__sync_sub_and_fetch(&c->refs, 1) == 0) {
        if (c->sem) dispatch_release(c->sem);
        free(c);
    }
}
static id_t ceHttpSyncSess(id_t req, id_t *respOut, double waitSec, int direct) {
    if (respOut) *respOut = NULL;
    if (pthread_main_np()) return NULL;   /* 主线程误调拒绝,防冻屏最长125s */
    if (!req || !K("NSURLSession")) return NULL;
    CeSyncHttp *c = (CeSyncHttp *)calloc(1, sizeof(CeSyncHttp));
    if (!c) return NULL;
    c->refs = 2; c->sem = dispatch_semaphore_create(0);
    if (!c->sem) { free(c); return NULL; }
    id_t sess = direct ? ceDirectSession() : m0(K("NSURLSession"), "sharedSession");
    if (!sess) sess = m0(K("NSURLSession"), "sharedSession");
    void *handler = _Block_copy(^(id_t data, id_t resp, id_t err) {
            /* err 非空按失败:丢弃可能不完整的 data(调用方均不依赖部分数据:
               04 重试/19 报拉取失败/28 走桥兜底),resp 仍回传供看状态码。 */
            if (err) data = NULL;
            if (data) v0(data, "retain");
            if (resp) v0(resp, "retain");
            c->data = data; c->resp = resp;
            if (__sync_bool_compare_and_swap(&c->state, 0, 1)) {
                dispatch_semaphore_signal(c->sem);
            } else {   /* 等待方已超时放弃:本方释放,不碰已回收状态 */
                if (data) v0(data, "release");
                if (resp) v0(resp, "release");
            }
            ceSyncHttpRelease(c);
        });
    id_t task = ((id_t (*)(id_t, SEL_T, id_t, void *))objc_msgSend)(
        sess, S("dataTaskWithRequest:completionHandler:"), req, handler);
    _Block_release(handler);   /* session 已复制 handler,释放我方引用防逐请求泄漏 */
    if (!task) { ceSyncHttpRelease(c); ceSyncHttpRelease(c); return NULL; }
    v0(task, "resume");
    long timedOut = dispatch_semaphore_wait(c->sem,
        dispatch_time(0, (long long)((waitSec > 0 ? waitSec : 20.0) * 1000000000.0)));
    id_t data = NULL;
    int completed = 0;   /* 超时放弃后 completion 可能并发写/释放 c->resp,日志不得再读 */
    if (!timedOut && c->state == 1) {
        completed = 1;
        data = c->data;               /* retained,调用方负责 release */
        if (respOut) *respOut = c->resp;
        else if (c->resp) v0(c->resp, "release");
    } else if (__sync_bool_compare_and_swap(&c->state, 0, 2)) {
        if (respondsTo(task, "cancel")) v0(task, "cancel");
    } else {   /* 完成与超时同刻:按完成取结果 */
        completed = 1;
        data = c->data;
        if (respOut) *respOut = c->resp;
        else if (c->resp) v0(c->resp, "release");
    }
    /* build405 网络日志:方法+主机+路径(不带查询串防敏感)+状态+字节+超时 */
    { id_t u = respondsTo(req, "URL") ? m0(req, "URL") : NULL;
      const char *host = u ? utf8(m0(u, "host")) : "";
      const char *path = u ? utf8(m0(u, "path")) : "";
      const char *meth = utf8(m0(req, "HTTPMethod"));
      long st = (completed && c->resp && respondsTo(c->resp, "statusCode"))
              ? mLL(c->resp, "statusCode") : 0;
      crumbLog("网络 %s %s%s status=%ld bytes=%lu timeout=%ld direct=%d net.http",
               meth ? meth : "GET", host ? host : "", path ? path : "",
               st, data ? lengthOf(data) : 0UL, timedOut ? 1L : 0L, direct); }
    ceSyncHttpRelease(c);
    return data;
}
static id_t ceHttpSync(id_t req, id_t *respOut, double waitSec) {
    return ceHttpSyncSess(req, respOut, waitSec, 0);   /* 原样走系统代理/VPN:Muse图片/VPN订阅 */
}
static id_t ceHttpSyncDirect(id_t req, id_t *respOut, double waitSec) {
    return ceHttpSyncSess(req, respOut, waitSec, 1);   /* 苹果域名直连不走代理 */
}
/* P4:位图渲染(CGBitmapContext,坐标系翻转为 UIKit 口径)。
   scale=0 取当前窗口 displayScale。ceBitmapEnd 返回 autoreleased UIImage。 */
static void *ceBitmapBegin(CGSize_t size, int opaque, double scale) {
    if (!(size.w > 0) || !(size.h > 0) || size.w > 16384 || size.h > 16384)
        return NULL;   /* NaN/非正/超边长不转换 */
    double sc = scale > 0 ? scale : ceScreenScale();
    if (!(sc > 0) || sc > 8) return NULL;
    double pw = size.w * sc, ph = size.h * sc;
    if (!(pw > 0) || !(ph > 0) || pw > 16384 || ph > 16384 ||
        pw * ph > 67108864.0) return NULL;
    unsigned long w = (unsigned long)(pw + 0.5);
    unsigned long h = (unsigned long)(ph + 0.5);
    if (w == 0) w = 1; if (h == 0) h = 1;
    void *space = CGColorSpaceCreateDeviceRGB();
    /* kCGImageAlphaNoneSkipLast=5 / kCGImageAlphaPremultipliedLast=1 */
    void *ctx = CGBitmapContextCreate(NULL, w, h, 8, 0, space, opaque ? 5u : 1u);
    if (space) CGColorSpaceRelease(space);
    if (!ctx) return NULL;
    CGContextTranslateCTM(ctx, 0, (double)h);
    CGContextScaleCTM(ctx, sc, -sc);
    UIGraphicsPushContext(ctx);
    return ctx;
}
static id_t ceBitmapEnd(void *ctx, double scale) {
    if (!ctx) return NULL;
    UIGraphicsPopContext();
    void *cg = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    if (!cg) return NULL;
    double sc = scale > 0 ? scale : ceScreenScale();
    id_t img = ((id_t (*)(id_t, SEL_T, void *, double, long))objc_msgSend)(
        K("UIImage"), S("imageWithCGImage:scale:orientation:"), cg, sc, 0L);
    CGImageRelease(cg);
    return img;
}
static id_t filesDefaultManager(void) { return m0(K("NSFileManager"), "defaultManager"); }
static CGPoint_t contentOffsetOf(id_t o) {
    if (!o) return (CGPoint_t){0,0};
    return ((CGPoint_t(*)(id_t, SEL_T))objc_msgSend)(o, S("contentOffset"));
}
/* 4.1 全 App 滚动指示线统一口径：指示线落在行卡外侧的边距通道里，不压行内容；
   上下内缩避开圆角/页眉页脚。right 为距滚动区右缘的内缩（越小越贴外侧边缘）。
   行卡贴满滚动区宽度的两处（绑定弹窗/选图标网格）另把滚动区向右扩进卡片边距，
   给指示线留出通道，行宽不变。 */
static void styleScrollIndicator(id_t sv, double top, double bottom, double right) {
    if (!sv) return;
    vBool(sv, "setShowsVerticalScrollIndicator:", 1);
    vBool(sv, "setShowsHorizontalScrollIndicator:", 0);
    if (respondsTo(sv, "setVerticalScrollIndicatorInsets:")) {
        UIEdgeInsets_t ins = { top, 0, bottom, right };
        ((void(*)(id_t, SEL_T, UIEdgeInsets_t))objc_msgSend)(
            sv, S("setVerticalScrollIndicatorInsets:"), ins);
    }
}


/* 真重启:清掉全部界面后按冷启动路径重新装配(我的页重启按钮) */
static void ceHardRestart(void);

/* 面板同款玻璃卡(版本介绍等内容面板复用) */
static id_t ctlGlassCard(id_t mask, double x, double y, double w, double h);
static void dbDrawerToast(const char *msg);   /* 定义在 35e,35 的失败提示先声明 */
static void aiWebRestoreChatPage(void);   /* 定义在 35e:重启后把常驻网页挂回 Chat 页 */
