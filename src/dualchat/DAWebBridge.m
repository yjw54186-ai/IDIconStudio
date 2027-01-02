#import "DAWebBridge.h"
#import "DAModels.h"
#import "DABootLog.h"
#import "DAHost.h" /* build314 网页表单条压制 */
#if __has_include(<objc/message.h>)
#import <objc/message.h> /* build417 真SDK用官方声明,防冲突 */
#else
extern id objc_msgSend(id, SEL);
#endif
/* build346 宿主左卡删除通道(实现在36b):桥注册供左卡取消删除队列,
   单删成功回读通知宿主清墓碑/收纳,不等45s猜测清理。 */
extern Class objc_getClass(const char *name); /* 桩头无 NSUUID 等声明,运行时取类 */
extern void daHostBridge346(int aiIdx, void *bridge);
extern void daHostBridgeGone346(int aiIdx, void *bridge);
extern void daHostDeleteOk346(int aiIdx, const char *cid);
/* build337 网页frame失控根因(151508日志 frame=-3404,-4045 6933x9519
   =416x571/0.06):收起collapsed transform(scale0.06)未清时
   hideLogin/attach对webView setFrame,UIKit在非恒等transform下
   写frame把bounds反放大16.7倍,WebKit按6933x9519排版渲染
   phys130->322MB进程被杀,空刮清模型。修:web frame一律
   clamp+bounds/center写(与transform无关),后台态先清transform。 */
#if !__has_include(<CoreGraphics/CGAffineTransform.h>)
typedef struct CGAffineTransform { CGFloat a, b, c, d, tx, ty; } CGAffineTransform;
#endif /* build417 真SDK已有 */
@interface UIView (DA337WebTransform)
- (void)setTransform:(CGAffineTransform)t;
- (CGAffineTransform)transform;
@end
static CGAffineTransform daIdentity337(void) {
    CGAffineTransform t; t.a = 1; t.b = 0; t.c = 0; t.d = 1; t.tx = 0; t.ty = 0; return t;
}

/* ===== 桥来源白名单(审计高优先级) =====
   此前七家桥注入无域名限制、收消息不校验 securityOrigin/主 frame、
   新窗口同 WebView 加载:登录页/OAuth/外链/广告 iframe 只要能摸到
   messageHandler 就可伪造 conversations/messages/deleteResult 等。
   现分三档(条目 "=host" 只认该 host 本身,"host" 认 host 及子域):
   - full:   官方聊天 host(精确),主 frame 可发全部 action;
   - signal: 已知登录/OAuth host(精确),主 frame 只许
             needLogin/loginBlocked/diagnostic,登录页伪造不了
             消息/历史/删除/发送结果;原生收到信号仍走探针核查;
   - nav:    主 frame 允许在 AI WebView 内加载的 host(第一方后缀
             + 登录精确 host),其余主 frame 导航拦截,用户点开的外链
             改走系统浏览器,不再同桥加载;
   - sub:    子 frame 例外,仅 Muse 明确子域(聊天可能在 iframe),
             且不许会话/侧栏/登录/删除类 action;其余六家子 frame
             一律不认(桥本就只注主 frame,SSO/验证码 iframe 不需要)。
   注入侧同步加域名守卫(guardedBridgeJS):非 full/signal 主 frame
   (Muse 子 frame 非 sub)桥 JS 直接不运行。未知 provider 兜底只认
   homeURL 的 host。被拦 host 只记 host 不记完整 URL(防 OAuth
   token 进日志),同 host 只记一次,真机日志可据此补名单。 */
static NSDictionary *daAllowlistTable(void) {
    static NSDictionary *table = nil;
    if (!table) {
        table = [[NSDictionary dictionaryWithObjectsAndKeys:
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=muse.ai", @"=www.muse.ai", nil], @"full",
            [NSArray array], @"signal",
            [NSArray arrayWithObjects:@"muse.ai", nil], @"nav",
            [NSArray arrayWithObjects:@"=muse.ai", @"=www.muse.ai", nil], @"sub", nil],
            @"muse",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=www.doubao.com", @"=doubao.com", nil], @"full",
            [NSArray arrayWithObjects:@"=appleid.apple.com",
                @"=sso.douyin.com", @"=passport.douyin.com", nil], @"signal",
            [NSArray arrayWithObjects:@"doubao.com", @"douyin.com",
                @"=appleid.apple.com", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"doubao",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=chat.deepseek.com", nil], @"full",
            [NSArray arrayWithObjects:@"=accounts.google.com",
                @"=appleid.apple.com", nil], @"signal",
            [NSArray arrayWithObjects:@"deepseek.com",
                @"=accounts.google.com", @"=appleid.apple.com", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"deepseek",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=www.kimi.com", @"=kimi.com",
                @"=kimi.moonshot.cn", nil], @"full",
            [NSArray array], @"signal",
            [NSArray arrayWithObjects:@"kimi.com", @"moonshot.cn", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"kimi",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=gemini.google.com", nil], @"full",
            [NSArray arrayWithObjects:@"=accounts.google.com",
                @"=accounts.youtube.com", nil], @"signal",
            [NSArray arrayWithObjects:@"=gemini.google.com",
                @"=accounts.google.com", @"=accounts.youtube.com",
                @"=myaccount.google.com", @"=www.google.com", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"gemini",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=chatgpt.com", @"=www.chatgpt.com",
                @"=chat.openai.com", nil], @"full",
            [NSArray arrayWithObjects:@"=auth.openai.com", @"=auth0.openai.com",
                @"=accounts.google.com", @"=accounts.youtube.com",
                @"=appleid.apple.com", @"=login.microsoftonline.com",
                @"=login.live.com", nil], @"signal",
            [NSArray arrayWithObjects:@"chatgpt.com", @"=chat.openai.com",
                @"=auth.openai.com", @"=auth0.openai.com",
                @"=accounts.google.com", @"=accounts.youtube.com",
                @"=appleid.apple.com", @"=login.microsoftonline.com",
                @"=login.live.com", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"chatgpt",
        [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"=www.qianwen.com", @"=qianwen.com", nil], @"full",
            [NSArray arrayWithObjects:@"=passport.qianwen.com",
                @"=passport.aliyun.com", @"=account.aliyun.com",
                @"=appleid.apple.com", @"=login.taobao.com",
                @"=oauth.taobao.com", @"=auth.alipay.com",
                @"=openauth.alipay.com", nil], @"signal",
            [NSArray arrayWithObjects:@"qianwen.com", @"=tongyi.aliyun.com",
                @"=passport.aliyun.com", @"=account.aliyun.com",
                @"=appleid.apple.com", @"=login.taobao.com",
                @"=oauth.taobao.com", @"=auth.alipay.com",
                @"=openauth.alipay.com", nil], @"nav",
            [NSArray array], @"sub", nil],
            @"qianwen",
        nil] retain];
    }
    return table;
}
static NSString *daNormHost(id h) {
    if (![h isKindOfClass:[NSString class]]) return nil;
    NSString *s = [h lowercaseString];
    while ([s hasSuffix:@"."]) s = [s substringToIndex:[s length] - 1];
    return [s length] ? s : nil;
}
static BOOL daHostMatches(NSString *host, NSArray *entries) {
    host = daNormHost(host);
    if (!host || ![entries isKindOfClass:[NSArray class]]) return NO;
    for (NSUInteger i = 0; i < [entries count]; i++) {
        id e = [entries objectAtIndex:i];
        if (![e isKindOfClass:[NSString class]] || ![e length]) continue;
        if ([e hasPrefix:@"="]) {
            if ([host isEqualToString:[e substringFromIndex:1]]) return YES;
        } else if ([host isEqualToString:e] ||
                   [host hasSuffix:[@"." stringByAppendingString:e]]) return YES;
    }
    return NO;
}
/* 桥消息 data 统一类型守卫:WKScriptMessage body 只能是
   NSString/NSNumber/NSDate/NSArray/NSDictionary/NSNull,但字段级
   类型不可信(state 给 NSNumber、remaining 给 NSDictionary 等
   曾可让 isEqualToString:/integerValue 打到不响应选择子的对象上
   崩溃)。入口深清洗:只留字符串/数字/字符串键字典/数组,NSDate
   转时间戳数字,NSNull 与其它类型丢弃;深度/条数封顶防嵌套与
   巨数组拖垮原生。字符串不截断(附件 dataURL 本就大)。 */
static id daSanitizeBridgeData(id v, NSUInteger depth) {
    if ([v isKindOfClass:[NSString class]] ||
        [v isKindOfClass:[NSNumber class]]) return v;
    if ([v isKindOfClass:[NSDate class]])
        return [NSNumber numberWithDouble:[v timeIntervalSince1970]];
    if (depth >= 10) return nil;
    if ([v isKindOfClass:[NSArray class]]) {
        NSMutableArray *out = [NSMutableArray array];
        NSUInteger n = [v count]; if (n > 8192) n = 8192;
        for (NSUInteger i = 0; i < n; i++) {
            id s = daSanitizeBridgeData([v objectAtIndex:i], depth + 1);
            if (s) [out addObject:s];
        }
        return out;
    }
    if ([v isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *out = [NSMutableDictionary dictionary];
        NSArray *keys = [v allKeys];
        NSUInteger n = [keys count]; if (n > 512) n = 512;
        for (NSUInteger i = 0; i < n; i++) {
            id k = [keys objectAtIndex:i];
            if (![k isKindOfClass:[NSString class]]) continue;
            id s = daSanitizeBridgeData([v objectForKey:k], depth + 1);
            if (s) [out setObject:s forKey:k];
        }
        return out;
    }
    return nil;
}
static NSString *daStrOrNil(id v) {
    return [v isKindOfClass:[NSString class]] ? v : nil;
}
/* 数字字段守卫:只认 NSNumber/数字字符串,NaN/Inf 一律无效,
   字典/数组打 doubleValue/integerValue 的崩溃路在此截断。 */
static BOOL daNumValue(id v, double *out) {
    double d;
    if ([v isKindOfClass:[NSNumber class]] ||
        [v isKindOfClass:[NSString class]]) d = [v doubleValue];
    else return NO;
    if (d != d || d > 1.7976931348623157e308 ||
        d < -1.7976931348623157e308) return NO;
    if (out) *out = d;
    return YES;
}

@interface DAClaudeInterface (DAAuditInvalidate)
- (void)invalidateAudit;
@end
@interface DAWebBridge ()
- (void)ensurePainted;
- (void)recoverBlank317:(NSString *)reason;
- (void)dispatchQueued317;
- (void)enqueueSend317:(NSString *)text retry:(BOOL)retry files:(NSArray *)files turnId:(NSString *)turnId;
- (void)preflightSend317:(NSString *)text retry:(BOOL)retry files:(NSArray *)files turnId:(NSString *)turnId;
- (NSString *)ensureTurn443:(NSString *)turnId;
- (void)noteQueueDrop443:(NSString *)method detail:(NSString *)detail turnId:(NSString *)turnId;
- (void)flushQueueFail443;
/* 恢复队列与发送看门狗时序:看门狗定案前查本轮是否仍在队列,
   在队只延期不定案;手动重试同 turnId 先摘队列原条防双发;
   过期扫描由看门狗到期触发,丢弃带 turnId 明示失败 */
- (double)queuedRemaining443:(NSString *)turnId;
- (NSInteger)cancelQueuedTurn443:(NSString *)turnId;
- (void)expireQueued443;
- (void)noteProgress443:(BOOL)generating;
- (void)persistLogin443:(NSInteger)state;
- (void)finishOpenPanel331:(NSArray *)urls; /* build331 completion统一清除 */
/* build332 子任务B:发送验证/删除防误点/登录假阳性收紧 */
- (BOOL)applyLogin332:(NSInteger)state strong:(BOOL)strong source:(NSString *)src notify:(BOOL)notify;
- (void)noteLoginEvidence332:(NSString *)why;
- (void)probeLogin332Force:(BOOL)force hint:(NSInteger)hint;
- (void)beginSendVerify332:(NSString *)text files:(NSArray *)files turnId:(NSString *)turnId;
- (void)pollSendVerify332;
- (void)forwardSendResult332:(BOOL)ok method:(NSString *)method detail:(NSString *)detail turnId:(NSString *)turnId;
- (void)armDeleteGuard332:(NSInteger)seconds onWeb:(WKWebView *)web332 then:(void (^)(void))next;
- (void)releaseTaskWeb332;
- (void)flushTaskQueue332;
- (void)disarmDeleteGuard332;
- (void)destroyTaskWeb334; /* build334 */
- (void)healWebFrame337:(NSString *)why; /* build337 */
- (void)noteURL337; /* build337 */
- (void)finishTask334:(NSDictionary *)info destroyWeb:(BOOL)destroy334;
- (void)failAllTasks334:(NSString *)stage evidence:(NSString *)evidence;
- (void)redispatchTask334:(NSDictionary *)ctx;
- (void)pruneTombstones346; /* build346 墓碑上限/过期清理 */
/* build347 头文件不动:pendingDelete集合/pendingDeleteAll标志/cover LRU/
   scrape节流/标题墓碑映射存providerId索引静态表,接口兼容 */
- (NSMutableDictionary *)state347;
- (BOOL)isVirtual347:(NSString *)cid;
- (NSString *)normTitle347:(NSString *)title;
- (void)setTombstone347:(NSString *)cid title:(NSString *)title value:(NSString *)value;
- (void)removeTombstone347:(NSString *)cid;
- (BOOL)isTombstoned347:(NSString *)cid title:(NSString *)title;
- (BOOL)pendingDeleteAll347;
- (void)setPendingDeleteAll347:(BOOL)on;
- (void)coverTouch347:(NSString *)key;
- (void)scrapeTrailing347;
- (void)refreshTrailing347;
- (void)taskTotalWatchdog347;
- (int)aiIdx335; /* build335 provider序,init注册build346先用 */
- (void)showLoginStatus424:(NSString *)text retry:(BOOL)retry;
- (void)hideLoginStatus424;
- (void)loginWatchdog424;
/* 桥来源白名单:三档表查询/注入域名守卫/拦截日志/外链外开 */
- (NSDictionary *)allowlistEntry;
- (BOOL)host:(NSString *)host inTier:(NSString *)tier;
- (NSString *)guardedBridgeJS:(NSString *)js;
- (void)logBridgeDrop:(NSString *)why host:(NSString *)host action:(NSString *)action;
- (void)openExternalURL:(NSURL *)url why:(NSString *)why;
- (BOOL)isDownloadURL460:(NSURL *)url action:(WKNavigationAction *)action;
- (NSString *)downloadName460:(NSURL *)url suggested:(NSString *)suggested;
- (void)noteDownload460:(id)download;
- (void)toggleCalibration460:(NSString *)why;
- (void)museLoginLogKind:(NSString *)kind line:(NSString *)line;
- (void)museScrapeConfirm:(NSArray *)messages generating:(BOOL)gen
                      cid:(NSString *)cid;
@end

/* provider 指定 dataStoreId 时走独立持久化 store(茶话会 Muse
   第二账号隔离 cookie);系统不支持(iOS<17)时退非持久化 store
   仍隔离,绝不回退 defaultDataStore 串到主账号。 */
static WKWebsiteDataStore *daDataStoreForProvider(DAProvider *provider) {
    NSString *sid = provider.dataStoreId;
    if ([sid length]) {
        id uuid = [[objc_getClass("NSUUID") alloc] initWithUUIDString:sid]; /* 桩头无 NSUUID 声明 */
        if (uuid && [WKWebsiteDataStore respondsToSelector:
                        @selector(dataStoreForIdentifier:)]) {
            WKWebsiteDataStore *store =
                [WKWebsiteDataStore dataStoreForIdentifier:uuid];
            [uuid release];
            if (store) return store;
        } else {
            [uuid release];
            DABootLog(@"独立 dataStore 不可用,退非持久化隔离(不串主账号)");
        }
        return [WKWebsiteDataStore nonPersistentDataStore];
    }
    return [WKWebsiteDataStore defaultDataStore];
}

@implementation DAWebBridge
@synthesize provider=_provider, delegate=_delegate, webView=_webView,
            conversations=_conversations, sideItems=_sideItems, currentConversationId=_currentConversationId, presenter=_presenter;
@synthesize lastProgressAt443=_lastProgressAt443, bridgeGenerating443=_bridgeGenerating443,
            lastSendAcceptedAt443=_lastAcceptedAt443,
            lastKnownLogin443=_lastKnownLogin443, lastKnownLoginAt443=_lastKnownLoginAt443,
            onlineState474=_onlineState474, onlineAt474=_onlineAt474;

/* 桥来源白名单:本家三档表;未知 provider 兜底只认 homeURL host
   (精确 full/nav,无 signal/sub),新家忘了登记也不会裸奔。 */
- (NSDictionary *)allowlistEntry {
    NSString *pid = [[_provider providerId] lowercaseString];
    /* 茶话会第二账号 muse-group 与主账号同域同桥,共用 muse 白名单 */
    if ([pid isEqualToString:@"muse-group"]
        || [pid hasPrefix:@"muse-role-"]) pid = @"muse";
    NSDictionary *entry = pid ? [daAllowlistTable() objectForKey:pid] : nil;
    if (entry) return entry;
    NSString *home = daNormHost([[NSURL URLWithString:
        [_provider homeURL] ?: @""] host]);
    NSArray *only = home ? [NSArray arrayWithObject:
        [@"=" stringByAppendingString:home]] : [NSArray array];
    return [NSDictionary dictionaryWithObjectsAndKeys:
        only, @"full", [NSArray array], @"signal",
        only, @"nav", [NSArray array], @"sub", nil];
}
- (BOOL)host:(NSString *)host inTier:(NSString *)tier {
    return daHostMatches(host, [[self allowlistEntry] objectForKey:tier]);
}
/* 注入侧域名守卫:WKUserScript 无域名过滤,桥 JS 包一层 host 检查,
   非白名单页面(外链/广告 iframe/被劫持跳转)桥根本不运行,
   不刮取、不 post;收消息侧 securityOrigin 校验是第二道。
   主 frame 认 full+signal(登录页要能 post needLogin),子 frame
   只认 sub(Muse 明确子域,其余六家为空=子 frame 不运行)。
   名单条目全是代码内常量,拼 JS 前仍逐字校验字符集防注入。 */
- (NSString *)guardedBridgeJS:(NSString *)js {
    if (![js length]) return js;
    NSDictionary *entry = [self allowlistEntry];
    NSMutableArray *mainList = [NSMutableArray array];
    [mainList addObjectsFromArray:[entry objectForKey:@"full"] ?: [NSArray array]];
    [mainList addObjectsFromArray:[entry objectForKey:@"signal"] ?: [NSArray array]];
    NSArray *lists[2] = { mainList, [entry objectForKey:@"sub"] ?: [NSArray array] };
    NSMutableString *listsJS[2];
    for (int li = 0; li < 2; li++) {
        listsJS[li] = [NSMutableString stringWithString:@"["];
        BOOL first = YES;
        for (NSUInteger i = 0; i < [lists[li] count]; i++) {
            NSString *e = [lists[li] objectAtIndex:i];
            if (![e isKindOfClass:[NSString class]] || ![e length]) continue;
            BOOL safe = YES;
            for (NSUInteger c = 0; c < [e length]; c++) {
                unsigned short ch = [e characterAtIndex:c]; /* 桩头无unichar */
                if (!((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') ||
                      ch == '.' || ch == '-' || ch == '=')) { safe = NO; break; }
            }
            if (!safe) continue;
            [listsJS[li] appendFormat:@"%@'%@'", first ? @"" : @",", e];
            first = NO;
        }
        [listsJS[li] appendString:@"]"];
    }
    return [NSString stringWithFormat:
        @";(function(){var h='';try{h=String(location.hostname||'').toLowerCase()}"
        @"catch(e){}var inF=false;try{inF=window!==window.top}catch(e){inF=true}"
        @"var list=inF?%@:%@;var pass=false;"
        @"for(var i=0;i<list.length;i++){var d=list[i];"
        @"if(d.charAt(0)==='='){if(h===d.slice(1)){pass=true;break}}"
        @"else if(h===d||h.slice(-(d.length+1))==='.'+d){pass=true;break}}"
        @"if(!pass)return;\n%@\n})();",
        listsJS[1], listsJS[0], js];
}
/* 被拦只记 host/scheme 与 action,不记完整 URL/query(OAuth token
   不进日志);同组合只记一次防广告 iframe 刷爆日志,真机据此补名单。 */
- (void)logBridgeDrop:(NSString *)why host:(NSString *)host action:(NSString *)action {
    static NSMutableSet *seen = nil;
    if (!seen) seen = [[NSMutableSet alloc] init];
    NSString *key = [NSString stringWithFormat:@"%@|%@|%@|%@",
        [_provider providerId] ?: @"?", why ?: @"",
        host ?: @"(空)", action ?: @""];
    if ([seen containsObject:key]) return;
    if ([seen count] > 256) [seen removeAllObjects];
    [seen addObject:key];
    DABootLog([NSString stringWithFormat:@"桥白名单拦截 %@ %@ host=%@ action=%@",
        [_provider providerId], why, host ?: @"(空)", action ?: @"-"]);
}
/* 外链/登录层 scheme 跳转改走系统浏览器/App,不进 AI WebView 同桥
   加载;只记 host 不记完整 URL。 */
- (void)openExternalURL:(NSURL *)url why:(NSString *)why {
    if (!url) return;
    DABootLog([NSString stringWithFormat:@"桥白名单外开 %@ %@ scheme=%@ host=%@",
        [_provider providerId], why,
        [[url scheme] lowercaseString] ?: @"?", [url host] ?: @"-"]);
    id app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(openURL:options:completionHandler:)])
        ((void (*)(id, SEL, id, id, id))objc_msgSend)(app,
            @selector(openURL:options:completionHandler:),
            url, [NSDictionary dictionary], nil);
    else if ([app respondsToSelector:@selector(openURL:)])
        [app openURL:url];
}

- (id)initWithProvider:(DAProvider *)provider delegate:(id<DAWebBridgeDelegate>)delegate {
    self = [super init];
    if (self) {
        _provider = [provider retain];
        _delegate = delegate;
        _conversations = [[NSMutableArray alloc] init];
        _sideItems = [[NSMutableArray alloc] init];
        _currentConversationId = [@"" copy];
        _coverShots = [[NSMutableDictionary alloc] init];
        _coverShotBusy = [[NSMutableSet alloc] init];
        _loginProbeState291 = -2; _loginWeakState332 = -2; _loginHint332 = -2; /* build332 */
        _sendVerify332 = [[NSMutableArray alloc] init]; /* build332 */
        _taskQueue332 = [[NSMutableArray alloc] init]; /* build332 删除队列 */
        _tombstones334 = [[NSMutableDictionary alloc] init]; /* build334 */
        _tombstoneAt346 = [[NSMutableDictionary alloc] init]; /* build346 */
        _sendQueue317 = [[NSMutableArray alloc] init]; /* build317 */
        _queueFail443 = [[NSMutableArray alloc] init];
        _lastKnownLogin443 = -1; _onlineState474 = -1;
        { /* 上次已知登录态落盘恢复:只作「上次已知」展示,不种子当前态,
             当前态仍须本轮探针/实证确认,防已登出仍假报已登录 */
          NSUserDefaults *ud443 = [NSUserDefaults standardUserDefaults];
          NSString *k443 = [NSString stringWithFormat:@"daLogin443_%@",
              [provider.providerId lowercaseString] ?: @""];
          id v443 = [ud443 objectForKey:k443];
          id t443 = [ud443 objectForKey:[k443 stringByAppendingString:@"_at"]];
          if ([v443 isKindOfClass:[NSNumber class]] &&
              ([v443 integerValue] == 0 || [v443 integerValue] == 1)) {
              _lastKnownLogin443 = [v443 integerValue];
              _lastKnownLoginAt443 = [t443 isKindOfClass:[NSNumber class]]
                  ? [t443 doubleValue] : 0;
          } }
        _isMuse318 = [[provider.providerId lowercaseString] rangeOfString:@"muse"].location != NSNotFound; /* build325 大小写不敏感+含muse兜底(DeepSeek定案) */
        WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
        if (_isMuse318) {
            /* build318 Muse独立浏览器(用户令:不和其他AI一样的浏览器参数):
               专属configuration/UCC,主账号登录态defaultDataStore(与现行一致,
               换浏览器不登出,cookie不迁移);茶话会第二账号走独立持久化
               store 隔离 cookie。手机内容模式+JS全开+媒体自动播放放开;
               不注入桌面viewport、不改页面viewport meta。 */
            [config setWebsiteDataStore:daDataStoreForProvider(provider)];
            if ([config respondsToSelector:@selector(setLimitsNavigationsToAppBoundDomains:)])
                ((void (*)(id, SEL, BOOL))objc_msgSend)(config,
                    @selector(setLimitsNavigationsToAppBoundDomains:), NO);
            if ([config respondsToSelector:@selector(setUpgradeKnownHostsToHTTPS:)])
                ((void (*)(id, SEL, BOOL))objc_msgSend)(config,
                    @selector(setUpgradeKnownHostsToHTTPS:), YES);
            if ([config respondsToSelector:@selector(setMediaTypesRequiringUserActionForPlayback:)])
                ((void (*)(id, SEL, long))objc_msgSend)(config,
                    @selector(setMediaTypesRequiringUserActionForPlayback:), 0L);
            id prefs318 = [config respondsToSelector:@selector(defaultWebpagePreferences)]
                ? [config defaultWebpagePreferences] : nil;
            if ([prefs318 respondsToSelector:@selector(setPreferredContentMode:)])
                ((void (*)(id, SEL, long))objc_msgSend)(prefs318,
                    @selector(setPreferredContentMode:), 1L); /* WKContentModeMobile */
            if ([prefs318 respondsToSelector:@selector(setAllowsContentJavaScript:)])
                ((void (*)(id, SEL, BOOL))objc_msgSend)(prefs318,
                    @selector(setAllowsContentJavaScript:), YES);
        } else if ([provider.providerId isEqualToString:@"qianwen"]) {
            /* build438 千问手机内容模式:qianwen.com 默认下发桌面版,
               登录弹窗按桌面尺寸排、SSO iframe 在手机框里白屏;
               强制 Mobile 内容模式让页面按手机版布局。 */
            id prefs438 = [config respondsToSelector:@selector(defaultWebpagePreferences)]
                ? [config defaultWebpagePreferences] : nil;
            if ([prefs438 respondsToSelector:@selector(setPreferredContentMode:)])
                ((void (*)(id, SEL, long))objc_msgSend)(prefs438,
                    @selector(setPreferredContentMode:), 1L); /* WKContentModeMobile */
            if ([prefs438 respondsToSelector:@selector(setAllowsContentJavaScript:)])
                ((void (*)(id, SEL, BOOL))objc_msgSend)(prefs438,
                    @selector(setAllowsContentJavaScript:), YES);
        }
        _ucc = [[WKUserContentController alloc] init];
        /* build347 重复监听去重:同名handler先摘后加,重建桥不叠双回调 */
        [_ucc removeScriptMessageHandlerForName:provider.handlerName];
        [_ucc addScriptMessageHandler:self name:provider.handlerName];
        [self state347]; /* build347 pendingDelete/All+LRU状态表建档 */
        if (provider.bridgeResource) {
            NSString *path = [[NSBundle mainBundle] pathForResource:provider.bridgeResource ofType:@"js"];
            NSString *js = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
            if (!js) NSLog(@"DAWebBridge: bridge js missing for %@", provider.providerId);
            if (js) {
                /* 桥白名单:注入先套域名守卫,非白名单页面桥不运行;
                   Muse 子框架同注保留,但守卫只放 sub 明确子域 */
                WKUserScript *script = [[WKUserScript alloc]
                    initWithSource:[self guardedBridgeJS:js]
                    injectionTime:(_isMuse318 ? WKUserScriptInjectionTimeAtDocumentStart
                                               : WKUserScriptInjectionTimeAtDocumentEnd)
                    forMainFrameOnly:(_isMuse318 ? NO : YES)]; /* build320 Muse桥documentStart+子框架同注(聊天若在iframe主框架刮空),五家DocumentEnd主框架不动 */
                [_ucc addUserScript:script];
                [script release];
            }
        }
        [config setUserContentController:_ucc];
        [[config preferences] setJavaScriptEnabled:YES];
        [[config preferences] setJavaScriptCanOpenWindowsAutomatically:YES];
        [config setAllowsInlineMediaPlayback:YES];
        CGRect screen318 = [[UIScreen mainScreen] bounds];
        if (screen318.size.width < 1) screen318 = CGRectMake(0, 0, 430, 932);
        /* build318 Muse真实尺寸:展开窗同宽高(W-24 x H-444),后台同尺寸
           移出可视区,不小尺寸停放致虚拟列表不挂载/几何全零 */
        _museFrame318 = CGRectMake(12, screen318.size.height > 800 ? 180 : 140,
            screen318.size.width - 24,
            screen318.size.height - 444 > 420 ? screen318.size.height - 444 : 420);
        /* build320 Muse后台几何修正:318移出可视区(x=屏宽)后页面被
           WebKit判不可见,MutationObserver/定时器节流、虚拟列表不挂载,
           网页有回复原生恒收不到(319真机实锤)。改回可视区内真实尺寸
           沉底+alpha0.001保活(同五家保活口径,不透残影),展开alpha=1。 */
        _webView = [[WKWebView alloc] initWithFrame:(_isMuse318
            ? _museFrame318
            : CGRectMake(0, 0, 430, 932)) configuration:config];
        [config release];
        [_webView setNavigationDelegate:self];
        [_webView setUIDelegate:self];
        /* Background state must NOT be hidden/alpha 0: WebKit suspends
           painting (and throttles JS) for hidden webviews, so a page loaded
           hidden shows blank white when revealed for login (1.1.3 DeepSeek).
           alpha 0.001 + no interaction + sent to back keeps it alive/painting,
           same trick as IDIconStudio background webviews. */
        [_webView setHidden:NO];
        if (_isMuse318) {
            /* build320 Muse后台alpha0.001保活(展开showLogin置1):
               可视区内+低透明,页面保持挂载/观察器不节流,不透残影 */
            [_webView setAlpha:0.001];
            [_webView setOpaque:YES];
            [_webView setBackgroundColor:[UIColor whiteColor]];
            [[_webView scrollView] setOpaque:YES];
            [[_webView scrollView] setBackgroundColor:[UIColor whiteColor]];
            if ([_webView respondsToSelector:@selector(setPageZoom:)])
                [_webView setPageZoom:1.0];
            [_webView setAllowsBackForwardNavigationGestures:NO];
            [[_webView scrollView] setBounces:YES];
            [[_webView scrollView] setShowsHorizontalScrollIndicator:NO];
            [[_webView scrollView] setShowsVerticalScrollIndicator:NO];
            if ([[_webView scrollView] respondsToSelector:@selector(setContentInsetAdjustmentBehavior:)])
                ((void (*)(id, SEL, long))objc_msgSend)([_webView scrollView],
                    @selector(setContentInsetAdjustmentBehavior:), 2L); /* Never */
        } else {
            [_webView setAlpha:0.001]; /* build285 残影:0.01大字透过透明消息层,0.001保活不透字 */
            [_webView setOpaque:NO];
        }
        [_webView setUserInteractionEnabled:NO];
        /* Mobile UA: desktop UA in a phone-width frame makes these sites lay
           out a desktop page that renders blank/off-screen on device.
           Mobile web layout fits the frame; bridges scrape generic DOM. */
        if (_isMuse318) {
            /* build318 Muse不写死过时UA:留空用系统默认UA,随机型/iOS
               版本真实匹配,像真手机浏览器打开muse.ai */
            [_webView setCustomUserAgent:nil];
            DABootLog(@"build320 Muse独立浏览器 config=defaultStore/mobile/UA系统默认/documentStart/子框架/可视区真实尺寸alpha保活");
        } else if ([provider.providerId isEqualToString:@"gemini"] ||
                   [provider.providerId isEqualToString:@"qianwen"]) {
            /* build431 Gemini 不再写死 iOS17.4 旧 UA(与真机系统版本
               不符,Google 登录易判异常环境):同 Muse 用系统默认 UA,
               随机型/版本真实匹配;其余四家已验证 UA 不动。
               build438 千问同理:阿里 SSO(passport.qianwen.com)登录
               弹窗在旧 UA 下白屏(真机实锤,只剩白框+关闭钮),改
               系统默认 UA 与真机版本一致。 */
            [_webView setCustomUserAgent:nil];
        } else {
            [_webView setCustomUserAgent:@"Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1"];
        }
        daHostKillWKAccessory314(_webView); /* build314 六家创建即压系统表单条,不等旧Muse窗 */
        if (_isMuse318) /* build323 Muse刮取管线归专属接口层,桥只转发 */
            _claudeIf323 = [[DAClaudeInterface alloc]
                initWithWebView:_webView
                delegate:(id<DAClaudeInterfaceDelegate>)self];
        daHostBridge346([self aiIdx335], self); /* build346 左卡取消删除按provider找桥 */
    }
    return self;
}
/* build331 openPanel completion统一清除:先摘登记再回调+release,
   任一退出路(选中/取消/顶替/无presenter/dealloc)只回调一次不泄漏 */
- (void)finishOpenPanel331:(NSArray *)urls {
    void (^cb331)(NSArray *) = _openPanelCompletion;
    _openPanelCompletion = nil;
    if (cb331) { cb331(urls); _Block_release(cb331); }
}
- (void)dealloc {
    /* build347 dealloc清理先行:取消全部performSelector(看门狗/节流尾随/
       轮询/延时续期)+摘通知监听+销毁任务页,再释放provider/webView;
       旧序先release provider后destroyTaskWeb用其handlerName有野指针险。
       本类无NSTimer常驻,定时全走performSelector在此一并取消。 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [_claudeIf323 invalidateAudit]; /* 接口自 retain 迟到回调不打已释放桥/webView */
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    daHostFocusGateSetVisible431(_webView, 0); /* build431 摘焦点门登记 */
    daHostFocusGateArmSend431(_webView, 0);
    daHostBridgeGone346([self aiIdx335], self); /* build346 先摘注册防宿主指野指针 */
    [self destroyTaskWeb334];
    [_ucc removeScriptMessageHandlerForName:_provider.handlerName];
    [_webView setNavigationDelegate:nil]; [_webView setUIDelegate:nil];
    [self finishOpenPanel331:nil]; /* build331 */
    { /* build347 状态表只摘自己owner条目,不误摘同provider新桥 */
      extern NSMutableDictionary *daBridgeState347Map;
      NSMutableDictionary *st347 = [self state347];
      if (daBridgeState347Map && st347 &&
          [[st347 objectForKey:@"owner"] integerValue] ==
              (NSInteger)self)
          [daBridgeState347Map removeObjectForKey:
              (_provider.providerId ?: @"")]; }
    [_provider release]; [_webView release]; [_ucc release];
    [_conversations release]; [_sideItems release]; [_currentConversationId release];
    [_coverShots release]; [_coverShotBusy release]; [_sendQueue317 release]; [_claudeIf323 release]; /* build317/323 */
    [_lastPostLogSig331 release]; [_lastURL337 release]; /* build331/337 */
    [_taskQueue332 release]; [_tombstones334 release]; [_tombstoneAt346 release]; [_taskCurrent334 release];
    [_sendVerify332 release]; /* build332 */
    [_queueFail443 release]; [_lastContentSig443 release];
    [_loginStatus424 release]; [_loginStatusLabel424 release]; [_loginRetry424 release];
    [super dealloc];
}
/* build347 静态状态表:providerId->状态字典(pendingDelete精确id集合/
   pendingDeleteAll标志/cover LRU序/标题墓碑键映射/scrape刷新节流时刻)。
   头文件禁改故不加ivar;dealloc按owner摘除。 */
NSMutableDictionary *daBridgeState347Map = nil;
- (NSMutableDictionary *)state347 {
    if (!daBridgeState347Map)
        daBridgeState347Map = [[NSMutableDictionary alloc] init];
    NSString *pid = _provider.providerId ?: @"";
    NSMutableDictionary *st = [daBridgeState347Map objectForKey:pid];
    if (!st) {
        st = [NSMutableDictionary dictionary];
        [st setObject:[NSMutableSet set] forKey:@"pendingDelete347"];
        [st setObject:[NSNumber numberWithBool:NO]
               forKey:@"pendingDeleteAll347"];
        [st setObject:[NSMutableArray array] forKey:@"coverOrder347"];
        [st setObject:[NSMutableDictionary dictionary]
               forKey:@"titleKeyByCid347"];
        [st setObject:[NSNumber numberWithInteger:
            (NSInteger)self] forKey:@"owner"]; /* build347 桩头无NSValue */
        [daBridgeState347Map setObject:st forKey:pid];
    }
    return st;
}
/* Muse登录诊断日志降频:弱证据/未知不覆盖等同类30s一条
   (探针2.5-3s一轮曾刷屏);非Muse照旧直记不改行为。 */
- (void)museLoginLogKind:(NSString *)kind line:(NSString *)line {
    if (!_isMuse318) { DABootLog(line); return; }
    NSMutableDictionary *st = [self state347];
    NSMutableDictionary *at = [st objectForKey:@"museLogAt"];
    if (!at) {
        at = [NSMutableDictionary dictionary];
        [st setObject:at forKey:@"museLogAt"];
    }
    double now = [[NSDate date] timeIntervalSince1970];
    double last = [[at objectForKey:kind] doubleValue];
    if (last > 0 && now - last < 30.0) return;
    [at setObject:[NSNumber numberWithDouble:now] forKey:kind];
    DABootLog(line);
}
/* Muse发送及时确认:刮取表(evaluate/post两路)里本轮用户条
   较发送前基线新增,且生成中/助手增长/气泡持续>=1.2s两轮
   在场,即确认送达,不等原生42s timeout-scrape或桥ok后
   10-14s验证窗降级。基线未知(发送前没刮过)只认生成/助手
   增长+持续在场,不拿历史同文冒充本轮。 */
- (void)museScrapeConfirm:(NSArray *)messages generating:(BOOL)gen
                      cid:(NSString *)cid {
    if (!_isMuse318) return;
    NSMutableDictionary *counts = [NSMutableDictionary dictionary];
    NSInteger asstN = 0; unsigned long asstChars = 0;
    for (NSUInteger i = 0; i < [messages count]; i++) {
        DAMessage *m = [messages objectAtIndex:i];
        if ([m.role isEqualToString:@"user"]) {
            NSString *f = [self normTitle347:m.content ?: @""];
            if ([f length])
                [counts setObject:[NSNumber numberWithInteger:
                    [[counts objectForKey:f] integerValue] + 1]
                    forKey:f];
        } else {
            asstN++;
            asstChars += [m.content length] + [m.thinking length];
        }
    }
    double now = [[NSDate date] timeIntervalSince1970];
    NSArray *entries = [[_sendVerify332 copy] autorelease];
    for (NSUInteger i = 0; i < [entries count]; i++) {
        NSMutableDictionary *en = [entries objectAtIndex:i];
        if ([en objectForKey:@"timeoutSent"]) continue;
        NSString *flat = [self normTitle347:
            [en objectForKey:@"text"] ?: @""];
        if (![flat length]) continue;
        NSInteger userN = [[counts objectForKey:flat] integerValue];
        if (!userN) { /* 附件名后缀拼进用户条时前缀匹配兜底 */
            for (NSString *f in counts)
                if ([f hasPrefix:flat])
                    userN += [[counts objectForKey:f] integerValue];
        }
        BOOL baseKnown = [en objectForKey:@"museBaseUserN"] != nil;
        NSInteger base = [[en objectForKey:@"museBaseUserN"]
            integerValue];
        BOOL grew = baseKnown ? (userN > base) : (userN > 0);
        if (!grew) {
            [en removeObjectForKey:@"museHitAt"];
            continue;
        }
        if (![en objectForKey:@"museHitAt"])
            [en setObject:[NSNumber numberWithDouble:now]
                   forKey:@"museHitAt"];
        double hitAge = now - [[en objectForKey:@"museHitAt"]
            doubleValue];
        BOOL asstGrew = [en objectForKey:@"museBaseAsstN"] &&
            (asstN > [[en objectForKey:@"museBaseAsstN"]
                integerValue] ||
             asstChars > (unsigned long)
                [[en objectForKey:@"museBaseAsstChars"]
                    unsignedLongValue]);
        BOOL confirm = baseKnown
            ? (gen || asstGrew || hitAge >= 1.2)
            : ((gen || asstGrew) && hitAge >= 1.2);
        if (!confirm) continue;
        [_sendVerify332 removeObject:en];
        BOOL bridgeOk = [en objectForKey:@"resultOk"] &&
            [[en objectForKey:@"resultOk"] boolValue];
        [self forwardSendResult332:YES
            method:bridgeOk ? ([en objectForKey:@"resultMethod"]
                ?: @"muse-scrape-confirm") : @"muse-scrape-confirm"
            detail:[NSString stringWithFormat:
                @"刮取及时确认 users=%ld%@%@",
                (long)userN, gen ? @" generating" : @"",
                asstGrew ? @" asst-grew" : @""]
            turnId:[en objectForKey:@"turnId443"]];
    }
    NSMutableDictionary *st = [self state347];
    [st setObject:counts forKey:@"museUserCounts"];
    [st setObject:cid ?: @"" forKey:@"museCountsCid"];
    [st setObject:[NSNumber numberWithInteger:asstN]
           forKey:@"museAsstN"];
    [st setObject:[NSNumber numberWithUnsignedLong:asstChars]
           forKey:@"museAsstChars"];
    [self flushQueueFail443];
}
- (BOOL)isVirtual347:(NSString *)cid {
    /* build347 虚拟键local:menu-no-item:<hash>:无真实会话,只本地清 */
    return [cid hasPrefix:@"local:menu-no-item:"];
}
- (NSString *)normTitle347:(NSString *)title {
    if (![title length]) return @"";
    NSMutableString *o = [NSMutableString string];
    for (NSUInteger i = 0; i < [title length]; i++) {
        unsigned short ch = [title characterAtIndex:i]; /* 桩头无unichar */
        if (ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' ||
            ch == 0x3000 || ch == 0x00A0) continue;
        [o appendString:[title substringWithRange:NSMakeRange(i, 1)]];
    }
    return o;
}
- (void)setTombstone347:(NSString *)cid title:(NSString *)title
                  value:(NSString *)value {
    if (![cid length]) return;
    [self setTombstone346:cid value:value];
    NSString *nt = [self normTitle347:title];
    if ([nt length] && ![nt isEqualToString:@"未命名对话"]) {
        /* build347 标题兜底墓碑:刮取cid漂移/合成键时按标题拦截复活;
           cid->标题键映射供失败撤墓碑时同步摘除,不只写不读 */
        NSString *tk = [@"title347:" stringByAppendingString:nt];
        [self setTombstone346:tk value:value];
        [[[self state347] objectForKey:@"titleKeyByCid347"]
            setObject:tk forKey:cid];
    }
}
- (void)removeTombstone347:(NSString *)cid {
    if (![cid length]) return;
    [_tombstones334 removeObjectForKey:cid];
    [_tombstoneAt346 removeObjectForKey:cid];
    NSMutableDictionary *map =
        [[self state347] objectForKey:@"titleKeyByCid347"];
    NSString *tk = [map objectForKey:cid];
    if (tk) { [_tombstones334 removeObjectForKey:tk];
              [_tombstoneAt346 removeObjectForKey:tk];
              [map removeObjectForKey:cid]; }
    [[[self state347] objectForKey:@"pendingDelete347"]
        removeObject:cid];
}
- (BOOL)pendingDeleteAll347 {
    return [[[self state347] objectForKey:@"pendingDeleteAll347"]
        boolValue];
}
- (void)setPendingDeleteAll347:(BOOL)on {
    [[self state347] setObject:[NSNumber numberWithBool:on]
                        forKey:@"pendingDeleteAll347"];
    if (on) [[self state347] setObject:[NSNumber numberWithDouble:
        [[NSDate date] timeIntervalSince1970]]
        forKey:@"deleteAllStartAt347"];
}
- (BOOL)isTombstoned347:(NSString *)cid title:(NSString *)title {
    /* build347 刮取/渲染读墓碑:精确id集合+pendingDeleteAll(非主行)+
       cid墓碑+标题兜底墓碑,四路任一命中即过滤防复活 */
    if ([[[self state347] objectForKey:@"pendingDelete347"]
            containsObject:(cid ?: @"")]) return YES;
    if ([self pendingDeleteAll347] && [cid length] &&
        ![self isMainNoDelete335:cid]) return YES;
    if ([self isTombstoned334:cid]) return YES;
    NSString *nt = [self normTitle347:title];
    if ([nt length]) {
        NSString *tk = [@"title347:" stringByAppendingString:nt];
        NSString *v = [_tombstones334 objectForKey:tk];
        if (v) {
            double age = [[NSDate date] timeIntervalSince1970] -
                [[_tombstoneAt346 objectForKey:tk] doubleValue];
            if (([v isEqualToString:@"verify346"] && age > 20) ||
                ([v isEqualToString:@"verifyAll347"] && age > 120))
                return NO; /* verify过期恢复行供重试 */
            return YES;
        }
    }
    return NO;
}
- (void)coverTouch347:(NSString *)key {
    /* build347 coverShot LRU:命中/插入移到队尾,超上限从队首逐条淘汰,
       不再整表清空(旧版>24 removeAllObjects封面全丢重截) */
    if (![key length]) return;
    NSMutableArray *ord =
        [[self state347] objectForKey:@"coverOrder347"];
    [ord removeObject:key];
    if ([_coverShots objectForKey:key]) [ord addObject:key];
    for (NSString *k in [_coverShots allKeys])
        if (![ord containsObject:k]) [ord insertObject:k atIndex:0];
    while ([_coverShots count] > 24 && [ord count]) {
        NSString *old = [ord objectAtIndex:0];
        [ord removeObjectAtIndex:0];
        [_coverShots removeObjectForKey:old];
    }
}
- (BOOL)isMuse318 { return _isMuse318; }
- (void)museLockFrame318:(CGRect)f {
    /* build336 六家展开底边统一:锁定框恒同步宿主统一框(底边=
       H-bottomInset-4,随快捷行数/键盘自适应),不再加载后只记
       origin留旧底边H-264压快捷栏。展开态VC已 setFrame 同框,
       此处只记账;后台态同框可视区内保活,展开/收起同尺寸不
       额外resize */
    if (!_isMuse318 || f.size.width < 10 || f.size.height < 10) return;
    _museFrame318 = [self clampWebFrame337:f]; /* build337 锁定框先钳,膨胀框不入账 */
    if (!_loginVisible) [self safeSetWebFrame337:_museFrame318 clearTransform:YES];
}
/* build337 frame钳制:尺寸恒<=屏尺寸,原点恒在屏邻域,非有限值回退
   Muse展开框/整屏。膨胀框(6933x9519)在此被截回合理范围。 */
- (CGRect)clampWebFrame337:(CGRect)f {
    CGRect scr = [[UIScreen mainScreen] bounds];
    if (scr.size.width < 1 || scr.size.height < 1) scr = CGRectMake(0, 0, 430, 932);
    CGFloat w = f.size.width, h = f.size.height;
    CGFloat x = f.origin.x, y = f.origin.y;
    if (!(w > 0) || !(h > 0) || w > scr.size.width + 4 || h > scr.size.height + 4 ||
        !(x > -scr.size.width) || !(x < scr.size.width) ||
        !(y > -scr.size.height) || !(y < scr.size.height)) {
        if (_isMuse318)
            return CGRectMake(12, scr.size.height > 800 ? 180 : 140,
                scr.size.width - 24,
                scr.size.height - 444 > 420 ? scr.size.height - 444 : 420);
        return scr;
    }
    if (w > scr.size.width) w = scr.size.width;
    if (h > scr.size.height) h = scr.size.height;
    if (x < -w + 40) x = -w + 40;
    if (y < -h + 40) y = -h + 40;
    if (x > scr.size.width - 40) x = scr.size.width - 40;
    if (y > scr.size.height - 40) y = scr.size.height - 40;
    return CGRectMake(x, y, w, h);
}
/* build337 安全写框:bounds+center与transform无关,展开/收起动画期
   写框不反放大bounds;后台态clearTransform先清collapsed残留。 */
- (void)safeSetWebFrame337:(CGRect)f clearTransform:(BOOL)clear337 {
    if (!_webView) return;
    CGRect cf = [self clampWebFrame337:f];
    if (clear337) [_webView setTransform:daIdentity337()];
    CGRect b = [_webView bounds];
    CGPoint c = [_webView center];
    CGFloat cx = cf.origin.x + cf.size.width / 2;
    CGFloat cy = cf.origin.y + cf.size.height / 2;
    if (b.size.width == cf.size.width && b.size.height == cf.size.height &&
        c.x == cx && c.y == cy) return; /* 同框不churn布局/不resize页面 */
    [_webView setBounds:CGRectMake(0, 0, cf.size.width, cf.size.height)];
    [_webView setCenter:CGPointMake(cx, cy)];
}
/* build337 全路自愈:attach/show/hide/scrape/park每轮查bounds与
   transform漂移,膨胀/残留当场定格回目标框并记账。展开态只修
   bounds膨胀不清transform(动画在飞),后台态清transform+定格。 */
- (void)healWebFrame337:(NSString *)why {
    if (!_webView) return;
    [self noteURL337];
    CGRect scr = [[UIScreen mainScreen] bounds];
    if (scr.size.width < 1 || scr.size.height < 1) scr = CGRectMake(0, 0, 430, 932);
    CGRect b = [_webView bounds];
    BOOL inflated = !(b.size.width > 0) || !(b.size.height > 0) ||
        b.size.width > scr.size.width + 4 || b.size.height > scr.size.height + 4;
    if (_loginVisible) {
        if (!inflated) return;
        CGRect target = _isMuse318 ? _museFrame318 : scr;
        daHostCrumb([[NSString stringWithFormat:
            @"build337 网页frame膨胀自愈 %@ why=%@ bounds=%.0fx%.0f -> %.0fx%.0f 展开态不清transform",
            _provider.providerId, why, b.size.width, b.size.height,
            target.size.width, target.size.height] UTF8String]);
        [self safeSetWebFrame337:target clearTransform:NO];
        return;
    }
    CGRect target = _isMuse318 ? [self clampWebFrame337:_museFrame318] : scr;
    CGAffineTransform t = [_webView transform];
    BOOL tDrift = t.a != 1 || t.b != 0 || t.c != 0 || t.d != 1 || t.tx != 0 || t.ty != 0;
    CGPoint c = [_webView center];
    BOOL cDrift = c.x != target.origin.x + target.size.width / 2 ||
                  c.y != target.origin.y + target.size.height / 2;
    BOOL sDrift = b.size.width != target.size.width ||
                  b.size.height != target.size.height;
    if (!inflated && !tDrift && !cDrift && !sDrift) return;
    daHostCrumb([[NSString stringWithFormat:
        @"build337 网页frame自愈 %@ why=%@ bounds=%.0fx%.0f center=%.0f,%.0f t=%.3f/%.0f,%.0f -> %.0f,%.0f %.0fx%.0f",
        _provider.providerId, why, b.size.width, b.size.height, c.x, c.y,
        t.a, t.tx, t.ty, target.origin.x, target.origin.y,
        target.size.width, target.size.height] UTF8String]);
    [self safeSetWebFrame337:target clearTransform:YES];
}
- (void)noteURL337 {
    NSString *u = [[_webView URL] absoluteString];
    if ([u length] && ![u isEqualToString:_lastURL337]) {
        [_lastURL337 release]; _lastURL337 = [u copy];
    }
}
/* build335 网页隐藏保活定格:后台态唯一口径=可视区内真实尺寸
   沉底+alpha0.001+不可交互+hidden=NO(不移出可视区防节流,
   不alpha0/hidden防WebKit停绘)。展开态(_loginVisible)不碰。
   只在漂移时写,刮取轮询每轮调用也不 churn 布局。 */
- (void)parkBackground335:(NSString *)why {
    if (!_webView) return;
    [self healWebFrame337:why]; /* build337 scrape/attach/hide全路frame自愈 */
    if (_loginVisible) return;
    daHostFocusGateResign431(_webView); /* build431 后台网页不得握键盘(发送窗口内除外) */
    BOOL drift = [_webView alpha] > 0.01 || [_webView isHidden] ||
        ((BOOL (*)(id, SEL))objc_msgSend)(_webView,
            @selector(isUserInteractionEnabled)); /* 桩头未声明getter */
    UIView *sup = [_webView superview];
    BOOL layerDrift = sup &&
        [[sup subviews] indexOfObject:_webView] != 0;
    if (!drift && !layerDrift) return;
    CGFloat wasAlpha = [_webView alpha];
    [_webView setHidden:NO];
    [_webView setAlpha:0.001];
    [_webView setUserInteractionEnabled:NO];
    if (sup) [sup sendSubviewToBack:_webView];
    if (!drift) return; /* 纯层级漂移只压不记,防布局轮次刷屏 */
    daHostCrumb([[NSString stringWithFormat:
        @"build335 网页后台停放定格 %@ why=%@ wasAlpha=%.3f frame=%.0f,%.0f %.0fx%.0f path=%@",
        _provider.providerId, why, wasAlpha,
        [_webView frame].origin.x, [_webView frame].origin.y,
        [_webView frame].size.width, [_webView frame].size.height,
        [[_webView URL] path] ?: @"-"] UTF8String]);
}
/* build335 网页面诊断面包屑:签名变化才记(path/尺寸/alpha/层级/
   UA类/登录探针态),不刷屏;DABootLog不入导出日志故走crumb。 */
- (void)webStateCrumb335:(NSString *)why {
    static NSMutableDictionary *lastSig335 = nil;
    if (!lastSig335) lastSig335 = [[NSMutableDictionary alloc] init];
    UIView *sup = [_webView superview];
    NSUInteger idx = sup ? [[sup subviews] indexOfObject:_webView] : 0;
    NSUInteger tot = sup ? [[sup subviews] count] : 0;
    NSString *sig = [NSString stringWithFormat:@"%d/%.3f/%lu/%lu/%.0fx%.0f/%@/%ld",
        _loginVisible, [_webView alpha], (unsigned long)idx,
        (unsigned long)tot, [_webView frame].size.width,
        [_webView frame].size.height, [[_webView URL] path] ?: @"-",
        (long)_loginProbeState291];
    if ([sig isEqualToString:[lastSig335 objectForKey:_provider.providerId]])
        return;
    [lastSig335 setObject:sig forKey:_provider.providerId];
    daHostCrumb([[NSString stringWithFormat:
        @"build335 网页面 %@ why=%@ shown=%d alpha=%.3f layer=%lu/%lu frame=%.0f,%.0f %.0fx%.0f path=%@ UA=%@ loginProbe=%ld",
        _provider.providerId, why, _loginVisible, [_webView alpha],
        (unsigned long)idx, (unsigned long)tot,
        [_webView frame].origin.x, [_webView frame].origin.y,
        [_webView frame].size.width, [_webView frame].size.height,
        [[_webView URL] path] ?: @"-",
        [_webView customUserAgent] ? @"写死" : @"系统默认",
        (long)_loginProbeState291] UTF8String]);
}
- (void)attachToContainer:(UIView *)container {
    if ([_webView superview] == container) {
        /* build335 同容器重挂(切AI回来activate必走)旧版整段早退,
           上次展开残留alpha1/顶层永不压回=网页透出叠原生。
           同容器也定格后台态;展开态park自带守卫不误压。 */
        [self parkBackground335:@"attach同容器"];
        [self webStateCrumb335:@"attach"];
        return;
    }
    {
        [_webView removeFromSuperview];
        /* 后台frame按整屏(同独立版几何):中卡高度较矮时豆包输入栏/发送钮
           落到可视区外,填字后麦克风不变发送、几何识别全落空 */
        CGRect cb = [[UIScreen mainScreen] bounds];
        if (cb.size.width < 1 || cb.size.height < 1) cb = CGRectMake(0, 0, 430, 932);
        if (_isMuse318) {
            /* build320 Muse后台:同展开框可视区内沉底alpha保活,
               尺寸不变不resize;展开只提层级+alpha=1 */
            if (!_loginVisible)
                [self safeSetWebFrame337:_museFrame318 clearTransform:YES];
            [_webView setAutoresizingMask:0];
        } else {
            [self safeSetWebFrame337:cb clearTransform:!_loginVisible];
            [_webView setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        }
        [container addSubview:_webView];
        [container sendSubviewToBack:_webView];
        /* build317 五家同路:后台停放恒alpha0.001不透残影,展开才alpha1;
           attach不许把上次展开的alpha1带进后台(切AI/收起后重挂)。
           build318 Muse除外:alpha恒1靠移出可视区收起 */
        if (!_loginVisible) {
            [_webView setHidden:NO];
            [_webView setAlpha:0.001]; /* build320 Muse后台同保活口径 */
            [_webView setUserInteractionEnabled:NO];
        }
        [self webStateCrumb335:@"attach新容器"]; /* build335 */
    }
}
- (void)loadIfNeeded {
    if (_loaded) return;
    _loaded = YES;
    DABootLog([NSString stringWithFormat:@"web load %@ %@", _provider.providerId, _provider.homeURL]);
    [_webView loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:_provider.homeURL]]];
}
- (void)reload { _loaded = YES; [_webView reload]; }

/* 登录层状态卡(DawnUI 设计):加载中/失败明示+重试,绝不空白。
   逻辑与界面分离:状态由导航/空白判定驱动,这里只呈现。 */
- (void)showLoginStatus424:(NSString *)text retry:(BOOL)retry {
    if (!_loginVisible) return;
    UIView *sup = [_webView superview];
    if (!sup) return;
    if (!_loginStatus424) {
        _loginStatus424 = [[UIView alloc] initWithFrame:[_webView frame]];
        [_loginStatus424 setBackgroundColor:[UIColor colorWithWhite:0.97 alpha:0.96]];
        [[_loginStatus424 layer] setCornerRadius:28];
        [[_loginStatus424 layer] setMasksToBounds:YES];
        _loginStatusLabel424 = [[UILabel alloc] initWithFrame:CGRectMake(28, 120, [_webView frame].size.width - 56, 120)];
        [_loginStatusLabel424 setNumberOfLines:0];
        [_loginStatusLabel424 setTextAlignment:NSTextAlignmentCenter];
        [_loginStatusLabel424 setFont:[UIFont systemFontOfSize:16]];
        [_loginStatusLabel424 setTextColor:[UIColor darkGrayColor]];
        [_loginStatus424 addSubview:_loginStatusLabel424];
        _loginRetry424 = [[UIButton buttonWithType:UIButtonTypeSystem] retain];
        [_loginRetry424 setFrame:CGRectMake(([_webView frame].size.width - 160) / 2, 260, 160, 48)];
        [_loginRetry424 setTitle:@"重新加载" forState:UIControlStateNormal];
        [_loginRetry424 setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [[_loginRetry424 titleLabel] setFont:[UIFont boldSystemFontOfSize:16]];
        [_loginRetry424 setBackgroundColor:[UIColor systemBlueColor]];
        [[_loginRetry424 layer] setCornerRadius:24];
        [[_loginRetry424 layer] setMasksToBounds:YES];
        [_loginRetry424 addTarget:self action:@selector(loginRetryTap424) forControlEvents:UIControlEventTouchUpInside];
        [_loginStatus424 addSubview:_loginRetry424];
    }
    [_loginStatus424 setFrame:[_webView frame]];
    [_loginStatusLabel424 setText:text];
    [_loginRetry424 setHidden:!retry];
    if ([_loginStatus424 superview] != sup) [sup addSubview:_loginStatus424];
    [sup bringSubviewToFront:_loginStatus424];
    [_loginStatus424 setAlpha:1];
}
- (void)hideLoginStatus424 {
    [_loginStatus424 removeFromSuperview];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(loginWatchdog424) object:nil];
}
- (void)loginRetryTap424 {
    _blankTries317 = 0; _recovering317 = NO;
    [self showLoginStatus424:[NSString stringWithFormat:@"正在重新加载 %@…", _provider.name] retry:NO];
    NSURL *u = [NSURL URLWithString:_provider.homeURL];
    if (u) [_webView loadRequest:[NSURLRequest requestWithURL:u cachePolicy:1 timeoutInterval:30]];
    else [_webView reload];
    [self performSelector:@selector(ensurePainted) withObject:nil afterDelay:1.0];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(loginWatchdog424) object:nil];
    [self performSelector:@selector(loginWatchdog424) withObject:nil afterDelay:10.0];
}
- (void)loginWatchdog424 {
    if (!_loginVisible) return;
    /* 10 秒还没画出来:明说卡在哪一步,不再空白等 */
    [self showLoginStatus424:_provider.proxyHint
        ? [NSString stringWithFormat:@"%@ 网页还没加载出来。\n该 AI 可能需要代理，请检查网络/代理后，再点重新加载。", _provider.name]
        : [NSString stringWithFormat:@"%@ 网页还没加载出来。\n请确认网络正常，再点重新加载。", _provider.name]
        retry:YES];
}
- (void)showLoginInContainer:(UIView *)container {
    [self attachToContainer:container];
    [self healWebFrame337:@"showLogin前"]; /* build337 膨胀框先定格再展开 */
    if (_isMuse318) {
        /* build318 Muse展开只挪origin回锁定框,尺寸/alpha不变不resize */
        [self safeSetWebFrame337:_museFrame318 clearTransform:NO];
    } else {
        [self safeSetWebFrame337:[container bounds] clearTransform:NO];
    }
    [container bringSubviewToFront:_webView];
    [_webView setHidden:NO];
    /* build336 Muse展开不先alpha1整页提顶:旧版此处alpha1+顶层,
       VC随后才压collapsed+alpha0,中间玻璃布局(applyGlass)刷帧
       即整页闪现叠原生。Muse保持alpha0,VC同拍设collapsed后
       动画淡入到1,完成定格+verifyWebAlpha317兜底;保活刮取
       不受影响(hidden=NO/真实尺寸不变)。五家原口径。 */
    [_webView setAlpha:(_isMuse318 ? 0.0 : 1.0)];
    [_webView setUserInteractionEnabled:YES];
    [[_webView scrollView] setZoomScale:1.0]; /* build240 防缩放残留把登录页推屏外 */
    [[_webView scrollView] setContentOffset:CGPointZero animated:NO];
_loginVisible = YES;
    daHostFocusGateSetVisible431(_webView, 1); /* build431 可见登录层可聚焦输入 */
    [self webStateCrumb335:@"showLogin"]; /* build335 展开记账,区分自动/手动看宿主按钮态 */
    daHostKillWKAccessory314(_webView); /* build314 登录页点输入框也不出^v勾条 */
    _paintReloaded = NO;
    _paintChecks240 = 0; /* build240 */
    _blankTries317 = 0; _recovering317 = NO; /* build317 手动展开给新恢复预算 */
    DABootLog([NSString stringWithFormat:@"web showLogin %@ frame=%.0fx%.0f url=%@",
        _provider.providerId, [_webView frame].size.width, [_webView frame].size.height,
        [[_webView URL] absoluteString]]);
    [self loadIfNeeded];
    [self showLoginStatus424:[NSString stringWithFormat:@"正在加载 %@…", _provider.name] retry:NO];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(loginWatchdog424) object:nil];
    [self performSelector:@selector(loginWatchdog424) withObject:nil afterDelay:10.0];
    /* page may have loaded unpainted in background: force repaint, and if the
       DOM is still empty shortly after reveal, reload once while visible.
       build318 Muse尺寸恒定不派resize,免页面重排丢消息挂载 */
    if (!_isMuse318)
        [_webView evaluateJavaScript:@"window.dispatchEvent(new Event('resize'))" completionHandler:nil];
    [self performSelector:@selector(ensurePainted) withObject:nil afterDelay:0.8];
}
- (NSString *)blankStatus317:(BOOL)final317 {
    /* build317 文案属实:豆包/DeepSeek/Kimi国内直连(proxyHint=NO)空白
       不误导查代理;只有真需代理家才提代理 */
    if (_provider.proxyHint) return @"网页空白，检查代理后重试";
    return final317 ? @"网页空白，检查网络后重试" : @"网页空白，正在自动恢复";
}
- (void)recoverBlank317:(NSString *)reason {
    /* build317 页面真空白自动恢复:有限次+退避,不无限reload;
       同一dataStore重载cookie不丢,登录态保留 */
    double now317 = [[NSDate date] timeIntervalSince1970];
    if (_recovering317) return;
    if (_blankTries317 >= 5 && now317 - _blankLast317 < 60) {
        DABootLog([NSString stringWithFormat:@"build317 空白恢复预算用尽 %@ reason=%@",
            _provider.providerId, reason]);
        return;
    }
    if (_blankTries317 >= 5) _blankTries317 = 0; /* 冷却后新预算 */
    _recovering317 = YES;
    DABootLog([NSString stringWithFormat:@"build317 空白恢复启动 %@ reason=%@ queue=%lu",
        _provider.providerId, reason, (unsigned long)[_sendQueue317 count]]);
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(ensurePainted) object:nil];
    [self performSelector:@selector(ensurePainted) withObject:nil afterDelay:0.3];
}
- (NSString *)ensureTurn443:(NSString *)turnId {
    if ([turnId length]) return turnId;
    return [NSString stringWithFormat:@"b443-%@-%ld-%llu",
        _provider.providerId ?: @"ai", (long)(++_sendSeq443),
        (unsigned long long)([[NSDate date] timeIntervalSince1970] * 1000.0)];
}
/* 排队丢弃失败回传:旧版队列满/超90秒/会话已变/点停止都静默丢,
   气泡永远等不到结果。现逐条合成失败回执带 turnId;delegate
   实现 turnId 变体时立即发(按 id 挂气泡不怕乱序),否则排在
   在途验证之后有序发,防旧 FIFO 回执消费错槽。 */
- (void)noteQueueDrop443:(NSString *)method detail:(NSString *)detail
                  turnId:(NSString *)turnId {
    DABootLog([NSString stringWithFormat:@"queue-drop443 %@ method=%@ turn=%@ %@",
        _provider.providerId, method, turnId ?: @"-", detail]);
    [_queueFail443 addObject:[NSDictionary dictionaryWithObjectsAndKeys:
        method ?: @"queue-drop443", @"method",
        detail ?: @"排队消息未发送", @"detail",
        turnId ?: @"", @"turnId", nil]];
    [self flushQueueFail443];
}
- (void)flushQueueFail443 {
    BOOL byTurn443 = [_delegate respondsToSelector:
        @selector(bridge:sendResultOk:method:detail:turnId:)];
    /* 等未转发回执的在途条先行(已超时转发的条目不堵队列失败) */
    if (!byTurn443) {
        for (NSUInteger i443 = 0; i443 < [_sendVerify332 count]; i443++)
            if (![[_sendVerify332 objectAtIndex:i443]
                    objectForKey:@"timeoutSent"]) return;
    }
    while ([_queueFail443 count]) {
        NSDictionary *f443 = [[_queueFail443 objectAtIndex:0] retain];
        [_queueFail443 removeObjectAtIndex:0];
        [self forwardSendResult332:NO
            method:[f443 objectForKey:@"method"]
            detail:[f443 objectForKey:@"detail"]
            turnId:[f443 objectForKey:@"turnId"]];
        [f443 release];
    }
}
/* 生成进展记账:正文增量/生成心跳都刷新 lastProgressAt443,
   长代码/生图只要还在出字或生成态在就不该被总时长硬杀;
   delegate 心跳节流 5 秒,生成结束立即报一次。 */
- (void)noteProgress443:(BOOL)generating {
    double now443 = [[NSDate date] timeIntervalSince1970];
    _lastProgressAt443 = now443;
    _bridgeGenerating443 = generating;
    if ((generating && now443 - _progressNotifyAt443 < 5.0)) return;
    _progressNotifyAt443 = now443;
    if ([_delegate respondsToSelector:@selector(bridge:didProgress443:)])
        [_delegate bridge:self didProgress443:generating];
}
- (void)persistLogin443:(NSInteger)state {
    if (state != 0 && state != 1) return;
    _lastKnownLogin443 = state;
    _lastKnownLoginAt443 = [[NSDate date] timeIntervalSince1970];
    NSUserDefaults *ud443 = [NSUserDefaults standardUserDefaults];
    NSString *k443 = [NSString stringWithFormat:@"daLogin443_%@",
        [_provider.providerId lowercaseString] ?: @""];
    [ud443 setObject:[NSNumber numberWithInteger:state] forKey:k443];
    [ud443 setObject:[NSNumber numberWithDouble:_lastKnownLoginAt443]
              forKey:[k443 stringByAppendingString:@"_at"]];
}
- (void)enqueueSend317:(NSString *)text retry:(BOOL)retry files:(NSArray *)files turnId:(NSString *)turnId {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:(text ? text : @"") forKey:@"text"];
    [d setObject:[NSNumber numberWithBool:retry] forKey:@"retry"];
    if (files) [d setObject:files forKey:@"files"];
    [d setObject:[NSNumber numberWithDouble:[[NSDate date] timeIntervalSince1970]] forKey:@"at"];
    [d setObject:(_currentConversationId ?: @"") forKey:@"cid431"]; /* build431 轮次校验 */
    [d setObject:(turnId ?: @"") forKey:@"turnId443"];
    /* 同 turnId 重入队(手动重试/重发路):先摘队列中原条,
       恢复后只发最新一条,不双发;被摘原条不报失败(已被
       本次重试取代,气泡仍等本轮结果) */
    if ([turnId length]) {
        for (NSInteger qi443 = (NSInteger)[_sendQueue317 count] - 1;
             qi443 >= 0; qi443--) {
            NSDictionary *old443 = [_sendQueue317 objectAtIndex:(NSUInteger)qi443];
            if ([[old443 objectForKey:@"turnId443"] isEqualToString:turnId]) {
                [_sendQueue317 removeObjectAtIndex:(NSUInteger)qi443];
                DABootLog([NSString stringWithFormat:
                    @"queue443 同turn重入队摘原条 %@ turn=%@",
                    _provider.providerId, turnId]);
            }
        }
    }
    while ([_sendQueue317 count] >= 16) { /* 空白恢复期反复发送不无限积压(含附件b64) */
        NSDictionary *drop443 = [[_sendQueue317 objectAtIndex:0] retain];
        [_sendQueue317 removeObjectAtIndex:0];
        [self noteQueueDrop443:@"queue-full443"
            detail:@"排队已满，这条没发出去，请重试"
            turnId:[drop443 objectForKey:@"turnId443"]];
        [drop443 release];
    }
    [_sendQueue317 addObject:d];
    if ([_delegate respondsToSelector:@selector(bridge:didFail:)])
        [_delegate bridge:self didFail:@"网页恢复中，恢复后自动发送"];
    [self recoverBlank317:@"send-queued"];
}
- (void)dispatchQueued317 {
    [self flushQueueFail443]; /* 丢弃失败先于下一条下发,回执顺序不乱 */
    if (![_sendQueue317 count]) return;
    NSDictionary *d = [[_sendQueue317 objectAtIndex:0] retain];
    [_sendQueue317 removeObjectAtIndex:0];
    /* build431 排队发送轮次校验:排队期间切了会话,旧消息不得
       发进新会话,丢弃并记账(用户可在原会话重发)。 */
    { NSString *qc431 = [d objectForKey:@"cid431"];
      if ([qc431 length] && [_currentConversationId length] &&
          ![qc431 isEqualToString:_currentConversationId] &&
          ![_currentConversationId hasSuffix:qc431] &&
          ![qc431 hasSuffix:_currentConversationId]) {
          DABootLog([NSString stringWithFormat:
              @"build431 排队发送丢弃 会话已变 %@ -> %@",
              qc431, _currentConversationId]);
          [self noteQueueDrop443:@"queue-stale-cid443"
              detail:@"排队期间已切换对话，这条没发出去，请在原对话重发"
              turnId:[d objectForKey:@"turnId443"]];
          [d release];
          [self dispatchQueued317];
          return;
      } }
    double age317 = [[NSDate date] timeIntervalSince1970] -
        [[d objectForKey:@"at"] doubleValue];
    if (age317 > 90) {
        DABootLog([NSString stringWithFormat:@"build317 排队发送过期丢弃 %@ age=%.0fs",
            _provider.providerId, age317]);
        [self noteQueueDrop443:@"queue-expired443"
            detail:@"网页恢复超时（排队超90秒），这条没发出去，请重试"
            turnId:[d objectForKey:@"turnId443"]];
        [d release];
        [self dispatchQueued317];
        return;
    }
    DABootLog([NSString stringWithFormat:@"build317 恢复后自动重发 %@ age=%.0fs left=%lu",
        _provider.providerId, age317, (unsigned long)[_sendQueue317 count]]);
    NSArray *files317 = [d objectForKey:@"files"];
    if (files317) [self sendText:[d objectForKey:@"text"] files:files317
                          turnId:[d objectForKey:@"turnId443"]];
    else [self sendText:[d objectForKey:@"text"]
                   retry:[[d objectForKey:@"retry"] boolValue]
                  turnId:[d objectForKey:@"turnId443"]];
    [d release];
    if ([_sendQueue317 count])
        [self performSelector:@selector(dispatchQueued317) withObject:nil afterDelay:0.6];
}
/* 本轮是否仍在空白恢复队列:-1=不在队;>=0=距90s过期还剩秒数。
   发送看门狗/宿主轮询定案前必查:在队期间不得定案失败,
   否则用户重试后队列又自动发原消息=重复发送。 */
- (double)queuedRemaining443:(NSString *)turnId {
    if (![turnId length]) return -1;
    double now443 = [[NSDate date] timeIntervalSince1970];
    for (NSUInteger i443 = 0; i443 < [_sendQueue317 count]; i443++) {
        NSDictionary *d443 = [_sendQueue317 objectAtIndex:i443];
        if (![[d443 objectForKey:@"turnId443"] isEqualToString:turnId])
            continue;
        double age443 = now443 - [[d443 objectForKey:@"at"] doubleValue];
        double left443 = 90.0 - age443;
        return left443 > 0 ? left443 : 0;
    }
    return -1;
}
/* 手动重试同 turnId:摘掉队列中原条(不报失败,已被重试取代),
   防重试发出后恢复路再自动发原条双发。返回摘掉条数。 */
- (NSInteger)cancelQueuedTurn443:(NSString *)turnId {
    if (![turnId length]) return 0;
    NSInteger n443 = 0;
    for (NSInteger i443 = (NSInteger)[_sendQueue317 count] - 1;
         i443 >= 0; i443--) {
        NSDictionary *d443 = [_sendQueue317 objectAtIndex:(NSUInteger)i443];
        if ([[d443 objectForKey:@"turnId443"] isEqualToString:turnId]) {
            [_sendQueue317 removeObjectAtIndex:(NSUInteger)i443];
            n443++;
        }
    }
    if (n443) DABootLog([NSString stringWithFormat:
        @"queue443 重试取消排队原条 %@ turn=%@ n=%ld",
        _provider.providerId, turnId, (long)n443]);
    return n443;
}
/* 过期扫描:恢复预算用尽后 dispatchQueued317 可能不再被触发,
   队列条会无限躺着。看门狗延期到期时调此:超90s的逐条丢弃
   并带 turnId 明示失败(同 dispatch 过期口径),未过期的不动。 */
- (void)expireQueued443 {
    double now443 = [[NSDate date] timeIntervalSince1970];
    for (NSInteger i443 = (NSInteger)[_sendQueue317 count] - 1;
         i443 >= 0; i443--) {
        NSDictionary *d443 = [[_sendQueue317 objectAtIndex:(NSUInteger)i443] retain];
        double age443 = now443 - [[d443 objectForKey:@"at"] doubleValue];
        if (age443 > 90) {
            [_sendQueue317 removeObjectAtIndex:(NSUInteger)i443];
            DABootLog([NSString stringWithFormat:
                @"queue443 过期扫描丢弃 %@ age=%.0fs turn=%@",
                _provider.providerId, age443,
                [d443 objectForKey:@"turnId443"] ?: @"-"]);
            [self noteQueueDrop443:@"queue-expired443"
                detail:@"网页恢复超时（排队超90秒），这条没发出去，请重试"
                turnId:[d443 objectForKey:@"turnId443"]];
        }
        [d443 release];
    }
}
- (void)preflightSend317:(NSString *)text retry:(BOOL)retry files:(NSArray *)files turnId:(NSString *)turnId {
    /* build317 发送前探活:桥在+可见输入框在才直发;页面真空白
       (桥缺失/DOM空/无输入框)排队+自动恢复,不再直落发送失败。
       alpha假空白不影响DOM探活,展开alpha由VC状态机保证=1。 */
    DAWebBridge *me = self;
    NSString *t317 = [[text copy] autorelease];
    NSArray *f317 = files ? [[files copy] autorelease] : nil;
    NSString *turn443 = [[turnId copy] autorelease];
    [_webView evaluateJavaScript:
        @"(function(){try{var els=document.querySelectorAll('textarea,[contenteditable=\"true\"],[contenteditable=\"\"],[role=\"textbox\"],input[type=\"text\"],input:not([type])');"
        @"var comp=0;for(var i=0;i<els.length;i++){var e=els[i];var r=e.getBoundingClientRect();"
        @"var st=getComputedStyle(e);if(r.width>=60&&r.height>=14&&st.display!=='none'&&st.visibility!=='hidden'&&!e.disabled){comp=1;break;}}"
        @"return (window.__daBridge?1:0)+'|'+comp;}catch(e){return '0|0';}})()"
        completionHandler:^(id result, NSError *error) {
            NSString *r = [result isKindOfClass:[NSString class]] ? result : @"";
            NSArray *p = [r componentsSeparatedByString:@"|"];
            BOOL bridge317 = [p count] > 0 && [[p objectAtIndex:0] integerValue] > 0;
            BOOL comp317 = [p count] > 1 && [[p objectAtIndex:1] integerValue] > 0;
            if (bridge317 && comp317) {
                daHostFocusGateArmSend431(me->_webView, 12); /* build431 填字/点键窗口 */
                NSMutableDictionary *a = [NSMutableDictionary dictionary];
                [a setObject:(t317 ? t317 : @"") forKey:@"text"];
                if ([turn443 length]) [a setObject:turn443 forKey:@"turnId"];
                if (f317) {
                    [a setObject:f317 forKey:@"files"];
                    [me cmd:@"sendWithFiles" args:a];
                } else {
                    [a setObject:[NSNumber numberWithBool:retry] forKey:@"retry"];
                    [me cmd:@"send" args:a];
                }
            } else {
                DABootLog([NSString stringWithFormat:
                    @"build317 发送探活空白排队 %@ bridge=%d composer=%d err=%@",
                    me->_provider.providerId, bridge317, comp317,
                    error ? [error localizedDescription] : @"-"]);
                [me enqueueSend317:t317 retry:retry files:f317 turnId:turn443];
            }
        }];
}
- (void)ensurePainted {
    /* build317 豆包展开空白定案:展开alpha/frame状态机本身恢复=1
       (VC hostShowWebLayer动画+完成定格),截图整片空白+右下极淡影
       是透明网页/玻璃透出原生层,页面DOM真空白;旧ensurePainted只在
       展开时跑、reload两轮后只报「检查代理」每8秒空查不再恢复,
       后台发送更无恢复路。现:展开/后台恢复同路,判定认可见输入框
       或(文本>=40且按钮>=2),壳文本不误判已画;恢复有限5轮退避
       (reload->直达home忽略缓存->reload->直达->停),恢复后排队
       发送自动重发;文案按proxyHint属实,豆包直连不提代理。 */
    if (!_loginVisible && !_recovering317) return;
    DAWebBridge *me = self;
    [_webView evaluateJavaScript:
        @"(function(){try{var b=document.body;var t=b?(b.innerText||'').replace(/\\s+/g,'') :'';"
        @"var els=document.querySelectorAll('textarea,[contenteditable=\"true\"],[contenteditable=\"\"],[role=\"textbox\"],input[type=\"text\"],input:not([type])');"
        @"var inp=0;for(var i=0;i<els.length;i++){var e=els[i];var r=e.getBoundingClientRect();"
        @"var st=getComputedStyle(e);if(r.width>=60&&r.height>=14&&st.display!=='none'&&st.visibility!=='hidden'){inp=1;break;}}"
        @"var btn=document.querySelectorAll('button,[role=button],a[href]').length;"
        @"return t.length+'|'+inp+'|'+btn+'|'+document.readyState+'|'+location.host+location.pathname+'|'+(window.__daBridge?1:0);"
        @"}catch(e){return '0|0|0|err||0';}})()"
        completionHandler:^(id result, NSError *error) {
            if (!me->_loginVisible && !me->_recovering317) return;
            NSString *r = [result isKindOfClass:[NSString class]] ? result : @"";
            NSArray *parts = [r componentsSeparatedByString:@"|"];
            NSInteger len = [parts count] > 0 ? [[parts objectAtIndex:0] integerValue] : 0;
            NSInteger inp = [parts count] > 1 ? [[parts objectAtIndex:1] integerValue] : 0;
            NSInteger btn = [parts count] > 2 ? [[parts objectAtIndex:2] integerValue] : 0;
            BOOL painted = (inp > 0 || (len >= 40 && btn >= 2));
            DABootLog([NSString stringWithFormat:
                @"web ensurePainted build317 %@ tries=%ld len=%ld inp=%ld btn=%ld painted=%d r=%@ err=%@",
                me->_provider.providerId, (long)me->_blankTries317,
                (long)len, (long)inp, (long)btn, painted, r,
                error ? [error localizedDescription] : @"-"]);
            if (painted) {
                [me hideLoginStatus424];
                me->_blankTries317 = 0; me->_recovering317 = NO;
                me->_paintChecks240 = 0;
                if ([me->_sendQueue317 count])
                    [me performSelector:@selector(dispatchQueued317)
                             withObject:nil afterDelay:0.4];
                return;
            }
            me->_blankTries317++;
            me->_blankLast317 = [[NSDate date] timeIntervalSince1970];
            me->_paintChecks240 = me->_blankTries317;
            NSInteger t317 = me->_blankTries317;
            if (t317 > 5) {
                me->_recovering317 = NO;
                DABootLog([NSString stringWithFormat:@"build317 空白恢复5轮仍空白停 %@",
                    me->_provider.providerId]);
                if ([me->_delegate respondsToSelector:@selector(bridge:didFail:)])
                    [me->_delegate bridge:me didFail:[me blankStatus317:YES]];
                [me loginWatchdog424];
                return; /* 有限次:停,不无限reload;手动展开/再发给新预算 */
            }
            if (t317 == 3 &&
                [me->_delegate respondsToSelector:@selector(bridge:didFail:)])
                [me->_delegate bridge:me didFail:[me blankStatus317:NO]];
            double delays317[5] = {2.5, 4.5, 8.0, 15.0, 30.0};
            if (t317 == 2 || t317 == 4) {
                NSURL *u = [NSURL URLWithString:me->_provider.homeURL];
                DABootLog([NSString stringWithFormat:@"build317 空白直达home忽略缓存 %@ round=%ld",
                    me->_provider.providerId, (long)t317]);
                if (u) [me->_webView loadRequest:
                    [NSURLRequest requestWithURL:u
                        cachePolicy:1 /* NSURLRequestReloadIgnoringLocalCacheData,手写头无枚举 */
                        timeoutInterval:30]];
            } else {
                DABootLog([NSString stringWithFormat:@"build317 空白reload %@ round=%ld",
                    me->_provider.providerId, (long)t317]);
                me->_paintReloaded = YES;
                [me->_webView reload];
            }
            [me performSelector:@selector(ensurePainted) withObject:nil
                     afterDelay:delays317[t317 - 1]];
        }];
}

/* build291 登录根因(日志build289:Muse登录态恒-1从未落盘,豆包/DeepSeek
   正常):登录确认只靠桥JS checkLogin上报,桥未注入/未启动/漏报时原生
   永远确认中。原生探针直查DOM不依赖__daBridge。
   build332 登录假阳性收紧(286口径不回退:可见聊天输入框无密码仍是
   已登录证据,残留「登录」字样不挡豆包):①登录表单输入框(手机/
   验证码/账号/邮箱占位,或在含密码/手机号/登录钮的form/弹窗内)
   不算聊天框;②登录页路径上只有输入框不判已登录;③匿名家
   (Gemini/ChatGPT)输入框 alone 不判,须账号头像/账户入口+无登录
   钮(强)或底部输入框+无登录钮连探两次(弱);④弱证据(非底部
   输入框/仅登录钮无输入框)连探两次一致才落态,防加载壳/迟渲染
   误判;⑤未知(-1)永不覆盖已确认态、不通知delegate;⑥桥JS
   needLogin/loggedIn只作提示触发原生核查,原生有结论以原生为准,
   原生未知且无已确认态时提示连核两次才落态,已有已确认态时
   未知+反向提示不覆盖。 */
- (BOOL)applyLogin332:(NSInteger)state strong:(BOOL)strong source:(NSString *)src notify:(BOOL)notify {
    if (state != 0 && state != 1) return NO; /* 未知不覆盖已确认 */
    /* 匿名/游客误判已登录收紧:已登录只认强证据(账号入口+
       无登录钮/非游客家底部输入框/回复·历史·已验证发送实证)。
       弱证据(匿名家底部输入框无登录钮、桥 loggedIn 提示、
       非底部输入框)连探两次也不落已登录,只报未知继续探,
       已确认态不被未知覆盖(下方未知口径不变)。 */
    if (state == 1 && !strong) {
        _loginWeakState332 = -2; _loginWeakStreak332 = 0;
        [self museLoginLogKind:@"weak-not-login" line:
            [NSString stringWithFormat:
            @"login443 弱证据不判已登录 %@ src=%@ confirmed=%ld",
            _provider.providerId, src, (long)_loginProbeState291]];
        return NO;
    }
    /* build431 证据过期口径统一:近120s有强实证(回复/历史/
       发送)时,探针强判未登录(登录层展开见密码框等)不覆盖
       已确认已登录;证据超120s后照常落定,真掉登录不被旧
       证据永久挡住。 */
    if (state == 0 && _loginProbeState291 == 1 &&
        _loginStrongEvidenceAt332 > 0 &&
        [[NSDate date] timeIntervalSince1970] -
            _loginStrongEvidenceAt332 < 120) {
        [self museLoginLogKind:@"evidence-fresh" line:
            [NSString stringWithFormat:
            @"build431 登录证据未过期拦截 %@ state0忽略 src=%@ evidenceAge=%.0fs",
            _provider.providerId, src,
            [[NSDate date] timeIntervalSince1970] -
                _loginStrongEvidenceAt332]];
        return NO;
    }
    if (state == _loginProbeState291) { _loginWeakState332 = -2; _loginWeakStreak332 = 0;
        if (strong) [self persistLogin443:state]; /* 强确认刷新上次已知时刻 */
        return YES; }
    if (!strong) {
        if (_loginWeakState332 == state) _loginWeakStreak332++;
        else { _loginWeakState332 = state; _loginWeakStreak332 = 1; }
        if (_loginWeakStreak332 < 2) {
            [self museLoginLogKind:@"weak-streak" line:
                [NSString stringWithFormat:
                @"build332 登录弱证据待连核 %@ state=%ld streak=%ld src=%@ confirmed=%ld",
                _provider.providerId, (long)state, (long)_loginWeakStreak332, src,
                (long)_loginProbeState291]];
            return NO;
        }
    }
    _loginWeakState332 = -2; _loginWeakStreak332 = 0;
    _loginProbeState291 = state;
    [self persistLogin443:state]; /* 落定即落盘上次已知态+时刻 */
    /* build431 强判已登录刷新证据时刻;落定未登录清证据,
       防旧证据在下轮又拦截真状态。 */
    if (state == 1 && strong)
        _loginStrongEvidenceAt332 = [[NSDate date] timeIntervalSince1970];
    if (state == 0) _loginStrongEvidenceAt332 = 0;
    DABootLog([NSString stringWithFormat:@"build332 登录态落定 %@ state=%ld strong=%d src=%@",
        _provider.providerId, (long)state, strong, src]);
    if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)])
        [_delegate bridge:self diagnostic:[NSString stringWithFormat:
            @"build332 登录态 %@ state=%ld src=%@", _provider.providerId, (long)state, src]];
    if (notify && state == 1 && [_delegate respondsToSelector:@selector(bridgeLoggedIn:)])
        [_delegate bridgeLoggedIn:self];
    else if (notify && state == 0 && [_delegate respondsToSelector:@selector(bridgeNeedsLogin:)])
        [_delegate bridgeNeedsLogin:self];
    return YES;
}
- (void)noteLoginEvidence332:(NSString *)why {
    /* build286实证:助手回复/生成/已验证发送(非匿名家)、历史列表
       (含匿名家,匿名无账号历史)本身即已登录,强证据直接落定 */
    BOOL anon332 = [_provider.providerId isEqualToString:@"gemini"] ||
                   [_provider.providerId isEqualToString:@"chatgpt"];
    if (anon332 && ![why isEqualToString:@"conversations"]) return;
    /* 游客可聊家(Kimi/千问):游客也能出回复/发送成功,消息与
       发送实证不算已登录;千问未真机核对,历史列表也可能游客
       本地可见,一律不作登录实证,只认账号入口探针。Kimi 历史
       列表保留实证(游客无账号历史)。 */
    if ([_provider.providerId isEqualToString:@"qianwen"]) return;
    if ([_provider.providerId isEqualToString:@"kimi"] &&
        ![why isEqualToString:@"conversations"]) return;
    _loginStrongEvidenceAt332 = [[NSDate date] timeIntervalSince1970];
    if (_loginProbeState291 != 1)
        [self applyLogin332:1 strong:YES source:why notify:YES];
}
- (void)probeLogin291 { [self probeLogin332Force:NO hint:-2]; }
- (void)probeLogin332Force:(BOOL)force hint:(NSInteger)hint {
    double now291 = [[NSDate date] timeIntervalSince1970];
    if (!force && now291 - _loginProbeAt291 < 2.5) return;
    _loginProbeAt291 = now291;
    if (hint == 0 || hint == 1) { _loginHint332 = hint; _loginHintAt332 = now291; }
    DAWebBridge *me = self;
    [_webView evaluateJavaScript:
        @"(function(){try{"
        @"function vis(e,w,h){if(!e)return false;var r=e.getBoundingClientRect();"
        @"var s=getComputedStyle(e);return r.width>=w&&r.height>=h&&"
        @"s.display!=='none'&&s.visibility!=='hidden'&&parseFloat(s.opacity||'1')>0.05;}"
        @"function exactLogin(el){var t=((el.innerText||el.textContent||'')+'').replace(/\\s+/g,'');"
        /* build431 ChatGPT 匿名态是「登录/注册」双钮:注册/免费注册/
           sign up 必须同认登录入口,否则匿名误判已登录 */
        @"return t==='登录'||t==='立即登录'||t==='注册'||t==='免费注册'||/^log ?in$/i.test(t)||/^sign ?in$/i.test(t)||/^sign ?up$/i.test(t)||/^register$/i.test(t);}"
        @"var comp=0,bottom=0,loginForm=0,els=document.querySelectorAll('textarea,[contenteditable=\"true\"],"
        @"[contenteditable=\"\"],[role=\"textbox\"],input[type=\"text\"],input:not([type])');"
        @"for(var i=0;i<els.length;i++){var e=els[i];if(!vis(e,60,14)||e.disabled)continue;"
        @"var ph=((e.getAttribute('placeholder')||'')+' '+(e.getAttribute('aria-label')||''));"
        @"if(/搜索|search|手机|验证码|账号|帐户|邮箱|密码|phone|verification|account|e-?mail|password|登录|log ?in|sign ?in/i.test(ph))continue;"
        @"var lf=0,anc=e;for(var up=0;up<6&&anc;up++){anc=anc.parentElement;if(!anc)break;"
        @"if(anc.tagName==='FORM'||anc.getAttribute('role')==='dialog'||anc.getAttribute('role')==='alertdialog'){"
        @"if(anc.querySelector('input[type=\"password\"],input[type=\"tel\"]'))lf=1;"
        @"else{var bs2=anc.querySelectorAll('button,a,[role=\"button\"]');"
        @"for(var q=0;q<bs2.length;q++)if(vis(bs2[q],24,18)&&exactLogin(bs2[q])){lf=1;break;}}"
        @"if(lf)break;}}"
        @"comp=1;loginForm=lf;"
        @"var r=e.getBoundingClientRect();"
        @"if(r.bottom>=window.innerHeight*0.62)bottom=1;"
        @"if(bottom&&!lf)break;}"
        @"var pwd=0,ps=document.querySelectorAll('input[type=\"password\"]');"
        @"for(var j=0;j<ps.length;j++)if(vis(ps[j],60,14)){pwd=1;break;}"
        @"var lb=0,bs=document.querySelectorAll('button,a,[role=\"button\"]');"
        @"for(var k=0;k<bs.length;k++){if(!vis(bs[k],24,18))continue;"
        @"if(exactLogin(bs[k])){lb=1;break;}}"
        /* build431 账号入口只认账号/账户/profile 语义与
           user-avatar:任意 avatar 图(助手头像/消息头像)不算
           已登录证据,ChatGPT 匿名对话里助手头像恒在。 */
        @"var acct=0,as=document.querySelectorAll('[aria-label*=\"账号\"],[aria-label*=\"账户\"],"
        @"[aria-label*=\"个人中心\"],[aria-label*=\"退出登录\"],"
        @"[aria-label*=\"account\" i],[aria-label*=\"profile\" i],"
        @"[class*=\"user-avatar\" i]');"
        @"for(var m=0;m<as.length;m++){var ar=as[m].getBoundingClientRect();"
        @"if(vis(as[m],16,16)&&ar.width<=72&&ar.height<=72){acct=1;break;}}"
        @"var len=document.body?((document.body.innerText||'').replace(/\\s+/g,'').length):0;"
        @"return comp+'|'+pwd+'|'+lb+'|'+(window.__daBridge?1:0)+'|'+len+'|'+location.pathname"
        @"+'|'+acct+'|'+bottom+'|'+loginForm;"
        @"}catch(e){return '0|0|0|0|0|err|0|0|0';}})()"
        completionHandler:^(id result, NSError *error) {
            NSString *r = [result isKindOfClass:[NSString class]] ? result : @"";
            NSArray *p = [r componentsSeparatedByString:@"|"];
            if ([p count] < 9) return;
            NSInteger comp = [[p objectAtIndex:0] integerValue];
            NSInteger pwd = [[p objectAtIndex:1] integerValue];
            NSInteger lb = [[p objectAtIndex:2] integerValue];
            NSInteger bridge = [[p objectAtIndex:3] integerValue];
            NSInteger len = [[p objectAtIndex:4] integerValue];
            NSString *path = [p objectAtIndex:5];
            NSInteger acct = [[p objectAtIndex:6] integerValue];
            NSInteger bottom = [[p objectAtIndex:7] integerValue];
            NSInteger loginForm = [[p objectAtIndex:8] integerValue];
            /* 游客可聊家:Gemini/ChatGPT 匿名 + Kimi/千问游客均有
               输入框可发,输入框在场不算已登录。旧版千问/Kimi 不在
               匿名名单,comp+bottom 强判已登录且无视登录钮,游客
               误报已登录根源。现四家同口径:账号入口+无登录钮才
               强判已登录,登录钮在场无账号入口弱判未登录(连探
               两次落定),其余未知不假报。豆包残留登录字样口径
               (build286)不变,不进此名单。 */
            BOOL anon291 = [me->_provider.providerId isEqualToString:@"gemini"] ||
                           [me->_provider.providerId isEqualToString:@"chatgpt"] ||
                           [me->_provider.providerId isEqualToString:@"kimi"] ||
                           [me->_provider.providerId isEqualToString:@"qianwen"];
            BOOL loginPage291 = [path rangeOfString:@"login"].location != NSNotFound ||
                [path rangeOfString:@"signin"].location != NSNotFound ||
                [path rangeOfString:@"sign-in"].location != NSNotFound ||
                [path rangeOfString:@"auth"].location != NSNotFound;
            NSInteger state = -1; BOOL strong = NO;
            if (pwd || (loginForm && lb) || (loginPage291 && !comp)) { state = 0; strong = YES; }
            else if (comp && acct && !lb && !loginForm && !loginPage291) { state = 1; strong = YES; }
            else if (anon291 && comp && lb && !acct && !loginForm && !loginPage291) { state = 0; } /* 游客:登录钮在场无账号入口,弱判连核 */
            /* Muse与桥museLoginState统一:登录钮在场不判已登录
               (桥need优先),豆包残留登录字样口径不变 */
            else if (!anon291 && comp && bottom && !loginForm && !loginPage291 &&
                     !(me->_isMuse318 && lb)) { state = 1; strong = YES; }
            /* 匿名/游客家底部输入框+无登录钮、非底部输入框:
               都是弱证据,只报未知(state 保持 -1)不判已登录,
               等账号入口/历史实证等强证据;登录钮被收进菜单
               时匿名态也长这样,连探两次同样不落态 */
            else if (comp && !lb && bottom && !loginForm && !loginPage291) { state = -1; }
            else if (!anon291 && comp && !loginForm && !loginPage291) { state = -1; }
            else if (!comp && lb && len >= 20) { state = 0; } /* 仅登录钮弱,防加载壳 */
            BOOL applied = NO;
            if (state == 0 || state == 1) {
                me->_loginHint332 = -2;
                applied = [me applyLogin332:state strong:strong
                    source:[NSString stringWithFormat:@"probe comp=%ld pwd=%ld lb=%ld acct=%ld bottom=%ld lf=%ld len=%ld path=%@",
                        (long)comp, (long)pwd, (long)lb, (long)acct, (long)bottom,
                        (long)loginForm, (long)len, path] notify:YES];
            } else if (me->_loginHint332 == 0 || me->_loginHint332 == 1) {
                /* build431 证据过期:已确认已登录但强证据超15min
                   且桥提示 needLogin,未知探针不再永久保旧态,
                   走下方弱证据连核落定;证据新鲜时口径不变。 */
                BOOL stale431 = me->_loginProbeState291 == 1 &&
                    me->_loginHint332 == 0 &&
                    (me->_loginStrongEvidenceAt332 <= 0 ||
                     [[NSDate date] timeIntervalSince1970] -
                         me->_loginStrongEvidenceAt332 > 900);
                if ((me->_loginProbeState291 == 0 ||
                     me->_loginProbeState291 == 1) && !stale431) {
                    [me museLoginLogKind:@"unknown-keep" line:
                        [NSString stringWithFormat:
                        @"build332 登录未知不覆盖 %@ hint=%ld confirmed=%ld comp=%ld lb=%ld path=%@",
                        me->_provider.providerId, (long)me->_loginHint332,
                        (long)me->_loginProbeState291, (long)comp, (long)lb, path]];
                    me->_loginHint332 = -2; applied = YES;
                } else if (me->_loginHint332 == 1) {
                    /* 桥 loggedIn 提示+原生未知=弱证据,不判已登录
                       只报未知;清提示继续探,等强证据落定 */
                    [me museLoginLogKind:@"hint-weak" line:
                        [NSString stringWithFormat:
                        @"login443 桥提示弱证据不判已登录 %@ comp=%ld lb=%ld acct=%ld path=%@",
                        me->_provider.providerId, (long)comp, (long)lb,
                        (long)acct, path]];
                    me->_loginHint332 = -2;
                } else if ([[NSDate date] timeIntervalSince1970] - me->_loginHintAt332 < 15) {
                    applied = [me applyLogin332:me->_loginHint332 strong:NO
                        source:@"bridge-hint-native-unknown" notify:YES];
                    if (applied) me->_loginHint332 = -2;
                } else me->_loginHint332 = -2;
            }
            if (!applied && me->_loginProbeTries291 < 8) {
                me->_loginProbeTries291++;
                if (!bridge && len > 50 && me->_loginProbeTries291 >= 3 &&
                    !me->_loginProbeReloaded291) {
                    me->_loginProbeReloaded291 = YES;
                    if ([me->_delegate respondsToSelector:@selector(bridge:diagnostic:)])
                        [me->_delegate bridge:me diagnostic:[NSString stringWithFormat:
                            @"build291 桥未注入重载一次 %@ len=%ld", me->_provider.providerId, (long)len]];
                    [me->_webView reload];
                }
                [me performSelector:@selector(probeLogin291) withObject:nil afterDelay:3.0];
            }
        }];
}
/* 生成文件下载判定:shouldPerformDownload 最优先;其次用户点开的
   文件扩展名/下载端点。图片/视频/音频链接不自动改下载(预览优先),
   除非网页明确 download 属性触发 shouldPerformDownload。 */
- (BOOL)isDownloadURL460:(NSURL *)url action:(WKNavigationAction *)action {
    if (action && [action respondsToSelector:@selector(shouldPerformDownload)] &&
        [action shouldPerformDownload]) return YES;
    if (!url) return NO;
    NSString *scheme = [[url scheme] lowercaseString];
    if ([scheme isEqualToString:@"blob"] || [scheme isEqualToString:@"data"])
        return action && [action navigationType] == WKNavigationTypeLinkActivated;
    if (![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"http"])
        return NO;
    if (!action || [action navigationType] != WKNavigationTypeLinkActivated)
        return NO;
    NSString *ext = [[url pathExtension] lowercaseString];
    NSArray *exts = [NSArray arrayWithObjects:@"pdf",@"doc",@"docx",@"xls",
        @"xlsx",@"ppt",@"pptx",@"zip",@"rar",@"7z",@"tar",@"gz",@"tgz",
        @"txt",@"md",@"csv",@"json",@"xml",@"epub",@"apk",@"ipa",@"dmg",
        @"exe",@"msi",@"rtf",@"odt",@"ods",@"odp",nil];
    if ([exts containsObject:ext]) return YES;
    NSString *p = [[url path] lowercaseString];
    NSString *q = [[url query] lowercaseString] ?: @"";
    return [p rangeOfString:@"/download"].location != NSNotFound ||
           [q rangeOfString:@"download=1"].location != NSNotFound ||
           [q rangeOfString:@"attachment=1"].location != NSNotFound;
}
- (NSString *)downloadName460:(NSURL *)url suggested:(NSString *)suggested {
    if ([suggested length]) return suggested;
    NSString *last = [url lastPathComponent];
    if ([last length] && ![last isEqualToString:@"/"]) {
        NSString *dec = [last stringByRemovingPercentEncoding];
        if ([dec length]) return dec;
        return last;
    }
    return [NSString stringWithFormat:@"%@生成文件", _provider.name ?: @"AI"];
}
- (void)noteDownload460:(id)download {
    if (!download) return;
    if (!_downloads460) _downloads460 = [[NSMutableDictionary alloc] init];
    if ([download respondsToSelector:@selector(setDelegate:)])
        [download setDelegate:self];
    NSString *key = [NSString stringWithFormat:@"%p", (void *)download];
    if (![_downloads460 objectForKey:key])
        [_downloads460 setObject:[NSMutableDictionary dictionary] forKey:key];
    DABootLog([NSString stringWithFormat:@"WKDownload接管 %@ key=%@",
        _provider.providerId, key]);
    daHostCrumb([[NSString stringWithFormat:@"WKDownload接管 %@",
        _provider.providerId] UTF8String]);
}
- (void)toggleCalibration460:(NSString *)why {
    /* afterLoad/新对话后回读校准:diagnostic 触发桥 toggleState,
       VC 按落盘期望态重放一次不一致项;延迟等新页药丸渲染。 */
    DABootLog([NSString stringWithFormat:@"toggle校准 %@ why=%@",
        _provider.providerId, why ?: @""]);
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(requestDiagnostic) object:nil];
    [self performSelector:@selector(requestDiagnostic)
               withObject:nil afterDelay:0.9];
}
- (void)hideLogin {
    daHostFocusGateSetVisible431(_webView, 0); /* build431 收起即摘登记+交还键盘 */
    /* build193: showLogin shrank frame to container; restore full-screen
       background geometry or Doubao composer/send sit off-viewport. */
    CGRect cb = [[UIScreen mainScreen] bounds];
    if (_isMuse318) {
        /* build320 Muse收起:同框可视区内沉底alpha保活,不透残影
           也不被判不可见节流刮取 */
        [self safeSetWebFrame337:_museFrame318 clearTransform:YES]; /* build337 先清transform再定格,不反放大 */
        [_webView setHidden:NO]; [_webView setAlpha:0.001];
    } else {
        if (cb.size.width > 1 && cb.size.height > 1)
            [self safeSetWebFrame337:cb clearTransform:YES];
        [_webView setHidden:NO]; [_webView setAlpha:0.001]; /* build285 残影:0.01大字透过透明消息层,0.001保活不透字 */
    }
    [_webView setUserInteractionEnabled:NO];
    if ([_webView superview]) [[_webView superview] sendSubviewToBack:_webView];
    _loginVisible = NO;
    [self hideLoginStatus424];
    [self parkBackground335:@"hideLogin"]; /* build335 定格+漂移记账 */
    [self webStateCrumb335:@"hideLogin"]; /* build335 */
    _loginProbeTries291 = 0; [self probeLogin291]; /* build291 登录层收起即探 */
    [self refreshConversations];
    [self scrapeMessages];
}
- (BOOL)loginVisible { return _loginVisible; }

/* JSON-arg command channel: window.__daBridge.cmd("name", {...}) */
- (void)cmd:(NSString *)name args:(NSDictionary *)args {
    if (!args) args = [NSDictionary dictionary];
    if ([name isEqualToString:@"send"] || [name isEqualToString:@"sendWithFiles"])
        [self beginSendVerify332:[args objectForKey:@"text"]
                           files:[args objectForKey:@"files"]
                          turnId:[args objectForKey:@"turnId"]]; /* build332 */
    NSError *err = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:args options:0 error:&err];
    NSString *json = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}";
    NSString *js = [NSString stringWithFormat:
        @"window.__daBridge?window.__daBridge.cmd(\"%@\",%@):false", name, json];
    [json release];
    DAWebBridge *me = self;
    [_webView evaluateJavaScript:js completionHandler:^(id r, NSError *e) {
        /* build317 evaluateJavaScript报错不吞:桥断点进日志定位 */
        if (e) DABootLog([NSString stringWithFormat:
            @"build317 cmd报错 %@ %@ err=%@", me->_provider.providerId,
            name, [e localizedDescription]]);
        /* 桥 cmd 已知命令 return true/分支内 return undefined 都算
           接受;只有未知命令显式 return false 才报未接受 */
        BOOL accepted460 = !([r isKindOfClass:[NSNumber class]] &&
                             ![r boolValue]);
        if (!e && !accepted460) {
            /* 未知命令/桥未注入不静默:后台刷新只记日志,用户动作明示。
               send/sendWithFiles 走下方排队恢复,不在此重复报错。 */
            DABootLog([NSString stringWithFormat:
                @"cmd未接受 %@ %@ bridge=%@", me->_provider.providerId,
                name, r ?: @"nil"]);
            NSArray *userCmds460 = [NSArray arrayWithObjects:
                @"newConversation",@"newSideChat484",
                @"switchConversation",@"stop",
                @"regenerate",@"renameConversation",@"search",
                @"setToggle",@"like",@"dislikeFeedback",@"editResend",
                @"openAttachment",@"clickSide",@"playMsg",
                @"fetchSources",nil];
            if ([userCmds460 containsObject:name] &&
                [me->_delegate respondsToSelector:@selector(bridge:didFail:)])
                [me->_delegate bridge:me didFail:
                    @"网页还没准备好，操作没执行"];
        }
    }];
    if ([name isEqualToString:@"send"] || [name isEqualToString:@"sendWithFiles"]) {
        /* build317 桥未注入(页面空白/重载中)send不静默丢:排队+恢复,
           恢复后自动重发;旧reload+2.5s盲补发与恢复路双发已删 */
        [_webView evaluateJavaScript:@"!!window.__daBridge"
            completionHandler:^(id r, NSError *e) {
                if (![r boolValue]) {
                    DABootLog(@"build317 send bridge missing queue+recover");
                    /* build332 本次下发转排队,摘掉其验证条目防35秒误报超时;
                       恢复重发时cmd重新登记 */
                    /* 按 turnId 精确摘本条验证登记(同文连发按文本摘会
                       摘错条),无 turnId 才退回文本匹配 */
                    NSString *turn443 = [args objectForKey:@"turnId"];
                    for (NSInteger i332 = (NSInteger)[me->_sendVerify332 count] - 1; i332 >= 0; i332--) {
                        NSMutableDictionary *c332 = [me->_sendVerify332 objectAtIndex:(NSUInteger)i332];
                        BOOL hit443 = [turn443 length]
                            ? [[c332 objectForKey:@"turnId443"] isEqualToString:turn443]
                            : [[c332 objectForKey:@"text"] isEqualToString:([args objectForKey:@"text"] ?: @"")];
                        if (![c332 objectForKey:@"resultOk"] && hit443) {
                            [me->_sendVerify332 removeObjectAtIndex:(NSUInteger)i332]; break;
                        }
                    }
                    [me enqueueSend317:[args objectForKey:@"text"]
                                 retry:[[args objectForKey:@"retry"] boolValue]
                                 files:[args objectForKey:@"files"]
                                turnId:turn443];
                }
            }];
    }
}
- (void)refreshTrailing347 { /* build347 节流尾随合并只跑一次 */
    [[self state347] setObject:[NSNumber numberWithBool:NO]
                        forKey:@"refreshTrailing347"];
    [[self state347] setObject:[NSNumber numberWithDouble:
        [[NSDate date] timeIntervalSince1970]] forKey:@"lastRefreshAt347"];
    [self probeLogin291];
    [self cmd:@"refreshConversations" args:nil];
}
- (void)refreshConversations {
    /* build347 scrape/左刷新节流合并:0.8s内重复刷新合并为一次尾随,
       不丢最后一次(回读对账靠它),不密发cmd挤占删除/发送通道 */
    double now347 = [[NSDate date] timeIntervalSince1970];
    double last347 = [[[self state347] objectForKey:@"lastRefreshAt347"]
        doubleValue];
    if (last347 > 0 && now347 - last347 < 0.8) {
        if (![[[self state347] objectForKey:@"refreshTrailing347"]
                boolValue]) {
            [[self state347] setObject:[NSNumber numberWithBool:YES]
                                forKey:@"refreshTrailing347"];
            [NSObject cancelPreviousPerformRequestsWithTarget:self
                selector:@selector(refreshTrailing347) object:nil];
            [self performSelector:@selector(refreshTrailing347)
                       withObject:nil afterDelay:(0.8 - (now347 - last347))];
        }
        return;
    }
    [self refreshTrailing347];
}
/* build323 Muse专属接口层回调:归一模型直交共有delegate合并链,
   旧evaluate刮取胶水整段删除不留双路。 */
- (void)claudeInterface:(DAClaudeInterface *)it
    didScrapeMessages:(NSArray *)messages
       conversationId:(NSString *)cid generating:(BOOL)gen {
    (void)it;
    { /* 进展记账同 messages 路:内容签名变或生成中即刷新 */
      unsigned long long sig443 = [messages count];
      for (NSUInteger i443 = 0; i443 < [messages count]; i443++) {
          DAMessage *mm443 = [messages objectAtIndex:i443];
          sig443 += [mm443.content length] * 131ULL +
              [mm443.attachments count] * 17ULL;
      }
      NSString *sigS443 = [NSString stringWithFormat:@"%llu", sig443];
      if (gen || ![sigS443 isEqualToString:_lastContentSig443]) {
          [_lastContentSig443 release];
          _lastContentSig443 = [sigS443 copy];
          [self noteProgress443:gen];
      } else _bridgeGenerating443 = gen;
    }
    if ([cid isEqualToString:@"/"]) cid = @"muse-main"; /* build333 主聊天稳定cid */
    if ([cid length]) self.currentConversationId = cid; /* build325 cid空不覆盖 */
    [self museScrapeConfirm:messages generating:gen
                        cid:self.currentConversationId];
    if ([_delegate respondsToSelector:
            @selector(bridge:didUpdateMessages:conversationId:generating:)])
        [_delegate bridge:self didUpdateMessages:messages
            conversationId:self.currentConversationId generating:gen];
}
- (void)claudeInterfaceBridgeMissing:(DAClaudeInterface *)it {
    (void)it;
    [self recoverBlank317:@"claude-interface-nobridge323"];
}
- (void)scrapeTrailing347 { /* build347 节流尾随 */
    [[self state347] setObject:[NSNumber numberWithBool:NO]
                        forKey:@"scrapeTrailing347"];
    [[self state347] setObject:[NSNumber numberWithDouble:0]
                        forKey:@"lastScrapeAt347"];
    [self scrapeMessages];
}
- (void)scrapeMessages {
    /* build335 后台停放自愈:非展开态每轮刮取定格alpha/层级,
       任一路径(切页残留/布局抢写)把网页抬回alpha1,1.5s内压回
       不透;展开态_loginVisible守卫不误压。签名面包屑同轮。 */
    /* perf470 节流判定前移:0.4s内被合并的重复刮取不再先做停放+
       状态面包屑(日志/布局写),合并路只登记尾随 */
    /* build347 scrape节流合并:0.4s内重复刮取合并一次尾随(封面回填/
       收起/回调密发不叠cmd),尾随必跑不丢最后一刮 */
    { double now347 = [[NSDate date] timeIntervalSince1970];
      double last347 = [[[self state347] objectForKey:@"lastScrapeAt347"]
          doubleValue];
      if (last347 > 0 && now347 - last347 < 0.4) {
          if (![[[self state347] objectForKey:@"scrapeTrailing347"]
                  boolValue]) {
              [[self state347] setObject:[NSNumber numberWithBool:YES]
                                  forKey:@"scrapeTrailing347"];
              [NSObject cancelPreviousPerformRequestsWithTarget:self
                  selector:@selector(scrapeTrailing347) object:nil];
              [self performSelector:@selector(scrapeTrailing347)
                         withObject:nil
                         afterDelay:(0.4 - (now347 - last347))];
          }
          return;
      }
      [[self state347] setObject:[NSNumber numberWithDouble:now347]
                          forKey:@"lastScrapeAt347"]; }
    [self parkBackground335:@"scrape"];
    [self webStateCrumb335:@"scrape"];
    if (_isMuse318) {
        if (!_claudeIf323) { /* build325 接口nil当场补建,不向nil静默发 */
            daHostCrumb("build325 Muse接口nil当场补建");
            if (_webView) _claudeIf323 = [[DAClaudeInterface alloc]
                initWithWebView:_webView
                delegate:(id<DAClaudeInterfaceDelegate>)self];
            if (!_claudeIf323) {
                daHostCrumb("build325 Muse接口补建失败 webView=nil 进恢复路");
                [self recoverBlank317:@"claude-interface-rebuild-fail325"];
                return;
            }
        }
        [_claudeIf323 scrapeNow]; return;
    } /* build323 专属接口单一入口 */
    [self cmd:@"scrapeMessages" args:nil];
    /* build317 桥活着探针:__daBridge不在=注入失败/页面空白,
       进恢复路(有限次)不静默等;探活节流防每刮一探 */
    double now317 = [[NSDate date] timeIntervalSince1970];
    if (now317 - _blankLast317 < 5 && _recovering317) return;
    DAWebBridge *me = self;
    [_webView evaluateJavaScript:@"!!window.__daBridge"
        completionHandler:^(id r, NSError *e) {
            if (![r boolValue]) {
                DABootLog([NSString stringWithFormat:
                    @"build317 桥不在探活 %@ err=%@", me->_provider.providerId,
                    e ? [e localizedDescription] : @"-"]);
                [me recoverBlank317:@"bridge-missing-scrape"];
            }
        }];
}
- (void)switchConversation:(NSString *)cid { [self cmd:@"switchConversation" args:[NSDictionary dictionaryWithObject:(cid?cid:@"") forKey:@"id"]]; }
- (void)newConversation {
    [self cmd:@"newConversation" args:nil];
    if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)])
        [_delegate bridge:self diagnostic:@"toggle-calibration460 newConversation"];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(requestDiagnostic) object:nil];
    [self performSelector:@selector(requestDiagnostic)
               withObject:nil afterDelay:2.4];
}
- (void)newSideChat484 {
    /* build484 旁聊专用:桥 JS 直达 https://muse.ai/thread/new
       并以路由+返回主聊天钮+空消息+输入框四证回 verified;
       桥未注入时 cmd 会明示未接受,宿主门控按 1/3/6/10s 重试,
       不再像 build483 首发命令丢失后只等 5s 又导航首页。 */
    [self cmd:@"newSideChat484" args:nil];
}
- (BOOL)meaningfulText460:(NSString *)text {
    NSString *t = [[text ?: @""
        stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]]
        stringByReplacingOccurrencesOfString:@"\u200b" withString:@""];
    t = [t stringByReplacingOccurrencesOfString:@"\u200c" withString:@""];
    t = [t stringByReplacingOccurrencesOfString:@"\u200d" withString:@""];
    t = [t stringByReplacingOccurrencesOfString:@"\ufeff" withString:@""];
    return [t length] > 0;
}
- (void)sendText:(NSString *)text { [self sendText:text retry:NO]; }
- (void)sendText:(NSString *)text retry:(BOOL)retry {
    [self sendText:text retry:retry turnId:nil];
}
- (void)sendText:(NSString *)text retry:(BOOL)retry turnId:(NSString *)turnId {
    turnId = [self ensureTurn443:turnId];
    if (![self meaningfulText460:text]) {
        [self forwardSendResult332:NO method:@"empty460"
            detail:@"消息是空的，没有发送" turnId:turnId];
        return;
    }
    if (!_loginVisible && !_isMuse318) { /* build318 Muse发送不改frame尺寸 */
        CGRect cb = [[UIScreen mainScreen] bounds];
        if (cb.size.width > 1 && cb.size.height > 1 &&
            ([_webView frame].size.width != cb.size.width ||
             [_webView bounds].size.height != cb.size.height))
            [self safeSetWebFrame337:cb clearTransform:YES]; /* build337 */
    }
    daHostKillWKAccessory314(_webView); /* build314 发送填字focus前再压,防内容视图晚建漏网 */
    daHostFocusGateArmSend431(_webView, 12); /* build431 显式发送可聚焦 composer */
    DABootLog([NSString stringWithFormat:@"send native->web %@ retry=%d len=%lu turn=%@",
        _provider.providerId, retry, (unsigned long)[text length], turnId]);
    [self preflightSend317:text retry:retry files:nil turnId:turnId]; /* build317 探活后直发/排队恢复 */
}
/* build300 发送逻辑:托盘附件随发送下桥注入网页(桥构造File塞进
   file input触发上传),发送路径永不点file input弹系统文件选择器。
   只下发name/mime/b64,本地path不进网页。 */
- (void)sendText:(NSString *)text files:(NSArray *)files {
    [self sendText:text files:files turnId:nil];
}
- (void)sendText:(NSString *)text files:(NSArray *)files turnId:(NSString *)turnId {
    turnId = [self ensureTurn443:turnId];
    if (![self meaningfulText460:text] && ![files count]) {
        [self forwardSendResult332:NO method:@"empty460"
            detail:@"消息是空的，没有发送" turnId:turnId];
        return;
    }
    if (!_loginVisible && !_isMuse318) { /* build318 Muse发送不改frame尺寸 */
        CGRect cb = [[UIScreen mainScreen] bounds];
        if (cb.size.width > 1 && cb.size.height > 1 &&
            ([_webView frame].size.width != cb.size.width ||
             [_webView bounds].size.height != cb.size.height))
            [self safeSetWebFrame337:cb clearTransform:YES]; /* build337 */
    }
    NSMutableArray *clean = [NSMutableArray array];
    /* 附件内存上限明示:宿主托盘总上限 24MB 文件(b64 约 32MB),
       桥侧再封 b64 总长 34MB 防其它入口整读大文件多份拷贝
       (原生字符串+JSON+JS 字符串+解码字节)把进程顶爆;超限
       明示失败回执,不排队不下桥。 */
    unsigned long long b64Total443 = 0;
    for (NSUInteger i = 0; i < [files count]; i++) {
        NSDictionary *f = [files objectAtIndex:i];
        if (![f isKindOfClass:[NSDictionary class]]) continue;
        id b64v443 = [f objectForKey:@"b64"];
        NSString *b64s443 = [b64v443 isKindOfClass:[NSString class]]
            ? b64v443 : @"";
        b64Total443 += [b64s443 length];
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        [d setObject:([f objectForKey:@"name"] ?: @"attachment") forKey:@"name"];
        [d setObject:([f objectForKey:@"mime"] ?: @"application/octet-stream") forKey:@"mime"];
        [d setObject:b64s443 forKey:@"b64"];
        [clean addObject:d];
    }
    if (b64Total443 > 34ULL * 1024 * 1024) {
        DABootLog([NSString stringWithFormat:
            @"attachment-too-large443 %@ b64Total=%llu turn=%@",
            _provider.providerId, b64Total443, turnId]);
        [self forwardSendResult332:NO method:@"attachment-too-large443"
            detail:@"附件太大了（总上限24MB），没发送"
            turnId:turnId];
        return;
    }
    daHostKillWKAccessory314(_webView); /* build314 带附件发送同样先压表单条 */
    daHostFocusGateArmSend431(_webView, 12); /* build431 显式发送可聚焦 composer */
    DABootLog([NSString stringWithFormat:@"build300 sendWithFiles native->web %@ files=%lu len=%lu turn=%@",
        _provider.providerId, (unsigned long)[clean count],
        (unsigned long)[text length], turnId]);
    [self preflightSend317:text retry:NO files:clean turnId:turnId]; /* build317 同上,附件随队 */
}
- (void)stopGenerating {
    /* 点停止清待发队列:排队未发的逐条回失败(带 turnId),不许
       停止后恢复路又把旧消息自动发出去;在途已下桥的由 JS
       epoch 取消尝试+网页停止钮处理。 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(dispatchQueued317) object:nil];
    while ([_sendQueue317 count]) {
        NSDictionary *q443 = [[_sendQueue317 objectAtIndex:0] retain];
        [_sendQueue317 removeObjectAtIndex:0];
        [self noteQueueDrop443:@"stopped443"
            detail:@"已停止，排队消息未发送"
            turnId:[q443 objectForKey:@"turnId443"]];
        [q443 release];
    }
    [self cmd:@"stop" args:nil];
}
- (void)regenerate { [self cmd:@"regenerate" args:nil]; }
- (void)regenerateAtIndex:(NSInteger)idx {
    [self cmd:@"regenerate" args:[NSDictionary dictionaryWithObject:
        [NSNumber numberWithInteger:idx] forKey:@"index"]];
}
/* build332 双浏览器:展示聊天一个+后台隐藏任务一个(六家同)。
   删除走后台通道与当前聊天并行互不干扰;按需建(首删才建,与本桥
   同 dataStore 登录态共享,第二账号不串主账号),空闲60秒释放。
   后台通道消息只放行diagnostic/clearAllProgress/error,消息/会话
   列表永不进模型防串台。 */
- (void)ensureTaskWeb332 {
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(releaseTaskWeb332) object:nil];
    if (_taskWeb332) return;
    WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
    [cfg setWebsiteDataStore:daDataStoreForProvider(_provider)];
    _taskUcc332 = [[WKUserContentController alloc] init];
    [_taskUcc332 removeScriptMessageHandlerForName:_provider.handlerName]; /* build347 监听去重 */
    [_taskUcc332 addScriptMessageHandler:self name:_provider.handlerName];
    if (_provider.bridgeResource) {
        NSString *path = [[NSBundle mainBundle]
            pathForResource:_provider.bridgeResource ofType:@"js"];
        NSString *js = path ? [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil] : nil;
        if (js) {
            /* 桥白名单:后台删除任务桥同套域名守卫,不裸注 */
            WKUserScript *script = [[WKUserScript alloc]
                initWithSource:[self guardedBridgeJS:js]
                injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
                forMainFrameOnly:YES];
            [_taskUcc332 addUserScript:script];
            [script release];
        }
    }
    [cfg setUserContentController:_taskUcc332];
    [[cfg preferences] setJavaScriptEnabled:YES];
    [cfg setAllowsInlineMediaPlayback:YES];
    CGRect cb = [[UIScreen mainScreen] bounds];
    if (cb.size.width < 1) cb = CGRectMake(0, 0, 430, 932);
    _taskWeb332 = [[WKWebView alloc] initWithFrame:cb configuration:cfg];
    [cfg release];
    [_taskWeb332 setNavigationDelegate:self];
    [_taskWeb332 setUIDelegate:self];
    [_taskWeb332 setHidden:NO];
    [_taskWeb332 setAlpha:0.001];
    [_taskWeb332 setOpaque:NO];
    [_taskWeb332 setUserInteractionEnabled:NO];
    if (!_isMuse318 && ![_provider.providerId isEqualToString:@"gemini"] &&
        ![_provider.providerId isEqualToString:@"qianwen"])
        [_taskWeb332 setCustomUserAgent:@"Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1"];
    /* build431 Gemini/build438 千问任务页同主窗:系统默认 UA */
    daHostKillWKAccessory314(_taskWeb332);
    UIView *host = [_webView superview];
    if (host) { [host addSubview:_taskWeb332]; [host sendSubviewToBack:_taskWeb332]; }
    _taskReady332 = NO;
    [_taskWeb332 loadRequest:[NSURLRequest requestWithURL:
        [NSURL URLWithString:_provider.homeURL]]];
    [self performSelector:@selector(taskLoadTimeout334) withObject:nil afterDelay:15.0]; /* build334 加载超时明示销毁不常驻 */
    DABootLog([NSString stringWithFormat:
        @"build332 后台任务浏览器建 %@ 删除通道与聊天分离", _provider.providerId]);
}
/* build346 墓碑清理:verify346(部分成功/取消后回读窗)20s过期恢复行,
   pending超360s(看门狗300s外)过期,confirmed留600s防陈旧刮取复活;
   总数上限256,超限先清最旧confirmed/verify,pending不挤(删除中)。 */
- (void)pruneTombstones346 {
    double now = [[NSDate date] timeIntervalSince1970];
    for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease]) {
        NSString *v = [_tombstones334 objectForKey:k];
        double at = [[_tombstoneAt346 objectForKey:k] doubleValue];
        if (!at) continue;
        double age = now - at;
        if (([v isEqualToString:@"verify346"] && age > 20) ||
            ([v isEqualToString:@"verifyAll347"] && age > 120) ||
            (([v isEqualToString:@"pending"] ||
              [v isEqualToString:@"pendingAll346"]) && age > 360) ||
            ([v isEqualToString:@"confirmed"] && age > 600)) {
            /* build347 verifyAll347=一键删done待回读窗120s,过期未确认
               恢复行不假成功;过期同步摘pendingDelete集合 */
            [_tombstones334 removeObjectForKey:k];
            [_tombstoneAt346 removeObjectForKey:k];
            [[[self state347] objectForKey:@"pendingDelete347"]
                removeObject:k];
        }
    }
    while ([_tombstones334 count] > 256) {
        NSString *oldest = nil; double oldestAt = 0;
        for (NSString *k in [_tombstones334 allKeys]) {
            NSString *v = [_tombstones334 objectForKey:k];
            if ([v isEqualToString:@"pending"] ||
                [v isEqualToString:@"pendingAll346"]) continue;
            double at = [[_tombstoneAt346 objectForKey:k] doubleValue];
            if (!oldest || at < oldestAt) { oldest = k; oldestAt = at; }
        }
        if (!oldest) break; /* 全是删除中不挤 */
        [_tombstones334 removeObjectForKey:oldest];
        [_tombstoneAt346 removeObjectForKey:oldest];
        [[[self state347] objectForKey:@"pendingDelete347"]
            removeObject:oldest]; /* build347 */
    }
}
- (void)setTombstone346:(NSString *)cid value:(NSString *)value {
    if (![cid length]) return;
    [_tombstones334 setObject:value forKey:cid];
    [_tombstoneAt346 setObject:[NSNumber numberWithDouble:
        [[NSDate date] timeIntervalSince1970]] forKey:cid];
}
- (BOOL)isTombstoned334:(NSString *)cid {
    if (![cid length]) return NO;
    /* build347 墓碑只写不读修:pendingDelete精确集合+pendingDeleteAll
       标志在此统一读,刮取/幂等/渲染全路拦截复活(主行除外) */
    if ([[[self state347] objectForKey:@"pendingDelete347"]
            containsObject:cid]) return YES;
    if ([self pendingDeleteAll347] && ![self isMainNoDelete335:cid])
        return YES;
    double now = [[NSDate date] timeIntervalSince1970];
    for (NSString *k in [_tombstones334 allKeys]) {
        if (![k length] || !([k isEqualToString:cid] ||
            [k hasSuffix:cid] || [cid hasSuffix:k])) continue;
        /* build346 verify回读窗过期即恢复,不等清理轮次;
           build347 verifyAll347待回读窗120s同理 */
        NSString *tv347 = [_tombstones334 objectForKey:k];
        double tage347 = now - [[_tombstoneAt346 objectForKey:k] doubleValue];
        if (([tv347 isEqualToString:@"verify346"] && tage347 > 20) ||
            ([tv347 isEqualToString:@"verifyAll347"] && tage347 > 120))
            continue;
        return YES;
    }
    return NO;
}
- (void)cancelSendQueues334 {
    [_sendVerify332 removeAllObjects]; /* 排队条由下方 stopGenerating 逐条回失败清掉 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(pollSendVerify332) object:nil];
    [self stopGenerating];
    DABootLog([NSString stringWithFormat:@"build334 删当前先停生成清发送队列 %@", _provider.providerId]);
}
- (void)releaseTaskWeb332 {
    if (!_taskWeb332) return;
    if ([_taskQueue332 count] || _taskBusy334) { /* build334 忙/队列未空不释放 */
        [self performSelector:@selector(releaseTaskWeb332)
                   withObject:nil afterDelay:10.0];
        return;
    }
    [self destroyTaskWeb334];
}
- (void)destroyTaskWeb334 {
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskLoadTimeout334) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(releaseTaskWeb332) object:nil];
    if (!_taskWeb332) { _taskReady332 = NO; return; }
    [_taskWeb332 stopLoading];
    [_taskUcc332 removeScriptMessageHandlerForName:_provider.handlerName];
    [_taskWeb332 setNavigationDelegate:nil];
    [_taskWeb332 setUIDelegate:nil];
    [_taskWeb332 removeFromSuperview];
    [_taskWeb332 release]; _taskWeb332 = nil;
    [_taskUcc332 release]; _taskUcc332 = nil;
    _taskReady332 = NO;
    DABootLog([NSString stringWithFormat:
        @"build334 后台删除器销毁 %@ 不常驻", _provider.providerId]);
}
- (void)scheduleTaskRelease334 {
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(releaseTaskWeb332) object:nil];
    if (![_taskQueue332 count] && !_taskBusy334)
        [self performSelector:@selector(releaseTaskWeb332)
                   withObject:nil afterDelay:5.0];
}
/* 主聊天只认稳定 id/path:muse-main/后缀-main、根/主页路径。
   标题恰叫「主聊天」的真实对话不算主聊天,可正常切换/删除;
   idx_<n>_主聊天这类标题拼 id 也不再当主行。 */
- (BOOL)isMainNoDelete335:(NSString *)cid {
    if (![cid length]) return YES;
    if ([cid isEqualToString:@"muse-main"] ||
        [cid isEqualToString:@"/"] ||
        [cid isEqualToString:@"main"]) return YES;
    if ([cid hasSuffix:@"-main"] &&
        [cid rangeOfString:@"/"].location == NSNotFound) return YES;
    NSString *s = cid;
    NSRange hash = [s rangeOfString:@"#"];
    if (hash.location != NSNotFound) s = [s substringToIndex:hash.location];
    NSRange q = [s rangeOfString:@"?"];
    if (q.location != NSNotFound) s = [s substringToIndex:q.location];
    NSRange scheme = [s rangeOfString:@"://"];
    if (scheme.location != NSNotFound) {
        NSString *rest = [s substringFromIndex:scheme.location + 3];
        NSRange slash = [rest rangeOfString:@"/"];
        s = slash.location == NSNotFound ? @""
            : [rest substringFromIndex:slash.location];
    }
    while ([s length] > 1 && [s hasSuffix:@"/"])
        s = [s substringToIndex:[s length] - 1];
    NSArray *roots = [NSArray arrayWithObjects:@"", @"/", @"/home",
        @"/index", @"/new", @"/chat", @"/c", @"/app", @"/main",
        @"home", @"index", @"new", @"chat", @"app", nil];
    return [roots containsObject:s];
}
- (int)aiIdx335 {
    /* 茶话会第二账号槽位 7:宿主左卡/删除通道按 0..6 守卫忽略,
       不顶替主账号桥注册;顺序与宿主 kMxAssistants 一致 */
    NSArray *order = [NSArray arrayWithObjects:@"muse", @"doubao",
        @"deepseek", @"kimi", @"gemini", @"chatgpt", @"qianwen", nil];
    if ([_provider.providerId isEqualToString:@"muse-group"]) return 7;
    if ([_provider.providerId hasPrefix:@"muse-role-"]) {
        /* 角色窗口槽位:deepseek8/kimi9/gemini10/chatgpt11/qianwen12/muse13 */
        NSString *rk = [_provider.providerId substringFromIndex:10];
        NSArray *roles = [NSArray arrayWithObjects:@"deepseek", @"kimi",
            @"gemini", @"chatgpt", @"qianwen", @"muse", nil];
        NSUInteger ri = [roles indexOfObject:rk];
        return ri == NSNotFound ? 13 : (int)(8 + ri);
    }
    NSUInteger i = [order indexOfObject:_provider.providerId ?: @""];
    return i == NSNotFound ? 0 : (int)i;
}
/* build335 unsupported 不是删除失败:不交 delegate(VC 会拼
   「删除失败」进左页失败横幅+重试队列),直达宿主信息明示口,
   宿主撤墓碑恢复行、不留重试档。返回YES=已截住。 */
- (BOOL)routeUnsupported335:(NSDictionary *)info {
    NSString *stage = [[info objectForKey:@"stage"]
        isKindOfClass:[NSString class]] ? [info objectForKey:@"stage"] : @"";
    NSString *ev = [[info objectForKey:@"evidence"]
        isKindOfClass:[NSString class]] ? [info objectForKey:@"evidence"] : @"";
    if (![stage isEqualToString:@"unsupported"] &&
        [ev rangeOfString:@"不支持删除"].location == NSNotFound &&
        [ev rangeOfString:@"无删除入口"].location == NSNotFound)
        return NO;
    DABootLog([NSString stringWithFormat:
        @"build335 unsupported不进失败横幅/重试 %@ stage=%@ ev=%@",
        _provider.providerId, stage, ev]);
    daHostLeftNote334([self aiIdx335], "unsupported335");
    return YES;
}
- (void)finishTask334:(NSDictionary *)info { [self finishTask334:info destroyWeb:NO]; }
- (void)finishTask334:(NSDictionary *)info destroyWeb:(BOOL)destroy334 {
    /* build334 终态:清busy/看门狗,失败撤墓碑恢复列表,成功墓碑转confirmed */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskWatchdog334) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskTotalWatchdog347) object:nil]; /* build347 总超时分离 */
    NSDictionary *cur = [[_taskCurrent334 retain] autorelease];
    [_taskCurrent334 release]; _taskCurrent334 = nil; _taskBusy334 = NO;
    NSString *name = [cur objectForKey:@"name"];
    NSString *cid = [[cur objectForKey:@"args"] objectForKey:@"id"];
    id okObj = [info objectForKey:@"ok"]; /* JS JSON 类型不可信 */
    BOOL ok = ([okObj isKindOfClass:[NSNumber class]] ||
               [okObj isKindOfClass:[NSString class]]) ? [okObj boolValue] : NO;
    BOOL isAll346 = [name isEqualToString:@"deleteAllConversations"];
    if ([name isEqualToString:@"deleteConversation"] && [cid length]) {
        if (ok) {
            [self setTombstone346:cid value:@"confirmed"];
            [[[self state347] objectForKey:@"pendingDelete347"]
                removeObject:cid]; /* build347 已确认出pending集合 */
            /* build346 成功回读通知宿主:当场清左卡墓碑/收纳条目+批量进度,
               不等45s猜测;失败仍走deleteResult左卡重试 */
            daHostDeleteOk346([self aiIdx335], [cid UTF8String]);
        } else {
            [self removeTombstone347:cid]; /* build347 失败撤cid+标题墓碑+集合,左卡重刮恢复 */
        }
    }
    if (isAll346) {
        /* build347 deleteAll误判已删修:JS报done不直接confirmed。
           remaining==0且failed==0才进verifyAll347待回读窗并触发重刮,
           回读列表确无该id/标题才晋升confirmed(见conversations刮取);
           部分/不支持/超时/remaining未知转verify346,超时不假成功。
           模型不在此摘行冒充回读,左卡靠墓碑+标志已秒清。 */
        [self setPendingDeleteAll347:NO];
        id remObj = [info objectForKey:@"remaining"];
        id failObj = [info objectForKey:@"failed"];
        NSInteger rem347 = ([remObj isKindOfClass:[NSNumber class]] ||
            [remObj isKindOfClass:[NSString class]]) ? [remObj integerValue] : -1;
        NSInteger fail347 = ([failObj isKindOfClass:[NSNumber class]] ||
            [failObj isKindOfClass:[NSString class]]) ? [failObj integerValue] : -1;
        BOOL gate347 = ok && rem347 == 0 && fail347 == 0;
        for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease])
            if ([[_tombstones334 objectForKey:k]
                    isEqualToString:@"pendingAll346"]) {
                [self setTombstone346:k
                                value:(gate347 ? @"verifyAll347"
                                                : @"verify346")];
                /* build347 出pending集合,verify墓碑带过期过滤防集合永挡 */
                [[[self state347] objectForKey:@"pendingDelete347"]
                    removeObject:k];
            }
        DABootLog([NSString stringWithFormat:
            @"build347 deleteAll终态 %@ ok=%d remaining=%ld failed=%ld gate=%d 待回读确认",
            _provider.providerId, ok, (long)rem347, (long)fail347, gate347]);
        [self refreshConversations]; /* build347 回读对账刮取 */
    }
    [self pruneTombstones346];
    if (destroy334) [self destroyTaskWeb334];
    /* build335 unsupported 截在 delegate 前,不进失败横幅/重试;
       build346 deleteAll终态只走clearAllProgress,不再拼deleteResult
       失败横幅/单删重试档(旧版partial会误撤最旧墓碑留单删重试) */
    if (!isAll346 && ![self routeUnsupported335:info] &&
        [_delegate respondsToSelector:@selector(bridge:deleteResult:)])
        [_delegate bridge:self deleteResult:info];
    if ([_taskQueue332 count]) { [self ensureTaskWeb332]; [self flushTaskQueue332]; }
    else [self scheduleTaskRelease334];
}
- (void)failAllTasks334:(NSString *)stage evidence:(NSString *)evidence {
    /* build334 加载失败:当前+排队全明示失败,pending墓碑全撤可重试,
       不留墓碑把列表永久藏掉又被幂等挡住重试 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskWatchdog334) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskTotalWatchdog347) object:nil]; /* build347 */
    [self setPendingDeleteAll347:NO]; /* build347 全失败清标志转verify */
    NSMutableArray *ids = [NSMutableArray array];
    NSString *curId = [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"];
    if ([curId length]) [ids addObject:curId];
    for (NSDictionary *it in _taskQueue332) {
        NSString *qid = [[it objectForKey:@"args"] objectForKey:@"id"];
        if ([qid length]) [ids addObject:qid];
    }
    for (NSString *tid in ids)
        if ([[_tombstones334 objectForKey:tid] isEqualToString:@"pending"])
            [self removeTombstone347:tid]; /* build347 含标题墓碑 */
    /* build346 队列全失败含一键删批次:pendingAll转verify回读窗恢复 */
    for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease])
        if ([[_tombstones334 objectForKey:k] isEqualToString:@"pendingAll346"]) {
            [self setTombstone346:k value:@"verify346"];
            [[[self state347] objectForKey:@"pendingDelete347"]
                removeObject:k]; /* build347 */
        }
    BOOL wasAll346 = [[_taskCurrent334 objectForKey:@"name"]
        isEqualToString:@"deleteAllConversations"];
    for (NSDictionary *it in _taskQueue332)
        if ([[it objectForKey:@"name"]
                isEqualToString:@"deleteAllConversations"]) wasAll346 = YES;
    [_taskCurrent334 release]; _taskCurrent334 = nil; _taskBusy334 = NO;
    [_taskQueue332 removeAllObjects];
    [self destroyTaskWeb334];
    if (wasAll346 &&
        [_delegate respondsToSelector:@selector(bridge:clearAllProgress:)])
        [_delegate bridge:self clearAllProgress:[NSDictionary
            dictionaryWithObjectsAndKeys:@"partial", @"state",
            [NSNumber numberWithInteger:0], @"done",
            [NSNumber numberWithInteger:0], @"total",
            [NSNumber numberWithInteger:-1], @"remaining",
            [NSNumber numberWithInteger:1], @"failed",
            evidence ?: @"删除失败", @"message", nil]];
    /* build346 一键删全失败只走clearAllProgress终态,不拼单删重试档 */
    if (!wasAll346 &&
        [_delegate respondsToSelector:@selector(bridge:deleteResult:)])
        [_delegate bridge:self deleteResult:[NSDictionary dictionaryWithObjectsAndKeys:
            [ids count] ? [ids objectAtIndex:0] : @"", @"id",
            [NSNumber numberWithBool:NO], @"ok", stage ?: @"", @"stage",
            evidence ?: @"删除失败", @"evidence", nil]];
}
- (void)taskWatchdog334 {
    if (!_taskBusy334) return;
    NSString *cid = [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"];
    DABootLog([NSString stringWithFormat:@"build334 删除看门狗超时 %@ cid=%@",
        _provider.providerId, cid ?: @"all"]);
    /* build347 单项超时:单删40s/一键删无进度75s,终态ok=NO转verify
       不假成功;页JS可能还在跑,销毁防下一条串菜单 */
    BOOL all347 = [[_taskCurrent334 objectForKey:@"name"]
        isEqualToString:@"deleteAllConversations"];
    [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
        cid ?: @"", @"id", [NSNumber numberWithBool:NO], @"ok",
        @"timeout", @"stage", @"timeout", @"reason",
        [NSNumber numberWithInteger:-1], @"remaining",
        [NSNumber numberWithInteger:1], @"failed",
        all347 ? @"删除全部单项超时未确认，请在左侧重试"
               : @"删除超时未确认，请在左侧重试", @"evidence", nil]
        destroyWeb:YES];
    if (all347 && [_delegate respondsToSelector:
            @selector(bridge:clearAllProgress:)])
        [_delegate bridge:self clearAllProgress:[NSDictionary
            dictionaryWithObjectsAndKeys:@"partial", @"state",
            [NSNumber numberWithInteger:0], @"done",
            [NSNumber numberWithInteger:0], @"total",
            [NSNumber numberWithInteger:-1], @"remaining",
            [NSNumber numberWithInteger:1], @"failed",
            @"删除全部单项超时未确认，可重试删除全部", @"message", nil]];
}
- (void)taskTotalWatchdog347 {
    /* build347 一键删总超时600s(下发时起算,进度不续期)与单项无进度
       超时75s分离:进度细流不再把总看门狗无限推迟;超时转verify
       不假成功,销毁任务页停JS循环 */
    if (!_taskBusy334) return;
    if (![[_taskCurrent334 objectForKey:@"name"]
            isEqualToString:@"deleteAllConversations"]) return;
    DABootLog([NSString stringWithFormat:
        @"build347 deleteAll总超时600s %@ 转verify回读", _provider.providerId]);
    [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
        @"", @"id", [NSNumber numberWithBool:NO], @"ok",
        @"timeout-total347", @"stage", @"timeout", @"reason",
        [NSNumber numberWithInteger:-1], @"remaining",
        [NSNumber numberWithInteger:1], @"failed",
        @"删除全部总超时未确认，请在左侧重试", @"evidence", nil]
        destroyWeb:YES];
    if ([_delegate respondsToSelector:@selector(bridge:clearAllProgress:)])
        [_delegate bridge:self clearAllProgress:[NSDictionary
            dictionaryWithObjectsAndKeys:@"partial", @"state",
            [NSNumber numberWithInteger:0], @"done",
            [NSNumber numberWithInteger:0], @"total",
            [NSNumber numberWithInteger:-1], @"remaining",
            [NSNumber numberWithInteger:1], @"failed",
            @"删除全部总超时未确认，可重试删除全部", @"message", nil]];
}
- (void)taskLoadTimeout334 {
    if (!_taskWeb332 || _taskReady332) return;
    DABootLog([NSString stringWithFormat:@"build334 后台删除器加载超时销毁 %@", _provider.providerId]);
    [self failAllTasks334:@"load-timeout" evidence:@"后台删除页加载超时，删除失败"];
}
- (void)cmdTask332:(NSString *)name args:(NSDictionary *)args {
    /* build334 串行幂等队列:同name+cid已排队/执行中不重复入队 */
    NSString *cid = [args objectForKey:@"id"] ?: @"";
    if (_taskBusy334 && [[_taskCurrent334 objectForKey:@"name"] isEqualToString:name] &&
        [[[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] isEqualToString:cid]) return;
    for (NSDictionary *it in _taskQueue332)
        if ([[it objectForKey:@"name"] isEqualToString:name] &&
            [[[it objectForKey:@"args"] objectForKey:@"id"] isEqualToString:cid]) return;
    if ([_taskQueue332 count] >= 256) { /* build346 队列上限防无限堆积卡顿 */
        DABootLog([NSString stringWithFormat:
            @"build346 删除队列已满 %@ name=%@", _provider.providerId, name]);
        if ([name isEqualToString:@"deleteConversation"] && [cid length]) {
            [self removeTombstone347:cid]; /* build347 */
            if ([_delegate respondsToSelector:@selector(bridge:deleteResult:)])
                [_delegate bridge:self deleteResult:[NSDictionary
                    dictionaryWithObjectsAndKeys:cid, @"id",
                    [NSNumber numberWithBool:NO], @"ok",
                    @"queue-full", @"stage",
                    @"删除队列已满，请稍后重试", @"evidence", nil]];
        } else if ([name isEqualToString:@"deleteAllConversations"] &&
                   [_delegate respondsToSelector:
                       @selector(bridge:clearAllProgress:)]) {
            [self setPendingDeleteAll347:NO]; /* build347 */
            for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease])
                if ([[_tombstones334 objectForKey:k]
                        isEqualToString:@"pendingAll346"]) {
                    [self setTombstone346:k value:@"verify346"];
                    [[[self state347] objectForKey:@"pendingDelete347"]
                        removeObject:k];
                }
            [_delegate bridge:self clearAllProgress:[NSDictionary
                dictionaryWithObjectsAndKeys:@"partial", @"state",
                [NSNumber numberWithInteger:0], @"done",
                [NSNumber numberWithInteger:0], @"total",
                [NSNumber numberWithInteger:-1], @"remaining",
                [NSNumber numberWithInteger:1], @"failed",
                @"删除队列已满，请稍后重试删除全部", @"message", nil]];
        }
        return;
    }
    [self ensureTaskWeb332];
    NSDictionary *item = [NSDictionary dictionaryWithObjectsAndKeys:
        name, @"name", args ?: [NSDictionary dictionary], @"args",
        [NSNumber numberWithInteger:++_taskSeq334], @"seq", nil];
    [_taskQueue332 addObject:item];
    [self flushTaskQueue332];
}
- (void)flushTaskQueue332 {
    /* build334 只下发一条,等deleteResult/clearAll终态再下一条,不并行串菜单 */
    if (!_taskReady332 || !_taskWeb332 || _taskBusy334 || ![_taskQueue332 count]) return;
    NSDictionary *item = [[_taskQueue332 objectAtIndex:0] retain];
    [_taskQueue332 removeObjectAtIndex:0];
    _taskBusy334 = YES;
    [_taskCurrent334 release]; _taskCurrent334 = [item retain];
    NSString *name = [item objectForKey:@"name"];
    BOOL all = [name isEqualToString:@"deleteAllConversations"];
    DAWebBridge *me = self;
    [self armDeleteGuard332:(all ? 600 : 45) onWeb:_taskWeb332 then:^{
        if (!me->_taskWeb332 || me->_taskCurrent334 != item) { [item release]; return; }
        NSData *data = [NSJSONSerialization dataWithJSONObject:[item objectForKey:@"args"]
            options:0 error:nil];
        NSString *json = data ? [[NSString alloc] initWithData:data
            encoding:NSUTF8StringEncoding] : @"{}";
        NSString *js = [NSString stringWithFormat:
            @"window.__daBridge?(window.__daBridge.cmd(\"%@\",%@),1):0", name, json];
        [json release];
        [me redispatchTask334:[NSDictionary dictionaryWithObjectsAndKeys:
            item, @"item", js, @"js",
            [NSNumber numberWithInteger:0], @"tries", nil]];
        [item release];
    }];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskWatchdog334) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskTotalWatchdog347) object:nil];
    /* build347 总/单项超时分离:单删40s;一键删单项无进度75s(JS单条
       45s看门狗+回读余量,进度到才续单项)+总600s不续期 */
    [self performSelector:@selector(taskWatchdog334) withObject:nil
               afterDelay:(all ? 75.0 : 40.0)];
    if (all) [self performSelector:@selector(taskTotalWatchdog347)
                        withObject:nil afterDelay:600.0];
}
- (void)redispatchTask334:(NSDictionary *)ctx {
    /* build334 页面finish但桥JS未注入时cmd是空操作不报错:回读0
       就隔1.2s重下发(最多5次),不靠25s看门狗才明示 */
    NSDictionary *item = [ctx objectForKey:@"item"];
    if (!_taskWeb332 || _taskCurrent334 != item) return;
    NSInteger tries = [[ctx objectForKey:@"tries"] integerValue];
    DAWebBridge *me = self;
    [_taskWeb332 evaluateJavaScript:[ctx objectForKey:@"js"]
        completionHandler:^(id r, NSError *e) {
        if (me->_taskCurrent334 != item) return;
        if (e) {
            DABootLog([NSString stringWithFormat:@"build334 删除下发报错 %@ %@",
                me->_provider.providerId, [e localizedDescription]]);
            [me finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
                [[item objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
                [NSNumber numberWithBool:NO], @"ok", @"dispatch", @"stage",
                @"删除下发失败", @"evidence", nil]];
        } else if (![r respondsToSelector:@selector(integerValue)] ||
                   [r integerValue] == 0) {
            if (tries < 5)
                [me performSelector:@selector(redispatchTask334:)
                    withObject:[NSDictionary dictionaryWithObjectsAndKeys:
                        item, @"item", [ctx objectForKey:@"js"], @"js",
                        [NSNumber numberWithInteger:tries + 1], @"tries", nil]
                    afterDelay:1.2];
            else
                [me finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
                    [[item objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
                    [NSNumber numberWithBool:NO], @"ok", @"dispatch", @"stage",
                    @"后台页桥未就绪，删除失败", @"evidence", nil] destroyWeb:YES];
        }
    }];
}
- (void)deleteConversation:(NSString *)cid {
    if (![cid length]) return;
    /* build335 主行删除入口最后一道:不墓碑、不摘行、不排后台删,
       只信息明示(宿主行内已换清空本地/开新对话入口) */
    if ([self isMainNoDelete335:cid]) {
        DABootLog([NSString stringWithFormat:
            @"build335 主行删除拦截 %@ cid=%@", _provider.providerId, cid]);
        daHostLeftNote334([self aiIdx335], "unsupported335");
        return;
    }
    if ([self isVirtual347:cid]) {
        /* build347 虚拟键local:menu-no-item:hash本地直接清:墓碑confirmed
           +摘模型+乐观回显,不下发bridge任务;只真实cid下发 */
        NSString *vt347 = nil;
        for (DAConversation *c in _conversations)
            if ([c.convId isEqualToString:cid]) vt347 = c.title;
        [self setTombstone347:cid title:vt347 value:@"confirmed"];
        for (NSInteger i = (NSInteger)[_conversations count] - 1; i >= 0; i--)
            if ([[[_conversations objectAtIndex:(NSUInteger)i] convId]
                    isEqualToString:cid])
                [_conversations removeObjectAtIndex:(NSUInteger)i];
        if ([_delegate respondsToSelector:@selector(bridge:didUpdateConversations:)])
            [_delegate bridge:self didUpdateConversations:
                [NSArray arrayWithArray:_conversations]];
        DABootLog([NSString stringWithFormat:
            @"build347 虚拟键本地清 %@ cid=%@", _provider.providerId, cid]);
        return;
    }
    if ([self isTombstoned334:cid]) return; /* 幂等:已删/删除中不重复 */
    { NSString *dt347 = nil; /* build347 标题兜底墓碑随cid同写同撤 */
      for (DAConversation *c in _conversations)
          if ([c.convId length] && [cid length] &&
              ([c.convId isEqualToString:cid] ||
               [c.convId hasSuffix:cid] || [cid hasSuffix:c.convId])) /* build348 nil守卫 */
              dt347 = c.title;
      [self setTombstone347:cid title:dt347 value:@"pending"]; }
    [[[self state347] objectForKey:@"pendingDelete347"] addObject:cid];
    [self pruneTombstones346];
    for (NSInteger i = (NSInteger)[_conversations count] - 1; i >= 0; i--) {
        DAConversation *c = [_conversations objectAtIndex:(NSUInteger)i];
        if ([c.convId length] && ([c.convId isEqualToString:cid] ||
            [c.convId hasSuffix:cid] || [cid hasSuffix:c.convId]))
            [_conversations removeObjectAtIndex:(NSUInteger)i];
    }
    if ([_delegate respondsToSelector:@selector(bridge:didUpdateConversations:)])
        [_delegate bridge:self didUpdateConversations:[NSArray arrayWithArray:_conversations]];
    [self cmdTask332:@"deleteConversation"
                args:[NSDictionary dictionaryWithObject:cid forKey:@"id"]];
}
- (void)deleteAllConversations {
    /* build347 一键删先本地秒清UI再异步删真实:精确id去重入
       pendingDelete集合+批次墓碑(含标题兜底),虚拟键本地清不下发,
       主聊天跳过;pendingDeleteAll标志在枚举后置(枚举期不误挡),
       模型当场摘非主行但不notify冒充回读(宿主左卡已乐观清,
       回读刮取才notify对账);真实删除走后台串行队列异步执行 */
    if ([self pendingDeleteAll347]) return; /* build347 重复一键删去重 */
    NSMutableSet *seen347 = [NSMutableSet set];
    NSMutableSet *pend347 =
        [[self state347] objectForKey:@"pendingDelete347"];
    for (DAConversation *c in [[_conversations copy] autorelease]) {
        if (![c.convId length] || [self isMainNoDelete335:c.convId])
            continue;
        if ([seen347 containsObject:c.convId]) continue; /* 精确id去重 */
        [seen347 addObject:c.convId];
        if ([self isVirtual347:c.convId]) {
            [self setTombstone347:c.convId title:c.title
                            value:@"confirmed"]; /* 虚拟键只本地清 */
            continue;
        }
        if (![pend347 containsObject:c.convId]) {
            [pend347 addObject:c.convId];
            [self setTombstone347:c.convId title:c.title
                            value:@"pendingAll346"];
        }
    }
    [self setPendingDeleteAll347:YES];
    for (NSInteger i = (NSInteger)[_conversations count] - 1; i >= 0; i--) {
        DAConversation *c = [_conversations objectAtIndex:(NSUInteger)i];
        if ([c.convId length] && ![self isMainNoDelete335:c.convId])
            [_conversations removeObjectAtIndex:(NSUInteger)i];
    }
    [self pruneTombstones346];
    DABootLog([NSString stringWithFormat:
        @"build347 deleteAll本地秒清 %@ pendingDelete=%lu 异步删真实",
        _provider.providerId, (unsigned long)[seen347 count]]);
    [self cmdTask332:@"deleteAllConversations" args:nil];
}
/* build346 取消串行删除:排队条目直接撤墓碑恢复行;正在执行的一条
   销毁任务页停JS循环(一键删内部串行队列随页销毁),结果未知转
   verify回读窗,宿主刷新列表对账。已删成的confirmed墓碑不动。
   不走delegate终态,宿主左卡统一报已取消+重试入口。 */
- (NSDictionary *)cancelDeleteTasks346 {
    NSMutableArray *cancelled = [NSMutableArray array];
    BOOL wasAll = [[_taskCurrent334 objectForKey:@"name"]
        isEqualToString:@"deleteAllConversations"];
    NSString *currentId = [[_taskCurrent334 objectForKey:@"args"]
        objectForKey:@"id"] ?: @"";
    for (NSDictionary *it in _taskQueue332) {
        if ([[it objectForKey:@"name"]
                isEqualToString:@"deleteAllConversations"]) wasAll = YES;
        NSString *qid = [[it objectForKey:@"args"] objectForKey:@"id"];
        if ([qid length]) {
            [cancelled addObject:qid];
            if ([[_tombstones334 objectForKey:qid]
                    isEqualToString:@"pending"])
                [self removeTombstone347:qid]; /* build347 含标题/集合 */
        }
    }
    [_taskQueue332 removeAllObjects];
    [self setPendingDeleteAll347:NO]; /* build347 取消清标志转verify */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskWatchdog334) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(taskTotalWatchdog347) object:nil]; /* build347 */
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(redispatchTask334:) object:nil];
    [_taskCurrent334 release]; _taskCurrent334 = nil; _taskBusy334 = NO;
    if ([currentId length] &&
        [[_tombstones334 objectForKey:currentId] isEqualToString:@"pending"]) {
        [self setTombstone346:currentId value:@"verify346"];
        [[[self state347] objectForKey:@"pendingDelete347"]
            removeObject:currentId]; /* build347 */
    }
    for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease])
        if ([[_tombstones334 objectForKey:k]
                isEqualToString:@"pendingAll346"]) {
            [self setTombstone346:k value:@"verify346"];
            [[[self state347] objectForKey:@"pendingDelete347"]
                removeObject:k]; /* build347 */
        }
    [self destroyTaskWeb334]; /* 停JS一键删循环,不常驻 */
    DABootLog([NSString stringWithFormat:
        @"build346 取消删除 %@ queued=%lu current=%@ all=%d",
        _provider.providerId, (unsigned long)[cancelled count],
        currentId, wasAll]);
    return [NSDictionary dictionaryWithObjectsAndKeys:
        cancelled, @"cancelledIds", currentId, @"currentId",
        [NSNumber numberWithBool:wasAll], @"wasAll", nil];
}
- (void)renameConversation:(NSString *)cid title:(NSString *)title {
    NSMutableDictionary *a = [NSMutableDictionary dictionary];
    [a setObject:(cid?cid:@"") forKey:@"id"]; [a setObject:(title?title:@"") forKey:@"title"];
    [self cmd:@"renameConversation" args:a];
}
- (void)searchConversations:(NSString *)keyword { [self cmd:@"search" args:[NSDictionary dictionaryWithObject:(keyword?keyword:@"") forKey:@"keyword"]]; }
- (void)setToggle:(NSString *)name on:(BOOL)on {
    NSMutableDictionary *a = [NSMutableDictionary dictionary];
    [a setObject:name forKey:@"name"]; [a setObject:[NSNumber numberWithBool:on] forKey:@"on"];
    [self cmd:@"setToggle" args:a];
}
- (void)likeMessageAtIndex:(NSInteger)idx dislike:(BOOL)dislike {
    NSMutableDictionary *a = [NSMutableDictionary dictionary];
    [a setObject:[NSNumber numberWithInteger:idx] forKey:@"index"];
    [a setObject:[NSNumber numberWithBool:dislike] forKey:@"dislike"];
    [self cmd:@"like" args:a];
}
- (void)dislikeFeedbackAtIndex:(NSInteger)idx category:(NSString *)cat text:(NSString *)text {
    NSMutableDictionary *a = [NSMutableDictionary dictionary];
    [a setObject:[NSNumber numberWithInteger:idx] forKey:@"index"];
    [a setObject:(cat?cat:@"") forKey:@"category"];
    [a setObject:(text?text:@"") forKey:@"text"];
    [self cmd:@"dislikeFeedback" args:a];
}
- (void)editResendAtIndex:(NSInteger)idx text:(NSString *)text {
    daHostFocusGateArmSend431(_webView, 12); /* build431 编辑重发同显式发送 */
    NSMutableDictionary *a = [NSMutableDictionary dictionary];
    [a setObject:[NSNumber numberWithInteger:idx] forKey:@"index"];
    [a setObject:(text?text:@"") forKey:@"text"];
    [self cmd:@"editResend" args:a];
}
- (void)openAttachment { [self cmd:@"openAttachment" args:nil]; }
- (void)requestDiagnostic { [self cmd:@"diagnostic" args:nil]; }
- (void)clickSideItem:(NSString *)key {
    [self cmd:@"clickSide" args:[NSDictionary dictionaryWithObject:(key?key:@"") forKey:@"key"]];
}
- (void)evalJS:(NSString *)js completion:(void (^)(id, id))cb {
    [_webView evaluateJavaScript:js completionHandler:^(id r, NSError *e) {
        if (cb) cb(r, e);
    }];
}
- (void)fetchSourcesAtIndex:(NSInteger)idx {
    [self cmd:@"fetchSources" args:[NSDictionary dictionaryWithObject:
        [NSNumber numberWithInteger:idx] forKey:@"index"]];
}
- (void)playMessageAtIndex:(NSInteger)idx {
    [self playMessageAtIndex:idx link:@""];
}
- (void)playMessageAtIndex:(NSInteger)idx link:(NSString *)link {
    [self playMessageAtIndex:idx link:link name:@"" cover:@""];
}
- (void)playMessageAtIndex:(NSInteger)idx link:(NSString *)link
                      name:(NSString *)name cover:(NSString *)cover {
    /* 带分享链/标题/封面给桥:下标错位时按链/封面/标题找卡补抓 */
    [self cmd:@"playMsg" args:[NSDictionary dictionaryWithObjectsAndKeys:
        [NSNumber numberWithInteger:idx], @"index",
        link ? link : @"", @"link",
        name ? name : @"", @"name",
        cover ? cover : @"", @"cover", nil]];
}

/* build332 发送验证:桥JS的sendResult ok不直接报成功(JS口径含
   composer-changed/生成中/附件点完即报,假成功源)。原生在下发
   send/sendWithFiles时登记FIFO条目+基线快照,轮询DOM:新条出现
   (发送文在输入框外出现次数>基线)或输入框先有发送文后清空
   (附件:预览先有后无且框空)才转发ok;桥报ok后5秒仍无证据
   降级ok=NO明示未确认;桥35秒无回执合成ok=NO明示;桥报失败
   立即原样转发。VC侧sendAcked/登录实证只认转发后的ok。 */
- (NSString *)sendSnapshotJS332:(NSString *)text {
    NSData *d = [NSJSONSerialization dataWithJSONObject:
        [NSArray arrayWithObject:(text ? text : @"")] options:0 error:nil];
    NSString *arr = d ? [[[NSString alloc] initWithData:d
        encoding:NSUTF8StringEncoding] autorelease] : @"[\"\"]";
    return [NSString stringWithFormat:
        @"(function(){try{var T=%@[0];"
        @"function norm(x){return (x||'').replace(/\\s+/g,' ').trim();}"
        @"function vis(e){var r=e.getBoundingClientRect();var st=getComputedStyle(e);"
        @"return r.width>=40&&r.height>=14&&st.display!=='none'&&st.visibility!=='hidden';}"
        @"var els=document.querySelectorAll('textarea,[contenteditable=\"true\"],"
        @"[contenteditable=\"\"],[role=\"textbox\"]');var comp=null,best=-1;"
        @"for(var i=0;i<els.length;i++){var e=els[i];if(!vis(e)||e.disabled)continue;"
        @"var ph=((e.getAttribute('placeholder')||'')+' '+(e.getAttribute('aria-label')||''));"
        @"if(/搜索|search|手机|验证码|账号|邮箱|密码|phone|account|e-?mail|password/i.test(ph))continue;"
        @"var b=e.getBoundingClientRect().bottom;if(b>best){best=b;comp=e;}}"
        @"var ctext=comp?norm(comp.value!==undefined?comp.value:(comp.innerText||comp.textContent||'')):'';"
        @"var ph2=comp?norm(comp.getAttribute('placeholder')||comp.getAttribute('data-placeholder')||''):'';"
        @"var needle=norm(T).slice(0,80);"
        @"function occ(hay){if(needle.length<2||!hay)return 0;var n=0,ix=0;"
        @"while((ix=hay.indexOf(needle,ix))>=0){n++;ix+=needle.length;if(n>99)break;}return n;}"
        @"var body=document.body?norm(document.body.innerText||''):'';"
        @"var o=occ(body)-occ(ctext);if(o<0)o=0;"
        @"var has=(needle.length>=1&&ctext.indexOf(needle)>=0)?1:0;"
        @"var empty=(!comp||ctext===''||(ph2&&ctext===ph2))?1:0;"
        @"var attach=0,anc=comp;"
        @"for(var up=0;up<5&&anc;up++){anc=anc.parentElement;if(!anc)break;"
        @"if(anc.getBoundingClientRect().height>window.innerHeight*0.55)break;"
        @"var imgs=anc.querySelectorAll('img,video,[class*=\"attach\" i],[class*=\"upload\" i],[class*=\"file-chip\" i]');"
        @"var c2=0;for(var j=0;j<imgs.length;j++){var ir=imgs[j].getBoundingClientRect();"
        @"if(ir.width>=16&&ir.height>=16)c2++;}"
        @"if(c2>attach)attach=c2;}"
        /* 445 消息计数只认GPT结构,DS/Kimi/豆包/Gemini/千问恒0,
           桥已验真ok仍被原生第二层降级假失败。按各家结构补。 */
        @"var msg=document.querySelectorAll('[data-message-author-role],article,.ds-message,[class*=\"chat-content-item\"],user-query,model-response,.message-item,[class*=\"message-item\"],[class*=\"conversation-turn\"],[data-testid*=\"message\"]').length;"
        @"return o+'|'+has+'|'+empty+'|'+attach+'|'+(comp?1:0)+'|'+msg;"
        @"}catch(e){return '-1|0|0|0|0';}})()", arr];
}
- (void)forwardSendResult332:(BOOL)ok method:(NSString *)method detail:(NSString *)detail turnId:(NSString *)turnId {
    DABootLog([NSString stringWithFormat:@"send %@ result332 ok=%d method=%@ turn=%@ %@",
        _provider.providerId, ok, method, turnId ?: @"-", detail]);
    daHostCrumb([[NSString stringWithFormat:
        @"build440 sendResult %@ ok=%d method=%@ turn=%@ %@",
        _provider.providerId, ok, method, turnId ?: @"-", detail] UTF8String]);
    if (ok) {
        /* ok 只在 DOM 证据确认网页真接受后到这里:登录实证+
           发送真接受事件(发送音挂点)只在此触发,失败/未登录/
           排队丢弃永不触发。 */
        [self noteLoginEvidence332:@"send-verified332"];
        _lastAcceptedAt443 = [[NSDate date] timeIntervalSince1970];
        [self noteProgress443:YES];
        if ([_delegate respondsToSelector:
                @selector(bridgeSendAccepted443:turnId:)])
            [_delegate bridgeSendAccepted443:self turnId:turnId ?: @""];
    }
    /* turnId 变体优先且只走一路,防新旧 delegate 双消费回执 */
    if ([_delegate respondsToSelector:
            @selector(bridge:sendResultOk:method:detail:turnId:)])
        [_delegate bridge:self sendResultOk:ok method:method
                   detail:detail turnId:turnId ?: @""];
    else if ([_delegate respondsToSelector:@selector(bridge:sendResultOk:method:detail:)])
        [_delegate bridge:self sendResultOk:ok method:method detail:detail];
}
- (void)beginSendVerify332:(NSString *)text files:(NSArray *)files turnId:(NSString *)turnId {
    NSMutableDictionary *en = [NSMutableDictionary dictionary];
    [en setObject:(turnId ?: @"") forKey:@"turnId443"];
    [en setObject:(text ? text : @"") forKey:@"text"];
    [en setObject:[NSNumber numberWithInteger:(NSInteger)[files count]] forKey:@"files"];
    [en setObject:[NSNumber numberWithDouble:[[NSDate date] timeIntervalSince1970]] forKey:@"at"];
    [en setObject:[NSNumber numberWithInteger:-1] forKey:@"baseOcc"];
    if (_isMuse318) { /* 发送前刮取基线,供及时确认比对新增用户条 */
        NSMutableDictionary *st = [self state347];
        NSDictionary *counts = [st objectForKey:@"museUserCounts"];
        /* 基线只认同会话刮取,切会话后旧计数不挡本轮确认 */
        if (![[st objectForKey:@"museCountsCid"]
                isEqualToString:_currentConversationId ?: @""])
            counts = nil;
        NSString *flat = [self normTitle347:text ?: @""];
        if (counts && [flat length]) {
            NSInteger baseN = [[counts objectForKey:flat] integerValue];
            if (!baseN)
                for (NSString *f in counts)
                    if ([f hasPrefix:flat])
                        baseN += [[counts objectForKey:f] integerValue];
            [en setObject:[NSNumber numberWithInteger:baseN]
                   forKey:@"museBaseUserN"];
            [en setObject:[st objectForKey:@"museAsstN"]
                ?: [NSNumber numberWithInteger:0]
                   forKey:@"museBaseAsstN"];
            [en setObject:[st objectForKey:@"museAsstChars"]
                ?: [NSNumber numberWithUnsignedLong:0]
                   forKey:@"museBaseAsstChars"];
        }
    }
    [_sendVerify332 addObject:en];
    DAWebBridge *me = self;
    [_webView evaluateJavaScript:[self sendSnapshotJS332:text]
        completionHandler:^(id result, NSError *error) {
            NSArray *pp = [[result isKindOfClass:[NSString class]] ? result : @""
                componentsSeparatedByString:@"|"];
            if ([pp count] >= 6 && [me->_sendVerify332 containsObject:en]) {
                [en setObject:[NSNumber numberWithInteger:
                    [[pp objectAtIndex:0] integerValue]] forKey:@"baseOcc"];
                if ([[pp objectAtIndex:1] integerValue])
                    [en setObject:[NSNumber numberWithBool:YES] forKey:@"sawText"];
                if ([[pp objectAtIndex:3] integerValue] > 0)
                    [en setObject:[NSNumber numberWithBool:YES] forKey:@"sawAttach"];
                [en setObject:[NSNumber numberWithInteger:
                    [[pp objectAtIndex:5] integerValue]] forKey:@"baseMsg"];
            }
        }];
    if (!_sendPolling332) {
        _sendPolling332 = YES;
        [self performSelector:@selector(pollSendVerify332) withObject:nil afterDelay:0.45];
    }
}
- (void)pollSendVerify332 {
    _sendPolling332 = NO;
    if (![_sendVerify332 count]) return;
    double now = [[NSDate date] timeIntervalSince1970];
    NSArray *entries = [[_sendVerify332 copy] autorelease];
    for (NSUInteger i = 0; i < [entries count]; i++) {
        NSMutableDictionary *en = [entries objectAtIndex:i];
        double at = [[en objectForKey:@"at"] doubleValue];
        BOOL hasResult = [en objectForKey:@"resultOk"] != nil;
        /* Muse及时刮取确认:无回执6s/桥ok无证据4s先刮一轮核对
           (刮取表新增用户条即在museScrapeConfirm确认),不等
           42s timeout-scrape;其余家口径不变。 */
        if (_isMuse318 && !hasResult && now - at > 6 &&
            ![en objectForKey:@"museEarlyScrapeAt"]) {
            [en setObject:[NSNumber numberWithDouble:now]
                   forKey:@"museEarlyScrapeAt"];
            [self scrapeMessages];
        }
        if (_isMuse318 && hasResult &&
            [[en objectForKey:@"resultOk"] boolValue] &&
            now - [[en objectForKey:@"resultAt"] doubleValue] > 4 &&
            ![en objectForKey:@"museEarlyScrapeAt"]) {
            [en setObject:[NSNumber numberWithDouble:now]
                   forKey:@"museEarlyScrapeAt"];
            [self scrapeMessages];
        }
        /* 无回执先刮取核对再定案:42s 触发一轮 scrape,50s 仍无
           DOM 证据才明示超时;不自动重发防双发。 */
        if (!hasResult && now - at > 42 && ![en objectForKey:@"timeoutScrapeAt"]) {
            [en setObject:[NSNumber numberWithDouble:now] forKey:@"timeoutScrapeAt"];
            [self scrapeMessages];
            DABootLog([NSString stringWithFormat:
                @"send超时前刮取核对 %@ turn=%@", _provider.providerId,
                [en objectForKey:@"turnId443"] ?: @"-"]);
        }
        if (!hasResult && now - at > 50 && ![en objectForKey:@"timeoutSent"]) {
            [en setObject:[NSNumber numberWithBool:YES] forKey:@"timeoutSent"];
            [_sendVerify332 removeObject:en];
            [self forwardSendResult332:NO method:@"timeout332"
                detail:@"发送后50秒网页无回执，已刮取核对仍未确认发出（不假报成功），可点气泡重试"
                turnId:[en objectForKey:@"turnId443"]];
            continue;
        }
        if (now - at > 120) { [_sendVerify332 removeObject:en]; continue; }
        DAWebBridge *me = self;
        [_webView evaluateJavaScript:[self sendSnapshotJS332:[en objectForKey:@"text"]]
            completionHandler:^(id result, NSError *error) {
                if (![me->_sendVerify332 containsObject:en]) return;
                NSArray *pp = [[result isKindOfClass:[NSString class]] ? result : @""
                    componentsSeparatedByString:@"|"];
                if ([pp count] < 6) return;
                NSInteger occ = [[pp objectAtIndex:0] integerValue];
                BOOL has = [[pp objectAtIndex:1] integerValue] > 0;
                BOOL empty = [[pp objectAtIndex:2] integerValue] > 0;
                NSInteger attach = [[pp objectAtIndex:3] integerValue];
                NSInteger msgN = [[pp objectAtIndex:5] integerValue];
                if (has) [en setObject:[NSNumber numberWithBool:YES] forKey:@"sawText"];
                if (attach > 0) [en setObject:[NSNumber numberWithBool:YES] forKey:@"sawAttach"];
                NSInteger base = [[en objectForKey:@"baseOcc"] integerValue];
                NSString *method = [en objectForKey:@"resultMethod"] ?: @"";
                BOOL bridgeOk = [en objectForKey:@"resultOk"] &&
                    [[en objectForKey:@"resultOk"] boolValue];
                NSString *evidence = nil;
                BOOL strongEvidence = NO;
                /* already-sent 只认基线后新增同文:基线前已有同文
                   (occ>=1)不算本轮发出,基线未知也不认。 */
                if (base >= 0 && occ > base) {
                    evidence = [NSString stringWithFormat:
                        @"新条出现 occ %ld->%ld%@", (long)base, (long)occ,
                        [method isEqualToString:@"already-sent"]
                            ? @"(already-sent基线后新增)" : @""];
                    strongEvidence = YES;
                } else if ([en objectForKey:@"baseMsg"] &&
                           msgN > [[en objectForKey:@"baseMsg"] integerValue] &&
                           empty && !has) {
                    evidence = @"消息条数新增且输入框已清空";
                    strongEvidence = YES;
                } else if (bridgeOk &&
                           [[en objectForKey:@"sawText"] boolValue] &&
                           !has && empty) {
                    evidence = @"输入框已清空";
                } else if (bridgeOk &&
                           [[en objectForKey:@"files"] integerValue] > 0 &&
                           [[en objectForKey:@"sawAttach"] boolValue] &&
                           attach == 0 && empty && !has) {
                    evidence = @"附件预览已清空";
                }
                if (evidence && (bridgeOk || strongEvidence)) {
                    [me->_sendVerify332 removeObject:en];
                    [me forwardSendResult332:YES
                        method:bridgeOk ? method : @"timeout-scrape460"
                        detail:[NSString stringWithFormat:@"%@（已确认:%@）",
                            [en objectForKey:@"resultDetail"] ?: @"网页已接受",
                            evidence]
                        turnId:[en objectForKey:@"turnId443"]];
                    return;
                }
                if (!bridgeOk) return;
                double resultAt = [[en objectForKey:@"resultAt"] doubleValue];
                double window460 = [[en objectForKey:@"files"] integerValue] > 0
                    ? 14.0 : 10.0; /* 附件上传/慢站延长验证窗 */
                double age460 = [[NSDate date] timeIntervalSince1970] - resultAt;
                if (age460 > window460 && ![en objectForKey:@"finalCheckAt"]) {
                    [en setObject:[NSNumber numberWithDouble:
                        [[NSDate date] timeIntervalSince1970]]
                        forKey:@"finalCheckAt"];
                    [me scrapeMessages]; /* 超时定案前刮取核对一轮 */
                    DABootLog([NSString stringWithFormat:
                        @"send验证超时前刮取核对 %@ turn=%@ age=%.1f",
                        me->_provider.providerId,
                        [en objectForKey:@"turnId443"] ?: @"-", age460]);
                    return;
                }
                double finalAt = [[en objectForKey:@"finalCheckAt"] doubleValue];
                if (finalAt > 0 &&
                    [[NSDate date] timeIntervalSince1970] - finalAt > 1.6) {
                    [me->_sendVerify332 removeObject:en];
                    [me forwardSendResult332:NO method:method
                        detail:[NSString stringWithFormat:
                            @"网页未确认收到：已延长验证并刮取核对，输入框未清空且新条未出现，可能未发出（桥原报:%@）",
                            [en objectForKey:@"resultDetail"] ?: @""]
                        turnId:[en objectForKey:@"turnId443"]];
                }
            }];
    }
    if ([_sendVerify332 count]) {
        _sendPolling332 = YES;
        [self performSelector:@selector(pollSendVerify332) withObject:nil afterDelay:0.45];
    } else [self flushQueueFail443];
}

/* build332 删除/清除防误点:桥JS findByText是子串匹配且确认词含
   泛词「确定/Confirm」,可能点中删除附件/无关弹窗确定。原生在
   delete/deleteAll下发前注入捕获期点击守卫并限时武装:删除类
   点击须文本或aria精确命中白名单(泛词确定仅当所在弹窗含删除
   文案)+可见(尺寸/透明/pointer-events/未禁用)+位置校验(中心
   在视口内且elementFromPoint命中自身,未被遮挡),不合规拦截
   并diagnostic明示。会话行链接(href)不拦,防标题含删除误伤。
   武装窗外不干预用户手动操作;页面重载后下次删除重新注入。 */
- (void)armDeleteGuard332:(NSInteger)seconds onWeb:(WKWebView *)web332 then:(void (^)(void))next {
    NSString *js = [NSString stringWithFormat:
        @"(function(){var until=Date.now()+%ld*1000;"
        @"if(window.__daDeleteGuard332){window.__daDeleteGuard332.until=until;return 'rearmed';}"
        @"var G={until:until,blocked:0};window.__daDeleteGuard332=G;"
        @"var EXACT={'删除':1,'删除对话':1,'删除此对话':1,'删除该对话':1,'删除聊天':1,"
        @"'确认删除':1,'确定删除':1,'清除':1,'清空':1,'清除历史':1,'清除历史记录':1,"
        @"'清除所有对话':1,'清除全部对话':1,'清空历史记录':1,'delete':1,"
        @"'delete conversation':1,'delete chat':1,'delete this conversation':1,"
        @"'confirm delete':1,'clear':1,'clear history':1,"
        @"'clear all conversations':1,'delete all conversations':1};"
        @"var GENERIC={'确定':1,'确认':1,'confirm':1,'ok':1};"
        @"function norm(x){return (x||'').replace(/\\s+/g,' ').trim();}"
        @"function handler(e){if(Date.now()>G.until)return;"
        @"var t=e.target;var el=(t&&t.closest)?t.closest('button,[role=\"button\"],"
        @"[role=\"menuitem\"],[role=\"option\"],a,[aria-label]'):null;if(!el)return;"
        @"var txt=norm(el.innerText||el.textContent||'');"
        @"var aria=norm((el.getAttribute&&el.getAttribute('aria-label'))||'');"
        @"var low=txt.toLowerCase(),alow=aria.toLowerCase();"
        @"var generic=!!(GENERIC[txt]||GENERIC[low]||GENERIC[aria]||GENERIC[alow]);"
        @"if(!/删除|清除|清空|delete|clear/i.test(txt)&&"
        @"!/删除|清除|清空|delete|clear/i.test(aria)&&!generic)return;"
        @"if(el.tagName==='A'&&el.getAttribute('href')&&!EXACT[aria]&&!EXACT[alow])return;"
        @"var exact=!!(EXACT[txt]||EXACT[low]||EXACT[aria]||EXACT[alow]);"
        @"var ok=false,why='not-exact';"
        @"if(exact)ok=true;"
        @"else if(generic){var dlg=el.closest?el.closest('[role=\"dialog\"],"
        @"[role=\"alertdialog\"],dialog'):null;"
        @"if(dlg&&/删除|清除|清空|delete|clear/i.test(dlg.innerText||''))ok=true;"
        @"else why='generic-confirm-no-delete-dialog';}"
        @"if(ok){var r=el.getBoundingClientRect();var st=getComputedStyle(el);"
        @"var cx=r.left+r.width/2,cy=r.top+r.height/2;"
        @"var hit=document.elementFromPoint(cx,cy);"
        @"var hitOk=!!(hit&&(hit===el||(el.contains&&el.contains(hit))||(hit.contains&&hit.contains(el))));"
        @"if(!(r.width>=16&&r.height>=16&&cx>=0&&cy>=0&&cx<=window.innerWidth&&"
        @"cy<=window.innerHeight&&st.display!=='none'&&st.visibility!=='hidden'&&"
        @"parseFloat(st.opacity||'1')>0.05&&st.pointerEvents!=='none'&&!el.disabled&&"
        @"el.getAttribute('aria-disabled')!=='true'&&hitOk)){"
        @"ok=false;why='not-visible-or-covered rect='+Math.round(r.left)+','+"
        @"Math.round(r.top)+' '+Math.round(r.width)+'x'+Math.round(r.height)+' hit='+"
        @"(hit?hit.tagName:'none');}}"
        @"if(ok&&(/^(确认删除|确定删除)$/.test(txt)||low==='confirm delete'))"
        @"G.until=Math.min(G.until,Date.now()+3000);"
        @"if(!ok){e.preventDefault();e.stopPropagation();e.stopImmediatePropagation();"
        @"G.blocked++;"
        @"try{window.webkit.messageHandlers.%@.postMessage({action:'diagnostic',"
        @"data:'build332 删除防误点拦截 text='+txt+' aria='+aria+' why='+why});}catch(_){}}}"
        @"['pointerdown','mousedown','click'].forEach(function(t){"
        @"document.addEventListener(t,handler,true);});"
        @"return 'installed';})()",
        (long)seconds, _provider.handlerName];
    [(web332 ?: _webView) evaluateJavaScript:js completionHandler:^(id r, NSError *e) {
        DABootLog([NSString stringWithFormat:@"build332 删除守卫武装 %@ %lds %@ err=%@",
            _provider.providerId, (long)seconds, r,
            e ? [e localizedDescription] : @"-"]);
        if (next) next();
    }];
}
- (void)disarmDeleteGuard332 {
    [(_taskWeb332 ?: _webView) evaluateJavaScript:
        @"window.__daDeleteGuard332&&(window.__daDeleteGuard332.until=0);'disarmed'"
        completionHandler:nil];
}

#pragma mark - WKNavigationDelegate
/* 桥白名单导航隔离:主 frame 只加载 nav 档 host(官方聊天/第一方
   子域/已知登录 OAuth),外链/广告跳转/被劫持重定向不进 AI
   WebView 同桥加载——用户在登录层点开的 https 外链改走系统
   浏览器,程序化跳转直接拦截。子 frame 不拦(验证码/SSO iframe
   靠它工作,且子 frame 消息不被信任,见收消息校验)。
   about/blob 放行(空页/媒体预览,origin 无 host 或继承创建者,
   伪造不了桥消息);data/javascript/file 主 frame 拦截。
   非 http(s) scheme(支付宝/微信等登录 App 跳转)只在登录层
   可见时外开,后台页面程序化唤起其它 App 一律拦截。 */
- (void)webView:(WKWebView *)wv
    decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    NSURL *url = [[action request] URL];
    WKFrameInfo *target = [action targetFrame];
    if (target && ![target isMainFrame]) {
        handler(WKNavigationActionPolicyAllow); return;
    }
    NSString *scheme = [[url scheme] lowercaseString];
    /* 生成文件下载不进导航白名单吞掉:download 属性/blob/data/
       文件链接转 WKDownload,落宿主下载目录并明示完成/失败。
       后台删除任务页不下载,拦截记日志防串扰删除流程。 */
    if ([self isDownloadURL460:url action:action]) {
        if (wv == _taskWeb332) {
            handler(WKNavigationActionPolicyCancel);
            DABootLog([NSString stringWithFormat:
                @"后台任务页下载拦截 %@ host=%@", _provider.providerId,
                [url host] ?: scheme ?: @"-"]);
            return;
        }
        DABootLog([NSString stringWithFormat:
            @"WKDownload导航 %@ host=%@ ext=%@", _provider.providerId,
            [url host] ?: scheme ?: @"-", [url pathExtension] ?: @""]);
        handler(WKNavigationActionPolicyDownload); return;
    }
    if (!url || [scheme isEqualToString:@"about"] ||
        [scheme isEqualToString:@"blob"]) {
        handler(WKNavigationActionPolicyAllow); return;
    }
    if ([scheme isEqualToString:@"https"] ||
        [scheme isEqualToString:@"http"]) {
        if ([self host:[url host] inTier:@"nav"]) {
            handler(WKNavigationActionPolicyAllow); return;
        }
        handler(WKNavigationActionPolicyCancel);
        [self logBridgeDrop:@"主frame导航非白名单" host:[url host] action:nil];
        /* 只有用户亲手点开的 https 外链才外开;http 不外开防降级,
           程序化/重定向到外站不把用户甩出 App */
        if ([scheme isEqualToString:@"https"] && _loginVisible &&
            [action navigationType] == WKNavigationTypeLinkActivated)
            [self openExternalURL:url why:@"用户点开外链"];
        return;
    }
    handler(WKNavigationActionPolicyCancel);
    [self logBridgeDrop:@"主frame导航非http(s)" host:scheme action:nil];
    if (_loginVisible &&
        ![scheme isEqualToString:@"javascript"] &&
        ![scheme isEqualToString:@"data"] &&
        ![scheme isEqualToString:@"file"])
        [self openExternalURL:url why:@"登录层scheme跳转"];
}
- (void)webView:(WKWebView *)wv
    decidePolicyForNavigationResponse:(WKNavigationResponse *)response
    decisionHandler:(void (^)(WKNavigationResponsePolicy))handler {
    if (wv == _taskWeb332) { handler(WKNavigationResponsePolicyAllow); return; }
    NSURLResponse *resp = [response response];
    NSString *mime = [[resp MIMEType] lowercaseString] ?: @"";
    BOOL attachment460 = NO;
    if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
        NSDictionary *hdrs = [(NSHTTPURLResponse *)resp allHeaderFields];
        for (NSString *k in hdrs) {
            if ([[k lowercaseString] isEqualToString:@"content-disposition"] &&
                [[hdrs objectForKey:k] rangeOfString:@"attachment"
                    options:NSCaseInsensitiveSearch].location != NSNotFound)
                attachment460 = YES;
        }
    }
    BOOL fileMime460 = [mime isEqualToString:@"application/octet-stream"] ||
        [mime isEqualToString:@"application/pdf"] ||
        [mime isEqualToString:@"application/zip"] ||
        [mime hasPrefix:@"application/vnd."] ||
        [mime isEqualToString:@"application/msword"] ||
        [mime isEqualToString:@"application/epub+zip"];
    if (attachment460 || ![response canShowMIMEType] || fileMime460) {
        DABootLog([NSString stringWithFormat:
            @"WKDownload响应 %@ mime=%@ attachment=%d canShow=%d",
            _provider.providerId, mime, attachment460,
            [response canShowMIMEType]]);
        handler(WKNavigationResponsePolicyDownload); return;
    }
    handler(WKNavigationResponsePolicyAllow);
}
- (void)webView:(WKWebView *)wv
    navigationAction:(WKNavigationAction *)action
    didBecomeDownload:(WKDownload *)download {
    [self noteDownload460:download];
}
- (void)webView:(WKWebView *)wv
    navigationResponse:(WKNavigationResponse *)response
    didBecomeDownload:(WKDownload *)download {
    [self noteDownload460:download];
}
- (void)download:(WKDownload *)download
    decideDestinationUsingResponse:(NSURLResponse *)response
    suggestedFilename:(NSString *)suggestedFilename
    completionHandler:(void (^)(NSURL *))completionHandler {
    NSString *name = [self downloadName460:[response URL]
                                 suggested:suggestedFilename];
    char path460[1024], name460[256];
    if (!daHostDownloadDestination([name UTF8String], path460,
            (int)sizeof(path460), name460, (int)sizeof(name460))) {
        if (completionHandler) completionHandler(nil);
        if ([_delegate respondsToSelector:@selector(bridge:didFail:)])
            [_delegate bridge:self didFail:@"下载目录不可用，文件没下载"];
        return;
    }
    if (!_downloads460) _downloads460 = [[NSMutableDictionary alloc] init];
    [_downloads460 setObject:[NSMutableDictionary
        dictionaryWithObjectsAndKeys:
            [NSString stringWithUTF8String:path460], @"path",
            [NSString stringWithUTF8String:name460], @"name", nil]
        forKey:[NSString stringWithFormat:@"%p", (void *)download]];
    DABootLog([NSString stringWithFormat:@"WKDownload落盘 %@ name=%s",
        _provider.providerId, name460]);
    if (completionHandler)
        completionHandler([NSURL fileURLWithPath:
            [NSString stringWithUTF8String:path460]]);
}
- (void)downloadDidFinish:(WKDownload *)download {
    NSString *key = [NSString stringWithFormat:@"%p", (void *)download];
    NSDictionary *info = [[_downloads460 objectForKey:key] retain];
    [_downloads460 removeObjectForKey:key];
    NSString *path = [info objectForKey:@"path"];
    NSString *name = [info objectForKey:@"name"] ?: @"附件";
    daHostDownloadFinished([path UTF8String], [name UTF8String], 1, "");
    [info release];
}
- (void)download:(WKDownload *)download
    didFailWithError:(NSError *)error resumeData:(NSData *)resumeData {
    NSString *key = [NSString stringWithFormat:@"%p", (void *)download];
    NSDictionary *info = [[_downloads460 objectForKey:key] retain];
    [_downloads460 removeObjectForKey:key];
    NSString *name = [info objectForKey:@"name"] ?: @"附件";
    NSString *msg = [error localizedDescription] ?: @"网页下载中断";
    daHostDownloadFinished("", [name UTF8String], 0, [msg UTF8String]);
    if ([_delegate respondsToSelector:@selector(bridge:didFail:)])
        [_delegate bridge:self didFail:@"文件下载失败，可重试"];
    [info release];
}
- (void)webView:(WKWebView *)wv didFinishNavigation:(WKNavigation *)nav {
    daHostKillWKAccessory314(wv);
    if (wv == _taskWeb332) { /* build332 后台通道就绪刷删除队列,不走聊天afterLoad */
        _taskReady332 = YES;
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(taskLoadTimeout334) object:nil];
        [self performSelector:@selector(flushTaskQueue332)
                   withObject:nil afterDelay:1.0];
        return;
    } /* build314 内容视图建好后补压(创建期子视图可能未建) */
    _onlineState474 = 1; _onlineAt474 = [[NSDate date] timeIntervalSince1970];
    /* 进程终止/掉线恢复后主动推在线态,茶话会第二账号不假离线 */
    if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)])
        [_delegate bridge:self diagnostic:@"online474"];
    [self noteURL337]; [self healWebFrame337:@"didFinish"]; /* build337 */
    DABootLog([NSString stringWithFormat:@"web didFinish %@ url=%@", _provider.providerId,
        [[wv URL] absoluteString]]);
    [self performSelector:@selector(afterLoad) withObject:nil afterDelay:1.2];
    if (_loginVisible || _recovering317) /* build317 加载完复查真画出/恢复判定 */
        [self performSelector:@selector(ensurePainted) withObject:nil afterDelay:0.8];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)wv {
    if (wv == _taskWeb332) { /* build334 任务页崩不误报展示掉线 */
        _taskReady332 = NO;
        if (_taskBusy334) [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
            [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
            [NSNumber numberWithBool:NO], @"ok", @"crash", @"stage",
            @"后台删除页已重启，删除失败", @"evidence", nil] destroyWeb:YES];
        else if ([_taskQueue332 count]) {
            [self destroyTaskWeb334]; [self ensureTaskWeb332];
        } else [self destroyTaskWeb334];
        return;
    }
    /* build282 掉线隔离:只重载本家WebView并通知本家释放生成态,
       其他AI的页面/生成/登录态一概不动。
       build337 进程被杀恢复:先定格frame(膨胀框是被杀元凶,不修
       reload后仍按巨框渲染再被杀),reload当前URL(URL已空用
       _lastURL337),不清会话/模型(空刮守卫在VC保模型)。 */
    [self healWebFrame337:@"进程被杀"];
    NSString *cur337 = [[wv URL] absoluteString];
    if (![cur337 length]) cur337 = _lastURL337;
    daHostCrumb([[NSString stringWithFormat:
        @"build337 网页进程被杀恢复 %@ reload当前URL=%@ frame定格不清模型",
        _provider.providerId, cur337 ?: @"(空)"] UTF8String]);
    _onlineState474 = 0; _onlineAt474 = [[NSDate date] timeIntervalSince1970];
    DABootLog([NSString stringWithFormat:@"web process terminated build282掉线隔离 %@ reload", _provider.providerId]);
    _loaded = YES;
    if ([_delegate respondsToSelector:@selector(bridge:didFail:)])
        [_delegate bridge:self didFail:@"网页进程已重启，正在恢复"];
    if ([cur337 length])
        [wv loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:cur337]]];
    else [wv reload];
}
- (void)afterLoad {
    _loginProbeTries291 = 0; _loginProbeReloaded291 = NO;
    [self probeLogin291]; [self refreshConversations];
    [self scrapeMessages];
    /* 开关 afterLoad 重放校准:先通知 VC 记期望态,再延迟回读 */
    if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)])
        [_delegate bridge:self diagnostic:@"toggle-calibration460 afterLoad"];
    [self toggleCalibration460:@"afterLoad"];
}
- (void)webView:(WKWebView *)wv didFailNavigation:(WKNavigation *)nav withError:(NSError *)err {
    /* build282 掉线隔离:主动取消(-999,切页/重载)不是掉线,不报不改态 */
    if (wv == _taskWeb332) { /* build334 任务页加载失败明示销毁 */
        if ([err code] == -999) return;
        if (_taskBusy334) [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
            [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
            [NSNumber numberWithBool:NO], @"ok", @"load-fail", @"stage",
            @"后台删除页加载失败，删除失败", @"evidence", nil] destroyWeb:YES];
        else if (!_taskReady332)
            [self failAllTasks334:@"load-fail" evidence:@"后台删除页加载失败，删除失败"];
        else if ([_taskQueue332 count]) {
            [self destroyTaskWeb334]; [self ensureTaskWeb332];
        } else [self destroyTaskWeb334];
        return;
    }
    if ([err code] == -999) {
        DABootLog([NSString stringWithFormat:@"web didFail取消忽略 build282 %@ code=-999", _provider.providerId]);
        return;
    }
    _onlineState474 = 0; _onlineAt474 = [[NSDate date] timeIntervalSince1970];
    DABootLog([NSString stringWithFormat:@"web didFail build282掉线隔离 %@ url=%@ err=%@", _provider.providerId,
        [[wv URL] absoluteString], [err localizedDescription]]);
    if ([_delegate respondsToSelector:@selector(bridge:didFail:)])
        [_delegate bridge:self didFail:[NSString stringWithFormat:@"网页加载失败：%@（%@）", [err localizedDescription],
            _provider.proxyHint ? @"该 AI 可能需要代理，请检查网络/代理后重试" : @"请检查网络后重试"]];
    [self showLoginStatus424:[NSString stringWithFormat:@"%@ 加载失败：%@\n%@", _provider.name,
        [err localizedDescription],
        _provider.proxyHint ? @"该 AI 可能需要代理，请检查网络/代理后，再重新加载。"
                            : @"请确认网络正常，再重新加载。"]
        retry:YES];
}
- (void)webView:(WKWebView *)wv didFailProvisionalNavigation:(WKNavigation *)nav withError:(NSError *)err {
    [self webView:wv didFailNavigation:nav withError:err];
}

#pragma mark - WKUIDelegate (attachment file panel + target=_blank)
- (void)webView:(WKWebView *)wv runOpenPanelWithParameters:(id)params initiatedByFrame:(WKFrameInfo *)frame
    completionHandler:(void (^)(NSArray *urls))handler {
    [self finishOpenPanel331:nil]; /* build331 顶替旧面板先清 */
    _openPanelCompletion = handler ? (void (^)(NSArray *))_Block_copy(handler) : nil;
    NSArray *types = [NSArray arrayWithObjects:@"public.item", @"public.image", @"public.data", nil];
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc] initWithDocumentTypes:types inMode:UIDocumentPickerModeImport];
    [picker setDelegate:self];
    [picker setAllowsMultipleSelection:YES];
    if (_presenter) [_presenter presentViewController:picker animated:YES completion:nil];
    else [self finishOpenPanel331:nil]; /* build331 无presenter清登记不双回调 */
    [picker release];
}
- (void)documentPicker:(id)controller didPickDocumentsAtURLs:(NSArray *)urls {
    [self finishOpenPanel331:urls]; /* build331 */
}
- (void)documentPickerWasCancelled:(id)controller {
    [self finishOpenPanel331:nil]; /* build331 */
}
- (WKWebView *)webView:(WKWebView *)wv createWebViewWithConfiguration:(WKWebViewConfiguration *)config
    forNavigationAction:(WKNavigationAction *)action windowFeatures:(WKWindowFeatures *)features {
    /* 桥白名单新窗口隔离:此前任何 target=_blank/window.open 都同
       WebView 加载,外链页与桥同住。现 nav 档内(OAuth 弹窗等)
       才在发起的 WebView 内续走登录流程(后台任务页弹窗不再
       劫持展示页);非白名单不加载,登录层可见时 https 外开。 */
    NSURLRequest *req = [action request];
    NSURL *url = [req URL];
    NSString *scheme = [[url scheme] lowercaseString];
    if ([self isDownloadURL460:url action:action]) {
        /* target=_blank 生成文件:同页加载触发 WKDownload,不吞 */
        [wv loadRequest:req];
        return nil;
    }
    if (([scheme isEqualToString:@"https"] ||
         [scheme isEqualToString:@"http"]) &&
        [self host:[url host] inTier:@"nav"]) {
        [wv loadRequest:req];
        return nil;
    }
    if (url) {
        [self logBridgeDrop:@"新窗口非白名单" host:[url host] ?: scheme
                     action:nil];
        if ([scheme isEqualToString:@"https"] && _loginVisible)
            [self openExternalURL:url why:@"新窗口外链"];
    }
    return nil;
}
- (void)webView:(WKWebView *)wv runJavaScriptAlertPanelWithMessage:(NSString *)message
    initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))handler {
    if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)])
        [_delegate bridge:self diagnostic:[NSString stringWithFormat:@"网页提示：%@", message]];
    if (handler) handler();
}

/* build220 必须加视频封面:豆包抖音卡无真封面图(只有logo)时,JS把卡
   滚入后台WKWebView视口后post coverShot(rect为CSS像素),原生
   takeSnapshot截卡区域->jpeg dataURL缓存,下轮messages回填cover。
   rect按 bounds/innerWidth 比例换算(pageZoom/桌面视口差异都吸收),
   snapshotWidth封顶336防大图驻留;失败只记日志,占位兜底不闪退。 */
- (void)coverShot:(NSDictionary *)data {
    id key = [data objectForKey:@"key"];
    if (![key isKindOfClass:[NSString class]] || ![key length]) return;
    if ([_coverShots objectForKey:key]) { [self coverTouch347:key]; return; } /* build347 LRU命中续命 */
    if ([_coverShotBusy containsObject:key]) return;
    if ([_coverShotBusy count] >= 16) return; /* build347 在飞截图上限防堆积 */
    /* 类型守卫:坐标字段给字典/数组时 doubleValue 会崩,先验后用 */
    double x, y, w, hh, vw, vh;
    if (!daNumValue([data objectForKey:@"x"], &x) ||
        !daNumValue([data objectForKey:@"y"], &y) ||
        !daNumValue([data objectForKey:@"w"], &w) ||
        !daNumValue([data objectForKey:@"h"], &hh) ||
        !daNumValue([data objectForKey:@"vw"], &vw) ||
        !daNumValue([data objectForKey:@"vh"], &vh)) return;
    CGRect b = [_webView bounds];
    if (w < 40 || hh < 28 || vw < 50 || vh < 50 || b.size.width < 50) return;
    double sx = b.size.width / vw, sy = b.size.height / vh;
    CGRect r = CGRectMake(x * sx, y * sy, w * sx, hh * sy);
    { double x1 = r.origin.x < 0 ? 0 : r.origin.x, y1 = r.origin.y < 0 ? 0 : r.origin.y;
      double x2 = r.origin.x + r.size.width, y2 = r.origin.y + r.size.height;
      if (x2 > b.size.width) x2 = b.size.width; if (y2 > b.size.height) y2 = b.size.height;
      r = CGRectMake(x1, y1, x2 - x1, y2 - y1); } /* 头文件无CGRectIntersection */
    if (r.size.width < 32 || r.size.height < 24) {
        DABootLog([NSString stringWithFormat:@"coverShot220 rect出界 %@ %.0f,%.0f %.0fx%.0f bounds=%.0fx%.0f",
            _provider.providerId, r.origin.x, r.origin.y, r.size.width, r.size.height, b.size.width, b.size.height]);
        return;
    }
    Class cfgCls = NSClassFromString(@"WKSnapshotConfiguration");
    if (!cfgCls || ![_webView respondsToSelector:@selector(takeSnapshotWithConfiguration:completionHandler:)]) return;
    id cfg = [[cfgCls alloc] init];
        if ([cfg respondsToSelector:@selector(setRect:)])
        ((void (*)(id, SEL, CGRect))objc_msgSend)(cfg, @selector(setRect:), r);
    if ([cfg respondsToSelector:@selector(setSnapshotWidth:)])
        ((void (*)(id, SEL, id))objc_msgSend)(cfg, @selector(setSnapshotWidth:),
            [NSNumber numberWithDouble:336.0]);
    if ([cfg respondsToSelector:@selector(setAfterScreenUpdates:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(cfg, @selector(setAfterScreenUpdates:), YES);
    [_coverShotBusy addObject:key];
    DAWebBridge *me = self; NSString *k2 = [key retain];
    ((void (*)(id, SEL, id, void *))objc_msgSend)(_webView,
        @selector(takeSnapshotWithConfiguration:completionHandler:), cfg,
        (void *)^(id img, id err) {
            [me->_coverShotBusy removeObject:k2];
            NSData *jpg = nil;
            if (img) {
                extern NSData *UIImageJPEGRepresentation(id, double);
                jpg = UIImageJPEGRepresentation(img, 0.72);
            }
            if (jpg && [jpg length] > 800 && [jpg length] < 600000) {
                NSString *du = [NSString stringWithFormat:@"data:image/jpeg;base64,%@",
                    [jpg base64EncodedStringWithOptions:0]];
                /* build347 cover缓存上限24 LRU式逐条淘汰,不整表清空 */
                [me->_coverShots setObject:du forKey:k2];
                [me coverTouch347:k2];
                DABootLog([NSString stringWithFormat:@"coverShot220 封面截图成功 %@ len=%lu",
                    me->_provider.providerId, (unsigned long)[du length]]);
                [me scrapeMessages]; /* 重刮回填cover,签名含cover长必刷新 */
            } else {
                DABootLog([NSString stringWithFormat:@"coverShot220 截图失败 %@ err=%@ len=%lu",
                    me->_provider.providerId, err ? [err localizedDescription] : @"-",
                    (unsigned long)[jpg length]]);
            }
            [k2 release];
        });
    [cfg release];
}
#pragma mark - WKScriptMessageHandler
- (void)userContentController:(WKUserContentController *)ucc didReceiveScriptMessage:(WKScriptMessage *)message {
    if (![[message name] isEqualToString:_provider.handlerName]) return;
    id body = [message body];
    if (![body isKindOfClass:[NSDictionary class]]) return;
    id actionObj349 = [body objectForKey:@"action"];
    if (![actionObj349 isKindOfClass:[NSString class]] ||
        ![actionObj349 length] || [actionObj349 length] > 64) return; /* build349 类型守卫 */
    if ([message webView] != _webView && [message webView] != _taskWeb332) return; /* build349 未知页不串主路 */
    NSString *action = actionObj349;
    /* 桥白名单来源校验:messageHandler 在任何 frame/页面都可达,
       注入守卫之外再验 securityOrigin + 主 frame——
       主 frame full 档全权;signal 档(登录/OAuth 页)只许登录
       信号;子 frame 仅 Muse sub 明确子域且禁会话/侧栏/登录/
       删除类;非 https origin 一律不认。任一不合直接丢弃。 */
    WKFrameInfo *frameInfo = [message frameInfo];
    WKSecurityOrigin *origin = frameInfo ? [frameInfo securityOrigin] : nil;
    NSString *originHost = origin ? [origin host] : nil;
    if (!origin || ![[origin protocol] isEqualToString:@"https"]) {
        [self logBridgeDrop:@"非https origin" host:originHost action:action];
        return;
    }
    if ([frameInfo isMainFrame]) {
        if (![self host:originHost inTier:@"full"]) {
            BOOL signalOK = [self host:originHost inTier:@"signal"] &&
                ([action isEqualToString:@"needLogin"] ||
                 [action isEqualToString:@"loginBlocked"] ||
                 [action isEqualToString:@"diagnostic"] ||
                 [action isEqualToString:@"diag"] ||
                 [action isEqualToString:@"cmdAck"]);
            if (!signalOK) {
                [self logBridgeDrop:@"主frame非白名单" host:originHost
                             action:action];
                return;
            }
        }
    } else {
        if (![self host:originHost inTier:@"sub"] ||
            [action isEqualToString:@"conversations"] ||
            [action isEqualToString:@"sideItems"] ||
            [action isEqualToString:@"needLogin"] ||
            [action isEqualToString:@"loggedIn"] ||
            [action isEqualToString:@"loginBlocked"] ||
            [action isEqualToString:@"deleteResult"] ||
            [action isEqualToString:@"genProgress443"] ||
            [action isEqualToString:@"clearAllProgress"] ||
            [action isEqualToString:@"cmdAck"]) {
            [self logBridgeDrop:@"子frame不放行" host:originHost
                         action:action];
            return;
        }
    }
    /* data 入口深清洗(类型守卫):非预期类型丢弃不崩溃,后续各
       分支只面对 NSString/NSNumber/NSArray/NSDictionary */
    id data = daSanitizeBridgeData([body objectForKey:@"data"], 0);
    /* build334 后台任务通道早路由:只认删除结果/清除进度,其余
       (消息/会话/登录态/诊断/错误)一律不进展示模型与登录判定,
       登录态以展示浏览器为准;验证码/401只明示删除失败走左页。
       旧版loginBlocked放行后先命中展示分支翻登录态,任务分支成死代码 */
    BOOL fromTask334 = _taskWeb332 && [message webView] == _taskWeb332;
    if (!fromTask334) { _onlineState474 = 1; _onlineAt474 = [[NSDate date] timeIntervalSince1970]; }
    if (fromTask334 && ![action isEqualToString:@"clearAllProgress"]) {
        if ([action isEqualToString:@"deleteResult"] &&
            [data isKindOfClass:[NSDictionary class]]) {
            DABootLog([NSString stringWithFormat:@"build334 deleteResult %@ %@",
                _provider.providerId, data]);
            NSString *rid = [[data objectForKey:@"id"] isKindOfClass:[NSString class]]
                ? [data objectForKey:@"id"] : @"";
            NSString *curId = [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] ?: @"";
            BOOL match334 = ![rid length] || ![curId length] ||
                [rid isEqualToString:curId] || [rid hasSuffix:curId] ||
                [curId hasSuffix:rid];
            if (_taskBusy334 && match334) [self finishTask334:data];
            else DABootLog([NSString stringWithFormat:
                @"build334 deleteResult过期/不匹配忽略 %@ rid=%@ cur=%@",
                _provider.providerId, rid, curId]);
        } else if ([action isEqualToString:@"loginBlocked"]) {
            if (_taskBusy334) [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
                [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
                [NSNumber numberWithBool:NO], @"ok", @"blocked", @"stage",
                @"后台页需验证/登录，请展开网页版处理后再删", @"evidence", nil]
                destroyWeb:YES];
        } else if ([action isEqualToString:@"error"]) {
            NSString *t = [data isKindOfClass:[NSString class]] ? data : @"";
            DABootLog([NSString stringWithFormat:@"build334 后台页error %@ %@",
                _provider.providerId, t]);
            if (_taskBusy334 &&
                ([t rangeOfString:@"没找到"].location != NSNotFound ||
                 [t rangeOfString:@"不支持"].location != NSNotFound))
                [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
                    [[_taskCurrent334 objectForKey:@"args"] objectForKey:@"id"] ?: @"", @"id",
                    [NSNumber numberWithBool:NO], @"ok", @"menu", @"stage",
                    t, @"evidence", nil]];
        } else if ([action isEqualToString:@"diagnostic"] ||
                   [action isEqualToString:@"diag"]) {
            DABootLog([NSString stringWithFormat:@"build334 后台页diag %@ %@",
                _provider.providerId,
                [data isKindOfClass:[NSString class]] ? data : [data description]]);
            daHostCrumb([[NSString stringWithFormat:@"diag %@ %@",
                _provider.providerId,
                [data isKindOfClass:[NSString class]] ? data : [data description]]
                UTF8String]);
        } else if ([action isEqualToString:@"cmdAck"]) {
            DABootLog([NSString stringWithFormat:@"cmdAck后台 %@ %@",
                _provider.providerId, data]);
        }
        return;
    }
    if ([action isEqualToString:@"conversations"] && [data isKindOfClass:[NSArray class]]) {
        /* build347 回读晋升:verifyAll347条目在本轮刮取raw中确无
           id且无标题才转confirmed;仍在raw只过滤不确认,窗过期恢复 */
        { NSMutableSet *rawIds347 = [NSMutableSet set];
          NSMutableSet *rawTitles347 = [NSMutableSet set];
          for (NSUInteger i = 0; i < [data count]; i++) {
              id d = [data objectAtIndex:i];
              if (![d isKindOfClass:[NSDictionary class]]) continue;
              DAConversation *rc = [[DAConversation alloc]
                  initWithDictionary:d index:(NSInteger)i];
              if ([rc.convId length]) [rawIds347 addObject:rc.convId];
              NSString *rt = [self normTitle347:rc.title];
              if ([rt length]) [rawTitles347 addObject:rt];
              [rc release];
          }
          for (NSString *k in [[[_tombstones334 allKeys] copy] autorelease]) {
              if (![[_tombstones334 objectForKey:k]
                      isEqualToString:@"verifyAll347"]) continue;
              if ([k hasPrefix:@"title347:"]) {
                  if (![rawTitles347 containsObject:
                          [k substringFromIndex:9]])
                      [self setTombstone346:k value:@"confirmed"];
              } else if (![rawIds347 containsObject:k]) {
                  [self setTombstone346:k value:@"confirmed"];
                  [[[self state347] objectForKey:@"pendingDelete347"]
                      removeObject:k];
              }
          } }
        NSMutableArray *list = [NSMutableArray array];
        NSMutableSet *seenExact347 = [NSMutableSet set]; /* build347 精确id去重 */
        for (NSUInteger i = 0; i < [data count]; i++) {
            id d = [data objectAtIndex:i];
            if (![d isKindOfClass:[NSDictionary class]]) continue;
            DAConversation *c = [[DAConversation alloc] initWithDictionary:d index:(NSInteger)i];
            /* build333 Muse历史原生兜底:导航词/空id不进左卡,
               同id同标题去重;主聊天muse-main与/thread/侧聊保留 */
            /* build347 刮取读墓碑:cid+标题兜底+pendingDelete集合+
               pendingDeleteAll标志过滤,陈旧刮取不复活已删行 */
            BOOL bad333 = [self isTombstoned347:c.convId title:c.title];
            if (!bad333 && [c.convId length]) {
                if ([seenExact347 containsObject:c.convId]) bad333 = YES;
                else [seenExact347 addObject:c.convId];
            }
            if (_isMuse318) {
                NSArray *ban333 = [NSArray arrayWithObjects:@"消息",@"发现",@"我的",@"主页",@"首页",@"新对话",@"新建对话",@"搜索",@"搜索对话",@"设置",@"登录",@"历史对话",nil];
                if (![c.convId length] || [c.convId isEqualToString:@"/"] ||
                    [ban333 containsObject:c.title]) bad333 = YES;
                for (NSUInteger j = 0; !bad333 && j < [list count]; j++) {
                    DAConversation *o = [list objectAtIndex:j];
                    if ([o.convId isEqualToString:c.convId] ||
                        [o.title isEqualToString:c.title]) bad333 = YES;
                }
            }
            if (!bad333 && [c.title length]) [list addObject:c];
            [c release];
        }
        /* build346 缓存上限:历史模型封顶300,左卡收集/签名不再随
           无限历史线性膨胀卡顿;超出尾部下次刮取仍可分页进入 */
        while ([list count] > 300) [list removeLastObject];
        [_conversations removeAllObjects];
        [_conversations addObjectsFromArray:list];
        if ([list count]) [self noteLoginEvidence332:@"conversations"]; /* build332 */
        if ([_delegate respondsToSelector:@selector(bridge:didUpdateConversations:)])
            [_delegate bridge:self didUpdateConversations:list];
    } else if ([action isEqualToString:@"messages"] && [data isKindOfClass:[NSDictionary class]]) {
        id raw = [data objectForKey:@"list"];
        if (_isMuse318) { /* build331 桥post同计数只记变化 */
            NSString *ps331 = [NSString stringWithFormat:@"%lu/%@",
                (unsigned long)([raw isKindOfClass:[NSArray class]] ? [raw count] : 0),
                [data objectForKey:@"generating"]];
            if (![ps331 isEqualToString:_lastPostLogSig331]) {
                [_lastPostLogSig331 release]; _lastPostLogSig331 = [ps331 copy];
                DABootLog([NSString stringWithFormat:@"build320 Muse桥post raw=%lu gen=%@",
                    (unsigned long)([raw isKindOfClass:[NSArray class]] ? [raw count] : 0),
                    [data objectForKey:@"generating"]]);
            }
        }
        NSMutableArray *list = [NSMutableArray array];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (NSUInteger i = 0; i < [raw count]; i++) {
                id d = [raw objectAtIndex:i];
                if (![d isKindOfClass:[NSDictionary class]]) continue;
                DAMessage *m = [[DAMessage alloc] initWithDictionary:d index:(NSInteger)i];
                [list addObject:m]; [m release];
            }
        }
        /* build220 后台截图封面回填:cover空且shotKey命中缓存->dataURL */
        for (NSUInteger mi = 0; mi < [list count]; mi++) {
            DAMessage *mm = [list objectAtIndex:mi];
            for (NSUInteger ai = 0; ai < [mm.attachments count]; ai++) {
                NSMutableDictionary *at = [mm.attachments objectAtIndex:ai];
                if (![at isKindOfClass:[NSMutableDictionary class]]) continue;
                id cov = [at objectForKey:@"cover"], sk = [at objectForKey:@"shotKey"];
                if ((![cov isKindOfClass:[NSString class]] || ![cov length]) &&
                    [sk isKindOfClass:[NSString class]]) {
                    NSString *hit = [_coverShots objectForKey:sk];
                    if (hit) { [at setObject:hit forKey:@"cover"];
                               [self coverTouch347:sk]; } /* build347 LRU命中 */
                }
            }
        }
        id cid = [data objectForKey:@"conversationId"];
        if (_isMuse318 && [cid isKindOfClass:[NSString class]] && [cid isEqualToString:@"/"])
            cid = @"muse-main"; /* build333 主聊天path=/稳定cid不丢回复 */
        if ([cid isKindOfClass:[NSString class]] &&
            (!_isMuse318 || [cid length]))
            self.currentConversationId = cid;
        id gen = [data objectForKey:@"generating"];
        BOOL generating = [gen isKindOfClass:[NSNumber class]] && [gen boolValue];
        { /* 进展记账:内容签名(条数+正文长+附件数)变或生成中
             即刷新 lastProgressAt443,长回复看门狗按进展判活 */
          unsigned long long sig443 = [list count];
          for (NSUInteger i443 = 0; i443 < [list count]; i443++) {
              DAMessage *mm443 = [list objectAtIndex:i443];
              sig443 += [mm443.content length] * 131ULL +
                  [mm443.thinking length] * 7ULL +
                  [mm443.attachments count] * 17ULL;
          }
          NSString *sigS443 = [NSString stringWithFormat:@"%llu", sig443];
          if (generating || ![sigS443 isEqualToString:_lastContentSig443]) {
              [_lastContentSig443 release];
              _lastContentSig443 = [sigS443 copy];
              [self noteProgress443:generating];
          } else _bridgeGenerating443 = generating;
        }
        { BOOL asst332 = generating; /* build332 助手回复/生成=已登录实证(286) */
          for (NSUInteger i332 = 0; i332 < [list count] && !asst332; i332++) {
              DAMessage *mm332 = [list objectAtIndex:i332];
              if (![mm332.role isEqualToString:@"user"] && [mm332.content length]) asst332 = YES;
          }
          if (asst332) [self noteLoginEvidence332:@"messages"]; }
        if (_isMuse318) [self museScrapeConfirm:list
            generating:generating cid:_currentConversationId];
        if ([_delegate respondsToSelector:@selector(bridge:didUpdateMessages:conversationId:generating:)])
            [_delegate bridge:self didUpdateMessages:list conversationId:_currentConversationId generating:generating];
    } else if ([action isEqualToString:@"genProgress443"]) {
        /* 生成心跳:无 DOM 变异的长生图/长思考靠它证明还在生成,
           只刷新进展时刻,不进消息模型。来源校验已在入口完成
           (full 档主 frame),signal/子 frame 不放行。 */
        BOOL gen443 = [data isKindOfClass:[NSDictionary class]] &&
            [[data objectForKey:@"generating"] isKindOfClass:[NSNumber class]] &&
            [[data objectForKey:@"generating"] boolValue];
        if (gen443) [self noteProgress443:YES];
        else _bridgeGenerating443 = NO;
    } else if ([action isEqualToString:@"loginBlocked"]) {
        NSString *t = [data isKindOfClass:[NSString class]] ? data : @"网页版登录被拦截";
        /* build332 近120s有实证时拦截误报不覆盖已确认已登录(289口径) */
        if (_loginProbeState291 == 1 && _loginStrongEvidenceAt332 > 0 &&
            [[NSDate date] timeIntervalSince1970] - _loginStrongEvidenceAt332 < 120) {
            DABootLog([NSString stringWithFormat:
                @"build332 loginBlocked误报拦截 %@ evidenceAge=%.0fs", _provider.providerId,
                [[NSDate date] timeIntervalSince1970] - _loginStrongEvidenceAt332]);
        } else {
            [self applyLogin332:0 strong:YES source:@"loginBlocked" notify:NO];
            if ([_delegate respondsToSelector:@selector(bridge:loginBlocked:)]) [_delegate bridge:self loginBlocked:t];
            else if ([_delegate respondsToSelector:@selector(bridge:didFail:)]) [_delegate bridge:self didFail:t];
        }
    } else if ([action isEqualToString:@"needLogin"]) {
        /* build332 桥提示只触发原生核查,不盲转;近120s实证直接忽略 */
        if (_loginProbeState291 == 1 && _loginStrongEvidenceAt332 > 0 &&
            [[NSDate date] timeIntervalSince1970] - _loginStrongEvidenceAt332 < 120)
            DABootLog([NSString stringWithFormat:
                @"build332 needLogin误报拦截 %@ evidenceAge=%.0fs", _provider.providerId,
                [[NSDate date] timeIntervalSince1970] - _loginStrongEvidenceAt332]);
        else if (_loginProbeState291 != 0)
            [self probeLogin332Force:YES hint:0];
    } else if ([action isEqualToString:@"loggedIn"]) {
        if (_loginProbeState291 != 1) [self probeLogin332Force:YES hint:1]; /* build332 */
    } else if ([action isEqualToString:@"toggleState"] && [data isKindOfClass:[NSDictionary class]]) {
        id nm = [data objectForKey:@"name"]; id on = [data objectForKey:@"on"]; id found = [data objectForKey:@"found"];
        if ([_delegate respondsToSelector:@selector(bridge:didChangeToggle:on:found:)])
            [_delegate bridge:self didChangeToggle:([nm isKindOfClass:[NSString class]]?nm:@"")
                on:([on isKindOfClass:[NSNumber class]] && [on boolValue])
                found:([found isKindOfClass:[NSNumber class]] && [found boolValue])];
    } else if ([action isEqualToString:@"diagnostic"] ||
               [action isEqualToString:@"diag"]) {
        NSString *t = [data isKindOfClass:[NSString class]] ? data
            : (data ? [data description] : @"");
        DABootLog([NSString stringWithFormat:@"diag %@ %@",
            _provider.providerId, t]);
        if ([_delegate respondsToSelector:@selector(bridge:diagnostic:)]) [_delegate bridge:self diagnostic:t];
        if ([t rangeOfString:@"newConversation-verified460"].location != NSNotFound)
            [self toggleCalibration460:@"newConversation-verified"];
    } else if ([action isEqualToString:@"cmdAck"]) {
        NSDictionary *ack = [data isKindOfClass:[NSDictionary class]] ? data : nil;
        NSString *cmdName = daStrOrNil([ack objectForKey:@"name"]) ?: @"?";
        NSString *state = daStrOrNil([ack objectForKey:@"state"]) ?: @"";
        BOOL okAck = [[ack objectForKey:@"ok"] boolValue];
        DABootLog([NSString stringWithFormat:@"cmdAck %@ %@ state=%@ ok=%d %@",
            _provider.providerId, cmdName, state, okAck,
            daStrOrNil([ack objectForKey:@"detail"]) ?: @""]);
        daHostCrumb([[NSString stringWithFormat:@"cmdAck %@ %@ %@ ok=%d",
            _provider.providerId, cmdName, state, okAck] UTF8String]);
        if (!okAck && [state isEqualToString:@"unknown"] &&
            [_delegate respondsToSelector:@selector(bridge:didFail:)])
            [_delegate bridge:self didFail:@"网页操作不支持，没执行"];
    } else if ([action isEqualToString:@"sendLog"]) {
        NSString *step = [data isKindOfClass:[NSDictionary class]] ? [data objectForKey:@"step"] : nil;
        NSString *detail = [data isKindOfClass:[NSDictionary class]] ? [data objectForKey:@"detail"] : nil;
        DABootLog([NSString stringWithFormat:@"send %@ %@ %@",
            _provider.providerId,
            [step isKindOfClass:[NSString class]] ? step : @"?",
            [detail isKindOfClass:[NSString class]] ? detail : @""]);
        /* 445 sendLog只进boot日志不进导出日志,附件断点无从查。
           附件/发送关键步同步面包屑(量小:每轮数条)。 */
        if ([step isKindOfClass:[NSString class]] &&
            ([step hasPrefix:@"files"] || [step hasPrefix:@"send-"] ||
             [step isEqualToString:@"start"] ||
             [step isEqualToString:@"filled"]))
            daHostCrumb([[NSString stringWithFormat:@"sendLog %@ %@ %@",
                _provider.providerId, step,
                [detail isKindOfClass:[NSString class]] ? detail : @""]
                UTF8String]);
    } else if ([action isEqualToString:@"sendResult"]) {
        BOOL ok = NO; NSString *method = @""; NSString *detail = @"";
        NSString *turn443 = @"";
        if ([data isKindOfClass:[NSDictionary class]]) {
            id o = [data objectForKey:@"ok"]; ok = [o isKindOfClass:[NSNumber class]] && [o boolValue];
            id m = [data objectForKey:@"method"]; if ([m isKindOfClass:[NSString class]]) method = m;
            id d = [data objectForKey:@"detail"]; if ([d isKindOfClass:[NSString class]]) detail = d;
            id t443 = [data objectForKey:@"turnId"];
            if ([t443 isKindOfClass:[NSString class]]) turn443 = t443;
        }
        DABootLog([NSString stringWithFormat:@"send %@ bridge-result ok=%d method=%@ turn=%@ %@",
            _provider.providerId, ok, method, turn443, detail]);
        /* build332 ok须原生DOM确认真进网页才转发;失败立即明示。
           回执关联:带 turnId 按 id 精确匹配验证条目(同文连发/
           乱序回执不串条);该条已有 resultOk 的重复回执直接弃,
           不再落到下一条冒充其回执。无 turnId(旧桥)退回 FIFO
           首条未决。早期错误(登记前/排队转出后)无匹配条目也
           照样带 turnId 转发,不因对不上号被丢。 */
        NSMutableDictionary *en332 = nil;
        if ([turn443 length]) {
            for (NSUInteger i332 = 0; i332 < [_sendVerify332 count]; i332++) {
                NSMutableDictionary *c332 = [_sendVerify332 objectAtIndex:i332];
                if ([[c332 objectForKey:@"turnId443"] isEqualToString:turn443]) {
                    en332 = c332; break;
                }
            }
            if (en332 && [en332 objectForKey:@"resultOk"]) {
                DABootLog([NSString stringWithFormat:
                    @"sendResult重复回执弃 %@ turn=%@ method=%@",
                    _provider.providerId, turn443, method]);
                return;
            }
        } else {
            for (NSUInteger i332 = 0; i332 < [_sendVerify332 count]; i332++) {
                NSMutableDictionary *c332 = [_sendVerify332 objectAtIndex:i332];
                if (![c332 objectForKey:@"resultOk"]) { en332 = c332; break; }
            }
            if (en332) turn443 = [en332 objectForKey:@"turnId443"] ?: @"";
        }
        if (!ok) {
            if (en332) [_sendVerify332 removeObject:en332];
            [self forwardSendResult332:NO method:method
                detail:([detail length] ? detail : @"网页发送失败，未发出")
                turnId:turn443];
            [self flushQueueFail443];
        } else {
            if (!en332) { /* 无登记条目(异常路径):建条走同一验证,不盲报成功 */
                en332 = [NSMutableDictionary dictionary];
                [en332 setObject:turn443 forKey:@"turnId443"];
                [en332 setObject:@"" forKey:@"text"];
                [en332 setObject:[NSNumber numberWithDouble:
                    [[NSDate date] timeIntervalSince1970]] forKey:@"at"];
                [en332 setObject:[NSNumber numberWithInteger:-1] forKey:@"baseOcc"];
                [_sendVerify332 addObject:en332];
                DABootLog([NSString stringWithFormat:
                    @"build332 sendResult无登记条目 %@ method=%@ 走验证", _provider.providerId, method]);
            }
            [en332 setObject:[NSNumber numberWithBool:YES] forKey:@"resultOk"];
            [en332 setObject:method forKey:@"resultMethod"];
            [en332 setObject:detail forKey:@"resultDetail"];
            [en332 setObject:[NSNumber numberWithDouble:
                [[NSDate date] timeIntervalSince1970]] forKey:@"resultAt"];
            if (!_sendPolling332) {
                _sendPolling332 = YES;
                [self performSelector:@selector(pollSendVerify332)
                           withObject:nil afterDelay:0.1];
            }
        }
    } else if ([action isEqualToString:@"sideItems"] && [data isKindOfClass:[NSArray class]]) {
        [_sideItems removeAllObjects];
        /* build346 缓存上限60:刮取再多也不堆积,展示层再过滤账号设置 */
        for (NSUInteger i = 0; i < [data count] && [_sideItems count] < 60; i++) {
            id d = [data objectAtIndex:i];
            if ([d isKindOfClass:[NSDictionary class]] &&
                [[d objectForKey:@"label"] isKindOfClass:[NSString class]]) {
                /* build229 用户改令:功能保留,只修标题显示异常(原生
                   兜底)——截掉 ⌘/⇧/⌥/⌃ 快捷键后缀,截后为空的纯
                   快捷键碎片行不显示,同名行去重只留一条 */
                NSString *lb = [d objectForKey:@"label"];
                NSUInteger cutAt = NSNotFound;
                NSArray *syms = [NSArray arrayWithObjects:@"⌘", @"⇧", @"⌥", @"⌃", nil];
                for (NSUInteger s = 0; s < [syms count]; s++) {
                    NSRange r = [lb rangeOfString:[syms objectAtIndex:s]];
                    if (r.location != NSNotFound && r.location < cutAt) cutAt = r.location;
                }
                if (cutAt != NSNotFound)
                    lb = [[lb substringToIndex:cutAt]
                        stringByTrimmingCharactersInSet:
                            [NSCharacterSet whitespaceCharacterSet]];
                if (![lb length]) continue;
                /* build333 Muse侧栏原生兜底(截图:历史标题与
                   「消息」串入左侧功能):导航词/长截断标题/
                   已在历史列表的标题不进侧栏功能 */
                if (_isMuse318) {
                    /* build346 设置放行:左卡展示层只留账号设置类,
                       其余导航词仍不进sideItems */
                    NSArray *ban333 = [NSArray arrayWithObjects:@"消息",@"发现",@"我的",@"主页",@"首页",@"新对话",@"新建对话",@"搜索",@"搜索对话",@"登录",@"历史对话",@"全部对话",@"最近对话",@"主聊天",nil];
                    if ([ban333 containsObject:lb] || [lb length] > 16 ||
                        [lb rangeOfString:@"…"].location != NSNotFound ||
                        [lb rangeOfString:@"..."].location != NSNotFound)
                        continue;
                    BOOL inConv333 = NO;
                    for (NSUInteger j = 0; j < [_conversations count]; j++)
                        if ([[[_conversations objectAtIndex:j] title]
                                isEqualToString:lb]) { inConv333 = YES; break; }
                    if (inConv333) continue;
                }
                BOOL dup = NO;
                for (NSUInteger j = 0; j < [_sideItems count]; j++)
                    if ([[[_sideItems objectAtIndex:j] objectForKey:@"label"]
                            isEqualToString:lb]) { dup = YES; break; }
                if (dup) continue;
                if ([lb isEqualToString:[d objectForKey:@"label"]]) {
                    [_sideItems addObject:d];
                } else {
                    NSMutableDictionary *nd = [NSMutableDictionary dictionaryWithDictionary:d];
                    [nd setObject:lb forKey:@"label"];
                    [_sideItems addObject:nd];
                }
            }
        }
        if ([_delegate respondsToSelector:@selector(bridge:didUpdateSideItems:)])
            [_delegate bridge:self didUpdateSideItems:_sideItems];
    } else if ([action isEqualToString:@"cloud"]) {
        BOOL on = [data isKindOfClass:[NSDictionary class]] &&
                  [[data objectForKey:@"on"] isKindOfClass:[NSNumber class]] &&
                  [[data objectForKey:@"on"] boolValue];
        DABootLog([NSString stringWithFormat:@"cloud %@ on=%d", _provider.providerId, on]);
        if ([_delegate respondsToSelector:@selector(bridge:cloudMode:)])
            [_delegate bridge:self cloudMode:on];
    } else if ([action isEqualToString:@"sourcesDetail"] && [data isKindOfClass:[NSDictionary class]]) {
        id raw = [data objectForKey:@"sources"];
        NSMutableArray *list = [NSMutableArray array];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (NSUInteger i = 0; i < [raw count]; i++) {
                id d = [raw objectAtIndex:i];
                if (![d isKindOfClass:[NSDictionary class]]) continue;
                DAMessage *tmp = [[DAMessage alloc] initWithDictionary:
                    [NSDictionary dictionaryWithObjectsAndKeys:@"assistant",@"role",@"",@"content",
                     [NSArray arrayWithObject:d],@"sources",nil] index:0];
                if ([tmp.sources count]) [list addObject:[tmp.sources objectAtIndex:0]];
                [tmp release];
            }
        }
        id ix = [data objectForKey:@"index"];
        DABootLog([NSString stringWithFormat:@"sourcesDetail %@ n=%lu", _provider.providerId,(unsigned long)[list count]]);
        if ([_delegate respondsToSelector:@selector(bridge:sourcesDetail:atIndex:)])
            [_delegate bridge:self sourcesDetail:list
                      atIndex:([ix isKindOfClass:[NSNumber class]] ? [ix integerValue] : -1)];
    } else if ([action isEqualToString:@"coverShot"] && [data isKindOfClass:[NSDictionary class]]) {
        [self coverShot:data]; /* build220 后台截图卡区域作视频封面 */
    } else if ([action isEqualToString:@"videoStream"]) { /* build211 弹窗播放真流回传 */
        if ([_delegate respondsToSelector:@selector(bridge:videoStream:)])
            [_delegate bridge:self videoStream:([data isKindOfClass:[NSDictionary class]] ? data : [NSDictionary dictionary])];
    } else if ([action isEqualToString:@"playMsg"]) {
        if ([_delegate respondsToSelector:@selector(bridgePlayMsgOk:)])
            [_delegate bridgePlayMsgOk:self];
    } else if ([action isEqualToString:@"deleteResult"] && [data isKindOfClass:[NSDictionary class]]) {
        /* build334 展示页deleteResult不终结后台任务,只在无任务时转左页提示;
           build335 unsupported 同样截在 delegate 前不进失败横幅/重试 */
        if (!_taskBusy334 && ![self routeUnsupported335:data] &&
            [_delegate respondsToSelector:@selector(bridge:deleteResult:)])
            [_delegate bridge:self deleteResult:data];
    } else if ([action isEqualToString:@"clearAllProgress"] && [data isKindOfClass:[NSDictionary class]]) {
        DABootLog([NSString stringWithFormat:@"clearAll %@ %@", _provider.providerId, data]);
        /* 类型守卫:state 给 NSNumber/字典时 isEqualToString: 会崩,
           remaining/failed 给容器时 integerValue 会崩,先验后用 */
        NSString *st332 = daStrOrNil([data objectForKey:@"state"]) ?: @"";
        {
          if ([st332 isEqualToString:@"running"]) {
              if (fromTask334) { [self armDeleteGuard332:180 onWeb:_taskWeb332 then:nil];
                  /* build347 进度只续单项无进度看门狗75s,总600s不续期 */
                  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(taskWatchdog334) object:nil];
                  [self performSelector:@selector(taskWatchdog334) withObject:nil afterDelay:75.0]; }
          } else {
              if (fromTask334) [self disarmDeleteGuard332];
              /* build347 done误判门:remaining!=0或failed>0或字段缺失
                 不算成功,降partial转verify,不假成功 */
              double remD347, failD347;
              NSInteger rem347 = daNumValue([data objectForKey:@"remaining"], &remD347)
                  ? (NSInteger)remD347 : -1;
              NSInteger fail347 = daNumValue([data objectForKey:@"failed"], &failD347)
                  ? (NSInteger)failD347 : -1;
              BOOL gate347 = [st332 isEqualToString:@"done"] &&
                             rem347 == 0 && fail347 == 0;
              if ([st332 isEqualToString:@"done"] && !gate347 &&
                  [data isKindOfClass:[NSDictionary class]]) {
                  NSMutableDictionary *nd347 =
                      [NSMutableDictionary dictionaryWithDictionary:data];
                  [nd347 setObject:@"partial" forKey:@"state"];
                  if (!daStrOrNil([nd347 objectForKey:@"message"]))
                      [nd347 setObject:@"删除结果待回读确认，可重试删除全部"
                                forKey:@"message"];
                  data = nd347;
              }
              if (fromTask334 && _taskBusy334 && [[_taskCurrent334 objectForKey:@"name"] isEqualToString:@"deleteAllConversations"])
                  [self finishTask334:[NSDictionary dictionaryWithObjectsAndKeys:
                      @"", @"id",
                      [NSNumber numberWithBool:gate347], @"ok",
                      st332, @"stage",
                      [NSNumber numberWithInteger:rem347], @"remaining",
                      [NSNumber numberWithInteger:fail347], @"failed",
                      daStrOrNil([data objectForKey:@"message"]) ?: @"",
                      @"evidence", nil]];
          } }
        /* build346 unsupported归一partial终态:旧口径VC把非done/partial
           全当running,左卡进度永不终结;文案保留供左卡明示不支持 */
        if ([st332 isEqualToString:@"unsupported"] ||
            [st332 isEqualToString:@"cancelled"]) {
            NSMutableDictionary *nd346 =
                [NSMutableDictionary dictionaryWithDictionary:data];
            [nd346 setObject:@"partial" forKey:@"state"];
            if (!daStrOrNil([nd346 objectForKey:@"message"]))
                [nd346 setObject:@"该AI不支持一键删除全部，可多选逐条删除"
                          forKey:@"message"];
            data = nd346;
        }
        if ([_delegate respondsToSelector:@selector(bridge:clearAllProgress:)])
            [_delegate bridge:self clearAllProgress:data];
    } else if ([action isEqualToString:@"error"]) {
        NSString *t = [data isKindOfClass:[NSString class]] ? data : @"网页桥接出错";
        if ([_delegate respondsToSelector:@selector(bridge:didFail:)]) [_delegate bridge:self didFail:t];
    } else {
        DABootLog([NSString stringWithFormat:@"未知桥action %@ %@",
            _provider.providerId, action]);
        daHostCrumb([[NSString stringWithFormat:@"未知桥action %@ %@",
            _provider.providerId, action] UTF8String]);
    }
}
@end
