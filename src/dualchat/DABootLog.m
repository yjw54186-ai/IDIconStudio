#import "DABootLog.h"
#if __has_include(<stdio.h>)
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#else
/* no libc headers in minimal sdk: declare what we use */
typedef struct __sFILE FILE;
FILE *fopen(const char *path, const char *mode);
int fputs(const char *s, FILE *f);
int fputc(int c, FILE *f);
int fflush(FILE *f);
int fclose(FILE *f);
int fseek(FILE *f, long off, int whence);
long ftell(FILE *f);
unsigned long fread(void *p, unsigned long sz, unsigned long n, FILE *f);
void *malloc(unsigned long n);
void free(void *p);
typedef long time_t;
struct tm { int tm_sec,tm_min,tm_hour,tm_mday,tm_mon,tm_year,tm_wday,tm_yday,tm_isdst; long tm_gmtoff; const char *tm_zone; };
time_t time(time_t *t);
struct tm *localtime_r(const time_t *t, struct tm *result);
char *getenv(const char *name);
int snprintf(char *s, unsigned long n, const char *fmt, ...);
unsigned long strftime(char *s, unsigned long max, const char *fmt, const struct tm *tm);
#endif

void DABootLogC(const char *stage) {
    const char *home = getenv("HOME");
    if (!home) return;
    char path[1024];
    snprintf(path, sizeof(path), "%s/Documents/boot-log.txt", home);
    FILE *f = fopen(path, "a");
    if (!f) { snprintf(path, sizeof(path), "%s/boot-log.txt", home); f = fopen(path, "a"); }
    if (!f) return;
    char buf[64]; time_t t = time(NULL); struct tm tmv; localtime_r(&t, &tmv);
    strftime(buf, sizeof(buf), "%H:%M:%S", &tmv);
    fputs("[", f); fputs(buf, f); fputs("] ", f); fputs(stage ? stage : "(nil)", f); fputc('\n', f);
    fflush(f); fclose(f);
}
NSString *DABootLogPath(void) {
    return [NSHomeDirectory() stringByAppendingString:@"/Documents/boot-log.txt"];
}
/* build347 日志异步合并/节流:旧版每行fopen+fflush+fclose+NSLog
   同步写,热路径(刮取/发送回调)逐行落盘=卡顿。现DABootLog只入
   内存队列(上限512,超限丢最旧并记数),主线程0.5s合并一批量
   一次fopen写完;满32行立即批量。非主线程/异常处理/读日志前
   同步刷完,崩溃证据不丢。DABootLogC为ObjC前启动阶段,保持
   同步单行(启动期不在热路径,崩溃须留最后一阶段)。 */
static NSMutableArray *daLogQueue347 = nil;
static BOOL daLogFlushArmed347 = NO;
static NSUInteger daLogDropped347 = 0;
/* 同文去重环:旧版只认上一条(daLogLast347),两条不同日志交替
   (A/B/A/B)即可绕过。改最近16条环(行文本+时刻+dup计数),5s内
   同文只计数不入队;过期再来时先入队一条合并汇总行再入队本行,
   被合并的条数不静默丢失。键用stage原文(不含时间戳前缀,否则
   跨秒同文永不命中、5s窗口无意义)。槽内NSString为copy持有,
   淘汰时release,MRC配平;全部操作在@synchronized内。 */
static NSString *daLogRecentText347[16];
static time_t daLogRecentAt347[16];
static NSUInteger daLogRecentDup347[16];
static NSUInteger daLogRecentNext347 = 0;
@interface NSObject (DA347LogFlush)
- (void)performSelector:(SEL)s withObject:(id)o afterDelay:(double)d;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)t selector:(SEL)s object:(id)o;
@end
@interface NSThread (DA347Main) /* build417 分类声明,真SDK/桩头都兼容 */
+ (BOOL)isMainThread;
@end
@interface NSFileManager (DA347Rotate)
- (NSDictionary *)attributesOfItemAtPath:(NSString *)path error:(id *)err;
- (BOOL)removeItemAtPath:(NSString *)path error:(id *)err;
- (BOOL)moveItemAtPath:(NSString *)src toPath:(NSString *)dst error:(id *)err;
@end
@interface NSNumber (DA347Rotate)
- (unsigned long long)unsignedLongLongValue;
@end
@interface DA347LogFlusher : NSObject
- (void)flush347;
@end
static void DAWriteBatch347(NSArray *lines) {
    if (![lines count]) return;
    @synchronized ([DA347LogFlusher class]) { /* build348 写文件全程持锁,多线程flush不并发fopen */
    NSString *dir = [NSHomeDirectory() stringByAppendingString:@"/Documents"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                             withIntermediateDirectories:YES attributes:nil error:nil];
    /* 只追加不轮转会无限增长:超1MB改名 .1(只留一份)后重开新文件 */
    { NSDictionary *at = [[NSFileManager defaultManager]
          attributesOfItemAtPath:DABootLogPath() error:nil];
      if ([[at objectForKey:@"NSFileSize"] unsignedLongLongValue] > 1024ULL * 1024) {
          NSString *old = [DABootLogPath() stringByAppendingString:@".1"];
          [[NSFileManager defaultManager] removeItemAtPath:old error:nil];
          [[NSFileManager defaultManager] moveItemAtPath:DABootLogPath()
                                                  toPath:old error:nil];
      } }
    FILE *f = fopen([DABootLogPath() UTF8String], "a");
    if (!f) f = fopen([[NSHomeDirectory() stringByAppendingString:@"/boot-log.txt"] UTF8String], "a");
    if (!f) { } else { /* build348 */
    for (NSUInteger i = 0; i < [lines count]; i++) {
        { const char *s349 = [[lines objectAtIndex:i] UTF8String]; fputs(s349 ? s349 : "", f); } fputc('\n', f);
    }
    fflush(f); fclose(f); /* build347 一批一次fflush,不逐行fsync式同步 */
    } } /* build348 else+synchronized */
}
static void DAFlushLog347(void) {
    NSArray *batch = nil;
    @synchronized ([DA347LogFlusher class]) {
        if ([daLogQueue347 count]) {
            batch = [[NSArray alloc] initWithArray:daLogQueue347];
            [daLogQueue347 removeAllObjects];
        }
        daLogFlushArmed347 = NO;
    }
    if (batch) { DAWriteBatch347(batch); [batch release]; }
}
@implementation DA347LogFlusher
- (void)flush347 { DAFlushLog347(); }
@end
static DA347LogFlusher *daLogFlusher347(void) {
    static DA347LogFlusher *f = nil;
    @synchronized ([DA347LogFlusher class]) { /* build348 单例加锁初始化防并发双alloc */
        if (!f) f = [[DA347LogFlusher alloc] init];
    }
    return f;
}
/* 入队一行(调用方持@synchronized):队列上限512、超限丢最旧并
   记数、丢弃标记行逻辑与build347原版一致,汇总行与本行同走此路。 */
static void DAEnqueueLog347(NSString *line) {
    while ([daLogQueue347 count] >= 512) {
        [daLogQueue347 removeObjectAtIndex:0]; daLogDropped347++;
    }
    if (daLogDropped347 && [daLogQueue347 count] == 511) {
        [daLogQueue347 addObject:[NSString stringWithFormat:
            @"[build347] log queue dropped %lu oldest lines",
            (unsigned long)daLogDropped347]];
        daLogDropped347 = 0;
    }
    [daLogQueue347 addObject:line];
}
void DABootLog(NSString *stage) {
    char buf[64];
    time_t t = time(NULL);
    struct tm tmv; localtime_r(&t, &tmv);
    strftime(buf, sizeof(buf), "%H:%M:%S", &tmv);
    NSString *stageText = stage ? stage : @"(nil)";
    NSString *line = [NSString stringWithFormat:@"[%s] %@", buf, stageText];
    BOOL flushNow = NO, arm = NO;
    @synchronized ([DA347LogFlusher class]) {
        if (!daLogQueue347) daLogQueue347 = [[NSMutableArray alloc] init];
        /* 16条环同文去重:5s内同文只计数;过期再来先入队合并
           汇总行再入队本行。防回调风暴刷盘,A/B交替也绕不过。 */
        int hit = -1;
        for (int i = 0; i < 16; i++) {
            if (daLogRecentText347[i] &&
                [stageText isEqualToString:daLogRecentText347[i]]) { hit = i; break; }
        }
        NSString *mergedLine = nil;
        if (hit >= 0) {
            if (t >= daLogRecentAt347[hit] && t - daLogRecentAt347[hit] < 5) {
                daLogRecentDup347[hit]++;
                return;
            }
            if (daLogRecentDup347[hit] > 0)
                mergedLine = [NSString stringWithFormat:
                    @"[%s] (5s内合并重复 %lu 条) %@", buf,
                    (unsigned long)daLogRecentDup347[hit], stageText];
            daLogRecentDup347[hit] = 0;
            daLogRecentAt347[hit] = t;
        } else {
            NSUInteger idx = daLogRecentNext347 % 16;
            daLogRecentNext347++;
            /* 淘汰槽若有待报dup,先补一条汇总行再换入新文,不静默丢数 */
            if (daLogRecentText347[idx] && daLogRecentDup347[idx] > 0)
                mergedLine = [NSString stringWithFormat:
                    @"[%s] (5s内合并重复 %lu 条) %@", buf,
                    (unsigned long)daLogRecentDup347[idx],
                    daLogRecentText347[idx]];
            [daLogRecentText347[idx] release];
            daLogRecentText347[idx] = [stageText copy];
            daLogRecentAt347[idx] = t;
            daLogRecentDup347[idx] = 0;
        }
        if (mergedLine) DAEnqueueLog347(mergedLine);
        DAEnqueueLog347(line);
        flushNow = [daLogQueue347 count] >= 32;
        if (!flushNow && !daLogFlushArmed347) {
            daLogFlushArmed347 = YES; arm = YES;
        }
    }
    /* 每行NSLog已删:热路径逐行打系统日志是卡顿源,文件日志
       (boot-log.txt)本身即证据,不需要再镜像一份到NSLog。 */
    if (flushNow || ![NSThread isMainThread]) {
        /* build348 cancel只在主线程(runloop属主),非主直接刷 */
        if ([NSThread isMainThread])
            [NSObject cancelPreviousPerformRequestsWithTarget:daLogFlusher347()
                selector:@selector(flush347) object:nil];
        DAFlushLog347();
    } else if (arm) {
        [daLogFlusher347() performSelector:@selector(flush347)
                                withObject:nil afterDelay:0.5];
    }
}
static void DAExceptionHandler(NSException *e) {
    /* build347 异常即崩:先同步刷队列,再同步写异常行+栈,不走节流 */
    [NSObject cancelPreviousPerformRequestsWithTarget:daLogFlusher347()
        selector:@selector(flush347) object:nil];
    DAFlushLog347();
    NSMutableArray *lines = [NSMutableArray arrayWithObject:
        [NSString stringWithFormat:@"UNCAUGHT %@ : %@", [e name], [e reason]]];
    NSArray *syms = [e callStackSymbols];
    for (NSUInteger i = 0; i < [syms count] && i < 20; i++)
        [lines addObject:[syms objectAtIndex:i]];
    DAWriteBatch347(lines);
}
void DABootLogInstall(void) {
    NSSetUncaughtExceptionHandler(DAExceptionHandler);
    DABootLog(@"exception handler installed (1.1.11/build14) build347 async-batch");
}
NSString *DABootLogContents(void) {
    DAFlushLog347(); /* build347 读前刷完,导出日志不缺最近0.5s */
    /* 旧版遗留超大文件不整读入内存:超2MB只读尾部512KB */
    FILE *f = fopen([DABootLogPath() UTF8String], "rb");
    if (f) {
        long sz = -1;
        if (fseek(f, 0, 2 /*SEEK_END*/) == 0) sz = ftell(f);
        if (sz > 2L * 1024 * 1024) {
            long want = 512L * 1024;
            char *buf = (char *)malloc((unsigned long)want + 1);
            NSString *s = nil;
            if (buf && fseek(f, sz - want, 0 /*SEEK_SET*/) == 0) {
                unsigned long got = fread(buf, 1, (unsigned long)want, f);
                buf[got] = 0;
                /* 跳到首个完整行,避免半截 UTF-8/半行 */
                char *nl = buf;
                while (*nl && *nl != '\n') nl++;
                s = [NSString stringWithUTF8String:(*nl ? nl + 1 : buf)];
            }
            free(buf); fclose(f);
            return s ? s : @"(boot-log empty)";
        }
        fclose(f);
    }
    NSString *s = [NSString stringWithContentsOfFile:DABootLogPath()
                                            encoding:NSUTF8StringEncoding error:nil];
    return s ? s : @"(boot-log empty)";
}
