#import "DAChatViewController.h"
#import "DAModels.h"
#import "DAMarkdown.h" /* build351 fullCode351段表 */
#import "DABootLog.h"
#import "DAHost.h"
/* 发送真被网页接受(桥 bridgeSendAccepted443,每轮至多一次):
   宿主在此响发送音;没登录/失败/排队丢弃永不触发。 */
extern void daHostSendAccepted443(int aiIdx);
/* build347 objc_msgSend统一非variadic声明一处:各调用点强转真签名
   (ARM64 variadic参数进栈,旧散落声明易漏/错位);不再局部重声明 */
#if __has_include(<objc/message.h>)
#import <objc/message.h> /* build417 真SDK用官方声明,防冲突 */
#else
extern id objc_msgSend(id, SEL);
#endif
#if !__has_include(<stdlib.h>)
extern void *malloc(unsigned long);
extern void *calloc(unsigned long, unsigned long);
#endif
static NSString *DAFitHTMLToScreen(NSString *html); /* build179 */
extern BOOL UIAccessibilityIsReduceMotionEnabled(void); /* DawnUI RM 判定,真SDK同签名 */
#if !__has_include(<stdlib.h>)
extern void free(void *);
#endif
@interface NSString (DAReveal248) /* build248 极简头无字素声明,本地补真签名防NSRange错位 */
- (NSRange)rangeOfComposedCharacterSequenceAtIndex:(NSUInteger)index;
@end

/* Minimal AVFoundation declarations (no SDK headers in this build) */
@interface DAAVAudioSession : NSObject
+ (id)sharedInstance;
- (BOOL)setCategory:(NSString *)c mode:(NSString *)m options:(NSUInteger)o error:(NSError **)e;
- (BOOL)setActive:(BOOL)a error:(NSError **)e;
- (BOOL)overrideOutputAudioPort:(NSUInteger)p error:(NSError **)e;
@end
@interface DAAVSpeechSynthesizer : NSObject
- (BOOL)isSpeaking;
- (BOOL)stopSpeakingAtBoundary:(NSInteger)b;
- (void)speakUtterance:(id)u;
@end
@interface DAAVSpeechUtterance : NSObject
+ (id)speechUtteranceWithString:(NSString *)t;
- (void)setVoice:(id)v;
@end
@interface DAAVSpeechSynthesisVoice : NSObject
+ (id)voiceWithLanguage:(NSString *)l;
@end


/* 极简头文件无 CGAffineTransform/动画options 声明(2.6网页窗展开用) */
#if !__has_include(<CoreGraphics/CGAffineTransform.h>)
typedef struct CGAffineTransform { CGFloat a, b, c, d, tx, ty; } CGAffineTransform;
#endif /* build417 真SDK已有 */
static inline CGAffineTransform daTransformMake(CGFloat sc, CGFloat dx, CGFloat dy) {
    CGAffineTransform t; t.a = sc; t.b = 0; t.c = 0; t.d = sc; t.tx = dx; t.ty = dy; return t;
}
@interface UIView (DAWebTransform)
- (void)setTransform:(CGAffineTransform)t;
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)delay
    options:(NSUInteger)options animations:(void (^)(void))animations
    completion:(void (^)(BOOL finished))completion;
/* build237 发送闪退实锤:spring动画未声明时delay:0整数面量被当int
   放x2,options挤到x3,animations挤到x4,UIKit按真签名把x3的6当
   block指针拷贝/调用=SIGSEGV(日志14:59:38 sig11栈playSendFlight235)。
   极简头无此声明必须本地补全真签名,浮点/整数/block各归其位。 */
+ (void)animateWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)delay
    usingSpringWithDamping:(CGFloat)damping
    initialSpringVelocity:(CGFloat)velocity
    options:(NSUInteger)options animations:(void (^)(void))animations
    completion:(void (^)(BOOL finished))completion;
/* build307 克隆沿曲线关键帧:本地补真签名防寄存器错位(build237教训) */
+ (void)animateKeyframesWithDuration:(NSTimeInterval)d delay:(NSTimeInterval)delay
    options:(NSUInteger)options animations:(void (^)(void))animations
    completion:(void (^)(BOOL finished))completion;
+ (void)addKeyframeWithRelativeStartTime:(double)start
    relativeDuration:(double)dur animations:(void (^)(void))animations;
@end

#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CAMediaTimingFunction : NSObject /* build244 圆角与frame同曲线 */
+ (id)functionWithName:(NSString *)n;
@end
#endif /* build417 真SDK已有CAMediaTimingFunction */
#if !__has_include(<QuartzCore/QuartzCore.h>)
@interface CABasicAnimation : NSObject /* build238 圆角同步动画本地声明 */
+ (id)animationWithKeyPath:(NSString *)k;
- (void)setFromValue:(id)v; - (void)setToValue:(id)v; - (void)setDuration:(double)d;
- (void)setTimingFunction:(id)f; /* build244 */
- (void)setBeginTime:(double)t; - (void)setFillMode:(NSString *)m;
- (void)setRemovedOnCompletion:(BOOL)b; /* build247 圆停下再展开 */
- (void)setAdditive:(BOOL)b; /* build312 补偿段段独立衰减 */
@end
#endif /* build417 真SDK已有CABasicAnimation */
#if !__has_include(<QuartzCore/QuartzCore.h>)
extern double CACurrentMediaTime(void); /* build247 QuartzCore真导出符号 */
#endif
#if !__has_include(<math.h>)
extern double sqrt(double); /* build326 无math.h手写声明 */
#endif
@interface CALayer (DAPerfectTrans306) /* build306 完美过渡:读呈现transform接续连点 */
- (id)presentationLayer;
- (id)valueForKeyPath:(NSString *)k;
- (void)addAnimation:(id)a forKey:(NSString *)k;
- (void)removeAnimationForKey:(NSString *)k;
- (NSArray *)animationKeys; /* build312 清全部补偿动画 */
- (void)setZPosition:(CGFloat)z; /* build309 克隆顶层 */
@end
@interface NSNotificationCenter (DAFb)
- (void)removeObserver:(id)o name:(NSString *)n object:(id)obj;
@end
/* build422 UISlider声明移入桩头UIKit.h:__has_include(<UIKit/UIKit.h>)在本地被桩头自身触发,原守卫声明永不生效;真SDK自带声明 */
@interface CALayer (DAVidBg)
- (void)setBackgroundColor:(CGColorRef)c;
@end
@interface UIColor (DAVidWhite)
+ (id)colorWithWhite:(CGFloat)w alpha:(CGFloat)a;
@end
@interface CALayer (DA333VidLayer)
- (void)removeFromSuperlayer; /* build333 关闭预览同步摘播放图层 */
@end
@interface UIActivityIndicatorView (DA333Pull)
- (void)setColor:(UIColor *)c; /* build333 下拉转圈跟主题色 */
@end
@interface DAChatViewController (DA333Scroll)
- (void)scrollViewWillEndDragging:(UIScrollView *)sv withVelocity:(CGPoint)v
    targetContentOffset:(CGPoint *)target; /* build333 真签名防结构体错位 */
@end
@interface UIView (DAVidTag)
- (UIView *)viewWithTag:(NSInteger)t;
- (CGRect)convertRect:(CGRect)r toView:(UIView *)v; /* build243 */
- (CGPoint)convertPoint:(CGPoint)pt toView:(UIView *)v; /* build243 */
- (void)insertSubview:(UIView *)v belowSubview:(UIView *)s;
@end
typedef struct { long long value; int timescale; unsigned flags; long long epoch; } DAVCMTime;
typedef const struct CGPath *DAVCGPathRef;
#if !__has_include(<CoreGraphics/CGPath.h>)
extern DAVCGPathRef CGPathCreateWithRoundedRect(CGRect r, CGFloat rx, CGFloat ry, const void *t);
extern void CGPathRelease(DAVCGPathRef p);
#endif
@interface NSNumber (DA312) /* build312 真签名防比较错位 */
+ (id)numberWithUnsignedInteger:(NSUInteger)v;
- (NSUInteger)unsignedIntegerValue;
@end
@interface NSNumber (DA347) /* build347 桩头无int/double声明,未声明时返回值按id猜=寄存器错位 */
+ (id)numberWithInt:(int)v; - (int)intValue;
+ (id)numberWithDouble:(double)v; - (double)doubleValue;
@end
#if !__has_include(<Foundation/Foundation.h>)
@class NSTimer, NSRunLoop;
#endif
@interface NSValue (DA346Ptr) /* build346 桩头无valueWithPointer声明 */
+ (id)valueWithPointer:(const void *)p;
@end
@interface NSURL (DA346Dir)
+ (id)fileURLWithPath:(NSString *)p isDirectory:(BOOL)d;
@end
extern NSString *NSTemporaryDirectory(void); /* build346 */
@interface NSObject (DA323Timer)
+ (id)timerWithTimeInterval:(double)ti target:(id)t selector:(SEL)s
                   userInfo:(id)ui repeats:(BOOL)r;
- (void)invalidate;
@end
@interface NSObject (DA323RunLoop)
+ (id)mainRunLoop;
- (void)addTimer:(id)timer forMode:(id)mode;
@end
@interface NSObject (DA326DisplayLink) /* build326 桩头无CADisplayLink声明,运行时按名取类 */
+ (id)displayLinkWithTarget:(id)t selector:(SEL)s;
- (void)addToRunLoop:(id)rl forMode:(id)mode;
- (double)timestamp;
- (void)setPreferredFramesPerSecond:(NSInteger)fps; /* build328 */
@end
extern NSString *const NSRunLoopCommonModes;
extern Class objc_getClass(const char *name);
@interface DAChatViewController () <DAWebBridgeDelegate, DAMessageCellDelegate>
- (void)refreshSoon;
- (void)genWatch281; /* build281 */
- (void)genTick316; /* build316 思考计时每秒刷新 */
- (void)armGenTick316;
- (void)armMusePoll320; /* build320 */
- (void)musePoll320;
- (void)startClaudePoll323; /* build323 无条件常驻轮询 */
- (void)stopClaudePoll323;
- (BOOL)sendEvidenceFor:(DAMessage *)m;
- (void)sendWatchdogFinal:(NSString *)messageId;
- (void)notifyState;
- (void)status:(NSString *)t kind:(int)kind;
- (void)alert:(NSString *)title msg:(NSString *)msg;
- (void)removeBubbleTrans312; /* build312 */
- (CGFloat)curTableTy310;
- (void)pinBottomImpl312:(BOOL)animated force:(BOOL)force312;
- (void)pinBottomForce312;
- (BOOL)stickBottom334; /* build334 */
- (void)entranceDoneGen312:(NSNumber *)gen312;
- (void)log331:(NSString *)key sig:(NSString *)sig line:(NSString *)line; /* build331 */
- (NSString *)stableAttToken331:(NSDictionary *)a; /* build331 */
- (NSString *)sig331ForMessages:(NSArray *)msgs; /* build331 */
- (void)clearSigRing331; /* build331 */
- (void)finishFlight331Fade:(BOOL)fade331; /* build331 飞行退出统一finish */
- (void)compStop326; /* build331 deactivate停弹簧 */
- (void)pullUpdate333; /* build333 下拉胶囊跟手/三态 */
- (void)pullFinish333:(id)scraped333; /* build333 接收/加载完平滑回位,NSNumber或nil */
- (void)pullTimeout333; - (void)pullRetry333; - (void)pullEndAnimDone333;
- (void)pullScraped333; /* build333 本轮接收到才回位 */
- (CGFloat)pullExpand15_333; /* build333 分批15扩窗保锚,返回新增高 */
- (void)vidStopBackground333Resume:(BOOL)resume333; /* build333 同步停后台video */
- (void)vidClosePopup;
- (void)fullReload;
- (void)armHistGate335:(BOOL)fresh335; /* build335 进页门控历史 */
- (void)clearHistGate335; /* build335 下拉/新对话解门 */
- (NSInteger)reconcileHistGate335; /* build335 门控窗=当前轮次锚位 */
- (void)updateHistHint335; /* build335 下拉刷新加载提示 */
- (void)clearReveal248; /* build336 armHistGate前置声明 */
- (void)disarmHistGate336; /* build336 其余进页自动加载解门 */
- (void)unread336Merged:(NSArray *)merged cid:(NSString *)cid gen:(BOOL)gen settled:(BOOL)settled wasGen:(BOOL)wasGen prevCid:(NSString *)prevCid prevCount:(NSInteger)prevCount; /* build336 未读只认真新回复 */
- (NSInteger)liveFromRow335; /* build335 首条粒子:live基线跟随本轮user锚位 */
- (CGFloat)visualDelta335; /* build335 快捷栏实际高:呈现位移-模型位移 */
- (CGFloat)lowestBottom335; /* build335 收发最低位=快捷栏顶-4(window系) */
- (BOOL)thinkExpanded337:(DAMessage *)m row:(NSInteger)row; /* build337 生成中末条思考自动展开 */
- (NSInteger)thinkSecs337; /* build337 思考计时秒数 */
- (NSArray *)dedupe346:(NSArray *)merged; /* build346 pending/刮回稳定身份二遍合并 */
- (void)scheduleReload346:(double)delay346; /* build346 reload单路防抖 */
- (void)scheduleReveal346:(double)delay346; /* build346 reveal单链 */
- (void)convCacheStore346:(NSArray *)msgs key:(NSString *)key346; /* build346 LRU+过期 */
- (void)pruneCaches346; /* build346 集合缓存上限 */
/* build347 发送状态机单一真相:状态只认daSendState347登记表,
   pending/sendFailed仅渲染镜像且只由下列三路写;回执按提交
   FIFO槽位精确消费messageId,不认首条pending不串条 */
- (NSString *)sendKey347:(NSString *)mid;
- (int)sendState347:(DAMessage *)m; /* 1待发 2已确认 3失败 */
- (NSUInteger)pendingActiveCount347;
- (DAMessage *)pendingById347:(NSString *)mid;
- (void)cancelWatchdog347:(NSString *)mid;
- (void)sendRegister347:(DAMessage *)m;
- (BOOL)sendSettle347:(DAMessage *)m;
- (BOOL)sendFail347:(DAMessage *)m;
- (void)sendReset347;
- (NSString *)sendPopAck347;
/* turnId<->messageId 登记:回执按 id 挂气泡,不靠 FIFO 猜;
   同文连发靠 turnId 区分,回执去重签名带 turnId。 */
- (void)turnRegister443:(NSString *)turnId mid:(NSString *)mid;
- (NSString *)turnIdForMid443:(NSString *)mid;
- (NSString *)midForTurn443:(NSString *)turnId;
- (void)sendRemoveAck443:(NSString *)mid;
- (void)enqueueSendFailure443:(NSString *)turnId method:(NSString *)method detail:(NSString *)detail;
- (void)handleSendResult443:(BOOL)ok method:(NSString *)method detail:(NSString *)detail turnId:(NSString *)turnId;
/* 停止确认/队列看门狗/开关落盘(头文件不动,状态存文件静态表) */
- (void)hostStopCheck443;
- (void)hostStopSet443:(NSInteger)state sawBridgeGen:(BOOL)saw;
- (NSInteger)hostStopState443; /* 0无 1确认中 2已确认停 3未确认 */
- (double)hostQueuedRemaining443:(NSString *)turnId;
- (void)hostRefreshToggle443;
- (BOOL)queuedDefer443:(DAMessage *)m; /* 在恢复队列中=延期不定案 */
- (void)persistToggle443:(NSString *)name on:(BOOL)on;
- (DAMessage *)latestAssistantMsg422; /* build422 */
- (void)noteBlock422:(NSString *)hint; /* build422 */
- (void)hostNewConversationSide484:(BOOL)side484; /* build484 普通新对话/旁聊共用清模,桥命令分开 */
@end
@interface DAWebBridge (DAQueue443)
- (double)queuedRemaining443:(NSString *)turnId;
- (NSInteger)cancelQueuedTurn443:(NSString *)turnId;
- (void)expireQueued443;
@end


/* build290 加载框主题:「对话记录加载中」此前三处写死黑/白,
   主题设置(紫等)不生效。唯一色源 daHostTheme241=宿主 ceAccent,
   建框/updateLoadingLabel显框/主题代次变三路同源重染,不重启即时跟随。 */
static UIColor *daLoadingThemeColor290(void) {
    double r = 0, g = 0, b = 0;
    daHostTheme241(&r, &g, &b);
    return [UIColor colorWithRed:r green:g blue:b alpha:1];
}

/* build346 normalize缓存:union328对齐O(n*m)逐对normalize长文=
   卡顿主源之一。NSString不可变,键=指针+长+hash,内容换新串
   hash变不命中旧值;上限1024整清。主线程专用。 */
static NSMutableDictionary *daNormCache346 = nil;
static NSString *daNorm346(NSString *s) {
    if (!s) return @"";
    if (!daNormCache346) daNormCache346 = [[NSMutableDictionary alloc] init];
    NSString *k = [NSString stringWithFormat:@"%p|%lu|%lu", (void *)s,
        (unsigned long)[s length], (unsigned long)[s hash]];
    NSString *v = [daNormCache346 objectForKey:k];
    /* build350 sig11实锤:缓存命中值只靠缓存持有(上轮autorelease池已排),
       fp328取x后取y时y未命中且缓存>512整清,x当场释放再isEqual=UAF。
       命中/新值一律retain+autorelease,本轮池内恒活,清缓存不悬空。 */
    if (v) return [[v retain] autorelease];
    v = [DAMessageMerger normalize:s];
    if ([daNormCache346 count] > 512) /* build347 长文归一缓存上限收紧 */ [daNormCache346 removeAllObjects];
    [daNormCache346 setObject:v forKey:k];
    return [[v retain] autorelease]; /* build350 同上 */
}
/* build347 发送登记表(文件静态,键含self指针防六家pending序号串):
   state=单一真相;try=每条独立重试计数(旧_sendTry327全局共享,
   连发第二条重置第一条计数=看门狗错配);queue=未回执提交FIFO,
   桥回执不带messageId,按提交序一槽一消费,重复回执无槽即弃,
   已定案条的迟到回执只消费本槽绝不转嫁下一条。dealloc/切对话
   必sendReset347清本家登记,防self地址复用串旧槽。 */
static NSMutableDictionary *daSendState347 = nil;
static NSMutableDictionary *daSendTry347 = nil;
static NSMutableDictionary *daSendQueue347 = nil;
static NSMutableDictionary *daAckSig347 = nil;
static NSMutableDictionary *daTurnByMid443 = nil; /* self|mid -> turnId */
static NSMutableDictionary *daMidByTurn443 = nil; /* self|turnId -> mid */
static NSMutableDictionary *daSendFail443 = nil;  /* self -> [失败dict] 待宿主取走回网页 */
/* 停止确认状态(头文件不动):self -> {state:1确认中/2已确认/3未确认,
   at:下发时刻, sawBridgeGen:下发时桥生成态}。桥 stop 无回执,
   以生成态真变 false 为确认,超时未确认如实报,不假成功。 */
static NSMutableDictionary *daStop443 = nil;
/* build431 网页 preserveText/isIdList 标记登记(文件静态,六家共用):
   preserve=聊天长代码/markdown 原文永不折叠;allow=真 ID 库清单
   (kind=idlib)可折叠。按全文/包含匹配刮回的用户条,上限各 24 条
   FIFO,防长文常驻内存。无标记的历史真清单仍走严格启发式。 */
static NSMutableArray *daPreserve431 = nil;
static NSMutableArray *daAllowId431 = nil;
static void daMarkText431(NSMutableArray **reg, NSString *text) {
    if (![text isKindOfClass:[NSString class]] || [text length] < 200) return;
    if (!*reg) *reg = [[NSMutableArray alloc] init];
    NSString *tr = [text stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![tr length] || [*reg containsObject:tr]) return;
    [*reg addObject:tr];
    while ([*reg count] > 24) [*reg removeObjectAtIndex:0];
}
static BOOL daTextMarked431(NSArray *reg, NSString *t) {
    if (!reg || ![t length]) return NO;
    NSString *tr = [t stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    for (NSUInteger i = 0; i < [reg count]; i++) {
        NSString *v = [reg objectAtIndex:i];
        if ([tr isEqualToString:v]) return YES;
        /* 刮回可能带提示词前缀/截尾:长文包含关系也认 */
        if ([v length] > 1000 &&
            ([tr rangeOfString:v].location != NSNotFound ||
             [v rangeOfString:tr].location != NSNotFound)) return YES;
    }
    return NO;
}
@implementation DAChatViewController
/* build431 网页标记入口(38 壳调用):preserveText=1/isIdList=0
   走 preserve;kind=idlib/isIdList=1 走 allow。 */
- (void)hostPreserveText431:(NSString *)text { daMarkText431(&daPreserve431, text); }
- (void)hostAllowIdListText431:(NSString *)text { daMarkText431(&daAllowId431, text); }
- (id)initWithProvider:(DAProvider *)provider aiIdx:(NSInteger)aiIdx {
    self = [super init];
    if (self) {
        _provider = [provider retain];
        _aiIdx = aiIdx;
        _messages = [[NSMutableArray alloc] init];
        _convCache = [[NSMutableDictionary alloc] init];
        _pending = [[NSMutableArray alloc] init];
        _expandedIds = [[NSMutableSet alloc] init];
        _thinkCollapsed337 = [[NSMutableSet alloc] init]; /* build337 */
        _revealDispThinkLen337 = -1; _revealThinkLen337 = -1;
        _attQueue251 = [[NSMutableArray alloc] init];
        _sigRing331 = [[NSMutableArray alloc] init]; /* build331 */
        _logSig331 = [[NSMutableDictionary alloc] init]; /* build331 */
        _compDedupOld331 = 1e9; _compDedupNew331 = 1e9; /* build331 */
        _nearBottom = YES; /* build184 上往下填满后自动上抬 */
        _histGate335 = (_aiIdx == 0); _histFresh335 = (_aiIdx == 0); _histAnchorIdx335 = -1; /* build336 只有Muse(主聊天不可删)进页默认门控;五家进页自动,点历史才门控 */
        _lastScrapedCount = -1;
        _lastRowCount = -1; _lastWindow276 = -1;
        _spacerH = -1;
        /* 开关态落盘恢复:重启先按上次桥确认真值显示,不回关;
           进 Chat 时 chatToggleState 触发桥回读校准,以桥为准 */
        { NSUserDefaults *ud443 = [NSUserDefaults standardUserDefaults];
          NSString *pid443 = ([_provider.providerId lowercaseString] ?: @"");
          id tv443 = [ud443 objectForKey:
              [NSString stringWithFormat:@"daToggle443_%@_thinking", pid443]];
          if ([tv443 isKindOfClass:[NSNumber class]])
              _thinkingOn = [tv443 boolValue];
          id wv443 = [ud443 objectForKey:
              [NSString stringWithFormat:@"daToggle443_%@_webSearch", pid443]];
          if ([wv443 isKindOfClass:[NSNumber class]])
              _webOn = [wv443 boolValue];
          id kv447 = [ud443 objectForKey:
              [NSString stringWithFormat:@"daToggle443_%@_work", pid443]];
          if ([kv447 isKindOfClass:[NSNumber class]])
              _workOn = [kv447 boolValue]; }
        _themeGen241 = -1; /* build297 哨兵根因:经典蓝浅色代次恰0,旧==0判首次吞掉第一次切主题重渲 */
    }
    return self;
}
- (DAProvider *)provider { return _provider; }
- (NSInteger)aiIdx { return _aiIdx; }
/* Muse 页面机制(常驻刮取轮询/生成看门狗)按 provider 认,不按
   下标:茶话会第二账号 VC 下标 7 同样是 muse.ai 页面,须同口径;
   历史门控/宿主身份仍只认主账号下标 0,不串单聊。 */
- (BOOL)isMuseProvider474 {
    return [[_provider.providerId lowercaseString] hasPrefix:@"muse"];
}
- (BOOL)generating { return _generating; }
- (BOOL)loggedInKnown { return _loggedInKnown; }
- (BOOL)loggedIn { return _loggedIn; }
/* ---- 桥进展/登录上次已知出口 ---- */
- (double)hostLastProgressAt443 {
    double bp = _bridge ? _bridge.lastProgressAt443 : 0;
    return bp > _lastProgress443 ? bp : _lastProgress443;
}
- (double)hostProgressAge443 {
    double at = [self hostLastProgressAt443];
    if (at <= 0) return -1;
    /* 本轮发送前的旧进展不冒充本轮心跳(容 1s 时钟/下桥时序) */
    if (_sendBase443 > 0 && at < _sendBase443 - 1.0) return -1;
    double age = [[NSDate date] timeIntervalSince1970] - at;
    return age < 0 ? 0 : age;
}
- (BOOL)hostBridgeGenerating443 {
    return _bridge ? _bridge.bridgeGenerating443 : _bridgeGen443;
}
- (NSInteger)hostLastKnownLogin443 {
    if (_bridge) return _bridge.lastKnownLogin443;
    /* 桥未建:直读桥落盘键 daLogin443_<provider>,不为查状态建桥 */
    NSString *k = [NSString stringWithFormat:@"daLogin443_%@",
        [_provider.providerId lowercaseString] ?: @""];
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:k];
    if ([v isKindOfClass:[NSNumber class]] &&
        ([v integerValue] == 0 || [v integerValue] == 1))
        return [v integerValue];
    return -1;
}
- (double)hostLastKnownLoginAt443 {
    if (_bridge) return _bridge.lastKnownLoginAt443;
    NSString *k = [NSString stringWithFormat:@"daLogin443_%@_at",
        [_provider.providerId lowercaseString] ?: @""];
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:k];
    return [v isKindOfClass:[NSNumber class]] ? [v doubleValue] : 0;
}
- (void)hostRefreshLogin474 {
    if (_bridge) [_bridge probeLogin291];
}
- (NSInteger)hostOnlineState474 {
    return _bridge ? _bridge.onlineState474 : -1;
}
- (double)hostOnlineAt474 {
    return _bridge ? _bridge.onlineAt474 : 0;
}
- (NSString *)hostCurrentURL474 {
    NSURL *u = _bridge ? [[_bridge webView] URL] : nil;
    return u ? [u absoluteString] : @"";
}
- (double)hostNewConvVerifiedAt481 { return _newConvVerifiedAt481; }
- (double)hostNewSideChatVerifiedAt484 {
    return _newSideChatVerifiedAt484;
}
- (NSArray *)hostTakeSendFailures443 {
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    NSMutableArray *q = [daSendFail443 objectForKey:qk];
    if (![q count]) return nil;
    NSArray *out = [[q copy] autorelease];
    [q removeAllObjects];
    return out;
}
- (void)turnRegister443:(NSString *)turnId mid:(NSString *)mid {
    if (![turnId length] || ![mid length]) return;
    if (!daTurnByMid443) daTurnByMid443 = [[NSMutableDictionary alloc] init];
    if (!daMidByTurn443) daMidByTurn443 = [[NSMutableDictionary alloc] init];
    NSString *old = [self turnIdForMid443:mid];
    if (old && ![old isEqualToString:turnId])
        [daMidByTurn443 removeObjectForKey:
            [NSString stringWithFormat:@"%p|%@", (void *)self, old]];
    [daTurnByMid443 setObject:turnId forKey:[self sendKey347:mid]];
    [daMidByTurn443 setObject:mid forKey:
        [NSString stringWithFormat:@"%p|%@", (void *)self, turnId]];
    if ([daTurnByMid443 count] > 256) { /* 上限:整清旧登记(在途靠 FIFO 兜底) */
        [daTurnByMid443 removeAllObjects];
        [daMidByTurn443 removeAllObjects];
        [daTurnByMid443 setObject:turnId forKey:[self sendKey347:mid]];
        [daMidByTurn443 setObject:mid forKey:
            [NSString stringWithFormat:@"%p|%@", (void *)self, turnId]];
    }
}
- (NSString *)turnIdForMid443:(NSString *)mid {
    if (![mid length]) return nil;
    return [daTurnByMid443 objectForKey:[self sendKey347:mid]];
}
- (NSString *)midForTurn443:(NSString *)turnId {
    if (![turnId length]) return nil;
    return [daMidByTurn443 objectForKey:
        [NSString stringWithFormat:@"%p|%@", (void *)self, turnId]];
}
- (void)sendRemoveAck443:(NSString *)mid {
    if (![mid length]) return;
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    NSMutableArray *q = [daSendQueue347 objectForKey:qk];
    [q removeObject:mid]; /* 只摘本条槽,不动连发其它槽序 */
}
- (void)enqueueSendFailure443:(NSString *)turnId method:(NSString *)method
                       detail:(NSString *)detail {
    if (![turnId length]) return; /* 无 turnId 网页气泡挂不上,只走原生气泡 */
    if (!daSendFail443) daSendFail443 = [[NSMutableDictionary alloc] init];
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    NSMutableArray *q = [daSendFail443 objectForKey:qk];
    if (!q) { q = [NSMutableArray array]; [daSendFail443 setObject:q forKey:qk]; }
    for (NSUInteger i = 0; i < [q count]; i++) {
        NSDictionary *d = [q objectAtIndex:i];
        if ([[d objectForKey:@"turnId"] isEqualToString:turnId] &&
            [[d objectForKey:@"method"] isEqualToString:(method ?: @"")])
            return; /* 同轮同因只报一次 */
    }
    [q addObject:[NSDictionary dictionaryWithObjectsAndKeys:
        turnId, @"turnId", method ?: @"send-failed443", @"method",
        [detail length] ? detail : @"发送失败，请重试", @"detail", nil]];
    while ([q count] > 32) [q removeObjectAtIndex:0];
}
/* build331 日志降噪:同key同签名(同计数)只记变化,变化必记 */
- (void)log331:(NSString *)key sig:(NSString *)sig line:(NSString *)line {
    if (!_logSig331) _logSig331 = [[NSMutableDictionary alloc] init];
    if ([[_logSig331 objectForKey:key] isEqualToString:sig]) return;
    if ([_logSig331 count] > 128) [_logSig331 removeAllObjects]; /* build346 上限 */
    [_logSig331 setObject:sig ?: @"" forKey:key];
    daHostCrumb([line UTF8String]);
}

/* build347 发送状态机实现:所有pending/sendFailed写入收口于此 */
- (NSString *)sendKey347:(NSString *)mid {
    return [NSString stringWithFormat:@"%p|%@", (void *)self, mid ?: @""];
}
- (int)sendState347:(DAMessage *)m {
    if (!m) return 2;
    NSNumber *st = [daSendState347 objectForKey:[self sendKey347:m.messageId]];
    if (st) return [st intValue];
    return m.pending ? 1 : (m.sendFailed ? 3 : 2); /* 未登记旧条按镜像兜底 */
}
- (NSUInteger)pendingActiveCount347 {
    NSUInteger n = 0;
    for (NSUInteger i = 0; i < [_pending count]; i++)
        if ([self sendState347:[_pending objectAtIndex:i]] != 2) n++;
    return n; /* build347 只数未定案,已确认登记条不冒充在途 */
}
- (DAMessage *)pendingById347:(NSString *)mid {
    if (![mid length]) return nil;
    for (NSUInteger i = 0; i < [_pending count]; i++) {
        DAMessage *m = [_pending objectAtIndex:i];
        if ([m.messageId isEqualToString:mid]) return m;
    }
    return nil;
}
- (void)cancelWatchdog347:(NSString *)mid {
    if (![mid length]) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(sendWatchdog:) object:mid];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(sendWatchdogFinal:) object:mid];
}
- (void)sendRegister347:(DAMessage *)m {
    if (!m || ![m.messageId length]) return;
    if (!daSendState347) daSendState347 = [[NSMutableDictionary alloc] init];
    if (!daSendTry347) daSendTry347 = [[NSMutableDictionary alloc] init];
    if (!daSendQueue347) daSendQueue347 = [[NSMutableDictionary alloc] init];
    NSString *k = [self sendKey347:m.messageId];
    [daSendState347 setObject:[NSNumber numberWithInt:1] forKey:k];
    [daSendTry347 setObject:[NSNumber numberWithInt:0] forKey:k];
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    NSMutableArray *q = [daSendQueue347 objectForKey:qk];
    if (!q) { q = [NSMutableArray array]; [daSendQueue347 setObject:q forKey:qk]; }
    [q addObject:m.messageId]; /* 一次提交一槽,重试再入一槽 */
    while ([q count] > 64) [q removeObjectAtIndex:0]; /* build347 槽位上限 */
    m.pending = YES; m.sendFailed = NO; m.sendAcked = NO;
    /* build347 登记表上限:已确认旧条逐出_pending(模型里仍在),
       containsObject/逐条扫描不再随发送次数无限变慢;失败条保留待重试 */
    while ([_pending count] > 64) {
        BOOL dropped = NO;
        for (NSUInteger i = 0; i < [_pending count]; i++) {
            DAMessage *old = [_pending objectAtIndex:i];
            if (old != m && [self sendState347:old] == 2) {
                [_pending removeObjectAtIndex:i]; dropped = YES; break;
            }
        }
        if (!dropped) break;
    }
    if ([daSendState347 count] > 512) { /* 状态表上限,清已定案旧键 */
        NSArray *keys = [[daSendState347 allKeys] copy];
        for (NSUInteger i = 0; i < [keys count] &&
             [daSendState347 count] > 256; i++) {
            NSString *kk = [keys objectAtIndex:i];
            if ([[daSendState347 objectForKey:kk] intValue] == 2) {
                [daSendState347 removeObjectForKey:kk];
                [daSendTry347 removeObjectForKey:kk];
            }
        }
        [keys release];
    }
}
- (BOOL)sendSettle347:(DAMessage *)m {
    if (!m || [self sendState347:m] == 2) return NO; /* 幂等:重复确认不重跑 */
    if (!daSendState347) daSendState347 = [[NSMutableDictionary alloc] init];
    [daSendState347 setObject:[NSNumber numberWithInt:2]
                       forKey:[self sendKey347:m.messageId]];
    m.pending = NO; m.sendFailed = NO;
    [self cancelWatchdog347:m.messageId]; /* 定案即停本条看门狗单链 */
    return YES;
}
- (BOOL)sendFail347:(DAMessage *)m {
    int st = [self sendState347:m];
    if (!m || st != 1) return NO; /* 已确认/已失败不被迟到失败翻案 */
    if (!daSendState347) daSendState347 = [[NSMutableDictionary alloc] init];
    [daSendState347 setObject:[NSNumber numberWithInt:3]
                       forKey:[self sendKey347:m.messageId]];
    m.pending = NO; m.sendFailed = YES;
    [self cancelWatchdog347:m.messageId];
    return YES;
}
- (void)sendReset347 {
    NSString *pfx = [NSString stringWithFormat:@"%p|", (void *)self];
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    [daSendQueue347 removeObjectForKey:qk];
    [daAckSig347 removeObjectForKey:qk];
    { NSArray *tk = [[daTurnByMid443 allKeys] copy];
      for (NSUInteger i = 0; i < [tk count]; i++)
          if ([[tk objectAtIndex:i] hasPrefix:pfx])
              [daTurnByMid443 removeObjectForKey:[tk objectAtIndex:i]];
      [tk release];
      NSArray *mk = [[daMidByTurn443 allKeys] copy];
      for (NSUInteger i = 0; i < [mk count]; i++)
          if ([[mk objectAtIndex:i] hasPrefix:pfx])
              [daMidByTurn443 removeObjectForKey:[mk objectAtIndex:i]];
      [mk release]; }
    NSArray *keys = [[daSendState347 allKeys] copy];
    for (NSUInteger i = 0; i < [keys count]; i++) {
        NSString *kk = [keys objectAtIndex:i];
        if ([kk hasPrefix:pfx]) {
            [daSendState347 removeObjectForKey:kk];
            [daSendTry347 removeObjectForKey:kk];
        }
    }
    [keys release];
}
- (NSString *)sendPopAck347 {
    NSString *qk = [NSString stringWithFormat:@"%p", (void *)self];
    NSMutableArray *q = [daSendQueue347 objectForKey:qk];
    if (![q count]) return nil; /* 无槽=重复/二次转发回执,弃 */
    NSString *mid = [[q objectAtIndex:0] retain];
    [q removeObjectAtIndex:0];
    return [mid autorelease];
}
/* build331 附件稳定token:kind+name+稳定段,不hash签名URL
   (query签名轮换/cover签名变化不再触发整表提交);
   稳定段=去query/fragment后最长>=12的路径段,无则name/id类字段 */
- (NSString *)stableAttToken331:(NSDictionary *)a {
    if (![a isKindOfClass:[NSDictionary class]]) return @"";
    NSString *kind = [[a objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [a objectForKey:@"kind"] : @"";
    NSString *name = [[a objectForKey:@"name"] isKindOfClass:[NSString class]] ? [a objectForKey:@"name"] : @"";
    NSString *tok = @"";
    NSArray *idKeys331 = [NSArray arrayWithObjects:@"id", @"fileId", @"shotKey", @"key", nil];
    for (NSUInteger i = 0; i < [idKeys331 count] && ![tok length]; i++) {
        id v = [a objectForKey:[idKeys331 objectAtIndex:i]];
        if ([v isKindOfClass:[NSString class]] && [v length]) tok = v;
    }
    if (![tok length]) {
        NSString *u = [[a objectForKey:@"link"] isKindOfClass:[NSString class]] ? [a objectForKey:@"link"] : @"";
        if (![u length]) u = [[a objectForKey:@"url"] isKindOfClass:[NSString class]] ? [a objectForKey:@"url"] : @"";
        if (![u length]) u = [[a objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [a objectForKey:@"cover"] : @"";
        if ([u hasPrefix:@"data:"])
            tok = [NSString stringWithFormat:@"data:%lu", (unsigned long)[u length]];
        else if ([u length]) {
            NSString *path = u;
            NSRange q = [path rangeOfString:@"?"]; if (q.location != NSNotFound) path = [path substringToIndex:q.location];
            q = [path rangeOfString:@"#"]; if (q.location != NSNotFound) path = [path substringToIndex:q.location];
            NSArray *parts = [path componentsSeparatedByCharactersInSet:
                [NSCharacterSet characterSetWithCharactersInString:@"/~_-."]];
            for (NSUInteger i = 0; i < [parts count]; i++) {
                NSString *t = [parts objectAtIndex:i];
                if ([t length] >= 12 && [t length] > [tok length]) tok = t;
            }
            if (![tok length] && ![name length]) tok = path; /* 无名无稳定段才退路径(已去签名query) */
        }
    }
    return [NSString stringWithFormat:@"%@|%@|%@", kind, name, tok];
}
/* build331 模型指纹:正文+thinking+sources+searchInfo+附件稳定token,
   不含不稳定messageId/签名URL;union输出与现模型同指纹=零提交 */
- (NSString *)sig331ForMessages:(NSArray *)msgs {
    unsigned long sh = (unsigned long)[msgs count] * 1315423911UL;
    for (NSUInteger mi = 0; mi < [msgs count]; mi++) {
        DAMessage *mm = [msgs objectAtIndex:mi];
        sh = sh * 33UL + [mm.role hash] + [mm.content hash] * 7UL
           + [mm.thinking hash] * 11UL + [mm.thinking length] * 13UL
           + [mm.searchInfo hash] * 17UL
           + (mm.liked ? 3UL : 0UL) + (mm.disliked ? 5UL : 0UL)
           + (mm.pending ? 19UL : 0UL) + (mm.sendFailed ? 23UL : 0UL)
           + [mm.sources count] * 29UL + [mm.attachments count] * 131UL;
        for (NSUInteger si = 0; si < [mm.sources count]; si++) {
            DASource *src = [mm.sources objectAtIndex:si];
            sh = sh * 31UL + [src.title hash] + [src.url hash] * 3UL
               + [src.site hash] * 5UL;
        }
        for (NSUInteger ai = 0; ai < [mm.attachments count]; ai++)
            sh = sh * 31UL + [[self stableAttToken331:
                [mm.attachments objectAtIndex:ai]] hash];
    }
    return [NSString stringWithFormat:@"%lu", sh];
}
- (void)clearSigRing331 {
    [_lastSig release]; _lastSig = nil;
    [_sigRing331 removeAllObjects];
}
/* build331 飞行退出统一finish:落位/顶替淡出/切走/失效全走此路,
   link/clone/真卡/状态一次清净,不留隐形气泡/残留克隆 */
- (void)finishFlight331Fade:(BOOL)fade331 {
    [_flightLink328 invalidate]; [_flightLink328 release]; _flightLink328 = nil;
    DAMessageCell *cell331 = (DAMessageCell *)_flightCell315;
    if (cell331) [cell331 finishSendFlight235]; /* build339 id被刮回替换也无条件恢复,不留占位空白 */
    [_flightCell315 release]; _flightCell315 = nil;
    [_flightMsgId315 release]; _flightMsgId315 = nil;
    UIView *clone331 = _flightClone328; _flightClone328 = nil;
    if (clone331) {
        if (fade331) {
            [clone331 setTag:24103];
            [UIView animateWithDuration:0.18 delay:0
                options:(2 << 16) | (1 << 1) | (1 << 2)
                animations:^{ [clone331 setAlpha:0]; }
                completion:^(BOOL f331) { (void)f331;
                    [clone331 removeFromSuperview]; [clone331 release]; }];
        } else {
            [clone331 removeFromSuperview]; [clone331 release];
        }
    }
    _entranceBusy = NO; _flightUntil312 = 0; _flightDestSet331 = NO;
    _flightGen312++; /* 旧到期回调凭代次作废 */
}
- (void)dealloc {
    /* build347 销毁顺序:先断一切回调源(perform/通知/timer/link/
       桥delegate/发送登记),再释放成员,回调不落半销毁对象 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_compLink326 invalidate]; [_compLink326 release]; _compLink326 = nil;
    [_claudePollTimer323 invalidate]; [_claudePollTimer323 release];
    _claudePollTimer323 = nil;
    [_flightLink328 invalidate]; [_flightLink328 release]; _flightLink328 = nil;
    if (_bridge && [_bridge respondsToSelector:@selector(setDelegate:)])
        [_bridge setDelegate:nil];
    [self sendReset347];
    [_buffered251 release]; [_attQueue251 release];
    [_revealQueue250 release]; [_revealDone250 release];
    [_revealKey248 release]; [_revealDisp248 release]; [_lastSig release];
    [_synthesizer release]; [_provider release]; [_bridge release]; [_table release];
    [_spacer release]; [_loadingLab release]; [_loadingMask release]; [_messages release]; [_pending release]; [_expandedIds release]; [_thinkCollapsed337 release];
    [_vidLink release]; [_vidName release]; [_vidStream release]; [_webGlass release];
    [_convCache release]; [_switchCid release]; [_clearCid313 release]; [_clearBan313 release]; /* build313 */
    [_flightCell315 release]; [_flightMsgId315 release]; /* build315 */
    [_flightClone328 release]; /* build328 link已在dealloc头invalidate */
    /* build331 dealloc漏释放补齐:fb/vid/关窗缓存/cid/签名环/日志表
       (_fbCard/_fbText/_vidCard等为addSubview后已release的assign不重复放) */
    [_fbOverlay removeFromSuperview]; [_fbOverlay release];
    [_fbChips release]; [_fbCategory release];
    if (_vidPlayer) { if ([_vidPlayer respondsToSelector:@selector(pause)]) [_vidPlayer performSelector:@selector(pause)]; [_vidPlayer release]; } /* build347 存活/响应守卫 */
    if (_vidWeb) { [_vidWeb stopLoading]; [_vidWeb release]; }
    [_vidMask removeFromSuperview]; [_vidMask release];
    [_closeWinMsgs release]; [_closeWinCid release]; [_lastCid327 release];
    [_sigRing331 release]; [_logSig331 release];
    [_pullPill333 removeFromSuperview]; [_pullPill333 release]; /* build333 lab/spin为子视图随pill释放不重复放 */
    [_histHint335 removeFromSuperview]; [_histHint335 release]; [_histAnchorSig335 release]; [_histLastSig335 release]; /* build335 */
    [_unreadSeen336 release]; [_unreadCid336 release]; [_unreadCounted336 release]; /* build336 */
    [_lastSubmitSig346 release]; [_convCacheAt346 release]; [_convCacheOrder346 release]; /* build346 */
    [_blockHint422 release]; /* build422 */
    [super dealloc];
}
- (void)status:(NSString *)t kind:(int)kind {
    daHostStatus((int)_aiIdx, t ? [t UTF8String] : "", kind);
}
- (UIScrollView *)hostScrollView {
    (void)[self view];   /* 确保 viewDidLoad 已建表 */
    return _table;
}
- (NSString *)currentTitle {
    NSArray *convs = _bridge ? _bridge.conversations : nil;
    for (NSUInteger i = 0; i < [convs count]; i++) {
        DAConversation *c = [convs objectAtIndex:i];
        if (c.active) return c.title;
    }
    if (_bridge && [_bridge.currentConversationId length]) {
        for (NSUInteger i = 0; i < [convs count]; i++) {
            DAConversation *c = [convs objectAtIndex:i];
            if ([c.convId isEqualToString:_bridge.currentConversationId])
                return c.title;
        }
    }
    return @"";
}
- (void)notifyState {
    daHostState((int)_aiIdx, _generating ? 1 : 0,
                _loggedInKnown ? (_loggedIn ? 1 : 0) : -1,
                [[self currentTitle] UTF8String]);
}
- (NSString *)latestAssistantText {
    /* 与 latestAssistantAttachmentsJSON 同一条消息口径:最新助手消息
       是附件-only(生图)时正文回空,不许跳过它拿更旧的正文,
       否则旧正文+新图错配、旧图串到下一条回复。 */
    for (NSInteger i = (NSInteger)[_messages count] - 1; i >= 0; i--) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) continue;
        if (![m.content length] && ![m.attachments count]) continue;
        return m.content ? m.content : @"";
    }
    return @"";
}
/* build415:最新助手消息附件(kind/name/url/cover)JSON,供网页层 DawnUI 渲染;
   与 latestAssistantText 同一条消息口径(附件-only 回复也认)。 */
- (NSString *)latestAssistantAttachmentsJSON {
    for (NSInteger i = (NSInteger)[_messages count] - 1; i >= 0; i--) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) continue;
        if (![m.content length] && ![m.attachments count]) continue;
        NSMutableArray *out = [NSMutableArray array];
        for (id a in m.attachments) {
            if (![a isKindOfClass:[NSDictionary class]]) continue;
            NSMutableDictionary *d = [NSMutableDictionary dictionary];
            for (NSString *k in [NSArray arrayWithObjects:@"kind", @"name", @"url", @"cover", @"link", nil]) {
                id v = [a objectForKey:k];
                if ([v isKindOfClass:[NSString class]] && [v length])
                    [d setObject:v forKey:k];
            }
            /* blob 是桥内地址,网页层打不开:带标记过去显示转换中,
               不给点了没反应的死按钮 */
            if ([[a objectForKey:@"blob"] boolValue])
                [d setObject:[NSNumber numberWithBool:YES] forKey:@"blob"];
            if ([d count]) [out addObject:d];
            if ([out count] >= 12) break;
        }
        if (![out count]) return @"[]";
        NSData *data = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
        return data ? [[[NSString alloc] initWithData:data
                                             encoding:NSUTF8StringEncoding] autorelease]
                    : @"[]";
    }
    return @"[]";
}
/* build422 思考/搜索增量出口:与 latestAssistantText 不同,思考-only
   最新条也认(深度思考期正文未出,旧口径跳过它拿上一条正文,
   网页层只剩三点干等——海报截图根因)。只认最新一条助手条:
   它是思考-only就回它的思考,不串上一轮思考。 */
- (DAMessage *)latestAssistantMsg422 {
    for (NSInteger i = (NSInteger)[_messages count] - 1; i >= 0; i--) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) continue;
        if (![m.content length] && ![m.thinking length] &&
            ![m.attachments count] && ![m.searchInfo length]) continue;
        return m;
    }
    return nil;
}
- (NSString *)latestAssistantThinking {
    DAMessage *m = [self latestAssistantMsg422];
    return m.thinking ? m.thinking : @"";
}
- (NSString *)latestAssistantSearchInfo {
    DAMessage *m = [self latestAssistantMsg422];
    return m.searchInfo ? m.searchInfo : @"";
}
/* build425 轮次证据:助手条数(正文/思考/附件/搜索任一有内容)。
   发送前记基线,条数涨=新一轮助手条真到了;正文与上一轮一字
   不差的真回复靠它认,旧回复在新条到之前条数不涨,不许冒充。
   六家同一模型口径。 */
- (NSInteger)assistantTurnCount425 {
    NSInteger n = 0;
    for (DAMessage *m in _messages) {
        if ([m.role isEqualToString:@"user"]) continue;
        if (![m.content length] && ![m.thinking length] &&
            ![m.attachments count] && ![m.searchInfo length]) continue;
        n++;
    }
    return n;
}
/* build425 最新助手条搜索来源(title/url/site/date/icon)JSON,
   与思考/搜索同一条消息口径,网页层 DawnUI 来源胶囊渲染。 */
- (NSString *)latestAssistantSourcesJSON425 {
    DAMessage *m = [self latestAssistantMsg422];
    if (![m.sources count]) return @"[]";
    NSMutableArray *out = [NSMutableArray array];
    for (id s in m.sources) {
        if (![s isKindOfClass:[DASource class]]) continue;
        DASource *src = (DASource *)s;
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        if ([src.title length]) [d setObject:src.title forKey:@"title"];
        if ([src.url length]) [d setObject:src.url forKey:@"url"];
        if ([src.site length]) [d setObject:src.site forKey:@"site"];
        if ([src.date length]) [d setObject:src.date forKey:@"date"];
        if ([src.icon length]) [d setObject:src.icon forKey:@"icon"];
        if ([d count]) [out addObject:d];
        if ([out count] >= 12) break;
    }
    if (![out count]) return @"[]";
    NSData *data = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
    return data ? [[[NSString alloc] initWithData:data
                                         encoding:NSUTF8StringEncoding] autorelease]
                : @"[]";
}
- (void)noteBlock422:(NSString *)hint {
    if (![hint length]) return;
    [_blockHint422 release]; _blockHint422 = [hint copy];
    _blockAt422 = [[NSDate date] timeIntervalSince1970];
}
- (NSString *)latestBlockHint {
    if (!_blockHint422 ||
        [[NSDate date] timeIntervalSince1970] - _blockAt422 > 120.0)
        return @"";
    return _blockHint422;
}
- (void)hostScrapeNow { [_bridge scrapeMessages]; } /* build422 看门狗重刮:桥observer失效时主动拉一轮 */
/* build431 重试附件+轮次校验:旧版重试只 sendText 正文,带附件
   失败条重试后附件丢失、只剩文字。现按附件本地 file URL 重建
   files(name/mime/b64)随重试下发;任一附件重建不了(远程 URL/
   文件已删)整条不发并明示,绝不静默降级纯文本。轮次校验:条
   须仍在本会话模型/待发表、provider 与 conversationId 与当前
   会话一致(后缀互认同 build337 口径),切会话后旧失败条不得
   重发进新会话。 */
- (BOOL)retryTurnValid431:(DAMessage *)m {
    if (!m) return NO;
    if (![_messages containsObject:m] && ![_pending containsObject:m])
        return NO;
    if ([m.providerId length] &&
        ![m.providerId isEqualToString:_provider.providerId]) return NO;
    if ([m.conversationId length] && [_lastCid327 length] &&
        ![m.conversationId isEqualToString:_lastCid327] &&
        ![_lastCid327 hasSuffix:m.conversationId] &&
        ![m.conversationId hasSuffix:_lastCid327]) return NO;
    return YES;
}
/* 附件逐家能力表(VC 第二道门,与宿主 36b 同口径):重试/直发
   绕过托盘时也预检,明确不支持类发送前明示不建 pending。 */
- (NSString *)attachCapError460:(NSArray *)files {
    if (![files count]) return nil;
    NSString *pid = _provider.providerId ?: @"";
    BOOL videoOK = [pid isEqualToString:@"doubao"] ||
                   [pid isEqualToString:@"kimi"] ||
                   [pid isEqualToString:@"gemini"] ||
                   [pid isEqualToString:@"qianwen"];
    BOOL audioOK = videoOK;
    if ([files count] > 10)
        return [NSString stringWithFormat:
            @"%@一次最多发10个附件，你选了%lu个，没发送",
            _provider.name, (unsigned long)[files count]];
    unsigned long long total = 0;
    for (NSUInteger i = 0; i < [files count]; i++) {
        NSDictionary *f = [files objectAtIndex:i];
        if (![f isKindOfClass:[NSDictionary class]]) continue;
        NSString *name = [f objectForKey:@"name"];
        if (![name isKindOfClass:[NSString class]]) name = @"附件";
        NSString *ext = [[name pathExtension] lowercaseString];
        NSString *b64 = [f objectForKey:@"b64"];
        unsigned long long approx = [b64 isKindOfClass:[NSString class]]
            ? (unsigned long long)([b64 length] * 0.75) : 0;
        total += approx;
        if (approx > 20ULL * 1024 * 1024)
            return [NSString stringWithFormat:
                @"「%@」超过%@单件20MB上限，没发送", name, _provider.name];
        NSArray *vid = [NSArray arrayWithObjects:@"mp4",@"mov",@"m4v",
            @"webm",@"mkv",@"avi",nil];
        NSArray *aud = [NSArray arrayWithObjects:@"mp3",@"m4a",@"wav",
            @"aac",@"ogg",@"opus",@"flac",nil];
        NSArray *exe = [NSArray arrayWithObjects:@"exe",@"msi",@"dmg",
            @"apk",@"ipa",nil];
        if ([vid containsObject:ext] && !videoOK)
            return [NSString stringWithFormat:
                @"%@不支持发视频附件「%@」，没发送", _provider.name, name];
        if ([aud containsObject:ext] && !audioOK)
            return [NSString stringWithFormat:
                @"%@不支持发音频附件「%@」，没发送", _provider.name, name];
        if ([exe containsObject:ext])
            return [NSString stringWithFormat:
                @"%@不支持发安装包/可执行文件「%@」，没发送",
                _provider.name, name];
    }
    if (total > 24ULL * 1024 * 1024)
        return [NSString stringWithFormat:
            @"附件超过%@总上限24MB，没发送", _provider.name];
    return nil;
}
- (NSString *)mimeForName460:(NSString *)name kind:(NSString *)kind {
    NSString *ext = [[name pathExtension] lowercaseString];
    NSDictionary *map = [NSDictionary dictionaryWithObjectsAndKeys:
        @"image/png",@"png", @"image/jpeg",@"jpg", @"image/jpeg",@"jpeg",
        @"image/gif",@"gif", @"image/webp",@"webp", @"image/heic",@"heic",
        @"image/heif",@"heif", @"image/bmp",@"bmp", @"image/svg+xml",@"svg",
        @"image/tiff",@"tiff", @"image/avif",@"avif",
        @"video/mp4",@"mp4", @"video/mp4",@"m4v",
        @"video/quicktime",@"mov", @"video/webm",@"webm",
        @"video/x-matroska",@"mkv", @"video/x-msvideo",@"avi",
        @"audio/mpeg",@"mp3", @"audio/mp4",@"m4a", @"audio/wav",@"wav",
        @"audio/aac",@"aac", @"audio/ogg",@"ogg", @"audio/ogg",@"opus",
        @"audio/flac",@"flac", @"text/plain",@"txt", @"text/markdown",@"md",
        @"text/csv",@"csv", @"application/json",@"json",
        @"text/plain",@"log", @"text/html",@"html", @"application/xml",@"xml",
        @"application/yaml",@"yaml", @"application/yaml",@"yml",
        @"application/pdf",@"pdf", @"application/msword",@"doc",
        @"application/vnd.openxmlformats-officedocument.wordprocessingml.document",@"docx",
        @"application/vnd.ms-excel",@"xls",
        @"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",@"xlsx",
        @"application/vnd.ms-powerpoint",@"ppt",
        @"application/vnd.openxmlformats-officedocument.presentationml.presentation",@"pptx",
        @"application/rtf",@"rtf", @"application/epub+zip",@"epub",
        @"application/zip",@"zip", @"application/vnd.rar",@"rar",
        @"application/x-7z-compressed",@"7z",
        @"application/x-tar",@"tar", @"application/gzip",@"gz", nil];
    NSString *mime = [map objectForKey:ext];
    if (mime) return mime;
    if ([kind isEqualToString:@"image"]) return @"image/png";
    if ([kind isEqualToString:@"video"]) return @"video/mp4";
    if ([kind isEqualToString:@"audio"]) return @"audio/mpeg";
    return @"application/octet-stream";
}
- (NSArray *)retryFiles431:(DAMessage *)m ok:(BOOL *)ok {
    if (ok) *ok = YES;
    if (![m.attachments count]) return nil;
    NSMutableArray *files = [NSMutableArray array];
    unsigned long long total443 = 0;
    for (NSUInteger i = 0; i < [m.attachments count]; i++) {
        NSDictionary *at = [m.attachments objectAtIndex:i];
        if (![at isKindOfClass:[NSDictionary class]]) {
            if (ok) *ok = NO; return nil;
        }
        NSString *url = [at objectForKey:@"url"];
        NSString *path = nil;
        if ([url isKindOfClass:[NSString class]] &&
            [url hasPrefix:@"file://"])
            path = [[NSURL URLWithString:url] path];
        /* 先查大小再读:总超 24MB 明示失败不下桥,不先整读 OOM */
        NSDictionary *attr443 = [path length]
            ? [[NSFileManager defaultManager] attributesOfItemAtPath:path
                                                               error:nil]
            : nil;
        id sz443 = [attr443 objectForKey:@"NSFileSize"];
        unsigned long long fsz443 = sz443
            ? ((unsigned long long (*)(id, SEL))objc_msgSend)(
                  sz443, @selector(unsignedLongLongValue)) : 0;
        if (!fsz443 || total443 + fsz443 > 24ULL * 1024 * 1024) {
            if (ok) *ok = NO; return nil;
        }
        total443 += fsz443;
        NSAutoreleasePool *pool443 = [[NSAutoreleasePool alloc] init];
        NSData *data = [NSData dataWithContentsOfFile:path
            options:1 /* NSDataReadingMappedIfSafe 映射读少一份拷贝 */
              error:nil];
        if (![data length]) {
            [pool443 release];
            if (ok) *ok = NO; return nil;
        }
        NSString *name = [at objectForKey:@"name"];
        if (![name isKindOfClass:[NSString class]] || ![name length])
            name = [path lastPathComponent] ?: @"attachment";
        NSString *ext = [[name pathExtension] lowercaseString];
        NSString *mime = [self mimeForName460:name
                                         kind:[at objectForKey:@"kind"]];
        if ([ext isEqualToString:@"heic"] ||
            [ext isEqualToString:@"heif"]) {
            /* 重试同托盘口径:HEIC 转 JPEG 再发,转失败整条不发 */
            extern NSData *UIImageJPEGRepresentation(id, double);
            id img460 = [UIImage imageWithContentsOfFile:path];
            NSData *jpg460 = img460
                ? UIImageJPEGRepresentation(img460, 0.92) : nil;
            if (![jpg460 length]) {
                [pool443 release];
                if (ok) *ok = NO; return nil;
            }
            data = jpg460;
            name = [[name stringByDeletingPathExtension]
                stringByAppendingPathExtension:@"jpg"];
            mime = @"image/jpeg";
        }
        [files addObject:[NSDictionary dictionaryWithObjectsAndKeys:
            name, @"name", mime, @"mime",
            [data base64EncodedStringWithOptions:0], @"b64", nil]];
        [pool443 release]; /* 原始 data/中间串即释放,只留 b64 本体 */
    }
    return files;
}
/* build422 网页层重试幂等:先查后台证据,已发送/在途绝不重发原消息;
   只有确认发送失败的待发条才走原重试路(cellDidTapRetry同口径)。 */
- (NSInteger)hostRetryPending { return [self hostRetryPending443:nil]; }
- (NSInteger)hostRetryPending443:(NSString *)turnId {
    DAMessage *m = nil;
    for (NSInteger i = (NSInteger)[_pending count] - 1; i >= 0; i--) {
        DAMessage *x = [_pending objectAtIndex:(NSUInteger)i];
        if (x.pending || x.sendFailed) { m = x; break; }
    }
    if (!m) return 0;
    [self hostScrapeNow];
    if ([self sendEvidenceFor:m]) {
        [self sendSettle347:m]; [self scheduleReload]; [self notifyState];
        daHostCrumb("build422 重试拦截 原条已发送只续等回复");
        return 1;
    }
    if ([self sendState347:m] == 1) return 3; /* 在途,不二次转发 */
    if (!m.sendFailed) return 3;
    if (![self retryTurnValid431:m]) {
        daHostCrumb("build431 重试拦截 轮次/会话已变不重发");
        return 3;
    }
    BOOL retryOk431 = YES;
    NSArray *retryFiles431 = [self retryFiles431:m ok:&retryOk431];
    if (!retryOk431) {
        [self status:@"附件已不在本机，无法带附件重试" kind:3];
        daHostCrumb("build431 重试拦截 附件重建失败不降级纯文本");
        return 3;
    }
    m.baseline = _lastScrapedCount >= 0 &&
        _lastScrapedCount < (NSInteger)[_messages count]
        ? _lastScrapedCount : (NSInteger)[_messages count];
    [self sendRegister347:m];
    NSString *tid443 = [turnId length] ? turnId
                       : [self turnIdForMid443:m.messageId];
    if (![tid443 length])
        tid443 = [NSString stringWithFormat:@"vc443-%ld-%lu",
                  (long)_aiIdx, (unsigned long)(++_sendSeq)];
    [self turnRegister443:tid443 mid:m.messageId];
    /* 手动重试同 turnId:摘恢复队列原条防双发(参数 turnId 与
       登记 turnId 都摘,原条被本次重试取代不报失败) */
    if (_bridge) {
        [_bridge cancelQueuedTurn443:tid443];
        if ([turnId length] && ![turnId isEqualToString:tid443])
            [_bridge cancelQueuedTurn443:turnId];
    }
    _sendBase443 = [[NSDate date] timeIntervalSince1970];
    _unreadArm336 = YES;
    [_unreadCounted336 release]; _unreadCounted336 = nil;
    _generating = YES;
    [self status:@"重新发送中…" kind:1];
    [self notifyState]; [self fullReload];
    if ([retryFiles431 count])
        [_bridge sendText:m.content files:retryFiles431 turnId:tid443];
    else [_bridge sendText:m.content retry:YES turnId:tid443];
    [self cancelWatchdog347:m.messageId];
    [self performSelector:@selector(sendWatchdog:) withObject:m.messageId
               afterDelay:12.0];
    daHostCrumb("build422 重试重发确认失败条");
    return 2;
}
/* 历史对话消息列表 JSON,供网页层 DawnUI 回填(此前切历史只清屏,
   消息永远不回来)。最近 60 条,正文截 20000 字防注入过大。 */
- (NSString *)messagesJSON {
    NSMutableArray *out = [NSMutableArray array];
    NSInteger total = (NSInteger)[_messages count];
    NSInteger from = total > 60 ? total - 60 : 0;
    for (NSInteger i = from; i < total; i++) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if (![m.content length] && ![m.attachments count] &&
            ![m.thinking length]) continue;
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        [d setObject:([m.role isEqualToString:@"user"] ? @"user" : @"ai")
              forKey:@"role"];
        NSString *c = m.content ? m.content : @"";
        if ([c length] > 20000) c = [c substringToIndex:20000];
        [d setObject:c forKey:@"text"];
        if ([m.thinking length]) {
            NSString *th = m.thinking;
            if ([th length] > 4000) th = [th substringToIndex:4000];
            [d setObject:th forKey:@"thinking"];
        }
        NSMutableArray *atts = [NSMutableArray array];
        for (id a in m.attachments) {
            if (![a isKindOfClass:[NSDictionary class]]) continue;
            NSMutableDictionary *ad = [NSMutableDictionary dictionary];
            for (NSString *k in [NSArray arrayWithObjects:
                     @"kind", @"name", @"url", @"cover", @"link", nil]) {
                id v = [a objectForKey:k];
                if ([v isKindOfClass:[NSString class]] && [v length]) {
                    /* build427 已发附件历史回填:本地 file:// 网页层
                       被沙箱挡,转 idmedia 通道(宿主 scheme handler
                       只放行 exports 子树),气泡缩略图/点开预览/
                       长按保存与实时发送一致,六家同。 */
                    if (([k isEqualToString:@"url"] ||
                         [k isEqualToString:@"cover"]) &&
                        [v hasPrefix:@"file://"]) {
                        NSString *fp = [[NSURL URLWithString:v] path];
                        if ([fp length]) {
                            NSCharacterSet *keep =
                                [NSCharacterSet characterSetWithCharactersInString:
                                    @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789/-._~"];
                            NSString *enc = [fp stringByAddingPercentEncodingWithAllowedCharacters:keep];
                            if ([enc length])
                                v = [@"idmedia://local"
                                     stringByAppendingString:enc];
                        }
                    }
                    [ad setObject:v forKey:k];
                }
            }
            if ([[a objectForKey:@"blob"] boolValue])
                [ad setObject:[NSNumber numberWithBool:YES] forKey:@"blob"];
            if ([ad count]) [atts addObject:ad];
            if ([atts count] >= 12) break;
        }
        if ([atts count]) [d setObject:atts forKey:@"atts"];
        /* build425 历史回填带搜索来源,气泡来源不只实时轮有 */
        NSMutableArray *srcs = [NSMutableArray array];
        for (id s in m.sources) {
            if (![s isKindOfClass:[DASource class]]) continue;
            DASource *src = (DASource *)s;
            NSMutableDictionary *sd = [NSMutableDictionary dictionary];
            if ([src.title length]) [sd setObject:src.title forKey:@"title"];
            if ([src.url length]) [sd setObject:src.url forKey:@"url"];
            if ([src.site length]) [sd setObject:src.site forKey:@"site"];
            if ([src.date length]) [sd setObject:src.date forKey:@"date"];
            if ([src.icon length]) [sd setObject:src.icon forKey:@"icon"];
            if ([sd count]) [srcs addObject:sd];
            if ([srcs count] >= 12) break;
        }
        if ([srcs count]) [d setObject:srcs forKey:@"srcs"];
        [out addObject:d];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:out
                                                   options:0 error:nil];
    return data ? [[[NSString alloc] initWithData:data
                                         encoding:NSUTF8StringEncoding]
                       autorelease]
                : @"[]";
}
- (void)viewDidLoad {
    [super viewDidLoad];
    UIView *v = [self view];
    /* build280 背景统一:DA层透明透出主卡同图/实底背板;旧滚动区已隐藏,
       主卡背板仍挡左卡,不透邻卡。 */
    [v setBackgroundColor:[UIColor clearColor]];
    [v setOpaque:NO];
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    [_table setDataSource:self]; [_table setDelegate:self];
    [_table setSeparatorStyle:UITableViewCellSeparatorStyleNone];
    [_table setBackgroundColor:[UIColor clearColor]]; /* build280 透出Chat背景 */
    [_table setOpaque:NO];
    [_table setShowsVerticalScrollIndicator:NO];
    [_table registerClass:[DAMessageCell class] forCellReuseIdentifier:@"msg"];
    if ([_table respondsToSelector:@selector(setEstimatedRowHeight:)])
        [_table setEstimatedRowHeight:140]; /* build178 切对话不逐行测高全表 */
    if ([_table respondsToSelector:@selector(setContentInsetAdjustmentBehavior:)])
        [_table setContentInsetAdjustmentBehavior:2]; /* Never:宿主inset为准,首条不钻头像下 */
    _spacer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 0)];
    [_table setTableHeaderView:_spacer];
    [v addSubview:_table];
    /* build332 顶部安全区:长气泡贴底时顶部钻到头像/状态胶囊后叠串;
       表上层加顶部渐隐(不挂表mask,气泡本体完整),头像区下沿淡出,
       不拦截触摸,六家同。宿主头像/状态在卡层之上不受影响。 */
    _topFade332 = [[UIView alloc] initWithFrame:CGRectZero];
    [_topFade332 setUserInteractionEnabled:NO];
    [_topFade332 setOpaque:NO];
    [_topFade332 setBackgroundColor:[UIColor clearColor]];
    { Class gl332 = NSClassFromString(@"CAGradientLayer");
      if (gl332) {
          id grad332 = [gl332 layer];
          [grad332 setFrame:CGRectZero];
          [[_topFade332 layer] addSublayer:grad332];
      } }
    [v addSubview:_topFade332];
    /* build335 进页只给提示不显历史:纯文字不拦截触摸,不垫底不改圆角;
       下拉胶囊建在其后恒在其上,拖动时提示让位三态胶囊 */
    _histHint335 = [[UILabel alloc] initWithFrame:CGRectZero];
    [_histHint335 setText:@""]; /* build349 去掉下拉文字提示 */
    [_histHint335 setTextAlignment:1 /* Center */];
    [_histHint335 setFont:[UIFont systemFontOfSize:14 weight:0.3]];
    [_histHint335 setTextColor:daLoadingThemeColor290()];
    [_histHint335 setAlpha:0.85];
    [_histHint335 setUserInteractionEnabled:NO];
    [_histHint335 setHidden:YES];
    [v addSubview:_histHint335];
    /* build333 下拉刷新推倒重做:旧UIRefreshControl无提示文案,且
       viewDidLayoutSubviews每轮重置contentInset+pinBottom抢offset,
       拖动中scrollViewDidScroll又扩窗30条reload补偿,三路打架=
       不跟手/没接收完0.8s定时弹回。改自绘液态玻璃胶囊:位移随
       overscroll逐帧1:1,三态文案,松手过阈值才扩15/刮取,保持
       位移等接收完成再平滑回位。短内容也要能下拉:alwaysBounce。 */
    [_table setBounces:YES];
    if ([_table respondsToSelector:@selector(setAlwaysBounceVertical:)]) {
        
        ((void (*)(id, SEL, BOOL))objc_msgSend)(_table,
            @selector(setAlwaysBounceVertical:), YES);
    }
    _pullState333 = -1;
    _pullPill333 = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 64, 36)]; /* build349 无文字 */
    [_pullPill333 setBackgroundColor:[UIColor clearColor]];
    [_pullPill333 setOpaque:NO];
    [_pullPill333 setUserInteractionEnabled:NO];
    [_pullPill333 setHidden:YES];
    daHostApplyGlass(_pullPill333, 18.0); /* 圆角=高/2胶囊 */
    _pullLab333 = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 64, 36)];
    [_pullLab333 setText:@""];
    [_pullLab333 setTextAlignment:1 /* Center */];
    [_pullLab333 setFont:[UIFont systemFontOfSize:13 weight:0.3]];
    [_pullLab333 setTextColor:daLoadingThemeColor290()];
    [_pullLab333 setUserInteractionEnabled:NO];
    [_pullPill333 addSubview:_pullLab333]; [_pullLab333 release];
    { Class sp333 = NSClassFromString(@"UIActivityIndicatorView");
      if (sp333) {
          _pullSpin333 = [[sp333 alloc] initWithActivityIndicatorStyle:100];
          [_pullSpin333 setFrame:CGRectMake(23, 9, 18, 18)];
          [_pullSpin333 setHidesWhenStopped:YES];
          if ([_pullSpin333 respondsToSelector:@selector(setColor:)])
              [_pullSpin333 setColor:daLoadingThemeColor290()];
          [_pullPill333 addSubview:_pullSpin333]; [_pullSpin333 release];
      } }
    [v addSubview:_pullPill333];
    /* build215 加载提示只留居中弹窗:透明拦截层无灰色蒙版底,默认隐藏 */
    _loadingMask = [[UIView alloc] init];
    [_loadingMask setBackgroundColor:[UIColor clearColor]];
    [_loadingMask setOpaque:NO];
    [_loadingMask setHidden:YES];
    [_loadingMask setUserInteractionEnabled:YES]; /* 点历史没加载出来时拦截聊天区,dock不在此层内 */
    /* build216 弹窗液态玻璃:宿主 applyGlassUnified 真 UIGlassEffect
       (regular 白雾,同工具栏/控制面板容器配方),不垫实底、不加手动白边;
       先给基准尺寸再上玻璃,updateLoadingLabel 尺寸变化时重申同步玻璃层 */
    UIView *lcard = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 220, 72)];
    [lcard setBackgroundColor:[UIColor clearColor]];
    [lcard setOpaque:NO];
    [lcard setUserInteractionEnabled:NO];
    [lcard setTag:21401];
    daHostApplyGlass(lcard, 20.0);
    [_loadingMask addSubview:lcard]; [lcard release];
    _loadingLab = [[UILabel alloc] init];
    [_loadingLab setText:@"对话记录加载中"];
    [_loadingLab setTextAlignment:1 /* Center */];
    [_loadingLab setFont:[UIFont systemFontOfSize:16 weight:0.3]];
    [_loadingLab setTextColor:daLoadingThemeColor290()];
    [_loadingLab setUserInteractionEnabled:NO];
    [_loadingMask addSubview:_loadingLab];
    [v addSubview:_loadingMask];
    [self updateLoadingLabel];
}
/* build335/336 门控范围(用户澄清):下拉加载针对①历史对话(左卡
   点开,六家)②不能删除主聊天的AI(核对六家只有Muse合成主聊天
   muse-main不可删,五家对话均为可删历史对话无主聊天行)进页。
   这两类只显「下拉刷新加载」不自动显尾部历史;其余(五家直接
   进页/切AI回来、新对话、清除)照常自动加载尾15。
   也不弹对话记录加载中拦截下拉;模型/缓存/刮取/锚点拼接照常在
   后台对账(不回退Muse刮取与主聊天串入修复),只是窗前历史不渲染。
   新发送/当前轮次(pending/发送失败待重试/live锁存/生成中末轮)
   锚定显形,回复追加照常;下拉过阈值才解门并沿用333分批15扩窗,
   窗到顶再刮取补更早,保锚点不抽。 */
- (NSString *)histSig335:(DAMessage *)m {
    /* build339 锚只认role+正文:pending file://与刮回https附件
       token必不同,带token锚必失配窗切掉用户条 */
    return [NSString stringWithFormat:@"%@\n%@",
        m.role ?: @"", [DAMessageMerger normalize:m.content]];
}
- (NSString *)histTailSig335:(DAMessage *)m {
    return [NSString stringWithFormat:@"%@|%lu|%lu|%lu", m.role ?: @"",
        (unsigned long)[m.content length], (unsigned long)[m.content hash],
        (unsigned long)[m.attachments count]];
}
- (BOOL)histAnchorMatch335:(NSInteger)i335 count:(NSInteger)count335 {
    if (i335 < 0 || i335 >= count335) return NO;
    return [[self histSig335:[_messages objectAtIndex:(NSUInteger)i335]]
        isEqualToString:_histAnchorSig335];
}
- (NSInteger)reconcileHistGate335 {
    if (!_histGate335) return _windowStart;
    NSInteger count335 = (NSInteger)[_messages count];
    if (count335 <= 0) {
        _windowStart = 0; _histTail335 = 0; _histCount335 = 0;
        [_histLastSig335 release]; _histLastSig335 = nil;
        return 0;
    }
    NSString *lastSig335 = [self histTailSig335:[_messages lastObject]];
    if (!_histAnchorSig335) {
        NSInteger base335 = -1;
        for (NSInteger i335 = 0; i335 < count335 && base335 < 0; i335++) {
            DAMessage *m335 = [_messages objectAtIndex:(NSUInteger)i335];
            if (m335.pending || m335.sendFailed ||
                [_pending containsObject:m335]) base335 = i335;
        }
        if (base335 < 0 && _liveLatch238 && _liveFromRow238 >= 0 &&
            _liveFromRow238 < count335 &&
            [[[_messages objectAtIndex:(NSUInteger)_liveFromRow238] role]
                isEqualToString:@"user"])
            base335 = _liveFromRow238;
        /* build336 Muse专属:generating单独不锚定历史。真机日志
           14:51:50首刮fb=1 gen=1 stop=0 think=0(末条历史首见被
           generatingState判growing)+think残留,旧版锚末轮整条
           历史自动显形+粒子,下拉提示形同虚设。Muse只认pending/
           liveLatch(本轮真发送)锚定;纯历史窗=条数零行,只显
           下拉刷新加载,下拉才分批15。五家口径不变。 */
        if (base335 < 0 && _generating && _aiIdx != 0) {
            for (NSInteger i335 = count335 - 1; i335 >= 0; i335--)
                if ([[[_messages objectAtIndex:(NSUInteger)i335] role]
                        isEqualToString:@"user"]) { base335 = i335; break; }
            if (base335 < 0) base335 = count335 - 1;
        }
        if (base335 < 0) { /* 纯历史:窗=条数,零行渲染 */
            _histTail335 = 0; _windowStart = count335; _histFresh335 = NO;
            _histCount335 = count335;
            [_histLastSig335 release]; _histLastSig335 = [lastSig335 copy];
            return count335;
        }
        _histAnchorSig335 = [[self histSig335:
            [_messages objectAtIndex:(NSUInteger)base335]] copy];
        _histAnchorIdx335 = base335;
        _histAnchorLen335 = (NSInteger)
            [[[_messages objectAtIndex:(NSUInteger)base335] content] length];
    } else if (_histCount335 > 0 && count335 != _histCount335 &&
               [lastSig335 isEqualToString:_histLastSig335]) {
        /* 条数变但尾条没变=前插/头部增删更早历史,锚位同量平移;
           尾部追加新回复尾签名必变,锚位不动 */
        _histAnchorIdx335 += count335 - _histCount335;
    }
    /* 锚按签名就近找;旧锚位仍命中走快速路,流式每tick不全表
       normalize长文 */
    NSInteger best335 = -1, bestDist335 = count335 + 1;
    if ([self histAnchorMatch335:_histAnchorIdx335 count:count335])
        best335 = _histAnchorIdx335;
    for (NSInteger i335 = 0; best335 < 0 && i335 < count335; i335++) {
        DAMessage *cand335 = [_messages objectAtIndex:(NSUInteger)i335];
        NSInteger clen335 = (NSInteger)[cand335.content length];
        if (clen335 > _histAnchorLen335 + 8 ||
            clen335 + 8 < _histAnchorLen335) continue; /* 长度预筛 */
        if (![self histAnchorMatch335:i335 count:count335]) continue;
        NSInteger d335 = i335 > _histAnchorIdx335
            ? i335 - _histAnchorIdx335 : _histAnchorIdx335 - i335;
        if (d335 < bestDist335) { bestDist335 = d335; best335 = i335; }
    }
    _histCount335 = count335;
    [_histLastSig335 release]; _histLastSig335 = [lastSig335 copy];
    if (best335 < 0) { /* 锚条被整表替换没了:按可见尾条数兜底不全显 */
        NSInteger base335 = count335 - _histTail335;
        if (base335 < 0) base335 = 0;
        if (base335 > count335) base335 = count335;
        _windowStart = base335; _histFresh335 = NO;
        return base335;
    }
    _histAnchorIdx335 = best335;
    _histTail335 = count335 - best335;
    _windowStart = best335; _histFresh335 = NO;
    return best335;
}
- (void)armHistGate335:(BOOL)fresh335 {
    /* 进页重置门控:旧下拉保持/回位一并收掉,其完成回调不许在门内扩窗 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullFinish333:) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullRetry333) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullTimeout333) object:nil];
    _pullLoading333 = NO; _pullWait333 = NO; _pullEnding333 = NO;
    _pullDidExpand335 = NO; /* build335 */
    _pullHold333 = 0; _histLazy332 = NO; _historyLoading = NO;
    if (_pullPill333) [_pullPill333 setHidden:YES];
    _histGate335 = YES; _histFresh335 = fresh335;
    if (_aiIdx == 0 && ![self pendingActiveCount347] && !_liveLatch238) /* build347 */ {
        /* build336 Muse进页无本轮发送:陈旧live/reveal队列清掉,
           历史末条不借粒子/逐字在门内显形;有pending/live不碰 */
        _liveText233 = NO; [self clearReveal248];
    }
    [_histAnchorSig335 release]; _histAnchorSig335 = nil;
    _histAnchorIdx335 = -1; _histTail335 = 0; _histAnchorLen335 = 0;
    _histCount335 = 0;
    [_histLastSig335 release]; _histLastSig335 = nil; _nearBottom = YES;
    [self reconcileHistGate335];
    if (_table) [self fullReload]; /* 当场藏窗前历史,不等下一轮刮取 */
    [self updateHistHint335];
    daHostCrumb([[NSString stringWithFormat:
        @"build335 进页门控历史 %@ fresh=%d 模型=%lu win=%ld 可见=%ld",
        _provider.providerId, fresh335,
        (unsigned long)[_messages count], (long)_windowStart,
        (long)((NSInteger)[_messages count] - _windowStart)] UTF8String]);
}
- (void)clearHistGate335 {
    if (!_histGate335) return;
    _histGate335 = NO; _histFresh335 = NO;
    [_histAnchorSig335 release]; _histAnchorSig335 = nil;
    _histAnchorIdx335 = -1; _histTail335 = 0; _histAnchorLen335 = 0;
    _histCount335 = 0;
    [_histLastSig335 release]; _histLastSig335 = nil;
    [self updateHistHint335];
    daHostCrumb([[NSString stringWithFormat:
        @"build335 下拉解门分批加载 %@ 模型=%lu win=%ld",
        _provider.providerId, (unsigned long)[_messages count],
        (long)_windowStart] UTF8String]);
}
- (void)disarmHistGate336 {
    /* build336 五家直接进页/切AI回来自动加载:解门显尾15(已扩窗
       位置不回退,窗只往前);旧下拉回调一并收掉不抢offset */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullFinish333:) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullRetry333) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullTimeout333) object:nil];
    BOOL wasGate336 = _histGate335;
    _pullLoading333 = NO; _pullWait333 = NO; _pullEnding333 = NO;
    _pullDidExpand335 = NO; _pullGate336 = NO;
    _pullHold333 = 0; _histLazy332 = NO; _historyLoading = NO;
    if (_pullPill333) [_pullPill333 setHidden:YES];
    _histGate335 = NO; _histFresh335 = NO;
    [_histAnchorSig335 release]; _histAnchorSig335 = nil;
    _histAnchorIdx335 = -1; _histTail335 = 0; _histAnchorLen335 = 0;
    _histCount335 = 0;
    [_histLastSig335 release]; _histLastSig335 = nil;
    if (wasGate336) {
        NSInteger count336 = (NSInteger)[_messages count];
        NSInteger tail336 = count336 > 15 ? count336 - 15 : 0;
        if (_windowStart > tail336) _windowStart = tail336;
        _nearBottom = YES;
        if (_table) [self fullReload];
    }
    [self updateHistHint335];
    daHostCrumb([[NSString stringWithFormat:
        @"build336 进页自动加载 %@ wasGate=%d 模型=%lu win=%ld",
        _provider.providerId, wasGate336,
        (unsigned long)[_messages count], (long)_windowStart] UTF8String]);
}
- (void)updateHistHint335 {
    if (!_histHint335) return;
    /* 门内且(历史未知待刮/窗前确有历史)才显;当前轮次已占满模型
       无更早可拉时不显,网页层/下拉胶囊显形时让位 */
    BOOL show335 = NO; /* build349 下拉功能保留,文字提示去掉 */
    [_histHint335 setHidden:!show335];
    if (!show335) return;
    CGRect b335 = [[self view] bounds];
    NSInteger vis335 = (NSInteger)[_messages count] - _windowStart;
    CGFloat y335 = vis335 > 0 ? _topInset + 64
        : _topInset + (b335.size.height - _topInset - _bottomInset) / 2 - 12;
    if (y335 < _topInset + 60) y335 = _topInset + 60;
    [_histHint335 setFrame:CGRectMake((b335.size.width - 220) / 2,
        y335, 220, 24)];
    [_histHint335 setTextColor:daLoadingThemeColor290()];
    [[self view] bringSubviewToFront:_histHint335];
    if (_pullPill333 && ![_pullPill333 isHidden])
        [[self view] bringSubviewToFront:_pullPill333];
}
- (void)updateLoadingLabel { /* build215 默认进入不加;只点历史加载时显弹窗,记录出来即隐 */
    if (_histGate335) _historyLoading = NO; /* build335 门内不弹加载框拦下拉 */
    if (!_loadingMask) { [self updateHistHint335]; return; }
    if ([_messages count] > 0) _historyLoading = NO;
    BOOL show = _historyLoading;
    [_loadingMask setHidden:!show];
    if (show) { CGRect b = [[self view] bounds];
        /* 透明拦截层非全屏:只盖聊天区,底部dock区不盖可切换dock;无灰色底 */
        CGFloat mh = b.size.height - _topInset - _bottomInset; if (mh < 120) mh = 120;
        [_loadingMask setFrame:CGRectMake(0, _topInset, b.size.width, mh)];
        UIView *lcard = [_loadingMask viewWithTag:21401];
        CGSize textSize = [_loadingLab sizeThatFits:CGSizeMake(b.size.width - 120, 100)];
        CGFloat maxW = b.size.width - 64; if (maxW < 160) maxW = 160;
        CGFloat cw = textSize.width + 56;
        if (cw < 220) cw = 220; if (cw > maxW) cw = maxW;
        CGFloat ch = textSize.height + 40;
        if (ch < 72) ch = 72;
        CGRect oldCardFrame = [lcard frame];
        [lcard setFrame:CGRectMake((b.size.width - cw) / 2, (mh - ch) / 2, cw, ch)];
        /* build216 尺寸变了重申玻璃:effect 层 frame 与弹窗同框,不留旧尺寸玻璃块;
           同尺寸不重申,免 layout 轮次里反复采样 */
        if (oldCardFrame.size.width != cw || oldCardFrame.size.height != ch)
            daHostApplyGlass(lcard, 20.0);
        [_loadingLab setTextColor:daLoadingThemeColor290()];
        [_loadingLab setFrame:CGRectMake((b.size.width - cw) / 2, (mh - ch) / 2, cw, ch)];
        [[self view] bringSubviewToFront:_loadingMask];
    }
    [self updateHistHint335]; /* build335 */
}
- (void)activate {
    /* build335/336 真进页才定门控:已是当前页时内部activate(发送/
       附件/开关/刷左卡)不重藏;Muse主聊天不可删进页门控,五家
       直接进页自动加载(点历史走hostSwitchConversation门控) */
    BOOL entry335 = !_isCurrent323;
    _isCurrent323 = YES; /* build323 当前AI标记,轮询启停唯一依据 */
    if (entry335 && _aiIdx == 0)
        [self armHistGate335:([_messages count] == 0)];
    else if (entry335) [self disarmHistGate336];
    if (!_bridge) {
        _bridge = [[DAWebBridge alloc] initWithProvider:_provider delegate:self];
        [_bridge setPresenter:(UIViewController *)daHostRootVC()];
    }
    /* build335 网页层脱同步自愈:原生未展开(_webShown=NO)但桥仍
       记展开(_loginVisible=YES,收起动画completion被打断/切页残留)
       时alpha1网页会透出叠原生,切入当场收回后台停放再挂载。 */
    if (!_webShown && [_bridge loginVisible]) [_bridge hideLogin];
    [_bridge attachToContainer:[self view]];
    /* build318 Muse加载前锁定展开尺寸为恒定真实尺寸,后台同尺寸 */
    if ([_bridge isMuse318]) [_bridge museLockFrame318:[self webFrameShown]];
    if (!_started) { _started = YES; [_bridge loadIfNeeded]; }
    else { [_bridge refreshConversations]; [_bridge scrapeMessages]; }
    if ([self isMuseProvider474]) [self startClaudePoll323]; /* build323 切入即常驻轮询,不等桥报gen/pending;茶话会第二账号同 */
    if (_generating) [self armGenTick316]; /* build346 切回恢复走秒单链 */
    if (_revealActive248) { /* build331 切回恢复逐字tick(deactivate停过) */
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(revealTick248) object:nil];
        [self scheduleReveal346:0.05]; /* build346 单链 */
    }
    [self notifyState];
}
- (void)deactivate {
    _isCurrent323 = NO; [self stopClaudePoll323]; /* build323 切走停轮询 */
    /* build335 切走同步收网页层(无动画定格):展开态切AI旧版不收,
       alpha1残留,切回挂载把VC view插回原生层下,网页从缝透出
       叠原生(截图电话/礼物/底部栏)。宿主按钮态由其dbShowWeb管,
       此处只定格本页网页层+恢复消息表交互。 */
    if (_webShown) {
        _webShown = NO; _webAnimGen++;
        _loginAutoShown = NO; _cloudAutoShown = NO;
        [_webGlass setHidden:YES];
        [_table setUserInteractionEnabled:YES];
        [[_bridge webView] setAlpha:0.001]; /* build337 先压alpha+清transform再定格,不闪整页不反放大 */
        [[_bridge webView] setTransform:daTransformMake(1, 0, 0)];
        [_bridge hideLogin];
        if (_webDirty337) { _webDirty337 = NO; [self scheduleReload]; } /* build337 切走补刷脏 */
    }
    if (_pullLoading333) [self pullFinish333:nil]; /* build333 切走收下拉保持 */
    /* build333 切走同步关视频预览+停后台video,不在后台继续播/占刮取 */
    if (_vidMask || _vidPending || _vidBg333) [self vidClosePopup];
    /* build331 切走停comp弹簧/flight/reveal tick,不在后台继续跑帧;
       reveal状态保留,activate恢复tick */
    [self compStop326];
    if (_flightClone328 || _flightCell315 || _flightLink328)
        [self finishFlight331Fade:NO];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(revealTick248) object:nil];
    /* build346 timer清理:切走停思考走秒/视频tick,后台不刷表;
       Claude轮询已stopClaudePoll323单例,genWatch保留防生成态卡死 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(genTick316) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(vidTick) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(vidAspectPoll:) object:nil];
    if (_synthesizer && [(DAAVSpeechSynthesizer *)_synthesizer isSpeaking])
        [(DAAVSpeechSynthesizer *)_synthesizer stopSpeakingAtBoundary:0];
}
- (void)setHostTopInset:(CGFloat)top bottomInset:(CGFloat)bottom {
    [self setHostTopInset:top bottomInset:bottom animDuration:0];
}
- (void)setHostTopInset:(CGFloat)top bottomInset:(CGFloat)bottom animDuration:(double)dur305 {
    /* build305 气泡过渡根因:切按住/文字/表情时bottomInset位移
       (快捷栏一两行44~74pt)旧版或<=60不动画瞬钉,或>60走
       setContentOffset animated系统短动画,与面板/快捷栏0.34s
       easeInOut不同拍=气泡一下顶上去突然落下面没过渡。
       宿主显式传dur=0.34时:spacer/inset先定终值,offset按
       spacer差补偿回旧视觉位,再同0.34 easeInOut动画到贴底
       终位,与表情展开/收缩、快捷栏消失/出现同起同止跟随。 */
    if (top == _topInset && bottom == _bottomInset) return;
    CGFloat kbDelta241 = bottom - _bottomInset;
    /* build306 完美过渡:连点改向先记呈现位移,新动画从眼睛
       正看到的位置接续,不从模型终位跳起。 */
    CGFloat curTy306 = 0;
    if (_table) { id pres306 = [[_table layer] presentationLayer];
        id ty306 = pres306 ? [pres306 valueForKeyPath:@"transform.translation.y"] : nil;
        if (ty306) curTy306 = [ty306 doubleValue]; }
    /* build298 重叠根因(表情面板截图):贴底判定只认_nearBottom,
       它只在用户拖动时更新,程序贴底/新消息后可长期为NO;面板升起
       bottomInset涨,末条停原位钻到快捷栏/输入栏后。改按涨前实测:
       末条底在旧可见底(快捷栏顶-4)上方40pt内=正贴底,涨后必抬;
       用户上滑看历史(末条底远在可见底上方)不抢滚动。 */
    BOOL wasAtBottom298 = _nearBottom || _spacerH > 0 || [self pendingActiveCount347] > 0 /* build347 */ || _liveLatch238; /* build327 发出气泡同跟随:pending/live恒贴底跟键盘面板,上滑历史无pending不抢 */
    if (_table && [_messages count] &&
        ![_table isDragging] && ![_table isDecelerating]) {
        CGFloat lastBottom298 = [_table contentSize].height
            - [_table contentOffset].y;
        CGFloat visBottom298 = [_table bounds].size.height; /* build338 表框底=快捷栏顶-4 */
        if (lastBottom298 <= visBottom298 + 40.0 &&
            lastBottom298 > visBottom298 - 240.0)
            wasAtBottom298 = YES;
    }
    _topInset = top; _bottomInset = bottom;
    /* build241 用户令:粒子避免输入法抬高影响。键盘升/收bottomInset
       build243粒子内嵌气泡自跟随,只同步发送克隆圆
       (输入栏同量移动),动画终点不被键盘顶错位。 */
    if (kbDelta241 > 0.5 || kbDelta241 < -0.5) {
        /* build335 收发同口径:贴底判定用wasAtBottom(含pending/live/
           接收中),不只认_nearBottom(程序贴底时常为NO,粒子/克隆
           会漏跟快捷栏实际高);飞行克隆逐帧按呈现位重算tip/dest,
           此处瞬移全量只给无飞行tick的回退圆,防动画期先跳终位。 */
        if (wasAtBottom298) [DAMessageCell daParticleShift241:-kbDelta241];
        UIView *clone241 = [[[self view] window] viewWithTag:24102];
        if (clone241 && !_flightLink328) {
            CGPoint cc241 = [clone241 center];
            [clone241 setCenter:CGPointMake(cc241.x, cc241.y - kbDelta241)];
            [self log331:@"kbclone" sig:[NSString stringWithFormat:@"%.0f", -kbDelta241]
                    line:[NSString stringWithFormat:@"build241 发送圆键盘同步 dy=%.0f", -kbDelta241]]; /* build331 节流 */
        }
    }
    /* build231 键盘升起气泡被快捷栏盖根因:旧版 bottomInset 变大只
       animate layoutIfNeeded,view 整页尺寸没变、无待布局标记时
       viewDidLayoutSubviews 不跑,contentInset/pinBottom 全没执行,
       末条停原位被抬起的快捷栏盖住。改同步套 inset+spacer,
       贴底时立即 pinBottom 把末条顶到快捷栏上方(所有AI共用);
       用户上滑离底(_nearBottom=NO)不抢滚动。 */
    [[self view] setNeedsLayout];
    if (_table) {
        /* build245 键盘收起/抬高闪出根因:宿主键盘动画只动输入栏/快捷栏,
           消息表inset+pinBottom在此同步瞬跳终位,气泡先闪到终位等键盘
           慢慢收。改大位移(键盘量级)时先按旧视觉位补偿offset,
           再动画滚到贴底终位与键盘同拍;spacer变化量一并补偿。 */
        /* build338 inset变当帧表框同步裁到新快捷栏顶,不等布局 */
        { CGRect vb338 = [[self view] bounds];
          CGFloat th338 = vb338.size.height - _bottomInset;
          if (th338 < 0) th338 = 0;
          [_table setFrame:CGRectMake(0, 0, vb338.size.width, th338)];
          [_table setClipsToBounds:YES]; }
        CGFloat oldOff245 = [_table contentOffset].y;
        CGFloat oldSpacer245 = _spacerH > 0 ? _spacerH : 0;
        [_table setContentInset:UIEdgeInsetsMake(_topInset + 56 + _pullHold333 /* build333 下拉保持位移不被inset重置吞掉 */ /* build321 贴顶留白避头像状态胶囊盖字 */, 0, 0 /* build338 表框已裁到快捷栏顶-4,inset底0防双扣 */, 0)];
        [_table setScrollIndicatorInsets:UIEdgeInsetsMake(_topInset + 56 + _pullHold333 /* build333 下拉保持位移不被inset重置吞掉 */ /* build321 贴顶留白避头像状态胶囊盖字 */, 0, 0 /* build338 表框裁剪 */, 0)];
        [self updateBottomAnchor];
        /* build261 气泡最低不贴快捷栏顶根因(表情面板截图):点表情先
           resignFirstResponder,键盘收起通知先把bottomInset降到dock位
           并启动0.32s键盘同步动画(_kbAnimUntil245);紧接着面板升起
           bottomInset再涨回快捷栏位,setHost调pinBottom被旧动画守卫
           直接吞掉,target=旧offset无动画,末条停dock位被快捷栏/输入栏
           盖住。inset已变=新终位取代旧键盘动画,清守卫让本次pin算
           出新target并按build245同拍动画过去,最低恒贴快捷栏顶-4。 */
        _kbAnimUntil245 = 0;
        if ((wasAtBottom298 || _spacerH > 0) && !_pullLoading333 && !_pullEnding333) { /* build298 末条最低恒在快捷栏顶上;build333 下拉期不抢 */
            [self pinBottom:NO];
            CGFloat target245 = [_table contentOffset].y;
            /* build325 气泡不跟键盘/+面板根因:键盘路与+面板抬升路
               宿主传dur=0,短内容spacer吸收offset不变,旧anim305
               不触发、kb>60分支又要求offset差>1、313小位移分支
               要求消息>1,单条刚发气泡全落空瞬跳/停原位被快捷栏
               盖。改inset大位移一律transform跟随:宿主没传时长
               按0.32同拍,单条也跟。 */
            /* build335 快捷栏实际高:键盘/表情/+面板/模式切换宿主都
               传动画时长,气泡最低位同拍跟随;dur=0是宿主瞬变(快捷
               栏行数/开关行重排、托盘/记录卡显隐,栏帧当帧落终位),
               收发进行中(飞行/pending/live/逐字接收)最低位须当帧
               跟到实际高,旧版默认0.32滞后=涨高时压快捷栏、落高时
               悬空。非收发期保留0.32过渡口径不变。 */
            BOOL live335 = _flightClone328 || _liveLatch238 ||
                [self pendingActiveCount347] > 0 || _revealActive248 /* build347 */;
            double effDur325 = dur305 > 0.01 ? dur305
                             : (live335 ? 0 : 0.32);
            BOOL anim305 = effDur325 > 0.01 &&
                (kbDelta241 > 8 || kbDelta241 < -8) &&
                ![_table isDragging] && ![_table isDecelerating];
            if (effDur325 <= 0.01) [self removeBubbleTrans312];
            /* build335 瞬变高清旧过渡呈现残留,最低位当帧落实际高 */
            /* build306 完美过渡根因(P1落P2截图):短内容一条气泡时
               快捷栏收起的高度全被表头spacer长高吸收,offset终始
               同为minY;build305动画条件只看offset差>1,恒不触发,
               spacer一长气泡当帧闪落P2。且UIView动画contentOffset
               本就不可靠。改视觉位移统一算:startTy=(旧spacer-
               旧offset+呈现位移)-(新spacer-新offset),终态先定格
               (inset/spacer/offset全终值),整表transform先顶回
               P1视觉位,再同0.34 easeInOut滑到0落P2;反向同理
               先压回P2再升P1。快捷栏空出的地方,气泡随空位
               慢慢落/升,中途不闪现、不瞬钉。 */
            CGFloat newSpacer306 = _spacerH > 0 ? _spacerH : 0;
            CGFloat startTy306 = (oldSpacer245 - oldOff245 + curTy306)
                               - (newSpacer306 - target245);
            /* build338 跟随位移同钳末条不越快捷栏顶 */
            { CGFloat slack338 = [_table bounds].size.height
                  - ([_table contentSize].height - target245);
              if (startTy306 > slack338) startTy306 = slack338; }
            if (startTy306 > 420) startTy306 = 420;
            if (startTy306 < -420) startTy306 = -420;
            if (anim305 && (startTy306 > 1 || startTy306 < -1)) {
                _kbAnimUntil245 = [[NSDate date] timeIntervalSince1970] + effDur325 + 0.02;
                CABasicAnimation *bt306 = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
                [bt306 setFromValue:[NSNumber numberWithDouble:startTy306]];
                [bt306 setToValue:[NSNumber numberWithDouble:0]];
                [bt306 setDuration:effDur325];
                [bt306 setTimingFunction:[CAMediaTimingFunction functionWithName:@"easeInEaseOut"]];
                [self removeBubbleTrans312]; /* build312 startTy已含呈现位,旧additive段清掉防双计 */
                [[_table layer] addAnimation:bt306 forKey:@"bubbleTrans306"];
                [self log331:@"follow" sig:[NSString stringWithFormat:@"%.2f/%.0f/%.0f/%.0f", effDur325, startTy306, newSpacer306, target245]
                        line:[NSString stringWithFormat:@"build325 气泡跟随过渡 transform dur=%.2f startTy=%.0f spacer %.0f->%.0f off %.0f->%.0f", effDur325, startTy306, oldSpacer245, newSpacer306, oldOff245, target245]]; /* build331 锚点日志同签名只记变化 */
            }
            else if (effDur325 > 0.01 && /* build335 瞬变高不补偿滞后 */
                     (startTy306 > 1 || startTy306 < -1) &&
                     ![_table isDragging] && ![_table isDecelerating]) { /* build325 单条也跟 */
                /* build313 inset小位移(输入栏收高/快捷栏重排)旧版
                   pin瞬钉终位无补偿,既有气泡当帧跳一截=发第二条
                   抖一下;小位移同走additive补偿滑过去不瞬跳 */
                [self compensateShift324FromSpacer:oldSpacer245
                                            offset:oldOff245
                                             curTy:0 duration:0.22 allowLarge:YES]; /* build324 inset跟随全额 */
                [NSObject cancelPreviousPerformRequestsWithTarget:self
                    selector:@selector(pinBottomDeferred) object:nil];
                [self performSelector:@selector(pinBottomDeferred)
                           withObject:nil afterDelay:0.26];
            }
            /* build298 面板/键盘动画被布局/通知打断时终位补钉:
               动画后末条底仍须在快捷栏顶上,不停中途重叠;
               build305 双向(涨/落)都补钉,落回不差一截。 */
            if ((anim305 && (startTy306 > 1 || startTy306 < -1)) || kbDelta241 > 60 || kbDelta241 < -60) { /* build306 双向到期补钉 */
                [NSObject cancelPreviousPerformRequestsWithTarget:self
                    selector:@selector(pinBottomDeferred) object:nil];
                [self performSelector:@selector(pinBottomDeferred)
                           withObject:nil afterDelay:(anim305 ? effDur325 + 0.04 : 0.38)];
            }
            _nearBottom = YES; /* build298 已贴底,后续布局同口径 */
        }
    }
    [self log331:@"anchor" sig:[NSString stringWithFormat:@"%.0f/%.0f/%d", _bottomInset, _spacerH, wasAtBottom298]
            line:[NSString stringWithFormat:@"build298 重叠末条贴快捷栏顶 bottomInset=%.0f spacer=%.0f wasAtBottom=%d", _bottomInset, _spacerH, wasAtBottom298]]; /* build331 锚点节流 */
}
- (void)traitCollectionDidChange:(id)prev333 {
    [super traitCollectionDidChange:prev333];
    /* build333 明暗即时:不靠重启,trait变当场重配可见行+加载框+网页color-scheme */
    if (prev333 && [prev333 userInterfaceStyle] == [[self traitCollection] userInterfaceStyle]) return;
    _themeReload297 = YES;
    [self scheduleReload];
    [self updateLoadingLabel];
    if (_loadingLab) [_loadingLab setTextColor:daLoadingThemeColor290()];
    if (_bridge && [_bridge webView]) {
        [[_bridge webView] setOverrideUserInterfaceStyle:[[self traitCollection] userInterfaceStyle]];
        [[_bridge webView] evaluateJavaScript:(daHostDark() != 0
            ? @"document.documentElement.style.colorScheme='dark'"
            : @"document.documentElement.style.colorScheme='light'")
            completionHandler:nil];
    }
    [[self view] setNeedsLayout];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    /* build241 换主题(含黑色)回聊天页:代次变整表重渲气泡文字 */
    { double r241 = 0, g241 = 0, b241 = 0;
      NSInteger gen241 = daHostTheme241(&r241, &g241, &b241);
      /* build443 日志修复:真后台不做主题可见行重配(日志见进后台
         同秒两轮重配),且不更新代次——回前台下一次layout代次仍
         不等,照常重配一次,不丢主题切换。 */
      if (gen241 != _themeGen241 &&
          (NSInteger)[[UIApplication sharedApplication] applicationState] != 2) { /* 2=UIApplicationStateBackground,桩头文件无此枚举 */
          BOOL first241 = (_themeGen241 < 0); /* build297 */
          _themeGen241 = gen241;
          /* build250 深色顶白底白:聊天页/表实底只在viewDidLoad按当时
             深浅定一次,切深色不更新恒白。代次变同步换底色。 */
          { [[self view] setBackgroundColor:[UIColor clearColor]]; /* build280 主题代次不重置实底盖Chat背景 */
            [[self view] setOpaque:NO];
            if (_table) { [_table setBackgroundColor:[UIColor clearColor]]; [_table setOpaque:NO]; }
            if (_loadingLab) [_loadingLab setTextColor:daLoadingThemeColor290()];
            daHostCrumb("build250 深色渐变底色同步"); }
          if (!first241 && [_messages count]) {
              /* build297 主题切换不再整表reload:旧路重置末15窗+贴底+
                 入场淡入=气泡空白跳位。只重配可见行,离屏靠配置键
                 含代次复用时自愈,窗口/滚动位保留。 */
              _themeReload297 = YES;
              [self scheduleReload];
              daHostCrumb("build297 主题切换只重配可见行");
          }
      } }

    CGRect b = [[self view] bounds];
    /* build338 定版:所有收到气泡不许比快捷栏低,包括历史记录。
       旧版表整页高+bottomInset只保末条,滚动/下拉历史气泡整片
       钻到快捷栏/输入栏/dock下可见。改表框底边恒裁到快捷栏
       顶-4(=H-_bottomInset,宿主按快捷行数/键盘/表情/+面板
       实际高推导),contentInset底改0防双扣;末条贴底口径不变。 */
    { CGFloat th338 = b.size.height - _bottomInset;
      if (th338 < 0) th338 = 0;
      [_table setFrame:CGRectMake(0, 0, b.size.width, th338)];
      [_table setClipsToBounds:YES]; }
    /* build332 顶部渐隐随inset/主题:高=topInset+44,头像区内近实底,
       下沿44pt淡到透明;深浅随系统,网页层展开时不压网页 */
    if (_topFade332) {
        CGFloat fh332 = _topInset + 44.0;
        if (fh332 < 44.0) fh332 = 44.0;
        [_topFade332 setFrame:CGRectMake(0, 0, b.size.width, fh332)];
        NSArray *subs332 = [[_topFade332 layer] sublayers];
        if ([subs332 count]) {
            id grad332 = [subs332 objectAtIndex:0];
            [grad332 setFrame:CGRectMake(0, 0, b.size.width, fh332)];
            /* build387 渐变签名缓存:宽高/inset/明暗未变不新建颜色数组重设 */
            static id s_grad387; static long s_gradSig387 = -1;
            BOOL dark332 = daHostDark() != 0;
            long gsig387 = (long)(b.size.width*2)*1000000L + (long)(fh332*2)*1000L
                         + (long)(_topInset*2) + (dark332?500000L:0);
            if (s_grad387 != grad332 || gsig387 != s_gradSig387) {
            s_grad387 = grad332; s_gradSig387 = gsig387;
            UIColor *base332 = dark332
                ? [UIColor colorWithRed:0.07 green:0.07 blue:0.09 alpha:0.96]
                : [UIColor colorWithRed:0.95 green:0.95 blue:0.97 alpha:0.96];
            UIColor *clear332 = [base332 colorWithAlphaComponent:0.0];
            [grad332 setColors:[NSArray arrayWithObjects:
                (id)[base332 CGColor], (id)[base332 CGColor],
                (id)[clear332 CGColor], nil]];
            double mid332 = fh332 > 0 ? (_topInset / fh332) : 0.7;
            if (mid332 < 0.1) mid332 = 0.1; if (mid332 > 0.95) mid332 = 0.95;
            [grad332 setLocations:[NSArray arrayWithObjects:
                [NSNumber numberWithDouble:0.0],
                [NSNumber numberWithDouble:mid332],
                [NSNumber numberWithDouble:1.0], nil]];
            }
        }
        if (!_webShown) [[self view] bringSubviewToFront:_topFade332];
    }
    /* build333 下拉胶囊恒在顶部渐隐之上(旧指示器被渐隐盖住=没提示) */
    if (_pullPill333 && !_webShown) [[self view] bringSubviewToFront:_pullPill333];
    [self updateLoadingLabel];
    /* 留白:快捷栏/输入框/dock不压正文,末条完整露在快捷栏上方 */
    [_table setContentInset:UIEdgeInsetsMake(_topInset + 56 + _pullHold333 /* build333 下拉保持位移不被inset重置吞掉 */ /* build321 贴顶留白避头像状态胶囊盖字 */, 0, 0 /* build338 表框裁剪 */, 0)];
    [_table setScrollIndicatorInsets:UIEdgeInsetsMake(_topInset + 56 + _pullHold333 /* build333 下拉保持位移不被inset重置吞掉 */ /* build321 贴顶留白避头像状态胶囊盖字 */, 0, 0 /* build338 表框裁剪 */, 0)];
    /* build313 布局路spacer/offset变化无补偿瞬跳:记旧视觉位,
       布局定格后补偿滑过去(动画期setHost已统一补偿不双计) */
    BOOL hadSpacer313 = _spacerH >= 0; /* 首布局spacer未定不补偿滑入 */
    CGFloat oldSpacer313 = _spacerH > 0 ? _spacerH : 0;
    CGFloat oldOff313 = _table ? [_table contentOffset].y : 0;
    [self updateBottomAnchor];
    /* 2026-12-28 用户令:消息气泡上下蒙版去掉,不挂渐变mask,完整显示 */
    [[_table layer] setMask:nil];
    /* build305 气泡过渡动画期布局不瞬钉终位打断跟随,到期补钉
       build333 下拉拖动/保持/回位期布局不pin不补偿,不抢手指offset */
    if ((_nearBottom || _spacerH > 0 || [self stickBottom334]) && !_pullLoading333 && !_pullEnding333 && /* build334 长内容spacer=0且_nearBottom陈旧时实测贴底也pin,末条不被快捷栏压 */
        ![_table isDragging] &&
        [[NSDate date] timeIntervalSince1970] >= _kbAnimUntil245) {
        [self pinBottom:NO]; /* build252 最低气泡恒跟快捷栏 */
        if (hadSpacer313 && [_messages count] > 1)
            [self compensateShift324FromSpacer:oldSpacer313
                                        offset:oldOff313
                                         curTy:0 duration:0.22 allowLarge:YES]; /* build324 布局inset跟随 */
    }
}
/* table */
/* build337 DeepSeek思考边想边显:生成中末条助手thinking自动展开
   (行高/布局同口径),手动收起记collapsed覆盖不被自动顶开,
   生成结束回折叠(手动展开过的不受影响)。 */
- (BOOL)thinkExpanded337:(DAMessage *)m row:(NSInteger)row {
    if ([m.messageId length] && [_expandedIds containsObject:m.messageId])
        return YES;
    if (!_generating || [m.role isEqualToString:@"user"] ||
        ![m.thinking length]) return NO;
    if (row != (NSInteger)[_messages count] - 1) return NO;
    if ([m.messageId length] &&
        [_thinkCollapsed337 containsObject:m.messageId]) return NO;
    return YES;
}
- (NSInteger)thinkSecs337 {
    if (!_generating || _genStart337 <= 0) return 0;
    NSInteger s337 = (NSInteger)([[NSDate date] timeIntervalSince1970] - _genStart337);
    return s337 > 0 ? s337 : 0;
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    NSInteger n = (NSInteger)[_messages count] - _windowStart;
    return n > 0 ? n : 0; /* build189 只渲末15条窗口 */
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    DAMessageCell *cell = [tv dequeueReusableCellWithIdentifier:@"msg" forIndexPath:ip];
    NSInteger mi = _windowStart + [ip row];
    if (mi < 0 || mi >= (NSInteger)[_messages count]) return cell;
    DAMessage *m = [self displayModel248:[_messages objectAtIndex:(NSUInteger)mi] row:mi]; /* build248 显示截断追赶,全量在_messages缓冲 */
    [cell setDelegate:self];
    /* build243 用户令:发送历史不刷粒子。live只标发送baseline之后
       新增的助手条(本轮回复);发送前的历史条/上一条回复永不因发送
       reload再粒子。无锁存的生成中只标末条。 */
    BOOL live233 = ![m.role isEqualToString:@"user"] &&
        (_liveLatch238 ? (mi > [self liveFromRow335]) /* build335 基线跟锚,不用发送时裸行号 */
                       : (_liveText233 && mi == (NSInteger)[_messages count] - 1));
    { double tr241 = 0, tg241 = 0, tb241 = 0;
      NSInteger gen241 = daHostTheme241(&tr241, &tg241, &tb241);
      [cell setThemeGen241:gen241];
      /* build241 气泡文字/粒子跟系统主题色,不再用AI品牌色 */
      m.thinkSecs337 = (_generating && mi == (NSInteger)[_messages count] - 1) ? [self thinkSecs337] : m.thinkSecs337; /* build337 思考计时盖章 */
      [cell configureWithModel:m expanded:[self thinkExpanded337:m row:mi]
                          dark:daHostDark() ? YES : NO
                        accent:[UIColor colorWithRed:tr241 green:tg241 blue:tb241 alpha:1]
                        liveText:live233]; }
    return cell;
}
- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger mi = _windowStart + [ip row];
    if (mi < 0 || mi >= (NSInteger)[_messages count]) return 140;
    DAMessage *m = [self displayModel248:[_messages objectAtIndex:(NSUInteger)mi] row:mi]; /* build248 高随逐字 */
    return [DAMessageCell heightForModel:m width:[[self view] bounds].size.width
                                expanded:[self thinkExpanded337:m row:mi]];
}
/* build333 下拉三常量:触发阈值64/保持位移52/胶囊高36(圆角18) */
- (CGFloat)pullExpand15_333 {
    /* 分批15条懒加载:只扩一段,测高只算新增批,offset同量补偿
       阅读锚点不动;窗只往前不回退(回退路在doReload一并堵) */
    if (_windowStart <= 0 || _expandingWindow) return 0;
    _expandingWindow = YES;
    NSInteger ns = _windowStart - 15; if (ns < 0) ns = 0;
    CGFloat addH = 0; CGFloat w = [[self view] bounds].size.width;
    for (NSInteger i = ns; i < _windowStart; i++) {
        DAMessage *m = [self displayModel248:
            [_messages objectAtIndex:(NSUInteger)i] row:i];
        addH += [DAMessageCell heightForModel:m width:w
            expanded:[self thinkExpanded337:m row:i]];
    }
    _windowStart = ns;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    [_table reloadData];
    _lastRowCount = (NSInteger)[_messages count];
    _lastWindow276 = ns; /* build276 扩窗同步事务基线 */
    [_table setContentOffset:CGPointMake(0,
        [_table contentOffset].y + addH) animated:NO];
    [CATransaction commit];
    _expandingWindow = NO;
    daHostCrumb([[NSString stringWithFormat:
        @"build333 下拉扩窗15 win=%ld 模型=%lu addH=%.0f",
        (long)ns, (unsigned long)[_messages count], addH] UTF8String]);
    return addH;
}
- (void)pullUpdate333 {
    /* 跟手:胶囊y=基准+下拉位移逐帧1:1,无动画无延迟;三态文案
       下拉加载更早/松开加载/加载中,主题色液态玻璃(建时上玻璃) */
    if (!_pullPill333 || !_table) return;
    if (_pullEnding333) return; /* 回位淡出动画自管,不被scroll藏掉 */
    if (_webShown) { [_pullPill333 setHidden:YES]; _pullState333 = -1; return; }
    CGFloat topLimit = -(_topInset + 56);
    CGFloat disp;
    if (_pullLoading333)
        disp = _pullHold333 + (_pullSettle333 - [_table contentOffset].y);
    else if ([_table isDragging] || [_table isDecelerating])
        disp = topLimit - [_table contentOffset].y;
    else disp = 0;
    if (disp < 0) disp = 0;
    if (disp <= 0.5 && !_pullLoading333) {
        if (![_pullPill333 isHidden]) [_pullPill333 setHidden:YES];
        _pullState333 = -1;
        [self updateHistHint335]; /* build335 未过阈值回弹恢复静态提示 */
        return;
    }
    if (_histHint335) [_histHint335 setHidden:YES]; /* build335 跟手胶囊显形时静态提示让位不叠字 */
    NSInteger state = _pullLoading333 ? 2 : (disp >= 64 ? 1 : 0);
    CGFloat bw = [[self view] bounds].size.width;
    [_pullPill333 setFrame:CGRectMake((bw - 64) / 2,
        _topInset + 8 + disp, 64, 36)];
    [_pullPill333 setAlpha:_pullLoading333 ? 1
        : (disp / 24 > 1 ? 1 : disp / 24)];
    [_pullPill333 setHidden:NO];
    [[self view] bringSubviewToFront:_pullPill333];
    if (state != _pullState333) {
        _pullState333 = state;
        [_pullLab333 setText:@""]; /* build349 无文字,转圈表状态 */
        [_pullLab333 setTextColor:daLoadingThemeColor290()];
        if (_pullSpin333) {
            if ([_pullSpin333 respondsToSelector:@selector(setColor:)])
                [_pullSpin333 setColor:daLoadingThemeColor290()];
            if (state >= 1) [_pullSpin333 startAnimating];
            else [_pullSpin333 stopAnimating];
        }
    }
}
- (void)scrollViewWillEndDragging:(UIScrollView *)sv withVelocity:(CGPoint)v
    targetContentOffset:(CGPoint *)target {
    (void)v;
    if (sv != _table || !target) return;
    CGFloat topLimit = -(_topInset + 56);
    CGFloat over = topLimit - [sv contentOffset].y;
    if (_pullLoading333) { /* 加载中再拉:回保持位,不重复触发 */
        target->y = _pullSettle333;
        return;
    }
    if (over < 64) return; /* 未过阈值:系统自然回弹,胶囊随位移收回 */
    /* build338 已清除后下拉仍显加载中+等刮取,旧媒体借刮取
       复活(录屏)。清除闩锁期模型空下拉不进加载态不刮取,
       只明示,自然回弹;点左卡历史才加载。 */
    if (daHostDrawerOpen338()) return; /* build338 左滑开卡不触发下拉全量加载 */
    if (_clearLatch313 && ![_messages count]) {
        [self status:@"已清除，下拉不恢复；点左卡历史可重新加载" kind:0];
        daHostCrumb("build338 已清除下拉不进加载态不刮取");
        return;
    }
    BOOL wasGate335 = _histGate335;
    _pullGate336 = wasGate335;
    _pullModelBefore336 = (NSInteger)[_messages count];
    [self clearHistGate335]; /* build335 下拉过阈值才解门分批加载,未拉不显历史 */
    /* 过阈值触发:先扩本地批15(锚点补偿),窗到顶才刮当前会话;
       保持位移52等接收/加载完再回位,不再0.8s定时弹回 */
    _pullLoading333 = YES; _pullEnding333 = NO;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullEndAnimDone333) object:nil];
    _pullHold333 = 52; _pullAt333 = [[NSDate date] timeIntervalSince1970];
    _nearBottom = NO; _histLazy332 = YES;
    CGFloat addH = [self pullExpand15_333];
    _pullDidExpand335 = wasGate335 || addH > 0; /* build335 本次下拉已显一批(本地扩窗/门内刮回尾批),完成时不再扩第二批 */
    /* build336 下拉失效条件一:清除闩锁期模型空,下拉不恢复已清除
       对话(防复活不放行),明示走左卡历史,不假装等刮取加载 */
    BOOL clearEmpty336 = _clearLatch313 && ![_messages count];
    if (clearEmpty336)
        [self status:@"已清除，下拉不恢复；点左卡历史可重新加载" kind:0];
    _pullWait333 = !clearEmpty336 && (_windowStart == 0 && _bridge != nil);
    _pullSettle333 = topLimit + addH - _pullHold333;
    if (wasGate335 && addH > 0) {
        /* build336 下拉失效条件二:门控批扩窗后回阅读锚点,批高
           远超一屏时新批全在屏外=看似没加载(日志win5->0
           addH=4320 destY=4034)。门控下拉落位露出一屏新批;
           非门控下拉保锚点口径不变 */
        CGFloat reveal336 = [[self view] bounds].size.height
            - _topInset - _bottomInset - 160;
        if (reveal336 < 240) reveal336 = 240;
        if (reveal336 > addH) reveal336 = addH;
        _pullSettle333 = topLimit + addH - reveal336 - _pullHold333;
        if (_pullSettle333 < topLimit - _pullHold333)
            _pullSettle333 = topLimit - _pullHold333;
        daHostCrumb([[NSString stringWithFormat:
            @"build336 门控下拉露批 addH=%.0f reveal=%.0f settle=%.0f",
            addH, reveal336, _pullSettle333] UTF8String]);
    }
    [_table setContentInset:UIEdgeInsetsMake(
        _topInset + 56 + _pullHold333, 0, 0, 0)]; /* build338 */
    [_table setScrollIndicatorInsets:UIEdgeInsetsMake(
        _topInset + 56 + _pullHold333, 0, 0, 0)]; /* build338 */
    target->y = _pullSettle333; /* 松手平滑落到保持位,不瞬跳 */
    [self pullUpdate333];
    daHostCrumb([[NSString stringWithFormat:
        @"build333 下拉触发 over=%.0f win=%ld 模型=%lu 等刮取=%d",
        over, (long)_windowStart, (unsigned long)[_messages count],
        _pullWait333] UTF8String]);
    if (_pullWait333) {
        [_bridge refreshConversations]; [_bridge scrapeMessages];
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(pullRetry333) object:nil];
        [self performSelector:@selector(pullRetry333)
            withObject:nil afterDelay:5.0];
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(pullTimeout333) object:nil];
        [self performSelector:@selector(pullTimeout333)
            withObject:nil afterDelay:12.0];
    } else {
        /* 本地批已加载完:短保持让加载中可见,再平滑回位 */
        [self performSelector:@selector(pullFinish333:)
            withObject:[NSNumber numberWithBool:NO] afterDelay:0.45];
    }
}
- (void)pullRetry333 { /* 刮取没回来先补刮一轮,不弹回 */
    if (!_pullLoading333 || !_pullWait333) return;
    daHostCrumb("build333 下拉等刮取5s补刮一轮不弹回");
    if (_bridge) [_bridge scrapeMessages];
}
- (void)pullTimeout333 { /* 兜底:12s仍无接收才回位并明示,不假装加载完 */
    if (!_pullLoading333) return;
    daHostCrumb("build333 下拉等刮取12s超时回位(未收到本轮接收)");
    /* build336 下拉失效条件三:门控下拉刮取无接收(空/无cid早退
       不回调)时门已解提示已没,模型仍空=无从再拉;回位后重arm
       门控恢复下拉提示,不全局放行自动加载 */
    BOOL rearm336 = _pullGate336 && ![_messages count];
    [self pullFinish333:nil];
    if (rearm336) {
        [self armHistGate335:YES];
        [self status:@"已同步" kind:0] /* build349 */;
    }
}
- (void)pullFinish333:(id)scrapedObj333 {
    BOOL scraped333 = [scrapedObj333 respondsToSelector:@selector(boolValue)]
        ? [scrapedObj333 boolValue] : NO;
    if (!_pullLoading333) return;
    if ([_table isDragging]) { /* 手指还按着不回位抢手,松手再收 */
        [self performSelector:@selector(pullFinish333:)
            withObject:scrapedObj333 afterDelay:0.30];
        return;
    }
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullRetry333) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullTimeout333) object:nil];
    /* 刮回新增更早条已入模型且窗随移保锚:再扩一段15显形,
       锚点同量补偿;本地批路触发时已扩过不重复扩 */
    if (scraped333 && _pullWait333 && _windowStart > 0 && !_histGate335 &&
        !_pullDidExpand335) { /* build335 进页重arm后旧下拉完成不许扩窗;一次下拉只扩一批 */
        CGFloat addH = [self pullExpand15_333];
        _pullSettle333 += addH;
    }
    /* build336 下拉失效条件四:窗已到顶且刮回无更早(刮取只含
       当前DOM,模型条数不变)时明示已是最早/暂无对话,不静默
       回位看似失效;门控批已显形的不在此列 */
    if (!_pullGate336 && scraped333 && _windowStart == 0 &&
        (NSInteger)[_messages count] == _pullModelBefore336)
        [self status:([_messages count] ? @"已是最早对话"
                                        : @"暂无对话可加载") kind:0];
    _pullGate336 = NO;
    _pullWait333 = NO; _pullLoading333 = NO; _histLazy332 = NO;
    _pullDidExpand335 = NO; /* build335 */
    _pullEnding333 = YES;
    CGFloat hold = _pullHold333; _pullHold333 = 0;
    CGFloat destY = _pullSettle333 + hold; /* 回到阅读锚点原位 */
    [_table setContentInset:UIEdgeInsetsMake(
        _topInset + 56, 0, 0, 0)]; /* build338 */
    [_table setScrollIndicatorInsets:UIEdgeInsetsMake(
        _topInset + 56, 0, 0, 0)]; /* build338 */
    [_table setContentOffset:CGPointMake(0, destY) animated:YES];
    if (_pullSpin333) [_pullSpin333 stopAnimating];
    _pullState333 = -1;
    [UIView animateWithDuration:0.32 delay:0
        options:(2 << 16) | (1 << 1) | (1 << 2)
        animations:^{
            CGRect f = [_pullPill333 frame];
            f.origin.y = _topInset + 8;
            [_pullPill333 setFrame:f];
            [_pullPill333 setAlpha:0];
        } completion:^(BOOL fin) { (void)fin;
            if (!_pullLoading333) [_pullPill333 setHidden:YES]; }];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullEndAnimDone333) object:nil];
    [self performSelector:@selector(pullEndAnimDone333)
        withObject:nil afterDelay:0.40];
    daHostCrumb([[NSString stringWithFormat:
        @"build333 下拉回位 scraped=%d win=%ld 模型=%lu destY=%.0f",
        scraped333, (long)_windowStart,
        (unsigned long)[_messages count], destY] UTF8String]);
}
- (void)pullEndAnimDone333 { _pullEnding333 = NO; }
- (void)pullScraped333 {
    /* 接收完成(零提交同内容也算收到)才回位;最短保持0.45s防
       触发前周期刮取回调抢跑瞬弹,UI合并刷16ms一并等到 */
    if (!_pullLoading333 || !_pullWait333) return;
    double elapsed = [[NSDate date] timeIntervalSince1970] - _pullAt333;
    double delay = elapsed < 0.45 ? (0.45 - elapsed) : 0.12;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pullFinish333:) object:nil];
    [self performSelector:@selector(pullFinish333:)
        withObject:[NSNumber numberWithBool:YES] afterDelay:delay];
}
- (void)scrollViewDidScroll:(UIScrollView *)sv {
    if (sv != _table) return;
    [self pullUpdate333]; /* 拖动/惯性/保持落位全程跟手 */
    if (![sv isDragging] && ![sv isDecelerating]) return;
    CGFloat remain = [sv contentSize].height - [sv contentOffset].y - [sv bounds].size.height;
    if (!_pullLoading333) _nearBottom = remain < 120; /* build338 表框裁剪,remain已是距贴底 */
    /* build333 上滑扩窗改15条一批;overscroll下拉区不扩(旧版拖动中
       扩30+reload补偿抢手指=不跟手),只在内容区接近窗顶时扩,
       offset同量补偿锚点不动 */
    CGFloat topLimit = -(_topInset + 56);
    /* build335 门内上滑/回弹不自动扩窗,只有下拉过阈值解门;
       回位期也不扩,一次下拉只扩一批不双批跳 */
    if (_windowStart > 0 && !_pullLoading333 && !_pullEnding333 &&
        !_histGate335 &&
        [sv contentOffset].y > topLimit + 4 &&
        [sv contentOffset].y < 240 - _topInset)
        [self pullExpand15_333];
}
- (void)updateBottomAnchor {
    if (!_table || !_spacer) return;
    CGFloat boundsH = [_table bounds].size.height;
    if (boundsH < 1) return;
    CGFloat w = [[self view] bounds].size.width;
    /* build276 DeepSeek系统架构优化:底锚是纯函数(模型窗/宽/inset/
       末条内容/逐字进度/展开态),签名未变直接复用spacer,不再每
       18ms逐字tick全窗测高。任一输入变签名必变,视觉口径不变。 */
    { DAMessage *last276 = [_messages lastObject];
      NSUInteger hash276 = last276 ? ([last276.content length] * 1315423911UL) ^ ([last276.thinking length] << 1) ^ [last276.attachments count] : 0; /* build322 签名不hash长正文,每tick成本与上下文无关 */
      /* build295 底锚签名补全窗附件/来源总数:非末条附件串行入模
         (build251)也改变总高,旧签名只看末条会复用旧spacer把末条
         顶进快捷栏。只数个数不测高,签名仍是纯函数廉价守卫。 */
      for (NSInteger i295 = _windowStart; i295 < (NSInteger)[_messages count]; i295++) {
          DAMessage *m295 = [_messages objectAtIndex:(NSUInteger)i295];
          hash276 = hash276 * 131 + [m295.attachments count] * 17 + [m295.sources count] * 7
                  + ([m295.searchInfo length] ? 3 : 0);
      }
      if (_anchorSigValid276 && _anchorSigCount276 == (NSInteger)[_messages count] &&
          _anchorSigWindow276 == _windowStart && _anchorSigReveal276 == _revealShown248 &&
          _anchorSigHash276 == hash276 && _anchorSigExpanded276 == [[_expandedIds description] hash] &&
          _anchorSigBounds276 > boundsH - 0.5 && _anchorSigBounds276 < boundsH + 0.5 &&
          _anchorSigW276 > w - 0.5 && _anchorSigW276 < w + 0.5 &&
          _anchorSigBottom276 > _bottomInset - 0.5 && _anchorSigBottom276 < _bottomInset + 0.5 &&
          _anchorSigTop276 > _topInset - 0.5 && _anchorSigTop276 < _topInset + 0.5)
          return;
      _anchorSigValid276 = YES; _anchorSigCount276 = (NSInteger)[_messages count];
      _anchorSigWindow276 = _windowStart; _anchorSigReveal276 = _revealShown248;
      _anchorSigHash276 = hash276; _anchorSigExpanded276 = [[_expandedIds description] hash]; _anchorSigBounds276 = boundsH;
      _anchorSigW276 = w; _anchorSigBottom276 = _bottomInset; _anchorSigTop276 = _topInset; }
    /* build183 底部锚定:内容不足一屏时表头 spacer 把消息顶到
       输入框正上方(旧上新下顺序不变),长内容 spacer=0 正常滚动,
       顶部 inset 避头像+状态气泡,底部 inset 末行不低于输入框 */
    /* build184 消息从上往下填:短内容贴头像区下方往下排;填满后
       pinBottom 自动上抬。build229 用户令(所有AI):输入法抬高时
       对话记录自动抬高,记录最低停快捷栏上面——短内容末条会被
       抬起的快捷栏盖住时 spacer 只补超出量把整组顶到快捷栏
       上方(不多顶,键盘收起 spacer 回0落回原位);长内容 spacer=0
       靠贴底跟随。bottomInset 已含快捷栏/输入栏/键盘高度。 */
    CGFloat contentH = 0;
    for (NSInteger i = _windowStart; i < (NSInteger)[_messages count]; i++) {
        DAMessage *m = [self displayModel248:[_messages objectAtIndex:(NSUInteger)i] row:i];
        contentH += [DAMessageCell heightForModel:m width:w
            expanded:[self thinkExpanded337:m row:i]];
    }
    /* build298 测高与表实际行高不一致时取大:低估会让spacer多顶,
       末条底被顶进快捷栏与之重叠 */
    { CGFloat rowsH298 = [_table contentSize].height
          - (_spacerH > 0 ? _spacerH : 0);
      if (rowsH298 > contentH) contentH = rowsH298; }
    CGFloat visibleBottom = boundsH; /* build338 表框底=快捷栏顶-4 */
    CGFloat contentBottom = _topInset + 56 /* build321 贴顶留白避头像状态胶囊盖字 */ + contentH;
    /* build252 用户令:气泡最低位置跟随快捷栏工具按钮,不管键盘唤起与否。
       旧spacer只补超出量(want=contentBottom-visibleBottom),短内容恒0
       停顶部、最低气泡不跟快捷栏。改底锚:内容不足一屏spacer填满
       空档,末条底恒停visibleBottom(=快捷栏顶-4);长内容spacer=0
       靠pinBottom贴底。键盘升/收bottomInset变,spacer同步增减跟随。 */
    CGFloat want = visibleBottom - contentBottom;
    if (want < 0 || contentH <= 0) want = 0;
    if (_spacerH >= 0 && want > _spacerH - 1 && want < _spacerH + 1) return;
    _spacerH = want;
    [_spacer setFrame:CGRectMake(0, 0, w, want)];
    [_table setTableHeaderView:_spacer];
}
/* build310 第二轮起抽搐根因(2026-12-29真机录屏逐帧:第一次发
   流畅,第二次发整表瞬跳上、回复到达再跳、第三次同):新行插入/
   回复长高时,高度差被表头spacer瞬缩吸收(短内容)或被
   pinBottom:grew的系统animated offset吸收(长内容),既有气泡
   当帧瞬移一整行高给新气泡让位;0.06s后pinBottomDeferred又
   瞬钉终位,把animated offset中途截断再跳一次。第一次发无既有
   气泡可跳所以流畅,第二轮起每轮必犯、随轮次累积。
   修:同build306视觉位移统一算——终态(spacer/offset)先瞬定格,
   整表transform顶回旧视觉位再同曲线滑到0,既有气泡慢慢升
   让位,不瞬跳;pin一律瞬钉不再animated offset双叠;动画期
   _kbAnimUntil245守卫挡布局/补钉瞬钉,到期补钉定格。
   delta守卫:本轮spacer/offset没真变不重启画(逐字tick18ms
   重启动画会把衰减重置、transform永不清零)。 */
- (CGFloat)curTableTy310 {
    if (!_table) return 0;
    id pres310 = [[_table layer] presentationLayer];
    id ty310 = pres310 ? [pres310 valueForKeyPath:@"transform.translation.y"] : nil;
    return ty310 ? [ty310 doubleValue] : 0;
}
- (void)compStop326 { /* build326 停弹簧并清transform */
    [_compLink326 invalidate]; [_compLink326 release]; _compLink326 = nil;
    _compActive326 = NO; _compTy326 = 0; _compVel326 = 0;
    if (_table) [_table setTransform:daTransformMake(1, 0, 0)];
}
- (void)compStep326:(id)link326 {
    /* build326 单临界阻尼弹簧: x''=-2ωx'-ω²x。ω由帧预算推导
       (见compensate),新delta只改x/ω,速度v原样保留=重定向
       速度连续,不再多段additive重启速度脉冲。半隐式欧拉
       子步保证ωdt稳定;速度饱和=vMax*帧率,单帧位移<=vMax。 */
    if (!_table || !_compActive326) { [self compStop326]; return; }
    double now326 = [link326 timestamp];
    double dt326 = _compLast326 > 0 ? now326 - _compLast326 : 1.0 / 120.0;
    _compLast326 = now326;
    if (dt326 <= 0) return;
    if (dt326 > 4.0 / 120.0) dt326 = 4.0 / 120.0; /* 卡帧不跳步 */
    NSInteger sub326 = (NSInteger)(_compOmega326 * dt326 / 0.5) + 1;
    if (sub326 > 32) sub326 = 32;
    double h326 = dt326 / sub326;
    for (NSInteger i326 = 0; i326 < sub326; i326++) {
        CGFloat acc326 = -2.0 * _compOmega326 * _compVel326
                         - _compOmega326 * _compOmega326 * _compTy326;
        _compVel326 += acc326 * h326;
        if (_compVel326 > _compVMax326) _compVel326 = _compVMax326;
        if (_compVel326 < -_compVMax326) _compVel326 = -_compVMax326;
        _compTy326 += _compVel326 * h326;
    }
    /* build331 弹簧x钳制:位移恒<=可视高一半,超限钳住并卸外向速度 */
    { CGFloat visH331 = [_table bounds].size.height;
      CGFloat lim331 = visH331 > 0 ? visH331 * 0.5 : 420;
      if (_compTy326 > lim331) { _compTy326 = lim331; if (_compVel326 > 0) _compVel326 = 0; }
      if (_compTy326 < -lim331) { _compTy326 = -lim331; if (_compVel326 < 0) _compVel326 = 0; } }
    CGFloat W326 = [_table bounds].size.width;
    if ((_compTy326 < 0.5 && _compTy326 > -0.5) &&
        _compVel326 < W326 / 120.0 && _compVel326 > -W326 / 120.0) {
        [self compStop326]; return; /* 终ty=0 */
    }
    /* build338 弹簧逐帧同钳:键盘/快捷高变时末条不越快捷栏顶 */
    { CGFloat slack338 = [_table bounds].size.height
          - ([_table contentSize].height - [_table contentOffset].y);
      if (_compTy326 > slack338) {
          _compTy326 = slack338;
          if (_compVel326 > 0) _compVel326 = 0;
      } }
    [_table setTransform:daTransformMake(1, 0, _compTy326)];
}
- (void)removeBubbleTrans312 { /* build312 清全部补偿动画(键盘路接管前防双计) */
    if (!_table) return;
    NSArray *keys312 = [[_table layer] animationKeys];
    for (NSUInteger i312 = 0; i312 < [keys312 count]; i312++) {
        NSString *k312 = [keys312 objectAtIndex:i312];
        if ([k312 hasPrefix:@"bubbleTrans"])
            [[_table layer] removeAnimationForKey:k312];
    }
    [self compStop326]; /* build326 弹簧同清防模型transform残留 */
}
- (void)compensateShift310FromSpacer:(CGFloat)oldSpacer310
                              offset:(CGFloat)oldOff310
                               curTy:(CGFloat)curTy310
                            duration:(double)dur310 {
    [self compensateShift324FromSpacer:oldSpacer310 offset:oldOff310
        curTy:curTy310 duration:dur310 allowLarge:NO];
}
/* build324 delta上千根治(323日志逐行定案):delta=1132是切对话
   count2->5整表历史加载被当流式让位补偿;delta=1004紧接下一轮
   count5->5 pres=1012同跳重复计;delta=-126 raw=-532叠pres=406
   残留段;delta=669 count6->6键盘/面板后pin目标跳变。共同根:
   非流式重定位(切对话/历史/整表/inset跳变)也走让位补偿,
   分段摊2.47s整表滑上千pt=抽。修:doReload/reveal路
   |rawDelta|>180判重定位——清旧段、终态直接定格不补偿,
   正常流式单次delta只剩真实涨行(<=约90,segs<=2);
   键盘/inset跟随路allowLarge保留全额跟随(305口径)。 */
- (void)compensateShift324FromSpacer:(CGFloat)oldSpacer310
                              offset:(CGFloat)oldOff310
                               curTy:(CGFloat)curTy310
                            duration:(double)dur310
                          allowLarge:(BOOL)allowLarge324 {
    if (!_table || [_table isDragging] || [_table isDecelerating]) return;
    (void)curTy310;
    CGFloat newSpacer310 = _spacerH > 0 ? _spacerH : 0;
    CGFloat newOff310 = [_table contentOffset].y;
    CGFloat delta310 = (oldSpacer310 - oldOff310) - (newSpacer310 - newOff310);
    { CGFloat pres324 = [self curTableTy310];
      if (delta310 > [_table bounds].size.width / 120.0 * 24 || delta310 < -[_table bounds].size.width / 120.0 * 24)
          [self log331:@"deltacomp" sig:[NSString stringWithFormat:@"%.0f/%ld/%.0f", delta310, (long)[_messages count], _bottomInset]
                  line:[NSString stringWithFormat:
              @"build324 delta构成 raw=%.0f pres=%.0f spacerDelta=%.0f offDelta=%.0f count=%ld win=%ld bottomInset=%.0f allowLarge=%d",
              delta310, pres324, newSpacer310 - oldSpacer310,
              newOff310 - oldOff310, (long)[_messages count],
              (long)_windowStart, _bottomInset, allowLarge324]]; /* build331 节流 */
      /* build325 DeepSeek新算法 ListState:HISTORY(非生成非reveal
         且位移超过可视高=内容整体替换)清pending直接定位;
         STREAM/SETTLE走pending帧预算补偿;USER_SCROLL入口已挡。
         无180pt魔数,阈值=可视高(物理量)。 */
      CGFloat visH325 = [_table bounds].size.height;
      BOOL stream325 = _generating || _revealActive248; /* build331 仅记日志,重定位不再豁免流式 */
      /* build326 负delta没被挡根因:日志gen=0且reveal已完=
         SETTLE非STREAM,325守卫只挡STREAM;且冻结=瞬跳本身
         也是抽。改:负增量净额并入单弹簧位移(见下),不新起
         反向段、不瞬跳;高度震荡源已由行高只增不减消除。 */
      (void)stream325;
      /* build331 超可视高=重定位定格(流式同样,大delta弹簧滑整屏=抽);
         可视高一半~一倍之间由下方x钳制吸收,不整屏滑 */
      if (!allowLarge324 && visH325 > 0 &&
          (delta310 > visH325 || delta310 < -visH325)) {
          [self removeBubbleTrans312]; /* 清残留段防下一轮pres叠加 */
          [self log331:@"relocate" sig:[NSString stringWithFormat:@"%.0f/%.0f/%d", delta310, newOff310, stream325]
                  line:[NSString stringWithFormat:
              @"build331 重定位定格不清偿 raw=%.0f pres=%.0f off %.0f->%.0f stream=%d",
              delta310, pres324, oldOff310, newOff310, stream325]];
          return;
      } }
    /* build326 反向段净额并入单弹簧位移(见下),不再清段重启。 */
    if (delta310 > -1 && delta310 < 1) return; /* build310 无真位移不重启画,残留transform自然衰减清零 */
    /* build321 补偿重复定格根因(日志off686->762 delta75连记四次):
       reveal tick内layoutIfNeeded触发viewDidLayoutSubviews先pin+补偿,
       reveal路再同delta补偿一次,additive段同向叠加=上下抽。
       同签名(oldOff/newOff/delta)0.6s内只加一段,重复定格直接跳过。 */
    { /* build331 dedup改实例变量:原static六家VC共享,切AI误杀/误放 */
      double now321 = [[NSDate date] timeIntervalSince1970];
      if (now321 - _compDedupAt331 < 2.0 / 120.0 &&
          oldOff310 > _compDedupOld331 - 1 && oldOff310 < _compDedupOld331 + 1 &&
          newOff310 > _compDedupNew331 - 1 && newOff310 < _compDedupNew331 + 1 &&
          delta310 > _compDedupDelta331 - 1 && delta310 < _compDedupDelta331 + 1) {
          [self log331:@"compdedup" sig:[NSString stringWithFormat:@"%.0f/%.0f", oldOff310, delta310]
                  line:@"build321 补偿重复定格跳过不叠段"]; /* build331 节流 */
          return;
      }
      _compDedupAt331 = now321; _compDedupOld331 = oldOff310;
      _compDedupNew331 = newOff310; _compDedupDelta331 = delta310; }
    /* build326 单弹簧补偿(325日志delta正负交替/dur恒0.22/
       active段频繁重启):旧additive多段每段ease重启速度脉冲,
       调用方dur=0.22下限使帧预算公式need=|Δ|*1.5/W恒小于
       0.22不生效。改单临界阻尼弹簧:位移x=呈现ty+Δ(负Δ净额
       并入不新起反向段),速度v原样保留重定向连续;角频ω由
       帧预算推导:临界阻尼峰值速度=|x|ω/e,令峰值=速度预算
       V=v_max*帧率=W,ω=e*W/max(|x|,v_max),无固定时长下限。
       allowLarge键盘/inset跟随:峰值速度=1.5|x|/键盘时长
       (easeInEaseOut导数峰值1.5),ω=e*1.5/时长同拍。 */
    { CGFloat W326 = [_table bounds].size.width;
      if (W326 < 1) W326 = 1;
      CGFloat pres326 = _compActive326 ? _compTy326 : [self curTableTy310];
      /* 清旧additive/跟随动画段,呈现位已并入x防双计;弹簧状态保留 */
      NSArray *keys326 = [[_table layer] animationKeys];
      for (NSUInteger ki326 = 0; ki326 < [keys326 count]; ki326++) {
          NSString *k326 = [keys326 objectAtIndex:ki326];
          if ([k326 hasPrefix:@"bubbleTrans"])
              [[_table layer] removeAnimationForKey:k326];
      }
      CGFloat x326 = pres326 + delta310;
      /* build331 x钳制可视高比例:弹簧位移<=可视高一半 */
      { CGFloat visH331 = [_table bounds].size.height;
        CGFloat lim331 = visH331 > 0 ? visH331 * 0.5 : 420;
        if (x326 > lim331) x326 = lim331;
        if (x326 < -lim331) x326 = -lim331; }
      /* build338 补偿位移不许把末条压到快捷栏下:ty上限=
         表框底-末条模型底(slack);贴底时slack≈0,ty恒<=0,
         新气泡从快捷栏后升起不露栏下;历史/短内容slack为正
         只许滑到末条底贴快捷栏顶为止。 */
      { CGFloat slack338 = [_table bounds].size.height
            - ([_table contentSize].height - [_table contentOffset].y);
        if (x326 > slack338) x326 = slack338; }
      CGFloat ax326 = x326 < 0 ? -x326 : x326;
      CGFloat vMaxFrame326 = W326 / 120.0;
      if (allowLarge324 && dur310 > 0.01) {
          _compOmega326 = 2.718281828 * 1.5 / dur310;
          _compVMax326 = 1.5 * (ax326 > vMaxFrame326 ? ax326 : vMaxFrame326) / dur310;
      } else {
          /* 加速度预算:一帧速度变化不超速度预算/行高穿越时间,
             A=V^2/行高(行高=正文字号15.5*行高比1.45物理量),
             omega<=sqrt(A/|x|)=W/sqrt(|x|*行高),小位移不过刚脉冲 */
          CGFloat lineH326 = 15.5 * 1.45;
          CGFloat omVel326 = 2.718281828 * W326 /
              (ax326 > vMaxFrame326 ? ax326 : vMaxFrame326);
          CGFloat omAcc326 = W326 / sqrt((ax326 > vMaxFrame326 ? ax326 : vMaxFrame326) * lineH326);
          _compOmega326 = omVel326 < omAcc326 ? omVel326 : omAcc326;
          _compVMax326 = W326; /* 速度预算=v_max*帧率,单帧<=v_max */
      }
      /* build331 omega下限:大x时omega被加速度预算压到极低,
         settle=5/omega拖数秒整表慢慢漂;下限保settle<=0.9s,
         峰值速度仍由vMax钳制不脉冲 */
      if (_compOmega326 < 5.0 / 0.9) _compOmega326 = 5.0 / 0.9;
      if (!_compActive326) _compVel326 = 0;
      _compTy326 = x326;
      _compActive326 = YES;
      [_table setTransform:daTransformMake(1, 0, _compTy326)];
      if (!_compLink326) {
          _compLast326 = 0;
          _compLink326 = [[objc_getClass("CADisplayLink")
              displayLinkWithTarget:self selector:@selector(compStep326:)] retain];
          [_compLink326 addToRunLoop:[objc_getClass("NSRunLoop") mainRunLoop]
                             forMode:NSRunLoopCommonModes];
      }
      double settle326 = 5.0 / _compOmega326; /* 临界阻尼衰减至e^-5 */
      _kbAnimUntil245 = [[NSDate date] timeIntervalSince1970] + settle326;
      [self log331:@"spring" sig:[NSString stringWithFormat:@"%.0f/%.0f/%.1f", delta310, x326, _compOmega326]
              line:[NSString stringWithFormat:
          @"build326 单弹簧补偿 delta=%.0f x=%.0f vel=%.0f omega=%.1f vMax=%.2f spacer %.0f->%.0f off %.0f->%.0f",
          delta310, x326, _compVel326, _compOmega326, vMaxFrame326,
          oldSpacer310, newSpacer310, oldOff310, newOff310]]; } /* build331 两条合并+同签名节流 */
}
- (void)pinBottom:(BOOL)animated { [self pinBottomImpl312:animated force:NO]; }
- (void)pinBottomForce312 { [self pinBottomImpl312:NO force:YES]; }
- (void)pinBottomImpl312:(BOOL)animated force:(BOOL)force312 {
    if (!_table) return;
    if (_pullLoading333 || _pullEnding333) return; /* build333 下拉保持/回位期不贴底抢offset */
    { double now261 = [[NSDate date] timeIntervalSince1970];
      if (!force312 && now261 < _kbAnimUntil245) { /* build245 键盘动画期不抢offset;
           build312 但定格路(doReload/逐字)必须force:旧版逐字
           每tick先pin被上一tick补偿守卫挡回只排补钉,offset整段
           reveal不贴底、spacer先缩没,结束补钉瞬钉=长回复抽。
           build261 但不能吞掉贴底:动画到期补钉一次,末条最终恒贴
           快捷栏顶,不停在动画中途/旧dock位被栏盖住 */
          [NSObject cancelPreviousPerformRequestsWithTarget:self
              selector:@selector(pinBottomDeferred) object:nil];
          [self performSelector:@selector(pinBottomDeferred) withObject:nil
                     afterDelay:(_kbAnimUntil245 - now261 + 0.02)];
          return; } }
    [self updateBottomAnchor];
    CGFloat minY = -(_topInset + 56 + _pullHold333 /* build333 */ /* build321 贴顶留白避头像状态胶囊盖字 */);
    CGFloat y = [_table contentSize].height
              - [_table bounds].size.height; /* build338 表框裁剪后贴底 */
    if (y < minY) y = minY;
    /* build229 spacer 已把短内容顶到快捷栏上方:偏移钉 minY,
       不再按 contentSize 滚底二次上顶把首条顶出头像区 */
    if (_spacerH > 0 &&
        [_table contentSize].height <= [_table bounds].size.height
            - _topInset - 20 + 1) /* build338 */
        y = minY;
    if (((_table.contentOffset.y > y) ? (_table.contentOffset.y - y) : (y - _table.contentOffset.y)) > 0.5)
        [_table setContentOffset:CGPointMake(0, y) animated:animated];
}
/* bridge delegate */
- (void)bridge:(DAWebBridge *)b didUpdateConversations:(NSArray *)list {
    if ([list count]) [self loginEvidence286:@"conversations"]; /* build289 历史列表=已登录实证 */
    daHostLeftRefresh((int)_aiIdx);
    [self notifyState];
}

/* build251 DeepSeek要点:单条流式队列。一个刮一个存一个释放:
   刮取快照只进_buffered251容器,模型逐条提交进_messages(先提交
   模型再刷UI),UI合并80-120ms一刷防卡顿,图片/视频/附件逐个
   异步串行入模型,不整批蹦出不丢数据。 */
- (void)clearStream251 {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(pumpCommit251) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(attPump251) object:nil];
    [_buffered251 release]; _buffered251 = nil;
    [_attQueue251 removeAllObjects]; _attActive251 = NO; _uiPending251 = NO;
}
- (DAMessage *)copyMsg251:(DAMessage *)m atts:(NSArray *)atts {
    DAMessage *d = [[DAMessage alloc] init];
    d.role = m.role; d.content = m.content; d.thinking = m.thinking;
    d.sources = m.sources; d.searchInfo = m.searchInfo;
    d.messageId = m.messageId; d.liked = m.liked; d.disliked = m.disliked;
    d.pending = m.pending; d.sendFailed = m.sendFailed; d.baseline = m.baseline;
    d.sendAcked = m.sendAcked; d.providerId = m.providerId; /* build331 */
    d.conversationId = m.conversationId; d.fullLen322 = m.fullLen322;
    d.attachments = atts ? atts : [NSArray array];
    return [d autorelease];
}
- (NSString *)attKey251:(NSDictionary *)a {
    /* build331 附件身份=kind+name+稳定token,不用签名URL全文:
       签名轮换不再当新附件重复入队/摘除 */
    return [self stableAttToken331:a];
}
- (void)scheduleReload346:(double)delay346 {
    /* build346 单路防抖:旧scheduleReload/scheduleUI251各排一份
       doReload perform,同帧双刷整表/增量=卡顿+补偿双走。现共用
       一队,已排队不重置不叠加,doReload入口清队。 */
    if (_reloadQueued346) return;
    _reloadQueued346 = YES; _reloadPending = YES; _uiPending251 = YES;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(doReload) object:nil];
    [self performSelector:@selector(doReload) withObject:nil afterDelay:delay346];
}
- (void)scheduleUI251 {
    if (_uiPending251 && _reloadQueued346) return; /* build346 单路 */
    _uiPending251 = YES;
    /* build311 接收首字延迟:旧版UI合并延0.10s、入场/发送飞行期
       0.35s,回复首字到了模型还要等0.1-0.35s才上屏,快慢看当时
       是否在飞。同scheduleReload改16ms节流(已排队不重置由
       _uiPending251保证),首字尽快到。 */
    [self scheduleReload346:0.016]; /* build346 */
}
- (void)enqueueAtts251:(DAMessage *)src row:(NSInteger)row {
    if (!_attQueue251) _attQueue251 = [[NSMutableArray alloc] init];
    DAMessage *cur = (row >= 0 && row < (NSInteger)[_messages count]) /* build253 负row越界 */
        ? [_messages objectAtIndex:(NSUInteger)row] : nil;
    for (NSUInteger i = 0; i < [src.attachments count]; i++) {
        NSDictionary *a = [src.attachments objectAtIndex:i];
        if (![a isKindOfClass:[NSDictionary class]]) continue;
        NSString *k = [self attKey251:a];
        BOOL has = NO;
        { NSString *au334 = [[a objectForKey:@"url"] isKindOfClass:[NSString class]] ? [a objectForKey:@"url"] : @"";
          NSString *ac334 = [[a objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [a objectForKey:@"cover"] : @"";
          BOOL aLoad334 = [au334 hasPrefix:@"http"] || [au334 hasPrefix:@"data:"] || [ac334 hasPrefix:@"http"] || [ac334 hasPrefix:@"data:"];
          if (!aLoad334) for (NSUInteger gj334 = 0; cur && gj334 < [cur.attachments count]; gj334++) {
              NSDictionary *ca334 = [cur.attachments objectAtIndex:gj334];
              NSString *cc334 = [[ca334 objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [ca334 objectForKey:@"cover"] : @"";
              NSString *cu334 = [[ca334 objectForKey:@"url"] isKindOfClass:[NSString class]] ? [ca334 objectForKey:@"url"] : @"";
              if ([[ca334 objectForKey:@"kind"] isEqualToString:[a objectForKey:@"kind"]] &&
                  ([cc334 hasPrefix:@"file://"] || [cu334 hasPrefix:@"file://"])) { has = YES; break; } /* 本地发出图file在url,移植后在cover,两处都认 */
          } } /* build334 已移植本地图不重复入灰附件 */
        for (NSUInteger j = 0; cur && j < [cur.attachments count]; j++)
            if ([[self attKey251:[cur.attachments objectAtIndex:j]] isEqualToString:k]) { has = YES; break; }
        for (NSUInteger j = 0; !has && j < [_attQueue251 count]; j++) {
            NSDictionary *job = [_attQueue251 objectAtIndex:j];
            if ([[job objectForKey:@"row"] integerValue] == row &&
                [[job objectForKey:@"key"] isEqualToString:k]) has = YES;
        }
        /* build307 附件队列带消息身份:行号会因合并/新回复移位,
           只认row会把上一条的图落到下一条(连续图片串) */
        if (!has) [_attQueue251 addObject:[NSDictionary dictionaryWithObjectsAndKeys:
            [NSNumber numberWithInteger:row], @"row", k, @"key", a, @"att",
            src.messageId ? src.messageId : @"", @"mid",
            src.role ? src.role : @"", @"role", nil]];
    }
    while ([_attQueue251 count] > 128) /* build346 附件队列上限,丢最旧不无限积压 */
        [_attQueue251 removeObjectAtIndex:0];
    if ([_attQueue251 count] && !_attActive251) {
        _attActive251 = YES;
        [self performSelector:@selector(attPump251) withObject:nil afterDelay:0.05];
    }
}
- (void)attPump251 {
    if (![_attQueue251 count]) { _attActive251 = NO; return; }
    NSDictionary *job = [[_attQueue251 objectAtIndex:0] retain];
    [_attQueue251 removeObjectAtIndex:0];
    NSInteger row = [[job objectForKey:@"row"] integerValue];
    /* build307 落附件前验身份:row处消息id/角色对不上就按身份
       全表找,找不到丢弃,绝不落到别的回复上串图 */
    { NSString *mid307 = [job objectForKey:@"mid"];
      NSString *role307 = [job objectForKey:@"role"];
      DAMessage *atRow307 = (row >= 0 && row < (NSInteger)[_messages count])
          ? [_messages objectAtIndex:(NSUInteger)row] : nil;
      if (!atRow307 || ([mid307 length] &&
          (![atRow307.messageId isEqualToString:mid307] ||
           ![atRow307.role isEqualToString:role307]))) {
          row = -1;
          for (NSInteger ri307 = 0; ri307 < (NSInteger)[_messages count]; ri307++) {
              DAMessage *cand307 = [_messages objectAtIndex:(NSUInteger)ri307];
              if ([cand307.messageId isEqualToString:mid307] &&
                  [cand307.role isEqualToString:role307]) { row = ri307; break; }
          }
          if (row < 0) daHostCrumb("build307 附件身份对不上丢弃不串图");
      } }
    if (row >= 0 && row < (NSInteger)[_messages count]) {
        DAMessage *cur = [_messages objectAtIndex:(NSUInteger)row];
        NSString *k = [job objectForKey:@"key"];
        BOOL has = NO;
        for (NSUInteger j = 0; j < [cur.attachments count]; j++)
            if ([[self attKey251:[cur.attachments objectAtIndex:j]] isEqualToString:k]) { has = YES; break; }
        if (!has) { /* build334 入队后才移植/本地图的灰附件落位前再拦一次 */
            NSDictionary *qa334 = [job objectForKey:@"att"];
            NSString *qu334 = [[qa334 objectForKey:@"url"] isKindOfClass:[NSString class]] ? [qa334 objectForKey:@"url"] : @"";
            NSString *qc334 = [[qa334 objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [qa334 objectForKey:@"cover"] : @"";
            BOOL qLoad334 = [qu334 hasPrefix:@"http"] || [qu334 hasPrefix:@"data:"] ||
                            [qc334 hasPrefix:@"http"] || [qc334 hasPrefix:@"data:"];
            if (!qLoad334) for (NSUInteger j = 0; j < [cur.attachments count]; j++) {
                NSDictionary *ca334 = [cur.attachments objectAtIndex:j];
                NSString *cu334 = [[ca334 objectForKey:@"url"] isKindOfClass:[NSString class]] ? [ca334 objectForKey:@"url"] : @"";
                NSString *cc334 = [[ca334 objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [ca334 objectForKey:@"cover"] : @"";
                if ([[ca334 objectForKey:@"kind"] isEqualToString:[qa334 objectForKey:@"kind"]] &&
                    ([cu334 hasPrefix:@"file://"] || [cc334 hasPrefix:@"file://"])) { has = YES; break; }
            }
        }
        if (!has) { /* 附件一个一个入模型,正文已先提交不丢 */
            NSMutableArray *atts = [NSMutableArray arrayWithArray:cur.attachments ?: [NSArray array]];
            [atts addObject:[job objectForKey:@"att"]];
            cur.attachments = atts;
            daHostCrumb([[NSString stringWithFormat:@"build251 附件串行入模 row=%ld left=%lu",
                (long)row, (unsigned long)[_attQueue251 count]] UTF8String]);
            [self scheduleUI251];
        }
    }
    [job release];
    if ([_attQueue251 count])
        [self performSelector:@selector(attPump251) withObject:nil afterDelay:0.05];
    else _attActive251 = NO;
}
- (BOOL)msgDiff251:(DAMessage *)a b:(DAMessage *)b {
    if (a == b) return NO;
    return ![a.role isEqualToString:b.role] ||
           ![(a.content ?: @"") isEqualToString:(b.content ?: @"")] ||
           ![(a.thinking ?: @"") isEqualToString:(b.thinking ?: @"")] ||
           ![(a.searchInfo ?: @"") isEqualToString:(b.searchInfo ?: @"")] ||
           [a.sources count] != [b.sources count] ||
           a.liked != b.liked || a.disliked != b.disliked ||
           a.pending != b.pending || a.sendFailed != b.sendFailed ||
           /* build331 sources/thinking已在上,补sources内容与附件稳定身份 */
           ([a.sources count] && [b.sources count] &&
            [[[a.sources objectAtIndex:0] url] length] &&
            ![[[a.sources objectAtIndex:0] url] isEqualToString:
              [[b.sources objectAtIndex:0] url] ?: @""]) ||
           /* build337 附件只认新增:刮回附件变少(反应/分组吞图)
              不算diff,本地图文保留;旧!=使pump每轮2000次替换死循环 */
           [b.attachments count] > [a.attachments count];
}
- (void)pumpCommit251 {
    if (!_buffered251) return;
    /* build322 模型同轮全提交(日志桥报n=2模型=1、n=4模型=3滞后
       一轮,气泡晚一拍插入再补偿顶动=抽):旧版一tick只提交一条
       diff、20ms后下一条。现同轮循环提交全部diff/新增/删除,
       桥报与模型同轮一致;显示仍reveal容器逐个释放,附件仍
       串行队列,一个刮一个释放口径不变。 */
    NSInteger scan346 = 0; /* build346 增量扫描:已验无diff行不逐轮重扫(O(n^2)->O(n+编辑)) */
    for (int iter322 = 0; iter322 < 2000; iter322++) {
    NSInteger bc = (NSInteger)[_buffered251 count];
    NSInteger cc = (NSInteger)[_messages count];
    NSInteger minc = bc < cc ? bc : cc;
    BOOL did = NO;
    if (scan346 > minc) scan346 = minc;
    for (NSInteger i = scan346; i < minc && !did; i++, scan346 = i) { /* build346 */
        DAMessage *src = [_buffered251 objectAtIndex:(NSUInteger)i];
        DAMessage *cur = [_messages objectAtIndex:(NSUInteger)i];
        if ([self msgDiff251:cur b:src]) {
            DAMessage *nm = [_pending containsObject:src] ? src
                : [self copyMsg251:src atts:cur.attachments];
            /* build313 重复气泡守卫:src对象已在模型别行(乐观条被
               刮取序提前)时直接replace会同对象占两行=成对重复;
               先摘旧位再入新位,一对象恒一行 */
            if (nm == src) {
                NSUInteger dup313 = [_messages indexOfObject:src];
                if (dup313 != NSNotFound && dup313 != (NSUInteger)i) {
                    [_messages removeObjectAtIndex:dup313];
                    if (dup313 < (NSUInteger)i) i--;
                    scan346 = 0; /* build346 摘位移位重扫 */
                    daHostCrumb("build313 摘重复对象旧位不占两行");
                }
            }
            if (i >= 0 && i < (NSInteger)[_messages count])
                [_messages replaceObjectAtIndex:(NSUInteger)i withObject:nm];
            else [_messages addObject:nm];
            [self enqueueAtts251:src row:i];
            did = YES;
        } else if (![_pending containsObject:cur]) {
            /* build307 附件按key对账不按个数:旧版cur多就removeLast,
               串入的上一条附件在前、自有图在后时删掉自有图留串图;
               个数相等但附件换了也永远不更新。现缺的逐个入队,
               多的(不在src里)逐个摘掉,一个一tick。 */
            NSMutableArray *srcKeys307 = [NSMutableArray array];
            for (NSUInteger ai307 = 0; ai307 < [src.attachments count]; ai307++)
                [srcKeys307 addObject:[self attKey251:[src.attachments objectAtIndex:ai307]]];
            NSInteger extra307 = -1;
            for (NSUInteger ai307 = 0; ai307 < [cur.attachments count]; ai307++)
                if (![srcKeys307 containsObject:[self attKey251:[cur.attachments objectAtIndex:ai307]]])
                    { extra307 = (NSInteger)ai307; break; }
            if (extra307 >= 0 && [cur.role isEqualToString:@"user"]) {
                /* build337 用户图文绑定:刮回吞附件/反应分组变时
                   不摘用户原图,图文条整条保留 */
                daHostCrumb("build337 用户附件对账保留不摘图");
            } else if (extra307 >= 0) {
                /* build334 本地发出图不摘:刮回同kind附件url空/blob不可加载时,
                   本地file://移植为其cover保留真图;刮回可加载才照旧替换防重复 */
                NSDictionary *extraAtt334 = [cur.attachments objectAtIndex:(NSUInteger)extra307];
                NSString *extraUrl334 = [[extraAtt334 objectForKey:@"url"] isKindOfClass:[NSString class]] ? [extraAtt334 objectForKey:@"url"] : @"";
                if (![extraUrl334 hasPrefix:@"file://"]) {
                    NSString *ec334 = [[extraAtt334 objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [extraAtt334 objectForKey:@"cover"] : @"";
                    if ([ec334 hasPrefix:@"file://"]) extraUrl334 = ec334;
                }
                NSDictionary *graft334 = nil;
                if ([extraUrl334 hasPrefix:@"file://"]) {
                    for (NSUInteger gi334 = 0; gi334 < [src.attachments count]; gi334++) {
                        NSDictionary *sa334 = [src.attachments objectAtIndex:gi334];
                        if (![[sa334 objectForKey:@"kind"] isEqualToString:[extraAtt334 objectForKey:@"kind"]]) continue;
                        NSString *su334 = [[sa334 objectForKey:@"url"] isKindOfClass:[NSString class]] ? [sa334 objectForKey:@"url"] : @"";
                        NSString *sc334 = [[sa334 objectForKey:@"cover"] isKindOfClass:[NSString class]] ? [sa334 objectForKey:@"cover"] : @"";
                        BOOL loadable334 = [su334 hasPrefix:@"http"] || [su334 hasPrefix:@"data:"] || [sc334 hasPrefix:@"http"] || [sc334 hasPrefix:@"data:"];
                        if (!loadable334) { graft334 = sa334; break; }
                    }
                }
                NSMutableArray *atts = [NSMutableArray arrayWithArray:cur.attachments];
                if (graft334) {
                    NSMutableDictionary *merged334 = [NSMutableDictionary dictionaryWithDictionary:graft334];
                    [merged334 setObject:extraUrl334 forKey:@"cover"];
                    if (![[merged334 objectForKey:@"name"] length] && [[extraAtt334 objectForKey:@"name"] length])
                        [merged334 setObject:[extraAtt334 objectForKey:@"name"] forKey:@"name"];
                    [atts replaceObjectAtIndex:(NSUInteger)extra307 withObject:merged334];
                    daHostCrumb("build334 本地发出图移植cover不摘不灰");
                } else {
                    [atts removeObjectAtIndex:(NSUInteger)extra307];
                    daHostCrumb("build307 摘串入附件按key对账");
                }
                cur.attachments = atts; did = YES;
            } else if ([src.attachments count] > [cur.attachments count]) {
                NSUInteger before = [_attQueue251 count];
                [self enqueueAtts251:src row:i];
                if ([_attQueue251 count] != before) did = YES; /* 已排队不堵后续条 */
            }
        }
    }
    if (!did && cc < bc) {
        DAMessage *src = [_buffered251 objectAtIndex:(NSUInteger)cc];
        if ([_pending containsObject:src]) {
            [_messages removeObject:src]; /* 发送气泡归位到刮取序,不重复 */
            [_messages addObject:src];
        } else {
            [_messages addObject:[self copyMsg251:src atts:nil]];
        }
        [self enqueueAtts251:src row:cc];
        did = YES;
    }
    if (!did && cc > bc) {
        /* build315 刮取瞬时缩表(虚拟列表/连发未追上)不删末行pending
           气泡,等下一轮刮取对账;删了再加回=连发抖 */
        DAMessage *last315 = [_messages lastObject];
        if (last315 && (last315.pending || last315.sendFailed) &&
            [_pending containsObject:last315]) break; /* build322 同轮循环内跳出不跳UI */
        [_messages removeLastObject]; did = YES;
    }
    if (!did) break;
    _changedRow322 = (NSInteger)[_messages count] - 1; /* build322 末行变化 */
    /* build346 下轮从首个已验行续扫;条数变(增删)时回退2行保对齐 */
    scan346 = scan346 > 2 ? scan346 - 2 : 0;
    } /* build322 同轮全提交循环 */
    /* build335 全量照常入模对账,但刷UI前先把窗钉回当前轮次锚位:
       缓存/刮取整表提交不许借16ms合并窗把历史先渲染出来 */
    if (_histGate335) [self reconcileHistGate335];
    if (_aiIdx == 0) /* build331 同计数只记变化 */
        [self log331:@"pump" sig:[NSString stringWithFormat:@"%lu/%ld/%ld",
            (unsigned long)[_messages count], (long)[_buffered251 count], (long)_windowStart]
            line:[NSString stringWithFormat:
            @"build320 Muse提交 模型=%lu 缓冲=%ld win=%ld",
            (unsigned long)[_messages count], (long)[_buffered251 count], (long)_windowStart]];
    [self updateReveal248];
    [self scheduleUI251]; /* 模型先提交,UI合并刷 */
}
/* build286 登录态证据判定:能刮到助手回复/正在生成/发送成功,
   本身就是已登录实证(Muse/豆包/DeepSeek/Kimi无匿名聊天);
   Gemini/ChatGPT有匿名模式不靠证据判。旧版只等桥checkLogin
   一条路,桥漏报就永远确认中/未登录,消息明明正常收发。 */
- (void)loginEvidence286:(NSString *)why {
    if (_aiIdx == 4 || _aiIdx == 5) return; /* Gemini/ChatGPT匿名 */
    _loginEvidenceAt289 = [[NSDate date] timeIntervalSince1970]; /* build289 证据时刻,防误报needLogin覆盖 */
    if (_loggedInKnown && _loggedIn) return;
    _loggedInKnown = YES; _loggedIn = YES;
    DABootLog([NSString stringWithFormat:
        @"build286 登录态证据判已登录 %@ why=%@", _provider.providerId, why]);
    [self notifyState];
}

/* build313 清除复活根因(2026-12-29真机录屏:点清除对话界面清空,
   发第一条旧历史整批显现还成对重复,然后抖):hostClearLocal只清
   原生_messages/_pending,不让后台网页开新对话,还把
   _lastScrapedCount置-1——网页仍停在旧会话,发送后刮取把旧表
   整批合并回来;pending的baseline=-1使合并把新发「你好」匹配到
   旧「你好」上,新旧同文成对重复。修:清除=本地清+网页开新对话
   (六桥newConversation点新对话钮/导航home)+清除闩锁epoch双保险:
   清除前消息指纹序列登记为禁表,闩锁期刮回的旧前缀/旧条一律
   过滤,只认清除后新产生条;网页切新成功(cid变/空表)自动解闩,
   左卡主动点旧历史(hostSwitchConversation)解闩正常加载,账号
   历史不删。切AI不解闩(每家VC各自闩锁),回本家不复活。 */
- (NSString *)clearKey313:(DAMessage *)m {
    /* build338 清除后旧媒体复活(录屏:已清除下拉不恢复,键盘
       升起自行车/圣诞树/计算器图自行上屏):旧禁表只认role+
       正文,媒体条正文空/与模型条正文不同,指纹全对不上被当
       新条放行;键盘升降改网页视口,虚拟列表把旧媒体行挂载
       刮回,收键盘卸载又消失。禁表补附件稳定token,媒体条
       按token认旧。 */
    NSMutableArray *toks338 = [NSMutableArray array];
    for (NSUInteger i338 = 0; i338 < [m.attachments count]; i338++) {
        NSString *tk338 = [self stableAttToken331:
            [m.attachments objectAtIndex:i338]];
        if ([tk338 length]) [toks338 addObject:tk338];
    }
    [toks338 sortUsingSelector:@selector(compare:)];
    return [NSString stringWithFormat:@"%@\n%@\n%@",
        m.role ?: @"", [DAMessageMerger normalize:m.content],
        [toks338 componentsJoinedByString:@","]];
}
- (void)armClearLatch313 {
    NSMutableArray *ban = [NSMutableArray array];
    for (NSUInteger i = 0; i < [_messages count]; i++)
        [ban addObject:[self clearKey313:[_messages objectAtIndex:i]]];
    [_clearBan313 release]; _clearBan313 = [ban copy];
    _clearBase313 = (NSInteger)[ban count];
    [_clearCid313 release];
    _clearCid313 = [_bridge.currentConversationId copy];
    _clearLatch313 = YES; _clearFresh313 = NO;
    daHostCrumb([[NSString stringWithFormat:
        @"build313 清除闩锁置位 base=%ld cid=%@", (long)_clearBase313,
        _clearCid313 ?: @""] UTF8String]);
}
- (void)liftClearLatch313:(NSString *)why {
    if (!_clearLatch313) return;
    _clearLatch313 = NO; _clearFresh313 = NO;
    [_clearBan313 release]; _clearBan313 = nil;
    [_clearCid313 release]; _clearCid313 = nil; _clearBase313 = 0;
    daHostCrumb([[NSString stringWithFormat:
        @"build313 清除闩锁解除 %@", why] UTF8String]);
}
- (NSArray *)filterClearLatch313:(NSArray *)messages cid:(NSString *)cid {
    if (!_clearLatch313) return messages;
    BOOL sameCid = [_clearCid313 length] && [cid isEqualToString:_clearCid313];
    if ([cid length] && [_clearCid313 length] && !sameCid) {
        [self liftClearLatch313:@"网页已切新会话cid变化"];
        return messages;
    }
    if (![messages count]) {
        /* 空表且cid已离开旧会话=网页开新对话成功证据;cid仍旧=
           过渡空刮,不解闩防旧表随后整批回来 */
        if (!sameCid) _clearFresh313 = YES;
        return messages;
    }
    if (_clearFresh313 && !sameCid) {
        [self liftClearLatch313:@"空表后新内容属新对话"];
        return messages;
    }
    /* build338 附件token禁表预过滤:任一附件token在清除前模型
       里出现过=旧媒体条整条丢,不看正文/位置/虚拟窗子集;
       闩锁期无pending无生成时的纯媒体条(无正文)同丢——新
       回复媒体必伴随pending/生成上下文,不误杀。 */
    { NSMutableSet *banTok338 = [NSMutableSet set];
      for (NSUInteger bi338 = 0; bi338 < [_clearBan313 count]; bi338++) {
          NSArray *bp338 = [[_clearBan313 objectAtIndex:bi338]
              componentsSeparatedByString:@"\n"];
          if ([bp338 count] > 2)
              [banTok338 addObjectsFromArray:
                  [[bp338 objectAtIndex:2]
                      componentsSeparatedByString:@","]];
      }
      [banTok338 removeObject:@""];
      NSMutableArray *keep338 = [NSMutableArray array];
      NSInteger drop338 = 0;
      for (NSUInteger mi338 = 0; mi338 < [messages count]; mi338++) {
          DAMessage *mm338 = [messages objectAtIndex:mi338];
          BOOL banned338 = NO;
          for (NSUInteger ai338 = 0; ai338 < [mm338.attachments count];
               ai338++)
              if ([banTok338 containsObject:[self stableAttToken331:
                      [mm338.attachments objectAtIndex:ai338]]])
                  banned338 = YES;
          BOOL mediaOnly338 = [mm338.attachments count] &&
              ![[DAMessageMerger normalize:mm338.content] length] &&
              ![mm338.thinking length];
          if (banned338 ||
              (mediaOnly338 && ![self pendingActiveCount347] && !_generating) /* build347 */) {
              drop338++; continue;
          }
          [keep338 addObject:mm338];
      }
      if (drop338) {
          daHostCrumb([[NSString stringWithFormat:
              @"build338 清除闩锁旧媒体过滤 drop=%ld keep=%lu",
              (long)drop338, (unsigned long)[keep338 count]] UTF8String]);
          messages = keep338;
          if (![messages count]) return messages;
      } }
    /* 前缀比对:刮回表前base条与禁表逐条对(助手条容忍正文续长
       前缀关系),全对=旧表(+清除后新尾),只留新尾 */
    NSInteger n = (NSInteger)[messages count];
    NSInteger cmp = n < _clearBase313 ? n : _clearBase313;
    BOOL prefix = cmp > 0;
    for (NSInteger i = 0; i < cmp && prefix; i++) {
        DAMessage *m = [messages objectAtIndex:(NSUInteger)i];
        NSString *ban = [_clearBan313 objectAtIndex:(NSUInteger)i];
        NSString *key = [self clearKey313:m];
        if ([key isEqualToString:ban]) continue;
        /* 助手旧条正文续长/截断仍是旧条:同角色且互为前缀 */
        NSArray *bp = [ban componentsSeparatedByString:@"\n"];
        if ([m.role isEqualToString:[bp objectAtIndex:0]] &&
            ![m.role isEqualToString:@"user"]) {
            NSString *bc = [bp count] > 1 ? [bp objectAtIndex:1] : @"";
            NSString *mc = [DAMessageMerger normalize:m.content];
            if (([bc length] && [mc hasPrefix:bc]) ||
                ([mc length] && [bc hasPrefix:mc])) continue;
        }
        prefix = NO;
    }
    if (prefix) {
        if (n <= _clearBase313) {
            daHostCrumb([[NSString stringWithFormat:
                @"build313 旧表整批过滤 n=%ld base=%ld", (long)n,
                (long)_clearBase313] UTF8String]);
            return [NSArray array];
        }
        daHostCrumb([[NSString stringWithFormat:
            @"build313 旧前缀过滤留新尾 n=%ld base=%ld", (long)n,
            (long)_clearBase313] UTF8String]);
        return [messages subarrayWithRange:
            NSMakeRange((NSUInteger)_clearBase313,
                        (NSUInteger)(n - _clearBase313))];
    }
    /* 前缀不对:虚拟列表子集/个别条变化时按指纹多重集逐条过滤,
       命中旧条丢弃(同文真连发多出的那条不在禁表计数内保留);
       一条没命中=全新对话内容,解闩全收 */
    NSMutableDictionary *banCount = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < [_clearBan313 count]; i++) {
        NSString *k = [_clearBan313 objectAtIndex:i];
        NSNumber *c = [banCount objectForKey:k];
        [banCount setObject:[NSNumber numberWithInteger:
            c ? [c integerValue] + 1 : 1] forKey:k];
    }
    NSMutableArray *keep = [NSMutableArray array];
    NSInteger dropped = 0;
    for (NSUInteger i = 0; i < [messages count]; i++) {
        DAMessage *m = [messages objectAtIndex:i];
        NSString *k = [self clearKey313:m];
        NSNumber *c = [banCount objectForKey:k];
        if (c && [c integerValue] > 0) {
            [banCount setObject:[NSNumber numberWithInteger:
                [c integerValue] - 1] forKey:k];
            dropped++;
        } else [keep addObject:m];
    }
    if (!dropped) {
        [self liftClearLatch313:@"刮回全为新内容"];
        return messages;
    }
    daHostCrumb([[NSString stringWithFormat:
        @"build313 旧条指纹过滤 dropped=%ld keep=%lu", (long)dropped,
        (unsigned long)[keep count]] UTF8String]);
    return keep;
}

/* build327 Muse抽动/重复/前缀/ID库卡死统一提交门(326日志定案:
   桥post与evaluate双路提交,326条数守卫只挡evaluate路,桥路把
   模型24->23->24->20->23震荡,每轮整表提交+补偿75~385pt=抽;
   messageId按虚拟列表序号生成不稳定,同条回复换id重复上屏)。
   修:刮回先归一(剥角色前缀/丢chrome词/超长ID清单折叠防测高
   卡死),Muse同会话与现模型按指纹LCS并集对齐:只增不减、
   同文多份按出现次数对齐不误杀连发、助手续长取长;cid变/
   历史加载/清除闩锁不并集。签名不含不稳定messageId,同内容
   零提交零补偿。六家同归一。 */
- (NSArray *)canonical327:(NSArray *)messages {
    NSMutableArray *out = [NSMutableArray array];
    static NSArray *pfx = nil; if (!pfx) pfx = [[NSArray alloc] initWithObjects:@"你：",@"你:",@"用户：",@"用户:",
        @"You:",@"you:",@"Human:",@"人类：",@"助手：",@"Assistant:",
        @"Muse：",@"Muse:",@"豆包：",@"DeepSeek：",@"Kimi：",@"千问：",@"通义千问：",nil]; /* build346 静态表不逐轮建 */
    /* build329 chrome状态词六家同门:121159日志模型恒24刮回22,
       锚点保留窗外尾2条=截图「空闲中」「消息\n空闲中」,旧词表
       缺状态词且整条拼合不等于单词,chrome进模型后永不清除。
       整条等于/由chrome词拼成才丢,长文含词不误杀。 */
    static NSArray *chrome = nil; if (!chrome) chrome = [[NSArray alloc] initWithObjects:@"消息",@"新对话",@"新建对话",
        @"搜索",@"设置",@"登录",@"网页版",@"发送消息",@"输入消息",
        @"空闲中",@"已登录",@"已同步",@"思考中",@"正在思考",@"生成中",
        @"正在回复",@"努力工作中",@"工作中",@"回复中",@"正在处理",
        @"处理中",@"请稍候",@"请稍等",@"稍等一下",
        @"正在生成",@"加载中",@"正在加载",@"连接中",@"已连接",@"未连接",
        @"离线",@"在线",@"同步中",@"发送中",@"已发送",@"停止生成",
        @"深度思考",@"智能搜索",@"联网搜索",@"复制",@"朗读",@"运行",
        @"聊天",@"打开聊天",@"旁聊",@"旁聊助手",@"打开聊天和旁聊助手", /* build337 Muse chrome */
        @"重新生成",@"分享",@"编辑",@"来源",@"思考已完成",
        @"Idle",@"Online",@"Offline",@"Connected",@"Disconnected",
        @"Loading",@"Generating",@"Thinking",@"Synced",@"Logged in",
        @"Messages",@"New chat",
        /* build331 补「正在预热」同类状态词(1219词表):预热/准备/初始化/
           启动/唤醒/重连/排队/等待/检查/更新/保存/就绪/完成类 */
        @"正在预热",@"预热中",@"预热",@"准备中",@"正在准备",@"初始化中",
        @"正在初始化",@"启动中",@"正在启动",@"唤醒中",@"正在唤醒",
        @"恢复中",@"正在恢复",@"重连中",@"正在重连",@"排队中",@"正在排队",
        @"等待中",@"正在等待",@"检查中",@"正在检查",@"更新中",@"正在更新",
        @"保存中",@"正在保存",@"已保存",@"准备就绪",@"就绪",@"待命",
        @"空闲",@"忙碌中",@"忙碌",@"处理完成",@"生成完成",@"回复完成",
        @"思考完成",@"已完成",@"完成",@"同步完成",@"连接成功",@"连接失败",
        @"加载完成",@"正在连接",@"正在同步",@"正在发送",@"正在搜索",
        @"搜索中",@"正在联网",@"联网中",@"正在阅读",@"阅读中",
        @"正在分析",@"分析中",@"正在整理",@"整理中",@"马上就好",
        @"Warming up",@"Warm up",@"Preparing",@"Initializing",
        @"Starting",@"Reconnecting",@"Queued",@"Waiting",@"Checking",
        @"Updating",@"Saving",@"Saved",@"Ready",@"Standby",@"Busy",
        @"Done",@"Completed",@"Finished",@"Please wait",@"One moment",
        @"Just a moment",@"Hold on",@"Working",@"Processing",
        @"Replying",@"Sending",@"Sent",@"Syncing",@"Connecting",
        @"Searching",@"Analyzing",@"Waking up",@"Resuming",nil];
    NSInteger chromeDrop329 = 0;
    /* build337 Muse空气泡/反应/chrome:预扫真回复存在性,反应条
       (助手纯emoji)只在同表有真回复时丢,整表只有emoji回复不误杀;
       带附件/思考/来源条永不按空/chrome/反应丢(图文绑定)。 */
    BOOL hasRealAsst337 = NO;
    for (NSUInteger i337 = 0; i337 < [messages count]; i337++) {
        DAMessage *rm337 = [messages objectAtIndex:i337];
        NSString *rt337 = [[rm337.content ?: @""
            stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
        if (![rm337.role isEqualToString:@"user"] && [rt337 length] > 8)
            hasRealAsst337 = YES;
        [rt337 release];
    }
    for (NSUInteger i = 0; i < [messages count]; i++) {
        DAMessage *m = [messages objectAtIndex:i];
        NSString *c = m.content ?: @"";
        NSString *t = [c stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]];
        for (NSUInteger p = 0; p < [pfx count]; p++) {
            NSString *pre = [pfx objectAtIndex:p];
            if ([t hasPrefix:pre]) {
                t = [[t substringFromIndex:[pre length]]
                    stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceAndNewlineCharacterSet]];
                break;
            }
        }
        /* build337 空气泡:正文/思考/附件/来源全空才丢(零宽字符算空);
           thinking-only(DeepSeek边想边显)与图文条保留 */
        { NSString *et337 = [t stringByTrimmingCharactersInSet:
              [NSCharacterSet characterSetWithCharactersInString:
                  @" \t\n\r\u200b\u200c\u200d\ufeff\u00a0"]];
          NSString *th337 = [(m.thinking ?: @"")
              stringByTrimmingCharactersInSet:
              [NSCharacterSet whitespaceAndNewlineCharacterSet]];
          if (![et337 length] && ![th337 length] &&
              ![m.attachments count] && ![m.sources count] &&
              ![m.searchInfo length]) { chromeDrop329++; continue; }
          /* build337 反应条:助手纯emoji短条(😂徽标刮成气泡)丢,
             用户emoji/带附件/思考条不丢,真回复正常进 */
          if (hasRealAsst337 && ![m.role isEqualToString:@"user"] &&
              ![m.attachments count] && ![th337 length] &&
              [et337 length] && [et337 length] <= 8) {
              BOOL emojiOnly337 = YES;
              for (NSUInteger ei337 = 0; ei337 < [et337 length]; ei337++) {
                  unsigned short ec337 = [et337 characterAtIndex:ei337];
                  BOOL ok337 = ec337 >= 0xD800 || ec337 == 0xFE0F ||
                      ec337 == 0x200D || (ec337 >= 0x2600 && ec337 <= 0x27BF) ||
                      (ec337 >= 0x2B00 && ec337 <= 0x2BFF);
                  if (!ok337) { emojiOnly337 = NO; break; }
              }
              if (emojiOnly337) { chromeDrop329++; continue; }
          }
          /* build337 Muse chrome拼合「聊天打开聊天和旁聊助手空闲中」:
             助手短条只由chrome碎片拼成(剥碎片余空)才丢,长文含词不误杀 */
          if (![m.role isEqualToString:@"user"] && ![m.attachments count] &&
              [et337 length] && [et337 length] <= 24 &&
              ([et337 rangeOfString:@"旁聊"].location != NSNotFound ||
               [et337 rangeOfString:@"空闲中"].location != NSNotFound)) {
              NSString *frag337 = [[et337
                  stringByReplacingOccurrencesOfString:@" " withString:@""]
                  stringByReplacingOccurrencesOfString:@"\n" withString:@""];
              NSArray *frags337 = [NSArray arrayWithObjects:
                  @"打开聊天和旁聊助手", @"旁聊助手", @"打开聊天", @"空闲中",
                  @"主聊天", @"历史对话", @"旁聊", @"聊天", @"助手", @"消息",
                  @"打开", @"和", nil];
              for (NSUInteger fi337 = 0; fi337 < [frags337 count]; fi337++)
                  frag337 = [frag337 stringByReplacingOccurrencesOfString:
                      [frags337 objectAtIndex:fi337] withString:@""];
              if (![frag337 length]) { chromeDrop329++; continue; }
          } }
        if (![m.attachments count]) { /* build329 整条chrome/拼合才丢,左右侧同过滤 */
            /* build331 尾标点归一:「正在预热…/思考中。」同词判定 */
            NSString *ct331 = t;
            while ([ct331 length] &&
                   [@"….。!！~～ " rangeOfString:
                       [ct331 substringFromIndex:[ct331 length] - 1]].location
                       != NSNotFound)
                ct331 = [ct331 substringToIndex:[ct331 length] - 1];
            BOOL allChrome329 = [chrome containsObject:ct331];
            /* build331 状态模式同类:助手整条短状态「正在X中/X中…」
               (预热/唤醒等未收录词)整条丢;长文/用户条不误杀 */
            if (!allChrome329 && ![m.role isEqualToString:@"user"] &&
                [ct331 length] >= 3 && [ct331 length] <= 10 &&
                (([ct331 hasPrefix:@"正在"] && [ct331 hasSuffix:@"中"]) ||
                 ([ct331 hasSuffix:@"中"] && [ct331 length] <= 5 &&
                  [t length] > [ct331 length])))
                allChrome329 = YES;
            if (!allChrome329 && [t length]) {
                NSArray *parts329 = [ct331 componentsSeparatedByCharactersInSet:
                    [NSCharacterSet characterSetWithCharactersInString:@"\n·•|/／"]];
                NSInteger nonEmpty329 = 0; allChrome329 = YES;
                for (NSUInteger q329 = 0; q329 < [parts329 count]; q329++) {
                    NSString *p329 = [[parts329 objectAtIndex:q329]
                        stringByTrimmingCharactersInSet:
                        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    if (![p329 length]) continue;
                    nonEmpty329++;
                    if (![chrome containsObject:p329]) { allChrome329 = NO; break; }
                }
                if (nonEmpty329 < 2) allChrome329 = NO;
            }
            if (allChrome329) { chromeDrop329++; continue; }
        }
        /* build431 preserveText 标记优先:聊天长代码/markdown
           原文保留,启发式不许折叠;只有真 idlib(allow 标记
           或无标记历史真清单过严格启发式)才折叠。 */
        if ([t length] > 4000 && [m.role isEqualToString:@"user"] &&
            [t rangeOfString:@"```"].location == NSNotFound &&
            !daTextMarked431(daPreserve431, t)) {
            /* build431 长代码占位修复:旧版>4000字+>100行无条件折叠
               为「ID 库清单附件」,助手/用户长代码与 markdown 全文
               被销毁。现只折叠真 ID 清单:用户条、无代码围栏,且
               >=90% 非空行含反向域名式 Bundle ID(com.xxx.yyy,
               段为字母数字/连字符、至少两点)且行长<=160。代码/
               markdown 行绝大多数不合此式,原文保留不销毁。 */
            NSArray *lines431 = [t componentsSeparatedByString:@"\n"];
            NSUInteger nonEmpty431 = 0, idLines431 = 0;
            for (NSUInteger li431 = 0; li431 < [lines431 count]; li431++) {
                NSString *ln431 = [[lines431 objectAtIndex:li431]
                    stringByTrimmingCharactersInSet:
                    [NSCharacterSet whitespaceCharacterSet]];
                if (![ln431 length]) continue;
                nonEmpty431++;
                if ([ln431 length] > 160) continue;
                /* 行内找反向域名 token */
                NSArray *toks431 = [ln431 componentsSeparatedByCharactersInSet:
                    [NSCharacterSet characterSetWithCharactersInString:
                        @" \t,;|/\\()[]{}<>\"'=:"]];
                BOOL hit431 = NO;
                for (NSUInteger ti431 = 0; ti431 < [toks431 count] && !hit431; ti431++) {
                    NSString *tok431 = [toks431 objectAtIndex:ti431];
                    NSArray *segs431 = [tok431 componentsSeparatedByString:@"."];
                    if ([segs431 count] < 3) continue;
                    BOOL ok431 = YES;
                    for (NSUInteger si431 = 0; si431 < [segs431 count] && ok431; si431++) {
                        NSString *sg431 = [segs431 objectAtIndex:si431];
                        if (![sg431 length]) { ok431 = NO; break; }
                        for (NSUInteger ci431 = 0; ci431 < [sg431 length]; ci431++) {
                            unsigned short ch431 = [sg431 characterAtIndex:ci431];
                            BOOL alnum431 = (ch431 >= 'a' && ch431 <= 'z') ||
                                (ch431 >= 'A' && ch431 <= 'Z') ||
                                (ch431 >= '0' && ch431 <= '9') || ch431 == '-';
                            if (!alnum431) { ok431 = NO; break; }
                        }
                        unsigned short f431 = [sg431 characterAtIndex:0];
                        if (!((f431 >= 'a' && f431 <= 'z') ||
                              (f431 >= 'A' && f431 <= 'Z'))) ok431 = NO;
                    }
                    if (ok431) hit431 = YES;
                }
                if (hit431) idLines431++;
            }
            if (nonEmpty431 > 100 &&
                (idLines431 * 10 >= nonEmpty431 * 9 ||
                 daTextMarked431(daAllowId431, t)))
                t = [NSString stringWithFormat:
                    @"ID 库清单附件（%lu 条）", (unsigned long)idLines431];
        }
        if (![t isEqualToString:c]) m.content = t;
        [out addObject:m];
    }
    if (chromeDrop329) /* build331 同计数只记变化 */
        [self log331:@"chrome" sig:[NSString stringWithFormat:@"%ld/%lu",
            (long)chromeDrop329, (unsigned long)[out count]]
            line:[NSString stringWithFormat:
        @"build329 chrome气泡过滤 drop=%ld 出=%lu 左右侧同门长文不误杀",
        (long)chromeDrop329, (unsigned long)[out count]]];
    return out;
}
- (BOOL)fp328:(DAMessage *)a match:(DAMessage *)b {
    /* build350 全路径审计:入参/字段快照持有+类型守卫,调用期数组
       被替换/清缓存/字段被改都不悬空;非DAMessage/非NSString不进 */
    if (![a isKindOfClass:[DAMessage class]] ||
        ![b isKindOfClass:[DAMessage class]]) return NO;
    a = [[a retain] autorelease]; b = [[b retain] autorelease];
    NSString *aRole350 = [a.role isKindOfClass:[NSString class]] ? [[a.role retain] autorelease] : @"";
    NSString *bRole350 = [b.role isKindOfClass:[NSString class]] ? [[b.role retain] autorelease] : @"";
    NSArray *aAtt350 = [a.attachments isKindOfClass:[NSArray class]] ? [[a.attachments retain] autorelease] : [NSArray array];
    NSArray *bAtt350 = [b.attachments isKindOfClass:[NSArray class]] ? [[b.attachments retain] autorelease] : [NSArray array];
    if (![aRole350 isEqualToString:bRole350]) return NO;
    NSString *x = daNorm346(a.content);
    NSString *y = daNorm346(b.content);
    if ([x isEqualToString:y]) return YES;
    if ([aRole350 isEqualToString:@"user"]) {
        /* build346 长度预筛:用户同条只差尾部emoji徽标(<=8)或同附件,
           长差>8且无附件必不同条,不进emoji逐字扫 */
        { NSInteger dl346 = (NSInteger)[x length] - (NSInteger)[y length];
          if ((dl346 > 8 || dl346 < -8) &&
              ![aAtt350 count] && ![bAtt350 count]) return NO; }
        /* build337 标记反应后用户条刮回多/少尾部emoji徽标仍是同条,
           锚点不因反应对不上而删图文条;正文真改仍不同条 */
        NSString *sh337 = [x length] < [y length] ? x : y;
        NSString *lo337 = [x length] < [y length] ? y : x;
        if ([sh337 length] && [lo337 hasPrefix:sh337]) {
            NSString *tail337 = [[lo337 substringFromIndex:[sh337 length]]
                stringByTrimmingCharactersInSet:
                [NSCharacterSet whitespaceCharacterSet]];
            if ([tail337 length] && [tail337 length] <= 8) {
                BOOL emoji337 = YES;
                for (NSUInteger ei337 = 0; ei337 < [tail337 length]; ei337++) {
                    unsigned short ec337 = [tail337 characterAtIndex:ei337];
                    if (!(ec337 >= 0xD800 || ec337 == 0xFE0F ||
                          ec337 == 0x200D ||
                          (ec337 >= 0x2600 && ec337 <= 0x27BF)))
                        { emoji337 = NO; break; }
                }
                if (emoji337) return YES;
            }
        }
        /* 图文绑定:同附件稳定token的用户条同条(正文被反应徽标顶掉时) */
        if ([aAtt350 count] && [bAtt350 count])
            for (NSUInteger ai337 = 0; ai337 < [aAtt350 count]; ai337++)
                for (NSUInteger bi337 = 0; bi337 < [bAtt350 count]; bi337++)
                    if ([[self stableAttToken331:[aAtt350 objectAtIndex:ai337]]
                            isEqualToString:[self stableAttToken331:
                                [bAtt350 objectAtIndex:bi337]]])
                        return YES;
        return NO;
    }
    if ([x length] >= 4 && [y length] >= 4 &&
        ([x hasPrefix:y] || [y hasPrefix:x])) return YES; /* 助手续长同条 */
    /* build328 变体同条:流式中思考/工具段插入使正文头变化,
       前缀判定失效被LCS当新条累积(日志模型40->55刮回恒约23)。
       短者头部片段出现在长者内=同条变体,合并取长不新增。 */
    NSString *sh328 = [x length] < [y length] ? x : y;
    NSString *lo328 = [x length] < [y length] ? y : x;
    if ([sh328 length] >= 16) {
        NSUInteger hl328 = [sh328 length] < 32 ? [sh328 length] : 32;
        if ([lo328 rangeOfString:[sh328 substringToIndex:hl328]].location
                != NSNotFound) return YES;
    }
    return NO;
}
- (NSArray *)union328:(NSArray *)merged cid:(NSString *)cid {
    /* build328 Muse流乱+抽根因(120856日志):327 LCS并集只增不减,
       虚拟列表窗口移位/流式变体每轮被当新条插入交错,模型
       40->44->46->47->48->49->51->52->55单调膨胀,刮回恒19~23,
       顺序乱+重复变体+窗滑移跳位;同数反复提交补偿=抽。
       改锚点拼接:刮回是对话连续窗口,求与现模型匹配数最高的
       对齐偏移(同分优先窗口末对齐模型末=最新窗口),窗前历史
       保留、窗内以刮回序为准(匹配对取长防变体翻转、同长取现
       模型防抖)、窗后尾保留。条数只随真新条增长,不累积变体。
       统一提交门/归一/双路同门不变,不回退327。 */
    /* build330 豆包重复/跳位根因(121432日志):锚点拼接只给Muse,
       豆包刮回虚拟窗口缩表n=5->2/3->5、7->5、6->4整表替换,
       模型5->3->5来回,pending/旧条反复插入=发出气泡重复3-5条、
       旧图反复上屏,每轮高度delta188补偿x累积667整表跳位、
       飞行终位toY=232飞到顶部叠网页版按钮。锚点拼接推广六家:
       同会话刮回是连续窗口,窗前窗后保留,只增真新条;同文连发
       按位置对齐出现次数保留,不按内容删。 */
    /* build350 快照持有现模型+刮回:union期old350被pump/切会话/
       清除改动时旧条不释放,fp328入参恒活;只读快照不改语义 */
    NSArray *old350 = [[_messages copy] autorelease];
    merged = [[merged copy] autorelease];
    if (_clearLatch313 || _historyLoading ||
        ![old350 count] || ![merged count] ||
        [old350 count] > 400 || [merged count] > 400) return merged;
    if ([cid length] && [_lastCid327 length] &&
        ![cid isEqualToString:_lastCid327]) return merged; /* 切会话整表 */
    /* build331 拼合条可拆回:刮回一条=现模型相邻两条正文拼合
       (虚拟列表把两泡刮成一条)时拆回原两条,不当变体新条累积;
       长度预筛防长文逐对normalize */
    { NSMutableArray *exp331 = [NSMutableArray array];
      BOOL split331 = NO;
      for (NSUInteger j = 0; j < [merged count]; j++) {
          DAMessage *b = [merged objectAtIndex:j];
          DAMessage *s1 = nil, *s2 = nil;
          if ([b.content length] >= 8 && [b.content length] <= 4000 &&
              ![b.attachments count]) {
              NSString *bn = [DAMessageMerger normalize:b.content];
              for (NSUInteger i = 0; i + 1 < [old350 count]; i++) {
                  DAMessage *a1 = [old350 objectAtIndex:i];
                  DAMessage *a2 = [old350 objectAtIndex:i + 1];
                  NSInteger approx = (NSInteger)([a1.content length] +
                                                 [a2.content length]);
                  if (approx < (NSInteger)[b.content length] - 16 ||
                      approx > (NSInteger)[b.content length] + 16) continue;
                  if (![a1.content length] || ![a2.content length]) continue;
                  NSString *cat = [NSString stringWithFormat:@"%@ %@",
                      [DAMessageMerger normalize:a1.content],
                      [DAMessageMerger normalize:a2.content]];
                  if ([cat isEqualToString:bn] &&
                      ![bn isEqualToString:[DAMessageMerger normalize:a1.content]]) {
                      s1 = a1; s2 = a2; break;
                  }
              }
          }
          if (s1) { [exp331 addObject:s1]; [exp331 addObject:s2]; split331 = YES; }
          else [exp331 addObject:b];
      }
      if (split331) {
          [self log331:@"split" sig:[NSString stringWithFormat:@"%lu/%lu",
              (unsigned long)[merged count], (unsigned long)[exp331 count]]
              line:[NSString stringWithFormat:
              @"build331 拼合条拆回 %lu->%lu", (unsigned long)[merged count],
              (unsigned long)[exp331 count]]];
          merged = exp331;
      } }
    NSInteger n = (NSInteger)[old350 count], m = (NSInteger)[merged count];
    NSInteger bestK328 = n - m, bestScore328 = -1;
    for (NSInteger k = -(m - 1); k <= n - 1; k++) {
        NSInteger score328 = 0, overlap328 = 0;
        for (NSInteger j = 0; j < m; j++) {
            NSInteger i = k + j;
            if (i < 0 || i >= n) continue;
            overlap328++;
            if ([self fp328:[old350 objectAtIndex:(NSUInteger)i]
                      match:[merged objectAtIndex:(NSUInteger)j]]) score328++;
        }
        if (!overlap328) continue;
        /* 同分:优先末对齐(k=n-m),其次大k(窗口靠后) */
        BOOL better328 = score328 > bestScore328 ||
            (score328 == bestScore328 && k == n - m && bestK328 != n - m) ||
            (score328 == bestScore328 && bestK328 != n - m && k > bestK328);
        if (better328) { bestScore328 = score328; bestK328 = k; }
    }
    NSInteger need328 = (n < m ? n : m) / 2;
    if (need328 < 1) need328 = 1;
    /* build332 串台:cid未知(path=/首页/重启重建)时弱对齐拼接会把
       旧会话保留头串进新会话;cid未知须重叠区全匹配才许保留头尾,
       否则以刮回为准整表替换。cid已知同会话口径不变。 */
    BOOL cidKnown332 = [cid length] && [_lastCid327 length] &&
        [cid isEqualToString:_lastCid327];
    if (!cidKnown332) {
        NSInteger ov332 = 0;
        for (NSInteger j = 0; j < m; j++) {
            NSInteger i = bestK328 + j;
            if (i >= 0 && i < n) ov332++;
        }
        if (bestScore328 < ov332) {
            /* build337 锚点弱保留旧模型优先:刮回缩表(反应/进程被杀/
               虚拟窗残片)弱对齐不整表替换删用户图文条,保留现模型
               等fuller刮回;刮回不短于模型才以刮回为准防串台 */
            BOOL shrink337 = m < n;
            [self log331:@"unioncid" sig:[NSString stringWithFormat:@"%ld/%ld/%ld/%d",
                (long)bestScore328, (long)ov332, (long)m, shrink337]
                line:[NSString stringWithFormat:
                @"build337 %@ cid未知弱对齐 score=%ld 重叠=%ld %@",
                _provider.providerId, (long)bestScore328, (long)ov332,
                shrink337 ? @"锚点弱缩表保留旧模型不删图文"
                          : @"不保留旧头尾以刮回为准防串台"]];
            /* build338 旧模型助手-only(历史用户条曾被吞)时,刮回
               带用户条=真历史恢复,不许缩表保留旧模型把用户条
               永久挡在门外;以刮回为准重建。 */
            if (shrink337) {
                NSInteger mu338 = 0, ou338 = 0;
                for (NSUInteger ui338 = 0; ui338 < [merged count]; ui338++)
                    if ([[[merged objectAtIndex:ui338] role]
                            isEqualToString:@"user"]) mu338++;
                for (NSUInteger ui338 = 0; ui338 < [old350 count]; ui338++)
                    if ([[[old350 objectAtIndex:ui338] role]
                            isEqualToString:@"user"]) ou338++;
                if (mu338 <= ou338)
                    return old350;
                daHostCrumb("build338 缩表刮回带用户条恢复历史不保留助手-only旧模型");
            }
            return merged;
        }
    }
    if (bestScore328 < need328) {
        /* build330 同会话弱对齐且刮回更短=虚拟窗口残片,整表替换
           会删条再加回(重复/跳位);保留现模型等 fuller 刮回。
           刮回不短于模型才以刮回为准(真新内容/编辑)。 */
        /* build337 锚点弱+缩表恒保留旧模型(切会话入口已整表,
           此处cid同/未知都不是真切会话),反应/空刮不删图文 */
        BOOL shrink330 = m < n;
        [self log331:@"unionweak" sig:[NSString stringWithFormat:@"%ld/%ld/%ld/%d",
            (long)bestScore328, (long)n, (long)m, shrink330]
            line:[NSString stringWithFormat:
            @"build330 %@锚点弱 score=%ld need=%ld 模型=%ld 刮回=%ld %@",
            _provider.providerId, (long)bestScore328, (long)need328,
            (long)n, (long)m,
            shrink330 ? @"同会话缩表保留模型不删条" : @"以刮回为准不累积"]]; /* build331 节流 */
        if (shrink330) {
            NSInteger mu338 = 0, ou338 = 0;
            for (NSUInteger ui338 = 0; ui338 < [merged count]; ui338++)
                if ([[[merged objectAtIndex:ui338] role]
                        isEqualToString:@"user"]) mu338++;
            for (NSUInteger ui338 = 0; ui338 < [old350 count]; ui338++)
                if ([[[old350 objectAtIndex:ui338] role]
                        isEqualToString:@"user"]) ou338++;
            if (mu338 <= ou338)
                return old350;
            daHostCrumb("build338 弱对齐缩表带用户条恢复历史");
        }
        return merged;
    }
    NSMutableArray *out = [NSMutableArray array];
    /* build337 图文绑定:窗内模型用户条(带文/附件)在刮回无fp对应
       (标记反应后刮取分组变/条被吞)不随窗权威删除,按原相对位
       保留;助手条照旧以刮回为准(编辑/重生成不留旧) */
    NSMutableArray *keepUser337 = [NSMutableArray array];
    for (NSInteger i337 = bestK328; i337 < bestK328 + m && i337 < n; i337++) {
        if (i337 < 0) continue;
        DAMessage *um337 = [old350 objectAtIndex:(NSUInteger)i337];
        if (![um337.role isEqualToString:@"user"]) continue;
        if (![um337.content length] && ![um337.attachments count]) continue;
        BOOL matched337 = NO;
        for (NSInteger j337 = 0; j337 < m && !matched337; j337++)
            matched337 = [self fp328:um337
                match:[merged objectAtIndex:(NSUInteger)j337]];
        if (!matched337)
            [keepUser337 addObject:[NSArray arrayWithObjects:
                [NSNumber numberWithInteger:i337 - bestK328], um337, nil]];
    }
    for (NSInteger i = 0; i < bestK328 && i < n; i++) {
        DAMessage *hm332 = [old350 objectAtIndex:(NSUInteger)i];
        if ([hm332.providerId length] &&
            ![hm332.providerId isEqualToString:_provider.providerId]) continue; /* build332 保留头别家条丢 */
        [out addObject:hm332];
    }
    for (NSInteger j = 0; j < m; j++) {
        DAMessage *b = [merged objectAtIndex:(NSUInteger)j];
        NSInteger i = bestK328 + j;
        if (i >= 0 && i < n) {
            DAMessage *a = [old350 objectAtIndex:(NSUInteger)i];
            if ([self fp328:a match:b]) {
                /* build331 变体取长只认前缀续长:刮回更长且以现模型
                   正文为前缀才取刮回;非前缀变体(头插工具段/改写)
                   保留现模型不翻转,thinking/sources/附件仍合并 */
                NSString *an331 = [DAMessageMerger normalize:a.content];
                NSString *bn331 = [DAMessageMerger normalize:b.content];
                BOOL prefixGrow331 = [bn331 length] > [an331 length] &&
                    [an331 length] && [bn331 hasPrefix:an331];
                /* build336 DeepSeek长回复没进原生(145038截图网页
                   代码回复完整/原生停首段):流式markdown重排(粗体/
                   标题/代码围栏插入)使续长不再是前缀,fp靠头片段
                   仍判同条,旧口径恒保留首段、后续全量刮回被同内容
                   零提交吞。DeepSeek刮回显著更长(fp已证同条)即取
                   刮回;其余五家build331防变体翻转口径不变 */
                /* build431 流式前缀合并推广六家:markdown 重排使续长
                   不再是前缀时,旧口径只有 DeepSeek 取刮回长文,其余
                   家恒保留首段、后续全量被同内容零提交吞。fp 已证
                   同条且刮回显著更长(>8)即取刮回,用户条仍恒认现
                   模型(userWin337),同长变体防翻转口径不变。 */
                BOOL dsGrow336 = [bn331 length] > [an331 length] + 8;
                /* build431 流式非前缀覆盖:markdown 定稿重排后
                   刮回与现模型近等长(差<=8)甚至略短,旧口径恒
                   保留首段、定稿全文永不覆盖。fp 已证同条+助手
                   条+正文>=40 时以最新刮回为准;短状态条防翻转
                   口径不变,用户条仍恒认现模型。 */
                if (!dsGrow336 && ![a.role isEqualToString:@"user"] &&
                    [bn331 length] >= 40 &&
                    [bn331 length] + 8 >= [an331 length] &&
                    ![bn331 isEqualToString:an331])
                    dsGrow336 = YES;
                /* build337 用户条恒认现模型(反应徽标拼进刮回正文
                   不进气泡),附件仍与刮回合并保图文绑定 */
                BOOL userWin337 = [a.role isEqualToString:@"user"];
                DAMessage *win331 = userWin337 ? a
                    : ((prefixGrow331 || dsGrow336) ? b : a);
                DAMessage *lose331 = userWin337 ? b
                    : ((prefixGrow331 || dsGrow336) ? a : b);
                BOOL fieldDiff331 =
                    ![(win331.thinking ?: @"") isEqualToString:(lose331.thinking ?: @"")] ||
                    [win331.sources count] != [lose331.sources count] ||
                    ![(win331.searchInfo ?: @"") isEqualToString:(lose331.searchInfo ?: @"")] ||
                    [win331.attachments count] != [lose331.attachments count];
                if (!fieldDiff331) { [out addObject:win331]; continue; }
                DAMessage *cp331 = [self copyMsg251:win331 atts:win331.attachments];
                if ([lose331.thinking length] > [cp331.thinking length] &&
                    (![cp331.thinking length] ||
                     [[DAMessageMerger normalize:lose331.thinking]
                         hasPrefix:[DAMessageMerger normalize:cp331.thinking]]))
                    cp331.thinking = lose331.thinking;
                if ([lose331.sources count] > [cp331.sources count])
                    cp331.sources = lose331.sources;
                if ([lose331.searchInfo length] && ![cp331.searchInfo length])
                    cp331.searchInfo = lose331.searchInfo;
                if ([lose331.attachments count]) {
                    NSMutableArray *atts331 = [NSMutableArray arrayWithArray:
                        cp331.attachments ?: [NSArray array]];
                    for (NSUInteger ai = 0; ai < [lose331.attachments count]; ai++) {
                        NSDictionary *ad = [lose331.attachments objectAtIndex:ai];
                        NSString *k = [self stableAttToken331:ad];
                        BOOL has = NO;
                        for (NSUInteger aj = 0; aj < [atts331 count]; aj++)
                            if ([[self stableAttToken331:[atts331 objectAtIndex:aj]]
                                    isEqualToString:k]) { has = YES; break; }
                        if (!has) [atts331 addObject:ad];
                    }
                    cp331.attachments = atts331;
                }
                [out addObject:cp331];
                continue;
            }
        }
        [out addObject:b]; /* 窗内真新条按刮回序入位,不交错累积 */
    }
    if ([keepUser337 count]) {
        NSInteger head337 = bestK328 > 0 ? bestK328 : 0;
        if (head337 > (NSInteger)[out count]) head337 = (NSInteger)[out count];
        for (NSInteger ki337 = (NSInteger)[keepUser337 count] - 1; ki337 >= 0; ki337--) {
            NSArray *kp337 = [keepUser337 objectAtIndex:(NSUInteger)ki337];
            NSInteger at337 = head337 + [[kp337 objectAtIndex:0] integerValue];
            if (at337 < 0) at337 = 0;
            if (at337 > (NSInteger)[out count]) at337 = (NSInteger)[out count];
            [out insertObject:[kp337 objectAtIndex:1] atIndex:(NSUInteger)at337];
        }
        [self log331:@"keepuser" sig:[NSString stringWithFormat:@"%lu/%ld",
            (unsigned long)[keepUser337 count], (long)m]
            line:[NSString stringWithFormat:
            @"build337 反应/刮取吞条保留用户图文条 %lu条不删原消息",
            (unsigned long)[keepUser337 count]]];
    }
    for (NSInteger i = bestK328 + m; i < n; i++)
        if (i >= 0) {
            DAMessage *tm332 = [old350 objectAtIndex:(NSUInteger)i];
            if ([tm332.providerId length] &&
                ![tm332.providerId isEqualToString:_provider.providerId]) continue; /* build332 保留尾别家条丢 */
            [out addObject:tm332];
        }
    /* build329 保留段过归一:121255日志模型28刮回20 k=7,保留头尾
       含旧chrome/变体永不清除=无关气泡+重复轮次残留;整表过
       canonical清chrome,真重复同文不删(只删整条chrome)。 */
    NSArray *clean329 = [self canonical327:out];
    [self log331:@"union" sig:[NSString stringWithFormat:@"%ld/%ld/%ld/%ld/%lu",
        (long)n, (long)m, (long)bestK328, (long)bestScore328,
        (unsigned long)[clean329 count]]
        line:[NSString stringWithFormat:
        @"build330 %@锚点拼接 模型=%ld 刮回=%ld 对齐k=%ld score=%ld 出=%lu 不膨胀不乱序 build329保留头=%ld尾=%ld 清chrome后=%lu",
        _provider.providerId, (long)n, (long)m, (long)bestK328, (long)bestScore328,
        (unsigned long)[clean329 count],
        (long)(bestK328 > 0 ? bestK328 : 0),
        (long)(n - (bestK328 + m) > 0 ? n - (bestK328 + m) : 0),
        (unsigned long)[clean329 count]]]; /* build331 同计数只记变化 */
    return clean329;
}

/* build346 重复气泡二遍合并(union328之后、入缓存/签名之前):
   合并器只按baseline后同文匹配,baseline陈旧偏高/union保留头尾
   +keepUser337重插/settled本地条保留(build339)都会让同一条
   user以pending对象+刮回条两份进模型。稳定身份=本地条
   (pending对象或pending_ id)+刮回user条fp同条(正文/尾emoji/
   附件token),按出现顺序一对一消费:同文真连发刮回几条消几条
   本地,未刮回的本地保留上屏。位置门:刮回位>=baseline-4
   (chrome过滤/虚拟缩表位移容差)且本地条在其后,历史同文
   不吞新发。空文只认附件token/kind+name,不拿空对空。 */
- (NSString *)stripOptionPrefix460:(NSString *)s {
    NSString *t = [DAMessageMerger normalize:s ?: @""];
    if ([t length] >= 3) {
        unichar c0 = [t characterAtIndex:0];
        unichar c1 = [t characterAtIndex:1];
        if (((c0 >= 'A' && c0 <= 'Z') || (c0 >= 'a' && c0 <= 'z')) &&
            (c1 == '.' || c1 == ')' || c1 == ':' || c1 == 0x3001))
            t = [DAMessageMerger normalize:[t substringFromIndex:2]];
    }
    return t;
}
- (BOOL)weakAnchor460:(DAMessage *)local match:(DAMessage *)cand {
    /* 回声弱锚点:附件名/选项标题。通用名不算,须具体文件名或
       足够长的选项标题;调用方已做 baseline/距离门,只认本轮。 */
    NSArray *generic = [NSArray arrayWithObjects:@"图片",@"附件",@"文件",
        @"视频",@"文档",@"音频",@"image",@"file",@"video",nil];
    for (NSUInteger a = 0; a < [local.attachments count]; a++) {
        NSDictionary *da = [local.attachments objectAtIndex:a];
        NSString *nm = [da objectForKey:@"name"];
        if (![nm isKindOfClass:[NSString class]] || [nm length] < 4)
            continue;
        NSString *base = [[nm lastPathComponent]
            stringByDeletingPathExtension];
        if ([generic containsObject:nm] || [generic containsObject:base])
            continue;
        if ([cand.content rangeOfString:nm].location != NSNotFound)
            return YES;
        for (NSUInteger b = 0; b < [cand.attachments count]; b++) {
            NSString *cn = [[cand.attachments objectAtIndex:b]
                objectForKey:@"name"];
            if ([cn isKindOfClass:[NSString class]] &&
                [cn isEqualToString:nm]) return YES;
        }
    }
    NSString *lt = [self stripOptionPrefix460:local.content];
    NSString *ct = [self stripOptionPrefix460:cand.content];
    if ([lt length] >= 3 && [lt isEqualToString:ct]) return YES;
    if ([lt length] >= 4 && [ct length] > [lt length] &&
        [ct rangeOfString:lt].location != NSNotFound) return YES;
    if ([ct length] >= 4 && [lt length] > [ct length] &&
        [lt rangeOfString:ct].location != NSNotFound) return YES;
    return NO;
}
- (NSArray *)dedupe346:(NSArray *)merged {
    merged = [[merged copy] autorelease]; /* build350 快照持有防去重摘pending时条释放 */
    if ([merged count] < 2) return merged;
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:[merged count]];
    NSMutableSet *seenPtr = [NSMutableSet set];
    NSMutableDictionary *seenId = [NSMutableDictionary dictionary];
    NSInteger dropped346 = 0;
    for (NSUInteger i = 0; i < [merged count]; i++) {
        DAMessage *mm = [merged objectAtIndex:i];
        NSValue *ptr = [NSValue valueWithPointer:(void *)mm];
        if ([seenPtr containsObject:ptr]) { dropped346++; continue; }
        [seenPtr addObject:ptr];
        NSString *mid = mm.messageId ?: @"";
        if ([mid length] && ![mid hasPrefix:@"pending_"]) {
            NSString *k = [NSString stringWithFormat:@"%@|%@", mm.role ?: @"", mid];
            NSNumber *at = [seenId objectForKey:k];
            if (at) {
                DAMessage *old = [out objectAtIndex:[at unsignedIntegerValue]];
                NSUInteger richOld = [daNorm346(old.content) length] +
                    [old.attachments count] * 1000 + [old.thinking length];
                NSUInteger richNew = [daNorm346(mm.content) length] +
                    [mm.attachments count] * 1000 + [mm.thinking length];
                if (richNew > richOld)
                    [out replaceObjectAtIndex:[at unsignedIntegerValue] withObject:mm];
                dropped346++; continue;
            }
            [seenId setObject:[NSNumber numberWithUnsignedInteger:[out count]] forKey:k];
        }
        [out addObject:mm];
    }
    /* 本地条 vs 刮回条一对一消费 */
    NSMutableSet *usedScraped = [NSMutableSet set];
    NSMutableArray *keep = [NSMutableArray arrayWithCapacity:[out count]];
    for (NSUInteger i = 0; i < [out count]; i++) {
        DAMessage *mm = [out objectAtIndex:i];
        BOOL isLocal = [mm.role isEqualToString:@"user"] &&
            ([_pending containsObject:mm] ||
             [(mm.messageId ?: @"") hasPrefix:@"pending_"]);
        if (!isLocal) { [keep addObject:mm]; continue; }
        DAMessage *twin = nil;
        for (NSUInteger j = 0; j < [out count] && !twin; j++) {
            if (j == i) continue;
            /* build346 距离门:副本对同轮相邻(中间至多隔回复/附件条);
               baseline是刮回窗坐标、merged是union全模型坐标,虚拟窗
               下两者错位,单靠baseline门会误吞远处历史同文 */
            if ((j > i ? j - i : i - j) > 8) continue;
            DAMessage *cand = [out objectAtIndex:j];
            if (![cand.role isEqualToString:@"user"]) continue;
            if ([_pending containsObject:cand] ||
                [(cand.messageId ?: @"") hasPrefix:@"pending_"]) continue;
            if ([usedScraped containsObject:
                    [NSValue valueWithPointer:(void *)cand]]) continue;
            if (mm.baseline > 0 && (NSInteger)j < mm.baseline - 4) continue;
            NSString *lt = daNorm346(mm.content), *ct = daNorm346(cand.content);
            BOOL same = NO;
            if ([lt length] && [ct length])
                same = [self fp328:mm match:cand] ||
                       [self weakAnchor460:mm match:cand];
            else if ([mm.attachments count] &&
                     ([cand.attachments count] || [ct length]) &&
                     [self weakAnchor460:mm match:cand]) same = YES;
            else if (![lt length] && ![ct length] &&
                     [mm.attachments count] && [cand.attachments count]) {
                for (NSUInteger a = 0; a < [mm.attachments count] && !same; a++)
                    for (NSUInteger b = 0; b < [cand.attachments count] && !same; b++) {
                        NSDictionary *da = [mm.attachments objectAtIndex:a];
                        NSDictionary *db = [cand.attachments objectAtIndex:b];
                        same = [[self stableAttToken331:da]
                                   isEqualToString:[self stableAttToken331:db]] ||
                            ([[da objectForKey:@"kind"] isEqualToString:
                                 [db objectForKey:@"kind"]] &&
                             [[da objectForKey:@"name"] isKindOfClass:[NSString class]] &&
                             [[da objectForKey:@"name"] length] &&
                             [[da objectForKey:@"name"] isEqualToString:
                                 [db objectForKey:@"name"]]);
                    }
            }
            if (same) twin = cand;
        }
        if (!twin) { [keep addObject:mm]; continue; }
        [usedScraped addObject:[NSValue valueWithPointer:(void *)twin]];
        /* 本地附件移植:刮回附件缺/不可加载时保留本地file图 */
        if ([mm.attachments count] > [twin.attachments count]) {
            NSMutableArray *atts = [NSMutableArray arrayWithArray:
                twin.attachments ?: [NSArray array]];
            for (NSUInteger a = 0; a < [mm.attachments count]; a++) {
                NSDictionary *da = [mm.attachments objectAtIndex:a];
                NSString *k = [self stableAttToken331:da]; BOOL has = NO;
                for (NSUInteger b = 0; b < [atts count]; b++)
                    if ([[self stableAttToken331:[atts objectAtIndex:b]]
                            isEqualToString:k]) { has = YES; break; }
                if (!has) [atts addObject:da];
            }
            twin.attachments = atts;
        }
        [self sendSettle347:mm]; /* build347 定案+停看门狗再摘登记 */
        [_pending removeObject:mm];
        dropped346++;
    }
    if (dropped346)
        [self log331:@"dedupe346" sig:[NSString stringWithFormat:@"%ld/%lu",
            (long)dropped346, (unsigned long)[keep count]]
            line:[NSString stringWithFormat:
            @"build346 稳定身份去重 drop=%ld 出=%lu 发一次只显一次",
            (long)dropped346, (unsigned long)[keep count]]];
    return dropped346 ? keep : merged;
}
/* build346 会话缓存LRU(上限12)+30分钟过期:旧版>24整清抖动+
   无过期,陈旧缓存入模再被刮回覆盖=跳位;同key刷新只挪序。 */
- (void)convCacheStore346:(NSArray *)msgs key:(NSString *)key346 {
    if (![key346 length] || ![msgs count]) return;
    if (!_convCacheAt346) _convCacheAt346 = [[NSMutableDictionary alloc] init];
    if (!_convCacheOrder346) _convCacheOrder346 = [[NSMutableArray alloc] init];
    [_convCache setObject:[[msgs copy] autorelease] forKey:key346];
    [_convCacheAt346 setObject:[NSNumber numberWithDouble:
        [[NSDate date] timeIntervalSince1970]] forKey:key346];
    [_convCacheOrder346 removeObject:key346];
    [_convCacheOrder346 addObject:key346];
    double now346 = [[NSDate date] timeIntervalSince1970];
    while ([_convCacheOrder346 count] > 12 ||
           ([_convCacheOrder346 count] > 1 &&
            now346 - [[_convCacheAt346 objectForKey:
                [_convCacheOrder346 objectAtIndex:0]] doubleValue] > 1800)) {
        NSString *old346 = [_convCacheOrder346 objectAtIndex:0];
        if ([old346 isEqualToString:key346]) break;
        [_convCache removeObjectForKey:old346];
        [_convCacheAt346 removeObjectForKey:old346];
        [_convCacheOrder346 removeObjectAtIndex:0];
    }
}
- (void)pruneCaches346 {
    /* build346 集合上限:展开/思考/reveal完成集按不稳定id累积 */
    if ([_expandedIds count] > 256) [_expandedIds removeAllObjects];
    if ([_thinkCollapsed337 count] > 256) [_thinkCollapsed337 removeAllObjects];
    if ([_revealDone250 count] > 256) [_revealDone250 removeAllObjects];
}
/* build336 未读只认真新回复,六家同口径。根因(日志14:57:06/
   14:58:48/14:59:02):旧版wasGenerating->!gen就计未读,Muse
   gen误报振荡(stop/think残留,list4<->5 chrome进出)模型恒6
   pending0无发送,每跌一次未读+1。修:①本轮真发送武装
   (发送/重试/重新生成/编辑重发置arm,pending/settled续武装)
   且末user后真有回复、gen落才计一次;②无武装的外部新回复
   须gen落+尾助手签名异于已见基线+同cid+非历史/下拉/切对话
   上下文才计;③首刮/切cid/历史加载/下拉刮取只建基线不计,
   历史前插尾签名不变、chrome/菜单振荡合并尾不变均不计。 */
- (void)unread336Merged:(NSArray *)merged cid:(NSString *)cid
    gen:(BOOL)gen settled:(BOOL)settled wasGen:(BOOL)wasGen
    prevCid:(NSString *)prevCid prevCount:(NSInteger)prevCount {
    if ([self pendingActiveCount347] || settled) _unreadArm336 = YES; /* build347 */
    NSInteger lastUser336 = -1;
    for (NSInteger i = (NSInteger)[merged count] - 1; i >= 0; i--)
        if ([[[merged objectAtIndex:(NSUInteger)i] role]
                isEqualToString:@"user"]) { lastUser336 = i; break; }
    DAMessage *reply336 = nil;
    for (NSInteger i = lastUser336 + 1; i < (NSInteger)[merged count]; i++) {
        DAMessage *cand336 = [merged objectAtIndex:(NSUInteger)i];
        if (![cand336.role isEqualToString:@"user"] &&
            ([cand336.content length] || [cand336.thinking length] ||
             [cand336.attachments count])) reply336 = cand336;
    }
    if (!reply336) return; /* 无真回复不计,武装保留等回复到 */
    DAMessage *user336 = lastUser336 >= 0
        ? [merged objectAtIndex:(NSUInteger)lastUser336] : nil;
    NSString *tail336 = [NSString stringWithFormat:@"%@|%lu|%lu|%lu|%lu",
        cid ?: @"", (unsigned long)[user336.content length],
        (unsigned long)[user336.content hash],
        (unsigned long)[reply336.content length],
        (unsigned long)[reply336.content hash]];
    BOOL baseCtx336 = !_unreadSeen336 || prevCount == 0 ||
        _historyLoading || _pullLoading333 ||
        [[NSDate date] timeIntervalSince1970] < _switchGraceUntil ||
        ([cid length] && [_unreadCid336 length] &&
         ![cid isEqualToString:_unreadCid336]) ||
        ([cid length] && [prevCid length] &&
         ![cid isEqualToString:prevCid] && !_unreadArm336);
    if (gen) {
        /* 生成中/误报gen:历史首刮建基线,真流式不更新基线
           (更新了完成时尾签名同基线漏计) */
        if (baseCtx336 && !_unreadArm336) {
            [_unreadSeen336 release]; _unreadSeen336 = [tail336 copy];
            [_unreadCid336 release]; _unreadCid336 = [cid copy];
        }
        return;
    }
    NSString *userKey336 = [NSString stringWithFormat:@"%@|%lu|%lu",
        cid ?: @"", (unsigned long)[user336.content length],
        (unsigned long)[user336.content hash]];
    BOOL count336 = NO;
    if (_unreadArm336) {
        /* 同轮只计一次:pending续武装/gen振荡尾变不重复计;
           尾同已见基线且未settled=旧回复不计,武装保留等真回复 */
        if ([userKey336 isEqualToString:_unreadCounted336]) {
            _unreadArm336 = NO; return;
        }
        if (!settled && [tail336 isEqualToString:_unreadSeen336])
            return;
        count336 = YES;
        [_unreadCounted336 release];
        _unreadCounted336 = [userKey336 copy];
    }
    else if (!baseCtx336 && _unreadSeen336 &&
             ![tail336 isEqualToString:_unreadSeen336] && wasGen) {
        /* 外部真新回复:菜单/chrome短标签不计 */
        NSString *norm336 = [DAMessageMerger normalize:reply336.content];
        NSArray *ban336 = [NSArray arrayWithObjects:@"主聊天",
            @"历史对话", @"新对话", @"新建对话", @"设置", @"搜索",
            @"全部对话", @"最近对话", @"首页", @"主页", nil];
        count336 = ![ban336 containsObject:norm336] &&
            ([norm336 length] >= 2 || [reply336.attachments count]);
    }
    if (count336) {
        daHostUnread((int)_aiIdx);
        daHostCrumb([[NSString stringWithFormat:
            @"build336 未读真新回复 %@ arm=%d 模型=%lu",
            _provider.providerId, _unreadArm336,
            (unsigned long)[merged count]] UTF8String]);
    } else if (wasGen || baseCtx336) {
        [self log331:@"unreadbase" sig:tail336 line:[NSString stringWithFormat:
            @"build336 未读不计 %@ gen落无真新回复/历史基线 arm=%d base=%d",
            _provider.providerId, _unreadArm336, baseCtx336]];
    }
    _unreadArm336 = NO;
    [_unreadSeen336 release]; _unreadSeen336 = [tail336 copy];
    [_unreadCid336 release]; _unreadCid336 = [cid copy];
}
- (void)bridge:(DAWebBridge *)b didUpdateMessages:(NSArray *)messages conversationId:(NSString *)cid generating:(BOOL)gen {
    /* build332 串台隔离:只认自家桥提交,别家桥/旧桥回调整表丢弃 */
    if (b && _bridge && b != _bridge) {
        daHostCrumb([[NSString stringWithFormat:
            @"build332 串台拦截 %@ 收到非自家桥提交 n=%lu 已丢",
            _provider.providerId, (unsigned long)[messages count]] UTF8String]);
        return;
    }
    /* build332 无cid不提交:cid空或"/"(首页/主聊天列表)刮回整表丢,
       模型保持不变;主聊天/历史列表/侧栏永不进模型 */
    if ([cid length] <= 1) {
        [self log331:@"nocid" sig:[NSString stringWithFormat:@"%@/%lu",
            cid ?: @"", (unsigned long)[messages count]]
            line:[NSString stringWithFormat:
            @"build332 %@ 无cid不提交 cid=%@ n=%lu 模型保持",
            _provider.providerId, cid ?: @"(空)",
            (unsigned long)[messages count]]];
        return;
    }
    /* build338 划到左侧自动加载所有对话记录:左卡打开/横滑中
       桥刮取回调整表提交+整表reload把历史全量显形。左滑只开
       左卡:非生成非pending非点历史加载的消息只缓存不提交
       不扩窗,关左卡后回放;左卡会话列表走独立回调照常刷新。
       生成中回复照常提交(窗守卫在doReload),不丢新回复。 */
    if (daHostDrawerOpen338() && !gen && ![self pendingActiveCount347] && /* build347 */
        !_historyLoading && !_switchCid) {
        [_closeWinMsgs release]; _closeWinMsgs = [messages retain];
        [_closeWinCid release]; _closeWinCid = [cid retain];
        _closeWinGen = gen;
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(flushCloseWindow) object:nil];
        [self performSelector:@selector(flushCloseWindow)
                   withObject:nil afterDelay:0.5];
        [self log331:@"draweropen338" sig:[NSString stringWithFormat:@"%lu",
            (unsigned long)[messages count]]
            line:[NSString stringWithFormat:
            @"build338 左卡打开消息只缓存不全量加载 n=%lu 模型=%lu win=%ld",
            (unsigned long)[messages count],
            (unsigned long)[_messages count], (long)_windowStart]];
        return;
    }
    messages = [self filterClearLatch313:messages cid:cid]; /* build313 清除后旧消息零复活 */
    messages = [self canonical327:messages]; /* build327 剥前缀/丢chrome/折叠ID清单 */
    { BOOL asst286 = gen;
      for (NSUInteger i286 = 0; i286 < [messages count] && !asst286; i286++)
          if (![[[messages objectAtIndex:i286] role] isEqualToString:@"user"] &&
              [[[messages objectAtIndex:i286] content] length]) asst286 = YES;
      if (asst286) [self loginEvidence286:@"messages"]; }
    { NSInteger asst282 = 0; for (NSUInteger i282 = 0; i282 < [messages count]; i282++)
        if (![[[messages objectAtIndex:i282] role] isEqualToString:@"user"]) asst282++;
      /* build331 两条合并一条+同签名同计数只记变化 */
      [self log331:@"didupdate" sig:[NSString stringWithFormat:@"%lu/%ld/%d/%lu/%lu/%d",
          (unsigned long)[messages count], (long)asst282, gen,
          (unsigned long)[_messages count], (unsigned long)[_pending count],
          _clearLatch313]
          line:[NSString stringWithFormat:
          @"build317 收链 %@ 桥报n=%lu asst=%ld gen=%d 模型=%lu pending=%lu latch=%d",
          _provider.providerId, (unsigned long)[messages count], (long)asst282,
          gen, (unsigned long)[_messages count],
          (unsigned long)[_pending count], _clearLatch313]]; }
    /* build200 切对话过渡期网页常先刮到空列表,旧版整表替换成空白
       且后续同签名不再刷。宽限内空刮取忽略,保留旧消息等真内容。 */
    if (![messages count] && [[NSDate date] timeIntervalSince1970] < _switchGraceUntil) {
        [self status:@"已同步" kind:0] /* build349 */; return; /* build335 门内空刮取不报自动加载 */
    }
    /* build337 空刮不覆盖非空模型(六家同会话):网页进程被杀/页面
       空白/虚拟列表未挂载时桥报n=0或全chrome过滤后为空,旧版
       merged=0整表提交模型20->0。同cid(或cid未知)且非清除闩锁
       时保留现模型等恢复刮回;切/新会话cid变照常整表。 */
    if (![messages count] && [_messages count] && !_clearLatch313 &&
        (![_lastCid327 length] || [cid isEqualToString:_lastCid327])) {
        [self log331:@"emptyscrape" sig:[NSString stringWithFormat:@"%lu/%d",
            (unsigned long)[_messages count], gen]
            line:[NSString stringWithFormat:
            @"build337 空刮保留模型 %@ 模型=%lu gen=%d 不覆盖等恢复",
            _provider.providerId, (unsigned long)[_messages count], gen]];
        if (!gen && _generating) { _generating = NO; [self notifyState]; }
        return;
    }
    /* build205 左关落位后6s窗:消息回调只缓存不reload/不notify,
       签名不更新;延迟回调UAF门(DeepSeek)。
       build206 此前只丢弃不回放:点历史先关抽屉,桥两轮+refreshSoon
       刮取全落窗内被丢,窗外无新回调,历史永远空白。改真缓存:
       存最新一份,窗到期回放同一回调真加载。 */
    /* build282 评审:同内容force上报不刷新看门狗计时(移签名去重后),
       否则末条user每5s同表回调把idle永续命、生成态永不释放 */
    if (gen && [self isMuseProvider474] && !_genWatchArmed320) {
        /* build320 看门狗真断点:旧版每轮gen回调cancel+重排12s,
           桥2s一轮force刮取回调不断,看门狗永远等不到到期,
           思考中20秒不释放(319真机)。已装不重置,到期按idle判定。 */
        _genWatchArmed320 = YES;
        [self performSelector:@selector(genWatch281) withObject:nil afterDelay:12.0];
    }
    if ([self isMuseProvider474] && _isCurrent323) [self startClaudePoll323]; /* build323 无条件,不依赖桥报gen */
    if (daHostDrawerCloseWindow()) {
        [self log331:@"closewin" sig:[NSString stringWithFormat:@"%lu",
            (unsigned long)[messages count]]
            line:[NSString stringWithFormat:@"消息回调关窗已缓存 build206 n=%lu",
            (unsigned long)[messages count]]]; /* build331 同计数只记变化 */
        [_closeWinMsgs release]; _closeWinMsgs = [messages retain];
        [_closeWinCid release]; _closeWinCid = [cid retain];
        _closeWinGen = gen; _generating = gen;
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(flushCloseWindow) object:nil];
        [self performSelector:@selector(flushCloseWindow) withObject:nil
                   afterDelay:daHostDrawerCloseWindowRemaining() + 0.15];
        return;
    }
    if (_historyLoading && ![messages count] &&
        [[NSDate date] timeIntervalSince1970] >= _switchGraceUntil) {
        _historyLoading = NO; [self updateLoadingLabel]; /* build215 空历史/加载失败过宽限释放弹窗,不永久拦截 */
    }
    BOOL wasGenerating = _generating;
    if (gen && !wasGenerating) _genStart337 = [[NSDate date] timeIntervalSince1970]; /* build337 思考计时起点 */
    /* build337 sig11实锤(unread336Merged栈):prevCid借_lastCid327,
       下文[_lastCid327 release]+copy后借指针悬空,unread读prevCid
       use-after-free。copy持有,用完两出口release。 */
    NSString *prevCid336 = [_lastCid327 copy]; /* build336 未读基线cid */
    NSInteger prevCount336 = (NSInteger)[_messages count];
    _lastScrapedCount = (NSInteger)[messages count];
    BOOL sendSettled = NO;
    /* build315 连发抖根因二:旧版刮取条数>baseline就把全部pending
       一并确认——连发三条baseline相同,网页只出现第一条时三条全
       settled,合并器把settled未匹配的二三条当副本丢弃,pumpCommit
       逐tick删末行,刮取追上再逐条加回=气泡消失又蹦回抖动。改按
       顺序逐条匹配刮回的user条(baseline后、同文、游标推进,同合并
       器口径),匹配到几条确认几条,未匹配保持pending上屏不丢。 */
    { NSInteger cursor315 = 0;
      for (NSUInteger i = 0; i < [_pending count]; i++) {
        DAMessage *pm = [_pending objectAtIndex:i];
        if (!pm.pending && !pm.sendFailed) continue;
        if (pm.sendAcked) { /* build331 桥回执已确认;build347 状态机收口 */
            if ([self sendSettle347:pm]) sendSettled = YES;
            continue;
        }
        if (![[DAMessageMerger normalize:pm.content] length]) continue; /* build331 空文附件条不拿空user误确认 */
        NSInteger floor315 = cursor315;
        if (pm.baseline > floor315 &&
            pm.baseline <= (NSInteger)[messages count])
            floor315 = pm.baseline; /* build330 缩表放宽同合并器 */
        for (NSInteger j = floor315; j < (NSInteger)[messages count]; j++) {
            DAMessage *sm = [messages objectAtIndex:(NSUInteger)j];
            if ([sm.role isEqualToString:@"user"] &&
                [[DAMessageMerger normalize:sm.content] isEqualToString:
                    [DAMessageMerger normalize:pm.content]]) {
                cursor315 = j + 1;
                if (pm.pending || pm.sendFailed) {
                    if ([self sendSettle347:pm]) sendSettled = YES; /* build347 */
                }
                break;
            }
        }
      } }
    NSArray *merged = [DAMessageMerger mergeScraped:messages pending:_pending];
    merged = [self union328:merged cid:cid]; /* build328 双路统一门锚点拼接不膨胀 */
    merged = [self dedupe346:merged]; /* build346 pending/刮回稳定身份合并,发一次只显一次 */
    /* build337 merged空第二道:合并/锚点后为空但模型非空同会话,
       不提交清表(pending在途条不在此列,merged含pending非空) */
    if (![merged count] && [_messages count] && !_clearLatch313 &&
        (![prevCid336 length] || [cid isEqualToString:prevCid336])) {
        [self log331:@"emptymerged" sig:[NSString stringWithFormat:@"%lu",
            (unsigned long)[_messages count]]
            line:[NSString stringWithFormat:
            @"build337 merged空保留模型 %@ 模型=%lu 不清表",
            _provider.providerId, (unsigned long)[_messages count]]];
        [prevCid336 release];
        return;
    }
    if ([cid length]) { [_lastCid327 release]; _lastCid327 = [cid copy]; }
    /* build331 stamp provider+cid(mono键隔离);cid空用上次 */
    { NSString *stampCid331 = [cid length] ? cid : (_lastCid327 ?: @"");
      NSMutableArray *own332 = [NSMutableArray array];
      for (NSUInteger i = 0; i < [merged count]; i++) {
          DAMessage *sm331 = [merged objectAtIndex:i];
          /* build332 已盖别家章的条不许改章冒充自家,直接丢防串台 */
          if ([sm331.providerId length] &&
              ![sm331.providerId isEqualToString:_provider.providerId]) continue;
          sm331.providerId = _provider.providerId;
          if ([stampCid331 length]) sm331.conversationId = stampCid331;
          [own332 addObject:sm331];
      }
      merged = own332; }
    if (_aiIdx == 0) /* build331 同计数只记变化 */
        [self log331:@"merged" sig:[NSString stringWithFormat:@"%lu/%lu/%lu/%ld/%d",
            (unsigned long)[merged count], (unsigned long)[_messages count],
            (unsigned long)[_pending count], (long)_windowStart, _clearLatch313]
            line:[NSString stringWithFormat:
            @"build320 Muse收链 merged=%lu 模型=%lu pending=%lu win=%ld latch=%d",
            (unsigned long)[merged count], (unsigned long)[_messages count],
            (unsigned long)[_pending count], (long)_windowStart,
            _clearLatch313]];
    if ([merged count] && !_clearLatch313) { /* build225 存内存缓存;build313 闩锁期不拿过滤尾覆盖旧对话缓存,主动加载仍先显旧表 */
        /* build346 LRU+过期存缓存,墓碑禁回写口径不变 */
        if ([cid length] && ![_bridge isTombstoned334:cid])
            [self convCacheStore346:merged key:[NSString stringWithFormat:@"%@|%@", _provider.providerId, cid]];
        if ([_switchCid length] && ![_bridge isTombstoned334:_switchCid])
            [self convCacheStore346:merged key:[NSString stringWithFormat:@"%@|%@", _provider.providerId, _switchCid]];
        [self pruneCaches346];
    }
    [self unread336Merged:merged cid:cid gen:gen settled:sendSettled
        wasGen:wasGenerating prevCid:prevCid336
        prevCount:prevCount336]; /* build336 未读判定单口,零提交路同 */
    /* build331 同内容零提交:签名含thinking/sources/searchInfo+
       附件稳定token(不hash签名URL);union输出与现模型指纹同=
       零reload零补偿直接返回;签名环(近6轮)防双路A/B交替
       每轮互翻整表提交。cid变/历史/清除闩锁不走环。 */
    { if ([cid length] && [_lastCid327 length] &&
          ![cid isEqualToString:_lastCid327]) [self clearSigRing331];
      NSString *baseSig331 = [self sig331ForMessages:merged];
      NSString *sig = baseSig331;
      if (![self isMuseProvider474] && gen) /* 非Claude生成态翻转仍触发(原口径) */
          sig = [sig stringByAppendingString:@"|gen"];
      NSString *modelSig331 = [self sig331ForMessages:_messages];
      BOOL ringHit331 = [_sigRing331 containsObject:sig];
      /* 表格未与模型同步(UI被取消/未刷)不零提交,先补刷 */
      BOOL tableSynced331 = !_table ||
          [_table numberOfRowsInSection:0] ==
              (NSInteger)[_messages count] - _windowStart ||
          _reloadPending || _uiPending251;
      if (!sendSettled && !_historyLoading && !_clearLatch313 &&
          tableSynced331 &&
          ([baseSig331 isEqualToString:modelSig331] ||
           (ringHit331 &&
            (NSInteger)[_messages count] >= (NSInteger)[merged count]))) {
          [self log331:@"zerocommit" sig:sig
                  line:[NSString stringWithFormat:
                  @"build331 同内容零提交 %@ ring=%d model=%lu merged=%lu 零reload零补偿",
                  _provider.providerId, ringHit331,
                  (unsigned long)[_messages count],
                  (unsigned long)[merged count]]];
          _generating = gen;
          if (wasGenerating && !gen) /* 生成结束状态同步不被零提交吞;未读已由unread336判定 */
              [self status:@"已登录" kind:2];
          [self pullScraped333]; /* build333 同内容也是本轮接收完成 */
          [prevCid336 release]; /* build337 */
          [self notifyState]; return;
      }
      if (!_sigRing331) _sigRing331 = [[NSMutableArray alloc] init];
      if (![[_sigRing331 lastObject] isEqualToString:sig])
          [_sigRing331 addObject:sig];
      while ([_sigRing331 count] > 6) [_sigRing331 removeObjectAtIndex:0];
      [_lastSig release]; _lastSig = [sig retain];
      _lastMsgAt281 = [[NSDate date] timeIntervalSince1970]; /* build282 内容真变化才续看门狗 */ }
    [_buffered251 release]; _buffered251 = [merged copy]; /* build251 快照入容器逐条提交 */
    /* build233 本轮回复判定:生成中/刚生成完/发送已确认/还有待发,
       历史加载三者皆无不标live,气泡文字粒子只在本轮回复出现 */
    _liveText233 = gen || wasGenerating || sendSettled || [self pendingActiveCount347] > 0 || _liveLatch238; /* build347 */
    if (_aiIdx == 0 && _histGate335 && ![self pendingActiveCount347] && !_liveLatch238) /* build347 */
        _liveText233 = sendSettled; /* build336 Muse门内gen误报不把历史末条判live粒子/逐字 */
    /* build238 短回复整段到达时gen已关,锁存保证仍判live;稳定1.6s后解除。
       build335 首条粒子:旧条件只看merged条数>发送时裸行号,首发模型空
       基线0时user回显一到就开始倒计时,冷首条回复>1.6s才到时锁存已解、
       gen又已关=首条被当历史不粒子。改:本轮user之后真有带文助手条
       才开始解除倒计时,回复未到锁存不解(历史条在user之前不算)。 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(clearLive238) object:nil];
    { BOOL reply335 = NO; NSInteger lastUser335 = -1;
      for (NSInteger i335 = (NSInteger)[merged count] - 1; i335 >= 0; i335--)
          if ([[[merged objectAtIndex:(NSUInteger)i335] role]
                  isEqualToString:@"user"]) { lastUser335 = i335; break; }
      for (NSInteger i335 = lastUser335 + 1;
           i335 < (NSInteger)[merged count] && !reply335; i335++) {
          DAMessage *rm335 = [merged objectAtIndex:(NSUInteger)i335];
          reply335 = ![rm335.role isEqualToString:@"user"] &&
              ([rm335.content length] || [rm335.thinking length]);
      }
      if (_liveLatch238 && !gen && ![self pendingActiveCount347] && reply335) /* build347 */
          [self performSelector:@selector(clearLive238) withObject:nil afterDelay:1.6]; }
    _generating = gen;
    if (gen) [self armGenTick316]; /* build316 生成中走秒 */
    if (gen) { NSInteger gs337 = [self thinkSecs337];
        [self status:(gs337 > 0 ? [NSString stringWithFormat:@"思考中… %lds", (long)gs337]
                                : @"生成中…") kind:1]; } /* build337 */
    else if (wasGenerating || sendSettled) {
        /* 回复已刮到即发送成功:状态气泡同步已完成,不残留发送失败 */
        [self status:@"已登录" kind:2]; /* build240 状态不带AI名,防切换串台;未读已由unread336判定 */
        [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:1.0];
        /* build207 删+2.5s补刮:落死点窗 */
    }
    [self pumpCommit251]; /* build251 一个刮一个存一个释放 */
    [self pullScraped333]; /* build333 模型提交完下拉才回位 */
    [prevCid336 release]; /* build337 copy配平 */
    [self notifyState];
}

/* build248 用户令:气泡文字慢逐字显示;网页内容提前加载不影响恢复
   速度,你追我赶。实现:刮取全量照常进_messages作预加载缓冲(刮取
   节奏/签名/合并全不动,不等显示),显示层只对本轮live助手条截断
   逐字追赶;积压越大步长越大但每tick只进几字,不再一排几排跳出。
   历史/切对话/新发送不清追赶则全显。 */
- (NSString *)revealKey248:(DAMessage *)m {
    /* build311 接收整段蹦根因:旧键=messageId+正文前24字哈希,
       流式早期正文<24字时每涨一字键就变——active键对不上,
       displayModel248直接返回全文整段闪现,新键又入队重复释放;
       正文涨过24字键才稳定,所以短回复/首段最明显。键只认
       messageId(桥给a_<序号>,同对话内稳定;切/新对话
       clearReveal248清队列与done,不串)。 */
    return m.messageId ? m.messageId : @"";
}
- (void)scheduleReveal346:(double)delay346 {
    /* build346 reveal单链:多入口各排tick会并行逐字双刷同行 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(revealTick248) object:nil];
    [self performSelector:@selector(revealTick248) withObject:nil
               afterDelay:delay346];
}
- (void)clearReveal248 {
    _revealActive248 = NO; _revealShown248 = 0; _revealRow248 = -1;
    [_revealQueue250 removeAllObjects]; [_revealDone250 removeAllObjects]; /* build250 容器随清 */
    [_revealKey248 release]; _revealKey248 = nil;
    [_revealDisp248 release]; _revealDisp248 = nil; _revealDispShown248 = -1;
    _revealDispThinkLen337 = -1; _revealThinkLen337 = -1; /* build337 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(revealTick248) object:nil];
}
- (void)startReveal250:(NSString *)key {
    for (NSInteger i = 0; i < (NSInteger)[_messages count]; i++) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) continue;
        if (![[self revealKey248:m] isEqualToString:key]) continue;
        _revealActive248 = YES; _revealRow248 = i;
        [_revealKey248 release]; _revealKey248 = [key retain];
        _revealShown248 = [m.content length] < 4 ? (NSInteger)[m.content length] : 4; /* build311 首显4字不整段闪8字 */
        [_revealDisp248 release]; _revealDisp248 = nil; _revealDispShown248 = -1;
        daHostCrumb([[NSString stringWithFormat:@"build250 容器释放一条 buffered=%lu queue=%lu",
            (unsigned long)[m.content length], (unsigned long)[_revealQueue250 count]] UTF8String]);
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(revealTick248) object:nil];
        /* 粒子先播完再逐字,防reload复用清内嵌粒子 */
        [self scheduleReveal346:0.12]; /* build346 单链 */ /* build311 首字不等:旧等0.45s粒子播完才逐字,短回复等完已整段;粒子与逐字同行,120ms后匀速追 */
        return;
    }
    /* build251 队首已不在模型(切对话/去重):释放下一条不卡死 */
    if (!_revealActive248 && [_revealQueue250 count]) {
        NSString *nk = [[_revealQueue250 objectAtIndex:0] retain];
        [_revealQueue250 removeObjectAtIndex:0];
        [self startReveal250:nk]; [nk release];
    }
}
- (NSInteger)liveFromRow335 {
    /* build335 首条接收粒子根因:发送时_liveFromRow238=当时模型末行裸
       行号。首发时模型常为空/历史未对账(默认不加载历史,历史在后台
       拼接),首刮把历史前插到pending之前,本轮user与回复整体后移而
       基线停在0附近——历史助手条全被判live入reveal队列排在真首条
       前面,真首条以空文排队先配cell,释放时又被同条增长抑制粒子
       (见DAMessageCell),故只有第一条没粒子,后续基线已对齐正常。
       修:基线恒认本轮user锚位=模型最后一条user(pending未匹配时它
       本人、匹配后回显条、连发时最新一条),历史在其前永不live,
       回复在其后恒live;无user行才回退发送时行号。六家同VC同路。 */
    if (!_liveLatch238) return _liveFromRow238;
    for (NSInteger i335 = (NSInteger)[_messages count] - 1; i335 >= 0; i335--)
        if ([[[_messages objectAtIndex:(NSUInteger)i335] role]
                isEqualToString:@"user"]) {
            _liveFromRow238 = i335; /* 同步裸行号,门控/解除判定同口径 */
            return i335;
        }
    return _liveFromRow238;
}
- (CGFloat)visualDelta335 {
    /* build335 快捷栏实际高自适应(收发同口径):_bottomInset由宿主按
       实际几何推导(快捷栏单/多排含开关行dbQuickBarHeight、托盘、
       面板抬升、输入栏高、键盘/表情/+面板barY),最低位恒=
       boundsH-_bottomInset(快捷栏顶-4)。高度动画期spacer/offset/
       输入栏模型位已是终值,眼睛看到的是呈现位:整表transform动画
       呈现ty与模型ty之差=尚未走完的高度位移。发送克隆/粒子落点
       与箭头尖都加此差,才与真气泡最低位、快捷栏顶同拍升落;
       补偿弹簧走模型transform,呈现=模型差为0不双计。 */
    if (!_table) return 0;
    id pres335 = [[_table layer] presentationLayer];
    id pty335 = pres335 ? [pres335 valueForKeyPath:@"transform.translation.y"] : nil;
    id mty335 = [[_table layer] valueForKeyPath:@"transform.translation.y"];
    return (pty335 ? [pty335 doubleValue] : 0)
         - (mty335 ? [mty335 doubleValue] : 0);
}
- (CGFloat)lowestBottom335 {
    if (!_table || ![_table window]) return 0;
    CGPoint p335 = [_table convertPoint:
        CGPointMake(0, [_table bounds].size.height) /* build338 表框底 */
        toView:[_table window]];
    return p335.y + [self visualDelta335]; /* 视觉最低位随高度动画同拍 */
}
- (void)updateReveal248 {
    /* build250 用户令:收消息全存容器逐个释放。本轮live助手条全部
       按序入容器(刮取全量照常预加载),只释放队首一条逐字+粒子,
       其余在容器里等,前一条追完才释放下一条,不整批蹦出。 */
    if (!_revealQueue250) _revealQueue250 = [[NSMutableArray alloc] init];
    if (!_revealDone250) _revealDone250 = [[NSMutableSet alloc] init];
    NSInteger liveFrom335 = [self liveFromRow335]; /* build335 基线跟锚 */
    for (NSInteger i = 0; i < (NSInteger)[_messages count]; i++) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        if ([m.role isEqualToString:@"user"]) continue;
        BOOL live = _liveLatch238 ? (i > liveFrom335)
                    : (_liveText233 && i == (NSInteger)[_messages count] - 1);
        if (!live || (![m.content length] && ![m.thinking length])) continue; /* build337 thinking-only入队边想边显 */
        NSString *key = [self revealKey248:m];
        if ([_revealDone250 containsObject:key]) continue;
        if (_revealActive248 && [_revealKey248 isEqualToString:key]) { _revealRow248 = i; continue; }
        if (![_revealQueue250 containsObject:key]) [_revealQueue250 addObject:key];
    }
    if (!_revealActive248 && [_revealQueue250 count]) {
        NSString *key = [[_revealQueue250 objectAtIndex:0] retain];
        [_revealQueue250 removeObjectAtIndex:0];
        [self startReveal250:key];
        [key release];
    }
}
- (DAMessage *)displayModel248:(DAMessage *)m row:(NSInteger)row {
    /* build250 容器里未释放的条:正文先藏(空),轮到它才粒子+逐字 */
    if (![m.role isEqualToString:@"user"] && _revealQueue250 &&
        [_revealQueue250 containsObject:[self revealKey248:m]]) {
        DAMessage *d = [[[DAMessage alloc] init] autorelease];
        d.role = m.role; d.messageId = m.messageId; d.content = @"";
        d.thinking = m.thinking; /* build337 排队条thinking先显,正文轮到再释放 */
        d.thinkSecs337 = m.thinkSecs337;
        d.providerId = m.providerId; d.conversationId = m.conversationId; /* build331 mono键 */
        d.fullLen322 = (NSInteger)[m.content length]; m.fullLen322 = d.fullLen322;
        d.liked = m.liked; d.disliked = m.disliked; d.baseline = m.baseline;
        return d;
    }
    if (!_revealActive248 || row != _revealRow248 || [m.role isEqualToString:@"user"] ||
        ![[self revealKey248:m] isEqualToString:_revealKey248] ||
        _revealShown248 >= (NSInteger)[m.content length])
        return m;
    /* build337 disp缓存键含thinking长+哈希:思考增长不命中旧disp */
    if (_revealDisp248 && _revealDispShown248 == _revealShown248 &&
        _revealDispThinkLen337 == (NSInteger)[m.thinking length] &&
        _revealDispThinkHash337 == [m.thinking hash]) return _revealDisp248;
    DAMessage *d = [[DAMessage alloc] init];
    d.role = m.role; d.messageId = m.messageId; d.thinking = m.thinking;
    d.providerId = m.providerId; d.conversationId = m.conversationId; /* build331 mono键 */
    NSInteger shown251 = _revealShown248;
    if (shown251 > (NSInteger)[m.content length]) shown251 = (NSInteger)[m.content length];
    if (shown251 < 0) shown251 = 0;
    /* build350 代码完整显示运行:逐字截断落在围栏内只显「# 简」,
       代码段整段放行到闭合围栏后,显示/复制/运行都拿全代码;
       围栏外正文仍逐字。未闭合(流式中)放行到全文末。 */
    { NSString *full350 = m.content ?: @"";
      NSUInteger pos350 = 0;
      while (pos350 < [full350 length]) {
          NSRange open350 = [full350 rangeOfString:@"```" options:0
              range:NSMakeRange(pos350, [full350 length] - pos350)];
          if (open350.location == NSNotFound) break;
          NSUInteger body350 = open350.location + 3;
          NSRange close350 = body350 < [full350 length]
              ? [full350 rangeOfString:@"```" options:0
                    range:NSMakeRange(body350, [full350 length] - body350)]
              : NSMakeRange(NSNotFound, 0);
          NSUInteger end350 = close350.location == NSNotFound
              ? [full350 length] : close350.location + 3;
          if ((NSInteger)open350.location < shown251 &&
              shown251 < (NSInteger)end350) { shown251 = (NSInteger)end350; break; }
          if (close350.location == NSNotFound) break;
          pos350 = end350;
      } }
    d.content = [m.content substringToIndex:(NSUInteger)shown251];
    d.fullLen322 = (NSInteger)[m.content length]; m.fullLen322 = d.fullLen322; /* build325 fullLen挂真模型+显示模型,行高/布局/clip同入口 */
    d.liked = m.liked; d.disliked = m.disliked; d.baseline = m.baseline;
    /* 附件/来源追赶完才显,免文字没到图先跳高 */
    d.thinkSecs337 = m.thinkSecs337;
    [_revealDisp248 release]; _revealDisp248 = d; _revealDispShown248 = _revealShown248;
    _revealDispThinkLen337 = (NSInteger)[m.thinking length];
    _revealDispThinkHash337 = [m.thinking hash]; /* build337 */
    return d;
}
- (void)revealReloadRow248 {
    if (_revealRow248 < _windowStart || _revealRow248 >= (NSInteger)[_messages count]) return;
    /* build275 闪退日志实锤(17:33 NSInternalInconsistencyException
       before=5 after=6 1inserted/1deleted,revealTick248->此处):
       pumpCommit251先把新条进模型,scheduleUI251延0.10s才doReload
       同步表格;逐字tick18ms在此窗内reloadRows,UIKit按数据源新行数
       校验必崩。模型/表格行数不一致时不reload,等UI同步后再逐字。 */
    NSInteger modelRows275 = (NSInteger)[_messages count] - _windowStart;
    if (modelRows275 < 0) modelRows275 = 0;
    if (modelRows275 != (NSInteger)[_table numberOfRowsInSection:0]) {
        [self log331:@"revealunsync" sig:[NSString stringWithFormat:@"%ld/%ld",
            (long)modelRows275, (long)(NSInteger)[_table numberOfRowsInSection:0]]
            line:[NSString stringWithFormat:@"build275 逐字reload行数未同步 model=%ld table=%ld 等UI同步",
            (long)modelRows275, (long)(NSInteger)[_table numberOfRowsInSection:0]]]; /* build331 节流 */
        [self scheduleUI251];
        return;
    }
    if (_revealRow248 - _windowStart >= [_table numberOfRowsInSection:0]) return; /* build251 表未跟上模型不越界reload闪退 */
    /* build310 逐字长高同理:新行高被spacer瞬缩吸收=既有气泡
       每涨一行瞬跳一行;先记旧视觉位,定格后transform补偿滑升 */
    CGFloat oldSpacer310 = _spacerH > 0 ? _spacerH : 0;
    CGFloat oldOff310 = [_table contentOffset].y;
    CGFloat curTy310 = [self curTableTy310];
    BOOL stick334 = [self stickBottom334]; /* build334 附件落位长高前求值 */
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    [_table reloadRowsAtIndexPaths:
        [NSArray arrayWithObject:[NSIndexPath indexPathForRow:_revealRow248 - _windowStart inSection:0]]
        withRowAnimation:5 /* None */];
    [self updateBottomAnchor];
    if (stick334) { _nearBottom = YES; [_table layoutIfNeeded]; [self pinBottomForce312];
        [self compensateShift310FromSpacer:oldSpacer310 offset:oldOff310
                                     curTy:curTy310 duration:0.07]; /* build312 逐字短补偿easeOut不滞后整行 */ }
    [CATransaction commit];
}
- (void)revealTick248 {
    if (!_revealActive248) return;
    if (_webShown) { /* build337 网页展开期停reveal只记脏,收起补刷防完成时刻主线程饱和闪退 */
        _webDirty337 = YES;
        [self scheduleReveal346:0.30]; /* build346 单链 */
        return;
    }
    if (![[self view] window] || [_table isDragging] || [_table isDecelerating]) {
        /* 切走/用户翻历史不抢手不跳字,回来继续追;刮取缓冲照常提前加载 */
        [self scheduleReveal346:0.30]; /* build346 单链 */
        return;
    }
    DAMessage *m = nil;
    for (NSInteger i = 0; i < (NSInteger)[_messages count]; i++) {
        DAMessage *c = [_messages objectAtIndex:(NSUInteger)i];
        if (![c.role isEqualToString:@"user"] && [[self revealKey248:c] isEqualToString:_revealKey248]) { m = c; _revealRow248 = i; break; }
    }
    if (!m) { _revealActive248 = NO; [self updateReveal248]; return; }
    NSInteger target = (NSInteger)[m.content length]; /* 预加载缓冲全长 */
    NSInteger backlog = target - _revealShown248;
    if (backlog <= 0) {
        if (_generating || [self pendingActiveCount347]) { /* build347 追平但还在生成,等缓冲再涨 */
            /* build337 thinking-only/思考增长:行高跟随刷末行 */
            if ((NSInteger)[m.thinking length] != _revealThinkLen337) {
                _revealThinkLen337 = (NSInteger)[m.thinking length];
                [self revealReloadRow248];
            }
            [self scheduleReveal346:0.05]; /* build346 单链 */
            return;
        }
        _revealActive248 = NO;
        daHostCrumb([[NSString stringWithFormat:@"build311 接收逐字追赶完成 len=%ld", (long)target] UTF8String]);
        if (_revealKey248 && _revealDone250) [_revealDone250 addObject:_revealKey248];
        [self revealReloadRow248]; /* 全显+附件/来源落位 */
        [_revealKey248 release]; _revealKey248 = nil;
        [_revealDisp248 release]; _revealDisp248 = nil; _revealDispShown248 = -1;
        [self updateReveal248]; /* build250 容器逐个释放下一条 */
        [self scheduleReload];
        return;
    }
    /* build325 reveal步长由高度预算反推(DeepSeek新算法):
       每帧高度预算v_max=W/120,tick占帧数=tickDur*帧率;
       每字高度增量=行高/每行字数,行高=字号*行高比,
       每行字数=气泡内宽/字宽(CJK约1em=字号)。
       步长=高度预算/每字增量,与刮取速率解耦(刮取只写
       targetLen/fullLen)。无backlog/10与字数封顶魔数。 */
    CGFloat W325r = [[self view] bounds].size.width;
    CGFloat vMax325r = W325r / 120.0;
    double tick325 = 2.0 / 120.0; /* tick=2帧 */
    CGFloat font325 = 15.5; /* 正文字号(设计量) */
    CGFloat lineH325 = font325 * 1.45; /* 行高比(排版量) */
    CGFloat inner325 = W325r * 0.88 - 28; /* 上限宽-卡内边距 */
    CGFloat charsPerLine325 = inner325 / font325;
    if (charsPerLine325 < 1) charsPerLine325 = 1;
    CGFloat dhPerChar325 = lineH325 / charsPerLine325;
    NSInteger step = (NSInteger)(vMax325r * tick325 * 120.0 / dhPerChar325);
    if (step < 1) step = 1;
    if (step > backlog) step = backlog;
    NSInteger shown = _revealShown248;
    for (NSInteger k = 0; k < step && shown < target; k++) {
        NSRange gr = [m.content rangeOfComposedCharacterSequenceAtIndex:(NSUInteger)shown];
        shown = (NSInteger)(gr.location + gr.length); /* 字素推进,不劈emoji/组合字 */
        if (shown <= _revealShown248) shown = _revealShown248 + 1;
    }
    if (shown > target) shown = target;
    _revealShown248 = shown;
    [self revealReloadRow248];
    [self scheduleReveal346:tick325]; /* build325 tick=2帧 build346单链 */
}
- (void)clearLive238 { _liveLatch238 = NO; daHostCrumb("build238 live锁存解除"); }
- (void)fullReload {
    [_table reloadData];
    _lastRowCount = (NSInteger)[_messages count]; _lastWindow276 = _windowStart; /* build276 */
}
- (void)pinBottomDeferred { /* build261 动画到期补钉,用户正拖动不抢 */
    if (_pullLoading333 || _pullEnding333) { /* build334 下拉期顺延不丢补钉 */
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(pinBottomDeferred) object:nil];
        [self performSelector:@selector(pinBottomDeferred) withObject:nil afterDelay:0.05];
        return;
    }
    if (_table && ([_table isDragging] || [_table isDecelerating])) return;
    /* build312 补偿动画未衰完不瞬钉:补钉改offset而ty还在,
       视觉位=新定格+残余ty,下一帧ty衰减再跳=偶发抖。
       ty近零才定格,否则顺延50ms再查(代次无关,终态自洽) */
    CGFloat ty312 = [self curTableTy310];
    if (ty312 > 1 || ty312 < -1) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(pinBottomDeferred) object:nil];
        [self performSelector:@selector(pinBottomDeferred) withObject:nil afterDelay:0.05];
        return;
    }
    /* build313 补钉无补偿瞬钉=第二条抖一下另一路:补钉时contentSize/
       bottomInset已变,pin改offset/spacer而无transform补偿,既有
       气泡当帧跳一截。补钉同走定格+补偿,视觉位连续。 */
    { CGFloat oldSpacer313 = _spacerH > 0 ? _spacerH : 0;
      CGFloat oldOff313 = [_table contentOffset].y;
      [self pinBottom:NO];
      if ([_messages count] > 1)
          [self compensateShift324FromSpacer:oldSpacer313 offset:oldOff313
                                       curTy:ty312 duration:0.22 allowLarge:YES]; } } /* build324 补钉inset跟随 */
- (void)entranceDone { _entranceBusy = NO; }
- (void)entranceDoneGen312:(NSNumber *)gen312 { /* build312 旧飞行到期回调不误清新一轮 */
    if ([gen312 unsignedIntegerValue] == _flightGen312) _entranceBusy = NO;
}
- (void)playLastEntrance { /* 旧原生气泡动画已删,DawnUI 气泡 */ }

- (void)playSendFlight235:(DAMessageCell *)cell text:(NSString *)text { (void)cell;(void)text; /* 旧发送飞行已删 */ }

- (void)scheduleReload {
    /* build232 回复慢:旧版每轮刮取都cancel+重排120ms,JS流式80ms
       一轮时doReload被无限顺延,气泡迟迟不渲。改节流:已排队不重置,
       30ms到点渲最新_messages;入场动画期间仍顺延0.36不抢帧。 */
    if (_reloadPending && _reloadQueued346) return; /* build346 单路 */
    _reloadPending = YES;
    [self scheduleReload346:_entranceBusy ? 0.35 : 0.016]; /* build245/346 */
}
- (void)flushCloseWindow { /* build206 关窗到期回放缓存消息,历史真加载 */
    if (daHostDrawerOpen338()) { /* build338 左卡还开着不回放全量,等关卡 */
        [self performSelector:@selector(flushCloseWindow)
                   withObject:nil afterDelay:0.5];
        return;
    }
    if (daHostDrawerCloseWindow()) { /* 又关了一次,顺延到新窗到期 */
        [self performSelector:@selector(flushCloseWindow) withObject:nil
                   afterDelay:daHostDrawerCloseWindowRemaining() + 0.15];
        return;
    }
    NSArray *msgs = _closeWinMsgs; _closeWinMsgs = nil;
    NSString *cid = _closeWinCid; _closeWinCid = nil;
    if (msgs) {
        daHostCrumb([[NSString stringWithFormat:@"关窗缓存回放 build206 n=%lu", (unsigned long)[msgs count]] UTF8String]);
        [self bridge:_bridge didUpdateMessages:msgs conversationId:cid generating:_closeWinGen];
        if ([msgs count]) [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshSoon) object:nil]; /* build208 回放已加载取消6.6s补刮第二轮reload,时序对齐加载后2秒崩 */
        [msgs release]; [cid release];
    }
    /* build207 删回放后立即补刮:与6.6s补刮双路落死点窗,只留6.6s一路 */
}
- (void)hostCancelDeferred { /* build205 关抽屉取消延迟任务,旧回调不落死点窗
                                 build206 flushCloseWindow 不在此列,缓存回放不误杀 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshSoon) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hostRefreshLeft) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(doReload) object:nil];
    _reloadPending = NO; _uiPending251 = NO; _reloadQueued346 = NO; /* build232/346 取消排队同步清标记 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(pinBottomDeferred) object:nil];
}
- (BOOL)stickBottom334 { /* build334 长高前实测贴底:与setHost同口径,pending/live/实测都认 */
    if (_nearBottom || [self pendingActiveCount347] > 0 || _liveLatch238) return YES; /* build347 */
    if (!_table) return NO;
    CGFloat lastBottom = [_table contentSize].height - [_table contentOffset].y;
    CGFloat visBottom = [_table bounds].size.height; /* build338 */
    return lastBottom <= visBottom + 40 && lastBottom > visBottom - 240;
}
- (void)doReload {
    _reloadPending = NO; _uiPending251 = NO; _reloadQueued346 = NO; /* build232/251/346 */
    if (_webShown) { /* build337 网页展开期停doReload只记脏,收起补刷 */
        _webDirty337 = YES;
        return;
    }
    /* build331 doReload入口日志删(完成条同签名节流已覆盖) */
    /* build179 增量刷新:同条数只重渲末两行(生成中流式),新增只插入
       新行+重渲上一行,切对话/清屏才整表;全程关隐式动画,布局/贴底
       在同一CATransaction内完成,新气泡入场只transform+alpha。 */
    /* build189 用户正拖/惯性滚动时不整表重载抢手,停稳再渲 */
    if ([_table isDragging] || [_table isDecelerating]) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(doReload) object:nil];
        _reloadPending = YES; _reloadQueued346 = YES; /* build232/346 拖动顺延仍算排队中 */
        [self performSelector:@selector(doReload) withObject:nil afterDelay:0.30];
        return;
    }
    NSInteger count = (NSInteger)[_messages count];
    NSInteger prev = _lastRowCount;
    if (_themeReload297) {
        _themeReload297 = NO;
        if (count == prev && count > 0 &&
            [_table numberOfRowsInSection:0] == count - _windowStart) {
            NSArray *vis297 = [_table indexPathsForVisibleRows];
            if ([vis297 count]) {
                [CATransaction begin]; [CATransaction setDisableActions:YES];
                [_table reloadRowsAtIndexPaths:vis297 withRowAnimation:5];
                [CATransaction commit];
            }
            daHostCrumb("build297 主题可见行重配完成");
            return;
        }
        /* 条数已变落回正常增量/整表路径 */
    }
    /* build251 闪退硬化:表单实际行数与prev-window不一致(逐条提交/
       缓存/切对话竞态)时增量insert/reload必抛异常,整表兜底。
       build275 收紧:表格已等于新count-window(被别路reloadData同步)
       时旧守卫放行增量insert同样崩,只要与prev-window不一致就整表。 */
    /* build276 DeepSeek架构优化:表格更新单事务不变量。增量更新只在
       (旧模型count,旧window,表格实际行数)三者严格一致且插入数=
       count-prev=目标行数-表格行数时成立;任一不一致整表reloadData,
       不让UIKit在reloadRows/insertRows里按新数据源校验抛异常。 */
    { NSInteger tableRows276 = [_table numberOfRowsInSection:0];
      NSInteger prevRows276 = prev >= 0 && _lastWindow276 >= 0 ? prev - _lastWindow276 : -1;
      NSInteger targetRows276 = count - _windowStart; if (targetRows276 < 0) targetRows276 = 0;
      if (prev >= 0 && (tableRows276 != prevRows276 || _lastWindow276 != _windowStart ||
          (count > prev && count - prev <= 3 && targetRows276 - tableRows276 != count - prev) ||
          (count == prev && targetRows276 != tableRows276)))
          _forceFullReload = YES; }
    BOOL willFull = _forceFullReload || prev < 0 || count < prev || count - prev > 3;
    /* build316 长列表上下抖:记录多时windowStart不动,表行数随
       发送无限涨(50/200条全在表内),contentSize/offset定格与
       后续整表窗重置(windowStart跳count-15无补偿)交替跳位。
       窗超24行发送时滑窗回末15行整表定格+补偿,行数恒定,
       视觉位只走补偿曲线单调。 */
    if (!willFull && prev > 0 && count > prev && _windowStart > 0 &&
        !_histGate335 && /* build335 门内当前轮次超24行也不滑窗显历史 */
        count - _windowStart > 24) {
        _forceFullReload = YES; willFull = YES;
        daHostCrumb([[NSString stringWithFormat:
            @"build316 长列表滑窗 count=%ld win=%ld->%ld",
            (long)count, (long)_windowStart, (long)(count - 15)] UTF8String]);
    }
    /* build310 记旧视觉位:插入/长高定格后transform补偿,既有
       气泡慢慢升让位不瞬跳(第一次发prev=0无既有气泡不补偿,
       保持原流畅口径) */
    CGFloat oldSpacer310 = _spacerH > 0 ? _spacerH : 0;
    CGFloat oldOff310 = _table ? [_table contentOffset].y : 0;
    CGFloat curTy310 = [self curTableTy310];
    if (_histGate335) {
        /* build335 门内整表/增量窗恒钉当前轮次锚位:进页全量提交
           (prev=0缓存/刮取)不落尾15,前插更早历史锚位后移保可见集,
           尾部新回复锚位不动照常显;下拉解门后才走332/333窗逻辑 */
        [self reconcileHistGate335];
    } else if (willFull && prev > 0 && count >= prev &&
        (_histLazy332 || _pullLoading333 || (!_nearBottom && !_historyLoading))) {
        /* build332 下拉补历史提交:窗随新增条数平移,阅读锚点不动零抽搐
           build333 扩:同条数全量/正读历史时窗不回退尾15(旧版count==prev
           落else重置,下拉扩出的批被收回=回退);切对话prev=0/历史加载
           /贴底发送仍走尾15原口径 */
        _windowStart += (count - prev);
        if (_windowStart > count) _windowStart = count;
    } else if (willFull && daHostDrawerOpen338()) {
        /* build338 左卡打开期整表不重置窗,不自动加载全量/尾批 */
        if (_windowStart > count) _windowStart = count;
    } else if (willFull) _windowStart = count > 15 ? count - 15 : 0; /* 只渲末15条 */
    if (_windowStart > count) _windowStart = count;
    /* build349 reconcile改窗后终检:增量数与数据源增量不符整表,防UIKit一致性崩 */
    if (!_forceFullReload && prev >= 0 && count >= prev && count - prev <= 3) {
        NSInteger tr349 = [_table numberOfRowsInSection:0];
        NSInteger tg349 = count - _windowStart; if (tg349 < 0) tg349 = 0;
        if (tg349 - tr349 != count - prev) _forceFullReload = YES;
    }
    BOOL grew = !_forceFullReload && prev >= 0 && count > prev && count - prev <= 3;
    BOOL stick334 = [self stickBottom334]; /* build334 长高前求值 */
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (_forceFullReload || prev < 0 || count < prev || count - prev > 3) {
        [_table reloadData];
    } else if (count == prev) {
        /* build322 流式行隔离:同条数只刷末行(流式增长行),不刷
           倒数第二行、不重测历史行高,每tick处理行数=1,上下文
           50/200条成本恒定。搜索折叠/附件落位也只动末行。 */
        if (count > 0 && count - 1 >= _windowStart)
            [_table reloadRowsAtIndexPaths:
                [NSArray arrayWithObject:[NSIndexPath indexPathForRow:count - 1 - _windowStart inSection:0]]
                withRowAnimation:5 /* None */];
    } else {
        NSMutableArray *ips = [NSMutableArray array];
        for (NSInteger r = prev; r < count; r++)
            if (r >= _windowStart) [ips addObject:[NSIndexPath indexPathForRow:r - _windowStart inSection:0]];
        [_table insertRowsAtIndexPaths:ips withRowAnimation:5 /* None */];
        /* build322 插入只插新行不重刷上一行,历史行零处理 */
    }
    BOOL wasFull = _forceFullReload || prev < 0 || count < prev || count - prev > 3;
    _forceFullReload = NO;
    _lastRowCount = count; _lastWindow276 = _windowStart; /* build276 事务提交基线 */
    [self updateBottomAnchor];
    /* build189 去同帧layout+pin:整表reload后下一轮再贴底,不叠三重活 */
    if (wasFull && !_pullLoading333 && !_pullEnding333) { _nearBottom = YES;
        /* build316 整表/滑窗定格同走补偿:旧版wasFull只延后补钉
           无transform,长列表窗重置当帧跳位再补钉跳回=上下抖。
           发送/增长型整表(prev>0且count>=prev非历史加载)立即
           pin定格+补偿滑过去;历史加载保持原入场口径。
           build333 下拉保持/回位期整表不贴底不补钉,阅读锚点不动 */
        if (prev > 0 && count >= prev && !_historyLoading) {
            [_table layoutIfNeeded]; [self pinBottomForce312];
            [self compensateShift310FromSpacer:oldSpacer310 offset:oldOff310
                                         curTy:curTy310 duration:0.34];
        }
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(pinBottomDeferred) object:nil];
        [self performSelector:@selector(pinBottomDeferred) withObject:nil afterDelay:0.03]; }
    else if (stick334) { _nearBottom = YES; [_table layoutIfNeeded]; [self pinBottomForce312]; /* build334 stick统一口径;build310 pin瞬钉定格,位移全走transform补偿;旧pinBottom:grew的animated offset与0.06补钉打架=抽搐;build312 force防补偿守卫吞定格 */
        if (prev > 0)
            [self compensateShift310FromSpacer:oldSpacer310 offset:oldOff310
                                         curTy:curTy310
                                      duration:(_sendAnim233 ? 0.34 : 0.22)];
        /* build172 发送/新回复自动上抬:contentSize 落定后再贴一次底,
           末条完整露在快捷栏/输入框上方不钻 dock 底下;
           build310 补钉被_kbAnimUntil245守卫延到补偿动画到期,不截断 */
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(pinBottomDeferred) object:nil];
        [self performSelector:@selector(pinBottomDeferred) withObject:nil afterDelay:0.06]; }
    [CATransaction commit];
    [_table layoutIfNeeded]; /* build208 reloadData延迟建cell,完成面包屑前强制layout,崩在cell渲染还是其后可定案 */
    [self updateLoadingLabel];
    [self log331:@"doreload" sig:[NSString stringWithFormat:@"%ld/%ld/%ld/%d",
        (long)count, (long)prev, (long)_windowStart, wasFull]
        line:[NSString stringWithFormat:@"doReload完成 build276 DeepSeek优化表格单事务 count=%ld prev=%ld win=%ld full=%d",
        (long)count, (long)prev, (long)_windowStart, wasFull]]; /* build331 同计数只记变化 */
    if (_sendAnim233 && count > 0) { /* build235 发送从输入框飞出:整表刷新(prev<0/跳变)也走,不再因grew门丢动画 */
        _sendAnim233 = NO;
        DAMessage *lastM = [_messages lastObject];
        if (count - 1 - _windowStart < 0 ||
            count - 1 - _windowStart >= [_table numberOfRowsInSection:0]) { /* build251 越界不取cell */ }
        else {
        NSIndexPath *sip = [NSIndexPath indexPathForRow:count - 1 - _windowStart inSection:0];
        DAMessageCell *scell = (DAMessageCell *)[_table cellForRowAtIndexPath:sip];
        if (scell && [lastM.role isEqualToString:@"user"])
            [self playSendFlight235:scell text:lastM.content];
        else if (grew) [self playLastEntrance];
        }
    }
    else if (grew) { /* build238 live回复不走入场alpha,粒子不被盖 */
        DAMessage *lm238 = [_messages lastObject];
        if (!(_liveLatch238 && lm238 && ![lm238.role isEqualToString:@"user"]))
            [self playLastEntrance];
    }
    else if (wasFull && count > 0) { /* build214 加载记录气泡入场:可见cell错峰淡入上浮 */
        NSArray *vis = [_table visibleCells];
        if ([vis count]) { _entranceBusy = YES;
            [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(entranceDone) object:nil];
            [self performSelector:@selector(entranceDone) withObject:nil afterDelay:0.34 + [vis count] * 0.04];
            for (NSUInteger i = 0; i < [vis count]; i++)
                if ([[vis objectAtIndex:i] respondsToSelector:@selector(playEntranceWithDelay:)])
                    [[vis objectAtIndex:i] playEntranceWithDelay:i * 0.04];
        }
    }
}
- (void)bridgeNeedsLogin:(DAWebBridge *)b {
    /* build289 登录误报拦截:近120s有消息/历史/发送实证时,桥的
       needLogin(残留登录字样/输入框迟认)不许覆盖已确认已登录;
       真掉登录后无新证据,120s后下一轮needLogin照常生效 */
    if (_loggedInKnown && _loggedIn && _loginEvidenceAt289 > 0 &&
        [[NSDate date] timeIntervalSince1970] - _loginEvidenceAt289 < 120) {
        DABootLog([NSString stringWithFormat:
            @"build289 登录态误报拦截 %@ needLogin忽略 evidenceAge=%.0fs",
            _provider.providerId,
            [[NSDate date] timeIntervalSince1970] - _loginEvidenceAt289]);
        return;
    }
    _loggedInKnown = YES; _loggedIn = NO;
    [self noteBlock422:@"登录已失效"]; /* build422 */
    [self notifyState];
    /* 匿名口径分开:Kimi/Gemini/ChatGPT/千问未登录可游客聊天,
       不报红色失效;Muse/豆包/DeepSeek 须登录才红字提示。 */
    if (_aiIdx >= 3 && ![self isMuseProvider474]) /* 茶话会第二账号下标7仍须登录 */
        [self status:@"未登录，可游客聊天" kind:0];
    else
        [self status:@"未登录，点网页版登录" kind:3];
}
- (void)bridgeLoggedIn:(DAWebBridge *)b {
    _loggedInKnown = YES; _loggedIn = YES;
    _loginEvidenceAt289 = [[NSDate date] timeIntervalSince1970]; /* build431 证据时刻刷新,过期判定有据 */
    if ([_bridge loginVisible] && _loginAutoShown) {
        _loginAutoShown = NO;
        daHostWebLayer((int)_aiIdx, 0, 1);
    }
    if (!_generating)
        [self status:@"已登录" kind:2]; /* build240 状态不带AI名,防切换串台 */
    [self notifyState];
}
- (void)bridge:(DAWebBridge *)b loginBlocked:(NSString *)hint {
    /* build431 与 needLogin 同口径:近120s有实证时拦截误报
       不覆盖已确认已登录;证据过期后照常生效。 */
    if (_loggedInKnown && _loggedIn && _loginEvidenceAt289 > 0 &&
        [[NSDate date] timeIntervalSince1970] - _loginEvidenceAt289 < 120) {
        DABootLog([NSString stringWithFormat:
            @"build431 登录态误报拦截 %@ loginBlocked忽略 evidenceAge=%.0fs",
            _provider.providerId,
            [[NSDate date] timeIntervalSince1970] - _loginEvidenceAt289]);
        return;
    }
    _loggedInKnown = YES; _loggedIn = NO;
    [self noteBlock422:hint]; /* build422 验证码/登录拦截分类 */
    /* 不自动展开网页层,状态提示点网页版登录 */
    [self status:hint kind:3];
    [self notifyState];
}
- (BOOL)toggleSupported460:(NSString *)name {
    NSString *pid = _provider.providerId ?: @"";
    if ([pid isEqualToString:@"muse"]) return NO;
    if ([pid isEqualToString:@"kimi"])
        return [name isEqualToString:@"thinking"] ||
               [name isEqualToString:@"work"];
    if ([pid isEqualToString:@"gemini"])
        return [name isEqualToString:@"work"];
    return [name isEqualToString:@"thinking"] ||
           [name isEqualToString:@"webSearch"] ||
           [name isEqualToString:@"work"];
}
- (NSString *)toggleLabel460:(NSString *)name {
    NSString *pid = _provider.providerId ?: @"";
    if ([name isEqualToString:@"thinking"])
        return [pid isEqualToString:@"kimi"] ? @"进阶模式" : @"深度思考";
    if ([name isEqualToString:@"webSearch"])
        return [pid isEqualToString:@"deepseek"] ? @"智能搜索" : @"联网搜索";
    if ([name isEqualToString:@"work"]) {
        if ([pid isEqualToString:@"doubao"]) return @"工作模式";
        if ([pid isEqualToString:@"deepseek"]) return @"专家模式";
        if ([pid isEqualToString:@"kimi"]) return @"深度研究";
        if ([pid isEqualToString:@"gemini"]) return @"Deep Research";
        if ([pid isEqualToString:@"chatgpt"]) return @"Agent 模式";
        if ([pid isEqualToString:@"qianwen"]) return @"任务模式";
        return @"工作模式";
    }
    return name ?: @"开关";
}
- (void)beginToggleCalibration460:(NSString *)why {
    if (!_toggleDesired460)
        _toggleDesired460 = [[NSMutableDictionary alloc] init];
    [_toggleDesired460 setObject:[NSNumber numberWithBool:_thinkingOn]
                          forKey:@"thinking"];
    [_toggleDesired460 setObject:[NSNumber numberWithBool:_webOn]
                          forKey:@"webSearch"];
    [_toggleDesired460 setObject:[NSNumber numberWithBool:_workOn]
                          forKey:@"work"];
    _toggleCalibUntil460 = [[NSDate date] timeIntervalSince1970] + 10.0;
    DABootLog([NSString stringWithFormat:
        @"toggle校准记期望 %@ why=%@ think=%d web=%d work=%d",
        _provider.providerId, why ?: @"", _thinkingOn, _webOn, _workOn]);
}
- (void)bridge:(DAWebBridge *)b didChangeToggle:(NSString *)name on:(BOOL)on found:(BOOL)found {
    if (![name isEqualToString:@"thinking"] &&
        ![name isEqualToString:@"webSearch"] &&
        ![name isEqualToString:@"work"]) return;
    NSString *label = [self toggleLabel460:name];
    BOOL calib460 = [[NSDate date] timeIntervalSince1970] <
                    _toggleCalibUntil460 && _toggleDesired460;
    BOOL desired460 = calib460
        ? [[_toggleDesired460 objectForKey:name] boolValue] : on;
    if (![self toggleSupported460:name]) {
        if ([name isEqualToString:@"thinking"]) _thinkingOn = NO;
        if ([name isEqualToString:@"webSearch"]) _webOn = NO;
        if ([name isEqualToString:@"work"]) _workOn = NO;
        [self persistToggle443:name on:NO];
        [self status:[NSString stringWithFormat:@"%@没有%@开关",
            _provider.name, label] kind:0];
        daHostToggleResult((int)_aiIdx, [name UTF8String], 0, 0);
        daHostToggleSync((int)_aiIdx);
        return;
    }
    if (calib460 && found && on != desired460) {
        /* afterLoad/新对话药丸被网页重置:按落盘期望重放一次,
           20s 内同开关只重放一次防循环;本地期望态不被覆盖。 */
        if (!_toggleReplayAt460)
            _toggleReplayAt460 = [[NSMutableDictionary alloc] init];
        double lastReplay = [[_toggleReplayAt460 objectForKey:name]
            doubleValue];
        double now460 = [[NSDate date] timeIntervalSince1970];
        if (now460 - lastReplay > 20.0) {
            [_toggleReplayAt460 setObject:
                [NSNumber numberWithDouble:now460] forKey:name];
            DABootLog([NSString stringWithFormat:
                @"toggle校准重放 %@ %@ 网页=%d 期望=%d",
                _provider.providerId, label, on, desired460]);
            daHostToggleResult((int)_aiIdx, [name UTF8String],
                               on ? 1 : 0, 1);
            [self performSelector:@selector(replayToggle460:)
                       withObject:[NSDictionary dictionaryWithObjectsAndKeys:
                           name, @"name",
                           [NSNumber numberWithBool:desired460], @"on", nil]
                       afterDelay:0.35];
            daHostToggleSync((int)_aiIdx);
            return;
        }
    }
    if (calib460 && !found) {
        /* 校准期没找到开关(药丸缺席/在菜单里):期望开时重放
           一次 setToggle 让桥开菜单找,20s 防循环;期望关保持 */
        DABootLog([NSString stringWithFormat:
            @"toggle校准没找到 %@ %@ 保持期望=%d",
            _provider.providerId, label, desired460]);
        daHostToggleResult((int)_aiIdx, [name UTF8String],
                           desired460 ? 1 : 0, 0);
        if (desired460) {
            if (!_toggleReplayAt460)
                _toggleReplayAt460 = [[NSMutableDictionary alloc] init];
            double lastReplay = [[_toggleReplayAt460 objectForKey:name]
                doubleValue];
            double now460 = [[NSDate date] timeIntervalSince1970];
            if (now460 - lastReplay > 20.0) {
                [_toggleReplayAt460 setObject:
                    [NSNumber numberWithDouble:now460] forKey:name];
                [self performSelector:@selector(replayToggle460:)
                    withObject:[NSDictionary dictionaryWithObjectsAndKeys:
                        name, @"name",
                        [NSNumber numberWithBool:YES], @"on", nil]
                    afterDelay:0.35];
            }
        }
        daHostToggleSync((int)_aiIdx);
        return;
    }
    if ([name isEqualToString:@"thinking"]) _thinkingOn = on;
    if ([name isEqualToString:@"webSearch"]) _webOn = on;
    if ([name isEqualToString:@"work"]) _workOn = on;
    if (!found) {
        DABootLog([NSString stringWithFormat:@"toggle not found %@ %@",
            _provider.providerId, label]);
        [self status:[NSString stringWithFormat:@"%@未生效", label] kind:0];
        if ([name isEqualToString:@"thinking"]) _thinkingOn = !on;
        if ([name isEqualToString:@"webSearch"]) _webOn = !on;
        if ([name isEqualToString:@"work"]) _workOn = !on;
    }
    if ([name isEqualToString:@"thinking"])
        [self persistToggle443:name on:_thinkingOn];
    else if ([name isEqualToString:@"webSearch"])
        [self persistToggle443:name on:_webOn];
    else if ([name isEqualToString:@"work"])
        [self persistToggle443:name on:_workOn];
    {
        int trueOn = [name isEqualToString:@"thinking"]
                     ? (_thinkingOn ? 1 : 0)
                     : ([name isEqualToString:@"work"]
                        ? (_workOn ? 1 : 0) : (_webOn ? 1 : 0));
        daHostToggleResult((int)_aiIdx, [name UTF8String],
                           trueOn, found ? 1 : 0);
    }
    daHostToggleSync((int)_aiIdx);
}
- (void)replayToggle460:(NSDictionary *)info {
    NSString *name = [info objectForKey:@"name"];
    BOOL on = [[info objectForKey:@"on"] boolValue];
    /* 重放走正常下发链(桥回读验证),校准窗延长等终态 */
    _toggleCalibUntil460 = [[NSDate date] timeIntervalSince1970] + 6.0;
    if ([name isEqualToString:@"thinking"]) _thinkingOn = on;
    if ([name isEqualToString:@"webSearch"]) _webOn = on;
    if ([name isEqualToString:@"work"]) _workOn = on;
    [_bridge setToggle:name on:on];
}
- (void)bridge:(DAWebBridge *)b diagnostic:(NSString *)text {
    if (![text length]) return;
    daHostCrumb([[NSString stringWithFormat:@"diag %@ %@", _provider.providerId, text] UTF8String]);
    if ([text isEqualToString:@"online474"])
        daHostState((int)_aiIdx, 2, _loggedInKnown ? (_loggedIn ? 1 : 0) : -1, "");
    if ([text hasPrefix:@"toggle-calibration460"])
        [self beginToggleCalibration460:text];
    /* build481 旁聊落位真证据:桥回读首页形态+消息归零才报
       verified;角色窗派活门控认它,不再拿 URL 猜(首页=主聊天) */
    if ([text rangeOfString:@"newConversation-verified460"].location
            != NSNotFound)
        _newConvVerifiedAt481 = [[NSDate date] timeIntervalSince1970];
    /* build484 旁聊专用真证据:与普通新对话 verified 分开记,
       私聊新对话/导航首页的回读绝不冒充角色旁聊落位。 */
    if ([text rangeOfString:@"newSideChat-verified484"].location
            != NSNotFound)
        _newSideChatVerifiedAt484 =
            [[NSDate date] timeIntervalSince1970];
    /* build174 网页提示诊断只进日志,不进气泡 */
}
- (void)bridge:(DAWebBridge *)b didFail:(NSString *)message {
    /* build435 视频提取期桥报错立即兜底,不等满超时更不无限转 */
    if (_vidPending) [self vidFallbackPopup];
    /* build282 掉线隔离:本家网页掉线/进程重启只释放本家生成态,
       登录态回未知(掉线不等于未登录,不误判不串其他AI显示态) */
    if ([message hasPrefix:@"网页加载失败"] ||
        [message hasPrefix:@"网页进程已重启"]) {
        [self noteBlock422:message]; /* build422 网络/进程分类 */
        _generating = NO; /* build286 掉线保留上次确认登录态,不回未知 */
        DABootLog([NSString stringWithFormat:
            @"build286 掉线隔离 %@ 生成态释放 登录态保留 known=%d in=%d msg=%@",
            _provider.providerId, _loggedInKnown, _loggedIn, message]);
        [self notifyState];
    }
    /* build317 页面空白恢复中:排队发送恢复后自动重发,看门狗延期
       不误标发送失败。旧版只延期25s一次,队列最长90s/恢复退避
       约60s,看门狗先定案失败、用户重试后队列又自动发=双发。
       现按队列口径:在队条看门狗改5s周期复查,queuedDefer443
       在队只延期,过期由队列带 turnId 明示失败才定案。 */
    if ([message hasPrefix:@"网页空白"])
        [self noteBlock422:message]; /* build422 只记分类,不改原恢复流 */
    if ([message hasPrefix:@"网页恢复中"]) {
        DAMessage *pm317 = nil;
        for (NSUInteger i443 = 0; i443 < [_pending count]; i443++) {
            DAMessage *x443 = [_pending objectAtIndex:i443];
            if ([self sendState347:x443] != 1) continue;
            NSString *t443 = [self turnIdForMid443:x443.messageId];
            if ([t443 length] &&
                [_bridge queuedRemaining443:t443] >= 0) {
                pm317 = x443; break;
            }
        }
        if (!pm317) pm317 = [self inFlightPending];
        if (pm317) {
            [NSObject cancelPreviousPerformRequestsWithTarget:self
                selector:@selector(sendWatchdogFinal:) object:pm317.messageId];
            [self performSelector:@selector(sendWatchdogFinal:)
                       withObject:pm317.messageId afterDelay:5.0];
        }
        [self status:@"网页恢复中，恢复后自动发送" kind:1];
        DABootLog([NSString stringWithFormat:@"build317 恢复中看门狗延期 %@ pending=%d",
            _provider.providerId, pm317 != nil]);
        return;
    }
    /* 状态气泡只显短状态,诊断长文进日志不塞气泡 */
    /* build174 诊断不进状态气泡:只落日志,气泡保持短状态 */
    DABootLog([NSString stringWithFormat:@"bridge error %@ %@", _provider.providerId, message]);
    if ([message length]) [self status:([message length] > 24 ? [message substringToIndex:24] : message) kind:3];
    /* build180 失败弹窗带定位证据:含「没生效」的桥错误全弹窗 */
    if ([message rangeOfString:@"没生效"].location != NSNotFound ||
        [message rangeOfString:@"重新生成"].location != NSNotFound ||
        [message rangeOfString:@"赞/踩"].location != NSNotFound ||
        [message rangeOfString:@"踩按钮"].location != NSNotFound)
        [self alert:@"操作没生效" msg:message];
}
- (DAMessage *)inFlightPending {
    /* build347 只认状态机待发条(提交序首条),已确认登记条不算 */
    for (NSUInteger i = 0; i < [_pending count]; i++) {
        DAMessage *m = [_pending objectAtIndex:i];
        if ([self sendState347:m] == 1) return m;
    }
    return nil;
}
- (void)markSendFailed:(DAMessage *)m reason:(NSString *)reason {
    if (![self sendFail347:m]) return; /* build347 幂等:已定案不重复弹窗/刷表 */
    [self enqueueSendFailure443:[self turnIdForMid443:m.messageId]
        method:@"send-failed443"
        detail:([reason length] &&
                [reason rangeOfString:@"-"].location == NSNotFound)
               ? reason : @"发送失败，请重试"];
    _generating = NO;
    DABootLog([NSString stringWithFormat:@"send markFailed %@ %@", _provider.providerId, reason]);
    [self status:@"发送失败，点气泡下重试" kind:3];
    [self fullReload];
    [self notifyState];
}
- (BOOL)sendEvidenceFor:(DAMessage *)m {
    /* build331 pending假确认根治:只认同文user刮回/桥回执;
       生成态/刮回条数增长不再确认(上一轮生成/虚拟列表涨条
       会把没发出的条误确认清pending) */
    if (!m) return NO;
    if ([self sendState347:m] == 2) return YES; /* build347 已定案 */
    if (m.sendAcked) return YES; /* 桥回执(只由本条槽位回执置位) */
    NSString *mt331 = [DAMessageMerger normalize:m.content];
    if (![mt331 length] && ![m.attachments count]) return NO;
    NSInteger floor331 = 0;
    if (m.baseline > 0 && m.baseline <= (NSInteger)[_messages count])
        floor331 = m.baseline; /* 缩表放宽同合并器口径 */
    for (NSInteger i = floor331; i < (NSInteger)[_messages count]; i++) {
        DAMessage *x = [_messages objectAtIndex:(NSUInteger)i];
        if (x == m || x.pending || x.sendFailed) continue;
        if ([_pending containsObject:x]) continue; /* 本地条不算刮回 */
        /* build347 本地回显副本(pending_ id,已被dedupe摘登记)永不作证据,
           防连发同文第二条被第一条本地副本误确认 */
        if ([(x.messageId ?: @"") hasPrefix:@"pending_"]) continue;
        if ([x.role isEqualToString:@"user"] &&
            (([mt331 length] &&
              [[DAMessageMerger normalize:x.content] isEqualToString:mt331]) ||
             [self weakAnchor460:m match:x]))
            return YES; /* 同文/附件名/选项标题弱锚点刮回(baseline后) */
    }
    return NO;
}
/* 发送队列与看门狗时序:空白恢复排队最长90s、恢复退避约60s,
   看门狗约19s定案。消息仍在恢复队列中时看门狗不得定案失败
   (否则先报失败用户重试、队列又自动发原消息重复发送):
   延期到队列过期/真正丢弃时由队列带 turnId 明示失败。
   返回 YES=已延期(或队列已带失败定案),看门狗本次不定案。 */
- (BOOL)queuedDefer443:(DAMessage *)m {
    if (!m || !_bridge) return NO;
    NSString *turn443 = [self turnIdForMid443:m.messageId];
    if (![turn443 length]) return NO;
    double left443 = [_bridge queuedRemaining443:turn443];
    if (left443 < 0) return NO; /* 不在队,看门狗照常定案 */
    if (left443 <= 0) {
        /* 到期:触发队列过期扫描,丢弃带 turnId 明示失败;
           定案失败经 handleSendResult 落本条,看门狗不重复报 */
        [_bridge expireQueued443];
        if ([self sendState347:m] != 1) return YES;
        left443 = [_bridge queuedRemaining443:turn443];
        if (left443 < 0) return YES; /* 已被队列丢弃/下发,不在此定案 */
    }
    double delay443 = left443 > 5.0 ? 5.0 : left443 + 0.6;
    [self cancelWatchdog347:m.messageId];
    [self performSelector:@selector(sendWatchdogFinal:)
               withObject:m.messageId afterDelay:delay443];
    DABootLog([NSString stringWithFormat:
        @"queue443 看门狗延期 %@ turn=%@ left=%.0fs",
        _provider.providerId, turn443, left443]);
    return YES;
}
- (void)sendWatchdog:(NSString *)messageId {
    /* build347 按messageId精确取条+每条独立计数+单链重排:
       旧版全局_sendTry327连发互重置、迟到看门狗对已确认条
       仍refreshSoon补刮。现已定案/不存在直接弃,不串条。 */
    DAMessage *m = [self pendingById347:messageId];
    if (!m || [self sendState347:m] != 1) return;
    if ([self sendEvidenceFor:m]) {
        [self sendSettle347:m];
        [self scheduleReload]; /* build315 连发期整表reload重建全部cell=抖,增量只重渲末行 */
        return;
    }
    [self refreshSoon]; /* build327 周期补刮等同步确认 */
    NSString *k347 = [self sendKey347:messageId];
    int try347 = [[daSendTry347 objectForKey:k347] intValue] + 1;
    [daSendTry347 setObject:[NSNumber numberWithInt:try347] forKey:k347];
    [self cancelWatchdog347:messageId]; /* 单链:重排前先取消本条旧排 */
    if (try347 < 6)
        [self performSelector:@selector(sendWatchdog:) withObject:messageId afterDelay:2.0];
    else
        [self performSelector:@selector(sendWatchdogFinal:) withObject:messageId afterDelay:5.0];
}
- (void)sendWatchdogFinal:(NSString *)messageId {
    DAMessage *m = [self pendingById347:messageId]; /* build347 精确匹配 */
    if (!m || [self sendState347:m] != 1) return;
    if ([self sendEvidenceFor:m]) {
        [self sendSettle347:m]; [self scheduleReload]; return; /* build315 同上增量 */
    }
    if ([self queuedDefer443:m]) return; /* 仍在恢复队列:延期不定案 */
    [self markSendFailed:m reason:@"watchdog-timeout"];
}
- (void)bridge:(DAWebBridge *)b sendResultOk:(BOOL)ok method:(NSString *)method detail:(NSString *)detail {
    [self handleSendResult443:ok method:method detail:detail turnId:nil];
}
- (void)bridge:(DAWebBridge *)b sendResultOk:(BOOL)ok method:(NSString *)method
        detail:(NSString *)detail turnId:(NSString *)turnId {
    /* 实现此路后桥只走此路(防双消费),按 turnId 精确挂气泡 */
    [self handleSendResult443:ok method:method detail:detail turnId:turnId];
}
- (void)bridgeSendAccepted443:(DAWebBridge *)b turnId:(NSString *)turnId {
    /* 真接受才触发(每轮至多一次):发送音挂这里,不再靠生成态猜 */
    _lastProgress443 = [[NSDate date] timeIntervalSince1970];
    DABootLog([NSString stringWithFormat:@"send accepted443 %@ turn=%@",
        _provider.providerId, turnId ?: @"-"]);
    daHostSendAccepted443((int)_aiIdx);
}
- (void)bridge:(DAWebBridge *)b didProgress443:(BOOL)generating {
    _bridgeGen443 = generating;
    double bp = b ? b.lastProgressAt443 : 0;
    double now = [[NSDate date] timeIntervalSince1970];
    _lastProgress443 = bp > 0 ? bp : now;
}
- (void)handleSendResult443:(BOOL)ok method:(NSString *)method
                     detail:(NSString *)detail turnId:(NSString *)turnId {
    /* build347 验证回执精确消费:桥回调不带messageId,旧版认首条
       pending——连发时第一条迟到回执确认第二条、重复回执再确认
       下一条(错配/二次转发)。现:①同签名回执0.8s内重复直接弃
       不消费槽(真连发同签名被吞时靠刮回证据/watchdog定案,不丢条);
       ②每回执只消费提交FIFO一槽并按该槽messageId取条;
       ③该条已定案则回执作废,绝不转嫁下一条。 */
    { if (!daAckSig347) daAckSig347 = [[NSMutableDictionary alloc] init];
      NSString *qk347 = [NSString stringWithFormat:@"%p", (void *)self];
      NSString *sig347 = [NSString stringWithFormat:@"%d|%@|%@|%@",
          ok, method ?: @"", detail ?: @"", turnId ?: @""];
      NSArray *last347 = [daAckSig347 objectForKey:qk347];
      double now347 = [[NSDate date] timeIntervalSince1970];
      if (last347 && [[last347 objectAtIndex:0] isEqualToString:sig347] &&
          now347 - [[last347 objectAtIndex:1] doubleValue] < 0.8) {
          daHostCrumb("build347 重复发送回执拦截 同签名0.8s内不二次转发");
          return;
      }
      [daAckSig347 setObject:[NSArray arrayWithObjects:sig347,
          [NSNumber numberWithDouble:now347], nil] forKey:qk347]; }
    BOOL definitive443 = !ok &&
        ([method isEqualToString:@"queue-full443"] ||
         [method isEqualToString:@"queue-expired443"] ||
         [method isEqualToString:@"queue-stale-cid443"] ||
         [method isEqualToString:@"stopped443"] ||
         [method isEqualToString:@"attachment-too-large443"]);
    NSString *mid347 = [self midForTurn443:turnId];
    if ([turnId length] && !mid347) {
        /* 登记已清/未知轮:定案失败仍按 turnId 回网页气泡明示,
           绝不转嫁 FIFO 下一条;成功回执无条可挂只记日志 */
        if (definitive443)
            [self enqueueSendFailure443:turnId method:method detail:detail];
        daHostCrumb("sendResult443 未知turn回执不转嫁");
        return;
    }
    if (mid347) [self sendRemoveAck443:mid347];
    else mid347 = [self sendPopAck347]; /* 无 turnId 旧路 FIFO 兜底 */
    if (!mid347) {
        daHostCrumb("build347 无槽发送回执拦截 重复回执不确认下一条");
        return;
    }
    DAMessage *m = [self pendingById347:mid347];
    if (!m || [self sendState347:m] != 1) {
        /* 气泡已摘/已定案:定案失败仍按 turnId 回网页明示,
           不转嫁下一条;已确认条不被迟到失败翻案 */
        if (definitive443 && (!m || [self sendState347:m] == 3))
            [self enqueueSendFailure443:turnId method:method detail:detail];
        daHostCrumb("build347 迟到发送回执作废 本条已定案不转嫁");
        return;
    }
    if (ok) m.sendAcked = YES; /* build331 桥回执=发送证据,只置本条 */
    if (ok || [self sendEvidenceFor:m]) {
        [self loginEvidence286:@"send-ok"]; /* build286 发出去了=已登录 */
        if ([self sendEvidenceFor:m]) [self sendSettle347:m];
        else { daHostCrumb("build331 无回执无刮回 pending保留补刮");
            [self cancelWatchdog347:m.messageId];
            [self performSelector:@selector(sendWatchdog:) withObject:m.messageId afterDelay:2.0]; }
        [self scheduleReload]; /* build315 发送确认不再整表reload,连发不抖 */
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(refreshSoon) object:nil]; /* build347 补刮单链 */
        [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:0.8];
    } else if (definitive443) {
        DABootLog([NSString stringWithFormat:@"send definitive-fail443 %@ %@ %@ turn=%@",
            _provider.providerId, method, detail, turnId ?: @"-"]);
        [self markSendFailed:m reason:([detail length] ? detail
                                        : @"发送失败，请重试")];
        [self enqueueSendFailure443:turnId method:method detail:detail];
    } else {
        /* build234 发送失败误报:Muse网页已发但刮取一时看不见,桥判
           失败就立即弹窗标失败。现不立即判:先补刮,5秒后仍无证据
           才标失败弹窗(sendWatchdogFinal)。 */
        DABootLog([NSString stringWithFormat:@"send result-fail deferred %@ %@ %@",
            _provider.providerId, method, detail]);
        [self refreshSoon];
        [self cancelWatchdog347:m.messageId];
        [self performSelector:@selector(sendWatchdogFinal:) withObject:m.messageId afterDelay:5.0];
    }
}
- (void)bridge:(DAWebBridge *)b didUpdateSideItems:(NSArray *)items {
    daHostLeftRefresh((int)_aiIdx);
}
- (void)bridge:(DAWebBridge *)b cloudMode:(BOOL)on {
    _cloudOn = on;
    daHostCloud((int)_aiIdx, on ? 1 : 0);
    if (on) {
        /* 云电脑不自动展开网页层,手动点网页版看 */
        [self status:@"云电脑已开启：网页层接管中" kind:1];
    } else if (_cloudAutoShown) {
        _cloudAutoShown = NO;
        daHostWebLayer((int)_aiIdx, 0, 1);
        [self status:@"已登录" kind:2]; /* build240 状态不带AI名,防切换串台 */
    }
    [self notifyState];
}
- (void)bridgePlayMsgOk:(DAWebBridge *)b {
    /* build211 视频换控件弹窗播放:绝不展开右上角网页版 */
    (void)b;
    if (_vidPending) [self vidFallbackPopup];
}

/* 宿主输入框驱动 */
- (void)hostSendText:(NSString *)text { [self hostSendText:text files:nil]; }
- (void)hostSendText:(NSString *)text turnId:(NSString *)turnId {
    [self hostSendText:text files:nil turnId:turnId];
}
- (void)hostSendText:(NSString *)text files:(NSArray *)files {
    [self hostSendText:text files:files turnId:nil];
}
/* build300 发送逻辑:托盘附件随发(文字可空),附件注入网页上传后
   再发送,永不弹系统文件选择器。待发气泡带本地附件预览。 */
- (void)hostSendText:(NSString *)text files:(NSArray *)files turnId:(NSString *)turnId {
    NSString *trim460 = [[text ?: @""
        stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]]
        stringByReplacingOccurrencesOfString:@"\u200b" withString:@""];
    trim460 = [trim460 stringByReplacingOccurrencesOfString:@"\u200c"
                                                  withString:@""];
    trim460 = [trim460 stringByReplacingOccurrencesOfString:@"\u200d"
                                                  withString:@""];
    trim460 = [trim460 stringByReplacingOccurrencesOfString:@"\ufeff"
                                                  withString:@""];
    if (![trim460 length] && ![files count]) {
        [self status:@"消息是空的，没有发送" kind:3];
        return;
    }
    NSString *capErr460 = [self attachCapError460:files];
    if (capErr460) {
        [self status:capErr460 kind:3];
        DABootLog([NSString stringWithFormat:@"附件预检拦 %@ %@",
            _provider.providerId, capErr460]);
        return;
    }
    /* build349 发送优先:取消左功能延后刷新,不与发送抢页面/刮取 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshSoon) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hostRefreshLeft) object:nil];
    /* build346 提交单路幂等:宿主双击/双路回调同签名0.45s内只发
       一次(不建第二pending不下桥第二次);真连发同文须重新输入+
       再点,间隔必>0.45s,build315同文不吞口径不变。签名含附件名。 */
    { NSMutableString *sig346 = [NSMutableString stringWithString:
          daNorm346(text ?: @"")];
      if ([turnId length]) [sig346 appendFormat:@"|turn:%@", turnId];
      for (NSUInteger fi346 = 0; fi346 < [files count]; fi346++) {
          NSDictionary *fd346 = [files objectAtIndex:fi346];
          [sig346 appendFormat:@"|%@|%@", [fd346 objectForKey:@"name"] ?: @"",
              [fd346 objectForKey:@"path"] ?: @""];
      }
      double now346 = [[NSDate date] timeIntervalSince1970];
      if ([sig346 isEqualToString:_lastSubmitSig346] &&
          now346 - _lastSubmitAt346 < 0.45) {
          daHostCrumb("build346 重复提交拦截 同签名0.45s内只发一次");
          return;
      }
      [_lastSubmitSig346 release]; _lastSubmitSig346 = [sig346 copy];
      _lastSubmitAt346 = now346; }
    /* 手动重试同 turnId 先摘恢复队列原条,防重试发出后队列
       恢复又自动发原消息双发(原条被本次发送取代不报失败) */
    if ([turnId length] && _bridge)
        [_bridge cancelQueuedTurn443:turnId];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(hostStopCheck443) object:nil];
    [self hostStopSet443:0 sawBridgeGen:NO]; /* 新一轮清旧停止确认态 */
    [self clearReveal248]; /* build248 新一轮发送,上一条追赶立即全显不串 */
    /* build315 连发同文不吞:旧build234同文待发防重入把用户连发
       第二条相同内容直接吞掉(发送后输入框已清空,同文再发必是
       重新输入的真发送)。每条独立pending独立上屏,合并/确认按
       顺序游标逐条匹配同文不误杀不串位。 */
    [self activate];
    DAMessage *m = [[DAMessage alloc] init];
    m.role = @"user"; m.content = text ? text : @""; m.pending = YES; m.sendFailed = NO;
    if ([files count]) { /* build300 待发气泡附件预览(本地path) */
        NSMutableArray *atts = [NSMutableArray array];
        for (NSUInteger i = 0; i < [files count]; i++) {
            NSDictionary *f = [files objectAtIndex:i];
            if (![f isKindOfClass:[NSDictionary class]]) continue; /* build422 */
            NSString *mime = [[f objectForKey:@"mime"] isKindOfClass:[NSString class]] ? [f objectForKey:@"mime"] : @"";
            NSString *path = [[f objectForKey:@"path"] isKindOfClass:[NSString class]] ? [f objectForKey:@"path"] : nil;
            NSMutableDictionary *d = [NSMutableDictionary dictionary];
            [d setObject:([mime hasPrefix:@"image/"] ? @"image" :
                          [mime hasPrefix:@"video/"] ? @"video" : @"file") forKey:@"kind"];
            [d setObject:([f objectForKey:@"name"] ?: @"附件") forKey:@"name"];
            if ([path length])
                [d setObject:[[NSURL fileURLWithPath:path] absoluteString] forKey:@"url"];
            [atts addObject:d];
        }
        m.attachments = atts;
    }
    /* build347 幂等键全局唯一:aiIdx+序号+媒体时钟ms,VC重建/六家同序号不撞键 */
    m.messageId = [NSString stringWithFormat:@"pending_%ld_%lu_%llu", (long)_aiIdx,
        (unsigned long)(++_sendSeq),
        (unsigned long long)(CACurrentMediaTime() * 1000.0)];
    m.providerId = _provider.providerId; m.conversationId = _lastCid327; /* build331 mono键 */
    /* build346 baseline稳定:陈旧_lastScrapedCount(上一会话/未刮=-1)
       使合并器永不匹配=pending+刮回双份。钳到现模型条数,未刮
       用模型条数,刮回位恒在baseline附近。 */
    { NSInteger modelN346 = (NSInteger)[_messages count];
      m.baseline = _lastScrapedCount < 0 ? modelN346
          : (_lastScrapedCount < modelN346 ? _lastScrapedCount : modelN346); }
    _nearBottom = YES; /* build183 发送贴底 */
    [_pending addObject:m]; [m release];
    [_messages addObject:m];
    [self sendRegister347:m]; /* build347 下桥前登记状态+FIFO槽,回执必有槽可消费 */
    NSString *tid443 = [turnId length] ? turnId
        : [NSString stringWithFormat:@"vc443-%ld-%lu",
           (long)_aiIdx, (unsigned long)_sendSeq];
    [self turnRegister443:tid443 mid:m.messageId];
    _sendBase443 = [[NSDate date] timeIntervalSince1970];
    _liveText233 = YES; _liveLatch238 = YES;
    _unreadArm336 = YES; /* build336 本轮真发送武装未读 */
    [_unreadCounted336 release]; _unreadCounted336 = nil;
    _liveFromRow238 = (NSInteger)[_messages count] - 1; /* build238 本轮回复锁存 */
    daHostCrumb("build238 live锁存置位");
    _sendAnim233 = YES; /* build233 发送圆形变大发出 */
    [self doReload];
    [self status:@"发送中…" kind:1];
    _generating = YES;
    if ([self isMuseProvider474]) { /* build282 发送即装看门狗,不等gen回调;茶话会第二账号同 */
        _lastMsgAt281 = [[NSDate date] timeIntervalSince1970];
        _genWatch281 = 0;
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(genWatch281) object:nil];
        _genWatchArmed320 = YES;
        [self performSelector:@selector(genWatch281) withObject:nil
                   afterDelay:12.0]; /* build317/320 */
        [self startClaudePoll323]; /* build323 发送即常驻轮询+立即刮一轮 */
        [_bridge performSelector:@selector(scrapeMessages) withObject:nil afterDelay:0.40];
    }
    _genStart337 = [[NSDate date] timeIntervalSince1970]; /* build337 思考计时发送起 */
    [self notifyState];
    [self armGenTick316]; /* build316 发送即走秒 */
    if ([files count]) [_bridge sendText:text files:files turnId:tid443];
    else [_bridge sendText:text retry:NO turnId:tid443];
    [self cancelWatchdog347:m.messageId]; /* build347 本条看门狗单链(计数已在登记时清零) */
    [self performSelector:@selector(sendWatchdog:) withObject:m.messageId afterDelay:4.0]; /* build327 */
}
/* 停止生成确认:桥 stop 点停止钮无回执,旧版无条件
   _generating=NO 假成功(桥没点中后台还在生成)。现下发后
   等生成态真变 false(桥 scrape 回调置 _generating/
   bridgeGenerating443)才确认已停;2.8s 未确认如实报
   「停止未确认」,生成态保持真值不强清。宿主轮询读
   hostStopState443:0无 1确认中 2已确认 3未确认。 */
- (NSInteger)hostStopState443 {
    NSDictionary *d443 = [daStop443 objectForKey:
        [NSString stringWithFormat:@"%p", (void *)self]];
    return d443 ? [[d443 objectForKey:@"state"] integerValue] : 0;
}
- (void)hostStopSet443:(NSInteger)state sawBridgeGen:(BOOL)saw {
    if (!daStop443) daStop443 = [[NSMutableDictionary alloc] init];
    [daStop443 setObject:[NSDictionary dictionaryWithObjectsAndKeys:
        [NSNumber numberWithInteger:state], @"state",
        [NSNumber numberWithDouble:[[NSDate date] timeIntervalSince1970]], @"at",
        [NSNumber numberWithBool:saw], @"sawBridgeGen", nil]
        forKey:[NSString stringWithFormat:@"%p", (void *)self]];
}
- (void)hostStop {
    BOOL bridgeGen443 = _bridge && _bridge.bridgeGenerating443;
    if (!_generating && !bridgeGen443) {
        /* 本就没在生成:已停是真值,直接确认 */
        [_bridge stopGenerating]; /* 仍清排队条/取消在途发送尝试 */
        [self hostStopSet443:2 sawBridgeGen:NO];
        _generating = NO;
        [self notifyState];
        return;
    }
    [self hostStopSet443:1 sawBridgeGen:bridgeGen443];
    [_bridge stopGenerating];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(hostStopCheck443) object:nil];
    [self performSelector:@selector(hostStopCheck443)
               withObject:nil afterDelay:0.35];
    DABootLog([NSString stringWithFormat:
        @"stop443 下发停止等确认 %@ gen=%d bridgeGen=%d",
        _provider.providerId, _generating, bridgeGen443]);
    [self notifyState]; /* 生成态未变,不报已停 */
}
- (void)hostStopCheck443 {
    if ([self hostStopState443] != 1) return;
    NSDictionary *d443 = [daStop443 objectForKey:
        [NSString stringWithFormat:@"%p", (void *)self]];
    double at443 = [[d443 objectForKey:@"at"] doubleValue];
    double age443 = [[NSDate date] timeIntervalSince1970] - at443;
    BOOL bridgeGen443 = _bridge && _bridge.bridgeGenerating443;
    /* 确认标准:VC 生成态与桥生成态都真变 false。下发后桥
       600ms scrape 回调会把两者置 false;任一仍 true=还在
       生成(停止钮没点中/没生效),不确认。 */
    if (!_generating && !bridgeGen443) {
        [self hostStopSet443:2 sawBridgeGen:
            [[d443 objectForKey:@"sawBridgeGen"] boolValue]];
        DABootLog([NSString stringWithFormat:
            @"stop443 已确认停止 %@ age=%.2fs", _provider.providerId, age443]);
        [self notifyState];
        return;
    }
    if (age443 >= 2.8) {
        [self hostStopSet443:3 sawBridgeGen:
            [[d443 objectForKey:@"sawBridgeGen"] boolValue]];
        DABootLog([NSString stringWithFormat:
            @"stop443 停止未确认 %@ gen=%d bridgeGen=%d age=%.2fs",
            _provider.providerId, _generating, bridgeGen443, age443]);
        [self status:@"停止未确认，回复可能还在生成" kind:3];
        [self notifyState];
        return;
    }
    /* 期间主动刮一轮拉生成态,不干等 observer */
    if (_bridge) [_bridge scrapeMessages];
    [self performSelector:@selector(hostStopCheck443)
               withObject:nil afterDelay:0.35];
}
- (double)hostQueuedRemaining443:(NSString *)turnId {
    if (!_bridge || ![turnId length]) return -1;
    return [_bridge queuedRemaining443:turnId];
}
- (void)hostOpenAttachment { [self activate]; [_bridge openAttachment]; }
- (BOOL)hostThinkingOn { return _thinkingOn; }
- (BOOL)hostWebOn { return _webOn; }
- (BOOL)hostWorkOn { return _workOn; }
- (void)persistToggle443:(NSString *)name on:(BOOL)on {
    if (![name isEqualToString:@"thinking"] &&
        ![name isEqualToString:@"webSearch"] &&
        ![name isEqualToString:@"work"]) return;
    NSString *k443 = [NSString stringWithFormat:@"daToggle443_%@_%@",
        ([_provider.providerId lowercaseString] ?: @""), name];
    [[NSUserDefaults standardUserDefaults]
        setObject:[NSNumber numberWithBool:on] forKey:k443];
}
/* 进 Chat 开关校准:触发桥 diagnostic 回读 toggleState,
   didChangeToggle 以桥真值更新本地+落盘并回网页;桥没回
   (开关没找到)保持落盘恢复值,不假报已校准 */
- (void)hostRefreshToggle443 {
    [self beginToggleCalibration460:@"hostRefresh"];
    if (_bridge) [_bridge requestDiagnostic];
}
- (void)hostSetToggle:(NSString *)name on:(BOOL)on {
    [self activate];
    if (![self toggleSupported460:name]) {
        if ([name isEqualToString:@"thinking"]) _thinkingOn = NO;
        if ([name isEqualToString:@"webSearch"]) _webOn = NO;
        if ([name isEqualToString:@"work"]) _workOn = NO;
        [self status:[NSString stringWithFormat:@"%@没有%@开关",
            _provider.name, [self toggleLabel460:name]] kind:0];
        daHostToggleResult((int)_aiIdx, [name UTF8String], 0, 0);
        daHostToggleSync((int)_aiIdx);
        return;
    }
    if ([name isEqualToString:@"thinking"]) _thinkingOn = on;
    if ([name isEqualToString:@"webSearch"]) _webOn = on;
    if ([name isEqualToString:@"work"]) _workOn = on;
    [_bridge setToggle:name on:on];
}
/* 网页版2.6原样(用户01:45强调就像原来那样):页内网页窗右上角锚点
   对角展开/缩回(CE_ANIM_OPEN 0.38/CLOSE 0.30),圆角24,底边停快捷栏
   上方,右上「网页版/收起」同位互换由宿主dbShowWeb管,头像状态组
   退让同宿主。六家统一,不自创sheet标题栏。 */
- (CGRect)webFrameShown {
    /* build336 六家展开底边/最低位统一:底边恒=H-bottomInset-4
       (宿主36b webBottom同口径=快捷栏顶上方8/玻璃底上方2,不压
       快捷栏/输入栏),随快捷行数/键盘/托盘自适应。旧版认陈旧
       _webFrame整框(隐藏期行数变了底边停旧位,各家不一致)+
       fallback底边-8与宿主-4差4+Muse锁定框底边H-264压快捷栏。
       x/y/w认宿主框,底边当场重算;圆角24不动 */
    CGRect b = [[self view] bounds];
    CGFloat x = 12, y = _topInset > 60 ? _topInset - 60 : 120;
    CGFloat w = b.size.width - 24;
    BOOL hostFrame336 = _webFrame.size.width > 10 &&
                        _webFrame.size.height > 10 &&
                        _webFrame.size.width <= b.size.width + 4 &&
                        _webFrame.size.height <= b.size.height + 4; /* build337 膨胀宿主框不认 */
    if (hostFrame336) {
        x = _webFrame.origin.x; y = _webFrame.origin.y;
        w = _webFrame.size.width;
    }
    CGFloat bottom336 = _bottomInset > 6
        ? b.size.height - _bottomInset - 4
        : (hostFrame336 ? _webFrame.origin.y + _webFrame.size.height
                        : b.size.height - 264);
    /* build348 同36b塌陷钳制:底边不高于H-232,高保240 */
    if (bottom336 < b.size.height - 232) bottom336 = b.size.height - 232;
    CGFloat h = bottom336 - y; if (h < 240) h = 240;
    return CGRectMake(x, y, w, h);
}
- (CGAffineTransform)webCollapsedTransform:(CGRect)f {
    CGFloat sc = 0.06;
    CGFloat cx = f.origin.x + f.size.width / 2, cy = f.origin.y + f.size.height / 2;
    CGFloat ax = [[self view] bounds].size.width - 50;  /* 右上网页版按钮中心 */
    CGFloat ay = f.origin.y - 30;
    CGFloat dx = ax - cx - f.size.width / 2 * sc;
    CGFloat dy = ay - cy + f.size.height / 2 * sc;
    return daTransformMake(sc, dx, dy);
}
/* build223 浏览器展开页面底色液态玻璃:网页窗下垫真UIGlassEffect
   regular白雾底板(daHostApplyGlass=applyGlassUnified同工具栏/控制
   面板容器配方,无手动白边不垫实底),底板比网页窗四周大6pt露玻璃
   边、圆角30与网页窗24同心;网页窗本体底色改透明,加载期/页面透明
   区透出玻璃,不再实色白底。网页自身不透明正文区仍是网页底色。 */
- (CGRect)webGlassFrameFor:(CGRect)f {
    return CGRectMake(f.origin.x - 6, f.origin.y - 6,
                      f.size.width + 12, f.size.height + 12);
}
- (UIView *)ensureWebGlassForWeb:(UIView *)web frame:(CGRect)f {
    CGRect gf = [self webGlassFrameFor:f];
    if (!_webGlass) {
        _webGlass = [[UIView alloc] initWithFrame:gf];
        [_webGlass setBackgroundColor:[UIColor clearColor]];
        [_webGlass setOpaque:NO];
        [_webGlass setUserInteractionEnabled:NO]; /* 玻璃底板不挡网页触摸 */
        daHostApplyGlass(_webGlass, 30.0);
    }
    if ([_webGlass superview] != [self view])
        [[self view] addSubview:_webGlass];
    CGRect curGf = [_webGlass frame];
    if (curGf.origin.x != gf.origin.x || curGf.origin.y != gf.origin.y ||
        curGf.size.width != gf.size.width || curGf.size.height != gf.size.height) {
        [_webGlass setFrame:gf];
        daHostApplyGlass(_webGlass, 30.0); /* 尺寸变重申,玻璃层同框 */
    }
    [_webGlass setHidden:NO];
    [[self view] insertSubview:_webGlass belowSubview:web];
    return _webGlass;
}
- (void)verifyWebAlpha317:(NSNumber *)genNum {
    /* build317 展开alpha状态机定格校验:动画被打断/布局刷新抢写时
       展开态恒alpha=1+transform恒等+可交互,六家同路;收起态不碰
       (hideLogin alpha0.001保活不透残影) */
    if (!_webShown || [genNum unsignedIntegerValue] != _webAnimGen) return;
    UIView *web = [_bridge webView];
    /* build348 verify扩frame:alpha正常但框塌陷/transform残留也自愈 */
    CGRect want348 = [_bridge clampWebFrame337:[self webFrameShown]];
    CGRect cur348 = [web frame];
    BOOL frameBad348 = (cur348.size.height-want348.size.height>2||want348.size.height-cur348.size.height>2) ||
                       (cur348.origin.y-want348.origin.y>2||want348.origin.y-cur348.origin.y>2) ||
                       (cur348.size.width-want348.size.width>2||want348.size.width-cur348.size.width>2);
    if (frameBad348) {
        DABootLog([NSString stringWithFormat:@"build348 网页框自愈 %@ cur=%.0fx%.0f want=%.0fx%.0f",
            _provider.providerId, cur348.size.width, cur348.size.height,
            want348.size.width, want348.size.height]);
        [_bridge safeSetWebFrame337:want348 clearTransform:YES];
        [self ensureWebGlassForWeb:web frame:want348];
    }
    if ([web alpha] < 0.99 || [web isHidden]) {
        DABootLog([NSString stringWithFormat:@"build317 展开alpha自愈 %@ alpha=%.3f hidden=%d",
            _provider.providerId, [web alpha], [web isHidden]]);
        [web setHidden:NO]; [web setAlpha:1];
        [web setTransform:daTransformMake(1, 0, 0)];
        [web setUserInteractionEnabled:YES];
        if (_webGlass) { [_webGlass setHidden:NO]; [_webGlass setAlpha:1];
            [_webGlass setTransform:daTransformMake(1, 0, 0)]; }
        [[self view] bringSubviewToFront:web];
    }
}
- (void)hostShowWebLayer {
    [self activate];
    if (_webShown) { /* build317 已展开再点:定格校验不早退留假空白 */
        [self verifyWebAlpha317:[NSNumber numberWithUnsignedInteger:_webAnimGen]];
        return;
    }
    _webShown = YES; _webAnimGen++;
    [self updateHistHint335]; /* build335 网页层展开提示让位 */
    NSUInteger gen317 = _webAnimGen;
    [_bridge showLoginInContainer:[self view]];
    UIView *web = [_bridge webView];
    BOOL muse318 = [_bridge isMuse318];
    /* build336 六家展开同框:底边统一webFrameShown当场重算,Muse
       不再认锁定框旧底边;锁定框同步新框,收起回后台同尺寸不resize */
    CGRect f = [_bridge clampWebFrame337:[self webFrameShown]]; /* build337 */
    [_bridge safeSetWebFrame337:f clearTransform:NO]; /* build337 bounds+center,残留transform不反放大 */
    if (muse318) [_bridge museLockFrame318:f];
    [[web layer] setCornerRadius:24];
    [web setClipsToBounds:YES];
    if (!muse318) {
        [web setOpaque:NO];
        [web setBackgroundColor:[UIColor clearColor]];
        [[web scrollView] setOpaque:NO];
        [[web scrollView] setBackgroundColor:[UIColor clearColor]];
    } /* build318 Muse恒不透明真实浏览器底,展开不改 */
    UIView *glass = [self ensureWebGlassForWeb:web frame:f];
    [[self view] bringSubviewToFront:web];
    /* build173 网页层可滑可输入:展开期消息表关交互不抢触摸,
       网页滚动/输入全开;收起恢复表 */
    [_table setUserInteractionEnabled:NO];
    [web setUserInteractionEnabled:YES];
    [[web scrollView] setScrollEnabled:YES];
    [[web scrollView] setBounces:YES];
    BOOL rmDawn = UIAccessibilityIsReduceMotionEnabled();
    /* RM 登录层只静态淡入,不从折叠位缩放;圆角24裁切恒定 */
    [web setTransform:rmDawn ? daTransformMake(1, 0, 0)
                             : [self webCollapsedTransform:f]];
    [web setAlpha:0]; /* build320 Muse后台保活alpha低,展开动画淡入到1 */
    [glass setTransform:rmDawn ? daTransformMake(1, 0, 0)
                               : [self webCollapsedTransform:f]];
    [glass setAlpha:0];
    /* DawnUI 展开弹簧 damping 0.68 同 --dawn-spring;build336 Muse
       快速反向切换 BeginFromCurrentState 从呈现位接续不snap闪现 */
    [UIView animateWithDuration:rmDawn ? 0.18 : 0.42 delay:0
        usingSpringWithDamping:rmDawn ? 1.0 : 0.68
        initialSpringVelocity:0.35
        options:(1 << 1) | (muse318 ? (1 << 2) : 0)
        animations:^{ [web setTransform:daTransformMake(1, 0, 0)]; [web setAlpha:1];
                      [glass setTransform:daTransformMake(1, 0, 0)]; [glass setAlpha:1]; }
        completion:^(BOOL done) {
            (void)done;
            if (!_webShown || gen317 != _webAnimGen) return; /* build317 代次防旧动画抢写 */
            [web setTransform:daTransformMake(1, 0, 0)];
            [web setAlpha:1];
            [glass setTransform:daTransformMake(1, 0, 0)];
            [glass setAlpha:1];
            [web setUserInteractionEnabled:YES];
            [[self view] insertSubview:glass belowSubview:web];
            [[self view] bringSubviewToFront:web];
        }];
    [self performSelector:@selector(verifyWebAlpha317:)
               withObject:[NSNumber numberWithUnsignedInteger:gen317] afterDelay:0.5];
}
- (void)hostHideWebLayer {
    _loginAutoShown = NO; _cloudAutoShown = NO;
    if (!_webShown) { [_webGlass setHidden:YES]; [_bridge hideLogin]; return; }
    _webShown = NO;
    [self updateHistHint335]; /* build335 网页层收起恢复门控提示 */
    NSUInteger gen = ++_webAnimGen;
    UIView *web = [_bridge webView];
    BOOL muse318 = [_bridge isMuse318];
    [_table setUserInteractionEnabled:YES]; /* build173 收起恢复消息表 */
    [web setUserInteractionEnabled:NO];
    CGRect f = [web frame];
    UIView *glass = _webGlass;
    BOOL rmDawn = UIAccessibilityIsReduceMotionEnabled();
    /* DawnUI 关闭统一 dawn-exit(easeIn 加速离场);RM 只淡不缩 */
    [UIView animateWithDuration:rmDawn ? 0.18 : 0.30 delay:0
        options:(1 << 16) | (muse318 ? (1 << 2) : 0) /* CurveEaseIn;build336 Muse同上 */
        animations:^{ if (!rmDawn) [web setTransform:[self webCollapsedTransform:f]];
                      [web setAlpha:0.002]; /* build320 收起淡出,hideLogin定格保活 */
                      if (!rmDawn) [glass setTransform:[self webCollapsedTransform:f]];
                      [glass setAlpha:0.002]; }
        completion:^(BOOL done) {
            if (gen != _webAnimGen || _webShown) return;
            /* build337 根因修复:先压alpha+清transform再hideLogin写框。
               旧版Muse先hideLogin在collapsed transform下setFrame,
               bounds反放大16.7倍(6933x9519)进程被杀。 */
            [web setAlpha:0.001];
            [web setTransform:daTransformMake(1, 0, 0)];
            [glass setTransform:daTransformMake(1, 0, 0)];
            [glass setAlpha:0.002];
            [glass setHidden:YES];            /* 玻璃底板随网页窗收起,不留残影 */
            [[web layer] setCornerRadius:0];
            [_bridge hideLogin]; /* 六家同序:清transform后定格后台 */
            [_bridge attachToContainer:[self view]];
            if (_webDirty337) { /* build337 展开期脏标记收起补刷 */
                _webDirty337 = NO;
                [self scheduleReload];
                if (_revealActive248) {
                    [NSObject cancelPreviousPerformRequestsWithTarget:self
                        selector:@selector(revealTick248) object:nil];
                    [self scheduleReveal346:0.05]; /* build346 单链 */
                }
            }
        }];
}
- (void)hostLayoutWebLayer:(CGRect)frame {
    _webFrame = frame;
    if (_webShown) {
        UIView *web = [_bridge webView];
        /* build336 六家布局刷新同框:宿主frame底边=H-bottomInset-4
           恒统一,Muse不再以锁定框覆盖(旧底边H-264压快捷栏且与
           五家不一致);锁定框同步宿主框,收起回后台同尺寸 */
        frame = [_bridge clampWebFrame337:frame]; /* build337 钳制 */
        [_bridge safeSetWebFrame337:frame clearTransform:NO]; /* build337 动画期bounds+center不反放大 */
        if ([_bridge isMuse318]) [_bridge museLockFrame318:frame];
        [web setHidden:NO];
        if (![_bridge isMuse318]) [web setAlpha:1]; /* build317 布局刷新展开态alpha恒1;build336 Muse展开动画期布局不抢写alpha1整页闪现,alpha归动画/完成定格/verify */
        /* build173 布局刷新不许把网页层压回表下/关交互 */
        [web setUserInteractionEnabled:YES];
        [[web scrollView] setScrollEnabled:YES];
        [self ensureWebGlassForWeb:web frame:frame]; /* build223 玻璃底板同框跟随 */
        [[self view] bringSubviewToFront:web];
    }
}
/* 左卡 */
- (NSArray *)conversations { return _bridge ? _bridge.conversations : [NSArray array]; }
- (NSArray *)sideItems { return _bridge ? _bridge.sideItems : [NSArray array]; }
- (void)hostRefreshLeft { [self activate]; [_bridge refreshConversations]; }
- (void)hostNewConversation {
    [self hostNewConversationSide484:NO];
}
- (void)hostNewSideChat484 {
    [self hostNewConversationSide484:YES];
}
- (void)hostNewConversationSide484:(BOOL)side484 {
    _newConvVerifiedAt481 = 0; /* build481 等本轮 verified 回读 */
    if (side484) _newSideChatVerifiedAt484 = 0;
    if (_vidMask || _vidPending || _vidBg333) { _isCurrent323 = NO; [self vidClosePopup]; } /* build333 切走同步关视频停后台,不刮旧会话 */
    [self armClearLatch313]; /* build313 新对话同闩锁:网页切新失败旧表不复活 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(flushCloseWindow) object:nil];
    [_closeWinMsgs release]; _closeWinMsgs = nil; [_closeWinCid release]; _closeWinCid = nil; /* build208 旧缓存不回放进新对话 */
    [self activate];
    _unreadArm336 = NO;
    [_unreadSeen336 release]; _unreadSeen336 = nil;
    [_unreadCid336 release]; _unreadCid336 = nil;
    [self clearHistGate335]; /* build335 新对话无历史可拉,不显下拉提示 */
    [self sendReset347]; [_pending removeAllObjects] /* build347 切/清对话清发送登记防旧槽串新会话 */; [_messages removeAllObjects]; [_expandedIds removeAllObjects]; [_thinkCollapsed337 removeAllObjects];
    _lastScrapedCount = 0; _nearBottom = YES; _windowStart = 0;
    _generating = NO; /* 新对话立即释放生成态,不等刮取纠正(六家同口径) */
    _liveText233 = NO; _sendAnim233 = NO; _liveLatch238 = NO; [DAMessageCell daParticleReset245]; [self clearReveal248]; [self clearStream251]; /* build248/251 */
    [self clearSigRing331]; /* build331 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshSoon) object:nil];
    [_bridge stopGenerating];
    _historyLoading = NO; /* build215 新对话/默认进入不加加载弹窗 */
    [self fullReload]; [self updateLoadingLabel]; [self updateBottomAnchor];
    if (side484) [_bridge newSideChat484];
    else [_bridge newConversation];
    [self status:(side484 ? @"新旁聊" : @"新对话") kind:0];
    [self notifyState];
}
- (void)hostSwitchConversation:(NSString *)cid {
    _newConvVerifiedAt481 = 0;
    _newSideChatVerifiedAt484 = 0;
    if (_vidMask || _vidPending || _vidBg333) { _isCurrent323 = NO; [self vidClosePopup]; } /* build333 切走同步关视频停后台,不刮旧会话 */
    [self liftClearLatch313:@"左卡主动加载历史"]; /* build313 主动加载与清除后自动复活区分 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(flushCloseWindow) object:nil];
    [_closeWinMsgs release]; _closeWinMsgs = nil; [_closeWinCid release]; _closeWinCid = nil; /* build208 切对话清旧关窗缓存防陈旧回放 */
    _forceFullReload = YES;
    _switchGraceUntil = [[NSDate date] timeIntervalSince1970] + 6.0; /* build200 */
    [self activate];
    [self sendReset347]; [_pending removeAllObjects] /* build347 切/清对话清发送登记防旧槽串新会话 */;
    _lastScrapedCount = -1; _nearBottom = YES;
    _generating = NO; /* 切对话释放旧生成态,新对话刮取再判定 */
    _liveText233 = NO; _sendAnim233 = NO; _liveLatch238 = NO; [DAMessageCell daParticleReset245]; [self clearReveal248]; [self clearStream251]; /* build248/251 */
    _windowStart = 0; [self clearSigRing331]; /* build331 */
    [_bridge switchConversation:cid];
    /* build200 网页切会话加载慢:多次强制刮取兜底,不只等桥内1秒那轮 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshSoon) object:nil];
    [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:1.2]; /* build225 补刮提前 */
    [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:3.0]; /* build225 关窗1.2s外补刮兜底 */
    _unreadArm336 = NO; /* build336 点历史/主聊天不武装未读,首刮建基线 */
    [self status:@"已同步" kind:0] /* build349 */; /* build335/336 历史对话/主聊天默认不加载,下拉才加载 */
    [_switchCid release]; _switchCid = [cid copy];
    /* build335 点主聊天/历史对话默认不加载历史:缓存只入模对账不先显,
       无缓存也不弹加载框;只给下拉刷新加载提示,下拉才分批显形。
       缓存按cid/pathname后缀匹配口径不变。 */
    /* build332 缓存键 provider|cid,后缀匹配只在自家前缀内防串台 */
    NSString *pfx332 = [NSString stringWithFormat:@"%@|", _provider.providerId];
    NSArray *cached = [cid length] ? [_convCache objectForKey:
        [pfx332 stringByAppendingString:cid]] : nil;
    if (cached && _convCacheAt346) { /* build346 过期缓存不入模,等刮回 */
        double at346 = [[_convCacheAt346 objectForKey:
            [pfx332 stringByAppendingString:cid]] doubleValue];
        if (at346 > 0 && [[NSDate date] timeIntervalSince1970] - at346 > 1800) {
            [_convCache removeObjectForKey:[pfx332 stringByAppendingString:cid]];
            [_convCacheAt346 removeObjectForKey:[pfx332 stringByAppendingString:cid]];
            [_convCacheOrder346 removeObject:[pfx332 stringByAppendingString:cid]];
            cached = nil;
        }
    }
    if (!cached && [cid length]) {
        for (NSString *k in [_convCache allKeys]) {
            if (![k hasPrefix:pfx332]) continue;
            NSString *kc332 = [k substringFromIndex:[pfx332 length]];
            if ([cid hasSuffix:kc332] || [kc332 hasSuffix:cid]) {
                cached = [_convCache objectForKey:k]; break;
            }
        }
    }
    [_messages removeAllObjects];
    if ([cached count]) {
        [_buffered251 release]; _buffered251 = [cached copy]; /* build251 缓存入容器对账 */
        daHostCrumb([[NSString stringWithFormat:@"build335 点对话缓存入模门控不先显 n=%lu", (unsigned long)[cached count]] UTF8String]);
    }
    _historyLoading = NO; /* build335 不弹对话记录加载中,不拦下拉 */
    [self armHistGate335:YES]; /* build336 历史对话六家门控,Muse主聊天muse-main同门控 */
    [self fullReload]; [self updateLoadingLabel]; [self pinBottom:NO];
    [self pumpCommit251];
    [self notifyState];
}
- (void)hostDeleteConversation:(NSString *)cid {
    /* build332 左卡删真实对话:后台队列逐个删与当前聊天并行,不阻塞
       刮取/发送;删当前对话则清模型开新对话不串旧消息 */
    BOOL isCur332 = [cid length] && _lastCid327 &&
        ([cid isEqualToString:_lastCid327] ||
         [_lastCid327 hasSuffix:cid] || [cid hasSuffix:_lastCid327]);
    if (isCur332) { /* build334 删当前先停生成清队列再后台删 */
        [_bridge cancelSendQueues334];
        [self sendReset347]; [_pending removeAllObjects] /* build347 切/清对话清发送登记防旧槽串新会话 */; [self clearReveal248]; [self clearStream251];
        _generating = NO;
    }
    [_bridge deleteConversation:cid]; /* 乐观消失:墓碑+左卡当场摘行 */
    if ([cid length]) { /* 后缀变体缓存全清防复活 */
        NSString *pfx334 = [NSString stringWithFormat:@"%@|", _provider.providerId];
        for (NSString *k in [[[_convCache allKeys] copy] autorelease]) {
            if (![k hasPrefix:pfx334]) continue;
            NSString *kc = [k substringFromIndex:[pfx334 length]];
            if ([kc isEqualToString:cid] || [kc hasSuffix:cid] || [cid hasSuffix:kc])
                [_convCache removeObjectForKey:k];
        }
    }
    if (isCur332) {
        [self performSelector:@selector(hostNewConversation)
                   withObject:nil afterDelay:0.6];
    }
    [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:1.2];
    [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:3.0];
}
- (void)hostDeleteAllConversations {
    [self activate];
    [_bridge cancelSendQueues334]; [self sendReset347]; [_pending removeAllObjects] /* build347 切/清对话清发送登记防旧槽串新会话 */;
    [self clearReveal248]; [self clearStream251]; _generating = NO; /* build334 */
    [self status:@"正在清除全部对话…" kind:1];
    [_bridge deleteAllConversations];
}
- (void)bridge:(DAWebBridge *)b clearAllProgress:(NSDictionary *)info {
    /* build422 info来自桥JS JSON,字段类型不可信:非字符串/数字强转后
       UTF8String/integerValue遇字典即未识别选择子崩溃 */
    id stateObj422 = [info objectForKey:@"state"];
    id msgObj422 = [info objectForKey:@"message"];
    NSString *state = [stateObj422 isKindOfClass:[NSString class]] ? stateObj422 : @"";
    NSString *msg = [msgObj422 isKindOfClass:[NSString class]] ? msgObj422 : nil;
    int st = [state isEqualToString:@"done"] ? 1 : ([state isEqualToString:@"partial"] ? 2 : 0);
    daHostClearAllProgress((int)_aiIdx,
        [[info objectForKey:@"done"] respondsToSelector:@selector(integerValue)] ? [[info objectForKey:@"done"] integerValue] : 0,
        [[info objectForKey:@"total"] respondsToSelector:@selector(integerValue)] ? [[info objectForKey:@"total"] integerValue] : 0,
        [[info objectForKey:@"remaining"] respondsToSelector:@selector(integerValue)] ? [[info objectForKey:@"remaining"] integerValue] : 0,
        [[info objectForKey:@"failed"] respondsToSelector:@selector(integerValue)] ? [[info objectForKey:@"failed"] integerValue] : 0,
        st, msg ? [msg UTF8String] : "");
    if (st) { if (st == 1) { NSString *pfx334 = [NSString stringWithFormat:@"%@|", _provider.providerId];
                  for (NSString *k in [[[_convCache allKeys] copy] autorelease])
                      if ([k hasPrefix:pfx334]) [_convCache removeObjectForKey:k]; }
              [self status:(msg ? msg : @"清除结束") kind:(st == 1 ? 2 : 3)];
              [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:0.8]; }
    else if ([msg length]) [self status:msg kind:1];
}
- (void)bridge:(DAWebBridge *)b deleteResult:(NSDictionary *)info {
    /* build334 删除失败只在左侧页面提示,不影响主界面;成功左卡刷新 */
    id okObj = [info objectForKey:@"ok"]; /* JS JSON 类型不可信 */
    BOOL ok = ([okObj isKindOfClass:[NSNumber class]] ||
               [okObj isKindOfClass:[NSString class]]) ? [okObj boolValue] : NO;
    id evObj334 = [info objectForKey:@"evidence"];
    NSString *ev = [evObj334 isKindOfClass:[NSString class]] ? evObj334 : @"";
    if (!ok) {
        NSString *note = [NSString stringWithFormat:@"删除失败%@",
            [ev length] ? [NSString stringWithFormat:@"：%@", ev] : @""];
        daHostLeftNote334((int)_aiIdx, [note UTF8String]);
        [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:0.8];
    } else {
        daHostLeftRefresh((int)_aiIdx);
    }
}
- (void)hostRenameConversation:(NSString *)cid title:(NSString *)title {
    [_bridge renameConversation:cid title:title];
    [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:1.0];
}
- (void)hostSearchConversations:(NSString *)keyword {
    [self activate];
    [_bridge searchConversations:keyword];
}
- (void)hostClickSideItem:(NSString *)key {
    if (_generating || [_pending count]) { /* build349 发送/生成优先,左功能延后 */
        [self performSelector:@selector(hostClickSideItem:) withObject:key afterDelay:2.0];
        return;
    }
    [self activate];
    [_bridge clickSideItem:key];
    [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:1.2];
    [self performSelector:@selector(hostRefreshLeft) withObject:nil afterDelay:1.2];
}
- (void)hostRenameCurrent:(NSString *)title {
    NSString *cid = _bridge ? _bridge.currentConversationId : nil;
    if (![cid length]) {
        NSArray *convs = [self conversations];
        for (NSUInteger i = 0; i < [convs count]; i++) {
            DAConversation *c = [convs objectAtIndex:i];
            if (c.active) { cid = c.convId; break; }
        }
    }
    if ([cid length] && [title length]) [self hostRenameConversation:cid title:title];
    else [self status:@"当前对话还没同步到，稍后再命名" kind:3];
}
- (void)hostClearLocal {
    if (_vidMask || _vidPending || _vidBg333) { _isCurrent323 = NO; [self vidClosePopup]; } /* build333 切走同步关视频停后台,不刮旧会话 */
    /* build313 清除=真正清空并开新对话:先登记闩锁禁表(清除前
       全部消息指纹),清本地模型/刮取基线/已见签名/reveal队列,
       再让后台网页开新对话(六桥点新对话钮,找不到导航home/
       newURL);网页切新失败时闩锁过滤旧表,只认清除后新条。
       账号历史不删,左卡仍可主动点开。旧版只清本地+基线置-1
       是旧历史整批复活+同文成对重复根因。 */
    [self armClearLatch313];
    [self activate];
    _unreadArm336 = NO;
    [_unreadSeen336 release]; _unreadSeen336 = nil;
    [_unreadCid336 release]; _unreadCid336 = nil;
    [self clearHistGate335]; /* build335 清除开新对话无历史提示 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(flushCloseWindow) object:nil];
    [_closeWinMsgs release]; _closeWinMsgs = nil; [_closeWinCid release]; _closeWinCid = nil;
    [self sendReset347]; [_pending removeAllObjects] /* build347 切/清对话清发送登记防旧槽串新会话 */; [_messages removeAllObjects]; [_expandedIds removeAllObjects]; [_thinkCollapsed337 removeAllObjects];
    _lastScrapedCount = 0; _generating = NO; _windowStart = 0; _historyLoading = NO;
    [self clearSigRing331]; /* build331 */
    [_switchCid release]; _switchCid = nil;
    _liveText233 = NO; _sendAnim233 = NO; _liveLatch238 = NO; [DAMessageCell daParticleReset245]; [self clearReveal248]; [self clearStream251]; /* build248/251 */
    [self fullReload]; [self updateLoadingLabel]; [self updateBottomAnchor];
    [_bridge stopGenerating];
    [_bridge newConversation]; /* build313 网页切新对话,六家统一 */
    [self status:@"已清除并开新对话（账号对话未删）" kind:0];
    daHostCrumb("build313 清除对话本地清+网页开新+闩锁");
    [self notifyState];
}
- (void)hostRefresh {
    [self activate];
    [_bridge refreshConversations];
    [_bridge scrapeMessages];
}
- (void)hostEvalJS:(NSString *)js completion:(void (^)(id, id))cb {
    [self activate];
    [_bridge evalJS:js completion:cb];
}
- (void)hostPlayBlob {
    for (NSInteger i = (NSInteger)[_messages count] - 1; i >= 0; i--) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        for (NSUInteger a = 0; a < [m.attachments count]; a++) {
            NSDictionary *d = [m.attachments objectAtIndex:a];
            if (![d isKindOfClass:[NSDictionary class]]) continue;
            if ([[[d objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [d objectForKey:@"kind"] : @"" isEqualToString:@"video"] &&
                ([[d objectForKey:@"blob"] boolValue] ||
                 ![[[d objectForKey:@"url"] isKindOfClass:[NSString class]] ? [d objectForKey:@"url"] : @"" length])) {
                _vidBg333 = YES; /* build333 后台video已点开待同步关 */
                [_bridge playMessageAtIndex:i];
                return;
            }
        }
    }
    [self status:@"没有可播放的 blob 视频" kind:3];
}
/* build433 网页层抖音卡(封面+分享链,无真流)点按入口:按链
   找本会话对应视频条,交桥点后台卡提取真流,回传走既有
   bridge:videoStream: 弹窗播;找不到条但有分享链直接弹窗
   网页兜底,不再报地址未就绪。 */
- (void)hostPlayVideoLink:(NSString *)link name:(NSString *)name {
    [self hostPlayVideoLink:link name:name cover:@""];
}
- (void)hostPlayVideoLink:(NSString *)link name:(NSString *)name
                    cover:(NSString *)cover {
    [self activate];
    [_vidLink release]; _vidLink = [link retain];
    [_vidName release];
    _vidName = [([name length] ? name : @"抖音视频") retain];
    NSString *coverPath = [[cover componentsSeparatedByString:@"?"]
        firstObject] ?: @"";
    for (NSInteger i = (NSInteger)[_messages count] - 1; i >= 0; i--) {
        DAMessage *m = [_messages objectAtIndex:(NSUInteger)i];
        for (NSUInteger a = 0; a < [m.attachments count]; a++) {
            NSDictionary *d = [m.attachments objectAtIndex:a];
            if (![d isKindOfClass:[NSDictionary class]]) continue;
            NSString *kind = [[d objectForKey:@"kind"]
                isKindOfClass:[NSString class]] ? [d objectForKey:@"kind"] : @"";
            if (![kind isEqualToString:@"video"]) continue;
            NSString *al = [[d objectForKey:@"link"]
                isKindOfClass:[NSString class]] ? [d objectForKey:@"link"] : @"";
            NSString *au = [[d objectForKey:@"url"]
                isKindOfClass:[NSString class]] ? [d objectForKey:@"url"] : @"";
            NSString *an = [[d objectForKey:@"name"]
                isKindOfClass:[NSString class]] ? [d objectForKey:@"name"] : @"";
            NSString *ac = [[d objectForKey:@"cover"]
                isKindOfClass:[NSString class]] ? [d objectForKey:@"cover"] : @"";
            NSString *acPath = [[ac componentsSeparatedByString:@"?"]
                firstObject] ?: @"";
            /* 448 三卡同名「抖音视频」且 link 全空:名字绝不压过
               封面身份,否则同消息第一附件恒命中。封面/链在场
               只认精确命中;无身份才认非通用名/blob 兜底。 */
            BOOL exact448 = ([link length] &&
                    [al isEqualToString:link]) ||
                ([coverPath length] &&
                    [acPath isEqualToString:coverPath]);
            BOOL hit = exact448 ||
                (![link length] && ![coverPath length] &&
                 (([name length] &&
                   ![name isEqualToString:@"抖音视频"] &&
                   ![name isEqualToString:@"视频"] &&
                   [an isEqualToString:name]) ||
                  (![au length] &&
                   [[d objectForKey:@"blob"] boolValue])));
            if (!hit) continue;
            if (![_vidLink length] && [al length]) {
                [_vidLink release]; _vidLink = [al retain];
            }
            if (![cover length] && [ac length]) cover = ac;
            _vidPending = YES;
            _vidBg333 = YES;
            [self status:@"正在打开视频…" kind:1];
            [_bridge playMessageAtIndex:i link:_vidLink
                                   name:_vidName cover:cover];
            [NSObject cancelPreviousPerformRequestsWithTarget:self
                selector:@selector(vidFallbackPopup) object:nil];
            [self performSelector:@selector(vidFallbackPopup)
                       withObject:nil afterDelay:14.0];
            return;
        }
    }
    /* 本地条目对不上也交桥按封面/标题全页补抓,不直接报没就绪 */
    _vidPending = YES;
    _vidBg333 = YES;
    [self status:@"正在打开视频…" kind:1];
    [_bridge playMessageAtIndex:-1 link:_vidLink
                           name:_vidName cover:cover];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(vidFallbackPopup) object:nil];
    [self performSelector:@selector(vidFallbackPopup)
               withObject:nil afterDelay:14.0];
}
- (void)hostSaveState { [self notifyState]; }
- (void)refreshSoon { [_bridge scrapeMessages]; }
- (void)armGenTick316 {
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(genTick316) object:nil];
    if (_generating)
        [self performSelector:@selector(genTick316) withObject:nil afterDelay:1.0];
}
- (void)genTick316 { /* build316 思考秒数真实走:生成中每秒刷状态,
    回复到达gen=false即停,状态回已登录不残留思考中 */
    if (!_generating) return;
    /* build337 思考计时:状态走秒+末条思考钮秒数/行高跟随刷新;
       网页展开期只记脏不刷表(收起补刷) */
    NSInteger secs337 = [self thinkSecs337];
    if (secs337 > 0)
        [self status:[NSString stringWithFormat:@"思考中… %lds", (long)secs337] kind:1];
    DAMessage *last337 = [_messages lastObject];
    if (last337 && [last337.thinking length] &&
        ![last337.role isEqualToString:@"user"]) {
        last337.thinkSecs337 = secs337;
        if (_webShown) _webDirty337 = YES;
        else [self scheduleReload];
    }
    [self notifyState];
    [self armGenTick316];
}
- (void)genWatch281 { /* build317 Muse收消息看门狗:生成中12s无新内容
    =刮取链路断了,先强刮补收;再12s仍无释放生成态(不卡36秒)
    (左圆■/发送中不永久卡死),回复迟到仍可正常入表。流式期回调
    不断刷新_lastMsgAt281,长生成不误杀。仅Claude(aiIdx0)。 */
    _genWatchArmed320 = NO;
    if (![self isMuseProvider474] || !_generating) { _genWatch281 = 0; return; }
    double idle281 = [[NSDate date] timeIntervalSince1970] - _lastMsgAt281;
    if (idle281 < 11.0) { /* build317 */
        _genWatchArmed320 = YES;
        [self performSelector:@selector(genWatch281) withObject:nil
                   afterDelay:12.0 - idle281]; /* build317 */
        return;
    }
    _genWatch281++;
    daHostCrumb([[NSString stringWithFormat:
        @"build281 Muse生成看门狗 idle=%.0fs round=%d", idle281, _genWatch281] UTF8String]);
    [_bridge scrapeMessages];
    if (_genWatch281 < 2)
        [self status:@"同步较慢，仍在接收…" kind:1]; /* build316 超时短词不无限思考中 */
    if (_genWatch281 >= 2) {
        _genWatch281 = 0; _generating = NO;
        [self status:@"已登录" kind:2];
        [self notifyState];
        daHostCrumb("build281 Muse生成看门狗释放生成态");
        return;
    }
    _genWatchArmed320 = YES;
    [self performSelector:@selector(genWatch281) withObject:nil afterDelay:12.0]; /* build317 */
}
/* build323 Muse收不到死循环定案(322日志:探针通但桥心跳/evaluate收
   一条没有):旧轮询只在didUpdateMessages里按gen/pending启动,桥post
   不通永不回调,轮询永不启动;发送路performSelector延后也不可靠。
   改无条件常驻:Muse为当前AI即NSTimer(common modes)每1.5s
   evaluate刮一轮,切走停、切回启,发送瞬间本地置生成态+立即刮。
   不依赖桥post/generating/pending任一条件。 */
- (void)startClaudePoll323 {
    if (![self isMuseProvider474] || !_isCurrent323 || _claudePollTimer323) return;
    _claudePollTimer323 = [[objc_getClass("NSTimer") timerWithTimeInterval:1.5 target:self
        selector:@selector(musePoll320) userInfo:nil repeats:YES] retain];
    [[objc_getClass("NSRunLoop") mainRunLoop] addTimer:_claudePollTimer323
                              forMode:NSRunLoopCommonModes];
    daHostCrumb("build323 Muse常驻轮询启动 1.5s evaluate");
    [_bridge scrapeMessages]; /* 切入/发送立即一轮不等1.5s */
}
- (void)stopClaudePoll323 {
    if (!_claudePollTimer323) return;
    [_claudePollTimer323 invalidate]; [_claudePollTimer323 release];
    _claudePollTimer323 = nil;
    daHostCrumb("build323 Muse常驻轮询停止 切走");
}
- (void)armMusePoll320 { [self startClaudePoll323]; }
- (void)musePoll320 {
    if (![self isMuseProvider474] || !_isCurrent323) { [self stopClaudePoll323]; return; }
    /* perf470 隐藏/后台停刮:App非活跃时evaluate只耗电抢帧,回前台
       由生命周期/切页路补刮;生成中进后台靠后台任务+回前台对账 */
    if ([[UIApplication sharedApplication] applicationState] !=
        UIApplicationStateActive) return;
    [self log331:@"musepoll" sig:_bridge ? @"bridge" : @"nil"
            line:[NSString stringWithFormat:
          @"build324 Muse轮询timer活着 bridge=%@", _bridge ? @"有" : @"nil"]];
    /* build331 心跳节流:同状态只记一次,evaluate心跳在接口层 */
    /* build435 空闲降频:生成中/发送在途1.5s;空闲先3s一刮,
       持续空闲退到7.5s一刮(桥observer+post路仍实时报变化,
       本轮询只作evaluate兜底,不恒抢页面主线程)。任一生成/
       在途发送立即回1.5s。 */
    /* build482 空闲计数按窗口实例:旧 static 被主聊+第二账号+
       六角色窗共享,八个 timer 同拍刮 DOM 抢帧;生成中仍 1.5s。 */
    if (_generating || [self pendingActiveCount347] > 0) {
        _idleTicks482 = 0;
    } else {
        _idleTicks482++;
        int every435 = _idleTicks482 <= 4 ? 2 : 10;
        if (_idleTicks482 % every435) return;
    }
    [_bridge scrapeMessages]; /* build323 无条件刮,空表也记心跳计数 */
}

/* cell delegate */
- (NSInteger)indexOfCell:(DAMessageCell *)cell {
    NSIndexPath *ip = [_table indexPathForCell:cell];
    return ip ? _windowStart + [ip row] : -1;
}
- (void)alert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title
        message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [(UIViewController *)daHostRootVC() presentViewController:a animated:YES completion:nil];
}
- (BOOL)cellDidTapCopy:(DAMessageCell *)cell { /* build331 成功才flash */
    NSString *txt = cell.model.content ? cell.model.content : @"";
    if (![txt length]) { [self alert:@"复制失败" msg:@"这条消息没有可复制的文字。"]; return NO; }
    [[UIPasteboard generalPasteboard] setString:txt];
    BOOL okCopy = [[[UIPasteboard generalPasteboard] string] isEqualToString:txt];
    [self status:okCopy ? @"已复制" : @"复制失败" kind:okCopy ? 0 : 3];
    if (!okCopy) [self alert:@"复制失败" msg:@"剪贴板写入后回读不一致，请重试。"];
    return okCopy;
}
- (void)cellDidTapRegenerate:(DAMessageCell *)cell {
    NSInteger idx = [self indexOfCell:cell];
    NSInteger aIdx = -1, seen = -1;
    for (NSUInteger i = 0; i < [_messages count]; i++) {
        DAMessage *m = [_messages objectAtIndex:i];
        if (![m.role isEqualToString:@"user"]) { seen++; if ((NSInteger)i == idx) { aIdx = seen; break; } }
    }
    if (aIdx < 0) { [self alert:@"重新生成失败" msg:@"没定位到这条回复在网页版的位置，请下拉刷新后再点。"]; return; }
    [_bridge regenerateAtIndex:aIdx];
    _unreadArm336 = YES; /* build336 重新生成武装未读 */
    [_unreadCounted336 release]; _unreadCounted336 = nil;
    [self status:@"正在重新生成…" kind:1];
}
- (void)cellDidTapLike:(DAMessageCell *)cell dislike:(BOOL)dislike {
    NSInteger idx = [self indexOfCell:cell];
    NSInteger aIdx = -1, seen = -1;
    for (NSUInteger i = 0; i < [_messages count]; i++) {
        DAMessage *m = [_messages objectAtIndex:i];
        if (![m.role isEqualToString:@"user"]) { seen++; if ((NSInteger)i == idx) { aIdx = seen; break; } }
    }
    if (aIdx < 0) { [self alert:(dislike ? @"踩失败" : @"赞失败") msg:@"没定位到这条回复在网页版的位置，请下拉刷新后再点。"]; return; }
    /* build178 点踩先弹原生玻璃反馈窗(已踩再点=取消踩,直达网页);
       赞直达。提交才驱动网页反馈控件。 */
    if (dislike && !cell.model.disliked) { [self showDislikeFeedback:aIdx]; return; }
    [_bridge likeMessageAtIndex:aIdx dislike:dislike];
    [self status:(dislike ? @"已踩，同步网页版…" : @"已赞，同步网页版…") kind:0];
    [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:0.8];
}
/* build178 点踩反馈:原生液态玻璃弹窗(样式同网页反馈窗:标题/类目胶囊/
   输入框/取消/提交),提交才驱动网页反馈控件,网页弹窗不透原生界面 */
- (void)fbDismiss {
    [[NSNotificationCenter defaultCenter] removeObserver:self name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:UIKeyboardWillHideNotification object:nil];
    if (_fbOverlay) {
        UIView *ov = _fbOverlay; _fbOverlay = nil; _fbCard = nil; _fbText = nil; _fbPlaceholder = nil;
        /* DawnUI 关闭 dawn-exit 加速淡出,完成才移除不穿透 */
        [UIView animateWithDuration:0.28 delay:0 options:(1 << 16)
            animations:^{ [ov setAlpha:0]; }
            completion:^(BOOL fin) { [ov removeFromSuperview]; [ov release]; }];
    }
    [_fbChips release]; _fbChips = nil;
    [_fbCategory release]; _fbCategory = nil;
}
- (void)fbKeyboard:(NSNotification *)n {
    if (!_fbCard || !_fbOverlay) return;
    CGRect kb = [[[n userInfo] objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect ob = [_fbOverlay bounds];
    CGFloat cardH = [_fbCard frame].size.height;
    CGFloat cy = ob.size.height / 2 - 30;
    if ([[n name] isEqualToString:UIKeyboardWillShowNotification]) {
        CGFloat top = kb.origin.y - cardH - 16;
        if (top + cardH / 2 < cy) cy = top + cardH / 2;
    }
    [UIView animateWithDuration:0.25 animations:^{ [_fbCard setCenter:CGPointMake(ob.size.width / 2, cy)]; }];
}
- (void)fbChipTap:(UIButton *)b {
    NSString *t = [b titleForState:UIControlStateNormal];
    /* build331 先比较后release:原先release后读_fbCategory=UAF */
    BOOL same331 = [_fbCategory isEqualToString:t];
    [_fbCategory release];
    _fbCategory = same331 ? nil : [t retain];
    for (NSUInteger ci = 0; ci < [_fbChips count]; ci++) { UIButton *c = [_fbChips objectAtIndex:ci];
        BOOL on = [[c titleForState:UIControlStateNormal] isEqualToString:_fbCategory];
        [c setBackgroundColor:on ? [UIColor colorWithRed:0.15 green:0.45 blue:1 alpha:1]
                                 : [UIColor clearColor]];
        [c setTitleColor:on ? [UIColor whiteColor] : [UIColor labelColor] forState:UIControlStateNormal];
    }
}
- (void)fbCancel { [self fbDismiss]; }
- (void)fbSubmit {
    NSString *cat = _fbCategory ? [[_fbCategory retain] autorelease] : @"";
    NSString *txt = _fbText ? [[_fbText text] copy] : @"";
    NSInteger idx = _fbIndex;
    [self fbDismiss];
    [_bridge dislikeFeedbackAtIndex:idx category:cat text:txt];
    [txt release];
    [self status:@"反馈已提交" kind:2];
    [self performSelector:@selector(refreshSoon) withObject:nil afterDelay:1.2];
}
- (void)textViewDidChange:(UITextView *)tv {
    if (tv == _fbText) [_fbPlaceholder setHidden:[[tv text] length] > 0];
}
- (void)showDislikeFeedback:(NSInteger)aIdx {
    [self fbDismiss];
    _fbIndex = aIdx;
    UIView *root = [(UIViewController *)daHostRootVC() view];
    if (!root) root = [self view];
    CGRect rb = [root bounds];
    _fbOverlay = [[UIView alloc] initWithFrame:rb];
    [_fbOverlay setBackgroundColor:[UIColor colorWithRed:0 green:0 blue:0 alpha:0.35]];
    [_fbOverlay setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    CGFloat w = rb.size.width - 48; if (w > 380) w = 380;
    CGFloat h = 372;
    _fbCard = [[UIView alloc] initWithFrame:CGRectMake((rb.size.width - w) / 2, (rb.size.height - h) / 2 - 30, w, h)];
    daHostApplyGlass(_fbCard, 28);
    [_fbCard setClipsToBounds:YES];
    [_fbOverlay addSubview:_fbCard]; [_fbCard release];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(24, 22, w - 48, 30)];
    [title setText:@"反馈"]; [title setFont:[UIFont systemFontOfSize:21 weight:0.35]];
    [title setTextColor:[UIColor labelColor]];
    [_fbCard addSubview:title]; [title release];
    NSArray *cats = [NSArray arrayWithObjects:@"有害/不安全", @"虚假信息", @"没有帮助", @"其他", nil];
    _fbChips = [[NSMutableArray alloc] init];
    CGFloat x = 24, y = 66;
    for (NSUInteger cati = 0; cati < [cats count]; cati++) { NSString *c = [cats objectAtIndex:cati];
        CGFloat cw = [c length] * 15.5 + 34; if (cw < 64) cw = 64;
        if (x + cw > w - 20) { x = 24; y += 48; }
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        [b setFrame:CGRectMake(x, y, cw, 38)];
        [b setTitle:c forState:UIControlStateNormal];
        [[b titleLabel] setFont:[UIFont systemFontOfSize:15]];
        [b setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
        [[b layer] setCornerRadius:19]; [[b layer] setBorderWidth:1];
        [[b layer] setBorderColor:[[UIColor colorWithRed:0.6 green:0.6 blue:0.65 alpha:0.45] CGColor]];
        [b addTarget:self action:@selector(fbChipTap:) forControlEvents:UIControlEventTouchUpInside];
        [_fbCard addSubview:b]; [_fbChips addObject:b];
        x += cw + 10;
    }
    CGFloat ty = y + 56;
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(24, ty, w - 48, 132)];
    [[box layer] setCornerRadius:18]; [[box layer] setBorderWidth:1];
    [[box layer] setBorderColor:[[UIColor colorWithRed:0.6 green:0.6 blue:0.65 alpha:0.45] CGColor]];
    [_fbCard addSubview:box]; [box release];
    _fbText = [[UITextView alloc] initWithFrame:CGRectMake(34, ty + 8, w - 68, 116)];
    [_fbText setInputAccessoryView:nil]; /* build314 原生直创输入框accessory恒nil,不挂^v勾条 */
    [[_fbText inputAssistantItem] setLeadingBarButtonGroups:[NSArray array]];
    [[_fbText inputAssistantItem] setTrailingBarButtonGroups:[NSArray array]];
    [_fbText setFont:[UIFont systemFontOfSize:16]];
    [_fbText setTextColor:[UIColor labelColor]];
    [_fbText setBackgroundColor:[UIColor clearColor]];
    [_fbText setDelegate:(id)self];
    [_fbCard addSubview:_fbText]; [_fbText release];
    _fbPlaceholder = [[UILabel alloc] initWithFrame:CGRectMake(40, ty + 16, w - 80, 56)];
    [_fbPlaceholder setText:@"我们想知道你对此回答不满意的原因，你认为更好的回答是什么？"];
    [_fbPlaceholder setFont:[UIFont systemFontOfSize:16]];
    [_fbPlaceholder setTextColor:[UIColor secondaryLabelColor]];
    [_fbPlaceholder setNumberOfLines:0];
    [_fbCard addSubview:_fbPlaceholder]; [_fbPlaceholder release];
    CGFloat by = h - 68;
    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeCustom];
    [cancel setFrame:CGRectMake(w - 24 - 92 - 96, by, 92, 46)];
    [cancel setTitle:@"取消" forState:UIControlStateNormal];
    [[cancel titleLabel] setFont:[UIFont systemFontOfSize:16]];
    [cancel setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    [[cancel layer] setCornerRadius:23]; [[cancel layer] setBorderWidth:1];
    [[cancel layer] setBorderColor:[[UIColor colorWithRed:0.6 green:0.6 blue:0.65 alpha:0.45] CGColor]];
    [cancel addTarget:self action:@selector(fbCancel) forControlEvents:UIControlEventTouchUpInside];
    [_fbCard addSubview:cancel];
    UIButton *submit = [UIButton buttonWithType:UIButtonTypeCustom];
    [submit setFrame:CGRectMake(w - 24 - 92, by, 92, 46)];
    [submit setTitle:@"提交" forState:UIControlStateNormal];
    [[submit titleLabel] setFont:[UIFont systemFontOfSize:16 weight:0.3]];
    [submit setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [submit setBackgroundColor:[UIColor colorWithRed:0.15 green:0.45 blue:1 alpha:1]];
    [[submit layer] setCornerRadius:23];
    [submit addTarget:self action:@selector(fbSubmit) forControlEvents:UIControlEventTouchUpInside];
    [_fbCard addSubview:submit];
    [root addSubview:_fbOverlay];
    /* build347 观察者去重:反馈窗反复打开旧版叠加注册,键盘通知
       一次回调跑多遍;先摘后挂恒一份 */
    [[NSNotificationCenter defaultCenter] removeObserver:self
        name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] removeObserver:self
        name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(fbKeyboard:)
        name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(fbKeyboard:)
        name:UIKeyboardWillHideNotification object:nil];
    [_fbOverlay setAlpha:0];
    BOOL rmDawn = UIAccessibilityIsReduceMotionEnabled();
    CGAffineTransform tr = rmDawn ? daTransformMake(1, 0, 0)
                                  : daTransformMake(0.92, 0, 12);
    [_fbCard setTransform:tr];
    /* DawnUI 弹窗展开弹簧 damping 0.68;RM 只淡。卡圆角裁切恒定 */
    [UIView animateWithDuration:rmDawn ? 0.18 : 0.42 delay:0
        usingSpringWithDamping:rmDawn ? 1.0 : 0.68
        initialSpringVelocity:0.35 options:(1 << 1) animations:^{
        [_fbOverlay setAlpha:1];
        [_fbCard setTransform:daTransformMake(1, 0, 0)];
    } completion:nil];
}

- (void)cellDidTapEdit:(DAMessageCell *)cell {
    NSInteger idx = [self indexOfCell:cell];
    NSInteger uIdx = -1, seen = -1;
    for (NSUInteger i = 0; i < [_messages count]; i++) {
        DAMessage *m = [_messages objectAtIndex:i];
        if ([m.role isEqualToString:@"user"] && !m.pending) { seen++; if ((NSInteger)i == idx) { uIdx = seen; break; } }
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"编辑重发" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) { [tf setText:cell.model.content]; [tf setInputAccessoryView:nil]; /* build314 编辑重发框无表单条 */ }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    DAChatViewController *me = self;
    [a addAction:[UIAlertAction actionWithTitle:@"发送" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        UITextField *tf = [[a textFields] firstObject];
        if ([[tf text] length] && uIdx >= 0) {
            me->_unreadArm336 = YES; /* build336 编辑重发武装未读 */
            [me->_unreadCounted336 release]; me->_unreadCounted336 = nil;
            [me->_bridge editResendAtIndex:uIdx text:[tf text]];
        }
    }]];
    [(UIViewController *)daHostRootVC() presentViewController:a animated:YES completion:nil];
}
- (void)cellDidToggleThinking:(DAMessageCell *)cell {
    NSString *mid = cell.model.messageId;
    if (![mid length]) return; /* build337 空id不入set防崩 */
    /* build337 自动展开态点收起记collapsed,生成中不被顶开 */
    NSInteger row337 = [self indexOfCell:cell];
    if ([self thinkExpanded337:cell.model row:row337]) {
        [_expandedIds removeObject:mid];
        [_thinkCollapsed337 addObject:mid];
    } else {
        [_expandedIds addObject:mid];
        [_thinkCollapsed337 removeObject:mid];
    }
    [self fullReload];
}
- (void)cellDidTapRetry:(DAMessageCell *)cell {
    DAMessage *m = cell.model;
    if (!m || !m.sendFailed) return;
    /* build346 重试幂等:原条其实已刮回/有回执时只确认不重发,
       防网页里真重复一条+原生双气泡 */
    if ([self sendEvidenceFor:m]) {
        [self sendSettle347:m]; /* build347 */
        [self scheduleReload]; [self notifyState];
        daHostCrumb("build346 重试拦截 原条已确认不重发");
        return;
    }
    if ([self sendState347:m] == 1) return; /* build347 已在途不二次转发 */
    if (![self retryTurnValid431:m]) {
        daHostCrumb("build431 重试拦截 轮次/会话已变不重发");
        return;
    }
    BOOL retryOk431 = YES;
    NSArray *retryFiles431 = [self retryFiles431:m ok:&retryOk431];
    if (!retryOk431) {
        [self status:@"附件已不在本机，无法带附件重试" kind:3];
        daHostCrumb("build431 重试拦截 附件重建失败不降级纯文本");
        return;
    }
    m.baseline = _lastScrapedCount >= 0 &&
        _lastScrapedCount < (NSInteger)[_messages count]
        ? _lastScrapedCount : (NSInteger)[_messages count]; /* build346 */
    if (![_pending containsObject:m]) [_pending addObject:m]; /* build347 重试条回登记表 */
    [self sendRegister347:m]; /* build347 重发重新等证据+新FIFO槽+计数清零 */
    _unreadArm336 = YES; /* build336 重发武装未读 */
    [_unreadCounted336 release]; _unreadCounted336 = nil;
    _generating = YES;
    [self status:@"重新发送中…" kind:1];
    [self notifyState];
    [self fullReload];
    NSString *tid443 = [self turnIdForMid443:m.messageId];
    if (![tid443 length])
        tid443 = [NSString stringWithFormat:@"vc443-%ld-%lu",
                  (long)_aiIdx, (unsigned long)(++_sendSeq)];
    [self turnRegister443:tid443 mid:m.messageId];
    _sendBase443 = [[NSDate date] timeIntervalSince1970];
    if ([retryFiles431 count])
        [_bridge sendText:m.content files:retryFiles431 turnId:tid443];
    else [_bridge sendText:m.content retry:YES turnId:tid443];
    [self cancelWatchdog347:m.messageId]; /* build347 单链 */
    [self performSelector:@selector(sendWatchdog:) withObject:m.messageId afterDelay:12.0];
}
- (void)cellDidTapSource:(NSString *)url {
    if ([url length]) daHostOpenLink([url UTF8String]); /* build181 弹窗浏览器 */
}
/* build182 N个网页胶囊:已有全量(站点/摘要)直接弹窗,否则桥点开
   网页来源面板一次性全刮回再弹窗 */
- (void)showSourcesPopup:(NSArray *)sources {
    int n = (int)[sources count]; if (n > 40) n = 40;
    if (n <= 0) { [self status:@"来源没刮到" kind:3]; return; }
    const char **ti = malloc(sizeof(char*) * n), **si = malloc(sizeof(char*) * n);
    const char **da = malloc(sizeof(char*) * n), **sn = malloc(sizeof(char*) * n);
    const char **ur = malloc(sizeof(char*) * n);
    for (int i = 0; i < n; i++) {
        DASource *s = [sources objectAtIndex:(NSUInteger)i];
        ti[i] = [s.title UTF8String] ?: ""; si[i] = [s.site UTF8String] ?: "";
        da[i] = [s.date UTF8String] ?: ""; sn[i] = [s.snippet UTF8String] ?: "";
        ur[i] = [s.url UTF8String] ?: "";
    }
    daHostSourcesPopup(ti, si, da, sn, ur, n);
    free(ti); free(si); free(da); free(sn); free(ur);
}
- (void)cellDidTapSources:(DAMessageCell *)cell {
    DAMessage *m = cell.model;
    BOOL rich = NO;
    for (NSUInteger i = 0; i < [m.sources count]; i++) {
        DASource *s = [m.sources objectAtIndex:i];
        if ([s.snippet length] || [s.date length]) { rich = YES; break; }
    }
    if (rich) { [self showSourcesPopup:m.sources]; return; }
    [self status:@"正在打开来源…" kind:1];
    [_bridge fetchSourcesAtIndex:[self indexOfCell:cell]];
}
- (void)bridge:(DAWebBridge *)b sourcesDetail:(NSArray *)sources atIndex:(NSInteger)idx {
    (void)b;
    DAMessage *m = (idx >= 0 && idx < (NSInteger)[_messages count])
        ? [_messages objectAtIndex:(NSUInteger)idx] : nil;
    if ([sources count]) {
        if (m) m.sources = sources;
        [self showSourcesPopup:sources];
    } else if (m && [m.sources count]) {
        [self showSourcesPopup:m.sources]; /* 面板没刮到:已有来源兜底,不假装全量 */
    } else [self status:@"来源没刮到" kind:3];
}
- (void)cellDidTapLink:(NSString *)url {
    if ([url length]) daHostOpenLink([url UTF8String]); /* build181 弹窗浏览器 */
}
- (void)cellDidTapAttachment:(DAMessageCell *)cell atIndex:(NSInteger)attIdx {
    DAMessage *m = cell.model;
    NSUInteger n = [m.attachments count];
    if (!n) return;
    if (attIdx < 0 || attIdx >= (NSInteger)n) attIdx = 0;
    NSDictionary *a = [m.attachments objectAtIndex:(NSUInteger)attIdx];
    if (![a isKindOfClass:[NSDictionary class]]) return;
    NSString *kind = [[a objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [a objectForKey:@"kind"] : @"";
    NSString *url = [[a objectForKey:@"url"] isKindOfClass:[NSString class]] ? [a objectForKey:@"url"] : @""; /* build208 */
    BOOL blob = [[a objectForKey:@"blob"] boolValue];
    NSInteger idx = [self indexOfCell:cell];
    if ([kind isEqualToString:@"image"] && (blob || ![url length])) {
        NSString *link460 = [[a objectForKey:@"link"]
            isKindOfClass:[NSString class]] ? [a objectForKey:@"link"] : @"";
        BOOL over460 = [[a objectForKey:@"oversized"] boolValue];
        if ([link460 hasPrefix:@"http"]) {
            /* 大图超内嵌上限:宿主下载原图,不假报转换中 */
            [self status:@"图片太大，正在下载原图预览" kind:1];
            const char *u460 = [link460 UTF8String];
            const char *n460 =
                [[a objectForKey:@"name"] isKindOfClass:[NSString class]]
                    ? [[a objectForKey:@"name"] UTF8String] : "图片";
            int k460 = 1;
            daHostPreviewGroup(&u460, &n460, &k460, 1, 0,
                               (int)_aiIdx, (int)idx);
            return;
        }
        [self status:(over460
            ? @"图片太大，没法内嵌预览，可在网页版打开下载"
            : @"图片转换中，稍后再点预览") kind:3];
        return;
    }
    if ([kind isEqualToString:@"video"]) {
        /* build211 控件弹窗播放,不展开网页版:有真流直接弹窗AVPlayer,
           无真流桥内点卡提取真流回传再弹窗,超时/link兜底弹窗网页 */
        NSString *link = [[a objectForKey:@"link"] isKindOfClass:[NSString class]] ? [a objectForKey:@"link"] : @"";
        NSString *nm = [[a objectForKey:@"name"] isKindOfClass:[NSString class]] ? [a objectForKey:@"name"] : @"视频";
        [_vidLink release]; _vidLink = [link retain];
        [_vidName release]; _vidName = [nm retain];
        if (!blob && [url length]) {
            /* build213 用户令:旧预览控件整段移植,视频走宿主旧控件整组
               (标题/红X/进度条/上一张下一张/暂停全屏下载),不用新弹窗;
               落到下方 daHostPreviewGroup 整组传入 */
            goto da_group_preview;
        }
        _vidPending = YES;
        [self status:@"正在打开视频弹窗…" kind:1];
        _vidBg333 = YES; /* build333 后台video已点开待同步关 */
        [_bridge playMessageAtIndex:idx link:link name:nm
                                   cover:([[a objectForKey:@"cover"]
                                       isKindOfClass:[NSString class]]
                                       ? [a objectForKey:@"cover"] : @"")];
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(vidFallbackPopup) object:nil];
        [self performSelector:@selector(vidFallbackPopup) withObject:nil afterDelay:14.0];
        return;
    }
da_group_preview:
    if (![url length]) { [self status:@"该附件没有可打开的地址" kind:3]; return; }
    /* 整组传入宿主预览:同条消息附件逐个可点、组内翻页 */
    NSUInteger cap = n > 24 ? 24 : n;
    const char **urls = (const char **)calloc(cap, sizeof(char *));
    const char **names = (const char **)calloc(cap, sizeof(char *));
    int *kinds = (int *)calloc(cap, sizeof(int));
    NSMutableArray *keep = [NSMutableArray array];
    for (NSUInteger i = 0; i < cap; i++) {
        NSDictionary *d = [m.attachments objectAtIndex:i];
        if (![d isKindOfClass:[NSDictionary class]]) d = [NSDictionary dictionary];
        NSString *u = [d objectForKey:@"url"];
        NSString *nm = [d objectForKey:@"name"];
        NSString *k = [[d objectForKey:@"kind"] isKindOfClass:[NSString class]] ? [d objectForKey:@"kind"] : @"";
        if (![u isKindOfClass:[NSString class]]) u = @"";
        if (![nm isKindOfClass:[NSString class]] || ![nm length])
            nm = [k isEqualToString:@"video"] ? @"视频"
               : [k isEqualToString:@"image"] ? @"图片" : @"附件";
        [keep addObject:u]; [keep addObject:nm];
        urls[i] = [u UTF8String];
        names[i] = [nm UTF8String];
        kinds[i] = [k isEqualToString:@"image"] ? 1
                 : [k isEqualToString:@"video"] ? 3
                 : [k isEqualToString:@"audio"] ? 4 : 2;
    }
    daHostPreviewGroup(urls, names, kinds, (int)cap, (int)attIdx,
                       (int)_aiIdx, (int)idx);
    [self vidStopBackground333Resume:YES]; /* build333 旧后台video不随宿主预览残留 */
    free(urls); free(names); free(kinds);
}

/* build333 同步停后台桥内video:旧版点blob视频在隐藏网页里play,
   预览关闭没人pause,后台一直播占页面/音频,刮取接收被拖。
   停全部media+摘src,并恢复刮取(立即一轮+1s补一轮);切走/切
   对话resume=NO只停不刮旧会话。宿主预览无关闭回调口,故在
   交接给宿主预览时即停后台,不等关闭。 */
- (void)vidStopBackground333Resume:(BOOL)resume333 {
    if (!_vidBg333) return;
    _vidBg333 = NO;
    if (_bridge) [_bridge evalJS:
        @"(function(){try{var vs=document.querySelectorAll('video,audio');"
        "for(var i=0;i<vs.length;i++){try{vs[i].pause();"
        "vs[i].removeAttribute('src');vs[i].load();}catch(e){}}"
        "return vs.length;}catch(e){return -1;}})()"
        completion:nil];
    daHostCrumb([[NSString stringWithFormat:
        @"build333 视频同步停后台 resume=%d ai=%ld",
        resume333, (long)_aiIdx] UTF8String]);
    if (resume333 && _isCurrent323 && _bridge) {
        [_bridge scrapeMessages];
        [NSObject cancelPreviousPerformRequestsWithTarget:self
            selector:@selector(refreshSoon) object:nil];
        [self performSelector:@selector(refreshSoon)
            withObject:nil afterDelay:1.0];
    }
}
/* build211 视频控件弹窗:蒙版+玻璃卡+AVPlayer/弹窗WKWebView+关闭钮,
   关闭只关弹窗,右上角网页版状态不动不展开
   build333 关闭同步:player停+摘item+摘图层,网页video停+摘src+
   立即离树释放(旧版只pause/stopLoading,图层/网页随蒙版0.34s
   退场继续活着播),后台桥video同停+恢复刮取接收 */
- (void)vidClosePopup {
    BOOL had333 = (_vidMask != nil || _vidPending || _vidBg333);
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(vidFallbackPopup) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(vidTick) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(vidAspectPoll:) object:nil];
    _vidPending = NO; _vidFull = NO; _vidPlaying = NO; _vidScrubbing = NO;
    _vidSlider = nil; _vidTime = nil; _vidPlayBtn = nil; _vidRateBtn = nil; _vidFullBtn = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:@"UIDeviceOrientationDidChangeNotification" object:nil];
    if (_vidPlayer) {
        if ([_vidPlayer respondsToSelector:@selector(pause)]) [_vidPlayer performSelector:@selector(pause)]; /* build347 */
        if ([_vidPlayer respondsToSelector:@selector(setRate:)]) {
            
            ((void (*)(id, SEL, float))objc_msgSend)(_vidPlayer,
                @selector(setRate:), 0.0f);
        }
        if ([_vidPlayer respondsToSelector:
                @selector(replaceCurrentItemWithPlayerItem:)])
            [_vidPlayer performSelector:
                @selector(replaceCurrentItemWithPlayerItem:) withObject:nil];
        [_vidPlayer release]; _vidPlayer = nil;
    }
    if (_vidLayer) { [_vidLayer removeFromSuperlayer]; _vidLayer = nil; }
    if (_vidWeb) {
        [_vidWeb evaluateJavaScript:
            @"(function(){try{var vs=document.querySelectorAll('video,audio');"
            "for(var i=0;i<vs.length;i++){try{vs[i].pause();"
            "vs[i].removeAttribute('src');vs[i].load();}catch(e){}}}catch(e){}})()"
            completionHandler:nil];
        [_vidWeb stopLoading];
        [_vidWeb loadHTMLString:@"" baseURL:nil];
        [_vidWeb removeFromSuperview];
        [_vidWeb release]; _vidWeb = nil;
    }
    [self vidStopBackground333Resume:YES];
    if (_vidMask) {
        /* build211 退场跟随控制面板 dismissModal 0.30 缩回,动画完再移除 */
        UIView *mask = _vidMask; UIView *card = _vidCard;
        _vidMask = nil; _vidCard = nil;
        daHostVideoPopupDismiss(mask, card);
        [self performSelector:@selector(vidRemovePopup:) withObject:mask afterDelay:0.34];
        [mask release];
    }
    if (had333) daHostCrumb("build333 视频预览关闭同步停播放/释放/恢复刮取");
}
- (void)vidRemovePopup:(UIView *)mask { [mask removeFromSuperview]; }
- (void)vidFallbackPopup {
    if (!_vidPending) return;
    _vidPending = NO;
    /* build435 取不到直链不无限等:有分享链弹窗网页兜底,
       无链明说并停后台,不留"正在打开" */
    if ([_vidLink length]) [self vidShowPopupStream:@"" link:_vidLink];
    else {
        [self vidStopBackground333Resume:YES];
        [self status:@"视频直链没取到，也没有分享链接，稍后再点" kind:3];
    }
}
- (void)bridge:(DAWebBridge *)b videoStream:(NSDictionary *)info {
    (void)b;
    if (!_vidPending && !_vidMask) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(vidFallbackPopup) object:nil];
    _vidPending = NO;
    NSString *u = [[info objectForKey:@"url"] isKindOfClass:[NSString class]] ? [info objectForKey:@"url"] : @"";
    NSString *lk = [[info objectForKey:@"link"] isKindOfClass:[NSString class]] ? [info objectForKey:@"link"] : @"";
    if (![lk length]) lk = _vidLink ? _vidLink : @"";
    NSString *reason = [[info objectForKey:@"reason"]
        isKindOfClass:[NSString class]] ? [info objectForKey:@"reason"] : @"";
    if ([u hasPrefix:@"data:video"]) {
        [self vidShowPopupStream:u link:lk];
        [self vidStopBackground333Resume:YES];
    } else if ([u length]) {
        const char *urls[1] = { [u UTF8String] };
        const char *names[1] = { _vidName ? [_vidName UTF8String] : "视频" };
        int kinds[1] = { 3 };
        daHostPreviewGroup(urls, names, kinds, 1, 0, (int)_aiIdx, -1);
        [self vidStopBackground333Resume:YES]; /* build333 交宿主预览即停后台+恢复刮取,不等无回调的关闭 */
    } else if ([lk length]) [self vidShowPopupStream:u link:lk];
    else {
        [self vidStopBackground333Resume:YES];
        [self status:([reason length] ? reason
                      : @"视频直链没取到，稍后再点会自动重试") kind:3];
    }
}
- (NSString *)vidFmt:(double)sec {
    if (!(sec > 0)) sec = 0;
    int t = (int)(sec + 0.5);
    if (t >= 3600) return [NSString stringWithFormat:@"%d:%02d:%02d", t/3600, (t/60)%60, t%60];
    return [NSString stringWithFormat:@"%d:%02d", t/60, t%60];
}
- (void)vidSyncControls {
    if (_vidPlayBtn) [_vidPlayBtn setTitle:_vidPlaying ? @"暂停" : @"播放" forState:UIControlStateNormal];
    if (_vidRateBtn) [_vidRateBtn setTitle:[NSString stringWithFormat:@"%.2gx", _vidRate > 0 ? _vidRate : 1.0f] forState:UIControlStateNormal];
    if (_vidFullBtn) [_vidFullBtn setTitle:_vidFull ? @"退出全屏" : @"全屏" forState:UIControlStateNormal];
    double cur = _vidScrubbing && _vidSlider ? [(UISlider *)_vidSlider value] * _vidDur : _vidCur;
    if (_vidTime) [_vidTime setText:[NSString stringWithFormat:@"%@ / %@",
        [self vidFmt:cur], [self vidFmt:_vidDur]]];
    if (_vidSlider && !_vidScrubbing)
        [_vidSlider setValue:_vidDur > 0.5 ? (float)(_vidCur / _vidDur) : 0];
}
- (double)vidCMSeconds:(DAVCMTime)t {
    if (!(t.flags & 1) || t.timescale <= 0) return 0;
    double v = (double)t.value / (double)t.timescale;
    return v > 0 && v < 86400 ? v : 0;
}
- (void)vidTick {
    if (!_vidMask) return;
    
    if (_vidPlayer) {
        DAVCMTime ct = ((DAVCMTime (*)(id, SEL))objc_msgSend)(_vidPlayer, @selector(currentTime));
        _vidCur = [self vidCMSeconds:ct];
        id item = [_vidPlayer respondsToSelector:@selector(currentItem)] ? [_vidPlayer performSelector:@selector(currentItem)] : nil; /* build347 */
        if (item) {
            DAVCMTime dt = ((DAVCMTime (*)(id, SEL))objc_msgSend)(item, @selector(duration));
            double d = [self vidCMSeconds:dt];
            if (d > 0) _vidDur = d;
        }
        float r = ((float (*)(id, SEL))objc_msgSend)(_vidPlayer, @selector(rate));
        _vidPlaying = r > 0.01f;
        if (_vidDur > 0 && _vidCur >= _vidDur - 0.25 && !_vidPlaying) _vidCur = _vidDur;
        [self vidSyncControls];
    } else if (_vidWeb) {
        /* 网页兜底同样真进度:轮询 video 元素 currentTime/duration/paused/rate */
        [_vidWeb evaluateJavaScript:
            @"(function(){var v=document.querySelector('video');if(!v)return '';"
            "return [v.currentTime||0,v.duration||0,v.paused?1:0,v.playbackRate||1].join(',');})()"
            completionHandler:^(id res, NSError *err) {
                if (err || ![res isKindOfClass:[NSString class]] || ![res length] || !self->_vidMask) return;
                NSArray *ps = [res componentsSeparatedByString:@","];
                if ([ps count] < 4) return;
                self->_vidCur = [[ps objectAtIndex:0] doubleValue];
                double d = [[ps objectAtIndex:1] doubleValue];
                if (d > 0 && d < 86400) self->_vidDur = d;
                self->_vidPlaying = ![[ps objectAtIndex:2] boolValue];
                [self vidSyncControls];
            }];
    }
    [self performSelector:@selector(vidTick) withObject:nil afterDelay:0.25];
}
- (void)vidTogglePlay {
    
    if (_vidPlayer) {
        if (_vidPlaying) { if ([_vidPlayer respondsToSelector:@selector(pause)]) [_vidPlayer performSelector:@selector(pause)]; _vidPlaying = NO; } /* build347 */
        else {
            if (_vidDur > 0 && _vidCur >= _vidDur - 0.25) /* 播完再点从头 */
                ((void (*)(id, SEL, DAVCMTime))objc_msgSend)(_vidPlayer, @selector(seekToTime:),
                    (DAVCMTime){0, 600, 1, 0});
            if ([_vidPlayer respondsToSelector:@selector(playImmediatelyAtRate:)])
                ((void (*)(id, SEL, float))objc_msgSend)(_vidPlayer,
                    @selector(playImmediatelyAtRate:), _vidRate > 0 ? _vidRate : 1.0f);
            else { if ([_vidPlayer respondsToSelector:@selector(play)]) [_vidPlayer performSelector:@selector(play)]; /* build347 */
                   ((void (*)(id, SEL, float))objc_msgSend)(_vidPlayer, @selector(setRate:),
                       _vidRate > 0 ? _vidRate : 1.0f); }
            _vidPlaying = YES;
        }
    } else if (_vidWeb) {
        [_vidWeb evaluateJavaScript:
            @"(function(){var v=document.querySelector('video');if(!v)return;"
            "if(v.paused){if(v.duration&&v.currentTime>=v.duration-0.25)v.currentTime=0;v.play();}else v.pause();})()"
            completionHandler:nil];
        _vidPlaying = !_vidPlaying;
    }
    [self vidSyncControls];
}
- (void)vidCycleRate {
    static const float rates[] = {0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f};
    int idx = 2;
    for (int i = 0; i < 6; i++) if (_vidRate > rates[i] - 0.01f && _vidRate < rates[i] + 0.01f) idx = i;
    _vidRate = rates[(idx + 1) % 6];
    
    if (_vidPlayer && _vidPlaying)
        ((void (*)(id, SEL, float))objc_msgSend)(_vidPlayer, @selector(setRate:), _vidRate);
    else if (_vidWeb)
        [_vidWeb evaluateJavaScript:[NSString stringWithFormat:
            @"(function(){var v=document.querySelector('video');if(v)v.playbackRate=%.2f;})()", _vidRate]
            completionHandler:nil];
    [self vidSyncControls];
    [self status:[NSString stringWithFormat:@"倍速 %.2gx", _vidRate] kind:0];
}
- (void)vidSeekFrac:(float)frac {
    if (frac < 0) frac = 0; if (frac > 1) frac = 1;
    
    if (_vidPlayer && _vidDur > 0) {
        double sec = frac * _vidDur;
        ((void (*)(id, SEL, DAVCMTime))objc_msgSend)(_vidPlayer, @selector(seekToTime:),
            (DAVCMTime){(long long)(sec * 600), 600, 1, 0});
        _vidCur = sec;
        if (_vidPlaying) /* seek 后 AVPlayer 可能掉 rate,补回倍速 */
            ((void (*)(id, SEL, float))objc_msgSend)(_vidPlayer, @selector(setRate:),
                _vidRate > 0 ? _vidRate : 1.0f);
    } else if (_vidWeb) {
        [_vidWeb evaluateJavaScript:[NSString stringWithFormat:
            @"(function(){var v=document.querySelector('video');"
            "if(v&&v.duration)v.currentTime=%.4f*v.duration;})()", frac]
            completionHandler:nil];
        if (_vidDur > 0) _vidCur = frac * _vidDur;
    }
}
- (void)vidSliderDown { _vidScrubbing = YES; }
- (void)vidSliderChanged { _vidScrubbing = YES; [self vidSyncControls]; }
- (void)vidSliderUp {
    float f = _vidSlider ? [(UISlider *)_vidSlider value] : 0;
    _vidScrubbing = NO;
    [self vidSeekFrac:f];
    [self vidSyncControls];
}
- (void)vidToggleFull {
    _vidFull = !_vidFull;
    [UIView animateWithDuration:0.38 delay:0 options:(2 << 16)
        animations:^{ [self vidLayoutPopup]; } completion:nil];
    [self vidSyncControls];
    [self status:_vidFull ? @"全屏播放" : @"退出全屏" kind:0];
}
- (void)vidDownload {
    NSString *u = _vidStream;
    if (!([u hasPrefix:@"http://"] || [u hasPrefix:@"https://"])) {
        [self status:@"没拿到视频真流，不能下载" kind:3]; return;
    }
    NSString *nm = [_vidName length] ? _vidName : @"视频";
    if ([nm rangeOfString:@"."].location == NSNotFound)
        nm = [nm stringByAppendingString:@".mp4"];
    daHostDownload([u UTF8String], [nm UTF8String], 3); /* kind3视频,落 muse-downloads 带进度 */
    [self status:@"视频下载中" kind:1];
}
- (void)vidShadow:(UIView *)v radius:(CGFloat)r opacity:(float)o blur:(CGFloat)b dy:(CGFloat)dy {
    /* build212 控件阴影:不 clipsToBounds,影不被自身裁掉 */
    CALayer *l = [v layer];
    [l setCornerRadius:r];
    [l setShadowColor:[[UIColor blackColor] CGColor]];
    [l setShadowOpacity:o];
    [l setShadowRadius:b];
    [l setShadowOffset:CGSizeMake(0, dy)];
}
- (UIButton *)vidCtrlBtn:(NSString *)title tag:(NSInteger)tag action:(SEL)a {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTag:tag];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    [[b titleLabel] setFont:[UIFont systemFontOfSize:13 weight:0.3]];
    [[b layer] setBackgroundColor:[[UIColor colorWithWhite:0.5 alpha:0.18] CGColor]];
    [self vidShadow:b radius:19 opacity:0.22f blur:6 dy:3]; /* build333 胶囊圆角=高38/2,旧16显椭 */
    [b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)vidLayoutPopup {
    /* build212 自适应+全屏:内圆角=控件圆角32-内边距12=20同心;全屏卡铺满圆角0 */
    if (!_vidMask || !_vidCard) return;
    UIView *root = [_vidMask superview];
    CGRect rb = root ? [root bounds] : [_vidMask bounds];
    [_vidMask setFrame:rb];
    CGFloat aspect = _vidAspect > 0.2 ? _vidAspect : 16.0 / 9.0;
    CGFloat cw, vh, ch, vx, vy, innerR;
    if (_vidFull) {
        cw = rb.size.width; ch = rb.size.height;
        vx = 0; vy = 48; vh = ch - 48 - 92; if (vh < 120) vh = 120;
        innerR = 0;
        [_vidCard setFrame:rb];
    } else {
        CGFloat maxW = rb.size.width - 32;
        CGFloat cap = rb.size.width > rb.size.height ? 720 : 560;
        if (maxW > cap) maxW = cap;
        CGFloat maxVH = rb.size.height - 196; if (maxVH < 140) maxVH = 140;
        cw = maxW; vh = (cw - 24) / aspect;
        if (vh > maxVH) { vh = maxVH; cw = vh * aspect + 24; }
        if (vh < 140) vh = 140;
        ch = 48 + vh + 92 + 8;
        vx = 12; vy = 48; innerR = 20;
        [_vidCard setFrame:CGRectMake((rb.size.width - cw) / 2, (rb.size.height - ch) / 2, cw, ch)];
    }
    [[_vidCard layer] setCornerRadius:_vidFull ? 0 : 32];
    /* 影板(tag987004,presentModal 建)跟卡同框同圆角,布局/全屏同步不脱节 */
    UIView *sh = [_vidMask viewWithTag:987004];
    if (sh) {
        [sh setFrame:[_vidCard frame]];
        CALayer *sl = [sh layer];
        [sl setShadowColor:[[UIColor blackColor] CGColor]];
        [sl setShadowOpacity:_vidFull ? 0 : 0.32f];
        [sl setShadowRadius:24];
        [sl setShadowOffset:CGSizeMake(0, 10)];
        DAVCGPathRef sp = CGPathCreateWithRoundedRect(
            CGRectMake(0, 0, cw, ch), _vidFull ? 0 : 32, _vidFull ? 0 : 32, NULL);
        if (sp) { 
                  ((void (*)(id, SEL, DAVCGPathRef))objc_msgSend)(sl, @selector(setShadowPath:), sp);
                  CGPathRelease(sp); }
    }
    CGRect vf = CGRectMake(vx, vy, cw - vx * 2, vh);
    UIView *vbox = [_vidCard viewWithTag:2111];
    if (vbox) { [vbox setFrame:vf]; [[vbox layer] setCornerRadius:innerR]; }
    if (_vidWeb) { [_vidWeb setFrame:vf]; [[_vidWeb layer] setCornerRadius:innerR];
                   [_vidWeb setClipsToBounds:YES]; }
    if (_vidLayer) { [_vidLayer setFrame:vf];
        [_vidLayer setValue:[NSNumber numberWithDouble:innerR] forKey:@"cornerRadius"];
        [_vidLayer setValue:[NSNumber numberWithBool:YES] forKey:@"masksToBounds"]; }
    UIView *title = [_vidCard viewWithTag:2120];
    if (title) [title setFrame:CGRectMake(16, 10, cw - 70, 28)];
    UIView *xb = [_vidCard viewWithTag:2121];
    if (xb) { [xb setFrame:CGRectMake(cw - 48, 4, 36, 36)];
              [[xb layer] setCornerRadius:18]; } /* build333 关闭钮36x36正圆 */
    CGFloat cy = vy + vh + 4; /* 控件条:进度行+按钮行,共92 */
    UIView *slider = [_vidCard viewWithTag:2122];
    if (slider) [slider setFrame:CGRectMake(16, cy, cw - 124, 30)];
    UIView *tm = [_vidCard viewWithTag:2123];
    if (tm) [tm setFrame:CGRectMake(cw - 102, cy + 4, 86, 22)];
    CGFloat by = cy + 38;
    UIView *pb = [_vidCard viewWithTag:2124];
    if (pb) { [pb setFrame:CGRectMake(16, by, 64, 38)]; [[pb layer] setCornerRadius:19]; }
    UIView *rb2 = [_vidCard viewWithTag:2125];
    if (rb2) { [rb2 setFrame:CGRectMake(88, by, 56, 38)]; [[rb2 layer] setCornerRadius:19]; }
    UIView *fb = [_vidCard viewWithTag:2126];
    if (fb) { [fb setFrame:CGRectMake(152, by, 76, 38)]; [[fb layer] setCornerRadius:19]; } /* build333 退出全屏4字76宽 */
    UIView *db = [_vidCard viewWithTag:2127];
    if (db) { [db setFrame:CGRectMake(cw - 80, by, 64, 38)]; [[db layer] setCornerRadius:19]; }
}
- (void)vidAspectPoll:(NSNumber *)n {
    if (!_vidPlayer || !_vidMask) return;
    id item = [_vidPlayer respondsToSelector:@selector(currentItem)] ? [_vidPlayer performSelector:@selector(currentItem)] : nil; /* build347 */
    CGSize ps = CGSizeZero;
    if (item) { id v = [item valueForKey:@"presentationSize"];
                if (v) { ps = ((CGSize (*)(id, SEL))objc_msgSend)(v, @selector(CGSizeValue)); } }
    if (ps.width > 10 && ps.height > 10) {
        CGFloat a = ps.width / ps.height;
        if (a < 0.3) a = 0.3; if (a > 3.0) a = 3.0;
        if (a < _vidAspect - 0.02 || a > _vidAspect + 0.02) {
            _vidAspect = a;
            [UIView animateWithDuration:0.38 delay:0 options:(2 << 16)
                animations:^{ [self vidLayoutPopup]; } completion:nil];
        }
        return;
    }
    if ([n integerValue] < 10)
        [self performSelector:@selector(vidAspectPoll:)
                   withObject:[NSNumber numberWithInteger:[n integerValue] + 1] afterDelay:0.4];
}
- (void)vidShowPopupStream:(NSString *)stream link:(NSString *)link {
    [self vidClosePopup];
    _vidAspect = 16.0 / 9.0;
    _vidFull = NO; _vidPlaying = NO; _vidScrubbing = NO;
    _vidRate = 1.0f; _vidCur = 0; _vidDur = 0;
    [_vidStream release]; _vidStream = [stream retain]; /* build212 下载用真流 */
    UIView *root = [(UIViewController *)daHostRootVC() view];
    if (!root) root = [self view];
    CGRect rb = [root bounds];
    _vidMask = [[UIView alloc] initWithFrame:rb];
    [_vidMask setBackgroundColor:[UIColor colorWithWhite:0 alpha:0.45]];
    UIButton *maskBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [maskBtn setFrame:rb];
    [maskBtn addTarget:self action:@selector(vidClosePopup) forControlEvents:UIControlEventTouchUpInside];
    [_vidMask addSubview:maskBtn];
    CGFloat cw = rb.size.width - 32; if (cw > 560) cw = 560;
    CGFloat vh = (cw - 24) * 9.0 / 16.0; if (vh < 180) vh = 180;
    CGFloat ch = 48 + vh + 92 + 8; /* build212 标题+视频+控件条 */
    _vidCard = [[UIView alloc] initWithFrame:CGRectMake((rb.size.width - cw) / 2,
        (rb.size.height - ch) / 2, cw, ch)];
    [_vidCard setBackgroundColor:[UIColor clearColor]]; /* build211 液态玻璃本体不垫实底 */
    [[_vidCard layer] setCornerRadius:32]; /* CE_MODAL_RADIUS 同控制面板 */
    [_vidCard setClipsToBounds:YES];
    daHostApplyGlass(_vidCard, 32.0);
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 10, cw - 70, 28)];
    [title setTag:2120];
    [title setText:[_vidName length] ? _vidName : @"视频"];
    [title setTextColor:[UIColor labelColor]];
    [title setFont:[UIFont systemFontOfSize:15 weight:0.3]];
    [title setLineBreakMode:4];
    [_vidCard addSubview:title]; [title release];
    UIButton *xb = [UIButton buttonWithType:UIButtonTypeSystem];
    [xb setTag:2121];
    [xb setFrame:CGRectMake(cw - 48, 4, 36, 36)]; /* build333 36x36正圆按钮 */
    [[xb layer] setBackgroundColor:[[UIColor colorWithWhite:0.5 alpha:0.18] CGColor]];
    [self vidShadow:xb radius:18 opacity:0.22f blur:6 dy:3];
    [xb setTitle:@"✕" forState:UIControlStateNormal];
    [xb setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    [[xb titleLabel] setFont:[UIFont systemFontOfSize:17 weight:0.3]];
    [xb addTarget:self action:@selector(vidClosePopup) forControlEvents:UIControlEventTouchUpInside];
    [_vidCard addSubview:xb];
    CGRect vf = CGRectMake(12, 48, cw - 24, vh);
    { UIView *vbox = [[UIView alloc] initWithFrame:vf];
      [vbox setBackgroundColor:[UIColor blackColor]];
      [vbox setTag:2111]; [[vbox layer] setCornerRadius:20]; /* 32-12同心 */ [vbox setClipsToBounds:YES];
      [_vidCard addSubview:vbox]; [vbox release]; }
    BOOL played = NO;
    if ([stream hasPrefix:@"http://"] || [stream hasPrefix:@"https://"]) {
        Class pc = NSClassFromString(@"AVPlayer");
        Class lc = NSClassFromString(@"AVPlayerLayer");
        NSURL *u = [NSURL URLWithString:stream];
        if (pc && lc && u) {
            /* build213 同 DAThumbLoader:variadic objc_msgSend ARM64 参数进栈,
               playerWithURL/playerLayerWithPlayer 参数错位必崩,cast 定参 */
            
            _vidPlayer = [((id (*)(id, SEL, id))objc_msgSend)(pc, @selector(playerWithURL:), u) retain];
            id layer = ((id (*)(id, SEL, id))objc_msgSend)(lc, @selector(playerLayerWithPlayer:), _vidPlayer);
            if (layer) {
                [layer setFrame:vf];
                [layer setValue:@"AVLayerVideoGravityResizeAspect" forKey:@"videoGravity"];
                _vidLayer = layer;
                [[_vidCard layer] addSublayer:layer];
                if ([_vidPlayer respondsToSelector:@selector(play)]) [_vidPlayer performSelector:@selector(play)]; /* build347 */
                played = YES;
            }
        }
    }
    if (!played && [stream hasPrefix:@"data:video"]) {
        WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
        [cfg setAllowsInlineMediaPlayback:YES];
        _vidWeb = [[WKWebView alloc] initWithFrame:vf configuration:cfg];
        daHostKillWKAccessory314(_vidWeb);
        [cfg release];
        [_vidWeb setBackgroundColor:[UIColor blackColor]];
        [_vidCard addSubview:_vidWeb];
        NSString *html = [NSString stringWithFormat:
            @"<meta name=viewport content='width=device-width,initial-scale=1'>"
            "<body style='margin:0;background:#000'>"
            "<video controls autoplay playsinline "
            "style='width:100%%;height:100%%' src='%@'></video></body>",
            stream];
        [_vidWeb loadHTMLString:html baseURL:nil];
        played = YES;
    }
    if (!played && [link length]) {
        WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
        [cfg setAllowsInlineMediaPlayback:YES];
        _vidWeb = [[WKWebView alloc] initWithFrame:vf configuration:cfg];
        daHostKillWKAccessory314(_vidWeb); /* build314 视频弹窗网页同压表单条 */
        [cfg release];
        [_vidWeb setBackgroundColor:[UIColor blackColor]];
        [_vidCard addSubview:_vidWeb];
        NSURL *u = [NSURL URLWithString:link];
        if (u) [_vidWeb loadRequest:[NSURLRequest requestWithURL:u]];
        played = YES;
    }
    if (!played) {
        UILabel *hint = [[UILabel alloc] initWithFrame:vf];
        [hint setText:@"视频流没提取到"];
        [hint setTextColor:[UIColor whiteColor]];
        [hint setTextAlignment:1];
        [_vidCard addSubview:hint]; [hint release];
    }
    /* build212 控件条:进度拖动/时间/暂停/倍速/全屏/下载,控件阴影 */
    { UISlider *sl = [[UISlider alloc] initWithFrame:CGRectMake(16, 48 + vh + 4, cw - 124, 30)];
      [sl setTag:2122]; [sl setMinimumValue:0]; [sl setMaximumValue:1]; [sl setValue:0];
      [sl setMinimumTrackTintColor:daLoadingThemeColor290()]; /* build333 进度跟主题色 */
      [sl setThumbTintColor:daLoadingThemeColor290()];
      [sl setMaximumTrackTintColor:[UIColor colorWithWhite:0.5 alpha:0.35]];
      [self vidShadow:sl radius:15 opacity:0.25f blur:5 dy:2];
      [sl addTarget:self action:@selector(vidSliderDown) forControlEvents:UIControlEventTouchDown];
      [sl addTarget:self action:@selector(vidSliderChanged) forControlEvents:UIControlEventValueChanged];
      [sl addTarget:self action:@selector(vidSliderUp) forControlEvents:UIControlEventTouchUpInside];
      [sl addTarget:self action:@selector(vidSliderUp) forControlEvents:(UIControlEvents)128]; /* TouchUpOutside */
      [sl addTarget:self action:@selector(vidSliderUp) forControlEvents:(UIControlEvents)256]; /* TouchCancel */
      [sl setEnabled:played];
      [_vidCard addSubview:sl]; _vidSlider = sl; [sl release];
      UILabel *tm = [[UILabel alloc] initWithFrame:CGRectMake(cw - 102, 48 + vh + 8, 86, 22)];
      [tm setTag:2123]; [tm setText:@"0:00 / 0:00"];
      [tm setTextColor:[UIColor secondaryLabelColor]];
      [tm setFont:[UIFont systemFontOfSize:11]];
      [tm setTextAlignment:NSTextAlignmentRight];
      [_vidCard addSubview:tm]; _vidTime = tm; [tm release];
      CGFloat by = 48 + vh + 42;
      _vidPlayBtn = [self vidCtrlBtn:@"暂停" tag:2124 action:@selector(vidTogglePlay)];
      [_vidPlayBtn setFrame:CGRectMake(16, by, 64, 38)]; [_vidPlayBtn setEnabled:played];
      [_vidCard addSubview:_vidPlayBtn];
      _vidRateBtn = [self vidCtrlBtn:@"1x" tag:2125 action:@selector(vidCycleRate)];
      [_vidRateBtn setFrame:CGRectMake(88, by, 56, 38)]; [_vidRateBtn setEnabled:played];
      [_vidCard addSubview:_vidRateBtn];
      _vidFullBtn = [self vidCtrlBtn:@"全屏" tag:2126 action:@selector(vidToggleFull)];
      [_vidFullBtn setFrame:CGRectMake(152, by, 76, 38)];
      [_vidCard addSubview:_vidFullBtn];
      UIButton *db = [self vidCtrlBtn:@"下载" tag:2127 action:@selector(vidDownload)];
      [db setFrame:CGRectMake(cw - 80, by, 64, 38)];
      [_vidCard addSubview:db];
      _vidPlaying = played; }
    [_vidMask addSubview:_vidCard]; [_vidCard release];
    [root addSubview:_vidMask];
    [root bringSubviewToFront:_vidMask];
    [self vidLayoutPopup];
    [[NSNotificationCenter defaultCenter] removeObserver:self
        name:@"UIDeviceOrientationDidChangeNotification" object:nil]; /* build347 去重 */
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(vidLayoutPopup)
        name:@"UIDeviceOrientationDidChangeNotification" object:nil];
    if (_vidPlayer) [self performSelector:@selector(vidAspectPoll:)
        withObject:[NSNumber numberWithInteger:0] afterDelay:0.3];
    daHostVideoPopupPresent(_vidMask, _vidCard); /* build211 控制面板同进场动画+玻璃 */
    [self vidLayoutPopup]; /* build212 present 后影板已建,同步阴影同框 */
    [self vidSyncControls];
    [self performSelector:@selector(vidTick) withObject:nil afterDelay:0.25];
    [self status:@"视频弹窗播放中，可拖进度/暂停/倍速/全屏/下载" kind:0];
    daHostCrumb("视频弹窗 build212 进度暂停倍速全屏下载阴影");
}
- (BOOL)cellDidTapSpeak:(DAMessageCell *)cell { /* build331 成功才flash */
    NSString *text = cell.model.content;
    if (![text length]) { [self alert:@"朗读失败" msg:@"这条消息没有可朗读的文字。"]; return NO; }
    /* 朗读只读正文:去掉代码围栏/Markdown 符号,免得念代码 */
    { NSMutableString *clean = [NSMutableString string]; BOOL inFence = NO;
      NSArray *ls = [text componentsSeparatedByString:@"\n"];
      for (NSUInteger i = 0; i < [ls count]; i++) {
          NSString *ln = [ls objectAtIndex:i];
          NSString *tr = [ln stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
          if ([tr hasPrefix:@"```"] || [tr hasPrefix:@"~~~"]) { inFence = !inFence; continue; }
          if (inFence) continue;
          [clean appendString:ln]; [clean appendString:@"\n"];
      }
      text = [[clean stringByReplacingOccurrencesOfString:@"#" withString:@""]
              stringByReplacingOccurrencesOfString:@"*" withString:@""];
      if (![[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length]) {
          [self alert:@"朗读失败" msg:@"这条消息只有代码，没有可朗读的正文。"]; return NO;
      } }
    Class sessionCls = NSClassFromString(@"AVAudioSession");
    Class synthCls = NSClassFromString(@"AVSpeechSynthesizer");
    Class uttCls = NSClassFromString(@"AVSpeechUtterance");
    Class voiceCls = NSClassFromString(@"AVSpeechSynthesisVoice");
    if (!sessionCls || !synthCls || !uttCls) {
        [self status:@"朗读不可用（系统语音组件缺失）" kind:3];
        return NO;
    }
    DAAVAudioSession *session = [sessionCls sharedInstance];
    /* build431 MixWithOthers(1)+DuckOthers(2):朗读不打断音乐,
       音乐压低混播,朗读结束会话停用后系统恢复音量。 */
    [session setCategory:@"AVAudioSessionCategoryPlayback"
                    mode:@"AVAudioSessionModeSpokenAudio" options:(1 | 2) error:nil];
    [session setActive:YES error:nil];
    [session overrideOutputAudioPort:1 /* Speaker */ error:nil]; /* 朗读走扬声器不走听筒 */
    if (!_synthesizer) _synthesizer = [[synthCls alloc] init];
    DAAVSpeechSynthesizer *synth = (DAAVSpeechSynthesizer *)_synthesizer;
    if ([synth isSpeaking]) {
        [synth stopSpeakingAtBoundary:0];
        [self status:@"已停止朗读" kind:0];
        return NO; /* build331 停止不flash朗读中 */
    }
    DAAVSpeechUtterance *utt = [uttCls speechUtteranceWithString:text];
    if (voiceCls) {
        id voice = [voiceCls voiceWithLanguage:@"zh-CN"];
        if (voice) [utt setVoice:voice];
    }
    [synth speakUtterance:utt];
    [self status:@"朗读中（扬声器），再点朗读停止" kind:0];
    return YES;
}

- (NSString *)codeFileExtension:(NSString *)lang {
    NSDictionary *map = [NSDictionary dictionaryWithObjectsAndKeys:
        @"html", @"html", @"html", @"htm", @"svg", @"svg", @"py", @"python",
        @"py", @"py", @"js", @"javascript", @"js", @"js", @"ts", @"typescript",
        @"css", @"css", @"json", @"json", @"xml", @"xml", @"md", @"markdown",
        @"md", @"md", @"sh", @"bash", @"sh", @"shell", @"sh", @"sh",
        @"java", @"java", @"c", @"c", @"cpp", @"cpp", @"cs", @"csharp",
        @"go", @"go", @"rs", @"rust", @"swift", @"swift", @"kt", @"kotlin",
        @"php", @"php", @"rb", @"ruby", @"sql", @"sql", @"yaml", @"yaml",
        @"yml", @"yml", @"toml", @"toml", @"txt", @"text", nil];
    NSString *ext = [map objectForKey:[lang lowercaseString]];
    return ext ? ext : @"txt";
}
- (NSString *)codeFileName:(NSString *)code lang:(NSString *)lang {
    NSString *base = @"code";
    /* html <title> makes a meaningful name (五子棋 · 双人对战.html) */
    NSRange t0 = [[code lowercaseString] rangeOfString:@"<title>"];
    if (t0.location != NSNotFound) {
        NSUInteger from = t0.location + t0.length;
        NSRange t1 = [[code lowercaseString] rangeOfString:@"</title>"
            options:0 range:NSMakeRange(from, [code length] - from)];
        if (t1.location != NSNotFound && t1.location > from) {
            NSString *title = [[code substringWithRange:NSMakeRange(from, t1.location - from)]
                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if ([title length] && [title length] <= 40) base = title;
        }
    }
    NSArray *bad = [NSArray arrayWithObjects:@"/", @":", @"\\", @"*", @"?",
                    @"\"", @"<", @">", @"|", nil];
    for (NSUInteger i = 0; i < [bad count]; i++)
        base = [base stringByReplacingOccurrencesOfString:[bad objectAtIndex:i] withString:@"-"];
    return [NSString stringWithFormat:@"%@.%@", base, [self codeFileExtension:lang]];
}
- (NSString *)fullCode351:(NSString *)code lang:(NSString *)lang {
    /* build351 运行拿全代码:reveal截断段(# 简)是全段前缀,
       回真模型按同lang最长前缀匹配段替换,运行/下载不跑残段 */
    NSString *best351 = code; NSString *ll351 = [lang lowercaseString] ?: @"";
    for (NSUInteger i351 = 0; i351 < [_messages count]; i351++) {
        DAMessage *m351 = [_messages objectAtIndex:i351];
        NSArray *segs351 = [DAMarkdown segmentsFor:m351.content ?: @""];
        for (NSUInteger j351 = 0; j351 < [segs351 count]; j351++) {
            NSDictionary *sg351 = [segs351 objectAtIndex:j351];
            if (![[sg351 objectForKey:@"type"] isEqualToString:@"code"]) continue;
            NSString *t351 = [sg351 objectForKey:@"text"] ?: @"";
            NSString *g351 = [[sg351 objectForKey:@"lang"] lowercaseString] ?: @"";
            if ([ll351 length] && [g351 length] && ![ll351 isEqualToString:g351] &&
                !([ll351 isEqualToString:@"py"] && [g351 isEqualToString:@"python"]) &&
                !([ll351 isEqualToString:@"python"] && [g351 isEqualToString:@"py"]))
                continue;
            if ([t351 length] > [best351 length] &&
                ([t351 hasPrefix:code] || [code length] < 8))
                best351 = t351;
        }
    }
    return best351;
}
- (void)cellDidTapDownloadCode:(NSString *)code lang:(NSString *)lang {
    code = [self fullCode351:code lang:lang]; /* build351 */
    NSString *name = [self codeFileName:code lang:lang];
    daHostSaveTextFile([name UTF8String], [code UTF8String]);
}
- (void)cellDidTapRunCode:(NSString *)code lang:(NSString *)lang {
    code = [self fullCode351:code lang:lang]; /* build351 全代码运行 */
    if (![[code stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]] length]) {
        [self alert:@"运行不了" msg:@"这段代码是空的，没有可运行的内容。"];
        return; /* build346 空代码明示,不开空白预览假装运行 */
    }
    NSString *l = [lang lowercaseString] ?: @"";
    /* build337 原生本地跑:lang缺失/code但内容是html/svg文档
       按内容推断可运行,不回网页点运行钮 */
    if (![l length] || [l isEqualToString:@"code"]) {
        NSString *low337 = [[code lowercaseString]
            substringToIndex:([code length] < 512 ? [code length] : 512)];
        if ([low337 rangeOfString:@"<!doctype"].location != NSNotFound ||
            [low337 rangeOfString:@"<html"].location != NSNotFound)
            l = @"html";
        else if ([low337 rangeOfString:@"<svg"].location != NSNotFound)
            l = @"svg";
    }
    if ([l isEqualToString:@"python"] || [l isEqualToString:@"py"] ||
        [l isEqualToString:@"python3"]) {
        /* build348 Python本地真跑:pyrun.js子集解释器+base64源码,
           输出进<pre> textContent,错误明示不空白 */
        static NSString *pyJS348 = nil;
        if (!pyJS348) {
            NSString *pp348 = [[NSBundle mainBundle] pathForResource:@"pyrun" ofType:@"js"];
            if (pp348) pyJS348 = [[NSString stringWithContentsOfFile:pp348
                encoding:NSUTF8StringEncoding error:nil] retain];
        }
        if (![pyJS348 length]) {
            [self alert:@"运行不了" msg:@"Python 本地解释器资源缺失，无法运行。"];
            return;
        }
        NSString *b64_348 = [[code dataUsingEncoding:NSUTF8StringEncoding]
            base64EncodedStringWithOptions:0];
        /* build351 input交互:generator暂停等输入,页面输入框提交
           resume继续,输出逐行追加完整显示;无输出才显(无输出) */
        code = [NSString stringWithFormat:
            @"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"
            @"<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            @"<style>body{font-family:-apple-system,sans-serif;margin:12px}"
            @"pre{white-space:pre-wrap;word-break:break-word;font:14px ui-monospace,monospace;"
            @"background:rgba(127,127,127,.12);padding:12px;border-radius:12px;min-height:44px}"
            @"#row351{display:none;gap:8px;margin-top:10px;align-items:center}"
            @"#in351{flex:1;font-size:16px;padding:10px;border:1px solid #bbb;border-radius:10px}"
            @"button{font-size:15px;padding:10px 16px;border-radius:10px}</style></head>"
            @"<body><div>Python · 本地运行</div><pre id=out>运行中…</pre>"
            @"<div id=row351><span id=lab351></span>"
            @"<input id=in351 autocomplete=off><button id=go351>提交</button>"
            @"<button id=end351>结束</button></div>"
            @"<script>%@</script><script>(function(){"
            @"var out=document.getElementById('out'),row=document.getElementById('row351'),"
            @"lab=document.getElementById('lab351'),inp=document.getElementById('in351'),"
            @"lines=[],gen=null;"
            @"function show(){out.textContent=lines.length?lines.join('\\n'):'(无输出)';"
            @"window.scrollTo(0,document.body.scrollHeight);}"
            @"function step(v){try{var r=gen.next(v);"
            @"if(r.done){row.style.display='none';show();return;}"
            @"lab.textContent=r.value||'请输入：';row.style.display='flex';"
            @"inp.value='';setTimeout(function(){inp.focus();},50);"
            @"}catch(e){row.style.display='none';"
            @"lines.push('运行出错：'+(e&&e.message?e.message:e));show();}}"
            @"document.getElementById('go351').onclick=function(){"
            @"var v=inp.value;lines.push((lab.textContent||'')+v);show();"
            @"row.style.display='none';step(v);};"
            @"inp.addEventListener('keydown',function(e){"
            @"if(e.key==='Enter')document.getElementById('go351').click();});"
            @"document.getElementById('end351').onclick=function(){"
            @"try{gen.return();}catch(e){}row.style.display='none';"
            @"lines.push('(已结束输入)');show();};"
            @"try{var __s=decodeURIComponent(escape(atob('%@')));"
            @"var c=__pyCompile351(__s);"
            @"c.setOnOut(function(line){lines.push(line);show();});"
            @"gen=c.start();step();"
            @"}catch(e){lines.push('运行出错：'+(e&&e.message?e.message:e));show();}"
            @"})();</script></body></html>",
            pyJS348, b64_348];
        l = @"html";
    }
    if ([l isEqualToString:@"javascript"] || [l isEqualToString:@"js"]) {
        /* build346 JS真跑:转义</script与<!--防代码内字符串截断脚本
           (旧版含"</script>"的JS整段跑不起来只剩空白);charset防中文乱码 */
        NSString *js346 = [[code
            stringByReplacingOccurrencesOfString:@"</script"
            withString:@"<\\/script"]
            stringByReplacingOccurrencesOfString:@"<!--" withString:@"<\\!--"];
        /* build351 JS prompt交互:WKWebView无UIDelegate prompt恒空,
           先数prompt(个数渲染输入框,填完提交再跑,队列逐个喂 */
        NSString *jsB64_351 = [[js346 dataUsingEncoding:NSUTF8StringEncoding]
            base64EncodedStringWithOptions:0];
        code = [NSString stringWithFormat:
            @"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"
            @"<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            @"<style>body{font-family:-apple-system,sans-serif;margin:12px}"
            @"input{font-size:16px;padding:10px;border:1px solid #bbb;border-radius:10px;width:70%%}"
            @"button{font-size:15px;padding:10px 16px;border-radius:10px}</style></head>"
            @"<body><div id=ask351></div><div id=app351></div><script>"
            @"(function(){var src=decodeURIComponent(escape(atob('%@')));"
            @"var n=(src.match(/\\bprompt\\s*\\(/g)||[]).length;"
            @"function run(q){window.prompt=function(){return q.length?q.shift():'';};"
            @"var sc=document.createElement('script');sc.textContent=src;"
            @"document.getElementById('app351').appendChild(sc);}"
            @"if(!n){run([]);return;}"
            @"var ask=document.getElementById('ask351'),h='<div>运行需要输入：</div>';"
            @"for(var i=0;i<n;i++)h+='<div style=\"margin:8px 0\"><input id=p351_'+i+' placeholder=\"输入 '+(i+1)+'\"></div>';"
            @"h+='<button id=go351>提交并运行</button>';ask.innerHTML=h;"
            @"document.getElementById('go351').onclick=function(){var q=[];"
            @"for(var i=0;i<n;i++)q.push(document.getElementById('p351_'+i).value);"
            @"ask.innerHTML='';run(q);};"
            @"var f=document.getElementById('p351_0');if(f)f.focus();})();"
            @"</script></body></html>", jsB64_351];
        l = @"html"; /* build339 js本地包html跑 */
    }
    BOOL web = [l isEqualToString:@"html"] || [l isEqualToString:@"htm"] ||
               [l isEqualToString:@"svg"] || [l isEqualToString:@"xml"];
    DABootLog([NSString stringWithFormat:@"code run lang=%@ web=%d", lang, (int)web]);
    if (!web) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"暂不支持运行"
            message:[NSString stringWithFormat:@"%@ 代码暂不支持在 App 内运行，可点「下载」保存后在电脑上运行，或回网页版点运行。", lang]
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        [(UIViewController *)daHostRootVC() presentViewController:a animated:YES completion:nil];
        return;
    }
    NSString *html = code;
    if ([l isEqualToString:@"svg"] || [l isEqualToString:@"xml"]) {
        /* build346 SVG真跑:剥XML声明/DOCTYPE(塞进HTML body会让
           解析器吞掉后续svg),xml里只取<svg>...</svg>段 */
        NSString *svg346 = code;
        NSRange s0 = [[svg346 lowercaseString] rangeOfString:@"<svg"];
        NSRange s1 = [[svg346 lowercaseString] rangeOfString:@"</svg>"];
        if (s0.location != NSNotFound && s1.location != NSNotFound &&
            s1.location > s0.location)
            svg346 = [svg346 substringWithRange:NSMakeRange(
                s0.location, s1.location + s1.length - s0.location)];
        html = [NSString stringWithFormat:
            @"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"
            @"<meta name=\"viewport\" "
            @"content=\"width=device-width,initial-scale=1\"></head>"
            @"<body style=\"margin:0\">%@</body></html>", svg346];
    } else if ([[html lowercaseString] rangeOfString:@"<html"].location == NSNotFound) {
        /* build346 HTML片段补全文档+charset:旧版裸片段无charset
           中文乱码/quirks模式布局错位=看着像运行不了 */
        html = [NSString stringWithFormat:
            @"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"
            @"<meta name=\"viewport\" "
            @"content=\"width=device-width,initial-scale=1\"></head>"
            @"<body style=\"margin:0\">%@</body></html>", code];
    }
    /* build179 运行预览改宿主快捷栏弹窗容器(同样式/位置/动画,无衔接) */
    daHostRunPreview([DAFitHTMLToScreen(html) UTF8String]);
}
@end

/* Fit runnable code to screen width: fixed-width boards/pages (e.g. a
   600px gomoku canvas) overflow a phone viewport even with a viewport
   meta, so inject one when missing plus a fit script that zooms the
   body down to innerWidth when content is wider. CSS zoom keeps click
   coordinates correct in WebKit. Re-runs on load/resize/timers for
   content drawn after parse. */
static NSString *DAFitHTMLToScreen(NSString *html) {
    /* build179 fit深修:旧版body zoom+translateX反复重算,600px棋盘被
       缩没/推出屏只剩深绿底。现只用CSS:viewport强制、全局限宽、
       canvas/img/svg等比限宽限高居中,点击坐标由WebKit按CSS缩放
       正确映射(getBoundingClientRect口径)。不zoom不transform。 */
    NSString *lower = [html lowercaseString];
    BOOL hasViewport = [lower rangeOfString:@"name=\"viewport\""].location != NSNotFound ||
                       [lower rangeOfString:@"name='viewport'"].location != NSNotFound;
    /* build185 预览整页等比缩放:旧全局 max-width:100vw 把棋盘限宽
       的同时把底部按钮行挤成竖排。现不挤压任何元素:量最宽固定
       元素(canvas/img/table)定设计宽,viewport 按设计宽布局(按钮
       横排原样),body zoom 等比缩到弹窗宽,点击坐标 WebKit 同步。 */
    BOOL hasCharset346 = [lower rangeOfString:@"charset"].location != NSNotFound;
    NSString *inject = [NSString stringWithFormat:@"%@%@"
        "<style>"
        "html,body{margin:0!important;padding:8px!important;box-sizing:border-box}"
        "canvas,img,svg,video{display:block;margin-left:auto!important;"
        "margin-right:auto!important}"
        "button{white-space:nowrap}"
        "</style>"
        "<script>(function(){"
        /* build346 运行等效垫片:宿主loadHTML baseURL=nil时
           localStorage/sessionStorage访问即抛SecurityError整段
           脚本死掉只剩空白;先探活,不可用换内存实现。脚本错误
           明示红横幅,不再空白假装在跑。 */
        "try{var __t='__da346';window.localStorage.setItem(__t,'1');"
        "window.localStorage.removeItem(__t);}catch(e){var __m={};"
        "var __s={getItem:function(k){return k in __m?__m[k]:null;},"
        "setItem:function(k,v){__m[k]=String(v);},"
        "removeItem:function(k){delete __m[k];},"
        "clear:function(){__m={};},key:function(i){return Object.keys(__m)[i]||null;}};"
        "Object.defineProperty(__s,'length',{get:function(){return Object.keys(__m).length;}});"
        "try{Object.defineProperty(window,'localStorage',{value:__s});}catch(e2){}"
        "try{Object.defineProperty(window,'sessionStorage',{value:__s});}catch(e3){}}"
        "function __daErr(m){try{var d=document.getElementById('__daErr346');"
        "if(!d){d=document.createElement('div');d.id='__daErr346';"
        "d.style.cssText='position:fixed;left:8px;right:8px;top:8px;z-index:99999;"
        "background:#c0392b;color:#fff;padding:8px 10px;border-radius:8px;"
        "font:13px sans-serif;word-break:break-all';"
        "(document.body||document.documentElement).appendChild(d);}"
        "d.textContent='运行出错：'+m;}catch(e){}}"
        "window.addEventListener('error',function(e){"
        "__daErr((e.message||'脚本错误')+(e.lineno?'（第'+e.lineno+'行）':''));});"
        "window.addEventListener('unhandledrejection',function(e){"
        "__daErr(String(e.reason&&e.reason.message||e.reason||'异步错误'));});"
        "function fit(){try{"
        "var tw=window.innerWidth;if(tw<50)return;"
        "if(document.body&&document.body.dataset.daFit)return;"
        "var dw=tw,els=document.querySelectorAll('canvas,img,svg,table,pre');"
        "for(var i=0;i<els.length;i++){var w=els[i].offsetWidth||els[i].width||0;"
        "if(w+16>dw)dw=w+16;}"
        "var sw=document.documentElement?document.documentElement.scrollWidth:0;"
        "if(sw>dw&&sw<1600)dw=sw;"
        "if(dw<=tw+4)return;"
        "var m=document.querySelector('meta[name=viewport]');"
        "if(!m){m=document.createElement('meta');m.name='viewport';"
        "(document.head||document.documentElement).appendChild(m);}"
        "m.setAttribute('content','width='+Math.round(dw)+',initial-scale=1');"
        "if(document.body){document.body.dataset.daFit='1';"
        "document.body.style.zoom=(tw/dw);}"
        "}catch(e){}}"
        "if(document.readyState!=='loading')fit();"
        "document.addEventListener('DOMContentLoaded',fit);"
        "window.addEventListener('load',fit);"
        "setTimeout(fit,50);setTimeout(fit,300);setTimeout(fit,1000);})();</script>",
        hasCharset346 ? @"" : @"<meta charset=\"utf-8\">",
        hasViewport ? @"" :
            @"<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"];
    NSRange head = [lower rangeOfString:@"</head>"];
    if (head.location != NSNotFound)
        return [NSString stringWithFormat:@"%@%@%@",
            [html substringToIndex:head.location], inject,
            [html substringFromIndex:head.location]];
    return [inject stringByAppendingString:html];
}

/* In-app preview for runnable (html/svg) code blocks. */
@implementation DACodeRunViewController
- (id)initWithHTML:(NSString *)html {
    self = [super init];
    if (self) _html = [html retain];
    return self;
}
- (void)dealloc {
    [_web setNavigationDelegate:nil]; [_web stopLoading];
    [_html release]; [_web release]; [_errLab346 release]; [super dealloc];
}
/* build346 沙箱baseURL:loadHTML baseURL=nil时origin为about:blank,
   localStorage/相对资源/同源API全抛错=html/js/svg看着运行不了。
   落沙箱tmp子目录作baseURL(非nil,file源),相对路径按此解析;
   宿主弹窗路baseURL在宿主侧,DA侧靠DAFit垫片等效(见上)。 */
- (NSURL *)runBaseURL346 {
    NSString *dir = [NSTemporaryDirectory()
        stringByAppendingString:@"da-run346"]; /* build346 桩头无PathComponent声明 */
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return [NSURL fileURLWithPath:dir isDirectory:YES];
}
- (void)showRunError346:(NSString *)msg {
    if (!_errLab346) {
        _errLab346 = [[UILabel alloc] initWithFrame:CGRectMake(
            12, 12, [[self view] bounds].size.width - 24, 64)];
        [_errLab346 setNumberOfLines:0];
        [_errLab346 setFont:[UIFont systemFontOfSize:14]];
        [_errLab346 setTextColor:[UIColor whiteColor]];
        [_errLab346 setBackgroundColor:
            [UIColor colorWithRed:0.75 green:0.22 blue:0.17 alpha:1]];
        [[_errLab346 layer] setCornerRadius:8];
        [_errLab346 setClipsToBounds:YES];
        [[self view] addSubview:_errLab346];
    }
    [_errLab346 setText:[NSString stringWithFormat:@" 运行出错：%@ ", msg]];
    [_errLab346 setHidden:NO];
    [[self view] bringSubviewToFront:_errLab346];
}
- (void)loadRun346 {
    if (_loaded || [[self view] bounds].size.width <= 50) return;
    if (![_html length]) { [self showRunError346:@"代码为空"]; return; }
    _loaded = YES;
    [_web loadHTMLString:DAFitHTMLToScreen(_html)
                 baseURL:[self runBaseURL346]]; /* build346 非nil */
}
- (void)webView:(WKWebView *)wv didFailNavigation:(id)nav
      withError:(NSError *)err {
    [self showRunError346:[err localizedDescription] ?: @"页面加载失败"];
}
- (void)webView:(WKWebView *)wv didFailProvisionalNavigation:(id)nav
      withError:(NSError *)err {
    [self showRunError346:[err localizedDescription] ?: @"页面加载失败"];
}
- (void)webView:(WKWebView *)wv didFinishNavigation:(id)nav {
    /* build346 加载完无可见内容明示,不留空白假装在跑 */
    [_web evaluateJavaScript:
        @"(function(){var b=document.body;if(!b)return 'empty';"
        "if(b.querySelector('canvas,svg,img,video,button,input,table'))return 'ok';"
        "return (b.innerText||'').trim()?'ok':'empty';})()"
        completionHandler:^(id r, NSError *e) {
            if ([r isEqualToString:@"empty"])
                [self showRunError346:@"页面已加载但没有可见内容，脚本可能报错或未输出"];
        }];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self setTitle:@"运行预览"];
    [[self view] setBackgroundColor:[UIColor whiteColor]];
    UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
        style:0 target:self action:@selector(onClose)];
    [[self navigationItem] setLeftBarButtonItem:close];
    [close release];
    WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
    /* build346 JS真开+内联媒体+可开窗:旧版裸cfg靠默认,关JS的
       环境下html/js/svg全静默空白 */
    [[cfg preferences] setJavaScriptEnabled:YES];
    [[cfg preferences] setJavaScriptCanOpenWindowsAutomatically:YES];
    [cfg setAllowsInlineMediaPlayback:YES];
    _web = [[WKWebView alloc] initWithFrame:[[self view] bounds] configuration:cfg];
    daHostKillWKAccessory314(_web); /* build314 代码运行预览网页同压表单条 */
    [cfg release];
    [_web setNavigationDelegate:self];
    [[_web scrollView] setShowsHorizontalScrollIndicator:NO];
    if ([[_web scrollView] respondsToSelector:@selector(setContentInsetAdjustmentBehavior:)])
        [[_web scrollView] setContentInsetAdjustmentBehavior:2];
    [[self view] addSubview:_web];
    /* build174 等真实 bounds 再加载:sheet 初帧 bounds 可能为 0/极小,
       fit 按极小 innerWidth 算 zoom 会把棋盘缩没只剩绿底 */
    [self loadRun346];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [_web setFrame:[[self view] bounds]];
    [self loadRun346];
}
- (void)onClose { [self dismissViewControllerAnimated:YES completion:nil]; }
@end
