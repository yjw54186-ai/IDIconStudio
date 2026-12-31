#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import "DAProvider.h"
#import "DAClaudeInterface.h" /* build323 Muse专属接口层 */

@class DAWebBridge;
@protocol DAWebBridgeDelegate
- (BOOL)respondsToSelector:(SEL)aSelector;
@optional
- (void)bridge:(DAWebBridge *)b didUpdateConversations:(NSArray *)list;
- (void)bridge:(DAWebBridge *)b didUpdateMessages:(NSArray *)messages conversationId:(NSString *)cid generating:(BOOL)gen;
- (void)bridgeNeedsLogin:(DAWebBridge *)b;
- (void)bridgeLoggedIn:(DAWebBridge *)b;
- (void)bridge:(DAWebBridge *)b didChangeToggle:(NSString *)name on:(BOOL)on found:(BOOL)found;
- (void)bridge:(DAWebBridge *)b diagnostic:(NSString *)text;
- (void)bridge:(DAWebBridge *)b didFail:(NSString *)message;
- (void)bridge:(DAWebBridge *)b loginBlocked:(NSString *)hint;
- (void)bridge:(DAWebBridge *)b sendResultOk:(BOOL)ok method:(NSString *)method detail:(NSString *)detail;
- (void)bridge:(DAWebBridge *)b didUpdateSideItems:(NSArray *)items;
- (void)bridge:(DAWebBridge *)b cloudMode:(BOOL)on;
- (void)bridgePlayMsgOk:(DAWebBridge *)b;
- (void)bridge:(DAWebBridge *)b videoStream:(NSDictionary *)info; /* build211 */
- (void)bridge:(DAWebBridge *)b sourcesDetail:(NSArray *)sources atIndex:(NSInteger)idx; /* build182 */
- (void)bridge:(DAWebBridge *)b clearAllProgress:(NSDictionary *)info; /* build192 */
- (void)bridge:(DAWebBridge *)b deleteResult:(NSDictionary *)info; /* build334 */
@end

/* One bridge per AI: own WKWebView, own script handler name, own login state
   (default data store keeps per-site cookies; pages never share DOM/data). */
@interface DAWebBridge : NSObject {
    DAProvider *_provider;
    id<DAWebBridgeDelegate> _delegate;
    WKWebView *_webView;
    WKUserContentController *_ucc;
    NSMutableArray *_conversations;
    NSMutableArray *_sideItems;
    NSString *_currentConversationId;
    BOOL _loaded;
    BOOL _loginVisible;
    BOOL _paintReloaded;
    NSInteger _paintChecks240; /* build240 网页空白多轮检测 */
    void (^_openPanelCompletion)(NSArray *urls);
    UIViewController *_presenter;
    NSMutableDictionary *_coverShots; /* build220 后台截图封面缓存 key->dataURL */
    NSMutableSet *_coverShotBusy;
    double _loginProbeAt291; /* build291 原生登录探针节流 */
    NSInteger _loginProbeState291; /* 上次探针态 -2未探 -1未知 0未登录 1已登录 */
    NSInteger _loginProbeTries291;
    BOOL _loginProbeReloaded291;
    NSInteger _blankTries317; BOOL _recovering317; double _blankLast317; /* build317 空白恢复有限次退避 */
    NSMutableArray *_sendQueue317; /* build317 页面空白期排队发送,恢复后自动重发 */
    BOOL _isMuse318; CGRect _museFrame318; DAClaudeInterface *_claudeIf323; /* build323 */ /* build318 Muse独立浏览器:真实尺寸锁定 */
    NSString *_lastPostLogSig331; /* build331 桥post同计数只记变化 */
    NSMutableArray *_sendVerify332; /* build332 发送真进网页验证队列FIFO */
    BOOL _sendPolling332;
    NSInteger _loginWeakState332; NSInteger _loginWeakStreak332; /* build332 弱证据连探 */
    NSInteger _loginHint332; double _loginHintAt332; /* build332 桥JS登录提示待原生核 */
    double _loginStrongEvidenceAt332; /* build332 消息/历史/已验证发送实证时刻 */
    NSString *_lastURL337; /* build337 网页进程被杀后reload当前URL(URL可能已空) */
    WKWebView *_taskWeb332; WKUserContentController *_taskUcc332; /* build332 后台隐藏任务浏览器(删除通道)按需建空闲释放 */
    NSMutableArray *_taskQueue332; BOOL _taskReady332;
    BOOL _taskBusy334; NSDictionary *_taskCurrent334; NSMutableDictionary *_tombstones334; NSInteger _taskSeq334; /* build334 串行幂等+墓碑 */
    NSMutableDictionary *_tombstoneAt346; /* build346 墓碑时刻:verify回读窗/上限清理 */
    UIView *_loginStatus424; UILabel *_loginStatusLabel424; UIButton *_loginRetry424; /* 登录层加载/失败提示+重试,不再空白 */
}
@property (nonatomic, retain) DAProvider *provider;
@property (nonatomic, assign) id<DAWebBridgeDelegate> delegate;
@property (nonatomic, retain) WKWebView *webView;
@property (nonatomic, retain) NSMutableArray *conversations;
@property (nonatomic, retain) NSMutableArray *sideItems; /* sidebar mirror dicts */
@property (nonatomic, copy) NSString *currentConversationId;
@property (nonatomic, assign) UIViewController *presenter;
- (id)initWithProvider:(DAProvider *)provider delegate:(id<DAWebBridgeDelegate>)delegate;
- (void)attachToContainer:(UIView *)container; /* hidden, full-size, keeps SPA alive */
- (void)loadIfNeeded;
- (void)reload;
- (void)showLoginInContainer:(UIView *)container;
- (void)hideLogin;
- (BOOL)loginVisible;
- (BOOL)isMuse318;
- (void)museLockFrame318:(CGRect)f; /* build318 展开尺寸即后台尺寸,锁定后不resize */
- (CGRect)clampWebFrame337:(CGRect)f; /* build337 web frame钳制合理范围 */
- (void)safeSetWebFrame337:(CGRect)f clearTransform:(BOOL)clear337; /* build337 bounds+center写框,后台清transform */
/* commands: all args JSON-serialized, no manual escaping */
- (void)refreshConversations;
- (void)scrapeMessages;
- (void)switchConversation:(NSString *)cid;
- (void)newConversation;
- (void)sendText:(NSString *)text;
- (void)sendText:(NSString *)text retry:(BOOL)retry;
- (void)sendText:(NSString *)text files:(NSArray *)files; /* build300 托盘附件注入网页发送,不弹文件选择器 */
- (void)stopGenerating;
- (void)regenerate;
- (void)regenerateAtIndex:(NSInteger)idx;
- (void)deleteConversation:(NSString *)cid;
- (void)deleteAllConversations; /* build192 */
- (void)cancelSendQueues334; /* build334 删当前先停生成清发送队列 */
- (NSDictionary *)cancelDeleteTasks346; /* build346 取消串行删除队列:清排队+销毁任务页停JS循环,返回cancelledIds/currentId/wasAll */
- (BOOL)isTombstoned334:(NSString *)cid;
- (void)renameConversation:(NSString *)cid title:(NSString *)title;
- (void)searchConversations:(NSString *)keyword;
- (void)setToggle:(NSString *)name on:(BOOL)on; /* thinking / webSearch */
- (void)likeMessageAtIndex:(NSInteger)idx dislike:(BOOL)dislike;
- (void)dislikeFeedbackAtIndex:(NSInteger)idx category:(NSString *)cat text:(NSString *)text; /* build178 点踩反馈:驱动网页反馈窗 */
- (void)editResendAtIndex:(NSInteger)idx text:(NSString *)text;
- (void)openAttachment;
- (void)requestDiagnostic;
- (void)clickSideItem:(NSString *)key;
- (void)playMessageAtIndex:(NSInteger)idx;
- (void)playMessageAtIndex:(NSInteger)idx link:(NSString *)link; /* blob video: in-page play */
- (void)fetchSourcesAtIndex:(NSInteger)idx; /* build182 点开网页来源面板全量刮回 */
- (void)evalJS:(NSString *)js completion:(void (^)(id, id))cb;
@end
