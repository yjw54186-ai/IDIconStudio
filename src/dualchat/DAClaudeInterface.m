#import "DAClaudeInterface.h"
#import "DAModels.h"
#import "DABootLog.h"
#import "DAHost.h" /* build324 心跳走面包屑通道,DABootLog不进导出日志 */

/* build323 Muse专属接口层实现:见头文件契约。共有气泡UI/粒子/
   动画/底排/合并/reveal/补偿零改动,本层只产出共有模型。 */
/* JS JSON 字段类型不可信:只认 NSNumber/NSString,其余按 0/NO,
   防 NSArray/NSDictionary 强转 integerValue/boolValue 未识别选择子崩 */
static NSInteger daSafeInt(id v) {
    return ([v isKindOfClass:[NSNumber class]] ||
            [v isKindOfClass:[NSString class]]) ? [v integerValue] : 0;
}
static BOOL daSafeBool(id v) {
    return ([v isKindOfClass:[NSNumber class]] ||
            [v isKindOfClass:[NSString class]]) ? [v boolValue] : NO;
}
@implementation DAClaudeInterface
- (void)invalidateAudit { /* 桥销毁先摘 assign delegate/webView:
    本层刮取期间自 retain,桥先 dealloc 后迟到回调/超时不得打野指针;
    不取消超时,保留 outstanding claim 的 release 配平 */
    _delegate = nil; _webView = nil;
}
- (id)initWithWebView:(WKWebView *)webView
             delegate:(id<DAClaudeInterfaceDelegate>)delegate {
    self = [super init];
    if (self) { _webView = webView; _delegate = delegate;
        _outstanding331 = [[NSMutableSet alloc] init]; } /* build331 */
    return self;
}
- (void)dealloc { /* build325 无ARC:清delegate+取消超时防回调打已释放对象 */
    _delegate = nil;
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(scrapeTimeout324:) object:nil];
    [_lastSig323 release]; [_lastCid326 release];
    [_lastDropLogKind release];
    [_outstanding331 release]; [super dealloc]; } /* build331 */

/* 心跳节流:同签名10s内只记一次并累计suppressed,变化/到期必记,
   空表也记cand/keep——区分没跑/刮空/合并丢。 */
- (void)heartbeat323:(NSString *)sig line:(NSString *)line {
    double now = [[NSDate date] timeIntervalSince1970];
    if ([sig isEqualToString:_lastSig323] && now - _lastLogAt323 < 30.0) { /* build331 心跳节流10s->30s */
        _suppressed323++; return;
    }
    /* 主心跳签名含n/cand/keep计数,流式每1.5s变签名绕过30s
       节流刷屏;类别字段(gen/login/vis/path/cid)不变时10s内
       只记一条,类别翻转立即记。签名以|分隔(path/cid在尾)。 */
    NSArray *curP = [sig componentsSeparatedByString:@"|"];
    NSArray *lastP = [_lastSig323 componentsSeparatedByString:@"|"];
    if ([curP count] >= 12 && [lastP count] >= 12 &&
        now - _lastLogAt323 < 10.0 &&
        [[curP objectAtIndex:3] isEqualToString:[lastP objectAtIndex:3]] &&
        [[curP objectAtIndex:8] isEqualToString:[lastP objectAtIndex:8]] &&
        [[curP objectAtIndex:9] isEqualToString:[lastP objectAtIndex:9]] &&
        [[curP objectAtIndex:10] isEqualToString:[lastP objectAtIndex:10]] &&
        [[curP objectAtIndex:11] isEqualToString:[lastP objectAtIndex:11]]) {
        _suppressed323++; return;
    }
    daHostCrumb([[NSString stringWithFormat:@"%@ suppressed=%ld",
        line, (long)_suppressed323] UTF8String]); /* build324 首条必记,同签名10s合并 */
    [_lastSig323 release]; _lastSig323 = [sig copy];
    _lastLogAt323 = now; _suppressed323 = 0;
}

/* 骤降/空表守卫日志同类15s节流:震荡轮每1.5s一条曾刷屏,
   suppressed累计随下一条带出;接受/落定日志不走此路照常记。 */
- (void)dropLogKind:(NSString *)kind line:(NSString *)line {
    double now = [[NSDate date] timeIntervalSince1970];
    if ([kind isEqualToString:_lastDropLogKind] &&
        now - _lastDropLogAt < 15.0) {
        _dropLogSuppressed++; return;
    }
    daHostCrumb([[NSString stringWithFormat:@"%@ suppressed=%ld",
        line, (long)_dropLogSuppressed] UTF8String]);
    [_lastDropLogKind release]; _lastDropLogKind = [kind copy];
    _lastDropLogAt = now; _dropLogSuppressed = 0;
}
/* build431 刮取活锁修复:旧版每轮 scrapeNow 都作废上一轮(取消
   超时+claim retain+旧轮回调丢弃),刮取间隔短于 evaluate 延迟时
   没有一轮能提交,流式回复恒不进原生。现:在途轮次不被顶替,
   新请求只记 pending,本轮定案后补跑一轮尾随,不丢最后一刮。 */
- (void)scrapeFinish431:(NSInteger)round431 {
    if (round431 == _inFlightRound431) _inFlight431 = NO;
    if (_pending431 && !_inFlight431) {
        _pending431 = NO;
        [self performSelector:@selector(scrapeNow)
                   withObject:nil afterDelay:0.05];
    }
}
- (void)scrapeTimeout324:(NSNumber *)round324 {
    if ([round324 integerValue] <= _doneRound324) return; /* 已回调 */
    /* build331 evaluate无回调:超时claim本轮retain并release配平,
       迟到回调claim不到不再重复release */
    BOOL claim331 = [_outstanding331 containsObject:round324];
    if (claim331) [_outstanding331 removeObject:round324];
    [self scrapeFinish431:[round324 integerValue]]; /* build431 超时定案放行尾随 */
    if (!_everBridge326) { /* build326 首轮桥未注/页面未载完不误触发恢复reload */
        daHostCrumb("build326 Muse接口首轮超时桥未注 等待不恢复");
        if (claim331) [self release]; /* build331 配平 */
        return; }
    /* build333 全日志对账:evaluate超时进恢复路反复出现,恢复
       reload又造cand0/n0清模型循环。单次超时只记不恢复,
       连续2轮超时才进恢复路;任一轮成功回调清零计数。 */
    _timeoutStreak333++;
    if (_timeoutStreak333 < 2) {
        daHostCrumb([[NSString stringWithFormat:
            @"build333 Muse接口轮次%ld evaluate超时单次不恢复 streak=%ld",
            (long)[round324 integerValue], (long)_timeoutStreak333] UTF8String]);
        if (claim331) [self release];
        return;
    }
    _timeoutStreak333 = 0;
    daHostCrumb([[NSString stringWithFormat:
        @"build324 Muse接口轮次%ld evaluate超时无回调 webView=%@ 进恢复路",
        (long)[round324 integerValue], _webView ? @"有" : @"nil"] UTF8String]);
    [_delegate claudeInterfaceBridgeMissing:self];
    if (claim331) [self release]; /* build331 无回调release配平 */
}
- (void)scrapeNow {
    DAClaudeInterface *me = self;
    if (_inFlight431 &&
        [[NSDate date] timeIntervalSince1970] - _inFlightSince431 < 6.5 /*435 页面忙时evaluate常超3s,放宽防误判恢复*/) {
        _pending431 = YES;   /* build431 在途不作废,只排尾随 */
        return;
    }
    NSInteger round324 = ++_round324;
    _inFlight431 = YES; _inFlightRound431 = round324;
    _inFlightSince431 = [[NSDate date] timeIntervalSince1970];
    /* build331 入口/evaluate两条每轮日志删:心跳(同签名30s节流)覆盖 */
    if (!_webView) { /* build324 nil发消息永不回调=323日志无心跳嫌疑之一 */
        _inFlight431 = NO; _pending431 = NO;
        _doneRound324 = round324;
        daHostCrumb("build324 Muse接口 webView=nil 进恢复路");
        [_delegate claudeInterfaceBridgeMissing:self];
        return;
    }
    /* build331 新轮顶替旧轮:旧轮超时被取消前先claim其retain配平,
       迟到回调claim不到不重复release */
    { NSSet *old331 = [[_outstanding331 copy] autorelease];
      [_outstanding331 removeAllObjects];
      for (NSUInteger i = 0; i < [old331 count]; i++) [self release]; }
    [NSObject cancelPreviousPerformRequestsWithTarget:self
        selector:@selector(scrapeTimeout324:) object:nil]; /* build325 超时不累加 */
    [self retain]; /* build325 completion捕获保活,回调所有分支release配平 */
    [_outstanding331 addObject:[NSNumber numberWithInteger:round324]]; /* build331 无回调超时claim */
    [self performSelector:@selector(scrapeTimeout324:)
        withObject:[NSNumber numberWithInteger:round324] afterDelay:6.0]; /*435 3->6s*/
    [_webView evaluateJavaScript:
        @"window.__daBridge&&window.__daBridge.scrapeJSON322?window.__daBridge.scrapeJSON322():'NO_BRIDGE323'"
        completionHandler:^(id r, NSError *e) {
            /* build331 claim本轮retain:超时已claim则不重复release;
               旧轮迟到(新轮已定案)丢弃不覆盖 */
            NSNumber *rn331 = [NSNumber numberWithInteger:round324];
            BOOL rel331 = [me->_outstanding331 containsObject:rn331];
            if (rel331) [me->_outstanding331 removeObject:rn331];
            if (round324 < me->_round324) { /* build339 旧轮迟到丢弃 */
                if (rel331) [me release]; return;
            }
            [me scrapeFinish431:round324]; /* build431 本轮定案,尾随补刮 */
            if (round324 > me->_doneRound324) me->_doneRound324 = round324;
            if (e) {
                [me heartbeat323:@"err" line:[NSString stringWithFormat:
                    @"build324 Muse接口轮次%ld evaluate报错 err=%@",
                    (long)round324, [e localizedDescription]]];
                if (rel331) [me release]; return;
            }
            if (![r isKindOfClass:[NSString class]] ||
                [r isEqualToString:@"NO_BRIDGE323"]) {
                if (!me->_everBridge326) {
                    /* build326 轮次1无桥=桥未注入/页面未载完,等待
                       下轮不进恢复路,防reload打断正常加载 */
                    [me heartbeat323:@"nobridge-wait326" line:
                        [NSString stringWithFormat:@"build326 Muse接口轮次%ld 首轮无桥等待不恢复 type=%@", (long)round324, r ? NSStringFromClass([r class]) : @"nil"]];
                    if (rel331) [me release]; return;
                }
                [me heartbeat323:@"nobridge" line:
                    [NSString stringWithFormat:@"build324 Muse接口轮次%ld 无桥/非字符串返回 type=%@ 进恢复路", (long)round324, r ? NSStringFromClass([r class]) : @"nil"]];
                if ([me->_delegate respondsToSelector:
                        @selector(claudeInterfaceBridgeMissing:)])
                    [me->_delegate claudeInterfaceBridgeMissing:me];
                if (rel331) [me release]; return;
            }
            NSData *d = [r dataUsingEncoding:NSUTF8StringEncoding];
            id obj = d ? [NSJSONSerialization JSONObjectWithData:d
                options:0 error:nil] : nil;
            if (![obj isKindOfClass:[NSDictionary class]]) {
                [me heartbeat323:@"nonjson" line:
                    [NSString stringWithFormat:@"build324 Muse接口轮次%ld 返回非JSON丢弃", (long)round324]];
                if (rel331) [me release]; return; /* build326 补retain配平 */
            }
            if ([[obj objectForKey:@"error"] isKindOfClass:[NSString class]] &&
                [[obj objectForKey:@"error"] length]) {
                [me heartbeat323:@"jserr339" line:@"build339 桥异常整轮丢弃不提交空表"];
                if (rel331) [me release]; return;
            }
            me->_everBridge326 = YES; /* build326 桥已通,之后无桥才进恢复 */
            me->_timeoutStreak333 = 0; /* build333 成功回调清超时计数 */
            if (daSafeInt([obj objectForKey:@"ver"]) < 322 ||
                daSafeBool([obj objectForKey:@"skip"])) {
                /* build325 契约:旧桥/子框架空表skip不覆盖主表 */
                [me heartbeat323:@"skip325" line:[NSString stringWithFormat:
                    @"build325 Muse接口轮次%ld skip ver=%@ frame=%@ 不覆盖",
                    (long)round324, [obj objectForKey:@"ver"],
                    [obj objectForKey:@"frame"]]];
                if (rel331) [me release]; return;
            }
            if ([[obj objectForKey:@"error"] isKindOfClass:[NSString class]] &&
                [[obj objectForKey:@"error"] length])
                [me heartbeat323:@"jserr" line:[NSString stringWithFormat:
                    @"build324 Muse接口轮次%ld 桥内报错 %@",
                    (long)round324, [obj objectForKey:@"error"]]];
            /* 契约归一:逐条校验,丢弃计数带原因,不整批扣住 */
            NSMutableArray *list = [NSMutableArray array];
            NSInteger dropped = 0;
            id raw = [obj objectForKey:@"list"];
            if ([raw isKindOfClass:[NSArray class]]) {
                for (NSUInteger i = 0; i < [raw count]; i++) {
                    id dd = [raw objectAtIndex:i];
                    if (![dd isKindOfClass:[NSDictionary class]]) {
                        dropped++; continue;
                    }
                    id roleObj = [dd objectForKey:@"role"];
                    NSString *role = [roleObj isKindOfClass:[NSString class]]
                        ? roleObj : @"";
                    if (![role isEqualToString:@"user"] &&
                        ![role isEqualToString:@"assistant"]) {
                        dropped++; continue; /* 角色不在契约内丢弃 */
                    }
                    DAMessage *m = [[DAMessage alloc]
                        initWithDictionary:dd index:(NSInteger)i];
                    m.role = role;
                    if (![m.content isKindOfClass:[NSString class]])
                        m.content = @"";
                    if (![m.thinking isKindOfClass:[NSString class]])
                        m.thinking = @"";
                    if (![m.searchInfo isKindOfClass:[NSString class]])
                        m.searchInfo = @"";
                    if (![m.sources isKindOfClass:[NSArray class]])
                        m.sources = [NSArray array];
                    if (![m.attachments isKindOfClass:[NSArray class]])
                        m.attachments = [NSArray array];
                    if (![m.messageId isKindOfClass:[NSString class]] ||
                        ![m.messageId length])
                        m.messageId = [NSString stringWithFormat:
                            @"claude_%lu", (unsigned long)i];
                    if (![m.content length] && ![m.thinking length] &&
                        ![m.attachments count]) {
                        dropped++; [m release]; continue; /* 空条不入模型 */
                    }
                    [list addObject:m]; [m release];
                }
            }
            id cid = [obj objectForKey:@"conversationId"];
            if (![cid isKindOfClass:[NSString class]]) cid = @"";
            /* build333 cid归一:主聊天path=/旧桥cid="/"或空,
               统一muse-main提交(统一门无cid拦截只丢空/"/");
               侧聊/thread/<uuid>原样保留与主聊天区分 */
            if (([cid isEqualToString:@"/"] || ![cid length]) &&
                [[obj objectForKey:@"path"] isKindOfClass:[NSString class]] &&
                [[obj objectForKey:@"path"] isEqualToString:@"/"])
                cid = @"muse-main";
            BOOL gen = daSafeBool([obj objectForKey:@"generating"]);
            /* build335 签名含落点(path/视口/UA类/登录态/vis):
               落错页/尺寸错版/登录翻转当轮记,不被30s节流吞 */
            NSString *sig = [NSString stringWithFormat:@"%lu|%@|%@|%d|%ld|%@|%@|%@|%@|%@|%@|%@",
                (unsigned long)[list count], [obj objectForKey:@"cand"],
                [obj objectForKey:@"keep"], gen, (long)dropped,
                [obj objectForKey:@"vw"], [obj objectForKey:@"vh"],
                [obj objectForKey:@"ua"], [obj objectForKey:@"login"],
                [obj objectForKey:@"vis"], [obj objectForKey:@"path"],
                cid];
            [me heartbeat323:sig line:[NSString stringWithFormat:
                @"build324 Muse接口心跳 轮次%ld evaluate收 n=%lu cand=%@ keep=%@ gen=%d path=%@ cid=%@ dropped=%ld vw=%@ vh=%@ UA=%@ login=%@ vis=%@",
                (long)round324, (unsigned long)[list count], [obj objectForKey:@"cand"],
                [obj objectForKey:@"keep"], gen,
                [obj objectForKey:@"path"], cid, (long)dropped,
                [obj objectForKey:@"vw"], [obj objectForKey:@"vh"],
                [obj objectForKey:@"ua"], [obj objectForKey:@"login"],
                [obj objectForKey:@"vis"]]];
            /* build333 空表不覆盖(对账:n=0 cand=0页面重载轮
               连续确认后空表提交清模型):已有基线且cand=0=
               页面未载完,本轮不提交不降基线;真清对话cand>0
               或cid变化仍走原路 */
            if (![list count] && me->_lastN326 > 0 &&
                daSafeInt([obj objectForKey:@"cand"]) == 0 &&
                [cid isEqualToString:(me->_lastCid326 ?: @"")]) {
                /* build431 空轮也计入骤降震荡确认(低/空/低震荡
                   不再重置计数活锁),但空表本身永不提交。 */
                double now431 = [[NSDate date] timeIntervalSince1970];
                if (now431 - me->_dropFirstAt431 > 10.0) {
                    me->_dropFirstAt431 = now431; me->_dropConfirm326 = 0;
                }
                me->_dropConfirm326++;
                [me dropLogKind:@"empty" line:[NSString stringWithFormat:
                    @"build333 Muse空表不覆盖 n=0 cand=0 基线=%ld cid=%@",
                    (long)me->_lastN326, cid]];
                if (rel331) [me release]; return;
            }
            /* build326 条数震荡守卫(325日志n=40->24->20->23->40,
               cand/keep同步涨缩=虚拟列表挂载/chrome混入范围变化):
               同会话内n只增不减;骤降轮不提交模型只记日志,同一
               低条数连续两轮确认才接受(真删/真切短对话);cid变
               =切会话重置基线。防模型条数震荡整表抽。 */
            if ([cid length] && me->_lastCid326 &&
                ![cid isEqualToString:me->_lastCid326]) {
                me->_lastN326 = 0; me->_dropN326 = -1; me->_dropConfirm326 = 0;
            }
            if ([cid length]) {
                [me->_lastCid326 release]; me->_lastCid326 = [cid copy];
            }
            if ((NSInteger)[list count] < me->_lastN326) {
                /* build431 条数守卫活锁修复:旧版须同一低条数连现
                   两轮才接受,虚拟列表条数 24->20->23->21 震荡永不
                   同数,流式尾巴恒被挡在门外。现:生成中直接提交
                   (union 锚点拼接保窗前历史,缩表不删条);非生成
                   连续两轮低于基线(不限同数)即确认接受。 */
                me->_dropN326 = (NSInteger)[list count];
                /* build431 震荡计数:10s 窗内低于基线轮次累计
                   (不限同数、空轮也计),超窗才重置;防
                   24->20->23->21/空轮交替永不确认。 */
                { double now431 = [[NSDate date] timeIntervalSince1970];
                  if (now431 - me->_dropFirstAt431 > 10.0) {
                      me->_dropFirstAt431 = now431;
                      me->_dropConfirm326 = 0;
                  } }
                me->_dropConfirm326++;
                if (!gen && me->_dropConfirm326 < 2) {
                    [me dropLogKind:@"drop" line:[NSString stringWithFormat:
                        @"build326 Muse条数骤降守卫 n=%lu 基线=%ld 确认=%ld 不提交",
                        (unsigned long)[list count], (long)me->_lastN326,
                        (long)me->_dropConfirm326]];
                    if (rel331) [me release]; return;
                }
                [me dropLogKind:gen ? @"drop-gen" : @"drop-accept"
                    line:[NSString stringWithFormat:
                    @"build326 Muse条数骤降%@接受 n=%lu 基线=%ld",
                    gen ? @"生成中提交保基线" : @"连续确认",
                    (unsigned long)[list count], (long)me->_lastN326]];
                /* 生成中缩表提交尾巴但不降基线:旧版基线随缩表
                   下降,守卫被逐轮蚕食;生成结束仍低条数须再连
                   续确认两轮才降基线。 */
                if (gen) {
                    me->_dropN326 = -1; me->_dropConfirm326 = 0;
                    me->_dropFirstAt431 = 0;
                    if ([me->_delegate respondsToSelector:
                            @selector(claudeInterface:didScrapeMessages:conversationId:generating:)])
                        [me->_delegate claudeInterface:me
                            didScrapeMessages:list
                            conversationId:cid generating:gen];
                    if (rel331) [me release]; return;
                }
            }
            me->_lastN326 = (NSInteger)[list count];
            me->_dropN326 = -1; me->_dropConfirm326 = 0;
            me->_dropFirstAt431 = 0;
            if ([me->_delegate respondsToSelector:
                    @selector(claudeInterface:didScrapeMessages:conversationId:generating:)])
                [me->_delegate claudeInterface:me didScrapeMessages:list
                    conversationId:cid generating:gen];
            if (rel331) [me release]; /* build331 claim配平 */
        }];
}
@end
