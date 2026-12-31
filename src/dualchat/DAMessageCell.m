#import "DAMessageCell.h"
#import "DAMarkdown.h"
#if __has_include(<ImageIO/ImageIO.h>)
#import <ImageIO/ImageIO.h>
#endif
#if __has_include(<CoreGraphics/CoreGraphics.h>)
#import <CoreGraphics/CoreGraphics.h>
#endif
#if __has_include(<QuartzCore/QuartzCore.h>)
#import <QuartzCore/QuartzCore.h>
#endif
#import "DAHost.h"
/* build347 objc_msgSend统一非variadic声明一处,调用点强转真签名;
   block参数用真block类型签名,不再转void*(void*丢签名,错位不报) */
#if __has_include(<objc/message.h>)
#import <objc/message.h> /* build417 真SDK用官方声明,防冲突 */
#else
extern id objc_msgSend(id, SEL);
#endif
typedef void (^DADownloadDone347)(NSURL *loc, id resp, NSError *err);
typedef void (^DAMainBlock347)(void);
@interface NSNumber (DA347Cell) /* build347 桩头缺声明补真签名 */
+ (id)numberWithInt:(int)v; - (int)intValue;
- (long long)longLongValue;
@end
@interface UIColor (DA347RGBA)
- (BOOL)getRed:(CGFloat *)r green:(CGFloat *)g blue:(CGFloat *)b alpha:(CGFloat *)a;
@end
/* build347 取色守卫:accent为运行时色对象,先respondsTo再强转调用 */
static BOOL daGetRGBA347(UIColor *c, CGFloat *r, CGFloat *g, CGFloat *b, CGFloat *a) {
    if (!c || ![c respondsToSelector:@selector(getRed:green:blue:alpha:)])
        return NO;
    return ((BOOL (*)(id, SEL, CGFloat *, CGFloat *, CGFloat *, CGFloat *))objc_msgSend)(
        c, @selector(getRed:green:blue:alpha:), r, g, b, a);
}
@interface NSNumber (DA312) /* build312 真签名防比较错位 */
+ (id)numberWithUnsignedInteger:(NSUInteger)v;
- (NSUInteger)unsignedIntegerValue;
@end
@interface UIView (DASendFlight235)
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v;
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v; /* build238 */
- (UIView *)viewWithTag:(NSInteger)t; /* build332 真签名 */
@end
@interface NSObject (DA332)
- (void)performSelectorOnMainThread:(SEL)s withObject:(id)o waitUntilDone:(BOOL)w;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)t;
@end
@interface UITableViewCell (DA332)
- (void)setSelected:(BOOL)s; - (void)setHighlighted:(BOOL)h;
@end
/* build237 同类防错位:结构体/浮点参数未声明时寄存器归位靠猜,
   spring动画已因此把options当block闪退;本地补真签名。 */
@interface UIButton (DAInsets237)
- (void)setTitleEdgeInsets:(UIEdgeInsets)i;
- (void)setContentEdgeInsets:(UIEdgeInsets)i;
@end
@interface UIColor (DAWhite237)
+ (id)colorWithWhite:(CGFloat)w alpha:(CGFloat)a;
@end
@interface CALayer (DACorner237)
- (void)setCornerCurve:(NSString *)c;
- (void)removeAllAnimations;
@end
@class NSMutableData;

#if !__has_include(<CoreGraphics/CGAffineTransform.h>)
typedef struct CGAffineTransform { CGFloat a, b, c, d, tx, ty; } CGAffineTransform;
static inline CGAffineTransform CGAffineTransformMakeScale(CGFloat sx, CGFloat sy) {
    CGAffineTransform t; t.a = sx; t.b = 0; t.c = 0; t.d = sy; t.tx = 0; t.ty = 0; return t;
}
static inline CGAffineTransform CGAffineTransformMakeTranslation(CGFloat tx, CGFloat ty) {
    CGAffineTransform t; t.a = 1; t.b = 0; t.c = 0; t.d = 1; t.tx = tx; t.ty = ty; return t;
}
#define CGAffineTransformIdentity CGAffineTransformMakeScale(1, 1)
#endif /* build417 真SDK已有 */
@interface UIView (DAEntrance)
- (void)setTransform:(CGAffineTransform)t;
- (UIWindow *)window;
@end
/* build236 文字变粒子:采样真实字形笔画,不是粒子环圈住文字 */
@interface NSAttributedString (DAGlyph236)
- (void)drawInRect:(CGRect)r;
@end
@interface NSMutableAttributedString (DAGlyph236)
- (void)removeAttribute:(NSString *)name range:(NSRange)r;
@end
@interface UITextView (DAGlyph236)
- (NSAttributedString *)attributedText;
@end
@interface UILabel (DAGlyph236)
- (UIColor *)textColor;
@end
#if !__has_include(<stdlib.h>)
extern void *malloc(unsigned long);
extern void *calloc(unsigned long, unsigned long);
extern void free(void *);
extern void *memcpy(void *, const void *, unsigned long); /* build273 粒子预分组 */
#endif
typedef struct { float x, y, r, g, b, a; } DAGlyphDot236; /* build236 字形笔画采样点 */
/* build243 用户令:粒子内嵌气泡,层级不高于气泡。旧版挂window顶层
   overlay(bringSubviewToFront)会盖头像下状态;现粒子层只作气泡card
   的子层(玻璃之上、文字之下),坐标card本地系,随气泡滚动/键盘抬高
   天然跟随,不再需要window overlay与键盘平移补偿。 */
/* build233 粒子点环:桩头文件无CAShapeLayer等声明,本地补接口声明
   (类由QuartzCore真提供,只声明不用手写extern函数) */
@interface CALayer (DAParticle233)
- (NSString *)name; - (void)setName:(NSString *)n;
- (NSArray *)sublayers; - (void)addSublayer:(id)l; - (void)removeFromSuperlayer;
- (void)insertSublayer:(id)l atIndex:(unsigned)i; - (BOOL)masksToBounds; /* build243 */
- (void)addAnimation:(id)a forKey:(NSString *)k;
- (void)setFrame:(CGRect)f; - (void)setOpacity:(float)o;
- (void)setZPosition:(CGFloat)z; /* build309 粒子顶层双保险 */
- (id)presentationLayer; /* build335 快捷栏实际高呈现位移 */
@end
@interface UIWindow (DAParticleTop309) /* build309 粒子独立顶层窗口真签名 */
- (id)windowScene;
- (void)setWindowLevel:(CGFloat)l;
- (void)setHidden:(BOOL)h;
@end
#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CAShapeLayer : CALayer
+ (id)layer;
- (void)setPath:(void *)p; - (void)setFillColor:(CGColorRef)c;
- (void)setStrokeColor:(CGColorRef)c; - (void)setLineWidth:(CGFloat)w;
- (void)setLineCap:(NSString *)c; - (void)setLineDashPattern:(NSArray *)p;
@end
#endif /* build417 真SDK已有CAShapeLayer */
#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CAMediaTimingFunction : NSObject
+ (id)functionWithName:(NSString *)n;
@end
#endif /* build417 真SDK已有CAMediaTimingFunction */
#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CABasicAnimation : NSObject
+ (id)animationWithKeyPath:(NSString *)k;
- (void)setFromValue:(id)v; - (void)setToValue:(id)v;
- (void)setDuration:(double)d; - (void)setTimingFunction:(id)f;
- (void)setFillMode:(NSString *)m; - (void)setRemovedOnCompletion:(BOOL)b;
- (void)setBeginTime:(double)t; /* build247 圆停下再展开,圆角动画延后同拍 */
@end
#endif /* build417 真SDK已有CABasicAnimation */
#if !__has_include(<QuartzCore/QuartzCore.h>)
extern double CACurrentMediaTime(void); /* build247 QuartzCore真导出符号 */
#endif
/* build422 UIBezierPath声明移入桩头UIKit.h(同UISlider守卫失效问题) */

#define DA_PAD 14.0   /* build272 整体瘦 */
#define DA_CARD_PAD 12.0   /* build272 整体瘦 */
/* build297 图片纯图:用户令生成图只显纯图片,不显名字/描述/特殊符号,
   旧84x52小图+玻璃卡+文字且玻璃弧形垫层露白边不好看。图片附件改
   大图铺满按钮(助手240x180/用户220x165,圆角16裁切,无玻璃无标题),
   点按仍走onAttachment预览;视频/文件/音频卡原样。 */
#define DA_IMG_W297 240.0
#define DA_IMG_H297 180.0
#define DA_IMG_UW297 220.0
#define DA_IMG_UH297 165.0


/* build218 dispatch_get_main_queue 是头文件内联(返回&_dispatch_main_q),
   不是导出函数;手写extern造未定义符号,undefined dynamic_lookup放行,
   首次调用dyld懒绑定abort静默闪退(13:11:48封面响应后无finish即重启)。
   回主线程改全仓口径 NSOperationQueue mainQueue,不再手写dispatch声明。 */
/* build332 缓存淘汰:旧版各静态缓存超限整表removeAll(流式中
   别的消息mono/高宽记录一并被清=宽高跳变),且data:图以整串
   URL作键驻留。改FIFO逐条淘汰最旧(插入/更新时touch到队尾,
   流式每tick更新的mono恒在队尾不被淘汰,旧长度占位条目先走);
   键统一含provider|cid(build331 mono口径)防同messageId跨
   AI/跨对话串宽/串高/串文。 */
static NSString *daMsgIdentity332(DAMessage *m) {
    return m ? [NSString stringWithFormat:@"%@|%@|%@",
        m.providerId ?: @"", m.conversationId ?: @"",
        m.messageId ?: @""] : @"";
}
static NSString *daOwner332(DAMessage *m) {
    return m ? [NSString stringWithFormat:@"%@|%@",
        m.providerId ?: @"", m.conversationId ?: @""] : @"";
}
static void daCachePut332(NSMutableDictionary *c, NSMutableArray *order,
                          id key, id val, NSUInteger cap) {
    if (!c || !order || !key || !val || !cap) return;
    [c setObject:val forKey:key];
    [order removeObject:key]; [order addObject:key];
    while ([c count] > cap && [order count]) {
        id old332 = [[order objectAtIndex:0] retain];
        [order removeObjectAtIndex:0];
        if (![old332 isEqual:key]) [c removeObjectForKey:old332];
        [old332 release];
    }
}
static void daCacheTouch332(NSMutableArray *order, id key) {
    if (!order || !key) return;
    [order removeObject:key]; [order addObject:key];
}
static NSMutableDictionary *daThumbCache(void) {
    static NSMutableDictionary *c = nil;
    if (!c) c = [[NSMutableDictionary alloc] init];
    return c;
}
static NSMutableArray *daThumbOrder332(void) {
    static NSMutableArray *o = nil;
    if (!o) o = [[NSMutableArray alloc] init];
    return o;
}
/* build332 缩略图入缓存:上限20张512px逐条淘汰最旧,不再整表清;
   超长键(data:整串/超长签名URL)不入缓存防键本身驻留数MB */
static void daThumbCachePut332(NSString *url, UIImage *im) {
    if (!url || !im || [url length] > 4096) return;
    daCachePut332(daThumbCache(), daThumbOrder332(), url, im, 20);
}
/* build209 缩略图流式限流:build208 用 dataTask 整包下载后才查6MB,
   抖音封面/流 URL 无 .mp4 扩展名绕过拦截,整段视频进内存+jpeg全尺寸
   解码=加载后约2秒 jetsam 静默杀(日志10:41:58两下载->10:42:00重启)。
   现 delegate 流式:响应头非 image/* 或声明>1.5MB 立即取消,累计超
   1.5MB 立即取消,解码后降采样到168px再上屏,大图位图不驻留。 */
@interface UIImage (DAThumb)
+ (id)imageWithData:(NSData *)d;
- (CGSize)size;
- (void)drawInRect:(CGRect)r;
@end
/* build422 UIGraphics声明移入桩头UIKit.h(同上) */
/* build214 按beta1 db119 decodeThumbBG口径:ImageIO真降采样,不全尺寸解码。
   旧daDownsample把原图drawInRect进168px上下文,绘制先全解码整张位图,
   2.7KB大尺寸PNG可爆256MB jetsam静默杀(12:55:40响应->12:55:42重启,
   无缩略图完成面包屑)。现CGImageSourceCreateThumbnailAtIndex限168px。 */
#if !__has_include(<dlfcn.h>)
extern void *dlopen(const char *, int);
extern void *dlsym(void *, const char *);
#endif
static UIImage *daThumbFromData(NSData *d) {
    static void *(*srcCreate)(void *, void *) = NULL;
    static void *(*srcThumb)(void *, unsigned long, void *) = NULL;
    static void (*cfRel)(void *) = NULL;
    static int ready = 0;
    if (!ready) { ready = 1;
#if __has_include(<ImageIO/ImageIO.h>)
        srcCreate = (void *(*)(void *, void *))CGImageSourceCreateWithData;
        srcThumb = (void *(*)(void *, unsigned long, void *))CGImageSourceCreateThumbnailAtIndex;
        cfRel = (void (*)(void *))CFRelease;
#else
        void *io = dlopen("/System/Library/Frameworks/ImageIO.framework/ImageIO", 1);
        void *cf = dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", 1);
        if (io) { srcCreate = dlsym(io, "CGImageSourceCreateWithData");
                  srcThumb = dlsym(io, "CGImageSourceCreateThumbnailAtIndex"); }
        if (cf) cfRel = dlsym(cf, "CFRelease");
#endif
    }
    if (srcCreate && srcThumb && cfRel && d) {
        void *src = srcCreate((void *)d, NULL);
        if (src) {
            NSMutableDictionary *opts = [[NSMutableDictionary alloc] init];
            NSNumber *yes = [NSNumber numberWithBool:YES];
            [opts setObject:yes forKey:@"kCGImageSourceCreateThumbnailFromImageAlways"];
            [opts setObject:yes forKey:@"kCGImageSourceCreateThumbnailWithTransform"];
            [opts setObject:yes forKey:@"kCGImageSourceShouldCacheImmediately"];
            [opts setObject:[NSNumber numberWithInt:512] forKey:@"kCGImageSourceThumbnailMaxPixelSize"]; /* build297 纯图240pt大图,168px必糊改512真降采样 */
            void *thumb = srcThumb(src, 0, (void *)opts);
            [opts release]; cfRel(src);
            if (thumb) {
                
                UIImage *im = ((id (*)(id, SEL, void *))objc_msgSend)(
                    NSClassFromString(@"UIImage"), @selector(imageWithCGImage:), thumb);
                cfRel(thumb);
                if (im) return im;
            }
        }
    }
    UIImage *im = [UIImage imageWithData:d];
    if (!im) return nil;
    CGSize sz = [im size];
    if (sz.width > 2048 || sz.height > 2048) return nil; /* 无ImageIO时大图宁不显示不全解码 */
    return im;
}
static UIImage *daDownsample(UIImage *im) {
    CGSize s = [im size];
    CGFloat m = s.width > s.height ? s.width : s.height;
    if (m <= 168 || m <= 0) return im;
    if (m > 2048) return im; /* build214 全尺寸drawInRect爆内存,大图不走此路 */
    CGFloat k = 168.0 / m;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s.width * k, s.height * k), NO, 1.0);
    [im drawInRect:CGRectMake(0, 0, s.width * k, s.height * k)];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out ? out : im;
}
static NSMutableDictionary *daThumbWaiters(void) {
    static NSMutableDictionary *w = nil;
    if (!w) w = [[NSMutableDictionary alloc] init];
    return w;
}
static NSMutableSet *daThumbInflight(void) {
    static NSMutableSet *s = nil;
    if (!s) s = [[NSMutableSet alloc] init];
    return s;
}
@interface DAThumbLoader : NSObject {
    UIImageView *_iv; NSString *_url; BOOL _finished332;
}
- (id)initWithView:(UIImageView *)iv url:(NSString *)url;
- (void)start;
- (void)finish:(NSData *)d;
+ (NSMutableSet *)loaders;
+ (void)forgetLoader:(id)l;
@end
/* build307 连续图片串根因一:缩略图异步完成时imageView可能已被
   复用/重建给下一条消息,旧图直接setImage盖到新气泡上。给每个
   imageView打URL令牌(layer.name),完成时令牌对不上就不上图。 */
static NSString *daThumbToken307(NSString *url) {
    return [NSString stringWithFormat:@"thumb307-%lu-%lu",
        (unsigned long)[url hash], (unsigned long)[url length]];
}
@implementation DAThumbLoader
- (id)initWithView:(UIImageView *)iv url:(NSString *)url {
    self = [super init];
    if (self) { _iv = [iv retain]; _url = [url retain]; }
    return self;
}
- (void)dealloc {
    [NSObject cancelPreviousPerformRequestsWithTarget:self]; /* build347 先断回调再释放 */
    [_iv release]; [_url release]; [super dealloc];
}
/* build218 含视频记录闪退深修:日志13:07:32封面响应image/png后无finish
   面包屑即静默重启,12:55/13:06同点复现,死在delegate下载链
   (didReceiveData/didComplete/dispatch/teardown段)。改走beta1
   dbVideoFallbackFetch同口径:sharedSession+downloadTask completionHandler,
   无delegate对象、无session invalidate/teardown;文件落临时盘,
   回调内先验mime与文件大小(>1.5MB直接弃,绝不整包读进内存)再读data。 */
- (void)start {
    NSURL *u = [NSURL URLWithString:_url];
    Class sc = NSClassFromString(@"NSURLSession");
    if (!u || !sc) { [self finish:nil]; return; }
    id sess = [sc respondsToSelector:@selector(sharedSession)]
        ? [sc performSelector:@selector(sharedSession)] : nil; /* build347 守卫 */
    if (!sess || ![sess respondsToSelector:@selector(downloadTaskWithURL:completionHandler:)]) {
        [self finish:nil]; return;
    }
    [self retain]; /* completion回来前保活,finish尾配平release */
    
    DADownloadDone347 done347 = ^(NSURL *loc, id resp, NSError *err) { /* build347 真block签名 */
            NSData *d = nil;
            NSString *mime = nil;
            if ([resp respondsToSelector:@selector(MIMEType)])
                mime = [resp performSelector:@selector(MIMEType)];
            daHostCrumb([[NSString stringWithFormat:@"缩略图响应 build218 mime=%@ err=%ld",
                            mime ? mime : @"?", err ? (long)[err code] : 0L] UTF8String]);
            NSString *locPath = loc ? [loc path] : nil; /* build218 path为nil传文件API抛异常abort,先判空 */
            if (!err && [locPath length] && (!mime || [mime hasPrefix:@"image/"])) {
                NSDictionary *at = [[NSFileManager defaultManager]
                    attributesOfItemAtPath:locPath error:nil];
                NSNumber *szNum347 = [at objectForKey:@"NSFileSize"];
                long long sz = [szNum347 respondsToSelector:@selector(longLongValue)]
                    ? [szNum347 longLongValue] : 0; /* build347 nil/异类守卫 */
                if (sz > 0 && sz <= 1500000)
                    d = [[NSData dataWithContentsOfFile:locPath] retain];
                else
                    daHostCrumb([[NSString stringWithFormat:@"缩略图超限取消 build218 sz=%lld", sz] UTF8String]);
            }
            daHostCrumb([[NSString stringWithFormat:@"缩略图回主线程 build218 len=%lu", (unsigned long)[d length]] UTF8String]);
            Class mqCls347 = NSClassFromString(@"NSOperationQueue");
            id mq = [mqCls347 respondsToSelector:@selector(mainQueue)]
                ? [mqCls347 performSelector:@selector(mainQueue)] : nil; /* build347 */
            DAMainBlock347 fin = ^{ [self finish:d]; [d release]; [self release]; };
            if (mq && [mq respondsToSelector:@selector(addOperationWithBlock:)])
                ((void (*)(id, SEL, DAMainBlock347))objc_msgSend)(
                    mq, @selector(addOperationWithBlock:), fin); /* build347 真block签名 */
            /* build332 mainQueue为nil旧版只配平不finish,waiters/inflight/
               loaders永不清理=占位永驻且同URL再不重试。改投主线程
               finish,手动retain在daFinishMain332内配平。 */
            else [self performSelectorOnMainThread:@selector(daFinishMain332:)
                                        withObject:d waitUntilDone:NO];
        };
    id task = ((id (*)(id, SEL, id, DADownloadDone347))objc_msgSend)(
        sess, @selector(downloadTaskWithURL:completionHandler:), u, done347);
    if (!task) { [self release]; [self finish:nil]; return; }
    if ([task respondsToSelector:@selector(resume)])
        [task performSelector:@selector(resume)]; /* build347 守卫 */
    else { [self release]; [self finish:nil]; return; }
    /* build332 看门狗:下载挂死时35s强制finish清waiters/inflight/
       loaders释放被强引用的imageView,迟到completion被_finished332
       挡住不二次finish;performSelector的retain由finish取消配平。 */
    [self performSelector:@selector(daWatchdog332) withObject:nil afterDelay:35.0];
}
- (void)daWatchdog332 { [self finish:nil]; }
- (void)daFinishMain332:(NSData *)d {
    [self finish:d]; [d release]; [self release]; /* 配平start手动retain */
}
- (void)finish:(NSData *)d {
    if (_finished332) return; /* build332 看门狗/迟到回调只finish一次 */
    _finished332 = YES;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(daWatchdog332) object:nil];
    daHostCrumb([[NSString stringWithFormat:@"缩略图finish入口 build218 len=%lu", (unsigned long)[d length]] UTF8String]);
    NSArray *waiters = [[daThumbWaiters() objectForKey:_url] copy];
    [daThumbWaiters() removeObjectForKey:_url];
    [daThumbInflight() removeObject:_url];
    if (d) {
        UIImage *im = daThumbFromData(d);
        if (im) {
            daHostCrumb([[NSString stringWithFormat:@"缩略图已解码 build218 %.0fx%.0f", [im size].width, [im size].height] UTF8String]);
            daThumbCachePut332(_url, im); /* build332 上限20逐条淘汰 */
            /* build307 令牌校验:iv已改显别的图就不上旧图,不串 */
            if ([[[_iv layer] name] isEqualToString:daThumbToken307(_url)])
                [_iv setImage:im];
            for (UIImageView *w in waiters)
                if ([[[w layer] name] isEqualToString:daThumbToken307(_url)])
                    [w setImage:im];
            daHostCrumb("缩略图完成 build218");
        }
    }
    [waiters release];
    /* build332 finish即释放iv/url强引用,不等迟到completion后
       dealloc才放占位视图;dealloc再release nil配平 */
    [_iv release]; _iv = nil; [_url release]; _url = nil;
    [DAThumbLoader forgetLoader:self];
}
+ (NSMutableSet *)loaders {
    static NSMutableSet *s = nil;
    if (!s) s = [[NSMutableSet alloc] init];
    return s;
}
+ (void)forgetLoader:(id)l { [[self loaders] removeObject:l]; }
@end
static void daLoadThumb(UIImageView *iv, NSString *url) {
    if (!iv) return;
    if (![url isKindOfClass:[NSString class]] || ![url length]) {
        [[iv layer] setName:nil]; [iv setImage:nil]; return; /* build307 无图清旧图不串 */
    }
    [[iv layer] setName:daThumbToken307(url)]; /* build307 上图令牌 */
    UIImage *hit = [daThumbCache() objectForKey:url];
    if (hit) { daCacheTouch332(daThumbOrder332(), url); [iv setImage:hit]; return; } /* build332 命中touch,常用图不先淘汰 */
    [iv setImage:nil]; /* build307 未命中先清,加载期不显上一条图 */
    if ([url hasPrefix:@"file://"]) { /* build334 用户发出本地图预览:旧版无file分支恒灰占位 */
        NSString *fp334 = [[NSURL URLWithString:url] path];
        NSData *fd334 = fp334 ? [NSData dataWithContentsOfFile:fp334] : nil;
        UIImage *fim334 = fd334 ? daThumbFromData(fd334) : nil;
        if (fim334) { daThumbCachePut332(url, fim334); [iv setImage:fim334]; }
        return;
    }
    if ([url hasPrefix:@"data:"]) {
        if ([url length] > 2000000) return; /* build208 data图超2MB不同步解码防主线程卡/jetsam */
        NSRange comma = [url rangeOfString:@","];
        if (comma.location != NSNotFound) {
            NSData *d = [[NSData alloc] initWithBase64EncodedString:
                [url substringFromIndex:comma.location + 1] options:0];
            UIImage *im = d ? daThumbFromData(d) : nil; /* build214 ImageIO真降采样 */
            if (im) { daThumbCachePut332(url, im); [iv setImage:im]; } /* build332 data:超长键不驻留 */
            [d release];
        }
        return;
    }
    if (![url hasPrefix:@"http://"] && ![url hasPrefix:@"https://"]) return;
    { NSString *low = [url lowercaseString]; /* build208 封面字段若误填视频流绝不下载 */
      if ([low rangeOfString:@".mp4"].location != NSNotFound || [low rangeOfString:@".mov"].location != NSNotFound ||
          [low rangeOfString:@".m3u8"].location != NSNotFound || [low rangeOfString:@".webm"].location != NSNotFound) return; }
    daHostCrumb([[NSString stringWithFormat:@"缩略图下载 build209 len=%lu", (unsigned long)[url length]] UTF8String]);
    if ([daThumbInflight() containsObject:url]) { /* build214 同URL等待者登记,封面一并上图 */
        NSMutableArray *ws = [daThumbWaiters() objectForKey:url];
        if (!ws) { ws = [NSMutableArray array]; [daThumbWaiters() setObject:ws forKey:url]; }
        /* build332 waiters强引用imageView:先剔令牌已失效(已复用/
           改显别图)的旧等待者释放其引用,再登记;单URL上限12,
           超限淘汰最旧等待者(其占位靠下次rebuild重试,不永驻)。 */
        for (NSInteger wi332 = (NSInteger)[ws count] - 1; wi332 >= 0; wi332--)
            if (![[[[ws objectAtIndex:(NSUInteger)wi332] layer] name]
                    isEqualToString:daThumbToken307(url)])
                [ws removeObjectAtIndex:(NSUInteger)wi332];
        if (![ws containsObject:iv]) [ws addObject:iv];
        while ([ws count] > 12) [ws removeObjectAtIndex:0];
        return;
    }
    /* build347 下载并发上限:挂死URL占满inflight/waiters时新图
       只留占位不无限积压loader强引用imageView,下次configure重试 */
    if ([daThumbInflight() count] >= 48) return;
    if ([daThumbWaiters() count] > 96) { /* 清空表键防字典膨胀 */
        NSArray *wk347 = [[daThumbWaiters() allKeys] copy];
        for (NSUInteger wi347 = 0; wi347 < [wk347 count]; wi347++) {
            id kk347 = [wk347 objectAtIndex:wi347];
            if (![[daThumbWaiters() objectForKey:kk347] count])
                [daThumbWaiters() removeObjectForKey:kk347];
        }
        [wk347 release];
    }
    [daThumbInflight() addObject:url];
    DAThumbLoader *l = [[DAThumbLoader alloc] initWithView:iv url:url];
    [[DAThumbLoader loaders] addObject:l];
    [l release];
    [l start];
}

/* build241 用户令:粒子用快捷栏按钮同元素(CAShapeLayer细点path,
   同dbQuickParticleTick),不粗(半径0.9-1.6),绑气泡避键盘:
   点坐标全存气泡card本地系,每帧按card当前window原点重绘,
   键盘抬高/贴底滚动气泡走到哪粒子跟到哪,不停旧坐标。 */
#if !__has_include(<CoreGraphics/CGPath.h>)
extern void *CGPathCreateMutable(void);
extern void CGPathAddEllipseInRect(void *path, const void *transform, CGRect rect);
extern void CGPathRelease(void *path);
#endif
@interface CATransaction (DAParticle241)
+ (void)begin; + (void)commit; + (void)setDisableActions:(BOOL)b;
@end
/* build273 系统架构优化:粒子帧调度走CADisplayLink(系统ProMotion/
   热状态自适应),不再performSelector硬排120次/秒唤醒 */
#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CADisplayLink : NSObject
+ (id)displayLinkWithTarget:(id)t selector:(SEL)s;
- (void)addToRunLoop:(id)rl forMode:(id)mode;
- (void)invalidate;
- (void)setPreferredFramesPerSecond:(NSInteger)fps;
@end
#endif /* build417 真SDK已有CADisplayLink */
typedef struct { float sx, sy, ex, ey, delay, r, g, b; int bucket; } DAParticle241;
@interface DAParticleBatch241 : NSObject {
    DAParticle241 *_dots; int _n;
    int _bucketStart273[5]; /* build273 架构优化:创建期按桶预分组,每帧只扫本桶 */
    CGRect _lastBounds273; BOOL _boundsSet273;
    UIView *_anchor; DAMessageCell *_cell; NSString *_msgId;
    NSMutableArray *_layers; double _t0, _dur, _suckDur;
    id _link273; /* CADisplayLink,finish时invalidate配平 */
    CGPoint _suck; BOOL _useSuck, _dark, _mask243; /* build243 发送暂关card裁剪,落地恢复 */
    UIColor *_theme241;
    /* build307 发送粒子最顶层:overlay挂window最上,不被快捷栏/
       dock/输入栏抬升压住;每帧按card当前位与输入栏当前位补偿,
       工具栏/dock/输入栏升降不影响粒子落点与箭头尖起点 */
    BOOL _overlay307, _followTip307; BOOL _finished332; BOOL _started347; /* build332 finish幂等;build347 start去重 */
    UIView *_card307; CGPoint _initCard307; CGRect _initInput307;
    UIWindow *_topWin309; /* build309 粒子独立顶层窗口,finish隐藏释放 */
}
- (id)initWithDots:(DAParticle241 *)dots count:(int)n anchor:(UIView *)anchor
              cell:(DAMessageCell *)cell msgId:(NSString *)msgId
            suck:(CGPoint)suck useSuck:(BOOL)useSuck
          duration:(double)dur suckDuration:(double)suckDur dark:(BOOL)dark
             theme:(UIColor *)theme overlay:(BOOL)ov307;
- (void)configureOverlay307:(UIView *)card initCard:(CGPoint)p
                  initInput:(CGRect)r followTip:(BOOL)ft; /* build307 */
- (void)setTopWin309:(UIWindow *)w; /* build309 */
- (void)start241;
- (void)finish241; /* build332 复用/换条提前释放 */
- (BOOL)isOverlay332; - (DAMessageCell *)cell332; /* build332 */
@end
static NSMutableArray *daParticleBatches241(void) {
    static NSMutableArray *a = nil;
    if (!a) a = [[NSMutableArray alloc] init];
    return a;
}
/* build243 用户令:显示后粒子不再出现。同条消息粒子只播一次,
   流式后续逐字增长只自适应宽度/换行显示,不再反复粒子;
   历史加载本就不标live,注册表封顶清零不影响。 */
static NSMutableSet *daParticleShown243(void) {
    static NSMutableSet *s243 = nil;
    if (!s243) s243 = [[NSMutableSet alloc] init];
    return s243;
}
static NSMutableArray *daParticleShownOrder332(void) {
    static NSMutableArray *o = nil;
    if (!o) o = [[NSMutableArray alloc] init];
    return o;
}
/* build245 收到粒子不显根因:桥给的messageId只是a_<序号>,不含对话/AI,
   已播登记全局只认序号——a_3播过一次,新对话/别家AI的a_3永远被误杀。
   登记键改序号+正文前缀哈希(流式前缀稳定,同条增长不重播;
   新回复正文不同不误杀),切/新对话再整表清。 */
static NSString *daParticleKey245(DAMessage *m) {
    NSString *c = [m.content length] ? m.content : (m.thinking ? m.thinking : @"");
    if ([c length] > 48) c = [c substringToIndex:48];
    /* build332 键含provider|cid(build331口径):同messageId同前缀
       跨AI/跨对话不再误杀粒子 */
    return [NSString stringWithFormat:@"%@#%lu", daMsgIdentity332(m),
            (unsigned long)[c hash]];
}
/* build244 动画曲线:旧版吸入二次easeOut(起步窜)、放出三次easeOut
   (起步窜+落点硬停)、两段在小圆心速度突变折线。改smootherstep
   五次曲线(两端速度/加速度都归零),吸入放出重叠50ms衔接,
   放出带上弧,落笔画柔停不折。 */
#if !__has_include(<math.h>)
extern double sin(double); /* build244 libm真导出符号,非内联 */
#endif
static double daClamp244(double v){ return v<0?0:(v>1?1:v); }
static double daSmoother244(double t){ t=daClamp244(t); return t*t*t*(t*(t*6-15)+10); }
/* build274 DeepSeek粒子数学物理模型:时间律=最小急动度(minimum-jerk,
   五次多项式,两端速度/加速度归零);空间律=二次贝塞尔曲线(控制点
   沿弦法向抬升,曲率连续,取代直线弦+sin弧的折线感);延迟=波前
   传播(离源越远越晚起,有限传播速度);半径随瞬时速度收细
   (运动拉伸守恒,快时细、落点恢复)。 */
static double daMinJerkDeriv274(double t){ t=daClamp244(t); double u=t*(1-t); return 30*u*u; } /* f'=30t^2(1-t)^2,峰值1.875 */
static double daSqrt274(double v){ if(v<=0) return 0; double x=v>1?v:1; for(int i=0;i<6;i++) x=0.5*(x+v/x); return x; } /* 牛顿迭代,免新extern */
/* build247 用户令:发送粒子与接收粒子一样。收发共用同一配方:
   同采样预算720、同细点直径1.3-2.1、同主题色桶、同错峰、
   同散布幅度、同smootherstep曲线/弧线/收细、同440ms成字+
   180ms尾巴淡出。发送只多一段输入框缩圆吸入(此前用户定版),
   放出成字段与接收逐参数一致,不再另用480ms/420点/大弧线。 */
static const double kDAParticleDur247 = DA_SEND_RELEASE328; /* build328 与气泡同放出时长 */
static const int kDAParticleBudget247 = 720;
@implementation DAParticleBatch241
- (id)initWithDots:(DAParticle241 *)dots count:(int)n anchor:(UIView *)anchor
              cell:(DAMessageCell *)cell msgId:(NSString *)msgId
            suck:(CGPoint)suck useSuck:(BOOL)useSuck
          duration:(double)dur suckDuration:(double)suckDur dark:(BOOL)dark
             theme:(UIColor *)theme overlay:(BOOL)ov307 {
    self = [super init];
    if (self) {
        _dots = dots; _n = n; _anchor = [anchor retain]; _cell = [cell retain];
        _msgId = [msgId copy]; _suck = suck; _useSuck = useSuck;
        _dur = dur; _suckDur = suckDur; _dark = dark; _theme241 = [theme retain];
        _layers = [[NSMutableArray alloc] init];
        _overlay307 = ov307; /* build307 window最顶层overlay */
        _t0 = CACurrentMediaTime(); /* build273 不再每帧分配NSDate */
        /* build273 优化发热/架构:创建期一次性计数排序按桶分组+
           预计算弧高(存入已完成判桶的r字段),120帧tick不再四遍
           扫720点、不再逐点重算弧高。视觉参数与旧版逐项一致。 */
        {
            int counts273[4] = {0, 0, 0, 0};
            /* build274 波前源点:发送=左圆吸入中心,接收=字形质心 */
            double srcX274 = _suck.x, srcY274 = _suck.y, maxD274 = 1;
            if (!_useSuck && _n > 0) { double ax274=0, ay274=0;
                for (int i=0;i<_n;i++){ ax274+=_dots[i].ex; ay274+=_dots[i].ey; }
                srcX274=ax274/_n; srcY274=ay274/_n; }
            for (int i = 0; i < _n; i++) { double dx274=_dots[i].ex-srcX274, dy274=_dots[i].ey-srcY274;
                double d274=daSqrt274(dx274*dx274+dy274*dy274); if(d274>maxD274) maxD274=d274; }
            for (int i = 0; i < _n; i++) {
                int b273 = _dots[i].bucket;
                if (b273 < 0) b273 = 0; if (b273 > 3) b273 = 3;
                _dots[i].bucket = b273; counts273[b273]++;
                double arc273 = 4;
                if (_useSuck) {
                    double adx273 = _dots[i].ex - _suck.x; if (adx273 < 0) adx273 = -adx273;
                    double ady273 = _dots[i].ey - _suck.y; if (ady273 < 0) ady273 = -ady273;
                    arc273 = (adx273 + ady273) * 0.06;
                    if (arc273 < 4) arc273 = 4; if (arc273 > 28) arc273 = 28;
                }
                _dots[i].r = (float)arc273;
                /* build274 波前延迟:delay=距离/传播速度(归一化0..55ms)
                   +原错峰30%保留微抖,整字如波前扫过成形不随机蹦 */
                { double dx274=_dots[i].ex-srcX274, dy274=_dots[i].ey-srcY274;
                  double dn274=daSqrt274(dx274*dx274+dy274*dy274)/maxD274;
                  _dots[i].delay = (float)(0.055*dn274 + 0.3*_dots[i].delay); }
                /* build274 贝塞尔控制点法向偏移存g/b(分桶后闲置):
                   弦=源点->落点,法向单位向量*弧高,恒朝上抬升 */
                { double px274=_useSuck?_suck.x:_dots[i].sx, py274=_useSuck?_suck.y:_dots[i].sy;
                  double cx274=_dots[i].ex-px274, cy274=_dots[i].ey-py274;
                  double len274=daSqrt274(cx274*cx274+cy274*cy274); if(len274<1) len274=1;
                  double nx274=-cy274/len274, ny274=cx274/len274;
                  if (ny274>0){ nx274=-nx274; ny274=-ny274; }
                  _dots[i].g=(float)(nx274*arc273); _dots[i].b=(float)(ny274*arc273); }
            }
            _bucketStart273[0] = 0;
            for (int b273 = 0; b273 < 4; b273++)
                _bucketStart273[b273 + 1] = _bucketStart273[b273] + counts273[b273];
            if (_n > 1) {
                DAParticle241 *sorted273 = (DAParticle241 *)malloc(
                    sizeof(DAParticle241) * (unsigned long)_n);
                if (sorted273) {
                    int cursor273[4];
                    for (int b273 = 0; b273 < 4; b273++)
                        cursor273[b273] = _bucketStart273[b273];
                    for (int i = 0; i < _n; i++)
                        sorted273[cursor273[_dots[i].bucket]++] = _dots[i];
                    memcpy(_dots, sorted273,
                           sizeof(DAParticle241) * (unsigned long)_n);
                    free(sorted273);
                }
            }
        }
        /* build243 内嵌气泡:粒子层插card子层玻璃(0)之上、内容之下,
           层级不高于气泡,不盖头像状态;发送吸入段点在card外,
           暂关card masksToBounds免飞行段被裁,finish恢复原值。 */
        _mask243 = [[_anchor layer] masksToBounds];
        if (_useSuck) [[_anchor layer] setMasksToBounds:NO];
        if (_anchor) {
            for (int b = 0; b < 4; b++) {
                CAShapeLayer *layer = [CAShapeLayer layer];
                [layer setName:@"particle241"];
                [layer setFrame:[_anchor bounds]]; /* build243 */
                [layer setOpacity:1];
                /* build268 粒子跟主题根因:旧版只有2号桶用主题色,
                   0/1/3桶写死墨/灰/蓝灰,注释写主题混合实现没做。
                   改四桶全主题派生:2=主题原色,其余主题与墨/灰/白
                   混合保字形层次,任何主题色/深浅粒子都是主题色系;
                   无主题色才回退旧写死值。 */
                UIColor *fill = _theme241;
                CGFloat tr268 = 0, tg268 = 0, tb268 = 0, ta268 = 1;
                BOOL tok268 = daGetRGBA347(fill, &tr268, &tg268, &tb268, &ta268); /* build347 */
                if (!tok268) {
                    if (b == 0) fill = _dark ? [UIColor colorWithRed:0.93 green:0.93 blue:0.95 alpha:1]
                                             : [UIColor colorWithRed:0.11 green:0.14 blue:0.20 alpha:1];
                    else if (b == 1) fill = _dark ? [UIColor colorWithRed:0.62 green:0.64 blue:0.68 alpha:1]
                                                  : [UIColor colorWithRed:0.42 green:0.46 blue:0.52 alpha:1];
                    else if (b == 3) fill = _dark ? [UIColor colorWithRed:0.75 green:0.78 blue:0.85 alpha:1]
                                                  : [UIColor colorWithRed:0.25 green:0.30 blue:0.40 alpha:1];
                } else if (b != 2) {
                    double mr268, mg268, mb268, k268; /* 混合目标与比例 */
                    if (_dark) { /* theme已是深色提亮字色,向白/灰分层 */
                        if (b == 0)      { mr268 = 1; mg268 = 1; mb268 = 1; k268 = 0.35; }
                        else if (b == 1) { mr268 = 0.62; mg268 = 0.64; mb268 = 0.68; k268 = 0.55; }
                        else             { mr268 = 1; mg268 = 1; mb268 = 1; k268 = 0.15; }
                    } else {
                        if (b == 0)      { mr268 = 0.11; mg268 = 0.14; mb268 = 0.20; k268 = 0.45; }
                        else if (b == 1) { mr268 = 0.42; mg268 = 0.46; mb268 = 0.52; k268 = 0.55; }
                        else             { mr268 = 0.11; mg268 = 0.14; mb268 = 0.20; k268 = 0.20; }
                    }
                    fill = [UIColor colorWithRed:tr268 + (mr268 - tr268) * k268
                                           green:tg268 + (mg268 - tg268) * k268
                                            blue:tb268 + (mb268 - tb268) * k268 alpha:1];
                }
                [layer setFillColor:[fill CGColor]];
                if (_overlay307) [layer setZPosition:100000]; /* build309 粒子层zPosition顶格,bringSubviewToFront只是同层排序压不过高z层 */
                if (_overlay307) [[_anchor layer] addSublayer:layer]; /* build307 最顶层,不被工具栏/dock/输入栏压 */
                else [[_anchor layer] insertSublayer:layer atIndex:(unsigned)(1 + b)]; /* build243 玻璃上内容下 */
                [_layers addObject:layer];
            }
        }
    }
    return self;
}
- (void)configureOverlay307:(UIView *)card initCard:(CGPoint)p
                  initInput:(CGRect)r followTip:(BOOL)ft {
    _card307 = [card retain]; _initCard307 = p; _initInput307 = r; _followTip307 = ft;
    daHostCrumb("build307 发送粒子最顶层overlay吸箭头尖");
}
- (void)setTopWin309:(UIWindow *)w {
    [_topWin309 release]; _topWin309 = [w retain];
    daHostCrumb("build309 粒子顶层独立窗口level10000不被功能按钮压");
}
- (BOOL)isOverlay332 { return _overlay307; }
- (DAMessageCell *)cell332 { return _cell; }
- (void)finish241 {
    if (_finished332) return; /* build332 幂等:提前finish与tick到期不双跑 */
    _finished332 = YES;
    /* build332 断环:batch<->CADisplayLink互retain只靠finish断,
       无link回退路的performSelector tick也须取消,否则finish后
       tick把粒子层重新插回已复用气泡(串文)且环不释放。 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(tick241) object:nil];
    if (_link273) { [_link273 invalidate]; [_link273 release]; _link273 = nil; }
    for (NSUInteger i = 0; i < [_layers count]; i++)
        [[_layers objectAtIndex:i] removeFromSuperlayer];
    if (_useSuck && _anchor && !_overlay307) [[_anchor layer] setMasksToBounds:_mask243]; /* build243 */
    if (_overlay307 && _anchor) [_anchor removeFromSuperview]; /* build307 overlay用完摘除 */
    if (_topWin309) { [_topWin309 setHidden:YES]; [_topWin309 release]; _topWin309 = nil; } /* build309 顶层窗口用完隐藏释放不常驻不抢键 */
    [daParticleBatches241() removeObject:self];
    /* build332 finish即断对cell/card/overlay的强引用,不等批次
       dealloc(调用方快照copy可能延后到pool drain);dealloc
       再release nil配平。tick已由_finished332守卫不回访。 */
    [_layers removeAllObjects];
    [_cell release]; _cell = nil;
    [_anchor release]; _anchor = nil;
    [_card307 release]; _card307 = nil;
}
- (void)tick241 {
    if (_finished332) return; /* build332 已释放不复活 */
    double elapsed = CACurrentMediaTime() - _t0; /* build273 媒体时钟零分配 */
    double total = (_useSuck ? _suckDur : 0) + _dur + 0.18; /* build244 尾巴缩短,粒子不压真字太久 */
    /* cell被复用成别的消息:绑气泡失效,摘批不串到新气泡。
       build332 _msgId为provider|cid|messageId全身份,同messageId
       跨AI/跨对话也摘批,不只认序号。 */
    if (_msgId && _cell && ![daMsgIdentity332([_cell model]) isEqualToString:_msgId]) {
        [self finish241]; return;
    }
    /* build243 内嵌气泡:坐标即card本地系,origin恒零;reload/rebuild
       若把粒子层挤出card子层,原地插回玻璃之上,不升window。 */
    { CGRect bounds273 = [_anchor bounds];
      int boundsChanged273 = !_boundsSet273 ||
          bounds273.origin.x != _lastBounds273.origin.x ||
          bounds273.origin.y != _lastBounds273.origin.y ||
          bounds273.size.width != _lastBounds273.size.width ||
          bounds273.size.height != _lastBounds273.size.height;
      for (NSUInteger i = 0; i < [_layers count]; i++) {
          CAShapeLayer *layer = [_layers objectAtIndex:i];
          if ([layer superlayer] != [_anchor layer]) {
              if (_overlay307) [[_anchor layer] addSublayer:layer]; /* build307 */
              else [[_anchor layer] insertSublayer:layer atIndex:(unsigned)(1 + i)];
              boundsChanged273 = 1;
          }
          if (boundsChanged273) [layer setFrame:bounds273]; /* build273 bounds未变不逐帧写frame */
      }
      _lastBounds273 = bounds273; _boundsSet273 = YES; }
    /* build307 每帧补偿:overlay恒window最顶;落点随card当前位
       (键盘/快捷栏/dock升降贴底移动),起点/箭头尖随输入栏当前位,
       这些元素升降不把粒子带偏、不压住粒子 */
    double destDx307 = 0, destDy307 = 0, srcDx307 = 0, srcDy307 = 0;
    CGPoint suckCur307 = _suck;
    if (_overlay307 && _anchor) {
        /* build309 粒子顶层根因:build307只把overlay加进主window再
           bringSubviewToFront,那只是同父同z排序;布局每轮把快捷栏/
           输入栏/dock提回root最上、克隆完成回调又bring到overlay上,
           还有zPosition999发射层/9999弹窗层,粒子照样被功能按钮压。
           现overlay住独立顶层UIWindow(level10000,高于主窗一切控件),
           每帧重申level/可见/zPosition,功能按钮在主窗怎么提层都压不到 */
        if (_topWin309) {
            [_topWin309 setWindowLevel:10000];
            [_topWin309 setHidden:NO];
        }
        [[_anchor layer] setZPosition:100000];
        UIView *win307 = [_anchor superview];
        if (win307) {
            [win307 bringSubviewToFront:_anchor];
            CGRect wb307 = [win307 bounds];
            if ([_anchor frame].size.width != wb307.size.width ||
                [_anchor frame].size.height != wb307.size.height)
                [_anchor setFrame:wb307];
        }
        /* build335 快捷栏实际高(发送粒子与气泡同口径):真卡/输入栏
           实测是模型终位,高度动画期(键盘/表情/+面板/多排)眼睛看
           到的是呈现位。祖先链呈现ty-模型ty=尚未走完的高度位移,
           落点/箭头尖/起点同加此差,与克隆dest/tip、气泡最低位
           同拍升落,不先跳终位悬空、不滞后压快捷栏;补偿弹簧走
           模型transform差为0不双计。接收粒子内嵌card本地系,
           随呈现位天然跟随同口径。 */
        double vDelta335 = 0;
        if (_card307) {
            UIView *anc335 = _card307;
            while (anc335) {
                id lay335 = [anc335 layer];
                id pres335 = lay335 ? [lay335 presentationLayer] : nil;
                id pty335 = pres335 ?
                    [pres335 valueForKeyPath:@"transform.translation.y"] : nil;
                id mty335 = lay335 ?
                    [lay335 valueForKeyPath:@"transform.translation.y"] : nil;
                vDelta335 += (pty335 ? [pty335 doubleValue] : 0)
                           - (mty335 ? [mty335 doubleValue] : 0);
                anc335 = [anc335 superview];
            }
        }
        if (_card307 && [_card307 window]) {
            CGPoint cur307 = [_card307 convertPoint:CGPointZero toView:nil];
            destDx307 = cur307.x - _initCard307.x;
            destDy307 = cur307.y - _initCard307.y + vDelta335;
        }
        double ix307=0, iy307=0, iw307=0, ih307=0;
        if (daHostInputRect(&ix307, &iy307, &iw307, &ih307)) {
            srcDx307 = ix307 - _initInput307.origin.x;
            srcDy307 = iy307 - _initInput307.origin.y + vDelta335;
            if (_followTip307) {
                double slim307 = (win307 ? [win307 bounds].size.width : 402) / 402.0;
                if (slim307 < 0.90) slim307 = 0.90; if (slim307 > 1.04) slim307 = 1.04;
                suckCur307 = CGPointMake(ix307 + 24 * slim307,
                                         iy307 + ih307 - 37 * slim307
                                             + vDelta335); /* 箭头尖:圆心上11pt */
            }
        }
    }
    double fade = 1;
    double fadeStart = total - 0.20;
    if (elapsed > fadeStart) fade = 1 - daSmoother244((elapsed - fadeStart) / 0.20); /* build244 淡出同曲线不硬切 */
    if (fade < 0) fade = 0;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int b = 0; b < 4 && b < (int)[_layers count]; b++) {
        void *path = CGPathCreateMutable();
        if (path) {
            for (int i = _bucketStart273[b]; i < _bucketStart273[b + 1]; i++) { /* build273 本桶范围 */
                double x, y;
                double taper244 = 1;
                if (_useSuck) {
                    /* build307 吸到箭头尖本身(小点,不粗):起点随输入栏
                       当前位补偿,终点恒当前箭头尖;吸入走上弧二次曲线
                       汇入尖点,半径随汇入收细到约1/5,尖处只剩细点 */
                    double sx307 = _dots[i].sx + srcDx307, sy307 = _dots[i].sy + srcDy307;
                    double ex307 = _dots[i].ex + destDx307, ey307 = _dots[i].ey + destDy307;
                    double p1 = daSmoother244((elapsed - _dots[i].delay) / (_suckDur > 0 ? _suckDur : 0.26));
                    double q1 = 1 - p1;
                    double ccx1 = (sx307 + suckCur307.x) / 2 + (suckCur307.y - sy307) * 0.10;
                    double ccy1 = (sy307 + suckCur307.y) / 2 - 20;
                    double mx = q1*q1*sx307 + 2*p1*q1*ccx1 + p1*p1*suckCur307.x;
                    double my = q1*q1*sy307 + 2*p1*q1*ccy1 + p1*p1*suckCur307.y;
                    double t2 = (elapsed - _suckDur - _dots[i].delay) / _dur;
                    double p2 = daSmoother244(t2);
                    /* build307 放出曲线重设计:三次贝塞尔,C1在箭头尖正上方
                       沿箭头方向垂直射出(升幅随距离40-96),C2在落点左上方
                       水平趋近笔画,S形弧线不折不窜;落点随card当前位 */
                    /* build328 与气泡本体同一轨迹函数(公式逐项同build307,
                       粒子落点=字形点/气泡落点=气泡中心,同拍同曲线) */
                    daSendCurve328(suckCur307.x, suckCur307.y, ex307, ey307,
                                   p2, mx, my, &x, &y);
                    taper244 = (t2 < 0)
                        ? (1 - 0.80 * p1)
                        : ((0.30 + 0.70 * p2) / (1 + 0.22 * daMinJerkDeriv274(t2) / 1.875));
                } else {
                    double t274 = (elapsed - _dots[i].delay) / _dur;
                    double p = daSmoother244(t274);
                    { double q274=1-p, ccx274=(_dots[i].sx+_dots[i].ex)/2+_dots[i].g, ccy274=(_dots[i].sy+_dots[i].ey)/2+_dots[i].b;
                      x = q274*q274*_dots[i].sx + 2*p*q274*ccx274 + p*p*_dots[i].ex;
                      y = q274*q274*_dots[i].sy + 2*p*q274*ccy274 + p*p*_dots[i].ey; }
                    taper244 = (0.70 + 0.30 * p) / (1 + 0.22 * daMinJerkDeriv274(t274) / 1.875); /* build274 同模型 */
                }
                double dr = (0.65 + (i % 3) * 0.20) * taper244; /* build243 粒子不显粗:直径1.3-2.1,细于快捷钮粒子 */
                CGPathAddEllipseInRect(path, NULL,
                    CGRectMake(x - dr, y - dr, dr * 2, dr * 2)); /* build243 card本地 */
            }
            [[_layers objectAtIndex:(NSUInteger)b] setPath:path];
            CGPathRelease(path);
        }
        [[_layers objectAtIndex:(NSUInteger)b] setOpacity:(float)(fade * 0.9)]; /* build243 细点不粗重 */
    }
    [CATransaction commit];
    if (elapsed >= total) { [self finish241]; return; }
    if (!_link273) /* CADisplayLink不可用才回退旧调度,不丢动画 */
        [self performSelector:@selector(tick241) withObject:nil afterDelay:1.0 / 120.0];
}
- (void)start241 {
    if (_finished332 || _started347) return; /* build347 重复start不叠第二条tick链/displayLink */
    _started347 = YES;
    /* build332 批次上限12:每批retain cell/card/顶层窗+720点,
       旧版无上限,后台暂停/displaylink停摆时批次与cell互等
       不释放。超限先finish最旧批次断环释放。 */
    while ([daParticleBatches241() count] >= 12)
        [[daParticleBatches241() objectAtIndex:0] finish241];
    [daParticleBatches241() addObject:self];
    Class linkCls273 = NSClassFromString(@"CADisplayLink");
    if (linkCls273) {
        _link273 = [[linkCls273 displayLinkWithTarget:self
                                            selector:@selector(tick241)] retain];
        if (_link273) {
            if ([_link273 respondsToSelector:@selector(setPreferredFramesPerSecond:)])
                [_link273 setPreferredFramesPerSecond:120];
            [_link273 addToRunLoop:[NSClassFromString(@"NSRunLoop")
                                        performSelector:@selector(mainRunLoop)]
                           forMode:@"kCFRunLoopCommonModes"];
        }
    }
    [self tick241]; /* 首帧同步绘制,后续帧系统调度 */
}
- (void)dealloc {
    /* build347 先断tick回调/displayLink再释放,回调不落半销毁批次 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [_link273 invalidate]; [_link273 release]; _link273 = nil;
    free(_dots); _dots = NULL;
    [_anchor release]; [_cell release]; [_msgId release]; [_theme241 release]; [_card307 release]; /* build307 */
    if (_topWin309) { [_topWin309 setHidden:YES]; [_topWin309 release]; } /* build309 */
    [_layers release]; [super dealloc];
}
@end
/* build332 提前释放绑本cell的粒子批次断环(batch retain cell+
   displaylink互retain):overlayToo=NO只清内嵌气泡批次,发送
   overlay批次保留待同身份configure续播;换身份时全清。 */
static void daFinishBatches332(DAMessageCell *cell, BOOL overlayToo) {
    NSArray *bs332 = [[daParticleBatches241() copy] autorelease];
    for (NSUInteger i = 0; i < [bs332 count]; i++) {
        DAParticleBatch241 *b332 = [bs332 objectAtIndex:i];
        if ([b332 cell332] == cell && (overlayToo || ![b332 isOverlay332]))
            [b332 finish241];
    }
}
/* build332 从waiters摘除某imageView释放静态强引用,空表删键 */
static void daPruneWaiter332(UIImageView *iv) {
    if (!iv) return;
    NSArray *keys332 = [[daThumbWaiters() allKeys] copy];
    for (NSUInteger i = 0; i < [keys332 count]; i++) {
        NSMutableArray *ws332 = [daThumbWaiters() objectForKey:[keys332 objectAtIndex:i]];
        [ws332 removeObject:iv];
        if (![ws332 count]) [daThumbWaiters() removeObjectForKey:[keys332 objectAtIndex:i]];
    }
    [keys332 release];
}
@implementation DAMessageCell
@synthesize model=_model, delegate=_delegate, thinkingExpanded=_thinkingExpanded, dark=_dark, themeGen241=_themeGen241;

- (UIButton *)pillBtn:(NSString *)t sel:(SEL)s {
    /* build171:气泡下操作行小字纯文字,无玻璃胶囊,颜色随系统主题 */
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:t forState:UIControlStateNormal];
    [[b titleLabel] setFont:[UIFont systemFontOfSize:12.0]];
    [b setBackgroundColor:[UIColor clearColor]];
    [b setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    [b addTarget:self action:s forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseId {
    self = [super initWithStyle:style reuseIdentifier:reuseId];
    if (self) {
        [self setSelectionStyle:UITableViewCellSelectionStyleNone];
        [self setBackgroundColor:[UIColor clearColor]];
        UIView *cv = [self contentView];
        [cv setBackgroundColor:[UIColor clearColor]];
        _card = [[UIView alloc] init];
        [cv addSubview:_card];
        _bubble = [[UILabel alloc] init]; [_bubble setNumberOfLines:0];
        [_bubble setFont:[UIFont systemFontOfSize:15.5]];
        [_card addSubview:_bubble];
        _thinkBtn = [[UIButton buttonWithType:UIButtonTypeSystem] retain];
        [[_thinkBtn titleLabel] setFont:[UIFont systemFontOfSize:13 weight:0.25]];
        [_thinkBtn setContentHorizontalAlignment:UIControlContentHorizontalAlignmentLeft];
        [_thinkBtn addTarget:self action:@selector(onThink) forControlEvents:UIControlEventTouchUpInside];
        [_card addSubview:_thinkBtn];
        _thinkBox = [[UIView alloc] init];
        [_card addSubview:_thinkBox];
        _thinkLabel = [[UILabel alloc] init]; [_thinkLabel setNumberOfLines:0];
        [_thinkLabel setFont:[UIFont systemFontOfSize:13]];
        [_thinkBox addSubview:_thinkLabel];
        _actions = [[UIView alloc] init]; [cv addSubview:_actions];
        _copyBtn = [[self pillBtn:@"复制" sel:@selector(onCopy)] retain];
        _speakBtn = [[self pillBtn:@"朗读" sel:@selector(onSpeak)] retain];
        /* build196 底排只保留复制/朗读/运行,赞/踩/重新生成砍掉不显示(六家统一) */
        _runBtn = [[self pillBtn:@"运行" sel:@selector(onRunBottom)] retain];
        _editBtn = [[self pillBtn:@"编辑重发" sel:@selector(onEdit)] retain];
        _retryBtn = [[self pillBtn:@"发送失败·点重试" sel:@selector(onRetry)] retain];
        [_retryBtn setTitleColor:[UIColor redColor] forState:UIControlStateNormal];
    /* build246 蓝边清border/tint/selected:cell选中态/玻璃tint不染气泡 */
    [self setSelectionStyle:UITableViewCellSelectionStyleNone];
    [self setSelectedBackgroundView:nil];
    [_card setTintColor:[UIColor clearColor]]; [_bubble setTintColor:[UIColor clearColor]];
    [[_card layer] setBorderWidth:0]; [[_card layer] setBorderColor:[[UIColor clearColor] CGColor]];
        [_actions addSubview:_copyBtn]; [_actions addSubview:_speakBtn];
        [_actions addSubview:_runBtn];
        [_actions addSubview:_editBtn];
        [_actions setUserInteractionEnabled:YES];
        [_actions addSubview:_retryBtn];
        _segHs = [[NSMutableArray alloc] init];
    _actWs = [[NSMutableArray alloc] init];
    _segmentViews = [[NSMutableArray alloc] init];
        _codeTexts = [[NSMutableArray alloc] init];
        _codeLangs = [[NSMutableArray alloc] init];
        _codeRunnable = [[NSMutableArray alloc] init];
        _sourceBtns = [[NSMutableArray alloc] init];
        _attachBtns = [[NSMutableArray alloc] init];
    _particleSegIdx236 = [[NSMutableArray alloc] init]; /* build236 */
    _particleClip241 = [[NSMutableArray alloc] init]; /* build241 */
    }
    return self;
}
+ (void)daTrimThumb277 { [daThumbCache() removeAllObjects]; [daThumbOrder332() removeAllObjects]; } /* build277/332 队列同步清 */
+ (void)daParticleReset245 { [daParticleShown243() removeAllObjects]; [daParticleShownOrder332() removeAllObjects]; } /* build332 */
+ (void)daParticleShift241:(double)dy {
    /* build243 粒子内嵌气泡card,键盘抬高气泡走到哪粒子跟到哪,
       不再平移window overlay点;保留入口兼容VC调用。 */
    (void)dy;
}
- (void)prepareForReuse {
    [super prepareForReuse];
    /* build332 复用清全:旧版只清动态段/旧文/缓存键,残留包括
       底排flash标题与restore定时、think标题/显隐、bubble富文本、
       accent/delegate、段模型、布局尺寸缓存、粒子批次(层摘了
       tick又插回)、附件图waiter强引用、动画completion回写。
       现逐项清,configure前不显旧文/旧图/旧底排。_model保留供
       发送overlay粒子认同身份续播,但_cfgKey置空+layout守卫
       使旧model不参与复用期布局;换身份configure时全清批次。 */
    daFinishBatches332(self, NO); /* 内嵌粒子断环释放,overlay待认身份 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(spawnTextParticlesRetry233) object:nil];
    NSArray *actBtns332 = [NSArray arrayWithObjects:_copyBtn, _speakBtn,
        _runBtn, _editBtn, _retryBtn, nil];
    for (NSUInteger i = 0; i < [actBtns332 count]; i++) {
        UIButton *b332 = [actBtns332 objectAtIndex:i];
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(restoreBtn:) object:b332];
        [[b332 layer] removeAllAnimations];
        [b332 setTransform:CGAffineTransformIdentity];
        [b332 setAlpha:1]; [b332 setHidden:YES]; /* 底排复用期全藏,configure再定 */
    }
    [_copyBtn setTitle:@"复制" forState:UIControlStateNormal];
    [_speakBtn setTitle:@"朗读" forState:UIControlStateNormal];
    [_runBtn setTitle:@"运行" forState:UIControlStateNormal];
    [_editBtn setTitle:@"编辑重发" forState:UIControlStateNormal];
    [_retryBtn setTitle:@"发送失败·点重试" forState:UIControlStateNormal];
    for (NSUInteger i = 0; i < [actBtns332 count] - 1; i++)
        [[actBtns332 objectAtIndex:i] setTitleColor:[UIColor secondaryLabelColor]
                                          forState:UIControlStateNormal];
    [_retryBtn setTitleColor:[UIColor redColor] forState:UIControlStateNormal];
    [[_card layer] removeAllAnimations];
    [[_actions layer] removeAllAnimations];
    [[_bubble layer] removeAllAnimations];
    [[_thinkBox layer] removeAllAnimations];
    [[[self contentView] layer] removeAllAnimations];
    [[_card layer] setShouldRasterize:NO];
    [_card setTransform:CGAffineTransformIdentity];
    [_actions setTransform:CGAffineTransformIdentity];
    [_bubble setTransform:CGAffineTransformIdentity];
    [_card setAlpha:1]; [_actions setAlpha:1]; _sendFlight238 = NO; [_card setTag:0];
    [self clearDynamic]; /* 段/来源/附件(含图令牌与waiter摘除) */
    [_segments release]; _segments = nil;
    [_bubble setText:nil]; [_bubble setAttributedText:nil];
    [_bubble setAlpha:1]; [_bubble setHidden:YES];
    [_thinkLabel setText:nil]; [_thinkLabel setAttributedText:nil];
    [_thinkLabel setAlpha:1];
    [_thinkBtn setTitle:nil forState:UIControlStateNormal];
    [_thinkBtn setHidden:YES]; [_thinkBox setHidden:YES];
    [_cfgKey release]; _cfgKey = nil;
    [_layKey release]; _layKey = nil; _layW = 0;
    [_segHs removeAllObjects]; [_actWs removeAllObjects]; _srcBtnW = 0;
    _bubbleSize = CGSizeZero; _thinkSize = CGSizeZero; _thinkGlassSize335 = CGSizeZero; /* build335 */
    [_accent release]; _accent = nil;
    _delegate = nil; /* VC每次dequeue重设,复用期旧delegate不收点按 */
    _thinkingExpanded = NO; _dark = NO; _themeChanged287 = NO;
    [self setSelected:NO]; [self setHighlighted:NO];
    _cardW242 = 0; _particlePending = NO; _particleThink236 = NO;
    [_particleSegIdx236 removeAllObjects];
    [_particleMsgId release]; _particleMsgId = nil;
    [_particleClip241 removeAllObjects]; _particleSameMsg241 = NO;
    _particleActiveUntil241 = 0; _lastParticleAt = 0; /* 节流不压新条粒子 */
    /* build331 copy泄漏:快照copy用完release(原两处copy永不放) */
    { NSArray *svs331 = [[_card subviews] copy];
      for (UIView *sv in svs331)
          if ([sv tag] == 23301 || [sv tag] == 23601) [sv removeFromSuperview];
      [svs331 release]; }
    { NSArray *sls331 = [[[_card layer] sublayers] copy];
      for (CALayer *sl in sls331)
          if ([[sl name] isEqualToString:@"particle233"] ||
              [[sl name] isEqualToString:@"particle241"]) [sl removeFromSuperlayer];
      [sls331 release]; } /* build243 内嵌粒子复用清 */
    /* 玻璃垫层恢复可见待configure重申;正文/思考已在上方藏好,
       不再无差别setHidden:NO把旧思考盒亮出来 */
    for (UIView *sv in [_card subviews])
        if ([sv tag] == 987001) [sv setHidden:NO];
}
- (void)dealloc {
    /* build332 定时perform强引用self,析构前取消防回调落空对象 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self]; /* build347 */
    /* build347 粒子批次环由finish241/prepareForReuse断,dealloc内不finish防MRC计数下溢 */
    for (NSUInteger i347 = 0; i347 < [_attachBtns count]; i347++) {
        UIView *av347 = [[_attachBtns objectAtIndex:i347] viewWithTag:2971];
        if ([av347 isKindOfClass:[UIImageView class]])
            daPruneWaiter332((UIImageView *)av347); /* build347 摘缩略图等待者 */
    }
    [_model release]; [_accent release]; [_card release]; [_bubble release];
    [_thinkBtn release]; [_thinkBox release]; [_thinkLabel release]; [_actions release];
    [_copyBtn release]; [_speakBtn release];
    [_runBtn release]; [_editBtn release]; [_retryBtn release]; [_cfgKey release];
    [_segmentViews release]; [_codeTexts release]; [_codeLangs release]; [_codeRunnable release]; [_segments release];
    [_sourceBtns release]; [_attachBtns release];
    [_segHs release]; [_actWs release]; [_layKey release]; [_particleMsgId release]; [_particleSegIdx236 release]; [_particleClip241 release];
    [super dealloc];
}
- (UIColor *)fg {
    /* build252 深色:主题色向白混78%(同DAMarkdown),不再深底深字 */
    if (_accent && !_dark) return _accent;
    if (_dark) {
        if (_accent) {
            CGFloat r=0,g=0,b=0,a=1;
            BOOL ok = daGetRGBA347(_accent, &r, &g, &b, &a); /* build347 */
            if (ok) return [UIColor colorWithRed:r+(1-r)*0.78 green:g+(1-g)*0.78 blue:b+(1-b)*0.78 alpha:1];
        }
        return [UIColor colorWithRed:0.93 green:0.93 blue:0.95 alpha:1];
    }
    return [UIColor colorWithRed:0.11 green:0.14 blue:0.20 alpha:1];
}
- (UIColor *)muted {
    if (_dark) return [UIColor colorWithRed:0.72 green:0.74 blue:0.78 alpha:1]; /* build252 深色次级字提亮 */
    if (_accent) return _accent;
    return [UIColor colorWithRed:0.42 green:0.46 blue:0.52 alpha:1];
}
+ (UIFont *)codeFont { UIFont *f = [UIFont fontWithName:@"Menlo" size:13];
    return f ? f : [UIFont systemFontOfSize:13]; }
+ (NSAttributedString *)codeAttributedText:(NSString *)text fg:(UIColor *)fg {
    NSString *src = [text length] ? text : @" ";
    src = [src stringByReplacingOccurrencesOfString:@"\t" withString:@"    "];
    NSArray *lines = [src componentsSeparatedByString:@"\n"];
    NSInteger common = -1;
    for (NSUInteger i = 0; i < [lines count]; i++) {
        NSString *ln = [lines objectAtIndex:i];
        if (![[ln stringByTrimmingCharactersInSet:
                [NSCharacterSet whitespaceCharacterSet]] length]) continue;
        NSInteger sp = 0;
        while (sp < (NSInteger)[ln length] && [ln characterAtIndex:(NSUInteger)sp] == ' ') sp++;
        if (common < 0 || sp < common) common = sp;
    }
    if (common < 0) common = 0;
    CGFloat charW = 7.8;
    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] initWithString:@""];
    for (NSUInteger i = 0; i < [lines count]; i++) {
        NSString *ln = [lines objectAtIndex:i];
        if (common > 0 && (NSInteger)[ln length] >= common)
            ln = [ln substringFromIndex:(NSUInteger)common];
        NSInteger sp = 0;
        while (sp < (NSInteger)[ln length] && [ln characterAtIndex:(NSUInteger)sp] == ' ') sp++;
        NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
        [ps setFirstLineHeadIndent:0];
        [ps setHeadIndent:sp * charW];
        [ps setLineBreakMode:1];
        [ps setLineSpacing:2];
        NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
        [attrs setObject:[self codeFont] forKey:NSFontAttributeName];
        [attrs setObject:fg forKey:NSForegroundColorAttributeName];
        [attrs setObject:ps forKey:NSParagraphStyleAttributeName];
        [ps release];
        NSString *piece = i + 1 < [lines count] ? [ln stringByAppendingString:@"\n"] : ln;
        if (![piece length]) piece = @"\n";
        NSAttributedString *seg = [[NSAttributedString alloc] initWithString:piece attributes:attrs];
        [out appendAttributedString:seg]; [seg release];
    }
    return [out autorelease];
}
+ (CGFloat)segmentHeight:(NSDictionary *)seg width:(CGFloat)inner owner:(NSString *)owner332 { /* build332 owner=provider|cid */
    /* build312 长回复每tick重活:逐字tick内同段同宽被测高约4次
       (高度/粒子clip新旧/布局),每次render+boundingRect整段
       排版O(n);二分测宽再叠11次。段高按类型+文哈希+长+宽
       缓存,同tick只真测一次,旧段跨tick命中。 */
    static NSMutableDictionary *segHCache312 = nil;
    if (!segHCache312) segHCache312 = [[NSMutableDictionary alloc] init];
    static NSMutableArray *segHOrder332 = nil;
    if (!segHOrder332) segHOrder332 = [[NSMutableArray alloc] init];
    NSString *text = [seg objectForKey:@"text"];
    /* build332 键含provider|cid:同文哈希跨AI/跨对话不共用段高 */
    NSString *sk312 = [NSString stringWithFormat:@"%@|%@|%lu|%lu|%.0f",
        owner332 ?: @"", [seg objectForKey:@"type"] ?: @"",
        (unsigned long)[text hash], (unsigned long)[text length], inner];
    NSNumber *hit312 = [segHCache312 objectForKey:sk312];
    if (hit312) return [hit312 doubleValue];
    CGFloat h312;
    if ([[seg objectForKey:@"type"] isEqualToString:@"code"]) {
        UIColor *fg = [UIColor colorWithRed:0.12 green:0.16 blue:0.22 alpha:1];
        CGFloat h = [DAMarkdown heightFor:[self codeAttributedText:text fg:fg]
                                    width:inner - 24];
        h312 = 30 + h + 14;
    } else {
        h312 = [DAMarkdown heightFor:[DAMarkdown render:text baseSize:15.5 dark:NO] width:inner];
    }
    daCachePut332(segHCache312, segHOrder332, sk312,
                  [NSNumber numberWithDouble:h312], 800); /* build332 逐条淘汰旧占位 */
    return h312;
}
/* build242 助手气泡跟随字体自适应宽度,不占满88%:在最大宽下先测
   总高,再二分找保持同高(同换行行数)的最小内宽,气泡贴最长行收窄;
   长文仍到88%上限。思考展开/代码/来源/附件给最小宽防挤压控件。
   高度与布局共用此宽,行高与卡高一致不裁字。 */
+ (CGFloat)assistantVarHeight242:(DAMessage *)m cardInner:(CGFloat)ci expanded:(BOOL)exp {
    CGFloat h = 0;
    if ([m.thinking length] && exp) {
        UILabel *tmp = [[UILabel alloc] init];
        [tmp setNumberOfLines:0]; [tmp setFont:[UIFont systemFontOfSize:13]];
        [tmp setText:m.thinking];
        h += [tmp sizeThatFits:CGSizeMake(ci - 24 > 8 ? ci - 24 : 8, CGFLOAT_MAX)].height;
        [tmp release];
    }
    NSArray *segs = [DAMarkdown segmentsFor:m.content];
    for (NSUInteger i = 0; i < [segs count]; i++)
        h += [self segmentHeight:[segs objectAtIndex:i] width:ci owner:daOwner332(m)]; /* build332 */
    return h;
}
+ (CGFloat)assistantCardWidth242:(DAMessage *)m width:(CGFloat)w expanded:(BOOL)exp {
    if (!m || w < 1) return w > 44 ? 44 : w; /* build319 空模型/空宽安全返回 */
    static NSMutableDictionary *cache242 = nil;
    if (!cache242) cache242 = [[NSMutableDictionary alloc] init];
    static NSMutableArray *cacheOrder332 = nil;
    if (!cacheOrder332) cacheOrder332 = [[NSMutableArray alloc] init];
    static NSMutableDictionary *mono243 = nil;
    if (!mono243) mono243 = [[NSMutableDictionary alloc] init];
    static NSMutableArray *monoOrder332 = nil;
    if (!monoOrder332) monoOrder332 = [[NSMutableArray alloc] init];
    /* build312 长回复每tick重活二:宽度缓存键含内容哈希+长,逐字
       每tick必miss,未缓存路二分10轮+目标高共11次整段测高。
       同条宽度只增不减(build243),已到88%上限后恒定——到顶
       直接复用,不再二分;长回复显到约150字后每tick零测宽。 */
    if ([m.messageId length]) {
        CGFloat cap312 = w - DA_PAD * 2;
        if (cap312 > w * 0.88) cap312 = w * 0.88;
        /* build321 宽度忽宽忽窄根因:mono键含正文前48字哈希,逐字期
           前48字每tick都变=键每tick换新,单调宽记录永远对不上,
           宽度回落到当tick贴字宽(日志88/121/128/173与383交替)。
           键只认messageId;内容变短靠len守卫重置,不串宽。 */
        /* build331 mono键含provider+cid:同messageId跨AI/跨对话不串宽 */
        NSString *mk312 = [NSString stringWithFormat:@"%@|%@|%@",
            m.providerId ?: @"", m.conversationId ?: @"", m.messageId];
        /* build319 闪退根因(sig11,豆包长回复流式):pv312是mono243
           借用指针,同键setObject替换时旧数组被字典release至dealloc,
           随后return再读pv312=use-after-free。先把值取到局部变量
           (NSNumber也retain保活)再替换,替换后只用局部值。 */
        NSArray *pv312 = [[mono243 objectForKey:mk312] retain];
        NSUInteger len312 = [m.content length] + [m.thinking length];
        if (pv312 && [pv312 count] >= 3 &&
            [[pv312 objectAtIndex:0] doubleValue] >= cap312 - 0.5 &&
            len312 >= [[pv312 objectAtIndex:1] unsignedIntegerValue] &&
            ([[pv312 objectAtIndex:2] doubleValue] - w < 1 &&
             w - [[pv312 objectAtIndex:2] doubleValue] < 1)) {
            NSNumber *keepW319 = [[pv312 objectAtIndex:0] retain];
            daCachePut332(mono243, monoOrder332, mk312,
                [NSArray arrayWithObjects:keepW319,
                    [NSNumber numberWithUnsignedInteger:len312],
                    [NSNumber numberWithDouble:w], nil], 400); /* build332 */
            CGFloat retW319 = [keepW319 doubleValue];
            [keepW319 release]; [pv312 release];
            return retW319;
        }
        [pv312 release];
    }
    /* build325 DeepSeek新算法(用户令:算法实现不用固定参数):
       帧预算 v_max=W/120(屏宽x帧周期),单帧宽度增量上限由此推导。
       锁宽由文本度量判定:fitW为已显文本贴字宽,全量长L>已显S时
       外推 w_inf=fitW*L/S(同字宽密度),w_inf>=w_max则锁上限宽;
       整段到达(S>=L)直接最终宽。无字数阈值魔数。 */
    CGFloat cap322 = w - DA_PAD * 2;
    if (cap322 > w * 0.88) cap322 = w * 0.88; /* 0.88设计比例 */
    CGFloat vMax325 = w / 120.0; /* 帧预算:屏宽/帧率 */
    /* build332 宽键含provider|cid+附件kind+searchInfo:旧键只有
       附件/来源计数,同计数不同kind(纯图240/文件272)或跨AI
       同文会串宽 */
    NSUInteger attKind332 = 0;
    for (NSUInteger ai332 = 0; ai332 < [m.attachments count]; ai332++) {
        id ad332 = [m.attachments objectAtIndex:ai332];
        if ([ad332 isKindOfClass:[NSDictionary class]])
            attKind332 = attKind332 * 131 + [[ad332 objectForKey:@"kind"] hash];
    }
    NSString *ck242 = [NSString stringWithFormat:@"%@|%lu|%lu|%lu|%lu|%.0f|%d|%lu|%lu|%lu|%lu",
        daOwner332(m),
        (unsigned long)[m.content hash], (unsigned long)[m.content length],
        (unsigned long)[m.thinking hash], (unsigned long)[m.thinking length],
        w, exp ? 1 : 0, (unsigned long)[m.sources count],
        (unsigned long)[m.attachments count], (unsigned long)attKind332,
        (unsigned long)[m.searchInfo length]];
    NSNumber *hit242 = [cache242 objectForKey:ck242];
    CGFloat fitW325 = hit242 ? [hit242 doubleValue]
        : [self assistantCardWidthUncached242:m width:w expanded:exp];
    if (!hit242)
        daCachePut332(cache242, cacheOrder332, ck242,
                      [NSNumber numberWithDouble:fitW325], 600); /* build332 */
    CGFloat result242 = fitW325;
    NSInteger shownS325 = (NSInteger)[m.content length];
    NSInteger fullL325 = m.fullLen322;
    if ((NSInteger)[m.thinking length] > fullL325 && shownS325 == 0)
        fullL325 = (NSInteger)[m.thinking length];
    if (![m.attachments count] && fullL325 > shownS325 && shownS325 > 0) {
        CGFloat wInf325 = fitW325 * (CGFloat)fullL325 / (CGFloat)shownS325;
        if (wInf325 >= cap322) result242 = cap322; /* 外推达上限:锁宽 */
    }
    if (result242 > cap322) result242 = cap322;
    if ([m.messageId length]) {
        /* build326 宽度卡窄根因(DeepSeek截图气泡99/387竖长排):
           325每帧放行门每次调用都刷新时间戳,行高/布局/clip多路
           高频调用使时间差恒<半帧,放行永不发生,curWidth冻在
           起步小宽。改:目标宽由全量文本度量直接定(result242),
           视觉宽按时间插值 w(t)=startW+速率*(t-startAt),
           速率=v_max*帧率=W pt/s(帧预算推导),调用次数无关;
           目标变时从当前插值宽重定向。终局(全量<=已显=
           DONE/历史/整段到达)直达目标宽不插值。 */
        NSString *monoKey245 = [NSString stringWithFormat:@"%@|%@|%@", /* build331 */
            m.providerId ?: @"", m.conversationId ?: @"", m.messageId];
        NSArray *prev243 = [[mono243 objectForKey:monoKey245] retain];
        NSUInteger len243 = [m.content length] + [m.thinking length];
        double now322 = [[NSDate date] timeIntervalSince1970];
        CGFloat target326 = result242;
        CGFloat startW326 = target326, curW326 = target326;
        double startAt326 = now322;
        BOOL done326 = fullL325 <= shownS325;
        if (prev243 && [prev243 count] >= 3 &&
            ([[prev243 objectAtIndex:2] doubleValue] - w < 1 && w - [[prev243 objectAtIndex:2] doubleValue] < 1) &&
            len243 >= [[prev243 objectAtIndex:1] unsignedIntegerValue]) {
            CGFloat prevW322 = [[prev243 objectAtIndex:0] doubleValue];
            if (target326 < prevW322) target326 = prevW322; /* 只增不减 */
            if (!done326 && [prev243 count] >= 7) {
                CGFloat pTarget326 = [[prev243 objectAtIndex:4] doubleValue];
                CGFloat pStartW326 = [[prev243 objectAtIndex:5] doubleValue];
                double pStartAt326 = [[prev243 objectAtIndex:6] doubleValue];
                CGFloat interp326 = pStartW326 + (CGFloat)((now322 - pStartAt326) * w);
                if (interp326 > pTarget326) interp326 = pTarget326;
                if (interp326 < prevW322) interp326 = prevW322;
                if (target326 > pTarget326 + vMax325) {
                    startW326 = interp326; startAt326 = now322;
                    curW326 = interp326;
                } else {
                    startW326 = pStartW326; startAt326 = pStartAt326;
                    curW326 = interp326 < target326 ? interp326 : target326;
                }
            } else if (!done326) {
                startW326 = prevW322; startAt326 = now322;
                curW326 = prevW322 < target326 ? prevW322 : target326;
            }
        }
        result242 = done326 ? target326 : curW326;
        daCachePut332(mono243, monoOrder332, monoKey245,
            [NSArray arrayWithObjects:
            [NSNumber numberWithDouble:result242],
            [NSNumber numberWithUnsignedInteger:len243],
            [NSNumber numberWithDouble:w],
            [NSNumber numberWithDouble:now322],
            [NSNumber numberWithDouble:target326],
            [NSNumber numberWithDouble:startW326],
            [NSNumber numberWithDouble:startAt326], nil], 400); /* build332 逐条淘汰,不整表清丢流式mono */
        [prev243 release];
    }
    return result242;
}
+ (CGFloat)assistantCardWidthUncached242:(DAMessage *)m width:(CGFloat)w expanded:(BOOL)exp {
    CGFloat maxInner = w - DA_PAD * 2;
    if (maxInner > w * 0.88) maxInner = w * 0.88; /* 上限仍88%不贴边 */
    CGFloat maxCI = maxInner - DA_CARD_PAD * 2;
    if (maxCI < 44) return maxInner > 44 ? maxInner : 44;
    CGFloat minCI = 36; /* 短回复贴字,下限防玻璃圆角挤字 */
    if ([m.thinking length] && minCI < 92) minCI = 92; /* ▸深度思考钮 */
    if (([m.sources count] || [m.searchInfo length]) && minCI < 130) minCI = 130; /* 来源胶囊 */
    if ([m.attachments count]) {
        BOOL allImg297 = YES;
        for (NSUInteger ai297 = 0; ai297 < [m.attachments count]; ai297++) {
            id ad297 = [m.attachments objectAtIndex:ai297];
            if (![ad297 isKindOfClass:[NSDictionary class]] ||
                ![[ad297 objectForKey:@"kind"] isEqualToString:@"image"]) allImg297 = NO;
        }
        CGFloat need297 = allImg297 ? DA_IMG_W297 : 272; /* build297 纯图240宽 */
        if (minCI < need297) minCI = need297;
    }
    NSArray *segs = [DAMarkdown segmentsFor:m.content];
    for (NSUInteger i = 0; i < [segs count]; i++)
        if ([[[segs objectAtIndex:i] objectForKey:@"type"] isEqualToString:@"code"] && minCI < 196)
            minCI = 196; /* 代码头复制/下载/运行钮 */
    if (minCI > maxCI) minCI = maxCI;
    if (![segs count] && ![m.thinking length] && ![m.attachments count]
        && ![m.sources count] && ![m.searchInfo length])
        return minCI + DA_CARD_PAD * 2; /* 空/生成中不占满 */
    CGFloat target = [self assistantVarHeight242:m cardInner:maxCI expanded:exp];
    CGFloat lo = minCI, hi = maxCI;
    int itMax312 = [m.content length] > 300 ? 7 : 10; /* build312 长文测宽精度2pt足够,少3次整段测高 */
    for (int it = 0; it < itMax312; it++) {
        CGFloat mid = (lo + hi) / 2;
        if ([self assistantVarHeight242:m cardInner:mid expanded:exp] <= target + 0.5) hi = mid;
        else lo = mid;
    }
    CGFloat ci = hi + 2; /* +2防取整临界多换一行裁字 */
    if (ci > maxCI) ci = maxCI;
    if (ci < minCI) ci = minCI;
    /* build325 宽量化台阶=帧预算v_max=W/120,非固定8pt */
    CGFloat qw321 = ci + DA_CARD_PAD * 2;
    CGFloat vQ325 = w / 120.0;
    qw321 = (CGFloat)(((NSInteger)(qw321 / vQ325) + 1) * vQ325);
    CGFloat capQ321 = maxInner;
    if (qw321 > capQ321) qw321 = capQ321;
    return qw321;
}
- (void)clearDynamic {
    for (NSUInteger i = 0; i < [_segmentViews count]; i++) {
        UIView *sv332 = [_segmentViews objectAtIndex:i];
        if ([sv332 isKindOfClass:[UITextView class]]) {
            [(UITextView *)sv332 setDelegate:nil]; /* build332 断回调指回cell */
            [(UITextView *)sv332 setAttributedText:nil];
        }
        [sv332 removeFromSuperview];
    }
    [_segmentViews removeAllObjects]; [_codeTexts removeAllObjects]; [_codeLangs removeAllObjects]; [_codeRunnable removeAllObjects];
    for (NSUInteger i = 0; i < [_sourceBtns count]; i++)
        [[_sourceBtns objectAtIndex:i] removeFromSuperview];
    [_sourceBtns removeAllObjects];
    for (NSUInteger i = 0; i < [_attachBtns count]; i++) {
        UIButton *ab332 = [_attachBtns objectAtIndex:i];
        /* build332 图清令牌+摘waiter:异步完成不把旧图上到已拆
           视图,静态waiters不再强引用旧imageView */
        UIImageView *iv332 = (UIImageView *)[ab332 viewWithTag:2971];
        if (iv332) {
            [[iv332 layer] setName:nil]; [iv332 setImage:nil];
            daPruneWaiter332(iv332);
        }
        [ab332 removeFromSuperview];
    }
    [_attachBtns removeAllObjects];
}
- (void)rebuildSegments {
    /* build232 文字出现动画:旧版每轮流式刮取clearDynamic整段拆建,
       文字一会闪几个字。现文本段视图复用:未变段不动,变化/新增段
       淡入上浮,粒子在layout后汇聚到末段最终成字。来源/附件照常重建。 */
    NSArray *oldViews232 = [[_segmentViews copy] autorelease];
    NSArray *oldSegs232 = [[_segments retain] autorelease];
    for (NSUInteger i = 0; i < [_sourceBtns count]; i++)
        [[_sourceBtns objectAtIndex:i] removeFromSuperview];
    [_sourceBtns removeAllObjects];
    for (NSUInteger i = 0; i < [_attachBtns count]; i++) {
        UIButton *ab332 = [_attachBtns objectAtIndex:i];
        UIImageView *iv332 = (UIImageView *)[ab332 viewWithTag:2971];
        if (iv332) { [[iv332 layer] setName:nil]; [iv332 setImage:nil];
                     daPruneWaiter332(iv332); } /* build332 同clearDynamic */
        [ab332 removeFromSuperview];
    }
    [_attachBtns removeAllObjects];
    [_segmentViews removeAllObjects];
    [_codeTexts removeAllObjects]; [_codeLangs removeAllObjects]; [_codeRunnable removeAllObjects];
    [_segments release];
    _segments = [[DAMarkdown segmentsFor:_model.content] retain];
    [_particleSegIdx236 removeAllObjects]; /* build236 本轮新变段重新登记 */
    [_particleClip241 removeAllObjects]; /* build241 新增range登记 */
    for (NSUInteger i = 0; i < [_segments count]; i++) {
        NSDictionary *seg = [_segments objectAtIndex:i];
        NSString *text = [seg objectForKey:@"text"];
        if ([[seg objectForKey:@"type"] isEqualToString:@"code"]) {
            /* build337 代码块reveal不整段重建:同位旧code box复用
               (玻璃/tv不重建),只更新变化的富文本与头钮;旧版每
               reveal tick新建box+glass+tv+整段codeAttributedText,
               长代码完成时刻主线程饱和。 */
            UIView *box = nil; BOOL boxReused337 = NO;
            if (i < [oldViews232 count] && i < [oldSegs232 count] &&
                [[[oldSegs232 objectAtIndex:i] objectForKey:@"type"]
                    isEqualToString:@"code"]) {
                UIView *ov337 = [oldViews232 objectAtIndex:i];
                if (![ov337 isKindOfClass:[UITextView class]] &&
                    [ov337 viewWithTag:1003]) {
                    box = ov337; boxReused337 = YES;
                }
            }
            if (!box) {
                box = [[UIView alloc] init];
                daHostApplyGlass(box, 14.0);
            }
            NSString *lang = [seg objectForKey:@"lang"];
            /* build337 lang缺失内容推断:首512字含文档头即可运行 */
            { NSString *low337 = [[text lowercaseString]
                  substringToIndex:([text length] < 512 ? [text length] : 512)];
              if ([low337 rangeOfString:@"<!doctype"].location != NSNotFound ||
                  [low337 rangeOfString:@"<html"].location != NSNotFound)
                  lang = @"html";
              else if ([low337 rangeOfString:@"<svg"].location != NSNotFound)
                  lang = @"svg"; }
            UILabel *head = (UILabel *)[box viewWithTag:1001];
            if (!head) {
                head = [[UILabel alloc] init]; [head setTag:1001];
                [head setFont:[UIFont systemFontOfSize:12 weight:0.3]];
                [box addSubview:head]; [head release];
            }
            [head setText:[lang length] ? lang : @"code"];
            [head setTextColor:_accent ? _accent : [self muted]];
            BOOL runnable = [[seg objectForKey:@"runnable"] isEqualToString:@"1"]
                || [lang isEqualToString:@"html"] || [lang isEqualToString:@"htm"]
                || [lang isEqualToString:@"svg"] || [lang isEqualToString:@"xml"]
                || [lang isEqualToString:@"python"] || [lang isEqualToString:@"py"]
                || [lang isEqualToString:@"js"] || [lang isEqualToString:@"javascript"]; /* build348 */
            [_codeTexts addObject:text];
            [_codeRunnable addObject:[NSNumber numberWithBool:runnable]];
            [_codeLangs addObject:[lang length] ? lang : @"code"];
            NSInteger cidx = (NSInteger)[_codeTexts count] - 1;
            /* build352 空胶囊残留:复用/新建都摘旧头钮(复制/运行壳),只留下载 */
            for (UIView *sub337 in [[[box subviews] copy] autorelease])
                if ([sub337 tag] >= 2000) [sub337 removeFromSuperview];
            /* build350 上面复制/运行与底排重复去掉,只留下载;下面运行正常 */
            NSArray *titles = [NSArray arrayWithObjects:@"下载", nil];
            for (NSUInteger bi = 0; bi < [titles count]; bi++) {
                UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
                [b setTitle:[titles objectAtIndex:bi] forState:UIControlStateNormal];
                [[b titleLabel] setFont:[UIFont systemFontOfSize:12 weight:0.2]];
                [b setTitleColor:[self muted] forState:UIControlStateNormal];
                SEL act = @selector(onDownloadCode:); /* build350 */
                [b addTarget:self action:act forControlEvents:UIControlEventTouchUpInside];
                [b setTag:(NSInteger)3000 + cidx]; /* build350 下载钮tag恒3000段 */
                [box addSubview:b];
            }
            UITextView *tv = boxReused337
                ? (UITextView *)[box viewWithTag:1003] : nil;
            BOOL codeTextChanged337 = !(i < [oldSegs232 count] &&
                [[[oldSegs232 objectAtIndex:i] objectForKey:@"text"]
                    isEqualToString:text]);
            if (!tv) {
                tv = [[UITextView alloc] init]; [tv setTag:1003];
                [tv setInputAccessoryView:nil]; /* build314 代码段文本视图无表单条 */
                [tv setEditable:NO]; [tv setSelectable:YES]; [tv setScrollEnabled:NO];
                [tv setBackgroundColor:[UIColor clearColor]];
                [tv setFont:[DAMessageCell codeFont]];
                [tv setTextContainerInset:UIEdgeInsetsMake(4, 8, 4, 8)];
                [[tv textContainer] setLineFragmentPadding:0];
                [box addSubview:tv]; [tv release];
            }
            [tv setTextColor:[self fg]];
            /* build337 未变不重算整段富文本 */
            if (codeTextChanged337 || _themeChanged287)
                [tv setAttributedText:[DAMessageCell codeAttributedText:text fg:[self fg]]];
            BOOL codeChanged236 = !(i < [oldSegs232 count] &&
                [[[oldSegs232 objectAtIndex:i] objectForKey:@"type"] isEqualToString:@"code"] &&
                [[[oldSegs232 objectAtIndex:i] objectForKey:@"text"] isEqualToString:text]);
            if (_particlePending && codeChanged236 && !_particleSameMsg241) { /* build321 代码同条增长同理不叠粒子防双层 */
                [_particleSegIdx236 addObject:[NSNumber numberWithInteger:(NSInteger)i]];
                /* build241 只采新增range:同条增长只取底部新增高+一行重叠,
                   整段到达/换条取全段(上限240);真字近隐0.04不全藏 */
                { CGFloat bw242 = [[self contentView] bounds].size.width; CGFloat cw241 = bw242 > 0 ? [DAMessageCell assistantCardWidth242:_model width:bw242 expanded:_thinkingExpanded] - DA_CARD_PAD * 2 : 240; /* build242 粒子clip按贴字宽 */
                  CGFloat nh241 = [DAMessageCell segmentHeight:seg width:cw241 owner:daOwner332(_model)];
                  CGFloat oh241 = (_particleSameMsg241 && i < [oldSegs232 count])
                      ? [DAMessageCell segmentHeight:[oldSegs232 objectAtIndex:i] width:cw241 owner:daOwner332(_model)] : 0;
                  CGFloat ch241 = oh241 > 0 ? (nh241 - oh241 + 30) : nh241;
                  if (ch241 < 36) ch241 = 36; if (ch241 > 240) ch241 = 240;
                  if (ch241 > nh241) ch241 = nh241;
                  [_particleClip241 addObject:[NSString stringWithFormat:@"%lu:%.1f:%.1f",
                      (unsigned long)i, nh241 - ch241, ch241]]; }
                /* build311 同条增长不整段近隐:旧版每tick(18ms)把整段
                   alpha打到0.04等粒子(节流0.26s)淡入,旧文跟着闪=
                   接收不流畅/重影。只首现近隐成字,增长期真字常显,
                   粒子只在新增range成字。 */
                [box setAlpha:_particleSameMsg241 ? 1 : 0.04];
            } else [box setAlpha:1];
            if (!boxReused337) { [_card addSubview:box]; [box release]; }
            else if ([box superview] != _card) [_card addSubview:box];
            [_segmentViews addObject:box]; /* build337 复用box所有权归_card/_segmentViews */
        } else {
            /* UITextView:Markdown 链接可点(NSLinkAttributeName) */
            UITextView *tv = nil; BOOL reused232 = NO, changed232 = YES;
            if (i < [oldViews232 count] && i < [oldSegs232 count] &&
                [[oldViews232 objectAtIndex:i] isKindOfClass:[UITextView class]] &&
                ![[[oldSegs232 objectAtIndex:i] objectForKey:@"type"] isEqualToString:@"code"]) {
                tv = [oldViews232 objectAtIndex:i]; reused232 = YES;
                changed232 = ![[[oldSegs232 objectAtIndex:i] objectForKey:@"text"] isEqualToString:text];
            }
            if (!tv) {
                tv = [[UITextView alloc] init];
                [tv setInputAccessoryView:nil]; /* build314 正文段文本视图无表单条 */
                [tv setEditable:NO]; [tv setSelectable:YES]; [tv setScrollEnabled:NO];
                [tv setBackgroundColor:[UIColor clearColor]];
                [tv setTextContainerInset:UIEdgeInsetsZero];
                [[tv textContainer] setLineFragmentPadding:0];
                [tv setDelegate:self];
            }
            if (changed232 || _themeChanged287) { /* build287 换主题未变段也重染,不留旧色 */
                [tv setAttributedText:[DAMarkdown render:text baseSize:15.5 dark:_dark]];
                if (_particlePending && changed232 && !_particleSameMsg241) { /* build321 同条增长真字常显(alpha1)+粒子同屏=双层叠印重影;增长期不叠粒子,首现才粒子成字 */
                    [_particleSegIdx236 addObject:[NSNumber numberWithInteger:(NSInteger)i]];
                    { CGFloat bw242 = [[self contentView] bounds].size.width; CGFloat cw241 = bw242 > 0 ? [DAMessageCell assistantCardWidth242:_model width:bw242 expanded:_thinkingExpanded] - DA_CARD_PAD * 2 : 240; /* build242 粒子clip按贴字宽 */
                      CGFloat nh241 = [DAMessageCell segmentHeight:seg width:cw241 owner:daOwner332(_model)];
                      CGFloat oh241 = (_particleSameMsg241 && i < [oldSegs232 count])
                          ? [DAMessageCell segmentHeight:[oldSegs232 objectAtIndex:i] width:cw241 owner:daOwner332(_model)] : 0;
                      CGFloat ch241 = oh241 > 0 ? (nh241 - oh241 + 30) : nh241;
                      if (ch241 < 36) ch241 = 36; if (ch241 > 240) ch241 = 240;
                      if (ch241 > nh241) ch241 = nh241;
                      [_particleClip241 addObject:[NSString stringWithFormat:@"%lu:%.1f:%.1f",
                          (unsigned long)i, nh241 - ch241, ch241]]; }
                    [tv setAlpha:_particleSameMsg241 ? 1 : 0.04]; /* build311 同上,增长不整段近隐闪烁 */
                    [tv setTransform:CGAffineTransformIdentity];
                } else { [tv setAlpha:1]; [tv setTransform:CGAffineTransformIdentity]; }
            } else if (_particlePending) {
                [tv setAlpha:1]; [tv setTransform:CGAffineTransformIdentity];
            }
            if (_accent) [tv setTintColor:_accent];
            if (!reused232) { [_card addSubview:tv]; [tv release]; }
            [_segmentViews addObject:tv];
        }
    }
    for (NSUInteger i = 0; i < [oldViews232 count]; i++) {
        UIView *ov = [oldViews232 objectAtIndex:i];
        if (![_segmentViews containsObject:ov]) {
            if ([ov isKindOfClass:[UITextView class]]) {
                [(UITextView *)ov setDelegate:nil]; /* build332 */
                [(UITextView *)ov setAttributedText:nil];
            }
            [ov removeFromSuperview];
        }
    }
    /* build182 来源像网页版:气泡下「N 个网页」胶囊(站点首字+数量),
       点开搜索结果弹窗,不再逐条域名按钮占满气泡 */
    if ([_model.searchInfo length] || [_model.sources count]) {
        NSInteger n = (NSInteger)[_model.sources count];
        NSInteger sn = 0; BOOL inNum = NO;
        NSString *si = _model.searchInfo ? _model.searchInfo : @"";
        for (NSUInteger ci = 0; ci < [si length]; ci++) {
            unsigned short ch = [si characterAtIndex:ci];
            if (ch >= '0' && ch <= '9') { sn = sn * 10 + (ch - '0'); inNum = YES; }
            else if (inNum) break;
        }
        if (sn > n) n = sn;
        NSMutableString *marks = [NSMutableString string];
        for (NSUInteger i = 0; i < [_model.sources count] && i < 4; i++) {
            DASource *s0 = [_model.sources objectAtIndex:i];
            NSString *nm = [s0.site length] ? s0.site : s0.title;
            if ([nm length]) [marks appendFormat:@"%@ ", [nm substringToIndex:1]];
        }
        if (![marks length]) [marks appendString:@"◎ ◎ ◎ "];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:[NSString stringWithFormat:@"%@ %ld 个网页 ›", marks, (long)n]
           forState:UIControlStateNormal];
        [[b titleLabel] setFont:[UIFont systemFontOfSize:13 weight:0.25]];
        [b setTitleColor:[self fg] forState:UIControlStateNormal];
        [b setTag:5100];
        [b addTarget:self action:@selector(onSources:) forControlEvents:UIControlEventTouchUpInside];
        daHostApplyGlass(b, 19.0);
        [_card addSubview:b]; [_sourceBtns addObject:b];
    }
    /* 附件逐个卡 */
    for (NSUInteger i = 0; i < [_model.attachments count]; i++) {
        id a = [_model.attachments objectAtIndex:i];
        NSDictionary *d = [a isKindOfClass:[NSDictionary class]] ? a : nil;
        NSString *name = [[d objectForKey:@"name"] isKindOfClass:[NSString class]] ? [d objectForKey:@"name"] : @"";
        NSString *kind = [[d objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [d objectForKey:@"kind"] : @""; /* build208 */
        BOOL blob = [[d objectForKey:@"blob"] boolValue];
        NSString *glyph = [kind isEqualToString:@"video"] ? @"" /* build219 播放钮在封面占位上,标题不重复 */
                        : [kind isEqualToString:@"image"] ? @"▦"
                        : [kind isEqualToString:@"audio"] ? @"♪" : @"▤";
        NSString *tag = [kind isEqualToString:@"video"]
                            ? (blob ? @"视频 · 点弹窗播放" : @"视频 · 点弹窗播放")
                        : [kind isEqualToString:@"image"] ? @"图片 · 点预览"
                        : [kind isEqualToString:@"audio"] ? @"音频 · 点播放"
                        : @"文件 · 点预览/下载";
        BOOL pureImg297 = [kind isEqualToString:@"image"];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:pureImg297 ? @"" : [NSString stringWithFormat:@"%@  %@\n      %@",
                        glyph,
                        [name isKindOfClass:[NSString class]] && [name length] ? name : @"附件",
                        tag]
           forState:UIControlStateNormal];
        if (pureImg297) [b setAccessibilityLabel:@"图片"]; /* build297 纯图无可见文字 */
        [[b titleLabel] setNumberOfLines:2];
        [[b titleLabel] setFont:[UIFont systemFontOfSize:13 weight:0.2]];
        [[b titleLabel] setLineBreakMode:4];
        [b setTitleColor:[self fg] forState:UIControlStateNormal];
        [b setContentHorizontalAlignment:UIControlContentHorizontalAlignmentLeft];
        [b setTag:5200 + (NSInteger)i];
        [b addTarget:self action:@selector(onAttachment:) forControlEvents:UIControlEventTouchUpInside];
        if (!pureImg297) daHostApplyGlass(b, 16.0); /* build297 纯图不垫玻璃防白弧边 */
        else [b setBackgroundColor:[UIColor colorWithWhite:0.5 alpha:0.18]];
        [b setClipsToBounds:YES]; [[b layer] setCornerRadius:16.0]; [[b layer] setMasksToBounds:YES]; /* build219 卡圆角固定16不胶囊,封面不溢出 */
        { NSString *tu = [[d objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [d objectForKey:@"cover"] : nil;
          if (![tu length] && [kind isEqualToString:@"image"]) tu = [[d objectForKey:@"url"] isKindOfClass:[NSString class]] ? [d objectForKey:@"url"] : nil;
          if ([kind isEqualToString:@"image"] || [kind isEqualToString:@"video"]) {
              /* build219 封面84x52内嵌裁切;无真封面(豆包卡只有抖音logo)
                 深色占位+白播放钮,不拿logo冒充封面放大溢出 */
              UIImageView *iv = [[UIImageView alloc] initWithFrame:pureImg297 ? CGRectMake(0, 0, DA_IMG_W297, DA_IMG_H297) : CGRectMake(6, 6, 84, 52)];
              [iv setTag:2971]; /* build297 layout按按钮bounds铺满 */
              [iv setContentMode:2]; /* AspectFill */
              [iv setClipsToBounds:YES];
              [[iv layer] setCornerRadius:pureImg297 ? 16.0 : 12.0]; [[iv layer] setMasksToBounds:YES];
              [iv setBackgroundColor:[kind isEqualToString:@"video"]
                  ? [UIColor colorWithRed:0.10 green:0.10 blue:0.13 alpha:1]
                  : [UIColor colorWithWhite:0.5 alpha:0.18]];
              [iv setUserInteractionEnabled:NO];
              [b addSubview:iv]; [iv release];
              if ([kind isEqualToString:@"video"]) {
                  /* build333 播放钮36x36正圆居中封面,旧84x52整面标显椭 */
                  UILabel *pl = [[UILabel alloc] initWithFrame:CGRectMake(30, 14, 36, 36)];
                  [pl setTag:3331];
                  [pl setText:@"▶"]; [pl setTextAlignment:1];
                  [pl setFont:[UIFont systemFontOfSize:15 weight:0.4]];
                  [pl setTextColor:[UIColor colorWithWhite:1 alpha:0.95]];
                  [pl setBackgroundColor:[UIColor colorWithWhite:0 alpha:0.45]];
                  [[pl layer] setCornerRadius:18]; [[pl layer] setMasksToBounds:YES];
                  [pl setClipsToBounds:YES];
                  [pl setUserInteractionEnabled:NO];
                  [b addSubview:pl]; [pl release];
              }
              daLoadThumb(iv, tu);
              if (!pureImg297) [b setTitleEdgeInsets:UIEdgeInsetsMake(0, 102, 0, 0)];
          } }
        [_card addSubview:b]; [_attachBtns addObject:b];
    }
    [_card bringSubviewToFront:_actions];
}
- (BOOL)textView:(UITextView *)tv shouldInteractWithURL:(NSURL *)url
         inRange:(NSRange)range interaction:(NSInteger)interaction {
    if ([_delegate respondsToSelector:@selector(cellDidTapLink:)])
        [_delegate cellDidTapLink:[url absoluteString]];
    return NO;
}
- (void)onDownloadCode:(UIButton *)b {
    NSInteger idx = [b tag] - 3000;
    if (idx < 0 || idx >= (NSInteger)[_codeTexts count]) return;
    if ([_delegate respondsToSelector:@selector(cellDidTapDownloadCode:lang:)])
        [_delegate cellDidTapDownloadCode:[_codeTexts objectAtIndex:(NSUInteger)idx]
                                     lang:[_codeLangs objectAtIndex:(NSUInteger)idx]];
}
- (void)onSources:(UIButton *)b {
    (void)b;
    if ([_delegate respondsToSelector:@selector(cellDidTapSources:)])
        [_delegate cellDidTapSources:self];
}
- (void)onAttachment:(UIButton *)b {
    if ([_delegate respondsToSelector:@selector(cellDidTapAttachment:atIndex:)])
        [_delegate cellDidTapAttachment:self atIndex:[b tag] - 5200];
}
- (void)configureWithModel:(DAMessage *)m expanded:(BOOL)exp dark:(BOOL)dark accent:(UIColor *)accent {
    [self configureWithModel:m expanded:exp dark:dark accent:accent liveText:NO];
}
- (void)configureWithModel:(DAMessage *)m expanded:(BOOL)exp dark:(BOOL)dark accent:(UIColor *)accent liveText:(BOOL)live {
    /* build332 换身份(provider|cid|messageId)先finish全部旧粒子
       批次含overlay,旧粒子不落到新气泡;同身份reload/续播不杀 */
    if (_model && ![daMsgIdentity332(_model) isEqualToString:daMsgIdentity332(m)])
        daFinishBatches332(self, YES);
    /* build175 流畅:reloadData/复用时同消息同内容直接跳过重建
       (段拆分+代码富文本+玻璃重申全是主线程重活,生成中刮取频繁
       reload 时逐 cell 重做=滑动卡顿);状态位(赞/踩/失败)进键。 */
    /* build307 连续图片串根因二:配置键旧版只含附件数+首附件url/cover
       长度,第二附件换图/串入时键不变命中旧渲染。键补全部附件
       kind+url+cover+link哈希,任一附件变必重建。 */
    NSUInteger attHash307 = 0;
    for (NSUInteger ai307 = 0; ai307 < [m.attachments count]; ai307++) {
        id ad307 = [m.attachments objectAtIndex:ai307];
        if (![ad307 isKindOfClass:[NSDictionary class]]) continue;
        attHash307 = attHash307 * 131 + [[ad307 objectForKey:@"kind"] hash] * 7
            + [[ad307 objectForKey:@"url"] hash] * 13
            + [[ad307 objectForKey:@"cover"] hash] * 17
            + [[ad307 objectForKey:@"link"] hash] * 19
            + [[ad307 objectForKey:@"name"] hash];
    }
    /* build332 配置键补provider|cid+正文/思考长度+来源内容哈希+
       searchInfo+accent RGB:旧键同messageId同文哈希跨AI命中
       旧渲染(accent/来源标题串),来源只计数换标题不重建 */
    NSUInteger srcHash332 = 0;
    for (NSUInteger si332 = 0; si332 < [m.sources count]; si332++) {
        DASource *so332 = [m.sources objectAtIndex:si332];
        srcHash332 = srcHash332 * 131 + [so332.title hash] * 7
            + [so332.site hash] * 13 + [so332.url hash] * 17;
    }
    CGFloat ar332 = 0, ag332 = 0, ab332 = 0, aa332 = 1;
    daGetRGBA347(accent, &ar332, &ag332, &ab332, &aa332); /* build347 */
    NSString *key = [NSString stringWithFormat:@"b332|%@|%@|%lu|%lu|%lu|%lu|%lu|%lu|%lu|%d|%d|%d|%d|%d|%d|%lu|%ld|%.3f,%.3f,%.3f",
        daMsgIdentity332(m), m.role ? m.role : @"",
        (unsigned long)[m.content hash], (unsigned long)[m.content length],
        (unsigned long)[m.thinking hash], (unsigned long)[m.thinking length],
        (unsigned long)[m.sources count], (unsigned long)srcHash332,
        (unsigned long)[m.searchInfo hash],
        exp ? 1 : 0, dark ? 1 : 0, m.liked ? 1 : 0, m.disliked ? 1 : 0, /* build337 thinkSecs进键在下方拼接 */
        m.sendFailed ? 1 : 0, m.pending ? 1 : 0, attHash307,
        (long)_themeGen241, ar332, ag332, ab332];
    key = [key stringByAppendingFormat:@"|ts%ld", (long)m.thinkSecs337]; /* build337 秒数变必重配 */
    if (_cfgKey && [_cfgKey isEqualToString:key]) { /* build178 刮取每轮重建model对象,身份判断使缓存永不命中;键已含id/内容/状态 */
        self.model = m; _thinkingExpanded = exp; _dark = dark;
        [_accent release]; _accent = [accent retain]; /* build332 命中也同步accent,不留旧主题色 */
        /* build241 防reload杀粒子:粒子活跃窗内不removeAllAnimations、
           不把近隐真字抢回alpha1;overlay点本就不在cell内 */
        if ([[NSDate date] timeIntervalSince1970] >= _particleActiveUntil241) {
            [[_card layer] removeAllAnimations]; [[_actions layer] removeAllAnimations];
            for (NSUInteger vi241 = 0; vi241 < [_segmentViews count]; vi241++)
                [[_segmentViews objectAtIndex:vi241] setAlpha:1];
            [_thinkLabel setAlpha:1];
        }
        [_card setTransform:CGAffineTransformIdentity];
        /* build245 缓存命中补触发:同内容先以非live配置过、后标live时
           旧版直接return粒子永不发。live助手条未播过就补登记粒子。 */
        if (NO && live && ![m.role isEqualToString:@"user"] && [m.content length] && /* build411 粒子登记停 */
            !_particlePending && !_sendFlight238 &&
            [[NSDate date] timeIntervalSince1970] >= _particleActiveUntil241 &&
            ![daParticleShown243() containsObject:daParticleKey245(m)]) {
            _particlePending = YES;
            [_particleMsgId release]; _particleMsgId = [daMsgIdentity332(m) copy]; /* build332 全身份 */
            [_particleSegIdx236 removeAllObjects];
            for (NSUInteger si245 = 0; si245 < [_segmentViews count]; si245++) {
                [_particleSegIdx236 addObject:[NSNumber numberWithInteger:(NSInteger)si245]];
                [[_segmentViews objectAtIndex:si245] setAlpha:0.04];
            }
            [NSObject cancelPreviousPerformRequestsWithTarget:self
                selector:@selector(spawnTextParticlesRetry233) object:nil];
            [self performSelector:@selector(spawnTextParticlesRetry233) withObject:nil afterDelay:0.02];
            daHostCrumb("build245 缓存命中补收到粒子");
        }
        { [self setBackgroundColor:[UIColor clearColor]]; /* build280 行底透明透Chat背景 */
          [[self contentView] setBackgroundColor:[UIColor clearColor]];
          [_card setBackgroundColor:_dark ? [UIColor colorWithRed:0.16 green:0.16 blue:0.19 alpha:1]
                                          : [UIColor colorWithRed:1 green:1 blue:1 alpha:1]]; } /* build252 缓存命中也同步深色气泡底 */
        if (!_sendFlight238) { [_card setAlpha:1]; [_actions setAlpha:1]; } /* build238 飞行中reload不抢alpha */
        else { [_card setAlpha:1]; for (UIView *sv243 in [_card subviews]) [sv243 setHidden:YES]; } /* build270 */
        if (!_sendFlight238) { for (UIView *sv339 in [_card subviews]) [sv339 setHidden:NO]; [_bubble setHidden:NO]; } /* build339 缓存命中自愈 */
        return;
    }
    [_cfgKey release]; _cfgKey = [key retain];
    /* build233 气泡文字没粒子根因:build232 门槛要求同一条旧文>0再增长,
       短回复整段一次到达(旧文0->全文)永远不触发,新回复首现也不触发。
       现由VC标live(本轮发送的回复,历史加载不标):live助手条只要文字
       是新出现/变化就粒子汇聚成字,整段到达也发。 */
    _particlePending = NO && live && /* build411 */ ![m.role isEqualToString:@"user"] &&
        /* build268 用户令粒子全程:删同条只播一次门,流式/逐字追赶
           每轮内容增长都粒子成字,全程不只开头一下;历史非live不刷 */
        ([m.content length] || [m.thinking length]) &&
        (!_model || ![daMsgIdentity332(_model) isEqualToString:daMsgIdentity332(m)] ||
         ![m.content isEqualToString:_model.content] ||
         ![m.thinking isEqualToString:_model.thinking]);
    [_particleMsgId release];
    _particleMsgId = _particlePending ? [daMsgIdentity332(m) copy] : nil; /* build332 */
    _particleThink236 = _particlePending && [m.thinking length] &&
        (!_model || ![m.thinking isEqualToString:_model.thinking]); /* build236 */
    /* build335 首条粒子:同条增长抑制只认「旧文已上屏再增长」。首条
       常先以空文配过cell(reveal排队藏文/占位助手条),正文首现时旧
       口径按同条增长不登记粒子段、真字alpha1直显,粒子成字配方被
       跳过。旧文为空=正文首现,按新条同配方(段登记+近隐+主题色
       粒子逐字);旧文非空的后续增长仍同条抑制不叠粒子。 */
    _particleSameMsg241 = _model && [_model.content length] &&
        [daMsgIdentity332(_model) isEqualToString:daMsgIdentity332(m)]; /* build241/332 同条认全身份 */
    self.model = m; _thinkingExpanded = exp; _dark = dark;
    [_accent release]; _accent = [accent retain];
    [DAMarkdown setThemeColor241:_accent gen:_themeGen241]; /* build241 */
    /* build287 收到的消息不跟主题根因:段视图复用时文本未变就不重设
       富文本,换主题整表重渲也绕不过旧色(用户气泡label每次重染故
       跟随,助手段恒旧蓝,重启cell全新建才生效)。记上次渲染代次,
       代次变则未变段也强制重染。 */
    _themeChanged287 = (_renderedThemeGen287 != _themeGen241);
    BOOL user = [m.role isEqualToString:@"user"];
    /* build245 气泡重叠:助手卡超出cell bounds直接裁掉,不压邻行;
       用户发送飞行粒子要出cell吸入,不裁。 */
    [self setClipsToBounds:!user];
    [[self contentView] setClipsToBounds:!user];
    [_bubble setHidden:!user];
    [_thinkBtn setHidden:user || [m.thinking length] == 0];
    [_thinkBox setHidden:user || [m.thinking length] == 0 || !exp];
    [_speakBtn setHidden:user];
    [_copyBtn setHidden:user]; [_editBtn setHidden:YES]; /* 底排只助手,用户只失败重试 */
    [_runBtn setHidden:user]; /* build351 用户气泡不应有运行 */
    { BOOL empty351 = !user &&
        ![[m.content stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]] length] &&
        ![m.thinking length] && ![m.attachments count] && ![m.sources count];
      [_actions setHidden:empty351]; /* build351 空气泡底排不显 */ }
    [_retryBtn setHidden:!(user && m.sendFailed)];
    /* 玻璃气泡/卡:用户主题色玻璃,助手白玻璃(问问 Muse 口径) */
    { [self setBackgroundColor:[UIColor clearColor]]; /* build280 行底透明,气泡卡仍实底 */
      [[self contentView] setBackgroundColor:[UIColor clearColor]];
      /* build194 气泡实底垫层:玻璃卡透明会透出后层文字成重影,
         卡底先铺不透明卡色再上真玻璃,玻璃效果保留不透字 */
      [_card setBackgroundColor:_dark ? [UIColor colorWithRed:0.16 green:0.16 blue:0.19 alpha:1] /* build252 深色气泡底提亮一档 */
                                      : [UIColor colorWithRed:1 green:1 blue:1 alpha:1]];
      [_card setOpaque:YES]; }
    daHostApplyGlass(_card, user ? 20.0 : 22.0);
    if (user) {
        [self clearDynamic];
        [_segments release]; _segments = nil;
        /* 附件卡同样逐个显示在用户气泡下 */
        [self rebuildAttachOnly];
        /* build238 pending不拼发送中测宽,确认后气泡不收缩错位 */
        [_bubble setText:m.sendFailed ? [m.content stringByAppendingString:@"  ·发送失败"] : m.content];
        [_bubble setTextColor:[self fg]];
    } else {
        [self rebuildSegments];
        [_thinkLabel setText:m.thinking];
        if (_particleThink236 && !_particleSameMsg241) [_thinkLabel setAlpha:0.04]; /* build311 思考同条增长不整段近隐 */
        else [_thinkLabel setAlpha:1];
        [_thinkLabel setTextColor:[self muted]];
        daHostApplyGlass(_thinkBox, 14.0);
        /* build335 首次展开椭圆根因:此处frame尚未layout(新cell/折叠态
           高0),宿主玻璃按应用时高判形,14>=0/2-0.5误选胶囊配置,
           layout只改frame+autoresizing不改cornerConfiguration,椭圆
           两端裁字;收起再展开时frame已是终高才恢复固定14。记应用
           时尺寸,layout落终框后据此只纠正这一次,不改圆角数值。 */
        _thinkGlassSize335 = [_thinkBox frame].size;
        [_thinkBtn setTitle:(m.thinkSecs337 > 0
            ? [NSString stringWithFormat:@"%@ 深度思考 %lds",
                  exp ? @"▾" : @"▸", (long)m.thinkSecs337]
            : (exp ? @"▾ 深度思考" : @"▸ 深度思考"))
            forState:UIControlStateNormal]; /* build337 思考计时 */
        [_thinkBtn setTitleColor:[self fg] forState:UIControlStateNormal];
    }
    NSArray *btns = [NSArray arrayWithObjects:_copyBtn, _speakBtn, _runBtn, _editBtn, nil];
    for (NSUInteger i = 0; i < [btns count]; i++) {
        UIButton *b = [btns objectAtIndex:i];
        [b setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    }
    [_retryBtn setTitleColor:[UIColor redColor] forState:UIControlStateNormal];
    if (_sendFlight238) { /* build270 先圆形不直接胶囊:终点全藏含字,只粒子载字 */
        [_card setAlpha:1]; [_actions setAlpha:0];
        for (UIView *sv243 in [_card subviews]) [sv243 setHidden:YES];
    }
    if (_themeChanged287) daHostCrumb("build287 消息主题段重染");
    _renderedThemeGen287 = _themeGen241; /* build287 本轮已按新代次渲染 */
    [self setNeedsLayout];
}
- (void)rebuildAttachOnly {
    /* 用户消息附件卡(复用 rebuildSegments 的附件段逻辑的简化版) */
    for (NSUInteger i = 0; i < [_model.attachments count]; i++) {
        id a = [_model.attachments objectAtIndex:i];
        NSDictionary *d = [a isKindOfClass:[NSDictionary class]] ? a : nil;
        NSString *name = [[d objectForKey:@"name"] isKindOfClass:[NSString class]] ? [d objectForKey:@"name"] : @"";
        NSString *kind = [[d objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [d objectForKey:@"kind"] : @""; /* build208 */
        NSString *glyph = [kind isEqualToString:@"video"] ? @"▶"
                        : [kind isEqualToString:@"image"] ? @"▦" : @"▤";
        BOOL pureImg297 = [kind isEqualToString:@"image"];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:pureImg297 ? @"" : [NSString stringWithFormat:@"%@  %@", glyph,
                        [name isKindOfClass:[NSString class]] && [name length] ? name : @"附件"]
           forState:UIControlStateNormal];
        if (pureImg297) [b setAccessibilityLabel:@"图片"];
        [[b titleLabel] setFont:[UIFont systemFontOfSize:13 weight:0.2]];
        [[b titleLabel] setLineBreakMode:4];
        [b setTitleColor:[self fg] forState:UIControlStateNormal];
        [b setContentHorizontalAlignment:UIControlContentHorizontalAlignmentLeft];
        [b setTag:5200 + (NSInteger)i];
        [b addTarget:self action:@selector(onAttachment:) forControlEvents:UIControlEventTouchUpInside];
        if (!pureImg297) daHostApplyGlass(b, 14.0);
        else [b setBackgroundColor:[UIColor colorWithWhite:0.5 alpha:0.18]];
        [b setClipsToBounds:YES]; [[b layer] setCornerRadius:pureImg297 ? 16.0 : 14.0]; [[b layer] setMasksToBounds:YES];
        { NSString *tu = [[d objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [d objectForKey:@"cover"] : nil;
          if (![tu length] && [kind isEqualToString:@"image"]) tu = [[d objectForKey:@"url"] isKindOfClass:[NSString class]] ? [d objectForKey:@"url"] : nil;
          if ([kind isEqualToString:@"image"] || [kind isEqualToString:@"video"]) {
              UIImageView *iv = [[UIImageView alloc] initWithFrame:pureImg297 ? CGRectMake(0, 0, DA_IMG_UW297, DA_IMG_UH297) : CGRectMake(5, 5, 68, 42)];
              [iv setTag:2971];
              [iv setContentMode:2];
              [iv setClipsToBounds:YES];
              [[iv layer] setCornerRadius:pureImg297 ? 16.0 : 10.0]; [[iv layer] setMasksToBounds:YES];
              [iv setBackgroundColor:[kind isEqualToString:@"video"]
                  ? [UIColor colorWithRed:0.10 green:0.10 blue:0.13 alpha:1]
                  : [UIColor colorWithWhite:0.5 alpha:0.18]];
              [iv setUserInteractionEnabled:NO];
              [b addSubview:iv]; [iv release];
              if ([kind isEqualToString:@"video"]) {
                  /* build333 播放钮32x32正圆居中封面 */
                  UILabel *pl = [[UILabel alloc] initWithFrame:CGRectMake(23, 10, 32, 32)];
                  [pl setTag:3331];
                  [pl setText:@"▶"]; [pl setTextAlignment:1];
                  [pl setFont:[UIFont systemFontOfSize:14 weight:0.4]];
                  [pl setTextColor:[UIColor colorWithWhite:1 alpha:0.95]];
                  [pl setBackgroundColor:[UIColor colorWithWhite:0 alpha:0.45]];
                  [[pl layer] setCornerRadius:16]; [[pl layer] setMasksToBounds:YES];
                  [pl setClipsToBounds:YES];
                  [pl setUserInteractionEnabled:NO];
                  [b addSubview:pl]; [pl release];
              }
              daLoadThumb(iv, tu);
              if (!pureImg297) [b setTitleEdgeInsets:UIEdgeInsetsMake(0, 86, 0, 0)];
          } }
        [[self contentView] addSubview:b]; [_attachBtns addObject:b];
    }
}
+ (CGFloat)heightForModel:(DAMessage *)m width:(CGFloat)w expanded:(BOOL)exp {
    /* build175 高度缓存:heightForRow 每行被反复问,旧实现每次新建
       UILabel 测高+拆 Markdown 段;按 id+内容哈希+宽+展开缓存。 */
    static NSMutableDictionary *cache = nil;
    if (!cache) cache = [[NSMutableDictionary alloc] init];
    static NSMutableArray *cacheOrder332 = nil;
    if (!cacheOrder332) cacheOrder332 = [[NSMutableArray alloc] init];
    /* build295 显示截断根因:高度缓存键漏附件/来源/角色/失败态。
       build251 正文先提交、附件逐个串行入模,内容不变时命中无附件
       旧高,行高少78pt,气泡卡按全高布局溢出行底,图片卡下半截被
       快捷栏盖住、底排不见(豆包生成图截图)。键补齐所有计高输入:
       角色/附件数/来源数/搜索信息/发送失败,附件一到必重测高。 */
    CGFloat aw322 = [m.role isEqualToString:@"user"] ? 0 : [self assistantCardWidth242:m width:w expanded:exp]; /* build322 高键含实际宽 */
    /* build332 高键含provider|cid+附件kind+searchInfo哈希:旧键
       无provider/cid且附件只计数,同messageId跨AI/同计数纯图
       与文件(186/70高)会串高 */
    NSUInteger attKindH332 = 0;
    for (NSUInteger ai332 = 0; ai332 < [m.attachments count]; ai332++) {
        id ad332 = [m.attachments objectAtIndex:ai332];
        if ([ad332 isKindOfClass:[NSDictionary class]])
            attKindH332 = attKindH332 * 131 + [[ad332 objectForKey:@"kind"] hash];
    }
    NSString *hk = [NSString stringWithFormat:@"b332|%@|%@|%@|%lu|%lu|%lu|%lu|%.0f|%d|%lu|%lu|%lu|%lu|%d|%.0f",
        daOwner332(m), m.role ? m.role : @"", m.messageId ? m.messageId : @"",
        (unsigned long)[m.content hash],
        (unsigned long)[m.content length], (unsigned long)[m.thinking hash],
        (unsigned long)[m.thinking length], w, exp ? 1 : 0,
        (unsigned long)[m.attachments count], (unsigned long)[m.sources count],
        (unsigned long)[m.searchInfo hash], (unsigned long)attKindH332,
        m.sendFailed ? 1 : 0, aw322]; /* build245 高度键含长度防流式撞缓存行高偏小重叠 */
    NSNumber *hit = [cache objectForKey:hk];
    CGFloat h = hit ? [hit doubleValue]
        : [self heightForModelUncached:m width:w expanded:exp];
    if (!hit)
        daCachePut332(cache, cacheOrder332, hk,
                      [NSNumber numberWithDouble:h], 600); /* build332 */
    /* build326 高度震荡根因(325日志delta=-21/+11/+8/+22/-12正负
       交替,21=一行高):宽度按帧预算逐帧爬升(v_max/帧),同一
       内容测宽变宽->行数-1->行高-21;reveal内容再涨->+21,
       内容高±一行震荡,补偿被迫正负交替。修:同条消息(同id+
       内容前缀增长+附件/来源不减)行高只增不减,终局定格;
       内容变短/前缀变/附件减少=编辑/切会话/清除,重置不串高。
       同一内容同一高度恒定,与测宽爬升解耦。 */
    if ([m.messageId length]) {
        static NSMutableDictionary *monoH326 = nil;
        if (!monoH326) monoH326 = [[NSMutableDictionary alloc] init];
        static NSMutableArray *monoHOrder332 = nil;
        if (!monoHOrder332) monoHOrder332 = [[NSMutableArray alloc] init];
        /* build331 mono键含provider+cid */
        NSString *mk326 = [NSString stringWithFormat:@"%@|%@|%@|%@|%.0f|%d",
            m.providerId ?: @"", m.conversationId ?: @"",
            m.role ? m.role : @"", m.messageId, w, exp ? 1 : 0];
        NSArray *pv326 = [[monoH326 objectForKey:mk326] retain];
        NSUInteger clen326 = [m.content length];
        BOOL grow326 = NO;
        if (pv326 && [pv326 count] >= 6) {
            NSUInteger plen326 = [[pv326 objectAtIndex:1] unsignedIntegerValue];
            if (clen326 >= plen326 &&
                [m.attachments count] >= [[pv326 objectAtIndex:3] unsignedIntegerValue] &&
                [m.sources count] >= [[pv326 objectAtIndex:4] unsignedIntegerValue] &&
                [m.searchInfo length] >= [[pv326 objectAtIndex:5] unsignedIntegerValue]) {
                NSString *prefix326 = plen326 && plen326 < clen326
                    ? [m.content substringToIndex:plen326] : m.content;
                grow326 = [prefix326 hash] ==
                    [[pv326 objectAtIndex:2] unsignedIntegerValue];
            }
        }
        /* build331 行高只增+终局回落+单行上限:流式/reveal未追平
           (fullLen>已显)只增不减,但held超出真高至多一行
           (15.5*1.45)不留大空白;终局(fullLen<=已显)回落真高 */
        BOOL final331 = m.fullLen322 <= (NSInteger)clen326;
        if (grow326 && h < [[pv326 objectAtIndex:0] doubleValue]) {
            CGFloat held331 = [[pv326 objectAtIndex:0] doubleValue];
            CGFloat lineH331 = 15.5 * 1.45; /* 单行上限 */
            if (!final331)
                h = held331 < h + lineH331 ? held331 : h + lineH331;
            /* final: h保持真高回落 */
        }
        daCachePut332(monoH326, monoHOrder332, mk326,
            [NSArray arrayWithObjects:
            [NSNumber numberWithDouble:h],
            [NSNumber numberWithUnsignedInteger:clen326],
            [NSNumber numberWithUnsignedInteger:[m.content hash]],
            [NSNumber numberWithUnsignedInteger:[m.attachments count]],
            [NSNumber numberWithUnsignedInteger:[m.sources count]],
            [NSNumber numberWithUnsignedInteger:[m.searchInfo length]],
            nil], 600); /* build332 逐条淘汰 */
        [pv326 release];
    }
    return h;
}
+ (CGFloat)heightForModelUncached:(DAMessage *)m width:(CGFloat)w expanded:(BOOL)exp {
    CGFloat inner = w - DA_PAD * 2;
    if (![m.role isEqualToString:@"user"]) inner = [self assistantCardWidth242:m width:w expanded:exp]; /* build242 助手贴字宽 */
    CGFloat cardInner = inner - DA_CARD_PAD * 2;
    if ([m.role isEqualToString:@"user"]) {
        UILabel *tmp = [[UILabel alloc] init];
        [tmp setNumberOfLines:0]; [tmp setFont:[UIFont systemFontOfSize:15.5]];
        [tmp setText:m.content];
        CGSize s = [tmp sizeThatFits:CGSizeMake(w * 0.78 - DA_CARD_PAD * 2, CGFLOAT_MAX)];
        [tmp release];
        CGFloat h = 6 + s.height + DA_CARD_PAD * 2 + 6;
        for (NSUInteger ai297 = 0; ai297 < [m.attachments count]; ai297++) {
            id ad297 = [m.attachments objectAtIndex:ai297];
            BOOL im297 = [ad297 isKindOfClass:[NSDictionary class]] &&
                [[ad297 objectForKey:@"kind"] isEqualToString:@"image"];
            h += (im297 ? DA_IMG_UH297 + 6 : 56); /* build297 用户纯图高 */
        }
        if ([m.attachments count]) h += 4;
        return h + (m.sendFailed ? 36 : 10); /* 用户无底排 */
    }
    CGFloat h = 6 + DA_CARD_PAD;
    if ([m.thinking length]) {
        h += 26;
        if (exp) {
            UILabel *tmp = [[UILabel alloc] init];
            [tmp setNumberOfLines:0]; [tmp setFont:[UIFont systemFontOfSize:13]];
            [tmp setText:m.thinking];
            CGSize s = [tmp sizeThatFits:CGSizeMake(cardInner - 24, CGFLOAT_MAX)];
            [tmp release];
            h += s.height + 24 + 8;
        }
    }
    NSArray *segs = [DAMarkdown segmentsFor:m.content];
    for (NSUInteger i = 0; i < [segs count]; i++) {
        if (i) h += 8;
        h += [self segmentHeight:[segs objectAtIndex:i] width:cardInner owner:daOwner332(m)]; /* build332 */
    }
    if ([m.sources count] || [m.searchInfo length])
        h += 8 + 38; /* build182 胶囊一行 */
    if ([m.attachments count]) {
        h += 8;
        for (NSUInteger ai297 = 0; ai297 < [m.attachments count]; ai297++) {
            id ad297 = [m.attachments objectAtIndex:ai297];
            BOOL im297 = [ad297 isKindOfClass:[NSDictionary class]] &&
                [[ad297 objectForKey:@"kind"] isEqualToString:@"image"];
            h += (im297 ? DA_IMG_H297 + 6 : 70); /* build297 助手纯图高 */
        }
        h -= 6;
    }
    h += DA_CARD_PAD + 1; /* build307 底排上挪:与气泡间距6->1,不贴紧 */
    if (![[m.content stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]] length] &&
        ![m.thinking length] && ![m.attachments count] && ![m.sources count])
        return h + 6; /* build351 空气泡无底排高 */
    return h + 30; /* build307 底排高36->30,小字视觉上挪约9pt */
}
- (CGFloat)actWidth:(UIButton *)b idx:(NSUInteger)i layHit:(BOOL)layHit {
    if (layHit && i < [_actWs count])
        return [[_actWs objectAtIndex:i] doubleValue];
    CGSize s = [b sizeThatFits:CGSizeMake(140, 30)];
    CGFloat bw = (s.width > 36 ? s.width : 36); /* build174 帧宽贴字+最小36pt热区,左缘对齐气泡 */
    while ([_actWs count] <= i)
        [_actWs addObject:[NSNumber numberWithDouble:32]];
    [_actWs replaceObjectAtIndex:i withObject:[NSNumber numberWithDouble:bw]];
    return bw;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (!_cfgKey) return; /* build332 复用后configure前不按旧model布局串位 */
    CGFloat w = [[self contentView] bounds].size.width;
    BOOL layHit = (_layKey && _cfgKey && [_layKey isEqualToString:_cfgKey]
                   && _layW > w - 1 && _layW < w + 1);
    if (!layHit) {
        [_layKey release]; _layKey = [_cfgKey retain]; _layW = w;
        [_segHs removeAllObjects]; [_actWs removeAllObjects];
        _srcBtnW = 0;
    }
    CGFloat inner = w - DA_PAD * 2;
    CGFloat maxInner242 = inner; if (maxInner242 > w * 0.88) maxInner242 = w * 0.88;
    BOOL user = [_model.role isEqualToString:@"user"];
    if (!user) { /* build242 助手气泡贴字收窄,不占满 */
        if (!layHit || _cardW242 < 1) {
            CGFloat oldW321 = _cardW242;
            _cardW242 = [DAMessageCell assistantCardWidth242:_model width:w expanded:_thinkingExpanded];
            /* build331 流式宽日志节流:同宽桶(16pt)1s内只记一次 */
            if (_cardW242 > oldW321 + 1 || oldW321 > _cardW242 + 1) {
                static double lastWLog331 = 0; static CGFloat lastWBucket331 = -1;
                double now331 = [[NSDate date] timeIntervalSince1970];
                CGFloat bucket331 = (CGFloat)((NSInteger)(_cardW242 / 16));
                if (bucket331 != lastWBucket331 && now331 - lastWLog331 >= 1.0) {
                    lastWLog331 = now331; lastWBucket331 = bucket331;
                    daHostCrumb([[NSString stringWithFormat:@"build321 助手气泡流式宽单调 %.0f/%.0f", _cardW242, maxInner242] UTF8String]);
                }
            }
        }
        inner = _cardW242;
    }
    CGFloat cardInner = inner - DA_CARD_PAD * 2;
    CGFloat y = 6;
    if (user) {
        if (!layHit) _bubbleSize = [_bubble sizeThatFits:CGSizeMake(w * 0.78 - DA_CARD_PAD * 2, CGFLOAT_MAX)];
        CGSize s = _bubbleSize;
        CGFloat bw = s.width + DA_CARD_PAD * 2;
        if (bw > w * 0.78) bw = w * 0.78; /* 用户气泡最大宽78%右对齐收缩 */
        CGFloat bh = s.height + DA_CARD_PAD * 2;
        [_card setFrame:CGRectMake(w - DA_PAD - bw, y, bw, bh)];
        [_bubble setFrame:CGRectMake(DA_CARD_PAD, DA_CARD_PAD, bw - DA_CARD_PAD * 2, s.height)];
        y += bh + 4;
        for (NSUInteger i = 0; i < [_attachBtns count]; i++) {
            UIButton *b = [_attachBtns objectAtIndex:i];
            id ad297 = i < [_model.attachments count] ? [_model.attachments objectAtIndex:i] : nil;
            BOOL im297 = [ad297 isKindOfClass:[NSDictionary class]] &&
                [[ad297 objectForKey:@"kind"] isEqualToString:@"image"];
            if (im297) { /* build297 用户纯图右对齐铺满 */
                CGFloat aw = inner; if (aw > DA_IMG_UW297) aw = DA_IMG_UW297;
                [b setFrame:CGRectMake(w - DA_PAD - aw, y, aw, DA_IMG_UH297)];
                [[b layer] setCornerRadius:16.0]; [[b layer] setMasksToBounds:YES];
                UIView *iv297 = [b viewWithTag:2971];
                if (iv297) [iv297 setFrame:[b bounds]];
                y += DA_IMG_UH297 + 6;
            } else {
                CGFloat aw = inner - 40; if (aw > 268) aw = 268;
                [b setFrame:CGRectMake(DA_PAD + 40, y, aw, 52)];
                [[b layer] setCornerRadius:14.0]; [[b layer] setMasksToBounds:YES];
                y += 56;
            }
        }
    } else {
        CGFloat cy = DA_CARD_PAD;
        if ([_model.thinking length]) {
            [_thinkBtn setFrame:CGRectMake(DA_CARD_PAD, cy, cardInner, 24)];
            cy += 26;
            if (_thinkingExpanded) {
                if (!layHit) _thinkSize = [_thinkLabel sizeThatFits:CGSizeMake(cardInner - 24, CGFLOAT_MAX)];
                CGSize s = _thinkSize;
                [_thinkBox setFrame:CGRectMake(DA_CARD_PAD, cy, cardInner, s.height + 24)];
                [_thinkLabel setFrame:CGRectMake(12, 12, cardInner - 24, s.height)];
                /* build335 终框纠形:上次玻璃在高<=29(=2*(14+0.5),宿主
                   胶囊判定界)时应用必为胶囊椭圆,终高>29时在首帧绘制前
                   以终框重申同一14固定圆角,首次展开即正确;已是终高
                   应用(二次展开/流式增长/滚动layout)不重申,防玻璃
                   重采样抽动。几何不变:盒左/右inset12>=气泡22-盒14
                   之差8,内弧不越同心弧;文字inset12,字角在14弧内
                   不裁。六家/深浅同走此路,底排/粒子/圆角值不动。 */
                { CGSize thinkFinal335 = [_thinkBox frame].size;
                  if (_thinkGlassSize335.height <= 29.0 && thinkFinal335.height > 29.0)
                      daHostApplyGlass(_thinkBox, 14.0);
                  _thinkGlassSize335 = thinkFinal335; }
                cy += s.height + 24 + 8;
            }
        }
        for (NSUInteger i = 0; i < [_segmentViews count] && i < [_segments count]; i++) {
            UIView *v = [_segmentViews objectAtIndex:i];
            NSDictionary *seg = [_segments objectAtIndex:i];
            CGFloat sh;
            if (layHit && i < [_segHs count])
                sh = [[_segHs objectAtIndex:i] doubleValue];
            else {
                sh = [DAMessageCell segmentHeight:seg width:cardInner owner:daOwner332(_model)]; /* build332 */
                if (i == [_segHs count])
                    [_segHs addObject:[NSNumber numberWithDouble:sh]];
            }
            [v setFrame:CGRectMake(DA_CARD_PAD, cy, cardInner, sh)];
            if ([[seg objectForKey:@"type"] isEqualToString:@"code"]) {
                BOOL runnable = [[seg objectForKey:@"runnable"] isEqualToString:@"1"];
                CGFloat btnW = 48, btnsW = btnW; /* build350 上面只下载 */
                NSArray *subs = [v subviews];
                for (NSUInteger j = 0; j < [subs count]; j++) {
                    UIView *sub = [subs objectAtIndex:j];
                    NSInteger tg = [sub tag];
                    if (tg == 1001) [sub setFrame:CGRectMake(12, 4, cardInner - btnsW - 20, 22)];
                    else if (tg >= 4000) [sub setFrame:CGRectMake(cardInner - btnW - 4, 2, btnW, 26)];
                    else if (tg >= 3000) [sub setFrame:CGRectMake(cardInner - btnW - 4, 2, btnW, 26)]; /* build352 下载靠右不留空胶囊槽 */
                    else if (tg >= 2000) [sub setFrame:CGRectMake(cardInner - btnsW - 4, 2, btnW, 26)];
                    else if (tg == 1003) [sub setFrame:CGRectMake(4, 28, cardInner - 8, sh - 32)];
                }
            }
            cy += sh + 8;
        }
        if ([_segmentViews count]) cy -= 8;
        if ([_sourceBtns count]) {
            cy += 8;
            UIButton *b = [_sourceBtns objectAtIndex:0];
            if (!layHit || _srcBtnW < 1)
                _srcBtnW = [b sizeThatFits:CGSizeMake(cardInner, 38)].width + 28;
            CGFloat bw2 = _srcBtnW; if (bw2 > cardInner) bw2 = cardInner;
            if (bw2 < 130) bw2 = 130;
            [b setFrame:CGRectMake(DA_CARD_PAD, cy, bw2, 38)];
            /* build182 DeepSeek6 来源mask跟bounds:固定圆角+masksToBounds,layout重算防大椭圆 */
            [[b layer] setCornerRadius:19.0];
            [[b layer] setMasksToBounds:YES];
            if ([[b layer] respondsToSelector:@selector(setCornerCurve:)])
                [[b layer] setCornerCurve:@"continuous"];
            cy += 38;
        }
        if ([_attachBtns count]) {
            cy += 8;
            for (NSUInteger i = 0; i < [_attachBtns count]; i++) {
                UIButton *b = [_attachBtns objectAtIndex:i];
                id ad297 = i < [_model.attachments count] ? [_model.attachments objectAtIndex:i] : nil;
                BOOL im297 = [ad297 isKindOfClass:[NSDictionary class]] &&
                    [[ad297 objectForKey:@"kind"] isEqualToString:@"image"];
                if (im297) { /* build297 助手纯图铺满无文字 */
                    CGFloat aw = cardInner; if (aw > DA_IMG_W297) aw = DA_IMG_W297;
                    [b setFrame:CGRectMake(DA_CARD_PAD, cy, aw, DA_IMG_H297)];
                    [[b layer] setCornerRadius:16.0]; [[b layer] setMasksToBounds:YES];
                    UIView *iv297 = [b viewWithTag:2971];
                    if (iv297) [iv297 setFrame:[b bounds]];
                    cy += DA_IMG_H297 + 6;
                } else {
                    CGFloat aw = cardInner; if (aw > 272) aw = 272;
                    [b setFrame:CGRectMake(DA_CARD_PAD, cy, aw, 64)];
                    [[b layer] setCornerRadius:16.0]; [[b layer] setMasksToBounds:YES];
                    cy += 70;
                }
            }
            cy -= 6;
        }
        cy += DA_CARD_PAD;
        [_card setFrame:CGRectMake(DA_PAD, y, inner, cy)];
        y += cy + 1; /* build307 底排上挪不贴紧气泡 */
        [self spawnTextParticles232]; /* build232 段frame落定后粒子汇聚 */
    }
    /* build185 长气泡圆角恒固定:frame 落定后高>64 重申固定圆角玻璃,
       防 configure 时小 frame 误判胶囊残留;每 cell 只重申一次。 */
    if ([_card bounds].size.height > 64 && [_card tag] != 1851) {
        [_card setTag:1851];
        daHostApplyGlass(_card, user ? 20.0 : 22.0);
        [[_card layer] setCornerRadius:user ? 20.0 : 22.0];
        [[_card layer] setMasksToBounds:!_sendFlight238]; /* build243 发送飞行粒子在card外吸入,不裁 */
    } else if ([_card bounds].size.height <= 64) [_card setTag:0];
    if (user) [_runBtn setHidden:YES]; /* build351 复用防串显 */
    CGFloat actH307 = [_actions isHidden] ? 0 : (user ? 36 : 30); /* build351 */
    [_actions setFrame:CGRectMake(DA_PAD, y, user ? inner : maxInner242, actH307)]; /* build242 底排不随窄气泡裁剪 */
    /* build307 底排小字不对齐气泡最左边:气泡圆角22,左下弧从
       x=22处起弯,小字从弧度位置往后挪到17起排,不贴最左缘 */
    CGFloat x = user ? inner : 17.0;
    NSArray *btns = [NSArray arrayWithObjects:_copyBtn, _speakBtn, _runBtn, _editBtn, _retryBtn, nil];
    [[self contentView] bringSubviewToFront:_actions]; /* build174 底排置顶防气泡玻璃盖住点不到 */
    if (user) {
        /* 用户操作行右对齐 */
        CGFloat total = 0;
        for (NSUInteger i = 0; i < [btns count]; i++) {
            UIButton *b = [btns objectAtIndex:i];
            if ([b isHidden]) continue;
            CGFloat aw = [self actWidth:b idx:i layHit:layHit];
            total += aw + 12;
        }
        x = inner - total;
        if (x < 0) x = 0;
    }
    for (NSUInteger i = 0; i < [btns count]; i++) {
        UIButton *b = [btns objectAtIndex:i];
        if ([b isHidden]) continue;
        /* build174 操作行收紧靠左成组:帧宽贴文字,间距 12 */
        CGFloat bw = [self actWidth:b idx:i layHit:layHit];
        [b setContentHorizontalAlignment:UIControlContentHorizontalAlignmentLeft];
        [b setContentEdgeInsets:UIEdgeInsetsZero];
        [b setTitleEdgeInsets:UIEdgeInsetsZero];
        [b setFrame:CGRectMake(x, 0, bw, actH307)]; /* build307 */
        x += bw + 18; /* build172 底排间距均匀18首字左缘=气泡左缘 */
    }
}
- (void)spawnTextParticlesRetry233 {
    /* build233 节流期内不丢粒子:到期认消息id再发,复用换条不串 */
    if (!_particlePending) return;
    if (_particleMsgId && ![_particleMsgId isEqualToString:daMsgIdentity332(_model)]) {
        _particlePending = NO; return; /* build332 全身份认条 */
    }
    [self spawnTextParticles232];
}
- (double)nextRand236 {
    _particleSeed = _particleSeed * 1664525u + 1013904223u;
    return ((_particleSeed >> 8) & 0xFFFF) / 65535.0;
}
/* build236 把富文本画进位图,按 alpha 采样真实字形笔画坐标+颜色。
   粒子最终落点就是笔画本身,文字由粒子组成,不是粒子环圈住文字。
   CG/UIKit 函数经 dlsym 取,不手写 extern 猜导出符号(build218 教训)。 */
- (int)sampleGlyph236:(NSAttributedString *)attr size:(CGSize)size
                clipY:(CGFloat)clipY clipH:(CGFloat)clipH
              maxDots:(int)maxDots dots:(DAGlyphDot236 **)outDots {
    *outDots = NULL;
    if (!attr || ![attr length] || size.width < 8 || clipH < 8 || maxDots < 8) return 0;
    int W = (int)(size.width + 0.5); if (W > 420) W = 420;
    int H = (int)(clipH + 0.5); if (H > 260) H = 260;
    if (W < 8 || H < 8) return 0;
    static void *(*cgSpace)(void) = NULL;
    static void *(*cgBitmap)(void *, unsigned long, unsigned long, unsigned long,
                             unsigned long, void *, unsigned int) = NULL;
    static void (*cgTranslate)(void *, double, double) = NULL;
    static void (*cgScale)(void *, double, double) = NULL;
    static void (*cgRelease)(void *) = NULL;
    static void (*cgSpaceRelease)(void *) = NULL;
    static void (*uiPush)(void *) = NULL;
    static void (*uiPop)(void) = NULL;
    static int ready236 = 0;
    if (!ready236) { ready236 = 1;
#if __has_include(<CoreGraphics/CoreGraphics.h>)
        cgSpace = (void *(*)(void))CGColorSpaceCreateDeviceRGB;
        cgBitmap = (void *(*)(void *, unsigned long, unsigned long, unsigned long, unsigned long, void *, unsigned int))CGBitmapContextCreate;
        cgTranslate = (void (*)(void *, double, double))CGContextTranslateCTM;
        cgScale = (void (*)(void *, double, double))CGContextScaleCTM;
        cgRelease = (void (*)(void *))CGContextRelease;
        cgSpaceRelease = (void (*)(void *))CGColorSpaceRelease;
        uiPush = (void (*)(void *))UIGraphicsPushContext;
        uiPop = (void (*)(void))UIGraphicsPopContext;
#else
        void *cg = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", 1);
        void *ui = dlopen("/System/Library/Frameworks/UIKit.framework/UIKit", 1);
        if (cg) {
            cgSpace = dlsym(cg, "CGColorSpaceCreateDeviceRGB");
            cgBitmap = dlsym(cg, "CGBitmapContextCreate");
            cgTranslate = dlsym(cg, "CGContextTranslateCTM");
            cgScale = dlsym(cg, "CGContextScaleCTM");
            cgRelease = dlsym(cg, "CGContextRelease");
            cgSpaceRelease = dlsym(cg, "CGColorSpaceRelease");
        }
        if (ui) {
            uiPush = dlsym(ui, "UIGraphicsPushContext");
            uiPop = dlsym(ui, "UIGraphicsPopContext");
        }
#endif
    }
    if (!cgSpace || !cgBitmap || !cgTranslate || !cgScale || !cgRelease ||
        !cgSpaceRelease || !uiPush || !uiPop) return 0;
    unsigned long bpr = (unsigned long)W * 4;
    unsigned char *buf = (unsigned char *)calloc(bpr * (unsigned long)H, 1);
    if (!buf) return 0;
    void *space = cgSpace();
    void *ctx = space ? cgBitmap(buf, (unsigned long)W, (unsigned long)H, 8, bpr,
                                  space, 1 | (4 << 12)) /* PremultipliedLast+ByteOrder32Big=RGBA内存序 */ : NULL;
    if (!ctx) { if (space) cgSpaceRelease(space); free(buf); return 0; }
    cgTranslate(ctx, 0, H); cgScale(ctx, 1, -1); /* UIKit 顶左坐标 */
    NSMutableAttributedString *clean = [attr mutableCopy];
    if ([clean length]) /* 行内代码底色整块 alpha 会误采成方块,剥掉只留字 */
        [clean removeAttribute:NSBackgroundColorAttributeName
                         range:NSMakeRange(0, [clean length])];
    uiPush(ctx);
    [clean drawInRect:CGRectMake(0, -clipY, size.width, size.height)];
    uiPop();
    [clean release];
    cgRelease(ctx); cgSpaceRelease(space);
    /* build241 采样点>80:短回复步长2不够就步长1重数,阈值48保笔画 */
    int step241 = 2; long cand = 0;
    for (int pass241 = 0; pass241 < 2; pass241++) {
        cand = 0;
        for (int y = 0; y < H; y += step241)
            for (int x = 0; x < W; x += step241)
                if (buf[((unsigned long)y * bpr) + (unsigned long)x * 4 + 3] > 48) cand++;
        if (cand > 80 || step241 == 1) break;
        step241 = 1;
    }
    if (!cand) { free(buf); return 0; }
    long stride = (cand + maxDots - 1) / maxDots; if (stride < 1) stride = 1;
    DAGlyphDot236 *dots = (DAGlyphDot236 *)malloc(sizeof(DAGlyphDot236) * (unsigned long)maxDots);
    if (!dots) { free(buf); return 0; }
    int n = 0; long seen = 0;
    for (int y = 0; y < H && n < maxDots; y += step241) {
        for (int x = 0; x < W && n < maxDots; x += step241) {
            unsigned char *px = buf + ((unsigned long)y * bpr) + (unsigned long)x * 4;
            if (px[3] <= 48) continue;
            if ((seen++ % stride) != 0) continue;
            double a = px[3] / 255.0;
            dots[n].x = (float)x + 0.5f;
            dots[n].y = (float)(y + clipY) + 0.5f;
            dots[n].r = (float)(px[0] / 255.0 / a); if (dots[n].r > 1) dots[n].r = 1;
            dots[n].g = (float)(px[1] / 255.0 / a); if (dots[n].g > 1) dots[n].g = 1;
            dots[n].b = (float)(px[2] / 255.0 / a); if (dots[n].b > 1) dots[n].b = 1;
            dots[n].a = (float)a;
            n++;
        }
    }
    free(buf);
    if (!n) { free(dots); return 0; }
    /* build241 单字/短回复笔画点仍<96:同笔画微抖复制补足96,
       落点仍在字形上不撒圈外;预算maxDots封顶不超 */
    if (n < 96 && maxDots >= 96) {
        int base241 = n;
        while (n < 96) {
            DAGlyphDot236 d241 = dots[n % base241];
            d241.x += ((n * 37) % 5 - 2) * 0.7f;
            d241.y += ((n * 53) % 5 - 2) * 0.7f;
            dots[n++] = d241;
        }
    }
    *outDots = dots;
    return n;
}
- (void)animateGlyphDots236:(DAGlyphDot236 *)dots count:(int)n host:(UIView *)host
                     origin:(CGPoint)origin startCenter:(CGPoint)sc
             useStartCenter:(BOOL)useSC duration:(double)dur {
    [self animateGlyphDots236:dots count:n host:host origin:origin startCenter:sc
              useStartCenter:useSC duration:dur
                   startRect:CGRectMake(sc.x - 20, sc.y - 20, 40, 40) suckDuration:0];
}
- (void)animateGlyphDots236:(DAGlyphDot236 *)dots count:(int)n host:(UIView *)host
                     origin:(CGPoint)origin startCenter:(CGPoint)sc
             useStartCenter:(BOOL)useSC duration:(double)dur
                  startRect:(CGRect)sr suckDuration:(double)suckDur {
    if (!dots || n <= 0 || !host) return;
    /* build241 快捷栏同元素细点层+绑气泡:坐标换算card本地系,
       批次每帧按card当前window原点重绘CAShapeLayer path,
       键盘抬高/贴底气泡移动粒子同步跟随,不停旧坐标。 */
    CGPoint oLocal = origin, scLocal = sc; CGRect srLocal = sr;
    /* build307 发送粒子最顶层:useSC(发送)且有window时坐标全换
       window系,批次挂window overlay最上层,不被快捷栏/dock/
       输入栏压住;接收粒子仍内嵌气泡不盖头像状态 */
    UIView *win307 = useSC ? (UIView *)[_card window] : nil;
    UIView *overlay307 = nil;
    UIWindow *topWin309 = nil; /* build309 粒子独立顶层窗口 */
    CGPoint initCard307 = CGPointZero; CGRect initInput307 = CGRectZero;
    BOOL followTip307 = NO;
    if (win307) {
        if (host == win307) { /* 真发送飞行:origin/sc/sr已是window系,sc=箭头尖 */
            followTip307 = YES; initInput307 = sr;
        } else {
            oLocal = [host convertPoint:origin toView:win307];
            scLocal = [host convertPoint:sc toView:win307];
            srLocal = [host convertRect:sr toView:win307];
            initInput307 = srLocal;
        }
        initCard307 = [_card convertPoint:CGPointZero toView:win307];
        overlay307 = [[UIView alloc] initWithFrame:[win307 bounds]];
        [overlay307 setTag:30701];
        [overlay307 setUserInteractionEnabled:NO];
        [overlay307 setBackgroundColor:[UIColor clearColor]];
        [[overlay307 layer] setZPosition:100000]; /* build309 */
        /* build309 粒子顶层:不再住主window跟快捷栏/dock/输入栏抢
           同父排序(布局每轮提层+高z层照样压粒子,真机实锤);改住
           独立UIWindow windowLevel=10000,恒在主窗一切功能按钮之上,
           不makeKey不抢键盘/焦点,点按全穿透,飞行完隐藏释放。
           坐标仍主窗系(bounds同尺寸),箭头尖/落点补偿口径不变 */
        { id scene309 = [(UIWindow *)win307 windowScene];
          if (scene309)
              topWin309 = [[UIWindow alloc] initWithWindowScene:scene309];
          else
              topWin309 = [[UIWindow alloc] initWithFrame:[win307 bounds]];
          if (topWin309) {
              [topWin309 setFrame:[win307 bounds]];
              [topWin309 setWindowLevel:10000];
              [topWin309 setBackgroundColor:[UIColor clearColor]];
              [topWin309 setUserInteractionEnabled:NO];
              UIViewController *root309 = [[UIViewController alloc] init];
              [[root309 view] setFrame:[win307 bounds]];
              [[root309 view] setBackgroundColor:[UIColor clearColor]];
              [[root309 view] setUserInteractionEnabled:NO];
              [topWin309 setRootViewController:root309];
              [root309 release];
              [[[topWin309 rootViewController] view] addSubview:overlay307];
              [topWin309 setHidden:NO]; /* 只显不makeKey,主窗仍是key窗 */
          } else {
              [win307 addSubview:overlay307]; /* 建窗失败才回退主窗+z顶格 */
              [win307 bringSubviewToFront:overlay307];
          } }
    } else if (host != _card) {
        oLocal = [host convertPoint:origin toView:_card];
        scLocal = [host convertPoint:sc toView:_card];
        srLocal = [host convertRect:sr toView:_card];
    }
    DAParticle241 *pd = (DAParticle241 *)malloc(sizeof(DAParticle241) * (unsigned long)n);
    if (!pd) return;
    /* build268 粒子不跟主题根因:旧桶判定写死"蓝分量>r+0.15才进
       主题桶",珊瑚橙/玫瑰红/石墨灰浅色与全部深色(混白后色差被
       压缩)采样点全漏进写死墨/灰桶。改按与主题字色fg的距离判:
       正文/发送字色就是fg,距离近进主题桶,其余按亮度分层。 */
    CGFloat fr268 = 0, fg268 = 0, fb268 = 0, fa268 = 1;
    BOOL fok268 = daGetRGBA347([self fg], &fr268, &fg268, &fb268, &fa268); /* build347 */
    for (int i = 0; i < n; i++) {
        CGFloat tx = oLocal.x + dots[i].x, ty = oLocal.y + dots[i].y;
        CGFloat sx, sy;
        if (useSC) {
            /* build247 散布幅度与接收一致(±32/±22-5),发送粒子
               在输入框区同样打散,不再只抖±5/±4看不出粒子 */
            /* build270 粒子路径起点=输入框文字区(栏内x76起),不再+54偏左圆 */
            sx = srLocal.origin.x + 76 + dots[i].x + ([self nextRand236] - 0.5) * 64;
            sy = srLocal.origin.y + srLocal.size.height / 2 - 11 + dots[i].y
                 + ([self nextRand236] - 0.5) * 44 - 5;
        } else {
            sx = tx + ([self nextRand236] - 0.5) * 64;
            sy = ty + ([self nextRand236] - 0.5) * 44 - 5;
        }
        float lum241 = 0.299f * dots[i].r + 0.587f * dots[i].g + 0.114f * dots[i].b;
        float dr268 = dots[i].r - (float)fr268, dg268 = dots[i].g - (float)fg268,
              db268 = dots[i].b - (float)fb268;
        float dist268 = dr268 * dr268 + dg268 * dg268 + db268 * db268;
        int bucket241 = (fok268 && dist268 < 0.12f) ? 2
                      : lum241 < 0.35f ? 0 : lum241 < 0.65f ? 1 : 3;
        pd[i].sx = (float)sx; pd[i].sy = (float)sy;
        pd[i].ex = (float)tx; pd[i].ey = (float)ty;
        double wave = dots[i].y / 240.0; if (wave > 1) wave = 1;
        pd[i].delay = (float)(wave * 0.04 + [self nextRand236] * 0.02); /* build244 错峰收紧,整字同拍成形不拖尾 */
        pd[i].r = dots[i].r; pd[i].g = dots[i].g; pd[i].b = dots[i].b;
        pd[i].bucket = bucket241;
    }
    DAParticleBatch241 *batch241 = [[DAParticleBatch241 alloc]
        initWithDots:pd count:n anchor:(overlay307 ? overlay307 : _card) cell:self
               msgId:daMsgIdentity332(_model) suck:scLocal useSuck:useSC /* build332 全身份 */
            duration:dur suckDuration:suckDur dark:_dark theme:[self fg]
               overlay:(overlay307 != nil)]; /* build307 */
    if (overlay307) {
        [batch241 configureOverlay307:_card initCard:initCard307
                            initInput:initInput307 followTip:followTip307];
        if (topWin309) { [batch241 setTopWin309:topWin309]; [topWin309 release]; } /* build309 批次持有,finish隐藏释放 */
        [overlay307 release]; /* 批次anchor retain持有,finish摘除 */
    }
    [batch241 start241];
    [batch241 release]; /* 批次数组持有,finish摘除后dealloc配平 */
    daHostCrumb([[NSString stringWithFormat:@"build274 DeepSeek粒子模型 最小急动度+贝塞尔+波前延迟+速度收细 build268 粒子跟主题四桶主题派生 dots=%d suck=%d fok=%d fg=%.2f,%.2f,%.2f", n, useSC, fok268, fr268, fg268, fb268] UTF8String]);
}
- (void)spawnTextParticles232 { _particlePending=NO; /* 旧粒子已删 */ }

- (void)finishSendFlight235 {
    _sendFlight238 = NO;
    [_card setTransform:CGAffineTransformIdentity];
    [[_card layer] setCornerRadius:20];
    /* build243 恢复子视图与玻璃,克隆圆在聊天页内交叉淡出盖住切换 */
    for (UIView *sv243 in [_card subviews]) /* build243 只恢复玻璃/正文,思考钮等显隐归configure */
        if ([sv243 tag] == 987001 || sv243 == _bubble) [sv243 setHidden:NO];
    daHostApplyGlass(_card, 20.0);
    [[_card layer] setBorderWidth:0]; /* build244 落地重申玻璃后仍无描边 */
    [[_card layer] setBorderColor:[[UIColor clearColor] CGColor]];
    [_card setAlpha:1];
    UIView *acts = _actions, *bub = _bubble;
    /* build270 只保留粒子那种:落地真字不再alpha1瞬间压上粒子成字
       (双字合并观感),粒子尾巴0.20s淡出同拍真字0.18s交叉淡入
       接管,同位同主题色,只见粒子成字变真字一条。 */
    [bub setHidden:NO]; [bub setAlpha:0]; [_card bringSubviewToFront:bub];
    [UIView animateWithDuration:0.18 delay:0
        options:(2 << 16) | (1 << 1) | (1 << 2)
        animations:^{ [bub setAlpha:1]; [acts setAlpha:1]; } completion:nil];
}
- (void)playEntrance { [self playEntranceWithDelay:0]; }
- (void)playEntranceWithDelay:(double)delay { (void)delay; [_card setAlpha:1]; [_actions setAlpha:1]; }

- (void)flashBtn:(UIButton *)b title:(NSString *)t {
    [b setTitle:t forState:UIControlStateNormal];
    [b setTitleColor:(_accent ? _accent : [UIColor systemBlueColor]) forState:UIControlStateNormal];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(restoreBtn:) object:b];
    [self performSelector:@selector(restoreBtn:) withObject:b afterDelay:1.2];
}
- (void)restoreBtn:(UIButton *)b {
    NSDictionary *names = [NSDictionary dictionaryWithObjectsAndKeys:
        @"复制", @"copy", @"朗读", @"speak", @"运行", @"run", nil];
    NSString *k = b == _copyBtn ? @"copy" : b == _speakBtn ? @"speak" : @"run";
    [b setTitle:[names objectForKey:k] forState:UIControlStateNormal];
    [b setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
}
- (void)onRunBottom {
    /* build337 底排运行兜底:段表没登记可运行但正文是html/svg
       文档(lang缺失/无围栏)直接本地跑,不点网页按钮 */
    { BOOL anyRun337 = NO;
      for (NSUInteger i337 = 0; i337 < [_codeRunnable count]; i337++)
          if ([[_codeRunnable objectAtIndex:i337] boolValue]) anyRun337 = YES;
      if (!anyRun337 && [_model.content length]) {
          NSString *low337 = [[_model.content lowercaseString]
              substringToIndex:([_model.content length] < 1024
                  ? [_model.content length] : 1024)];
          BOOL doc337 = [low337 rangeOfString:@"<!doctype"].location != NSNotFound ||
              [low337 rangeOfString:@"<html"].location != NSNotFound ||
              [low337 rangeOfString:@"<svg"].location != NSNotFound;
          if (doc337 && [_delegate respondsToSelector:
                  @selector(cellDidTapRunCode:lang:)]) {
              [self flashBtn:_runBtn title:@"运行中"];
              [_delegate cellDidTapRunCode:_model.content
                  lang:([low337 rangeOfString:@"<svg"].location != NSNotFound &&
                        [low337 rangeOfString:@"<html"].location == NSNotFound)
                      ? @"svg" : @"html"];
              return;
          }
      } }
    /* build339 Muse运行:正文任意位置html/svg文档抽取直跑;
       js段包html跑;不可运行明示不静默 */
    { NSString *full339 = _model.content ?: @"";
      NSString *low339 = [full339 lowercaseString];
      NSRange d339 = [low339 rangeOfString:@"<!doctype"];
      if (d339.location == NSNotFound) d339 = [low339 rangeOfString:@"<html"];
      if (d339.location == NSNotFound) d339 = [low339 rangeOfString:@"<svg"];
      if (d339.location != NSNotFound &&
          [_delegate respondsToSelector:@selector(cellDidTapRunCode:lang:)]) {
          NSString *doc339 = [full339 substringFromIndex:d339.location];
          NSRange e339 = [[doc339 lowercaseString] rangeOfString:@"</html>"];
          if (e339.location != NSNotFound)
              doc339 = [doc339 substringToIndex:e339.location + e339.length];
          doc339 = [doc339 stringByReplacingOccurrencesOfString:@"```" withString:@""];
          [self flashBtn:_runBtn title:@"运行中"];
          [_delegate cellDidTapRunCode:doc339
              lang:([[doc339 lowercaseString] hasPrefix:@"<svg"] ? @"svg" : @"html")];
          return;
      } }
    for (NSUInteger i = 0; i < [_codeRunnable count]; i++) {
        NSString *lg339 = [[_codeLangs objectAtIndex:i] lowercaseString];
        if ([[_codeRunnable objectAtIndex:i] boolValue] ||
            [lg339 isEqualToString:@"javascript"] || [lg339 isEqualToString:@"js"] ||
            [lg339 isEqualToString:@"python"] || [lg339 isEqualToString:@"py"]) { /* build348 */
            if (![_delegate respondsToSelector:@selector(cellDidTapRunCode:lang:)]) {
                [self flashBtn:_runBtn title:@"运行不可用"]; return; }
            [self flashBtn:_runBtn title:@"运行中"];
            [_delegate cellDidTapRunCode:[_codeTexts objectAtIndex:i]
                                    lang:[_codeLangs objectAtIndex:i]];
            return;
        }
    }
    [self flashBtn:_runBtn title:[_codeRunnable count] ? @"暂不支持运行" : @"无可运行代码"];
}
- (void)onThink { if ([_delegate respondsToSelector:@selector(cellDidToggleThinking:)]) [_delegate cellDidToggleThinking:self]; }
/* build331 底排复制/朗读delegate成功后才flash,失败不假显已复制/朗读中 */
- (void)onSpeak {
    if ([_delegate respondsToSelector:@selector(cellDidTapSpeak:)] &&
        [_delegate cellDidTapSpeak:self])
        [self flashBtn:_speakBtn title:@"朗读中"];
}
- (void)onCopy {
    if ([_delegate respondsToSelector:@selector(cellDidTapCopy:)] &&
        [_delegate cellDidTapCopy:self])
        [self flashBtn:_copyBtn title:@"已复制"];
}
- (void)onEdit { if ([_delegate respondsToSelector:@selector(cellDidTapEdit:)]) [_delegate cellDidTapEdit:self]; }
- (void)onRetry { if ([_delegate respondsToSelector:@selector(cellDidTapRetry:)]) [_delegate cellDidTapRetry:self]; }
@end
