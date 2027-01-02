#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

/* build323 Muse专属接口层(用户令:只重做接口,不重做UI/共有动画)。
   单一入口:桥刮取(evaluate直取)->字段契约校验/归一->共有模型
   DAMessage数组->delegate提交共有合并/reveal/补偿。生成态/会话id/
   计数/丢弃原因同包返回。历史/新对话/清除/登录/头像仍走桥cmd,
   结果经同一delegate回共有层,不留旧仲裁/旧回调双路。
   契约(payload JSON):
     list:[{role:"user"|"assistant",content:NSString,thinking:NSString,
            searchInfo:NSString,sources:NSArray,attachments:NSArray,
            messageId:NSString,liked:BOOL,disliked:BOOL}]
     generating:BOOL conversationId:NSString cand/keep:NSNumber
     path:NSString ver:NSNumber error:NSString(可选)
   build333 cid口径:主聊天path=/ cid=muse-main,侧聊cid=
     /thread/<uuid>等会话路径,两者稳定区分不串;旧桥cid="/"
     本层归一muse-main,不再整表skip丢回复。
   输出:归一DAMessage数组(role只认user/assistant,空条丢弃计数)。 */
@class DAClaudeInterface;
@protocol DAClaudeInterfaceDelegate
- (void)claudeInterface:(DAClaudeInterface *)it
    didScrapeMessages:(NSArray *)messages
       conversationId:(NSString *)cid generating:(BOOL)gen;
- (void)claudeInterfaceBridgeMissing:(DAClaudeInterface *)it;
@end

@interface DAClaudeInterface : NSObject {
    WKWebView *_webView; /* assign:桥持有webView与本接口 */
    id<DAClaudeInterfaceDelegate> _delegate;
    NSString *_lastSig323; double _lastLogAt323; NSInteger _suppressed323;
    NSInteger _round324; NSInteger _doneRound324; /* build324 轮次/回调定案 */
    NSInteger _lastN326; NSInteger _dropN326; NSInteger _dropConfirm326;
    NSString *_lastCid326; BOOL _everBridge326; /* build326 条数稳定性守卫+首轮无桥不误恢复 */
    NSMutableSet *_outstanding331; /* build331 evaluate无回调时超时claim后release配平 */
    NSInteger _timeoutStreak333; /* build333 连续超时才进恢复,单次不reload清模型 */
    BOOL _inFlight431; BOOL _pending431; /* build431 刮取合并:在途不被新轮作废 */
    NSInteger _inFlightRound431; double _inFlightSince431;
    double _dropFirstAt431; /* build431 条数骤降确认窗起点(震荡计数) */
    NSString *_lastDropLogKind; double _lastDropLogAt;
    NSInteger _dropLogSuppressed; /* 骤降/空表日志同类15s节流 */
}
- (id)initWithWebView:(WKWebView *)webView
             delegate:(id<DAClaudeInterfaceDelegate>)delegate;
- (void)scrapeNow; /* 唯一刮取入口,evaluate直取+契约归一+心跳日志 */
@end
